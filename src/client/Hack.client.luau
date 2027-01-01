--!strict
-- The screen of a computer: six puzzles to play with a finger, a mouse or a controller. The server checks the answer.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Storage = game:GetService("ReplicatedStorage")
local Puzzles = require(Storage.Puzzles)
local Rigs = require(script.Parent.Rigs)
local me = Players.LocalPlayer
local WHITE, FONT = Color3.fromRGB(244, 245, 242), Font.fromEnum(Enum.Font.Gotham)
local PLAIN, ON, DIM, GOAL = Color3.fromRGB(38, 44, 41), Color3.fromRGB(122, 226, 150), Color3.fromRGB(92, 102, 96), Color3.fromRGB(255, 202, 116)

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end
local gui =
	make("ScreenGui", me:WaitForChild("PlayerGui"), { Name = "Hack", ResetOnSpawn = false, Enabled = false, DisplayOrder = 6, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets })
local sheet = make("Frame", gui, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(560, 350),
	BackgroundColor3 = Color3.fromRGB(13, 18, 15),
	BackgroundTransparency = 0.03,
	BorderSizePixel = 0,
	Active = true,
})
local fit = make("UIScale", sheet, {})
make("UIStroke", sheet, { Color = ON, Transparency = 0.75 })
local function words(parent: Instance, x: number, y: number, w: number, h: number, size: number, s: string, align: Enum.TextXAlignment?): TextLabel
	return make("TextLabel", parent, {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundTransparency = 1,
		TextColor3 = WHITE,
		FontFace = FONT,
		TextSize = size,
		TextWrapped = true,
		Text = s,
		TextXAlignment = align or Enum.TextXAlignment.Left,
	})
end
local function button(parent: Instance, x: number, y: number, w: number, h: number, s: string, press: () -> ()): TextButton
	local b = make("TextButton", parent, {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PLAIN,
		BorderSizePixel = 0,
		TextColor3 = WHITE,
		FontFace = FONT,
		TextSize = 17,
		Text = s,
		AutoButtonColor = true,
	})
	b.Activated:Connect(press)
	return b
end
local function bar(parent: Instance, x: number, y: number, w: number, h: number, c: Color3): Frame
	return make("Frame", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = c, BorderSizePixel = 0 })
end
local title, how = words(sheet, 18, 10, 400, 24, 19, ""), words(sheet, 18, 34, 430, 22, 14, "")
how.TextTransparency = 0.25
local leave = button(sheet, 458, 12, 86, 36, "Leave", function() Storage.Hack:FireServer(nil) end)
leave.Modal = true
local clock = bar(sheet, 18, 62, 524, 4, ON)
local area = make("Frame", sheet, { Position = UDim2.fromOffset(18, 76), Size = UDim2.fromOffset(524, 262), BackgroundTransparency = 1 })

local tick: ((number) -> ())? = nil -- runs every frame while a puzzle needs it
local sent, ends, long = false, 0, 45
local function send(answer: { number })
	if sent then return end
	sent = true
	task.delay(0.35, function() Storage.Hack:FireServer(answer) end)
end

local draw: { [string]: (Puzzles.Puzzle) -> GuiObject? } = {}
function draw.circuit(p)
	local turns: { number }, tiles: { TextButton }, bars: { { Frame } } = table.clone(p.turns), {}, {}
	local S = 60
	local function paint()
		local lit, done = Puzzles.powered(p, turns)
		for i in p.tiles do
			local s = Puzzles.turned(p.tiles[i], turns[i])
			for k: number, b in bars[i] do
				b.Visible = k == 5 or bit32.band(s, ({ 1, 2, 4, 8 })[k] or 0) ~= 0
				b.BackgroundColor3 = if lit[i] then ON else DIM
			end
		end
		if done then send(turns) end
	end
	local x0 = (524 - S * 5) / 2
	for i in p.tiles do
		local x, y = (i - 1) % 5, (i - 1) // 5
		local b = button(area, x0 + x * S, 8 + y * S, S - 4, S - 4, "", function()
			if sent then return end
			turns[i] += 1
			paint()
		end)
		tiles[i] = b
		local c, t = (S - 4) / 2, 10
		bars[i] = {
			bar(b, c - t / 2, 0, t, c + t / 2, DIM),
			bar(b, c - t / 2, c - t / 2, c + t / 2, t, DIM),
			bar(b, c - t / 2, c - t / 2, t, c + t / 2, DIM),
			bar(b, 0, c - t / 2, c + t / 2, t, DIM),
			bar(b, c - t / 2, c - t / 2, t, t, DIM),
		}
	end
	bar(area, x0 - 30, 8 + p.inRow * S + 23, 26, 10, ON)
	bar(area, x0 + 5 * S, 8 + p.outRow * S + 23, 26, 10, GOAL)
	paint()
	return tiles[1]
