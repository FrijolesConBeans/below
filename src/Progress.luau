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
	class: string,
	classes: { [string]: number }, -- the ones they own, and how often they've used each
	jobs: { day: number, week: number, did: { [string]: number } }, -- how far along today's and this week's are. Done ones stay at the full number
}
-- big, rare: how many of those they carried out. picked: locks. helped: bandages, medkits and friends helped up
export type Result = {
	out: boolean,
	worth: number,
	haul: { string },
	solved: number,
	team: number,
	seconds: number,
	big: number,
	rare: number,
	picked: number,
	helped: number,
}
export type Job = { id: string, text: string, what: string, goal: number, pay: number, xp: number, week: boolean? }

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
-- ---- classes. Each gets better the more you do what it's for
Progress.classes = {
	{ kind = "lock", name = "Lockpicker", price = 0, by = "picking locks" },
	{ kind = "medic", name = "Medic", price = 15000, by = "healing and helping people up" },
	{ kind = "hacker", name = "Hacker", price = 25000, by = "fixing computers" },
	{ kind = "muscle", name = "Muscle", price = 40000, by = "getting big things out" },
} :: { { kind: string, name: string, price: number, by: string } }
Progress.grades = { 0, 5, 15, 35, 70 } -- how often, for levels 1 to 5
local classes: { [string]: { kind: string, name: string, price: number, by: string } } = {}
for _, c in Progress.classes do
	classes[c.kind] = c
end
function Progress.level(uses: number): number
	local l = 1
	for i, n in Progress.grades do
		if uses >= n then l = i end
	end
	return l
end
-- What a class does at a level. The game and the menu both read this, so they can't disagree
export type Skill = { picks: number, keep: number, quiet: number, time: number, hush: number, heal: number, bandages: number, raise: number, slots: number, pace: number }
function Progress.skill(kind: string, level: number): Skill
	local s: Skill = { picks = 0, keep = 0, quiet = 1, time = 0, hush = 1, heal = 1, bandages = 0, raise = 0, slots = 0, pace = 1 }
	if kind == "lock" then
		s.picks, s.keep, s.quiet = math.min(3, level), 0.12 * (level - 1), 0.5 -- keep: the chance a pick doesn't break
	elseif kind == "medic" then
		s.heal, s.bandages, s.raise = 0.85 - 0.1 * (level - 1), math.min(2, level), 10 + 8 * level
	elseif kind == "hacker" then
		s.time, s.hush = 8 + 4 * level, 0.6 - 0.1 * (level - 1)
	elseif kind == "muscle" then
		s.slots, s.pace = 2 + math.floor((level - 1) / 2), 0.94
	end
	return s
end
function Progress.about(kind: string, level: number): string
	local s = Progress.skill(kind, level)
	local function share(k: number): string return `{math.round(k * 100)}%` end
	if kind == "lock" then
		return `Starts with {s.picks} {if s.picks == 1 then "lockpick" else "lockpicks"}, quieter doors{if s.keep > 0 then `, {share(s.keep)} chance to keep the pick` else ""}`
	end
	if kind == "medic" then
		return `Heals {share(1 - s.heal)} faster, {s.bandages} more {if s.bandages == 1 then "bandage" else "bandages"}, friends get up with {s.raise} more health`
	end
	if kind == "hacker" then return `{s.time} more seconds on puzzles, mistakes are {share(1 - s.hush)} quieter` end
	return `{s.slots} more bag slots, a little slower`
end

-- ---- jobs. Everyone gets the same ones. They change at midnight in Houston
local DAILY: { Job } = {
	{ id = "out", text = "Get out of 2 heists", what = "out", goal = 2, pay = 1500, xp = 150 },
	{ id = "fix", text = "Fix 4 computers", what = "solved", goal = 4, pay = 1200, xp = 150 },
	{ id = "loot", text = "Carry out $8000 in loot", what = "worth", goal = 8000, pay = 1500, xp = 150 },
	{ id = "big", text = "Get 2 big things out", what = "big", goal = 2, pay = 1500, xp = 150 },
	{ id = "guns", text = "Get 3 guns out", what = "guns", goal = 3, pay = 1200, xp = 150 },
	{ id = "rare", text = "Get something rare out", what = "rare", goal = 1, pay = 2000, xp = 200 },
	{ id = "pick", text = "Pick 3 locks", what = "picked", goal = 3, pay = 1000, xp = 150 },
}
local WEEKLY: { Job } = {
	{ id = "wout", text = "This week: get out of 10 heists", what = "out", goal = 10, pay = 12000, xp = 800, week = true },
	{ id = "wloot", text = "This week: carry out $50000 in loot", what = "worth", goal = 50000, pay = 12000, xp = 800, week = true },
	{ id = "wfix", text = "This week: fix 25 computers", what = "solved", goal = 25, pay = 10000, xp = 800, week = true },
}
function Progress.day(now: number): (number, number) -- which day, and which week (they start on Monday)
	local day = math.floor((now - 6 * 3600) / 86400)
	return day, math.floor((day + 3) / 7)
