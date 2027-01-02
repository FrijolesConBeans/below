--!strict
-- Works out what every shot hit, on the server only
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Arms = require(Storage.Arms)
local Guns = require(Storage.Simulation.Guns)
local Life = require(Storage.Simulation.Life)
local Hits = {}
Hits.beast = nil :: ((number, Vector3, BasePart | Player) -> ())? -- a monster was hit: how hard, from where, and which one
Hits.heard = nil :: ((Player, Arms.Gun) -> ())?

-- inside: who is in the round. Nobody can be hurt in the lobby
function Hits.work(inside: { [Player]: boolean })
	if #Guns.shots == 0 then return end
	local shots = table.clone(Guns.shots)
	table.clear(Guns.shots)
	for _, s in shots do
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { s.root.Parent :: Instance }
		local board: BasePart?, total = nil, 0
		local flesh: { [BasePart | Player]: number } = {}
		if Hits.heard and s.player then Hits.heard(s.player, s.gun) end
		for _, way in s.ways do
			local hit = workspace:Raycast(s.from, way * Arms.range(s.gun), params)
			if not hit then continue end
			local damage = Arms.damage(s.gun, hit.Distance) * s.boost
			if hit.Instance.Name == "Target" then
				board, total = hit.Instance, total + damage
				continue
			end
			if hit.Instance.Name == "Beast" then
				flesh[hit.Instance] = (flesh[hit.Instance] or 0) + damage * (if hit.Position.Y > hit.Instance.Position.Y + hit.Instance.Size.Y * 0.3 then Arms.headshot else 1)
				continue
			end
			local other = Players:GetPlayerFromCharacter(hit.Instance:FindFirstAncestorOfClass("Model") :: Model)
			local body = other and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
			if other and body and body:GetAttribute("Monster") then -- from so close that the shot started inside it
				flesh[other] = (flesh[other] or 0) + damage
				continue
			end
			local friend = other and s.player and other:GetAttribute("Team") ~= nil and other:GetAttribute("Team") == s.player:GetAttribute("Team")
			if other and inside[other] and inside[s.player] then
				Life.hurt(other, damage * (if friend then Arms.team else 1) * (if hit.Instance.Name == "Head" then Arms.headshot else 1))
			end
		end
		for which, sum in flesh do
			if Hits.beast then Hits.beast(sum, s.from, which) end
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
