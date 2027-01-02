--!strict
-- The light in the air: a little in the lobby, next to none in the clinic. And the tubes that won't stay on.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local CLINIC, LOBBY = Lighting.Ambient, Color3.new(0.06, 0.066, 0.06)
local HUNTING, me = Color3.new(0.34, 0.2, 0.18), game:GetService("Players").LocalPlayer
local lobby = workspace:WaitForChild("Lobby") :: Instance

RunService.Heartbeat:Connect(function(dt)
	local there = workspace.CurrentCamera.CFrame.X > 1200 -- the lobby stands 1500 studs away from the clinic
	local c = me.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local hunting = root and root:GetAttribute("Monster") -- the monster sees in the dark
	Lighting.Ambient = Lighting.Ambient:Lerp(if hunting then HUNTING elseif there then LOBBY else CLINIC, math.min(1, dt * 3))
end)

local function set(lamp: BasePart, on: boolean)
	lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	lamp.Color = if on then Color3.fromRGB(222, 236, 222) else Color3.fromRGB(96, 100, 92)
	for _, l in lamp:GetChildren() do
		if l:IsA("Light") then l.Enabled = on end
	end
end
-- Heist: now and then the monster puts out every lamp around it for a while
local State = game:GetService("ReplicatedStorage"):WaitForChild("State")
local black, blackAt = 0, Vector3.zero
State:GetAttributeChangedSignal("Dark"):Connect(function()
	black, blackAt = os.clock() + 9, (State:GetAttribute("DarkAt") :: Vector3?) or Vector3.zero
end)
local function each(on: boolean)
	local eye = workspace.CurrentCamera.CFrame.Position
	for _, map in { lobby, workspace:FindFirstChild("Hospital") or lobby } do
		local lamps = map:FindFirstChild("Lamps")
		for _, l in if lamps then lamps:GetChildren() else {} do -- looked up each time, because far parts come and go
			if not l:IsA("BasePart") or (l.Position - eye).Magnitude > 260 then continue end
			local out = os.clock() < black and (l.Position - blackAt).Magnitude < 90
			if l:GetAttribute("Mode") == "flicker" or out or l:GetAttribute("Out") then
				l:SetAttribute("Out", out or nil)
				set(l, on and not out)
			end
		end
	end
end
-- Only the lamps near you shine. Hundreds at once make a phone drop its lighting, and that shows as jumps in brightness
task.spawn(function()
	while task.wait(0.4) do
		local hospital, eye = workspace:FindFirstChild("Hospital"), workspace.CurrentCamera.CFrame.Position
		local lamps = hospital and hospital:FindFirstChild("Lamps")
		for _, l in if lamps then lamps:GetChildren() else {} do
			local d = l:FindFirstChild("Down") :: SurfaceLight?
			if d and l:GetAttribute("Mode") ~= "flicker" and not l:GetAttribute("Out") then
				local far = (l :: BasePart).Position - eye
				d.Enabled = far.Magnitude < 140 and math.abs(far.Y) < 16
			end
		end
	end
end)
task.spawn(function()
	while true do
		each(true)
		local rest = os.clock() + 2 + math.random() * 7
		repeat
			task.wait(0.3)
			if os.clock() < black + 1 then each(true) end
		until os.clock() > rest
		for _ = 1, math.random(1, 3) do -- a stutter or two, never a strobe
			each(false)
			task.wait(0.05 + math.random() * 0.1)
			each(true)
			task.wait(0.15 + math.random() * 0.3)
		end
		if math.random() < 0.35 then
			each(false)
			task.wait(0.8 + math.random() * 1.6)
		end
	end
end)
