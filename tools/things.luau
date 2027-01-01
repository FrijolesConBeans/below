-- The things lying around in Heist, built from simple parts, and the computer. build.luau puts them in maps/Things.rbxm.
-- Each stands on its own middle point on the floor, and is a little bigger than life, so it can be seen on a phone.
local fs, roblox = require("@lune/fs"), require("@lune/roblox")
local I, CF, V3, C3, U2, E = roblox.Instance, roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.UDim2, roblox.Enum
local rgb = C3.fromRGB
local GOLD, DARK, STEEL, LINEN, PAPER, RED, GREEN, BRONZE, WOOD, GLASS, CASE =
	rgb(217, 164, 65),
	rgb(42, 44, 48),
	rgb(138, 142, 146),
	rgb(214, 208, 190),
	rgb(207, 198, 174),
	rgb(150, 44, 36),
	rgb(74, 96, 66),
	rgb(150, 104, 58),
	rgb(92, 62, 38),
	rgb(127, 208, 232),
	rgb(120, 118, 102)
local MAT = { [GOLD] = "Metal", [STEEL] = "Metal", [BRONZE] = "CorrodedMetal", [WOOD] = "Wood", [GLASS] = "Glass", [LINEN] = "Fabric", [GREEN] = "Fabric" }
local CARDS = { green = rgb(79, 163, 90), yellow = rgb(210, 173, 60), blue = rgb(74, 127, 196), red = rgb(192, 70, 58), black = rgb(34, 34, 38) }

