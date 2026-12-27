--!strict
--[[
	Pixel animations for blows and skills, drawn frame by frame. Every pixel is as big as a
	pixel of the fighters, nothing is stretched or tilted, and each one has a start, a peak
	and a way of falling apart.

	Films.get(name, r) -> { { time, ... } }                r is the reach in pixels
	Films.boxes(film, i) -> { { x, y, w, h, tone } }       frame i, worked out when first asked for
	Tones: w white hot, l light, c colour, d dark, k darkest. x, y count from the middle, or
	from the floor for films that stand on it. All face right; the player of the film mirrors.
]]
local Films = {}

type Cell = (x: number, y: number) -> string?
type Film = any

local sin, cos, abs, sqrt, floor, max, min, atan2 = math.sin, math.cos, math.abs, math.sqrt, math.floor, math.max, math.min, math.atan2
local PI = math.pi
local TAU = PI * 2

-- the same "random" numbers every time
local function hash(a: number, b: number): number
	local n = sin(a * 127.1 + b * 311.7) * 43758.5453
	return n - floor(n)
end
local function noise(x: number, y: number): number
	local ix, iy = floor(x), floor(y)
	local fx, fy = x - ix, y - iy
	fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
	local a, b = hash(ix, iy), hash(ix + 1, iy)
	local c, d = hash(ix, iy + 1), hash(ix + 1, iy + 1)
	return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy
end

-- A frame is only a rule at first: which tone each pixel has. Films.boxes works it out.
local function draw(time: number, x0: number, y0: number, x1: number, y1: number, cell: Cell): any
	return { time, floor(x0), floor(y0), floor(x1), floor(y1), cell }
end

-- Turns a frame into as few boxes as possible.
local function boxesOf(frame: any, big: boolean): { { any } }
	local x0, y0, x1, y1, cell = frame[2], frame[3], frame[4], frame[5], frame[6]
	local rows: { [number]: { [number]: string? } } = {}
	for y = y0, y1 do
		local row = {}
		for x = x0, x1 do
			row[x] = cell(x, y)
		end
		rows[y] = row
	end
	if big then
		-- twice the size without fat pixels: corners follow their neighbours
		local none = {}
		local out = {}
		for y = y0, y1 do
			local above, here, below = rows[y - 1] or none, rows[y], rows[y + 1] or none
			local top, low = {}, {}
			for x = x0, x1 do
				local p, a, b, c, d = here[x], above[x], here[x + 1], here[x - 1], below[x]
				if c == a and c ~= d and a ~= b then
					top[x * 2] = a
				else
					top[x * 2] = p
				end
				if a == b and a ~= c and b ~= d then
					top[x * 2 + 1] = b
				else
					top[x * 2 + 1] = p
				end
				if d == c and d ~= b and c ~= a then
					low[x * 2] = c
				else
					low[x * 2] = p
				end
				if b == d and b ~= a and d ~= c then
					low[x * 2 + 1] = d
				else
					low[x * 2 + 1] = p
				end
			end
			out[y * 2], out[y * 2 + 1] = top, low
		end
		rows, x0, y0, x1, y1 = out, x0 * 2, y0 * 2, x1 * 2 + 1, y1 * 2 + 1
	end
	local out: { { any } } = {}
	local open: { [number]: any } = {}
	for y = y0, y1 do
		local still: { [number]: any } = {}
		local row = rows[y]
		local x = x0
		while x <= x1 do
			local tone, from = row[x], x
			repeat
				x += 1
			until x > x1 or row[x] ~= tone
			if tone then
				local up = open[from]
				if up and up[3] == x - from and up[5] == tone then
					up[4] += 1
				else
					up = { from, y, x - from, 1, tone }
					table.insert(out, up)
				end
				still[from] = up
			end
		end
		open = still
	end
	return out
end

local make: { [string]: (r: number) -> Film } = {}

-- blades ------------------------------------------------------------------------------
--[[ A smear that follows the blade from angle a to b: thin tail, fat near the edge, then it
	tears into streaks. flat squeezes it, thick is its width at the widest. ]]
