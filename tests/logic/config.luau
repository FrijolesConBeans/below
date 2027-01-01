local C = require("../harness").world().Config
return {
	["speeds are in order"] = function() assert(C.crawl < C.crouch and C.crouch < C.walk and C.walk < C.sprint, "out of order") end,
	["numbers still match the browser game"] = function() -- studs are 3.6 to a metre; change both sides on purpose, never by accident
		for k, metres in { walk = 4.5, sprint = 7, crouch = 2.2, crawl = 0.8 } do
			assert(math.abs(C[k] / 3.6 - metres) < 1e-6, k)
		end
		assert(C.sprintFor == 8 and C.hp == 100 and C.bleed == 45 and C.revive == 3, "rules changed")
	end,
	["eyes fit under a door"] = function() assert(C.eye.down < C.eye.crouch and C.eye.crouch < C.eye.stand and C.eye.stand < 8, "eye heights") end,
}
