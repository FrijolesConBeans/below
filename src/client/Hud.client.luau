--!strict
-- The little there is on screen: notes, health and breath when they matter, what to do when down, and phone buttons.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Storage = game:GetService("ReplicatedStorage")
local Arms = require(Storage.Arms)
local Config = require(Storage.Config)
local Rigs = require(script.Parent.Rigs)
local me = Players.LocalPlayer
local WHITE, RED, FONT = Color3.fromRGB(244, 245, 242), Color3.fromRGB(255, 115, 102), Font.fromEnum(Enum.Font.Gotham)

for _, t in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu } do
	task.spawn(function()
		while not pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, false) do
			task.wait(0.2)
		end
	end)
end

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end
local gui = make("ScreenGui", me:WaitForChild("PlayerGui"), { Name = "Hud", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets })
local veil = make("ScreenGui", me.PlayerGui, { Name = "Veil", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = -1 })
local black = make("Frame", veil, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BackgroundTransparency = 1, BorderSizePixel = 0 })
local hurt = make("Frame", veil, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(90, 8, 4), BackgroundTransparency = 1, BorderSizePixel = 0 })

local function label(y: UDim, size: number): TextLabel
	local l = make("TextLabel", gui, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(UDim.new(0.5, 0), y),
		Size = UDim2.new(0.8, 0, 0, size * 2.6),
		BackgroundTransparency = 1,
		TextColor3 = WHITE,
		FontFace = FONT,
		TextSize = size,
		TextWrapped = true,
		Text = "",
		TextTransparency = 1,
	})
	local edge = make("UIStroke", l, { Thickness = 1, Transparency = 1 })
	l:GetPropertyChangedSignal("TextTransparency"):Connect(function() edge.Transparency = 0.45 + 0.55 * l.TextTransparency end) -- the edge fades with the words
	return l
end
local note, state = label(UDim.new(0.2, 0), 20), label(UDim.new(0.7, 0), 20)
note.Size = UDim2.new(0.5, 0, 0, 78) -- clear of the rounds in the corner

local function bar(y: number): (Frame, Frame)
	local back = make("Frame", gui, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 20, 1, y),
		Size = UDim2.fromOffset(170, 5),
		BackgroundColor3 = Color3.new(),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
	})
	return back, make("Frame", back, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 })
end
local hpBack, hp = bar(-20)
local airBack, air = bar(-32)

local asked = 0
Storage.Note.OnClientEvent:Connect(function(text: string, fade: boolean?)
	asked += 1
	local mine = asked
	note.Text, note.TextTransparency = text, 0
	if fade then
		black.BackgroundTransparency = 0
		task.delay(0.9, function() TweenService:Create(black, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play() end)
	end
	task.delay(4, function()
		if asked == mine then TweenService:Create(note, TweenInfo.new(0.6), { TextTransparency = 1 }):Play() end
	end)
end)

-- Rounds, bottom right
local rounds = make("TextLabel", gui, {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -20, 1, -16),
	Size = UDim2.fromOffset(260, 30),
	BackgroundTransparency = 1,
	TextColor3 = WHITE,
	FontFace = FONT,
	TextSize = 24,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "",
})
make("UIStroke", rounds, { Thickness = 1, Transparency = 0.45 })
local purse = make("TextLabel", gui, {
	Position = UDim2.fromOffset(20, 50),
	Size = UDim2.fromOffset(330, 24),
	BackgroundTransparency = 1,
	TextColor3 = WHITE,
	FontFace = FONT,
	TextSize = 17,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
})
make("UIStroke", purse, { Thickness = 1, Transparency = 0.45 })
local dot = make("Frame", veil, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(4, 4),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.25,
	BorderSizePixel = 0,
})
make("UICorner", dot, { CornerRadius = UDim.new(1, 0) })

-- Phone buttons, placed around the corner where the right thumb rests. Fire lets your thumb keep turning the view.
local claws, armed, prompts = false, false, {} :: { ProximityPrompt }
local Prompts = game:GetService("ProximityPromptService")
Prompts.PromptShown:Connect(function(p) table.insert(prompts, p) end)
Prompts.PromptHidden:Connect(function(p)
	local i = table.find(prompts, p)
	if i then table.remove(prompts, i) end
end)
local pad: { [string]: Frame } = {}
local pads =
	make("Frame", gui, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18), Size = UDim2.fromOffset(260, 210), BackgroundTransparency = 1, Visible = false })