local function smear(r: number, a: number, b: number, thick: number, flat: number): Film
	local turn = abs(b - a)
	local way = b > a and 1 or -1
	local function frame(time: number, tail: number, head: number, fat: number, tones: { string }, grow: number, torn: number): any
		local R = r + grow
		return draw(time, -R - 1, -R * flat - 1, R + 1, R * flat + 1, function(x, y)
			local yy = y / flat
			local d = sqrt(x * x + yy * yy)
			if d > R + 0.4 or d < R - thick * 1.3 then
				return nil
			end
			local k = ((atan2(yy, x) - a) * way) % TAU / turn
			if k > head or k < tail then
				return nil
			end
			local at = (k - tail) / (head - tail)
			local width = thick * fat * sin(PI * at ^ 1.7) ^ 0.75
			local depth = (R + 0.4 - d) / max(width, 0.01)
			if depth > 1 then
				return nil
			elseif torn > 0 and hash(floor(R - d), floor(at * 5 + floor(R - d) * 0.37)) < torn then
				return nil
			end
			return tones[min(floor(depth * #tones) + 1, #tones)]
		end)
	end
	return {
		frame(0.03, 0, 0.5, 0.75, { "w", "w", "l" }, 0, 0),
		frame(0.05, 0.02, 1, 1, { "w", "w", "l", "c", "d" }, 0, 0),
		frame(0.045, 0.22, 1, 0.9, { "w", "l", "c", "c", "d" }, 1, 0),
		frame(0.045, 0.4, 1, 0.8, { "l", "c", "d" }, 1, 0.42),
		frame(0.045, 0.55, 1, 0.7, { "c", "d" }, 2, 0.68),
	}
end
function make.down(r)
	return smear(r, -2.3, 0.95, r * 0.42, 0.88)
end
function make.up(r)
	return smear(r, 1.35, -1.95, r * 0.4, 0.88)
end
function make.sweep(r)
	return smear(r, -2.9, 0.9, r * 0.5, 0.42)
end
function make.whirl(r)
	return smear(r, -3.6, 2.1, r * 0.4, 0.6)
end
function make.chop(r)
	return smear(r, -2.6, 0.75, r * 0.6, 1)
end
function make.heel(r)
	return smear(r, 1.7, -0.7, r * 0.36, 0.8)
end

--[[ A straight cut through the target, at one of four slants. ]]
local function cut(r: number, angle: number): Film
	local ca, sa = cos(angle), sin(angle)
	local function frame(time: number, from: number, to: number, fat: number, tones: { string }, torn: number, split: number): any
		return draw(time, -r - 1, -r - 1, r + 1, r + 1, function(x, y)
			local u, v = (x * ca + y * sa) / r, abs(-x * sa + y * ca)
			if u < from or u > to then
				return nil
			end
			local width = fat * (1 - ((u - from) / (to - from) * 2 - 1) ^ 2) + 0.35
			if v > width or v < split * width then
				return nil
			elseif torn > 0 and hash(floor(u * 7), floor(v)) < torn then
				return nil
			end
			return tones[min(floor(v / width * #tones) + 1, #tones)]
		end)
	end
	return {
		frame(0.03, -1, 0.1, 1.2, { "w" }, 0, 0),
		frame(0.05, -1, 1, 2.6, { "w", "w", "l", "c" }, 0, 0),
		frame(0.05, -0.8, 1, 3.2, { "l", "c", "d" }, 0, 0.3),
		frame(0.05, -0.4, 1, 3.4, { "c", "d" }, 0.35, 0.5),
		frame(0.04, 0, 1, 3.6, { "d" }, 0.6, 0.6),
	}
end
function make.cut1(r)
	return cut(r, 0.72)
end
function make.cut2(r)
	return cut(r, -0.72)
end
function make.cut3(r)
	return cut(r, 0.12)
end
function make.cut4(r)
	return cut(r, 1.25)
end

-- A lance of light; its tip is the middle.
function make.lance(r)
	local function frame(time: number, back: number, front: number, fat: number, tones: { string }, hollow: number, torn: number): any
		return draw(time, -r * 1.6, -7, r * 0.6, 7, function(x, y)
			local ay = abs(y)
			-- two thinner lines ride along
			if ay >= 5 and ay <= 5.5 and x > back * r * 0.75 + (y > 0 and 3 or 0) and x < front * r * 0.3 - (y > 0 and 0 or 5) then
				return (torn == 0 or hash(floor(x / 3), y) > torn) and tones[#tones] or nil
			end
			local k = (x / r - back) / (front - back)
			if k < 0 or k > 1 then
				return nil
			end
			local width = fat * (k < 0.8 and k / 0.8 or (1 - k) / 0.2) + 0.4
			if ay > width or ay < hollow * width then
				return nil
			elseif torn > 0 and hash(floor(x / 3), y + 9) < torn then
				return nil
			end
			return tones[min(floor(ay / width * #tones) + 1, #tones)]
		end)
	end
	return {
		frame(0.03, -1.6, 0, 1, { "w" }, 0, 0),
		frame(0.05, -1.4, 0.5, 3.2, { "w", "w", "l", "c" }, 0, 0),
		frame(0.045, -0.9, 0.55, 3.4, { "l", "c", "d" }, 0, 0),
		frame(0.045, -0.6, 0.6, 3.2, { "c", "d" }, 0.35, 0.35),
		frame(0.04, -0.2, 0.6, 3, { "d" }, 0.4, 0.6),
	}
end

-- Three claw marks, one after the other.
function make.claws(r)
	local gap = r * 0.5
	local function frame(time: number, reach: { number }, fat: number, tones: { string }, torn: number): any
		return draw(time, -r * 1.5, -r, r * 1.5, r, function(x, y)
			for i = -1, 1 do
				local k = (y / r + 1) / 2
				if k <= reach[i + 2] then
					local mid = i * gap - y * 0.5 + (1 - (y / r) ^ 2) * r * 0.22
					local width = fat * (1 - (k * 2 - 1) ^ 2) + 0.3
					local off = abs(x - mid)
					if off <= width and (torn == 0 or hash(floor(y / 2), i) > torn) then
						return tones[min(floor(off / width * #tones) + 1, #tones)]
					end
				end
			end
			return nil
		end)
	end
	return {
		frame(0.03, { 1, 0.6, 0.2 }, 1.2, { "w" }, 0),
		frame(0.05, { 1, 1, 1 }, 2.1, { "w", "l", "c" }, 0),
		frame(0.06, { 1, 1, 1 }, 2, { "l", "c", "d" }, 0),
		frame(0.05, { 1, 1, 1 }, 1.6, { "c", "d" }, 0.35),
		frame(0.04, { 1, 1, 1 }, 1, { "d" }, 0.6),
	}
end

-- Two rows of teeth snapping shut.
function make.jaws(r)
	local function frame(time: number, open: number, tones: { string }, torn: number): any
		return draw(time, -r, -r * 1.4, r, r * 1.4, function(x, y)
			local side = y < 0 and -1 or 1
			local curve = (x / r) ^ 2 * 3
			local depth = side * y - open - curve + r * 0.5 -- 0 at the points of the teeth
			local step = 6
			local tooth = abs(((x + (side > 0 and step / 2 or 0)) % step) - step / 2) / (step / 2)
			if side * y < 0 or depth < tooth * 5 - (open < 1 and 2 or 0) or depth > 9 - abs(x) / r * 3 then
				return nil
			elseif torn > 0 and hash(floor(x / 2), floor(y / 2)) < torn then
				return nil
			end
			return depth > 7 and tones[3] or tooth > 0.55 and tones[2] or tones[1]
		end)
	end
	return {
		frame(0.04, r * 0.95, { "w", "l", "c" }, 0),
		frame(0.03, r * 0.6, { "w", "l", "c" }, 0),
		frame(0.08, r * 0.22, { "w", "l", "c" }, 0),
		frame(0.05, r * 0.25, { "l", "c", "d" }, 0.3),
		frame(0.04, r * 0.3, { "c", "d", "d" }, 0.6),
	}
end

-- blows -------------------------------------------------------------------------------
-- The flash of a hit: uneven spikes that shoot out, hollow, and leave only their tips.
local function star(r: number, seed: number, count: number, lean: number): Film
	local spikes = {}
	for i = 1, count do
		local a = (i + (hash(i, seed) - 0.5) * 0.7) / count * TAU
		-- longer to the side the blow goes to
		spikes[i] = { a = a, len = (0.55 + hash(i, seed + 9) * 0.45) * (1 + lean * cos(a)) / (1 + lean) }
	end
	local function edge(x: number, y: number, wide: number): number
		local a, best = atan2(y, x), 0.3
		for _, s in spikes do
			local off = abs((a - s.a + PI) % TAU - PI)
			best = max(best, s.len * (1 - off / wide))
		end
		return best
	end
	local function frame(time: number, size: number, wide: number, hollow: number, tones: { string }): any
		local R = r * size
		return draw(time, -R - 1, -R - 1, R + 1, R + 1, function(x, y)
			local d = sqrt(x * x + y * y) / R
			local e = edge(x, y, wide)
			if d > e or d < e * hollow then
				return nil
			end
			return tones[min(floor(d / e * #tones) + 1, #tones)]
		end)
	end
	return {
		frame(0.03, 0.55, 0.9, 0, { "w" }),
		frame(0.045, 1, 0.5, 0, { "w", "w", "l", "c" }),
		frame(0.04, 1.1, 0.42, 0.45, { "l", "l", "l", "c" }),
		frame(0.04, 1.15, 0.36, 0.68, { "c", "c", "c", "d" }),
		frame(0.03, 1.2, 0.3, 0.84, { "d" }),
	}
end
function make.hit(r)
	return star(r, 3, 7, 0.35)
end
function make.hit2(r)
	return star(r, 8, 6, 0.35)
end
function make.crit(r)
	return star(r, 5, 10, 0.2)
end

-- A burst of fire and smoke: white hot, then colour, then lumps of smoke drifting apart.
function make.boom(r)
	local function frame(time: number, size: number, hollow: number, hole: number, tones: { string }, n: number): any
		local R = r * size
		return draw(time, -R * 1.2, -R * 1.2, R * 1.2, R * 1.2, function(x, y)
			local d = sqrt(x * x + y * y)
			local a = atan2(y, x)
			local e = R * (0.78 + 0.42 * noise(cos(a) * 2.2 + 7, sin(a) * 2.2 + n))
			if d > e or d < e * hollow then
				return nil
			end
			local lump = noise(x / 3.2 + 20, y / 3.2 + n * 0.6)
			if lump < hole then
				return nil
			end
			-- lit from the top left
			local shade = d / e + (x + y) / R * 0.12 + (0.5 - lump) * 0.35
			return tones[math.clamp(floor(shade * #tones) + 1, 1, #tones)]
		end)
	end
	return {
		frame(0.035, 0.5, 0, 0, { "w" }, 1),
		frame(0.05, 0.82, 0, 0, { "w", "w", "l", "c" }, 1),
		frame(0.06, 1, 0, 0, { "w", "l", "c", "c", "d" }, 2),
		frame(0.06, 1.08, 0.35, 0.3, { "l", "c", "d", "d" }, 3),
		frame(0.06, 1.14, 0.55, 0.48, { "c", "d", "k" }, 4),
		frame(0.055, 1.2, 0.7, 0.62, { "d", "k" }, 5),
	}
end

-- Dust rolling away along the floor.
function make.dust(r)
	local film = {}
	for f = 1, 6 do
		local t = f / 6
		local out = 1 - (1 - t) ^ 2.2
		local puffs = {}
		for i = 1, 7 do
			local side = i % 2 == 0 and 1 or -1
			local far = 0.35 + hash(i, 4) * 0.65
			local size = r * (0.16 + hash(i, 6) * 0.14) * (t < 0.35 and 0.6 + t * 1.3 or 1.05 - (t - 0.35) * 1.35)
			puffs[i] = { x = side * r * far * out, y = -size * 0.75 - t * r * 0.1 * hash(i, 8), r = size }
		end
		film[f] = draw(0.045, -r * 1.35, -r * 0.75, r * 1.35, 0, function(x, y)
			for _, p in puffs do
				local dx, dy = (x - p.x) / max(p.r, 0.1), (y - p.y) / max(p.r, 0.1)
				if dx * dx + dy * dy < 1 then
					local lit = -dx * 0.5 - dy
					return lit > 0.45 and "l" or lit > -0.35 and "c" or "d"
				end
			end
			return nil
		end)
	end
	return film
end

-- The floor breaks open.
function make.crack(r)
	local lines = {}
	for i = 1, 6 do
		local a = (i + hash(i, 2) * 0.6) / 6 * TAU
		local points, x, y = {}, 0, 0
		for s = 1, 5 do
			local bend = a + (hash(i, s + 20) - 0.5) * 1.3
			local step = r / 5 * (0.7 + hash(i, s) * 0.6)
			points[s] = { x, y, x + cos(bend) * step, y + sin(bend) * step * 0.34 }
			x, y = points[s][3], points[s][4]
		end
		lines[i] = points
	end
	local function near(x: number, y: number, upto: number): number
		local best = 99
		for _, line in lines do
			for s = 1, upto do
				local p = line[s]
				local dx, dy = p[3] - p[1], p[4] - p[2]
				local k = math.clamp(((x - p[1]) * dx + (y - p[2]) * dy) / max(dx * dx + dy * dy, 0.01), 0, 1)
				best = min(best, sqrt((x - p[1] - dx * k) ^ 2 + (y - p[2] - dy * k) ^ 2) + s * 0.1)
			end
		end
		return best
	end
	local function frame(time: number, upto: number, wide: number, tone: string, rim: string?): any
		return draw(time, -r * 1.2, -r * 0.5, r * 1.2, r * 0.5, function(x, y)
			if near(x, y, upto) < wide then
				return tone
			elseif rim and near(x, y - 1, upto) < wide then
				return rim
			end
			return nil
		end)
	end
	return { frame(0.03, 2, 1.1, "l"), frame(0.05, 4, 1.1, "k", "l"), frame(0.16, 5, 0.95, "k", "c"), frame(0.12, 5, 0.75, "k"), frame(0.1, 4, 0.62, "d") }
end

-- elements ----------------------------------------------------------------------------
-- Tongues of fire standing on the floor.
function make.flame(r)
	local film = {}
	local tall = { 0.45, 0.8, 1.05, 1.15, 1.1, 1, 0.9, 0.75 }
	for f = 1, 8 do
		local H = r * 1.7 * tall[f]
		local lift = f > 5 and (f - 5) / 4 or 0 -- the foot goes out first
		film[f] = draw(0.045, -r, -r * 2.1, r, 0, function(x, y)
			local h = -y / H
			if h > 1 or h < lift then
				return nil
			end
			local sway = sin(h * 5 + f * 1.3) * h * r * 0.16
			local tongue = 0.62 + 0.75 * noise((x + sway) / (r * 0.24) + 5, h * 2.4 + f * 0.8)
			local wide = r * 0.72 * (1 - h) ^ 0.75 * tongue * (1 - lift * 0.5)
			local d = abs(x - sway) / max(wide, 0.1)
			if d > 1 then
				return nil
			end
			local heat = d + h * 0.45 + (f > 5 and (f - 5) * 0.16 or f == 1 and -0.6 or 0)
			return heat < 0.32 and "w" or heat < 0.62 and "l" or heat < 1 and "c" or "d"
		end)
	end
	return film
end

-- Crystals that shoot up, glint, crack and fall to pieces.
function make.ice(r)
	local shards = { { 0, 1, 0.2 }, { -0.42, 0.78, 0.16 }, { 0.46, 0.7, 0.16 }, { -0.85, 0.5, 0.13 }, { 0.9, 0.46, 0.13 } }
	local function frame(time: number, grow: number, tones: { string }, torn: number, glint: number, sink: number): any
		return draw(time, -r * 1.3, -r * 1.7, r * 1.3, 0, function(x, y)
			for i, s in shards do
				local a = s[1] * 0.75
				local X, Y = x - s[1] * r * 0.42, y - sink * (i % 2 + 0.4)
				local u, v = X * sin(a) - Y * cos(a), X * cos(a) + Y * sin(a)
				local len, wide = r * 1.6 * s[2] * min(grow * (1.2 - i * 0.05), 1), r * s[3]
				if u >= -1 and u <= len then
					local half = wide * min((len - u) / (len * 0.35), 1)
					if abs(v) <= half then
						if torn > 0 and hash(floor(x / 3) + i, floor(y / 3)) < torn then
							return nil
						elseif glint > 0 and abs(u - len * glint - v * 0.8) < 1.3 then
							return "w"
						end
						return v < -half * 0.35 and tones[1] or v < half * 0.45 and tones[2] or tones[3]
					end
				end
			end
			return nil
		end)
	end
	return {
		frame(0.03, 0.4, { "w", "w", "l" }, 0, 0, 0), frame(0.04, 0.85, { "w", "l", "c" }, 0, 0, 0), frame(0.07, 1, { "l", "c", "d" }, 0, 0.3, 0),
		frame(0.07, 1, { "l", "c", "d" }, 0, 0.75, 0), frame(0.05, 1, { "w", "l", "c" }, 0.25, 0, 1), frame(0.05, 1, { "l", "c", "d" }, 0.5, 0, 4), frame(0.05, 1, { "c", "d", "d" }, 0.75, 0, 8),
	}
end

-- A crown of water.
function make.splash(r)
	local film = {}
	for f = 1, 7 do
		local t = f / 7
		local drops = {}
		for i = 1, 9 do
			local a = -PI / 2 + (i - 5) / 4 * 1.05
			local v = 0.8 + hash(i, 3) * 0.5
			local X, Y = cos(a) * v * t * r * 1.5, sin(a) * v * t * r * 3 + t * t * r * 3
			local size = r * (0.2 - t * 0.12) * (0.8 + hash(i, 5) * 0.6)
			drops[i] = { X, Y, size, cos(a) * v * r * 1.5, sin(a) * v * r * 3 + 2 * t * r * 3 }
		end
		film[f] = draw(0.05, -r * 1.9, -r * 2, r * 1.9, 2, function(x, y)
			-- the ring on the floor
			local ring = sqrt((x / (r * (0.35 + t * 0.9))) ^ 2 + (y / (r * (0.12 + t * 0.2))) ^ 2)
			if ring < 1 and ring > 0.5 + t * 0.32 and (f < 6 or hash(floor(x / 3), f) > 0.5) then
				return ring > 0.85 and "l" or "c"
			end
			for _, d in drops do
				if d[2] <= 1 then
					-- a drop with a tail along its way
					local len = sqrt(d[4] ^ 2 + d[5] ^ 2)
					local ux, uy = d[4] / len, d[5] / len
					local dx, dy = x - d[1], y - d[2]
					local along, side = dx * ux + dy * uy, abs(-dx * uy + dy * ux)
					local tail = r * 0.75 * (1 - t)
					if along <= d[3] and along >= -tail and side <= d[3] * (along > 0 and 1 or 1 + along / max(tail, 0.1)) + 0.2 then
						return side < d[3] * 0.35 and "w" or dx < 0 and "l" or "c"
					end
				end
			end
			return nil
		end)
	end
	return film
end

-- Sparks jumping out of the target, different in every frame.
function make.zap(r)
	local film = {}
	for f, size in { 0.6, 1, 0.85, 1.05, 0.7 } do
		local segs = {}
		for i = 1, 5 do
			local a = (i + hash(i, f * 7)) / 5 * TAU
			local x, y = 0, 0
			for s = 1, 4 do
				local bend = a + (s % 2 == 0 and 0.75 or -0.75) * (0.5 + hash(i + s, f))
				local step = r * size / 3.2
				table.insert(segs, { x, y, x + cos(bend) * step, y + sin(bend) * step, s })
				x, y = x + cos(bend) * step, y + sin(bend) * step
			end
		end
		film[f] = draw(0.04, -r * 1.3, -r * 1.3, r * 1.3, r * 1.3, function(x, y)
			local best = 99
			for _, p in segs do
				local dx, dy = p[3] - p[1], p[4] - p[2]
				local k = math.clamp(((x - p[1]) * dx + (y - p[2]) * dy) / max(dx * dx + dy * dy, 0.01), 0, 1)
				best = min(best, sqrt((x - p[1] - dx * k) ^ 2 + (y - p[2] - dy * k) ^ 2) + p[5] * 0.22)
			end
			if x * x + y * y < (r * 0.22 * (f == 1 and 1.8 or 1)) ^ 2 then
				return f < 4 and "w" or "l"
			end
			return best < 0.95 and (f < 5 and "w" or "l") or best < 1.75 and "c" or best < 2.2 and f < 4 and "d" or nil
		end)
	end
	return film
end

-- Magic: a flash, a ring that opens, and lights that scatter.
function make.magic(r)
	local function frame(time: number, ring: number, thick: number, core: number, tones: { string }, parts: number): any
		return draw(time, -r * 1.2, -r * 1.2, r * 1.2, r * 1.2, function(x, y)
			local d, a = sqrt(x * x + y * y), atan2(y, x)
			-- a four-pointed light in the middle
			local ax, ay = abs(x), abs(y)
			if core > 0 and sqrt(ax) + sqrt(ay) < sqrt(r * core) then
				return ax + ay < r * core * 0.35 and "w" or tones[1]
			end
			local off = abs(d - ring * r)
			if off < thick and (parts == 0 or (a / TAU * parts + ring) % 1 < 0.62) then
				return off < thick * 0.4 and tones[1] or d < ring * r and tones[3] or tones[2]
			end
			-- lights riding on the ring
			for i = 1, 6 do
				local b = i / 6 * TAU + ring * 1.4
				local px, py = cos(b) * r * min(ring + 0.12, 1.12), sin(b) * r * min(ring + 0.12, 1.12)
				if abs(x - px) + abs(y - py) < (parts > 0 and 1.8 or 2.6) then
					return tones[1]
				end
			end
			return nil
		end)
	end
	return {
		frame(0.035, 0.15, 1.5, 0.9, { "w", "w", "l" }, 0), frame(0.05, 0.5, 2.6, 1.1, { "w", "l", "c" }, 0), frame(0.055, 0.78, 2, 0.7, { "l", "c", "d" }, 0),
		frame(0.055, 0.95, 1.4, 0.35, { "l", "c", "d" }, 7), frame(0.05, 1.04, 1, 0, { "c", "d", "d" }, 9),
	}
end

-- A glint, with two smaller ones that answer it.
function make.glint(r)
	local function frame(time: number, sizes: { number }, tones: { string }): any
		local at = { { 0, 0 }, { r * 0.72, -r * 0.55 }, { -r * 0.66, r * 0.5 } }
		return draw(time, -r * 1.2, -r * 1.2, r * 1.2, r * 1.2, function(x, y)
			for i, p in at do
				local ax, ay = abs(x - floor(p[1])), abs(y - floor(p[2]))
				local s = r * sizes[i]
				if s > 0 and sqrt(ax) + sqrt(ay) <= sqrt(s) then
					return ax + ay < s * 0.3 and tones[1] or tones[2]
				end
			end
			return nil
		end)
	end
	return {
		frame(0.03, { 0.4, 0, 0 }, { "w", "w" }), frame(0.05, { 1.1, 0.2, 0 }, { "w", "l" }), frame(0.05, { 0.8, 0.5, 0.2 }, { "w", "c" }),
		frame(0.05, { 0.4, 0.35, 0.5 }, { "l", "c" }), frame(0.05, { 0.15, 0.15, 0.3 }, { "l", "d" }),
	}
end

-- A magic circle: drawn stroke by stroke, turns, then breaks up. flat 1 faces us, less lies down.
local function sigil(r: number, flat: number): Film
	local film = {}
	for f = 1, 10 do
		local t = f / 10
		local turn = t * 0.9
		local shown = min(t * 3.4, 1) -- how much of it has been drawn
		local fade = f > 7 and (f - 7) * 0.27 or 0
		film[f] = draw(0.05, -r - 1, -r * flat - 1, r + 1, r * flat + 1, function(x, y)
			local yy = y / flat
			local d, a = sqrt(x * x + yy * yy), atan2(yy, x)
			local soft = flat < 1 and abs(sin(a)) * 0.5 / flat or 0 -- lying circles need thicker far sides
			if (a / TAU + 0.5) > shown or fade > 0 and hash(floor(a * 9), floor(d / 3)) < fade then
				return nil
			end
			if abs(d - r) < 0.7 + soft then
				return f < 5 and "w" or "l"
			elseif abs(d - r * 0.72) < 0.55 + soft then
				return "c"
			elseif d < r and d > r * 0.72 then
				-- signs between the two rings
				local k = (a + turn) / TAU * 10
				local at = k % 1
				local high = (d / r - 0.72) / 0.28
				if at > 0.3 and at < 0.7 and high > 0.22 and high < 0.8 and hash(floor(k), floor(high * 4) + floor(at * 5) * 3) > 0.4 then
					return "l"
				end
				return nil
			elseif d < r * 0.72 then
				-- two triangles turning the other way
				for i = 0, 1 do
					local b = (a - turn * 1.6 + i * PI / 3) % (TAU / 3) - TAU / 6
					if abs(d * cos(b) - r * 0.36) < 0.6 + soft then
						return i == 0 and "l" or "c"
					end
				end
				if d < r * (0.1 + 0.06 * sin(f)) + 0.5 then
					return "w"
				end
			end
			return nil
		end)
	end
	return film
end
function make.circle(r)
	return sigil(r, 0.4)
end
function make.sigil(r)
	return sigil(r, 1)
end

-- A whirlpool in the air.
function make.vortex(r)
	local film = {}
	for f = 1, 9 do
		local t = f / 9
		local size = r * (t < 0.35 and 0.35 + t * 1.86 or t > 0.75 and 1 - (t - 0.75) * 3 or 1)
		film[f] = draw(0.05, -size - 1, -size - 1, size + 1, size + 1, function(x, y)
			local d, a = sqrt(x * x + y * y) / size, atan2(y, x)
			if d > 1 then
				return nil
			elseif d < 0.2 then
				return "w"
			end
			local arm = (a / TAU * 3 + d * 1.5 - f * 0.34) % 1
			local wide = 0.62 - d * 0.42
			if arm < wide then
				return arm < wide * 0.3 and "w" or arm < wide * 0.65 and "l" or "c"
			end
			return d < 0.62 and "d" or nil
		end)
	end
	return film
end

-- Light rising around someone: a ring on the floor and streaks going up.
function make.aura(r)
	local film = {}
	for f = 1, 10 do
		local t = f / 10
		film[f] = draw(0.05, -r - 1, -r * 2.3, r + 1, r * 0.3 + 1, function(x, y)
			local yy = y / 0.3
			local d = sqrt(x * x + yy * yy)
			local R = r * min(t * 3, 1)
			if abs(d - R) < 1 + abs(yy) / r * 1.6 and (t < 0.7 or hash(floor(x / 2), f) > (t - 0.6) * 2) then
				return t < 0.4 and "w" or "l"
			end
			-- a third of the columns carry a streak, each with its own start, speed and length
			local col = floor(x)
			if hash(col, 1) < 0.36 and abs(x) < r * 0.92 then
				local start = hash(col, 2) * 0.45
				local k = (t - start) / 0.55
				if k > 0 and k < 1 then
					local head = -k * r * (1.5 + hash(col, 3) * 0.8)
					local len = r * (0.25 + hash(col, 4) * 0.55) * (1 - k * 0.6)
					local along = (y - head) / len
					if along >= 0 and along < 1 then
						return along < 0.25 and "w" or along < 0.6 and "l" or "c"
					end
				end
			end
			return nil
		end)
	end
	return film
end

-- A shock wave.
function make.ring(r)
	local function frame(time: number, size: number, thick: number, tone: string, torn: number): any
		return draw(time, -r - 1, -r - 1, r + 1, r + 1, function(x, y)
			local d = sqrt(x * x + y * y)
			if abs(d - size * r) > thick / 2 or torn > 0 and hash(floor(atan2(y, x) * 5), 3) < torn then
				return nil
			end
			return tone
		end)
	end
	return { frame(0.03, 0.4, 4, "w", 0), frame(0.05, 0.68, 3, "l", 0), frame(0.05, 0.86, 2.2, "c", 0), frame(0.05, 0.96, 1.5, "c", 0.3), frame(0.05, 1, 1.2, "d", 0.6) }
end

local made: { [string]: Film } = {}
function Films.get(name: string, r: number): Film
	local key = name .. r
	local film = made[key]
	if not film then
		-- big ones are drawn small and doubled; drawing them pixel by pixel takes too long
		local big = r > 22 and name ~= "ring"
		film = make[name](big and r // 2 or r)
		film.big = big
		made[key] = film
	end
	return film
end

function Films.boxes(film: any, i: number): { { any } }
	local frame = film[i]
	if not frame.boxes then
		frame.boxes = boxesOf(frame, film.big)
	end
	return frame.boxes
end

-- Films that stand on the floor instead of hanging around their middle.
Films.onFloor = { circle = true, aura = true, dust = true, crack = true, flame = true, ice = true, splash = true } :: { [string]: boolean }

function Films.names(): { string }
	local out = {}
	for name in make do
		table.insert(out, name)
	end
	table.sort(out)
	return out
end

return Films
