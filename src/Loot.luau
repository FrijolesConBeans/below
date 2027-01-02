--!strict
-- Everything you can carry in Heist, and where it lies at the start of a round. Values are the browser game's (shared/tuning.ts, shared/items.ts) plus Gus's bigger things.
local Loot = {}
export type Kind = { name: string, slots: number, value: number, big: boolean?, rare: boolean? }
export type Spot = { at: Vector3, need: number, far: number, passage: boolean } -- need: how many ranks of card it takes to get there, 0 to 5
export type Laid = { kind: string, at: Vector3 }

Loot.bag = 10 -- slots
Loot.most = { bandage = 5, medkit = 1, lockpick = 3 } :: { [string]: number }
Loot.cards = { "green", "yellow", "blue", "red", "black" } -- lowest to highest. A card opens its own doors and every lower one
Loot.ranks = { green = 1, yellow = 2, blue = 3, red = 4, black = 5 } :: { [string]: number }
Loot.tints = {
	green = Color3.fromRGB(79, 163, 90),
	yellow = Color3.fromRGB(210, 173, 60),
	blue = Color3.fromRGB(74, 127, 196),
	red = Color3.fromRGB(192, 70, 58),
	black = Color3.fromRGB(58, 58, 62),
} :: { [string]: Color3 }
Loot.valuables = {
	watch = { name = "Watch", slots = 1, value = 75 },
	phone = { name = "Phone", slots = 1, value = 120 },
	chain = { name = "Gold chain", slots = 1, value = 250 },
	ring = { name = "Diamond ring", slots = 1, value = 600 },
	laptop = { name = "Laptop", slots = 3, value = 850 },
	bar = { name = "Gold bar", slots = 2, value = 1000 },
	papers = { name = "Documents", slots = 2, value = 1500 },
	artifact = { name = "Rare artifact", slots = 4, value = 4500, rare = true },
	gem = { name = "Rare gem", slots = 1, value = 2500, rare = true },
	intel = { name = "Military intelligence", slots = 2, value = 3000, rare = true },
	tech = { name = "Experimental technology", slots = 4, value = 4500, rare = true },
	classified = { name = "Classified artifact", slots = 4, value = 7500, rare = true },
	-- Bigger things: worth more than one small thing, less for each slot, so what to leave behind is a real choice
	radio = { name = "Old radio", slots = 3, value = 420, big = true },
	typewriter = { name = "Typewriter", slots = 4, value = 650, big = true },
	projector = { name = "Film projector", slots = 4, value = 900, big = true },
	tv = { name = "Television", slots = 5, value = 1150, big = true },
	microscope = { name = "Microscope", slots = 4, value = 1400, big = true },
	cooler = { name = "Medical cooler", slots = 5, value = 1800, big = true },
	monitor = { name = "Heart monitor", slots = 6, value = 2100, big = true },
	painting = { name = "Painting", slots = 5, value = 2600, big = true },
	lockbox = { name = "Lockbox", slots = 6, value = 3300, big = true },
	bust = { name = "Bronze bust", slots = 6, value = 3800, big = true },
	clock = { name = "Grandfather clock", slots = 8, value = 5200, big = true },
	cash = { name = "Case of cash", slots = 5, value = 6000, big = true, rare = true },
} :: { [string]: Kind }
Loot.vests =
	{ vest1 = { name = "Light vest", armor = 15 }, vest2 = { name = "Vest", armor = 30 }, vest3 = { name = "Heavy vest", armor = 50 } } :: { [string]: { name: string, armor: number } }
Loot.ammo = {
	light = { name = "Pistol rounds", box = 24, most = 94 },
	magnum = { name = "Magnum rounds", box = 6, most = 31 },
	smg = { name = "SMG rounds", box = 40, most = 130 },
	shell = { name = "Shells", box = 6, most = 31 },
	rifle = { name = "Rifle rounds", box = 30, most = 150 },
} :: { [string]: { name: string, box: number, most: number } }
Loot.feeds = { pistol = "light", revolver = "magnum", compact = "smg", smg = "smg", double = "shell", rifle = "rifle", drum = "rifle", lmg = "rifle" } :: { [string]: string }

