--!strict
-- How the Alpha moves, from client/src/alphabody.ts in the browser game: a heavy walk and a low run, sudden looks, swings, a leap, and a trunk that
-- folds just far enough to fit under whatever is overhead. Only maths, so a test can run it. Model space: studs, feet at zero, +Z is ahead.
local U = 6.8 -- studs in one of the browser model's own metres
local V3, X, Y = Vector3.new, Vector3.xAxis, Vector3.yAxis
local TRUNK = { "hips", "spine", "chest", "neck", "head" }
local ABOVE = { 0.13 * U, 0.15 * U, 0.2 * U, 0.14 * U, 0.2 * U } -- how far each part of the trunk sticks out past its joint
local BeastPose = {}
export type Now = { speed: number, back: boolean, leap: boolean, stun: boolean, swing: number, flinch: number, fall: number, look: number, near: number, room: number }
type Spring = { x: number, v: number }
export type Beast = {
	rest: { [string]: Vector3 },
	step: number,
	t: number,
	fast: number,
	go: number,
	leap: number,
	stun: number,
	arm: number,
	was: number,
	gaze: number,
	tick: number,
	cock: number,
	springs: { [any]: Spring },
}

local function mix(a: number, b: number, k: number): number return a + (b - a) * k end
local function clamp(k: number): number return math.clamp(k, 0, 1) end
local function soft(k: number): number return k * k * (3 - 2 * k) end
local function between(a: Vector3, b: Vector3): CFrame
	local axis, dot = a:Cross(b), math.clamp(a:Dot(b), -1, 1)
	if axis.Magnitude < 1e-5 then return if dot > 0 then CFrame.identity else CFrame.fromAxisAngle(X, math.pi) end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(dot))
end
function BeastPose.new(rest: { [string]: Vector3 }): Beast
	return { rest = rest, step = math.random(), t = math.random() * 9, fast = 0, go = 0, leap = 0, stun = 0, arm = 1, was = 0, gaze = 0, tick = 0, cock = 0, springs = {} }
end
local function spring(m: Beast, key: any, goal: number, stiff: number, damp: number, dt: number): number
	local s = m.springs[key]
	if not s then
		s = { x = goal, v = 0 }
		m.springs[key] = s
	end
	local n = math.max(1, math.ceil(dt * stiff / 0.5))
	for _ = 1, n do
		s.v += (stiff * stiff * (goal - s.x) - 2 * damp * stiff * s.v) * dt / n
		s.x += s.v * dt / n
	end
	return s.x
end
local function kick(m: Beast, key: any, by: number)
	local s = m.springs[key]
	if s then
		s.v += by
	end
end

