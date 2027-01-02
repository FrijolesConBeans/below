local H = require("../harness")
local function beast(w)
	local p = w.join("A")
	w.step(0.1)
	p.at.Monster = true
	return p
end
return {
	["it can't move while evolving, then walks and runs faster than a person"] = function()
		local w = H.world()
		local p = beast(w)
		p.at.EvolveUntil = w.now + 3
		w.walk(p)
		p.keys.SprintAction, p.keys.FireAction = true, true
		w.step(2.5)
		assert(p.humanoid.WalkSpeed == 0 and not p.at.Claws, "it got out early")
		w.step(1)
		H.near(p.humanoid.WalkSpeed, w.Config.monster.sprint, 0.01, "speed")
		assert(w.Config.monster.sprint > w.Config.sprint and w.Config.monster.walk > w.Config.walk)
		w.step(13)
		H.near(p.humanoid.WalkSpeed, w.Config.monster.walk, 0.01, "out of breath")
	end,
	["holding the claws swings again and again, not every frame"] = function()
		local w = H.world()
		local p = beast(w)
		p.keys.FireAction = true
		w.step(w.Config.monster.every * 3 + 0.2)
		assert(p.at.Claws == 4, `{p.at.Claws} swings`)
	end,
	["a leap is fast, short, and takes a while to come back; so does the dark"] = function()
		local w = H.world()
		local p = beast(w)
		w.walk(p)
		w.press(p, "AimAction")
		H.near(p.humanoid.WalkSpeed, w.Config.monster.lunge, 0.01, "leap")
		w.step(w.Config.monster.lungeFor + 0.1)
		H.near(p.humanoid.WalkSpeed, w.Config.monster.walk, 0.01, "after it")
		w.press(p, "AimAction")
		w.press(p, "LightAction")
		w.press(p, "LightAction")
		assert(p.at.Leaps == 1 and p.at.Darks == 1 and not p.at.Light)
		w.step(w.Config.monster.lungeEvery)
		w.press(p, "AimAction")
		assert(p.at.Leaps == 2)
	end,
	["it doesn't shoot, crouch or hold a light, and people don't get claws"] = function()
		local w = H.world()
		local p, q = beast(w), w.join("B")
		w.arm(p, "pistol", "smg", true)
		w.step(0.1)
		for _, k in { "FireAction", "CrouchAction" } do
			w.press(p, k)
			w.press(q, k)
		end
		assert(not p.at.Shots and not p.at.Crouch and q.at.Crouch and not q.at.Claws)
	end,
}
