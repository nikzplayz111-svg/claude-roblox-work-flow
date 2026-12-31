--!strict
--[[
	The pictures of the start screen: the title, the hills, and the ground cut open so you look into the
	dungeon below. No rendering here, only grids like SpriteArt makes them: { w, h, px }, px is 0xRRGGBB or -1.
	One rule keeps it looking like one drawing: everything, heroes included, uses the same size of pixel.
	In the ground y counts from the grass down, and x from the middle of the shaft.
]]
local SpriteArt = require(script.Parent.SpriteArt)
local mix = SpriteArt.mix

export type Grid = { w: number, h: number, px: { number } }
local Art = {}

local INK = 0x24181A
Art.INK = INK
Art.SKY = { 0x4F97A3, 0x6DAFAC, 0x93C4AE, 0xBFD6AE, 0xE6E1B0 } -- top to horizon
Art.SOIL = 0x35241E -- far below, where the picture ends

-- where things are, in pixels of the picture
Art.SHAFT = 9 -- half its width
Art.ROOMS = {
	{ x = -104, w = 88, top = 15, floor = 52, wall = 0x5A4640, torch = { 24, 66 } },
	{ x = 16, w = 88, top = 15, floor = 52, wall = 0x5A4640, torch = { 24, 68 } },
	{ x = -92, w = 76, top = 68, floor = 105, wall = 0x40504B, torch = { 38 } },
	{ x = 16, w = 100, top = 68, floor = 105, wall = 0x40504B, torch = { 30, 74 } },
	{ x = -112, w = 224, top = 122, floor = 190, wall = 0x3A2A26, torch = { 40, 184 }, up = 38, cave = true },
} :: { any }
Art.DEPTH = 226

local function blank(w: number, h: number): Grid
	return { w = w, h = h, px = table.create(w * h, -1) }
end
local function set(g: Grid, x: number, y: number, c: number)
	if x >= 0 and y >= 0 and x < g.w and y < g.h then
		g.px[y * g.w + x + 1] = c
	end
end
local function get(g: Grid, x: number, y: number): number
	return if x >= 0 and y >= 0 and x < g.w and y < g.h then g.px[y * g.w + x + 1] else -1
end
local function box(g: Grid, x: number, y: number, w: number, h: number, c: number)
	for j = y, y + h - 1 do
		for i = x, x + w - 1 do
			set(g, i, j, c)
		end
	end
end

-- Twice as large with the corners rounded off (Scale2x), so big things keep small pixels.
local function double(g: Grid): Grid
	local out = blank(g.w * 2, g.h * 2)
	for y = 0, g.h - 1 do
		for x = 0, g.w - 1 do
			local p = get(g, x, y)
			local a, b, c, d = get(g, x, y - 1), get(g, x + 1, y), get(g, x - 1, y), get(g, x, y + 1)
			set(out, x * 2, y * 2, c == a and c ~= d and a ~= b and a or p)
			set(out, x * 2 + 1, y * 2, a == b and a ~= c and b ~= d and b or p)
			set(out, x * 2, y * 2 + 1, d == c and d ~= b and c ~= a and c or p)
			set(out, x * 2 + 1, y * 2 + 1, b == d and b ~= a and d ~= c and d or p)
		end
	end
	return out
end

