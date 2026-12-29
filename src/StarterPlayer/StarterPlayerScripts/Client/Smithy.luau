--!strict
--[[
	Draws the smithy: brick wall, furnace, anvil, water tub, tools on the wall. The forge and the
	crafting screen share it. Everything is made of blocks; u is the size of one block in pixels,
	x and y are the top left corner.
]]
local Client = script.Parent
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local hex = Theme.hex

local Smithy = {}

local INK = 0x0F0D12
local IRON, IRON_LIGHT = 0x4A4854, 0x74717F
local WOOD, WOOD_DARK, WOOD_LIGHT = 0x6E4A30, 0x4E3322, 0x9A6E48

type Box = (x: number, y: number, w: number, h: number, color: number) -> Frame

local function brush(parent: Instance, x: number, y: number, u: number, z: number?): (Frame, Box)
	local g = UI.new("Frame", parent, { Name = "Art", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 1, ZIndex = z or 1 })
	return g, function(bx, by, w, h, color)
		return UI.new("Frame", g, { Position = UDim2.fromOffset(bx * u, by * u), Size = UDim2.fromOffset(w * u, h * u), BackgroundColor3 = hex(color) })
	end
end

-- Shapes { x, y, w, h, colour } with one dark line around all of them together.
local function solid(box: Box, shapes: { { number } })
	for _, s in shapes do
		box(s[1] - 1, s[2] - 1, s[3] + 2, s[4] + 2, INK)
	end
	for _, s in shapes do
		box(s[1], s[2], s[3], s[4], s[5])
	end
end

-- Soft light without a hard edge: rings of seven strips, more of them when it is big. Returns how to set its strength, 0 to 1.
function Smithy.glow(parent: Instance, cx: number, cy: number, r: number, color: Color3, z: number?): (number) -> ()
	local g = UI.new("Frame", parent, { Name = "Glow", Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 1, ZIndex = z or 1 })
	local strips = {}
	local rings = math.clamp(math.floor(r / 26), 4, 11)
	for ring = 1, rings do
		local k = r * ring / rings
		for _, s in { { 0.38, -1, -0.86 }, { 0.68, -0.86, -0.6 }, { 0.9, -0.6, -0.3 }, { 1, -0.3, 0.3 }, { 0.9, 0.3, 0.6 }, { 0.68, 0.6, 0.86 }, { 0.38, 0.86, 1 } } do
			local half, y0, y1 = math.floor(k * s[1]), math.floor(k * s[2]), math.floor(k * s[3])
			table.insert(strips, UI.new("Frame", g, { Position = UDim2.fromOffset(-half, y0), Size = UDim2.fromOffset(half * 2, y1 - y0), BackgroundColor3 = color }))
		end
	end
	local function set(strength: number)
		for _, f in strips do
			f.BackgroundTransparency = 1 - 0.52 / rings * strength
		end
	end
	set(1)
	return set
end

function Smithy.wall(parent: Instance, w: number?, h: number?, bw: number?, bh: number?): Frame
	return UI.wall(parent, { w = w, h = h, bw = bw or 84, bh = bh or 34, stone = hex(0x3A2B2E), mortar = hex(0x211719), seed = 11 })
end

-- Wall, ceiling beam and a floor of flat stones.
function Smithy.room(parent: Instance, w: number, h: number, floorY: number, u: number)
	local back = UI.frame(parent, { 0, 0, w, floorY }, hex(0x211719), { ClipsDescendants = true })
	Smithy.wall(back, w, floorY, u * 21, u * 9)
	local _, box = brush(back, 0, 0, 1, 2)
	box(0, 0, w, u * 3, WOOD_DARK)
	box(0, u * 2, w, u, WOOD)
	box(0, u * 3, w, u, INK)
	local floor = UI.frame(parent, { 0, floorY, w, h - floorY }, hex(0x141218), { ClipsDescendants = true })
	local _, stone = brush(floor, 0, 0, 1)
	local r = Random.new(5)
	local y, row = 0, 0
	while y < h - floorY do
		-- the stones get bigger towards you
		local rh, sw = u * (3 + row * 2), u * (16 + row * 7)
		local x = -(row % 2) * sw / 2
		while x < w do
			stone(x, y, sw - 2, rh - 2, ({ 0x2E2B36, 0x28252F, 0x35323E })[r:NextInteger(1, 3)])
			x += sw
		end
		y += rh
		row += 1
	end
	stone(0, 0, w, u, 0x5A5564)
	stone(0, u, w, 2, 0x141218)
