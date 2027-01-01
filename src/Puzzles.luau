--!strict
-- The six computer puzzles. The same seed always makes the same one on both sides, so the server checks an answer without sending the solution.
-- From shared/puzzles.ts and shared/circuit.ts in the browser game.
local Puzzles = {}
Puzzles.across, Puzzles.down = 5, 4
Puzzles.names = {
	circuit = "Get the power across",
	signal = "Match the wave",
	memory = "Repeat the squares",
	code = "Stop the code",
	balance = "Balance the meters",
	firewall = "Get through the wall",
}
Puzzles.how = {
	circuit = "Turn the tiles until power runs from left to right",
	signal = "Change the three dials until your wave covers the other one",
	memory = "Watch the squares, then press them in the same order",
	code = "Stop each column on the number above it",
	balance = "Move the sliders until every meter is in its green part",
	firewall = "Move up and down to get through every gap",
}
export type Puzzle = {
	kind: string,
	tiles: { number },
	turns: { number },
	inRow: number,
	outRow: number,
	target: { number },
	start: { number },
	sequence: { number },
	columns: { { number } },
	links: { { number } },
	goal: { { number } },
	gaps: { number },
}
local KINDS = { "circuit", "signal", "memory", "code", "balance", "firewall" }

local function random(seed: number): () -> number
	local n = seed % 2147483646 + 1
	return function()
		n = (n * 16807) % 2147483647
		return n / 2147483647
	end
end
-- openings: up 1, right 2, down 4, left 8
function Puzzles.turned(shape: number, turns: number): number
	local s = shape
	for _ = 1, turns % 4 do
		s = bit32.band(bit32.bor(s * 2, math.floor(s / 8)), 15)
	end
	return s
end
local SIDES = { { 1, 0, -1, 4 }, { 2, 1, 0, 8 }, { 4, 0, 1, 1 }, { 8, -1, 0, 2 } }
function Puzzles.powered(p: Puzzle, turns: { number }): ({ boolean }, boolean)
	local X, Y = Puzzles.across, Puzzles.down
	local lit = table.create(X * Y, false)
	local function shape(i: number): number return Puzzles.turned(p.tiles[i], turns[i]) end
	local first = p.inRow * X + 1
	local todo = {}
	if bit32.band(shape(first), 8) ~= 0 then
		lit[first] = true
		table.insert(todo, first)
	end
	while #todo > 0 do
		local i = table.remove(todo) :: number
		local x, y, s = (i - 1) % X, math.floor((i - 1) / X), shape(i)
		for _, d in SIDES do
			local nx, ny = x + d[2], y + d[3]
			if bit32.band(s, d[1]) ~= 0 and nx >= 0 and nx < X and ny >= 0 and ny < Y then
				local n = ny * X + nx + 1
				if not lit[n] and bit32.band(shape(n), d[4]) ~= 0 then
					lit[n] = true
					table.insert(todo, n)
				end
			end
		end
	end
	local last = p.outRow * X + X
	return lit, lit[last] and bit32.band(shape(last), 2) ~= 0
end
function Puzzles.meters(links: { { number } }, sliders: { number }): { number }
	local out = {}
	for i, row in links do
		local sum = 0
		for j, l in row do
			sum += l * sliders[j]
		end
		out[i] = sum
	end
	return out
end
local function within(v: { number }, goal: { { number } }): boolean
	for i, x in v do
		if x < goal[i][1] or x > goal[i][2] then return false end
	end
	return true
end
-- Where a running column of numbers or the firewall's dot is after so many seconds. Shared, so both sides agree what was showing
Puzzles.tick = 0.42

