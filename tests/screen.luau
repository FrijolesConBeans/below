-- A pretend player's device: runs the real client scripts and checks every property they set against Roblox's own list.
-- It catches crashes and misspellings. It can't tell you whether a screen looks good.
local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local M = {}
local EVENTS = {
	"Activated",
	"InputBegan",
	"InputEnded",
	"Triggered",
	"Ended",
	"Destroying",
	"AttributeChanged",
	"ChildAdded",
	"OnClientEvent",
	"RenderStepped",
	"Heartbeat",
	"PlayerRemoving",
	"PlayerAdded",
	"PromptTriggered",
}
local isEvent = {}
for _, e in EVENTS do
	isEvent[e] = true
end
function M.signal()
	local list = {}
	return {
		Connect = function(_, f)
			table.insert(list, f)
			return {
				Disconnect = function()
					local i = table.find(list, f)
					if i then table.remove(list, i) end
				end,
			}
		end,
		Once = function(_, f) table.insert(list, f) end,
		fire = function(...) -- a handler may wait, like in Roblox
			for _, f in table.clone(list) do
				if M.spawn then
					M.spawn(f, ...)
				else
					f(...)
				end
			end
		end,
	}
end
-- Anything Roblox would keep in the tree
function M.thing(class, props)
	local real = roblox.Instance.new(class)
	local kids, attrs, signals, watch, parent, self = {}, {}, {}, {}, nil, nil
	local has = {
		GetChildren = function() return table.clone(kids) end,
		FindFirstChild = function(_, n, deep)
			for _, k in kids do
				if k.Name == n then return k end
			end
			if deep then
				for _, k in kids do
					local f = k:FindFirstChild(n, true)
					if f then return f end
				end
			end
			return nil
		end,
		FindFirstChildWhichIsA = function(_, c)
			for _, k in kids do
				if k:IsA(c) then return k end
			end
			return nil
		end,
		WaitForChild = function(_, n) return assert(self:FindFirstChild(n), `{class} has no child {n}`) end,
		GetDescendants = function()
			local out = {}
			for _, k in kids do
				table.insert(out, k)
				for _, d in k:GetDescendants() do
					table.insert(out, d)
				end
			end
			return out
		end,
		IsA = function(_, c) return real:IsA(c) end,
		GetAttribute = function(_, k) return attrs[k] end,
		SetAttribute = function(_, k, v)
			attrs[k] = v
			if watch[k] then watch[k].fire() end
			if signals.AttributeChanged then signals.AttributeChanged.fire(k) end
		end,
		GetAttributeChangedSignal = function(_, k)
			watch[k] = watch[k] or M.signal()
			return watch[k]
		end,
		GetPropertyChangedSignal = function() return M.signal() end,
		Destroy = function()
			if signals.Destroying then signals.Destroying.fire() end
			self.Parent = nil
			for _, k in table.clone(kids) do
				k:Destroy()
			end
		end,
		ClearAllChildren = function()
			for _, k in table.clone(kids) do
				k:Destroy()
			end
		end,
		Clone = function()
			local c = M.thing(class)
			c.Name = self.Name
			pcall(function() c.CFrame = real.CFrame end)
			for k, v in attrs do
				c:SetAttribute(k, v)
			end
			for _, k in kids do
				k:Clone().Parent = c
			end
			return c
		end,
		GetServerTimeNow = function() return M.time or 0 end,
		Play = function() end,
		Stop = function() end,
		FireServer = function(_, ...) table.insert(M.sent, { self.Name, ... }) end,
		PointToObjectSpace = function() return roblox.Vector3.zero end,
		kids = kids,
	}
	local extra = {}
	self = setmetatable({}, {
		__index = function(_, k)
			if k == "Parent" then return parent end
			if has[k] then return has[k] end
			if isEvent[k] then
				signals[k] = signals[k] or M.signal()
				return signals[k]
			end
			if extra[k] ~= nil then return extra[k] end
			if class == "Player" and k == "UserId" then return if self.Name == "Me" then 7 else 8 end
			if class == "Player" and k == "DisplayName" then return self.Name end
			local child = has.FindFirstChild(nil, k)
			if child then return child end
			if (k == "Position" or k == "CFrame") and real:IsA("BasePart") then
				local ok, v = pcall(function() return real.CFrame end)
				v = if ok then v else roblox.CFrame.identity
				return if k == "CFrame" then v else v.Position
			end
			if k == "AbsoluteSize" then return roblox.Vector2.new(800, 375) end
			if k == "Transform" then return roblox.CFrame.identity end
			if k == "Position" and real:IsA("Bone") then return real.CFrame.Position end
			return real[k]
		end,
		__newindex = function(_, k, v)
			if k == "Parent" then
				if parent then table.remove(parent.kids, table.find(parent.kids, self)) end
				parent = v
				if v then table.insert(v.kids, self) end
				return
			end
			if k == "Adornee" or k == "Transform" or k == "SelectedObject" or (k == "FontFace" or k == "Shape") then
				extra[k] = v
				return
			end
			local ok, err = pcall(function() real[k] = v end)
			assert(ok, `{class}.{k} can't be {v}: {err}`)
		end,
	})
	for k, v in props or {} do
		self[k] = v
	end
	return self
