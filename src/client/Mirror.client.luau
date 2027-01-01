--!strict
-- The mirror in the lobby. Roblox has no real mirrors, so this draws a second you on the glass, standing as far behind it as you are in front.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Rigs = require(script.Parent.Rigs)
local me = Players.LocalPlayer
local PX = 50 -- dots per stud
local glass = workspace:WaitForChild("Lobby"):WaitForChild("Mirror") :: BasePart
local gui = Instance.new("SurfaceGui")
gui.Name, gui.Adornee, gui.Face, gui.ResetOnSpawn, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence =
	"Mirror", glass, Enum.NormalId.Front, false, Enum.SurfaceGuiSizingMode.PixelsPerStud, PX, 0
gui.ClipsDescendants = true
local view = Instance.new("ViewportFrame")
view.AnchorPoint, view.BorderSizePixel, view.BackgroundColor3 = Vector2.new(0.5, 0.5), 0, Color3.fromRGB(30, 40, 33)
view.Ambient, view.LightColor, view.LightDirection = Color3.fromRGB(105, 108, 98), Color3.fromRGB(190, 180, 155), Vector3.new(-0.3, -1, -0.4)
view.Parent = gui
local world = Instance.new("WorldModel")
world.Parent = view
local eye = Instance.new("Camera")
eye.Parent = view
view.CurrentCamera = eye
gui.Parent = me:WaitForChild("PlayerGui")

-- The hall behind you, turned around the glass. Boxes and furniture only, with their light painted in
local behind = Instance.new("Folder")
behind.Name, behind.Parent = "Behind", world
local HIDE = { Shade = true, Mark = true, Under = true }
local function across(c: CFrame): CFrame
	local b = glass.CFrame:ToObjectSpace(c)
	local p, f = b.Position, b.LookVector
	return glass.CFrame * CFrame.lookAlong(Vector3.new(p.X, p.Y, -p.Z), Vector3.new(f.X, f.Y, -f.Z), if math.abs(f.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis)
end
local built, looked = 0, 0
local function room()
	if os.clock() < looked + 2 then return end -- parts come and go, so look again now and then
	looked = os.clock()
	local found: { BasePart } = {}
	for _, name in { "Walls", "Dressing", "Furniture", "Lamps" } do
		local folder = (glass.Parent :: Instance):FindFirstChild(name)
		for _, p in if folder then folder:GetChildren() else {} do
			if p:IsA("BasePart") and not HIDE[p.Name] and p.Name ~= "Wall" and p.Position.X < glass.Position.X + 79 and glass.CFrame:PointToObjectSpace(p.Position).Z < -0.6 then
				table.insert(found, p)
			end
		end
	end
	if #found == built then return end
	built = #found
	behind:ClearAllChildren()
	for _, p in found do
		local c = p:Clone() :: BasePart
		c:ClearAllChildren()
		c.CFrame = across(p.CFrame)
		if p.Name ~= "Lamp" and not p:IsA("MeshPart") then
			c.Material, c.Color = Enum.Material.SmoothPlastic, p.Color:Lerp(Color3.fromRGB(8, 9, 8), 0.62)
		end
		c.Parent = behind
	end
end

local rig: Rigs.Rig?, gun: Model?, gunName: string? = nil, nil, nil
RunService:BindToRenderStep("Mirror", Enum.RenderPriority.Last.Value + 1, function()
	local mine, cam = Rigs.mine, workspace.CurrentCamera
	local e = glass.CFrame:PointToObjectSpace(cam.CFrame.Position) -- in front of the glass is -Z
	local away = -e.Z
	gui.Enabled = mine ~= nil and away > 0.4 and away < 30 and math.abs(e.X) < 20
	if not gui.Enabled or not mine then return end
	room()
	if not rig or rig.man ~= mine.rig.man then
		if rig then rig.model:Destroy() end
		rig = Rigs.man(mine.rig.man, world)
	end
	if gunName ~= mine.gun then
		if gun then gun:Destroy() end
		gun, gunName = if mine.gun then Rigs.gun(mine.gun, world) else nil, mine.gun
	end
	local b = glass.CFrame:ToObjectSpace(mine.base)
	local p, f = b.Position, b.LookVector
	local there = glass.CFrame * CFrame.lookAlong(Vector3.new(p.X, p.Y, -p.Z), Vector3.new(f.X, f.Y, -f.Z))
	if rig then Rigs.wear(rig, mine.out, there) end
	if gun then gun:PivotTo(there * mine.base:ToObjectSpace(mine.hold)) end
	-- The picture is centred on the spot right across from your eyes, and the glass cuts it off. That's what makes it behave like a mirror
	local half = math.min(12, away * math.tan(math.rad(59)))
	view.Size = UDim2.fromOffset(half * 2 * PX, half * 2 * PX)
	view.Position = UDim2.fromOffset((glass.Size.X / 2 - e.X) * PX, (glass.Size.Y / 2 - e.Y) * PX)
	eye.FieldOfView = math.deg(2 * math.atan(half / away))
	eye.CFrame = CFrame.lookAlong(cam.CFrame.Position, -glass.CFrame.LookVector)
end)
