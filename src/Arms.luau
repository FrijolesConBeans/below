--!strict
-- Every gun, the perks and the eight men. Same numbers as shared/items.ts in the browser game, in studs.
local M = 3.6
export type Gun = {
	name: string,
	damage: number,
	pellets: number,
	mag: number,
	most: number, -- rounds you carry besides the magazine
	every: number, -- seconds between shots
	auto: boolean,
	reload: number,
	hip: number, -- spread, as a slope
	aim: number,
	near: number, -- full damage up to here, least damage from far on
	far: number,
	least: number,
	kick: number,
	zoom: number,
	muzzle: Vector3, -- from the grip, -Z is forward
	sight: number, -- how high the sights are above the grip
	front: number?, -- how far forward the other hand holds. Nothing: both hands on the grip
}
local function gun(
	name: string,
	damage: number,
	pellets: number,
	mag: number,
	most: number,
	every: number,
	auto: boolean,
	reload: number,
	spread: { number },
	range: { number },
	kick: number,
	zoom: number,
	at: { number }
): Gun
	return {
		name = name,
		damage = damage,
		pellets = pellets,
		mag = mag,
		most = most,
		every = every,
		auto = auto,
		reload = reload,
		hip = spread[1],
		aim = spread[2],
		near = range[1] * M,
		far = range[2] * M,
		least = range[3],
		kick = kick,
		zoom = zoom,
		muzzle = Vector3.new(0, at[2] * 0.01 * M, -at[1] * 0.01 * M),
		sight = at[3] * 0.01 * M,
		front = if at[4] then at[4] * 0.01 * M else nil,
	}
end
local guns: { [string]: Gun } = {
	pistol = gun("1911", 5, 1, 12, 94, 0.18, false, 1.4, { 0.03, 0.006 }, { 14, 40, 0.6 }, 0.018, 1.15, { 16.5, 2.8, 5.2 }),
	revolver = gun("Revolver", 15, 1, 6, 31, 0.5, false, 2.6, { 0.03, 0.004 }, { 20, 55, 0.65 }, 0.06, 1.25, { 22.6, 3.7, 6.1 }),
	compact = gun("Compact SMG", 3, 1, 20, 130, 0.065, true, 1.7, { 0.042, 0.02 }, { 8, 26, 0.4 }, 0.011, 1.15, { 37.9, 6.3, 12.2, 20 }),
	smg = gun("Submachine gun", 3, 1, 25, 130, 0.075, true, 2, { 0.05, 0.018 }, { 10, 30, 0.45 }, 0.01, 1.2, { 43, 6.4, 14.6, 23 }),
	double = gun("Double-barrel", 4, 8, 2, 31, 0.3, false, 2.3, { 0.095, 0.075 }, { 5, 16, 0.12 }, 0.1, 1.1, { 81, 6.2, 8.4, 28 }),
	rifle = gun("Battle rifle", 6, 1, 20, 150, 0.11, true, 2.2, { 0.045, 0.008 }, { 25, 70, 0.7 }, 0.017, 1.35, { 81.5, 7.9, 15.4, 31 }),
	drum = gun("Drum LMG", 5, 1, 50, 150, 0.09, true, 3.6, { 0.065, 0.013 }, { 22, 65, 0.65 }, 0.016, 1.3, { 70.6, 7.1, 16.8, 35 }),
	lmg = gun("Heavy LMG", 6, 1, 75, 150, 0.105, true, 5, { 0.08, 0.015 }, { 25, 70, 0.7 }, 0.019, 1.25, { 68.8, 9.5, 16, 44 }),
}
local Arms = {
	guns = guns,
	order = { "pistol", "revolver", "compact", "smg", "double", "rifle", "drum", "lmg" },
	endless = { pistol = true } :: { [string]: boolean }, -- never runs out of rounds
	perks = {
		blood = { name = "Iron blood", what = "Half as much health again" },
		hands = { name = "Quick hands", what = "Reload much faster" },
		feet = { name = "Fast feet", what = "Walk and run faster" },
		wind = { name = "Second wind", what = "Get yourself up once" },
		trigger = { name = "Heavy trigger", what = "Every shot hits a third harder" },
	} :: { [string]: { name: string, what: string } },
	perkOrder = { "blood", "hands", "feet", "wind", "trigger" },
	boost = { blood = 1.5, hands = 0.55, feet = 1.14, trigger = 1.33 },
	men = { "Worker", "Casual_2", "Casual_Hoodie", "Swat", "Adventurer", "Punk", "Suit", "Farmer" },
	menNames = { Worker = "Worker", Casual_2 = "Casual", Casual_Hoodie = "Hoodie", Swat = "Armor", Adventurer = "Explorer", Punk = "Punk", Suit = "Suit", Farmer = "Farmer" } :: { [string]: string },
	headshot = 1.25,
	team = 0.5, -- how much of a hit a friend takes
}

-- Where each pellet of a shot goes. Both sides work it out from the same seed, so the hole you see is the hole you made.
function Arms.spread(look: Vector3, g: Gun, aiming: boolean, seed: number): { Vector3 }
	local out, r = {}, Random.new(seed)
	local frame = CFrame.lookAlong(Vector3.zero, look)
	for i = 1, g.pellets do
		local off, turn = (if aiming then g.aim else g.hip) * math.sqrt(r:NextNumber()), r:NextNumber() * math.pi * 2
		out[i] = (frame * Vector3.new(math.cos(turn) * off, math.sin(turn) * off, -1)).Unit
	end
	return out
end
function Arms.damage(g: Gun, distance: number): number return g.damage * (1 - (1 - g.least) * math.clamp((distance - g.near) / (g.far - g.near), 0, 1)) end
function Arms.range(g: Gun): number return math.min(130 * M, g.far * 2) end
function Arms.seed(userId: number, shot: number): number return (userId % 100000) * 10000 + shot % 10000 end
return Arms
