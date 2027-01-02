--!strict
-- Names over people's heads. In the lobby everyone's, in a heist only your own team's, through walls. Nobody gets a name over a monster or a rival.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Teams = require(Storage.Teams)
local me = Players.LocalPlayer
local tags: { [Player]: BillboardGui } = {}

local function body(p: Player): BasePart? return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart? end
local function make(p: Player): BillboardGui
	local g = Instance.new("BillboardGui")
	g.Name, g.Size, g.StudsOffsetWorldSpace, g.ResetOnSpawn = "Tag", UDim2.fromOffset(160, 22), Vector3.new(0, 4, 0), false
	local l = Instance.new("TextLabel")
	l.Name, l.Size, l.BackgroundTransparency, l.FontFace, l.TextSize, l.TextStrokeTransparency = "Words", UDim2.fromScale(1, 1), 1, Font.fromEnum(Enum.Font.Gotham), 14, 0.6
	l.Parent = g
	g.Parent = me:WaitForChild("PlayerGui")
	tags[p] = g
	return g
end
Players.PlayerRemoving:Connect(function(p)
	if tags[p] then tags[p]:Destroy() end
	tags[p] = nil
end)
task.spawn(function()
	while true do
		local mine = body(me)
		local busy = mine ~= nil and (mine:GetAttribute("Heist") or mine:GetAttribute("Monster")) == true
		for _, p in Players:GetPlayers() do
			if p == me then continue end
			local root = body(p)
			local g = tags[p] or make(p)
			local away = root ~= nil and (root:GetAttribute("Heist") or root:GetAttribute("Monster")) == true
			local friend = busy and root ~= nil and root:GetAttribute("Heist") == true and p:GetAttribute("Team") ~= nil and p:GetAttribute("Team") == me:GetAttribute("Team")
			g.Enabled = root ~= nil and (friend or (not busy and not away))
			if not g.Enabled or not root then continue end
			local team = (if busy then p:GetAttribute("Team") else p:GetAttribute("Pick")) :: number?
			g.Adornee, g.AlwaysOnTop, g.MaxDistance = root, friend, if friend then 400 else 70
			(g :: any).Words.Text = if root:GetAttribute("Down") then `{p.DisplayName} is down` else p.DisplayName;
			(g :: any).Words.TextColor3 = if team then Teams.colors[team] else Color3.fromRGB(230, 232, 226)
		end
		task.wait(0.3)
	end
end)
