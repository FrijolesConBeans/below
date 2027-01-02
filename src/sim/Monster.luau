--!strict
-- Somebody playing as the monster: walking, running, the claws, the leap and putting the lights out. What a swing hits is up to src/server/Heist.luau.
-- On the body: Monster (true), EvolveUntil, Claws Leaps Darks (count up), ClawAt LeapAt DarkAt (when each is ready again), LeapUntil.
local Config = require(script.Parent.Parent.Config)
local C = Config.monster
local group = {}

function group.SimulatePlayer(_player: Player, humanoid: Humanoid, root: BasePart, context: Instance, dt: number)
	if root:GetAttribute("Monster") ~= true then return end
	local function number(name: string): number return (root:GetAttribute(name) :: number?) or 0 end
	local function pressed(name: string): (boolean, boolean)
		local action = context:FindFirstChild(name) :: InputAction?
		local held = action ~= nil and action:GetState() == true
		local was = root:GetAttribute(name) == true
		root:SetAttribute(name, held)
		return held, held and not was
	end
	local held = pressed("SprintAction")
	local _, latch = pressed("SprintToggleAction")
	local claw = pressed("FireAction")
	local _, leap = pressed("AimAction")
	local _, dark = pressed("LightAction")
	local now = time()
	if now < number("EvolveUntil") then
		humanoid.WalkSpeed = 0
		return
	end
	local function again(name: string, ready: string, wait: number)
		root:SetAttribute(name, number(name) + 1)
		root:SetAttribute(ready, now + wait)
	end
	if claw and now >= number("ClawAt") then again("Claws", "ClawAt", C.every) end
	if leap and now >= number("LeapAt") then
		again("Leaps", "LeapAt", C.lungeEvery)
		root:SetAttribute("LeapUntil", now + C.lungeFor)
	end
	if dark and now >= number("DarkAt") then again("Darks", "DarkAt", C.darkEvery) end

	local move, ahead = humanoid.MoveDirection, root.CFrame.LookVector
	local forward = move.Magnitude > 0.1 and move:Dot(Vector3.new(ahead.X, 0, ahead.Z)) > 0.3
	local run = root:GetAttribute("Running") == true
	if latch then run = not run end
	if not forward then run = false end
	local wind: number, worn = (root:GetAttribute("Breath") :: number?) or C.wind, root:GetAttribute("Worn") == true
	local sprint = (held or run) and forward and not worn
	if sprint then
		wind = math.max(0, wind - dt)
		if wind <= 0 then
			worn, run = true, false
		end
	else
		wind = math.min(C.wind, wind + dt * C.wind / C.rest)
		if wind >= 2 then worn = false end
	end
	humanoid.WalkSpeed = if now < number("LeapUntil") then C.lunge elseif sprint then C.sprint else C.walk
	root:SetAttribute("Running", run)
	root:SetAttribute("Sprinting", sprint)
	root:SetAttribute("Breath", wind)
	root:SetAttribute("Worn", worn)
end
return group
