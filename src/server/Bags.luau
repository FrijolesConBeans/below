--!strict
-- What each person carries in Heist, and the one way things get in and out of it. Shown to players through attributes on the Player.
local Storage = game:GetService("ReplicatedStorage")
local Arms = require(Storage.Arms)
local Loot = require(Storage.Loot)
local Progress = require(Storage.Progress)
local Bags = {}
export type Thing = { kind: string, n: number? }
type Bag = {
	list: { Thing },
	slots: number,
	value: number,
	cards: { [string]: boolean },
	count: { [string]: number },
	pocket: { [string]: number },
	vest: string,
	armor: number,
	room: number,
	skill: Progress.Skill,
}
local bags: { [Player]: Bag } = {}

local function body(player: Player): BasePart? return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart? end
local function show(player: Player)
	local b = bags[player]
	local cards, kinds = {}, {}
	if b then
		for i, t in b.list do
			kinds[i] = t.kind
		end
		for _, c in Loot.cards do
			if b.cards[c] then table.insert(cards, c) end
		end
	end
	player:SetAttribute("Bag", if b then table.concat(kinds, ",") else nil)
	player:SetAttribute("Slots", if b then b.slots else nil)
	player:SetAttribute("Room", if b then b.room else nil)
	player:SetAttribute("Value", if b then b.value else nil)
	player:SetAttribute("Cards", if b then table.concat(cards, ",") else nil)
	player:SetAttribute("Vest", if b then math.ceil(b.armor) else nil)
	for _, k in { "bandage", "medkit", "lockpick" } do
		player:SetAttribute(k, if b then b.count[k] else nil)
	end
end

-- A gun into one of your hands, with whatever rounds for it you have on you
local function hold(b: Bag, root: BasePart, slot: number, kind: string, mag: number)
	local f = Loot.feeds[kind]
	root:SetAttribute("Gun" .. slot, kind)
	root:SetAttribute("Mag" .. slot, mag)
	root:SetAttribute("Spare" .. slot, b.pocket[f] or 0)
	b.pocket[f] = 0
	root:SetAttribute("Slot", slot)
	root:SetAttribute("ReloadAt", 0)
end
-- And out of it again. Its spare rounds stay on you
local function unhand(b: Bag, root: BasePart, slot: number): Thing?
	local old = root:GetAttribute("Gun" .. slot) :: string?
	if not old then return nil end
	local f = Loot.feeds[old]
	b.pocket[f] = math.min(Loot.ammo[f].most, (b.pocket[f] or 0) + ((root:GetAttribute("Spare" .. slot) :: number?) or 0))
	local thing: Thing = { kind = old, n = (root:GetAttribute("Mag" .. slot) :: number?) or 0 }
	root:SetAttribute("Gun" .. slot, nil)
	root:SetAttribute("Mag" .. slot, 0)
	root:SetAttribute("Spare" .. slot, 0)
	return thing
end

-- Empty hands
function Bags.bare(root: BasePart)
	for slot = 1, 2 do
		root:SetAttribute("Gun" .. slot, nil)
		root:SetAttribute("Mag" .. slot, 0)
		root:SetAttribute("Spare" .. slot, 0)
	end
	root:SetAttribute("Slot", 1)
	root:SetAttribute("Endless", false)
	root:SetAttribute("Perk", "")
	root:SetAttribute("ReloadAt", 0)
	root:SetAttribute("Health", 100)
end
-- kit: what they brought from their stash. Nothing: only bandages and a medkit, and every gun has to be found
function Bags.begin(player: Player, kit: { string }?, skill: Progress.Skill?)
	local able = skill or Progress.skill("", 1)
	local b: Bag = {
		list = {},
		slots = 0,
		value = 0,
		cards = {},
		count = { bandage = 3 + able.bandages, medkit = 1, lockpick = able.picks },
		pocket = {},
		vest = "",
		armor = 0,
		room = Loot.bag + able.slots,
		skill = able,
	}
	bags[player] = b
	local root = body(player)
	if root then
		Bags.bare(root)
		root:SetAttribute("Heist", true)
		root:SetAttribute("Pace", able.pace)
		local slot = 1
		for _, k in kit or {} do
			if Loot.vests[k] then
				b.vest, b.armor = k, Loot.vests[k].armor
			elseif slot <= 2 then
				local f = Loot.feeds[k]
				b.pocket[f] = (b.pocket[f] or 0) + Loot.ammo[f].box
				hold(b, root, slot, k, Arms.guns[k].mag)
				slot += 1
			end
		end
		root:SetAttribute("Slot", 1)
	end
	show(player)
