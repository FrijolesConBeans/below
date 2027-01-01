local H = require("../harness")
local function armed(one, two, endless)
	local w = H.world()
	local p = w.join("A")
	w.step(0.1)
	w.arm(p, one, two or "pistol", endless)
	w.step(0.5)
	return w, p
end
return {
	["every gun fires as fast as it says"] = function()
		for name, g in H.world().Arms.guns do
			if not g.auto then continue end
			local w, p = armed(name)
			p.keys.FireAction = true
			w.step(1)
			local want = math.min(g.mag, 1 / g.every)
			H.near(p.at.Shots, want, 1.6, name .. " shots in a second")
		end
	end,
	["a pistol fires once per pull"] = function()
		local w, p = armed("pistol")
		p.keys.FireAction = true
		w.step(1)
		assert(p.at.Shots == 1, p.at.Shots)
		p.keys.FireAction = false
		w.step(0.1)
		p.keys.FireAction = true
		w.step(0.1)
		assert(p.at.Shots == 2, p.at.Shots)
	end,
	["pulling the trigger on empty reloads, and rounds come out of what you carry"] = function()
		local w, p = armed("double")
		for _ = 1, 2 do
			p.keys.FireAction = true
			w.step(0.4)
			p.keys.FireAction = false
			w.step(0.1)
		end
		assert(p.at.Mag1 == 0, p.at.Mag1)
		p.keys.FireAction = true
		w.step(0.1)
		p.keys.FireAction = false
		assert(p.at.ReloadAt > 0, "no reload")
		w.step(2.2)
		assert(p.at.Mag1 == 0, "too fast")
		w.step(0.3)
		assert(p.at.Mag1 == 2 and p.at.Spare1 == 29, `{p.at.Mag1} {p.at.Spare1}`)
	end,
	["you can't shoot or reload with nothing left"] = function()
		local w, p = armed("smg")
		p.at.Mag1, p.at.Spare1 = 0, 0
		p.keys.FireAction = true
		w.step(3)
		assert((p.at.Shots or 0) == 0 and p.at.Mag1 == 0, "rounds from nowhere")
	end,
	["a part full magazine keeps its rounds"] = function()
		local f = H.world().Guns.fill
		local a, b = f(7, 100, 25, false)
		assert(a == 25 and b == 82)
		a, b = f(20, 2, 25, false)
		assert(a == 22 and b == 0)
		a, b = f(3, 0, 12, true)
		assert(a == 12 and b == 0)
	end,
	["the 1911 never runs out, and nothing does in the lobby"] = function()
		local w, p = armed("pistol")
		p.at.Mag1 = 0
		w.press(p, "ReloadAction")
		w.step(1.6)
		assert(p.at.Mag1 == 12, "1911 ran dry")
		w, p = armed("lmg", "pistol", true)
		p.at.Mag1 = 0
		w.press(p, "ReloadAction")
		w.step(5.2)
		assert(p.at.Mag1 == 75 and p.at.Spare1 == 150, "lobby used rounds up")
	end,
	["switching guns stops a reload and each gun keeps its own rounds"] = function()
		local w, p = armed("smg")
		p.keys.FireAction = true
		w.step(0.5)
		p.keys.FireAction = false
		local left = p.at.Mag1
		w.press(p, "ReloadAction")
		w.press(p, "SwapAction")
		w.step(3)
		assert(p.at.Slot == 2 and p.at.Mag2 == 12 and p.at.Mag1 == left, "mixed up")
	end,
	["no shooting while running, down, or in a menu"] = function()
		local w, p = armed("smg")
		p.keys.FireAction = true
		w.walk(p)
		p.keys.SprintAction = true
		w.step(1)
		assert((p.at.Shots or 0) < 2, "ran and shot")
		w, p = armed("smg")
		p.keys.look = p.humanoid.MoveDirection
		p.keys.FireAction = true
		w.step(1)
		assert((p.at.Shots or 0) == 0, "shot from a menu")
		w, p = armed("smg")
		w.Life.hurt(p, 500)
		w.step(0.1)
		p.keys.FireAction = true
		w.step(1)
		assert((p.at.Shots or 0) == 0, "shot while down")
	end,
	["a broken look from a cheater fires nothing"] = function()
		local w, p = armed("smg")
		p.keys.FireAction = true
		for _, v in { { 0 / 0, 0, 0 }, { 1e9, 0, 0 } } do
			p.keys.look = (p.humanoid.MoveDirection * 0) + H.v(v[1], v[2], v[3])
			w.step(0.3)
		end
		assert((p.at.Shots or 0) == 0, "fired")
	end,
	["a device and the server make the same hole"] = function()
		local A = H.world().Arms
		for _, name in A.order do
			local a, b = A.spread(H.v(0.6, 0, -0.8), A.guns[name], false, A.seed(1087179427, 7)), A.spread(H.v(0.6, 0, -0.8), A.guns[name], false, A.seed(1087179427, 7))
			assert(#a == A.guns[name].pellets)
			for i in a do
				assert((a[i] - b[i]).Magnitude == 0 and a[i]:Dot(H.v(0.6, 0, -0.8)) > 0.99, name)
			end
		end
	end,
	["damage falls with distance and never below the least"] = function()
		local A = H.world().Arms
		local g = A.guns.smg
		H.near(A.damage(g, 1), 3, 0.001, "close")
		H.near(A.damage(g, 9999), 3 * 0.45, 0.001, "far")
		assert(A.damage(g, 70) < 3 and A.damage(g, 70) > 1.35)
	end,
	["perks do what they say"] = function()
		local w, p = armed("lmg")
		p.at.Perk = "hands"
		p.at.Mag1 = 1
		w.press(p, "ReloadAction")
		w.step(5 * 0.55 + 0.1)
		assert(p.at.Mag1 == 75, "Quick hands")
		w, p = armed("smg")
		p.at.Perk = "feet"
		w.walk(p)
		w.step(0.1)
		H.near(p.humanoid.WalkSpeed, w.Config.walk * 1.14, 0.01, "Fast feet")
		w, p = armed("smg")
		p.at.Perk = "blood"
		w.Life.hurt(p, 1)
		w.step(30)
		H.near(p.at.Health, 150, 0, "Iron blood")
		w, p = armed("smg")
		p.at.Perk = "wind"
		w.Life.hurt(p, 500)
		w.step(w.Config.windAfter - 0.3)
		assert(p.at.Down, "up too soon")
		w.step(0.6)
		assert(not p.at.Down and p.at.Perk == "", "Second wind")
		w.Life.hurt(p, 500)
		w.step(7)
		assert(p.at.Down, "twice")
		w, p = armed("pistol")
		p.at.Perk = "trigger"
		w.press(p, "FireAction")
		H.near(w.Guns.shots[1].boost, 1.33, 0, "Heavy trigger")
	end,
	["aiming slows you and tightens the shots"] = function()
		local w, p = armed("rifle")
		p.keys.AimAction = true
		w.walk(p)
		w.step(0.2)
		assert(p.at.Aiming)
		H.near(p.humanoid.WalkSpeed, w.Config.walk * 0.6, 0.01, "speed")
		assert(w.Arms.guns.rifle.aim < w.Arms.guns.rifle.hip / 2)
	end,
}