-- Three times as large, corners rounded off the same way (Scale3x).
local function triple(g: Grid): Grid
	local out = blank(g.w * 3, g.h * 3)
	for y = 0, g.h - 1 do
		for x = 0, g.w - 1 do
			local a, b, c = get(g, x - 1, y - 1), get(g, x, y - 1), get(g, x + 1, y - 1)
			local d, e, f = get(g, x - 1, y), get(g, x, y), get(g, x + 1, y)
			local i, j, k = get(g, x - 1, y + 1), get(g, x, y + 1), get(g, x + 1, y + 1)
			local db, bf = d == b and b ~= f and d ~= j, b == f and b ~= d and f ~= j
			local dj, jf = d == j and d ~= b and j ~= f, j == f and d ~= j and b ~= f
			local cells = {
				db and d or e, (db and e ~= c or bf and e ~= a) and b or e, bf and f or e,
				(db and e ~= i or dj and e ~= a) and d or e, e, (bf and e ~= k or jf and e ~= c) and f or e,
				dj and d or e, (dj and e ~= k or jf and e ~= i) and j or e, jf and f or e,
			}
			for n, v in cells do
				set(out, x * 3 + (n - 1) % 3, y * 3 + (n - 1) // 3, v)
			end
		end
	end
	return out
end

-- the title --------------------------------------------------------------------------------
local GLYPHS: { [string]: { string } } = {
	P = { "#####.", "##..##", "##..##", "#####.", "##....", "##....", "##...." },
	I = { "####", ".##.", ".##.", ".##.", ".##.", ".##.", "####" },
	X = { "##..##", "##..##", ".####.", "..##..", ".####.", "##..##", "##..##" },
	E = { "######", "##....", "##....", "####..", "##....", "##....", "######" },
	L = { "##....", "##....", "##....", "##....", "##....", "##..##", "######" },
	R = { "#####.", "##..##", "##..##", "#####.", "####..", "##.##.", "##..##" },
	V = { "##..##", "##..##", "##..##", "##..##", "##..##", ".####.", "..##.." },
	Y = { "##..##", "##..##", "##..##", ".####.", "..##..", "..##..", "..##.." },
	T = { "######", "..##..", "..##..", "..##..", "..##..", "..##..", "..##.." },
	H = { "##...##", "##...##", "##...##", "#######", "##...##", "##...##", "##...##" },
	N = { "##...##", "###..##", "####.##", "#######", "##.####", "##..###", "##...##" },
	G = { ".#####", "##....", "##....", "##.###", "##..##", "##..##", ".#####" },
}
local PALE = { face = 0xF6E9C6, top = 0xFFFFFF, low = 0xDDBF86, side = 0x9A6238 }
local RED = { face = 0xDE4F2B, top = 0xFF9A5C, low = 0xB03A22, side = 0x6E2219 }

-- A word cut from thick board: face, light along the top edge, shade along the bottom, a side below, ink around.
-- size: how many pixels one square of GLYPHS becomes, 3 or 4.
local function word(text: string, tone: any, seed: number, size: number): Grid
	local cells = 0
	for i = 1, #text do
		cells += #GLYPHS[text:sub(i, i)][1] + (i > 1 and 1 or 0)
	end
	local small = blank(cells, 7)
	local at = 0
	for i = 1, #text do
		local rows = GLYPHS[text:sub(i, i)]
		for y, row in rows do
			for x = 1, #row do
				if row:sub(x, x) == "#" then
					set(small, at + x - 1, y - 1, 1)
				end
			end
		end
		at += #rows[1] + 1
	end
	local big = size == 3 and triple(small) or double(double(small))
	local rng = Random.new(seed)
	for _ = 1, #text * 2 do -- chips out of the edges
		local x, y = rng:NextInteger(0, big.w - 1), rng:NextInteger(0, big.h - 1)
		if get(big, x, y) == 1 and (get(big, x, y - 1) < 0 or get(big, x, y + 1) < 0) then
			set(big, x, y, -1)
			set(big, x + 1, y, -1)
		end
	end
	local SIDE, RIM = size, 2
	local out = blank(big.w + RIM * 2, big.h + SIDE + RIM * 2)
	local function solid(x: number, y: number): boolean
		for k = 0, SIDE do
			if get(big, x, y - k) == 1 then
				return true
			end
		end
		return false
	end
	for y = 0, out.h - 1 do
		for x = 0, out.w - 1 do
			local bx, by = x - RIM, y - RIM
			if get(big, bx, by) == 1 then
				local c = tone.face
				if get(big, bx, by - 1) < 0 then
					c = tone.top
				elseif get(big, bx, by + 1) < 0 or get(big, bx, by + 2) < 0 then
					c = tone.low
				end
				set(out, x, y, c)
			elseif solid(bx, by) then
				set(out, x, y, tone.side)
			else
				for dy = -RIM, RIM do
					for dx = -RIM, RIM do
						if math.abs(dx) + math.abs(dy) <= RIM + 1 and solid(bx + dx, by + dy) then
							set(out, x, y, INK)
						end
					end
				end
			end
		end
	end
	return out
end

-- A long sword lying flat, handle on the left. PIXEL is stuck on it.
local function sword(w: number): Grid
	local g = blank(w, 23)
	local m = 11
	box(g, 1, m - 2, 3, 5, 0xE8A72C) -- pommel
	box(g, 1, m - 2, 3, 1, 0xFFE38A)
	for x = 4, 11 do -- grip
		box(g, x, m - 1, 1, 3, x % 2 == 0 and 0x8A4B2A or 0x5E301C)
	end
	box(g, 12, 2, 4, 19, 0xE8A72C) -- guard
	box(g, 12, 2, 1, 19, 0xFFE38A)
	box(g, 15, 2, 1, 19, 0xA86A1C)
	box(g, 13, 1, 4, 1, 0xE8A72C)
	box(g, 13, 21, 4, 1, 0xE8A72C)
	box(g, 12, m - 1, 3, 3, 0xDE4F2B)
	for x = 16, w - 2 do -- blade
		local half = math.min(3, math.floor((w - 1 - x) / 2))
		for y = -half, half do
			set(g, x, m + y, y < 0 and 0xF4F8F6 or y == 0 and 0xC9D6D6 or 0x93A8AC)
		end
	end
	local out = blank(g.w, g.h)
	for y = 0, g.h - 1 do
		for x = 0, g.w - 1 do
			local c = get(g, x, y)
			if c < 0 then
				for dy = -1, 1 do
					for dx = -1, 1 do
						if get(g, x + dx, y + dy) >= 0 then
							c = INK
						end
					end
				end
			end
			set(out, x, y, c)
		end
	end
	return out
end

-- EVERYTHING over PIXEL, and the sword through PIXEL. x and y are inside a title of Art.LOGO size.
-- side: slides in from the left, behind the words; the others drop.
Art.LOGO = { w = 211, h = 61 }
function Art.logo(): { { grid: Grid, x: number, y: number, side: boolean? } }
	return {
		{ grid = word("EVERYTHING", PALE, 5, 3), x = 0, y = 0 },
		{ grid = word("PIXEL", RED, 9, 4), x = 39, y = 25 },
		{ grid = sword(207), x = 2, y = 30, side = true },
	}
end

-- land and sky -----------------------------------------------------------------------------
-- far: bare hills. near: hills with fir trees.
function Art.hills(w: number, far: boolean): Grid
	local h = 58
	local g = blank(w, h)
	local c, edge = far and 0x7DB0A0 or 0x4C8478, far and 0x8FBFAA or 0x5B9686
	local tops = {}
	for x = 0, w - 1 do
		local t = (x - w / 2) / 10
		local y = far and 16 + math.sin(t * 0.52 + 1) * 8 + math.sin(t * 1.31) * 3 or 38 + math.sin(t * 0.63 + 2.2) * 6 + math.sin(t * 1.7) * 2
		tops[x] = math.floor(y)
		box(g, x, tops[x], 1, h - tops[x], c)
		box(g, x, tops[x], 1, 2, edge)
	end
	if not far then
		local rng = Random.new(12)
		local x = 3
		while x < w do
			local tall = rng:NextInteger(9, 19)
			local y = tops[x] + 3
			for k = 0, tall do
				local half = math.floor((k % 6) / 2 + k * 0.16)
				box(g, x - half, y - tall + k, half * 2 + 1, 1, 0x3E7168)
				set(g, x - half, y - tall + k, 0x4C8478)
			end
			box(g, x, y, 1, 3, 0x3E7168)
			x += rng:NextInteger(5, 9) + (rng:NextNumber() < 0.3 and rng:NextInteger(10, 28) or 0)
		end
	end
	return g
end

local CLOUDS = {
	{ "......#####.........", "...##########..###..", ".##################.", "####################", "..oooooooooooooooo.." },
	{ "....####......", ".#########.##.", "##############", ".oooooooooooo." },
	{ ".........######.............", ".....############..####......", "..##########################", "############################", ".oooooooooooooooooooooooooo.", "....ooooooooooooooo........." },
}
function Art.cloud(i: number): Grid
	local rows = CLOUDS[i]
	local w = 0
	for _, r in rows do
		w = math.max(w, #r)
	end
	local g = blank(w, #rows)
	for y, r in rows do
		for x = 1, #r do
			local c = r:sub(x, x)
			if c ~= "." then
				set(g, x - 1, y - 1, c == "#" and 0xF3F1D8 or 0xCFE0C6)
			end
		end
	end
	return g
end

-- the ground, cut open ---------------------------------------------------------------------
local STONES = { { ".##.", "####", "####" }, { ".###..", "######", ".#####" }, { "##", "##" }, { ".####.", "######", "######", ".####." } }

-- up: rows of the picture above the grass line, for tufts, the frame of the shaft and its rope.
Art.UP = 34
function Art.ground(w: number, plain: boolean?): Grid
	local up = Art.UP
	local g = blank(w, up + Art.DEPTH)
	local mid = math.floor(w / 2)
	local rng = Random.new(31)
	-- soil in three layers with uneven seams
	local LAYERS = { { 0, 0x7A5134 }, { 58, 0x5C3D2B }, { 113, 0x453024 }, { 200, Art.SOIL } }
	for x = 0, w - 1 do
		local t = (x - mid) / 9
		for i, l in LAYERS do
			local from = l[1] + (i > 1 and math.floor(math.sin(t * 0.7 + i) * 3 + math.sin(t * 1.9 + i * 2) * 1.4) or 0)
			box(g, x, up + from, 1, Art.DEPTH - from, l[2])
			if i > 1 then
				set(g, x, up + from, mix(l[2], INK, 0.35))
			end
		end
	end
	if not plain then
		for _ = 1, math.floor(w * 0.42) do
			local x, y = rng:NextInteger(0, w), rng:NextInteger(9, Art.DEPTH - 8)
			local base = get(g, x, up + y)
			if base >= 0 then
				local rows = STONES[rng:NextInteger(1, #STONES)]
				for j, row in rows do
					for i = 1, #row do
						if row:sub(i, i) == "#" then
							set(g, x + i, up + y + j, mix(base, j == 1 and 0xE8D8B8 or 0xA08A78, j == 1 and 0.34 or 0.26))
						end
					end
				end
				for i = 2, #rows[#rows] do
					set(g, x + i, up + y + #rows + 1, mix(base, INK, 0.4))
				end
			end
		end
		for _ = 1, math.floor(w * 0.5) do
			local x, y = rng:NextInteger(0, w), rng:NextInteger(8, Art.DEPTH)
			local base = get(g, x, up + y)
			box(g, x, up + y, rng:NextInteger(1, 3), 1, mix(math.max(base, 0), INK, 0.28))
		end
	end
	-- grass, with roots hanging under it
	for x = 0, w - 1 do
		local lip = 4 + math.floor(math.sin(x // 2 * 3.4) * 2 + math.sin(x // 2 * 1.22) * 2)
		box(g, x, up, 1, math.max(lip, 2), 0x5E8F35)
		box(g, x, up, 1, 2, 0x8DBB45)
		set(g, x, up + math.max(lip, 2), 0x4F3423)
	end
	for _ = 1, math.floor(w / 9) do
		local x = rng:NextInteger(0, w - 1)
		local tall = rng:NextInteger(2, 4)
		box(g, x, up - tall, 1, tall, 0x8DBB45)
		box(g, x + 2, up - tall + 1, 1, tall - 1, 0x5E8F35)
	end
	for _ = 1, math.floor(w / 26) do
		local x, y = rng:NextInteger(0, w - 1), 7
		for _ = 1, rng:NextInteger(5, 12) do
			set(g, x, up + y, 0xA9794C)
			y += 1
			x += rng:NextInteger(0, 3) == 0 and rng:NextInteger(-1, 1) or 0
		end
	end

	-- rooms
	for n, r in Art.ROOMS do
		local x0, y0, h = mid + r.x, up + r.top, r.floor - r.top
		local joint, shade = mix(r.wall, INK, 0.32), mix(r.wall, INK, 0.45)
		local function wall(x: number, y: number): number
			local best = 99
			for _, tx in r.torch do
				best = math.min(best, math.sqrt((x - tx) ^ 2 + (y - (r.up or 15)) ^ 2))
			end
			local lit = best < 7 and 0.4 or best < 13 and 0.24 or best < 20 and 0.1 or 0
			local row = y // 6
			local c = r.wall
			if not r.cave then
				-- in the dark only a brick here and there can be made out
				local col = (x + (row % 2) * 6) // 12
				if (y % 6 == 5 or (x + (row % 2) * 6) % 12 == 0) and (lit > 0 or (col * 5 + row * 3) % 7 == 0) then
					c = joint
				end
			elseif (x * 7 + y * 13) % 61 == 0 then
				c = joint
			end
			return mix(c, 0xFFB454, lit)
		end
		for y = 0, h - 1 do
			for x = 0, r.w - 1 do
				local cut = 0 -- corners are not square; the cave has a rough ceiling
				if r.cave then
					cut = math.floor(6 + math.sin(x * 0.21) * 3 + math.sin(x * 0.57 + 1) * 2 + math.max(0, 26 - math.min(x, r.w - 1 - x)) * 0.9)
				else
					cut = math.max(0, 3 - math.min(x, r.w - 1 - x))
				end
				if y == cut or y == cut + 1 then
					set(g, x0 + x, y0 + y, INK)
				elseif y > cut then
					set(g, x0 + x, y0 + y, y < cut + 5 and shade or wall(x, y))
				end
			end
		end
		for _, tx in r.torch do
			local ty = y0 + (r.up or 15)
			box(g, x0 + tx - 1, ty + 1, 3, 7, INK)
			box(g, x0 + tx, ty + 1, 1, 6, 0xB47C48)
			box(g, x0 + tx - 2, ty, 5, 2, INK)
			box(g, x0 + tx - 1, ty, 3, 1, 0x8B8175)
		end
		-- floor of slabs
		box(g, x0, y0 + h, r.w, 5, 0x8B8175)
		box(g, x0, y0 + h, r.w, 1, 0xB9AE98)
		box(g, x0, y0 + h + 4, r.w, 1, 0x5B534D)
		for x = 0, r.w - 1, 14 do
			box(g, x0 + (x + n * 5) % r.w, y0 + h + 1, 1, 3, 0x5B534D)
		end
		box(g, x0, y0 + h + 5, r.w, 1, INK)
		if not r.cave then
			for _, px in { 0, r.w - 4 } do -- props
				box(g, x0 + px, y0 + 3, 4, h - 3, 0x8A5A34)
				box(g, x0 + px, y0 + 3, 1, h - 3, 0xB47C48)
				box(g, x0 + px + 3, y0 + 3, 1, h - 3, 0x5E3A22)
			end
			box(g, x0, y0 + 1, r.w, 4, 0x8A5A34)
			box(g, x0, y0 + 1, r.w, 1, 0xB47C48)
			box(g, x0, y0 + 4, r.w, 1, 0x5E3A22)
		end
	end

	-- the shaft with its ladder, down to the cave
	local s = Art.SHAFT
	box(g, mid - s - 1, up, s * 2 + 2, 130, INK)
	box(g, mid - s, up, s * 2, 130, 0x33241F)
	for _, r in Art.ROOMS do
		if not r.cave then -- doorways
			local left = r.x < 0
			local x = left and mid + r.x + r.w - 4 or mid + s
			local wide = (left and mid - s or mid + r.x + 4) - x
			box(g, x, up + r.floor - 27, wide, 27, 0x33241F)
			box(g, x, up + r.floor, wide, 5, 0x8B8175)
			box(g, x, up + r.floor, wide, 1, 0xB9AE98)
		end
	end
	for _, x in { -5, 4 } do
		box(g, mid + x, up - 6, 2, 160, 0xA9713F)
		box(g, mid + x + 1, up - 6, 1, 160, 0x74492A)
	end
	for y = -3, 150, 5 do
		box(g, mid - 4, up + y, 8, 1, 0xC48D55)
		box(g, mid - 4, up + y + 1, 8, 1, 0x5E3A22)
	end
	-- the wooden frame over the hole
	for _, x in { -s - 5, s + 1 } do
		box(g, mid + x - 1, up - 27, 6, 30, INK)
		box(g, mid + x, up - 26, 4, 28, 0x9A6238)
		box(g, mid + x, up - 26, 1, 28, 0xC98F55)
		box(g, mid + x + 3, up - 26, 1, 28, 0x6A3F24)
	end
	box(g, mid - s - 10, up - 32, s * 2 + 20, 7, INK)
	box(g, mid - s - 9, up - 31, s * 2 + 18, 5, 0x9A6238)
	box(g, mid - s - 9, up - 31, s * 2 + 18, 1, 0xC98F55)
	box(g, mid - s - 9, up - 27, s * 2 + 18, 1, 0x6A3F24)
	return g
end

local FLAMES = { { "..o..", ".oo..", ".oyo.", "oyyo.", "oywyo", ".yww." }, { "...o.", "..oo.", ".oyo.", ".oyyo", "oywyo", ".wwy." } }
function Art.flame(i: number): Grid
	local g = blank(5, 6)
	for y, r in FLAMES[i] do
		for x = 1, 5 do
			local c = r:sub(x, x)
			if c ~= "." then
				set(g, x - 1, y - 1, c == "o" and 0xE8622A or c == "y" and 0xFFB93A or 0xFFF1B0)
			end
		end
	end
	return g
end

-- the bottom ---------------------------------------------------------------------------------
-- The dragon at twice the size, with the ink around it kept one pixel thin.
function Art.dragon(): Grid
	local g = double(SpriteArt.character("beast=dragon c=crimson/amber", "Normal", 0))
	local out = blank(g.w, g.h)
	for y = 0, g.h - 1 do
		for x = 0, g.w - 1 do
			local c = get(g, x, y)
			if c == SpriteArt.OUTLINE and (get(g, x - 1, y) < 0 or get(g, x + 1, y) < 0 or get(g, x, y - 1) < 0 or get(g, x, y + 1) < 0) then
				c = -1
			end
			set(out, x, y, c)
		end
	end
	return out
end

function Art.hoard(): Grid
	local w, h = 104, 20
	local g = blank(w, h)
	local rng = Random.new(3)
	for x = 0, w - 1 do
		local t = (x - w / 2) / (w / 2)
		local top = math.floor(h - (1 - t * t) * 15 - math.sin(x * 0.7) * 1.5)
		box(g, x, top, 1, h - top, 0xD9952B)
		set(g, x, top - 1, INK)
		set(g, x, top, 0xFFDF7A)
	end
	for _ = 1, 90 do
		local x, y = rng:NextInteger(1, w - 4), rng:NextInteger(3, h - 1)
		if get(g, x, y - 2) >= 0 and get(g, x, y - 2) ~= INK then
			box(g, x, y, 3, 1, rng:NextNumber() < 0.5 and 0xFFDF7A or 0xA8661D)
		end
	end
	for _, s in { { 24, 0x3CA0B8 }, { 58, 0xDE4F2B }, { 80, 0x5FAE48 } } do -- gems
		local x, y = s[1], 12
		box(g, x, y, 4, 3, s[2])
		box(g, x + 1, y - 1, 2, 5, s[2])
		set(g, x + 1, y, 0xFFFFFF)
	end
	return g
end

return Art
