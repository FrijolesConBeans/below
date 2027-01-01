--!strict
-- Shared between the client scripts: building a man or a gun from ReplicatedStorage.Kit, and what this player is doing right now
local Storage = game:GetService("ReplicatedStorage")
local Arms = require(Storage.Arms)
local Kit = Storage:WaitForChild("Kit")
export type Rig = { man: string, model: Model, base: BasePart, head: BasePart?, bones: { [string]: Bone }, rest: { [string]: CFrame } }
local Rigs = {
	open = false, -- a menu is up: no looking, no shooting
	aim = 0, -- 0 held at the hip, 1 looking down the sights
	kick = 0, -- how hard the last shots are still pushing
	mine = nil :: { rig: Rig, out: { [string]: CFrame }, base: CFrame, hold: CFrame, gun: string? }?,
}
function Rigs.man(name: string, parent: Instance): Rig
	local model = (Kit.Men:FindFirstChild(name) or Kit.Men.Worker):Clone() :: Model
	local rig: Rig = { man = name, model = model, base = model:FindFirstChild("RootPart") :: BasePart, head = nil, bones = {}, rest = {} }
	for _, d in model:GetDescendants() do
		if d:IsA("Bone") then
			rig.bones[d.Name], rig.rest[d.Name] = d, d.CFrame
		elseif d:IsA("MeshPart") and d.Name:match("_head$") then
			rig.head = d
		end
	end
	model.Parent = parent
	return rig
end
function Rigs.wear(rig: Rig, out: { [string]: CFrame }, base: CFrame)
	rig.base.CFrame = base
	for name, c in out do
		local b = rig.bones[name]
		if b then b.Transform = c end
	end
end
function Rigs.gun(name: string, parent: Instance): Model?
	local from = Arms.guns[name] and Kit.Guns:FindFirstChild(name)
	if not from then return nil end
	local m = from:Clone() :: Model
	m.Parent = parent
	return m
end
return Rigs
