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

export type Grid = { w: number, h: number, px: { number } }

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

local function draw(g: Grid, part: { any }, pal: { [string]: number }, fromRow: number?)
	local x0, y = part[1], part[2]
	for row in (part[3] .. "\n"):gmatch("(.-)\n") do
		if y >= 0 and y < g.h and (not fromRow or y >= fromRow) then
			for i = 1, #row do
				local x = x0 + i - 1
				local c = pal[row:sub(i, i)]
				if c and x >= 0 and x < g.w then
					g.px[y * g.w + x + 1] = c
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

--[[ mode: nil, "silhouette" (undiscovered) or "flash" (hit). For battles a hero is drawn in
	pieces: "body" (without the front arm), "arm" (hand and held item on a 40x40 canvas with
	the hand in the middle, so it can be swung) and "item" (only the held item, centred).
	"bodyflash" and "armflash" are the white versions.
	evo 1 adds gold shoulders, evo 2 a gold outline as well. Every ten on top is one prestige,
	which dyes the outfit. ]]
function SpriteArt.character(look: string, variation: string?, evo: number?, mode: string?): Grid
	local l = parse(look)
	local rank = DYES[(evo or 0) // 10]
	local pal = palette(rank and rank[1] or LookSpec.colors[l.c1], rank and rank[2] or LookSpec.colors[l.c2])
	local piece = mode and (mode:match("^body") or mode:match("^arm") or mode:match("^item"))
	local g = blank(SpriteArt.SIZE, SpriteArt.SIZE)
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
			draw(g, HeroArt.back[l.back], pal)
		end
		draw(g, HeroArt.legs[l.legs], pal)
		local under = piece == "body" and table.clone(g.px) or nil
		draw(g, HeroArt.top[l.top], pal)
		if under then -- the front hand belongs to the "arm" piece
			for y = 15, 16 do
				for x = 16, 17 do
					local i = y * g.w + x + 1
					g.px[i] = under[i]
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
	outline(g, stage >= 2 and 0xF2BE2E or finish and finish.outline or rank and rank[3] or SpriteArt.OUTLINE)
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