-- Room a gun takes in the bag. The two in your hands take none (Gus's sizes: LMG 4, assault 3, SMG 2, pistol 1)
Loot.guns = { pistol = 1, revolver = 1, compact = 2, smg = 2, double = 3, rifle = 3, drum = 4, lmg = 4 } :: { [string]: number }

local COMMON = { watch = 18, phone = 14, chain = 10, ring = 4, laptop = 5, bar = 2, papers = 2 }
local BULK = { "radio", "typewriter", "projector", "tv", "microscope", "cooler", "monitor", "painting", "lockbox", "bust", "clock", "cash" } -- cheapest first

function Loot.name(kind: string): string
	local v = Loot.valuables[kind]
	if v then return v.name end
	local a, b = kind:match("^(%a+):(%a+)$")
	if a == "card" and b then return b:sub(1, 1):upper() .. b:sub(2) .. " key card" end
	if a == "ammo" and b then return Loot.ammo[b].name end
	if Loot.vests[kind] then return Loot.vests[kind].name end
	return ({ bandage = "Bandage", medkit = "Medkit", lockpick = "Lockpick" } :: { [string]: string })[kind] or kind
end

function Loot.slots(kind: string): number return if Loot.valuables[kind] then Loot.valuables[kind].slots else Loot.guns[kind] or 0 end

function Loot.round(small: { Spot }, big: { Spot }, rnd: () -> number, humans: number): { Laid }
	local out: { Laid } = {}
	local free = table.clone(small)
	local function pick<T>(list: { T }): T return list[math.min(#list, math.floor(rnd() * #list) + 1)] end
	local function put(kind: string, s: Spot, from: { Spot })
		table.insert(out, { kind = kind, at = s.at })
		local i = table.find(from, s)
		if i then table.remove(from, i) end
	end
	local function where(list: { Spot }, ok: (Spot) -> boolean): { Spot }
		local l = {}
		for _, s in list do
			if ok(s) then table.insert(l, s) end
		end
		return l
	end
	local function farther(a: Spot, b: Spot): boolean return a.far < b.far end
	local function bag(weights: { [string]: number }): { string }
		local keys, l = {}, {}
		for k in weights do
			table.insert(keys, k)
		end
		table.sort(keys) -- the same round for the same seed
		for _, k in keys do
			for _ = 1, weights[k] do
				table.insert(l, k)
			end
		end
		return l
	end

	-- All five cards, every round. Lowest first, each where the ones below it already get you, and in the further half of that
	for rank, colour in Loot.cards do
		local ok = where(free, function(s) return s.need < rank and not s.passage end)
		table.sort(ok, farther)
		put("card:" .. colour, ok[math.floor(#ok / 2) + 1 + math.floor(rnd() * math.ceil(#ok / 2 - 1))], free)
	end

	-- Simple guns lie around, one pistol close to the start. The strong ones are in the armory, behind red
	local near = where(free, function(s) return s.need == 0 and s.far < 22 end)
	put("pistol", pick(if #near > 0 then near else free), free)
	local function plain(): { Spot }
		return where(free, function(s) return s.need == 0 end)
	end
	local loose = { "pistol", "pistol", "smg", "compact", pick({ "smg", "compact" }) }
	if humans >= 3 or rnd() < 0.5 then table.insert(loose, "rifle") end
	for _, g in loose do
		put(g, pick(plain()), free)
	end
	local function behind(rank: number, n: number, kinds: { string })
		for _ = 1, n do
			local ok = where(free, function(s) return s.need == rank end)
			if #ok == 0 then return end
			put(pick(kinds), pick(ok), free)
		end
	end
	local strong = { "revolver", "double", "rifle", "drum", "lmg" }
	behind(4, math.min(6, 3 + humans), strong)
	behind(4, 3, { "vest2", "vest3", "ammo:rifle", "ammo:shell" })
	behind(5, 4, { "artifact", "gem", "intel", "tech" })
	behind(3, 3 + math.ceil(humans / 2), { "medkit", "medkit", "bandage" })
	behind(2, 4, { "lockpick", "papers", "bar" })

	-- Three times as much lying around as in the browser game
	local things: { string } = {}
	local function add(n: number, kinds: { string })
		for _ = 1, n do
			table.insert(things, pick(kinds))
		end
	end
	add(38 + humans * 3, { "ammo:light", "ammo:light", "ammo:smg", "ammo:smg", "ammo:rifle", "ammo:shell", "ammo:magnum" })
	add(26 + humans * 3, { "bandage" })
	add(4 + humans, { "medkit" })
	add(7 + humans, { "lockpick" })
	add(3 + math.ceil(humans / 2), { "vest1", "vest1", "vest2" })
	add(105 + humans * 6, bag(COMMON))
	for _, k in things do
		if #free == 0 then break end
		put(k, pick(free), free)
	end

	-- Big things stand on the floor. The further in, and the better the door, the better the thing
	local room = table.clone(big)
	table.sort(room, function(a: Spot, b: Spot) return a.far + a.need * 30 < b.far + b.need * 30 end)
	local n, used = math.min(#room, 66 + humans * 9), {}
	for i = 1, n do
		local at = math.min(#room, math.floor((i - 1 + rnd()) / n * #room) + 1)
		while used[at] do
			at = at % #room + 1
		end
		used[at] = true
		local s = room[at]
		local k = math.clamp(math.floor((i / n) * #BULK + (rnd() - 0.5) * 7) + 1, 1, if s.need >= 3 then #BULK else #BULK - 1)
		if s.need >= 3 then k = math.max(k, 8) end
		table.insert(out, { kind = BULK[k], at = s.at })
	end
	return out
end

-- Any of these computers will do. Three more than needed, far from the start and from each other
Loot.need = { 3, 3, 4, 5, 7, 8, 9, 10, 10, 10, 10, 10 }
function Loot.screens(people: number): number return math.min(14, Loot.need[people] + 3) end
function Loot.computers(spots: { Spot }, rnd: () -> number, n: number): { number }
	local free: { number }, chosen: { number } = {}, {}
	for i, s in spots do
		if s.far >= 30 then table.insert(free, i) end
	end
	while #chosen < n and #free > 0 do
		local scored: { { i: number, best: number } } = {}
		for _, i in free do
			local best = 400
			for _, j in chosen do
				local d = spots[i].at - spots[j].at
				best = math.min(best, (Vector3.new(d.X, d.Y * 6, d.Z)).Magnitude)
			end
			local one: { i: number, best: number } = { i = i, best = best }
			table.insert(scored, one)
		end
		table.sort(scored, function(a: { i: number, best: number }, b: { i: number, best: number }) return if a.best == b.best then a.i < b.i else a.best > b.best end)
		local take = scored[math.floor(rnd() * (if #chosen == 0 then #scored else math.min(3, #scored))) + 1].i
		table.insert(chosen, take)
		table.remove(free, table.find(free, take) :: number)
	end
	return chosen
end
return Loot
