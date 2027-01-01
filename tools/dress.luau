-- Makes the built maps look like a real, worn-out place: surfaces, wall panels, stains, tube lights and old hospital things. build.luau uses it.
-- Looks only: nothing in here can be bumped into, except the blocks it adds under big furniture.
local fs, roblox, serde = require("@lune/fs"), require("@lune/roblox"), require("@lune/serde")
local I, CF, V3, C3, U2, V2, E = roblox.Instance, roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.UDim2, roblox.Vector2, roblox.Enum
local ids = serde.decode("json", fs.readFile("assets.json"))
local function picture(name) return "rbxassetid://" .. assert(ids["textures/" .. name], "no uploaded picture " .. name) end
local dress = {}

-- name = { base material, studs before it repeats, picture, has its own shine }
local SURFACES = {
	Paint = { "Plaster", 10.8, "paint", true },
	Plaster = { "Plaster", 10.8, "plaster", false },
	Brick = { "Brick", 8.64, "brick", false },
	Concrete = { "Concrete", 10.8, "concrete", false },
	Lino = { "SmoothPlastic", 10.8, "lino", true },
	WallTile = { "CeramicTiles", 8.64, "tile", true },
	Panels = { "Plaster", 17.28, "ceiltile", false },
	Steel = { "Metal", 8.64, "steel", false },
	FloorTile = { "CeramicTiles", 8.64, "floortile", true },
}
function dress.materials()
	if not fs.isDir("maps/Materials") then fs.writeDir("maps/Materials") end
	for name, s in SURFACES do
		local v = I.new("MaterialVariant")
		v.Name, v.BaseMaterial, v.StudsPerTile = name, E.Material[s[1]], s[2]
		v.ColorMap, v.NormalMap = picture(s[3] .. "_color"), picture(s[3] .. "_normal")
		if s[4] then v.RoughnessMap = picture(s[3] .. "_rough") end
		fs.writeFile(`maps/Materials/{name}.rbxm`, roblox.serializeModel({ v }))
	end
end
local function surface(p, name, colour)
	p.Material, p.MaterialVariant = E.Material[SURFACES[name][1]], name
	if colour then p.Color = colour end
end

local WHITE = C3.new(1, 1, 1)
local CREAM, GREEN, STRIPE, SKIRT = C3.fromRGB(232, 222, 192), C3.fromRGB(118, 146, 122), C3.fromRGB(52, 68, 56), C3.fromRGB(70, 66, 58)
-- The browser game's word for a surface, and which one that is here
local WORDS = {
	paint = "Paint",
	plaster = "Plaster",
	brick = "Brick",
	concrete = "Concrete",
	wet = "Concrete",
	terrazzo = "Concrete",
	lino = "Lino",
	tile = "WallTile",
	ceiltile = "Panels",
	steel = "Steel",
	floortile = "FloorTile",
}
function dress.surfaces(m)
	for _, p in m.Walls:GetChildren() do
		local look = tostring(p:GetAttribute("Look") or "concrete"):match("^%a+")
		surface(p, WORDS[look] or "Concrete", p.Color:Lerp(WHITE, 0.45)) -- the pictures are darker than plain colour
	end
end

local function thin(name, size, cf, parent)
	local b = I.new("Part")
	b.Name, b.Anchored, b.CanCollide, b.CanTouch, b.CanQuery, b.CastShadow = name, true, false, false, false, false
	b.Size, b.CFrame, b.Parent = size, cf, parent
	return b
end
local function texture(parent, face, image, u, v, clear)
	local t = I.new("Texture")
	t.Face, t.Texture, t.StudsPerTileU, t.StudsPerTileV, t.Transparency = face, image, u, v, clear
	t.Parent = parent
	return t
end
local seed = 23
local function rnd()
	seed = (seed * 16807) % 2147483647
	return seed / 2147483647
end

-- how each kind of room is finished: lower wall up to a height, upper wall, floor, ceiling
local ROOMS = {
	prep = { low = { "Paint", GREEN }, at = 4.6, high = { "Plaster", CREAM }, floor = { "FloorTile", C3.fromRGB(214, 216, 200) }, top = { "Panels", C3.fromRGB(214, 210, 192) } },
	gunroom = {
		low = { "WallTile", C3.fromRGB(226, 232, 220) },
		at = 5.8,
		high = { "Plaster", CREAM },
		floor = { "Concrete", C3.fromRGB(186, 186, 178) },
		top = { "Concrete", C3.fromRGB(176, 176, 168) },
	},
	range = { low = { "Brick", C3.fromRGB(205, 200, 190) }, at = 99, floor = { "Concrete", C3.fromRGB(190, 188, 180) }, top = { "Concrete", C3.fromRGB(160, 160, 154) } },
}

