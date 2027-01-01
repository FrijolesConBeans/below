--!strict
-- Works out what every shot hit, on the server only
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Arms = require(Storage.Arms)
local Guns = require(Storage.Simulation.Guns)
local Life = require(Storage.Simulation.Life)
local Hits = {}

-- inside: who is in the round. Nobody can be hurt in the lobby
function Hits.work(inside: { [Player]: boolean })
	if #Guns.shots == 0 then return end
	local shots = table.clone(Guns.shots)
	table.clear(Guns.shots)
	for _, s in shots do
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { s.root.Parent :: Instance }
		local board: BasePart?, total = nil, 0
		for _, way in s.ways do
			local hit = workspace:Raycast(s.from, way * Arms.range(s.gun), params)
			if not hit then continue end
			local damage = Arms.damage(s.gun, hit.Distance) * s.boost
			if hit.Instance.Name == "Target" then
				board, total = hit.Instance, total + damage
				continue
			end
			local other = Players:GetPlayerFromCharacter(hit.Instance:FindFirstAncestorOfClass("Model") :: Model)
			if other and inside[other] and inside[s.player] then Life.hurt(other, damage * Arms.team * (if hit.Instance.Name == "Head" then Arms.headshot else 1)) end
		end
		if board then -- the sign over a target adds up what you did to it, and starts again after three quiet seconds
			local now = os.clock()
			local sum = (if now - ((board:GetAttribute("At") :: number?) or 0) < 3 then (board:GetAttribute("Sum") :: number?) or 0 else 0) + total
			board:SetAttribute("Sum", sum)
			board:SetAttribute("At", now);
			(board:FindFirstChild("Words", true) :: TextLabel).Text = `{math.round(sum * 10) / 10}`
		end
	end
end
return Hits
