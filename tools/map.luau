-- lune run tools/map.luau BELOW.rbxl
-- Checks the built maps with plain maths: is everything there, can you stand at each spawn, can you walk to everything you need.
-- It can't tell you whether a map looks good or is fun. Prints one line per problem, "ERROR ..." or "WARN ...".
local fs, process, roblox = require("@lune/fs"), require("@lune/process"), require("@lune/roblox")
local V3 = roblox.Vector3
local NEED = { -- map = { folder path = smallest number of things in it }
	Lobby = { ["Markers/Spawns"] = 8, ["Markers/HallGuns"] = 8, ["Markers/HallThings"] = 7, ["Lamps"] = 1, ["Zones/Rooms"] = 3, ["Walls"] = 20, ["Furniture"] = 60 },
	Clinic = {
		["Markers/Spawns"] = 8,
		["Markers/WallGuns"] = 8,
		["Markers/Perks"] = 5,
		["Markers/MysteryBoxes"] = 4,
		["Markers/AmmoBoxes"] = 8,
		["Markers/Power"] = 1,
		["Markers/UpgradeBench"] = 1,
		["Markers/MonsterPens"] = 25,
		["Zones/Rooms"] = 42,
		["Lamps"] = 1,
		["Walls"] = 100,
	},
	Hospital = {
		["Markers/Spawns"] = 8,
		["Markers/Hides"] = 56,
		["Doors"] = 106,
		["Gates"] = 4,
		["Lamps"] = 200,
		["Zones/Rooms"] = 135,
		["Zones/Exits"] = 3,
		["Walls"] = 1600,
		["Furniture"] = 5000,
	},
}
local PROMPTS = { Lobby = { "StartBoard", "ModeBoard", "LevelBoard", "TeamBoard", "JobBoard", "Markers/HallGuns/GunSpot" }, Clinic = { "Gates/ExitDoor" }, Hospital = {} }
local REACH = {
	Lobby = { "Markers/HallGuns", "Markers/HallThings" },
	Clinic = { "Markers/WallGuns", "Markers/Perks", "Markers/MysteryBoxes", "Markers/AmmoBoxes", "Markers/Power", "Markers/UpgradeBench" },
}
local BODY, TALL, STEP, ARM = 1.1, 5.5, 1.5, 7 -- half width, height, highest step, how far you can reach (studs)

local errors, warns = 0, 0
local function bad(s)
	errors += 1
	print("ERROR " .. s)
end
local function warnOf(s)
	warns += 1
	print("WARN " .. s)
end
local function find(from, path)
	for n in path:gmatch("[^/]+") do
		from = from and from:FindFirstChild(n)
	end
	return from
end
local function at(p) return string.format("(%d, %d, %d)", p.X, p.Y, p.Z) end