end

--[[ 44 blocks wide, 50 high, and a chimney of `up` blocks on top. set(k) is how hot it burns
	(0 to 1), call it every frame. A bar of metal lies at mx, my. ]]
function Smithy.furnace(parent: Instance, x: number, y: number, u: number, z: number?, up: number): any
	local g, box = brush(parent, x, y, u, z)
	local MORTAR = 0x4A3536
	solid(box, { { 12, -up, 20, up + 1, MORTAR }, { 7, 0, 30, 5, MORTAR }, { 3, 4, 38, 5, MORTAR }, { 0, 8, 44, 38, MORTAR }, { -3, 45, 50, 5, 0x57525E } })
	local r = Random.new(9)
	local function bricks(x0: number, y0: number, w: number, rows: number)
		for row = 0, rows - 1 do
			local at = x0 - (row % 2) * 4
			while at < x0 + w do
				local a, b = math.max(at, x0), math.min(at + 8, x0 + w)
				local by = y0 + row * 4
				if b - a > 1 and not (a >= 9 and b <= 36 and by > 18 and by < 40) then
					box(a, by, b - a - 0.5, 3.5, ({ 0x7C5A52, 0x86635A, 0x6F5049, 0x7C5A52 })[r:NextInteger(1, 4)])
				end
				at += 8
			end
		end
	end
	bricks(12, -up + (up % 4), 20, math.floor(up / 4))
	bricks(7, 0, 30, 1)
	bricks(3, 4, 38, 1)
	bricks(0, 12, 44, 8)
	-- the iron band
	box(-1, 8, 46, 3.5, IRON)
	box(-1, 8, 46, 1, IRON_LIGHT)
	for _, rx in { 2, 15, 28, 41 } do
		box(rx, 9.5, 1.2, 1.2, 0xB4B1BF)
	end
	box(-3, 45, 50, 1, 0x7D7786)
	-- the arch
	solid(box, { { 13, 13, 18, 3, 0xA88374 }, { 9, 15, 26, 4, 0xA88374 }, { 7, 18, 30, 22, 0xA88374 } })
	for _, j in { { 21.5, 13, 1, 4 }, { 15, 14, 1, 3 }, { 28, 14, 1, 3 }, { 7, 23, 4, 1 }, { 33, 23, 4, 1 }, { 7, 29, 4, 1 }, { 33, 29, 4, 1 }, { 7, 35, 4, 1 }, { 33, 35, 4, 1 } } do
		box(j[1], j[2], j[3], j[4], 0x6F5049)
	end
	box(15, 17, 14, 2, 0x1A0D0E)
	box(12, 18.9, 20, 2.2, 0x1A0D0E)
	box(11, 21, 22, 19, 0x1A0D0E)
	box(14, 27, 16, 13, 0x4A1512)
	box(5, 40, 34, 2, IRON)
	box(5, 40, 34, 0.7, IRON_LIGHT)
	local mouth = UI.new("Frame", g, { Position = UDim2.fromOffset(11 * u, 17 * u), Size = UDim2.fromOffset(22 * u, 23 * u), BackgroundTransparency = 1, ClipsDescendants = true })
	local flames = {}
	for i = 1, 4 do
		flames[i] = UI.icon(mouth, "flame", i % 2 == 0 and 0xFFB03A or 0xF0702A, { 1, 1, 8 * u, 10 * u }, { ZIndex = 2 })
	end
	local coals = {}
	for i = 0, 7 do
		local lift = ({ 3, 4, 3.4, 4.4, 3.2, 4.2, 3.6, 3 })[i + 1]
		coals[i + 1] = UI.new("Frame", mouth, { Position = UDim2.fromOffset(i * 2.75 * u, (23 - lift) * u), Size = UDim2.fromOffset(3 * u, lift * u), ZIndex = 3 })
	end
	local cool, hot = hex(0x7A2416), hex(0xFF9A3A)
	local function set(k: number)
		local now = os.clock()
		for i, f in flames do
			local s = (8 + k * 11 + math.sin(now * (9 + i) + i * 2) * 1.3) * u
			f.Size = UDim2.fromOffset(s * 0.8, s)
			f.Position = UDim2.fromOffset((i * 5 - 1.5) * u - s * 0.4, 21 * u - s)
		end
		for i, c in coals do
			c.BackgroundColor3 = cool:Lerp(hot, math.clamp(0.25 + k * 0.5 + math.sin(now * 3 + i * 2.1) * 0.2, 0, 1))
		end
	end
	set(0.3)
	return { gui = g, set = set, mx = x + 22 * u, my = y + 38 * u }
