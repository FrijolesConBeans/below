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