end
-- How many big and how many rare things are in there
function Bags.prizes(player: Player): (number, number)
	local big, rare = 0, 0
	for _, t in if bags[player] then bags[player].list else {} do
		local v = Loot.valuables[t.kind]
		if v and v.big then
			big += 1
		end
		if v and v.rare then
			rare += 1
		end
	end
	return big, rare
end
-- Guns and the vest they have on them, for the stash
function Bags.haul(player: Player): { string }
	local b, root, out = bags[player], body(player), {}
	if not b then return out end
	for _, t in b.list do
		if Loot.guns[t.kind] then table.insert(out, t.kind) end
	end
	for slot = 1, 2 do
		local g = root and root:GetAttribute("Gun" .. slot) :: string?
		if g then table.insert(out, g) end
	end
	if b.armor > 0 then table.insert(out, b.vest) end
	return out
end
function Bags.clear(player: Player)
	bags[player] = nil
	if player.Parent then show(player) end
end
function Bags.skill(player: Player): Progress.Skill return if bags[player] then bags[player].skill else Progress.skill("", 1) end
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
		if b.slots + v.slots > b.room then
			return false, `{v.name} takes {v.slots} {if v.slots == 1 then "slot" else "slots"} and you have {b.room - b.slots} free. Open your bag to leave something behind`, nil
		end
		table.insert(b.list, { kind = kind })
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
		local held = root:GetAttribute("Gun1") == kind or root:GetAttribute("Gun2") == kind
		if root:GetAttribute("Gun" .. slot) and not root:GetAttribute("Gun" .. (3 - slot)) then slot = 3 - slot end
		if not held and not root:GetAttribute("Gun" .. slot) then
			hold(b, root, slot, kind, thing.n or g.mag)
		elseif b.slots + Loot.guns[kind] <= b.room then -- hands full: it goes in the bag
			table.insert(b.list, { kind = kind, n = thing.n or g.mag })
			b.slots += Loot.guns[kind]
		elseif held then -- no room for a second one, but its rounds are welcome
			if feed(b, root, Loot.feeds[kind], g.mag) == g.mag then
				return false, `{g.name} takes {Loot.guns[kind]} {if Loot.guns[kind] == 1 then "slot" else "slots"} and you have {b.room - b.slots} free`, nil
			end
		else -- no room: it trades places with the one in your hands
			back = unhand(b, root, slot)
			hold(b, root, slot, kind, thing.n or g.mag)
		end
	else
		return false, nil, nil
	end
	show(player)
	return true, nil, back :: any
end

-- Leaves one thing from the bag behind. The place in the bag comes from a player's device
function Bags.drop(player: Player, at: unknown): Thing?
	local b = bags[player]
	if not b or typeof(at) ~= "number" then return nil end
	local thing = b.list[at]
	if not thing then return nil end
	table.remove(b.list, at)
	b.slots -= Loot.slots(thing.kind)
	if Loot.valuables[thing.kind] then
		b.value -= Loot.valuables[thing.kind].value
	end
	show(player)
	return thing
end
-- Takes a gun out of the bag. What you were holding goes in. A text: why not
function Bags.hold(player: Player, at: unknown): string?
	local b, root = bags[player], body(player)
	if not b or not root or typeof(at) ~= "number" then return nil end
	local thing = b.list[at]
	if not thing or not Loot.guns[thing.kind] then return nil end
	if root:GetAttribute("Gun1") == thing.kind or root:GetAttribute("Gun2") == thing.kind then return "You already have one of these in your hands" end
	local slot = (root:GetAttribute("Slot") :: number?) or 1
	if root:GetAttribute("Gun" .. slot) and not root:GetAttribute("Gun" .. (3 - slot)) then slot = 3 - slot end
	local old = root:GetAttribute("Gun" .. slot) :: string?
	local after = b.slots - Loot.guns[thing.kind] + (if old then Loot.guns[old] else 0)
	if after > b.room then return "The one in your hands is too big for your bag" end
	local back = unhand(b, root, slot)
	hold(b, root, slot, thing.kind, thing.n or 0)
	if back then
		b.list[at] = back
	else
		table.remove(b.list, at)
	end
	b.slots = after
	show(player)
	return nil
end
-- Everything, for the floor
function Bags.empty(player: Player): { Thing }
	local b, root, out = bags[player], body(player), {}
	if not b then return out end
	for _, t in b.list do
		table.insert(out, t)
	end
	if b.armor > 0 then table.insert(out, { kind = b.vest, n = b.armor }) end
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
