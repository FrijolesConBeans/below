--!strict
-- What each person carries in Heist, and the one way things get in and out of it. Shown to players through attributes on the Player.
local Storage = game:GetService("ReplicatedStorage")
local Arms = require(Storage.Arms)
local Loot = require(Storage.Loot)
local Bags = {}
export type Thing = { kind: string, n: number? }
type Bag = { list: { string }, slots: number, value: number, cards: { [string]: boolean }, count: { [string]: number }, pocket: { [string]: number }, vest: string, armor: number }
local bags: { [Player]: Bag } = {}

local function body(player: Player): BasePart? return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart? end
local function show(player: Player)
	local b = bags[player]
	local cards = {}
	if b then
		for _, c in Loot.cards do
			if b.cards[c] then table.insert(cards, c) end
		end
	end
	player:SetAttribute("Bag", if b then table.concat(b.list, ",") else nil)
	player:SetAttribute("Slots", if b then b.slots else nil)
	player:SetAttribute("Value", if b then b.value else nil)
	player:SetAttribute("Cards", if b then table.concat(cards, ",") else nil)
	player:SetAttribute("Vest", if b then math.ceil(b.armor) else nil)
	for _, k in { "bandage", "medkit", "lockpick" } do
		player:SetAttribute(k, if b then b.count[k] else nil)
	end
end

-- Nobody brings a gun to a heist: they're lying around
function Bags.begin(player: Player)
	bags[player] = { list = {}, slots = 0, value = 0, cards = {}, count = { bandage = 3, medkit = 1, lockpick = 0 }, pocket = {}, vest = "", armor = 0 }
	local root = body(player)
	if root then
		for slot = 1, 2 do
			root:SetAttribute("Gun" .. slot, nil)
			root:SetAttribute("Mag" .. slot, 0)
			root:SetAttribute("Spare" .. slot, 0)
		end
		root:SetAttribute("Slot", 1)
		root:SetAttribute("Heist", true)
		root:SetAttribute("Endless", false)
		root:SetAttribute("Perk", "")
		root:SetAttribute("ReloadAt", 0)
		root:SetAttribute("Health", 100)
	end
	show(player)
end
function Bags.clear(player: Player)
	bags[player] = nil
	if player.Parent then show(player) end
end
function Bags.value(player: Player): number return if bags[player] then bags[player].value else 0 end
function Bags.count(player: Player, what: string): number return if bags[player] then bags[player].count[what] or 0 else 0 end
function Bags.use(player: Player, what: string)
	local b = bags[player]
	if b and (b.count[what] or 0) > 0 then
		b.count[what] -= 1
		show(player)
	end
end
-- Can they open this lock with a card?
function Bags.opens(player: Player, lock: string): boolean
	local b = bags[player]
	if not b then return false end
	for c in b.cards do
		if Loot.ranks[c] >= (Loot.ranks[lock] or 99) then return true end
	end
	return false
end
-- What gets through the vest
function Bags.soak(player: Player, amount: number): number
	local b = bags[player]
	if not b or b.armor <= 0 then return amount end
	local take = math.min(b.armor, amount)
	b.armor -= take
	if b.armor <= 0 then b.vest = "" end
	show(player)
	return amount - take
end

local function feed(b: Bag, root: BasePart, kind: string, n: number): number
	local most, left = Loot.ammo[kind].most, n
	for slot = 1, 2 do
		local gun = root:GetAttribute("Gun" .. slot) :: string?
		if gun and Loot.feeds[gun] == kind then
			local have = (root:GetAttribute("Spare" .. slot) :: number?) or 0
			local take = math.min(left, most - have)
			root:SetAttribute("Spare" .. slot, have + take)
			left -= take
			return left
		end
	end
	local have = b.pocket[kind] or 0 -- no gun for it yet
	local take = math.min(left, most - have)
	b.pocket[kind] = have + take
	return left - take
end

