--!strict
--[[
	The big moment for something rare: a hero from a case or gear from a dungeon. The rarer it
	is, the more happens. Epic gathers light, Legendary adds an impact frame and a pillar,
	Mythic calls lightning, Divine and up fly through the stars, and the last two hold their breath: a ? and then a !

	Reveal.play(ctx, layer, { tier, color, dark, draw, rarity, name, line, tag, tagColor, odds })
		odds = 49 shows "1 IN 49".
		ctx.skip = true jumps to the end; draw(label, dark?) paints the picture.
	With ctx.world (from Reveal.backdrop) it happens in a room of blocks: grid() returns a key and the
	picture as a grid, and it stands there as real blocks and turns.
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Client = script.Parent
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local Sfx = require(Client.Sfx)
local Sprite = require(Client.Sprite)
local Effects = require(Client.Effects)
local World = require(Client.World)
local SpriteArt = require(RS.UIAssets.SpriteArt)
local Rarity = require(RS.Shared.Rarity)

local Reveal = { FROM = 4 } -- the first tier that gets one
local WHITE = Color3.new(1, 1, 1)

-- False when skipped.
function Reveal.wait(ctx: any, seconds: number): boolean
	local t = os.clock()
	while os.clock() - t < seconds do
		if ctx.skip or ctx.dead then
			return false
		end
		RunService.RenderStepped:Wait()
	end
	return not (ctx.skip or ctx.dead)
end
local wait = Reveal.wait

-- "1 IN 8,214" on a badge that ends at x, counting up to its number.
function Reveal.odds(parent: Instance, x: number, y: number, n: number, color: Color3)
	local text = "1 IN " .. UI.short(n)
	local w = #text * 14 + 26
	local box = UI.panel(parent, { x - w, y, w, 36 }, { color = Theme.ink, edge = color, z = 9 })
	box.Rotation = -4
	local label = UI.text(box, text, { 0, 0, 0, 0 }, { font = "title", size = 14, align = "c", color = Theme.gold })
	label.Name = "Odds"
	if not UI.motion or n < 10 then
		return
	end
	task.spawn(function()
		local t0, time = os.clock(), math.min(0.25 + math.log10(n) * 0.15, 1)
		while box.Parent do
			local k = math.min((os.clock() - t0) / time, 1)
			label.Text = "1 IN " .. UI.short(math.max(math.floor(n ^ k + 0.5), 1))
			if k >= 1 then
				label.Text = text
				local pop = UI.new("UIScale", box, { Scale = 1.25 })
				UI.tween(pop, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
				return
			end
			RunService.RenderStepped:Wait()
		end
	end)
end

-- Effects on a layer of the interface; they stop with the layer. tick(dt, time) runs every frame.
function Reveal.field(layer: Instance, z: number, tick: ((dt: number, time: number) -> ())?): any
	local field = UI.frame(layer, { 0, 0, UI.W, UI.H }, nil, { ZIndex = z })
	local fx = Effects.new(field)
	local time = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		if not field.Parent then
			conn:Disconnect()
			return
		end
		dt = math.min(dt, 0.05)
		time += dt
		if tick then
			tick(dt, time)
		end
		fx.step(dt)
		local s = UI.motion and math.floor(fx.shake) or 0
		field.Position = UDim2.fromOffset(math.random(-1, 1) * s, math.random(-1, 1) * s)
	end)
	return fx
end

-- The place where things are opened: a room of blocks (World), or with low effects slow beams of light on
-- a coloured wall. Returns set(colour), which lets another light in, and the room.
function Reveal.backdrop(layer: Frame, first: Color3): ((color: Color3, time: number?) -> (), any)
	local W, H = UI.W, UI.H
	local world = World.open(layer, first)
	if world then
		layer.BackgroundTransparency = 1
		return world.light, world
	end
	local wall = UI.frame(layer, { 0, 0, 0, 0 }, first:Lerp(Theme.night, 0.62), { Name = "Backdrop", ZIndex = 0, ClipsDescendants = true })
	local beams = {}
	for i = 1, 9 do
		beams[i] = UI.frame(wall, { 0, 0, 1, 1 }, first, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = i % 2 == 0 and 0.86 or 0.91 })
		beams[i].Position, beams[i].Size = UDim2.fromOffset(W / 2, H * 0.48), UDim2.fromOffset(W * 1.5, i % 2 == 0 and 34 or 58)
		beams[i].Rotation = i / 9 * 180
	end
	local floor = UI.frame(wall, { 0, 0, 1, 1 }, first:Lerp(Theme.night, 0.42), { AnchorPoint = Vector2.new(0.5, 0.5) })
	floor.Position, floor.Size = UDim2.fromOffset(W / 2, H * 0.9), UDim2.fromOffset(W * 1.3, H * 0.4)
	UI.new("UICorner", floor, { CornerRadius = UDim.new(0.5, 0) })
	if UI.motion then
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function(dt)
			if not wall.Parent then
				conn:Disconnect()
				return
			end
			for i, b in beams do
				b.Rotation = (b.Rotation + dt * (i % 2 == 0 and 7 or -4)) % 360
			end
		end)
	end
	return function(color: Color3, time: number?)
		UI.tween(wall, time or 0.25, { BackgroundColor3 = color:Lerp(Theme.night, 0.62) })
		UI.tween(floor, time or 0.25, { BackgroundColor3 = color:Lerp(Theme.night, 0.42) })
		for _, b in beams do
			UI.tween(b, time or 0.25, { BackgroundColor3 = color })
		end
	end, nil