-- One wall face: a=along, n=out of the wall. lo/hi along it, from height y0 to y1
local function panels(folder, room, style, mid, n, lo, hi, y0, y1, top)
	local long, side = hi - lo, V3.new(math.abs(n.Z), 0, math.abs(n.X))
	local function put(name, a, b, thick, out)
		if b - a < 0.05 then return nil end
		local at = mid + side * ((lo + hi) / 2) + V3.new(0, (a + b) / 2, 0) + n * (out + thick / 2)
		return thin(name, V3.new(long, b - a, thick), CF.lookAt(at, at + n), folder)
	end
	local split = math.min(style.at, y1)
	local low = put("Panel", y0, split, 0.05, 0)
	if low then surface(low, style.low[1], style.low[2]) end
	local high = style.high and put("Panel", math.max(y0, split), y1, 0.05, 0)
	if high then surface(high, style.high[1], style.high[2]) end
	for _, p in { low or false, high or false } do
		if p then p.CanQuery = true end -- bullet holes sit on the panel, not behind it
	end
	if y0 < 0.3 then
		local foot = put("Skirting", 0, 0.55, 0.13, 0)
		surface(foot, "Paint", SKIRT)
		if style.high and split < y1 then
			local line = put("Stripe", split - 0.14, split + 0.14, 0.07, 0)
			surface(line, "Paint", STRIPE)
		end
	end
	-- Dirt and darkness gather where the wall meets the floor and the ceiling. The picture is darkest in its middle, so half is hidden
	for _, k in { { y0 < 0.3, 0, 4.4, 0.25 }, { y1 > top - 0.3, top, 5, 0.35 } } do
		if k[1] then
			local s = put("Shade", k[2] - k[3] / 2, k[2] + k[3] / 2, 0.02, 0.06)
			local t = texture(s, E.NormalId.Front, picture("shade"), long * 16, k[3], k[4])
			t.OffsetStudsU = long * 8
			s.Transparency = 1
		end
	end
	-- Water runs from the ceiling, cracks lower down. All cut from one picture, four across and four down
	local function mark(u, y, w, h, column, row, clear)
		local at = mid + side * u + V3.new(0, y, 0) + n * 0.09
		local s, g, l = thin("Mark", V3.new(w, h, 0.02), CF.lookAt(at, at + n), folder), I.new("SurfaceGui"), I.new("ImageLabel")
		s.Transparency = 1
		g.Name, g.Face, g.LightInfluence, g.CanvasSize, g.MaxDistance = "Gui", E.NormalId.Front, 1, V2.new(256, 256), 120
		l.Size, l.BackgroundTransparency, l.Image, l.ImageRectOffset, l.ImageRectSize, l.ImageTransparency =
			U2.fromScale(1, 1), 1, picture("marks"), V2.new(column * 256, row * 256), V2.new(256, 256), clear
		l.Parent, g.Parent = g, s
	end
	if y1 > top - 0.3 then
		for _ = 1, math.floor(long / 9) do
			local w, h = 3 + rnd() * 3.5, 4 + rnd() * 5
			if long > w + 1 then mark(lo + w / 2 + rnd() * (long - w), top - h / 2, w, h, math.floor(rnd() * 4), 0, 0.05) end
		end
	end
	if y0 < 0.3 then
		for _ = 1, math.floor(long / 20) do
			local w = 3 + rnd() * 2
			if long > w + 1 then mark(lo + w / 2 + rnd() * (long - w), 3 + rnd() * 5, w, w, math.floor(rnd() * 4), 2, 0.1) end
		end
	end
end

-- Real tubes instead of the small cubes. mode: on, flicker, dead
local function tube(m, piece, x, y, z, mode, shadow)
	local lamp = thin("Lamp", V3.new(4.2, 0.16, 0.3), CF.new(x, y - 1.06, z), m.Lamps)
	lamp.Material, lamp.Color = E.Material.Neon, C3.fromRGB(222, 236, 222)
	piece(if mode == "dead" then "deadtube" else "tube", x, y, z, 0)
	if mode == "dead" then
		lamp:Destroy()
		return
	end
	lamp:SetAttribute("Mode", mode)
	local down, fill = I.new("SurfaceLight"), I.new("PointLight") -- what shines down, and the little that bounces back up
	down.Name, down.Face, down.Angle, down.Range, down.Brightness, down.Shadows, down.Color = "Down", E.NormalId.Bottom, 140, 36, 1.5, shadow, C3.fromRGB(222, 240, 226)
	fill.Name, fill.Range, fill.Brightness, fill.Shadows, fill.Color = "Fill", 30, 0.16, false, C3.fromRGB(206, 222, 204)
	down.Parent, fill.Parent = lamp, lamp
