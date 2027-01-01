--!strict
-- Two menus in the lobby: pick two guns and a perk at the shop, pick who you are at the dressing table. The server checks every choice.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Prompts = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local Storage = game:GetService("ReplicatedStorage")
local Arms = require(Storage.Arms)
local Rigs = require(script.Parent.Rigs)
local me = Players.LocalPlayer
local WHITE, FONT = Color3.fromRGB(244, 245, 242), Font.fromEnum(Enum.Font.Gotham)
local PLAIN, PICKED = Color3.fromRGB(38, 44, 41), Color3.fromRGB(58, 98, 72)

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end
local gui =
	make("ScreenGui", me:WaitForChild("PlayerGui"), { Name = "Panel", ResetOnSpawn = false, Enabled = false, DisplayOrder = 5, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets })
local sheet = make("Frame", gui, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(0.94, 0, 0.94, 0),
	BackgroundColor3 = Color3.fromRGB(18, 21, 20),
	BackgroundTransparency = 0.06,
	BorderSizePixel = 0,
	Active = true,
})
make("UISizeConstraint", sheet, { MaxSize = Vector2.new(820, 470) })
make("UIPadding", sheet, { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18), PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12) })
local title = make(
	"TextLabel",
	sheet,
	{ Size = UDim2.new(1, -110, 0, 34), BackgroundTransparency = 1, TextColor3 = WHITE, FontFace = FONT, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left }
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
})
local list = make("ScrollingFrame", sheet, {
	Position = UDim2.fromOffset(0, 46),
	Size = UDim2.new(1, 0, 1, -46),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 5,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
})
make("UIListLayout", list, { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })

type Item = { key: string, top: string, under: string? }
local redraw: { () -> () } = {}
local opened = 0
local function section(name: string, across: number, tall: number, items: { Item }, picked: (string) -> boolean, pick: (string) -> ())
	local n = #list:GetChildren()
	make("TextLabel", list, {
		LayoutOrder = n,
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		TextColor3 = WHITE,
		TextTransparency = 0.25,
		FontFace = FONT,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = name,
	})
	local rows = math.ceil(#items / across)
	local grid = make("Frame", list, { LayoutOrder = n + 1, Size = UDim2.new(1, -8, 0, rows * tall + (rows - 1) * 6), BackgroundTransparency = 1 })
	make("UIGridLayout", grid, { CellSize = UDim2.new(1 / across, -6, 0, tall), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	for i, item in items do
		local b = make("TextButton", grid, {
			LayoutOrder = i,
			BackgroundColor3 = PLAIN,
			BorderSizePixel = 0,
			TextColor3 = WHITE,
			FontFace = FONT,
			TextSize = 14,
			TextWrapped = true,
			Text = if item.under then `{item.top}\n{item.under}` else item.top,
		})
		table.insert(redraw, function() b.BackgroundColor3 = if picked(item.key) then PICKED else PLAIN end)
		b.Activated:Connect(function() pick(item.key) end)
	end
end
local function paint()
	for _, f in redraw do
		f()
	end
end
me.AttributeChanged:Connect(paint)

local function show(name: string, fill: () -> ())
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	table.clear(redraw)
	title.Text = name
	fill()
	paint()
	gui.Enabled, Rigs.open = true, true
	opened = os.clock()
	UserInputService.MouseIconEnabled = true
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then GuiService.SelectedObject = close end
end
local function hide()
	gui.Enabled, Rigs.open = false, false
	GuiService.SelectedObject = nil
end
close.Activated:Connect(hide)
UserInputService.InputBegan:Connect(function(input)
	if gui.Enabled and os.clock() - opened > 0.4 and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.E) then hide() end
end)
Storage.State:GetAttributeChangedSignal("Phase"):Connect(hide)

local function guns()
	local items: { Item } = {}
	for _, k in Arms.order do
		local g = Arms.guns[k]
		table.insert(items, { key = k, top = g.name, under = `{g.damage * g.pellets} damage, {g.mag} rounds` })
	end
	for slot = 1, 2 do
		section(
			if slot == 1 then "First gun" else "Second gun",
			4,
			46,
			items,
			function(k) return me:GetAttribute("Gun" .. slot) == k end,
			function(k) Storage.Choose:FireServer("Gun" .. slot, k) end
		)
	end
	local perks: { Item } = {}
	for _, k in Arms.perkOrder do
		table.insert(perks, { key = k, top = Arms.perks[k].name, under = Arms.perks[k].what })
	end
	section("Perk", 3, 46, perks, function(k) return me:GetAttribute("Perk") == k end, function(k) Storage.Choose:FireServer("Perk", k) end)
end
local function men()
	local items: { Item } = {}
	for _, k in Arms.men do
		table.insert(items, { key = k, top = Arms.menNames[k] })
	end
	section(
		"Who you are. Look in the mirror next to you",
		4,
		52,
		items,
		function(k) return ((me:GetAttribute("Man") :: string?) or "Worker") == k end,
		function(k) Storage.Choose:FireServer("Man", k) end
	)
end
Prompts.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "ShopPrompt" then
		show("Your guns and perk", guns)
	elseif prompt.Name == "TablePrompt" then
		show("Dressing table", men)
	end
end)
