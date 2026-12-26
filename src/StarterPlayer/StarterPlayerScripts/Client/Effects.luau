--!strict
--[[
	Everything that flies, flashes and explodes in a battle: pixels, streaks, rings, shots,
	lightning, falling things and numbers. One Effects.new per layer. All pieces are pooled,
	and the amount drops by itself when the frame rate does.

	fx.attack(style, ...)  a basic attack landing      fx.shoot(style, ...)  a shot on its way
	fx.play(vfx, ...)      a skill landing             fx.omen(vfx, ...)     what comes before it
]]
local Theme = require(script.Parent.Theme)
local UI = require(script.Parent.UI)
local Sprite = require(script.Parent.Sprite)
local Sfx = require(script.Parent.Sfx)

local Effects = {}

local MAX_BITS, MAX_LINES, MAX_RINGS, MAX_SHOTS, MAX_TEXT = 240, 70, 16, 9, 26
local hex = Theme.hex
local WHITE = Color3.new(1, 1, 1)

-- Main and second colour per basic-attack style.
Effects.styleColor = {
	slash = 0xDDEBFF, smash = 0xE8C39A, stab = 0xCBD7E6, punch = 0xFFD9A0, kick = 0xFFB86B, claw = 0xFF6B5A, bite = 0xF6F0DE, arrow = 0xE8C547, laser = 0xFF5A7A, bolt = 0x7FE3FF,
	orb = 0xB08CFF, spark = 0xFFE55A, flame = 0xF0833A, ice = 0x9FF0FF, water = 0x4FA4F7, leaf = 0x8FD14F, star = 0xFFE27A, note = 0xFF9ED2, book = 0xD9C6A0, coin = 0xF2BE2E, ball = 0xE8783A,
	puck = 0x55556B, card = 0xE0506A, wrench = 0xB4BDCC,
} :: { [string]: number }

-- Projectile pictures: { x, y, w, h, tone } around the centre. c main, w light, d dark, k ink.
local SHAPES: { [string]: { { any } } } = {
	arrow = { { -12, -2, 20, 4, "d" }, { 7, -5, 5, 10, "c" }, { 11, -3, 6, 6, "w" }, { -16, -6, 6, 4, "w" }, { -16, 2, 6, 4, "w" } },
	orb = { { -7, -7, 14, 14, "c" }, { -10, -4, 20, 8, "c" }, { -4, -10, 8, 20, "c" }, { -4, -7, 7, 7, "w" } },
	shard = { { -14, -3, 28, 6, "c" }, { -7, -6, 14, 12, "c" }, { -5, -3, 12, 3, "w" } },
	drop = { { -7, -5, 14, 10, "c" }, { -4, -7, 10, 14, "c" }, { 0, -4, 5, 5, "w" } },
	leaf = { { -8, -4, 16, 8, "c" }, { -4, -7, 9, 14, "c" }, { -8, -1, 16, 2, "d" } },
	star = { { -3, -12, 6, 24, "c" }, { -12, -3, 24, 6, "c" }, { -6, -6, 12, 12, "c" }, { -3, -3, 6, 6, "w" } },
	note = { { -8, 3, 10, 8, "c" }, { 0, -12, 4, 18, "c" }, { 0, -12, 11, 5, "c" }, { -6, 4, 3, 3, "w" } },
	page = { { -8, -10, 16, 20, "w" }, { -5, -6, 10, 2, "d" }, { -5, -2, 10, 2, "d" }, { -5, 2, 7, 2, "d" } },
	coin = { { -8, -5, 16, 10, "c" }, { -5, -8, 10, 16, "c" }, { -2, -5, 4, 10, "w" } },
	ball = { { -9, -6, 18, 12, "c" }, { -6, -9, 12, 18, "c" }, { -1, -9, 2, 18, "k" }, { -9, -1, 18, 2, "k" }, { -5, -6, 4, 4, "w" } },
	puck = { { -10, -4, 20, 8, "c" }, { -10, -4, 20, 3, "w" } },
	card = { { -7, -10, 14, 20, "w" }, { -3, -4, 6, 8, "c" }, { -6, -9, 3, 3, "c" }, { 3, 6, 3, 3, "c" } },
	wrench = { { -12, -3, 20, 6, "c" }, { 6, -8, 6, 6, "c" }, { 6, 2, 6, 6, "c" }, { -12, -3, 20, 2, "w" } },
	plus = { { -3, -8, 6, 16, "c" }, { -8, -3, 16, 6, "c" } },
	up = { { -3, -8, 6, 6, "c" }, { -7, -4, 14, 5, "c" }, { -3, 1, 6, 8, "c" } },
	rock = { { -13, -9, 26, 18, "c" }, { -9, -13, 18, 26, "c" }, { -9, -10, 9, 6, "w" }, { 0, 4, 9, 6, "d" } },
}