end

-- piece(name, x, y, z, turn) puts a real piece of furniture there
function dress.lobby(m, piece)
	local rooms, folder = m.Zones.Rooms:GetChildren(), I.new("Folder")
	folder.Name, folder.Parent = "Dressing", m
	local walls = m.Walls:GetChildren()
	for _, p in walls do
		local s, c = p.Size, p.CFrame.Position
		if p.Name ~= "Wall" then
			for _, r in rooms do
				local d = r.CFrame.Position - c
				if math.abs(d.X) < 2 and math.abs(d.Z) < 2 then
					local style = ROOMS[r:GetAttribute("Kind")]
					local look = if p.Name == "Floor" then style.floor else style.top
					surface(p, look[1], look[2])
				end
			end
			continue
		end
		surface(p, if p.Material == E.Material.Brick then "Brick" else "Plaster", if p.Material == E.Material.Brick then ROOMS.range.low[2] else CREAM)
		local thinX = s.X < s.Z
		for _, way in { -1, 1 } do
			local n = if thinX then V3.new(way, 0, 0) else V3.new(0, 0, way)
			local half = (if thinX then s.X else s.Z) / 2
			for _, r in rooms do
				local o, z = r.CFrame.Position, r.Size
				local out = (if thinX then c.X - o.X else c.Z - o.Z) + way * 1.5
				if math.abs(out) > (if thinX then z.X else z.Z) / 2 then continue end
				local mid, wide, a, b = if thinX then o.Z else o.X, (if thinX then z.Z else z.X) / 2 - 0.54, if thinX then c.Z else c.X, (if thinX then s.Z else s.X) / 2
				local lo, hi = math.max(a - b, mid - wide), math.min(a + b, mid + wide)
				if hi - lo < 1 then continue end
				local face = if thinX then V3.new(c.X + way * half, 0, 0) else V3.new(0, 0, c.Z + way * half)
				panels(folder, r, ROOMS[r:GetAttribute("Kind")], face, n, lo, hi, math.max(0, c.Y - s.Y / 2), math.min(z.Y, c.Y + s.Y / 2), z.Y)
			end
		end
	end

	for _, s in m.Signs:GetDescendants() do -- old enamel, not bright plastic
		if s.ClassName == "Part" then
			surface(s, "Paint", C3.fromRGB(64, 84, 70))
		elseif s.ClassName == "TextLabel" then
			s.TextColor3 = C3.fromRGB(226, 220, 196)
		end
	end
	for _, l in m.Lamps:GetChildren() do
		l:Destroy()
	end
	local HALL, LOW = 15.12, 12.24 -- ceiling heights
	tube(m, piece, -24.6, HALL, -10.8, "on", true)
	tube(m, piece, -24.6, HALL, 14.4, "flicker", false)
	tube(m, piece, 1.8, HALL, -10.8, "on", true)
	tube(m, piece, 1.8, HALL, 14.4, "dead", false)
	tube(m, piece, 28.2, HALL, -10.8, "on", true)
	tube(m, piece, 28.2, HALL, 14.4, "on", true)
	tube(m, piece, 51, LOW, 8, "on", true)
	tube(m, piece, 67, LOW, 16, "on", true)
	tube(m, piece, 95.4, LOW, 12.6, "on", true)
	tube(m, piece, 95.4, LOW, -16, "flicker", false)
	tube(m, piece, 95.4, LOW, -47, "on", true)

	-- What the hospital left behind
	for i = 0, 9 do
		piece("pipes", -33 + i * 7.2, HALL, -22.86, 0)
	end
	for i = 0, 10 do
		piece("pipes", 77.94, LOW, -51 + i * 7.2, math.pi / 2)
	end
	for _, p in
		{
			{ "bed", -13.8, 22.6, math.pi, true },
			{ "bedside", -16.9, 25.4, math.pi, true },
			{ "ivstand", -11, 24.6, 0.7 },
			{ "curtain", -18.6, 22.7, math.pi / 2 },
			{ "curtain", -8.9, 22.7, math.pi / 2 },
			{ "trolley", -5.6, 25.2, math.pi, true },
			{ "gurney", 20, -21.2, math.pi / 2 + 0.06, true },
			{ "wheelchair", -21.5, -19, 0.7, true },
			{ "wheelchair", 33, 21.3, 3.9, true },
			{ "extinguisher", 15, 26.4, math.pi },
			{ "tiles", 11.5, 8.8, 0.5 },
			{ "tiles", -29.5, -2.6, 2.2 },
			{ "rubble", 14.4, 10.4, 1.1 },
			{ "toppled", -25, 7.6, 2.4, true },
			{ "cables", 8, 11.6, 1.9 },
			{ "papers", 30, -4, 0.4 },
			{ "papers", -19, 18.4, 1.2 },
			{ "papers", 60, 20, 2.1 },
			{ "tiles", 104, -30, 0.9 },
			{ "papers", 86, -24, 0.3 },
		}
	do
		piece(p[1], p[2], 0.02, p[3], p[4], p[5])
	end
	piece("clock", 1.8, 11.3, -22.72, 0)
	-- Where those ceiling tiles came down from
	for _, h in { { 11.9, 8.6 }, { 14.06, 8.6 }, { 11.9, 10.76 }, { -29.4, -2.4 }, { -31.56, -2.4 }, { 20.5, -2.2 } } do
		local b = thin("Hole", V3.new(2.1, 0.02, 2.1), CF.new(h[1], HALL - 0.02, h[2]), folder)
		b.Material, b.Color = E.Material.SmoothPlastic, C3.fromRGB(6, 6, 6)
	end
	-- A soft shadow under everything that stands on the floor
	for _, d in m.Furniture:GetChildren() do
		local s, c = d.Size, d.CFrame
		if s.Y > 1.2 and c.Y - s.Y / 2 < 0.4 and math.min(s.X, s.Z) > 0.9 and s.Y < 9 then
			local _, turn = c:ToEulerAnglesYXZ()
			local b = thin("Under", V3.new(s.X * 1.3 + 0.5, 0.02, s.Z * 1.3 + 0.5), CF.new(c.X, 0.06, c.Z) * CF.Angles(0, turn, 0), folder)
			local t = I.new("Decal")
			t.Face, t.Texture, t.Transparency, t.Parent = E.NormalId.Top, picture("shade"), 0.15, b
			b.Transparency = 1
		end
	end