end

function Reveal.play(ctx: any, layer: Instance, o: any)
	UI.clear(layer)
	local W, H = UI.W, UI.H
	local tier, color, dark = o.tier, o.color, o.dark
	local cx, cy = W / 2, H * 0.4
	local size = math.floor(H * 0.42 / 24) * 24
	local world = o.grid and ctx.world or nil
	local back = UI.frame(layer, { 0, 0, 0, 0 }, dark:Lerp(Theme.ink, 0.45), { BackgroundTransparency = world and 1 or 0 })
	if world then
		world.light(color)
	end
	local ticks: { [string]: (dt: number, t: number) -> () } = {}
	local fx = Reveal.field(layer, 2, function(dt, time)
		if tier >= 10 then -- Secret has every colour
			color = Rarity.get(Rarity.order[math.floor(time * 6) % 8 + 2]).color
		end
		for _, tick in ticks do
			tick(dt, time)
		end
	end)
	local floor = H * 0.66

	-- light gathers in the middle ------------------------------------------------------
	local going = not ctx.skip
	if going then
		fx.stamp("swirl", cx, cy, size * 0.9, color, { life = 0.75 + tier * 0.06, spin = 300 })
		fx.stamp("rune", cx, cy, size * 1.3, color, { life = 0.75 + tier * 0.06, spin = -160, z = 313 })
		ticks.gather = function()
			for _ = 1, 2 + math.floor(tier / 3) do
				local a, d = math.random() * math.pi * 2, W * (0.3 + math.random() * 0.25)
				fx.bit(cx + math.cos(a) * d, cy + math.sin(a) * d * 0.7, -math.cos(a) * d / 0.45, -math.sin(a) * d * 0.7 / 0.45, 0, 0.44, math.random(1, 3) * 3, math.random() < 0.3 and WHITE or color)
			end
		end
		Sfx.play("magic", 0.6, 1.6)
		going = wait(ctx, 0.5 + tier * 0.05)
	end
	if going and tier >= 7 then
		-- flying through the stars
		ticks.warp = function()
			for _ = 1, 3 do
				local a, d = math.random() * math.pi * 2, size * (0.3 + math.random() * 0.5)
				fx.line(cx + math.cos(a) * d, cy + math.sin(a) * d, a, 90 + math.random() * 160, math.random(3, 6), math.random() < 0.4 and color or WHITE, 0.3, "out", 1300)
			end
		end
		Sfx.play("ult", 0.7, 1.4)
		going = wait(ctx, 0.75)
	end
	if going and tier >= 6 then
		for i = 1, tier >= 8 and 4 or 3 do
			local x = cx + math.random(-160, 160)
			fx.lightning(x, -20, cx, cy, i % 2 == 0 and WHITE or color, 9 + i * 2, 0.26)
			fx.stamp("bolt", cx + math.random(-90, 90), cy + math.random(-60, 60), 70 + i * 14, color, { life = 0.24 })
			fx.shake = 5 + i * 3
			if world then
				world.shake = 8 + i * 5
				world.wave(cx, floor, i % 2 == 0 and WHITE or color, 420, 0.8 + i * 0.15)
			end
			Sfx.play("thunder", 1 + i * 0.12, 0.9)
			going = wait(ctx, 0.17)
			if not going then
				break
			end
		end
	end
	if going and tier >= 9 then
		-- silence. Never black: the owner does not want the picture covered with it
		ticks.gather, ticks.warp = nil :: any, nil :: any
		local still = UI.frame(layer, { 0, 0, 0, 0 }, color:Lerp(Theme.night, 0.6), { ZIndex = 20, BackgroundTransparency = world and 1 or 0 })
		local mark = UI.text(still, world and "" or "?", { 0, 0, 0, 0 }, { font = "title", size = 60, align = "c", color = color })
		local sign = world and UI.frame(still, { 0, 0, 0, 0 })
		if world then
			world.light(color:Lerp(Theme.night, 0.5), 0.2)
			world.word(sign, "?", color, cx, cy, size * 0.8)
		end
		Sfx.play("lose", 1.4, 0.7)
		going = wait(ctx, 0.8)
		if world then
			sign:Destroy()
			world.light(color, 0.15)
			world.wave(cx, floor, color, W, 1.4)
			world.shake = 16
			world.word(UI.frame(still, { 0, 0, 0, 0 }), "!", WHITE, cx, cy, size)
		else
			mark.Text = "!"
		end
		going = going and wait(ctx, 0.4)
		still:Destroy()
	end
	ticks.gather, ticks.warp = nil :: any, nil :: any

	-- one impact frame ------------------------------------------------------------------
	if going and tier >= 5 and UI.motion then
		local flat = UI.frame(layer, { 0, 0, 0, 0 }, color, { ZIndex = 20, ClipsDescendants = true })
		for i = 1, 26 do
			local a = i / 26 * math.pi * 2
			local from, len = size * (0.6 + math.random() * 0.3), W
			local r = UI.frame(flat, { 0, 0, 1, 1 }, Theme.ink, { AnchorPoint = Vector2.new(0.5, 0.5), Rotation = math.deg(a) })
			r.Size = UDim2.fromOffset(len, math.random(4, 18))
			r.Position = UDim2.fromOffset(cx + math.cos(a) * (from + len / 2), cy + math.sin(a) * (from + len / 2))
		end
		local shape = Sprite.label(flat, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(size * 1.5, size * 1.5), Rotation = -6, ZIndex = 3 })
		o.draw(shape, true)
		Sfx.play("ko", 1.1, 1.2)
		going = wait(ctx, 0.16)
		flat:Destroy()
	end
	if ctx.dead then
		return
	end

	-- there it is ------------------------------------------------------------------------
	local rays = {}
	local beams = world and world.rays(back, cx, cy, color, 5 + math.min(tier, 7), 0.84)
	for i = 1, world and 0 or 7 + tier do
		rays[i] = UI.frame(layer, { 0, 0, 1, 1 }, i % 2 == 0 and color or dark, { ZIndex = 1, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 0.6 })
		rays[i].Position, rays[i].Size = UDim2.fromOffset(cx, cy), UDim2.fromOffset(W * 1.4, 10 + tier * 2)
	end
	if tier >= 5 and world then
		world.pillar(back, cx, floor, size * 1.3, color)
	elseif tier >= 5 then
		-- a pillar of light on a floor of light
		for i, w in { 1.5, 1.05, 0.6 } do
			local p = UI.frame(layer, { 0, 0, 1, 1 }, color:Lerp(WHITE, (i - 1) * 0.35), { ZIndex = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(cx, 0), BackgroundTransparency = 0.78 - i * 0.08 })
			p.Size = UDim2.fromOffset(size * w * 0.2, H)
			UI.tween(p, 0.3 + i * 0.05, { Size = UDim2.fromOffset(size * w, H) }, Enum.EasingStyle.Back)
		end
	end
	local hero = Sprite.label(layer, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(size * 1.7, size * 1.7), ZIndex = 6 })
	if world then
		local key, grid = o.grid()
		world.figure(hero, key, grid, size, { spin = true, deep = grid.w > 24 and 7 or 5 })
		world.shake = 14 + tier * 2
		world.wave(cx, floor, color, W, 1 + tier * 0.1)
		world.burst(cx, cy, { color, WHITE, dark }, 40 + tier * 8, 15 + tier, 0.34)
	else
		o.draw(hero, false)
	end
	UI.tween(hero, 0.28, { Size = UDim2.fromOffset(size, size) }, Enum.EasingStyle.Back)
	fx.stamp("boom", cx, cy, size * 1.7, color, { life = 0.3, z = 5 })
	fx.ring(cx, cy, size * 1.4, color, 0.5)
	fx.ring(cx, cy, size * 2, WHITE, 0.6, false, 0.08)
	fx.spray(cx, cy, 16 + tier * 3, { color, WHITE, dark }, 300 + tier * 30, 420, 0.9, 4)
	fx.flash(WHITE, 0.45)
	fx.shake = 6 + tier
	fx.rays(cx, cy, size * 1.1, color, 14 + tier)
	Sfx.buzz("boom")
	Sfx.play("burst")
	Sfx.play("boom", 0.8, 1.2)
	Sfx.fanfare(tier)
	ticks.idle = function(dt, t)
		if beams and tier >= 10 then
			beams.color = color
		end
		for i, r in rays do
			r.Rotation = i / #rays * 180 + t * 14
			if tier >= 10 and i % 2 == 0 then
				r.BackgroundColor3 = color
			end
		end
		if t > 0 then
			hero.Position = UDim2.fromOffset(cx, cy + math.floor(math.sin(t * 2.6) * 5))
		end
		-- twinkles, and glitter raining down
		if math.random() < dt * (2 + tier) then
			fx.stamp("spark", cx + math.random(-size, size), cy + math.random(-math.floor(size * 0.6), math.floor(size * 0.6)), math.random(5, 11) * 4, math.random() < 0.5 and WHITE or color, { life = 0.4, spin = 90 })
		end
		if math.random() < dt * tier * 5 then
			fx.bit(math.random(0, math.floor(W)), -8, math.random(-20, 20), math.random(80, 170), 0, 3, math.random(1, 3) * 3, math.random() < 0.4 and WHITE or color)
		end
	end
	if tier >= 8 then
		local spot = { cx - 30, cy - size * 0.5 - 100, 60, 60 }
		local crown = world and UI.frame(layer, spot) or UI.icon(layer, "crown", 0xF2BE2E, spot, { ZIndex = 7 })
		if world then
			world.figure(crown, "crown", SpriteArt.icon("crown", 0xF2BE2E), 60, { spin = true })
		end
		UI.tween(crown, 0.5, { Position = UDim2.fromOffset(cx - 30, cy - size * 0.5 - 44) }, Enum.EasingStyle.Bounce)
	end

	-- words -----------------------------------------------------------------------------
	local y = H * 0.68
	local shout = o.rarity:upper() .. string.rep("!", math.max(tier - 5, 0)):sub(1, 3)
	local big = tier >= 6 and 24 or 18
	if world then -- in big blocks, the lines under it on a dark strip
		world.word(back, shout, color:Lerp(WHITE, 0.12), cx, y + 2, tier >= 6 and 50 or 42)
		y += 10
		UI.frame(layer, { 0, y + 18, 0, 62 }, Theme.ink, { ZIndex = 7, BackgroundTransparency = 0.45 })
	else
		UI.frame(layer, { 0, y - 14, 0, 96 }, Theme.ink, { ZIndex = 7, BackgroundTransparency = 0.35 })
	end
	local title = UI.text(layer, world and "" or shout, { 0, y - 8, 0, 28 }, { font = "title", size = big, align = "c", color = color, stroke = 3, z = 8 })
	task.spawn(function()
		for _, k in { 2.1, 1.4, 0.9, 1 } do -- slams down
			title.TextSize = math.min(math.floor(big * k), 60)
			task.wait(0.035)
		end
	end)
	UI.text(layer, o.name, { 0, y + 24, 0, 24 }, { font = "title", size = 16, align = "c", stroke = 3, z = 8 })
	UI.text(layer, o.line, { 0, y + 52, 0, 20 }, { size = 18, font = "bold", align = "c", stroke = 2, z = 8, color = Theme.text })
	if o.tag then
		local box = UI.panel(layer, { cx + size * 0.5, cy - size * 0.45, #o.tag * 11 + 22, 28 }, { color = o.tagColor, z = 9 })
		UI.text(box, o.tag, { 0, 0, 0, 0 }, { font = "title", size = 10, align = "c" })
		box.Rotation = 6
	end
	if o.odds then
		Reveal.odds(layer, cx - size * 0.5, cy - size * 0.45, o.odds, color)
	end
	UI.text(layer, "Tap to go on", { 0, -10, 0, 18 }, { align = "c", size = 15, color = Theme.muted, z = 8 })
	back.BackgroundColor3 = dark:Lerp(Theme.ink, 0.3)
	ctx.skip = false
	-- the tap that skipped the build-up must not also skip the prize
	local shown = os.clock()
	while os.clock() - shown < 0.6 and not ctx.all and not ctx.dead do
		RunService.RenderStepped:Wait()
	end
	ctx.skip = ctx.all == true
	wait(ctx, tier >= 7 and 3.6 or tier >= 5 and 2.8 or 1.8)
end

return Reveal