-- rest: where each joint is when it stands straight. Returns how far each bone is from that, ready for Bone.Transform
function BeastPose.step(m: Beast, o: Now, dt: number): { [string]: CFrame }
	local rest, fall = m.rest, o.fall
	local alive = 1 - fall
	m.t += dt
	local t, ease = m.t, math.min(1, dt * 7)
	local speed = o.speed / 3.6
	m.fast += (clamp((speed - 5.3) / 2.6) - m.fast) * ease
	m.go += (clamp(speed / 1.5) - m.go) * ease
	m.leap += ((if o.leap then 1 else 0) - m.leap) * math.min(1, dt * 12)
	m.stun += ((if o.stun then 1 else 0) - m.stun) * math.min(1, dt * 10)
	local fast, go, leap = m.fast, m.go, m.leap
	-- A foot on the ground goes back exactly as fast as he goes forward, so it stays put
	local stride, duty = mix(3.4, 5.2, fast) * math.max(0.35, clamp(speed / 3.5)), mix(0.5, 0.3, fast)
	m.step = (m.step + speed * dt * (if o.back then -1 else 1) / stride) % 1
	if o.swing > m.was + 0.3 then m.arm = -m.arm end
	m.was = o.swing
	local s, on = 1 - o.swing, if o.swing > 0 then 1 else 0
	local up, cut = on * soft(clamp(s / 0.35)), on * soft(clamp((s - 0.35) / 0.25))
	local out = up * (1 - soft(clamp((s - 0.72) / 0.28)))
	local fl, wave, bob = o.flinch * alive, math.sin(m.step * math.pi * 2), math.cos(m.step * math.pi * 4) * go
	local breath, reel, idle, by = math.sin(t * 1.5) * alive, m.stun * alive, (1 - go) * alive * (1 - m.stun), o.near * alive
	-- It watches you: the head follows in sudden notches, held dead still between them, and cracks over to one side
	m.tick -= dt
	if m.tick < 0 then
		m.tick = if by > 0.2 then 0.08 + math.random() * 0.35 else 0.35 + math.random() * 1.3
		m.gaze += math.clamp(o.look - m.gaze, -0.7, 0.7)
		if math.random() < 0.55 then m.cock = (math.random() - 0.5) * 1.9 end
		if math.random() < 0.5 then
			kick(m, "pop", (math.random() - 0.5) * 6 * alive)
			kick(m, "arch", (math.random() - 0.5) * 4 * alive)
		end
	end
	local watch = spring(m, "watch", math.clamp(m.gaze, -1.3, 1.3) * alive * (1 - m.stun), 34, 0.5, dt)
	local crack = spring(m, "crack", m.cock * alive * (1 - fast * 0.6), 40, 0.34, dt)
	local pop, arch, nod = spring(m, "pop", 0, 16, 0.2, dt), spring(m, "arch", 0, 13, 0.22, dt), spring(m, "nod", 0, 18, 0.25, dt)
	local land = math.max(0, math.cos((m.step * 2 - 0.1) * math.pi * 2)) ^ 3 * go
	local weigh, prowl = spring(m, "weigh", land * mix(0.05, 0.075, fast), 17, 0.35, dt), math.sin(t * 1.1) * 0.05 * idle
	if fl > 0.9 then kick(m, "nod", -5) end

	local lean = (
		mix(0.08 + go * 0.2 + breath * 0.035, 0.7, fast)
		+ leap * 0.45
		+ out * mix(-0.25, 0.35, cut)
		- fl * 0.45
		- reel * 0.2
		+ math.sin(t * 5) * 0.18 * reel
		+ by * idle * 0.28
		+ arch
		+ weigh * 1.4
	)
			* alive
		+ fall * 0.9
	local drop = (mix(0.015 + go * 0.165, 0.19, fast) + bob * mix(0.02, 0.035, fast) - breath * 0.006 + reel * 0.08 + leap * 0.04 + weigh + by * idle * 0.06) * alive + fall * 0.72
	local twist = (wave * 0.24 * go + pop * 0.8 + prowl + watch * 0.15 * idle - m.arm * (up * 0.55 - cut * 1.1) * out) * alive
	local sway = (wave * 0.12 * go + pop * 0.6 + prowl * 1.6 + math.sin(t * 4.1) * 0.22 * reel) * alive + fall * 0.5
	local pan, tilt = watch * (idle * 0.55 + 0.4) + math.sin(t * 7) * 0.4 * reel, crack + math.sin(t * 9) * 0.3 * reel + fall * 0.5
	local down = -fl * 0.9 + nod + weigh * 2 - leap * 0.25 + reel * 0.3 + fall * 0.6

	local W: { CFrame }, at: { Vector3 } = {}, {}
	local hips = rest.hips
	-- Lays the trunk out folded by k (0 not at all, 1 stooped, 2 doubled over) and says how high its top is
	local function trunk(k: number): number
		local one, two = math.min(1, k), math.max(0, k - 1)
		local pitch = {
			mix(lean * 0.3, 0.6, two),
			mix(lean * 0.7 + one * 0.15, 1.05, two),
			mix(lean + one * 0.4, 1.45, two),
			mix(lean * 0.9 + one * 1.05, 1.75, two),
			mix(lean * 0.15 + one * 0.2, -0.05, two) + down,
		}
		local turn = { -0.4, 0.3, 1, 0.5, 0 }
		local top = 0
		for i = 1, 5 do
			W[i] = CFrame.fromEulerAnglesYXZ(pitch[i], twist * turn[i] + (if i > 3 then pan * 0.5 * (i - 3) else 0), if i == 5 then tilt else sway * (1 - (i - 1) * 0.2))
			if i == 1 then
				at[1] = V3(hips.X, hips.Y - mix(drop + one * 0.07, 0.4, two) * U, hips.Z - (fl * 0.05 + two * 0.12) * U)
			else
				at[i] = at[i - 1] + W[i - 1] * (rest[TRUNK[i]] - rest[TRUNK[i - 1]])
			end
			top = math.max(top, at[i].Y + ABOVE[i])
		end
		return top
	end
	local most = o.room - 0.35
	local k, top = 0, trunk(0)
	if top > most then
		local lo, hi = 0, 2
		for _ = 1, 9 do
			k = (lo + hi) / 2
			if trunk(k) > most then
				lo = k
			else
				hi = k
			end
		end
		k = hi
		top = trunk(k)
	end
	local sink = math.max(0, top - most)
	for i, p in at do
		at[i] = p - Y * sink
	end
	local low, roof = clamp(k - 0.6) * alive, most - 0.5

	local done: { [string]: CFrame } = {}
	done.hips = CFrame.new(at[1] - hips) * W[1]
	for i = 2, 5 do
		done[TRUNK[i]] = W[i - 1]:Inverse() * W[i]
	end
	done.throat = CFrame.identity
	for i, side in { "L", "R" } do
		local d = if side == "L" then 1 else -1
		local function bone(n: string): Vector3 return rest[n .. side] end
		local hit, swing = if m.arm == d then out else 0, wave * d * go
		-- Arm: the directions of upper arm, forearm and hand. Hanging, then pumping, then reaching out low, then each move over that
		local a = V3(d * 0.36, -1, 0.03 - swing * 0.45 + breath * 0.03)
		local f = V3(d * 0.14, -1, 0.25 - swing * 0.4)
		local h = V3(d * 0.05, -1, 0.3 - swing * 0.3)
		if side == "R" then -- one hand held up in front, fingers working
			f = f:Lerp(V3(-d * 0.35, -0.15 + math.sin(t * 5.3) * 0.08, 0.8), idle)
			h = h:Lerp(V3(h.X, -0.55 + math.sin(t * 13) * 0.2 * by, 0.8), idle)
		end
		local reach = by * go * (1 - out)
		a += V3(0, 0, reach * 0.6)
		f += V3(0, reach * (0.45 + math.sin(t * 12 + i * 3.1) * 0.35), reach * 0.7)
		local r = fast * alive
		a = a:Lerp(V3(d * 0.5, -0.7, -0.1 - swing * 0.9), r * 0.8)
		f = f:Lerp(V3(d * 0.1, -0.6, 0.75 - swing * 0.5), r * 0.8)
		h = h:Lerp(V3(0, -0.7, 0.7), r * 0.8)
		-- Folded up, one hand goes ahead to the floor and the other trails
		a = a:Lerp(V3(d * 0.45, -0.75, if d > 0 then 0.8 else -0.35), low)
		f = f:Lerp(V3(d * 0.1, -0.7, if d > 0 then 0.8 else 0.25), low)
		h = h:Lerp(V3(h.X, -0.6, if d > 0 then 0.9 else 0.4), low)
		local lp = leap * alive
		a = a:Lerp(V3(d * 0.55, -0.3, 1), lp)
		f = f:Lerp(V3(0, -0.2, 1), lp)
		h = h:Lerp(V3(-d * 0.15, -0.25, 1), lp)
		if hit > 0 then
			a = a:Lerp(V3(mix(d * 0.5, -d * 0.1, cut), mix(0.85, -0.4, cut), mix(0, 1, cut)), hit)
			f = f:Lerp(V3(mix(d * 0.25, -d * 0.4, cut), mix(1, -0.75, cut), mix(-0.3, 0.7, cut)), hit)
			h = h:Lerp(V3(mix(0, -d * 0.4, cut), mix(0.7, -0.95, cut), mix(-0.6, 0.3, cut)), hit)
		end
		a = a:Lerp(V3(d * 0.8, -0.55, a.Z), reel):Lerp(V3(d * 0.75, a.Y, -0.35), fl):Lerp(V3(d * 0.85, -0.5, -0.1), fall)
		f = f:Lerp(V3(f.X, -0.2 + math.sin(t * 6 + d) * 0.5, 0.6), reel):Lerp(V3(f.X, 0.1, f.Z), fl):Lerp(V3(d * 0.6, -0.8, 0.15), fall)
		h = h:Lerp(V3(d * 0.3, -0.9, 0.2), fall)
		-- Heavy arms: they swing past where they were going and come back
		local stiff, damp = if fall > 0 then 10 elseif hit > 0 then 44 elseif lp > 0.2 then 30 else 13, if hit > 0 then 0.6 else 0.36
		local function loose(v: Vector3, name: string): Vector3
			return V3(
				spring(m, name .. side .. "x", v.X, stiff, damp, dt),
				spring(m, name .. side .. "y", v.Y, stiff, damp, dt),
				spring(m, name .. side .. "z", v.Z, stiff, damp, dt)
			)
		end
		local heading = CFrame.Angles(0, twist, 0)
		local ways = { loose(a, "a"), loose(f, "f"), loose(h, "h") }
		local names = { "arm", "fore", "hand", "claw" }
		local S, parent = at[3] + W[3] * (bone("arm") - rest.chest), W[3]
		for j = 1, 3 do
			local line = bone(names[j + 1]) - bone(names[j])
			local len = line.Magnitude
			local way = heading * (if ways[j].Magnitude > 0.01 then ways[j].Unit else -Y)
			-- From the shoulder down, no joint goes above what is overhead or under the floor
			local want = math.clamp(S.Y + way.Y * len, 0.25 + (3 - j) * 0.2, math.max(0.5, roof))
			local y = math.clamp((want - S.Y) / len, -1, 1)
			if math.abs(y - way.Y) > 1e-6 then
				local level = Vector2.new(way.X, way.Z)
				local n = math.sqrt(1 - y * y)
				way = if level.Magnitude > 1e-4 then V3(level.Unit.X * n, y, level.Unit.Y * n) else V3(0, y, n)
			end
			local now = CFrame.fromAxisAngle(way, if j > 1 then d * 1.2 * (1 - math.max(lp, hit)) else 0) * between(line.Unit, way)
			done[names[j] .. side] = parent:Inverse() * now
			S += way * len
			parent = now
		end
		done["claw" .. side] = CFrame.Angles(0.2 + 0.3 * by, 0, 0)
		-- Leg: where the ankle should be, then the knee that gets it there, bent forward and out
		local p = (m.step + (i - 1) * 0.5) % 1
		local u, far0 = clamp((p - duty) / (1 - duty)), stride * duty * go * 3.6
		local along = if p < duty then 0.5 - p / duty else soft(u) - 0.5
		local lift = if p < duty then 0 else math.sin(u * math.pi) * mix(0.09, 0.2, fast) * go * (1 - low * 0.6)
		local foot = V3(
			d * (0.19 + low * 0.05 + fall * 0.08) * U,
			bone("foot").Y + mix(lift, if i == 2 then 0.26 else 0.15, lp) * U,
			mix(-0.04 * U + along * far0, (if i == 2 then -0.36 else 0.22) * U, lp)
		)
		local H = at[1] + W[1] * (bone("leg") - hips)
		local thigh, calf = bone("shin") - bone("leg"), bone("foot") - bone("shin")
		local A, C = thigh.Magnitude, calf.Magnitude
		local D = foot - H
		local far = math.clamp(D.Magnitude, math.abs(A - C) + 0.07, (A + C) * 0.999)
		D = D.Unit
		local near = (A * A + far * far - C * C) / (2 * far)
		local K = V3(d * (0.25 + low * 0.45), 0, 1)
		K = (K - D * K:Dot(D)).Unit * math.sqrt(math.max(0, A * A - near * near)) + D * near + H
		local one = between(thigh.Unit, (K - H).Unit)
		local two = between(calf.Unit, (H + D * far - K).Unit)
		done["leg" .. side] = W[1]:Inverse() * one
		done["shin" .. side] = one:Inverse() * two
		done["foot" .. side] = two:Inverse() * CFrame.fromEulerAnglesYXZ(math.min(1, lift * 4 + lp * 0.6), d * 0.12, 0)
	end
	return done
end
return BeastPose
