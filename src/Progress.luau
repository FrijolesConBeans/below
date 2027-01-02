--!strict
-- What a player keeps between heists: money, rank, and the guns and vests in their stash. Only the rules. src/server/Saves.luau does the saving.
local Progress = {}
export type Profile = {
	money: number,
	xp: number,
	stash: { [string]: number },
	bring: { string }, -- picked to go in next time. At most two different guns and a vest
	out: { string }, -- inside with them right now. Comes back only if they do
	escapes: number,
	deaths: number,
	best: number,
}
export type Result = { out: boolean, worth: number, haul: { string }, solved: number, team: number, seconds: number }

Progress.top = 25
Progress.most = 30 -- things in the stash. Anything more is sold for you
-- In the order the shop shows them
Progress.shop = {
	{ kind = "pistol", price = 1000, rank = 1 },
	{ kind = "compact", price = 2000, rank = 2 },
	{ kind = "smg", price = 2500, rank = 3 },
	{ kind = "revolver", price = 3000, rank = 5 },
	{ kind = "double", price = 4500, rank = 7 },
	{ kind = "rifle", price = 6000, rank = 10 },
	{ kind = "drum", price = 8000, rank = 14 },
	{ kind = "lmg", price = 10000, rank = 18 },
	{ kind = "vest1", price = 800, rank = 2, vest = true },
	{ kind = "vest2", price = 2000, rank = 6, vest = true },
	{ kind = "vest3", price = 4000, rank = 12, vest = true },
} :: { { kind: string, price: number, rank: number, vest: boolean? } }
local items: { [string]: { kind: string, price: number, rank: number, vest: boolean? } } = {}
for _, i in Progress.shop do
	items[i.kind] = i
end
Progress.items = items

-- How much it takes to get from this rank to the next
function Progress.step(rank: number): number return 250 + 80 * (rank - 1) end
-- Rank, how far into it, and how far it is to the next one
function Progress.rank(xp: number): (number, number, number)
	local rank, left = 1, xp
	while rank < Progress.top and left >= Progress.step(rank) do
		left -= Progress.step(rank)
		rank += 1
	end
	return rank, left, Progress.step(rank)
end
function Progress.sells(kind: string): number return math.floor(items[kind].price * 0.4) end
function Progress.unlocks(from: number, to: number): { string }
	local out = {}
	for _, i in Progress.shop do
		if i.rank > from and i.rank <= to then table.insert(out, i.kind) end
	end
	return out
end
-- Dying still moves you up a little, but running in to die doesn't
function Progress.earned(r: Result): number return r.solved * 50 + r.team * 25 + (if r.out then 150 + math.floor(r.worth / 25) else 0) + (if r.seconds >= 120 then 30 else 0) end

function Progress.fresh(): Profile return { money = 0, xp = 0, stash = {}, bring = {}, out = {}, escapes = 0, deaths = 0, best = 0 } end
-- Whatever was saved, made safe to use. Things that no longer exist are dropped
function Progress.clean(raw: any): Profile
	local p = Progress.fresh()
	if type(raw) ~= "table" then return p end
	local function whole(v: any): number return if type(v) == "number" and v == v and v > 0 then math.floor(math.min(v, 1e12)) else 0 end
	p.money, p.xp, p.escapes, p.deaths, p.best = whole(raw.money), whole(raw.xp), whole(raw.escapes), whole(raw.deaths), whole(raw.best)
	if type(raw.stash) == "table" then
		for k, n in raw.stash do
			if items[k] and whole(n) > 0 then p.stash[k] = whole(n) end
		end
	end
	for _, what in { "bring", "out" } do
		if type(raw[what]) ~= "table" then continue end
		for _, k in raw[what] do
			if items[k] then table.insert((p :: any)[what], k) end
		end
	end
	return p
end

local function size(p: Profile): number
	local n = 0
	for _, c in p.stash do
		n += c
	end
	return n