end
function draw.signal(p)
	local now = table.clone(p.start)
	local back = bar(area, 0, 0, 524, 150, Color3.fromRGB(8, 12, 10))
	local theirs: { Frame }, mine: { Frame } = {}, {}
	for i = 1, 66 do
		theirs[i], mine[i] = bar(back, i * 7.8, 0, 7, 9, GOAL), bar(back, i * 7.8, 0, 5, 4, ON)
		theirs[i].BackgroundTransparency = 0.45
	end
	local function wave(dots: { Frame }, v: { number })
		for i, d in dots do
			d.Position = UDim2.fromOffset(i * 7.8, 75 - math.sin(i / 66 * math.pi * 2 * (1 + v[1] * 0.35) + v[3] / 12 * math.pi * 2) * v[2] * 5.8 - d.Size.Y.Offset / 2)
		end
	end
	wave(theirs, p.target)
	local first: GuiObject? = nil
	local labels = {}
	local function paint()
		wave(mine, now)
		local same = true
		for i, v in now do
			labels[i].Text = `{({ "Speed", "Height", "Shift" })[i]} {v}`
			if v ~= p.target[i] then same = false end
		end
		if same then send(now) end
	end
	for i = 1, 3 do
		local x = (i - 1) * 178
		labels[i] = words(area, x, 160, 168, 24, 16, "", Enum.TextXAlignment.Center)
		for k, by in { -1, 1 } do
			local b = button(area, x + (k - 1) * 86, 190, 82, 60, if by < 0 then "−" else "+", function()
				if sent then return end
				now[i] = (now[i] + by) % 12
				paint()
			end)
			b.TextSize = 28
			first = first or b
		end
	end
	paint()
	return first