end

-- Everything a script finds without asking, plus what's given
local function around(more)
	local e = {}
	for _, k in { "Color3", "Vector2", "Vector3", "CFrame", "UDim", "UDim2", "Enum", "Font", "ColorSequence", "NumberSequence", "TweenInfo", "Random", "RaycastParams" } do
		local ok, v = pcall(function() return roblox[k] end)
		if ok then e[k] = v end
	end
	for k, v in more or {} do
		e[k] = v
	end
	return e
end
function M.device()
	M.sent, M.spawn = {}, nil
	local w = { now = 0, waits = {} }
	local steps = {}
	local run, input =
		{ RenderStepped = M.signal(), Heartbeat = M.signal(), BindToRenderStep = function(_, _, _, f) table.insert(steps, f) end }, {
			InputBegan = M.signal(),
			PreferredInput = roblox.Enum.PreferredInput and roblox.Enum.PreferredInput.Touch,
			MouseIconEnabled = false,
			GetPropertyChangedSignal = function() return M.signal() end,
		}
	local world, storage, me = M.thing("Workspace"), M.thing("ReplicatedStorage"), M.thing("Player", { Name = "Me" })
	local cam = M.thing("Camera")
	cam.CFrame = roblox.CFrame.new(0, 6, 0)
	local gui = M.thing("PlayerGui", { Name = "PlayerGui" })
	gui.Parent = me
	for _, n in { "Hack", "Do", "Note", "Choose", "Result" } do
		M.thing("RemoteEvent", { Name = n }).Parent = storage
	end
	M.thing("Configuration", { Name = "State" }).Parent = storage
	for _, n in { "Loot", "Puzzles", "Arms", "Progress", "Teams", "Config" } do
		M.thing("ModuleScript", { Name = n }).Parent = storage
	end
	w.me, w.world, w.storage, w.run, w.input, w.cam = me, world, storage, run, input, cam
	w.prompts = { Enabled = true, PromptTriggered = M.signal(), PromptShown = M.signal(), PromptHidden = M.signal() }
	local services = {
		Players = { LocalPlayer = me, GetPlayers = function() return w.people or { me } end, PlayerRemoving = M.signal() },
		RunService = run,
		UserInputService = input,
		GuiService = {},
		StarterGui = { SetCoreGuiEnabled = function() end },
		TweenService = {
			Create = function(_, o, _, goal)
				return {
					Play = function()
						for k, v in goal do
							o[k] = v
						end
					end,
				}
			end,
		},
		ReplicatedStorage = storage,
		SoundService = M.thing("SoundService"),
		ProximityPromptService = w.prompts,
	}
	local rigs = { open = false, aim = 0, kick = 0 }
	w.rigs = rigs
	local co = {}
	local function spawn(f, ...)
		local t = coroutine.create(f)
		local ok, more = coroutine.resume(t, ...)
		assert(ok, more)
		if coroutine.status(t) ~= "dead" then table.insert(co, { t, w.now + (more or 0) }) end
	end
	M.spawn = spawn
	local env = around({
		game = { GetService = function(_, n) return assert(services[n], "no service " .. n) end },
		workspace = setmetatable({ CurrentCamera = cam, Raycast = function(_, from, way) return w.ray and w.ray(from, way) end }, { __index = function(_, k) return world[k] end }),
		task = {
			spawn = spawn,
			delay = function(s, f)
				spawn(function()
					coroutine.yield(s)
					f()
				end)
			end,
			wait = function(s)
				coroutine.yield(s or 1 / 60)
				return s or 1 / 60
			end,
		},
		RaycastParams = { new = function() return {} end },
		TweenInfo = { new = function() return {} end },
		os = { clock = function() return w.now end, time = function() return 1798866000 end },
		time = function() return w.now end,
		Instance = { new = function(c) return M.thing(c) end },
		script = { Parent = { Rigs = "Rigs", BeastPose = "BeastPose" } },
	})
	local cache = { Rigs = rigs }
	w.people = { me }
	env.require = function(what)
		local n = if type(what) == "string" then what else what.Name
		if not cache[n] then
			cache[n] = luau.load(
				luau.compile(fs.readFile(if n == "BeastPose" then "src/client/BeastPose.luau" else `src/{n}.luau`)),
				{ debugName = n, environment = around(), injectGlobals = true }
			)()
		end
		return cache[n]
	end
	function w.load(name) luau.load(luau.compile(fs.readFile(`src/client/{name}.client.luau`)), { debugName = name, environment = env, injectGlobals = true })() end
	function w.step(seconds)
		for _ = 1, math.ceil(seconds * 30) do
			w.now += 1 / 30
			for i = #co, 1, -1 do
				local c = co[i]
				if w.now >= c[2] then
					table.remove(co, i)
					local ok, more = coroutine.resume(c[1])
					assert(ok, more)
					if coroutine.status(c[1]) ~= "dead" then table.insert(co, { c[1], w.now + (more or 0) }) end
				end
			end
			run.RenderStepped.fire(1 / 30)
			for _, f in steps do
				f(1 / 30)
			end
			run.Heartbeat.fire(1 / 30)
		end
	end
	return w
end
return M
