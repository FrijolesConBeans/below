--!strict
-- What you see from: eye height, the sway of walking, aiming, the kick of a gun, and flashlights. Also tells the simulation where you look.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Arms = require(game:GetService("ReplicatedStorage").Arms)
local Config = require(game:GetService("ReplicatedStorage").Config)
local Rigs = require(script.Parent.Rigs)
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
			local g = Arms.guns[tostring(root:GetAttribute("Gun" .. tostring(root:GetAttribute("Slot") or 1)))]
			Rigs.aim += ((if root:GetAttribute("Aiming") == true and g then 1 else 0) - Rigs.aim) * (1 - math.exp(-14 * dt))
			camera.FieldOfView = Config.view / (1 + ((if g then g.zoom else 1) - 1) * Rigs.aim)
			if root:GetAttribute("Hidden") then
				humanoid.CameraOffset += Vector3.new(0, 0, -0.9)
			end
			b.CFrame = camera.CFrame * CFrame.new(0.7, -0.7, 0) * CFrame.Angles(0, math.rad(1), 0)
		else
			local head = c:FindFirstChild("Head") :: BasePart?
			b.CFrame = root.CFrame.Rotation + (head or root).Position + root.CFrame.LookVector * 0.9
		end
	end
end)

-- The kick: taken off before Roblox moves the camera and put back after, so it never adds up
local CAM = Enum.RenderPriority.Camera.Value
local applied: CFrame? = nil
RunService:BindToRenderStep("KickOff", CAM - 2, function()
	if applied then
		camera.CFrame *= applied:Inverse()
		applied = nil
	end
end)
RunService:BindToRenderStep("KickOn", CAM + 3, function(dt)
	Rigs.kick *= math.exp(-9 * dt)
	if Rigs.kick > 0.0005 then
		local turn = CFrame.Angles(Rigs.kick, math.sin(step + Rigs.kick * 90) * Rigs.kick * 0.25, 0)
		camera.CFrame *= turn
		applied = turn
	end
	local context = me:FindFirstChild("GameplayContext")
	local look = context and context:FindFirstChild("LookAction")
	local touch = look and look:FindFirstChild("Touch") :: InputBinding?
	if touch then touch:Fire(if Rigs.open then Vector3.zero else camera.CFrame.LookVector) end
end)
