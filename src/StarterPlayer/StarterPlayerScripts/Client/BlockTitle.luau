--!strict
--[[
	The start screen, built of blocks (Title shows its flat picture instead with low effects).
	A gold cube hops across the floor and bursts, its pieces fly together to EVERYTHING PIXEL, and the team
	drops onto the letters. PLAY blows it all up.
	BlockTitle.build(ctx, { looks, menu, show(up) })  -> ready(), skip(), leave()
		looks: { look, v, ev } of the team; menu: no opening; show: how far up the buttons are, 0 to 1
]]
local RunService = game:GetService("RunService")
local Client = script.Parent
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local Sfx = require(Client.Sfx)
local Blocks = require(Client.Blocks)
local World = require(Client.World)

local BlockTitle = {}
local hex = Theme.hex
local WHITE = Color3.new(1, 1, 1)
local GOLD = { hex(0xFFC62E), hex(0xFFB91A), hex(0xFFD24A), hex(0xF7AE12) }
local HOPS = { hex(0x35E0C0), hex(0xFF5FA8), hex(0xFFC62E) } -- the floor lights up in these

local HOP, POP, JOINED, READY = 0.42, 1.3, 2.35, 3.15

local function ease(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

function BlockTitle.build(ctx: any, o: any): any
	local W, H = UI.W, UI.H
	local clock = (o.menu or not UI.motion) and READY + 1 or 0
	local leaving: number? = nil
	local world = World.open(ctx.root, hex(0x8A4BE0), {
		keep = true, line = 0.6, gap = 7,
		camera = function()
			local k = 1 - ease(clock / JOINED)
			local yaw, pitch, down, zoom = 0, 0, 0, 1
			if UI.motion then
				yaw = math.sin(clock * 0.45) * 5 + k * 24
				pitch = math.sin(clock * 0.33) * 1.2 - k * 5
				zoom = 1 + k * 0.35
			end
			if leaving then
				local q = math.clamp((leaving - 0.2) / 0.8, 0, 1) ^ 2
				zoom += q * 1.6
				pitch += q * 10
				down = q * 5
			end
			return yaw, pitch, 0, -down - k * 4, zoom
		end,
	})
	ctx.track(world.close)
	local FRONT = world.FRONT
	local near = world.near(FRONT)

	-- where every piece of the title belongs
	local top = math.max(H * 0.19, UI.topHeight + 34)
	local big = math.min(W * 0.72 / 59, H * 0.02)
	local pieces: { any } = {}
	local parts: { BasePart }, spots: { CFrame } = {}, {}
	for _, l in { { text = "EVERYTHING", px = big, y = top }, { text = "PIXEL", px = big * 1.45, y = top + big * 8.3 } } do
		local dots = Blocks.dots(l.text)
		for _, d in ipairs(dots) do
			local x, y = W / 2 + (d.x - dots.w / 2 + 0.5) * l.px, l.y + (d.y + 0.5) * l.px
			local size = l.px / world.PER * near
			local tone = GOLD[(d.x * 7 + d.y * 13) % 4 + 1]:Lerp(WHITE, d.y == 0 and 0.35 or 0)
			local p = Blocks.part(Vector3.new(size * 1.34, size * 1.34, size * (2.4 + (d.x * 5 + d.y * 3) % 7 * 0.05)), tone, world.folder)
			local a = math.random() * math.pi * 2
			table.insert(parts, p)
			table.insert(pieces, {
				p = p, home = world.spot(x, y, FRONT), color = tone, x = x,
				a = a, out = 14 + math.random() * 22, up = math.random() * 10 - 3, near = math.random() * 16 - 6, -- in the swarm
				late = (x / W) * 0.25 + math.random() * 0.12, rx = math.random() * 12 - 6, ry = math.random() * 12 - 6,
				v = Vector3.new(math.cos(a) * (12 + math.random() * 26), math.random() * 30 - 2, math.random() * 34), -- when it blows up
			})
		end
	end

	-- the team stands on the letters
	local team: { any } = {}
	local tall = big * 9.4
	for i, c in o.looks do
		local root = Blocks.hero(c.look, c.v, c.ev, tall / 24 / world.PER * near, nil, 6)
		root.Parent = world.folder
		team[i] = { root = root, x = W / 2 + (i - (#o.looks + 1) / 2) * big * 12, y = top - tall * 0.46, at = JOINED + 0.2 + i * 0.09, landed = false, hop = READY + 1 + i * 1.3 }
	end

	-- the cube that starts it
	local side = H * 0.05 / world.PER
	local cube = Blocks.part(Vector3.new(side, side, side), GOLD[1], world.folder)
	local hops = { { W * 0.1, H * 0.62 }, { W * 0.32, H * 0.72 }, { W * 0.55, H * 0.78 }, { W * 0.5, H * 0.42 } }
	local hopped = 0

	local flash = UI.new("Frame", ctx.root, { Name = "Flash", Position = UDim2.fromOffset(-200, -200), Size = UDim2.new(1, 400, 1, 400), BackgroundColor3 = hex(0xFFF6DC), BackgroundTransparency = 1, ZIndex = 40 })
	local quiet = clock > 0
	local popped, joined = quiet, quiet
	local shine = READY + 1.5

	local function frame(dt: number)
		dt = math.min(dt, 0.05)
		clock += dt
		if leaving then
			leaving += dt
		end
		local t = clock

		if t < POP then
			local n = math.min(math.floor(t / HOP) + 1, 3)
			local q = (t - (n - 1) * HOP) / (n == 3 and POP - 2 * HOP or HOP)
			local a, b = hops[n], hops[n + 1]
			local high = n == 3 and 0 or math.sin(math.min(q, 1) * math.pi) * H * 0.3
			local p = world.spot(a[1] + (b[1] - a[1]) * q, a[2] + (b[2] - a[2]) * (n == 3 and 1 - (1 - q) ^ 2 or q) - high, FRONT)
			cube.CFrame = Blocks.BASE * CFrame.new(p) * CFrame.Angles(-t * 9, t * 5, 0)
			if n > hopped then
				hopped = n
				Sfx.play("land", 0.9 + n * 0.16, 1.2)
				world.wave(a[1], a[2], HOPS[n], 300, 1.2)
				world.burst(a[1], a[2], { GOLD[1], WHITE }, 10, 8, 0.24)
			end
		else
			cube.CFrame = Blocks.AWAY
			if not popped then
				popped = true
				world.shake = 14
				Sfx.play("boom", 1, 1.2)
				Sfx.play("burst")
				flash.BackgroundTransparency = 0.35
				UI.tween(flash, 0.3, { BackgroundTransparency = 1 })
				world.wave(W / 2, H * 0.72, GOLD[1], W, 1.5)
			end
		end

		-- the pieces
		local mid = world.spot(W / 2, H * 0.42, FRONT)
		for i, q in pieces do
			local at = q.home
			local rot = CFrame.identity
			if t < POP then
				spots[i] = Blocks.AWAY
				continue
			elseif leaving then
				local s = math.max(leaving - 0.18, 0)
				at += q.v * s - Vector3.new(0, 30 * s * s, 0)
				rot = CFrame.Angles(q.rx * s * 1.5, q.ry * s * 1.5, 0)
			elseif t < JOINED + 0.05 then
				local go = math.clamp((t - POP - q.late) / (JOINED - POP - 0.4), 0, 1) ^ 3
				local out = 1 - (1 - math.clamp((t - POP) / 0.35, 0, 1)) ^ 2
				local a = q.a + (t - POP) * 2.6
				at = (mid + Vector3.new(math.cos(a) * q.out, math.sin(a) * q.out * 0.6 + q.up, q.near) * out):Lerp(q.home, go)
				rot = CFrame.Angles(q.rx * (1 - go) * (t - POP + 1), q.ry * (1 - go) * (t - POP + 1), 0)
			elseif UI.motion then
				-- a light runs over the letters now and then
				local d = (t - shine) * 1.1 * W - q.x
				local glint = d > 0 and d < 90 and math.sin(d / 90 * math.pi) or 0
				if glint > 0 or q.lit then
					q.lit = glint > 0
					q.p.Color = q.color:Lerp(WHITE, glint * 0.75)
					at += Vector3.new(0, 0, glint * 0.7)
				end
			end
			spots[i] = Blocks.BASE * CFrame.new(at) * rot
		end
		workspace:BulkMoveTo(parts, spots, Enum.BulkMoveMode.FireCFrameChanged)
		if t > shine + 1.4 then
			shine = t + 3.2
		end
		if not joined and t >= JOINED then
			joined = true
			world.shake = 18
			Sfx.play("heavy", 0.8, 1.6)
			Sfx.play("boom", 0.7, 1)
			world.wave(W / 2, H * 0.7, GOLD[1], W, 1.7)
			world.burst(W / 2, top + big * 9, { GOLD[1], hex(0xFFE27A), WHITE }, 60, 18, 0.3)
		end

		-- the team
		for i, h in team do
			local s = (t - h.at) / 0.32
			local up, turn = 0, UI.motion and math.sin(t * 1.3 + i) * 12 or 0
			if s < 1 then
				up = (1 - math.clamp(s, 0, 1) ^ 2) * H * 0.7
				turn = (1 - math.clamp(s, 0, 1)) * 200
			elseif not h.landed then
				h.landed = true
				if not quiet then
					Sfx.play("jump", 0.9 + i * 0.08, 0.7)
					world.shake = math.max(world.shake, 4)
				end
			elseif UI.motion and not leaving and t > h.hop then
				local b = (t - h.hop) / 0.5
				if b >= 1 then
					h.hop = t + 3 + math.random() * 5
				else
					up, turn = math.sin(b * math.pi) * tall * 0.55, turn + b * 360
				end
			end
			if leaving then
				local b = math.max(leaving - i * 0.03, 0)
				up, turn = 520 * b - 900 * b * b, turn + b * 500
			end
			h.root.CFrame = s > 0 and Blocks.BASE * CFrame.new(world.spot(h.x, h.y - up, FRONT)) * CFrame.Angles(0, math.rad(turn), 0) or Blocks.AWAY
		end

		o.show(leaving and 0 or ease((t - READY) / 0.3))
		if leaving then
			flash.BackgroundTransparency = 1 - math.clamp((leaving - 0.75) / 0.25, 0, 1)
		end
	end
	frame(0)
	ctx.track(RunService.RenderStepped:Connect(frame))

	local self = {}
	function self.ready(): boolean
		return clock >= READY
	end
	-- a tap during the opening jumps to the end of it
	function self.skip()
		if clock < READY then
			quiet, popped, joined, clock = true, true, true, READY
		end
	end
	-- Yields until it is time for the next screen. False when it is already on its way.
	function self.leave(): boolean
		if leaving then
			return false
		end
		leaving = 0
		Sfx.play("claim")
		task.delay(0.18, function()
			if ctx.alive() then
				Sfx.play("burst")
				Sfx.play("boom", 0.9, 1.4)
				world.shake = 20
				world.wave(W / 2, H * 0.7, GOLD[1], W, 2)
			end
		end)
		task.wait(1.05)
		return true
	end
	return self
end

return BlockTitle
