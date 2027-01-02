--!strict
-- Every number for walking, health and rescue. Distances are studs (3.6 studs = 1 metre in the browser game), times are seconds.
local M = 3.6
return table.freeze({
	walk = 4.5 * M,
	sprint = 7 * M,
	crouch = 2.2 * M,
	crawl = 0.8 * M,
	sprintFor = 8, -- seconds of sprint
	rest = 10, -- seconds to get it all back
	restAfter = 1, -- before it starts coming back
	tired = 1.6, -- how much you need before you can run again
	aiming = 0.6, -- how much of your speed is left while aiming
	eye = { stand = 1.65 * M, crouch = 0.85 * M, down = 0.4 * M },
	hp = 100,
	healAfter = 5,
	heal = 14,
	bleed = 45,
	revive = 3,
	revived = 40,
	reach = 9,
	windAfter = 5, -- Second wind: how long you lie there before getting up by yourself
	windHealth = 60,
	view = 75,
	most = 12,
	monster = { walk = 5 * M, sprint = 8.2 * M, lunge = 13 * M, wind = 12, rest = 14, eye = 2.05 * M, every = 1.5, lungeFor = 0.5, lungeEvery = 12, darkEvery = 45, evolve = 20 }, -- somebody playing as the monster
})
