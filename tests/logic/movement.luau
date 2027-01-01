local H = require("../harness")
return {
	["walks at walking speed"] = function()
		local w = H.world()
		local p = w.join("A")
		w.walk(p)
		w.step(0.2)
		H.near(p.humanoid.WalkSpeed, w.Config.walk, 0.01, "speed")
	end,
	["sprint lasts as long as it should, then you are worn out"] = function()
		local w = H.world()
		local p = w.join("A")
		w.walk(p)
		p.keys.SprintAction = true
		w.step(w.Config.sprintFor - 0.2)
		assert(p.at.Sprinting, "stopped early")
		H.near(p.humanoid.WalkSpeed, w.Config.sprint, 0.01, "speed")
		w.step(0.4)
		assert(not p.at.Sprinting and p.at.Worn, "kept running")
		H.near(p.humanoid.WalkSpeed, w.Config.walk, 0.01, "speed when worn out")
	end,
	["holding the key can't beat being worn out"] = function()
		local w = H.world()
		local p = w.join("A")
		w.walk(p)
		p.keys.SprintAction = true
		w.step(w.Config.sprintFor + 0.2)
		w.step(w.Config.restAfter + 0.5)
		assert(not p.at.Sprinting, "ran again too soon")
		w.step(w.Config.tired * w.Config.rest / w.Config.sprintFor + 0.2)
		assert(p.at.Sprinting, "never got going again")
	end,
	["breath comes all the way back"] = function()
		local w = H.world()
		local p = w.join("A")
		w.walk(p)
		p.keys.SprintAction = true
		w.step(4)
		p.keys.SprintAction = false
		w.step(w.Config.restAfter + w.Config.rest)
		H.near(p.at.Breath, w.Config.sprintFor, 0.01, "breath")
	end,
	["can't sprint backwards or standing still"] = function()
		local w = H.world()
		local p = w.join("A")
		p.keys.SprintAction = true
		w.step(0.2)
		assert(not p.at.Sprinting, "standing")
		w.walk(p, -1)
		w.step(0.2)
		assert(not p.at.Sprinting, "backwards")
	end,
	["the run button stays on until you stop"] = function()
		local w = H.world()
		local p = w.join("A")
		w.walk(p)
		w.press(p, "SprintToggleAction")
		w.step(1)
		assert(p.at.Sprinting, "didn't latch")
		w.walk(p, 0)
		w.step(0.1)
		w.walk(p)
		w.step(0.1)
		assert(not p.at.Sprinting, "didn't let go")
	end,
	["crouch is a switch, and sprinting stands you up"] = function()
		local w = H.world()
		local p = w.join("A")
		w.walk(p)
		w.press(p, "CrouchAction")
		w.step(0.5)
		assert(p.at.Crouch, "not crouched")
		H.near(p.humanoid.WalkSpeed, w.Config.crouch, 0.01, "speed")
		p.keys.SprintAction = true
		w.step(0.1)
		assert(not p.at.Crouch and p.at.Sprinting, "still crouched")
	end,
	["holding a switch flips it only once"] = function()
		local w = H.world()
		local p = w.join("A")
		p.keys.LightAction = true
		w.step(1)
		assert(p.at.Light == true, "flickered")
	end,
	["a device and the server get the same answer"] = function()
		local function play(server)
			local w = H.world({ server = server })
			local p = w.join("A")
			w.walk(p)
			p.keys.SprintAction = true
			w.step(9.3)
			w.press(p, "CrouchAction")
			p.keys.SprintAction = false
			w.step(2)
			return `{p.at.Breath} {p.at.Crouch} {p.at.Worn} {p.humanoid.WalkSpeed}`
		end
		assert(play(true) == play(false), "they disagree, which players feel as snapping back")
	end,
}
