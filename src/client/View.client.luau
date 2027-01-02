--!strict
-- What you see from: eye height, the sway of walking, aiming, and the kick of a gun. Also tells the simulation where you look.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Arms = require(game:GetService("ReplicatedStorage").Arms)
local Config = require(game:GetService("ReplicatedStorage").Config)
local Rigs = require(script.Parent.Rigs)
local me = Players.LocalPlayer
local camera = workspace.CurrentCamera
local eye, step = Config.eye.stand, 0
local only = RaycastParams.new()

RunService.RenderStepped:Connect(function(dt)
	camera = workspace.CurrentCamera
	local c = me.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not root or not humanoid then return end
	local down, crouch = root:GetAttribute("Down") == true, root:GetAttribute("Crouch") == true
	local stand = Config.eye.stand
	if root:GetAttribute("Monster") then -- tall, but it ducks under whatever is overhead
		local feet = root.Position - Vector3.yAxis * (root.Size.Y / 2 + humanoid.HipHeight)
		only.FilterDescendantsInstances = { c, workspace:FindFirstChild("Beasts") or c }
		local up = workspace:Raycast(feet + Vector3.yAxis * 3, Vector3.yAxis * 8, only)
		stand = math.clamp(if up then up.Distance + 3 - 1.2 else Config.monster.eye, 4, Config.monster.eye)
	end
	eye += ((if down then Config.eye.down elseif crouch then Config.eye.crouch else stand) - eye) * (1 - math.exp(-10 * dt))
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
