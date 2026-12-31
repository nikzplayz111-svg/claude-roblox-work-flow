--!strict
--[[
	Pictures as real blocks in the 3D world: every pixel of a sprite becomes a little cube with depth, so
	light falls on it and the camera can move around it. Used by the fights (Board, Puppet), the cases and the
	start screen.
		Blocks.figure(key, grid, px, deep?)   a sprite as blocks; move it with root.CFrame
		Blocks.words(text, px, color, glow?)  a line of block letters
		Blocks.stage(o)                       the ground, the scenery and the sky of a land
		Blocks.light(tint?)                   light and glow for as long as the 3D world shows
	All of it is measured from Blocks.BASE: x to the right, y up, z towards whoever looks.
	Same picture as SpriteArt draws, never new art.
]]
local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")
local SpriteArt = require(RS.UIAssets.SpriteArt)
local Theme = require(script.Parent.Theme)

local Blocks = {}
local WHITE = Color3.new(1, 1, 1)
Blocks.BASE = CFrame.new(0, 3000, 0) * CFrame.Angles(0, math.pi, 0)
local AWAY = CFrame.new(0, -4000, 0)
Blocks.AWAY = AWAY

local function rgb(c: number): Color3
	return Color3.fromRGB(bit32.rshift(c, 16), bit32.band(bit32.rshift(c, 8), 255), bit32.band(c, 255))
end

