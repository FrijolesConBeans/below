--!strict
-- A round of Heist in the hospital: computers, cards and doors, loot, lockers, the exits, the vault and the monster. The server decides all of it.
-- Rules from shared/match.ts in the browser game. Game.server says when it starts and who is in it.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Storage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Arms = require(Storage.Arms)
local Bags = require(script.Parent.Bags)
local Config = require(Storage.Config)
local Hits = require(script.Parent.Hits)
local Hunter = require(script.Parent.Hunter)
local Life = require(Storage.Simulation.Life)
local Loot = require(Storage.Loot)
local Progress = require(Storage.Progress)
local Puzzles = require(Storage.Puzzles)
local State, Note, Hack = Storage.State, Storage.Note, Storage.Hack
local M, AWAY = 3.6, Vector3.new(-1500, 0, 0)
local map = workspace.Hospital
local plan = HttpService:JSONDecode(ServerStorage.Things.HospitalPlan.Value)
local LOUD = { pistol = 38, revolver = 52, compact = 40, smg = 42, double = 58, rifle = 54, drum = 58, lmg = 62 } -- metres a shot is heard
local HACK, JAM, LOCKDOWN, LONGEST = 45, 5, 90, 900
local Heist = {
	running = false,
	pack = nil :: ((Player) -> { string })?, -- what somebody brings. Called once, when they go in
	skill = nil :: ((Player) -> Progress.Skill)?, -- what their class does
	done = nil :: ((Player, Progress.Result) -> ())?, -- it's over for somebody: they got out, or they didn't
	hunted = nil :: ((Player, number, number) -> ())?, -- it's over for somebody who was the monster: how many they caught, and how long they played
}

local function place(s: { number }): Vector3 return Vector3.new(s[1], s[2], s[3]) * M + AWAY end
local function spots(list: { { number } }): { Loot.Spot }
	local out = {}
	for i, s in list do
		out[i] = { at = place(s), need = s[4], far = s[5], passage = s[6] == 1 }
	end
	return out
end
local small, big = spots(plan.loot), spots(plan.big)
local floor: { Vector3 } = {}
for i, s in big do
	floor[i] = s.at
end

type Computer = { state: string, user: Player?, limit: number, seed: number, since: number, stand: Vector3, model: Model, prompt: ProximityPrompt }
type DoorState = { leaf: BasePart, shut: CFrame, lock: string, open: boolean, broken: boolean, moved: number, prompt: ProximityPrompt }
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "Loot", workspace
local inside: { [Player]: boolean } = {}
local computers: { Computer }, doors: { DoorState } = {}, {}
-- A monster: played by the computer (brain) or by somebody (player). part is the plain block that bullets hit and everyone's device draws the Alpha over
type Mon = {
	brain: Hunter.Hunter?,
	player: Player?,
	part: BasePart,
	pos: Vector3,
	yaw: number,
	room: number,
	health: number,
	shield: number,
	full: number,
	most: number,
	hurtAt: number,
	claws: number,
	leaps: number,
	darks: number,
	blow: number, -- when the swing on its way lands. 0: none
	leapt: number, -- until when a leap can still hit
	caught: number,
	tries: { [any]: number }, -- swings at the same locked door or generator
}
local mons: { Mon } = {}
local dens = Instance.new("Folder")
dens.Name, dens.Parent = "Beasts", workspace
local hitBy: { [Player]: Mon } = {}
local fell: { [Player]: boolean } = {}
local grade = "normal"
local began, sealedAt, vaultAt = 0, 0, 0
local exits, vault = "shut", "shut"
local from: { [Player]: CFrame } = {} -- where they stood before they climbed into a locker
local hiding: { [number]: Player } = {}
local healing: { [Player]: { what: string, at: number } } = {}
local stepAt: { [Player]: number } = {}
local seenAt: { [Player]: number } = {}
local solved: { [Player]: number }, picked: { [Player]: number }, helped: { [Player]: number } = {}, {}, {}
local warned = 0

local function body(p: Player): (BasePart?, Humanoid?)
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?, c and c:FindFirstChildOfClass("Humanoid")
end
local function feet(root: BasePart, humanoid: Humanoid): Vector3 return root.Position - Vector3.yAxis * (root.Size.Y / 2 + humanoid.HipHeight) end
local function able(p: Player, at: Vector3, reach: number): BasePart?
	local root, humanoid = body(p)
	if not Heist.running or not inside[p] or not root or not humanoid or root:GetAttribute("Down") or root:GetAttribute("Dead") or humanoid.Health <= 0 then return nil end
	return if (root.Position - at).Magnitude <= reach then root else nil
end
local function monster(p: Player): Mon?
	for _, m in mons do
		if m.player == p then return m end
	end
	return nil
end
local function tell(text: string)
	for p in inside do
		Note:FireClient(p, text)
	end
end
local function noise(at: Vector3, metres: number)
	for _, m in mons do
		if m.brain then m.brain:hear(at, metres * M) end
	end
