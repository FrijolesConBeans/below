--!strict
-- What everyone brings: two guns, a perk and who they are. Kept on the Player (so menus can show it) and put on each new body.
local Storage = game:GetService("ReplicatedStorage")
local Arms = require(Storage.Arms)
local Life = require(Storage.Simulation.Life)
local Loadouts = {}

local function body(player: Player): BasePart? return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart? end
function Loadouts.join(player: Player)
	player:SetAttribute("Gun1", "smg")
	player:SetAttribute("Gun2", "pistol")
	player:SetAttribute("Perk", "blood")
	player:SetAttribute("Man", Arms.men[(player.UserId % #Arms.men) + 1])
end

-- endless: in the lobby nobody runs out of rounds
function Loadouts.wear(player: Player, endless: boolean)
	local root = body(player)
	if not root then return end
	for slot = 1, 2 do
		local name = player:GetAttribute("Gun" .. slot) :: string
		local g = Arms.guns[name]
		root:SetAttribute("Gun" .. slot, name)
		root:SetAttribute("Mag" .. slot, g.mag)
		root:SetAttribute("Spare" .. slot, if Arms.endless[name] then 0 else g.most)
	end
	root:SetAttribute("Perk", player:GetAttribute("Perk"))
	root:SetAttribute("Endless", endless)
	root:SetAttribute("ReloadAt", 0)
	root:SetAttribute("Health", Life.full(root))
	if not root:GetAttribute("Slot") then root:SetAttribute("Slot", 1) end
end

-- what: Gun1, Gun2, Perk or Man. Anything that isn't on the list is ignored
function Loadouts.choose(player: Player, what: unknown, pick: unknown): boolean
	if typeof(what) ~= "string" or typeof(pick) ~= "string" then return false end
	if what == "Man" then
		if not table.find(Arms.men, pick) then return false end
		player:SetAttribute("Man", pick)
		return true
	elseif what == "Perk" then
		if not Arms.perks[pick] then return false end
		player:SetAttribute("Perk", pick)
	elseif what == "Gun1" or what == "Gun2" then
		if not Arms.guns[pick] then return false end
		local other = if what == "Gun1" then "Gun2" else "Gun1"
		if player:GetAttribute(other) == pick then player:SetAttribute(other, player:GetAttribute(what)) end -- two different guns: they trade places
		player:SetAttribute(what, pick)
	else
		return false
	end
	Loadouts.wear(player, true)
	return true
end

-- Picking a gun up off the counter puts it in your hands
function Loadouts.take(player: Player, gun: string)
	local root = body(player)
	if not root then return end
	local slot = (root:GetAttribute("Slot") :: number?) or 1
	if player:GetAttribute("Gun" .. (3 - slot)) == gun then
		root:SetAttribute("Slot", 3 - slot)
	else
		Loadouts.choose(player, "Gun" .. slot, gun)
	end
end
return Loadouts
