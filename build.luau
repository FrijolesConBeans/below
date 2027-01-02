-- Gets everything ready for the place. lune run build.luau
-- maps/source + models/kit.rbxm  ->  maps/Lobby.rbxm, maps/Clinic.rbxm, maps/Kit.rbxm
local fs, luau, roblox, serde = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/serde")
local I, CF, V3, C3, U2, E = roblox.Instance, roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.UDim2, roblox.Enum
local dress = require("./tools/dress")
local ROUND = CF.Angles(0, math.pi, 0) -- Roblox turns every uploaded model round. This turns it back
local raw = roblox.deserializeModel(fs.readFile("models/kit.rbxm"))[1]
local GUNS = { "pistol", "revolver", "compact", "smg", "double", "rifle", "drum", "lmg" }

local function quiet(p, shadow)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, shadow
	if p.ClassName == "MeshPart" then p.CollisionFidelity = E.CollisionFidelity.Box end
end
local kit = I.new("Folder")
kit.Name = "Kit"
local men, guns, pieces = I.new("Folder"), I.new("Folder"), {}
men.Name, guns.Name, men.Parent, guns.Parent = "Men", "Guns", kit, kit
local PAINT = { double2 = C3.fromRGB(66, 73, 81), double3 = C3.fromRGB(4, 4, 6), double4 = C3.fromRGB(104, 57, 34) } -- the double-barrel's plain parts lost their colour on the way
for _, m in raw:GetChildren() do
	local kind, name = m.Name:match("^(%a+)/(.+)$")
	if kind == "men" then
		local man = m:GetChildren()[1]
		man.Name, man.Parent = name, men
		for _, d in man:GetChildren() do
			if d.ClassName == "AnimationController" or d.Name == "InitialPoses" then d:Destroy() end
		end
		for _, d in man:GetDescendants() do
			if d.ClassName == "MeshPart" then
				quiet(d, true)
				d.Anchored, d.Massless = false, true -- held by the anchored RootPart
			end
		end
		quiet(man.RootPart, false)
		man.RootPart.Transparency, man.PrimaryPart = 1, man.RootPart
	elseif kind == "guns" then
		local g, grip = I.new("Model"), I.new("Part")
		g.Name, grip.Name, grip.Size, grip.Transparency = name, "Grip", V3.new(0.05, 0.05, 0.05), 1
		grip.Anchored, grip.CanCollide, grip.CanQuery, grip.CanTouch, grip.CastShadow = true, false, false, false, false
		grip.CFrame, grip.Parent, g.PrimaryPart = CF.identity, g, grip
		for _, d in m:GetDescendants() do
			if d.ClassName == "MeshPart" then
				quiet(d, false)
				d.CFrame = ROUND * d.CFrame
				if PAINT[d.Name] then d.Color = PAINT[d.Name] end
				d.Parent = g
			end
		end
		g.Parent = guns
	elseif m.Name == "Furniture" then
		for _, d in m:GetDescendants() do
			if d.ClassName == "MeshPart" then pieces[d.Name] = d end
		end
	end
end
for _, name in GUNS do
	assert(guns:FindFirstChild(name), "no model for the gun " .. name)
end
local beasts = I.new("Folder")
beasts.Name, beasts.Parent = "Beasts", kit
for _, m in raw:GetChildren() do
	if m.Name == "monsters/Alpha" then
		local mesh
		for _, d in m:GetDescendants() do
			if d.ClassName == "MeshPart" then mesh = d end
		end
		local beast, base = I.new("Model"), I.new("Part")
		beast.Name, base.Name, base.Size, base.Transparency = "Alpha", "RootPart", V3.new(1, 1, 1), 1
		quiet(mesh, true)
		mesh.Color = C3.new(1, 1, 1)
		mesh.Name, mesh.Parent = "Skin", beast
		quiet(base, false)
		base.CFrame, base.Parent, beast.PrimaryPart = CF.identity, beast, base
		beast.Parent = beasts
	end
end
fs.writeFile("maps/Things.rbxm", roblox.serializeModel({ require("./tools/things")() }))
fs.writeFile("maps/Kit.rbxm", roblox.serializeModel({ kit }))

local function prompt(part, name, action, object, hold, reach)
	local p = I.new("ProximityPrompt")
	p.Name, p.ActionText, p.ObjectText, p.HoldDuration, p.MaxActivationDistance, p.RequiresLineOfSight, p.Enabled = name, action, object, hold, reach, false, hold == 0
	p.KeyboardKeyCode, p.GamepadKeyCode = E.KeyCode.E, E.KeyCode.ButtonX
	p.Parent = part
