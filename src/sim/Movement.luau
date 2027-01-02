--!strict
-- Walking, sprinting, crouching and the flashlight switch. Anything that changes lives in attributes on the body, so a correction rolls it back.
local Arms = require(script.Parent.Parent.Arms)
local Config = require(script.Parent.Parent.Config)
local K = Enum.KeyCode
local group = {}

group.Actions = {
	{ Name = "SprintAction", Keys = { K.LeftShift } }, -- held
	{ Name = "SprintToggleAction", Keys = { K.ButtonL3 } }, -- controller and phone: press once, stops when you do
	{ Name = "CrouchAction", Keys = { K.C, K.LeftControl, K.ButtonB } },
	{ Name = "LightAction", Keys = { K.F, K.ButtonR3 } },
}

local function pressed(root: BasePart, context: Instance, name: string): (boolean, boolean)
	local action = context:FindFirstChild(name) :: InputAction?
	local held = action ~= nil and action:GetState() == true
	local was = root:GetAttribute(name) == true
	root:SetAttribute(name, held)
	return held, held and not was
end

function group.SimulatePlayer(_player: Player, humanoid: Humanoid, root: BasePart, context: Instance, dt: number)
	if root:GetAttribute("Monster") == true then return end -- Monster.luau moves those
	local held = pressed(root, context, "SprintAction")
	local _, latch = pressed(root, context, "SprintToggleAction")
	local _, duck = pressed(root, context, "CrouchAction")
	local _, flick = pressed(root, context, "LightAction")
	local now, down = time(), root:GetAttribute("Down") == true
	local crouch, run = root:GetAttribute("Crouch") == true, root:GetAttribute("Running") == true
	local breath: number, rest: number = (root:GetAttribute("Breath") :: number?) or Config.sprintFor, (root:GetAttribute("RestAt") :: number?) or 0
	local worn = root:GetAttribute("Worn") == true

	if flick then root:SetAttribute("Light", root:GetAttribute("Light") ~= true) end
	if duck and not down then crouch = not crouch end
	local move, ahead = humanoid.MoveDirection, root.CFrame.LookVector
	local forward = move.Magnitude > 0.1 and move:Dot(Vector3.new(ahead.X, 0, ahead.Z)) > 0.3
	if latch then run = not run end
	if not forward then run = false end

	local sprint = (held or run) and forward and not worn and not down
	if sprint then
		crouch = false
		breath = math.max(0, breath - dt)
		rest = now + Config.restAfter
		if breath <= 0 then
			worn, run = true, false
		end
	elseif now >= rest then
		breath = math.min(Config.sprintFor, breath + dt * Config.sprintFor / Config.rest)
		if breath >= Config.tired then worn = false end
	end
	local pace = if down then Config.crawl elseif sprint then Config.sprint elseif crouch then Config.crouch else Config.walk
	if root:GetAttribute("Perk") == "feet" and not down then
		pace *= Arms.boost.feet
	end
	pace *= (root:GetAttribute("Pace") :: number?) or 1
	if root:GetAttribute("Aiming") == true and not down then
		pace *= Config.aiming
	end
	if root:GetAttribute("Hidden") then pace = 0 end
	humanoid.WalkSpeed = pace

	root:SetAttribute("Crouch", crouch)
	root:SetAttribute("Running", run)
	root:SetAttribute("Sprinting", sprint)
	root:SetAttribute("Breath", breath)
	root:SetAttribute("RestAt", rest)
	root:SetAttribute("Worn", worn)
end

return group
