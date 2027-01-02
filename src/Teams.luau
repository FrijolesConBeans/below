--!strict
-- Who plays with whom in Heist, and who ends up as the monster. Gus's rules: pick a team of up to 4 or get put in one, keep the teams even, and
-- somebody left over is the monster. Nobody left over: anyone can be, and a team that picked each other hears that their friend was infected.
local Teams = {}
export type Person = { id: any, pick: number?, was: boolean? } -- was: the monster last time
export type Split = { team: { [any]: number }, monsters: { any }, infected: { [any]: number }, computers: number }

Teams.names = { "Red", "Blue", "Green", "Yellow" }
Teams.colors = { Color3.fromRGB(226, 96, 84), Color3.fromRGB(98, 160, 236), Color3.fromRGB(112, 200, 122), Color3.fromRGB(232, 196, 88) }
Teams.size = 4
Teams.monsters = 3

-- The most votes wins. A tie, or nobody voting, goes to fewer monsters
function Teams.vote(votes: { number }): number
	local best, most = 1, 0
	for n = 1, Teams.monsters do
		local count = 0
		for _, v in votes do
			if v == n then
				count += 1
			end
		end
		if count > most then
			best, most = n, count
		end
	end
	return best
end

function Teams.split(people: { Person }, wanted: number, rnd: () -> number): Split
	local out: Split = { team = {}, monsters = {}, infected = {}, computers = 0 }
	local n = #people
	local human = math.min(wanted, math.floor(n / 3)) -- at least two against every person who is a monster. The computer plays the rest
	out.computers = wanted - human
	local count = math.max(1, math.ceil((n - human) / Teams.size))
	local over = n > count * Teams.size or n % count > 0
	local left = table.clone(people)
	local function choose(ok: (Person) -> boolean): boolean
		local pool = {}
		for _, p in left do
			if ok(p) then table.insert(pool, p) end
		end
		if #pool == 0 then return false end
		local p = pool[math.min(#pool, math.floor(rnd() * #pool) + 1)]
		table.remove(left, table.find(left, p))
		table.insert(out.monsters, p.id)
		if p.pick then out.infected[p.id] = p.pick end
		return true
	end
	for _ = 1, human do
		local _ = (over and choose(function(p) return not p.pick and not p.was end))
			or (over and choose(function(p) return not p.pick end))
			or choose(function(p) return not p.was end)
			or choose(function() return true end)
	end

	local sizes: { [number]: number } = {}
	for _, p in left do
		if p.pick then
			out.team[p.id] = p.pick
			sizes[p.pick] = (sizes[p.pick] or 0) + 1
		end
	end
	local function open(): boolean -- starts the first team nobody is in yet
		for t = 1, #Teams.names do
			if not sizes[t] then
				sizes[t] = 0
				return true
			end
		end
		return false
	end
	local have = 0
	for _ in sizes do
		have += 1
	end
	for _ = have + 1, count do
		open()
	end
	for _, p in left do
		if p.pick then continue end
		local function smallest(): number?
			local best: number? = nil
			for t = 1, #Teams.names do
				if sizes[t] and sizes[t] < Teams.size and (not best or sizes[t] < sizes[best]) then best = t end
			end
			return best
		end
		local t = smallest()
		if not t and open() then t = smallest() end
		if t then
			out.team[p.id] = t
			sizes[t] += 1
		end
	end
	return out
end

-- "1:6200,3:0" and back. What each team has carried out
function Teams.write(scores: { [number]: number }): string
	local l = {}
	for t = 1, #Teams.names do
		if scores[t] then table.insert(l, `{t}:{scores[t]}`) end
	end
	return table.concat(l, ",")
end
function Teams.read(text: string?): { { team: number, worth: number } } -- most first
	local l: { { team: number, worth: number } } = {}
	for t, worth in (text or ""):gmatch("(%d+):(%d+)") do
		table.insert(l, { team = tonumber(t) :: number, worth = tonumber(worth) :: number })
	end
	table.sort(
		l,
		function(a: { team: number, worth: number }, b: { team: number, worth: number }): boolean return if a.worth == b.worth then a.team < b.team else a.worth > b.worth end
	)
	return l
end
return Teams
