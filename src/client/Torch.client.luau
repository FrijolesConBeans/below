--!strict
-- Flashlights. One real flashlight is a small hot middle, a softer ring, a weak glow far out to the sides, and the light that bounces back off what it hits.
-- Yours is made of all of those, hangs a little behind your hand, and your own body never gets in its way.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local me = Players.LocalPlayer
local WARM = Color3.fromRGB(255, 240, 214)
-- angle, brightness, reach, and if it casts shadows. Only one does: phones drop shadows when there are several, and that flickers
local MINE = { { 15, 2.2, 110, false }, { 30, 1.5, 95, false }, { 56, 1.5, 70, true }, { 105, 0.28, 34, false } }
local THEIRS = { { 24, 1.6, 90, false }, { 56, 1.5, 60, true } }
type Torch = {
	part: BasePart,
	lights: { { light: SpotLight, full: number } },
	bounce: PointLight?,
	spot: BasePart?,
	want: boolean,
	wantAt: number,
	on: boolean,
	glow: number,
	aim: CFrame?,
	dim: number,
	far: number,
}
local torches: { [Player]: Torch } = {}

local function part(name: string): BasePart
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency, p.Size = name, true, false, false, false, false, 1, Vector3.one * 0.1
	p.Parent = workspace
	return p
end
local function make(player: Player): Torch
	local p = part("Flashlight")
	local t: Torch = { part = p, lights = {}, bounce = nil, spot = nil, want = false, wantAt = 0, on = false, glow = 0, aim = nil, dim = 1, far = 40 }
	for _, v in if player == me then MINE else THEIRS do
		local l = Instance.new("SpotLight")
		l.Face, l.Angle, l.Range, l.Color, l.Shadows, l.Brightness, l.Enabled = Enum.NormalId.Front, v[1] :: number, v[3] :: number, WARM, v[4] :: boolean, 0, false
		l.Parent = p
		table.insert(t.lights, { light = l, full = v[2] :: number })
	end
	if player == me then
		local s, l = part("Bounce"), Instance.new("PointLight")
		l.Shadows, l.Range, l.Brightness, l.Enabled, l.Parent = false, 18, 0, false, s
		t.spot, t.bounce = s, l
	end
	torches[player] = t
	return t
end
local function drop(player: Player)
	local t = torches[player]
	if not t then return end
	t.part:Destroy()
	if t.spot then t.spot:Destroy() end
	torches[player] = nil
end
Players.PlayerRemoving:Connect(drop)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local clock, step = 0, 0
-- After the camera has moved this frame, so the light never trails a frame behind what you see
RunService:BindToRenderStep("Torch", Enum.RenderPriority.Last.Value + 2, function(dt)
	dt = math.min(dt, 0.1)
	clock += dt
	local camera = workspace.CurrentCamera
	for _, player in Players:GetPlayers() do
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = c and c:FindFirstChildOfClass("Humanoid")
		local t = torches[player] or make(player)
		local want = root ~= nil and humanoid ~= nil and humanoid.Health > 0 and root:GetAttribute("Light") == true
		-- The server sometimes corrects a button press a moment later. Waiting for it to settle keeps that from showing as a blink
		if want ~= t.want then
			t.want, t.wantAt = want, clock
		end
		if t.on ~= t.want and clock - t.wantAt > 0.07 then t.on = t.want end
		t.glow += ((if t.on then 1 else 0) - t.glow) * (1 - math.exp(-dt * (if t.on then 30 else 20)))
		if t.glow < 0.01 then t.glow = 0 end
		if c and root and t.glow > 0 then
			if player == me then
				local v = root.AssemblyLinearVelocity
				local pace = Vector3.new(v.X, 0, v.Z).Magnitude
				step += pace * dt * 0.45
				local move = math.min(1, pace / 25)
				-- A hand is never quite still: a slow drift, and a bob with each step
				local hand = CFrame.Angles(math.sin(clock * 1.3) * 0.006 - math.abs(math.sin(step)) * 0.03 * move, math.sin(clock * 0.9) * 0.008 + math.cos(step) * 0.03 * move, 0)
				local goal = camera.CFrame.Rotation * hand
				t.aim = if t.aim then t.aim:Lerp(goal, 1 - math.exp(-20 * dt)) else goal
				local aim = t.aim :: CFrame
				params.FilterDescendantsInstances = { c, camera }
				-- Held out in front and a little to the right, but never inside a wall
				local eye = camera.CFrame.Position
				local out = camera.CFrame:VectorToWorldSpace(Vector3.new(0.45, -0.4, -0.9))
				local wall = workspace:Raycast(eye, out * 1.4, params)
				local at = if wall then eye + out.Unit * math.max(0, wall.Distance - 0.4) else eye + out
				t.part.CFrame = aim + at
				-- Where it lands: that spot lights up what's around it, and up close your eyes get used to the glare
				local hit = workspace:Raycast(at, aim.LookVector * 90, params)
				local far = if hit then hit.Distance else 90
				t.far += (far - t.far) * (1 - math.exp(-12 * dt))
				t.dim = math.clamp(0.3 + t.far / 26, 0.35, 1)
				local b, s = t.bounce, t.spot
				if b and s then
					b.Enabled = hit ~= nil and far < 60
					if hit then
						s.CFrame = CFrame.new(hit.Position + hit.Normal * 2.5)
						b.Color = b.Color:Lerp(hit.Instance.Color:Lerp(WARM, 0.5), 1 - math.exp(-10 * dt))
						b.Brightness = 0.55 * t.glow * math.clamp(1 - far / 60, 0, 1) * math.clamp(far / 8, 0.3, 1)
						b.Range = math.clamp(8 + far * 0.5, 8, 26)
					end
				end
			else
				local head = c:FindFirstChild("Head") :: BasePart?
				local goal = root.CFrame.Rotation
				t.aim = if t.aim then t.aim:Lerp(goal, 1 - math.exp(-14 * dt)) else goal
				t.part.CFrame = (t.aim :: CFrame) + (head or root).Position + root.CFrame.LookVector * 1.6
			end
		else
			t.aim = nil
		end
		for _, l in t.lights do
			l.light.Enabled = t.glow > 0
			l.light.Brightness = l.full * t.glow * t.dim
		end
		if t.bounce and t.glow == 0 then t.bounce.Enabled = false end
	end
end)
