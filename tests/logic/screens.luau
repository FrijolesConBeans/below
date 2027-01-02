local S, H = require("../screen"), require("../harness")
local Puzzles = H.file("src/Puzzles.luau")
local function buttons(gui)
	local out = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("TextButton") and d.Text ~= "Leave" then table.insert(out, d) end
	end
	return out
end
local function named(list, text, n)
	for _, b in list do
		if b.Text == text then
			n = (n or 1) - 1
			if n == 0 then return b end
		end
	end
	error("no button " .. text)
end
local function answer(w)
	for _, s in S.sent do
		if s[1] == "Hack" then return s[2] end
	end
	return nil
end
local BONES = {
	root = { 0.00, -6.11, 0.01 },
	hips = { 0.00, 6.66, -0.14 },
	legR = { -0.88, 5.98, -0.14 },
	legL = { 0.88, 5.98, -0.14 },
	spine = { 0.00, 7.75, -0.20 },
	shinR = { -1.29, 3.40, 0.14 },
	shinL = { 1.29, 3.40, 0.14 },
	chest = { -0.00, 8.98, -0.27 },
	footR = { -1.43, 0.68, -0.34 },
	footL = { 1.43, 0.68, -0.34 },
	armR = { -1.43, 9.52, -0.27 },
	armL = { 1.43, 9.52, -0.27 },
	neck = { 0.00, 10.34, -0.14 },
	foreR = { -2.45, 7.75, -0.20 },
	foreL = { 2.45, 7.75, -0.20 },
	head = { 0.00, 10.88, 0.00 },
	handR = { -3.40, 6.46, 0.34 },
	handL = { 3.40, 6.46, 0.34 },
	throat = { 0.00, 10.88, 0.48 },
	clawR = { -3.60, 5.92, 0.61 },
	clawL = { 3.60, 5.92, 0.61 },
} -- where the real ones are
return {
	["each of the six puzzles opens, can be played with buttons, and sends the right answer"] = function()
		for seed = 600, 605 do
			local w = S.device()
			w.load("Hack")
			local p = Puzzles.make(seed)
			w.storage.Hack.OnClientEvent.fire(seed, 45)
			local gui = w.me.PlayerGui.Hack
			assert(gui.Enabled and w.rigs.open, p.kind .. " didn't open")
			w.step(0.1)
			local b = buttons(gui)
			if p.kind == "signal" then
				for i = 1, 3 do
					for _ = 1, (p.target[i] - p.start[i]) % 12 do
						named(b, "+", i).Activated.fire()
					end
				end
			elseif p.kind == "memory" then
				w.step(6)
				local squares = {}
				for _, x in b do
					if x.Text == "" then table.insert(squares, x) end
				end
				for _, s in p.sequence do
					squares[s + 1].Activated.fire()
				end
			elseif p.kind == "code" then
				local stop = {}
				for _, x in b do
					table.insert(stop, x)
				end
				for c = 1, 4 do
					for _ = 1, 40 do
						local shown = false
						for _, l in gui:GetDescendants() do
							if l:IsA("TextLabel") and l.TextSize == 74 and math.abs(l.Position.X.Offset - (c - 1) * 132) < 2 and l.Text == tostring(p.target[c]) then
								shown = true
							end
						end
						if shown then break end
						w.step(0.2)
					end
					stop[c].Activated.fire()
				end
			elseif p.kind == "balance" then
				local goal
				for n = 0, 14640 do
					local a = { n // 1331, n // 121 % 11, n // 11 % 11, n % 11 }
					if Puzzles.check(seed, a) then
						goal = a
						break
					end
				end
				for i = 1, 4 do
					for _ = 1, math.abs(goal[i] - p.start[i]) do
						named(b, if goal[i] > p.start[i] then "+" else "−", i).Activated.fire()
					end
				end
			elseif p.kind == "firewall" then
				local row = 4
				for i, g in p.gaps do
					for _ = 1, math.abs(g - row) do
						named(b, if g > row then "Down" else "Up").Activated.fire()
					end
					row = g
					w.step(if i == 1 then (60 + 150 + 120 - 50) / 88 + 0.1 else 120 / 88)
				end
			else -- circuit: try turns tile by tile until the far end lights up
				local tiles = {}
				for _, x in b do
					if x.Text == "" then table.insert(tiles, x) end
				end
				for _ = 1, 3 do
					for _, x in tiles do
						x.Activated.fire()
					end
				end
				assert(#tiles == 20)
			end
			w.step(0.6)
			if p.kind ~= "circuit" then
				local a = answer(w)
				assert(a, p.kind .. " sent nothing")
				assert(Puzzles.check(seed, a), p.kind .. " sent a wrong answer")
			end
			w.storage.Hack.OnClientEvent.fire(nil)
			assert(not gui.Enabled and not w.rigs.open, p.kind .. " didn't close")
			w.step(0.5)
		end
	end,
	["the flashlight comes on, stays steady, ignores a blink, lights up what it hits, and never ends up inside a wall"] = function()
		local r = require("@lune/roblox")
		local w = S.device()
		local function give(o, more) -- answers the pretend device has to make up
			local was = getmetatable(o).__index
			getmetatable(o).__index = function(t, k) return if more[k] ~= nil then more[k] else was(t, k) end
		end
		local body, root, human = S.thing("Model", { Name = "Body" }), S.thing("Part", { Name = "HumanoidRootPart" }), S.thing("Humanoid", { Name = "Humanoid" })
		root.Parent, human.Parent = body, body
		give(w.me, { Character = body })
		give(body, { FindFirstChildOfClass = function() return human end })
		give(human, { Health = 100 })
		give(root, { AssemblyLinearVelocity = r.Vector3.new(0, 0, -16) })
		local wall, brick = 20, S.thing("Part")
		w.ray = function(from, way)
			local k = (-wall - from.Z) / way.Z
			if way.Z >= 0 or k < 0 or k > 1 then return nil end
			return { Position = from + way * k, Normal = r.Vector3.zAxis, Distance = way.Magnitude * k, Instance = brick }
		end
		w.load("Torch")
		local function bright()
			local sum = 0
			for _, l in w.world.Flashlight:GetChildren() do
				if l.Enabled then
					sum += l.Brightness
				end
			end
			return sum
		end
		local function bounce() return w.world.Bounce:GetChildren()[1] end
		w.step(0.2)
		assert(bright() == 0, "on by itself")
		root:SetAttribute("Light", true)
		w.step(0.8)
		local full = bright()
		assert(full > 2, `only {full} bright`)
		assert(bounce().Enabled and bounce().Brightness > 0, "nothing bounces back")
		local low, high = full, full
		for _ = 1, 90 do -- three seconds of walking
			w.step(1 / 30)
			low, high = math.min(low, bright()), math.max(high, bright())
		end
		assert(high - low < full * 0.05, `it went from {low} to {high} while walking`)
		root:SetAttribute("Light", false)
		w.step(1 / 30)
		root:SetAttribute("Light", true)
		for _ = 1, 10 do
			w.step(1 / 30)
			assert(bright() > full * 0.9, "a correction from the server made it blink")
		end
		wall = 0.5
		w.step(0.5)
		assert(w.world.Flashlight.CFrame.Z > -0.5, "the light is inside the wall")
		assert(bright() > full * 0.95, "it goes dim when you look at something close")
		for _, l in w.world.Flashlight:GetChildren() do
			assert(l.Shadows, "a light without shadows shines through walls")
		end
		assert(w.world.Bounce.CFrame.LookVector.Z > 0.99, "the bounce shines into the wall, not back from it")
		root:SetAttribute("Light", false)
		w.step(1)
		assert(bright() == 0 and not bounce().Enabled, "it stays on")
	end,
	["the heist screen runs: outlines on near loot only, bag, dropping, healing, lockers"] = function()
		local w = S.device()
		local State = w.storage.State
		local body, root = S.thing("Model", { Name = "Body" }), S.thing("Part", { Name = "HumanoidRootPart" })
		root.Parent = body
		local player = w.me
		local real = getmetatable(player).__index
		getmetatable(player).__index = function(t, k) return if k == "Character" then body else real(t, k) end
		local loot = S.thing("Folder", { Name = "Loot" })
		loot.Parent = w.world
		for i = 1, 60 do
			local m, p = S.thing("Model", { Name = "Item" }), S.thing("Part", { Name = "Bit" })
			p.CFrame = H.v and require("@lune/roblox").CFrame.new(0, 3, -i * 2)
			p.Parent = m
			m:SetAttribute("Kind", ({ "watch", "card:black", "tv", "ammo:smg", "gem", "bandage", "rifle" })[i % 7 + 1])
			local was = getmetatable(p).__index
			getmetatable(p).__index = function(t, k) return if k == "Position" then p.CFrame.Position else was(t, k) end
			local wasM = getmetatable(m).__index
			getmetatable(m).__index = function(t, k) return if k == "PrimaryPart" then p else wasM(t, k) end
			m.Parent = loot
		end
		w.load("Heist")
		State:SetAttribute("Phase", "round")
		State:SetAttribute("Mode", "heist")
		State:SetAttribute("Need", 3)
		State:SetAttribute("Done", 1)
		root:SetAttribute("Heist", true)
		player:SetAttribute("Bag", "watch,tv,lmg")
		player:SetAttribute("Cards", "green,black")
		player:SetAttribute("Slots", 6)
		player:SetAttribute("Value", 1225)
		w.step(1)
		local lit = 0
		for _, h in player.PlayerGui:GetChildren() do
			if h:IsA("Highlight") and h.Enabled then
				lit += 1
			end
		end
		assert(lit >= 14 and lit <= 18, `{lit} things glow`)
		local gui = player.PlayerGui.Heist
		assert(gui.Enabled)
		named(buttons(gui), "Bag").Activated.fire()
		assert(w.rigs.open, "the bag didn't open")
		named(buttons(gui), "Leave behind", 2).Activated.fire()
		assert(S.sent[1][2] == "drop" and S.sent[1][3] == 2, "it dropped the wrong thing")
		named(buttons(gui), "Use this one").Activated.fire()
		assert(S.sent[2][2] == "hold" and S.sent[2][3] == 3, "it took the wrong gun")
		named(buttons(gui), "Done").Activated.fire()
		named(buttons(gui), "Heal").Activated.fire()
		assert(S.sent[3][2] == "heal")
		root:SetAttribute("Healing", 2)
		root:SetAttribute("Hidden", 4)
		w.step(1)
		assert(player.PlayerGui.Locker.Enabled, "no locker view")
		State:SetAttribute("Exits", "sealed")
		State:SetAttribute("Left", 40)
		w.step(0.1)
		State:SetAttribute("Phase", "lobby")
		w.step(0.5)
		assert(not gui.Enabled and not player.PlayerGui.Locker.Enabled, "still showing in the lobby")
	end,
	["the shop buys, asks before selling, picks gear, and keeps up; then the results screen shows"] = function()
		local w = S.device()
		local player, State = w.me, w.storage.State
		State:SetAttribute("Mode", "heist")
		for k, v in { Money = 7000, Rank = 10, Into = 40, Next = 970, Loaded = true, Stash = "smg:2,vest1:1", Bring = "smg" } do
			player:SetAttribute(k, v)
		end
		w.load("Panel")
		local gui = player.PlayerGui.Panel
		w.prompts.PromptTriggered.fire({ Name = "ShopPrompt" })
		assert(gui.Enabled and w.rigs.open, "the shop didn't open")
		local function sent(n, what, kind)
			local m = S.sent[n]
			assert(m and m[1] == "Choose" and m[2] == what and m[3] == kind, `wanted {what} {kind}, sent {m and m[2]} {m and m[3]}`)
		end
		named(buttons(gui), "Bringing").Activated.fire()
		sent(1, "Bring", "smg")
		named(buttons(gui), "Buy $6000").Activated.fire()
		sent(2, "Buy", "rifle")
		named(buttons(gui), "Rank 18") -- the heavy LMG says what it takes
		local sell = named(buttons(gui), "Sell $1000")
		sell.Activated.fire()
		assert(#S.sent == 2 and sell.Text == "Tap again to sell", "it sold without asking")
		sell.Activated.fire()
		sent(3, "Sell", "smg")
		player:SetAttribute("Money", 1000)
		player:SetAttribute("Stash", "smg:1,rifle:1,vest1:1")
		w.step(0.3)
		assert(#buttons(gui) == 1 + 3 * 2 + 11, `{#buttons(gui)} buttons`)
		named(buttons(gui), "Done").Activated.fire()
		assert(not gui.Enabled and not w.rigs.open)
		for _, r in
			{
				{ out = true, worth = 6200, haul = { "lmg", "vest2" }, solved = 2, team = 3, sum = { rank = 3, was = 1, earned = 595, sold = 1, unlocked = { "compact", "smg" } } },
				{ out = false, worth = 0, haul = {}, solved = 0, team = 1, sum = { rank = 3, was = 3, earned = 55, sold = 0, unlocked = {} } },
			}
		do
			w.storage.Result.OnClientEvent.fire(r)
			w.step(2)
			assert(gui.Enabled, "no results")
			local text = ""
			for _, d in gui:GetDescendants() do
				if d:IsA("TextLabel") then
					text ..= d.Text .. "|"
				end
			end
			for _, want in if r.out then { "You got out", "$6200", "Kept: Heavy LMG", "Kept: Vest", "+595", "Rank 3!", "Compact SMG" } else { "You didn't make it", "are safe" } do
				assert(text:find(want, 1, true), `no "{want}" in {text}`)
			end
			named(buttons(gui), "Done").Activated.fire()
		end
		State:SetAttribute("Phase", "lobby")
	end,
	["the teams menu joins, leaves, votes, and shows what others pick while it's open"] = function()
		local w = S.device()
		local player = w.me
		local friend = S.thing("Player", { Name = "Friend" })
		w.people = { player, friend }
		friend:SetAttribute("Pick", 2)
		w.load("Panel")
		local gui = player.PlayerGui.Panel
		w.prompts.PromptTriggered.fire({ Name = "Prompt", Parent = { Name = "TeamBoard" } })
		assert(gui.Enabled)
		named(buttons(gui), "Join", 2).Activated.fire()
		named(buttons(gui), "Vote", 3).Activated.fire()
		assert(S.sent[1][2] == "Team" and S.sent[1][3] == 2 and S.sent[2][2] == "Vote" and S.sent[2][3] == 3)
		player:SetAttribute("Pick", 2)
		player:SetAttribute("Vote", 3)
		w.step(1)
		named(buttons(gui), "Your team").Activated.fire()
		named(buttons(gui), "Your vote")
		assert(S.sent[3][2] == "Team" and S.sent[3][3] == 0, "tapping your own team should leave it")
		w.storage.State:SetAttribute("Scores", "1:200,2:9000")
		player:SetAttribute("Team", 2)
		named(buttons(gui), "Done").Activated.fire()
		w.storage.Result.OnClientEvent.fire({ hunter = true, caught = 2, sum = { rank = 1, was = 1, earned = 180, pay = 1200, sold = 0, unlocked = {} } })
		w.step(2)
		local text = ""
		for _, d in gui:GetDescendants() do
			if d:IsA("TextLabel") then
				text ..= d.Text .. "|"
			end
		end
		for _, want in { "You were the monster", "caught 2, and made $1200", "Blue   $9000   your team", "Red   $200" } do
			assert(text:find(want, 1, true), `no "{want}" in {text}`)
		end
	end,
	["as the monster you get claws, a leap and the dark; as a thief they're gone again"] = function()
		local r = require("@lune/roblox")
		local w = S.device()
		local body, root = S.thing("Model", { Name = "Body" }), S.thing("Part", { Name = "HumanoidRootPart" })
		root.Parent = body
		local was = getmetatable(w.me).__index
		getmetatable(w.me).__index = function(t, k) return if k == "Character" then body else was(t, k) end
		for _, n in { "Lobby", "Clinic" } do
			S.thing("Folder", { Name = n }).Parent = w.world
		end
		local context = S.thing("InputContext", { Name = "GameplayContext" })
		context.Parent = w.me
		w.load("Hud")
		local gui = w.me.PlayerGui.Hud
		local function shown()
			local l = {}
			for _, d in gui:GetDescendants() do
				if d:IsA("TextLabel") and d.Parent:IsA("Frame") and d.Parent.Visible then l[d.Text] = true end
			end
			return l
		end
		w.step(0.5)
		assert(shown().Use and shown().Light and not shown().Aim, "empty hands should only have Use")
		root:SetAttribute("Monster", true)
		root:SetAttribute("EvolveUntil", w.now + 5)
		root:SetAttribute("LeapAt", w.now + 9)
		root:SetAttribute("MonsterLife", 0.5)
		w.step(0.1)
		local s, evolving = shown(), false
		assert(s.Claws and s.Dark and s["9"] and not s.Crouch and not s.Reload, "the monster's buttons are wrong")
		for _, d in gui:GetDescendants() do
			if d:IsA("TextLabel") and d.Text:find("evolving", 1, true) and d.TextTransparency == 0 then evolving = true end
		end
		assert(evolving, "it doesn't say you're evolving")
		w.step(9.5)
		assert(shown().Leap)
		root:SetAttribute("Monster", nil)
		w.step(0.1)
		assert(shown().Use and shown().Crouch and not shown().Claws)
		local _ = r
	end,
	["names: everyone in the lobby, only your team in a heist, never a rival or the monster"] = function()
		local w = S.device()
		local function person(name)
			local p = if name == "Me" then w.me else S.thing("Player", { Name = name })
			local body, root = S.thing("Model", { Name = name }), S.thing("Part", { Name = "HumanoidRootPart" })
			root.Parent = body
			local was = getmetatable(p).__index
			getmetatable(p).__index = function(t, k) return if k == "Character" then body elseif k == "DisplayName" then name else was(t, k) end
			return p, root
		end
		local _, mine = person("Me")
		local mate, mateRoot = person("Mate")
		local rival, rivalRoot = person("Rival")
		local beast, beastRoot = person("Beast")
		w.people = { w.me, mate, rival, beast }
		w.load("Crew")
		local function seen()
			local l = {}
			for _, g in w.me.PlayerGui:GetChildren() do
				if g.Name == "Tag" and g.Enabled then table.insert(l, g.Words.Text) end
			end
			table.sort(l)
			return table.concat(l, " ")
		end
		w.step(0.5)
		assert(seen() == "Beast Mate Rival", seen())
		w.me:SetAttribute("Team", 1)
		mate:SetAttribute("Team", 1)
		rival:SetAttribute("Team", 2)
		for _, r in { mine, mateRoot, rivalRoot } do
			r:SetAttribute("Heist", true)
		end
		beastRoot:SetAttribute("Monster", true)
		w.step(0.5)
		assert(seen() == "Mate", seen())
	end,
	["two monsters are drawn at once, and never your own"] = function()
		local w = S.device()
		local kit, beasts, alpha, skin =
			S.thing("Folder", { Name = "Kit" }), S.thing("Folder", { Name = "Beasts" }), S.thing("Model", { Name = "Alpha" }), S.thing("Part", { Name = "Skin" })
		kit.Parent, beasts.Parent, alpha.Parent, skin.Parent = w.storage, kit, beasts, alpha
		for n, at in BONES do
			local b = S.thing("Bone", { Name = n })
			b.CFrame = require("@lune/roblox").CFrame.new(at[1], at[2], at[3])
			b.Parent = skin
		end
		local dens = S.thing("Folder", { Name = "Beasts" })
		dens.Parent = w.world
		local parts = {}
		for i = 1, 3 do
			local p = S.thing("Part", { Name = "Beast" })
			p.Parent = dens
			parts[i] = p
		end
		parts[3]:SetAttribute("Owner", w.me.UserId)
		w.load("Beast")
		w.step(0.5)
		local function drawn()
			local n = 0
			for _, m in w.world:GetChildren() do
				if m.Name == "Alpha" then
					n += 1
				end
			end
			return n
		end
		assert(drawn() == 2, `{drawn()} drawn`)
		parts[3]:SetAttribute("Hit", 1)
		w.step(0.2)
		local red = false
		for _, f in w.me.PlayerGui.Claws:GetChildren() do
			red = red or f.BackgroundTransparency < 1
		end
		assert(red, "your own swing doesn't show")
		for _, p in parts do
			p.Parent = nil
		end
		w.step(0.2)
		assert(drawn() == 0, "they stay after the round")
	end,
	["jobs and classes: shows how far you are, buys and switches"] = function()
		local w = S.device()
		local player = w.me
		for k, v in { Money = 16000, Rank = 3, Class = "lock", Classes = "lock:6", Did = "out:1" } do
			player:SetAttribute(k, v)
		end
		w.load("Panel")
		local gui = player.PlayerGui.Panel
		w.prompts.PromptTriggered.fire({ Name = "Prompt", Parent = { Name = "JobBoard" } })
		named(buttons(gui), "Buy $15000").Activated.fire()
		assert(S.sent[1][2] == "Class" and S.sent[1][3] == "medic")
		player:SetAttribute("Classes", "lock:6,medic:0")
		player:SetAttribute("Class", "medic")
		w.step(0.3)
		named(buttons(gui), "Use").Activated.fire()
		assert(S.sent[2][3] == "lock")
		local text = ""
		for _, d in gui:GetDescendants() do
			if d:IsA("TextLabel") then
				text ..= d.Text .. "|"
			end
		end
		for _, want in { "Lockpicker   level 2", "Level 3 after 9 more", "Medic   level 1", "friends get up with" } do
			assert(text:find(want, 1, true), `no "{want}" in {text}`)
		end
	end,
}
