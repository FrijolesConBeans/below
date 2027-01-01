--!strict
-- The lobby and the round: who is host, the start board, moving everyone, rescue, and ending when everyone is down.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Config = require(Storage.Config)
local Hits = require(script.Parent.Hits)
local Life = require(Storage.Simulation.Life)
local Loadouts = require(script.Parent.Loadouts)
local State, Note = Storage.State, Storage.Note
local Lobby, Clinic = workspace.Lobby, workspace.Clinic

State:SetAttribute("Phase", "lobby")
State:SetAttribute("Host", 0)
local joined: { Player } = {}
local inside: { [Player]: boolean } = {}
local busy = false

local board = Lobby.StartBoard
local text = board.Gui.Text
local function draw()
	local host = joined[1]
	text.Text = `ZOMBIES\nThe clinic\n\n{#joined} of {Config.most} here\n`
		.. (if State:GetAttribute("Phase") ~= "lobby" then "A round is running" elseif host then `{host.DisplayName} can start` else "")
end
local function rehost()
	State:SetAttribute("Host", if joined[1] then joined[1].UserId else 0)
	draw()
end

local function body(player: Player): (BasePart?, Humanoid?)
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?, c and c:FindFirstChildOfClass("Humanoid")
end

local function put(player: Player, spots: { Instance }, n: number)
	local root, humanoid = body(player)
	if not root or not humanoid then return end
	local spot = spots[(n - 1) % #spots + 1] :: BasePart
	pcall(function() player:RequestStreamAroundAsync(spot.Position, 5) end)
	if root.Parent == nil then return end
	local up = spot.Position.Y - spot.Size.Y / 2 + root.Size.Y / 2 + humanoid.HipHeight + 0.1
	(root.Parent :: Model):PivotTo(CFrame.new(spot.Position.X, up, spot.Position.Z) * spot.CFrame.Rotation)
end

local function near(player: Player, part: BasePart, reach: number): boolean
	local root = body(player)
	return root ~= nil and (root.Position - part.Position).Magnitude <= reach
end

local function toLobby(why: string)
	for p in inside do
		if p.Parent then
			Note:FireClient(p, why, true)
			task.spawn(function() p:LoadCharacterAsync() end)
		end
	end
	table.clear(inside)
	State:SetAttribute("Phase", "lobby")
	draw()
end

local function start()
	if busy or State:GetAttribute("Phase") ~= "lobby" then return end
	busy = true
	State:SetAttribute("Phase", "round")
	draw()
	local spots = Clinic.Markers.Spawns:GetChildren()
	local waits = 0
	for i, p in table.clone(joined) do
		inside[p] = true
		Note:FireClient(p, "The clinic", true)
		waits += 1
		task.spawn(function()
			put(p, spots, i)
			Loadouts.wear(p, false)
			waits -= 1
		end)
	end
	local limit = os.clock() + 8
	while waits > 0 and os.clock() < limit do
		task.wait()
	end
	busy = false
end

board.Prompt.Triggered:Connect(function(player)
	if player == joined[1] and near(player, board, 20) then start() end
end)
Clinic.Gates.ExitDoor.Prompt.Triggered:Connect(function(player)
	if player == joined[1] and not busy and near(player, Clinic.Gates.ExitDoor, 20) then toLobby("Back in the lobby") end
end)

-- The gun room, the shop and the dressing table. Only while you're in the lobby
for _, child in Lobby.Markers.HallGuns:GetChildren() do
	local spot = child :: any
	spot.Prompt.Triggered:Connect(function(player)
		if not inside[player] and near(player, spot, 14) then Loadouts.take(player, spot:GetAttribute("Gun") :: string) end
	end)
end
local last: { [Player]: number } = {}
Storage.Choose.OnServerEvent:Connect(function(player, what: unknown, pick: unknown)
	local now = os.clock()
	if inside[player] or now - (last[player] or 0) < 0.08 then return end
	last[player] = now
	Loadouts.choose(player, what, pick)
end)
RunService.PostSimulation:Connect(function() Hits.work(inside) end)

-- Nobody sees the Roblox body, only the man drawn over it. It still takes the hits
local function plain(character: Model)
	local function hide(d: Instance)
		if d:IsA("BasePart") or d:IsA("Decal") then d.Transparency = 1 end
		if d:IsA("BasePart") then d.CastShadow = false end
	end
	for _, d in character:GetDescendants() do
		hide(d)
	end
	character.DescendantAdded:Connect(hide)
end

-- Rescue: hold the button next to a friend who is down. The server times it, so a cheat can't skip the wait.
local function rescuable(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText = "Rescue", "Help up", player.DisplayName
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Enabled = Config.revive, Config.reach, false, false
	prompt.KeyboardKeyCode, prompt.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
	prompt.Parent = root
	local began: { [Player]: number } = {}
	local function able(by: Player): boolean
		local r = body(by)
		return by ~= player and root:GetAttribute("Down") == true and r ~= nil and r:GetAttribute("Down") ~= true and near(by, root, Config.reach + 4)
	end
	prompt.PromptButtonHoldBegan:Connect(function(by)
		if able(by) then began[by] = os.clock() end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(by)
		task.delay(0.2, function() began[by] = nil end)
	end)
	prompt.Triggered:Connect(function(by)
		if began[by] and os.clock() - began[by] > Config.revive - 0.3 and able(by) then Life.raise(player) end
	end)
	root:GetAttributeChangedSignal("Down"):Connect(function()
		prompt.Enabled = root:GetAttribute("Down") == true
		if prompt.Enabled then
			for other in inside do
				if other ~= player then Note:FireClient(other, `{player.DisplayName} is down`) end
			end
		end
	end)
	while root.Parent do
		local helped = false
		for by in began do
			if able(by) then
				helped = true
			else
				began[by] = nil
			end
		end
		if (root:GetAttribute("Helped") == true) ~= helped then root:SetAttribute("Helped", helped) end
		task.wait(0.1)
	end
end

local function connected(player: Player)
	table.insert(joined, player)
	Loadouts.join(player)
	rehost()
	player.CharacterAdded:Connect(function(character)
		task.spawn(rescuable, player, character)
		plain(character)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		character:WaitForChild("HumanoidRootPart")
		Loadouts.wear(player, true)
		humanoid.Died:Connect(function()
			inside[player] = nil
			task.wait(3)
			if player.Parent and player.Character == character then player:LoadCharacterAsync() end
		end)
	end)
	player:LoadCharacterAsync()
	if State:GetAttribute("Phase") == "round" then Note:FireClient(player, "A round is running. You go in with the next one.") end
end
local function added(player: Player)
	if player.Presence == Enum.PlayerPresence.Connected then return connected(player) end
	local c: RBXScriptConnection
	c = player:GetPropertyChangedSignal("Presence"):Connect(function()
		if player.Presence == Enum.PlayerPresence.Connected then
			c:Disconnect()
			connected(player)
		end
	end)
end
Players.PlayerAdded:Connect(added)
for _, p in Players:GetPlayers() do
	task.spawn(added, p)
end
Players.PlayerRemoving:Connect(function(player)
	local i = table.find(joined, player)
	if i then table.remove(joined, i) end
	inside[player] = nil
	last[player] = nil
	rehost()
end)

-- Studio only: a red pad by the first spawn that takes health, until there are monsters to do it
if RunService:IsStudio() then
	local spot = Clinic.Markers.Spawns:GetChildren()[1] :: BasePart
	local pad = Instance.new("Part")
	pad.Name, pad.Anchored, pad.CanCollide, pad.Size, pad.Material, pad.Color = "TestHurt", true, false, Vector3.new(4, 0.2, 4), Enum.Material.Neon, Color3.fromRGB(120, 20, 14)
	pad.Position = Vector3.new(spot.Position.X + 6, spot.Position.Y - spot.Size.Y / 2 + 0.1, spot.Position.Z + 14)
	pad.Parent = Clinic
	task.spawn(function()
		while task.wait(0.5) do
			for p in inside do
				local root = body(p)
				if root and math.abs(root.Position.X - pad.Position.X) < 2.5 and math.abs(root.Position.Z - pad.Position.Z) < 2.5 and root:GetAttribute("Down") ~= true then
					Life.hurt(p, 15)
				end
			end
		end
	end)
end

-- Everyone down or gone: the round is over
local since: number? = nil
while task.wait(0.25) do
	if State:GetAttribute("Phase") ~= "round" or busy then
		since = nil
		continue
	end
	local up, any = false, false
	for p in inside do
		local root = body(p)
		if root then
			any = true
			if root:GetAttribute("Down") ~= true or root:GetAttribute("Perk") == "wind" then up = true end -- Second wind still gets them up
		end
	end
	if up then
		since = nil
		continue
	end
	since = since or os.clock()
	if os.clock() - since > (if any then 4 else 1) then toLobby("Everyone went down") end
end
