--!strict
-- The lobby and the round: who is host, the start board, moving everyone, rescue, and ending when everyone is down.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Config = require(Storage.Config)
local Heist = require(script.Parent.Heist)
local Hits = require(script.Parent.Hits)
local Life = require(Storage.Simulation.Life)
local Loadouts = require(script.Parent.Loadouts)
local Progress = require(Storage.Progress)
local Saves = require(script.Parent.Saves)
local Teams = require(Storage.Teams)
local State, Note = Storage.State, Storage.Note
local Lobby, Clinic, Hospital = workspace.Lobby, workspace.Clinic, workspace.Hospital

State:SetAttribute("Phase", "lobby")
State:SetAttribute("Host", 0)
State:SetAttribute("Mode", "heist")
State:SetAttribute("Level", "normal")
local MODES = {
	heist = { "HEIST", "The hospital", "Turn on computers, steal what you can, get out. Something hunts you" },
	zombies = { "ZOMBIES", "The clinic", "No monsters yet, only the map" },
}
local LEVELS =
	{ easy = { "normal", "It misses things and tires fast" }, normal = { "hard", "It learns from what you do" }, hard = { "easy", "It notices everything and rarely lets go" } }
local joined: { Player } = {}
local inside: { [Player]: boolean } = {}
local busy = false
local scores: { [number]: number } = {} -- what each team has carried out. Counted, never paid twice
local wasMonster: { [Player]: boolean } = {}

-- Who picked this team, and how many monsters people voted for
local function members(team: number): { Player }
	local l = {}
	for _, p in joined do
		if p:GetAttribute("Pick") == team then table.insert(l, p) end
	end
	return l
end
local function wanted(): number
	local votes: { number } = {}
	for _, p in joined do
		local v = p:GetAttribute("Vote") :: number?
		if v then table.insert(votes, v) end
	end
	return Teams.vote(votes)
end

local board = Lobby.StartBoard
local text = board.Gui.Text
local function draw()
	local host = joined[1]
	local mode, level = State:GetAttribute("Mode") :: string, State:GetAttribute("Level") :: string
	local m = (MODES :: any)[mode]
	Lobby.StartBoard.Prompt.ObjectText = if mode == "heist" then "Heist" else "Zombies"
	Lobby.ModeBoard.Gui.Text.Text = `{m[1]}\n{m[3]}`
	Lobby.LevelBoard.Gui.Text.Text = `Difficulty: {level}\n{(LEVELS :: any)[level][2]}`
	local lines = { `Monsters: {wanted()}` }
	for t, name in Teams.names do
		local who = members(t)
		if #who > 0 then table.insert(lines, `{name}: {#who} of {Teams.size}`) end
	end
	if #lines == 1 then table.insert(lines, "Pick a team, or the game picks") end
	for i, x in Teams.read(State:GetAttribute("Scores") :: string?) do
		if i == 1 then table.insert(lines, "\nLast heist") end
		table.insert(lines, `{Teams.names[x.team]}: ${x.worth}`)
	end
	local jobs = { "Jobs" }
	for _, j in Progress.jobs(os.time()) do
		table.insert(jobs, `{j.text}: ${j.pay}`)
	end
	Lobby.JobBoard.Gui.Text.Text = table.concat(jobs, "\n")
	Lobby.TeamBoard.Gui.Text.Text = table.concat(lines, "\n")
	text.Text = `{m[1]}\n{m[2]}\n\n{#joined} of {Config.most} here\n`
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

-- floor: where their feet go, and which way they face
local function put(player: Player, floor: CFrame)
	local root, humanoid = body(player)
	if not root or not humanoid then return end
	pcall(function() player:RequestStreamAroundAsync(floor.Position, 5) end)
	if root.Parent == nil then return end
	(root.Parent :: Model):PivotTo(floor + Vector3.yAxis * (root.Size.Y / 2 + humanoid.HipHeight + 0.1))
end

local function near(player: Player, part: BasePart, reach: number): boolean
	local root = body(player)
	return root ~= nil and (root.Position - part.Position).Magnitude <= reach
end

local function toLobby(why: string)
	Heist.stop()
	for p in inside do
		if p.Parent then
			Note:FireClient(p, why, true)
			task.spawn(function() p:LoadCharacterAsync() end)
		end
	end
	table.clear(inside)
	State:SetAttribute("Phase", "lobby")
	local list = Teams.read(State:GetAttribute("Scores") :: string?)
	if #list > 1 and list[1].worth > 0 then
		local told = if list[1].worth == list[2].worth then `It's a tie at ${list[1].worth}` else `{Teams.names[list[1].team]} made the most: ${list[1].worth}`
		task.delay(3, function()
			if State:GetAttribute("Phase") ~= "lobby" then return end
			for _, p in joined do
				Note:FireClient(p, told)
			end
		end)
	end
	draw()
end