local function part(size: Vector3, color: Color3, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.Color = size, color
	p.Parent = parent
	return p
end
Blocks.part = part

local EDGE = 0x1A1124 -- the outline of letters; paint leaves it alone

-- sprites --------------------------------------------------------------------------------
--[[ Boxes that make up a grid: { x, y, w, h, colour, layer }. Big colours come first and run on under the
	details, which stick out a little. That takes a third fewer boxes and gives the picture some relief. ]]
local function boxes(grid: any): { { number } }
	local w, h, px = grid.w, grid.h, grid.px
	local count: { [number]: number } = {}
	local order: { number } = {}
	for _, c in px do
		if c >= 0 then
			if not count[c] then
				count[c] = 0
				table.insert(order, c)
			end
			count[c] += 1
		end
	end
	table.sort(order, function(a, b)
		if count[a] ~= count[b] then
			return count[a] > count[b]
		end
		return a < b
	end)
	local rank: { [number]: number } = {}
	for i, c in order do
		rank[c] = i
	end
	local out = {}
	for layer, c in order do
		local done: { [number]: boolean } = {}
		local function open(j: number): boolean
			local q = px[j]
			return q == c or q >= 0 and rank[q] > layer
		end
		for y = 0, h - 1 do
			for x = 0, w - 1 do
				local i = y * w + x + 1
				if px[i] == c and not done[i] then
					local rw, k = 1, 1
					while x + k < w and open(i + k) do
						if px[i + k] == c and not done[i + k] then
							rw = k + 1
						end
						k += 1
					end
					local rh = 1
					k = 1
					while y + k < h do
						local ok, own = true, false
						for a = 0, rw - 1 do
							local j = i + k * w + a
							if not open(j) then
								ok = false
								break
							end
							own = own or px[j] == c and not done[j]
						end
						if not ok then
							break
						end
						if own then
							rh = k + 1
						end
						k += 1
					end
					for a = 0, rh - 1 do
						for b = 0, rw - 1 do
							done[i + a * w + b] = true
						end
					end
					table.insert(out, { x, y, rw, rh, c, layer })
				end
			end
		end
	end
	return out
end

local templates: { [string]: Part } = {}
local made = 0

--[[ px: studs of one pixel. deep: how many pixels thick. The middle of the picture is the root, which is
	anchored; the boxes hang on it with welds, so one CFrame moves them all. ]]
function Blocks.figure(key: string, grid: any, px: number, deep: number?, flip: boolean?): Part
	local id = key .. "|" .. math.floor(px * 1000) .. "|" .. (deep or 4) .. (flip and "<" or "")
	local known = templates[id]
	if not known then
		if made > 400 then -- a long evening of fights: start again
			for _, t in templates do
				t:Destroy()
			end
			templates, made = {}, 0
		end
		known = part(Vector3.new(0.05, 0.05, 0.05), WHITE)
		known.Name, known.Transparency, known.CastShadow = "Figure", 1, false
		local w, h, thick = grid.w, grid.h, deep or 4
		for _, b in boxes(grid) do
			local x = flip and w - b[1] - b[3] or b[1]
			local p = part(Vector3.new(b[3] * px, b[4] * px, (thick + b[6] * 0.07) * px), rgb(b[5]), known)
			p.Anchored, p.Massless = false, true
			p.Name = b[5] == EDGE and "Edge" or "Part"
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = known, p
			weld.C0 = CFrame.new((x + b[3] / 2 - w / 2) * px, (h / 2 - b[2] - b[4] / 2) * px, 0)
			weld.Parent = p
		end
		templates[id] = known
		made += 1
	end
	local copy = known:Clone()
	copy.CFrame = AWAY
	return copy
end

function Blocks.hero(look: string, variation: string?, evo: number?, px: number, mode: string?, deep: number?, flip: boolean?): Part
	return Blocks.figure(look .. "|" .. (variation or "Normal") .. "|" .. (evo or 0) .. "|" .. (mode or ""), SpriteArt.character(look, variation, evo, mode), px, deep, flip)
end

-- One colour, for a flash or a shape of light.
function Blocks.paint(root: Part, color: Color3, glow: boolean?)
	for _, p in root:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "Edge" then
			p.Color = color
			p.Material = glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
		end
	end
end

-- letters --------------------------------------------------------------------------------
-- Seven rows of five, one character each: 0-9 A-V are 0 to 31, the bits of a row.
local FONT = {
	A = "EHHVHHH", B = "UHHUHHU", C = "EHGGGHE", D = "UHHHHHU", E = "VGGUGGV", F = "VGGUGGG", G = "EHGNHHE", H = "HHHVHHH", I = "E44444E", J = "72222IC",
	K = "HIKOKIH", L = "GGGGGGV", M = "HRLLHHH", N = "HHPLJHH", O = "EHHHHHE", P = "UHHUGGG", Q = "EHHHLID", R = "UHHUKIH", S = "FGGE11U", T = "V444444",
	U = "HHHHHHE", V = "HHHHHA4", W = "HHHLLLA", X = "HHA4AHH", Y = "HHA4444", Z = "V1248GV",
	["0"] = "EHJLPHE", ["1"] = "4C4444E", ["2"] = "EH1248V", ["3"] = "V2421HE", ["4"] = "26AIV22", ["5"] = "VGU11HE", ["6"] = "68GUHHE", ["7"] = "V124888", ["8"] = "EHHEHHE", ["9"] = "EHHF12C",
	["!"] = "4444404", ["?"] = "EH12404", ["."] = "00000CC", [","] = "0000C48", ["'"] = "C480000", ["-"] = "000V000", ["&"] = "CIK8LID", [":"] = "0CC0CC0", ["/"] = "01248G0", ["+"] = "044V440",
} :: { [string]: string }
local letters: { [string]: any } = {}
-- Three times as fine as the font and one step fatter, so the strokes look cut from thick board, with a dark
-- outline like every sprite has.
local function letter(ch: string): any
	local known = letters[ch]
	if known then
		return known
	end
	local rows = FONT[ch]
	local g = { w = 18, h = 24, px = table.create(432, -1) }
	for y = 0, 6 do
		local bits = tonumber(rows:sub(y + 1, y + 1), 32) :: number
		for x = 0, 4 do
			if bit32.band(bits, bit32.lshift(1, 4 - x)) > 0 then
				for dy = -1, 4 do
					for dx = -1, 4 do
						local i = (y * 3 + dy + 1) * 18 + x * 3 + dx + 2
						if dy >= 0 and dy < 4 and dx >= 0 and dx < 4 then
							g.px[i] = 0xFFFFFF
						elseif g.px[i] < 0 then
							g.px[i] = EDGE
						end
					end
				end
			end
		end
	end
	letters[ch] = g
	return g
end

-- Block letters in a row. roots can also be moved one by one, each sits at offsets[i] from the middle of the
-- line. px: studs of a third of a font pixel; a letter is 24 px high and 20 wide.
function Blocks.words(text: string, px: number, color: Color3, glow: boolean?, parent: Instance?): any
	text = text:upper()
	local roots: { Part }, offsets: { number } = {}, {}
	local x = 0
	for i = 1, #text do
		local ch = text:sub(i, i)
		if FONT[ch] then
			local root = Blocks.figure("letter" .. ch, letter(ch), px, 6)
			Blocks.paint(root, color, glow)
			root.Parent = parent
			table.insert(roots, root)
			table.insert(offsets, x + 9)
			x += 20
		else
			x += 10
		end
	end
	local wide = math.max(x - 2, 1)
	for i, at in offsets do
		offsets[i] = (at - wide / 2) * px
	end
	local self = { roots = roots, offsets = offsets, w = wide * px, h = 24 * px }
	function self.place(cf: CFrame)
		for i, root in roots do
			root.CFrame = cf * CFrame.new(offsets[i], 0, 0)
		end
	end
	function self.destroy()
		for _, root in roots do
			root:Destroy()
		end
	end
	return self
end

-- Letters fall in one after the other and bounce; t: seconds since the start.
function Blocks.pose(w: any, t: number, middle: CFrame)
	for n, root in w.roots do
		local since = t - (n - 1) * 0.035
		local k = math.clamp(since / 0.2, 0, 1)
		local after = since - 0.2
		local drop = (1 - k * k) * 14 + (after > 0 and math.abs(math.sin(after * 16)) * math.exp(-after * 9) * 1.1 or 0)
		root.CFrame = middle * CFrame.Angles(0, math.sin(t * 1.8) * 0.16, 0) * CFrame.new(w.offsets[n], drop, 0) * CFrame.Angles((1 - k) * 1.4, 0, (1 - k) * (n % 2 == 0 and 0.5 or -0.5))
	end
end

-- The single dots of a word: { w, h, { x, y }, ... }, seven rows high.
function Blocks.dots(text: string): any
	local out: any = { h = 7 }
	local x = 0
	for i = 1, #text do
		local rows = FONT[text:sub(i, i)]
		if rows then
			for y = 0, 6 do
				local bits = tonumber(rows:sub(y + 1, y + 1), 32) :: number
				for c = 0, 4 do
					if bit32.band(bits, bit32.lshift(1, 4 - c)) > 0 then
						table.insert(out, { x = x + c, y = y })
					end
				end
			end
			x += 6
		else
			x += 3
		end
	end
	out.w = math.max(x - 1, 1)
	return out
end

-- light -----------------------------------------------------------------------------------
--[[ Sprites keep their own colours: from the front they are lit to about full, tops brighter, sides darker.
	Returns a function that puts everything back. ]]
local lit = 0
local before: any = nil
function Blocks.light(tint: Color3?): () -> ()
	for _, o in Lighting:GetChildren() do
		if o:IsA("PostEffect") and o.Name ~= "Plain" and o.Name ~= "BlockGlow" then
			o.Enabled = false
		elseif o:IsA("Atmosphere") then
			o:Destroy()
		end
	end
	if not Lighting:FindFirstChild("Plain") then
		local grade = Instance.new("ColorGradingEffect")
		grade.Name = "Plain"
		grade.TonemapperPreset = Enum.TonemapperPreset.Retro
		grade.Parent = Lighting
	end
	local glow = Lighting:FindFirstChild("BlockGlow") :: BloomEffect?
	if not glow then
		glow = Instance.new("BloomEffect")
		assert(glow)
		glow.Name = "BlockGlow"
		glow.Intensity, glow.Size, glow.Threshold = 0.6, 30, 0.95
		glow.Parent = Lighting
	end
	assert(glow)
	local L = Lighting :: any
	if lit == 0 then
		before = {}
		for _, k in { "Ambient", "OutdoorAmbient", "Brightness", "ClockTime", "GeographicLatitude", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ShadowSoftness", "GlobalShadows" } do
			before[k] = L[k]
		end
	end
	lit += 1
	glow.Enabled = true
	local shade = Color3.fromRGB(150, 142, 165):Lerp(tint or Color3.fromRGB(150, 142, 165), 0.25)
	L.Ambient, L.OutdoorAmbient = shade, shade
	L.Brightness, L.ClockTime, L.GeographicLatitude = 2.4, 10, -10 -- the sun is behind whoever looks, up to the left
	L.EnvironmentDiffuseScale, L.EnvironmentSpecularScale, L.ShadowSoftness = 0, 0, 0.3
	local over = false
	return function()
		if over then
			return
		end
		over = true
		lit -= 1
		if lit == 0 then
			(glow :: BloomEffect).Enabled = false
			for k, v in before do
				L[k] = v
			end
		end
	end
end

-- a place ---------------------------------------------------------------------------------
local WEATHER: { [string]: any } = {
	leaves = { n = 16, s = 0.3, vx = -1.6, vy = -1.3, sway = 1, color = 0x8FD14F },
	dust = { n = 18, s = 0.16, vx = 2, vy = 0.2, sway = 0.4, color = 0xF5E3BC },
	fog = { n = 14, s = 0.22, vx = 0.7, vy = 0.3, sway = 0.7, color = 0xBFE0FF, glow = true },
	snow = { n = 30, s = 0.18, vx = -0.7, vy = -2, sway = 0.7, color = 0xFFFFFF },
	embers = { n = 22, s = 0.18, vx = 0.5, vy = 2, sway = 0.6, color = 0xFF8A2A, glow = true },
	rain = { n = 26, s = 0.07, tall = 0.9, vx = -2, vy = -17, sway = 0, color = 0x9FD8FF },
	clouds = { n = 12, s = 0.3, vx = -0.9, vy = 0, sway = 0.3, color = 0xFFFFFF },
	bubbles = { n = 20, s = 0.24, vx = 0.2, vy = 1.5, sway = 0.6, color = 0xBFEFFF },
	stars = { n = 26, s = 0.16, vx = -0.3, vy = 0, sway = 0.1, color = 0xFFFFFF, glow = true },
}

--[[ o: parent, w, h (studs of the picture at the depth of the figures), far (how far the camera is away from it),
	dungeon, line (height of the end of the ground, share from the top), plain (fewer pieces), gap, check (a clear
	checkerboard). Without dungeon.scenery nothing stands at the far end.
	It is a set built for one point of view: the farther something is, the closer it is pulled and the
	smaller it is made. From the front it looks deep, and still what stands on it does not slide when the camera moves.
	Returns { step(dt), wave(x, y, color, reach, high), burst(x, y, colors, n, power, size?, glow?, z?), tint(color) }; x and y in
	studs from the middle. ]]
function Blocks.stage(o: any): any
	local hex = Theme.hex
	local pal = o.dungeon.palette
	local w, h, far = o.w, o.h, o.far
	local gap = o.gap or 2.2
	local folder = Instance.new("Folder")
	folder.Name = "Stage"
	local rng = Random.new((o.dungeon.seed or o.dungeon.i or 1) * 77)
	local TILT = math.rad(o.tilt or 25)
	local tile = 3.1
	local function squeeze(cf: CFrame): (CFrame, number)
		local deep = -cf.Z
		local k = (far + gap + deep * (deep > 0 and 0.22 or 1)) / (far + deep)
		local at = Vector3.new(cf.X * k, cf.Y * k, far - (far + deep) * k)
		return Blocks.BASE * CFrame.new(at) * cf.Rotation, k
	end
	-- the ground starts below the picture and ends at the line
	local low = -h / 2
	local goal = h / 2 - h * (o.line or 0.42)
	local s, c = math.sin(TILT), math.cos(TILT)
	local long = far * (goal - low) / (s * far - goal * c)
	local slope = CFrame.new(0, low, 0) * CFrame.Angles(TILT, 0, 0)
	local rows = math.ceil(long / tile)

	local top, bottom = hex(pal[1]), hex(pal[2]):Lerp(hex(pal[5]), 0.34)
	local earth, accent = hex(pal[4]), hex(pal[5])
	local bright = earth.R * 0.3 + earth.G * 0.59 + earth.B * 0.11
	if bright > 0.6 then -- sand and marble lie in full sun: a shade darker, or they turn white
		earth = Color3.new(earth.R * 0.6 / bright, earth.G * 0.6 / bright, earth.B * 0.6 / bright)
	end
	local tiles: { any } = {}
	for j = -4, rows do
		local half = math.ceil((w / 2 * (far + math.max(j, 0) * tile * c) / far + 14) / tile)
		for i = -half, half do
			local up = rng:NextNumber(-0.22, 0.22) + (j == rows and rng:NextNumber(0, 0.8) or 0)
			local tone = earth
			local roll = rng:NextNumber()
			if roll < 0.07 then
				tone = earth:Lerp(accent, 0.35)
			elseif (i + j) % 2 == 0 then
				tone = earth:Lerp(Color3.new(), (o.check and 0.24 or 0.1) + roll * 0.08)
			else
				tone = earth:Lerp(WHITE, roll * 0.09)
			end
			local at, k = squeeze(slope * CFrame.new(i * tile, up - 1.2, -(j - 0.5) * tile))
			local p = part(Vector3.new(tile * 0.985, 2.4, tile * 1.03) * k, tone, nil)
			p.CFrame = at
			-- where it is seen on the picture, to find the ones under a blow
			local seen = slope * Vector3.new(i * tile, 0, -(j - 0.5) * tile)
			local z = far / (far - seen.Z)
			table.insert(tiles, { p = p, home = at, up = at.UpVector * k, x = seen.X * z, y = seen.Y * z, k = z, base = tone, color = tone, h = 0, v = 0, on = false, heat = 0, glow = tone })
			p.Parent = folder
		end
	end

	-- the sky, in bands
	local wall = part(Vector3.new(w * 4.4, h * 3.4, 0.2), top, folder)
	wall.Name, wall.CastShadow = "Sky", false
	wall.CFrame = Blocks.BASE * CFrame.new(0, 0, -far * 0.62)
	local sky = Instance.new("SurfaceGui")
	sky.Face, sky.LightInfluence, sky.SizingMode, sky.CanvasSize, sky.MaxDistance = Enum.NormalId.Back, 0, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(200, 200), 4000
	local BANDS = 11
	local bands: { any } = {}
	for i = 1, BANDS do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = top:Lerp(bottom, ((i - 1) / (BANDS - 1)) ^ 1.3)
		f.Position, f.Size = UDim2.fromOffset(0, i == 1 and 0 or 34 + (i - 1) * 6.4), UDim2.fromOffset(200, i == 1 and 42 or i == BANDS and 120 or 8)
		f.Parent = sky
		bands[i] = { f = f, base = f.BackgroundColor3, share = 0.12 + 0.3 * (i - 1) / (BANDS - 1) }
	end
	sky.Parent = wall

	-- what grows or stands at the far end
	local function row(size: number, z: number, step: number, c1: any, c2: any, deep: number, each: (number) -> number)
		local half = w / 2 * (far - z) / far + size
		local x = -half + rng:NextNumber(0, step)
		while x < half do
			local tall = size * rng:NextNumber(0.8, 1.2)
			local flip = rng:NextInteger(0, 1) == 1
			local grid = SpriteArt.scene(o.dungeon.scenery, c1, c2, false)
			local at, k = squeeze(slope * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(each(x)), 0))
			local px = tall / grid.h * k
			px = math.floor(px * 50 + 0.5) / 50
			local fig = Blocks.figure("scene" .. o.dungeon.scenery .. c1 .. c2, grid, px, deep, flip)
			fig.CFrame = at * CFrame.new(0, (grid.h / 2 - 1) * px, 0)
			fig.Parent = folder
			x += step * rng:NextNumber(0.75, 1.3)
		end
	end
	local reach = -(rows + 0.6) * tile
	if o.dungeon.scenery and not o.plain then
		local dim = SpriteArt.mix(pal[2], pal[3], 0.35)
		row(h * 0.56, reach - 14, h * 0.42, dim, dim, 3, function()
			return 0
		end)
	end
	if o.dungeon.scenery then
		row(h * 0.47, reach - 1, h * 0.74, pal[3], pal[5], 5, function(x)
			return -math.sign(x) * rng:NextNumber(0, 16)
		end)
	end

	-- weather
	local style = not o.plain and o.dungeon.weather and WEATHER[o.dungeon.weather] or nil
	local bits: { any } = {}
	if style then
		for i = 1, style.n do
			local size = style.s * rng:NextNumber(0.7, 1.5)
			local p = part(Vector3.new(size, style.tall or size, size), hex(style.color), nil)
			p.CastShadow = false
			if style.glow then
				p.Material = Enum.Material.Neon
			end
			bits[i] = { p = p, x = rng:NextNumber(-0.6, 0.6) * w, y = rng:NextNumber(-0.5, 0.5) * h, z = -rng:NextNumber(2.5, 9), a = rng:NextNumber(0, 6), k = rng:NextNumber(0.6, 1.3) }
			p.Parent = folder
		end
	end

	-- loose blocks that fly
	local cubes: { any } = {}
	local nextCube = 0
	local MAX = o.plain and 40 or 130

	folder.Parent = o.parent or workspace
	local self: any = { folder = folder, tiles = tiles, tilt = TILT }
	local time = 0
	local movers: { BasePart }, spots: { CFrame } = {}, {}
	local waves: { any } = {}

	-- The ground jumps in a ring that runs outwards, lit up in a colour.
	function self.wave(x: number, y: number, color: Color3, reachBy: number, high: number)
		if #waves < 5 then
			table.insert(waves, { x = x, y = y, color = color, r = 0, reach = reachBy, high = high, hit = {} })
		end
	end
	function self.burst(x: number, y: number, colors: { Color3 }, n: number, power: number, size: number?, glow: boolean?, z: number?)
		for _ = 1, o.plain and math.ceil(n / 3) or n do
			nextCube = nextCube % MAX + 1
			local q = cubes[nextCube]
			if not q then
				q = { p = part(Vector3.new(0.3, 0.3, 0.3), WHITE, folder) }
				q.p.CastShadow = false
				cubes[nextCube] = q
			end
			local a, e = math.random() * math.pi * 2, math.random()
			local v = power * (0.35 + 0.65 * math.random())
			local d = (size or 0.3) * (0.6 + math.random() * 0.8)
			q.p.Size = Vector3.new(d, d, d)
			q.p.Color = colors[math.random(#colors)]
			q.p.Material = glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
			q.x, q.y, q.z = x, y, z or -0.3
			q.vx, q.vy, q.vz = math.cos(a) * v, math.abs(math.sin(a)) * v * 1.1 + power * 0.25, (e - 0.35) * v * 0.7
			q.ax, q.ay = math.random() * 9 - 4.5, math.random() * 9 - 4.5
			q.floor, q.t, q.life = y - 1.6 - e * 1.2, 0, 0.9 + math.random() * 0.7
			q.d = d
		end
	end

	-- Another light: the sky turns at once, the ground tile by tile as waves run over it.
	local fade = 1
	function self.tint(color: Color3)
		color = color:Lerp(Color3.fromRGB(38, 16, 84), 0.4) -- deep, so that words stay easy to read on it
		for _, b in bands do
			b.from, b.to = b.f.BackgroundColor3, b.base:Lerp(color, b.share)
		end
		fade = 0
		for _, t in tiles do
			t.color = t.base:Lerp(color, 0.3)
		end
	end

	function self.step(dt: number)
		time += dt
		if fade < 1 then
			fade = math.min(fade + dt * 3, 1)
			for _, b in bands do
				b.f.BackgroundColor3 = b.from:Lerp(b.to, fade)
			end
		end
		table.clear(movers)
		table.clear(spots)
		for i = #waves, 1, -1 do
			local v = waves[i]
			v.r += dt * 26
			for n, t in tiles do
				if not v.hit[n] then
					local dx, dy = t.x - v.x, (t.y - v.y) * 2.2
					local d = math.sqrt(dx * dx + dy * dy)
					if d < v.r then
						v.hit[n] = true
						if d < v.reach then
							local k = 1 - d / v.reach
							t.v += v.high * k * 9
							t.heat, t.glow, t.on = math.max(t.heat, 0.35 + 0.65 * k), v.color, true
						end
					end
				end
			end
			if v.r > v.reach then
				table.remove(waves, i)
			end
		end
		for _, t in tiles do
			if t.on then
				t.v += (-t.h * 150 - t.v * 11) * dt
				t.h += t.v * dt
				t.heat = math.max(t.heat - dt * 1.7, 0)
				t.p.Color = t.color:Lerp(t.glow, t.heat)
				if t.heat == 0 and math.abs(t.h) < 0.01 and math.abs(t.v) < 0.1 then
					t.on, t.h, t.v = false, 0, 0
				end
				table.insert(movers, t.p)
				table.insert(spots, t.home + t.up * t.h)
			end
		end
		for _, b in bits do
			b.x += style.vx * b.k * dt
			b.y += style.vy * b.k * dt
			if b.x < -w * 0.62 then
				b.x = w * 0.62
			elseif b.x > w * 0.62 then
				b.x = -w * 0.62
			end
			if b.y < -h * 0.5 then
				b.y = h * 0.55
			elseif b.y > h * 0.55 then
				b.y = -h * 0.5
			end
			table.insert(movers, b.p)
			table.insert(spots, Blocks.BASE * CFrame.new(b.x + math.sin(time * 1.5 + b.a) * style.sway, b.y, b.z) * CFrame.Angles(style.tall and 0 or time * b.k + b.a, style.tall and 0 or time * 0.7 + b.a, 0))
		end
		for _, q in cubes do
			if q.t then
				q.t += dt
				if q.t > q.life then
					q.t = nil
					table.insert(movers, q.p)
					table.insert(spots, AWAY)
				else
					q.vy -= 34 * dt
					q.x += q.vx * dt
					q.y += q.vy * dt
					q.z += q.vz * dt
					if q.y < q.floor and q.vy < 0 then
						q.y, q.vy, q.vx, q.vz, q.ax, q.ay = q.floor, -q.vy * 0.42, q.vx * 0.6, q.vz * 0.6, q.ax * 0.5, q.ay * 0.5
					end
					local left = q.life - q.t
					if left < 0.2 then
						local d = q.d * math.max(left / 0.2, 0.2)
						q.p.Size = Vector3.new(d, d, d)
					end
					table.insert(movers, q.p)
					table.insert(spots, Blocks.BASE * CFrame.new(q.x, q.y, q.z) * CFrame.Angles(q.ax * q.t * 1.6, q.ay * q.t * 1.6, 0))
				end
			end
		end
		if #movers > 0 then
			workspace:BulkMoveTo(movers, spots, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	function self.destroy()
		folder:Destroy()
	end
	self.step(0)
	return self
end

return Blocks