--[[ How a basic shot flies. n = how many, gap = seconds between them, arc = height,
	spin = degrees per second, wave = sideways wobble, trail = pixels left behind,
	low = slides along the floor, back = returns to the thrower. ]]
local FLIGHT: { [string]: any } = {
	arrow = { shape = "arrow", time = 0.16, arc = 8, trail = 1 },
	orb = { shape = "orb", time = 0.24, arc = 16, trail = 2, pulse = true, wave = 5 },
	flame = { shape = "orb", time = 0.22, arc = 14, trail = 3, pulse = true, rise = true },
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
local function partsOf(name: string): { { any } }
	local known = stampParts[name]
	if known then
		return known
	end
	local out: { { any } } = {}
	local open: { [string]: any } = {}
	for y, row in STAMPS[name] do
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

function Effects.new(layer: Instance): any
	local self: any = { shake = 0, q = 1 }
	local bits, lines, rings, texts = {}, {}, {}, {}
	local stamps: { [string]: { any } } = {}
	local stampAt: { [string]: number } = {}
	local shots: { [string]: { any } } = {}
	local cursor: { [string]: number } = {}
	local nb, nl, nr, nt = 0, 0, 0, 0
	local queue: { any } = {}
	local slowFrames = 0

	local function amount(n: number): number
		return math.max(math.floor(n * self.q * (UI.motion and 1 or 0.35) + 0.5), 1)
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
	function self.after(delay: number, fn: () -> ())
		if delay <= 0 then
			fn()
		else
			table.insert(queue, { t = delay, fn = fn })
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

	--[[ Pops a picture up. size is its width in pixels. o: life, wait, spin (degrees per
		second), angle, vx, vy, z. ]]
	function self.stamp(shape: string, x: number, y: number, size: number, color: Color3, o: any?)
		o = o or {}
		local pool = stamps[shape]
		if not pool then
			pool = {}
			stamps[shape] = pool
		end
		local s
		s, stampAt[shape] = take(pool, stampAt[shape] or 0, 6, function()
			local f = UI.frame(layer, { 0, 0, 1, 1 }, nil, { AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
			local parts = {}
			for i, r in partsOf(shape) do
				local c = UI.frame(f, { 0, 0, 1, 1 }, WHITE)
				c.Position, c.Size = UDim2.fromScale(r[1] / 11, r[2] / 11), UDim2.fromScale(r[3] / 11, r[4] / 11)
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
		local key = p.look and "item" or shape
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
			local f = UI.frame(layer, { 0, 0, 24, 24 }, nil, { ZIndex = 312, AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
			local parts = {}
			for i, r in SHAPES[shape] do
				local c = UI.frame(f, { 0, 0, 1, 1 }, WHITE, { ZIndex = i })
				c.Position = UDim2.new(0.5 + r[1] / 24, 0, 0.5 + r[2] / 24, 0)
				c.Size = UDim2.fromScale(r[3] / 24, r[4] / 24)
				parts[i] = { c, r[5] }
			end
			return { f = f, parts = parts, base = 24 }
		end)
		if p.look then
			Sprite.character(o.f, p.look[1], p.look[2], 0, "item")
		else
			local c: Color3 = p.color
			local tone = { c = c, w = c:Lerp(WHITE, 0.72), d = c:Lerp(Theme.ink, 0.45), k = Theme.ink } :: { [string]: Color3 }
			for _, part in o.parts do
				part[1].BackgroundColor3 = tone[part[2]]
			end
		end
		o.p, o.age, o.on, o.tick = p, -(p.wait or 0), true, 0
		o.angle = p.angle or math.deg(math.atan2(p.ty - p.y, p.tx - p.x))
		o.f.Visible = false
		local s = o.base * (p.size or 1)
		o.f.Size = UDim2.fromOffset(s, s)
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

	-- The spark of a blow: short streaks flying outwards.
	function self.impact(x: number, y: number, color: Color3, size: number, n: number, aim: number?)
		local start = math.random() * math.pi
		for i = 1, amount(n) do
			local a = aim and aim + (i / n - 0.5) * 2 or start + i / n * math.pi * 2 + (math.random() - 0.5) * 0.4
			local len = size * (0.6 + math.random() * 0.7)
			self.line(x + math.cos(a) * size * 0.7, y + math.sin(a) * size * 0.7, a, len, 5, i % 2 == 0 and WHITE or color, 0.16, "out", 200)
		end
		self.stamp("spark", x, y, size * 1.7, color, { life = 0.15, angle = math.random(0, 3) * 15 })
	end

	-- Cracks, dust and flying stones on the floor.
	function self.quake(x: number, y: number, r: number, color: Color3)
		for i = 1, amount(5) do
			local side = i % 2 == 0 and 1 or -1
			self.line(x + side * r * (0.25 + i * 0.12), y + math.random(-3, 5), side * math.random(-12, 12) / 100, r * 0.55, 5, color:Lerp(Theme.ink, 0.6), 0.45, "grow", 0, 0, 5)
		end
		for i = 1, amount(9) do
			local side = i % 2 == 0 and 1 or -1
			self.bit(x + side * math.random(4, 20), y, side * math.random(60, 200) * r / 60, -math.random(10, 60), 60, 0.4, 9, color:Lerp(WHITE, 0.25), 0, true)
			self.bit(x + math.random(-20, 20), y - 4, math.random(-110, 110), -math.random(150, 300), 800, 0.6, math.random(1, 3) * 3, color)
		end
		local dust = color:Lerp(WHITE, 0.35)
		self.stamp("puff", x - r * 0.4, y - 4, 15 + r * 0.4, dust, { vx = -r * 1.6, vy = -14, life = 0.4 })
		self.stamp("puff", x + r * 0.4, y - 4, 15 + r * 0.4, dust, { vx = r * 1.6, vy = -14, life = 0.4 })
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
	-- key groups repeated numbers on one target into a single growing one
	local recent: { [string]: any } = {}
	function self.text(x: number, y: number, text: string, color: Color3, size: number, key: string?, value: number?)
		if key and value then
			local r = recent[key]
			if r and r.on and r.age < 0.2 and r.key == key then
				r.sum += value
				r.l.Text = r.prefix .. UI.short(r.sum) .. r.suffix
				r.size, r.age = math.min(r.size + 1, 20), 0
				return
			end
		end
		local o
		o, nt = take(texts, nt, MAX_TEXT, function()
			return { l = UI.text(layer, "", { 0, 0, 160, 20 }, { font = "title", align = "c", stroke = 2, z = 400 }) }
		end)
		o.l.TextColor3, o.l.TextSize = color, size
		o.l.Text = text
		o.prefix, o.suffix = text:match("^%D*") or "", text:match("%D*$") or ""
		o.key, o.sum = key, value or 0
		o.x, o.y, o.vx, o.age, o.life, o.size, o.on = x + math.random(-10, 10), y, math.random(-26, 26), 0, size >= 14 and 1 or 0.75, size, true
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
		if class == "swing" then
			local r, thick = big and 46 or 36, big and 18 or 13
			if move == 1 then
				self.arc(x - dir * 14, y, r, -1.5 * dir + aim, 1.2 * dir + aim, color, thick)
			elseif move == 2 then
				self.arc(x - dir * 14, y, r, 1.3 * dir + aim, -1.6 * dir + aim, color, thick)
			else
				self.arc(x, y, r, -2.4 * dir + aim, 2.2 * dir + aim, color, thick)
				self.arc(x, y, r * 0.65, -2.4 * dir + aim, 2.2 * dir + aim, color, thick * 0.7, 0.04)
				self.quake(x, y + 28, 40, hex(0x9A8A74))
			end
			self.stamp("spark", x, y, big and 62 or 34, color, { life = 0.17, wait = 0.03, angle = move * 20 })
			Sfx.play("slash", big and 0.8 or 1)
		elseif class == "heavy" then
			self.arc(x - dir * 18, y - 6, big and 50 or 38, -2 * dir + aim, 0.7 * dir + aim, color, big and 18 or 12)
			self.quake(x, y + 28, big and 66 or 38, hex(0xA08A6C))
			if big then
				self.stamp("boom", x, y, 92, hex(0xF2A03A), { life = 0.24, angle = math.random(-20, 20) })
				self.shake = math.max(self.shake, 7)
				Sfx.play("boom", 1.4)
			else
				self.stamp("boom", x, y, 52, color, { life = 0.18, angle = math.random(-20, 20) })
				Sfx.play("heavy")
			end
		elseif class == "thrust" then
			for i = 1, big and 5 or 3 do
				local o = (i - (big and 3 or 2)) * 9
				self.line(x - dir * 4, y + o, 0, big and 110 or 62, i % 2 == 0 and 7 or 4, i % 2 == 0 and WHITE or color, 0.13 + i * 0.01, "out", 240 * dir, (i - 1) * 0.015)
			end
			self.stamp("spark", x + dir * 16, y, big and 74 or 40, color, { life = 0.18 })
			Sfx.play("lunge", big and 0.8 or 1.2)
		elseif class == "punch" then
			for i = 1, big and 4 or 1 do
				self.after((i - 1) * 0.06, function()
					local px, py = x + math.random(-12, 12), y + math.random(-14, 10)
					self.stamp("boom", px, py, big and 50 or 44, i % 2 == 0 and WHITE or hex(0xFFC14D), { life = 0.16, angle = math.random(-30, 30) })
					self.spray(px, py, 4, { color, WHITE }, 200, 300, 0.25, 1)
					Sfx.play("hit", 1.2)
				end)
			end
		elseif class == "kick" then
			self.arc(x - dir * 20, y + 6, big and 44 or 34, 1.4 * dir + aim, -1.1 * dir + aim, color, big and 15 or 11, 0, 0.6)
			self.stamp("boom", x + dir * 6, y, big and 78 or 48, color, { life = 0.2, angle = 20 * dir })
			Sfx.play("swing", 0.9)
		elseif class == "pounce" then
			if style == "bite" then
				-- jaws snapping shut
				for i = -2, 2 do
					self.bit(x + i * 11 - 4, y - 30, 0, 260, 0, 0.12, 9, WHITE, 0, true)
					self.bit(x + i * 11 + 1, y + 24, 0, -260, 0, 0.12, 9, WHITE, 0, true)
				end
				self.impact(x, y, color, 16, 5)
			else
				for i = -1, 1 do
					self.line(x + i * 13, y, 2.1 * dir, big and 70 or 50, 7, color, 0.2, "grow", 0, (i + 1) * 0.025)
					self.line(x + i * 13, y, 2.1 * dir, big and 60 or 42, 3, WHITE, 0.17, "grow", 0, (i + 1) * 0.025, 317)
				end
			end
			Sfx.play("slash", 1.2)
		else -- a shot arriving
			local pale = color:Lerp(WHITE, 0.6)
			if style == "flame" then
				self.stamp("flame", x, y - 4, big and 74 or 52, color, { life = 0.32, vy = -50 })
				self.stamp("flame", x + math.random(-18, 18), y + 8, 30, hex(0xF2BE2E), { life = 0.34, vy = -90, wait = 0.05 })
				self.spray(x, y, 6, { color, hex(0xF2BE2E), hex(0xD83A3A) }, 110, -120, 0.4, 3)
			elseif style == "ice" then
				self.stamp("flake", x, y, big and 74 or 50, color, { life = 0.34, spin = 160 })
				self.spray(x, y, 7, { color, WHITE }, 190, 500, 0.4, 2)
				Sfx.play("shatter", 1.4, 0.6)
			elseif style == "water" then
				self.stamp("splash", x, y + 4, big and 76 or 54, color, { life = 0.3, vy = -20 })
				self.spray(x, y, 8, { color, pale }, 190, 640, 0.45, 2, -1.57, 1.8)
				Sfx.play("splash", 1.2, 0.7)
			elseif style == "bolt" or style == "spark" or style == "laser" then
				if style == "laser" then
					self.stamp("spark", x, y, 52, color, { life = 0.18, angle = 45 })
				else
					self.stamp("bolt", x, y - 6, big and 74 or 50, color, { life = 0.22, angle = math.random(-25, 25) })
				end
				self.spray(x, y, 7, { color, WHITE }, 210, 0, 0.25, 1)
				Sfx.play("zap")
			elseif style == "coin" or style == "star" then
				self.stamp("spark", x, y, big and 70 or 46, color, { life = 0.24, spin = 200 })
				self.stamp("spark", x + math.random(-24, 24), y - 20, 22, WHITE, { life = 0.2, wait = 0.08 })
				self.spray(x, y, 7, { color, WHITE }, 170, 520, 0.4, 2)
				Sfx.play("coin", 0.9, 0.6)
			elseif style == "ball" or style == "puck" or style == "wrench" then
				self.stamp(style == "wrench" and "gear" or "boom", x, y, big and 72 or 50, color, { life = 0.22, spin = style == "wrench" and 700 or 0, angle = math.random(-20, 20) })
				self.spray(x, y, 5, { color, WHITE }, 190, 420, 0.3, 2)
				Sfx.play("heavy", 1.4)
			elseif style == "leaf" or style == "book" or style == "card" or style == "note" then
				-- what was thrown scatters
				local shape = style == "book" and "page" or style
				for i = 1, big and 4 or 3 do
					local a = -0.5 - i * 0.55
					self.fly(shape, { x = x, y = y, tx = x + math.cos(a) * 56, ty = y + math.sin(a) * 50, time = 0.34, color = i % 2 == 0 and pale or color, arc = 8, spin = style == "note" and 0 or 700 * dir, angle = 0, size = 0.8 })
				end
				self.stamp("spark", x, y, 40, color, { life = 0.16 })
			elseif style == "orb" then
				self.stamp("rune", x, y, big and 80 or 54, color, { life = 0.32, spin = 220 * dir })
				self.spray(x, y, 6, { color, pale }, 150, 0, 0.35, 2)
			else
				self.stamp("spark", x, y, big and 66 or 42, color, { life = 0.17 })
				self.spray(x, y, 6, { color, pale }, 180, 260, 0.3, 2, aim + math.pi, 1.6)
			end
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
		for i = 1, big and 5 or 3 do
			local a = ({ 0.7, -0.75, 0.05, 1.3, -0.3 })[i]
			self.line(x, y, a, 120 * k, 11, hex(0xCBD7E6), 0.24, "grow", 0, (i - 1) * 0.055)
			self.line(x, y, a, 110 * k, 5, WHITE, 0.24, "grow", 0, (i - 1) * 0.055, 317)
		end
		self.arc(x, y, 40 * k, -2.2, 2.2, hex(0xDDEBFF), 14 * k, 0.05)
		self.stamp("spark", x, y, 80 * k, hex(0xCBD7E6), { life = 0.24, wait = 0.14, angle = 45 })
		Sfx.play("slash", 0.75)
	end
	function play.slam(x, y, k)
		self.quake(x, y + 28, 70 * k, hex(0xA08A6C))
		self.stamp("boom", x, y + 4, 96 * k, hex(0xE8A35A), { life = 0.28, angle = 12 })
		self.ring(x, y + 10, 70 * k, hex(0xE8C39A), 0.3)
		self.shake = math.max(self.shake, 6 * k)
		Sfx.play("boom", 1.3)
	end
	function play.fire(x, y, k)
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
	function play.ice(x, y, k)
		for i = -2, 2 do -- spikes out of the floor
			local h = (62 - math.abs(i) * 14) * k
			self.line(x + i * 15 * k, y + 28 - h / 2, 1.5708 + i * 0.13, h, 13 * k, hex(0x6CC4E8), 0.42, "grow", 0, math.abs(i) * 0.035)
			self.line(x + i * 15 * k + 2, y + 28 - h / 2, 1.5708 + i * 0.13, h * 0.8, 5 * k, WHITE, 0.4, "grow", 0, math.abs(i) * 0.035, 317)
		end
		self.after(0.26, function()
			self.stamp("flake", x, y - 14, 84 * k, hex(0x9FF0FF), { life = 0.42, spin = 90 })
			self.spray(x, y, 10 * k, { hex(0x9FF0FF), WHITE }, 190, 520, 0.5, 2)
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
	function play.water(x, y, k)
		local c = { hex(0x4FA4F7), hex(0x9FD8FF), WHITE }
		for i = 1, amount(20 * k) do
			self.bit(x + math.random(-12, 12) * k, y + 28, math.random(-50, 50) * k, -math.random(240, 460) * k, 900, 0.75, math.random(1, 3) * 3, c[i % 3 + 1], math.random() * 0.16, true)
		end
		self.stamp("splash", x, y, 92 * k, c[1], { life = 0.42, vy = -30 })
		Sfx.play("splash")
	end
	function play.arcane(x, y, k)
		local c = hex(0xB36BF2)
		self.ring(x, y, 100 * k, c, 0.26, true)
		self.stamp("rune", x, y, 104 * k, hex(0xC79BFF), { life = 0.5, spin = 260 })
		self.after(0.2, function()
			self.stamp("boom", x, y, 70 * k, c, { life = 0.22 })
			self.spray(x, y, 14 * k, { c, hex(0x7F8CFF), WHITE }, 210 * k, 0, 0.45, 2)
		end)
		Sfx.play("magic", 0.7)
	end
	function play.star(x, y, k)
		self.spray(x, y, 12 * k, { hex(0xFFE27A), WHITE }, 220 * k, 260, 0.5, 2)
		self.stamp("spark", x, y, 96 * k, hex(0xFFE27A), { life = 0.36, spin = 120 })
		for i = 1, 4 do -- twinkles around it
			local a = i * 1.57 + 0.6
			self.stamp("spark", x + math.cos(a) * 44 * k, y + math.sin(a) * 36 * k, 30, i % 2 == 0 and WHITE or hex(0xFFE27A), { life = 0.24, wait = 0.06 + i * 0.05 })
		end
		Sfx.play("claim", 1.2, 0.5)
	end
	function play.hex(x, y, k)
		local c = { hex(0xC94FD6), hex(0x5B2A86) }
		for i = 1, amount(14 * k) do
			local a, d = i / 14 * math.pi * 2, 64 * k
			self.bit(x + math.cos(a) * d, y + math.sin(a) * d * 0.8, -math.cos(a) * d / 0.34 - math.sin(a) * 60, -math.sin(a) * d * 0.8 / 0.34 + math.cos(a) * 60, 0, 0.34, math.random(2, 3) * 3, c[i % 2 + 1], 0, true)
		end
		self.stamp("eye", x, y - 6, 78 * k, c[1], { life = 0.6, vy = -14 })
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
		self.line(x, y, 1.5708, 120 * k, 12, c[2], 0.3, "grow")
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
		self.line(x, y - 10, 1.5708, 110 * k, 46 * k, c:Lerp(Theme.ink, 0.35), 0.45, "thin", 0, 0, 6)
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
	function play.storm(x, y, k)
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
		self.line(x, y - 6, 1.5708, 100 * k, 40 * k, c:Lerp(Theme.ink, 0.45), 0.4, "thin", 0, 0, 6)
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

	-- A skill landing on a point. big for ultimates; fromX, fromY is the caster.
	function self.play(kind: string, x: number, y: number, big: boolean?, fromX: number?, fromY: number?)
		(play[kind] or play.star)(x, y, big and 1.5 or 1, big == true, fromX or x, fromY or y)
	end

	-- the clock ----------------------------------------------------------------------------
	function self.watch(real: number)
		-- too slow for a while: draw less. Fine again: draw more.
		slowFrames = math.clamp(slowFrames + (real > 1 / 28 and 1 or -0.5), 0, 40)
		self.q = math.clamp(self.q + (slowFrames >= 24 and -0.02 or slowFrames <= 2 and 0.004 or 0), 0.35, 1)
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
				q.fn()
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
					local grow = if k < 0.16 then 0.45 + k / 0.16 * 0.75 elseif k < 0.3 then 1.2 - (k - 0.16) / 0.14 * 0.2 elseif k > 0.72 then 1 - (k - 0.72) / 0.28 * 0.9 else 1
					local size = math.max(math.floor(s.size * grow / 4 + 0.5) * 4, 4) -- in steps: resizing is not free
					if size ~= s.shown then
						s.shown = size
						s.f.Size = UDim2.fromOffset(size, size)
					end
					s.f.Position = UDim2.fromOffset(s.x + s.vx * s.age, s.y + s.vy * s.age)
					s.f.Rotation = s.angle + s.spin * s.age
					s.f.Visible = true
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
					o.f.Rotation = o.angle + (p.spin or 0) * o.age
					if p.pulse then
						local s = o.base * (p.size or 1) * (1 + 0.18 * math.sin(o.age * 50))
						o.f.Size = UDim2.fromOffset(s, s)
					end
					if p.trail and p.color then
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
					local rise = 40 * (1 - (1 - k) ^ 2)
					o.l.Position = UDim2.fromOffset(o.x - 80 + o.vx * k, o.y - rise - 10)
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
