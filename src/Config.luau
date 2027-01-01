--!strict
-- Every number for walking, health and rescue. Distances are studs (3.6 studs = 1 metre in the browser game), times are seconds.
local M = 3.6
return table.freeze({
	walk = 4.5 * M,
	sprint = 7 * M,
	crouch = 2.2 * M,
	crawl = 0.8 * M,
	sprintFor = 8,
	rest = 10,
	restAfter = 1,
	tired = 1.6, -- seconds: of sprint, to get it all back, before it comes back, needed to run again
	eye = { stand = 1.65 * M, crouch = 0.85 * M, down = 0.4 * M },
	hp = 100,
	healAfter = 5,
	heal = 14,
	bleed = 45,
	revive = 3,
	revived = 40,
	reach = 9,
	view = 75,
	light = { range = 94, angle = 66, bright = 2.6 },
	most = 8,
})
