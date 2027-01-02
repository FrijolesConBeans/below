--!strict
-- Draws everyone as one of the eight men with their gun, your own arms in first person, muzzle flashes and bullet holes. Looks only.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Arms = require(Storage.Arms)
local Config = require(Storage.Config)
local Guns = require(Storage.Simulation.Guns)
local Pose = require(script.Parent.Pose)
local Rigs = require(script.Parent.Rigs)
local me = Players.LocalPlayer
type One = { rig: Rigs.Rig, pose: Pose.Man, gun: Model?, gunName: string?, flash: BasePart, shots: number, lit: number, character: Model }
local all: { [Player]: One } = {}

local function drop(player: Player)
	local o = all[player]
	if not o then return end
	o.rig.model:Destroy()
	o.flash:Destroy()
	if o.gun then o.gun:Destroy() end
	all[player] = nil
	if player == me then Rigs.mine = nil end
end
Players.PlayerRemoving:Connect(drop)

local function flash(): BasePart
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = "Flash", Enum.PartType.Ball, true, false, false, false, false
	p.Material, p.Color, p.Transparency, p.Size = Enum.Material.Neon, Color3.fromRGB(255, 214, 140), 1, Vector3.one * 0.4
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Enabled, l.Parent = Color3.fromRGB(255, 196, 120), 26, 4, false, p
	p.Parent = workspace
	return p
end

-- Bullet holes: the same 60 parts, used over and over
local holes: { BasePart }, nextHole = {}, 0
local function hole(at: Vector3, normal: Vector3)
	nextHole = nextHole % 60 + 1
	local p = holes[nextHole]
	if not p then
		p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = "Hole", true, false, false, false, false
		p.Size, p.Color, p.Material = Vector3.new(0.16, 0.16, 0.02), Color3.fromRGB(18, 17, 16), Enum.Material.SmoothPlastic
		holes[nextHole] = p
	end
	p.CFrame = CFrame.lookAlong(at, if math.abs(normal.Y) > 0.99 then normal + Vector3.xAxis * 0.01 else normal)
	p.Parent = workspace
end

local function mark(root: BasePart, humanoid: Humanoid, g: Arms.Gun, shot: number)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { root.Parent :: Instance }
	for _, way in Arms.spread(workspace.CurrentCamera.CFrame.LookVector, g, root:GetAttribute("Aiming") == true, Arms.seed(me.UserId, shot)) do
		local hit = workspace:Raycast(Guns.eyes(root, humanoid), way * Arms.range(g), params)
		if hit and not (hit.Instance.Parent and hit.Instance.Parent:FindFirstChildOfClass("Humanoid")) then hole(hit.Position, hit.Normal) end
	end
end

local bob = 0
-- Where your own gun is, from the camera
local function grip(root: BasePart, g: Arms.Gun, dt: number, speed: number): CFrame
	local aim = Rigs.aim
	bob += speed * dt * 0.45
	local move = math.min(1, speed / Config.sprint) * (1 - aim * 0.8)
	local out = if g.front then -1.05 else -1.5
	local held = CFrame.new(0.42, -0.5, out) * CFrame.Angles(0.02, 0.03, 0)
	local c = held:Lerp(CFrame.new(0, -g.sight, out), aim) * CFrame.new(math.cos(bob) * 0.05 * move, -math.abs(math.sin(bob)) * 0.06 * move, 0)
	if root:GetAttribute("Sprinting") == true then
		c *= if g.front then CFrame.new(-0.1, -0.15, 0.1) * CFrame.Angles(-0.35, 0.5, 0) else CFrame.new(-0.12, -0.12, 0.05) * CFrame.Angles(-0.2, 0.22, 0.12)
	end
	local done = (root:GetAttribute("ReloadAt") :: number?) or 0
	if done > 0 then
		local k = math.sin(math.clamp((done - time()) / g.reload, 0, 1) * math.pi) -- down and back up
		c *= CFrame.new(0, -0.35 * k, 0.1 * k) * CFrame.Angles(0.35 * k, 0, 0.5 * k)
	end
	return workspace.CurrentCamera.CFrame * c * CFrame.new(0, 0, Rigs.kick * 3) * CFrame.Angles(Rigs.kick * 1.5, 0, 0)
end