end
local function button(parent: Instance, action: string, object: string, hold: number, reach: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name, p.ActionText, p.ObjectText, p.HoldDuration, p.MaxActivationDistance, p.RequiresLineOfSight = "Prompt", action, object, hold, reach, false
	p.KeyboardKeyCode, p.GamepadKeyCode, p.Parent = Enum.KeyCode.E, Enum.KeyCode.ButtonX, parent
	return p
end

-- ---- things on the floor and on desks
local function lay(thing: Bags.Thing, at: Vector3)
	local kind = thing.kind
	local g, v = Arms.guns[kind], Loot.valuables[kind]
	local m: Model
	if g then
		m = (Storage.Kit.Guns:FindFirstChild(kind) :: Model):Clone()
		m:PivotTo(CFrame.new(at + Vector3.yAxis * 0.14) * CFrame.Angles(0, math.random() * 6.3, 0) * CFrame.Angles(0, 0, math.pi / 2))
	else
		m = (ServerStorage.Things:FindFirstChild((kind:gsub(":", "_"))) or ServerStorage.Things.phone):Clone() :: Model
		m:PivotTo(CFrame.new(at) * CFrame.Angles(0, math.random() * 6.3, 0))
	end
	m.Name = "Item"
	m:SetAttribute("Kind", kind)
	local handle = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart") :: BasePart
	local name = if g then g.name else Loot.name(kind)
	if v then name = `{name}, ${v.value}` .. (if v.slots > 1 then `, {v.slots} slots` else "") end
	local p = button(handle, "Take", name, if v and v.big then 0.7 else 0, if v and v.big then 8 else 7)
	m.Parent = folder
	p.Triggered:Connect(function(player)
		if not m.Parent or not able(player, handle.Position, 14) then return end
		local ok, why, back = Bags.take(player, thing)
		if why then Note:FireClient(player, why) end
		if not ok then return end
		m:Destroy()
		if back then lay(back, at) end
		if v and v.value >= 2500 then Note:FireClient(player, `{v.name}. Worth ${v.value} if you get it out`) end
	end)
end
local function scatter(things: { Bags.Thing }, at: Vector3)
	for i, t in things do
		local r = 1.8 + i * 0.14
		lay(t, at + Vector3.new(math.sin(i * 2.4) * r, 0.05, math.cos(i * 2.4) * r))
	end
end

local SOUND = { door = "rbxassetid://101652269954954", creak = "rbxassetid://111690628515428", latch = "rbxassetid://118834746288727", knock = "rbxassetid://96079699326123" }
local function ring(name: string, source: BasePart, volume: number, pitch: number)
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = (SOUND :: any)[name], volume, pitch, Enum.RollOffMode.InverseTapered, 8, 140
	s.Parent = source
	s:Play()
	task.delay(6, function() s:Destroy() end)
end

-- ---- doors
local function swing(i: number, open: boolean, how: string, quiet: number?)
	local d = doors[i]
	if how ~= "hand" then d.lock = "" end
	if how == "break" then d.broken = true end
	d.open, d.moved = open, os.clock()
	d.leaf.CanCollide, d.leaf.CanQuery = not open, not open
	d.leaf:SetAttribute("Lock", d.lock)
	d.leaf:SetAttribute("How", how)
	local w = math.max(d.leaf.Size.X, d.leaf.Size.Z) / 2
	local wide = d.leaf.Size.X > d.leaf.Size.Z
	local hinge = d.shut * (if wide then CFrame.new(-w, 0, 0) else CFrame.new(0, 0, -w))
	local goal = if open then hinge * CFrame.Angles(0, if how == "break" then 1.9 else 1.5, 0) * hinge:ToObjectSpace(d.shut) else d.shut
	TweenService:Create(d.leaf, TweenInfo.new(if how == "break" then 0.12 else 0.4, Enum.EasingStyle.Quad), { CFrame = goal }):Play()
	d.leaf:SetAttribute("Open", open)
	ring(
		if how == "break" then "door" elseif how == "card" or how == "pick" then "latch" else "creak",
		d.leaf,
		if how == "break" then 1 else 0.45,
		if how == "break" then 0.7 else 1
	)
	d.prompt.ActionText, d.prompt.ObjectText, d.prompt.Enabled = if open then "Close" else "Open", "Door", not d.broken
	noise(d.shut.Position, (if how == "break" then 45 elseif how == "card" then 9 else 8) * (quiet or 1))
end
for _, child in map.Doors:GetChildren() do
	local leaf = child :: BasePart
	local i = (leaf:GetAttribute("Number") :: number) + 1
	local prompt = button(leaf, "Open", "Door", 0, 7.5)
	prompt.Enabled = false
	doors[i] = { leaf = leaf, shut = leaf.CFrame, lock = "", open = false, broken = false, moved = 0, prompt = prompt }
	prompt.Triggered:Connect(function(player)
		local d = doors[i]
		local m = monster(player)
		if m and not d.broken and os.clock() - d.moved > 0.45 and (m.pos - d.shut.Position).Magnitude < 16 then
			if d.open or d.lock == "" then
				swing(i, not d.open, "hand")
			else
				Note:FireClient(player, "Locked. Use your claws")
			end
			return
		end
		if not able(player, d.shut.Position, 15) or d.broken or os.clock() - d.moved < 0.45 then return end
		if d.open then
			swing(i, false, "hand", Bags.skill(player).quiet)
		elseif d.lock == "" then
			swing(i, true, "hand", Bags.skill(player).quiet)
		elseif Bags.opens(player, d.lock) then
			swing(i, true, "card", Bags.skill(player).quiet)
		elseif Bags.count(player, "lockpick") > 0 then
			local kept = math.random() < Bags.skill(player).keep
			if not kept then Bags.use(player, "lockpick") end
			swing(i, true, "pick", Bags.skill(player).quiet)
			picked[player] = (picked[player] or 0) + 1
			Note:FireClient(player, if kept then "You picked the lock, and the pick held" else "You picked the lock")
		else
			Note:FireClient(player, if d.lock == "black" then "You need the black card" else `You need the {d.lock} card or a higher one`)
			noise(d.shut.Position, 6)
			ring("latch", d.leaf, 0.4, 0.8)
		end
	end)
end

local gates: { [string]: { BasePart } } = { exits = {}, vault = {} }
local still: { [BasePart]: CFrame } = {}
for _, g in map.Gates:GetChildren() do
	local p = g :: BasePart
	table.insert(if p.Name == "VaultDoor" then gates.vault else gates.exits, p)
	still[p] = p.CFrame
end
local function gate(what: string, open: boolean)
	for _, g in gates[what] do
		g.CanCollide, g.CanQuery = not open, not open
		TweenService:Create(g, TweenInfo.new(2.4, Enum.EasingStyle.Sine), { CFrame = still[g] * CFrame.new(0, if open then g.Size.Y - 0.6 else 0, 0) }):Play()
	end
end
local function inArea(part: BasePart, at: Vector3): boolean
	local v = part.CFrame:PointToObjectSpace(at)
	return math.abs(v.X) < part.Size.X / 2 and math.abs(v.Y) < part.Size.Y / 2 + 2 and math.abs(v.Z) < part.Size.Z / 2
end

-- ---- computers
local WORDS: { [string]: { any } } = {
	locked = { "Locked", Color3.fromRGB(255, 154, 122) },
	busy = { "In use", Color3.fromRGB(255, 202, 116) },
	jammed = { "Jammed", Color3.fromRGB(217, 212, 198) },
	done = { "Working", Color3.fromRGB(147, 232, 164) },
}
local function look(c: Computer, state: string)
	c.state, c.since = state, os.clock()
	if state ~= "busy" then c.user = nil end
	local screen = c.model:FindFirstChild("Screen") :: BasePart
	local text, light = screen:FindFirstChild("Words", true) :: TextLabel, screen:FindFirstChildOfClass("PointLight") :: PointLight
	text.Text, text.TextColor3, light.Color = WORDS[state][1], WORDS[state][2], WORDS[state][2]
	c.model:SetAttribute("State", state)
	c.prompt.Enabled = state == "locked"
end
local function unlock()
	for _, c in computers do
		if c.user then Hack:FireClient(c.user, nil) end
		look(c, "done")
	end
	exits, vault = "open", "open"
	gate("exits", true)
	gate("vault", true)
	State:SetAttribute("Exits", exits)
	State:SetAttribute("Vault", vault)
	tell("The exits and the vault are open")
	noise(still[gates.exits[1]].Position, 400)
end
local function jam(c: Computer)
	local p = c.user
	c.seed = math.random(1, 1e9)
	look(c, "jammed")
	if p then
		Hack:FireClient(p, nil)
		Note:FireClient(p, "That was wrong. It heard you")
	end
	noise(c.stand, 200 * (if p then Bags.skill(p).hush else 1))
end
local function working(p: Player): Computer?
	for _, c in computers do
		if c.user == p then return c end
	end
	return nil
end
local function stop(p: Player)
	healing[p] = nil
	local root = body(p)
	if root then root:SetAttribute("Healing", nil) end
	local c = working(p)
	if c then
		look(c, "locked")
		Hack:FireClient(p, nil)
	end
end
Hack.OnServerEvent:Connect(function(player, answer: unknown)
	local c = working(player)
	if not c or not Heist.running then return end
	if answer == nil then return stop(player) end
	if os.clock() - c.since < 2 or not able(player, c.stand, 16) then return end
	if not Puzzles.check(c.seed, answer) then return jam(c) end
	look(c, "done")
	Hack:FireClient(player, nil)
	solved[player] = (solved[player] or 0) + 1
	local done, need = State:GetAttribute("Done") :: number + 1, State:GetAttribute("Need") :: number
	State:SetAttribute("Done", done)
	if done >= need then
		unlock()
	else
		tell(`{done} of {need} computers working`)
	end
end)
local function computer(i: number)
	local s = plan.computers[i]
	local at, yaw = place(s), s[4]
	local m = ServerStorage.Things.Computer:Clone() :: Model
	m:PivotTo(CFrame.new(at) * CFrame.Angles(0, yaw + math.pi, 0)) -- its screen faces -Z
	m.Parent = folder
	local face = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	local c: Computer = {
		state = "locked",
		user = nil,
		limit = HACK,
		seed = math.random(1, 1e9),
		since = 0,
		stand = at + face * 3.2 - Vector3.yAxis * 1.45 * M,
		model = m,
		prompt = button(m.PrimaryPart :: BasePart, "Use", "Computer", 0, 8),
	}
	table.insert(computers, c)
	look(c, "locked")
	c.prompt.Triggered:Connect(function(player)
		if c.state ~= "locked" or working(player) or not able(player, at, 15) then return end
		healing[player] = nil
		c.user = player
		look(c, "busy")
		c.user = player
		c.limit = HACK + Bags.skill(player).time
		Hack:FireClient(player, c.seed, c.limit)
	end)
end

-- ---- lockers
local function out(p: Player)
	local root = body(p)
	local n = root and root:GetAttribute("Hidden") :: number?
	if n then hiding[n] = nil end
	if root and n then
		root:SetAttribute("Hidden", nil)
		root.Anchored = false
		(root.Parent :: Model):PivotTo(from[p] or root.CFrame)
	end
	from[p] = nil
end
local function harm(p: Player, amount: number)
	local root = body(p)
	if not root then return end
	stop(p)
	if root:GetAttribute("Down") then -- only the monster reaches someone on the floor
		root:SetAttribute("Dead", true)
		return
	end
	local through = Bags.soak(p, amount)
	if through > 0 then Life.hurt(p, through) end
end
for _, child in map.Markers.Hides:GetChildren() do
	local part = child :: BasePart
	local n = (part:GetAttribute("Number") :: number) + 1
	local s = plan.hides[n]
	local at, face = place(s), Vector3.new(math.sin(s[4]), 0, math.cos(s[4]))
	local prompt = button(part, "Hide", "Locker", 0, 7)
	prompt.Triggered:Connect(function(player)
		local root = able(player, at, 14)
		local _, humanoid = body(player)
		if not root or not humanoid then return end
		if root:GetAttribute("Hidden") == n then return out(player) end
		if hiding[n] or root:GetAttribute("Hidden") then return end
		stop(player)
		hiding[n], from[player] = player, root.CFrame
		root.Anchored = true
		(root.Parent :: Model):PivotTo(CFrame.lookAlong(at + Vector3.yAxis * (root.Size.Y / 2 + humanoid.HipHeight), face))
		root:SetAttribute("Hidden", n)
		root:SetAttribute("Light", false)
		for _, m in mons do
			local b = m.brain
			if not b then continue end
			if b.prey == player and os.clock() - (seenAt[player] or 0) < 3 then
				b.check, b.prey = n, nil -- it watched you climb in
			elseif (b.pos - at).Magnitude < 12 * M then
				b:learn()
			end
		end
	end)
end

-- ---- healing, leaving things behind, and guns out of the bag
local verbs: { [string]: (Player, unknown) -> () } = {
	hold = function(p, at)
		local root = body(p)
		if not root or not able(p, root.Position, 1) or root:GetAttribute("Hidden") then return end
		local why = Bags.hold(p, at)
		if why then Note:FireClient(p, why) end
	end,
	drop = function(p, at)
		local root, humanoid = body(p)
		if not root or not humanoid or not able(p, root.Position, 1) or root:GetAttribute("Hidden") then return end
		local thing = Bags.drop(p, at)
		if thing then lay(thing, feet(root, humanoid) + root.CFrame.LookVector * 2.4 + Vector3.yAxis * 0.05) end
	end,
	heal = function(p)
		local root = body(p)
		if not root or not able(p, root.Position, 1) then return end
		if healing[p] then return stop(p) end
		local hp = (root:GetAttribute("Health") :: number?) or 100
		local med, band = Bags.count(p, "medkit") > 0 and hp < 100, Bags.count(p, "bandage") > 0 and hp < 75
		if not med and not band then
			return Note:FireClient(
				p,
				if hp >= 100 then "You're not hurt" elseif Bags.count(p, "bandage") > 0 then "Bandages only help below 75. You need a medkit" else "You have nothing to heal with"
			)
		end
		local what = if med and (hp <= 40 or not band) then "medkit" else "bandage"
		healing[p] = { what = what, at = os.clock() }
		root:SetAttribute("Healing", (if what == "medkit" then 6 else 2) * Bags.skill(p).heal)
	end,
}
local asked: { [Player]: number } = {}
Storage.Do.OnServerEvent:Connect(function(player, verb: unknown, more: unknown)
	local now = os.clock()
	if not inside[player] or now - (asked[player] or 0) < 0.1 or typeof(verb) ~= "string" or not verbs[verb] then return end
	asked[player] = now
	verbs[verb](player, more)
end)

-- ---- the monster
local function people(): { Hunter.Person }
	local list = {}
	for p in inside do
		local root, humanoid = body(p)
		if not root or not humanoid or humanoid.Health <= 0 or root:GetAttribute("Dead") then continue end
		local v, l = root.AssemblyLinearVelocity, root.CFrame.LookVector
		table.insert(list, {
			id = p,
			pos = feet(root, humanoid),
			yaw = math.atan2(-l.X, -l.Z),
			speed = Vector3.new(v.X, 0, v.Z).Magnitude,
			velocity = Vector3.new(v.X, 0, v.Z),
			hidden = root:GetAttribute("Hidden") :: number?,
			down = root:GetAttribute("Down") == true,
			crouch = root:GetAttribute("Crouch") == true,
			light = root:GetAttribute("Light") == true,
			busy = working(p) ~= nil or healing[p] ~= nil,
		})
	end
	return list
end
Heist.people = people
-- Opens a locker. true: somebody was in it
local function drag(n: number, by: Mon?): boolean
	local p = hiding[n]
	if not p then return false end
	out(p)
	if by then hitBy[p] = by end
	harm(p, 35)
	return true
end
local function wreck(what: string)
	if what == "exits" then
		exits, sealedAt = "sealed", os.clock()
		gate("exits", false)
		tell("The power to the exits is broken. Kill a monster, or you won't get out")
	else
		vault, vaultAt = "closing", os.clock()
		tell("The vault is closing")
	end
	State:SetAttribute("Exits", exits)
	State:SetAttribute("Vault", vault)
end
local function dark(at: Vector3)
	State:SetAttribute("DarkAt", at)
	State:SetAttribute("Dark", ((State:GetAttribute("Dark") :: number?) or 0) + 1)
end
local generators = { exits = place(plan.generators.exits) + Vector3.new(0, 0, -5.8), vault = place(plan.generators.vault) + Vector3.new(0, 0, -5.8) }
function Heist.world(): Hunter.World
	local hides = {}
	for i, s in plan.hides do
		hides[i] = { at = place(s), face = Vector3.new(math.sin(s[4]), 0, math.cos(s[4])) }
	end
	local near = {}
	for i, d in doors do
		near[i] = { at = d.shut.Position, shut = true, locked = false }
	end
	return {
		solid = { map.Walls, map.Gates, map.FurnitureBlocks },
		sight = { map.Walls, map.Gates, map.Doors, map.FurnitureBlocks },
		points = floor,
		computers = function()
			local l = {}
			for _, c in computers do
				if c.state ~= "done" then table.insert(l, c.stand) end
			end
			return l
		end,
		hides = hides,
		doors = function()
			for i, d in doors do
				near[i].shut, near[i].locked = not d.open and not d.broken, d.lock ~= ""
			end
			return near
		end,
		generators = generators,
		open = function(what) return (if what == "exits" then exits else vault) == "open" end,
		people = Heist.people,
		hurt = function(id, amount)
			hitBy[id] = nil
			harm(id, amount)
		end,
		drag = function(n) return drag(n) end,
		swing = function(i, how) swing(i, true, how) end,
		wreck = wreck,
		dark = dark,
	}
end

-- ---- somebody playing as the monster
-- A swing: the nearest person in front, or else the door, locker or generator
local function strike(m: Mon, range: number, cone: number, amount: number): boolean
	local ahead = Vector3.new(-math.sin(m.yaw), 0, -math.cos(m.yaw))
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { map.Walls, map.Gates, map.Doors, map.FurnitureBlocks }
	local best: Hunter.Person?, near = nil, math.huge
	for _, q in people() do
		local way = Vector3.new(q.pos.X - m.pos.X, 0, q.pos.Z - m.pos.Z)
		local far = way.Magnitude
		if q.hidden or far > range or math.abs(q.pos.Y - m.pos.Y) > 6.5 or far + (if q.down then range else 0) >= near then continue end
		if far > 2.2 and way.Unit:Dot(ahead) < cone then continue end
		local a = m.pos + Vector3.yAxis * 4.5
		if workspace:Raycast(a, q.pos + Vector3.yAxis * (if q.down then 1.4 else 3.2) - a, params) then continue end
		best, near = q, far + (if q.down then range else 0)
	end
	if not best then return false end
	hitBy[best.id] = m
	harm(best.id, amount)
	return true
end
local function claw(m: Mon)
	if strike(m, 2.4 * M, 0.5, 35) then return end
	local ahead = Vector3.new(-math.sin(m.yaw), 0, -math.cos(m.yaw))
	local function front(at: Vector3, reach: number): boolean
		local way = at - m.pos
		local flat = Vector3.new(way.X, 0, way.Z)
		return math.abs(way.Y) < 9 and flat.Magnitude < reach and flat.Magnitude > 0.01 and flat.Unit:Dot(ahead) > 0.3
	end
	for i, d in doors do
		if d.open or d.broken or not front(d.shut.Position, 8) then continue end
		m.tries[i] = (m.tries[i] or 0) + 1
		if d.lock == "" or m.tries[i] >= 3 then
			swing(i, true, if d.lock == "" then "hand" else "break")
		else
			ring("door", d.leaf, 0.8, 0.9)
		end
		return
	end
	for n, h in plan.hides do
		if front(place(h), 8) then
			drag(n, m)
			return
		end
	end
	for what, at in generators :: { [string]: Vector3 } do
		if (if what == "exits" then exits else vault) ~= "open" or not front(at + Vector3.new(0, 0, 5.8), 12) then continue end
		m.tries[what] = (m.tries[what] or 0) + 1
		if m.tries[what] >= 4 then
			m.tries[what] = 0
			wreck(what)
		end
		return
	end
end
local function own(m: Mon, p: Player, now: number)
	local root, humanoid = body(p)
	if not root or not humanoid or root:GetAttribute("Monster") ~= true then return end
	m.pos = feet(root, humanoid)
	local l = root.CFrame.LookVector
	m.yaw = math.atan2(-l.X, -l.Z)
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { map.Walls, map.Gates, map.FurnitureBlocks }
	local up = workspace:Raycast(m.pos + Vector3.yAxis * 2, Vector3.yAxis * 14, params)
	m.room = if up then up.Distance + 2 else 14
	local function new(name: string, had: number): number? -- a new press since last time?
		local n = (root:GetAttribute(name) :: number?) or 0
		return if n > had then n else nil
	end
	local c, j, d = new("Claws", m.claws), new("Leaps", m.leaps), new("Darks", m.darks)
	if c then
		m.claws, m.blow = c, now + 0.3
	end
	if j then
		m.leaps, m.leapt = j, now + Config.monster.lungeFor + 0.1
	end
	if d then
		m.darks = d
		dark(m.pos)
	end
	if m.blow > 0 and now >= m.blow then
		m.blow = 0
		claw(m)
	end
	if now < m.leapt and strike(m, 6.5, 0.2, 40) then m.leapt = 0 end
	root:SetAttribute("MonsterLife", math.max(0, (m.health + m.shield) / (m.most + m.full)))
end
-- It's over for the person in it. The round may go on
local function retire(m: Mon)
	local p = m.player
	m.player = nil
	if p and Heist.hunted then Heist.hunted(p, m.caught, os.clock() - began) end
end

Hits.beast = function(amount, by, which)
	local found: number? = nil
	for i, m in mons do
		if m.part == which or m.player == which then found = i end
	end
	local m = if found then mons[found] else nil
	if not found or not m then return end
	m.hurtAt = os.clock()
	local soak = math.min(m.shield, amount)
	m.shield -= soak
	m.health -= amount - soak
	m.part:SetAttribute("Flinch", ((m.part:GetAttribute("Flinch") :: number?) or 0) + 1)
	if m.health > 0 then
		if m.brain then m.brain:shot(amount, by) end
		return
	end
	m.part:SetAttribute("Dead", true)
	m.part.CanQuery = false
	table.remove(mons, found)
	State:SetAttribute("Monsters", #mons)
	tell(if #mons == 0 then "It's dead" else `One is dead. {#mons} left`)
	if exits == "sealed" then
		exits = "open"
		gate("exits", true)
		State:SetAttribute("Exits", exits)
		tell("It's dead. The exits are open again")
	end
	retire(m)
end
Hits.heard = function(player, g)
	if not Heist.running or not inside[player] then return end
	for name, x in Arms.guns do
		local root = body(player)
		if x == g and root then noise(root.Position, LOUD[name]) end
	end
end

-- ---- the round
local function result(p: Player, got: boolean)
	local large, rare = 0, 0
	if got then
		large, rare = Bags.prizes(p)
	end
	local r = {
		out = got,
		worth = if got then Bags.value(p) else 0,
		haul = if got then Bags.haul(p) else {},
		solved = solved[p] or 0,
		team = (State:GetAttribute("Done") :: number?) or 0,
		seconds = os.clock() - began,
		big = large,
		rare = rare,
		picked = picked[p] or 0,
		helped = helped[p] or 0,
	}
	if Heist.done then Heist.done(p, r) end
end
function Heist.stop()
	if Heist.running then
		for p in inside do
			result(p, false)
		end
		for _, m in table.clone(mons) do
			retire(m)
		end
	end
	Heist.running = false
	for _, c in computers do
		if c.user then Hack:FireClient(c.user, nil) end
	end
	for p in inside do
		out(p)
		Bags.clear(p)
	end
	table.clear(inside)
	table.clear(computers)
	table.clear(hiding)
	table.clear(healing)
	table.clear(solved)
	table.clear(picked)
	table.clear(helped)
	folder:ClearAllChildren()
	table.clear(hitBy)
	table.clear(fell)
	table.clear(mons)
	dens:ClearAllChildren()
	for _, d in doors do
		d.prompt.Enabled = false
	end
end
-- monsters: the people who are it. played: how many more the computer plays
function Heist.begin(players: { Player }, level: string, seed: number?, monsters: { Player }?, played: number?)
	Heist.stop()
	local r = Random.new(seed or math.random(1, 1e9))
	local function rnd(): number return r:NextNumber() end
	for _, p in players do
		inside[p] = true
		Bags.begin(p, if Heist.pack then Heist.pack(p) else nil, if Heist.skill then Heist.skill(p) else nil)
	end
	local n = math.clamp(#players, 1, #Loot.need)
	for i, d in doors do
		d.lock, d.broken, d.open = plan.locks[i], false, false
		d.leaf.CFrame, d.leaf.CanCollide, d.leaf.CanQuery, d.prompt.Enabled, d.prompt.ActionText = d.shut, true, true, true, "Open"
		d.prompt.ObjectText = if d.lock == "" then "Door" elseif d.lock == "black" then "Needs the black card" else `Needs the {d.lock} card or higher`
		d.leaf:SetAttribute("Lock", d.lock)
		d.leaf:SetAttribute("Open", false)
	end
	exits, vault = "shut", "shut"
	gate("exits", false)
	gate("vault", false)
	local list = {}
	for i, c in plan.computers do
		list[i] = { at = place(c), need = 0, far = c[5], passage = false }
	end
	for _, i in Loot.computers(list, rnd, Loot.screens(n)) do
		computer(i)
	end
	for _, l in Loot.round(small, big, rnd, n) do
		lay({ kind = l.kind }, l.at)
	end
	for i, k in { "classified", "tech", "intel", "gem", "cash", "classified" } do
		if plan.vault[i] then lay({ kind = k }, place(plan.vault[i])) end
	end
	State:SetAttribute("Need", Loot.need[n])
	State:SetAttribute("Done", 0)
	State:SetAttribute("Exits", exits)
	State:SetAttribute("Vault", vault)
	State:SetAttribute("Left", nil)
	State:SetAttribute("Ends", workspace:GetServerTimeNow() + LONGEST)
	warned = 0
	began, grade = os.clock(), level
	local hunters: { Player } = monsters or {}
	local many = #hunters + (played or 1)
	for i = 1, many do
		local at, p = Heist.den(i), hunters[i]
		local part = Instance.new("Part")
		part.Name, part.Anchored, part.CanCollide, part.CanTouch, part.Transparency, part.Size, part.CastShadow = "Beast", true, false, false, 1, Vector3.new(3.4, 11, 3), false
		part.Position = at + Vector3.yAxis * 5.5
		if p then part:SetAttribute("Owner", p.UserId) end
		part.Parent = dens
		local life, full = 100 + 50 * (n - 1) / many, 40 + 20 * (n - 1) / many -- the more there are, the less each can take
		local brain = if p then nil else Hunter.new(Heist.world(), at, level, nil, r:NextInteger(1, 1e9))
		if brain then
			brain.asleep += (i - 1) * 12
		end -- not all down the same hallway at once
		mons[i] = {
			brain = brain,
			player = p,
			part = part,
			pos = at,
			yaw = 0,
			room = 12,
			health = life,
			most = life,
			shield = full,
			full = full,
			hurtAt = 0,
			claws = 0,
			leaps = 0,
			darks = 0,
			blow = 0,
			leapt = 0,
			caught = 0,
			tries = {},
		}
		local root = if p then body(p) else nil
		if root then
			Bags.bare(root)
			root:SetAttribute("Light", false)
			root:SetAttribute("Breath", Config.monster.wind)
			root:SetAttribute("EvolveUntil", time() + Config.monster.evolve)
			root:SetAttribute("MonsterLife", 1)
			root:SetAttribute("Monster", true)
		end
	end
	State:SetAttribute("Monsters", many)
	Heist.running = true
end
-- Where each monster starts: the first at its place in the basement, the others on clear floor around it
local spread: { Vector3 }? = nil
function Heist.den(i: number): Vector3
	local home = place(plan.monster)
	if not spread then
		local list = { home }
		for circle = 1, 3 do
			for a = 0, 7 do
				local to = home + Vector3.new(math.sin(a * math.pi / 4), 0, math.cos(a * math.pi / 4)) * circle * 4.5
				local ground = workspace:Raycast(to + Vector3.yAxis * 3, Vector3.yAxis * -5)
				local clear = ground ~= nil and math.abs(ground.Position.Y - home.Y) < 0.6 and not workspace:Raycast(home + Vector3.yAxis * 3, to - home)
				for _, p in if clear then workspace:GetPartBoundsInBox(CFrame.new(to + Vector3.yAxis * 3.4), Vector3.new(3, 5, 3)) else {} do
					if p.CanCollide then clear = false end
				end
				for _, other in list do
					if (other - to).Magnitude < 4 then clear = false end
				end
				if clear then table.insert(list, to) end
			end
		end
		spread = list
	end
	local list = spread :: { Vector3 }
	return list[(i - 1) % #list + 1]
end
-- They died: everything they carried is there for the others
function Heist.died(p: Player)
	if not inside[p] then return end
	local root, humanoid = body(p)
	stop(p)
	out(p)
	local things = Bags.empty(p)
	if root and humanoid then scatter(things, feet(root, humanoid)) end
	inside[p] = nil
	result(p, false)
end
function Heist.gone(p: Player)
	if inside[p] then Heist.died(p) end
	local m = monster(p)
	if m then -- they left: the computer takes over where they were
		retire(m)
		local b = Hunter.new(Heist.world(), m.pos, grade)
		b.asleep, m.brain = 3, b
		m.part:SetAttribute("Owner", nil)
	end
	hitBy[p], fell[p] = nil, nil
	from[p], healing[p], stepAt[p], seenAt[p], asked[p], solved[p], picked[p], helped[p] = nil, nil, nil, nil, nil, nil, nil, nil
end
Heist.monster = monster
-- A friend got them back on their feet. Returns how much more health that's worth
function Heist.raised(by: Player): number
	if not inside[by] then return 0 end
	helped[by] = (helped[by] or 0) + 1
	return Bags.skill(by).raise
end
Heist.beast = function(): Hunter.Hunter? return mons[1] and mons[1].brain end

function Heist.step(dt: number)
	if not Heist.running then return end
	local now = os.clock()
	for _, m in table.clone(mons) do
		local part, b = m.part, m.brain
		if b then
			b:update(dt)
			m.pos, m.yaw, m.room = b.pos, b.yaw, b.room
			part:SetAttribute("Hit", b.hit)
			part:SetAttribute("Leap", b.leapt)
			part:SetAttribute("Cries", b.cries)
			part:SetAttribute("Cry", b.cry)
			part:SetAttribute("Chase", b.chase)
			if b.target then seenAt[b.target.id] = now end
		elseif m.player then
			own(m, m.player, now)
			part:SetAttribute("Hit", m.claws)
			part:SetAttribute("Leap", m.leaps)
		end
		local tall = math.min(11, math.max(4, m.room - 0.3))
		part.Size = Vector3.new(3.4, tall, 3)
		part.CFrame = CFrame.new(m.pos + Vector3.yAxis * tall / 2) * CFrame.Angles(0, m.yaw, 0)
		part:SetAttribute("Room", math.round(m.room * 4) / 4)
		if m.shield < m.full and now - m.hurtAt > 8 then m.shield = math.min(m.full, m.shield + m.full * 0.05 * dt) end
	end
	for p in inside do
		local root, humanoid = body(p)
		if not root or not humanoid then continue end
		local down = root:GetAttribute("Down") == true
		if down and not fell[p] and hitBy[p] then
			hitBy[p].caught += 1
		end
		fell[p] = down or nil
		-- Footsteps carry. Crouching makes none
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		if speed > 2 and root:GetAttribute("Crouch") ~= true and root:GetAttribute("Down") ~= true and now - (stepAt[p] or 0) > 0.45 then
			stepAt[p] = now
			noise(root.Position, if speed > 19 then 15 else 6)
		end
		local c = working(p)
		if c then
			if now - c.since > c.limit then
				jam(c)
			elseif (root.Position - c.stand).Magnitude > 12 then
				stop(p)
			end
		end
		local h = healing[p]
		if h then
			if speed > 14 then
				stop(p)
			elseif now - h.at > (if h.what == "medkit" then 6 else 2) * Bags.skill(p).heal then
				local hp = (root:GetAttribute("Health") :: number?) or 100
				Bags.use(p, h.what)
				helped[p] = (helped[p] or 0) + 1
				Life.mend(p, if h.what == "medkit" then 100 else math.min(75, hp + 10))
				stop(p)
			end
		end
		if exits == "open" and root:GetAttribute("Down") ~= true then
			for _, a in map.Zones.Exits:GetChildren() do
				if inArea(a :: BasePart, root.Position) then
					stop(p)
					inside[p] = nil
					result(p, true)
					Bags.clear(p)
					break
				end
			end
		end
	end
	for _, c in computers do
		if c.state == "jammed" and now - c.since > JAM then look(c, "locked") end
	end
	if vault == "closing" then
		local left = 10 - (now - vaultAt)
		if left <= 0 then
			vault = "sealed"
			gate("vault", false)
			local room = map.Zones.Vault:FindFirstChildWhichIsA("BasePart") :: BasePart
			for p in inside do
				local root = body(p)
				if root and inArea(room, root.Position) then root:SetAttribute("Dead", true) end
			end
			State:SetAttribute("Vault", vault)
		end
	end
	local time = LONGEST - (now - began)
	if exits ~= "sealed" and #mons > 0 and ((warned == 0 and time < 300) or (warned == 1 and time < 60)) then
		warned += 1
		tell(if warned == 1 then "5 minutes left before it seals the exits" else "1 minute left before it seals the exits")
	end
	if exits ~= "sealed" and #mons > 0 and now - began > LONGEST then
		exits, sealedAt = "sealed", now
		gate("exits", false)
		State:SetAttribute("Exits", exits)
		tell("You took too long. The exits are shut. Kill a monster, or you won't get out")
	end
	local left: number? = nil
	if exits == "sealed" then
		left = math.max(0, math.ceil(LOCKDOWN - (now - sealedAt)))
		if left <= 0 then
			for p in inside do
				local root = body(p)
				if root then root:SetAttribute("Dead", true) end
			end
		end
	elseif vault == "closing" then
		left = math.max(0, math.ceil(10 - (now - vaultAt)))
	end
	if State:GetAttribute("Left") ~= left then State:SetAttribute("Left", left) end
end
RunService.Heartbeat:Connect(Heist.step)
Players.PlayerRemoving:Connect(Heist.gone)
return Heist
