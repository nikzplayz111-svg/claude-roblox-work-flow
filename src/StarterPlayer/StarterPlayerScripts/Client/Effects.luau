--!strict
--[[
	Everything that flies, flashes and explodes in a battle: pixels, streaks, rings, shots,
	lightning, falling things and numbers. One Effects.new per layer. All pieces are pooled,
	and the amount drops by itself when the frame rate does.

	The shapes of blows are films: small pixel animations, drawn frame by frame (Films.lua).
	fx.film(name, reach, x, y, colour, { dir, wait, life, z })

	fx.attack(style, ...)  a basic attack landing      fx.shoot(style, ...)  a shot on its way
	fx.play(vfx, ...)      a skill landing             fx.omen(vfx, ...)     what comes before it
]]
local Theme = require(script.Parent.Theme)
local UI = require(script.Parent.UI)
local Sprite = require(script.Parent.Sprite)
local Sfx = require(script.Parent.Sfx)
local Films = require(script.Parent.Films)

local Effects = {}

local MAX_BITS, MAX_LINES, MAX_RINGS, MAX_SHOTS, MAX_TEXT, MAX_GLOWS = 300, 90, 16, 9, 26, 9
local hex = Theme.hex
local WHITE = Color3.new(1, 1, 1)

-- Main and second colour per basic-attack style.
Effects.styleColor = {
	slash = 0xDDEBFF, smash = 0xE8C39A, stab = 0xCBD7E6, punch = 0xFFD9A0, kick = 0xFFB86B, claw = 0xFF6B5A, bite = 0xF6F0DE, arrow = 0xE8C547, laser = 0xFF5A7A, bolt = 0x7FE3FF,
	orb = 0xB08CFF, spark = 0xFFE55A, flame = 0xF0833A, ice = 0x9FF0FF, water = 0x4FA4F7, leaf = 0x8FD14F, star = 0xFFE27A, note = 0xFF9ED2, book = 0xD9C6A0, coin = 0xF2BE2E, ball = 0xE8783A,
	puck = 0x55556B, card = 0xE0506A, wrench = 0xB4BDCC,
} :: { [string]: number }

-- Projectile pictures, one or more frames each. w hot, l light, c colour, d dark, k ink.
local SHAPES: { [string]: { { string } } } = {
	arrow = { { "ll.........d..", ".lw........cl.", "..dcdcdcdcdwwl", ".lw........cl.", "ll.........d.." } },
	orb = {
		{ "c..ccc...", "..clllcc.", ".cllwwlc.", "cclwwwlcd", ".clwwwlcd", "ccllwllcd", "..clllcd.", "c..cccd..", ".....d..." },
		{ ".........", "..cccc..c", ".cclllcc.", ".clwwwlcd", "cclwwwlcd", ".clwwwlcd", "c.cllccd.", "...cccd..", ".c......." },
	},
	flame = {
		{ "...c....ccc..", "c....cccllcc.", "..cccllwwwlcc", ".c.cclwwwwwlc", "...ccllwwwwlc", ".c...cccllcc.", "...c....ccc.." },
		{ ".c....c.ccc..", "...c.ccclllc.", "c..cccllwwwlc", "..ccclwwwwwlc", "c....clwwwlcc", "..c.ccccllcc.", "......c.ccc.." },
	},
	shard = { { "....llllc.....", ".llwwwwwlcc...", "lwwwwwwwwwwlcc", ".ddcccccccdd..", "....dddd......" } },
	drop = { { "....cccc..", "..cccllwc.", "cccccclwwc", "..ccccclc.", "....dddd.." } },
	leaf = { { "......cccl", "...cccclcl", ".ccclllccc", "cclcccccc.", "dccccccd..", "d.dddd....", "d........." } },
	star = {
		{ "....l....", "....l....", "...lwl...", "..lwwwl..", "llwwwwwcc", "..lwwwc..", "...cwc...", "....c....", "....c...." },
		{ ".l.....l.", "lwl...lwc", ".lwl.lwc.", "..lwwwc..", "...www...", "..cwwwc..", ".cwc.cwd.", "cwc...cwd", ".c.....d." },
	},
	note = { { "...kkkkkk.", "...klllck.", "...kcccck.", "...kck.kck", "...kck.kck", ".kkkck.kck", "kllckkkkck", "kccckkllck", ".kkk.kccck", "......kkk." } },
	page = { { "kkkkkkk..", "kwwwwwlk.", "kwddddwlk", "kwwwwwwwk", "kwdddddwk", "kwwwwwwwk", "kwddddwwk", "kwwwwwwwk", "kwdddwwwk", "kkkkkkkkk" } },
	coin = {
		{ "..kkkkk..", ".klllcck.", "klwclccck", "klclcccdk", "klclcccdk", "klclcccdk", "kccccccdk", ".kcccddk.", "..kkkkk.." },
		{ "...kkk...", "..klcck..", "..kwccdk.", "..klccdk.", "..klccdk.", "..klccdk.", "..kccddk.", "..kccdk..", "...kkk..." },
		{ "...kk....", "...klk...", "...kwdk..", "...kldk..", "...kldk..", "...kldk..", "...kcdk..", "...kdk...", "...kk...." },
	},
	ball = { { "..kkkkk..", ".kllkcck.", "klwckccck", "klcckccck", "kkkkkkkkk", "kccckccdk", "kccckccdk", ".kcckddk.", "..kkkkk.." } },
	puck = { { "..kkkkkkk..", ".klllllllk.", "kccccccccck", "kdddddddddk", ".kkkkkkkkk." } },
	card = { { "kkkkkkk", "kcwwwwk", "kwwwwwk", "kwwcwwk", "kwcccwk", "kwcccwk", "kwwcwwk", "kwwwwwk", "kwwwwck", "kkkkkkk" } },
	wrench = { { ".kk......kk.", "klk.....klk.", "klckkkkkklck", "kllllllllcck", ".kcccccccck.", "..kkkkkkkcck", ".........kck", "..........kk" } },
	plus = { { "..ccc..", "..lwc..", "cclwccc", "lwwwwwc", "cclwccc", "..lwc..", "..ccc.." } },
	up = { { "...w...", "..lwl..", ".lwwwl.", "lwwcwwl", "cc.c.cc", "...c...", "..ccc..", ".cc.cc." } },
	rock = { { "...kkkkk...", "..kllllckk.", ".klwllcccck", "klwllccckck", "kllcccckccd", "klcckcccccd", "kcckccccddk", "kccccccddck", ".kccdddddk.", "..kkddkkk..", "....kk....." } },
}
-- These stay upright instead of pointing where they fly.
local UPRIGHT = { note = true, plus = true, up = true, coin = true } :: { [string]: boolean }

--[[ How a basic shot flies. n = how many, gap = seconds between them, arc = height,
	spin = degrees per second, wave = sideways wobble, trail = pixels left behind,
	low = slides along the floor, back = returns to the thrower. ]]
local FLIGHT: { [string]: any } = {
	arrow = { shape = "arrow", time = 0.16, arc = 8, trail = 1 },
	orb = { shape = "orb", time = 0.24, arc = 16, trail = 2, pulse = true, wave = 5 },
	flame = { shape = "flame", time = 0.22, arc = 14, trail = 3, pulse = true, rise = true },
	ice = { shape = "shard", time = 0.18, n = 3, gap = 0.04, fan = 26, trail = 1 },
	water = { shape = "drop", time = 0.22, n = 4, gap = 0.03, arc = 34, trail = 1 },
	leaf = { shape = "leaf", time = 0.24, n = 3, gap = 0.04, wave = 16, spin = 720, fan = 14 },
	star = { shape = "star", time = 0.22, n = 2, gap = 0.06, spin = 900, arc = 12, trail = 1 },
	note = { shape = "note", time = 0.28, n = 3, gap = 0.05, wave = 18, trail = 1 },
	book = { shape = "page", time = 0.24, n = 3, gap = 0.04, spin = 540, fan = 22 },
	coin = { shape = "coin", time = 0.22, n = 3, gap = 0.04, spin = 1080, arc = 30 },
	ball = { shape = "ball", time = 0.24, spin = 900, arc = 34, bounce = true, trail = 1 },
	puck = { shape = "puck", time = 0.16, low = true, trail = 2, bounce = true },
	card = { shape = "card", time = 0.2, n = 3, gap = 0.035, spin = 1080, fan = 30 },
	wrench = { shape = "wrench", time = 0.22, spin = 1200, arc = 10, back = true },
	bolt = { time = 0 }, spark = { time = 0 }, laser = { time = 0 },
}

--[[ Pictures that pop up where a blow or a skill lands. 11 x 11 pixels each:
	c main colour, w light, d dark, k ink. ]]
