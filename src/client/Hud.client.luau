--!strict
-- The little there is on screen: notes, health and breath when they matter, what to do when down, and phone buttons.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Storage = game:GetService("ReplicatedStorage")
local Config = require(Storage.Config)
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
local note, state = label(UDim.new(0.16, 0), 20), label(UDim.new(0.7, 0), 20)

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

-- Phone buttons, placed around the corner where the right thumb rests
local pads =
	make("Frame", gui, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18), Size = UDim2.fromOffset(170, 170), BackgroundTransparency = 1, Visible = false })
for i, b in { { "Run", "SprintToggleAction", 100, 100 }, { "Crouch", "CrouchAction", 22, 112 }, { "Light", "LightAction", 108, 22 } } do
	local k = make("TextButton", pads, {
		Position = UDim2.fromOffset(b[3] :: number, b[4] :: number),
		Size = if i == 1 then UDim2.fromOffset(70, 70) else UDim2.fromOffset(58, 58),
		BackgroundColor3 = Color3.fromRGB(16, 18, 17),
		BackgroundTransparency = 0.45,
		TextColor3 = WHITE,
		FontFace = FONT,
		TextSize = 14,
		Text = b[1],
		AutoButtonColor = false,
	})
	make("UICorner", k, { CornerRadius = UDim.new(0.5, 0) })
	make("UIStroke", k, { Color = WHITE, Transparency = 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local function fire(on: boolean)
		local context = me:FindFirstChild("GameplayContext")
		local touch = context and (context :: any)[b[2]].Touch
		if touch then touch:Fire(on) end
		k.BackgroundTransparency = if on then 0.15 else 0.45
	end
	k.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then fire(true) end
	end)
	k.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then fire(false) end
	end)
end
local function device(): Enum.PreferredInput
	local kind = UserInputService.PreferredInput
	pads.Visible = kind == Enum.PreferredInput.Touch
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
		hostOnly() -- repeated, because far parts come and go
		if not told and me.Character then
			told = true
			local kind = device()
			task.wait(1)
			if note.TextTransparency == 1 then
				note.Text = if kind == Enum.PreferredInput.Touch
					then "Run, Crouch and Light are on the right"
					elseif kind == Enum.PreferredInput.Gamepad then "Left stick click runs, B crouches, right stick click is your flashlight"
					else "Shift runs, C crouches, F is your flashlight"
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
	if not root then
		hpBack.Visible, airBack.Visible = false, false
		state.TextTransparency = 1
		return
	end
	local life: number, breath: number, down =
		(root:GetAttribute("Health") :: number?) or Config.hp, (root:GetAttribute("Breath") :: number?) or Config.sprintFor, root:GetAttribute("Down") == true
	hpBack.Visible, airBack.Visible = life < Config.hp, breath < Config.sprintFor - 0.05 and not down
	hp.Size, hp.BackgroundColor3 = UDim2.fromScale(life / Config.hp, 1), if life < 40 then RED else WHITE
	air.Size, air.BackgroundTransparency = UDim2.fromScale(breath / Config.sprintFor, 1), if root:GetAttribute("Worn") then 0.6 else 0
	hurt.BackgroundTransparency = if down then 0.72 else 1 - math.max(0, 0.4 - life / Config.hp) * 0.5
	state.TextTransparency = if down then 0 else 1
	if down then
		state.Text = if root:GetAttribute("Helped")
			then "Hold on. They're helping you"
			else `You're down. A friend has {math.max(0, math.ceil(((root:GetAttribute("DownUntil") :: number?) or 0) - time()))} seconds to reach you`
	end
end)