end

-- Hospital doors. Locked ones carry their card's colour
local LOCK = { green = C3.fromRGB(79, 163, 90), yellow = C3.fromRGB(210, 173, 60), blue = C3.fromRGB(74, 127, 196), red = C3.fromRGB(192, 70, 58), black = C3.fromRGB(30, 30, 34) }
function dress.door(d, lock)
	surface(d, "Paint", if lock == "" then C3.fromRGB(150, 158, 146) else C3.fromRGB(120, 126, 122))
	local way = I.new("PathfindingModifier") -- the monster goes through doors, it just takes a moment
	way.Label, way.PassThrough, way.Parent = if lock == "" then "Shut" else "Locked", true, d
	d.CanCollide, d.CanQuery, d.CastShadow = true, true, true
	if lock == "" then return end
	local wide = d.Size.X > d.Size.Z
	for _, side in { E.NormalId.Front, E.NormalId.Back, E.NormalId.Left, E.NormalId.Right } do
		local flat = side == E.NormalId.Front or side == E.NormalId.Back
		if flat ~= wide then continue end
		local g, f = I.new("SurfaceGui"), I.new("Frame")
		g.Name, g.Face, g.LightInfluence, g.SizingMode, g.PixelsPerStud, g.MaxDistance = "Band", side, 0.55, E.SurfaceGuiSizingMode.PixelsPerStud, 20, 140
		f.Size, f.Position, f.BackgroundColor3, f.BorderSizePixel = U2.new(1, 0, 0, 16), U2.new(0, 0, 0.42, 0), LOCK[lock], 0
		f.Parent, g.Parent = g, d
	end
end

