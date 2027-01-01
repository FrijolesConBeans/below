-- Runs inside a real Roblox server (Open Cloud Luau Execution) on a saved, unpublished version.
-- There are no players in it, so it can't test walking, rescue, feel or looks.
local results = { passed = 0, failed = {}, notes = {} }
local function check(name, f)
	local ok, err = pcall(f)
	if ok then
		results.passed += 1
	else
		table.insert(results.failed, name .. ": " .. tostring(err))
	end
end
local Storage = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")

check("the server decides everything (Server Authority is on)", function() assert(workspace.AuthorityMode == Enum.AuthorityMode.Server, tostring(workspace.AuthorityMode)) end)
check("streaming is on", function() assert(workspace.StreamingEnabled) end)
check("players wait for the game to place them", function() assert(not game:GetService("Players").CharacterAutoLoads) end)
check("every module loads in Roblox itself", function()
	require(Storage.Config)
	local sim = require(Storage.Simulation)
	assert(type(sim.Start) == "function" and type(sim.Simulate) == "function", "Simulation changed shape")
	for _, m in Storage.Simulation:GetChildren() do
		if m:IsA("ModuleScript") then assert(type(require(m)) == "table", m.Name) end
	end
end)
for _, name in { "Lobby", "Clinic" } do
	local map = workspace:FindFirstChild(name)
	check(name .. " is there", function() assert(map) end)
	if not map then continue end
	for i, s in map.Markers.Spawns:GetChildren() do
		check(`{name} spawn {i} has floor and room to stand`, function()
			local hit = workspace:Raycast(s.Position + Vector3.yAxis * 2, Vector3.yAxis * -6)
			assert(hit and hit.Instance.CanCollide, "no floor")
			for _, p in workspace:GetPartBoundsInBox(CFrame.new(hit.Position + Vector3.yAxis * 3), Vector3.new(2, 4.8, 2)) do
				assert(not p.CanCollide, p:GetFullName() .. " is in the way")
			end
		end)
	end
end
check("all the models are in the game", function()
	local Arms = require(Storage.Arms)
	for _, n in Arms.order do
		local g = Storage.Kit.Guns:FindFirstChild(n)
		assert(g and g.PrimaryPart and g:FindFirstChildWhichIsA("MeshPart"), "gun " .. n)
	end
	for _, n in Arms.men do
		local m, bones = Storage.Kit.Men:FindFirstChild(n), 0
		assert(m, "man " .. n)
		for _, d in m:GetDescendants() do
			if d:IsA("Bone") then
				bones += 1
			end
		end
		assert(bones == 22, `{n} has {bones} bones`)
	end
end)
check("every surface has its pictures", function()
	local made = game:GetService("MaterialService"):GetChildren()
	assert(#made == 9, `{#made} surfaces`)
	for _, v in made do
		assert(v.ColorMap ~= "" and v.NormalMap ~= "", v.Name .. " has lost its pictures")
	end
	for _, p in workspace.Lobby.Walls:GetChildren() do
		assert(p.MaterialVariant ~= "", `a {p.Name} has no surface`)
	end
end)
check("the lobby's tubes shine down", function()
	local n = 0
	for _, l in workspace.Lobby.Lamps:GetChildren() do
		assert(l.Down:IsA("SurfaceLight") and l.Fill:IsA("PointLight"))
		n += 1
	end
	assert(n == 10, `{n} tubes`)
end)
check("shots hit the targets and count, through the game's own code", function()
	local Arms, Guns, Hits = require(Storage.Arms), require(Storage.Simulation.Guns), require(game:GetService("ServerScriptService").Hits)
	local body = Instance.new("Model")
	local root = Instance.new("Part")
	root.Parent = body
	for _, t in workspace.Lobby:GetChildren() do
		if t.Name ~= "Target" then continue end
		local from = t.Position + Vector3.zAxis * 30
		table.insert(Guns.shots, { player = nil, root = root, from = from, ways = { (t.Position - from).Unit }, gun = Arms.guns.rifle, boost = 1 })
		Hits.work({})
		assert(t:GetAttribute("Sum") == 6, `a target at {t.Position} counted {t:GetAttribute("Sum")}`)
		assert(t.Sign.Gui.Words.Text == "6", "the sign says " .. t.Sign.Gui.Words.Text)
	end
end)
check("a man's bones move when the game moves them", function()
	local man = Storage.Kit.Men.Worker:Clone()
	man.Parent = workspace
	local head = man:FindFirstChild("Head", true)
	local before = head.TransformedWorldCFrame.Position.Y
	man:FindFirstChild("Torso", true).Transform = CFrame.Angles(1.2, 0, 0)
	local after = head.TransformedWorldCFrame.Position.Y
	man:Destroy()
	assert(before - after > 0.5, `the head went from {before} to {after}`)
end)
-- Roblox's own pathfinding, as a second opinion on tools/map.luau. Notes only, because it can fail for its own reasons.
local from = workspace.Clinic.Markers.Spawns:GetChildren()[1].Position
for _, f in { "Perks", "Power", "UpgradeBench", "WallGuns" } do
	for _, m in workspace.Clinic.Markers[f]:GetChildren() do
		local goal = m.Position + m.CFrame.LookVector * 4
		local path = PathfindingService:CreatePath({ AgentRadius = 1, AgentHeight = 5 })
		local ok = pcall(path.ComputeAsync, path, from, Vector3.new(goal.X, from.Y, goal.Z))
		if not ok or path.Status ~= Enum.PathStatus.Success then table.insert(results.notes, `no path to {f} at {m.Position}`) end
	end
end
return results
