--!strict
-- Guns in your hands: which one, aiming, firing, reloading and rounds. The server works out what each shot hit (src/server/Hits.luau).
-- On the body: Gun1 Gun2 (names), Slot (1 or 2), Mag1 Mag2, Spare1 Spare2, Endless (true in the lobby), Shots (counts up), Aiming, ReloadAt.
local RunService = game:GetService("RunService")
local Arms = require(script.Parent.Parent.Arms)
local Config = require(script.Parent.Parent.Config)
local K = Enum.KeyCode
local group = {}

group.Actions = {
	{ Name = "FireAction", Keys = { K.MouseLeftButton, K.ButtonR2 } },
	{ Name = "AimAction", Keys = { K.MouseRightButton, K.ButtonL2 } },
	{ Name = "ReloadAction", Keys = { K.R, K.ButtonX } },
	{ Name = "SwapAction", Keys = { K.Q, K.ButtonY } },
	{ Name = "LookAction", Keys = {}, Type = Enum.InputActionType.Direction3D }, -- where the camera points. View.client fires it
}
export type Shot = { player: Player, root: BasePart, from: Vector3, ways: { Vector3 }, gun: Arms.Gun, boost: number }
group.shots = {} :: { Shot } -- waiting for the server to work them out

local function number(root: BasePart, name: string, other: number): number return (root:GetAttribute(name) :: number?) or other end

-- Rounds go from what you carry into the magazine
function group.fill(mag: number, spare: number, size: number, endless: boolean): (number, number)
	if endless then return size, spare end
	local take = math.min(size - mag, spare)
	return mag + take, spare - take
end

function group.eyes(root: BasePart, humanoid: Humanoid): Vector3
	local up = if root:GetAttribute("Down") then Config.eye.down elseif root:GetAttribute("Crouch") then Config.eye.crouch else Config.eye.stand
	return root.Position + Vector3.yAxis * (up - root.Size.Y / 2 - humanoid.HipHeight)
end

function group.SimulatePlayer(player: Player, humanoid: Humanoid, root: BasePart, context: Instance, _dt: number)
	if root:GetAttribute("Monster") == true then return end
	local function read(name: string): any
		local action = context:FindFirstChild(name) :: InputAction?
		return action and action:GetState()
	end
	local function pressed(name: string): (boolean, boolean)
		local held = read(name) == true
		local was = root:GetAttribute(name) == true
		root:SetAttribute(name, held)
		return held, held and not was
	end
	local fire, pull = pressed("FireAction")
	local aim = pressed("AimAction")
	local _, load = pressed("ReloadAction")
	local _, swap = pressed("SwapAction")
	local now, slot = time(), number(root, "Slot", 1)
	local name = root:GetAttribute("Gun" .. slot) :: string?
	local g = name and Arms.guns[name]
	local able = g ~= nil and root:GetAttribute("Down") ~= true and root:GetAttribute("Dead") ~= true and not root:GetAttribute("Hidden")
	local look = read("LookAction")
	local aimed = typeof(look) == "Vector3" and look.Magnitude > 0.5 and look.Magnitude < 2 -- also false for broken numbers, and while a menu is open

	if aimed then root:SetAttribute("Look", math.round((look :: Vector3).Unit.Y * 20) / 20) end -- so others see where you point

	local done = number(root, "ReloadAt", 0)
	if swap and not root:GetAttribute("Down") and root:GetAttribute("Gun" .. (3 - slot)) then
		root:SetAttribute("Slot", 3 - slot)
		root:SetAttribute("ReloadAt", 0)
		root:SetAttribute("Aiming", false)
		root:SetAttribute("FireAt", now + 0.35)
		return
	end
	root:SetAttribute("Aiming", able and aim and aimed and root:GetAttribute("Sprinting") ~= true and done == 0)
	if not able or not g or not name then
		if done ~= 0 then root:SetAttribute("ReloadAt", 0) end
		return
	end
	local endless = root:GetAttribute("Endless") == true or (Arms.endless[name] == true and root:GetAttribute("Heist") ~= true)
	local mag, spare = number(root, "Mag" .. slot, g.mag), number(root, "Spare" .. slot, 0)
	if done > 0 then
		if now >= done then
			mag, spare = group.fill(mag, spare, g.mag, endless)
			root:SetAttribute("Mag" .. slot, mag)
			root:SetAttribute("Spare" .. slot, spare)
			root:SetAttribute("ReloadAt", 0)
		end
		return
	end
	if (load or (pull and mag <= 0)) and mag < g.mag and (endless or spare > 0) then
		root:SetAttribute("ReloadAt", now + g.reload * (if root:GetAttribute("Perk") == "hands" then Arms.boost.hands else 1))
		return
	end
	local ready = number(root, "FireAt", 0)
	if not aimed or mag <= 0 or now < ready or root:GetAttribute("Sprinting") == true or not (pull or (fire and g.auto)) then return end
	local shot = number(root, "Shots", 0) + 1
	root:SetAttribute("Mag" .. slot, mag - 1)
	root:SetAttribute("Shots", shot)
	root:SetAttribute("FireAt", math.max(ready, now - 1 / 30) + g.every)
	if RunService:IsServer() then
		table.insert(group.shots, {
			player = player,
			root = root,
			from = group.eyes(root, humanoid),
			ways = Arms.spread((look :: Vector3).Unit, g, root:GetAttribute("Aiming") == true, Arms.seed(player.UserId, shot)),
			gun = g,
			boost = if root:GetAttribute("Perk") == "trigger" then Arms.boost.trigger else 1,
		})
	end
end

return group
