-- Runs inside a real Roblox server (Open Cloud Luau Execution) on a saved, unpublished version.
-- There are no players in it, so it can't test walking, rescue, feel or looks.
local results = { passed = 0, failed = {}, notes = {} }
local function check(name, f)
	local ok, err = pcall(f)
	if ok then
		results.passed += 1
	else
		table.insert(results.failed, name .. ": " .. tostring(err))
	end
end
local Storage = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")

check("the server decides everything (Server Authority is on)", function() assert(workspace.AuthorityMode == Enum.AuthorityMode.Server, tostring(workspace.AuthorityMode)) end)
check("streaming is on", function() assert(workspace.StreamingEnabled) end)
check("players wait for the game to place them", function() assert(not game:GetService("Players").CharacterAutoLoads) end)
check("every module loads in Roblox itself", function()
	require(Storage.Config)
	local sim = require(Storage.Simulation)
	assert(type(sim.Start) == "function" and type(sim.Simulate) == "function", "Simulation changed shape")
	for _, m in Storage.Simulation:GetChildren() do
		if m:IsA("ModuleScript") then assert(type(require(m)) == "table", m.Name) end
	end
end)
for _, name in { "Lobby", "Clinic", "Hospital" } do
	local map = workspace:FindFirstChild(name)
	check(name .. " is there", function() assert(map) end)
	if not map then continue end
	for i, s in map.Markers.Spawns:GetChildren() do
		check(`{name} spawn {i} has floor and room to stand`, function()
			local hit = workspace:Raycast(s.Position + Vector3.yAxis * 2, Vector3.yAxis * -6)
			assert(hit and hit.Instance.CanCollide, "no floor")
			for _, p in workspace:GetPartBoundsInBox(CFrame.new(hit.Position + Vector3.yAxis * 3), Vector3.new(2, 4.8, 2)) do
				assert(not p.CanCollide, p:GetFullName() .. " is in the way")
			end
		end)
	end
end
check("all the models are in the game", function()
	local Arms = require(Storage.Arms)
	for _, n in Arms.order do
		local g = Storage.Kit.Guns:FindFirstChild(n)
		assert(g and g.PrimaryPart and g:FindFirstChildWhichIsA("MeshPart"), "gun " .. n)
	end
	for _, n in Arms.men do
		local m, bones = Storage.Kit.Men:FindFirstChild(n), 0
		assert(m, "man " .. n)
		for _, d in m:GetDescendants() do
			if d:IsA("Bone") then
				bones += 1
			end
		end
		assert(bones == 22, `{n} has {bones} bones`)
	end
end)
check("every surface is there", function()
	local made = game:GetService("MaterialService"):GetChildren()
	assert(#made == 9, `{#made} surfaces`)
	for _, p in workspace.Lobby.Walls:GetChildren() do
		assert(p.MaterialVariant ~= "", `a {p.Name} has no surface`)
	end
end)
check("the lobby's tubes shine down", function()
	local n = 0
	for _, l in workspace.Lobby.Lamps:GetChildren() do
		assert(l.Down:IsA("SurfaceLight") and l.Fill:IsA("PointLight"))
		n += 1
	end
	assert(n == 10, `{n} tubes`)
end)
check("shots hit the targets and count, through the game's own code", function()
	local Arms, Guns, Hits = require(Storage.Arms), require(Storage.Simulation.Guns), require(game:GetService("ServerScriptService").Hits)
	local body = Instance.new("Model")
	local root = Instance.new("Part")
	root.Parent = body
	for _, t in workspace.Lobby:GetChildren() do
		if t.Name ~= "Target" then continue end
		local from = t.Position + Vector3.zAxis * 30
		table.insert(Guns.shots, { player = nil, root = root, from = from, ways = { (t.Position - from).Unit }, gun = Arms.guns.rifle, boost = 1 })
		Hits.work({})
		assert(t:GetAttribute("Sum") == 6, `a target at {t.Position} counted {t:GetAttribute("Sum")}`)
		assert(t.Sign.Gui.Words.Text == "6", "the sign says " .. t.Sign.Gui.Words.Text)
	end
end)
check("a man's bones move when the game moves them", function()
	local man = Storage.Kit.Men.Worker:Clone()
	man.Parent = workspace
	local head = man:FindFirstChild("Head", true)
	local before = head.TransformedWorldCFrame.Position.Y
	man:FindFirstChild("Torso", true).Transform = CFrame.Angles(1.2, 0, 0)
	local after = head.TransformedWorldCFrame.Position.Y
	man:Destroy()
	assert(before - after > 0.5, `the head went from {before} to {after}`)
end)
-- Not a check, because it needs a permission only Gus can give the key. The summary says if sounds load
do
	local s, got = Instance.new("Sound"), "nothing"
	s.SoundId, s.Parent = game:GetService("ServerScriptService").Heist.Source:match("rbxassetid://%d+") or "", workspace
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync({ s }, function(_, status) got = tostring(status) end)
	end)
	table.insert(results.notes, `a sound on the server: {got}, {math.round(s.TimeLength * 10) / 10} seconds long`)
	s:Destroy()
