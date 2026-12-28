--!strict
--[[
	The forge: heat the metal, hammer it, quench it. Shared.Smithing holds the rules; this
	screen shows them, records when you pressed, and the server works out the score itself.
	params: { ask, seed, tier } (see Screen.start). ask is what the server was asked for: a recipe
	{ id, kind, power, bath, sigils }, or { uid } to hammer an old piece again.
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sfx = require(Client.Sfx)
local Sprite = require(Client.Sprite)
local Cards = require(Client.Cards)
local Items = require(RS.ItemData.Items)
local Recipes = require(RS.ItemData.Recipes)
local Dungeon = require(RS.DungeonData.Dungeons)
local Rarity = require(RS.Shared.Rarity)
local Smithing = require(RS.Shared.Smithing)
local Crafting = require(RS.Shared.Crafting)
local Stats = require(RS.Shared.Stats)

local Screen = { title = "FORGE", bare = true, solid = true, song = "forge" }
local hex = Theme.hex

local GLOW = { { 0, 0x4A4660 }, { 0.25, 0x6E2A2A }, { 0.42, 0xB8361C }, { 0.58, 0xF0702A }, { 0.74, 0xFFB03A }, { 0.88, 0xFFE58A }, { 1, 0xFFFFFF } }
local function glow(t: number): Color3
	t = math.clamp(t, 0, 1)
	for i = 2, #GLOW do
		if t <= GLOW[i][1] then
			local a, b = GLOW[i - 1], GLOW[i]
			return hex(a[2]):Lerp(hex(b[2]), (t - a[1]) / (b[1] - a[1]))
		end
	end
	return hex(0xFFFFFF)
end

-- Pays for the work and opens the forge. ask: see above.
function Screen.start(ask: any): boolean
	local ok, r = State.request(ask.uid and "forge.again" or "forge.begin", ask)
	if ok then
		App.go("Forge", { ask = ask, seed = r.seed, tier = r.tier })
	end
	return ok
end

function Screen.build(ctx: any, params: any)
	local W, H = ctx.W, ctx.H
	-- what lies on the anvil
	local ask = params.ask
	local recipe = ask.id and Recipes.byId[ask.id]
	local old = ask.uid and State.p.items[ask.uid]
	local oldDef = old and Items.get(old.id)
	local base = ask.kind and Items.bases[ask.kind]
	local piece = oldDef and { name = oldDef.name, icon = oldDef.icon, color = oldDef.color } or { name = base and Dungeon.get(recipe.out.dungeon).name .. " " .. base[1] or recipe.name, icon = base and base[3] or recipe.icon, color = recipe.color }
	local bath = ask.bath and Items.bath[ask.bath] or old and old.b and Items.bath[old.b]
	local liquid = bath and bath.name:lower() or "water"
	local plan = Smithing.plan(params.seed, params.tier)
	UI.frame(ctx.root, { 0, 0, 0, 0 }, Theme.night)
	local stage = UI.new("Frame", ctx.root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, ClipsDescendants = true })
	local stageScale = UI.new("UIScale", stage)
	local function refit()
		stageScale.Scale = math.min(UI.W / W, UI.H / H)
	end
	table.insert(UI.resized, refit)
	ctx.track(function()
		local i = table.find(UI.resized, refit)
		if i then
			table.remove(UI.resized, i)
		end
	end)

	-- the smithy ------------------------------------------------------------------------
	local world = UI.frame(stage, { 0, 0, W, H })
	local floorY = math.floor(H * 0.62)
	UI.frame(world, { 0, 0, W, floorY }, hex(0x2B2233))
	for row = 0, math.ceil(floorY / 34) do
		for col = 0, 8 do
			local bw = W / 8
			if (row * 7 + col * 5) % 3 == 0 then
				UI.frame(world, { col * bw - (row % 2) * bw / 2 + 3, row * 34 + 3, bw - 6, 28 }, hex(0x342A3E))
			end
		end
	end
	UI.frame(world, { 0, floorY, W, H - floorY }, hex(0x1C1723), { ZIndex = 2 })
	UI.frame(world, { 0, floorY, W, 5 }, hex(0x3E3247), { ZIndex = 2 })

	-- furnace on the left, trough on the right, anvil between
	local fx0 = math.floor(W * 0.06)
	local fh = math.min(floorY - 60, 190)
	local furnace = UI.panel(world, { fx0, floorY - fh + 26, 170, fh }, { color = hex(0x57505F), notch = 4, soft = true, z = 3 })
	UI.frame(furnace, { 46, -fh + 1, 78, 60 }, hex(0x4A4452)).Position = UDim2.fromOffset(46, -52)
	local mouth = UI.frame(furnace, { 24, fh - 104, 122, 84 }, hex(0x140D12), { ZIndex = 2, ClipsDescendants = true })
	local coals = UI.frame(mouth, { 0, 62, 122, 22 }, hex(0xB8361C), { ZIndex = 2 })
	local flames = {}
	for i = 1, 4 do
		flames[i] = UI.icon(mouth, "flame", i % 2 == 0 and 0xFFB03A or 0xF0702A, { (i - 1) * 28 - 2, 10, 44, 60 }, { ZIndex = 3 })
	end
	local light = UI.frame(world, { fx0 - 30, floorY - fh, 260, fh + 60 }, hex(0xFF8A2A), { ZIndex = 3, BackgroundTransparency = 0.92 })

	local tx = math.floor(W * 0.77)
	local trough = UI.panel(world, { tx, floorY - 14, 170, 62 }, { color = hex(0x6B4A32), notch = 3, z = 8 })
	local wet = hex(bath and bath.color or 0x3E8FD8)
	local water = UI.frame(trough, { 10, 8, -10, 16 }, wet, { ZIndex = 2 })
	UI.frame(water, { 6, 3, 40, 3 }, Theme.lighter(wet, 0.5))
	UI.frame(water, { 82, 8, 30, 3 }, Theme.lighter(wet, 0.5))

	local cx = math.floor(W * 0.46)
	local anvilS = 156
	local anvilY = floorY - 62
	UI.icon(world, "anvil", 0x8E99B0, { cx - anvilS / 2, anvilY, anvilS, anvilS }, { ZIndex = 6 })
	local top = anvilY + anvilS * 0.2 -- where the metal lies

	-- the smith is whoever leads your team
	local smith = Sprite.label(world, { ZIndex = 5 })
	local smithX, smithY = cx - anvilS / 2 - 96, floorY - 98
	UI.at(smith, { smithX, smithY, 144, 144 })
	local order = table.clone(State.p.teams[State.p.team].slots)
	table.insert(order, (next(State.p.chars))) -- or anybody, with no team yet
	for _, uid in order do
		local c = State.p.chars[uid]
		if c then
			Sprite.character(smith, State.def(uid).look, c.v, State.look(c))
			break
		end
	end
	local hammer = UI.icon(world, "hammer", 0xCBD7E6, { 0, 0, 84, 84 }, { ZIndex = 9 })
	local function poseHammer(k: number) -- 0 raised, 1 on the metal
		hammer.Position = UDim2.fromOffset(cx - 88 + k * 34, top - 118 + k * 62)
		hammer.Rotation = -50 + k * 95
		smith.Position = UDim2.fromOffset(smithX + k * 6, smithY + k * 5)
	end
	poseHammer(0)

	local metal = UI.frame(world, { 0, 0, 10, 10 }, glow(0), { ZIndex = 7 })
	local shine = UI.frame(metal, { 0, 0, 0, 5 }, Theme.text, { BackgroundTransparency = 0.6 })
	local shape = UI.icon(world, piece.icon, 0xF0702A, { cx - 48, top - 74, 96, 96 }, { ZIndex = 8, ImageTransparency = 1 })
	shape.Visible = false
	local function layMetal(x: number, y: number, w: number, h: number)
		metal.Position, metal.Size = UDim2.fromOffset(math.floor(x - w / 2), math.floor(y - h)), UDim2.fromOffset(math.floor(w), math.floor(h))
	end
	layMetal(fx0 + 85, floorY + 6, 84, 26)

	-- little pieces: sparks fall, steam and embers rise --------------------------------------
	local bits: { any } = {}
	local pool: { Frame } = {}
	local function bit(x: number, y: number, vx: number, vy: number, g: number, life: number, size: number, color: Color3)
		if #bits > 110 then
			return
		end
		local f = table.remove(pool) or UI.frame(world, { 0, 0, 4, 4 }, color, { ZIndex = 30 })
		f.BackgroundColor3, f.Size, f.Visible = color, UDim2.fromOffset(size, size), true
		table.insert(bits, { f = f, x = x, y = y, vx = vx, vy = vy, g = g, life = life, t = 0 })
	end
	local function sparks(x: number, y: number, n: number, power: number)
		for i = 1, UI.motion and n or math.ceil(n / 4) do
			local a = -math.pi * (0.08 + math.random() * 0.84)
			local v = power * (0.4 + math.random() * 0.8)
			bit(x, y, math.cos(a) * v, math.sin(a) * v, 900, 0.35 + math.random() * 0.45, math.random(1, 2) * 3, i % 3 == 0 and hex(0xFFFFFF) or i % 2 == 0 and hex(0xFFE27A) or hex(0xFF9A3A))
		end
	end
	local function steam(x: number, y: number, n: number)
		for _ = 1, UI.motion and n or math.ceil(n / 4) do
			bit(x + math.random(-46, 46), y + math.random(-8, 8), math.random(-40, 40), -math.random(60, 190), -40, 0.7 + math.random() * 0.8, math.random(2, 5) * 4, hex(0xDCE8F2):Lerp(hex(0x9FB4C8), math.random()))
		end
	end
	local shake = 0
	local fire = 0.25
	ctx.track(RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.05)
		for i = #bits, 1, -1 do
			local b = bits[i]
			b.t += dt
			if b.t > b.life then
				b.f.Visible = false
				table.insert(pool, b.f)
				table.remove(bits, i)
			else
				b.vy += b.g * dt
				b.x += b.vx * dt
				b.y += b.vy * dt
				b.f.Position = UDim2.fromOffset(math.floor(b.x / 3) * 3, math.floor(b.y / 3) * 3)
			end
		end
		local now = os.clock()
		for i, f in flames do
			local s = 26 + fire * 54 + math.sin(now * (9 + i) + i * 2) * 6
			f.Size = UDim2.fromOffset(s * 0.8, s)
			f.Position = UDim2.fromOffset((i - 1) * 28 + 18 - s * 0.4, 74 - s)
		end
		coals.BackgroundColor3 = glow(0.3 + fire * 0.4)
		light.BackgroundTransparency = 0.98 - fire * 0.07
		if math.random() < fire * dt * 14 and UI.motion then
			bit(fx0 + 40 + math.random() * 90, floorY - 20, math.random(-20, 20), -math.random(60, 150), -30, 0.8, 3, hex(0xFFB03A))
		end
		shake = math.max(shake - dt * 40, 0)
		local s = UI.motion and shake or 0
		world.Position = UDim2.fromOffset(math.random(-1, 1) * s, math.random(-1, 1) * s)
	end))

	-- top strip ---------------------------------------------------------------------------
	local hud = UI.frame(stage, { 0, 0, 0, 0 }, nil, { ZIndex = 20 })
	UI.text(hud, piece.name:upper(), { 14, 48, W * 0.32, 16 }, { font = "title", size = 10, color = Theme.gold, stroke = 2 })
	local steps = {}
	for i, name in { "HEAT", "HAMMER", "QUENCH" } do
		local box, paint = UI.panel(hud, { W / 2 - 180 + (i - 1) * 122, 8, 116, 30 }, { color = Theme.panel, notch = 2, flat = true })
		local label = UI.text(box, name, { 0, 0, 0, 0 }, { font = "title", size = 9, align = "c", color = Theme.muted })
		steps[i] = { paint = paint, label = label, name = name }
	end
	local function mark(stageNumber: number, score: number?)
		for i, s in steps do
			if i == stageNumber and not score then
				s.paint(Theme.gold, Theme.ink)
				s.label.TextColor3 = Theme.ink
			elseif i == stageNumber then
				s.paint(Theme.panel, Theme.good)
				s.label.Text, s.label.TextColor3 = s.name .. " " .. math.floor((score :: number) * 100 + 0.5), Theme.good
			end
		end
	end
	local call = UI.text(hud, "", { 0, 50, 0, 30 }, { font = "title", size = 20, align = "c", stroke = 3 })
	local callUntil = 0
	local function shout(text: string, color: Color3, time: number)
		call.Text, call.TextColor3 = text, color
		callUntil = os.clock() + time
	end
	ctx.track(RunService.Heartbeat:Connect(function()
		if os.clock() > callUntil and call.Text ~= "" then
			call.Text = ""
		end
	end))

	-- input: the whole screen is one big button; Space and gamepad A work too -----------------
	local held, pressed = false, false
	local hit = UI.new("TextButton", stage, { At = { 0, 0, 0, 0 }, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 40, Selectable = false, Name = "ForgeHit" })
	local function down()
		held, pressed = true, true
	end
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	hit.InputBegan:Connect(function(input: InputObject)
		if isPress(input) then
			down()
		end
	end)
	ctx.track(UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			down()
		end
	end))
	ctx.track(UserInputService.InputEnded:Connect(function(input)
		if isPress(input) or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			held = false
		end
	end))

	local leaving, finished = false, false
	UI.button(stage, { -(UI.topRight + 10), 8, 42, 34 }, { icon = "cross", iconSize = 20, kind = "danger", name = "Leave", z = 60, onClick = function()
		if finished then
			App.back()
			return
		end
		if UI.confirm({ title = "WALK AWAY?", text = old and "The work is finished for you at quality " .. Crafting.quick((Crafting.level(State.p.smith))) .. ". If the old work was better, it stays." or "The item is finished for you at plain quality. Nothing is lost.", yes = "WALK AWAY", no = "KEEP FORGING" }) and ctx.alive() and not finished then
			leaving = true
			local ok, r = State.request("forge.finish", {}, true)
			App.back({ got = ok and r.item or nil })
		end
	end })
	local function going(): boolean
		return ctx.alive() and not leaving
	end

	-- the meter at the bottom -----------------------------------------------------------------
	local mw = math.min(W - 120, 640)
	local meterY = H - 84
	local meter = UI.panel(hud, { "c", meterY, mw + 16, 52 }, { color = Theme.ink, edge = Theme.trim })
	local track = UI.frame(meter, { 8, 8, mw, 36 }, Theme.slot, { ClipsDescendants = true })
	local hint = UI.text(hud, "", { 0, H - 28, 0, 20 }, { align = "c", size = 16, font = "bold", stroke = 1.5 })
	local function clearMeter()
		UI.clear(track)
	end

	-- a card that explains the next stage; waits for a tap
	local function explain(number: number, icon: string, color: number, title: string, text: string): boolean
		mark(number)
		meter.Visible = false
		hint.Text = ""
		local box = UI.panel(stage, { "c", 56, math.min(W - 40, 460), 106 }, { edge = Theme.gold, soft = true, z = 30 })
		UI.icon(box, icon, color, { 18, "c", 64, 64 })
		UI.text(box, title, { 98, 14, -14, 16 }, { font = "title", size = 12, color = Theme.gold })
		UI.text(box, text, { 98, 34, -14, 40 }, { size = 16, wrap = true, valign = "t" })
		UI.text(box, "Tap to start", { 98, 80, -14, 16 }, { size = 15, font = "bold", color = Theme.good })
		task.wait(0.35)
		pressed = false
		while going() and not pressed do
			RunService.RenderStepped:Wait()
		end
		box:Destroy()
		meter.Visible = true
		Sfx.play("open")
		return going()
	end

	-- stage 1 ---------------------------------------------------------------------------------
	local function heat(): ({ number }?, number)
		if not explain(1, "flame", 0xF0702A, "HEAT THE METAL", "Hold to pump the bellows, let go to cool. Keep the needle in the moving band.") then
			return nil, 0
		end
		clearMeter()
		for i = 0, 31 do
			UI.frame(track, { i * mw / 32, 0, mw / 32 + 1, 36 }, glow(i / 31):Lerp(Theme.slot, 0.45))
		end
		local half = plan.heat.half
		local band = UI.frame(track, { 0, 0, half * 2 * mw, 36 }, hex(0xFFFFFF), { ZIndex = 3, BackgroundTransparency = 0.6 })
		UI.frame(band, { 0, 0, 4, 0 }, Theme.good)
		UI.frame(band, { -0.01, 0, 4, 0 }, Theme.good)
		local needle = UI.frame(track, { 0, 0, 8, 36 }, Theme.text, { ZIndex = 4 })
		UI.frame(needle, { 2, 0, 4, 0 }, Theme.ink)
		local timeBox = UI.frame(hud, { 0, 0, 0, 0 })
		local time = UI.bar(timeBox, { W / 2 - mw / 2 - 8, meterY - 16, mw + 16, 10 }, Theme.info, 1)
		hint.Text = "HOLD to heat, RELEASE to cool"
		held = false
		local s = Smithing.newHeat()
		local toggles: { number } = {}
		local last, acc, nextTick = false, 0, 0
		while going() and s.step < Smithing.HEAT_STEPS do
			acc = math.min(acc + RunService.RenderStepped:Wait(), 0.25)
			local fit = 0
			while acc >= Smithing.STEP and s.step < Smithing.HEAT_STEPS do
				acc -= Smithing.STEP
				if held ~= last then
					last = held
					table.insert(toggles, s.step + 1)
				end
				fit = Smithing.stepHeat(plan, s, last)
			end
			local zone = Smithing.zone(plan, s.step)
			band.Position = UDim2.fromOffset((zone - half) * mw, 0)
			needle.Position = UDim2.fromOffset(s.temp * mw - 4, 0)
			band.BackgroundTransparency = fit > 0.9 and 0.35 or 0.7
			metal.BackgroundColor3 = glow(s.temp)
			fire += ((last and 1 or 0.25) - fire) * 0.12
			time(1 - s.step / Smithing.HEAT_STEPS)
			if s.step > Smithing.HEAT_WARMUP then
				call.Text = fit > 0.9 and "JUST RIGHT" or s.temp < zone and "TOO COLD" or "TOO HOT"
				call.TextColor3 = fit > 0.9 and Theme.good or s.temp < zone and Theme.info or Theme.bad
				callUntil = os.clock() + 0.2
			end
			if os.clock() > nextTick then
				nextTick = os.clock() + 0.22
				if last then
					Sfx.play("swing", 0.6, 0.6)
				end
				if fit > 0.9 then
					Sfx.play("combo", 1 + s.temp)
				end
			end
		end
		fire = 0.35
		timeBox:Destroy()
		local score = s.sum / math.max(s.n, 1)
		mark(1, score)
		return toggles, score
	end

	local function carry(x0: number, y0: number, x1: number, y1: number, w: number, h: number)
		local t = 0
		while t < 1 and going() do
			t = math.min(t + RunService.RenderStepped:Wait() / 0.4, 1)
			layMetal(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t - math.sin(t * math.pi) * 90, w, h)
		end
	end

	-- stage 2 ---------------------------------------------------------------------------------
	local function strikes(): ({ number }?, number)
		metal.BackgroundColor3 = glow(0.86)
		carry(fx0 + 85, floorY + 6, cx, top, 84, 26)
		Sfx.play("land")
		if not explain(2, "hammer", 0xCBD7E6, "HAMMER IT", "Tap when the marker crosses the white-hot spot. Seven strikes, each a little faster.") then
			return nil, 0
		end
		clearMeter()
		local spotZone = UI.frame(track, { 0, 0, 10, 36 }, hex(0xF0702A), { ZIndex = 2 })
		local spotCore = UI.frame(track, { 0, 0, 10, 36 }, hex(0xFFF3C4), { ZIndex = 3 })
		local marker = UI.frame(track, { 0, 0, 10, 36 }, Theme.info, { ZIndex = 5 })
		UI.frame(marker, { 3, 0, 4, 0 }, Theme.text)
		hint.Text = "TAP on the hot spot"
		local hits, sum, streak = {}, 0, 0
		shape.Visible = true
		for i, strike in plan.strikes do
			spotZone.Position, spotZone.Size = UDim2.fromOffset((strike.spot - 0.09) * mw, 0), UDim2.fromOffset(0.18 * mw, 36)
			spotCore.Position, spotCore.Size = UDim2.fromOffset((strike.spot - strike.perfect) * mw, 0), UDim2.fromOffset(strike.perfect * 2 * mw, 36)
			marker.Position = UDim2.fromOffset(-5, 0)
			pressed = false
			local t0 = os.clock()
			local t = -1
			while going() do
				RunService.RenderStepped:Wait()
				local now = os.clock() - t0
				if now >= strike.period * Smithing.SWINGS then
					break
				end
				marker.Position = UDim2.fromOffset(Smithing.marker(strike, now) * mw - 5, 0)
				poseHammer(math.sin(now * 3) * 0.04)
				if pressed then
					t = now
					break
				end
			end
			if not going() then
				return nil, 0
			end
			hits[i] = t
			local score = Smithing.scoreStrike(strike, t)
			sum += score
			-- swing, land, recoil
			local k = 0
			while k < 1 and going() do
				k = math.min(k + RunService.RenderStepped:Wait() / 0.07, 1)
				poseHammer(k * k)
			end
			local done = i / Smithing.STRIKES
			local w, h = 84 + done * 52 + score * 6, 26 - done * 12
			layMetal(cx, top, w + 16, h - 5)
			metal.BackgroundColor3 = hex(0xFFFFFF)
			if score >= 0.99 then
				streak += 1
				shout(streak > 1 and "PERFECT x" .. streak or "PERFECT!", Theme.gold, 0.8)
				Sfx.play("crit", 1.5 + streak * 0.06, 1.3)
				Sfx.play("claim", 1 + streak * 0.12, 0.7)
				sparks(cx, top - 8, 34, 560)
				shake = 8
			elseif t >= 0 and score > 0.05 then
				streak = 0
				shout(score > 0.6 and "GOOD" or "GLANCING", score > 0.6 and Theme.good or Theme.info, 0.7)
				Sfx.play("hit", 1.4, 1.2)
				sparks(cx, top - 8, math.floor(6 + score * 16), 380)
				shake = 4
			else
				streak = 0
				shout("MISSED", Theme.bad, 0.7)
				Sfx.play("heavy", 0.7)
			end
			shape.ImageTransparency = 1 - math.clamp((i - 2) / 5, 0, 1)
			metal.BackgroundTransparency = math.clamp((i - 4) / 3, 0, 1)
			shine.BackgroundTransparency = math.max(0.6, metal.BackgroundTransparency)
			if score >= 0.99 then
				task.wait(0.07) -- the hit hangs for a moment
			end
			k = 0
			while k < 1 and going() do
				k = math.min(k + RunService.RenderStepped:Wait() / 0.3, 1)
				poseHammer((1 - k) ^ 2)
				layMetal(cx, top, w + 16 * (1 - k), h - 5 * (1 - k))
				metal.BackgroundColor3 = hex(0xFFFFFF):Lerp(glow(0.8 - done * 0.12), k)
			end
		end
		metal.Visible = false
		local score = sum / Smithing.STRIKES
		mark(2, score)
		return hits, score
	end

	-- stage 3 ---------------------------------------------------------------------------------
	local function quench(): (number?, number)
		if not explain(3, "flask", 0x4FA4F7, "QUENCH IT", "The metal is cooling. Tap to plunge it into the " .. liquid .. " when the marker reaches the bright line.") then
			return nil, 0
		end
		clearMeter()
		hammer.Visible = false
		local q = plan.quench
		for i = 0, 31 do
			UI.frame(track, { i * mw / 32, 0, mw / 32 + 1, 36 }, glow(0.92 - i / 31 * 0.8):Lerp(Theme.slot, 0.2))
		end
		UI.frame(track, { (q.at - 0.1) * mw, 0, 0.2 * mw, 36 }, hex(0xFFFFFF), { ZIndex = 2, BackgroundTransparency = 0.75 })
		UI.frame(track, { (q.at - q.perfect) * mw, 0, q.perfect * 2 * mw, 36 }, hex(0x9FF0FF), { ZIndex = 3 })
		local marker = UI.frame(track, { 0, 0, 8, 36 }, Theme.text, { ZIndex = 5 })
		UI.frame(marker, { 2, 0, 4, 0 }, Theme.ink)
		hint.Text = "TAP to plunge"
		local hx, hy = tx + 37, floorY - 150
		local from = shape.Position
		UI.tween(shape, 0.35, { Position = UDim2.fromOffset(hx, hy) })
		task.wait(0.4)
		pressed = false
		local t0, t = os.clock(), q.time
		local shown = -1
		while going() do
			RunService.RenderStepped:Wait()
			local now = os.clock() - t0
			if now >= q.time then
				break
			end
			marker.Position = UDim2.fromOffset(now / q.time * mw - 4, 0)
			local tint = math.floor(now / q.time * 7)
			if tint ~= shown then
				shown = tint
				Sprite.icon(shape, piece.icon, glow(0.9 - tint * 0.1))
			end
			if pressed then
				t = now
				break
			end
		end
		if not going() then
			return nil, 0
		end
		local score = Smithing.scoreQuench(plan, t)
		UI.tween(shape, 0.14, { Position = UDim2.fromOffset(hx, floorY - 62) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.wait(0.14)
		Sfx.play("splash", 1, 2)
		Sfx.play("shot", 0.4, 2)
		shake = 5
		for _ = 1, 5 do
			steam(tx + 85, floorY - 8, 9)
			task.wait(0.09)
		end
		shout(score >= 0.99 and "PERFECT TEMPER!" or score > 0.6 and "GOOD TEMPER" or t >= q.time and "TOO COLD" or "UNEVEN", score >= 0.99 and Theme.gold or score > 0.6 and Theme.good or Theme.info, 1.2)
		mark(3, score)
		Sprite.icon(shape, piece.icon, piece.color)
		UI.tween(shape, 0.4, { Position = UDim2.fromOffset(math.floor(W / 2 - 48), math.floor(H * 0.3)) }, Enum.EasingStyle.Back)
		task.wait(0.5)
		return t, score
	end

	-- what came out ----------------------------------------------------------------------------
	local function reveal(got: any, parts: any)
		local item = State.p.items[got.uid]
		if not item then
			App.back()
			return
		end
		finished = true
		meter.Visible, hint.Text, hit.Visible = false, "", false
		shape.Visible = false
		local r = Rarity.get(item.r)
		local def = Items.get(item.id)
		-- what the hammer earned this time; an old piece keeps its better work
		local score = got.q
		local grade, gradeColor = Items.grade(score)
		local shade = UI.frame(stage, { 0, 0, 0, 0 }, Theme.ink, { ZIndex = 45, BackgroundTransparency = 1 })
		UI.tween(shade, 0.25, { BackgroundTransparency = 0.35 })
		local w, h = math.min(W - 30, 640), math.min(H - 60, 380)
		local box = UI.panel(stage, { "c", 48, w, h }, { soft = true, edge = r.color, z = 50 })
		local cell = Cards.item(box)
		UI.at(cell.gui, { 18, 18, 104, 104 })
		cell.set({ uid = got.uid })
		UI.text(box, def.name, { 136, 16, w - 290, 42 }, { size = 20, font = "bold", wrap = true, valign = "t", color = r.color })
		UI.text(box, item.r .. " " .. def.slot .. (item.b and ", " .. Items.bath[item.b].name:lower() .. " bath" or ""), { 136, 60, 260, 18 }, { size = 16, color = Theme.muted, trunc = true })
		local quality = UI.bar(box, { 136, 84, w - 290, 26 }, hex(gradeColor), 0, { text = "0", size = 17 })
		-- the three stages
		local names = { { "Heat", parts.heat }, { "Hammer", parts.hammer }, { "Quench", parts.quench } }
		for i, n in names do
			local y = 140 + (i - 1) * 25
			UI.text(box, n[1], { 18, y, 66, 18 }, { size = 15, color = Theme.muted })
			UI.bar(box, { 80, y, 130, 18 }, n[2] >= 0.9 and Theme.gold or Theme.info, n[2], { text = tostring(math.floor(n[2] * 100 + 0.5)), size = 13 })
		end
		-- what the smith learned
		local level, into, need = Crafting.level(State.p.smith)
		UI.text(box, "Smith level " .. level, { 18, 212, 110, 18 }, { size = 14, color = Theme.muted })
		UI.text(box, "+" .. got.smith.gain .. " XP", { 120, 212, 90, 18 }, { size = 15, font = "bold", align = "r", color = Theme.good })
		UI.bar(box, { 18, 230, 192, 9 }, Theme.gold, level >= Crafting.MAX_LEVEL and 1 or into / need)
		if got.lifted and not got.again then
			UI.text(box, "You hammered " .. got.lifted .. ". Your smith's skill lifts it to " .. got.q .. ".", { 18, h - 116, w - 36, 18 }, { size = 15, font = "bold", color = Theme.info })
		elseif got.again then
			local better = got.q > got.was
			UI.text(box, better and "Before: " .. got.was .. ". The new work is better." or "The old work (" .. got.was .. ") was better, so it stays.", { 18, h - 116, w - 36, 18 }, { size = 15, font = "bold", color = better and Theme.good or Theme.info })
		end
		-- every stat between the worst and the best this item could have been
		local lo, hi, mine = table.clone(item), table.clone(item), Items.stats(item)
		lo.q, hi.q = 0, 100
		local worst, best = Items.stats(lo), Items.stats(hi)
		local rows = {}
		UI.text(box, "POSSIBLE RANGE", { 236, 124, 200, 12 }, { font = "title", size = 8, color = Theme.gold })
		local y = 142
		for _, stat in Stats.order do
			if mine[stat] and y < h - 78 then
				UI.text(box, Stats.info[stat].name, { 236, y, 120, 18 }, { size = 15 })
				local bx, bw = 356, w - 356 - 74
				local rail = UI.frame(box, { bx, y + 5, bw, 8 }, Theme.slot)
				local fill = UI.frame(rail, { 0, 0, 1, 8 }, hex(gradeColor))
				local value = UI.text(box, "", { -14, y, 56, 18 }, { size = 16, font = "bold", align = "r" })
				UI.text(rail, Stats.format(stat, worst[stat]), { 0, 8, 50, 12 }, { size = 11, color = Theme.muted })
				UI.text(rail, Stats.format(stat, best[stat]), { -0.01, 8, 50, 12 }, { size = 11, align = "r", color = Theme.muted })
				table.insert(rows, { stat = stat, fill = fill, value = value, from = worst[stat], to = mine[stat], max = best[stat] })
				y += 29
			end
		end
		if not Items.awake(item) or y < h - 96 then
			UI.text(box, Items.describe(item), { 18, h - 96, w - 36, 34 }, { size = 14, wrap = true, valign = "c", color = Theme.info })
		end
		-- count everything up, then stamp the grade
		local t, lastStep = 0, 0
		while t < 1 and ctx.alive() do
			t = math.min(t + RunService.RenderStepped:Wait() / (0.5 + score / 100), 1)
			local n = math.floor(score * t + 0.5)
			quality(n / 100, "Quality " .. n .. " / 100")
			for _, row in rows do
				local v = row.from + (row.to - row.from) * t
				row.value.Text = Stats.format(row.stat, v)
				row.fill.Size = UDim2.new(row.max > row.from and math.clamp((v - row.from) / (row.max - row.from), 0.02, 1) or 1, 0, 1, 0)
			end
			if n >= lastStep + 6 then
				lastStep = n
				Sfx.play("combo", 1 + n / 70, 1.4)
			end
		end
		if not ctx.alive() then
			return
		end
		local stamp = UI.panel(box, { w - 142, 22, 124, 40 }, { color = hex(gradeColor):Lerp(Theme.ink, 0.45), edge = hex(gradeColor), z = 6 })
		UI.text(stamp, grade:upper(), { 0, 0, 0, 0 }, { font = "title", size = #grade > 8 and 9 or 12, align = "c", stroke = 2 })
		stamp.Rotation = -7
		local pop = UI.new("UIScale", stamp, { Scale = UI.motion and 2.6 or 1 })
		UI.tween(pop, 0.16, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.wait(0.16)
		Sfx.play("land", 0.8, 1.5)
		shake = 6
		Sfx.fanfare(score >= 90 and 8 or score >= 50 and 4 or 2)
		UI.burst(box, w - 80, 42, hex(gradeColor), score >= 90 and 40 or 14, 300)
		App.screen("Craft").learned(got.smith)
		local cost = got.again and Crafting.benchCost("reforge", item, level) or Crafting.cost(recipe, ask, level)
		local bw = (w - 48) / 3
		local shown = os.clock()
		UI.button(box, { 16, h - 54, bw, 40 }, { text = got.again and "TRY AGAIN" or "FORGE ANOTHER", name = "ForgeMore", size = 9, kind = "plain", disabled = not State.canPay(cost), why = "Not enough materials for another.", onClick = function()
			if os.clock() - shown < 1.2 then
				return -- a leftover tap from the quench must not spend materials
			end
			Screen.start(ask)
		end })
		UI.button(box, { 24 + bw, h - 54, bw, 40 }, { text = "VIEW IN BAG", size = 9, kind = "quiet", onClick = function()
			App.go("Bag", { uid = got.uid })
		end })
		UI.button(box, { 32 + bw * 2, h - 54, bw, 40 }, { text = "DONE", name = "ForgeDone", kind = "primary", onClick = function()
			App.back()
		end })
	end

	task.spawn(function()
		local toggles = heat()
		if not toggles then
			return
		end
		task.wait(0.3)
		local hits = strikes()
		if not hits then
			return
		end
		task.wait(0.4)
		local plunge = quench()
		if not plunge or not going() then
			return
		end
		local ok, r = State.request("forge.finish", { heat = toggles, hits = hits, quench = plunge })
		if not ctx.alive() then
			return
		elseif ok then
			reveal(r.item, r.parts or { heat = 0, hammer = 0, quench = 0 })
		else
			App.back()
		end
	end)
end

return Screen
