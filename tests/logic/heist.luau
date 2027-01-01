local H = require("../harness")
local fs, serde = require("@lune/fs"), require("@lune/serde")
local Loot, Puzzles = H.file("src/Loot.luau"), H.file("src/Puzzles.luau")
local plan = serde.decode("json", fs.readFile("maps/source/hospital-plan.json"))
local function spots(list)
	local out = {}
	for i, s in list do
		out[i] = { at = H.v(s[1], s[2], s[3]), need = s[4], far = s[5], passage = s[6] == 1 }
	end
	return out
end
local function dice(seed)
	local n = seed * 7919 + 1
	return function()
		n = (n * 16807) % 2147483647
		return n / 2147483647
	end
end
local need = {}
for _, l in { plan.loot, plan.big } do
	for _, s in l do
		need[tostring(H.v(s[1], s[2], s[3]))] = s[4]
	end
end
local function each(n, f)
	for seed = 1, n do
		f(Loot.round(spots(plan.loot), spots(plan.big), dice(seed), seed % 8 + 1), seed)
	end
end
return {
	["all five cards, every round, and each can be reached with the ones below it"] = function()
		each(300, function(round, seed)
			local at = {}
			for _, l in round do
				local c = l.kind:match("^card:(.+)$")
				if c then
					assert(not at[c], `two {c} cards in round {seed}`)
					at[c] = need[tostring(l.at)]
				end
			end
			for rank, c in Loot.cards do
				assert(at[c], `no {c} card in round {seed}`)
				assert(at[c] < rank, `the {c} card in round {seed} is behind a rank {at[c]} door`)
			end
		end)
	end,
	["nothing lies on top of something else, and there is a lot of it"] = function()
		local least, most = 1e9, 0
		each(80, function(round, seed)
			local taken = {}
			for _, l in round do
				local k = tostring(l.at)
				assert(not taken[k], `{l.kind} and {taken[k]} in the same place in round {seed}`)
				taken[k] = l.kind
				assert(Loot.feeds[l.kind] or Loot.name(l.kind) ~= l.kind, "no name for " .. l.kind)
			end
			least, most = math.min(least, #round), math.max(most, #round)
		end)
		assert(least >= 290, `only {least} things`) -- the browser game lays out about a hundred
	end,
	["a pistol near the start, strong guns only behind red, rare things only behind black or blue"] = function()
		each(80, function(round, seed)
			local pistol = false
			for _, l in round do
				local n = need[tostring(l.at)]
				if l.kind == "pistol" and n == 0 and (l.at - H.v(table.unpack(plan.start))).Magnitude < 25 then pistol = true end
				if l.kind == "lmg" or l.kind == "drum" or l.kind == "double" or l.kind == "revolver" then assert(n == 4, `{l.kind} behind rank {n} in round {seed}`) end
				local v = Loot.valuables[l.kind]
				if v and v.rare then assert(n >= 3, `{l.kind} behind rank {n} in round {seed}`) end
			end
			assert(pistol, `no pistol near the start in round {seed}`)
		end)
	end,
	["nothing is too big for the bag"] = function()
		for k, v in Loot.valuables do
			assert(v.slots <= Loot.bag, k)
		end
	end,
	["enough computers for every size of group, none near the start, none twice"] = function()
		local list = {}
		for i, c in plan.computers do
			list[i] = { at = H.v(c[1], c[2], c[3]), need = 0, far = c[5], passage = false }
		end
		for people = 1, 8 do
			for seed = 1, 30 do
				local n, seen = math.min(12, Loot.need[people] + 3), {}
				local got = Loot.computers(list, dice(seed), n)
				assert(#got == n, `{#got} of {n}`)
				for _, i in got do
					assert(not seen[i] and list[i].far >= 30)
					seen[i] = true
				end
			end
		end
	end,
	["every puzzle has an answer, and a wrong one is refused"] = function()
		local kinds = {}
		for seed = 1, 240 do
			local p = Puzzles.make(seed)
			kinds[p.kind] = (kinds[p.kind] or 0) + 1
			local right
			if p.kind == "signal" or p.kind == "code" then
				right = p.target
			elseif p.kind == "memory" then
				right = p.sequence
			elseif p.kind == "firewall" then
				right = p.gaps
			elseif p.kind == "balance" then
				for a = 0, 10 do
					for b = 0, 10 do
						for c = 0, 10 do
							for d = 0, 10 do
								if not right and Puzzles.check(seed, { a, b, c, d }) then right = { a, b, c, d } end
							end
						end
						if right then break end
					end
					if right then break end
				end
			else -- turn each tile along the way until the power passes it
				local X = Puzzles.across
				local function go(i, turns, from, been)
					local x, y = (i - 1) % X, math.floor((i - 1) / X)
					been[i] = true
					for t = 0, 3 do
						turns[i] = t
						local s = Puzzles.turned(p.tiles[i], t)
						if bit32.band(s, from) == 0 then continue end
						if i == p.outRow * X + X and bit32.band(s, 2) ~= 0 then return true end
						for _, d in { { 1, 0, -1, 4 }, { 2, 1, 0, 8 }, { 4, 0, 1, 1 }, { 8, -1, 0, 2 } } do
							local nx, ny = x + d[2], y + d[3]
							local n = ny * X + nx + 1
							if bit32.band(s, d[1]) ~= 0 and nx >= 0 and nx < X and ny >= 0 and ny < Puzzles.down and not been[n] and go(n, turns, d[4], been) then return true end
						end
					end
					been[i] = nil
					return false
				end
				local turns = table.clone(p.turns)
				if go(p.inRow * X + 1, turns, 8, {}) then right = turns end
			end
			assert(right and Puzzles.check(seed, right), `{p.kind} {seed} can't be solved`)
			if p.kind == "circuit" then
				assert(not Puzzles.check(seed, p.turns))
			elseif p.kind ~= "memory" and p.kind ~= "firewall" and p.kind ~= "code" then
				assert(not Puzzles.check(seed, p.start))
			end
			for _, junk in { {}, { 0 }, { 0 / 0, 1, 2, 3 }, { "a", "b", "c", "d" }, { -1, 0, 0, 0 }, { 0.5, 1, 1, 1 } } do
				assert(not Puzzles.check(seed, junk), "took rubbish as an answer")
			end
			assert(not Puzzles.check(seed, nil) and not Puzzles.check(seed, 7))
		end
		for _, k in { "circuit", "signal", "memory", "code", "balance", "firewall" } do
			assert((kinds[k] or 0) >= 30, k)
		end
	end,
}