end

-- Its middle is 15 blocks from x, the face is at y. 19 blocks high, with a stump 29.
function Smithy.anvil(parent: Instance, x: number, y: number, u: number, z: number?, stump: boolean?): Frame
	local g, box = brush(parent, x, y, u, z)
	local shapes = { { 0, 0, 30, 5, 0x9AA6BA }, { 30, 0, 5, 4, 0x8893A8 }, { 35, 0, 3, 2, 0x8893A8 }, { 3, 5, 24, 3, 0x6C768C }, { 8, 8, 14, 5, 0x7C879E }, { 4, 13, 22, 3, 0x7C879E }, { 1, 16, 28, 3, 0x6C768C } }
	if stump then
		table.insert(shapes, 1, { -2, 19, 34, 10, WOOD })
	end
	solid(box, shapes)
	box(0, 0, 37, 1, 0xE4EAF2)
	box(0, 4, 30, 1, 0x6C768C)
	box(24, 1, 2, 1, INK)
	box(9, 8, 2, 5, 0xA9B4C6)
	box(19, 8, 3, 5, 0x5A6378)
	box(4, 13, 22, 1, 0xA9B4C6)
	box(1, 18, 28, 1, 0x5A6378)
	if stump then
		box(-2, 19, 34, 1.5, WOOD_LIGHT)
		for _, sx in { 3, 9, 16, 22, 28 } do
			box(sx, 21, 1, 8, WOOD_DARK)
		end
		box(-2, 23, 34, 2, IRON)
		box(-2, 23, 34, 0.7, IRON_LIGHT)
	end
	return g
end

-- A tub of 42 by 20 blocks. The water is behind the front (z), so things can be dipped in between.
function Smithy.tub(parent: Instance, x: number, y: number, u: number, liquid: Color3, back: number, front: number)
	local _, rear = brush(parent, x, y, u, back)
	solid(rear, { { 2, -4, 38, 5, WOOD_DARK } })
	local water = rear(3, -3, 36, 4, 0xFFFFFF)
	water.BackgroundColor3 = liquid
	for _, s in { { 7, -2, 9 }, { 22, -1, 6 }, { 30, -2, 4 } } do
		rear(s[1], s[2], s[3], 0.7, 0xFFFFFF).BackgroundColor3 = Theme.lighter(liquid, 0.5)
	end
	local _, box = brush(parent, x, y, u, front)
	solid(box, { { 0, 0, 42, 20, 0x7A5236 } })
	for i = 0, 6 do
		box(i * 6, 0, 1, 20, WOOD_DARK)
		box(i * 6 + 1, 0, 1, 20, 0x8E6340)
	end
	box(0, 0, 42, 1, 0xB08458)
	for _, hy in { 4, 14 } do
		box(0, hy, 42, 2, IRON)
		box(0, hy, 42, 0.7, IRON_LIGHT)
	end
