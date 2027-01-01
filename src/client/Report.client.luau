--!strict
-- Only for the owner: if something breaks, the message shows small at the bottom of the screen, so a phone screenshot is enough to fix it
local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local me = Players.LocalPlayer
if me.UserId ~= game.CreatorId then return end
local label: TextLabel?, count = nil, 0
local seen: { [string]: boolean } = {}
LogService.MessageOut:Connect(function(text, kind)
	if kind ~= Enum.MessageType.MessageError then return end
	if seen[text] then return end
	seen[text] = true
	count += 1
	if not label then
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "Report", false, 50
		local l = Instance.new("TextLabel")
		l.AnchorPoint, l.Position, l.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -4), UDim2.new(0.7, 0, 0, 30)
		l.BackgroundColor3, l.BackgroundTransparency, l.TextColor3, l.TextSize, l.TextWrapped, l.Font = Color3.new(), 0.4, Color3.fromRGB(255, 170, 160), 11, true, Enum.Font.Gotham
		l.Parent = gui
		gui.Parent = me:WaitForChild("PlayerGui")
		label = l
	end
	if label then label.Text = `Problem {count}: {text:sub(1, 220)}` end
end)