-- The browser game's colour for each part of the hospital, faded
local HUES = {
	teal = C3.fromRGB(112, 140, 136),
	yellow = C3.fromRGB(164, 150, 108),
	blue = C3.fromRGB(112, 128, 146),
	red = C3.fromRGB(146, 100, 90),
	pink = C3.fromRGB(164, 128, 126),
	violet = C3.fromRGB(126, 116, 138),
	green = C3.fromRGB(118, 146, 122),
	grey = C3.fromRGB(134, 138, 130),
	brown = C3.fromRGB(136, 118, 96),
	cream = C3.fromRGB(206, 200, 178),
}
function dress.hospital(m)
	local folder = I.new("Folder")
	folder.Name, folder.Parent = "Dressing", m
	local function parse(s)
		local word, hue = s:match("^(%a+):?(%a*)")
		return WORDS[word] or "Concrete", HUES[hue] or HUES.grey
	end
	for _, p in m.Walls:GetChildren() do
		local look = tostring(p:GetAttribute("Look") or "concrete")
		local a, b = look:match("^([^|]+)|?(.*)$")
		local name, hue = parse(a)
		if b == "" then -- floors and ceilings
			surface(p, name, if name == "Lino" then hue:Lerp(WHITE, 0.35) else C3.fromRGB(196, 196, 186))
			continue
		end
		local other, tint = parse(b)
		local function full(n) return if n == "Plaster" then CREAM elseif n == "WallTile" then C3.fromRGB(226, 232, 220) else C3.fromRGB(190, 186, 176) end
		surface(p, name, full(name))
		local s, c = p.Size, p.CFrame.Position
		local thinX = s.X < s.Z
		local long = if thinX then s.Z else s.X
		if long < 1.4 or s.Y < 6 then continue end
		for _, way in { -1, 1 } do -- the second look is for the side facing +
			local n = if thinX then V3.new(way, 0, 0) else V3.new(0, 0, way)
			local half = (if thinX then s.X else s.Z) / 2
			local kind, paint = if way > 0 then other else name, if way > 0 then tint else hue
			if kind ~= name then
				local at = c + n * (half + 0.02)
				surface(thin("Side", V3.new(long, s.Y, 0.04), CF.lookAt(at, at + n), folder), kind, full(kind))
			end
			if kind ~= "Plaster" then continue end
			local at = V3.new(c.X, c.Y - s.Y / 2 + 2.3, c.Z) + n * (half + 0.05)
			local low = thin("Panel", V3.new(long, 4.6, 0.06), CF.lookAt(at, at + n), folder)
			surface(low, "Paint", paint)
			low.CanQuery = true
			if long > 6 and rnd() < 0.2 then
				local w = 3 + rnd() * 3
				local u = (rnd() - 0.5) * (long - w)
				local q = V3.new(c.X, c.Y - s.Y / 2 + 8.6, c.Z) + n * (half + 0.07) + V3.new(if thinX then 0 else u, 0, if thinX then u else 0)
				local k, g, l = thin("Mark", V3.new(w, 5, 0.02), CF.lookAt(q, q + n), folder), I.new("SurfaceGui"), I.new("ImageLabel")
				k.Transparency = 1
				g.Name, g.Face, g.LightInfluence, g.CanvasSize, g.MaxDistance = "Gui", E.NormalId.Front, 1, V2.new(256, 256), 70
				l.Size, l.BackgroundTransparency, l.Image, l.ImageRectOffset, l.ImageRectSize, l.ImageTransparency =
					U2.fromScale(1, 1), 1, picture("marks"), V2.new(math.floor(rnd() * 4) * 256, 0), V2.new(256, 256), 0.05
				l.Parent, g.Parent = g, k
			end
		end
	end
	-- Tubes that shine down, so a lamp doesn't light the floor above it
	for _, lamp in m.Lamps:GetChildren() do
		local power = lamp:GetAttribute("Power") or 1
		for _, l in lamp:GetChildren() do
			l:Destroy()
		end
		local warm = lamp:GetAttribute("Kind") == "warm"
		local d = I.new("SurfaceLight")
		d.Name, d.Face, d.Angle, d.Range, d.Brightness, d.Shadows = "Down", E.NormalId.Bottom, 150, 20, 0.85 * math.min(1.6, power), false
		d.Color = if warm then C3.fromRGB(255, 214, 160) else C3.fromRGB(206, 226, 232)
		d.Parent = lamp
		lamp.CastShadow = false
		lamp:SetAttribute("Mode", if rnd() < 0.14 then "flicker" else "on")
	end
	for _, s in m.Signs:GetDescendants() do
		if s.ClassName == "Part" then
			surface(s, "Paint", s.Color:Lerp(C3.fromRGB(70, 84, 74), 0.6))
		elseif s.ClassName == "SurfaceGui" then
			s.MaxDistance = 90
		end
	end
	for _, g in m.Gates:GetChildren() do
		surface(g, "Steel", C3.fromRGB(190, 180, 160))
	end
end
return dress