function Puzzles.make(seed: number): Puzzle
	local rnd = random(seed)
	local function pick(n: number): number return math.min(n - 1, math.floor(rnd() * n)) end
	local p: Puzzle =
		{ kind = KINDS[seed % #KINDS + 1], tiles = {}, turns = {}, inRow = 0, outRow = 0, target = {}, start = {}, sequence = {}, columns = {}, links = {}, goal = {}, gaps = {} }
	if p.kind == "circuit" then
		local X, Y = Puzzles.across, Puzzles.down
		local path = table.create(X * Y, 0)
		p.inRow = pick(Y)
		local row, from = p.inRow, 8
		for c = 0, X - 1 do
			local goal = pick(Y)
			local way = math.sign(goal - row)
			while row ~= goal do
				path[row * X + c + 1] = from + (if way > 0 then 4 else 1)
				from = if way > 0 then 1 else 4
				row += way
			end
			path[row * X + c + 1] = from + 2
			from = 8
		end
		p.outRow = row
		for i, t in path do
			p.tiles[i] = if t == 0 then ({ 5, 3, 3, 7 })[pick(4) + 1] elseif t == 5 or t == 10 then 5 else 3
		end
		repeat
			for i = 1, #path do
				p.turns[i] = pick(4)
			end
			local _, done = Puzzles.powered(p, p.turns)
		until not done
	elseif p.kind == "signal" then
		p.target = { pick(12), 2 + pick(10), pick(12) }
		for i, v in p.target do
			p.start[i] = (v + 1 + pick(11)) % 12
		end
	elseif p.kind == "memory" then
		local n = 4 + pick(3)
		while #p.sequence < n do
			local s = pick(16)
			if s ~= p.sequence[#p.sequence] then table.insert(p.sequence, s) end
		end
	elseif p.kind == "code" then
		for c = 1, 4 do
			local l = { 0, 1, 2, 3, 4, 5, 6, 7 }
			for i = 8, 2, -1 do
				local j = pick(i) + 1
				l[i], l[j] = l[j], l[i]
			end
			p.columns[c], p.target[c] = l, l[2 + pick(7)]
		end
	elseif p.kind == "firewall" then
		p.gaps = { pick(8) }
		while #p.gaps < 8 do
			table.insert(p.gaps, math.clamp(p.gaps[#p.gaps] + pick(5) - 2, 0, 7))
		end
	else
		local real = {}
		for i = 1, 4 do
			p.links[i] = {}
			for j = 1, 4 do
				p.links[i][j] = if i == j then 2 elseif math.abs(i - j) == 1 then (if rnd() < 0.5 then -1 else 1) else 0
			end
			real[i] = pick(11)
		end
		for i, v in Puzzles.meters(p.links, real) do
			p.goal[i] = { v - 1, v + 1 }
		end
		repeat
			for i = 1, 4 do
				p.start[i] = pick(11)
			end
		until not within(Puzzles.meters(p.links, p.start), p.goal)
	end
	return p
end

-- answer comes from a player's device, so nothing about it is trusted
function Puzzles.check(seed: number, answer: unknown): boolean
	if typeof(answer) ~= "table" then return false end
	local p, a = Puzzles.make(seed), answer :: { number }
	local function whole(n: number, most: number): boolean
		if #a ~= n then return false end
		for i = 1, n do
			local v: unknown = a[i]
			if typeof(v) ~= "number" or v % 1 ~= 0 or v < 0 or v > most then return false end
		end
		return true
	end
	local function same(want: { number }): boolean
		for i, v in want do
			if a[i] ~= v then return false end
		end
		return true
	end
	if p.kind == "circuit" then
		if not whole(#p.tiles, 1e6) then return false end
		local _, done = Puzzles.powered(p, a)
		return done
	elseif p.kind == "signal" then
		return whole(3, 11) and same(p.target)
	elseif p.kind == "memory" then
		return whole(#p.sequence, 15) and same(p.sequence)
	elseif p.kind == "code" then
		return whole(4, 7) and same(p.target)
	elseif p.kind == "firewall" then
		return whole(#p.gaps, 7) and same(p.gaps)
	end
	return whole(4, 10) and within(Puzzles.meters(p.links, a), p.goal)
end
return Puzzles
