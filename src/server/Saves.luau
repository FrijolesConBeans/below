--!strict
-- Loads and saves what each player keeps (src/Progress.luau has the rules). One server holds a save at a time, so two servers can't undo each other.
-- If Roblox's storage is down, people still play: what they earn is added as soon as their save loads.
local DataStores = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Progress = require(Storage.Progress)
local Saves = {}
type Live = { profile: Progress.Profile, loaded: boolean, lost: boolean, dirty: boolean, busy: boolean, at: number, key: string }
local lives: { [Player]: Live } = {}
local HOLD, EVERY = 150, 60 -- seconds another server's hold counts, and how often a save is renewed
local mine = HttpService:GenerateGUID(false)
local closing, pending = false, 0
local leaving: { [string]: boolean } = {} -- still being written for somebody who left
local store: GlobalDataStore?

local function open(): GlobalDataStore
	local s = store or DataStores:GetDataStore("Players1") :: GlobalDataStore
	store = s
	return s
end
-- Nothing: another server still has it. Errors when Roblox's storage does
function Saves.read(key: string, who: string): Progress.Profile?
	local got: any = nil
	open():UpdateAsync(key, function(old: any): any
		got = nil
		old = if type(old) == "table" then old else {}
		local hold = old.hold
		if type(hold) == "table" and hold.by ~= who and os.time() - (tonumber(hold.at) or 0) < HOLD then return nil end
		got = old.data or {}
		old.hold = { by = who, at = os.time() }
		return old
	end)
	return if got then Progress.clean(got) else nil
end
-- false: another server took over, so this one must not write any more
function Saves.write(key: string, who: string, profile: Progress.Profile, last: boolean): boolean
	local ok = false
	local data = Progress.clean(profile) -- a copy, so nothing changes while it's being sent
	open():UpdateAsync(key, function(old: any): any
		ok = false
		local hold = if type(old) == "table" then old.hold else nil
		if type(hold) == "table" and hold.by ~= who then return nil end
		ok = true
		return { data = data, hold = if last then nil else { by = who, at = os.time() } }
	end)
	return ok
end

local function show(player: Player)
	local l = lives[player]
	if not l or not player.Parent then return end
	local p, stash = l.profile, {}
	for _, i in Progress.shop do
		if p.stash[i.kind] then table.insert(stash, `{i.kind}:{p.stash[i.kind]}`) end
	end
	local rank, into, need = Progress.rank(p.xp)
	player:SetAttribute("Money", p.money)
	player:SetAttribute("Rank", rank)
	player:SetAttribute("Into", into)
	player:SetAttribute("Next", if rank >= Progress.top then 0 else need)
	player:SetAttribute("Bring", table.concat(p.bring, ","))
	player:SetAttribute("Stash", table.concat(stash, ","))
	player:SetAttribute("Loaded", l.loaded)
	Progress.renew(p, os.time())
	local owned, did = {}, {}
	for k, n in p.classes do
		table.insert(owned, `{k}:{n}`)
	end
	for k, n in p.jobs.did do
		table.insert(did, `{k}:{n}`)
	end
	player:SetAttribute("Class", p.class)
	player:SetAttribute("Classes", table.concat(owned, ","))
	player:SetAttribute("Did", table.concat(did, ","))
	local board = player:FindFirstChild("leaderstats")
	if not board then
		board = Instance.new("Folder")
		assert(board).Name = "leaderstats"
		for _, n in { "Rank", "Money" } do
			local v = Instance.new("IntValue")
			v.Name, v.Parent = n, board
		end
		assert(board).Parent = player
	end
	(board :: any).Rank.Value, (board :: any).Money.Value = rank, p.money
end
local function changed(player: Player)
	local l = lives[player]
	if l then l.dirty = true end
	show(player)
end

