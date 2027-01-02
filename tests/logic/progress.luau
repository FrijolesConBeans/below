local H = require("../harness")
local P = H.file("src/Progress.luau")
local Loot = H.file("src/Loot.luau")
local NOW = 1798866000 -- some day in January 2027
local function result(more)
	local r = { out = true, worth = 0, haul = {}, solved = 0, team = 3, seconds = 600, big = 0, rare = 0, picked = 0, helped = 0 }
	for k, v in more or {} do
		r[k] = v
	end
	return r
end
return {
	["a new player has nothing and can't buy anything"] = function()
		local p = P.fresh()
		for _, i in P.shop do
			assert(not P.buy(p, i.kind), i.kind)
		end
		assert(#P.pack(p) == 0 and p.money == 0 and P.rank(p.xp) == 1)
	end,
	["buying takes the money, needs the rank, and the gun goes in with you"] = function()
		local p = P.fresh()
		p.money = 20000
		assert(P.buy(p, "pistol") and p.money == 19000)
		local ok, why = P.buy(p, "lmg")
		assert(not ok and why:find("rank 18"))
		assert(P.pick(p, "pistol") and not P.pick(p, "lmg"), "picked something they don't have")
		local kit = P.pack(p)
		assert(#kit == 1 and kit[1] == "pistol" and not p.stash.pistol and #p.bring == 0 and p.out[1] == "pistol")
	end,
	["dying loses what you carried in and found, and keeps money, rank and the rest"] = function()
		local p = P.fresh()
		p.money, p.xp, p.stash = 500, 1000, { smg = 2, rifle = 1 }
		P.pick(p, "smg")
		P.pack(p)
		P.finish(p, result({ out = false, worth = 9000, haul = { "lmg" } }), NOW)
		assert(p.money == 500 and p.stash.smg == 1 and p.stash.rifle == 1 and not p.stash.lmg and #p.out == 0 and p.deaths == 1)
		assert(p.xp > 1000, "a lost round should still count a little")
	end,
	["escaping keeps the guns and turns loot into money"] = function()
		local p = P.fresh()
		p.stash = { smg = 1 }
		P.pick(p, "smg")
		P.pack(p)
		local r = P.finish(p, result({ worth = 6000, haul = { "smg", "lmg", "vest2" }, solved = 2 }), NOW)
		assert(p.best == 6000 and p.stash.smg == 1 and p.stash.lmg == 1 and p.stash.vest2 == 1 and #p.out == 0 and p.best == 6000)
		assert(r.earned >= 2 * 50 + 3 * 25 + 150 + 240 + 30 and r.rank >= 3 and r.was == 1)
		assert(table.find(r.unlocked, "compact"))
	end,
	["running in to die over and over earns nothing"] = function() assert(P.earned(result({ out = false, team = 0, seconds = 20 })) == 0) end,
	["if the server stops mid-round you get your gear back"] = function()
		local p = P.fresh()
		p.stash = { rifle = 1, vest1 = 1 }
		P.pick(p, "rifle")
		P.pick(p, "vest1")
		P.pack(p)
		assert(not next(p.stash))
		P.giveBack(P.clean(p))
		p = P.clean(p)
		P.giveBack(p)
		assert(p.stash.rifle == 1 and p.stash.vest1 == 1 and #p.out == 0)
	end,
	["at most two guns and one vest go in, and never the same one twice"] = function()
		local p = P.fresh()
		p.stash = { pistol = 3, smg = 1, rifle = 1, vest1 = 1, vest2 = 1 }
		for _, k in { "pistol", "smg", "vest1", "rifle", "vest2" } do
			P.pick(p, k)
		end
		table.sort(p.bring)
		assert(table.concat(p.bring, " ") == "rifle smg vest2", table.concat(p.bring, " "))
		P.pick(p, "smg")
		assert(not table.find(p.bring, "smg"), "picking again should put it back")
	end,
	["selling the last one also stops you from bringing it"] = function()
		local p = P.fresh()
		p.stash = { smg = 1 }
		P.pick(p, "smg")
		assert(P.sell(p, "smg") and p.money == 1000 and #p.bring == 0 and not p.stash.smg and not P.sell(p, "smg"))
	end,
	["a full stash sells what doesn't fit"] = function()
		local p = P.fresh()
		p.stash = { pistol = P.most }
		local r = P.finish(p, result({ haul = { "lmg" } }), NOW)
		assert(r.sold == 1 and p.money == 4000 and not p.stash.lmg)
	end,
	["the monster is paid for catches and keeps its stash"] = function()
		local p = P.fresh()
		p.stash = { smg = 1 }
		local r = P.hunted(p, 3, 500)
		assert(p.money == 1800 and r.pay == 1800 and p.xp == 240 and p.stash.smg == 1)
	end,
	["a broken or old save never breaks the game"] = function()
		for _, raw in { 5, "x", {}, { money = -5, xp = 0 / 0, stash = { nope = 2, smg = "a" }, bring = { 4, "gone" }, out = 3 } } do
			local p = P.clean(raw)
			assert(p.money == 0 and p.xp == 0 and not next(p.stash) and #p.bring == 0 and #p.out == 0)
		end
		assert(P.clean(nil).money == 0)
	end,
	["jobs: three a day and one a week, paid once, and new ones at midnight"] = function()
		local seen = {}
		for d = 0, 60 do
			local l = P.jobs(NOW + d * 86400)
			assert(#l == 4 and l[4].week and l[1].id ~= l[2].id and l[2].id ~= l[3].id and l[1].id ~= l[3].id)
			for _, j in l do
				seen[j.id] = true
			end
		end
		local n = 0
		for _ in seen do
			n += 1
		end
		assert(n == 10, `{n} different jobs in two months`)
		local p = P.fresh()
		local everything = result({ worth = 9000, solved = 5, big = 3, rare = 1, picked = 4, haul = { "smg", "rifle", "lmg" } })
		local done = {}
		for _ = 1, 3 do
			for _, j in P.finish(p, everything, NOW).jobs do
				assert(not done[j.id], "paid twice for " .. j.id)
				done[j.id] = true
			end
		end
		local today = P.jobs(NOW)
		for i = 1, 3 do
			assert(done[today[i].id], today[i].id .. " never finished")
		end
		local week = p.jobs.did[today[4].id]
		assert(week > 0)
		P.renew(p, NOW + 86400)
		assert(not p.jobs.did[today[1].id], "yesterday's jobs are still there")
		P.renew(p, NOW + 8 * 86400)
		assert(not next(p.jobs.did), "last week's job is still there")
	end,
	["a week starts on Monday, at midnight in Houston"] = function()
		local sunday = 1799042400 - 1 -- Sunday January 3 2027, a second before midnight there
		local _, a = P.day(sunday)
		local _, b = P.day(sunday + 1)
		local _, c = P.day(sunday + 6 * 86400)
		assert(b == a + 1 and c == b)
	end,
	["classes cost money once, level up with use, and every level is better"] = function()
		local p = P.fresh()
		assert(p.class == "lock" and not P.train(p, "medic"))
		p.money = 16000
		assert(P.train(p, "medic") and p.money == 1000 and P.train(p, "lock") and P.train(p, "medic") and p.money == 1000)
		local r = P.finish(p, result({ helped = 6 }), NOW)
		assert(r.level == 2 and p.classes.medic == 6 and p.classes.lock == 0)
		for _, c in P.classes do
			local was = P.skill(c.kind, 1)
			for l = 2, 5 do
				local s = P.skill(c.kind, l)
				assert(s.picks >= was.picks and s.keep >= was.keep and s.time >= was.time and s.hush <= was.hush and s.hush > 0)
				assert(s.heal <= was.heal and s.heal > 0.3 and s.raise >= was.raise and s.slots >= was.slots)
				assert(#P.about(c.kind, l) > 10)
				was = s
			end
		end
	end,
	["rank 25 is the top, and takes tens of good escapes, not hundreds"] = function()
		local p, n = P.fresh(), 0
		while P.rank(p.xp) < P.top do
			P.finish(p, result({ worth = 6000, solved = 2 }), NOW)
			n += 1
		end
		assert(n >= 30 and n <= 70, `{n} escapes`)
		assert(P.rank(1e9) == P.top)
	end,
	["everything in the shop exists in the game, and every gun has a size"] = function()
		for _, i in P.shop do
			assert(if i.vest then Loot.vests[i.kind] else Loot.guns[i.kind] and Loot.feeds[i.kind], i.kind)
		end
		for k in Loot.feeds do
			assert(P.items[k] and Loot.guns[k], k)
		end
		local g = Loot.guns
		assert(g.pistol == 1 and g.smg == 2 and g.compact == 2 and g.rifle == 3 and g.lmg == 4 and g.drum == 4)
	end,
}
