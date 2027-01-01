--!strict
-- What you see from: eye height, the sway of walking, and flashlights. Only reads the simulation, never changes it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage").Config)
local me = Players.LocalPlayer
local camera = workspace.CurrentCamera
local eye, step = Config.eye.stand, 0
local beams: { [Player]: BasePart } = {}

local function beam(player: Player): BasePart
	local b = beams[player]
	if b then return b end
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = "Flashlight", true, false, false, false, 1, Vector3.one * 0.2
	for _, v in { { Config.light.angle, Config.light.bright, true }, { 30, Config.light.bright * 1.2, false } } do -- a wide soft spill and a hot middle
		local l = Instance.new("SpotLight")
		l.Face, l.Angle, l.Brightness, l.Range, l.Color, l.Shadows =
			Enum.NormalId.Front, v[1] :: number, v[2] :: number, math.min(120, Config.light.range), Color3.fromRGB(255, 243, 220), v[3] :: boolean
		l.Parent = p
	end
	p.Parent = workspace
	beams[player] = p
	return p
end
Players.PlayerRemoving:Connect(function(p)
	if beams[p] then
		beams[p]:Destroy()
		beams[p] = nil
	end
end)

RunService.RenderStepped:Connect(function(dt)
	camera = workspace.CurrentCamera
	camera.FieldOfView = Config.view
	for _, player in Players:GetPlayers() do
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = c and c:FindFirstChildOfClass("Humanoid")
		local b = beam(player)
		local on = root ~= nil and humanoid ~= nil and humanoid.Health > 0 and root:GetAttribute("Light") == true
		for _, l in b:GetChildren() do
			(l :: SpotLight).Enabled = on
		end
		if not c or not root or not humanoid then continue end
		if player == me then
			local down, crouch = root:GetAttribute("Down") == true, root:GetAttribute("Crouch") == true
			eye += ((if down then Config.eye.down elseif crouch then Config.eye.crouch else Config.eye.stand) - eye) * (1 - math.exp(-10 * dt))
			local v = root.AssemblyLinearVelocity
			local pace = Vector3.new(v.X, 0, v.Z).Magnitude
			step += pace * dt * 0.95
			local sway = math.min(1, pace / Config.sprint) * 0.14
			humanoid.CameraOffset =
				Vector3.new(math.cos(step / 2) * sway * 0.6, eye - root.Size.Y / 2 - humanoid.HipHeight - 1.5 - (root.Size.Y - 2) / 2 + math.abs(math.sin(step / 2)) * sway, 0)
			b.CFrame = camera.CFrame * CFrame.new(0.7, -0.7, 0) * CFrame.Angles(0, math.rad(1), 0)
		else
			local head = c:FindFirstChild("Head") :: BasePart?
			b.CFrame = root.CFrame.Rotation + (head or root).Position + root.CFrame.LookVector * 0.9
		end
	end
end)