local STAMPS: { [string]: { string } } = {
	boom = { "....c...cc.", "cc..cc.cc..", ".cccccccc..", "..ccwwwcccc", ".ccwwwwwcc.", "cccwwwwwccc", ".ccwwwwwcc.", "ccccwwwcc..", "..cccccccc.", "..cc.cc..cc", ".cc...c...." },
	spark = { ".....c.....", ".....c.....", ".....w.....", "....cwc....", "...cwwwc...", "ccwwwwwwwcc", "...cwwwc...", "....cwc....", ".....w.....", ".....c.....", ".....c....." },
	flake = { "....c.c....", ".c...c...c.", "..c..w..c..", "...c.w.c...", "c...www...c", ".cwwwwwwwc.", "c...www...c", "...c.w.c...", "..c..w..c..", ".c...c...c.", "....c.c...." },
	flame = { "....c......", "....cc.....", "..c.ccc....", "..cccccc.c.", ".ccccccccc.", ".cccwwcccc.", "cccwwwwcccc", "ccwwwwwwccc", "ccwwwwwwcc.", ".ccwwwwcc..", "...cccc...." },
	bolt = { "......cccc.", ".....cwwc..", "....cwwc...", "...cwwc....", "..cwwwccc..", "..cccwwwc..", "....cwwc...", "...cwwc....", "...cwc.....", "..cwc......", "..cc......." },
	skull = { "..wwwwwww..", ".wwwwwwwww.", ".wwwwwwwww.", ".wkkwwwkkw.", ".wkckwkckw.", ".wkkwwwkkw.", ".wwwwkwwww.", "..wwkkkww..", "..ccccccc..", "..w.w.w.w..", "..w.w.w.w.." },
	puff = { "...cccc....", "..cwwwcccc.", ".cwwwcccccc", "ccwwcccccdc", "cwwcccccddc", "cccccccddd.", ".cccccdddc.", "..ccd.ddd.." },
	rune = { "...ccccc...", "..c..w..c..", ".c..w.w..c.", "c..w...w..c", "cwwwwwwwwwc", "c.ww...ww.c", "c..w...w..c", "c.wwwwwww.c", ".cw..w..wc.", "..c..w..c..", "...ccccc..." },
	swirl = { "...ccccc...", ".ccwwwwwcc.", ".cw.....wc.", "cw..ccc..wc", "cw.cwwwc..c", "cw.cw.wc..c", "c..cw..c.wc", "c...ccc.wc.", ".c.....wc..", ".ccwwwwc...", "...cccc...." },
	eye = { "...........", "....ccc....", "..ccwwwcc..", ".cwwkkkwwc.", "cwwkkckkwwc", "cwwkcckkwwc", "cwwkkkkkwwc", ".cwwkkkwwc.", "..ccwwwcc..", "....ccc....", "..........." },
	shield = { ".cccccccccc", ".cwwwwccccc", ".cwwwcccccd", ".cwwccccccd", ".cwcccccccd", ".cccccccccd", ".ccccccccdd", "..cccccccd.", "...cccccdd.", "....cccdd..", "......c...." },
	splash = { "c....c....c", "....cwc....", ".c...c...c.", "cwc.....cwc", ".cc..c..cc.", ".cwc.c.cwc.", "..cwcccwc..", "..cwwwwwc..", ".ccwwwwwcc.", "..ccccccc.." },
	bubble = { "...ccccc...", "..c.....c..", ".c..ww...c.", "c..w......c", "c..w......c", "c.........c", "c......w..c", ".c....w..c.", "..c.....c..", "...ccccc..." },
	gear = { "....ccc....", ".cc.cwc.cc.", ".cwcwwwcwc.", "..cwwcwwc..", "ccwwc.cwwcc", "cwwc...cwwc", "ccwwc.cwwcc", "..cwwcwwc..", ".cwcwwwcwc.", ".cc.cwc.cc.", "....ccc...." },
	crown = { "...........", "c....c....c", "cc..ccc..cc", "cwc.cwc.cwc", "cwwcwwwcwwc", "cwwwwwwwwwc", "cwwwwwwwwwc", "cdddddddddc", "ccccccccccc" },
}
-- Same-coloured runs become one frame each: { x, y, w, h, tone }.
local stampParts: { [string]: { { any } } } = {}

-- Twice as big without fat pixels: corners are rounded by looking at the neighbours.
local function double(rows: { string }): { string }
	local function at(x: number, y: number): string
		local row = rows[y]
		local c = row and x > 0 and row:sub(x, x) or "."
		return c == "" and "." or c
	end
	local out = {}
	for y = 1, #rows do
		local top, low = {}, {}
		for x = 1, #rows[1] do
			local p, a, b, c, d = at(x, y), at(x, y - 1), at(x + 1, y), at(x - 1, y), at(x, y + 1)
			top[x] = (c == a and c ~= d and a ~= b and a or p) .. (a == b and a ~= c and b ~= d and b or p)
			low[x] = (d == c and d ~= b and c ~= a and c or p) .. (b == d and b ~= a and d ~= c and d or p)
		end
		table.insert(out, table.concat(top))
		table.insert(out, table.concat(low))
	end
	return out
end

-- scale is 1, 2 or 4.
local function partsOf(name: string, picture: { string }, scale: number): { { any } }
	name ..= scale
	local known = stampParts[name]
	if known then
		return known
	end
	for _ = 1, scale // 2 do
		picture = double(picture)
	end
	local out: { { any } } = {}
	local open: { [string]: any } = {}
	for y, row in picture do
		local x = 1
		local still: { [string]: any } = {}
		while x <= #row do
			local tone, from = row:sub(x, x), x
			while x <= #row and row:sub(x, x) == tone do
				x += 1
			end
			if tone ~= "." then
				local id = from .. "," .. x .. tone
				local up = open[id]
				if up then
					up[4] += 1
				else
					up = { from - 1, y - 1, x - from, 1, tone }
					table.insert(out, up)
				end
				still[id] = up
			end
		end
		open = still
	end
	stampParts[name] = out
	return out
end

-- Seconds between letting go and the hit.
function Effects.flight(style: string): number
	local f = FLIGHT[style] or FLIGHT.orb
	return f.time + ((f.n or 1) - 1) * (f.gap or 0) * 0.5
end

-- Pictures that became films, and how far one reaches compared to the picture.
local FILM_OF: { [string]: { any } } = { boom = { "boom", 0.42 }, spark = { "hit", 0.5 }, flame = { "flame", 0.42 }, splash = { "splash", 0.36 }, bolt = { "zap", 0.42 }, puff = { "dust", 0.6 }, flake = { "glint", 0.5 }, rune = { "sigil", 0.5 }, swirl = { "vortex", 0.5 } }
local REACH = { 8, 12, 16, 22, 28, 36, 48, 60 }
-- These look the same from both sides, so left and right share them.
local SAME = { boom = true, dust = true, crack = true, flame = true, ice = true, splash = true, zap = true, magic = true, glint = true, ring = true, circle = true, sigil = true, vortex = true, aura = true, crit = true, jaws = true } :: { [string]: boolean }
local MAX_BOXES = 24000
-- With low effects only the blow itself is drawn, small, and never more than a few at once.
local PLAIN = { down = true, up = true, sweep = true, chop = true, heel = true, lance = true, claws = true, jaws = true, cut1 = true, hit = true, hit2 = true, crit = true, boom = true, flame = true, ice = true, splash = true, zap = true, magic = true } :: { [string]: boolean }
local LOW_REACH, LOW_FILMS = 14, 6

-- A colour with its light and its shadow. Shadows lean to violet, like in good pixel art.
local ramps: { [Color3]: { [string]: Color3 } } = {}
local function ramp(c: Color3): { [string]: Color3 }
	local known = ramps[c]
	if known then
		return known
	end
	local h, s, v = c:ToHSV()
	local way = (0.72 - h + 0.5) % 1 - 0.5
	local function shade(turn: number, light: number): Color3
		return Color3.fromHSV((h + way * turn) % 1, math.min(s + turn * 0.5, 1), v * light)
	end
	local made = { w = c:Lerp(WHITE, 0.88), l = c:Lerp(WHITE, 0.45), c = c, d = shade(0.16, 0.66), k = shade(0.3, 0.34) }
	ramps[c] = made
	return made
end

-- Works out all films beforehand, a few thousandths of a second at a time.
local prepared = false
function Effects.prepare()
	if prepared then
		return
	end
	prepared = true
	task.spawn(function()
		local began = os.clock()
		for _, r in { 12, 16, 8, 22, 28, 36 } do
			for _, name in Films.names() do
				local film = Films.get(name, r)
				for i = 1, #film do
					Films.boxes(film, i)
					if os.clock() - began > 0.003 then
						task.wait()
						began = os.clock()
					end
				end
			end
		end
	end)
end