for _, b in
	{
		{ "Fire", "FireAction", 150, 88, 92 },
		{ "Aim", "AimAction", 168, 10, 62 },
		{ "Run", "SprintToggleAction", 82, 66, 58 },
		{ "Reload", "ReloadAction", 76, 138, 58 },
		{ "Swap", "SwapAction", 98, 0, 52 },
		{ "Crouch", "CrouchAction", 6, 148, 56 },
		{ "Light", "LightAction", 14, 82, 52 },
	}
do
	local size = b[5] :: number
	local k = make("Frame", pads, {
		Position = UDim2.fromOffset(b[3] :: number, b[4] :: number),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Color3.fromRGB(16, 18, 17),
		BackgroundTransparency = 0.45,
		Active = b[1] ~= "Fire",
	})
	make("TextLabel", k, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextColor3 = WHITE, FontFace = FONT, TextSize = 13, Text = b[1] })
	make("UICorner", k, { CornerRadius = UDim.new(0.5, 0) })
	make("UIStroke", k, { Color = WHITE, Transparency = 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	pad[b[1] :: string] = k
	local toggled = false
	local using: ProximityPrompt? = nil
	local function fire(on: boolean)
		if using and not on then
			using:InputHoldEnd()
			using = nil
			return
		end
		if b[1] == "Fire" and not armed and not claws then -- empty hands: this is the Use button
			using = if on then prompts[#prompts] else nil
			if using then using:InputHoldBegin() end
			return
		end
		local context = me:FindFirstChild("GameplayContext")
		local touch = context and (context :: any)[b[2]].Touch
		if touch then touch:Fire(on) end
		k.BackgroundTransparency = if on then 0.15 else 0.45
	end
	k.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch then return end
		if b[1] == "Aim" and not claws then -- tap to aim, tap again to stop
			toggled = not toggled
			fire(toggled)
			return
		end
		fire(true)
		local c: RBXScriptConnection
		c = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
				c:Disconnect()
				fire(false)
			end
		end)
	end)
end
local function device(): Enum.PreferredInput
	local kind = UserInputService.PreferredInput
	pads.Visible = kind == Enum.PreferredInput.Touch and not Rigs.open
	rounds.Position = if kind == Enum.PreferredInput.Touch then UDim2.new(1, -20, 0, 44) else UDim2.new(1, -20, 1, -16) -- out from under the thumb
	return kind
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function() device() end)
device()

-- Only the host sees the start and leave buttons. The server checks again.
local function hostOnly()
	local mine, phase = Storage.State:GetAttribute("Host") == me.UserId, Storage.State:GetAttribute("Phase")
	local start = workspace.Lobby:FindFirstChild("StartBoard")
	local exit = workspace.Clinic:FindFirstChild("ExitDoor", true)
	if start and start:FindFirstChild("Prompt") then start.Prompt.Enabled = mine and phase == "lobby" end
	if exit and exit:FindFirstChild("Prompt") then (exit :: any).Prompt.Enabled = mine and phase == "round" end
end

local told = false
task.spawn(function()
	while task.wait(0.3) do
		device()
		hostOnly() -- repeated, because far parts come and go
		if not told and me.Character then
			told = true
			local kind = device()
			task.wait(1)
			if note.TextTransparency == 1 then
				note.Text = if kind == Enum.PreferredInput.Touch
					then "Drag the right side to look. Your guns and moves are on the right"
					elseif kind == Enum.PreferredInput.Gamepad then "Left stick click runs, B crouches, X reloads, Y switches guns, right stick click is your flashlight"
					else "Shift runs, C crouches, R reloads, Q switches guns, F is your flashlight"
				note.TextTransparency = 0
				task.delay(7, function()
					if asked == 0 then TweenService:Create(note, TweenInfo.new(0.6), { TextTransparency = 1 }):Play() end
				end)
			end
		end
	end
end)

