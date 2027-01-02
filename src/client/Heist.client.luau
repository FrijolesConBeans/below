--!strict
-- Heist on your screen: a glowing outline on loot near you, what's in your bag, how many computers are left, healing, and the view from inside a locker.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Prompts = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Storage = game:GetService("ReplicatedStorage")
local Arms = require(Storage.Arms)
local Loot = require(Storage.Loot)
local Teams = require(Storage.Teams)
local Rigs = require(script.Parent.Rigs)
local me, State = Players.LocalPlayer, Storage.State
local WHITE, FONT = Color3.fromRGB(244, 245, 242), Font.fromEnum(Enum.Font.Gotham)
local PLAIN = Color3.fromRGB(38, 44, 41)

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end
local function root(): BasePart? return me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart? end

-- ---- the glow
local GLOW = {
	small = Color3.fromRGB(255, 236, 190),
	good = Color3.fromRGB(255, 196, 64),
	rare = Color3.fromRGB(104, 232, 255),
	help = Color3.fromRGB(150, 240, 160),
	arms = Color3.fromRGB(170, 196, 255),
	pc = Color3.fromRGB(255, 154, 110),
	black = Color3.fromRGB(206, 170, 255), -- a black outline would be no outline
}
local function colour(kind: string): Color3
	local v = Loot.valuables[kind]
	if v then return if v.rare then GLOW.rare elseif v.value >= 600 then GLOW.good else GLOW.small end
	local card = kind:match("^card:(.+)$")
	if card then return if card == "black" then GLOW.black else Loot.tints[card]:Lerp(Color3.new(1, 1, 1), 0.25) end
	return if kind == "bandage" or kind == "medkit" then GLOW.help else GLOW.arms
end
local pool: { Highlight } = {}
for i = 1, 24 do -- phones can't draw hundreds of these, so the nearest things get them
	local h = Instance.new("Highlight")
	h.Name, h.FillTransparency, h.DepthMode, h.Enabled = "Glow", 1, Enum.HighlightDepthMode.Occluded, false
	h.Parent = me:WaitForChild("PlayerGui")
	pool[i] = h
end
local REACH = 34
local function glow()
	local folder, r = workspace:FindFirstChild("Loot"), root()
	local near: { { any } } = {}
	if folder and r and State:GetAttribute("Phase") == "round" then
		local eye, look = workspace.CurrentCamera.CFrame.Position, workspace.CurrentCamera.CFrame.LookVector
		for _, m in folder:GetChildren() do
			local p = (m :: Model).PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
			if not p then continue end
			local d = p.Position - eye
			local far = d.Magnitude
			local kind = m:GetAttribute("Kind") :: string?
			if far > REACH or (not kind and m:GetAttribute("State") ~= "locked") then continue end
			table.insert(near, { m, far + (if d:Dot(look) < 0 then 60 else 0), if kind then colour(kind) else GLOW.pc })
		end
		table.sort(near, function(a: { any }, b: { any }) return (a[2] :: number) < (b[2] :: number) end)
	end
	for i, h in pool do
		local n = near[i]
		h.Enabled = n ~= nil
		if n then
			if h.Adornee ~= n[1] then h.Adornee = n[1] end
			h.OutlineColor = n[3]
		else
			h.Adornee = nil
		end
	end
end
task.spawn(function()
	while true do
		glow()
		task.wait(0.15)
	end
end)

-- ---- words on the screen
local gui = make("ScreenGui", me.PlayerGui, { Name = "Heist", ResetOnSpawn = false, Enabled = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets })
local function text(at: UDim2, anchor: Vector2, size: number, align: Enum.TextXAlignment): TextLabel
	local l = make("TextLabel", gui, {
		AnchorPoint = anchor,
		Position = at,
		Size = UDim2.fromOffset(330, size + 8),
		BackgroundTransparency = 1,
		TextColor3 = WHITE,
		FontFace = FONT,
		TextSize = size,
		TextXAlignment = align,
		Text = "",
	})
	make("UIStroke", l, { Thickness = 1, Transparency = 0.45 })
	return l
end
local job = text(UDim2.new(0.5, 0, 0, 6), Vector2.new(0.5, 0), 17, Enum.TextXAlignment.Center)
local race = text(UDim2.new(0.5, 0, 0, 30), Vector2.new(0.5, 0), 14, Enum.TextXAlignment.Center)
local purse = text(UDim2.fromOffset(20, 50), Vector2.zero, 17, Enum.TextXAlignment.Left)
local carried = text(UDim2.fromOffset(20, 74), Vector2.zero, 14, Enum.TextXAlignment.Left)
local chips = make("Frame", gui, { Position = UDim2.fromOffset(20, 102), Size = UDim2.fromOffset(200, 14), BackgroundTransparency = 1 })
make("UIListLayout", chips, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
local chip: { [string]: Frame } = {}
for i, c in Loot.cards do
	chip[c] = make("Frame", chips, { LayoutOrder = i, Size = UDim2.fromOffset(22, 14), BackgroundColor3 = Loot.tints[c], BorderSizePixel = 0, Visible = false })
	make("UIStroke", chip[c], { Color = WHITE, Transparency = 0.5 })
end
local heal = make("Frame", gui, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.62),
	Size = UDim2.fromOffset(180, 5),
	BackgroundColor3 = Color3.new(),
	BackgroundTransparency = 0.5,
	BorderSizePixel = 0,
	Visible = false,
})
local healed = make("Frame", heal, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 })

