--!strict
-- Health, going down and being helped up. Only the server decides these. Call Life.hurt and Life.raise from server scripts.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Arms = require(script.Parent.Parent.Arms)
local Config = require(script.Parent.Parent.Config)

local group = {}
local hits: { [Player]: number }, raised: { [Player]: boolean }, mended: { [Player]: number } = {}, {}, {} -- waiting for the next step, server only

function group.full(root: BasePart): number return Config.hp * (if root:GetAttribute("Perk") == "blood" then Arms.boost.blood else 1) end
function group.hurt(player: Player, amount: number)
	assert(RunService:IsServer() and amount > 0, "only the server can hurt, and by more than nothing")
	hits[player] = (hits[player] or 0) + amount
end
-- Sets health to this, if it's more. For bandages and medkits
function group.mend(player: Player, to: number)
	assert(RunService:IsServer(), "only the server can heal")
	mended[player] = to
end
function group.raise(player: Player)
	assert(RunService:IsServer(), "only the server can help someone up")
	raised[player] = true
end

function group.SimulatePlayer(player: Player, _humanoid: Humanoid, root: BasePart, _context: Instance, dt: number)
	if not RunService:IsServer() then return end
	local now = time()
	local full = group.full(root)
	local hp: number, down = (root:GetAttribute("Health") :: number?) or full, root:GetAttribute("Down") == true
	local hit = hits[player]
	hits[player] = nil
	if down then
		if raised[player] then
			down, hp = false, Config.revived
			root:SetAttribute("HurtAt", now)
		elseif root:GetAttribute("Perk") == "wind" and now >= ((root:GetAttribute("DownUntil") :: number?) or 0) - Config.bleed + Config.windAfter then
			down, hp = false, Config.windHealth
			root:SetAttribute("Perk", "") -- only once
			root:SetAttribute("HurtAt", now)
		elseif root:GetAttribute("Helped") == true then -- bleeding stops while a friend is helping
			root:SetAttribute("DownUntil", ((root:GetAttribute("DownUntil") :: number?) or now) + dt)
		elseif now >= ((root:GetAttribute("DownUntil") :: number?) or 0) then
			root:SetAttribute("Dead", true)
		end
	elseif hit then
		hp = math.max(0, hp - hit)
		root:SetAttribute("HurtAt", now)
		if hp <= 0 then
			down = true
			root:SetAttribute("DownUntil", now + Config.bleed)
		end
	elseif root:GetAttribute("Heist") ~= true and hp < full and now > ((root:GetAttribute("HurtAt") :: number?) or 0) + Config.healAfter then
		hp = math.min(full, hp + Config.heal * dt)
	end
	if mended[player] and not down then hp = math.clamp(mended[player], hp, full) end
	raised[player], mended[player] = nil, nil
	root:SetAttribute("Health", hp)
	root:SetAttribute("Down", down)
end

function group.Start()
	if not RunService:IsServer() then return end
	Players.PlayerRemoving:Connect(function(p)
		hits[p], raised[p], mended[p] = nil, nil, nil
	end)
	RunService.PostSimulation:Connect(function()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not root or not humanoid or humanoid.Health <= 0 then continue end
			local want = if root:GetAttribute("Dead") then 0 else math.clamp((root:GetAttribute("Health") :: number?) or Config.hp, 1, humanoid.MaxHealth) -- down is not dead
			if math.abs(humanoid.Health - want) > 0.5 then humanoid.Health = want end
		end
	end)
end

return group