RunService.RenderStepped:Connect(function()
	local c = me.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	purse.Visible = root ~= nil and root:GetAttribute("Heist") ~= true and root:GetAttribute("Monster") ~= true and not Rigs.open and me:GetAttribute("Money") ~= nil
	if purse.Visible then purse.Text = `Rank {me:GetAttribute("Rank") or 1}   ${me:GetAttribute("Money")}` end
	if not root then
		hpBack.Visible, airBack.Visible, rounds.Visible, dot.Visible = false, false, false, false
		state.TextTransparency = 1
		return
	end
	local life: number, breath: number, down =
		(root:GetAttribute("Health") :: number?) or Config.hp, (root:GetAttribute("Breath") :: number?) or Config.sprintFor, root:GetAttribute("Down") == true
	local full = Config.hp * (if root:GetAttribute("Perk") == "blood" then Arms.boost.blood else 1)
	local monster = root:GetAttribute("Monster") == true
	local lungs = if monster then Config.monster.wind else Config.sprintFor
	if monster then life = full * ((root:GetAttribute("MonsterLife") :: number?) or 1) end
	hpBack.Visible, airBack.Visible = life < full, breath < lungs - 0.05 and not down
	hp.Size, hp.BackgroundColor3 = UDim2.fromScale(math.min(1, life / full), 1), if life < 40 then RED else WHITE
	air.Size, air.BackgroundTransparency = UDim2.fromScale(math.min(1, breath / lungs), 1), if root:GetAttribute("Worn") then 0.6 else 0
	hurt.BackgroundTransparency = if down then 0.72 else 1 - math.max(0, 0.4 - life / Config.hp) * 0.5
	state.TextTransparency = if down then 0 else 1
	local slot = tostring(root:GetAttribute("Slot") or 1)
	local name = root:GetAttribute("Gun" .. slot) :: string?
	local g = if name then Arms.guns[name] else nil
	rounds.Visible = g ~= nil and not down and not Rigs.open
	armed = g ~= nil and not root:GetAttribute("Hidden")
	local two = armed and root:GetAttribute("Gun1") ~= nil and root:GetAttribute("Gun2") ~= nil
	pad.Aim.Visible, pad.Reload.Visible, pad.Swap.Visible = armed, armed, two;
	(pad.Fire :: any).TextLabel.Text = if armed then "Fire" else "Use"
	if not armed then pad.Fire.BackgroundTransparency = if #prompts > 0 then 0.2 else 0.75 end -- lights up when there's something to use
	claws = monster
	pad.Crouch.Visible = not monster
	if monster then
		pad.Aim.Visible, pad.Fire.BackgroundTransparency = true, 0.45
		local function ready(button: string, at: string, words: string)
			local wait = math.ceil(((root:GetAttribute(at) :: number?) or 0) - time());
			(pad[button] :: any).TextLabel.Text = if wait > 0 then tostring(wait) else words
		end
		(pad.Fire :: any).TextLabel.Text = "Claws"
		ready("Aim", "LeapAt", "Leap")
		ready("Light", "DarkAt", "Dark")
	else
		(pad.Aim :: any).TextLabel.Text, (pad.Light :: any).TextLabel.Text = "Aim", "Light"
	end
	dot.Visible = g ~= nil and not down and not Rigs.open and Rigs.aim < 0.5
	if g and name then
		local endless = root:GetAttribute("Endless") == true or (Arms.endless[name] == true and root:GetAttribute("Heist") ~= true)
		rounds.Text = if ((root:GetAttribute("ReloadAt") :: number?) or 0) > 0
			then "Reloading"
			else `{root:GetAttribute("Mag" .. slot) or g.mag} / {if endless then "∞" else root:GetAttribute("Spare" .. slot) or 0}`
	end
	local evolving = if monster then math.ceil(((root:GetAttribute("EvolveUntil") :: number?) or 0) - time()) else 0
	if evolving > 0 then
		state.TextTransparency = 0
		state.Text = `You're evolving. {evolving}\nClaws also break locked doors, lockers and the generators downstairs`
	end
	if down then
		state.Text = if root:GetAttribute("Helped")
			then "Hold on. They're helping you"
			else `You're down. A friend has {math.max(0, math.ceil(((root:GetAttribute("DownUntil") :: number?) or 0) - time()))} seconds to reach you`
	end
end)