local game = roblox.deserializePlace(fs.readFile(process.args[1] or "BELOW.rbxl"))
local world = game:GetService("Workspace")
for name, need in NEED do
	local map = world:FindFirstChild(name)
	if not map then
		bad(name .. ": the whole map is missing")
		continue
	end
	for path, n in need do
		local f = find(map, path)
		if not f then
			bad(`{name}: {path} is missing`)
		elseif #f:GetChildren() < n then
			bad(`{name}: {path} has {#f:GetChildren()}, needs {n}`)
		end
	end
	for _, path in PROMPTS[name] do
		local p = find(map, path)
		if not p or not p:FindFirstChild("Prompt") then bad(`{name}: {path} has no Prompt button`) end
	end
	if errors > 0 then continue end

	-- every part on its own
	local solid, seen, low, high = {}, {}, V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
	for _, p in map:GetDescendants() do
		if p.ClassName ~= "Part" and p.ClassName ~= "MeshPart" and p.ClassName ~= "SpawnLocation" then continue end
		local c, s = p.CFrame.Position, p.Size
		if c.X ~= c.X or c.Y ~= c.Y or c.Z ~= c.Z or math.abs(c.X) > 1e5 or math.abs(c.Y) > 1e5 then
			bad(`{name}: {p.Name} has a broken position`)
			continue
		end
		if not p.Anchored then bad(`{name}: {p.Name} at {at(c)} isn't anchored and will fall`) end
		if math.max(s.X, s.Y, s.Z) > 2048 or math.min(s.X, s.Y, s.Z) <= 0 then bad(`{name}: {p.Name} at {at(c)} has an impossible size`) end
		if p.CanCollide and p.Transparency < 1 then
			local key = string.format("%.2f %.2f %.2f %.2f %.2f %.2f", c.X, c.Y, c.Z, s.X, s.Y, s.Z)
			if seen[key] then warnOf(`{name}: two parts in exactly the same place at {at(c)}, they will flicker`) end
			seen[key] = true
		end
		if p.CanCollide then
			table.insert(solid, p)
			if p.Parent.Name == "Walls" and c.Y > -100 then
				low, high = V3.new(math.min(low.X, c.X), math.min(low.Y, c.Y), math.min(low.Z, c.Z)), V3.new(math.max(high.X, c.X), math.max(high.Y, c.Y), math.max(high.Z, c.Z))
			end
		end
	end

	if name == "Hospital" then -- three floors, which this grid can't do. What can be reached was worked out in hospital-plan.json, and the monster walks it on a real server
		print(`OK {name}: {#map:GetDescendants()} things, {#solid} solid`)
		continue
	end
	-- a walking grid, one cell per stud: blocked where a body wouldn't fit, and only where there is floor
	local spawns = map.Markers.Spawns:GetChildren()
	local feet = spawns[1].CFrame.Position.Y - spawns[1].Size.Y / 2
	local x0, z0, w, d = math.floor(low.X) - 4, math.floor(low.Z) - 4, math.ceil(high.X - low.X) + 8, math.ceil(high.Z - low.Z) + 8
	local cell = table.create(w * d, 0) -- 0 nothing, 1 floor, 2 blocked, 3 reached
	local function stamp(p, grow, value, only)
		local cf, hx, hz = p.CFrame, p.Size.X / 2 + grow, p.Size.Z / 2 + grow
		local r = math.sqrt(hx * hx + hz * hz)
		for x = math.max(0, math.floor(cf.X - r - x0)), math.min(w - 1, math.ceil(cf.X + r - x0)) do
			for z = math.max(0, math.floor(cf.Z - r - z0)), math.min(d - 1, math.ceil(cf.Z + r - z0)) do
				local v = cf:PointToObjectSpace(V3.new(x + x0 + 0.5, cf.Y, z + z0 + 0.5))
				local i = z * w + x + 1
				if math.abs(v.X) <= hx and math.abs(v.Z) <= hz and (not only or cell[i] == only) then cell[i] = value end
			end
		end
	end
	for _, p in solid do
		if math.abs(p.CFrame.Y + p.Size.Y / 2 - feet) < STEP then stamp(p, 0, 1) end
	end
	for _, p in solid do
		local bottom, top = p.CFrame.Y - p.Size.Y / 2, p.CFrame.Y + p.Size.Y / 2
		if top > feet + STEP and bottom < feet + TALL then stamp(p, BODY - 0.5, 2) end
	end
	local function index(v) return (math.floor(v.Z) - z0) * w + math.floor(v.X) - x0 + 1 end
	for i, s in spawns do
		local c = cell[index(s.CFrame.Position)]
		if c == 2 then
			bad(`{name}: spawn {i} at {at(s.CFrame.Position)} is inside something`)
		elseif c ~= 1 then
			bad(`{name}: spawn {i} at {at(s.CFrame.Position)} has no floor`)
		end
	end
	local queue, head, reached = { index(spawns[1].CFrame.Position) }, 1, 0
	cell[queue[1]] = 3
	while queue[head] do
		local i = queue[head]
		head += 1
		reached += 1
		for _, j in { i - 1, i + 1, i - w, i + w } do
			if cell[j] == 1 then
				cell[j] = 3
				table.insert(queue, j)
			end
		end
	end
	local function reachable(v, arm)
		for x = math.floor(v.X) - arm, math.floor(v.X) + arm do
			for z = math.floor(v.Z) - arm, math.floor(v.Z) + arm do
				if x >= x0 and z >= z0 and x < x0 + w and z < z0 + d and (x - v.X) ^ 2 + (z - v.Z) ^ 2 <= arm * arm and cell[(z - z0) * w + x - x0 + 1] == 3 then return true end
			end
		end
		return false
	end
	for i, s in spawns do
		if not reachable(s.CFrame.Position, 2) then bad(`{name}: spawn {i} is cut off from the others`) end
	end
	for _, path in REACH[name] do
		for _, m in find(map, path):GetChildren() do
			if not reachable(m.CFrame.Position, ARM) then bad(`{name}: nobody can walk to {m.Name} at {at(m.CFrame.Position)}`) end
		end
	end
	for _, r in map.Zones.Rooms:GetChildren() do
		local c, s, found = r.CFrame.Position, r.Size, false
		for x = math.floor(c.X - s.X / 2), math.floor(c.X + s.X / 2) do
			for z = math.floor(c.Z - s.Z / 2), math.floor(c.Z + s.Z / 2) do
				if cell[(z - z0) * w + x - x0 + 1] == 3 then
					found = true
					break
				end
			end
			if found then break end
		end
		local kind, room = r:GetAttribute("Kind"), r:GetAttribute("Room")
		if kind == "den" or kind == "exit" then -- where monsters come from, and the way out: shut to players
			if found then bad(`{name}: players can get into "{room}" ({kind}) at {at(c)}`) end
		elseif not found then
			bad(`{name}: nobody can walk into "{room}"`)
		end
	end
	local lights, shadows = 0, 0
	for _, l in map:GetDescendants() do
		if l.ClassName == "PointLight" or l.ClassName == "SpotLight" or l.ClassName == "SurfaceLight" then
			lights += 1
			if l.Shadows then
				shadows += 1
			end
		end
	end
	if shadows > 8 then warnOf(`{name}: {shadows} lamps cast shadows, phones will struggle`) end
	print(`OK {name}: {#map:GetDescendants()} things, {#solid} solid, {lights} lights, {reached} square studs to walk on`)
end
print(`{errors} errors, {warns} warnings`)
if errors > 0 then process.exit(1) end