local function start()
	if busy or State:GetAttribute("Phase") ~= "lobby" then return end
	busy = true
	State:SetAttribute("Phase", "round")
	draw()
	local heist = State:GetAttribute("Mode") == "heist"
	local going: { Player } = {}
	for _, p in joined do
		local root, humanoid = body(p)
		if root and humanoid and humanoid.Health > 0 then table.insert(going, p) end
	end
	local spots: { Instance } = (if heist then Hospital else Clinic).Markers.Spawns:GetChildren()
	local split: Teams.Split? = nil
	if heist then
		local list: { Teams.Person } = {}
		for i, p in going do
			list[i] = { id = p, pick = p:GetAttribute("Pick") :: number?, was = wasMonster[p] }
		end
		split = Teams.split(list, wanted(), function(): number return math.random() end)
	end
	local thieves: { Player } = {}
	table.clear(scores)
	table.clear(wasMonster)
	for _, p in going do
		local team = split and split.team[p]
		p:SetAttribute("Team", team)
		if team then scores[team] = 0 end
		if not split or team then table.insert(thieves, p) end
	end
	if split then
		State:SetAttribute("Scores", Teams.write(scores))
		Heist.begin(thieves, State:GetAttribute("Level") :: string, nil, split.monsters, split.computers)
	end
	local waits = 0
	local function go(p: Player, floor: CFrame, after: (() -> ())?)
		waits += 1
		task.spawn(function()
			put(p, floor)
			if after then after() end
			waits -= 1
		end)
	end
	for i, p in thieves do
		inside[p] = true
		local spot = spots[(i - 1) % #spots + 1] :: BasePart
		local job = `Get {State:GetAttribute("Need")} computers working, then get out`
		if split and split.team[p] then
			local team, mates = split.team[p], {}
			for other, t in split.team do
				if t == team and other ~= p then table.insert(mates, (other :: Player).DisplayName) end
			end
			if #thieves > 1 then job = `You're on {Teams.names[team]}{if #mates > 0 then " with " .. table.concat(mates, ", ") else ", on your own"}. {job}` end
			for friend, t in split.infected do -- only a team that picked each other hears about it
				if t ~= team or p:GetAttribute("Pick") ~= t then continue end
				task.delay(4.5, function() Note:FireClient(p, `{(friend :: Player).DisplayName} has been infected, and is evolving`) end)
			end
		end
		Note:FireClient(p, if heist then job else "The clinic", true)
		go(p, spot.CFrame - Vector3.yAxis * spot.Size.Y / 2, if heist then nil else function() Loadouts.wear(p, false) end)
	end
	for i, p in if split then split.monsters else {} do
		wasMonster[p] = true
		Note:FireClient(p, "You've been infected. Stop them from getting out", true)
		go(p, CFrame.new(Heist.den(i)))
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
for _, b in { { Lobby.ModeBoard, "Mode" }, { Lobby.LevelBoard, "Level" } } do
	local part, what = b[1] :: any, b[2] :: string
	part.Prompt.Triggered:Connect(function(player)
		if player ~= joined[1] or State:GetAttribute("Phase") ~= "lobby" or not near(player, part, 20) then return end
		local now = State:GetAttribute(what) :: string
		State:SetAttribute(what, if what == "Mode" then (if now == "heist" then "zombies" else "heist") else (LEVELS :: any)[now][1])
		draw()
	end)
end
-- It's over for somebody: save it, and show them what it was worth once they're back in the lobby
local results: { [Player]: any } = {}
Heist.pack = Saves.pack
Heist.skill = Saves.skill
Heist.done = function(player, r)
	local sum = Saves.finish(player, r)
	if sum and player.Parent then results[player] = { out = r.out, worth = r.worth, haul = r.haul, solved = r.solved, team = r.team, sum = sum } end
	if r.out then
		local team = player:GetAttribute("Team") :: number?
		if team then
			scores[team] = (scores[team] or 0) :: number + r.worth
			State:SetAttribute("Scores", Teams.write(scores))
		end
		inside[player] = nil
		Note:FireClient(player, "You got out", true)
		task.spawn(function() player:LoadCharacterAsync() end)
	end
end
Heist.hunted = function(player, caught, seconds)
	local sum = Saves.hunted(player, caught, seconds)
	if not player.Parent then return end
	if sum then results[player] = { hunter = true, caught = caught, sum = sum } end
	Note:FireClient(player, "It's over for you", true)
	task.spawn(function() player:LoadCharacterAsync() end)
end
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
	if inside[player] or Heist.monster(player) or now - (last[player] or 0) < 0.08 then return end
	last[player] = now
	if what == "Team" or what == "Vote" then
		if typeof(pick) ~= "number" or pick % 1 ~= 0 then return end
		if what == "Vote" then
			if pick >= 1 and pick <= Teams.monsters then player:SetAttribute("Vote", pick) end
		elseif pick == 0 then
			player:SetAttribute("Pick", nil)
		elseif Teams.names[pick] and player:GetAttribute("Pick") ~= pick then
			if #members(pick) >= Teams.size then return Note:FireClient(player, `{Teams.names[pick]} is full`) end
			player:SetAttribute("Pick", pick)
		end
		return draw()
	end
	if (what == "Buy" or what == "Sell" or what == "Bring" or what == "Class") and typeof(pick) == "string" then
		local why = Saves.shop(player, what :: string, pick)
		if why then Note:FireClient(player, why) end
	else
		Loadouts.choose(player, what, pick)
	end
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
		if began[by] and os.clock() - began[by] > Config.revive - 0.3 and able(by) then
			Life.raise(player)
			local more = Heist.raised(by)
			if more > 0 then Life.mend(player, Config.revived + more) end
		end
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
	task.spawn(Saves.join, player, function(words) Note:FireClient(player, words) end)
	player.CharacterAdded:Connect(function(character)
		task.spawn(rescuable, player, character)
		plain(character)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- Crew.client writes the names
		character:WaitForChild("HumanoidRootPart")
		Loadouts.wear(player, true)
		if results[player] then
			Storage.Result:FireClient(player, results[player])
			results[player] = nil
		end
		humanoid.Died:Connect(function()
			Heist.died(player)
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
	Heist.gone(player) -- before saving: leaving in the middle counts as not getting out
	inside[player], last[player], results[player], wasMonster[player] = nil, nil, nil, nil
	rehost()
	Saves.leave(player)
end)
Saves.start()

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
	if os.clock() - since > (if any then 4 else 1) then
		toLobby(if State:GetAttribute("Mode") == "heist" then (if next(inside) then "It got you" else "The heist is over") else "Everyone went down")
	end
end