end
local function add(p: Profile, kind: string): boolean -- false: no room, so it was sold
	if size(p) >= Progress.most then
		p.money += Progress.sells(kind)
		return false
	end
	p.stash[kind] = (p.stash[kind] or 0) + 1
	return true
end
local function remove(p: Profile, kind: string)
	local n = (p.stash[kind] or 0) - 1
	p.stash[kind] = if n > 0 then n else nil :: any
	local i = table.find(p.bring, kind)
	if n <= 0 and i then table.remove(p.bring, i) end
end
function Progress.buy(p: Profile, kind: string): (boolean, string)
	local i = items[kind]
	if not i then return false, "" end
	if Progress.rank(p.xp) < i.rank then return false, `You need rank {i.rank}` end
	if p.money < i.price then return false, `You need ${i.price - p.money} more` end
	if size(p) >= Progress.most then return false, "Your stash is full. Sell something first" end
	p.money -= i.price
	p.stash[kind] = (p.stash[kind] or 0) + 1
	return true, ""
end
function Progress.sell(p: Profile, kind: string): boolean
	if not items[kind] or not p.stash[kind] then return false end
	remove(p, kind)
	p.money += Progress.sells(kind)
	return true
end
-- Picks something to go in with, or puts it back. A third gun takes the place of the first, a second vest of the other
function Progress.pick(p: Profile, kind: string): boolean
	local i = items[kind]
	if not i or not p.stash[kind] then return false end
	local at = table.find(p.bring, kind)
	if at then
		table.remove(p.bring, at)
		return true
	end
	local same: { number } = {}
	for n, k in p.bring do
		if items[k].vest == i.vest then table.insert(same, n) end
	end
	if #same >= (if i.vest then 1 else 2) then table.remove(p.bring, same[1]) end
	table.insert(p.bring, kind)
	return true
end
-- The round starts: what they picked leaves the stash
function Progress.pack(p: Profile): { string }
	local kit = table.clone(p.bring)
	for _, k in kit do
		remove(p, k)
		table.insert(p.out, k)
	end
	return kit
end
-- The server stopped in the middle of a round, which is nobody's fault
function Progress.giveBack(p: Profile)
	for _, k in p.out do
		add(p, k)
	end
	p.out = {}
end
-- The round ended for them. Returns what the results screen needs
function Progress.finish(p: Profile, r: Result): { rank: number, was: number, earned: number, sold: number, unlocked: { string } }
	local was = Progress.rank(p.xp)
	local earned, sold = Progress.earned(r), 0
	p.out = {}
	p.xp += earned
	if r.out then
		p.escapes += 1
		p.money += r.worth
		p.best = math.max(p.best, r.worth)
		for _, k in r.haul do
			if items[k] and not add(p, k) then
				sold += 1
			end
		end
	else
		p.deaths += 1
	end
	local rank = Progress.rank(p.xp)
	return { rank = rank, was = was, earned = earned, sold = sold, unlocked = Progress.unlocks(was, rank) }
end
-- Playing as the monster: paid for everyone they put on the floor. They brought nothing, so they lose nothing
function Progress.hunted(p: Profile, caught: number, seconds: number): { rank: number, was: number, earned: number, sold: number, unlocked: { string }, pay: number }
	local was = Progress.rank(p.xp)
	local earned, pay = caught * 60 + (if seconds >= 120 then 60 else 0), caught * 600
	p.xp += earned
	p.money += pay
	local rank = Progress.rank(p.xp)
	return { rank = rank, was = was, earned = earned, sold = 0, unlocked = Progress.unlocks(was, rank), pay = pay }
end
-- What they earned while their save was still loading goes on top of it
function Progress.merge(into: Profile, more: Profile)
	into.money += more.money
	into.xp += more.xp
	into.escapes += more.escapes
	into.deaths += more.deaths
	into.best = math.max(into.best, more.best)
	for k, n in more.stash do
		for _ = 1, n do
			add(into, k)
		end
	end
	for _, k in more.out do
		table.insert(into.out, k)
	end
end
return Progress