-- Takes something in. nil: taken whole. A text: why not. A thing: what had to make way, or what was left over
function Bags.take(player: Player, thing: Thing): (boolean, string?, Thing?)
	local b, root = bags[player], body(player)
	if not b or not root then return false, nil, nil end
	local kind = thing.kind
	local v, vest, g = Loot.valuables[kind], Loot.vests[kind], Arms.guns[kind]
	local sort, name = kind:match("^(%a+):(%a+)$")
	local back: Thing? = nil
	if v then
		if b.slots + v.slots > Loot.bag then
			return false, `{v.name} takes {v.slots} {if v.slots == 1 then "slot" else "slots"} and you have {Loot.bag - b.slots} free. Open your bag to leave something behind`, nil
		end
		table.insert(b.list, kind)
		b.slots += v.slots
		b.value += v.value
	elseif sort == "card" and name then
		if b.cards[name] then return false, "You already have this card", nil end
		b.cards[name] = true
	elseif sort == "ammo" and name then
		local n = thing.n or Loot.ammo[name].box
		local left = feed(b, root, name, n)
		if left == n then return false, `You can't carry more {Loot.ammo[name].name:lower()}`, nil end
		if left > 0 then back = { kind = kind, n = left :: number? } end
	elseif vest then
		if b.armor >= (thing.n or vest.armor) then return false, "The one you have on is better", nil end
		if b.armor > 0 then back = { kind = b.vest, n = b.armor :: number? } end
		b.vest, b.armor = kind, thing.n or vest.armor
	elseif Loot.most[kind] then
		if b.count[kind] >= Loot.most[kind] then return false, `You can't carry more than {Loot.most[kind]}`, nil end
		b.count[kind] += 1
	elseif g then
		local slot = (root:GetAttribute("Slot") :: number?) or 1
		for i = 1, 2 do
			if root:GetAttribute("Gun" .. i) == kind then -- you have one: take its rounds
				if feed(b, root, Loot.feeds[kind], g.mag) == g.mag then return false, "You already have this gun", nil end
				show(player)
				return true, nil, nil
			end
		end
		if root:GetAttribute("Gun" .. slot) then slot = if root:GetAttribute("Gun" .. (3 - slot)) then slot else 3 - slot end
		local old = root:GetAttribute("Gun" .. slot) :: string?
		if old then
			back = { kind = old, n = (root:GetAttribute("Mag" .. slot) :: number?) or 0 }
			local f = Loot.feeds[old]
			b.pocket[f] = math.min(Loot.ammo[f].most, (b.pocket[f] or 0) + ((root:GetAttribute("Spare" .. slot) :: number?) or 0))
		end
		local f = Loot.feeds[kind]
		root:SetAttribute("Gun" .. slot, kind)
		root:SetAttribute("Mag" .. slot, thing.n or g.mag)
		root:SetAttribute("Spare" .. slot, b.pocket[f] or 0)
		b.pocket[f] = 0
		root:SetAttribute("Slot", slot)
		root:SetAttribute("ReloadAt", 0)
	else
		return false, nil, nil
	end
	show(player)
	return true, nil, back :: any
end

-- Leaves one valuable behind. The place in the bag comes from a player's device
function Bags.drop(player: Player, at: unknown): Thing?
	local b = bags[player]
	if not b or typeof(at) ~= "number" then return nil end
	local kind = b.list[at]
	if not kind then return nil end
	table.remove(b.list, at)
	b.slots -= Loot.valuables[kind].slots
	b.value -= Loot.valuables[kind].value
	show(player)
	return { kind = kind }
end
-- Everything, for the floor
function Bags.empty(player: Player): { Thing }
	local b, root, out = bags[player], body(player), {}
	if not b then return out end
	for _, k in b.list do
		table.insert(out, { kind = k })
	end
	for c in b.cards do
		table.insert(out, { kind = "card:" .. c })
	end
	for k, n in b.count do
		for _ = 1, n do
			table.insert(out, { kind = k })
		end
	end
	for slot = 1, 2 do
		local gun = root and root:GetAttribute("Gun" .. slot) :: string?
		if root and gun then table.insert(out, { kind = gun, n = (root:GetAttribute("Mag" .. slot) :: number?) or 0 }) end
	end
	Bags.clear(player)
	return out
end
return Bags