local function draw(player: Player, root: BasePart, humanoid: Humanoid, dt: number)
	local character = root.Parent :: Model
	local man = (player:GetAttribute("Man") :: string?) or "Worker"
	local o = all[player]
	if o and (o.rig.man ~= man or o.character ~= character) then
		drop(player)
		o = all[player]
	end
	if not o then
		local rig = Rigs.man(man, workspace)
		local new: One = {
			rig = rig,
			pose = Pose.new(rig.rest),
			gun = nil,
			gunName = nil,
			flash = flash(),
			shots = (root:GetAttribute("Shots") :: number?) or 0,
			lit = 0,
			character = character,
		}
		o = new
		all[player] = new
		if player == me then
			if rig.head then rig.head.LocalTransparencyModifier = 1 end -- you look out of it
			for _, d in rig.model:GetDescendants() do
				if d:IsA("BasePart") then d.CastShadow = false end -- your own shoulder must not block your flashlight
			end
		end
	end
	local name = root:GetAttribute("Gun" .. tostring(root:GetAttribute("Slot") or 1)) :: string?
	if o.gunName ~= name then
		if o.gun then o.gun:Destroy() end
		o.gun, o.gunName = if name then Rigs.gun(name, workspace) else nil, name
		for _, d in if player == me and o.gun then o.gun:GetDescendants() else {} do
			if d:IsA("BasePart") then d.CastShadow = false end
		end
		if player == me and o.gun and o.gun.PrimaryPart then -- a faint light of your own, so your hands and gun never turn into a black shape
			local l = Instance.new("PointLight")
			l.Range, l.Brightness, l.Color, l.Shadows, l.Parent = 4, 0.45, Color3.fromRGB(226, 232, 224), false, o.gun.PrimaryPart
		end
	end
	local g = if name then Arms.guns[name] else nil
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	if speed < 0.5 then speed = 0 end
	local way = if player == me then workspace.CurrentCamera.CFrame.LookVector else root.CFrame.LookVector
	local pitch = if player == me then math.asin(math.clamp(way.Y, -1, 1)) else math.asin(math.clamp((root:GetAttribute("Look") :: number?) or 0, -1, 1))
	local flat = if player == me then workspace.CurrentCamera.CFrame.RightVector:Cross(Vector3.yAxis) * -1 else way
	flat = Vector3.new(flat.X, 0, flat.Z).Unit
	local down = root:GetAttribute("Down") == true
	local floor = root.Position - Vector3.yAxis * (root.Size.Y / 2 + humanoid.HipHeight)
	local back = if player == me then 0.45 + 0.95 * math.max(0, -pitch) else 0 -- out of your own way when you look down
	local base = CFrame.lookAlong(floor - flat * back, flat)
	local out = Pose.step(o.pose, {
		speed = speed,
		fwd = if speed > 0 then v:Dot(flat) / speed else 0,
		side = if speed > 0 then v:Dot(base.RightVector) / speed else 0,
		pitch = pitch,
		crouch = root:GetAttribute("Crouch") == true,
		down = down,
		dead = humanoid.Health <= 0,
		run = speed > Config.walk * 1.2,
		front = if g then g.front else nil,
		armed = g ~= nil,
		grip = if player == me and g then grip(root, g, dt, speed) else nil,
	}, base, dt)
	Rigs.wear(o.rig, out, base)
	if player == me then
		o.rig.model.Parent = if down or root:GetAttribute("Hidden") then nil else workspace
		Rigs.mine = { rig = o.rig, out = out, base = base, hold = o.pose.hold, gun = name }
	end
	local gun = o.gun
	if gun then
		gun.Parent = if down or humanoid.Health <= 0 or root:GetAttribute("Hidden") then nil else workspace
		if gun.Parent then gun:PivotTo(o.pose.hold) end
	end
	-- A new shot since last time?
	local shots = (root:GetAttribute("Shots") :: number?) or 0
	if shots > o.shots and g then
		o.lit = 0.045
		if player == me then
			Rigs.kick = math.min(0.16, Rigs.kick + g.kick)
			mark(root, humanoid, g, shots)
		end
	end
	o.shots = shots
	local lit = o.lit > 0 and g ~= nil
	o.flash.Transparency = if lit then 0.25 else 1
	(o.flash:FindFirstChildOfClass("PointLight") :: PointLight).Enabled = lit
	if lit and g then o.flash.CFrame = o.pose.hold * CFrame.new(g.muzzle + Vector3.zAxis * -0.15) end
	o.lit -= dt
end

RunService:BindToRenderStep("Bodies", Enum.RenderPriority.Last.Value, function(dt)
	for _, player in Players:GetPlayers() do
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = c and c:FindFirstChildOfClass("Humanoid")
		if root and humanoid and not root:GetAttribute("Monster") then
			draw(player, root, humanoid, math.min(dt, 0.1))
		else
			drop(player)
		end
	end
end)