return function()
	local out = I.new("Folder")
	out.Name = "Things"
	local function part(m, size, at, colour, turn, shape, material)
		local p = I.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = "Bit", true, false, false, false, math.max(size[1], size[2], size[3]) > 1
		p.Size, p.Color, p.Material = V3.new(size[1], size[2], size[3]), colour, E.Material[material or MAT[colour] or "SmoothPlastic"]
		if shape then p.Shape = E.PartType[shape] end
		p.CFrame = CF.new(at[1], at[2], at[3]) * (turn or CF.identity)
		p.Parent = m
		if not m.PrimaryPart then m.PrimaryPart = p end
		return p
	end
	local function thing(name, bits)
		local m = I.new("Model")
		m.Name = name
		for _, b in bits do
			part(m, b[1], b[2], b[3], b[4], b[5], b[6])
		end
		m.Parent = out
		return m
	end
	local UP, FLAT = CF.Angles(0, 0, math.pi / 2), CF.Angles(0, math.pi / 2, 0) -- cylinders lie along X: UP stands them up
	local function ring(r, thick, y, colour) -- a round of little blocks
		local l = {}
		for i = 0, 9 do
			local a = i / 10 * math.pi * 2
			table.insert(l, { { thick, thick, r * 0.66 }, { math.cos(a) * r, y, math.sin(a) * r }, colour, CF.Angles(0, -a, 0) })
		end
		return l
	end
	-- small
	local watch = ring(0.2, 0.07, 0.05, GOLD)
	table.insert(watch, { { 0.1, 0.22, 0.22 }, { 0.2, 0.09, 0 }, LINEN, UP, "Cylinder", "SmoothPlastic" })
	thing("watch", watch)
	thing("phone", { { { 0.34, 0.06, 0.68 }, { 0, 0.04, 0 }, DARK }, { { 0.29, 0.02, 0.56 }, { 0, 0.075, 0 }, rgb(54, 84, 110), nil, nil, "Glass" } })
	thing("chain", ring(0.36, 0.06, 0.04, GOLD))
	local jewel = ring(0.13, 0.05, 0.04, GOLD)
	table.insert(jewel, { { 0.13, 0.13, 0.13 }, { 0.13, 0.13, 0 }, GLASS, CF.Angles(0.8, 0.4, 0.8), nil, "Neon" })
	thing("ring", jewel)
	thing("laptop", {
		{ { 1.3, 0.08, 0.92 }, { 0, 0.05, 0 }, DARK },
		{ { 1.3, 0.86, 0.06 }, { 0, 0.48, -0.56 }, DARK, CF.Angles(-0.28, 0, 0) },
		{ { 1.16, 0.7, 0.02 }, { 0, 0.49, -0.52 }, rgb(60, 92, 120), CF.Angles(-0.28, 0, 0), nil, "Glass" },
	})
	thing("bar", { { { 0.84, 0.26, 0.38 }, { 0, 0.14, 0 }, GOLD }, { { 0.7, 0.03, 0.26 }, { 0, 0.28, 0 }, GOLD } })
	thing("papers", { { { 0.9, 0.12, 1.16 }, { 0, 0.07, 0 }, PAPER }, { { 0.94, 0.02, 0.2 }, { 0, 0.14, 0.2 }, RED } })
	thing("artifact", {
		{ { 0.6, 0.2, 0.6 }, { 0, 0.1, 0 }, DARK },
		{ { 0.34, 0.8, 0.34 }, { 0, 0.58, 0 }, LINEN, CF.Angles(0, 0.7, 0), nil, "Marble" },
		{ { 0.5, 0.34, 0.4 }, { 0, 1.1, 0 }, LINEN, nil, "Ball", "Marble" },
	})
	thing("gem", { { { 0.42, 0.42, 0.42 }, { 0, 0.34, 0 }, GLASS, CF.Angles(0.79, 0, 0.62), nil, "Neon" } })
	thing(
		"intel",
		{ { { 1.3, 0.34, 0.94 }, { 0, 0.18, 0 }, GREEN, nil, nil, "Metal" }, { { 0.4, 0.06, 0.1 }, { 0, 0.38, 0.34 }, STEEL }, { { 0.5, 0.02, 0.24 }, { 0, 0.36, -0.1 }, PAPER } }
	)
	thing("tech", {
		{ { 1.1, 0.8, 0.8 }, { 0, 0.55, 0 }, DARK, UP, "Cylinder", "Metal" },
		{ { 0.14, 0.9, 0.9 }, { 0, 0.7, 0 }, GLASS, UP, "Cylinder", "Neon" },
		{ { 0.16, 0.9, 0.9 }, { 0, 0.08, 0 }, STEEL, UP, "Cylinder" },
	})
	thing("classified", {
		{ { 1.5, 0.9, 1 }, { 0, 0.47, 0 }, rgb(54, 56, 52), nil, nil, "DiamondPlate" },
		{ { 1.54, 0.16, 1.04 }, { 0, 0.62, 0 }, RED },
		{ { 0.3, 0.3, 0.06 }, { 0, 0.5, 0.53 }, GOLD },
	})
	thing("bandage", { { { 0.34, 0.44, 0.44 }, { 0, 0.18, 0 }, LINEN, UP, "Cylinder" }, { { 0.02, 0.16, 0.16 }, { 0, 0.36, 0 }, RED, UP, "Cylinder" } })
	thing("medkit", {
		{ { 1.2, 0.5, 0.8 }, { 0, 0.26, 0 }, LINEN, nil, nil, "SmoothPlastic" },
		{ { 0.42, 0.03, 0.14 }, { 0, 0.52, 0 }, RED },
		{ { 0.14, 0.03, 0.42 }, { 0, 0.52, 0 }, RED },
		{ { 1.22, 0.04, 0.82 }, { 0, 0.3, 0 }, DARK },
	})
	thing(
		"lockpick",
		{ { { 0.66, 0.05, 0.22 }, { 0, 0.03, 0 }, DARK }, { { 0.58, 0.03, 0.04 }, { 0.02, 0.07, -0.05 }, STEEL }, { { 0.5, 0.03, 0.04 }, { 0.04, 0.07, 0.05 }, STEEL } }
	)
	for i, c in { rgb(70, 82, 64), rgb(52, 64, 80), rgb(44, 46, 50) } do
		thing("vest" .. i, {
			{ { 1.5, 0.3 + i * 0.07, 1.6 }, { 0, 0.18, 0 }, c, nil, nil, "Fabric" },
			{ { 0.32, 0.2, 0.5 }, { -0.46, 0.18, -1 }, c, nil, nil, "Fabric" },
			{ { 0.32, 0.2, 0.5 }, { 0.46, 0.18, -1 }, c, nil, nil, "Fabric" },
			{ { 1.1, 0.14, 0.4 }, { 0, 0.38 + i * 0.05, 0.3 }, DARK, nil, nil, "Fabric" },
		})
	end
	for name, c in CARDS do
		thing("card_" .. name, {
			{ { 0.5, 0.05, 0.78 }, { 0, 0.04, 0 }, c, nil, nil, "SmoothPlastic" },
			{ { 0.42, 0.01, 0.14 }, { 0, 0.07, 0.2 }, LINEN, nil, nil, "SmoothPlastic" },
			{ { 0.5, 0.01, 0.1 }, { 0, 0.07, -0.26 }, GOLD },
		})
	end
	for name, a in { light = { 0.6, rgb(150, 120, 70) }, magnum = { 0.66, GREEN }, smg = { 0.6, rgb(120, 100, 64) }, shell = { 0.66, RED }, rifle = { 0.8, rgb(84, 92, 62) } } do
		thing("ammo_" .. name, {
			{ { a[1], 0.34, 0.5 }, { 0, 0.18, 0 }, a[2], nil, nil, "Cardboard" },
			{ { a[1] * 0.8, 0.02, 0.3 }, { 0, 0.36, 0 }, PAPER },
			{ { 0.3, 0.09, 0.09 }, { 0.1, 0.05, 0.36 }, GOLD, nil, "Cylinder" },
			{ { 0.3, 0.09, 0.09 }, { -0.16, 0.05, 0.42 }, GOLD, CF.Angles(0, 0.5, 0), "Cylinder" },
		})
	end
	-- big
	thing("radio", {
		{ { 2, 1.2, 0.8 }, { 0, 0.62, 0 }, WOOD },
		{ { 1, 0.86, 0.04 }, { -0.4, 0.64, 0.41 }, rgb(150, 128, 92), nil, nil, "Fabric" },
		{ { 0.1, 0.4, 0.4 }, { 0.55, 0.8, 0.42 }, GOLD, FLAT, "Cylinder" },
		{ { 0.1, 0.24, 0.24 }, { 0.55, 0.36, 0.42 }, GOLD, FLAT, "Cylinder" },
		{ { 0.04, 1.3, 0.04 }, { 0.85, 1.7, -0.3 }, STEEL, CF.Angles(0, 0, -0.3) },
	})
	local keys = {
		{ { 1.7, 0.5, 1.5 }, { 0, 0.27, 0 }, rgb(48, 62, 56), nil, nil, "Metal" },
		{ { 2, 0.34, 0.34 }, { 0, 0.72, -0.5 }, DARK, nil, "Cylinder" },
		{ { 1.3, 0.9, 0.03 }, { 0, 1.1, -0.56 }, PAPER, CF.Angles(-0.15, 0, 0) },
	}
	for r = 0, 2 do
		for k = 0, 6 do
			table.insert(keys, { { 0.13, 0.08, 0.13 }, { -0.6 + k * 0.2, 0.55, 0.15 + r * 0.2 }, LINEN, nil, nil, "SmoothPlastic" })
		end
	end
	thing("typewriter", keys)
	thing("projector", {
		{ { 1, 1.2, 1.9 }, { 0, 0.66, 0 }, rgb(86, 94, 88), nil, nil, "Metal" },
		{ { 0.5, 0.5, 0.5 }, { 0, 0.8, 1.1 }, DARK, FLAT, "Cylinder" },
		{ { 0.16, 1.5, 1.5 }, { 0.6, 2, 0.5 }, STEEL, nil, "Cylinder" },
		{ { 0.16, 1.5, 1.5 }, { 0.6, 1.9, -0.9 }, STEEL, nil, "Cylinder" },
	})
	thing("tv", {
		{ { 2.7, 2.1, 1.7 }, { 0, 1.15, 0 }, WOOD },
		{ { 1.9, 1.6, 0.1 }, { -0.25, 1.2, 0.86 }, DARK },
		{ { 1.7, 1.4, 0.1 }, { -0.25, 1.2, 0.9 }, rgb(44, 62, 60), nil, nil, "Glass" },
		{ { 0.1, 0.3, 0.3 }, { 1.05, 1.7, 0.88 }, GOLD, FLAT, "Cylinder" },
		{ { 0.1, 0.3, 0.3 }, { 1.05, 1.25, 0.88 }, GOLD, FLAT, "Cylinder" },
		{ { 0.04, 1.5, 0.04 }, { -0.5, 2.9, 0 }, STEEL, CF.Angles(0, 0, 0.5) },
		{ { 0.04, 1.5, 0.04 }, { 0.5, 2.9, 0 }, STEEL, CF.Angles(0, 0, -0.5) },
	})
	thing("microscope", {
		{ { 0.9, 0.2, 1.3 }, { 0, 0.1, 0 }, DARK, nil, nil, "Metal" },
		{ { 0.26, 1.5, 0.3 }, { 0, 0.9, -0.45 }, LINEN, nil, nil, "Metal" },
		{ { 0.8, 0.1, 0.8 }, { 0, 0.66, 0.1 }, DARK, nil, nil, "Metal" },
		{ { 1.3, 0.34, 0.34 }, { 0, 1.5, 0.1 }, LINEN, CF.Angles(0.35, 0, 0) * UP, "Cylinder", "Metal" },
		{ { 0.4, 0.24, 0.24 }, { 0, 2.2, -0.16 }, DARK, CF.Angles(0.35, 0, 0) * UP, "Cylinder" },
	})
	thing("cooler", {
		{ { 2.3, 1.3, 1.4 }, { 0, 0.66, 0 }, rgb(176, 52, 42), nil, nil, "SmoothPlastic" },
		{ { 2.4, 0.3, 1.5 }, { 0, 1.44, 0 }, LINEN, nil, nil, "SmoothPlastic" },
		{ { 0.9, 0.26, 0.04 }, { 0, 0.72, 0.72 }, LINEN, nil, nil, "SmoothPlastic" },
		{ { 0.26, 0.9, 0.04 }, { 0, 0.72, 0.72 }, LINEN, nil, nil, "SmoothPlastic" },
	})
	thing("monitor", {
		{ { 2.1, 1.7, 1.5 }, { 0, 2.5, 0 }, CASE },
		{ { 1.7, 1.1, 0.06 }, { 0, 2.66, 0.76 }, rgb(14, 30, 20), nil, nil, "Glass" },
		{ { 0.6, 0.05, 0.03 }, { -0.5, 2.6, 0.8 }, rgb(110, 240, 140), nil, nil, "Neon" },
		{ { 0.05, 0.6, 0.03 }, { -0.16, 2.7, 0.8 }, rgb(110, 240, 140), nil, nil, "Neon" },
		{ { 0.7, 0.05, 0.03 }, { 0.24, 2.6, 0.8 }, rgb(110, 240, 140), nil, nil, "Neon" },
		{ { 1.5, 0.2, 0.2 }, { 0, 0.9, 0 }, STEEL, UP, "Cylinder" },
		{ { 1.9, 0.16, 1.5 }, { 0, 0.12, 0 }, DARK },
	})
	thing("painting", {
		{ { 3, 2.3, 0.18 }, { 0, 1.2, 0 }, GOLD, CF.Angles(-0.12, 0, 0), nil, "WoodPlanks" },
		{ { 2.5, 1.8, 0.06 }, { 0, 1.22, 0.08 }, rgb(66, 82, 84), CF.Angles(-0.12, 0, 0), nil, "Fabric" },
		{ { 2.5, 0.7, 0.04 }, { 0, 0.68, 0.16 }, rgb(70, 62, 42), CF.Angles(-0.12, 0, 0), nil, "Fabric" },
		{ { 0.03, 0.5, 0.5 }, { 0.6, 1.7, 0.06 }, rgb(200, 160, 96), CF.Angles(-0.12, 0, 0) * FLAT, "Cylinder", "SmoothPlastic" },
	})
	thing("lockbox", {
		{ { 2, 1.9, 1.7 }, { 0, 0.97, 0 }, rgb(70, 76, 78), nil, nil, "DiamondPlate" },
		{ { 1.6, 1.5, 0.1 }, { 0, 0.97, 0.88 }, STEEL },
		{ { 0.16, 0.6, 0.6 }, { -0.2, 1.05, 0.96 }, DARK, FLAT, "Cylinder", "Metal" },
		{ { 0.5, 0.1, 0.12 }, { 0.5, 1.05, 0.98 }, GOLD },
	})
	thing("bust", {
		{ { 1.3, 0.3, 1.1 }, { 0, 0.15, 0 }, DARK, nil, nil, "Marble" },
		{ { 0.5, 0.6, 0.6 }, { 0, 0.5, 0 }, BRONZE, UP, "Cylinder" },
		{ { 1.7, 0.8, 0.9 }, { 0, 1, 0 }, BRONZE, nil, "Ball" },
		{ { 1.5, 0.6, 0.7 }, { 0, 1, 0 }, BRONZE },
		{ { 0.5, 0.5, 0.5 }, { 0, 1.5, 0 }, BRONZE, UP, "Cylinder" },
		{ { 0.9, 1.1, 1 }, { 0, 2.1, 0 }, BRONZE, nil, "Ball" },
		{ { 0.16, 0.24, 0.3 }, { 0, 2.05, 0.5 }, BRONZE },
	})
	thing("clock", {
		{ { 1.7, 1.1, 1.1 }, { 0, 0.55, 0 }, WOOD },
		{ { 1.3, 3.6, 0.8 }, { 0, 2.9, 0 }, WOOD },
		{ { 0.8, 2.6, 0.06 }, { 0, 2.8, 0.41 }, rgb(30, 34, 34), nil, nil, "Glass" },
		{ { 0.06, 0.5, 0.5 }, { 0, 2.2, 0.45 }, GOLD, FLAT, "Cylinder" },
		{ { 0.06, 1.4, 0.05 }, { 0, 3, 0.44 }, GOLD },
		{ { 1.7, 1.6, 1.1 }, { 0, 5.4, 0 }, WOOD },
		{ { 0.06, 1.2, 1.2 }, { 0, 5.4, 0.56 }, LINEN, FLAT, "Cylinder", "SmoothPlastic" },
		{ { 0.06, 0.45, 0.03 }, { 0, 5.56, 0.61 }, DARK },
		{ { 0.34, 0.06, 0.03 }, { 0.14, 5.4, 0.61 }, DARK },
	})
	thing("cash", {
		{ { 2, 0.2, 1.4 }, { 0, 0.1, 0 }, DARK, nil, nil, "Leather" },
		{ { 2, 1.4, 0.16 }, { 0, 0.8, -0.78 }, DARK, CF.Angles(-0.2, 0, 0), nil, "Leather" },
		{ { 0.5, 0.26, 1.1 }, { -0.6, 0.3, 0 }, rgb(120, 150, 110), nil, nil, "Fabric" },
		{ { 0.5, 0.26, 1.1 }, { 0, 0.3, 0 }, rgb(120, 150, 110), nil, nil, "Fabric" },
		{ { 0.5, 0.26, 1.1 }, { 0.6, 0.3, 0 }, rgb(120, 150, 110), nil, nil, "Fabric" },
		{ { 1.72, 0.02, 0.2 }, { 0, 0.44, 0 }, LINEN },
	})

	-- The computer: an old tube screen with a keyboard. Its middle is the middle of the glass, and it faces -Z
	local pc = thing("Computer", {
		{ { 2.5, 2.1, 1.3 }, { 0, 0, 0.2 }, CASE },
		{ { 1.8, 1.4, 0.7 }, { 0, 0, 1 }, CASE },
		{ { 2.2, 1.7, 0.1 }, { 0, 0.05, -0.47 }, DARK },
		{ { 2.6, 0.14, 1.1 }, { 0, -1.3, -1 }, CASE },
		{ { 2.3, 0.1, 0.8 }, { 0, -1.2, -1 }, DARK },
	})
	local screen = part(pc, { 2, 1.5, 0.06 }, { 0, 0.05, -0.53 }, rgb(16, 20, 16), nil, nil, "Glass")
	screen.Name = "Screen"
	local g, t, l = I.new("SurfaceGui"), I.new("TextLabel"), I.new("PointLight")
	g.Name, g.Face, g.LightInfluence, g.SizingMode, g.PixelsPerStud = "Gui", E.NormalId.Front, 0, E.SurfaceGuiSizingMode.PixelsPerStud, 60
	t.Name, t.Size, t.BackgroundTransparency, t.TextSize, t.Text, t.TextColor3 = "Words", U2.fromScale(1, 1), 1, 24, "Locked", rgb(255, 154, 122)
	l.Range, l.Brightness, l.Color = 9, 0.7, rgb(255, 154, 122)
	t.Parent, g.Parent, l.Parent = g, screen, screen
	local plan = I.new("StringValue")
	plan.Name, plan.Value, plan.Parent = "HospitalPlan", fs.readFile("maps/source/hospital-plan.json"), out
	return out
end
