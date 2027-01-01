-- Runs the real files from src/sim with a pretend Roblox around them. No Studio and no internet.
-- It proves the rules add up. It does not prove the game looks, sounds or feels right.
local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local M = {}

-- Any Enum.A.B is the text "A.B", so new enums never need adding here
local enums = setmetatable({}, {
	__index = function(_, a)
		return setmetatable({}, { __index = function(_, b) return a .. "." .. b end })
	end,
})

local function signal()
	local list = {}
	return {
		Connect = function(_, f)
			table.insert(list, f)
			return { Disconnect = function() end }
		end,
		fire = function(...)
			for _, f in list do
				f(...)
			end
		end,
	}
end

-- opts.server: run as the server (default) or as a player's device
function M.world(opts)
	local server = not (opts and opts.server == false)
	local w = { now = 0, dt = 1 / 30, players = {}, held = {} }
	local run = {
		PostSimulation = signal(),
		IsServer = function() return server end,
		IsClient = function() return not server end,
		GetPredictionStatus = function() return "PredictionStatus.Predicted" end,
	}
	local people = { PlayerAdded = signal(), PlayerRemoving = signal(), GetPlayers = function() return w.players end }
	local services = { RunService = run, Players = people }
	local cache = {}
	local function script(path) -- require(script.Parent.Parent.Config) becomes a path
		return setmetatable({ path = path }, {
			__index = function(_, k)
				if k == "Parent" then return script(path:match("^(.*)/[^/]+$") or "src") end
				return script((if path == "src/sim" and k == "Config" then "src" else path) .. "/" .. k)
			end,
		})
	end
	local function load(path)
		if cache[path] then return cache[path] end
		local file = path .. ".luau"
		local env = {
			game = { GetService = function(_, n) return assert(services[n], "harness has no " .. n) end },
			Enum = enums,
			Vector3 = roblox.Vector3,
			CFrame = roblox.CFrame,
			time = function() return w.now end,
			script = script(path),
			require = function(s) return load((s.path:gsub("^src/sim/Config$", "src/Config"))) end,
		}
		cache[path] = luau.load(luau.compile(fs.readFile(file)), { debugName = file, environment = env, injectGlobals = true })()
		return cache[path]
	end
	w.Config, w.Life, w.Movement, w.run, w.people = load("src/Config"), load("src/sim/Life"), load("src/sim/Movement"), run, people
	if w.Life.Start then w.Life.Start() end

	function w.join(name)
		local attrs = {}
		local root = {
			CFrame = { LookVector = roblox.Vector3.new(0, 0, -1) },
			GetAttribute = function(_, k) return attrs[k] end,
			SetAttribute = function(_, k, v)
				assert(typeof(v) ~= "number" or v == v, k .. " became not a number")
				attrs[k] = v
			end,
		}
		local humanoid = { WalkSpeed = 0, Health = 100, MoveDirection = roblox.Vector3.zero }
		local keys = {}
		local context = {
			FindFirstChild = function(_, n)
				return { GetState = function() return keys[n] == true end }
			end,
		}
		local character = { FindFirstChild = function(_, n) return if n == "HumanoidRootPart" then root else nil end, FindFirstChildOfClass = function() return humanoid end }
		local p = { Name = name, Character = character, root = root, humanoid = humanoid, keys = keys, context = context, at = attrs }
		table.insert(w.players, p)
		return p
	end
	function w.step(seconds)
		for _ = 1, math.max(1, math.round(seconds / w.dt)) do
			w.now += w.dt
			for _, p in w.players do
				w.Life.SimulatePlayer(p, p.humanoid, p.root, p.context, w.dt)
				w.Movement.SimulatePlayer(p, p.humanoid, p.root, p.context, w.dt)
			end
			run.PostSimulation.fire(w.dt)
		end
	end
	function w.walk(p, forward) p.humanoid.MoveDirection = roblox.Vector3.new(0, 0, -(forward or 1)) end
	function w.press(p, key)
		p.keys[key] = true
		w.step(w.dt)
		p.keys[key] = false
		w.step(w.dt)
	end
	return w
end

function M.near(a, b, slack, what) assert(math.abs(a - b) <= slack, `{what}: wanted {b} (within {slack}), got {a}`) end
return M