end

-- A shelf with tools hanging from it. tools: { { icon, colour } }, s = their size.
function Smithy.rack(parent: Instance, x: number, y: number, u: number, s: number, z: number?, tools: { { any } })
	local g, box = brush(parent, x, y, u, z)
	local w = (#tools * (s + 8) + 8) / u
	solid(box, { { 0, 0, w, 3, WOOD } })
	box(0, 0, w, 1, WOOD_LIGHT)
	for i, t in tools do
		local tx = 8 + (i - 1) * (s + 8)
		box((tx + s / 2) / u - 0.5, 3, 1, 2, IRON_LIGHT)
		UI.icon(g, t[1], t[2], { tx, u * 4, s, s })
	end
end

--[[ The little smithy behind a recipe. Returns { gui, x, y, step }: x, y is the middle of the anvil's
	face, step() keeps the fire alive. mini shows only the anvil. ]]
function Smithy.scene(w: number, h: number, mini: boolean?): any
	local gui = UI.new("Frame", nil, { Name = "Smithy", Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, ClipsDescendants = true })
	local u = 2
	if mini then
		Smithy.room(gui, w, h, h - 14, u)
		local x, y = math.floor(w / 2) - 32, h - 6 - 19 * u
		Smithy.anvil(gui, x, y, u, 3)
		return { gui = gui, x = x + 30, y = y, step = function() end }
	end
	Smithy.room(gui, w, h, h - 24, u)
	local fy = h - 8 - 50 * u
	local light = Smithy.glow(gui, 58, h - 38, 120, hex(0xFF8A2A), 2)
	local furnace = Smithy.furnace(gui, 14, fy, u, 3, math.ceil(math.max(fy, 0) / u))
	local ax, ay = math.floor(w * 0.56) - 30, h - 6 - 29 * u
	Smithy.anvil(gui, ax, ay, u, 5, true)
	Smithy.tub(gui, w - 76, h - 38, 1.5, hex(0x3E8FD8), 4, 4)
	Smithy.rack(gui, w - 84, 40, u, 18, 3, { { "hammer", 0xCBD7E6 }, { "sword", 0xCBD7E6 }, { "axe", 0x8E99B0 } })
	return { gui = gui, x = ax + 30, y = ay, step = function()
		local now = os.clock()
		furnace.set(0.35 + math.sin(now * 1.3) * 0.08)
		light(0.8 + math.sin(now * 7) * 0.08)
	end }
end

-- A wooden board in an iron frame, for the recipes to hang on.
function Smithy.board(parent: Instance, at: { any }, h: number): Frame
	local board = UI.frame(parent, at, hex(INK), { Name = "Board", ClipsDescendants = true })
	local r = Random.new(3)
	local y = 3
	while y < h - 3 do
		local plank = UI.frame(board, { 3, y, -3, math.min(38, h - 3 - y) }, hex(({ 0x553A27, 0x5E412C, 0x4E3524 })[r:NextInteger(1, 3)]))
		UI.frame(plank, { 0, 0, 0, 2 }, hex(0x73523A))
		for _ = 1, 4 do
			local grain = UI.frame(plank, { 0, r:NextInteger(8, 32), r:NextInteger(30, 90), 1 }, hex(0x412B1C))
			grain.Position = UDim2.new(r:NextNumber(), 0, 0, grain.Position.Y.Offset)
		end
		y += 40
	end
	-- iron corners
	for _, c in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		local right, low = c[1] == 1, c[2] == 1
		for _, s in { { 22, 7 }, { 7, 22 } } do
			UI.frame(board, { right and -0.01 or 0, low and -0.01 or 0, s[1], s[2] }, hex(IRON), { ZIndex = 5 })
		end
		UI.frame(board, { right and -2 or 2, low and -2 or 2, 3, 3 }, hex(0xB4B1BF), { ZIndex = 6 })
	end
	return board
end

Smithy.brush, Smithy.solid = brush, solid -- the start screen draws its gate with these

return Smithy