end
function Progress.jobs(now: number): { Job }
	local day, week = Progress.day(now)
	local out, left, n = {}, table.clone(DAILY), (day * 7919 + 13) % 2147483647
	for _ = 1, 3 do
		n = (n * 48271 + 11) % 2147483647
		table.insert(out, table.remove(left, n % #left + 1) :: Job)
	end
	table.insert(out, WEEKLY[week % #WEEKLY + 1])
	return out
end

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

function Progress.fresh(): Profile
	return { money = 0, xp = 0, stash = {}, bring = {}, out = {}, escapes = 0, deaths = 0, best = 0, class = "lock", classes = { lock = 0 }, jobs = { day = 0, week = 0, did = {} } }
end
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
	if type(raw.classes) == "table" then
		for k, n in raw.classes do
			if classes[k] then p.classes[k] = whole(n) end
		end
	end
	if p.classes[raw.class] then p.class = raw.class end
	if type(raw.jobs) == "table" then
		p.jobs.day, p.jobs.week = whole(raw.jobs.day), whole(raw.jobs.week)
		if type(raw.jobs.did) == "table" then
			for k, n in raw.jobs.did do
				if type(k) == "string" and #k < 20 then p.jobs.did[k] = whole(n) end
			end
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
-- Takes up a class, and pays for it the first time
function Progress.train(p: Profile, kind: string): (boolean, string)
	local c = classes[kind]
	if not c then return false, "" end
	if not p.classes[kind] then
		if p.money < c.price then return false, `You need ${c.price - p.money} more` end
		p.money -= c.price
		p.classes[kind] = 0
	end
	p.class = kind
	return true, ""
end
-- New day, new jobs
function Progress.renew(p: Profile, now: number)
	local day, week = Progress.day(now)
	if p.jobs.day ~= day or p.jobs.week ~= week then
		for k in table.clone(p.jobs.did) do
			if p.jobs.week ~= week or k:sub(1, 1) ~= "w" then p.jobs.did[k] = nil end
		end
		p.jobs.day, p.jobs.week = day, week
	end
end
local function work(p: Profile, r: Result, now: number): { Job } -- the ones that were finished just now
	Progress.renew(p, now)
	local done = {}
	local guns = 0
	for _, k in r.haul do
		if items[k] and not items[k].vest then
			guns += 1
		end
	end
	local amount: { [string]: number } = { out = if r.out then 1 else 0, worth = r.worth, solved = r.solved, big = r.big, rare = r.rare, picked = r.picked, guns = guns }
	for _, j in Progress.jobs(now) do
		local was = p.jobs.did[j.id] or 0
		if was >= j.goal then continue end
		local is = math.min(j.goal, was + amount[j.what])
		p.jobs.did[j.id] = if is > 0 then is else nil :: any
		if is >= j.goal then
			p.money += j.pay
			p.xp += j.xp
			table.insert(done, j)
		end
	end
	return done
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
export type Sum = { rank: number, was: number, earned: number, sold: number, unlocked: { string }, jobs: { Job }, level: number? }
function Progress.finish(p: Profile, r: Result, now: number): Sum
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
	local jobs = work(p, r, now)
	for _, j in jobs do
		earned += j.xp
	end
	local uses: { [string]: number } = { lock = r.picked, medic = r.helped, hacker = r.solved, muscle = r.big }
	local before = Progress.level(p.classes[p.class])
	p.classes[p.class] += uses[p.class]
	local level = Progress.level(p.classes[p.class])
	local rank = Progress.rank(p.xp)
	return { rank = rank, was = was, earned = earned, sold = sold, unlocked = Progress.unlocks(was, rank), jobs = jobs, level = if level > before then level else nil }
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
	into.classes[into.class] += more.classes[more.class] or 0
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
