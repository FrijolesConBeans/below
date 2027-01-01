--!strict
-- The light in the air: a little in the lobby, next to none in the clinic. And the tubes that won't stay on.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local CLINIC, LOBBY = Lighting.Ambient, Color3.new(0.06, 0.066, 0.06)
local lobby = workspace:WaitForChild("Lobby") :: Instance

RunService.Heartbeat:Connect(function(dt)
	local there = workspace.CurrentCamera.CFrame.X > 1200 -- the lobby stands 1500 studs away from the clinic
	Lighting.Ambient = Lighting.Ambient:Lerp(if there then LOBBY else CLINIC, math.min(1, dt * 3))
end)

local function set(lamp: BasePart, on: boolean)
	lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	lamp.Color = if on then Color3.fromRGB(222, 236, 222) else Color3.fromRGB(96, 100, 92)
	for _, l in lamp:GetChildren() do
		if l:IsA("Light") then l.Enabled = on end
	end
end
local function each(on: boolean)
	local lamps = lobby:FindFirstChild("Lamps")
	if not lamps then return end
	for _, l in lamps:GetChildren() do -- looked up each time, because far parts come and go
		if l:GetAttribute("Mode") == "flicker" then set(l :: BasePart, on) end
	end
end
task.spawn(function()
	while true do
		each(true)
		task.wait(2 + math.random() * 7)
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