end
local function words(part, face, text, name)
	local g, t = I.new("SurfaceGui"), I.new("TextLabel")
	g.Name, g.Face, g.LightInfluence, g.SizingMode, g.PixelsPerStud = "Gui", face, 0.6, E.SurfaceGuiSizingMode.PixelsPerStud, if part.Size.Y < 2 then 28 else 50
	t.Name, t.Size, t.Position, t.BackgroundTransparency, t.TextScaled, t.TextColor3, t.Text =
		name, U2.fromScale(0.88, 0.88), U2.fromScale(0.06, 0.06), 1, true, C3.fromRGB(240, 238, 222), text
	t.Parent, g.Parent = g, part
end
local function plate(name, size, cf, colour, parent)
	local b = I.new("Part")
	b.Name, b.Anchored, b.CanCollide, b.Size, b.Color, b.CFrame, b.Parent = name, true, false, size, colour, cf, parent
	return b
end

dress.materials()
local plan = serde.decode("json", fs.readFile("maps/source/hospital-plan.json"))
for _, n in { "Lobby", "Clinic", "Hospital" } do
	local m = roblox.deserializeModel(fs.readFile("maps/source/BELOW_" .. n .. ".rbxmx"))[1]
	m.Name = n
	-- The real furniture. The plain blocks stay, unseen, as what you bump into
	local real, targets, missing = I.new("Folder"), {}, {}
	real.Name = "Furniture"
	for _, list in m.FurnitureList:GetChildren() do
		for _, p in luau.load(luau.compile(list.Source))() do
			local from = pieces[p[1]]
			if not from then
				missing[p[1]] = true
				continue
			end
			local d = from:Clone()
			local at = CF.new(p[2], p[3], p[4]) * CF.Angles(0, p[5], 0)
			d.CFrame = at * ROUND * from.CFrame
			quiet(d, math.max(from.Size.X, from.Size.Y, from.Size.Z) > 2.5)
			d.Parent = real
			if p[1] == "target" then table.insert(targets, at) end
		end
	end
	for name in missing do
		error("no model for the furniture " .. name)
	end
	real.Parent = m
	for _, b in m.FurnitureBlocks:GetChildren() do
		b.Transparency, b.CastShadow = 1, false
	end
	for _, k in { "FurnitureList", "FurnitureInfo", "PlaceFurniture" } do
		m[k]:Destroy()
	end
	for _, f in { m.Markers, m.Zones } do
		for _, d in f:GetDescendants() do
			if d.ClassName == "Part" then d.Transparency = 1 end
		end
	end
	for _, d in m.Doors:GetChildren() do
		if n == "Hospital" then
			dress.door(d, plan.locks[d:GetAttribute("Number") + 1])
		elseif not d:GetAttribute("Boards") then
			d.CanCollide, d.CanQuery, d.CastShadow, d.Transparency = false, false, false, 1
		end
	end
	if n == "Clinic" then
		for _, d in m.Lamps:GetDescendants() do
			if d.ClassName == "PointLight" then
				d.Brightness *= 0.22
			end
		end -- the exported lamps are far too strong here
		dress.surfaces(m)
	elseif n == "Hospital" then
		dress.hospital(m)
	else
		dress.lobby(m, function(name, x, y, z, turn, solid)
			local from = assert(pieces[name], "no model for the furniture " .. name)
			local d, at = from:Clone(), CF.new(x, y, z) * CF.Angles(0, turn, 0)
			d.CFrame = at * ROUND * from.CFrame
			quiet(d, y < 1 and from.Size.Y > 1.2)
			d.Parent = real
			if solid then
				local b = plate("Block", from.Size, d.CFrame, C3.new(), m.FurnitureBlocks)
				b.CanCollide, b.Transparency, b.CastShadow = true, 1, false
			end
		end)
	end
	if n == "Clinic" then
		prompt(m.Gates.ExitDoor, "Prompt", "Leave", "End the round", 0.4, 12)
	elseif n == "Hospital" then
		for _, name in { "Loot", "VaultLoot", "Computers", "Workbenches" } do
			m.Markers[name]:Destroy() -- the round lays these out itself, from hospital-plan.json
		end
		for _, d in m:GetDescendants() do
			if d.ClassName == "Part" or d.ClassName == "MeshPart" then
				d.CFrame += V3.new(-1500, 0, 0)
			end
		end
	else
		local things = m.Markers.HallThings
		local board = plate("StartBoard", V3.new(9, 6, 0.3), things.start.CFrame * CF.new(0, 0.6, 0), C3.fromRGB(24, 40, 36), m)
		words(board, E.NormalId.Front, "ZOMBIES", "Text")
		prompt(board, "Prompt", "Start", "Heist", 0.4, 12)
		for _, b in { { "ModeBoard", things.map, "Change mode", "Mode" }, { "LevelBoard", things.level, "Change", "Difficulty" } } do
			local p = plate(b[1], V3.new(7.4, 4.6, 0.3), b[2].CFrame, C3.fromRGB(24, 40, 36), m)
			words(p, E.NormalId.Front, b[4], "Text")
			prompt(p, "Prompt", b[3], b[4], 0, 9)
		end
		local work = plate("JobBoard", V3.new(7.4, 4.6, 0.3), things.map.CFrame * CF.new(11, 0, 0), C3.fromRGB(24, 40, 36), m)
		words(work, E.NormalId.Front, "Jobs", "Text")
		prompt(work, "Prompt", "Open", "Jobs and class", 0, 11)
		local crew = plate("TeamBoard", V3.new(7.4, 4.6, 0.3), things.level.CFrame * CF.new(-11.5, 0, 0), C3.fromRGB(24, 40, 36), m)
		words(crew, E.NormalId.Front, "Teams", "Text")
		prompt(crew, "Prompt", "Open", "Teams and monsters", 0, 11)
		for _, p in m.Markers.Spawns:GetChildren() do
			local l = I.new("SpawnLocation")
			l.Name, l.Anchored, l.CanCollide, l.Transparency, l.Size, l.Neutral, l.Duration = "Spawn", true, false, 1, V3.new(3, 0.2, 3), true, 0
			l.CanQuery = false -- shots and checks go straight through
			l.CFrame, l.Parent = p.CFrame * CF.new(0, -0.62, 0), m
		end
		-- Every gun lies on the long counter, on its side
		for i, spot in m.Markers.HallGuns:GetChildren() do
			local name = GUNS[i]
			spot:SetAttribute("Gun", name)
			prompt(spot, "Prompt", "Take", name, 0, 6)
			local g = guns[name]:Clone()
			local low, high = math.huge, -math.huge
			for _, d in g:GetChildren() do
				if d.ClassName == "MeshPart" then
					low, high = math.min(low, d.CFrame.Z - d.Size.Z / 2), math.max(high, d.CFrame.Z + d.Size.Z / 2)
				end
			end
			local lie = spot.CFrame * CF.new(0, -0.72 + 0.14, 0) * CF.Angles(0, math.rad(115), 0) * CF.Angles(0, 0, math.pi / 2) * CF.new(0, 0, -(low + high) / 2)
			for _, d in g:GetChildren() do
				d.CFrame = lie * d.CFrame
			end
			g.Parent = m
		end
		prompt(things.shop, "ShopPrompt", "Open", "Shop", 0, 10)
		prompt(things.table, "TablePrompt", "Change", "Who you are", 0, 9)
		local glass = things.mirror.CFrame
		plate("MirrorFrame", V3.new(8.9, 8.9, 0.1), glass * CF.new(0, 0, 0.02), C3.fromRGB(52, 42, 32), m)
		plate("Mirror", V3.new(8.28, 8.28, 0.1), glass * CF.new(0, 0, -0.05), C3.fromRGB(30, 40, 33), m)
		-- The range: an unseen board to hit on each target, and a sign over it that adds up the damage
		for _, at in targets do
			local t = plate("Target", V3.new(1.9, 3.4, 0.3), at * CF.new(0, 5.2, 0.35), C3.new(1, 1, 1), m)
			t.Transparency = 1
			local s = plate("Sign", V3.new(2.6, 1.1, 0.15), at * CF.new(0, 8.6, 0.3), C3.fromRGB(24, 26, 25), t)
			s.CanQuery = false
			words(s, E.NormalId.Back, "0", "Words")
		end
		for _, d in m:GetDescendants() do
			if d.ClassName == "Part" or d.ClassName == "SpawnLocation" or d.ClassName == "MeshPart" then
				d.CFrame += V3.new(1500, 0, 0)
			end -- out of the clinic's way
		end
	end
	fs.writeFile("maps/" .. n .. ".rbxm", roblox.serializeModel({ m }))
end
print("maps ready")
