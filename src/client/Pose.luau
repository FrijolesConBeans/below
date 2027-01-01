--!strict
-- Works out where every bone of a man goes: his own walk and run, crouching, lying down, and both hands on whatever he holds.
-- Only maths, so tests/logic/pose.luau can run it without Roblox.
local Clips = require(script.Parent.Clips)
local Y = Vector3.yAxis
local WALK, RUN = 1.5 * 3.6, 3.1 * 3.6 -- studs covered in one turn of each clip
local HAND = 0.235 * 3.6 -- from the elbow to the palm
export type Stance = {
	speed: number,
	fwd: number,
	side: number,
	pitch: number,
	crouch: boolean,
	down: boolean,
	dead: boolean,
	run: boolean,
	front: number?,
	armed: boolean,
	grip: CFrame?,
}
export type Man = {
	rest: { [string]: CFrame },
	weight: { [string]: number },
	phase: number,
	low: number,
	lie: number,
	crawl: number,
	clock: number,
	died: number,
	world: { [string]: CFrame },
	hold: CFrame,
}
local Pose = {}

function Pose.new(rest: { [string]: CFrame }): Man
	return { rest = rest, weight = { Idle = 1 }, phase = 0, low = 0, lie = 0, crawl = 0, clock = 0, died = 0, world = {}, hold = CFrame.identity }
end

local function at(list: { number }, size: number, n: number): number return if #list == size then 0 else n * size end
-- One bone in one clip, t from 0 to 1
local function sample(clip: any, bone: string, t: number): CFrame
	local track = clip.bones[bone]
	local p, q = track[1], track[2]
	local f = math.clamp(t, 0, 1) * (clip.frames - 1)
	local a = math.floor(f)
	local b = math.min(a + 1, clip.frames - 1)
	local function frame(n: number): CFrame
		local i, j = at(p, 3, n), at(q, 4, n)
		return CFrame.new(p[i + 1], p[i + 2], p[i + 3], q[j + 1], q[j + 2], q[j + 3], q[j + 4])
	end
	if a == b or (#p == 3 and #q == 4) then return frame(a) end
	return frame(a):Lerp(frame(b), f - a)
end

-- Turns a bone in the world around its own joint
local function turn(c: CFrame, by: CFrame): CFrame return CFrame.new(c.Position) * by * (c - c.Position) end
local function between(from: Vector3, to: Vector3): CFrame
	local axis, dot = from:Cross(to), math.clamp(from:Dot(to), -1, 1)
	if axis.Magnitude < 1e-5 then return CFrame.identity end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(dot))
end

