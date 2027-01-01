--!strict
-- The computer-played monster in Heist. It only knows what a player could: what it sees, what it hears, and where the computers are.
-- Once in a while it also gets a rough idea which part of the building is busy, so a huge map never leaves it lost.
-- From shared/bot.ts in the browser game. Distances are studs.
local PathfindingService = game:GetService("PathfindingService")
local M = 3.6
local Hunter = {}
Hunter.__index = Hunter

export type Person = { id: any, pos: Vector3, yaw: number, speed: number, velocity: Vector3, hidden: number?, down: boolean, crouch: boolean, light: boolean, busy: boolean } -- pos: their feet
export type DoorWay = { at: Vector3, shut: boolean, locked: boolean }
export type World = {
	solid: { Instance }, -- what stops it
	sight: { Instance }, -- what blocks a view
	points: { Vector3 }, -- places on the floor it can wander to
	computers: () -> { Vector3 }, -- standing spots in front of the ones that still need doing
	hides: { { at: Vector3, face: Vector3 } },
	doors: () -> { DoorWay },
	generators: { exits: Vector3, vault: Vector3 },
	open: (string) -> boolean, -- "exits" or "vault"
	people: () -> { Person },
	hurt: (any, number) -> (),
	drag: (number) -> boolean, -- opens a locker. true: somebody was in it
	swing: (number, string) -> (), -- opens or breaks a door
	wreck: (string) -> (), -- a generator has been broken
	dark: (Vector3) -> (),
}

Hunter.styles = {
	stalker = { forget = 1.3, burst = 1, search = 1, follow = 14, post = 0, guess = 0.4 }, -- trails someone who hasn't noticed before it strikes
	ambusher = { forget = 0.9, burst = 1, search = 0.8, follow = 0, post = 24, guess = 1 }, -- waits in the dark by a computer
	chaser = { forget = 2.4, burst = 1.5, search = 0.7, follow = 0, post = 0, guess = 0.6 },
	prowler = { forget = 1.2, burst = 1, search = 1.7, follow = 0, post = 0, guess = 0.5 }, -- goes through rooms and lockers
}
Hunter.levels = {
	easy = { hit = 0.65, see = 0.7, react = 0.85, after = 4.2, start = 60, burst = 0.8, breather = 1.35, wits = 0.12, rest = 75, district = 150, forget = 0.65, search = 0.7 },
	normal = { hit = 0.9, see = 1, react = 0.5, after = 3.8, start = 45, burst = 1, breather = 1, wits = 0.4, rest = 50, district = 100, forget = 0.9, search = 1 },
	hard = { hit = 1.2, see = 1.25, react = 0.3, after = 1.9, start = 30, burst = 1.35, breather = 0.75, wits = 0.8, rest = 24, district = 70, forget = 1.2, search = 1.3 },
}
local WALK, RUN, HIT, LUNGE = 5 * M, 8.2 * M, 35, 40
local REACH, SEE, CONE = 2.2 * M, 17 * M, 0.35
local STEP = 0.1 -- seconds between thoughts

local function flat(a: Vector3, b: Vector3): number return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude end
local function looks(yaw: number): Vector3 return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)) end