-- ---- the bag
local sheet = make("Frame", gui, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.8, 0.86),
	BackgroundColor3 = Color3.fromRGB(18, 21, 20),
	BackgroundTransparency = 0.06,
	BorderSizePixel = 0,
	Active = true,
	Visible = false,
	ZIndex = 5,
})
make("UISizeConstraint", sheet, { MaxSize = Vector2.new(560, 420) })
make("UIPadding", sheet, { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) })
local title = make(
	"TextLabel",
	sheet,
	{ Size = UDim2.new(1, -110, 0, 34), BackgroundTransparency = 1, TextColor3 = WHITE, FontFace = FONT, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 }
)
local close = make("TextButton", sheet, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(1, 0),
	Size = UDim2.fromOffset(96, 36),
	BackgroundColor3 = PLAIN,
	BorderSizePixel = 0,
	TextColor3 = WHITE,
	FontFace = FONT,
	TextSize = 16,
	Text = "Done",
	Modal = true,
	ZIndex = 6,
})
local list = make("ScrollingFrame", sheet, {
	Position = UDim2.fromOffset(0, 46),
	Size = UDim2.new(1, 0, 1, -46),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 5,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	ZIndex = 6,
})
make("UIListLayout", list, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
local function row(i: number, words: string, buttons: { { any } }?)
	local f = make("Frame", list, { LayoutOrder = i, Size = UDim2.new(1, -8, 0, 42), BackgroundColor3 = PLAIN, BorderSizePixel = 0, ZIndex = 6 })
	make("TextLabel", f, {
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -24 - (if buttons then #buttons else 0) * 118, 1, 0),
		BackgroundTransparency = 1,
		TextColor3 = WHITE,
		FontFace = FONT,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = words,
		ZIndex = 7,
	})
	for n, each in buttons or {} do
		local b = make("TextButton", f, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6 - (#(buttons or {}) - n) * 118, 0.5, 0),
			Size = UDim2.fromOffset(112, 32),
			BackgroundColor3 = Color3.fromRGB(58, 66, 62),
			BorderSizePixel = 0,
			TextColor3 = WHITE,
			FontFace = FONT,
			TextSize = 14,
			Text = each[1],
			ZIndex = 7,
		})
		b.Activated:Connect(each[2])
	end
end
local function fill()
	for _, c in list:GetChildren() do
		if c:IsA("Frame") then c:Destroy() end
	end
	title.Text = `Your bag: {me:GetAttribute("Slots") or 0} of {me:GetAttribute("Room") or Loot.bag} slots, ${me:GetAttribute("Value") or 0}`
	local bag = (me:GetAttribute("Bag") :: string?) or ""
	local n = 0
	for kind in bag:gmatch("[^,]+") do
		n += 1
		local at, v, slots = n, Loot.valuables[kind], Loot.slots(kind)
		local size = `{slots} {if slots == 1 then "slot" else "slots"}`
		local leave = { "Leave behind", function() Storage.Do:FireServer("drop", at) end }
		if v then
			row(n, `{v.name}   ${v.value}   {size}`, { leave })
		else
			row(n, `{Arms.guns[kind].name}   {size}`, { { "Use this one", function() Storage.Do:FireServer("hold", at) end }, leave })
		end
	end
	if n == 0 then row(1, "Empty. Loot goes here, and guns once your hands are full") end
end
local function open(yes: boolean)
	if yes and (Rigs.open or not gui.Enabled) then return end
	if yes == sheet.Visible then return end
	sheet.Visible, Rigs.open = yes, yes
	if yes then
		fill()
		UserInputService.MouseIconEnabled = true
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then GuiService.SelectedObject = close end
	else
		GuiService.SelectedObject = nil
	end
end
close.Activated:Connect(function() open(false) end)
me:GetAttributeChangedSignal("Bag"):Connect(function()
	if sheet.Visible then fill() end
end)
UserInputService.InputBegan:Connect(function(input, used)
	if not gui.Enabled then return end
	local k = input.KeyCode
	if k == Enum.KeyCode.B or k == Enum.KeyCode.DPadUp then
		open(not sheet.Visible)
	elseif k == Enum.KeyCode.ButtonB and sheet.Visible then
		open(false)
	elseif not used and not Rigs.open and (k == Enum.KeyCode.H or k == Enum.KeyCode.DPadDown) then
		Storage.Do:FireServer("heal")
	end
end)

-- Phone buttons for both
local touch = make("Frame", gui, { Position = UDim2.fromOffset(20, 126), Size = UDim2.fromOffset(140, 50), BackgroundTransparency = 1 })
for i, b in { { "Bag", function() open(true) end }, { "Heal", function() Storage.Do:FireServer("heal") end } } do
	local k = make("TextButton", touch, {
		Position = UDim2.fromOffset((i - 1) * 62, 0),
		Size = UDim2.fromOffset(52, 52),
		BackgroundColor3 = Color3.fromRGB(16, 18, 17),
		BackgroundTransparency = 0.45,
		TextColor3 = WHITE,
		FontFace = FONT,
		TextSize = 13,
		Text = b[1],
	})
	make("UICorner", k, { CornerRadius = UDim.new(0.5, 0) })
	make("UIStroke", k, { Color = WHITE, Transparency = 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	k.Activated:Connect(b[2] :: () -> ())
end

-- ---- inside a locker you look out through the slits
local dark = make("ScreenGui", me.PlayerGui, { Name = "Locker", ResetOnSpawn = false, Enabled = false, ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = -2 })
for i = 0, 6 do
	make("Frame", dark, {
		Position = UDim2.fromScale(0, i / 7 - 0.02),
		Size = UDim2.fromScale(1, if i == 0 or i == 6 then 0.16 else 0.088),
		BackgroundColor3 = Color3.fromRGB(7, 8, 8),
		BorderSizePixel = 0,
	})
end
for _, x in { 0, 0.8 } do
	make("Frame", dark, { Position = UDim2.fromScale(x, 0), Size = UDim2.fromScale(0.2, 1), BackgroundColor3 = Color3.fromRGB(7, 8, 8), BorderSizePixel = 0 })
end

local since: number? = nil
RunService.RenderStepped:Connect(function()
	local r = root()
	local on = r ~= nil and r:GetAttribute("Heist") == true and State:GetAttribute("Phase") == "round" and State:GetAttribute("Mode") == "heist"
	gui.Enabled = on
	Prompts.Enabled = not Rigs.open -- no buttons behind a menu
	if not on and sheet.Visible then open(false) end
	local hidden = r and r:GetAttribute("Hidden") :: number?
	dark.Enabled = on and hidden ~= nil
	if not on or not r then return end
	touch.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch and not Rigs.open
	local done, need, exits, left = State:GetAttribute("Done") or 0, State:GetAttribute("Need") or 0, State:GetAttribute("Exits"), State:GetAttribute("Left") :: number?
	job.Text = if exits == "sealed"
		then `Kill a monster. {left or 0} seconds left`
		elseif exits == "open" then (if left then `The vault shuts in {left}` else "Get to an exit")
		else `{done} of {need} computers working`
	local ends = math.max(0, math.floor(((State:GetAttribute("Ends") :: number?) or 0) - workspace:GetServerTimeNow()))
	if exits ~= "sealed" and not left then
		job.Text ..= string.format("   %d:%02d", ends // 60, ends % 60)
	end
	local scores, made = Teams.read(State:GetAttribute("Scores") :: string?), {}
	for _, x in if #scores > 1 then scores else {} do
		table.insert(made, `{Teams.names[x.team]} ${x.worth}`)
	end
	race.Text = table.concat(made, "   ")
	purse.Text = `Bag {me:GetAttribute("Slots") or 0}/{me:GetAttribute("Room") or Loot.bag}   ${me:GetAttribute("Value") or 0}`
	local l = { `Bandages {me:GetAttribute("bandage") or 0}` }
	if ((me:GetAttribute("medkit") :: number?) or 0) > 0 then table.insert(l, "Medkit") end
	if ((me:GetAttribute("lockpick") :: number?) or 0) > 0 then table.insert(l, `Lockpicks {me:GetAttribute("lockpick")}`) end
	if ((me:GetAttribute("Vest") :: number?) or 0) > 0 then table.insert(l, `Vest {me:GetAttribute("Vest")}`) end
	carried.Text = table.concat(l, "   ")
	local held = "," .. ((me:GetAttribute("Cards") :: string?) or "") .. ","
	for c, f in chip do
		f.Visible = held:find("," .. c .. ",", 1, true) ~= nil
	end
	local time = r:GetAttribute("Healing") :: number?
	heal.Visible = time ~= nil
	since = if time then since or os.clock() else nil
	if time and since then healed.Size = UDim2.fromScale(math.min(1, (os.clock() - since) / time), 1) end
end)

-- The button on your own locker says how to get out
task.spawn(function()
	while task.wait(0.3) do
		local r, hospital = root(), workspace:FindFirstChild("Hospital")
		local hides = hospital and hospital:FindFirstChild("Markers") and (hospital :: any).Markers:FindFirstChild("Hides")
		if not r or not hides then continue end
		for _, h in hides:GetChildren() do
			local p = h:FindFirstChild("Prompt") :: ProximityPrompt?
			if p then
				local mine = r:GetAttribute("Hidden") == (h:GetAttribute("Number") :: number) + 1
				p.ActionText = if mine then "Get out" else "Hide"
				p.Enabled = gui.Enabled and (mine or not r:GetAttribute("Hidden"))
			end
		end
	end
end)