-- base: on the floor, facing -Z. Returns what to put in each Bone.Transform
function Pose.step(m: Man, o: Stance, base: CFrame, dt: number): { [string]: CFrame }
	local clips, order, parent = Clips.clips :: any, Clips.order, Clips.parent :: { [string]: string }
	local ease, go = math.min(1, dt * 10), math.min(1, o.speed / 2.5)
	local still = o.down or o.dead
	local run, sum = if o.run then 1 else 0, math.max(0.001, math.abs(o.fwd) + math.abs(o.side))
	local on = if still then 0 else go
	local want: { [string]: number } = { Death = if o.dead then 1 else 0, Idle = (if o.dead then 0 else 1) * (1 - on), Walk = on * (1 - run) }
	want.Run, want.Run_Back = on * run * math.max(0, o.fwd) / sum, on * run * math.max(0, -o.fwd) / sum
	want.Run_Left, want.Run_Right = on * run * math.max(0, -o.side) / sum, on * run * math.max(0, o.side) / sum
	m.clock += dt
	m.died = if o.dead then m.died + dt else 0
	m.phase = (m.phase + o.speed * dt / (if o.run then RUN else WALK) * (if run < 0.5 and o.fwd < -0.2 then -1 else 1)) % 1
	m.low += ((if o.crouch and not still then 1 else 0) - m.low) * math.min(1, dt * 12)
	m.lie += ((if o.down then 1 else 0) - m.lie) * math.min(1, dt * 7)

	-- Mix the clips, then set the bones in the world from the hips out
	local mixed: { [string]: CFrame }, total = {}, 0
	for name, w in want do
		local now = (m.weight[name] or 0) + (w - (m.weight[name] or 0)) * ease
		m.weight[name] = now
		if now < 0.005 then continue end
		local clip = clips[name]
		local t = if name == "Death" then m.died / clip.time elseif name == "Idle" then (m.clock / clip.time) % 1 else m.phase
		total += now
		for _, bone in order do
			local c = sample(clip, bone, t)
			mixed[bone] = if mixed[bone] then mixed[bone]:Lerp(c, now / total) else c
		end
	end
	local floor = base * CFrame.new(0, m.lie * 0.6, m.lie * 2.9) * CFrame.Angles(-m.lie * 1.5, 0, 0)
	if m.low > 0.01 then mixed["Body"] = mixed["Body"] + Y * (-m.low * 1.44) end
	local world = m.world
	local function place(from: number)
		for i = from, #order do
			local b = order[i]
			world[b] = (if parent[b] then world[parent[b]] else floor) * mixed[b]
		end
	end
	local index: { [string]: number } = {}
	for i, b in order do
		index[b] = i
	end
	place(1)
	-- A bone turned in the world takes everything hanging from it along
	local function set(bone: string, c: CFrame)
		mixed[bone] = (if parent[bone] then world[parent[bone]] else floor):ToObjectSpace(c)
		place(index[bone])
	end
	local function twist(bone: string, axis: Vector3, by: number)
		if math.abs(by) > 1e-4 then set(bone, turn(world[bone], CFrame.fromAxisAngle(axis, by))) end
	end
	-- Bends an arm or a leg so its end lands on `to`, with the elbow or knee pointing along `pole`
	local function reach(upper: string, lower: string, low: number, to: Vector3, pole: Vector3)
		local a, b = world[upper].Position, world[lower].Position
		local up, d = (b - a).Magnitude, to - a
		local far = math.max(0.01, math.min(d.Magnitude, (up + low) * 0.999))
		d = d.Unit
		local along = (up * up + far * far - low * low) / (2 * far)
		local out = math.sqrt(math.max(0, up * up - along * along))
		local joint = a + d * along + (pole - d * pole:Dot(d)).Unit * out
		set(upper, turn(world[upper], between((b - a).Unit, (joint - a).Unit)))
		b = world[lower].Position
		set(lower, turn(world[lower], between(world[lower].UpVector, (a + d * far - b).Unit)))
	end
	local SIDES: { [string]: number } = { L = 1, R = -1 }
	local right, ahead = base.RightVector, base.LookVector
	local feet = { L = world.FootL.Position, R = world.FootR.Position }
	if m.lie > 0.02 then -- on their front, dragging themselves along
		m.crawl += o.speed * dt * 1.4
		twist("Head", right, 0.9 * m.lie)
		for s, side in SIDES do
			local k = math.sin(m.crawl + (if s == "R" then math.pi else 0))
			local to = world.Chest.Position + ahead * (1.1 + k * 0.47) - right * (side * 0.8)
			reach("UpperArm" .. s, "LowerArm" .. s, HAND, Vector3.new(to.X, base.Y + 0.18, to.Z), -right * side + Y * 0.4)
		end
	elseif not o.dead then
		if m.low > 0.01 then
			twist("Abdomen", right, -m.low * 0.42)
			twist("Neck", right, m.low * 0.3)
			for s, side in SIDES do
				reach("UpperLeg" .. s, "LowerLeg" .. s, 0.44 * 3.6, feet[s], ahead - right * (side * 0.25))
			end
		end
		twist("Torso", right, o.pitch * 0.4)
		twist("Neck", right, o.pitch * 0.35)
	end
	-- What he holds rides at the chest and tips with where he looks, unless the camera says where it is. Then the hands go to it
	local chest = CFrame.new(world.Chest.Position) * base.Rotation * CFrame.Angles(o.pitch, 0, 0)
	m.hold = o.grip or chest * CFrame.new(0.33, if o.front then 0.07 else 0.22, if o.front then -0.94 else -1.3)
	if not still and m.lie < 0.5 then
		local hold = m.hold
		if o.armed then
			local front = o.front
			reach("UpperArmR", "LowerArmR", HAND, hold * (if front then Vector3.new(0.22, -0.45, 0.45) else Vector3.new(0.04, -0.11, 0.18)), right * 0.55 - Y)
			reach("UpperArmL", "LowerArmL", HAND, hold * (if front then Vector3.new(0.1, -0.16, -math.min(1.1, front)) else Vector3.new(-0.13, -0.18, 0.11)), -right * 0.55 - Y)
			if front then -- long guns: one hand behind the grip, the other palm up under the barrel
				set("LowerArmR", world.LowerArmR * CFrame.Angles(0, -0.8, 0))
				set("LowerArmL", world.LowerArmL * CFrame.Angles(0, -1.3, 0))
			end
		end
	end
	local out: { [string]: CFrame } = {}
	for _, b in order do
		if m.rest[b] then out[b] = m.rest[b]:Inverse() * (if parent[b] then mixed[b] else base:ToObjectSpace(floor) * mixed[b]) end
	end
	return out
end
return Pose
