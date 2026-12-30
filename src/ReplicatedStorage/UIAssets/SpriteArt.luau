--!strict
--[[
	Turns look strings and art rows into pixel grids. No rendering here, so the validator
	and the client share it.
	A grid is { w, h, px } where px[y * w + x + 1] is 0xRRGGBB, or -1 for transparent.
]]
local LookSpec = require(script.Parent.LookSpec)
local HeroArt = require(script.Parent.HeroArt)
local CreatureArt = require(script.Parent.CreatureArt)
local IconArt = require(script.Parent.IconArt)
local SceneArt = require(script.Parent.SceneArt)

local SpriteArt = {}
SpriteArt.SIZE = 24
SpriteArt.OUTLINE = 0x1A1424

export type Grid = { w: number, h: number, px: { number }, tag: { string }? } -- tag: who drew a pixel, only kept while cutting pieces

local function split(c: number): (number, number, number)
	return bit32.rshift(c, 16), bit32.band(bit32.rshift(c, 8), 255), bit32.band(c, 255)
end
local function join(r: number, g: number, b: number): number
	return math.clamp(math.floor(r), 0, 255) * 65536 + math.clamp(math.floor(g), 0, 255) * 256 + math.clamp(math.floor(b), 0, 255)
end
local function mix(a: number, b: number, t: number): number
	local r1, g1, b1 = split(a)
	local r2, g2, b2 = split(b)
	return join(r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t)
end
SpriteArt.mix = mix

-- Shadows lean to violet and lights to warm yellow, which keeps flat colours lively.
local function light(c: number): number
	return mix(c, 0xFFF6D8, 0.36)
end
local function dark(c: number): number
	return mix(c, 0x2A1748, 0.38)
end
SpriteArt.light, SpriteArt.dark = light, dark

local FIXED = {
	k = 0x1A1424, z = 0x3A3A50, x = 0xFFFFFF, X = 0xCDD3E4, g = 0x8E99B0, G = 0xDCE4F0, d = 0x5A6278,
	b = 0x9A6238, B = 0xC98F55, n = 0x5E3A26, y = 0xF2BE2E, Y = 0xFFE98A, o = 0xE98324, r = 0xDB3B46, R = 0xF58A8F,
	e = 0x4BB35A, E = 0xA5E05A, c = 0x3CB4D8, C = 0xA6EEF7, u = 0x3458B0, U = 0x22356F, m = 0x7A48C9, M = 0xA878F0, f = 0x3B2A34,
}

local function palette(c1: number, c2: number): { [string]: number }
	local pal = table.clone(FIXED) :: any
	pal.p, pal.P, pal.q = c1, light(c1), dark(c1)
	pal.w, pal.W, pal.v = c2, light(c2), dark(c2)
	return pal
end

local function blank(w: number, h: number): Grid
	return { w = w, h = h, px = table.create(w * h, -1) }
end

local function draw(g: Grid, part: { any }, pal: { [string]: number }, fromRow: number?, tag: string?)
	local x0, y = part[1], part[2]
	for row in (part[3] .. "\n"):gmatch("(.-)\n") do
		if y >= 0 and y < g.h and (not fromRow or y >= fromRow) then
			for i = 1, #row do
				local x = x0 + i - 1
				local c = pal[row:sub(i, i)]
				if c and x >= 0 and x < g.w then
					g.px[y * g.w + x + 1] = c
					if g.tag then
						g.tag[y * g.w + x + 1] = tag or row:sub(i, i)
					end
				end
			end
		end
		y += 1
	end
end

local function outline(g: Grid, color: number)
	local src = table.clone(g.px)
	local w, h = g.w, g.h
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local i = y * w + x + 1
			if src[i] < 0 then
				if (x > 0 and src[i - 1] >= 0) or (x < w - 1 and src[i + 1] >= 0) or (y > 0 and src[i - w] >= 0) or (y < h - 1 and src[i + w] >= 0) then
					g.px[i] = color
				end
			end
		end
	end
end