end
function draw.memory(p)
	local S, squares, pressed, playing = 62, {}, {}, 0
	local say = words(area, 290, 20, 220, 60, 17, "Watch")
	local function show()
		playing += 1
		local mine = playing
		table.clear(pressed)
		say.Text = "Watch"
		task.spawn(function()
			task.wait(0.6)
			for _, n in p.sequence do
				if mine ~= playing or not gui.Enabled then return end
				squares[n + 1].BackgroundColor3 = ON
				task.wait(0.42)
				squares[n + 1].BackgroundColor3 = PLAIN
				task.wait(0.16)
			end
			if mine == playing then
				playing = 0
				say.Text = `Now press the {#p.sequence} squares in order`
			end
		end)
	end
	for i = 1, 16 do
		squares[i] = button(area, ((i - 1) % 4) * S + 10, ((i - 1) // 4) * S + 6, S - 6, S - 6, "", function()
			if sent or playing ~= 0 then return end
			table.insert(pressed, i - 1)
			local b = squares[i]
			b.BackgroundColor3 = ON
			task.delay(0.18, function() b.BackgroundColor3 = PLAIN end)
			say.Text = `{#pressed} of {#p.sequence}`
			if #pressed == #p.sequence then send(pressed) end
		end)
	end
	button(area, 290, 96, 180, 50, "Watch again", function()
		if not sent and playing == 0 then show() end
	end)
	show()
	return squares[1]
end
function draw.code(p)
	local at, stopped, labels, first = { 1, 3, 5, 7 }, {}, {}, nil :: GuiObject?
	local function value(c: number): number return p.columns[c][(at[c] - 1) % 8 + 1] end
	for c = 1, 4 do
		local x = (c - 1) * 132
		words(area, x, 2, 122, 40, 34, tostring(p.target[c]), Enum.TextXAlignment.Center).TextColor3 = GOAL
		labels[c] = words(area, x, 56, 122, 100, 74, "", Enum.TextXAlignment.Center)
		local b: TextButton
		b = button(area, x, 176, 122, 66, "Stop", function()
			if sent then return end
			stopped[c] = not stopped[c]
			b.Text = if stopped[c] then "Again" else "Stop"
			local all = {}
			for i = 1, 4 do
				if not stopped[i] then return end
				all[i] = value(i)
			end
			send(all)
		end)
		first = first or b
	end
	local t = 0
	tick = function(dt: number)
		t += dt
		if t > 0.5 then
			t = 0
			for c = 1, 4 do
				if not stopped[c] then
					at[c] += 1
				end
			end
		end
		for c, l in labels do
			l.Text = tostring(value(c))
			l.TextColor3 = if stopped[c] then (if value(c) == p.target[c] then ON else Color3.fromRGB(255, 115, 102)) else WHITE
		end
	end
	return first
end
function draw.balance(p)
	local now, first, marks, nums = table.clone(p.start), nil :: GuiObject?, {}, {}
	local function where(v: number): number return math.clamp((v + 20) / 60, 0, 1) * 150 end -- meters run from -20 to 40
	local function paint()
		local ok = true
		for i, v in Puzzles.meters(p.links, now) do
			local good = v >= p.goal[i][1] and v <= p.goal[i][2]
			marks[i].Position, marks[i].BackgroundColor3 = UDim2.fromOffset(-6, 150 - where(v) - 3), if good then ON else WHITE
			nums[i].Text = tostring(now[i])
			if not good then ok = false end
		end
		if ok then send(now) end
	end
	for i = 1, 4 do
		local x = (i - 1) * 132
		local m = bar(area, x + 46, 4, 32, 150, Color3.fromRGB(8, 12, 10))
		bar(m, 0, 150 - where(p.goal[i][2]) - 4, 32, math.max(13, where(p.goal[i][2]) - where(p.goal[i][1]) + 8), Color3.fromRGB(44, 110, 66))
		marks[i] = bar(m, -6, 0, 44, 6, WHITE)
		nums[i] = words(area, x, 160, 122, 22, 16, "", Enum.TextXAlignment.Center)
		for k, by in { -1, 1 } do
			local b = button(area, x + (k - 1) * 62, 188, 58, 62, if by < 0 then "−" else "+", function()
				if sent then return end
				now[i] = math.clamp(now[i] + by, 0, 10)
				paint()
			end)
			b.TextSize = 26
			first = first or b
		end
	end
	paint()
	return first
end
function draw.firewall(p)
	local H, row, x = 29, 4, -60
	local answer: { number } = {}
	local field = make("Frame", area, { Size = UDim2.fromOffset(400, H * 8), BackgroundColor3 = Color3.fromRGB(8, 12, 10), BorderSizePixel = 0, ClipsDescendants = true })
	local walls: { { Frame } } = {}
	for i, g in p.gaps do
		walls[i] = { bar(field, 0, 0, 12, g * H, GOAL), bar(field, 0, (g + 1) * H, 12, (7 - g) * H, GOAL) }
	end
	local dot = bar(field, 40, 0, 20, 20, ON)
	make("UICorner", dot, { CornerRadius = UDim.new(1, 0) })
	local function move(by: number) row = math.clamp(row + by, 0, 7) end
	local up, down = button(area, 416, 0, 108, 112, "Up", function() move(-1) end), button(area, 416, 120, 108, 112, "Down", function() move(1) end)
	local keys = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Up or input.KeyCode == Enum.KeyCode.W then
			move(-1)
		elseif input.KeyCode == Enum.KeyCode.Down or input.KeyCode == Enum.KeyCode.S then
			move(1)
		end
	end)
	field.Destroying:Connect(function() keys:Disconnect() end)
	tick = function(dt: number)
		if not sent then
			x += dt * 88
		end
		dot.Position = UDim2.fromOffset(40, row * H + 4)
		for i, w in walls do
			local at = 150 + i * 120 - x
			for _, b in w do
				b.Position = UDim2.fromOffset(at, b.Position.Y.Offset)
			end
			if at < 50 and not answer[i] then
				answer[i] = row
				local through = row == p.gaps[i]
				for _, b in w do
					b.BackgroundColor3 = if through then ON else Color3.fromRGB(255, 115, 102)
				end
				if not through then -- back to the start, and it costs time
					x = -60
					table.clear(answer)
					for _, o in walls do
						for _, b in o do
							b.BackgroundColor3 = GOAL
						end
					end
					return
				end
				if i == #p.gaps then send(answer) end
			end
		end
	end
	return down or up
end

local function hide()
	if not gui.Enabled then return end
	gui.Enabled, Rigs.open, tick = false, false, nil
	GuiService.SelectedObject = nil
	area:ClearAllChildren()
end
local function size()
	local v = gui.AbsoluteSize
	fit.Scale = math.clamp(math.min((v.X - 16) / 560, (v.Y - 12) / 350), 0.5, 1.5)
end
Storage.Hack.OnClientEvent:Connect(function(seed: number?, time: any)
	hide()
	if not seed then return end
	local p = Puzzles.make(seed)
	area:ClearAllChildren()
	title.Text, how.Text, sent, long, ends = (Puzzles.names :: any)[p.kind], (Puzzles.how :: any)[p.kind], false, time or 45, os.clock() + (time or 45)
	gui.Enabled, Rigs.open = true, true
	size()
	UserInputService.MouseIconEnabled = true
	local first = draw[p.kind](p)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then GuiService.SelectedObject = first end
end)
UserInputService.InputBegan:Connect(function(input)
	if gui.Enabled and input.KeyCode == Enum.KeyCode.ButtonB then Storage.Hack:FireServer(nil) end
end)
Storage.State:GetAttributeChangedSignal("Phase"):Connect(hide)
RunService.RenderStepped:Connect(function(dt)
	if not gui.Enabled then return end
	local left = math.clamp((ends - os.clock()) / long, 0, 1)
	clock.Size = UDim2.fromOffset(524 * left, 4)
	clock.BackgroundColor3 = if left < 0.25 then Color3.fromRGB(255, 115, 102) else ON
	if tick then tick(dt) end
end)