local function save(l: Live, last: boolean)
	if not l.loaded or l.lost then return end
	pending += 1
	while l.busy do
		task.wait(0.1)
	end
	l.busy, l.dirty, l.at = true, false, os.clock()
	for try = 1, if last then 5 else 1 do
		local ok, kept = pcall(Saves.write, l.key, mine, l.profile, last)
		if ok then
			l.lost = not kept
			if l.lost then warn(`{l.key} is held by another server`) end
			break
		end
		warn(`Saving {l.key} failed: {kept}`)
		l.dirty = true
		if last then task.wait(try) end
	end
	l.busy = false
	pending -= 1
end

-- Yields until the save is there, or they leave
function Saves.join(player: Player, tell: (string) -> ())
	local l: Live = { profile = Progress.fresh(), loaded = false, lost = false, dirty = false, busy = false, at = os.clock(), key = `{player.UserId}` }
	lives[player] = l
	show(player)
	while leaving[l.key] do -- back again before the last save was done
		task.wait(0.2)
	end
	local tries = 0
	while player.Parent and not l.loaded do
		local ok, got = pcall(Saves.read, l.key, mine)
		if ok and got then
			if lives[player] ~= l then -- they left while it was loading: let go of it, with what they earned
				Progress.merge(got, l.profile)
				pcall(Saves.write, l.key, mine, got, true)
				return
			end
			if #got.out > 0 then Progress.giveBack(got) end -- a server went down with them inside
			Progress.merge(got, l.profile)
			l.profile, l.loaded = got, true
			changed(player)
			if tries >= 2 then tell("Your save is back") end
			return
		end
		tries += 1
		if not ok then warn(`Loading {l.key} failed: {got}`) end
		if tries == 2 then tell("Your save is taking a while. You can play, and what you earn gets added") end
		task.wait(math.min(20, 3 * tries))
	end
end
function Saves.leave(player: Player)
	local l = lives[player]
	if not l then return end
	lives[player] = nil
	leaving[l.key] = true
	save(l, true)
	leaving[l.key] = nil
end

-- ---- what the game does with it
function Saves.shop(player: Player, what: string, kind: string): string?
	local l = lives[player]
	if not l then return nil end
	local why: string? = nil
	if what == "Buy" then
		local ok, no = Progress.buy(l.profile, kind)
		if not ok then why = no end
	elseif what == "Class" then
		local ok, no = Progress.train(l.profile, kind)
		if not ok then why = no end
	elseif what == "Sell" then
		Progress.sell(l.profile, kind)
	elseif what == "Bring" then
		Progress.pick(l.profile, kind)
	end
	changed(player)
	return why
end
function Saves.pack(player: Player): { string }
	local l = lives[player]
	if not l then return {} end
	local kit = Progress.pack(l.profile)
	changed(player)
	return kit
end
function Saves.skill(player: Player): Progress.Skill
	local l = lives[player]
	return Progress.skill(if l then l.profile.class else "lock", if l then Progress.level(l.profile.classes[l.profile.class]) else 1)
end
function Saves.finish(player: Player, r: Progress.Result): any
	local l = lives[player]
	if not l then return nil end
	if closing and not r.out then
		Progress.giveBack(l.profile)
		l.dirty = true
		return nil
	end
	local sum = Progress.finish(l.profile, r, os.time())
	changed(player)
	if player.Parent then task.spawn(save, l, false) end
	return sum
end

function Saves.hunted(player: Player, caught: number, seconds: number): any
	local l = lives[player]
	if not l then return nil end
	local sum = Progress.hunted(l.profile, caught, seconds)
	changed(player)
	if player.Parent then task.spawn(save, l, false) end
	return sum
end

-- Runs once, from Game.server
function Saves.start()
	task.spawn(function()
		while true do
			task.wait(10)
			for _, l in table.clone(lives) do
				if not l.busy and (l.dirty or os.clock() - l.at > EVERY) then task.spawn(save, l, false) end
			end
		end
	end)
	game:BindToClose(function()
		closing = true
		for _, player in Players:GetPlayers() do
			local l = lives[player]
			if l then
				Progress.giveBack(l.profile)
				task.spawn(Saves.leave, player)
			end
		end
		local limit = os.clock() + 25
		task.wait(0.5)
		while pending > 0 and os.clock() < limit do
			task.wait(0.1)
		end
	end)
end
return Saves
