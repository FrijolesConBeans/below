--!strict
-- The one entry point for gameplay. The server runs it for real, each player's device runs ahead of it, and the server corrects the device.
-- Mechanics go in the group modules, not here.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CONTEXT = "GameplayContext"
local GROUPS: { any } = { require(script.Life), require(script.Movement), require(script.Guns), require(script.Monster) }
local module = {}

local function ensureInput(player: Player)
	local context = player:FindFirstChild(CONTEXT)
	if context then return end
	local new = Instance.new("InputContext")
	new.Name = CONTEXT
	for _, group in GROUPS do
		for _, spec in group.Actions or {} do
			local action = Instance.new("InputAction")
			action.Name, action.Type = spec.Name, spec.Type or Enum.InputActionType.Bool
			for _, key in spec.Keys do
				local b = Instance.new("InputBinding")
				b.KeyCode, b.Parent = key, action
			end
			local touch = Instance.new("InputBinding") -- the buttons on a phone screen fire this one
			touch.Name, touch.Type, touch.Parent = "Touch", Enum.InputBindingType.Scriptable, action
			action.Parent = new
		end
	end
	new.Parent = player
end

function module.Simulate(dt: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local context = player:FindFirstChild(CONTEXT)
		if not root or not humanoid or not context then continue end
		if RunService:GetPredictionStatus(root) == Enum.PredictionStatus.None then continue end
		for _, group in GROUPS do
			group.SimulatePlayer(player, humanoid, root, context, dt)
		end
	end
end

local started = false
function module.Start()
	if started then return end
	started = true
	for _, group in GROUPS do
		if group.Start then group.Start() end
	end
	if RunService:IsServer() then
		Players.PlayerAdded:Connect(ensureInput)
		for _, player in Players:GetPlayers() do
			ensureInput(player)
		end
	end
	RunService:BindToSimulation(module.Simulate)
end

return module
