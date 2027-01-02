--!strict
-- Draws the monster over the plain block the server moves, smoothly, with its own voice and footsteps. Looks and sounds only.
local RunService = game:GetService("RunService")
local BeastPose = require(script.Parent.BeastPose)
local me = game:GetService("Players").LocalPlayer
local Kit = game:GetService("ReplicatedStorage"):WaitForChild("Kit")
local IDS = {
	claw_1 = "rbxassetid://137605678657519",
	claw_2 = "rbxassetid://120510572598320",
	claw_3 = "rbxassetid://90006840339995",
	claw_4 = "rbxassetid://74540942988055",
	growl = "rbxassetid://75339889115876",
	snarl = "rbxassetid://125329748459840",
	jaw = "rbxassetid://72879003232855",
	breath_1 = "rbxassetid://106125486774975",
	breath_2 = "rbxassetid://126494600452077",
	boot_1 = "rbxassetid://79912084733849",
	boot_2 = "rbxassetid://73162777470466",
	boot_3 = "rbxassetid://137022972502199",
	boot_4 = "rbxassetid://136205273237800",
}
type One = {
	part: BasePart,
	model: Model,
	skin: MeshPart,
	bones: { [string]: Bone },
	rest: { [string]: CFrame },
	pose: BeastPose.Beast,
	at: Vector3,
	yaw: number,
	speed: number,
	swing: number,
	hits: number,
	leaps: number,
	leap: number,
	flinches: number,
	flinch: number,
	cries: number,
	fall: number,
	walked: number,
	quiet: number,
}
local all: { [BasePart]: One } = {}

local function play(name: string, from: BasePart, volume: number, speed: number, far: number)
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed = (IDS :: any)[name], volume, speed * (0.95 + math.random() * 0.1)
	s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance, s.Parent = Enum.RollOffMode.InverseTapered, 12, far, from
	s.Ended:Once(function() s:Destroy() end)
	task.delay(12, function() s:Destroy() end)
	s:Play()
end
local function number(part: BasePart, name: string): number return (part:GetAttribute(name) :: number?) or 0 end

local function make(part: BasePart): One
	local model = Kit.Beasts.Alpha:Clone() :: Model
	local skin = model:FindFirstChild("Skin") :: MeshPart
	local bones: { [string]: Bone }, rest: { [string]: CFrame }, joints: { [string]: Vector3 } = {}, {}, {}
	for _, d in skin:GetDescendants() do
		if d:IsA("Bone") then
			bones[d.Name], rest[d.Name] = d, d.CFrame
		end
	end
	for name, b in bones do -- where each joint is above the floor, in the model's own space
		local p, up = b.Position, b.Parent
		while up and up:IsA("Bone") and up.Name ~= "root" do
			p += up.Position
			up = up.Parent
		end
		joints[name] = p
	end
	model.Parent = workspace
	local _, yaw = part.CFrame:ToOrientation()
	return {
		part = part,
		model = model,
		skin = skin,
		bones = bones,
		rest = rest,
		pose = BeastPose.new(joints),
		at = part.Position - Vector3.yAxis * part.Size.Y / 2,
		yaw = yaw,
		speed = 0,
		swing = 0,
		hits = number(part, "Hit"),
		leaps = number(part, "Leap"),
		leap = 0,
		flinches = number(part, "Flinch"),
		flinch = 0,
		cries = number(part, "Cries"),
		fall = 0,
		walked = 0,
		quiet = 4,
	}
end

-- Your own claws, across your screen
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.ScreenInsets, gui.Parent = "Claws", false, Enum.ScreenInsets.None, me:WaitForChild("PlayerGui")
local marks: { Frame } = {}
for i = 1, 4 do
	local f = Instance.new("Frame")
	f.AnchorPoint, f.Position, f.Size, f.Rotation = Vector2.new(0.5, 0.5), UDim2.fromScale(0.32 + i * 0.08, 0.5), UDim2.new(0, 7, 0.62, 0), 24
	f.BackgroundColor3, f.BorderSizePixel, f.BackgroundTransparency, f.Parent = Color3.fromRGB(150, 18, 12), 0, 1, gui
	marks[i] = f
