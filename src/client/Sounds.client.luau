--!strict
-- Everything you hear: the air in the building, far-off noises, footsteps, guns and reloading. Ears only: it reads what the simulation says and changes nothing.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Storage = game:GetService("ReplicatedStorage")
local Arms = require(Storage.Arms)
local Config = require(Storage.Config)
local me = Players.LocalPlayer
local IDS: { [string]: string } = {
	blast = "rbxassetid://82466958959113",
	boot_1 = "rbxassetid://79912084733849",
	boot_2 = "rbxassetid://73162777470466",
	boot_3 = "rbxassetid://137022972502199",
	boot_4 = "rbxassetid://136205273237800",
	creak = "rbxassetid://111690628515428",
	door = "rbxassetid://101652269954954",
	dry = "rbxassetid://99567777092448",
	["hospital-air"] = "rbxassetid://79991542094465",
	knock = "rbxassetid://96079699326123",
	latch = "rbxassetid://118834746288727",
	magin = "rbxassetid://76599071845532",
	magout = "rbxassetid://130320708321130",
	rack = "rbxassetid://72943220893179",
	report = "rbxassetid://103380005658537",
	shell = "rbxassetid://133277116540707",
}
-- which shot each gun makes, how deep, how loud
local VOICE: { [string]: { any } } = {
	pistol = { "report", 1.12, 0.75 },
	revolver = { "report", 0.86, 0.95 },
	compact = { "report", 1.28, 0.55 },
	smg = { "report", 1.2, 0.6 },
	double = { "blast", 0.95, 1 },
	rifle = { "report", 0.94, 0.85 },
	drum = { "report", 1.06, 0.7 },
	lmg = { "report", 0.82, 0.9 },
}

-- from nil: in your own head, not from a place
local function play(name: string, from: BasePart?, volume: number, speed: number?, far: number?)
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed = IDS[name], volume, (speed or 1) * (0.96 + math.random() * 0.08)
	s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 8, far or 90
	s.Parent = from or SoundService
	s.Ended:Once(function() s:Destroy() end)
	task.delay(12, function() s:Destroy() end) -- one that never loaded never ends
	s:Play()
end

for _, what in { "Bag", "Cards", "bandage", "medkit", "lockpick", "Vest" } do -- something went in your bag
	local was: any = nil
	me:GetAttributeChangedSignal(what):Connect(function()
		local now: any = me:GetAttribute(what)
		if now ~= nil and was ~= nil and (if typeof(now) == "string" then #now > #was else now > was) then play("rack", nil, 0.3, 1.5) end
		was = now
	end)
end

local air = Instance.new("Sound")
air.Name, air.SoundId, air.Looped, air.Volume, air.Parent = "Air", IDS["hospital-air"], true, 0.4, SoundService
air:Play()

-- Something, somewhere else in the building
task.spawn(function()
	while task.wait(math.random(22, 55)) do
		local c = me.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then continue end
		local p, turn = Instance.new("Part"), math.random() * math.pi * 2
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = true, false, false, false, 1, Vector3.one
		p.Position = root.Position + Vector3.new(math.cos(turn) * 55, 4, math.sin(turn) * 55)
		p.Parent = workspace
		play(({ "creak", "knock", "door" })[math.random(3)], p, 0.5, 0.85, 160)
		task.delay(12, function() p:Destroy() end)
	end
end)

type One = { root: BasePart, walked: number, foot: number, shots: number, reload: number, stage: number, slot: number, light: boolean, fire: boolean }
local heard: { [Player]: One } = {}
Players.PlayerRemoving:Connect(function(p) heard[p] = nil end)

local function listen(player: Player, root: BasePart, dt: number)
	local function number(name: string, other: number): number return (root:GetAttribute(name) :: number?) or other end
	local shots, slot, light, fire = number("Shots", 0), number("Slot", 1), root:GetAttribute("Light") == true, root:GetAttribute("FireAction") == true
	local o = heard[player]
	if not o or o.root ~= root then -- new, or a new body: start from now
		heard[player] = { root = root, walked = 0, foot = 0, shots = shots, reload = 0, stage = 0, slot = slot, light = light, fire = fire }
		return
	end
	local from = if player == me then nil else root
	local near = if player == me then 1 else 1.3
	local name = root:GetAttribute("Gun" .. slot) :: string?
	local g = if name then Arms.guns[name] else nil

	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	if speed > 1 and root:GetAttribute("Down") ~= true then
		o.walked += speed * dt
		local stride = if speed > Config.walk * 1.2 then 8.5 else 5.6
		if o.walked > stride then
			o.walked = 0
			o.foot = o.foot % 4 + 1
			play("boot_" .. o.foot, from, (if root:GetAttribute("Crouch") then 0.06 elseif speed > Config.walk * 1.2 then 0.34 else 0.2) * near, 1, 70)
		end
	end
	if shots > o.shots and name then
		local voice = VOICE[name] or VOICE.pistol
		play(voice[1], from, voice[3] * 0.8, voice[2], 400)
		if player == me then task.delay(0.45, function() play("shell", nil, 0.16) end) end
	end
	if player == me then
		local done = number("ReloadAt", 0)
		if done > 0 and g then
			if o.reload == 0 then
				o.stage = 1
				play("magout", nil, 0.5)
			elseif o.stage == 1 and done - time() < g.reload * 0.42 then
				o.stage = 2
				play("magin", nil, 0.55)
			end
		elseif o.reload > 0 and o.stage == 2 and slot == o.slot then
			play("rack", nil, 0.5)
		end
		o.reload = done
		if slot ~= o.slot then play("latch", nil, 0.35) end
		if light ~= o.light then play("dry", nil, 0.3, 1.5) end
		if fire and not o.fire and g and number("Mag" .. slot, 1) <= 0 and done == 0 then play("dry", nil, 0.5) end
	end
	o.shots, o.slot, o.light, o.fire = math.max(shots, if shots == 0 then 0 else o.shots), slot, light, fire
end

RunService.Heartbeat:Connect(function(dt)
	for _, player in Players:GetPlayers() do
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then listen(player, root, dt) end
	end
end)