end
-- ---- Heist, with pretend people, because there are no real ones in here
local Heist = require(game:GetService("ServerScriptService").Heist)
local Loot = require(Storage.Loot)
check("a heist can be set up: loot, cards, computers, locked doors, a monster", function()
	Heist.begin({}, "normal", 7)
	local items, cards, screens, drawn = 0, 0, 0, 0
	for _, m in workspace.Loot:GetChildren() do
		local kind = m:GetAttribute("Kind")
		if not kind then
			screens += 1
			continue
		end
		items += 1
		if kind:match("^card:") then
			cards += 1
		end
		assert(m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart"), kind .. " has nothing to see")
		if Loot.valuables[kind] and m.PrimaryPart and m.PrimaryPart:FindFirstChild("Prompt") then
			drawn += 1
		end
	end
	assert(items >= 290 and cards == 5 and screens == 6 and drawn > 100, `{items} things, {cards} cards, {screens} computers, {drawn} with a button`)
	local locked = 0
	for _, d in workspace.Hospital.Doors:GetChildren() do
		if d:GetAttribute("Lock") ~= "" then
			locked += 1
		end
		assert(d.CanCollide, "a door starts open")
	end
	assert(locked == 19, `{locked} locked doors`)
	table.insert(results.notes, `{items} things to take, {#workspace:GetDescendants()} things in the world`)
end)
check("every kind of thing has its own model", function()
	for kind in Loot.valuables do
		assert(game:GetService("ServerStorage").Things:FindFirstChild(kind), kind)
	end
end)
local crowd = {}
Heist.people = function() return crowd end
local world = Heist.world()
world.people = function() return crowd end
local function person(at) return { id = "A", pos = at, yaw = 0, speed = 0, velocity = Vector3.zero, hidden = nil, down = false, crouch = false, light = true, busy = false } end
local Hunter = require(game:GetService("ServerScriptService").Hunter)
-- Runs the monster as fast as the server can, until something is true or the time (in its own seconds) is up
local function run(h, seconds, until_)
	local t, slow = 0, os.clock()
	while t < seconds do
		local waited = 0
		while h.looking and waited < 200 do
			task.wait()
			waited += 1
		end
		h:update(1 / 30)
		t += 1 / 30
		if os.clock() - slow > 0.02 then
			task.wait()
			slow = os.clock()
		end
		if until_() then return t end
	end
	return nil
end
Heist.running = false -- only the test moves it from here
local start = Heist.beast().pos
check("the monster finds its way from the basement to a noise by the front doors, through shut doors", function()
	local front = workspace.Hospital.Markers.Spawns:GetChildren()[1].Position
	local h = Hunter.new(world, start, "normal", "chaser", 3)
	h.asleep = 0
	h:hear(front, 4000)
	h.clue, h.sure = front, 500
	h:go(front)
	local t = run(h, 240, function() return (h.pos - front).Magnitude < 16 end)
	assert(t, `it got stuck at {h.pos}, {math.round((h.pos - front).Magnitude)} studs away`)
	table.insert(results.notes, `basement to the front doors in {math.round(t)} seconds`)
end)
check("it sees someone in the open, chases and hits them", function()
	local front = workspace.Hospital.Markers.Spawns:GetChildren()[1].Position - Vector3.yAxis * 2.5
	local hurt = 0
	world.hurt = function(_, amount)
		hurt += amount
	end
	local h = Hunter.new(world, front + Vector3.new(0, 0, -30), "normal", "chaser", 5)
	h.asleep = 0
	crowd = { person(front) }
	h.yaw = math.pi
	assert(run(h, 30, function() return hurt > 0 end), `it never hit, and ended up at {h.pos}`)
	crowd = {}
end)
check("it can't see through a wall, or someone crouching in the dark far off, and it loses people", function()
	local front = workspace.Hospital.Markers.Spawns:GetChildren()[1].Position - Vector3.yAxis * 2.5
	local h = Hunter.new(world, front, "normal", "chaser", 6)
	h.asleep = 0
	local p, open = person(front), false
	for i = 0, 35 do -- a spot in the same room with nothing in between
		local a = i / 36 * math.pi * 2
		h.pos, h.yaw = front + Vector3.new(math.sin(a), 0, math.cos(a)) * 32, a
		if workspace:Raycast(h.pos + Vector3.yAxis * 3, Vector3.yAxis * -5) and h:canSee(p) then
			open = true
			break
		end
	end
	assert(open, "it should see someone standing in the open with a light")
	h.yaw += math.pi
	assert(not h:canSee(p), "it has eyes in the back of its head")
	h.yaw -= math.pi
	p.light, p.crouch = false, true
	assert(not h:canSee(p), "it saw someone crouching in the dark 32 studs away")
	p.light, p.crouch, p.hidden = true, false, 1
	assert(not h:canSee(p), "it saw into a locker")
	h.prey, h.lost, h.clue, h.sure = "A", 0, front, 3
	crowd = {}
	assert(run(h, 20, function() return h.prey == nil end), "it never gave up")
end)
check("left alone it keeps wandering, and never gets stuck or leaves the building", function()
	local h = Hunter.new(world, start, "normal", "prowler", 11)
	h.asleep = 0
	local far, last, still, longest, at = 0, h.pos, 0, 0, h.pos
	run(h, 300, function()
		far += (h.pos - last).Magnitude
		if (h.pos - at).Magnitude > 4 then
			at, still = h.pos, 0
		else
			still += 1 / 30
		end
		longest = math.max(longest, still)
		last = h.pos
		return false
	end)
	assert(far > 900, `it only walked {math.round(far)} studs in five minutes`)
	assert(longest < 40, `it stood still for {math.round(longest)} seconds at {at}`)
	local low = workspace:Raycast(h.pos + Vector3.yAxis * 3, Vector3.yAxis * -12)
	assert(low, `it's off the map at {h.pos}`)
	table.insert(results.notes, `{math.round(far)} studs walked in five minutes, longest stop {math.round(longest)} seconds`)
end)
check("the round ends cleanly", function()
	Heist.stop()
	assert(#workspace.Loot:GetChildren() == 0 and #workspace.Beasts:GetChildren() == 0)
end)
check("three monsters fit where they start, and each can be killed", function()
	local Hits = require(game:GetService("ServerScriptService").Hits)
	Heist.begin({}, "hard", 9, {}, 3)
	local blocks = workspace.Beasts:GetChildren()
	assert(#blocks == 3, `{#blocks} monsters`)
	for i = 1, 3 do
		local at = Heist.den(i)
		for j = 1, i - 1 do
			assert((at - Heist.den(j)).Magnitude > 3.5, `monsters {j} and {i} start in the same place`)
		end
		local floor = workspace:Raycast(at + Vector3.yAxis * 3, Vector3.yAxis * -6)
		assert(floor and floor.Instance.CanCollide, `no floor under monster {i}`)
		for _, p in workspace:GetPartBoundsInBox(CFrame.new(floor.Position + Vector3.yAxis * 3.4), Vector3.new(2.2, 5, 2.2)) do
			assert(not p.CanCollide, `{p:GetFullName()} is in the way of monster {i}`)
		end
	end
	for i, b in blocks do
		for _ = 1, 60 do
			if b:GetAttribute("Dead") then break end
			Hits.beast(10, b.Position, b)
		end
		assert(b:GetAttribute("Dead") and game:GetService("ReplicatedStorage").State:GetAttribute("Monsters") == 3 - i, `monster {i} won't die`)
	end
	Heist.stop()
end)
check("the teams and jobs boards are there", function() assert(workspace.Lobby.TeamBoard.Prompt and workspace.Lobby.TeamBoard.Gui.Text and workspace.Lobby.JobBoard.Prompt) end)
-- ---- what people carry and keep, with a pretend person
local Bags, Saves, Progress = require(game:GetService("ServerScriptService").Bags), require(game:GetService("ServerScriptService").Saves), require(Storage.Progress)
local function pretend()
	local root, attrs = Instance.new("Part"), {}
	return {
		root = root,
		at = attrs,
		Parent = workspace,
		Character = { FindFirstChild = function() return root end },
		SetAttribute = function(_, k, v) attrs[k] = v end,
	}
end
check("guns fill your hands first, then the bag at 4, 3, 2 and 1, and trade when it's full", function()
	local p = pretend()
	Bags.begin(p)
	assert(not p.root:GetAttribute("Gun1") and #Bags.haul(p) == 0, "started with a gun")
	assert(Bags.take(p, { kind = "pistol" }) and Bags.take(p, { kind = "smg" }))
	assert(p.at.Slots == 0 and p.root:GetAttribute("Gun1") == "pistol" and p.root:GetAttribute("Gun2") == "smg", "your hands should take no room")
	for i, want in { { "lmg", 4 }, { "rifle", 7 }, { "compact", 9 }, { "pistol", 10 } } do
		assert(Bags.take(p, { kind = want[1], n = i }))
		assert(p.at.Slots == want[2], `{want[1]}: {p.at.Slots} slots`)
	end
	local _, _, back = Bags.take(p, { kind = "drum" })
	assert(back and back.kind == "smg" and p.root:GetAttribute("Gun2") == "drum" and p.at.Slots == 10, "a full bag should trade with your hands")
	assert(Bags.hold(p, 3) ~= nil, "a 4 slot gun went where a 2 slot gun was")
	assert(Bags.drop(p, 2).kind == "rifle" and p.at.Slots == 7)
	assert(Bags.hold(p, 1) == nil and p.root:GetAttribute("Gun2") == "lmg" and p.root:GetAttribute("Mag2") == 1 and p.at.Slots == 7, "swapping with the bag went wrong")
	assert(Bags.take(p, { kind = "watch" }) and p.at.Value == 75 and p.at.Slots == 8)
	assert(#Bags.haul(p) == 5, `{#Bags.haul(p)} guns to keep`)
	assert(#Bags.empty(p) == 5 + 1 + 4, "not everything fell out")
end)
check("a class changes what you carry", function()
	local p = pretend()
	Bags.begin(p, nil, Progress.skill("muscle", 5))
	assert(p.at.Room == 14 and p.root:GetAttribute("Pace") < 1)
	assert(Bags.take(p, { kind = "painting" }) and Bags.take(p, { kind = "painting" }) and not Bags.take(p, { kind = "painting" }))
	Bags.begin(p, nil, Progress.skill("lock", 2))
	assert(p.at.lockpick == 2 and p.at.Room == 10)
	Bags.begin(p, nil, Progress.skill("medic", 2))
	assert(p.at.bandage == 5)
	Bags.clear(p)
end)
check("you go in with what you brought", function()
	local p = pretend()
	Bags.begin(p, { "rifle", "vest2", "pistol" })
	assert(p.root:GetAttribute("Gun1") == "rifle" and p.root:GetAttribute("Mag1") == 20 and p.root:GetAttribute("Spare1") == 30)
	assert(p.root:GetAttribute("Gun2") == "pistol" and p.at.Vest == 30 and p.root:GetAttribute("Slot") == 1)
	local haul = Bags.haul(p)
	assert(#haul == 3 and table.find(haul, "vest2"))
	Bags.clear(p)
end)
-- Real storage, under a name no player can have
do
	local key = "test-" .. game:GetService("HttpService"):GenerateGUID(false)
	local there, why = pcall(Saves.read, key, "one")
	if not there then
		table.insert(results.failed, "saving: Roblox's storage didn't answer: " .. tostring(why))
	else
		check("saves come back the same, and two servers can't both hold one", function()
			local p = Progress.fresh()
			p.money, p.xp, p.stash, p.out = 4200, 900, { smg = 2 }, { "rifle" }
			assert(Saves.write(key, "one", p, false), "couldn't save")
			assert(Saves.read(key, "two") == nil, "a second server got it while the first had it")
			assert(not Saves.write(key, "two", Progress.fresh(), false), "a second server wrote over it")
			p.money = 5000
			assert(Saves.write(key, "one", p, true), "couldn't save on the way out")
			local got = Saves.read(key, "two")
			assert(got and got.money == 5000 and got.xp == 900 and got.stash.smg == 2 and got.out[1] == "rifle", "it came back different")
		end)
		pcall(function() game:GetService("DataStoreService"):GetDataStore("Players1"):RemoveAsync(key) end)
	end
end
-- Roblox's own pathfinding, as a second opinion on tools/map.luau. Notes only, because it can fail for its own reasons.
local from = workspace.Clinic.Markers.Spawns:GetChildren()[1].Position
for _, f in { "Perks", "Power", "UpgradeBench", "WallGuns" } do
	for _, m in workspace.Clinic.Markers[f]:GetChildren() do
		local goal = m.Position + m.CFrame.LookVector * 4
		local path = PathfindingService:CreatePath({ AgentRadius = 1, AgentHeight = 5 })
		local ok = pcall(path.ComputeAsync, path, from, Vector3.new(goal.X, from.Y, goal.Z))
		if not ok or path.Status ~= Enum.PathStatus.Success then table.insert(results.notes, `no path to {f} at {m.Position}`) end
	end
end
return results
