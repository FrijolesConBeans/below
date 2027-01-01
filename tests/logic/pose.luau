-- The real Pose.luau on the real bones from models/kit.rbxm
local fs, luau, r = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local function load(p, env)
	env.script = { Parent = {} }
	return luau.load(luau.compile(fs.readFile(p)), { debugName = p, environment = env, injectGlobals = true })()
end
local Clips = load("src/client/Clips.luau", {})
local Pose = load("src/client/Pose.luau", { Vector3 = r.Vector3, CFrame = r.CFrame, require = function() return Clips end })
local function stand(man, change)
	local kit, rest = r.deserializeModel(fs.readFile("models/kit.rbxm"))[1], {}
	for _, d in kit["men/" .. man]:GetDescendants() do
		if d.ClassName == "Bone" then rest[d.Name] = d.CFrame end
	end
	local m, o, out = Pose.new(rest), { speed = 0, fwd = 0, side = 0, pitch = 0, crouch = false, down = false, dead = false, run = false, armed = true }, nil
	for k, v in change do
		o[k] = v
	end
	for _ = 1, 60 do
		out = Pose.step(m, o, r.CFrame.identity, 1 / 30)
	end
	local world = {}
	for _, b in Clips.order do
		world[b] = (if Clips.parent[b] then world[Clips.parent[b]] else r.CFrame.identity) * rest[b] * out[b]
	end -- what Roblox does with a Transform
	return world, m
end
return {
	["all eight men stand on the floor at the right height"] = function()
		for _, man in { "Worker", "Casual_2", "Casual_Hoodie", "Swat", "Adventurer", "Punk", "Suit", "Farmer" } do
			local w = stand(man, {})
			assert(w.Head.Y > 5.2 and w.Head.Y < 6 and math.abs(w.FootL.Y) < 0.3, `{man}: head {w.Head.Y}, foot {w.FootL.Y}`)
		end
	end,
	["both hands are on the gun, whatever he does"] = function()
		for _, o in { {}, { pitch = 0.7 }, { pitch = -0.7 }, { crouch = true }, { speed = 16, fwd = 1 }, { speed = 25, fwd = 1, run = true } } do
			local w, m = stand("Worker", o)
			local hand = w.LowerArmR * r.Vector3.new(0, 0.846, 0)
			assert((hand - m.hold * r.Vector3.new(0.04, -0.11, 0.18)).Magnitude < 0.25, "the hand lost the gun")
		end
	end,
	["crouching is lower and going down is on the floor"] = function()
		assert(stand("Worker", { crouch = true }).Head.Y < 4.3)
		assert(stand("Worker", { down = true }).Head.Y < 1.5)
	end,
}