function Effects.new(layer: Instance): any
	local self: any = { shake = 0, q = 1, px = 3, calm = false } -- calm: a big crowd, so less of everything
	local films: { [string]: { any } } = {}
	local boxes = 0
	local built = 0 -- boxes made in this step
	local playing = 0 -- films running in this step
	local bits, lines, rings, texts, glows = {}, {}, {}, {}, {}
	local stamps: { [string]: { any } } = {}
	local stampAt: { [string]: number } = {}
	local shots: { [string]: { any } } = {}
	local cursor: { [string]: number } = {}
	local nb, nl, nr, nt, ng = 0, 0, 0, 0, 0
	local queue: { any } = {}
	local slowFrames = 0

	local function amount(n: number): number
		return math.max(math.floor(n * self.q * (UI.low and 0.3 or UI.motion and 1 or 0.35) + 0.5), 1)
	end
	self.amount = amount

	local function take(pool: { any }, n: number, max: number, make: () -> any): (any, number)
		n = n % max + 1
		local o = pool[n]
		if not o then
			o = make()
			pool[n] = o
		end
		return o, n
	end

	-- Runs fn after some battle time.
	function self.after(delay: number, fn: (...any) -> (), ...: any)
		if delay <= 0 then
			fn(...)
		else
			table.insert(queue, { t = delay, fn = fn, args = table.pack(...) })
		end
	end

	-- pieces ------------------------------------------------------------------------
	-- wait hides it for a moment; shrink makes it melt away instead of popping.
	function self.bit(x: number, y: number, vx: number, vy: number, g: number, life: number, size: number, color: Color3, wait: number?, shrink: boolean?)
		local b
		b, nb = take(bits, nb, MAX_BITS, function()
			return { f = UI.frame(layer, { 0, 0, 3, 3 }, Theme.text, { ZIndex = 320, Visible = false }) }
		end)
		b.x, b.y, b.vx, b.vy, b.g, b.life, b.size, b.age, b.on, b.shrink = x, y, vx, vy, g, life, size, -(wait or 0), true, shrink
		b.now = size
		b.f.BackgroundColor3 = color
		b.f.Size = UDim2.fromOffset(size, size)
		b.f.Visible = false
	end

	--[[ A straight streak centred on x, y. mode: "thin" collapses to nothing, "out" also slides
		along its own direction (speed), "grow" shoots up to full length first. ]]
	function self.line(x: number, y: number, angle: number, length: number, thick: number, color: Color3, life: number, mode: string?, speed: number?, wait: number?, z: number?)
		local o
		o, nl = take(lines, nl, MAX_LINES, function()
			return { f = UI.frame(layer, { 0, 0, 1, 1 }, WHITE, { ZIndex = 316, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5) }) }
		end)
		o.x, o.y, o.a, o.len, o.thick, o.life, o.mode, o.speed, o.age, o.on = x, y, angle, length, thick, life, mode or "thin", speed or 0, -(wait or 0), true
		o.f.BackgroundColor3 = color
		o.f.Rotation = math.deg(angle)
		o.f.ZIndex = z or 316
		o.f.Visible = false
	end

	function self.ring(x: number, y: number, r: number, color: Color3, life: number?, inward: boolean?, wait: number?)
		if UI.low then
			return
		elseif r / self.px <= REACH[#REACH] + 1 then
			self.film("ring", r / self.px, x, y, color, { life = life, wait = wait, back = inward, z = 200 })
			return
		end
		local o
		o, nr = take(rings, nr, MAX_RINGS, function()
			local f = UI.frame(layer, { 0, 0, 1, 1 }, nil, { ZIndex = 200, AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
			UI.new("UICorner", f, { CornerRadius = UDim.new(0.5, 0) })
			return { f = f, s = UI.new("UIStroke", f, { Thickness = 4 }) }
		end)
		o.s.Color = color
		o.f.Position = UDim2.fromOffset(x, y)
		o.r, o.age, o.life, o.inward, o.on = r, -(wait or 0), life or 0.35, inward, true
		o.f.Visible = false
	end

	-- Light on the place behind the fighters: three soft discs that flare up and die down.
	local SOFT = { { 1, 0.13 }, { 0.68, 0.17 }, { 0.38, 0.26 } } -- size and strength
	function self.glow(x: number, y: number, r: number, color: Color3, life: number, wait: number?)
		if UI.low or self.q < 0.6 then
			return
		end
		local o
		o, ng = take(glows, ng, MAX_GLOWS, function()
			local f = UI.frame(layer, { 0, 0, 1, 1 }, nil, { ZIndex = 5, AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
			local discs = {}
			for i, s in SOFT do
				local disc = UI.frame(f, { 0, 0, 1, 1 }, WHITE, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(s[1], s[1]) })
				UI.new("UICorner", disc, { CornerRadius = UDim.new(0.5, 0) })
				discs[i] = disc
			end
			return { f = f, discs = discs }
		end)
		for i, disc in o.discs do
			disc.BackgroundColor3 = i == 3 and color:Lerp(WHITE, 0.5) or color
			disc.BackgroundTransparency = 1
		end
		o.f.Position, o.f.Visible = UDim2.fromOffset(x, y), false
		o.r, o.life, o.age, o.on = r, life, -(wait or 0), true
	end

	-- Streaks shooting out in all directions, the longest first.
	function self.rays(x: number, y: number, r: number, color: Color3, n: number, wait: number?)
		n = amount(n)
		local turn = math.random() * 6
		for i = 1, n do
			local a = turn + i / n * math.pi * 2 + (math.random() - 0.5) * 0.3
			local len = r * (0.35 + math.random() * 0.4)
			self.line(x + math.cos(a) * r * 0.3, y + math.sin(a) * r * 0.3, a, len, math.random(1, 2) * self.px, i % 3 == 0 and WHITE or color, 0.2 + math.random() * 0.08, "out", r * 3, wait)
		end
	end

	-- Sparks that keep rising from a spot for a while.
	function self.embers(x: number, y: number, w: number, color: Color3, n: number, time: number)
		for i = 1, amount(n) do
			self.bit(x + math.random(-w, w), y + math.random(-6, 6), math.random(-16, 16), -math.random(36, 110), -30, 0.4 + math.random() * 0.4, math.random(1, 2) * 3, i % 4 == 0 and WHITE or color, math.random() * time, true)
		end
	end

	-- Light rushing together at a point, before something big.
	function self.gather(x: number, y: number, r: number, color: Color3, n: number, time: number)
		for i = 1, amount(n) do
			local a, d = math.random() * math.pi * 2, r * (0.6 + math.random() * 0.5)
			local late = math.random() * time * 0.5
			local fly = time - late
			self.bit(x + math.cos(a) * d, y + math.sin(a) * d * 0.8, -math.cos(a) * d / fly, -math.sin(a) * d * 0.8 / fly, 0, fly, math.random(1, 3) * 3, i % 3 == 0 and WHITE or color, late, true)
		end
		self.glow(x, y, r * 0.7, color, time * 1.3)
	end

	--[[ Plays a film once at x, y. r is its reach in pixels of the art; films on the floor
		stand on y. o: dir (-1 mirrors it), wait, life (seconds for all of it), z, back. ]]
	function self.film(name: string, r: number, x: number, y: number, color: Color3, o: any?)
		if UI.low then
			if name == "whirl" then
				name = "sweep"
			end
			if not PLAIN[name] or playing >= LOW_FILMS then
				return
			end
			r = math.min(r, LOW_REACH)
		end
		r = math.min(r, name == "ring" and 60 or 36)
		o = o or {}
		local left = (o.dir or 1) < 0 and not SAME[name]
		local reach = REACH[#REACH]
		for _, step in REACH do
			if r <= step + 1 then
				reach = step
				break
			end
		end
		local key = name .. reach .. (left and "<" or ">") .. self.px
		local pool = films[key]
		if not pool then
			pool = {}
			films[key] = pool
		end
		local a: any = nil
		for _, other in pool do
			if not other.on then
				a = other
				break
			elseif not a or other.age > a.age then
				a = other
			end
		end
		if not a or a.on and #pool < 4 then
			a = { f = UI.frame(layer, { 0, 0, 1, 1 }, nil, { Visible = false }), frames = {}, film = Films.get(name, reach) }
			a.total = 0
			for i = 1, #a.film do
				a.total += a.film[i][1]
			end
			table.insert(pool, a)
		elseif a.shown then
			a.shown.f.Visible = false
		end
		a.used = os.clock()
		a.on, a.age, a.color, a.shown, a.flip, a.back = true, -(o.wait or 0), color, nil, left, o.back
		a.speed = o.life and a.total / o.life or 1
		local px = self.px
		a.f.Position = UDim2.fromOffset(math.floor(x / px + 0.5) * px, math.floor(y / px + 0.5) * px)
		a.f.ZIndex = o.z or (name == "crack" or name == "circle") and 6 or 314
		a.f.Visible = false
	end

	-- Shows the frame of a film that belongs to its age. Boxes are made when first needed.
	local function stepFilm(a: any, dt: number)
		a.age += dt * (a.age < 0 and 1 or a.speed)
		if a.age < 0 then
			return
		elseif a.age >= a.total then
			a.on, a.f.Visible = false, false
			return
		end
		local at, i = a.age, 1
		while at >= a.film[i][1] and i < #a.film do
			at -= a.film[i][1]
			i += 1
		end
		if a.back then
			i = #a.film + 1 - i
		end
		local frame = a.frames[i]
		if frame and frame == a.shown then
			return
		end
		if not frame then
			if built > 160 then
				return -- enough new drawings for one step; this one keeps its last picture
			end
			local px = self.px
			frame = { f = UI.frame(a.f, { 0, 0, 1, 1 }), parts = {} }
			for n, b in Films.boxes(a.film, i) do
				local box = Instance.new("Frame")
				box.BorderSizePixel = 0
				box.Position = UDim2.fromOffset((a.flip and -b[1] - b[3] or b[1]) * px, b[2] * px)
				box.Size = UDim2.fromOffset(b[3] * px, b[4] * px)
				box.Parent = frame.f
				frame.parts[n] = { box, b[5] }
			end
			boxes += #frame.parts
			built += #frame.parts
			a.frames[i] = frame
		end
		if frame.color ~= a.color then
			frame.color = a.color
			local tones = ramp(a.color)
			for _, part in frame.parts do
				part[1].BackgroundColor3 = tones[part[2]]
			end
		end
		if a.shown then
			a.shown.f.Visible = false
		end
		frame.f.Visible, a.f.Visible, a.shown = true, true, frame
	end

	--[[ Pops a picture up. size is its width in pixels. o: life, wait, spin (degrees per
		second), angle, vx, vy, z. ]]
	function self.stamp(shape: string, x: number, y: number, size: number, color: Color3, o: any?)
		o = o or {}
		local film = FILM_OF[shape]
		if film then
			self.film(film[1], size * film[2] / self.px, x, Films.onFloor[film[1]] and y + size * 0.4 or y, color, { wait = o.wait, z = o.z, life = (shape == "rune" or shape == "swirl") and o.life or nil, dir = (o.angle or 0) < 0 and -1 or 1 })
			return
		end
		local scale = size / self.px / 11
		scale = scale >= 2.8 and 4 or scale >= 1.5 and 2 or 1
		size = scale * 11 * self.px
		local picture, side = STAMPS[shape], scale * 11
		local name = shape
		shape ..= scale
		local pool = stamps[shape]
		if not pool then
			pool = {}
			stamps[shape] = pool
		end
		local s
		s, stampAt[shape] = take(pool, stampAt[shape] or 0, 6, function()
			local f = UI.frame(layer, { 0, 0, 1, 1 }, nil, { AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
			local parts = {}
			for i, r in partsOf(name, picture, scale) do
				local c = UI.frame(f, { 0, 0, 1, 1 }, WHITE)
				c.Position, c.Size = UDim2.fromScale(r[1] / side, r[2] / side), UDim2.fromScale(r[3] / side, r[4] / side)
				parts[i] = { c, r[5] }
			end
			return { f = f, parts = parts }
		end)
		if s.color ~= color then
			s.color = color
			local tone = { c = color, w = color:Lerp(WHITE, 0.75), d = color:Lerp(Theme.ink, 0.45), k = Theme.ink } :: { [string]: Color3 }
			for _, part in s.parts do
				part[1].BackgroundColor3 = tone[part[2]]
			end
		end
		s.x, s.y, s.vx, s.vy, s.size, s.life = x, y, o.vx or 0, o.vy or 0, size, o.life or 0.3
		s.age, s.angle, s.spin, s.on, s.shown = -(o.wait or 0), o.angle or 0, o.spin or 0, true, 0
		s.f.ZIndex = o.z or 314
		s.f.Visible = false
	end

	--[[ A flying picture. p: x, y, tx, ty, time, color, arc, spin, wave, trail, size, wait,
		look = { look, variation } to throw a held item, done = called on arrival. ]]
	function self.fly(shape: string, p: any)
		local scale = (p.size or 1) >= 1.8 and 2 or 1
		local key = p.look and "item" or shape .. scale
		local pool = shots[key]
		if not pool then
			pool = {}
			shots[key] = pool
		end
		local o
		o, cursor[key] = take(pool, cursor[key] or 0, MAX_SHOTS, function()
			if key == "item" then
				return { f = Sprite.label(layer, { ZIndex = 312, AnchorPoint = Vector2.new(0.5, 0.5), Visible = false }), base = 48 }
			end
			local picture = SHAPES[shape]
			local w, h = #picture[1][1] * scale, #picture[1] * scale
			local f = UI.frame(layer, { 0, 0, w * self.px, h * self.px }, nil, { ZIndex = 312, AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
			local parts, frames = {}, {}
			for n, rows in picture do
				frames[n] = UI.frame(f, { 0, 0, 1, 1 }, nil, { Size = UDim2.fromScale(1, 1), Visible = n == 1 })
				for _, r in partsOf("shot " .. shape .. n .. " x", rows, scale) do
					local c = UI.frame(frames[n], { 0, 0, 1, 1 }, WHITE)
					c.Position, c.Size = UDim2.fromScale(r[1] / w, r[2] / h), UDim2.fromScale(r[3] / w, r[4] / h)
					table.insert(parts, { c, r[5] })
				end
			end
			return { f = f, parts = parts, frames = frames, now = 1 }
		end)
		if p.look then
			Sprite.character(o.f, p.look[1], p.look[2], 0, "item")
		else
			if o.color ~= p.color then
				o.color = p.color
				local tones = ramp(p.color)
				for _, part in o.parts do
					part[1].BackgroundColor3 = part[2] == "k" and Theme.ink or tones[part[2]]
				end
			end
		end
		o.p, o.age, o.on, o.tick = p, -(p.wait or 0), true, 0
		o.angle = p.angle or UPRIGHT[shape] and 0 or math.deg(math.atan2(p.ty - p.y, p.tx - p.x))
		o.f.Visible = false
		if o.base then
			local s = o.base * (p.size or 1)
			o.f.Size = UDim2.fromOffset(s, s)
		end
	end

	-- A zigzag between two points.
	function self.lightning(x: number, y: number, tx: number, ty: number, color: Color3, thick: number, life: number, wait: number?)
		local n = math.clamp(math.floor(math.sqrt((tx - x) ^ 2 + (ty - y) ^ 2) / 34), 3, 8)
		local px, py = x, y
		for i = 1, n do
			local k = i / n
			local wob = i < n and 16 or 0
			local nx, ny = x + (tx - x) * k + math.random(-wob, wob), y + (ty - y) * k + math.random(-wob, wob)
			local a, len = math.atan2(ny - py, nx - px), math.sqrt((nx - px) ^ 2 + (ny - py) ^ 2) + thick
			self.line((px + nx) / 2, (py + ny) / 2, a, len, thick, color, life, "thin", 0, wait)
			self.line((px + nx) / 2, (py + ny) / 2, a, len, thick * 0.4, WHITE, life, "thin", 0, wait, 317)
			px, py = nx, ny
		end
	end

	function self.beam(x: number, y: number, tx: number, ty: number, color: Color3, thick: number, life: number)
		local a, len = math.atan2(ty - y, tx - x), math.sqrt((tx - x) ^ 2 + (ty - y) ^ 2)
		self.line((x + tx) / 2, (y + ty) / 2, a, len, thick, color, life)
		self.line((x + tx) / 2, (y + ty) / 2, a, len, thick * 0.45, WHITE, life, "thin", 0, 0, 317)
		self.stamp("spark", x, y, thick * 3.4, color, { life = life * 1.3 })
		for _ = 1, amount(5) do
			local k = math.random()
			self.bit(x + (tx - x) * k, y + (ty - y) * k, math.random(-30, 30), math.random(-70, 30), 0, 0.3, 3, color)
		end
	end

	-- A crescent of pixels swept from angle a0 to a1, white on the inside.
	function self.arc(x: number, y: number, r: number, a0: number, a1: number, color: Color3, thick: number, wait: number?, flat: number?)
		local n = amount(13)
		local squeeze = flat or 0.82
		for i = 0, n do
			local k = i / n
			local a = a0 + (a1 - a0) * k
			local fat = math.sin(k * math.pi) ^ 0.7
			local size = math.max(math.floor(thick * fat / 3 + 0.5) * 3, 3)
			local late = (wait or 0) + k * 0.05
			local cx, cy = math.cos(a), math.sin(a) * squeeze
			self.bit(x + cx * r - size / 2, y + cy * r - size / 2, cx * 40, cy * 40, 0, 0.17 + k * 0.05, size, color, late, true)
			if i % 2 == 0 and size > 3 then
				self.bit(x + cx * (r - thick * 0.45) - 3, y + cy * (r - thick * 0.45) - 3, cx * 40, cy * 40, 0, 0.13 + k * 0.05, 6, WHITE, late, true)
			end
		end
	end

	-- Pixels thrown out from a point.
	function self.spray(x: number, y: number, n: number, colors: { Color3 }, speed: number, gravity: number, life: number, size: number?, aim: number?, spread: number?)
		for i = 1, amount(n) do
			local a = aim and aim + (math.random() - 0.5) * (spread or 1.2) or math.random() * math.pi * 2
			local v = speed * (0.4 + math.random() * 0.8)
			self.bit(x, y, math.cos(a) * v, math.sin(a) * v - (gravity > 0 and speed * 0.2 or 0), gravity, life * (0.6 + math.random() * 0.6), math.random(1, size or 2) * 3, colors[i % #colors + 1], 0, true)
		end
	end

	-- The flash of a blow.
	function self.impact(x: number, y: number, color: Color3, size: number, n: number, aim: number?)
		self.film(n >= 7 and "crit" or "hit", size * 1.7 / self.px, x, y, color, { dir = aim and math.cos(aim) < 0 and -1 or 1 })
	end

	-- Cracks, dust and flying stones on the floor.
	function self.quake(x: number, y: number, r: number, color: Color3)
		if r >= 50 then
			self.film("crack", r * 0.9 / self.px, x, y, color)
		end
		self.film("dust", r / self.px, x, y + 3, color:Lerp(WHITE, 0.25))
		for _ = 1, amount(r >= 50 and 8 or 4) do
			self.bit(x + math.random(-20, 20), y - 4, math.random(-110, 110), -math.random(150, 300), 800, 0.6, math.random(1, 3) * 3, color)
		end
	end

	local white = UI.frame(layer, { -300, -300, 0, 0 }, WHITE, { ZIndex = 390, BackgroundTransparency = 1 })
	white.Size, white.Position = UDim2.new(1, 600, 1, 600), UDim2.fromOffset(-300, -300)
	-- One soft flash; off with reduced motion.
	function self.flash(color: Color3, strength: number)
		if UI.motion then
			white.BackgroundColor3 = color
			white.BackgroundTransparency = 1 - math.min(strength, 0.55)
		end
	end

	-- numbers -------------------------------------------------------------------------
	--[[ key groups the numbers of one fighter: while blows keep landing they add up in a single
		growing number instead of a cloud of small ones. New texts look for a free spot, so
		they never cover each other. ]]
	local GLUE, KEEP = 0.4, 0.8 -- seconds between blows, and in all
	local recent: { [string]: any } = {}
	function self.reading(key: string): boolean
		local r = recent[key]
		return r ~= nil and r.on and r.key == key and r.age < 0.5
	end
	function self.text(x: number, y: number, text: string, color: Color3, size: number, key: string?, value: number?)
		if key and value then
			local r = recent[key]
			if r and r.on and r.key == key and r.sum > 0 and r.age < GLUE and r.total + r.age < KEEP then
				r.total += r.age
				r.sum += value
				if size >= r.base then
					r.base, r.suffix = size, text:match("%D*$") or ""
					r.l.TextColor3 = color
				end
				r.l.Text = r.prefix .. UI.short(r.sum) .. r.suffix
				r.y -= 26 * (1 - (1 - r.age / r.life) ^ 2) -- goes on from where it is
				r.y = math.max(r.y, r.floor)
				r.size, r.age = math.min(math.max(r.size + 1, size), 22), 0
				return
			end
		end
		if self.calm and size < 18 then
			-- crits always show, small numbers only while there is room for them
			local shown = 0
			for _, o in texts do
				shown += o.on and 1 or 0
			end
			if shown >= 7 then
				return
			end
		end
		-- a free spot: straight up first, then to the sides
		local w, h = math.max(#text * size * 0.5, 12), size * 0.5 + 5
		local bx, by = x, y
		for try = 0, 7 do
			local tx = x + (try >= 4 and (try % 2 == 0 and -1 or 1) * (w + 18) or 0)
			local ty = y - (try % 4) * (h * 2 - 3)
			local free = true
			for _, o in texts do
				if o.on and math.abs(o.x - tx) < w + o.w and math.abs((o.at or o.y) - ty) < h + o.h then
					free = false
					break
				end
			end
			if free then
				bx, by = tx, ty
				break
			end
		end
		if self.view then -- what the camera shows, so nothing is cut off
			bx = math.clamp(bx, self.view[1] + w, math.max(self.view[2] - w, self.view[1] + w))
			by = math.max(by, self.view[3] + h)
		end
		local o
		o, nt = take(texts, nt, MAX_TEXT, function()
			return { l = UI.text(layer, "", { 0, 0, 160, 20 }, { font = "title", align = "c", stroke = 2, z = 400 }) }
		end)
		o.l.TextColor3, o.l.TextSize = color, size
		o.l.Text = text
		o.prefix, o.suffix = text:match("^%D*") or "", text:match("%D*$") or ""
		o.key, o.sum, o.base, o.total = key, value or 0, size, 0
		o.x, o.y, o.at, o.floor, o.w, o.h, o.age, o.life, o.size, o.on = bx, by, by, by - 18, w, h, 0, size >= 14 and 0.95 or 0.75, size, true
		o.l.Visible = true
		if key then
			recent[key] = o
		end
	end

	-- basic attacks ---------------------------------------------------------------------
	--[[ Sends a shot from x, y so that it lands at tx, ty after Effects.flight(style).
		item = { look, variation } throws the held thing itself. ]]
	function self.shoot(style: string, x: number, y: number, tx: number, ty: number, item: any?, strong: boolean?)
		local f = FLIGHT[style] or FLIGHT.orb
		local color = hex(Effects.styleColor[style] or 0xF4F4F4)
		local dir = tx >= x and 1 or -1
		if style == "laser" then
			self.beam(x, y, tx, ty, color, strong and 15 or 9, 0.17)
			return
		elseif style == "bolt" or style == "spark" then
			self.lightning(x, y, tx, ty, color, strong and 9 or 6, 0.17)
			if strong then
				self.lightning(x, y, tx, ty, color, 5, 0.22, 0.05)
			end
			return
		end
		local n = (item and 1 or f.n or 1) + (strong and not item and 1 or 0)
		for i = 1, n do
			local off = n > 1 and (i - (n + 1) / 2) / (n - 1) or 0
			local yy, ty2 = y, ty + off * (f.fan or 0) * 0.4
			if f.low then
				yy, ty2 = y + 22, ty + 18
			end
			self.fly(f.shape, {
				x = x, y = yy, tx = tx, ty = ty2, time = f.time, color = color, arc = (f.arc or 0) + off * (f.fan or 0) * 2, spin = (f.spin or 0) * dir, wave = f.wave, trail = f.trail, pulse = f.pulse, rise = f.rise,
				wait = (i - 1) * (f.gap or 0) * 0.5, size = strong and 1.4 or 1, look = item, phase = i,
				done = i == n and function()
					if f.back or item and style == "wrench" then
						self.fly(f.shape, { x = tx, y = ty, tx = x, ty = y, time = 0.24, color = color, arc = -14, spin = -1200 * dir, look = item })
					elseif f.bounce then
						self.fly(f.shape, { x = tx, y = ty2, tx = tx - dir * 46, ty = ty + 34, time = 0.3, color = color, arc = 44, spin = -700 * dir, look = item })
					end
				end or nil,
			})
		end
	end

	-- A basic attack connecting at x, y. move is 1, 2 or 3 (finisher).
	function self.attack(style: string, class: string, x: number, y: number, dir: number, move: number)
		local color = hex(Effects.styleColor[style] or 0xF4F4F4)
		local big = move == 3
		local aim = dir > 0 and 0 or math.pi
		local warm = hex(0xFFC14D)
		local floor = y + 28
		if class == "swing" then
			if big then
				self.film("whirl", 22, x - dir * 14, y, color, { dir = dir })
				self.film("down", 18, x - dir * 10, y - 4, color, { dir = dir, wait = 0.07 })
				self.film("crit", 12, x + dir * 6, y, warm, { dir = dir, wait = 0.05 })
				self.film("dust", 15, x, floor, hex(0xB9A88C), { wait = 0.03 })
			else
				self.film(move == 1 and "down" or move == 2 and "up" or "sweep", move == 4 and 18 or 15, x - dir * 16, y, color, { dir = dir })
				self.film(move == 2 and "hit2" or "hit", 7, x + dir * 8, y + (move == 2 and -8 or 4), warm, { dir = dir, wait = 0.04 })
			end
			Sfx.play("slash", big and 0.8 or move == 2 and 1.12 or 1)
		elseif class == "heavy" then
			self.film(move == 2 and "up" or move == 4 and "sweep" or "chop", big and 22 or 18, x - dir * 18, y - 4, color, { dir = dir })
			if big then
				self.quake(x, floor, 66, hex(0xA08A6C))
				self.film("boom", 18, x + dir * 4, y + 4, hex(0xF2A03A), { dir = dir, wait = 0.02 })
				self.shake = math.max(self.shake, 7)
				Sfx.play("boom", 1.4)
			else
				self.film("hit", 12, x + dir * 6, y, warm, { dir = dir, wait = 0.03 })
				self.film("dust", 12, x, floor, hex(0xB9A88C), { wait = 0.03 })
				Sfx.play("heavy")
			end
		elseif class == "thrust" then
			if move == 2 then -- three quick stabs
				for i, up in { -9, 7, -1 } do
					self.film("lance", 15, x + dir * 6, y + up, color, { dir = dir, wait = (i - 1) * 0.08 })
					self.film("hit2", 7, x + dir * 16, y + up, warm, { dir = dir, wait = (i - 1) * 0.08 + 0.03 })
				end
			else
				self.film("lance", big and 27 or 18, x + dir * 8, y + (move == 4 and 10 or 0), color, { dir = dir })
				self.film(big and "crit" or "hit", big and 15 or 9, x + dir * 18, y + (move == 4 and 10 or 0), warm, { dir = dir, wait = 0.03 })
				if big or move == 4 then
					self.film("dust", 12, x - dir * 40, floor, hex(0xB9A88C), { dir = dir })
				end
			end
			Sfx.play("lunge", big and 0.8 or 1.2)
		elseif class == "punch" then
			-- one flash per fist, at the moments the pose has them
			for i, at in big and { 0, 0.07, 0.14, 0.23 } or { 0 } do
				self.after(at, function()
					local last = big and i == 4
					local px, py = x + (big and not last and math.random(-12, 12) or dir * 4), y + (big and not last and math.random(-14, 10) or move == 2 and -14 or 0)
					self.film(last and "crit" or i % 2 == 0 and "hit2" or "hit", last and 18 or move == 4 and 12 or 9, px, py, i % 2 == 0 and WHITE or warm, { dir = dir })
					self.spray(px, py, 3, { color, WHITE }, 200, 300, 0.25, 1)
					Sfx.play("hit", 1.2)
				end)
			end
		elseif class == "kick" then
			self.film(big and "whirl" or move == 4 and "sweep" or "heel", big and 18 or 15, x - dir * 16, y + (move == 4 and 16 or 4), color, { dir = dir })
			self.film(big and "crit" or "hit", big and 15 or 9, x + dir * 8, y + (move == 4 and 14 or -2), warm, { dir = dir, wait = 0.03 })
			if move == 4 or big then
				self.film("dust", 12, x, floor, hex(0xB9A88C))
			end
			Sfx.play("swing", 0.9)
		elseif class == "pounce" then
			if style == "bite" then
				self.film("jaws", big and 18 or 12, x, y, color, { dir = dir })
				self.film("hit", big and 12 or 7, x, y, hex(0xE0506A), { wait = 0.08 })
			else
				self.film("claws", big and 18 or 15, x, y, color, { dir = move == 2 and -dir or dir })
				if big or move == 4 then
					self.film("claws", big and 18 or 12, x, y, color, { dir = -dir, wait = 0.07 })
				end
				self.film("hit2", 7, x + dir * 6, y, warm, { wait = 0.05 })
			end
			Sfx.play("slash", 1.2)
		else -- a shot arriving
			local pale = color:Lerp(WHITE, 0.6)
			if style == "flame" then
				self.film("flame", big and 18 or 12, x, floor, color)
				self.film("flame", 7, x + (math.random() < 0.5 and -20 or 20), floor, hex(0xF2BE2E), { wait = 0.07 })
				self.spray(x, y, 5, { color, hex(0xF2BE2E), hex(0xD83A3A) }, 110, -120, 0.4, 2)
			elseif style == "ice" then
				self.film("ice", big and 18 or 12, x, floor, color, { dir = dir })
				self.spray(x, y, 5, { color, WHITE }, 190, 500, 0.4, 2)
				Sfx.play("shatter", 1.4, 0.6)
			elseif style == "water" then
				self.film("splash", big and 15 or 12, x, floor, color, { dir = dir })
				self.spray(x, y, 4, { color, pale }, 190, 640, 0.45, 2, -1.57, 1.8)
				Sfx.play("splash", 1.2, 0.7)
			elseif style == "bolt" or style == "spark" or style == "laser" then
				self.film(style == "laser" and "crit" or "zap", big and 18 or 12, x, y, color, { dir = dir })
				self.spray(x, y, 5, { color, WHITE }, 210, 0, 0.25, 1)
				Sfx.play("zap")
			elseif style == "coin" or style == "star" then
				self.film("glint", big and 18 or 15, x, y, color, { dir = dir })
				self.spray(x, y, 5, { color, WHITE }, 170, 520, 0.4, 2)
				Sfx.play("coin", 0.9, 0.6)
			elseif style == "ball" or style == "puck" or style == "wrench" then
				self.film(big and "boom" or "hit", big and 15 or 12, x, y, color, { dir = dir })
				self.spray(x, y, 4, { color, WHITE }, 190, 420, 0.3, 2)
				Sfx.play("heavy", 1.4)
			elseif style == "leaf" or style == "book" or style == "card" or style == "note" then
				-- what was thrown scatters
				local shape = style == "book" and "page" or style
				for i = 1, big and 4 or 3 do
					local a = -0.5 - i * 0.55
					self.fly(shape, { x = x, y = y, tx = x + math.cos(a) * 56, ty = y + math.sin(a) * 50, time = 0.34, color = i % 2 == 0 and pale or color, arc = 8, spin = style == "note" and 0 or 700 * dir, angle = 0, size = 0.8 })
				end
				self.film("hit2", 9, x, y, color, { dir = dir })
			elseif style == "orb" then
				self.film("magic", big and 18 or 12, x, y, color, { dir = dir })
				self.spray(x, y, 6, { color, pale }, 150, 0, 0.35, 2)
			else
				self.film("hit", big and 12 or 9, x, y, color, { dir = dir })
				self.spray(x, y, 6, { color, pale }, 180, 260, 0.3, 2, aim + math.pi, 1.6)
			end
		end
	end

	-- What every strong basic attack gets on top.
	local attack = self.attack
	function self.attack(style: string, class: string, x: number, y: number, dir: number, move: number)
		attack(style, class, x, y, dir, move)
		if move == 3 then
			local color = hex(Effects.styleColor[style] or 0xF4F4F4)
			self.glow(x, y, 80, color, 0.3)
			self.rays(x, y, 70, color, 7, 0.03)
		end
	end

	-- skills -----------------------------------------------------------------------------
	-- Drops something from the sky so that it lands after `time`.
	function self.fall(shape: string, x: number, y: number, time: number, color: Color3, size: number, trail: number?, slant: number?)
		local from = slant or 110
		self.fly(shape, { x = x - from, y = y - 330, tx = x, ty = y, time = time, color = color, trail = trail or 3, size = size, spin = shape == "star" and 700 or shape == "rock" and 400 or 0, rise = true })
	end

	local FALLS: { [string]: any } = {
		fire = { "rock", 0xF0833A, 1.3 }, star = { "star", 0xFFE27A, 1.5 }, ball = { "ball", 0xE8783A, 2.4 }, ice = { "shard", 0x9FF0FF, 1.6 }, coin = { "coin", 0xF2BE2E, 1.5 },
	}
	-- Whether a skill needs a run-up of falling things.
	function self.omen(kind: string, x: number, y: number, lead: number, big: boolean?)
		local f = FALLS[kind]
		if f and lead > 0.12 then
			local time = math.min(lead, 0.4)
			self.after(lead - time, function()
				self.fall(f[1], x, y, time, hex(f[2]), f[3] * (big and 1.7 or 1))
			end)
		end
	end

	local play: { [string]: (x: number, y: number, k: number, big: boolean, fx: number, fy: number) -> () } = {}
	function play.slash(x, y, k, big)
		local c = hex(0xDDEBFF)
		for i = 1, big and 5 or 3 do
			self.film(({ "cut1", "cut2", "cut3", "cut4", "cut2" })[i], 18 * k, x, y, c, { wait = (i - 1) * 0.06, dir = i == 5 and -1 or 1 })
		end
		self.film("whirl", 18 * k, x, y, c, { wait = big and 0.32 or 0.2 })
		self.film("crit", 12 * k, x, y, hex(0xFFC14D), { wait = big and 0.34 or 0.2 })
		if big then -- three long cuts right through everything
			for i, a in { -0.5, 0.42, -0.08 } do
				local at = 0.3 + i * 0.05
				self.line(x, y, a, 420, 12, c, 0.24, "grow", 0, at)
				self.line(x, y, a, 420, 5, WHITE, 0.24, "grow", 0, at, 317)
			end
			self.after(0.35, Sfx.play, "slash", 0.6)
		end
		Sfx.play("slash", 0.75)
	end
	function play.slam(x, y, k, big)
		if big then
			for i = -1, 1, 2 do -- the ground breaks open to both sides
				self.quake(x + i * 74, y + 28, 46, hex(0xA08A6C))
				self.fly("rock", { x = x, y = y + 20, tx = x + i * 120, ty = y + 34, time = 0.5, color = hex(0xA08A6C), arc = 90, spin = 500 * i, size = 1.4 })
			end
		end
		self.quake(x, y + 28, 70 * k, hex(0xA08A6C))
		self.stamp("boom", x, y + 4, 96 * k, hex(0xE8A35A), { life = 0.28, angle = 12 })
		self.ring(x, y + 10, 70 * k, hex(0xE8C39A), 0.3)
		self.shake = math.max(self.shake, 6 * k)
		Sfx.play("boom", 1.3)
	end
	function play.fire(x, y, k, big)
		if big then
			for i, side in { -1, 1, -1, 1 } do
				self.film("flame", i > 2 and 12 or 18, x + side * (i > 2 and 92 or 56), y + 30, hex(i > 2 and 0xD83A3A or 0xF0833A), { wait = 0.06 + i * 0.05 })
			end
		end
		self.embers(x, y + 26, math.floor(30 * k), hex(0xF2A03A), 8 * k, 0.7)
		local c = { hex(0xF0833A), hex(0xF2BE2E), hex(0xD83A3A) }
		self.spray(x, y + 10, 16 * k, c, 170 * k, -160, 0.6, 4)
		for i = 1, amount(7 * k) do -- a column of flame
			self.bit(x + math.random(-16, 16) * k, y + 26, 0, -math.random(160, 340) * k, 0, 0.42, math.random(2, 4) * 3, c[i % 3 + 1], i * 0.02, true)
		end
		self.stamp("flame", x, y - 8, 84 * k, c[1], { life = 0.42, vy = -40 })
		self.stamp("flame", x - 26 * k, y + 14, 44 * k, c[3], { life = 0.4, vy = -70, wait = 0.06 })
		self.stamp("flame", x + 26 * k, y + 14, 44 * k, c[2], { life = 0.4, vy = -70, wait = 0.11 })
		self.shake = math.max(self.shake, 4 * k)
		Sfx.play("boom", 1.7, 0.8)
	end
	function play.ice(x, y, k, big)
		local c = hex(0x7FD8F4)
		if big then
			for i, off in { -86, 88, -120, 122 } do
				self.film("ice", i > 2 and 8 or 12, x + off, y + 34, c, { wait = 0.08 + i * 0.05, life = 0.5, dir = off < 0 and -1 or 1 })
			end
		end
		self.film("ice", 22 * k, x, y + 30, c, { life = 0.5 })
		self.film("ice", 12 * k, x - 34 * k, y + 32, c, { wait = 0.06, life = 0.44, dir = -1 })
		self.film("ice", 12 * k, x + 36 * k, y + 32, c, { wait = 0.1, life = 0.44 })
		self.after(0.32, function()
			self.film("glint", 15 * k, x, y - 14, hex(0x9FF0FF))
			self.spray(x, y, 8 * k, { hex(0x9FF0FF), WHITE }, 190, 520, 0.5, 2)
		end)
		Sfx.play("shatter", 1.1)
	end
	function play.venom(x, y, k)
		local c = { hex(0x8FD14F), hex(0x4C9A3A), hex(0xB36BF2) }
		for i = 1, amount(12 * k) do
			self.bit(x + math.random(-30, 30) * k, y + math.random(8, 30), math.random(-8, 8), -math.random(30, 110), 0, 0.7, math.random(1, 4) * 3, c[i % 3 + 1], math.random() * 0.25, true)
		end
		self.stamp("skull", x, y - 12, 60 * k, hex(0xA6E05A), { life = 0.55, vy = -36, wait = 0.06 })
		for i = 1, 3 do
			self.stamp("bubble", x + (i - 2) * 26 * k, y + 14, (14 + i * 5) * k, c[1], { life = 0.5, vy = -60 - i * 14, wait = i * 0.07 })
		end
		self.spray(x, y + 16, 6 * k, c, 140 * k, 480, 0.5, 2, -1.57, 2.2)
		Sfx.play("splash", 0.7)
	end
	function play.water(x, y, k, big)
		if big then
			for i, off in { -64, 66 } do
				self.film("splash", 15, x + off, y + 32, hex(0x4FA4F7), { wait = 0.08 + i * 0.06, dir = off < 0 and -1 or 1 })
			end
		end
		local c = { hex(0x4FA4F7), hex(0x9FD8FF), WHITE }
		for i = 1, amount(20 * k) do
			self.bit(x + math.random(-12, 12) * k, y + 28, math.random(-50, 50) * k, -math.random(240, 460) * k, 900, 0.75, math.random(1, 3) * 3, c[i % 3 + 1], math.random() * 0.16, true)
		end
		self.stamp("splash", x, y, 92 * k, c[1], { life = 0.42, vy = -30 })
		Sfx.play("splash")
	end
	function play.arcane(x, y, k, big)
		local c = hex(0xB36BF2)
		for i = 1, big and 4 or 2 do -- orbs drawn in from around it
			local a = i / (big and 4 or 2) * math.pi * 2 + 0.7
			self.fly("orb", { x = x + math.cos(a) * 90 * k, y = y + math.sin(a) * 60 * k, tx = x, ty = y, time = 0.2, color = i % 2 == 0 and c or hex(0x7F8CFF), trail = 2, wave = 10, phase = i })
		end
		self.ring(x, y, 100 * k, c, 0.26, true)
		self.stamp("rune", x, y, 100 * k, hex(0xC79BFF), { life = 0.42, spin = 360 })
		self.after(0.2, function()
			self.film("magic", 27 * k, x, y, c)
			self.spray(x, y, 10 * k, { c, hex(0x7F8CFF), WHITE }, 210 * k, 0, 0.45, 2)
		end)
		Sfx.play("magic", 0.7)
	end
	function play.star(x, y, k, big)
		for i = 1, big and 3 or 0 do
			self.after(0.08 + i * 0.07, self.fall, "star", x + (i - 2) * 46, y + 10, 0.22, hex(0xFFE27A), 1.2, 2, 60)
		end
		self.spray(x, y, 12 * k, { hex(0xFFE27A), WHITE }, 220 * k, 260, 0.5, 2)
		self.film("glint", 18 * k, x, y, hex(0xFFE27A))
		for i = 1, 2 do -- twinkles around it
			local a = i * 3.14 + 0.6
			self.film("glint", 9, x + math.cos(a) * 44 * k, y + math.sin(a) * 36 * k, WHITE, { wait = 0.06 + i * 0.06 })
		end
		Sfx.play("claim", 1.2, 0.5)
	end
	function play.hex(x, y, k)
		local c = { hex(0xC94FD6), hex(0x5B2A86) }
		for i = 1, amount(14 * k) do
			local a, d = i / 14 * math.pi * 2, 64 * k
			self.bit(x + math.cos(a) * d, y + math.sin(a) * d * 0.8, -math.cos(a) * d / 0.34 - math.sin(a) * 60, -math.sin(a) * d * 0.8 / 0.34 + math.cos(a) * 60, 0, 0.34, math.random(2, 3) * 3, c[i % 2 + 1], 0, true)
		end
		self.stamp("eye", x, y - 40 * k, 40 * k, c[1], { life = 0.6, vy = -14 })
		self.after(0.3, function()
			self.line(x, y, 0.5, 90 * k, 8, c[1], 0.18, "grow")
			self.line(x, y, -0.5, 90 * k, 8, c[1], 0.18, "grow")
		end)
		Sfx.play("warn", 0.8, 0.4)
	end
	function play.leaves(x, y, k)
		local c = { hex(0x8FD14F), hex(0x4C9A3A), hex(0xE8C547) }
		for i = 1, amount(18 * k) do -- a whirlwind
			local a, h = i * 1.1, i / 18
			local d = (14 + h * 30) * k
			self.bit(x + math.cos(a) * d, y + 28 - h * 80 * k, -math.sin(a) * 190, math.cos(a) * 40 - 50, 0, 0.45, math.random(1, 3) * 3, c[i % 3 + 1], h * 0.2)
		end
		self.fly("leaf", { x = x - 40, y = y + 20, tx = x + 40, ty = y - 50, time = 0.4, color = c[1], wave = 30, spin = 900 })
		self.fly("leaf", { x = x + 40, y = y + 24, tx = x - 36, ty = y - 40, time = 0.4, color = c[3], wave = 30, spin = -900 })
		Sfx.play("swing", 0.7)
	end
	function play.portal(x, y, k)
		local c = { hex(0x9B6BFF), hex(0x4FE0D0) }
		self.stamp("swirl", x, y, 110 * k, c[1], { life = 0.5, spin = -420 })
		self.stamp("swirl", x, y, 62 * k, c[2], { life = 0.44, spin = -640, wait = 0.05 })
		for i = 1, amount(12 * k) do
			local a = i / 12 * math.pi * 2
			self.bit(x + math.cos(a) * 40 * k, y + math.sin(a) * 40 * k, -math.sin(a) * 150, math.cos(a) * 150, 0, 0.4, 6, c[i % 2 + 1], 0, true)
		end
		self.film("aura", 12 * k, x, y + 28, c[2])
		Sfx.play("magic", 0.5)
	end
	function play.coin(x, y, k)
		for i = 1, amount(5 * k) do
			self.fall("coin", x + math.random(-36, 36), y + math.random(0, 26), 0.22 + i * 0.05, hex(0xF2BE2E), 1, 1, 10)
		end
		self.spray(x, y + 10, 8 * k, { hex(0xF2BE2E), hex(0xFFF0A0) }, 180, 600, 0.6, 2, -1.57, 1.6)
		Sfx.play("coin")
	end
	function play.heal(x, y, k)
		local c = hex(0x74DB74)
		self.film("aura", 12 * k, x, y + 28, c)
		for i = 1, amount(4 * k) do
			self.fly("plus", { x = x + math.random(-26, 26), y = y + 22, tx = x + math.random(-26, 26), ty = y - 56 * k, time = 0.55 + math.random() * 0.2, color = i % 2 == 0 and c or hex(0xD6FFD6), wait = i * 0.05, angle = 0, size = 0.8 + math.random() * 0.5 })
		end
		self.stamp("spark", x, y - 18, 40 * k, hex(0xD6FFD6), { life = 0.36, vy = -30, wait = 0.1 })
	end
	function play.shout(x, y, k, _, fx, fy)
		-- sound waves rolling towards the target
		local aim = math.atan2(y - fy, x - fx)
		for i = 0, 3 do
			self.arc(fx + (x - fx) * i * 0.22, fy + (y - fy) * i * 0.22, (26 + i * 12) * k, aim - 0.9, aim + 0.9, hex(0xFFD27A), 9 * k, i * 0.06, 1)
		end
		self.stamp("boom", x, y, 60 * k, hex(0xFFD27A), { life = 0.22, wait = 0.22 })
		self.shake = math.max(self.shake, 3 * k)
		Sfx.play("lunge", 0.6)
	end
	function play.storm(x, y, k, big)
		for i = 1, big and 4 or 0 do -- it does not stop at one bolt
			local bx, at = x + (i % 2 == 0 and 1 or -1) * (26 + i * 16), 0.08 + i * 0.07
			self.lightning(bx + math.random(-60, 60), y - 330, bx, y + 26, hex(i % 2 == 0 and 0x7FE3FF or 0xFFE55A), 8, 0.18, at)
			self.film("zap", 12, bx, y + 18, hex(0xFFE55A), { wait = at })
		end
		self.lightning(x + math.random(-50, 50), y - 330, x, y + 20, hex(0xFFE55A), 13 * k, 0.24)
		self.lightning(x + math.random(-80, 80), y - 330, x, y + 20, hex(0x7FE3FF), 7 * k, 0.2, 0.08)
		self.stamp("bolt", x, y - 6, 100 * k, hex(0xFFE55A), { life = 0.3 })
		self.quake(x, y + 28, 40 * k, hex(0x8A8060))
		self.shake = math.max(self.shake, 6 * k)
		Sfx.play("thunder", 1.4, 0.7)
	end
	function play.beam(x, y, k, _, fx, fy)
		local c = hex(0xFF5A7A)
		self.beam(fx, fy, x, y, c, 24 * k, 0.32)
		self.line((fx + x) / 2, (fy + y) / 2, math.atan2(y - fy, x - fx), math.sqrt((x - fx) ^ 2 + (y - fy) ^ 2), 5 * k, hex(0xFFC1CC), 0.22, "thin", 0, 0.3) -- what is left of it
		self.spray(x, y, 12 * k, { c, WHITE }, 240, 0, 0.35, 2)
		self.stamp("boom", x, y, 80 * k, c, { life = 0.3, angle = 15 })
		self.shake = math.max(self.shake, 4 * k)
		Sfx.play("ko", 1.7, 0.6)
	end
	function play.shield(x, y, k)
		local c = hex(0x7FC4FF)
		self.stamp("shield", x, y - 4, 82 * k, c, { life = 0.55 })
		for i = 0, 5 do -- plates closing in from all sides
			local a = i / 6 * math.pi * 2
			self.line(x + math.cos(a) * 34 * k, y + math.sin(a) * 34 * k, a + 1.5708, 30 * k, 8, i % 2 == 0 and c or WHITE, 0.4, "grow", 0, i * 0.02)
		end
		Sfx.play("shield")
	end
	function play.smoke(x, y, k)
		local c = { hex(0x6E6A80), hex(0x4A4660), hex(0xA9A6BC) }
		for i = 1, 3 do
			self.stamp("puff", x + (i - 2) * 24 * k, y + 6 - i % 2 * 12, (34 + i * 5) * k, c[i], { life = 0.45, vx = (i - 2) * 50, vy = -26, wait = (i - 1) * 0.03 })
		end
		for i = 1, amount(12 * k) do
			local a = i / 12 * math.pi * 2
			self.bit(x + math.cos(a) * 10, y + math.sin(a) * 8 + 6, math.cos(a) * 80 * k, math.sin(a) * 50 * k - 24, 0, 0.5, math.random(3, 6) * 3, c[i % 3 + 1], 0, true)
		end
	end
	function play.note(x, y, k, _, fx, fy)
		for i = 1, amount(4 * k) do
			self.fly("note", { x = fx, y = fy - 10, tx = x + math.random(-20, 20), ty = y + math.random(-24, 10), time = 0.34, wait = (i - 1) * 0.06, color = hex(i % 2 == 0 and 0xFF9ED2 or 0x7FE3FF), wave = 26, angle = 0, phase = i, trail = 1, size = 1.2 })
		end
		self.stamp("spark", x, y, 60 * k, hex(0xFF9ED2), { life = 0.26, wait = 0.32, spin = 200 })
		Sfx.play("claim", 0.8, 0.5)
	end
	function play.buff(x, y, k)
		local c = hex(0xF2BE2E)
		self.film("aura", 12 * k, x, y + 28, c)
		for i = 1, amount(4 * k) do
			self.fly("up", { x = x + (i % 2 == 0 and 1 or -1) * math.random(12, 28), y = y + 26, tx = x + (i % 2 == 0 and 1 or -1) * math.random(12, 28), ty = y - 44 * k, time = 0.42, wait = i * 0.06, color = i % 2 == 0 and c or hex(0xFFF0A0), angle = 0 })
		end
		self.stamp("crown", x, y - 40 * k, 38 * k, c, { life = 0.5, vy = -24, wait = 0.08 })
	end
	function play.ball(x, y, k)
		self.stamp("boom", x, y, 100 * k, hex(0xE8783A), { life = 0.28, angle = 10 })
		self.ring(x, y, 62 * k, hex(0xFFD2A0), 0.25)
		self.quake(x, y + 28, 54 * k, hex(0xA08A6C))
		self.fly("ball", { x = x, y = y, tx = x + 70, ty = y + 30, time = 0.4, color = hex(0xE8783A), arc = 80, spin = 700, size = 1.8 })
		self.shake = math.max(self.shake, 5 * k)
		Sfx.play("heavy", 0.8)
	end

	-- The light each skill throws on the place. Skills that hurt also send out shock lines.
	local LIGHT = {
		slash = 0xDDEBFF, slam = 0xE8A35A, fire = 0xF0833A, ice = 0x9FF0FF, venom = 0x8FD14F, water = 0x4FA4F7, arcane = 0xB36BF2, star = 0xFFE27A, hex = 0xC94FD6, leaves = 0x8FD14F,
		portal = 0x9B6BFF, coin = 0xF2BE2E, heal = 0x74DB74, shout = 0xFFD27A, storm = 0xFFE55A, beam = 0xFF5A7A, shield = 0x7FC4FF, note = 0xFF9ED2, buff = 0xF2BE2E, ball = 0xE8783A,
	} :: { [string]: number }
	local GENTLE = { heal = true, shield = true, buff = true, coin = true, portal = true } :: { [string]: boolean }

	-- A skill landing on a point. big for ultimates; fromX, fromY is the caster.
	function self.play(kind: string, x: number, y: number, big: boolean?, fromX: number?, fromY: number?)
		(play[kind] or play.star)(x, y, big and 1.5 or 1, big == true, fromX or x, fromY or y)
		if not LIGHT[kind] then
			return
		end
		local color = hex(LIGHT[kind])
		self.glow(x, y, big and 170 or 90, color, big and 0.7 or 0.42)
		if GENTLE[kind] then
			return
		end
		self.rays(x, y, big and 150 or 76, color, big and 12 or 6, 0.04)
		if big then -- a second wave
			self.ring(x, y, 130, WHITE, 0.32, false, 0.1)
			self.film("boom", 22, x, y, color, { wait = 0.16 })
			self.embers(x, y + 24, 60, color, 14, 0.8)
		end
	end

	-- the clock ----------------------------------------------------------------------------
	function self.watch(real: number)
		-- too slow for a while: draw less. Fine again: draw more.
		slowFrames = math.clamp(slowFrames + (real > 1 / 28 and 1 or -0.5), 0, 40)
		self.q = math.clamp(self.q + (slowFrames >= 24 and -0.02 or slowFrames <= 2 and 0.004 or 0), 0.35, self.calm and 0.55 or 1)
	end

	function self.step(dt: number)
		self.shake = math.max(self.shake - dt * 26, 0)
		if white.BackgroundTransparency < 1 then
			white.BackgroundTransparency = math.min(white.BackgroundTransparency + dt * 3.2, 1)
		end
		for i = #queue, 1, -1 do
			local q = queue[i]
			q.t -= dt
			if q.t <= 0 then
				table.remove(queue, i)
				q.fn(table.unpack(q.args, 1, q.args.n))
			end
		end
		built, playing = 0, 0
		for _, pool in films do
			for _, a in pool do
				if a.on then
					playing += 1
					stepFilm(a, dt)
				end
			end
		end
		if boxes > MAX_BOXES then
			-- too many drawings kept: let go of the one that has been idle longest, one per step
			local from: any, at = nil, 0
			for _, pool in films do
				for i, a in pool do
					if not a.on and (not from or a.used < from[at].used) then
						from, at = pool, i
					end
				end
			end
			if from then
				local a = table.remove(from, at)
				for _, frame in a.frames do
					boxes -= #frame.parts
				end
				a.f:Destroy()
			end
		end
		for _, b in bits do
			if b.on then
				local before = b.age
				b.age += dt
				if b.age < 0 then
					continue
				elseif b.age >= b.life then
					b.on, b.f.Visible = false, false
				else
					if before < 0 or not b.f.Visible then
						b.f.Visible = true
					end
					b.vy += b.g * dt
					b.x += b.vx * dt
					b.y += b.vy * dt
					b.f.Position = UDim2.fromOffset(math.floor(b.x / 3) * 3, math.floor(b.y / 3) * 3)
					local want = if b.shrink then math.max(math.ceil(b.size * (1 - b.age / b.life) / 3) * 3, 3) elseif b.age > b.life * 0.7 then 3 else b.size
					if want ~= b.now then
						b.now = want
						b.f.Size = UDim2.fromOffset(want, want)
					end
				end
			end
		end
		for _, o in glows do
			if o.on then
				o.age += dt
				if o.age < 0 then
					continue
				end
				local k = o.age / o.life
				if k >= 1 then
					o.on, o.f.Visible = false, false
				else
					local d = o.r * 2 * (0.7 + 0.3 * math.min(k * 5, 1))
					o.f.Size = UDim2.fromOffset(d, d)
					local e = k < 0.12 and k / 0.12 or ((1 - k) / 0.88) ^ 1.5
					for i, disc in o.discs do
						disc.BackgroundTransparency = 1 - e * SOFT[i][2]
					end
					o.f.Visible = true
				end
			end
		end
		for _, o in lines do
			if o.on then
				o.age += dt
				if o.age < 0 then
					continue
				end
				local k = o.age / o.life
				if k >= 1 then
					o.on, o.f.Visible = false, false
				else
					o.f.Visible = true
					local len, thick, move = o.len, o.thick * (1 - k * k), 0
					if o.mode == "grow" then
						len *= math.min(k * 5, 1)
						thick = o.thick * (k < 0.4 and 1 or 1 - (k - 0.4) / 0.6)
					elseif o.mode == "out" then
						len *= 1 - k * 0.7
						move = o.speed * o.age
					end
					o.f.Size = UDim2.fromOffset(math.max(len, 1), math.max(thick, 1))
					o.f.Position = UDim2.fromOffset(o.x + math.cos(o.a) * move, o.y + math.sin(o.a) * move)
				end
			end
		end
		for _, o in rings do
			if o.on then
				o.age += dt
				if o.age < 0 then
					continue
				end
				local k = o.age / o.life
				if k >= 1 then
					o.on, o.f.Visible = false, false
				else
					o.f.Visible = true
					local e = 1 - (1 - k) ^ 2
					local r = o.r * (o.inward and 1 - e or e)
					o.f.Size = UDim2.fromOffset(r * 2, r * 2)
					o.s.Thickness = math.max(6 * (1 - k), 1)
				end
			end
		end
		for _, pool in stamps do
			for _, s in pool do
				if s.on then
					s.age += dt
					if s.age < 0 then
						continue
					end
					local k = s.age / s.life
					if k >= 1 then
						s.on, s.f.Visible = false, false
						continue
					end
					-- pops past its size, settles, melts away
					local size = s.size
					if size ~= s.shown then
						s.shown = size
						s.f.Size = UDim2.fromOffset(size, size)
					end
					s.f.Position = UDim2.fromOffset(s.x + s.vx * s.age, s.y + s.vy * s.age)
					s.f.Rotation = math.floor((s.spin * s.age) / 90 + 0.5) * 90
					s.f.Visible = k < 0.75 or math.floor(s.age * 24) % 2 == 0 -- flickers out
				end
			end
		end
		for _, pool in shots do
			for _, o in pool do
				if o.on then
					o.age += dt
					if o.age < 0 then
						continue
					end
					local p = o.p
					local k = o.age / p.time
					if k >= 1 then
						o.on, o.f.Visible = false, false
						if p.done then
							p.done()
						end
						continue
					end
					o.f.Visible = true
					local x, y = p.x + (p.tx - p.x) * k, p.y + (p.ty - p.y) * k - math.sin(k * math.pi) * (p.arc or 0)
					if p.wave then
						y += math.sin(k * 9 + (p.phase or 0) * 2) * p.wave * math.sin(k * math.pi)
					end
					o.f.Position = UDim2.fromOffset(x, y)
					o.f.Rotation = p.spin and p.spin ~= 0 and math.floor((p.spin * o.age) / 90 + 0.5) * 90 or o.angle
					if o.frames and #o.frames > 1 then
						local now = math.floor(o.age * 18) % #o.frames + 1
						if now ~= o.now then
							o.frames[o.now].Visible, o.frames[now].Visible, o.now = false, true, now
						end
					end
					if p.trail and p.color and not UI.low then
						o.tick += dt
						if o.tick > 0.016 / self.q then
							o.tick = 0
							for _ = 1, p.trail do
								self.bit(x + math.random(-5, 5), y + math.random(-5, 5), math.random(-14, 14), p.rise and -math.random(10, 50) or 0, 0, 0.2 + math.random() * 0.12, math.random(1, p.trail > 1 and 3 or 2) * 3, math.random() < 0.3 and WHITE or p.color, 0, true)
							end
						end
					end
				end
			end
		end
		for _, o in texts do
			if o.on then
				o.age += dt
				if o.age >= o.life then
					o.on, o.l.Visible = false, false
				else
					local k = o.age / o.life
					o.at = o.y - 26 * (1 - (1 - k) ^ 2)
					o.l.Position = UDim2.fromOffset(math.floor(o.x - 80), math.floor(o.at - 10))
					local size = o.age < 0.07 and math.floor(o.size * 1.4) or o.size -- two sizes only: each new one is drawn afresh
					if o.l.TextSize ~= size then
						o.l.TextSize = size
					end
				end
			end
		end
	end
	return self
end

return Effects
