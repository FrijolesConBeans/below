local H = require("../harness")
local T = H.file("src/Teams.luau")
local function dice(seed)
	local n = seed * 7919 + 1
	return function()
		n = (n * 16807) % 2147483647
		return n / 2147483647
	end
end
local function crowd(n, picks)
	local out = {}
	for i = 1, n do
		out[i] = { id = i, pick = picks and picks[i] }
	end
	return out
end
local function sizes(s)
	local count, l = {}, {}
	for _, t in s.team do
		count[t] = (count[t] or 0) + 1
	end
	for _, c in count do
		table.insert(l, c)
	end
	table.sort(l)
	return table.concat(l, " ")
end
return {
	["ten people is three teams of three and a monster"] = function()
		for seed = 1, 40 do
			local s = T.split(crowd(10), 1, dice(seed))
			assert(sizes(s) == "3 3 3" and #s.monsters == 1 and not next(s.infected), sizes(s))
		end
	end,
	["the one left over is somebody who didn't pick a team"] = function()
		for seed = 1, 40 do
			local s = T.split(crowd(10, { 1, 1, 1, 2, 2, 2, 3, 3, 3 }), 1, dice(seed))
			assert(s.monsters[1] == 10 and sizes(s) == "3 3 3" and s.team[1] == 1 and s.team[9] == 3)
		end
	end,
	["with nobody left over, anyone can turn, and only a picked team hears about it"] = function()
		local heard, silent = 0, 0
		for seed = 1, 200 do
			local s = T.split(crowd(12, { 1, 1, 1, 1, 2, 2 }), 1, dice(seed))
			assert(#s.monsters == 1 and sizes(s) == "3 4 4", sizes(s))
			local who = s.monsters[1]
			if who <= 6 then
				heard += 1
				assert(s.infected[who] == (if who <= 4 then 1 else 2))
			else
				silent += 1
				assert(not s.infected[who])
			end
		end
		assert(heard > 40 and silent > 40, `{heard} heard, {silent} not`)
	end,
	["friends who picked each other stay together, and every size adds up"] = function()
		for n = 1, 12 do
			for wanted = 1, 3 do
				for seed = 1, 30 do
					local r, picks = dice(seed), {}
					local full = { 0, 0, 0, 0 }
					for i = 1, n do
						local t = math.floor(r() * 6) + 1
						if t <= 4 and full[t] < 4 then
							full[t] += 1
							picks[i] = t
						end
					end
					local s = T.split(crowd(n, picks), wanted, r)
					local placed, count = 0, { 0, 0, 0, 0 }
					for id, t in s.team do
						placed += 1
						count[t] += 1
						assert(not picks[id] or picks[id] == t, "a friend was moved")
					end
					assert(placed + #s.monsters == n and #s.monsters + s.computers == wanted, `{n} people, {wanted} monsters`)
					assert(placed >= #s.monsters * 2, "too many monsters")
					for _, c in count do
						assert(c <= 4)
					end
				end
			end
		end
	end,
	["alone or with one friend the computer is the monster"] = function()
		for n = 1, 2 do
			local s = T.split(crowd(n), 1, dice(n))
			assert(#s.monsters == 0 and s.computers == 1 and sizes(s) == tostring(n))
		end
	end,
	["it isn't the same person twice in a row"] = function()
		local c = crowd(6)
		c[3].was = true
		for seed = 1, 60 do
			assert(T.split(c, 1, dice(seed)).monsters[1] ~= 3)
		end
	end,
	["votes: most wins, a tie goes to fewer, none is one"] = function() assert(T.vote({}) == 1 and T.vote({ 3, 3, 2 }) == 3 and T.vote({ 3, 2 }) == 2 and T.vote({ 9, 0 }) == 1) end,
	["scores go out and come back, most first"] = function()
		local l = T.read(T.write({ [1] = 200, [3] = 9000, [4] = 0 }))
		assert(#l == 3 and l[1].team == 3 and l[1].worth == 9000 and l[3].team == 4 and #T.read(nil) == 0)
	end,
}