end
local function slash(k: number) -- 1 as it starts, 0 when it's over
	for i, f in marks do
		local come = math.clamp((1 - k) * 5 - i * 0.25, 0, 1)
		f.Size = UDim2.new(0, 7 - i, 0.62 * come, 0)
		f.BackgroundTransparency = if k <= 0 or come <= 0 then 1 else 1 - math.min(0.7, k)
	end
end

local function draw(part: BasePart, o: One, dt: number)
	local mine = part:GetAttribute("Owner") == me.UserId and part:GetAttribute("Dead") ~= true
	local from: BasePart = if mine then part else o.skin
	o.model.Parent = if mine then nil else workspace
	local goal = part.Position - Vector3.yAxis * part.Size.Y / 2
	local was = o.at
	o.at = if (goal - o.at).Magnitude > 25 then goal else o.at:Lerp(goal, 1 - math.exp(-11 * dt))
	local _, yaw = part.CFrame:ToOrientation()
	o.yaw += math.atan2(math.sin(yaw - o.yaw), math.cos(yaw - o.yaw)) * (1 - math.exp(-10 * dt))
	local moved = Vector3.new(o.at.X - was.X, 0, o.at.Z - was.Z).Magnitude / dt
	o.speed += (math.min(50, moved) - o.speed) * (1 - math.exp(-9 * dt))
	local function new(name: string, had: number): (boolean, number)
		local n = number(part, name)
		return n > had, n
	end
	local hit, leap, sore, cry
	hit, o.hits = new("Hit", o.hits)
	leap, o.leaps = new("Leap", o.leaps)
	sore, o.flinches = new("Flinch", o.flinches)
	cry, o.cries = new("Cries", o.cries)
	o.swing = if hit then 1 else math.max(0, o.swing - dt / 0.85)
	o.leap = if leap then 0.5 else math.max(0, o.leap - dt)
	o.flinch = if sore then 1 else math.max(0, o.flinch - dt * 4)
	local dead = part:GetAttribute("Dead") == true
	if dead and o.fall == 0 then play("snarl", from, 1, 0.6, 260) end
	o.fall = if dead then math.min(1, o.fall + dt * 1.3) else 0
	if hit then play("claw_" .. math.random(4), from, 0.8, 0.9, 130) end
	if cry then play((part:GetAttribute("Cry") :: string?) or "growl", from, 1, 0.85, 320) end
	o.walked += o.speed * dt
	if o.walked > 7.5 and not dead then
		o.walked = 0
		play("boot_" .. math.random(4), from, 0.75, 0.55, 150)
	end
	o.quiet -= dt
	if o.quiet < 0 and not dead then
		o.quiet = 5 + math.random() * 6
		play("breath_" .. math.random(2), from, 0.6, 0.8, 90)
	end

	if mine then return slash(o.swing) end
	local eye = workspace.CurrentCamera.CFrame.Position
	local base = CFrame.new(o.at) * CFrame.Angles(0, o.yaw, 0)
	local see = base:PointToObjectSpace(eye) -- -Z is ahead of it
	local far = (eye - o.at).Magnitude
	o.skin.CFrame = base * CFrame.new(0, 6.112, 0)
	if far > 260 then return end
	local pose = BeastPose.step(o.pose, {
		speed = o.speed,
		back = false,
		leap = o.leap > 0,
		stun = false,
		swing = o.swing,
		flinch = o.flinch,
		fall = o.fall,
		look = if far < 70 then math.atan2(-see.X, -see.Z) else 0,
		near = math.clamp(1 - (far - 12) / 30, 0, 1),
		room = math.max(4, (part:GetAttribute("Room") :: number?) or 13),
	}, dt)
	for name, c in pose do
		local b = o.bones[name]
		if b then b.Transform = c end
	end
end
RunService.RenderStepped:Connect(function(dt)
	local folder = workspace:FindFirstChild("Beasts")
	for part, o in all do
		if part.Parent ~= folder then
			o.model:Destroy()
			if part:GetAttribute("Owner") == me.UserId then slash(0) end
			all[part] = nil
		end
	end
	for _, p in if folder then folder:GetChildren() else {} do
		local part = p :: BasePart
		local o = all[part] or make(part)
		all[part] = o
		draw(part, o, math.min(dt, 0.1))
	end
end)