function Hunter.new(world: World, at: Vector3, level: string, style: string?, seed: number?)
	local rnd = Random.new(seed or os.clock() * 1000)
	local names = { "stalker", "ambusher", "chaser", "prowler" }
	local wit = (Hunter.levels :: any)[level] or Hunter.levels.normal
	local solid, sight = RaycastParams.new(), RaycastParams.new()
	solid.FilterType, solid.FilterDescendantsInstances, solid.RespectCanCollide = Enum.RaycastFilterType.Include, world.solid, true
	sight.FilterType, sight.FilterDescendantsInstances = Enum.RaycastFilterType.Include, world.sight
	local self = {
		world = world,
		rnd = rnd,
		wit = wit,
		style = style or names[rnd:NextInteger(1, #names)],
		how = nil :: any,
		solid = solid,
		sight = sight,
		pos = at,
		yaw = 0,
		speed = 0,
		room = 12,
		asleep = wit.start,
		stun = 0,
		hit = 0, -- counts up, for the animation
		leapt = 0,
		cry = "",
		cries = 0,
		clock = 0,
		path = {} :: { Vector3 },
		goal = nil :: Vector3?,
		looking = false, -- a route is being worked out
		missed = 0,
		clue = nil :: Vector3?,
		sure = 0,
		area = nil :: Vector3?,
		roam = 0,
		seen = 0,
		lost = 99,
		prey = nil :: any,
		target = nil :: Person?,
		chase = false,
		trailing = false,
		run = Vector3.zero,
		check = 0,
		opened = 0,
		habit = 0,
		searches = 0,
		trail = 0,
		patience = 0,
		angry = 0,
		post = 0,
		rest = 0,
		wind = 2.6,
		gloat = 0,
		wait = 0,
		lungeWait = 6,
		leap = 0,
		leapHit = false,
		blow = 0, -- a swing on its way
		pause = 0,
		look = 0,
		wreck = nil :: string?,
		work = 0,
		door = 0,
		push = 0,
		stuck = 0,
		was = at,
		cover = -9,
		sore = 0,
		gunman = nil :: Vector3?,
		dark = 30,
		activity = {} :: { Vector3 },
	}
	self.how = (Hunter.styles :: any)[self.style]
	return setmetatable(self, Hunter)
end
export type Hunter = typeof(Hunter.new(nil :: any, Vector3.zero, "normal"))

function Hunter.say(self: Hunter, what: string)
	self.cry = what
	self.cries += 1
end
function Hunter.clear(self: Hunter, a: Vector3, b: Vector3): boolean return workspace:Raycast(a, b - a, self.sight) == nil end
function Hunter.eye(self: Hunter): Vector3 return self.pos + Vector3.yAxis * math.min(7.4, self.room - 1) end

function Hunter.canSee(self: Hunter, q: Person): boolean
	if q.hidden then return false end
	local d = flat(self.pos, q.pos)
	local range = SEE * self.wit.see * (if q.light then 1 elseif q.crouch then 0.4 else 0.7)
	if d > range or math.abs(q.pos.Y - self.pos.Y) > 14 then return false end
	if d > 3 * M and (q.pos - self.pos).Unit:Dot(looks(self.yaw)) < CONE then return false end
	return self:clear(self:eye(), q.pos + Vector3.yAxis * (if q.down then 1.4 elseif q.crouch then 2.6 else 5))
end

-- strength: 0 faint to 1 right beside it. The further off, the vaguer
function Hunter.hear(self: Hunter, at: Vector3, radius: number)
	table.insert(self.activity, at)
	if #self.activity > 30 then table.remove(self.activity, 1) end
	local d = (at - self.pos).Magnitude
	if d >= radius or self.asleep > 0 then return end
	local strength = 1 - d / radius
	local sure = 4 + 6 * strength
	if (self.rest > 0 and strength < 0.55) or self.lost <= 1 or sure < self.sure * 0.8 then return end
	local vague = (1.5 + 6 * (1 - strength)) * M
	self.post, self.wreck, self.sure = 0, nil, sure
	self.clue = at + Vector3.new((self.rnd:NextNumber() - 0.5) * vague, 0, (self.rnd:NextNumber() - 0.5) * vague)
	self:go(self.clue :: Vector3)
end
function Hunter.shot(self: Hunter, amount: number, from: Vector3)
	self.sore += amount
	self.angry, self.trail, self.gunman = 8, 99, from
	self.asleep = 0
	self:hear(from, 1e4)
	if self.sore > 14 and self.cover < -6 and flat(self.pos, from) > 16 and self.wit.wits > 0.2 then
		-- Enough lead in it, and the gun isn't right in front: get out of the line of fire and come round
		local best: Vector3?, score = nil, math.huge
		for _ = 1, 40 do
			local q = self.world.points[self.rnd:NextInteger(1, #self.world.points)]
			local d = flat(q, self.pos)
			if d < 10 or d > 60 or math.abs(q.Y - self.pos.Y) > 5 or self:clear(from + Vector3.yAxis * 5, q + Vector3.yAxis * 5) then continue end
			local s = d + math.max(0, 32 - flat(q, from)) * 2
			if s < score then
				best, score = q, s
			end
		end
		self.sore = 0
		if best then
			self.cover, self.check, self.wreck = 4, 0, nil
			self:go(best)
			self:say("growl")
		end
	end
end
function Hunter.stunned(self: Hunter, seconds: number)
	self.stun, self.leap, self.blow = seconds, 0, 0
end
function Hunter.learn(self: Hunter)
	self.habit += 1
end

function Hunter.go(self: Hunter, to: Vector3)
	self.goal = to
	self.path = {}
	if self.looking then return end -- the one being worked out now is checked against the goal when it's done
	self.looking = true
	task.spawn(function()
		local path = PathfindingService:CreatePath({ AgentRadius = 1.6, AgentHeight = 6, AgentCanJump = false, WaypointSpacing = 7, Costs = { Locked = 14, Shut = 3 } })
		local ok = pcall(path.ComputeAsync, path, self.pos + Vector3.yAxis * 1.5, to + Vector3.yAxis * 1.5)
		self.looking = false
		if self.goal and flat(self.goal, to) > 1 then return self:go(self.goal) end -- it changed its mind meanwhile
		if ok and path.Status == Enum.PathStatus.Success then
			local way = {}
			for i, p in path:GetWaypoints() do
				if i > 1 then table.insert(way, p.Position) end
			end
			self.path, self.missed = way, 0
			return
		end
		-- No way to that exact spot: the nearest place it can stand
		self.missed += 1
		if self.missed > 3 or not self.goal then
			self.goal, self.clue, self.sure, self.missed, self.check, self.wreck = nil, nil, 0, 0, 0, nil
			return
		end
		local near, far = nil, math.huge
		for _, q in self.world.points do
			local d = (q - to).Magnitude * (1 + self.missed * 0.2 * self.rnd:NextNumber())
			if d < far and d > 0.5 then
				near, far = q, d
			end
		end
		if near then self:go(near) end
	end)
end

-- Sometimes a hiding place near where the trail went cold gets opened. The more people have hidden from it, the more it looks
function Hunter.consider(self: Hunter)
	local at = self.clue
	if not at or self.check > 0 then return end
	local near, close = (6 + math.min(5, self.habit * 1.5)) * M, {}
	for i, h in self.world.hides do
		if i ~= self.opened and flat(h.at, at) < near and math.abs(h.at.Y - at.Y) < 7 then table.insert(close, i) end
	end
	if #close > 0 and self.rnd:NextNumber() < math.min(0.97, 0.5 * self.how.search * self.wit.search + self.habit * 0.16) then
		self.check = close[self.rnd:NextInteger(1, #close)]
	end
end

-- Somewhere to wander when there is nothing to go on
function Hunter.patrol(self: Hunter): Vector3
	local w = self.world
	self.wreck = nil
	for _, what in { "exits", "vault" } do
		if w.open(what) and self.rnd:NextNumber() < 0.4 then
			self.wreck = what
			return (w.generators :: any)[what]
		end
	end
	local undone, area = w.computers(), self.area or self.pos
	if #undone > 0 and self.rnd:NextNumber() < (if self.how.post > 0 then 0.75 else 0.4) then
		self.post = self.how.post * (0.6 + self.rnd:NextNumber() * 0.8)
		table.sort(undone, function(a: Vector3, b: Vector3) return (a - area).Magnitude < (b - area).Magnitude end)
		return undone[self.rnd:NextInteger(1, math.min(3, #undone))]
	end
	local best = w.points[self.rnd:NextInteger(1, #w.points)]
	for _ = 1, 40 do
		if (best - area).Magnitude < 14 * M then break end
		local q = w.points[self.rnd:NextInteger(1, #w.points)]
		if (q - area).Magnitude < (best - area).Magnitude then best = q end
	end
	return best
end

-- Ten times a second: what it notices and what it decides
function Hunter.think(self: Hunter)
	local w, rnd = self.world, self.rnd
	local people = w.people()
	self.roam -= STEP
	if self.roam <= 0 then -- where the noise has been lately. In a silent building, roughly where one of them is
		local at: Vector3? = nil
		if #self.activity > 0 then
			at = self.activity[rnd:NextInteger(1, #self.activity)]
		elseif #people > 0 then
			at = people[rnd:NextInteger(1, #people)].pos
		end
		if at then
			local cell = 16 * M
			self.area = Vector3.new((math.floor(at.X / cell) + 0.5) * cell, at.Y, (math.floor(at.Z / cell) + 0.5) * cell)
		end
		table.clear(self.activity)
		self.roam = self.wit.district
	end

	-- Eyes: standing people first, then anyone on the floor. Someone alone is worth a longer walk
	local prey: Person?, far = nil, math.huge
	for _, q in people do
		local d = flat(self.pos, q.pos) + (if q.down then 360 else 0) - (if q.id == self.prey then 11 else 0)
		for _, o in people do
			if o ~= q and not o.down and flat(o.pos, q.pos) < 8 * M then
				d += 9 * M
			end
		end
		if d < far and self:canSee(q) then
			prey, far = q, d
		end
	end
	local had = self.lost == 0
	self.target = prey
	self.seen = if prey then self.seen + STEP else 0
	self.lost = if prey then 0 else self.lost + STEP
	self.sure -= STEP
	if prey then
		if prey.id ~= self.prey then
			self.trail, self.patience = 0, self.how.follow * (0.6 + rnd:NextNumber() * 0.8)
			self:say("snarl")
		end
		self.prey, self.clue, self.sure = prey.id, prey.pos, 3.5 * self.how.forget * self.wit.forget
		self.check, self.post, self.searches, self.run, self.rest = 0, 0, 0, prey.velocity, 0
	else
		self.rest -= STEP
		if self.lost >= 6 and self.lost - STEP < 6 and self.prey and self.check == 0 then
			-- Lost them for good: it goes and prowls another part of the building for a while
			self.rest = self.wit.rest * (0.7 + rnd:NextNumber() * 0.6)
			self.prey, self.sure, self.clue, self.goal = nil, 0, nil, nil
			local best = w.points[1]
			for _ = 1, 12 do
				local q = w.points[rnd:NextInteger(1, #w.points)]
				if math.abs((q - self.pos).Magnitude - 45 * M) < math.abs((best - self.pos).Magnitude - 45 * M) then best = q end
			end
			self.area, self.roam = best, math.max(self.roam, self.rest)
		end
	end
	self.angry -= STEP
	self.cover -= STEP
	self.sore = math.max(0, self.sore - STEP * 6)

	-- The moment it loses them: it saw them climb in, a locker worth a look, or a guess at where they were running to
	if had and not prey then
		for _, q in people do
			if q.id == self.prey and q.hidden then
				self.check, self.prey = q.hidden, nil
			end
		end
		if self.check == 0 then
			self:consider()
			if self.check == 0 and self.clue and self.run.Magnitude > 7 and rnd:NextNumber() < self.how.guess * self.wit.wits then
				self.clue = self.clue :: Vector3 + self.run.Unit * (if self.how.guess >= 1 then 13 else 8) * M
				self.sure += 2
				self:go(self.clue :: Vector3)
			end
		end
	end

	-- A stalker trails someone who hasn't noticed it, and strikes when they're busy, close or looking straight at it
	local trailing = false
	if prey and self.how.follow > 0 and self.angry <= 0 and self.trail < self.patience then
		local d = flat(self.pos, prey.pos)
		local eyed = (self.pos - prey.pos).Unit:Dot(looks(prey.yaw)) > 0.8 and d < 14 * M
		self.trail += STEP * (if eyed then 4 else 1)
		trailing = d > 4.2 * M and not prey.busy and not prey.down
		if not trailing then self.trail = 99 end
	end
	self.chase = prey ~= nil and self.seen > self.wit.react and not trailing and self.cover <= 0
	self.trailing = trailing

	if self.cover > 0 then return end
	if trailing and prey then
		if flat(self.pos, prey.pos) > 9.5 * M then
			if not self.goal or flat(self.goal, prey.pos) > 8 then self:go(prey.pos) end
		else
			self.path, self.goal = {}, nil
		end
		return
	end
	if self.chase and prey then
		self.wreck = nil
		if not self.goal or flat(self.goal, prey.pos) > 5 or #self.path == 0 then self:go(prey.pos) end
		return
	end
	if self.check > 0 then
		local h = w.hides[self.check]
		local front = h.at + h.face * 3.4
		self.wreck = nil
		if not self.goal or flat(self.goal, front) > 0.5 then self:go(front) end
	elseif self.clue and self.sure > 0 then
		self.wreck = nil
		if not self.goal or flat(self.goal, self.clue) > 8 then self:go(self.clue) end
	elseif not self.goal then
		self.clue = nil
		self:go(self:patrol())
	end
	-- Now and then, when it has a lead, it puts the lights out
	self.dark -= STEP
	if self.dark <= 0 and self.sure > 0 and rnd:NextNumber() < STEP / 25 then
		self.dark = 45
		w.dark(self.pos)
		self:say("growl")
	end
end

-- It's where it was going
function Hunter.arrive(self: Hunter, dt: number)
	local w = self.world
	if self.check > 0 then
		local h = w.hides[self.check]
		self:face(h.at, dt)
		if self.wait <= 0 and (h.at - self.pos).Unit:Dot(looks(self.yaw)) > 0.9 then
			self.wait, self.hit = 1.8, self.hit + 1
			self.opened = self.check
			local found = w.drag(self.check)
			self.check, self.goal, self.sure = 0, nil, 0
			if found then
				self.habit += 1
				self.gloat = self.wit.after
			else
				self.searches += 1
				if self.searches <= math.min(3, self.habit // 2) then
					self:consider()
				else
					self.searches = 0
				end
			end
		end
	elseif self.wreck then
		if not w.open(self.wreck) then
			self.wreck, self.goal = nil, nil
			return
		end
		if self.work == 0 then self:say("jaw") end
		self.work += dt
		if self.work >= (if self.wreck == "exits" then 12 else 8) then
			w.wreck(self.wreck)
			self.wreck, self.goal, self.work = nil, nil, 0
		end
		return
	elseif self.post > 0 then
		self.post -= dt -- waiting, quite still, for someone to come
	else
		self.look += dt
		self.yaw += math.sin(self.look * 3) * dt * 1.6
		if self.look > 1.4 then
			self.look, self.goal = 0, nil
			self:consider()
			self.clue, self.sure = nil, 0
		end
	end
	self.work = 0
end
function Hunter.face(self: Hunter, at: Vector3, dt: number)
	local d = at - self.pos
	if Vector3.new(d.X, 0, d.Z).Magnitude < 0.3 then return end
	local off = math.atan2(-d.X, -d.Z) - self.yaw
	off = math.atan2(math.sin(off), math.cos(off))
	local turn = (if self.chase then 5 else 3.6) * dt
	self.yaw += math.clamp(off, -turn, turn)
end

-- Moves it over the floor, along a wall if one is in the way. false: it couldn't
function Hunter.step(self: Hunter, way: Vector3, dist: number): boolean
	if dist <= 0 or way.Magnitude < 0.01 then return true end
	local at = self.pos + Vector3.yAxis * 4
	local hit = workspace:Spherecast(at, 1, way * (dist + 0.9), self.solid)
	if hit then
		local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
		way -= n * way:Dot(n)
		if way.Magnitude < 0.15 or workspace:Spherecast(at, 1, way.Unit * (dist + 0.9), self.solid) then return false end
		dist *= way.Magnitude
		way = way.Unit
	end
	local to = self.pos + way * dist
	local floor = workspace:Raycast(to + Vector3.yAxis * 3, Vector3.yAxis * -8, self.solid)
	if not floor then return false end
	local y = self.pos.Y + math.clamp(floor.Position.Y - self.pos.Y, -40 * 0.05, 40 * 0.05)
	self.pos = Vector3.new(to.X, y, to.Z)
	return true
end

function Hunter.strike(self: Hunter, range: number, cone: number, amount: number): boolean
	local best: Person?, far = nil, math.huge
	for _, q in self.world.people() do
		if q.hidden then continue end
		local d = flat(self.pos, q.pos)
		local rank = d + (if q.down then range else 0)
		if d > range or rank >= far or math.abs(q.pos.Y - self.pos.Y) > 6.5 then continue end
		if d > 2.2 and (Vector3.new(q.pos.X - self.pos.X, 0, q.pos.Z - self.pos.Z).Unit):Dot(looks(self.yaw)) < cone then continue end
		if not self:clear(self.pos + Vector3.yAxis * 5, q.pos + Vector3.yAxis * (if q.down then 1.4 else 3.2)) then continue end
		best, far = q, rank
	end
	if best then self.world.hurt(best.id, math.round(amount * self.wit.hit)) end
	return best ~= nil
end

function Hunter.update(self: Hunter, dt: number)
	self.clock += dt
	self.wait -= dt
	self.lungeWait -= dt
	self.gloat -= dt
	self.speed = 0
	local up = workspace:Raycast(self.pos + Vector3.yAxis * 2, Vector3.yAxis * 14, self.solid)
	local room = if up then up.Distance + 2 else 14
	self.room += (room - self.room) * math.min(1, dt * (if room < self.room then 12 else 4))
	if self.stun > 0 then
		self.stun -= dt
		return
	end
	self.asleep -= dt
	if self.asleep > 0 then return end
	self.pause -= dt
	if self.pause <= 0 then
		self.pause = STEP
		self:think()
	end
	local target = self.target
	local d = if target then flat(self.pos, target.pos) else 99

	-- A blow takes a moment to land, so stepping back saves you
	if self.blow > 0 then
		self.blow -= dt
		if target then self:face(target.pos, dt * 0.6) end
		if self.blow <= 0 then
			local hit = self:strike(REACH + 0.6, 0.55, HIT)
			self.wait = if hit then 1.4 else 1.8
			if hit then self.gloat = self.wit.after end
		end
		return
	end
	if self.leap > 0 then
		self.leap -= dt
		self.speed = 13 * M
		if not self:step(looks(self.yaw), self.speed * dt) then self.leap = 0 end
		if not self.leapHit and self:strike(6.2, 0.2, LUNGE) then
			self.leapHit, self.gloat = true, self.wit.after
		end
		if self.leap <= 0 then self.wait = math.max(self.wait, 0.7) end
		return
	end
	if self.gloat > 0 or (self.leapHit and self.wait > 0) then
		if target then self:face(target.pos, dt * 0.3) end
		return
	end

	local to: Vector3? = nil
	if
		self.chase
		and target
		and math.abs(target.pos.Y - self.pos.Y) < 3
		and d < 40
		and not workspace:Spherecast(self.pos + Vector3.yAxis * 4, 1.1, Vector3.new(target.pos.X - self.pos.X, 0, target.pos.Z - self.pos.Z), self.solid)
	then
		to = target.pos -- nothing in between: straight at them
	elseif self.trailing and target and #self.path == 0 then
		self:face(target.pos, dt)
		return
	else
		while #self.path > 0 and flat(self.pos, self.path[1]) < 1.8 do
			table.remove(self.path, 1)
		end
		to = self.path[1]
		if not to and self.goal and not self.looking then
			if flat(self.pos, self.goal) < (if self.check > 0 or self.wreck then 3 else 6) or self.missed > 0 then
				if self.cover > 0 then
					self.cover = math.min(self.cover, 0.1)
					self.goal = nil
					if self.gunman then
						self.clue, self.sure = self.gunman, 6
					end
				elseif not self.chase then
					self:arrive(dt)
				end
			else
				self.stuck += dt
				if self.stuck > 1 then
					self.stuck = 0
					self:go(self.goal)
				end
			end
			return
		end
	end

	if self.chase and target and math.abs(target.pos.Y - self.pos.Y) < 5 then
		local ahead = Vector3.new(target.pos.X - self.pos.X, 0, target.pos.Z - self.pos.Z).Unit:Dot(looks(self.yaw))
		if d < REACH - 0.6 and ahead > 0.55 and self.wait <= 0 then
			self.blow, self.hit = 0.32, self.hit + 1
			return
		end
		if d > 3.4 * M and d < 6.2 * M and ahead > 0.99 and self.lungeWait <= 0 and to == target.pos and self.rnd:NextNumber() < dt * 1.2 then
			self.leap, self.leapHit, self.lungeWait, self.leapt = 0.5, false, 12, self.leapt + 1
			self:say("snarl")
			return
		end
	end
	if not to then
		if target then self:face(target.pos, dt) end
		return
	end

	-- A shut door in the way: it pushes, or breaks the lock. Never quietly
	for i, o in self.world.doors() do
		if o.shut and math.abs(o.at.Y - self.pos.Y) < 9 and flat(o.at, self.pos) < 6.5 and (o.at - self.pos):Dot(to - self.pos) > 0 then
			if self.door ~= i then
				self.door, self.push = i, 0
			end
			self:face(o.at, dt)
			self.push += dt
			if o.locked and self.push % 0.8 < dt then
				self.hit += 1
			end
			if self.push >= (if o.locked then 2.5 else 0.45) then self.world.swing(i, if o.locked then "break" else "hand") end
			return
		end
	end

	self:face(to, dt)
	local run = ((self.chase and d > 2.6 * M) or (self.sure > 3 and not target) or self.cover > 0) and self.wind > 0
	local long = 2.6 * self.how.burst * self.wit.burst
	if run then
		self.wind -= dt
		if self.wind <= 0 then self.wind = -3.2 * self.wit.breather end
	elseif self.wind < 0 then
		self.wind += dt
		if self.wind >= 0 then self.wind = long end
	else
		self.wind = math.min(long, self.wind + dt * 0.5)
	end
	if self.chase and d < 1.1 * M then return end
	local way = Vector3.new(to.X - self.pos.X, 0, to.Z - self.pos.Z)
	local facing = way.Unit:Dot(looks(self.yaw))
	if facing < 0.35 then return end -- turning round first
	self.speed = (if run then RUN else WALK) * math.clamp(facing, 0.5, 1)
	local moved = self:step(way.Unit, math.min(way.Magnitude, self.speed * dt))
	self.stuck = if moved then self.stuck else self.stuck + dt
	if self.clock % 1 < dt then
		if flat(self.pos, self.was) < 1.5 then
			self.stuck += 0.6
		end
		self.was = self.pos
	end
	if self.stuck > 1.1 then
		self.stuck = 0
		if self.goal then
			table.remove(self.path, 1)
			self.missed += 1
			if self.missed > 2 then
				self.goal, self.clue, self.sure, self.missed, self.check, self.wreck, self.path = nil, nil, 0, 0, 0, nil, {}
			else
				self:go(self.goal)
			end
		end
	end
end
return Hunter
