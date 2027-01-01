-- Gets the exported maps ready for the place: moves the lobby out of the way, hides helpers, opens doors, adds the start board and spawn pads
local fs, roblox = require("@lune/fs"), require("@lune/roblox")
local I, CF, V3, C3, U2 = roblox.Instance, roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.UDim2
local function load(n) return roblox.deserializeModel(fs.readFile("maps/source/BELOW_" .. n .. ".rbxmx"))[1] end
local function prompt(part, action, object)
	local p = I.new("ProximityPrompt")
	p.Name, p.ActionText, p.ObjectText, p.HoldDuration, p.MaxActivationDistance, p.RequiresLineOfSight, p.Enabled = "Prompt", action, object, 0.4, 12, false, false
	p.KeyboardKeyCode, p.GamepadKeyCode = roblox.Enum.KeyCode.E, roblox.Enum.KeyCode.ButtonX
	p.Parent = part
end
for _, n in { "Lobby", "Clinic" } do
	local m = load(n)
	m.Name = n
	for _, k in { "FurnitureList", "FurnitureInfo", "PlaceFurniture" } do
		if n == "Lobby" or true then m[k].Parent = m[k].Parent end
	end
	for _, f in { m.Markers, m.Zones } do
		for _, d in f:GetDescendants() do
			if d.ClassName == "Part" then d.Transparency = 1 end
		end
	end
	for _, d in m.Doors:GetChildren() do
		if not d:GetAttribute("Boards") then
			d.CanCollide, d.CanQuery, d.CastShadow, d.Transparency = false, false, false, 1
		end
	end
	for _, d in m.Lamps:GetDescendants() do
		if d.ClassName == "PointLight" then
			d.Brightness *= (if n == "Lobby" then 0.3 else 0.22)
		end
	end -- the exported lamps are far too strong here
	for _, d in m.Walls:GetChildren() do
		if d.Material == roblox.Enum.Material.Marble then d.Material = roblox.Enum.Material.Concrete end
	end
	if n == "Clinic" then
		local e = m.Gates.ExitDoor
		prompt(e, "Leave", "End the round")
	else
		local s = m.Markers.HallThings.start
		local b = I.new("Part")
		b.Name, b.Anchored, b.Size, b.Color = "StartBoard", true, V3.new(9, 6, 0.3), C3.fromRGB(24, 40, 36)
		b.CFrame = s.CFrame * CF.new(0, 0.6, 0)
		local g = I.new("SurfaceGui")
		g.Name, g.Face, g.LightInfluence, g.SizingMode, g.PixelsPerStud = "Gui", roblox.Enum.NormalId.Front, 0.6, roblox.Enum.SurfaceGuiSizingMode.PixelsPerStud, 50
		local t = I.new("TextLabel")
		t.Name, t.Size, t.Position, t.BackgroundTransparency, t.TextScaled, t.TextColor3, t.Text =
			"Text", U2.fromScale(0.88, 0.88), U2.fromScale(0.06, 0.06), 1, true, C3.fromRGB(240, 238, 222), "ZOMBIES"
		t.Parent = g
		g.Parent = b
		b.Parent = m
		prompt(b, "Start", "Zombies")
		for _, p in m.Markers.Spawns:GetChildren() do
			local l = I.new("SpawnLocation")
			l.Name, l.Anchored, l.CanCollide, l.Transparency, l.Size, l.Neutral, l.Duration = "Spawn", true, false, 1, V3.new(3, 0.2, 3), true, 0
			l.CFrame = p.CFrame * CF.new(0, -0.62, 0)
			l.Parent = m
		end
		local far = V3.new(1500, 0, 0)
		for _, d in m:GetDescendants() do
			if d.ClassName == "Part" or d.ClassName == "SpawnLocation" then d.CFrame = d.CFrame + far end
		end
	end
	fs.writeFile("maps/" .. n .. ".rbxm", roblox.serializeModel({ m }))
end
print("maps ready")
