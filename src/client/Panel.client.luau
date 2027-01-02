--!strict
-- Menus in the lobby: the shop (buy, sell and pick what to bring to a heist, or two free guns and a perk for zombies), the dressing table,
-- and how the last heist went. The server checks every choice.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Prompts = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local Storage = game:GetService("ReplicatedStorage")
local Arms = require(Storage.Arms)
local Loot = require(Storage.Loot)
local Progress = require(Storage.Progress)
local Teams = require(Storage.Teams)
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
	Size = UDim2.fromScale(0.94, 0.94),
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
local function words(text: string, size: number?, faint: boolean?)
	make("TextLabel", list, {
		LayoutOrder = #list:GetChildren(),
		Size = UDim2.new(1, -8, 0, (size or 15) + 8),
		BackgroundTransparency = 1,
		TextColor3 = WHITE,
		TextTransparency = if faint then 0.25 else 0,
		FontFace = FONT,
		TextSize = size or 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = text,
	})
end
type Button = { text: string, color: Color3?, off: boolean?, press: (TextButton) -> () }
local function line(text: string, buttons: { Button })
	local f = make("Frame", list, { LayoutOrder = #list:GetChildren(), Size = UDim2.new(1, -8, 0, 44), BackgroundColor3 = PLAIN, BorderSizePixel = 0 })
	make("TextLabel", f, {
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -24 - #buttons * 126, 1, 0),
		BackgroundTransparency = 1,
		TextColor3 = WHITE,
		FontFace = FONT,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = text,
	})
	for i, b in buttons do
		local t = make("TextButton", f, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6 - (#buttons - i) * 126, 0.5, 0),
			Size = UDim2.fromOffset(120, 34),
			BackgroundColor3 = b.color or Color3.fromRGB(58, 66, 62),
			BorderSizePixel = 0,
			TextColor3 = WHITE,
			TextTransparency = if b.off then 0.5 else 0,
			FontFace = FONT,
			TextSize = 14,
			Text = b.text,
		})
		t.Activated:Connect(function() b.press(t) end)
	end
end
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

local filling: (() -> ())? = nil
local function refill()
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	table.clear(redraw)
	if filling then filling() end
	paint()
end
local function show(name: string, fill: () -> ())
	title.Text, filling = name, fill
	refill()
	gui.Enabled, Rigs.open = true, true
	opened = os.clock()
	UserInputService.MouseIconEnabled = true
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then GuiService.SelectedObject = close end
end
local function hide()
	if not gui.Enabled then return end
	gui.Enabled, Rigs.open = false, false
	GuiService.SelectedObject = nil
end
close.Activated:Connect(hide)
UserInputService.InputBegan:Connect(function(input)
	if gui.Enabled and os.clock() - opened > 0.4 and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.E) then hide() end
end)
Storage.State:GetAttributeChangedSignal("Phase"):Connect(function()
	if Storage.State:GetAttribute("Phase") == "round" then hide() end
end)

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

-- ---- the shop
local function called(kind: string): string return if Arms.guns[kind] then Arms.guns[kind].name else Loot.vests[kind].name end
local function size(kind: string): string
	local n = Loot.guns[kind]
	return if n then `   {n} {if n == 1 then "slot" else "slots"}` else `   stops {Loot.vests[kind].armor}`
end
local function number(name: string): number return (me:GetAttribute(name) :: number?) or 0 end
local sure: string? = nil -- selling asks once more
local function shop()
	local rank, money, nextOne = number("Rank"), number("Money"), number("Next")
	words(`Rank {rank}   ${money}` .. (if nextOne > 0 then `   {number("Into")} of {nextOne} to the next rank` else "   Top rank"), 17)
	if me:GetAttribute("Loaded") == false then words("Your save is still loading", 14, true) end
	local bring = "," .. ((me:GetAttribute("Bring") :: string?) or "") .. ","
	words("Yours. Bring up to two guns and a vest. If you don't get out, they're gone", 15, true)
	local any = false
	for kind, n in ((me:GetAttribute("Stash") :: string?) or ""):gmatch("([%w]+):(%d+)") do
		any = true
		local picked = bring:find("," .. kind .. ",", 1, true) ~= nil
		line(`{called(kind)}{if tonumber(n) == 1 then "" else ` x{n}`}{size(kind)}`, {
			{ text = if picked then "Bringing" else "Bring", color = if picked then PICKED else nil, press = function() Storage.Choose:FireServer("Bring", kind) end },
			{
				text = `Sell ${Progress.sells(kind)}`,
				press = function(b)
					if sure == kind then
						sure = nil
						Storage.Choose:FireServer("Sell", kind)
					else
						sure, b.Text = kind, "Tap again to sell"
					end
				end,
			},
		})
	end
	if not any then words("Nothing yet. Guns and vests you get out with end up here") end
	words("For sale", 15, true)
	for _, i in Progress.shop do
		local locked, poor = rank < i.rank, money < i.price
		line(`{called(i.kind)}{size(i.kind)}`, {
			{ text = if locked then `Rank {i.rank}` else `Buy ${i.price}`, off = locked or poor, press = function() Storage.Choose:FireServer("Buy", i.kind) end },
		})
	end
end
-- ---- jobs and classes
local function counts(name: string): { [string]: number }
	local l = {}
	for k, n in ((me:GetAttribute(name) :: string?) or ""):gmatch("(%w+):(%d+)") do
		l[k] = tonumber(n) :: number
	end
	return l
end
local function work()
	words(`Rank {number("Rank")}   ${number("Money")}`, 17)
	words("Jobs. Three new ones at midnight, and a big one each Monday", 15, true)
	local did = counts("Did")
	for _, j in Progress.jobs(os.time()) do
		local n = math.min(j.goal, did[j.id] or 0)
		line(`{j.text}   {if n >= j.goal then "done" else `{n} of {j.goal}`}`, {
			{ text = if n >= j.goal then "Paid" else `${j.pay}`, color = if n >= j.goal then PICKED else nil, off = n < j.goal, press = function() end },
		})
	end
	words("Your class. It gets better the more you use it", 15, true)
	local owned = counts("Classes")
	for _, c in Progress.classes do
		local uses = owned[c.kind]
		local level = Progress.level(uses or 0)
		local mine = me:GetAttribute("Class") == c.kind
		line(`{c.name}{if uses then `   level {level}` else ""}`, {
			{
				text = if mine then "Your class" elseif uses then "Use" else `Buy ${c.price}`,
				color = if mine then PICKED else nil,
				off = not uses and number("Money") < c.price,
				press = function() Storage.Choose:FireServer("Class", c.kind) end,
			},
		})
		words(Progress.about(c.kind, level), 14, true)
		if uses and Progress.grades[level + 1] then words(`Level {level + 1} after {Progress.grades[level + 1] - uses} more, by {c.by}`, 14, true) end
	end
end
-- Something was bought, sold or picked: draw it again, without losing your place
local queued = false
for _, what in { "Money", "Stash", "Bring", "Rank", "Loaded", "Class", "Classes", "Did" } do
	me:GetAttributeChangedSignal(what):Connect(function()
		if (filling ~= shop and filling ~= work) or not gui.Enabled or queued then return end
		queued = true
		task.delay(0.05, function()
			queued = false
			if (filling ~= shop and filling ~= work) or not gui.Enabled then return end
			local at = list.CanvasPosition
			sure = nil
			refill()
			list.CanvasPosition = at
		end)
	end)
end

-- ---- teams, and the vote for how many monsters
local function tally(what: string): { { Player } }
	local l: { { Player } } = { {}, {}, {}, {} }
	for _, p in Players:GetPlayers() do
		local n = p:GetAttribute(what) :: number?
		if n and l[n] then table.insert(l[n], p) end
	end
	return l
end
local function scoreboard()
	local made = Teams.read(Storage.State:GetAttribute("Scores") :: string?)
	if #made < 2 then return end
	words("Made by each team. Just for bragging", 15, true)
	for _, x in made do
		words(`{Teams.names[x.team]}   ${x.worth}{if x.team == me:GetAttribute("Team") then "   your team" else ""}`, 17)
	end
end
local function crew()
	words("Up to 4 on a team. If you don't pick, the game puts you in one", 15, true)
	for t, who in tally("Pick") do
		local names = {}
		for _, p in who do
			table.insert(names, p.DisplayName)
		end
		local mine = me:GetAttribute("Pick") == t
		line(`{Teams.names[t]}   {if #names == 0 then "nobody yet" else table.concat(names, ", ")}`, {
			{
				text = if mine then "Your team" elseif #who >= Teams.size then "Full" else "Join",
				color = if mine then PICKED else nil,
				off = not mine and #who >= Teams.size,
				press = function() Storage.Choose:FireServer("Team", if mine then 0 else t) end,
			},
		})
	end
	words("How many monsters? The most votes wins", 15, true)
	for n, who in tally("Vote") do
		if n > Teams.monsters then break end
		local mine = me:GetAttribute("Vote") == n
		line(`{n} {if n == 1 then "monster" else "monsters"}   {#who} {if #who == 1 then "vote" else "votes"}`, {
			{ text = if mine then "Your vote" else "Vote", color = if mine then PICKED else nil, press = function() Storage.Choose:FireServer("Vote", n) end },
		})
	end
	words("One extra person, or somebody at random, turns into a monster. The computer plays the rest", 14, true)
end
task.spawn(function() -- other people pick too
	local was = ""
	while true do
		task.wait(0.4)
		if filling ~= crew or not gui.Enabled then
			was = ""
			continue
		end
		local now = ""
		for _, what in { "Pick", "Vote" } do
			for n, who in tally(what) do
				for _, p in who do
					now ..= `{what}{n}{p.Name},`
				end
			end
		end
		if was ~= "" and was ~= now then
			local at = list.CanvasPosition
			refill()
			list.CanvasPosition = at
		end
		was = now .. "."
	end
end)

-- ---- how it went
Storage.Result.OnClientEvent:Connect(function(r: any)
	task.wait(1.4) -- after the screen fades back in
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
	if gui.Enabled or (root and (root:GetAttribute("Heist") or root:GetAttribute("Monster"))) then return end -- already in the next one
	show(if r.hunter then "You were the monster" elseif r.out then "You got out" else "You didn't make it", function()
		if r.hunter then
			words(`You caught {r.caught}, and made ${r.sum.pay}`, 20)
		elseif r.out then
			words(`${r.worth} in loot`, 20)
			for _, kind in r.haul do
				words(`Kept: {called(kind)}`)
			end
			if r.sum.sold > 0 then words(`Your stash is full, so {r.sum.sold} {if r.sum.sold == 1 then "was" else "were"} sold`) end
		else
			words("Everything you carried is gone. Your money, rank and stash are safe", 17)
		end
		if not r.hunter then words(`Computers: you fixed {r.solved}, the building {r.team}`) end
		words(`+{r.sum.earned} toward your rank`, 17)
		for _, j in r.sum.jobs or {} do
			words(`Job done: {j.text}. +${j.pay}`, 17)
		end
		if r.sum.level then words(`Your class is now level {r.sum.level}`, 17) end
		if r.sum.rank > r.sum.was then
			words(`Rank {r.sum.rank}!`, 24)
			for _, kind in r.sum.unlocked do
				words(`New in the shop: {called(kind)}`)
			end
		end
		scoreboard()
	end)
end)
Prompts.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "ShopPrompt" then
		if Storage.State:GetAttribute("Mode") == "heist" then
			show("Shop", shop)
		else
			show("Your guns and perk", guns)
		end
	elseif prompt.Parent and prompt.Parent.Name == "TeamBoard" then
		show("Teams and monsters", crew)
	elseif prompt.Parent and prompt.Parent.Name == "JobBoard" then
		show("Jobs and class", work)
	elseif prompt.Name == "TablePrompt" then
		show("Dressing table", men)
	end
end)