local function lum(c: number): number
	local r, g, b = split(c)
	return (r * 0.35 + g * 0.5 + b * 0.15) / 255
end
local function ramp(stops: { number }): (number) -> number
	return function(c: number): number
		local t = math.clamp(lum(c), 0, 0.999) * (#stops - 1)
		local i = math.floor(t)
		return mix(stops[i + 1], stops[i + 2], t - i)
	end
end
local function hue(h: number, s: number, v: number): number
	local c = Color3.fromHSV(h % 1, s, v)
	return join(c.R * 255, c.G * 255, c.B * 255)
end
local function noise(x: number, y: number): number
	local n = math.sin(x * 12.9898 + y * 78.233) * 43758.5453
	return n - math.floor(n)
end

local goldRamp = ramp({ 0x4A2A08, 0xA8641A, 0xE9A923, 0xF8CC4A, 0xFFF0A8 })
local iceRamp = ramp({ 0x1F4A78, 0x3A8AC8, 0x6CC4E8, 0xA6EEF7, 0xEEFDFF })
local stoneRamp = ramp({ 0x3A3026, 0x6C5A42, 0x9C8460, 0xC8B286, 0xEBDDB8 })
local shadowRamp = ramp({ 0x0C0818, 0x2A1C4A, 0x4C3A80, 0x8A70C8, 0xD8C8FF })

-- Recolour per finish: fn(color, x, y) -> color. outline = outline colour.
local finishes: { [string]: { fn: (number, number, number) -> number, outline: number } } = {
	Gold = { fn = function(c) return mix(goldRamp(c), c, 0.12) end, outline = 0x4A2A08 },
	Shadow = { fn = function(c) return mix(shadowRamp(c), c, 0.15) end, outline = 0x7A5CD0 },
	Neon = { fn = function(c, x, y)
		local r, g, b = split(c)
		local h, s, v = Color3.fromRGB(r, g, b):ToHSV()
		return hue(h, math.min(s * 1.6, 1), y % 2 == 0 and v * 0.75 or math.min(v * 1.15, 1))
	end, outline = 0x39FF9F },
	Ancient = { fn = function(c, x, y) return noise(x, y) > 0.9 and 0x6E8A4A or mix(stoneRamp(c), c, 0.15) end, outline = 0x3A3026 },
	Corrupted = { fn = function(c, x, y)
		if noise(x, y * 3) > 0.9 then
			return 0xFF2F6A
		end
		return mix(c, 0x3A0A2A, 0.5)
	end, outline = 0xD0305A },
	Diamond = { fn = function(c, x, y) return (x + y) % 9 == 0 and 0xFFFFFF or iceRamp(c) end, outline = 0x2A6A9A },
	Rainbow = { fn = function(c, x, y) return mix(hue((x + y) / 26, 0.62, 0.35 + lum(c) * 0.65), c, 0.18) end, outline = 0x2A1748 },
	Galaxy = { fn = function(c, x, y)
		if noise(x * 2, y) > 0.92 then
			return 0xFFFFFF
		end
		local swirl = mix(0x2A1A78, 0xC04AC8, (math.sin(x * 0.5 + y * 0.35) + 1) / 2)
		return mix(swirl, c, 0.25 + lum(c) * 0.35)
	end, outline = 0x140A38 },
	Cosmic = { fn = function(c, x, y)
		if noise(x, y * 2) > 0.93 then
			return 0xFFE98A
		end
		return mix(mix(0x0E1440, 0x5AF0F0, lum(c)), 0xFFFFFF, lum(c) > 0.75 and 0.6 or 0)
	end, outline = 0xFFFFFF },
}

local looks: { [string]: any } = {}
local function parse(look: string): any
	local l = looks[look]
	if not l then
		l = LookSpec.parse(look)
		looks[look] = l
	end
	return l
end

-- Prestige dyes: cloth, trim, outline.
local DYES = {
	{ 0xC22440, 0xFFC0A8, 0x5A0A24 }, { 0x2A66DC, 0xBFE6FF, 0x0C2A6E }, { 0x16985A, 0xE2FFB0, 0x0A4430 },
	{ 0x8038DC, 0xFFC4F6, 0x38107A }, { 0xF7F2E4, 0xFFCB3D, 0xB87A10 },
}
local GLOVE = ".rrr.\nrRrrr\nrrrrr\n.rrr."
SpriteArt.ARM = 40 -- side of the "arm" canvas; its centre is the hand

-- What a look holds: nil for creatures, "none" for empty hands.
function SpriteArt.heldBy(look: string): string?
	local l = parse(look)
	return if l.beast then nil else l.held
end

--[[ Pieces that move by themselves: legs that step, tails, wings and capes. Each has
		kind   leg, claw, wing, tail, hem or the name of what is on the back
		side   1 and -1 take turns
		x, y   the pixel it turns around
		rows and cols say which pixels of the drawing it takes, letters or tag narrow that down
	Put together at rest they give exactly the "body" picture; Tools.Tests.puppets checks that. ]]
local function pair(top: number, a: { number }, b: { number }, kind: string?, bottom: number?): { any }
	local out = {}
	for i, cols in { a, b } do
		for c = 1, #cols, 2 do -- every leg has a hip of its own
			table.insert(out, { kind = kind or "leg", side = i == 1 and 1 or -1, rows = { top, bottom or 23 }, cols = { cols[c], cols[c + 1] }, x = (cols[c] + cols[c + 1]) / 2, y = top })
		end
	end
	return out
end
local function plus(list: { any }, piece: any): { any }
	table.insert(list, 1, piece)
	return list
end
local CUTS: { [string]: { any } } = {
	wolf = plus(pair(18, { 3, 4, 15, 15 }, { 12, 13, 6, 6 }), { kind = "tail", rows = { 9, 12 }, cols = { 1, 3 }, x = 4, y = 12 }),
	cat = plus(pair(17, { 5, 6, 16, 16 }, { 13, 14, 8, 8 }), { kind = "tail", rows = { 6, 10 }, cols = { 2, 4 }, x = 4, y = 11 }),
	kitsune = plus(pair(16, { 6, 7, 16, 16 }, { 13, 14, 9, 9 }), { kind = "tail", rows = { 3, 7 }, cols = { 0, 11 }, x = 9, y = 9 }),
	bear = pair(18, { 2, 5, 16, 17 }, { 11, 14, 7, 8 }),
	elephant = pair(16, { 2, 5 }, { 11, 15, 7, 8 }),
	rat = pair(18, { 6, 7, 15, 15 }, { 12, 13, 9, 9 }),
	turtle = pair(19, { 2, 5 }, { 13, 16 }),
	bird = pair(17, { 10, 12 }, { 14, 16 }),
	penguin = pair(18, { 9, 11 }, { 14, 16 }),
	owl = pair(20, { 7, 9 }, { 12, 14 }),
	robot = pair(17, { 7, 10 }, { 13, 16 }),
	mech = pair(16, { 6, 10 }, { 13, 17 }),
	mecha = pair(17, { 6, 11 }, { 13, 18 }),
	skeleton = pair(18, { 9, 10 }, { 12, 13 }),
	golem = pair(17, { 7, 10 }, { 13, 16 }),
	ogre = pair(18, { 5, 9 }, { 14, 18 }),
	treant = pair(19, { 2, 8 }, { 14, 21 }),
	vault = pair(21, { 6, 8 }, { 15, 17 }),
	shroom = pair(20, { 7, 9 }, { 14, 16 }),
	dragon = plus(pair(18, { 2, 8 }, { 9, 15 }), { kind = "wing", side = 1, rows = { 2, 11 }, cols = { 0, 12 }, letters = "wWv", x = 11, y = 11 }),
	dragonling = plus(pair(17, { 5, 8 }, { 11, 14 }), { kind = "wing", side = 1, rows = { 6, 11 }, cols = { 1, 9 }, letters = "wW", x = 9, y = 11 }),
	bat = pair(6, { 1, 6 }, { 17, 22 }, "wing", 14),
	bee = { { kind = "wing", side = 1, rows = { 6, 10 }, cols = { 2, 17 }, letters = "xX", x = 12, y = 10 } },
	shark = { { kind = "tail", side = 1, rows = { 9, 19 }, cols = { 1, 4 }, x = 5, y = 12 } },
	crab = plus(plus(pair(17, { 2, 6 }, { 17, 21 }, "claw"), { kind = "claw", side = -1, rows = { 7, 11 }, cols = { 2, 6 }, x = 6, y = 11 }), { kind = "claw", side = 1, rows = { 7, 11 }, cols = { 17, 21 }, x = 17, y = 11 }),
	spider = pair(10, { 1, 4 }, { 20, 22 }, "claw"),
	scorpion = plus(pair(18, { 2, 4, 9, 10 }, { 6, 7, 12, 13 }, "claw"), { kind = "tail", side = 1, rows = { 6, 10 }, cols = { 2, 7 }, x = 5, y = 12 }),
}
do
	local bat = CUTS.bat
	bat[1].x, bat[1].y, bat[2].x, bat[2].y = 6, 10, 17, 10
end
local HIPS = { skirt = 20, hakama = 21 } :: { [string]: number }
local cuts: { [string]: { any } } = {}
function SpriteArt.pieces(look: string): { any }
	local known = cuts[look]
	if known then
		return known
	end
	local l = parse(look)
	local list: { any } = {}
	if l.beast then
		list = CUTS[l.beast] or list
	else
		if l.legs == "robe" then
			list[1] = { kind = "hem", tag = "legs", side = 1, rows = { 20, 23 }, cols = { 0, 23 }, x = 12, y = 20 }
		else
			list = pair(HIPS[l.legs] or 19, { 0, 11 }, { 12, 23 })
			list[1].tag, list[2].tag, list[1].x, list[2].x = "legs", "legs", 9.5, 14.5
		end
		if l.back ~= "none" then
			table.insert(list, 1, { kind = l.back, tag = "back", side = 1, rows = { 0, 23 }, cols = { 0, 23 }, x = 11, y = 12 })
		end
	end
	cuts[look] = list
	return list
end

-- Cuts one piece out of a finished drawing. n = 0 is what is left: the torso. The torso lies on
-- top, so a leg reaches a little under it, and "seam" draws the edge that shows once a leg moves.
local function cut(g: Grid, before: { number }, list: { any }, n: number, whole: Grid?): Grid
	local w, h = g.w, g.h
	local out = blank(w, h)
	local tags = g.tag :: { string }
	local id = table.create(w * h, -1)
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local i = y * w + x + 1
			if before[i] >= 0 then
				id[i] = 0
				for k, p in list do
					if y >= p.rows[1] and y <= p.rows[2] and (not p.tag or p.tag == tags[i]) and (not p.letters or p.letters:find(tags[i], 1, true)) then
						for c = 1, #p.cols, 2 do
							if x >= p.cols[c] and x <= p.cols[c + 1] then
								id[i] = k
							end
						end
					end
					if id[i] ~= 0 then
						break
					end
				end
			end
		end
	end
	local function near(i: number, x: number, y: number, k: number): boolean
		return x > 0 and id[i - 1] == k or x < w - 1 and id[i + 1] == k or y > 0 and id[i - w] == k or y < h - 1 and id[i + w] == k
	end
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local i = y * w + x + 1
			if n < 0 then
				local p = id[i] > 0 and list[id[i]]
				if p and (p.kind == "leg" or p.kind == "hem") and y > 0 and id[i - w] == 0 then
					out.px[i] = -n
				end
			elseif id[i] == n or before[i] < 0 and g.px[i] >= 0 and near(i, x, y, n) then
				out.px[i] = g.px[i]
				local p = list[n]
				if p and id[i] == n and y == p.rows[1] and (p.kind == "leg" or p.kind == "hem") then
					for up = 1, 2 do
						local j = i - up * w
						if j > 0 and id[j] == 0 then
							out.px[j] = g.px[i]
						end
					end
				end
			end
			if whole and whole.px[i] >= 0 then
				out.px[i] = whole.px[i]
			end
		end
	end
	return out
end

--[[ mode: nil, "silhouette" (undiscovered) or "flash" (hit). For battles a hero is drawn in
	pieces: "body" (without the front arm), "arm" (hand and held item on a 40x40 canvas with
	the hand in the middle, so it can be swung) and "item" (only the held item, centred).
	"bodyflash" and "armflash" are the white versions. "torso" is the body without its moving pieces,
	"seam" and "piece1", "piece2" ... are those (SpriteArt.pieces).
	evo 1 adds gold shoulders, evo 2 a gold outline as well. Every ten on top is one prestige,
	which dyes the outfit. ]]
function SpriteArt.character(look: string, variation: string?, evo: number?, mode: string?): Grid
	local l = parse(look)
	local rank = DYES[(evo or 0) // 10]
	local pal = palette(rank and rank[1] or LookSpec.colors[l.c1], rank and rank[2] or LookSpec.colors[l.c2])
	local piece = mode and (mode:match("^body") or mode:match("^arm") or mode:match("^item"))
	local loose = mode and (mode == "torso" and 0 or mode == "seam" and -1 or tonumber(mode:match("^piece(%d+)")))
	if loose and not l.beast then
		piece = "body"
	end
	local g = blank(SpriteArt.SIZE, SpriteArt.SIZE)
	if loose then
		g.tag = table.create(#g.px, "")
	end
	local stage = (evo or 0) % 10
	local shiftX, shiftY = 0, 0
	if (piece == "arm" or piece == "item") and not l.beast then
		local skin = LookSpec.skins[l.skin]
		pal.s, pal.S, pal.t = skin, mix(skin, 0xFFFFFF, 0.25), mix(skin, 0x7A2A3A, 0.28)
		if piece == "arm" then
			g = blank(SpriteArt.ARM, SpriteArt.ARM)
			shiftX, shiftY = 3, 4
		end
		local held = HeroArt.held[l.held]
		if l.held == "gloves" then
			held = { 16, 14, GLOVE }
		end
		if held then
			if piece == "item" then
				local w, h = 0, 0
				for row in (held[3] .. "\n"):gmatch("(.-)\n") do
					w, h = math.max(w, #row), h + 1
				end
				shiftX, shiftY = math.floor((g.w - w) / 2) - held[1], math.floor((g.h - h) / 2) - held[2]
			end
			draw(g, { held[1] + shiftX, held[2] + shiftY, held[3] }, pal)
		end
		if piece == "arm" and l.held == "none" then
			local sleeve = blank(SpriteArt.SIZE, SpriteArt.SIZE)
			draw(sleeve, HeroArt.top[l.top], pal)
			for y = 15, 16 do
				for x = 16, 17 do
					g.px[(y + shiftY) * g.w + x + shiftX + 1] = sleeve.px[y * sleeve.w + x + 1]
				end
			end
		elseif piece == "arm" and l.held ~= "gloves" then
			draw(g, { 16 + shiftX, 15 + shiftY, "ss\nSs" }, pal)
		end
	elseif l.beast then
		draw(g, CreatureArt[l.beast], pal)
	else
		local skin, hair = LookSpec.skins[l.skin], LookSpec.colors[l.hairColor]
		pal.s, pal.S, pal.t = skin, mix(skin, 0xFFFFFF, 0.25), mix(skin, 0x7A2A3A, 0.28)
		pal.h, pal.H, pal.j = hair, light(hair), dark(hair)
		local legs = HeroArt.matching[l.top] and dark(pal.p) or (l.c2 ~= "white" and l.c2 ~= "cream" and l.c2 ~= "silver") and mix(dark(pal.w), 0x2B2F55, 0.35) or 0x46507A
		pal.l, pal.L = legs, dark(legs)
		if l.back ~= "none" then
			draw(g, HeroArt.back[l.back], pal, nil, "back")
		end
		draw(g, HeroArt.legs[l.legs], pal, nil, "legs")
		local under = piece == "body" and table.clone(g.px) or nil
		local underTag = g.tag and table.clone(g.tag)
		draw(g, HeroArt.top[l.top], pal)
		if under then -- the front hand belongs to the "arm" piece
			for y = 15, 16 do
				for x = 16, 17 do
					local i = y * g.w + x + 1
					g.px[i] = under[i]
					if underTag then
						(g.tag :: { string })[i] = underTag[i]
					end
				end
			end
		end
		if stage >= 1 then
			draw(g, { 6, 12, ".yY......Yy.\nyY........Yo\n" }, pal)
		end
		draw(g, HeroArt.head, pal)
		if l.face ~= "none" then
			draw(g, HeroArt.face[l.face], pal)
		end
		local hat = l.hat ~= "none" and HeroArt.hat[l.hat] or nil
		if l.hair ~= "none" and not (hat and hat.cover == 24) then
			draw(g, HeroArt.hair[l.hair], pal, hat and hat.cover)
		end
		if hat then
			draw(g, hat, pal)
		end
		if piece == "body" then
			if l.held == "gloves" then
				draw(g, { 4, 14, GLOVE }, pal)
			end
		elseif l.held ~= "none" then
			draw(g, HeroArt.held[l.held], pal)
			if l.held ~= "gloves" then
				draw(g, { 16, 15, "ss\nSs" }, pal)
			end
		end
	end
	local finish = variation and finishes[variation]
	local list = loose and SpriteArt.pieces(look) or {}
	local whole: Grid? = nil
	if loose and list[loose] and list[loose].tag == "back" then -- what hides behind the hero is drawn as well
		whole = blank(g.w, g.h)
		draw(whole :: Grid, HeroArt.back[l.back], pal)
		for i, c in (whole :: Grid).px do
			if finish and c >= 0 then
				(whole :: Grid).px[i] = finish.fn(c, (i - 1) % g.w, (i - 1) // g.w)
			end
		end
	end
	if finish then
		for y = 0, g.h - 1 do
			for x = 0, g.w - 1 do
				local i = y * g.w + x + 1
				if g.px[i] >= 0 then
					g.px[i] = finish.fn(g.px[i], x - shiftX, y - shiftY)
				end
			end
		end
	end
	local before = loose and table.clone(g.px)
	local edge = stage >= 2 and 0xF2BE2E or finish and finish.outline or rank and rank[3] or SpriteArt.OUTLINE
	outline(g, edge)
	if loose and before then
		return cut(g, before, list, loose < 0 and -edge or loose, whole)
	end
	local flat = mode and (mode:find("flash$") and 0xFFFFFF or mode == "silhouette" and 0x3A3158)
	if flat then
		local c = flat
		for i, v in g.px do
			if v >= 0 then
				g.px[i] = c
			end
		end
	end
	return g
end

local function measure(rows: string): (number, number)
	local w, h = 0, 0
	for row in (rows .. "\n"):gmatch("(.-)\n") do
		w = math.max(w, #row)
		h += 1
	end
	return w, h
end

-- Icons are centred on a square so they line up in slots.
function SpriteArt.icon(name: string, c1: number, c2: number?): Grid
	local rows = IconArt[name] or IconArt.question
	local w, h = measure(rows)
	local size = 16
	local g = blank(size, size)
	draw(g, { math.floor((size - w) / 2), math.floor((size - h) / 2), rows }, palette(c1, c2 or 0xF2F2F7))
	outline(g, SpriteArt.OUTLINE)
	return g
end

function SpriteArt.scene(name: string, c1: number, c2: number, outlined: boolean?): Grid
	local rows = SceneArt[name]
	local w, h = measure(rows)
	local g = blank(w + 2, h + 2)
	draw(g, { 1, 1, rows }, palette(c1, c2))
	if outlined then
		outline(g, SpriteArt.OUTLINE)
	end
	return g
end

return SpriteArt
