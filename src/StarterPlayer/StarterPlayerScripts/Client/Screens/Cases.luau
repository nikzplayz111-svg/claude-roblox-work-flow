--!strict
-- Case shelf, contents and odds, and the opening sequence.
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
local Reveal = require(Client.Reveal)
local SpriteArt = require(RS.UIAssets.SpriteArt)
local CasesData = require(RS.CaseData.Cases)
local Characters = require(RS.CharacterData.Characters)
local Dungeons = require(RS.DungeonData.Dungeons)
local Rarest = require(RS.Shared.Rarest)
local Rarity = require(RS.Shared.Rarity)
local Variation = require(RS.Shared.Variation)
local Stats = require(RS.Shared.Stats)
local Config = require(RS.Shared.Config)
local History = require(RS.Shared.History)
local Road = require(Client.HistoryRoad)

local Screen = { title = "CASES", song = "menu" }
local WHITE = Color3.new(1, 1, 1)
local PING = { 1, 1.125, 1.25, 1.5, 1.667, 2, 2.25, 2.5, 3, 3.333 } -- the note of each rarity

local function shade(n: number): Color3
	return Theme.hex(n)
end

-- Fast clicks that skip an opening must never run on into the next purchase. Every opening
-- starts a "rush"; it ends once the player has stopped pressing for a moment.
local PAUSE = 0.6
local rush, lastPress = false, 0
local opening = false -- one request at a time
local PRESSES = { [Enum.UserInputType.MouseButton1] = true, [Enum.UserInputType.Touch] = true }
local KEYS = { [Enum.KeyCode.ButtonA] = true, [Enum.KeyCode.Return] = true, [Enum.KeyCode.Space] = true }
UserInputService.InputBegan:Connect(function(input: InputObject)
	if PRESSES[input.UserInputType] or KEYS[input.KeyCode] then
		if os.clock() - lastPress > PAUSE then
			rush = false
		end
		lastPress = os.clock()
	end
end)
local function startRush()
	rush, lastPress = true, os.clock()
end
local function rushing(): boolean
	return rush and os.clock() - lastPress <= PAUSE
end

-- "OPEN 10" over its price, or over FREE.
-- As many as the player can pay for, free ones included.
local function affordable(case: any): number
	return math.min((State.p.free[case.id] or 0) + math.floor(State.has(case.currency) / case.price), Config.MAX_OPEN_AT_ONCE)
end

local function openButton(parent: Instance, at: { any }, case: any, n: number, name: string, onClick: () -> ()): any
	local cur = Theme.currency[case.currency]
	local price = case.price * math.max(n - (State.p.free[case.id] or 0), 0)
	local short = State.has(case.currency) < price
	local width = at[3]
	local primary = n == 1 or name == "OpenMore"
	local b = UI.button(parent, at, { text = "", name = name, kind = primary and "primary" or "plain", disabled = short, why = "Not enough " .. cur.name:lower() .. ".", onClick = function()
		if not rush and not opening then
			onClick()
		end
	end })
	local ink = primary and not short and Theme.ink or Theme.text
	UI.text(b.body, name == "OpenMore" and "OPEN " .. n .. " MORE" or name == "OpenMax" and (price == 0 and "ALL x" or "MAX x") .. n or "OPEN " .. n, { 0, 6, 0, 14 }, { font = "title", size = width < 110 and 8 or 11, align = "c", color = ink })
	if price == 0 then
		UI.text(b.body, "FREE", { 0, 24, 0, 16 }, { font = "bold", size = 17, align = "c", color = ink })
	else
		local label = UI.short(price)
		local tw = 24 + #label * 8.5
		UI.icon(b.body, cur.icon, cur.color, { width / 2 - tw / 2, 21, 20, 20 })
		UI.text(b.body, label, { width / 2 - tw / 2 + 24, 23, 90, 17 }, { font = "bold", size = 17, color = ink })
	end
	return b
end

-- A closed case. Returns the parts so the opening can move them. scale = px per art pixel.
-- world: the parts stay empty and real blocks stand where they are (World); they turn by self.yaw.
local function drawCase(parent: Instance, x: any, y: number, scale: number, case: any, locked: boolean?, world: any?): any
	local w, h = 28 * scale, 24 * scale
	local f = UI.frame(parent, { x, y, w, h })
	local color = locked and 0x4A4160 or case.color
	local second = locked and 0x3A3350 or 0xF6F0DE
	local body = Sprite.label(f, { ZIndex = 2, Position = UDim2.fromOffset(0, 9 * scale), Size = UDim2.fromOffset(28 * scale, 13 * scale) })
	if not world then
		Sprite.scene(body, "caseBody", color, second, true)
	end
	local lid = Sprite.label(f, { ZIndex = 3, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(28 * scale, 12 * scale) })
	local emblem: ImageLabel
	if world then
		emblem = Sprite.label(f, { Size = UDim2.fromOffset(11 * scale, 11 * scale) })
	else
		Sprite.scene(lid, "caseLid", color, second, true)
		emblem = UI.icon(f, locked and "lock" or case.icon, locked and 0x8E99B0 or 0xF2BE2E, { "c", -1.5 * scale, 11 * scale, 11 * scale }, { ZIndex = 5 })
	end
	emblem.Position = UDim2.fromOffset(8.5 * scale, 0.5 * scale)
	local self: any = { gui = f, lid = lid, body = body, emblem = emblem, yaw = 0 }
	if world then
		local function turn(): number
			return self.yaw
		end
		local id = "case" .. color
		world.figure(body, id .. "body", SpriteArt.scene("caseBody", color, second, true), 28 * scale, { deep = 14, pivot = f, turn = turn })
		world.figure(lid, id .. "lid", SpriteArt.scene("caseLid", color, second, true), 28 * scale, { deep = 14.6, pivot = f, turn = turn })
		local badge = SpriteArt.icon(case.icon, 0xF2BE2E)
		-- thick enough to stick out of the lid
		world.figure(emblem, "icon" .. case.icon, badge, 11 * scale, { deep = 16.4 * badge.w / 11, pivot = f, turn = turn })
	end
	return self
end

-- opening sequence ------------------------------------------------------------------
local wait = Reveal.wait

-- How many of each rarity, as coloured words.
local function tally(results: { any }): string
	local n: { [string]: number } = {}
	for _, r in results do
		local rarity = Characters.get(r.id).rarity
		n[rarity] = (n[rarity] or 0) + 1
	end
	local out = {}
	for i = #Rarity.order, 1, -1 do
		local name = Rarity.order[i]
		if n[name] then
			table.insert(out, '<font color="#' .. Rarity.get(name).color:ToHex() .. '">' .. n[name] .. " " .. name .. "</font>")
		end
	end
	return table.concat(out, "   ")
end

local CARD_W, CARD_H = 112, 168
-- still: the cards were just dealt, so they do not pop up a second time.
local function summary(layer: Frame, results: { any }, case: any, still: boolean, again: (() -> ())?, done: () -> ())
	UI.clear(layer)
	startRush()
	local W, H = UI.W, UI.H
	local count = #results
	UI.text(layer, count == 1 and "YOU GOT" or count .. " CASES OPENED", { 0, 14, 0, 22 }, { font = "title", size = 14, align = "c", color = Theme.gold })
	local fresh = 0
	for _, r in results do
		fresh += r.new and 1 or 0
	end
	if count > 1 then
		UI.text(layer, (fresh > 0 and '<font color="#' .. Theme.good:ToHex() .. '">' .. fresh .. " NEW</font>   " or "") .. tally(results), { 10, 38, -10, 18 }, { align = "c", size = 15, font = "bold", rich = true })
	end
	-- what this opening brought you closer to: every hero of this case, and the sure Epic
	local owned, inside = 0, 0
	for name, ids in CasesData.pools[case.id] do
		if case.weights[name] > 0 then
			inside += #ids
			for _, id in ids do
				owned += State.p.book[id] and 1 or 0
			end
		end
	end
	local x1, x2 = UI.topLeft + 12, UI.topRight + 12
	local w1, w2 = math.min(W / 2 - 150 - x1, 190), math.min(W / 2 - 150 - x2, 190)
	if w1 >= 120 then
		local set = UI.bar(layer, { x1, 14, w1, 20 }, Theme.good, (owned - fresh) / inside, { text = UI.short(owned) .. " / " .. UI.short(inside) .. " found" })
		if fresh > 0 then
			task.delay(0.35, function()
				for i = 1, 14 do
					set((owned - fresh * (1 - i / 14)) / inside)
					task.wait(0.02)
				end
			end)
		end
	end
	if w2 >= 120 then
		UI.bar(layer, { -x2, 14, w2, 20 }, Rarity.get("Epic").color, State.p.pity / Config.PITY_LIMIT, { text = "Sure Epic in " .. Config.PITY_LIMIT - State.p.pity })
	end
	if count > 10 then -- the best first
		results = table.clone(results)
		table.sort(results, function(a, b)
			local x, y = Rarity.index(Characters.get(a.id).rarity), Rarity.index(Characters.get(b.id).rarity)
			if x ~= y then
				return x > y
			end
			return a.uid < b.uid
		end)
	end
	-- a card with its rarity, its base power and, under it, how rare that is and where the hero comes from
	local function make(parent: Instance): any
		local card = Cards.character(parent, function(d)
			if rush then
				return -- still skipping
			end
			done()
			App.go("Inspect", { uid = d.uid })
		end)
		local odds = UI.text(card.gui, "", { 3, 126, -3, 14 }, { size = 14, font = "bold", align = "c" })
		local from = UI.text(card.gui, "", { 4, 141, -4, 25 }, { size = 13, font = "bold", align = "c", wrap = true, color = Theme.gold })
		from.LineHeight = 0.85
		local base = card.set
		return { gui = card.gui, set = function(r: any)
			local def = Characters.get(r.id)
			base({ uid = r.uid, note = r.new and "NEW!" or r.newV and "NEW LOOK" or nil, noteColor = Theme.good, sub = def.rarity })
			odds.Text, odds.TextColor3 = "1 in " .. UI.short(Rarest.score(r.id, r.v)), Rarity.get(def.rarity).color
			from.Text = def.category
		end }
	end
	local gap = 8
	local top, room = 62, H - 62 - 84
	local cols = math.min(count, 5)
	local rows = math.ceil(count / 5)
	if rows * (CARD_H + gap) <= room then
		local y0 = top + (room - rows * (CARD_H + gap)) / 2
		for i, r in results do
			local col, row = (i - 1) % 5, math.floor((i - 1) / 5)
			local card = make(layer)
			card.gui.Position = UDim2.fromOffset(math.floor(W / 2 - cols * (CARD_W + gap) / 2 + gap / 2 + col * (CARD_W + gap)), math.floor(y0 + row * (CARD_H + gap)))
			card.gui.Size = UDim2.fromOffset(CARD_W, CARD_H)
			card.set(r)
			if UI.motion and not still then
				local s = UI.new("UIScale", card.gui, { Scale = 0 })
				task.delay(i * 0.05, function()
					UI.tween(s, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
				end)
			end
		end
	else
		local scroll = UI.scroll(layer, { 16, top, -16, room }, { auto = false })
		UI.vgrid(scroll, { w = CARD_W, h = CARD_H, gap = gap, make = make })(results)
	end
	local dupes = 0
	for _, r in results do
		if not r.new then
			dupes += 1
		end
	end
	if dupes > 0 then
		UI.text(layer, UI.short(dupes) .. (dupes == 1 and " duplicate" or " duplicates") .. ": use spares to awaken a hero, or release them for Essence.", { 0, -60, 0, 18 }, { align = "c", size = 15, color = Theme.muted })
	end
	-- A button stays grey until ready() says so, so it is clear why it does nothing yet.
	local function veil(b: any, ready: () -> boolean)
		local v = UI.frame(b.body, { 0, 0, 0, 0 }, Theme.night, { BackgroundTransparency = 0.4, ZIndex = 30, Name = "Veil" })
		task.spawn(function()
			while v.Parent and not ready() do
				task.wait()
			end
			v:Destroy()
		end)
	end
	local shown = os.clock()
	local function seen(): boolean
		return os.clock() - shown >= 1 -- a second to look first
	end
	local function finish()
		if seen() then
			done()
		end
	end
	if again then
		veil(openButton(layer, { W / 2 - 176, -10, 170, 46 }, case, count, "OpenMore", again), function()
			return not rushing()
		end)
		veil(UI.button(layer, { W / 2 + 6, -10, 170, 46 }, { text = "DONE", name = "OpenDone", kind = "plain", onClick = finish }), seen)
	else
		veil(UI.button(layer, { "c", -14, 170, 38 }, { text = "DONE", kind = "primary", onClick = finish }), seen)
	end
end

local function showHero(ctx: any, layer: Frame, r: any)
	local def = Characters.get(r.id)
	local rarity = Rarity.get(def.rarity)
	Reveal.play(ctx, layer, {
		tier = rarity.i, color = rarity.color, dark = rarity.dark, rarity = def.rarity, name = def.name,
		line = (Variation.title(r.v) and Variation.title(r.v) .. "  |  " or "") .. def.category,
		odds = Rarest.score(r.id, r.v),
		tag = r.new and "NEW" or r.newV and "NEW LOOK" or "DUPLICATE",
		tagColor = r.new and Theme.hex(0x4BB35A) or r.newV and Theme.hex(0x3F6FE0) or Theme.raised,
		grid = function()
			return def.look .. "|" .. r.v, SpriteArt.character(def.look, r.v, 0)
		end,
		draw = function(label: ImageLabel, dark: boolean)
			Sprite.character(label, def.look, dark and "Normal" or r.v, 0, dark and "silhouette" or nil)
		end,
	})
end

--[[ The player breaks the case open: every tap is a blow, and left alone it breaks by itself. With
	each blow the light climbs from rarity to rarity, and it stops at the real one: best is the
	tier of the best hero inside. Returns nil when everything is skipped. ]]
local function crack(ctx: any, layer: Frame, case: any, best: number, light: any): any
	UI.clear(layer)
	local W, H = UI.W, UI.H
	local scale = math.max(math.floor(H * 0.42 / 24), 5)
	local cx, cy = W / 2, H * 0.5
	local world = ctx.world
	local floor = cy + 11 * scale
	local art = drawCase(layer, cx - 14 * scale, cy - 12 * scale, scale, case, false, world)
	art.gui.ZIndex = 3
	local home = art.gui.Position
	-- light shines out where the lid meets the box
	local seam = UI.frame(art.gui, { 0, 0, 1, 1 }, WHITE, { ZIndex = 6, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(14 * scale, 11 * scale), Size = UDim2.fromOffset(0, 0) })
	-- in blocks: a slab of light under the lid, which lifts a little with every blow
	local slab: any = nil
	if world then
		local label = UI.frame(art.gui, { scale, 6 * scale, 26 * scale, 6 * scale })
		slab = world.figure(label, "slab", { w = 26, h = 6, px = table.create(156, 0xFFFFFF) }, 26 * scale, { deep = 12, pivot = art.gui, turn = function()
			return art.yaw
		end })
		slab.paint(shade(case.color))
		seam.Visible = false
	end
	local halo = {}
	local beams = world and world.rays(art.gui, cx, cy, shade(case.color), 7, 0.9)
	for i = 1, world and 0 or 2 do
		halo[i] = UI.frame(layer, { 0, 0, 1, 1 }, Theme.trim, { ZIndex = 2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 0.7 + i * 0.06, Rotation = i * 45 })
	end
	local word = UI.text(layer, "", { 0, cy - 12 * scale - 46, 0, 28 }, { font = "title", size = 20, align = "c", stroke = 3, z = 9 })
	local hint = UI.text(layer, "TAP TO CRACK IT OPEN!", { 0, -16, 0, 20 }, { font = "title", size = 11, align = "c", color = Theme.gold, stroke = 2, z = 9 })

	local self = { art = art, cx = cx, cy = cy, scale = scale, jolt = 0, held = true, fx = nil :: any }
	local drop, speed = UI.motion and -cy - 12 * scale or 0, 0
	local landed = false
	local fx: any
	fx = Reveal.field(layer, 5, function(dt, t)
		if not self.held then
			return
		end
		if drop < 0 then
			speed += 5200 * dt
			drop = math.min(drop + speed * dt, 0)
		end
		if drop >= 0 and not landed then
			landed = true
			self.jolt = 8
			fx.quake(cx, cy + 11 * scale, 90, shade(case.color):Lerp(WHITE, 0.3))
			fx.shake = 7
			if world then
				world.shake = 16
				world.wave(cx, floor, shade(case.color), 520, 1.5)
				world.burst(cx, floor, { shade(case.color), WHITE, Theme.gold }, 34, 13, 0.3)
			end
			Sfx.play("land", 0.7, 1.6)
			Sfx.buzz("tap")
		end
		self.jolt = math.max(self.jolt - dt * 46, 0)
		local j = UI.motion and self.jolt or 0
		art.gui.Position = home + UDim2.fromOffset(math.random(-1, 1) * j, drop - math.abs(math.sin(j * 0.7)) * j)
		if UI.motion then -- each blow knocks it around a little
			art.yaw += (math.sin(t * 1.6) * 16 - art.yaw) * math.min(dt * 6, 1)
		end
		hint.TextTransparency = math.sin(t * 7) > -0.4 and 0 or 0.6
		for i, h in halo do
			h.Rotation = i * 45 + t * (i == 1 and 40 or -28)
		end
	end)
	self.fx = fx

	local blows = best >= 6 and 5 or best >= 4 and 4 or 3
	local shown = 0
	local shout: Frame? = nil
	for s = 1, blows do
		-- the last blow lets you wait a moment when something good is inside
		wait(ctx, s == 1 and 0.5 or s == blows and best >= 5 and 0.55 or 0.32)
		if ctx.all or ctx.dead then
			return nil
		end
		ctx.skip = false
		local tier = s == blows and best or math.max(math.floor(best * s / blows + 0.3), 1)
		local color = Rarity.get(Rarity.order[tier]).color
		self.jolt = 6 + s * 2
		fx.shake = 2 + s * 1.5
		fx.film("crit", 14 + s * 2, cx + math.random(-5, 5) * scale, cy + math.random(-3, 4) * scale, color, { dir = s % 2 == 0 and -1 or 1 })
		fx.spray(cx, cy - scale, 5 + s * 3, { color, WHITE, shade(case.color) }, 260 + s * 45, 620, 0.7, 3, -1.57, 2.6)
		fx.glow(cx, cy, H * (0.24 + s * 0.05), color, 0.5)
		Sfx.play("heavy", 1 + s * 0.1, 1.2)
		Sfx.play("shake", 1 + s * 0.14, 1.3)
		Sfx.buzz(s == blows and "bump" or "tap")
		light(color, 0.12)
		if world then
			art.yaw += (s % 2 == 0 and -1 or 1) * (24 + s * 5)
			beams.color = color
			slab.paint(color:Lerp(WHITE, 0.25))
			art.lid.Position = UDim2.fromOffset(0, -(2 + s * 0.8) * scale)
			art.emblem.Position = UDim2.fromOffset(8.5 * scale, (-1.5 - s * 0.8) * scale)
			world.shake = 6 + s * 3
			world.wave(cx, floor, color, 240 + s * 90, 0.7 + s * 0.2)
			world.burst(cx, cy - scale, { color, WHITE, shade(case.color) }, 8 + s * 5, 10 + s * 2, 0.26)
		end
		seam.BackgroundColor3 = color:Lerp(WHITE, 0.55)
		UI.tween(seam, 0.1, { Size = UDim2.fromOffset(math.floor(26 * scale * s / blows), 2 + s * 2) })
		for i, h in halo do
			local g = H * (0.2 + 0.11 * s) * (i == 1 and 1 or 0.72)
			h.BackgroundColor3 = color
			UI.tween(h, 0.16, { Size = UDim2.fromOffset(g, g) }, Enum.EasingStyle.Back)
		end
		if tier > shown then
			shown = tier
			Sfx.play("claim", 0.62 * PING[tier], 1.2)
			word.Text, word.TextColor3 = Rarity.order[tier]:upper() .. (tier >= 4 and "!" or ""), color
			if world then
				if shout then
					shout:Destroy()
				end
				shout = UI.frame(layer, { 0, 0, 1, 1 })
				world.word(shout, word.Text, color:Lerp(WHITE, 0.12), cx, math.max(cy - 17 * scale - 34, 30), 44)
				word.Text = ""
			end
			word.TextSize = 34
			UI.tween(word, 0.14, { TextSize = 20 })
			if tier >= 4 then
				fx.ring(cx, cy, H * 0.34, color, 0.4)
			end
		end
	end
	wait(ctx, best >= 5 and 0.4 or 0.2)
	if ctx.all or ctx.dead then
		return nil
	end
	ctx.skip = false

	-- the lid flies off and the light comes out
	local color = Rarity.get(Rarity.order[best]).color
	hint.Visible, word.Visible, seam.Visible = false, false, false
	if shout then
		shout:Destroy()
	end
	if world then
		world.pillar(art.gui, cx, cy, 20 * scale, color)
		world.shake = 16 + best * 2
		world.wave(cx, floor, color, W, 1.2 + best * 0.08)
		world.burst(cx, cy, { color, WHITE, Theme.gold }, 60 + best * 6, 17 + best, 0.34, best >= 5)
	end
	self.jolt = 10
	Sfx.play("burst")
	Sfx.play("boom", 1.1, 1.2)
	Sfx.buzz("boom")
	art.emblem.Visible = false
	UI.tween(art.lid, 0.32, { Position = UDim2.fromOffset(9 * scale, -cy - 20 * scale), Rotation = 80 })
	task.delay(0.32, function()
		art.lid.Visible = false
	end)
	for i, w in world and {} or { 18, 12, 6 } do
		local p = UI.frame(layer, { 0, 0, 1, 1 }, color:Lerp(WHITE, (i - 1) * 0.35), { ZIndex = 2, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(cx, cy + 4), Size = UDim2.fromOffset(w * scale * 0.3, 0), BackgroundTransparency = 0.62 - i * 0.08 })
		UI.tween(p, 0.18 + i * 0.03, { Size = UDim2.fromOffset(w * scale, cy + 10) }, Enum.EasingStyle.Back)
	end
	fx.flash(color, 0.5)
	fx.rays(cx, cy, H * 0.55, color, 14 + best)
	fx.ring(cx, cy, H * 0.5, WHITE, 0.4)
	fx.spray(cx, cy, 24 + best * 3, { color, WHITE, Theme.gold }, 380 + best * 20, 640, 1, 4, -1.57, 2.8)
	fx.shake = 8 + best * 0.6
	ctx.deaf = os.clock() + 0.9 -- whoever tapped fast must not skip what comes next with the last taps
	wait(ctx, best >= Reveal.FROM and 0.32 or 0.14)
	return self
end

-- Two to ten: the case deals them out face down, and they turn over one by one, the best last.
local function deal(ctx: any, layer: Frame, case: any, results: { any }, light: any)
	local best = 1
	for _, r in results do
		best = math.max(best, Rarity.index(Characters.get(r.id).rarity))
	end
	local c = crack(ctx, layer, case, best, light)
	if not c then
		return
	end
	local W, H = UI.W, UI.H
	local count, gap = #results, 8
	local cols, rows = math.min(count, 5), math.ceil(count / 5)
	local top, room = 40, H - 40 - 34
	local h = math.min(math.floor(room / rows) - gap, 176)
	local w = math.min(math.floor((W - 40) / cols) - gap, 118)
	local y0 = top + (room - rows * (h + gap)) / 2 + gap / 2
	c.held = false
	UI.tween(c.art.gui, 0.5, { Position = UDim2.fromOffset(c.cx - 14 * c.scale, H + 40) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	-- everything that has to step aside while a hero gets the stage: that hero stands behind the interface
	local spread = UI.frame(layer, { 0, 0, 0, 0 }, nil, { ZIndex = 9 })
	UI.text(spread, "Tap to turn them faster", { 0, -8, 0, 18 }, { align = "c", size = 15, color = Theme.muted, z = 9 })
	local fx = Reveal.field(layer, 30)
	local cards = {}
	for i, r in results do
		local col, row = (i - 1) % 5, math.floor((i - 1) / 5)
		local inRow = row == rows - 1 and count - row * 5 or 5
		local x, y = W / 2 + (col - (inRow - 1) / 2) * (w + gap), y0 + row * (h + gap) + h / 2
		local gui = UI.frame(spread, { 0, 0, 1, 1 }, nil, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(c.cx, c.cy), Size = UDim2.fromOffset(w * 0.4, h * 0.4), ZIndex = 10, ClipsDescendants = true, Rotation = math.random(-60, 60) })
		local _, paint = UI.panel(gui, { 0, 0, 0, 0 }, { color = shade(case.color):Lerp(Theme.panel, 0.55), edge = Theme.trim })
		UI.icon(gui, case.icon, 0xF2BE2E, { "c", "c", 48, 48 }, { ZIndex = 3 })
		task.delay((i - 1) * 0.045, function()
			if gui.Parent then
				Sfx.play("swing", 1 + i * 0.05, 0.8)
				UI.tween(gui, 0.26, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Rotation = 0 }, Enum.EasingStyle.Back)
			end
		end)
		cards[i] = { gui = gui, paint = paint, r = r, x = x, y = y, i = i, def = Characters.get(r.id), rarity = Rarity.get(Characters.get(r.id).rarity) }
	end
	wait(ctx, 0.35 + count * 0.045)
	ctx.skip = false
	local order = table.clone(cards)
	table.sort(order, function(a, b)
		if a.rarity.i ~= b.rarity.i then
			return a.rarity.i < b.rarity.i
		end
		return a.i < b.i
	end)
	local art = math.floor(math.min(w - 14, h - 64))
	for n, card in order do
		local r, def, rarity = card.r, card.def, card.rarity
		local tier, color = rarity.i, rarity.color
		-- its edge lights up first
		card.paint(shade(case.color):Lerp(Theme.panel, 0.55), color)
		if tier >= Reveal.FROM then
			fx.gather(card.x, card.y, 90, color, 18, 0.4)
			Sfx.play("magic", 0.6, 1.4)
			wait(ctx, 0.42)
			light(color, 0.2)
		else
			wait(ctx, 0.06)
		end
		if ctx.all or ctx.dead then
			return
		end
		ctx.skip = false
		if tier >= 5 then
			Sfx.play("swing", 0.8, 0.9)
			UI.tween(spread, 0.2, { Position = UDim2.fromOffset(0, H + 60) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.wait(UI.motion and 0.2 or 0)
			spread.Visible = false
			local over = UI.frame(layer, { 0, 0, 0, 0 }, nil, { ZIndex = 40 })
			showHero(ctx, over, r)
			over:Destroy()
			spread.Visible = true
			UI.tween(spread, 0.24, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Back)
			task.wait(UI.motion and 0.2 or 0)
			if ctx.all or ctx.dead then
				return
			end
			ctx.skip = false
		end
		UI.tween(card.gui, 0.07, { Size = UDim2.fromOffset(2, h) }, nil, Enum.EasingDirection.In)
		task.wait(UI.motion and 0.07 or 0)
		UI.clear(card.gui)
		UI.panel(card.gui, { 0, 0, 0, 0 }, { color = rarity.dark:Lerp(Theme.panel, 0.25), edge = color })
		local pic = Sprite.label(card.gui, { ZIndex = 3 })
		UI.at(pic, { "c", 8, art, art })
		Sprite.character(pic, def.look, r.v, 0)
		UI.text(card.gui, def.name, { 3, -34, -3, 15 }, { size = #def.name > 14 and 12 or 14, font = "bold", align = "c", trunc = true, z = 3 })
		UI.text(card.gui, def.rarity, { 5, -20, -5, 14 }, { size = 13, font = "bold", align = "c", color = color, z = 3 })
		UI.text(card.gui, "1 in " .. UI.short(Rarest.score(r.id, r.v)), { 5, -6, -5, 13 }, { size = 13, align = "c", color = Theme.muted, z = 3 })
		if r.new or r.newV then
			local tag = UI.panel(card.gui, { 4, 4, r.new and 40 or 66, 17 }, { color = Theme.hex(r.new and 0x4BB35A or 0x3F6FE0), notch = 2, z = 5, flat = true })
			UI.text(tag, r.new and "NEW" or "NEW LOOK", { 0, 0, 0, 0 }, { size = 13, font = "bold", align = "c" })
		end
		UI.tween(card.gui, 0.16, { Size = UDim2.fromOffset(w, h) }, Enum.EasingStyle.Back)
		Sfx.play("combo", 0.8 + n * 0.09, 1.4)
		Sfx.play("claim", 0.62 * PING[tier], tier >= 3 and 1 or 0.5)
		if tier >= 3 then
			fx.ring(card.x, card.y, w * (0.5 + tier * 0.08), color, 0.35)
			fx.rays(card.x, card.y, w * 0.9, color, 5 + tier)
			fx.shake = tier
			Sfx.buzz("tap")
		end
		fx.spray(card.x, card.y, 4 + tier * 3, { color, WHITE }, 170 + tier * 30, 420, 0.6, 3)
		wait(ctx, tier >= 4 and 0.5 or 0.13)
		if ctx.all or ctx.dead then
			return
		end
		ctx.skip = false
	end
	wait(ctx, 0.7)
end

-- A big order: one case empties itself in a fountain of heroes, then the best get their moment.
local function fountain(ctx: any, layer: Frame, case: any, results: { any }, light: any)
	local ranked = table.clone(results)
	table.sort(ranked, function(a, b)
		local x, y = Rarity.index(Characters.get(a.id).rarity), Rarity.index(Characters.get(b.id).rarity)
		if x ~= y then
			return x > y
		end
		return a.uid < b.uid
	end)
	local c = crack(ctx, layer, case, Rarity.index(Characters.get(ranked[1].id).rarity), light)
	if not c then
		return
	end
	local W, fx = UI.W, c.fx
	local counter = UI.text(layer, "0 / " .. #results, { 0, 20, 0, 26 }, { font = "title", size = 18, align = "c", color = Theme.gold, stroke = 3, z = 20 })
	UI.text(layer, "Tap to skip", { 0, -10, 0, 18 }, { align = "c", size = 15, color = Theme.muted, z = 9 })
	-- one counter per rarity, going up as they fly past
	local chips: { [number]: any } = {}
	local tiers = {}
	for _, r in ranked do
		local tier = Rarity.index(Characters.get(r.id).rarity)
		if not chips[tier] then
			chips[tier] = { n = 0 }
			table.insert(tiers, tier)
		end
	end
	for i, tier in tiers do
		local color = Rarity.get(Rarity.order[tier]).color
		local box = UI.panel(layer, { W / 2 + (i - 1 - #tiers / 2) * 78 + 3, 52, 72, 26 }, { color = Theme.ink, edge = color, notch = 2, z = 20, flat = true })
		UI.frame(box, { 9, "c", 10, 10 }, color)
		chips[tier].label = UI.text(box, "0", { 24, 0, -8, 0 }, { size = 17, font = "bold", align = "r" })
		chips[tier].pop = UI.new("UIScale", box)
	end
	-- 18 sprites take turns flying out
	local flyers = {}
	local time, spawned, nextAt, counted = 0, 0, 0, 0
	local TIME = math.min(1.6 + #results / 140, 3.4)
	while time < TIME and not ctx.skip and not ctx.dead do
		local dt = math.min(RunService.RenderStepped:Wait(), 0.05)
		time += dt
		c.jolt = math.max(c.jolt, 4)
		local upTo = math.min(math.floor(time / TIME * #results) + 1, #results)
		counter.Text = upTo .. " / " .. #results
		for i = counted + 1, upTo do
			local rarity = Rarity.get(Characters.get(results[i].id).rarity)
			local chip = chips[rarity.i]
			chip.n += 1
			chip.label.Text = tostring(chip.n)
			if rarity.i >= 3 then
				chip.pop.Scale = 1.3
				UI.tween(chip.pop, 0.2, { Scale = 1 })
			end
			if rarity.i >= 4 then -- something good went by
				Sfx.play("claim", 0.62 * PING[rarity.i], 1.1)
				fx.rays(c.cx, c.cy - 30, 220, rarity.color, 10)
				fx.ring(c.cx, c.cy - 30, 130, rarity.color, 0.4)
				fx.shake = 4 + rarity.i
				light(rarity.color, 0.1)
				Sfx.buzz("tap")
			end
		end
		counted = upTo
		if time > nextAt then
			nextAt = time + 0.05
			spawned += 1
			local slot = spawned % 18 + 1
			local f = flyers[slot]
			if not f then
				f = { art = Sprite.label(layer, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(76, 76) }) }
				flyers[slot] = f
			end
			local r = results[upTo]
			local look = Characters.get(r.id).look
			if ctx.world then
				if f.solid then
					f.solid:Destroy()
				end
				local held = UI.frame(f.art, { 0, 0, 0, 0 })
				f.solid = held
				ctx.world.figure(held, look .. "|" .. r.v, SpriteArt.character(look, r.v, 0), 76, { deep = 5, turn = function()
					return time * 320 + slot * 40
				end })
			else
				Sprite.character(f.art, look, r.v, 0)
			end
			f.art.ZIndex = 5 + spawned % 4
			f.x, f.y, f.vx, f.vy, f.spin = c.cx, c.cy - 20, math.random(-460, 460), -math.random(420, 800), math.random(-260, 260)
			Sfx.play("combo", 0.8 + time / TIME * 1.2)
			if spawned % 3 == 0 then
				fx.spray(c.cx, c.cy - 20, 6, { Rarity.get(Characters.get(r.id).rarity).color, WHITE }, 380, 620, 0.7, 3, -1.57, 2)
			end
		end
		for _, f in flyers do
			f.vy += 1150 * dt
			f.x += f.vx * dt
			f.y += f.vy * dt
			f.art.Position = UDim2.fromOffset(f.x, f.y)
			f.art.Rotation += f.spin * dt
		end
	end
	-- the best five, least rare first
	local stars = {}
	for i, r in ranked do
		if i <= 5 and Rarity.index(Characters.get(r.id).rarity) >= (i == 1 and Reveal.FROM or 5) then
			table.insert(stars, 1, r)
		end
	end
	for _, r in stars do
		if ctx.all or ctx.dead then
			return
		end
		ctx.skip = false
		showHero(ctx, layer, r)
	end
end

-- One hero.
local function reveal(ctx: any, layer: Frame, case: any, r: any, light: any)
	local def = Characters.get(r.id)
	local rarity = Rarity.get(def.rarity)
	local c = crack(ctx, layer, case, rarity.i, light)
	if not c then
		return
	elseif rarity.i >= Reveal.FROM then
		showHero(ctx, layer, r)
		return
	end
	local fx, cx, cy = c.fx, c.cx, c.cy
	local color = rarity.color
	c.held = false
	UI.tween(c.art.gui, 0.35, { Position = UDim2.fromOffset(cx - 14 * c.scale, UI.H + 60) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

	-- it jumps out as a shape of light, then shows itself
	local size = c.scale * 24 * 0.95
	local y0 = cy - size * 0.62
	local hero = Sprite.label(layer, { ZIndex = 6, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(size * 0.4, size * 0.4) })
	local world = ctx.world
	local mark = world and UI.frame(layer, { 0, 0, 1, 1 })
	if world then
		world.figure(hero, def.look .. "|" .. r.v, SpriteArt.character(def.look, r.v, 0), size, { spin = true })
		world.rays(mark, cx, y0 + size * 0.4, color, 6, 0.88)
	else
		Sprite.character(hero, def.look, r.v, 0, "flash")
	end
	UI.tween(hero, 0.24, { Position = UDim2.fromOffset(cx, y0 + size * 0.4), Size = UDim2.fromOffset(size, size) }, Enum.EasingStyle.Back)
	wait(ctx, 0.26)
	ctx.skip = false
	if world then
		world.wave(cx, UI.H * 0.66, color, 460, 1)
		world.burst(cx, y0 + size * 0.4, { color, WHITE }, 24 + rarity.i * 8, 12, 0.28)
	else
		Sprite.character(hero, def.look, r.v, 0)
	end
	Sfx.fanfare(rarity.i)
	cy = y0 + size * 0.4
	fx.film("boom", 26, cx, cy, color)
	fx.ring(cx, cy, size * 0.8, WHITE, 0.4)
	fx.glow(cx, cy, size, color, 0.9)
	fx.spray(cx, cy, 14 + rarity.i * 6, { color, WHITE }, 260 + rarity.i * 40, 420, 0.9, 4)

	local y = math.max(UI.H * 0.72, cy + size / 2 + 4)
	UI.frame(layer, { 0, world and y + 12 or y - 10, 0, world and 62 or 84 }, Theme.ink, { ZIndex = 7, BackgroundTransparency = 0.45 })
	if world then
		world.word(mark, def.rarity:upper(), color:Lerp(WHITE, 0.12), cx, y - 14, 34)
	end
	local title = UI.text(layer, world and "" or def.rarity:upper(), { 0, y - 4, 0, 18 }, { font = "title", size = 14, align = "c", color = color, stroke = 2, z = 8 })
	title.TextSize = 30
	UI.tween(title, 0.14, { TextSize = 14 })
	UI.text(layer, def.name, { 0, y + 18, 0, 26 }, { font = "title", size = 18, align = "c", stroke = 3, z = 8 })
	local line = def.category .. "  |  " .. def.role
	if r.v ~= "Normal" then
		line = Variation.title(r.v) .. "  |  " .. line
	end
	UI.text(layer, line, { 0, y + 47, 0, 18 }, { align = "c", size = 17, font = "bold", color = r.v ~= "Normal" and Variation.get(r.v).color or Theme.muted, z = 8 })
	local tag = r.new and "NEW" or r.newV and "NEW LOOK" or "DUPLICATE"
	local tagBox = UI.panel(layer, { cx + size * 0.42, cy - size * 0.45, #tag * 11 + 22, 28 }, { color = r.new and Theme.hex(0x4BB35A) or r.newV and Theme.hex(0x3F6FE0) or Theme.raised, z = 9 })
	UI.text(tagBox, tag, { 0, 0, 0, 0 }, { font = "title", size = 10, align = "c" })
	tagBox.Rotation = 6
	if r.new and UI.motion then -- stamped on
		local stamp = UI.new("UIScale", tagBox, { Scale = 2.4 })
		UI.tween(stamp, 0.16, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	Reveal.odds(layer, cx - size * 0.42, cy - size * 0.45, Rarest.score(r.id, r.v), color)
	wait(ctx, 1.6)
end

-- before: the results of the last opening, which stay until the new case is there.
local function open(screen: any, case: any, n: number, before: Frame?)
	if opening then
		return
	end
	opening = true
	startRush()
	local ok, r = State.request("case.open", { id = case.id, n = n })
	opening = false
	if not ok then
		return
	end
	local layer = UI.frame(UI.overlayLayer, { 0, 0, 0, 0 }, Theme.night, { Name = "Opening" })
	local light, world = Reveal.backdrop(layer, shade(case.color))
	local shield = UI.new("TextButton", layer, { At = { 0, 0, 0, 0 }, BackgroundTransparency = 1, Text = "", Selectable = false, ZIndex = 50 })
	local stage = UI.frame(layer, { 0, 0, 0, 0 })
	if before then
		before:Destroy()
	end
	local ctx: any = { skip = false, dead = false, world = world }
	layer.Destroying:Connect(function()
		ctx.dead = true
	end)
	shield.Activated:Connect(function()
		ctx.skip = os.clock() > (ctx.deaf or 0)
	end)
	local best = 1
	for _, res in r.results do
		best = math.max(best, Rarity.index(Characters.get(res.id).rarity))
	end
	local all: any = nil
	if n > 1 then
		all = UI.button(layer, { 8, UI.topHeight + 8, 88, 34 }, { text = "SKIP ALL", kind = "quiet", z = 60, onClick = function()
			ctx.all, ctx.skip = true, true
		end })
	end
	if State.p.settings.skip then
		Sfx.fanfare(best)
	elseif n > 10 then
		fountain(ctx, stage, case, r.results, light)
	elseif n > 1 then
		deal(ctx, stage, case, r.results, light)
	else
		reveal(ctx, stage, case, r.results[1], light)
	end
	if ctx.dead then
		return
	end
	shield:Destroy()
	if all then
		all.gui:Destroy()
	end
	light(Rarity.get(Rarity.order[best]).color, 0.3)
	summary(stage, r.results, case, n > 1 and n <= 10 and not ctx.all and not State.p.settings.skip, function()
		task.spawn(open, screen, case, n, layer)
	end, function()
		layer:Destroy()
	end)
end

-- odds ----------------------------------------------------------------------------
-- Three digits that mean something, however small the chance.
local function percent(chance: number): string
	local digits = chance >= 10 and 1 or math.min(2 - math.floor(math.log10(chance)), 9)
	return string.format("%." .. digits .. "f%%", chance)
end

-- The chance of every single hero. Roblox asks for this now that coins and gems are sold.
local function details(case: any)
	UI.modal({ title = "ODDS: " .. case.name:upper(), w = 640, h = 470 }, function(body)
		local special = Config.VARIATION_CHANCE * 100
		local finishes = {}
		for _, name in Variation.order do
			local v = Variation.get(name)
			if v.weight > 0 then
				table.insert(finishes, name .. " " .. percent(special * v.weight / Variation.totalWeight))
			end
		end
		UI.text(body, "One opening gives one hero. Mutation: none " .. percent(100 - special) .. ", " .. table.concat(finishes, ", ") .. ".", { 0, 0, 0, 54 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		UI.text(body, "After " .. Config.PITY_LIMIT - 1 .. " openings without an Epic or better, the next one is Epic or better: the lower ones drop out and the rest keep their proportions. Percentages are rounded.", { 0, 56, 0, 54 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		local rows = {}
		local odds = CasesData.odds(case.id)
		for i = #odds, 1, -1 do
			local o = odds[i]
			table.insert(rows, { rarity = o.rarity, title = o.rarity .. ", " .. UI.short(o.count) .. (o.count == 1 and " hero" or " heroes"), text = percent(o.chance) .. " together" })
			local one = percent(o.chance / o.count)
			for _, id in CasesData.pools[case.id][o.rarity] do
				table.insert(rows, { rarity = o.rarity, id = id, text = one })
			end
		end
		local w = math.min(640, UI.W - 20) - 28 - 14
		local set = UI.vgrid(UI.scroll(body, { 0, 112, 0, 0 }, { auto = false }), { w = w, h = 26, gap = 2, make = function(parent)
			local gui = UI.frame(parent, { 0, 0, w, 26 }, Theme.slot)
			local dot = UI.frame(gui, { 8, 9, 9, 9 }, Theme.text)
			local name = UI.text(gui, "", { 24, 0, w * 0.44, 0 }, { size = 16, trunc = true })
			local job = UI.text(gui, "", { 30 + w * 0.44, 0, w * 0.3, 0 }, { size = 15, color = Theme.muted, trunc = true })
			local chance = UI.text(gui, "", { -10, 0, w * 0.26, 0 }, { size = 16, font = "bold", align = "r" })
			return { gui = gui, set = function(row: any)
				local rar = Rarity.get(row.rarity)
				local def = row.id and Characters.get(row.id)
				gui.BackgroundColor3 = def and Theme.slot or rar.dark:Lerp(Theme.panel, 0.4)
				dot.BackgroundColor3 = rar.color
				name.Text = def and def.name or row.title
				name.TextColor3 = def and Theme.text or rar.color
				name.FontFace = def and Theme.body or Theme.bold
				job.Text = def and def.category or ""
				chance.Text = row.text
			end }
		end })
		set(rows)
	end)
end

-- shelf ---------------------------------------------------------------------------
function Screen.build(ctx: any, params: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.wall(root)
	local selected = params.id and CasesData.byId[params.id] or CasesData.list[1]
	local listW = 196
	local list = UI.scroll(root, { 10, 8, listW, -8 }, { list = 6 })
	local main = UI.frame(root, { listW + 18, 8, -10, -8 })
	local draw: () -> ()

	local function drawList()
		UI.clear(list)
		for i, case in CasesData.list do
			local unlocked = CasesData.isUnlocked(State.p.cleared, case.id)
			local b = UI.button(list, { 0, 0, listW - 12, 58 }, { text = "", kind = selected == case and "primary" or "quiet", order = i, name = case.id, onClick = function()
				selected = case
				params.id = case.id
				drawList()
				draw()
			end })
			local ink = selected == case and Theme.ink or Theme.text
			drawCase(b.body, 7, 4, 2, case, not unlocked)
			if case.fresh then
				local tag = UI.panel(b.body, { -3, -3, 38, 17 }, { color = Theme.hex(0xC23B4E), notch = 2, z = 6, flat = true })
				UI.text(tag, "NEW", { 0, 0, 0, 0 }, { font = "title", size = 8, align = "c", z = 7 })
			end
			UI.text(b.body, (case.name:gsub(" Case$", "")), { 68, 2, -3, 34 }, { size = 15, font = "bold", wrap = true, color = ink })
			local free = State.p.free[case.id] or 0
			if not unlocked then
				UI.text(b.body, "Locked", { 68, 36, -5, 16 }, { size = 14, color = selected == case and ink or Theme.muted })
			elseif free > 0 then
				UI.text(b.body, free .. " FREE", { 68, 36, -5, 16 }, { size = 15, font = "bold", color = selected == case and ink or Theme.good })
			else
				local cur = Theme.currency[case.currency]
				UI.icon(b.body, cur.icon, cur.color, { 66, 35, 18, 18 })
				UI.text(b.body, UI.short(case.price), { 86, 36, -5, 16 }, { size = 15, font = "bold", color = ink })
			end
		end
	end

	function draw()
		UI.clear(main)
		local case = selected
		App.shown = case.id
		local unlocked = CasesData.isUnlocked(State.p.cleared, case.id)
		local mw = W - listW - 28
		local mh = H - 16
		local oddsW = 218
		local midW = mw - oddsW - 8

		-- the case itself
		local box = UI.panel(main, { 0, 0, midW, 0 }, { color = shade(case.color):Lerp(Theme.panel, 0.78), soft = true })
		local road = case.id == History.CASE
		UI.text(box, case.name:upper(), { 14, 12, road and -128 or -14, 16 }, { font = "title", size = 13, color = Theme.gold, trunc = true })
		if road then
			local gifts = History.ready(State.p)
			UI.button(box, { -8, 6, 112, 28 }, { text = "GIFTS" .. (gifts > 0 and " (" .. gifts .. ")" or ""), name = "Road", size = 9, kind = gifts > 0 and "good" or "plain", icon = "gift", iconColor = 0xF2BE2E, iconSize = 20, onClick = Road.show })
		end
		UI.text(box, case.desc, { 14, 32, -14, 34 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		local artScale = math.max(math.floor((mh - 232) / 24), 3)
		local stageH = mh - 70 - 158
		local art = drawCase(box, "c", 70 + math.max((stageH - 24 * artScale) / 2, 0), artScale, case, not unlocked)
		if UI.motion and unlocked then
			local home = art.gui.Position
			task.spawn(function()
				while art.gui.Parent do
					art.gui.Position = home + UDim2.fromOffset(0, math.sin(os.clock() * 2.4) > 0 and -3 or 0)
					task.wait(0.1)
				end
			end)
		end

		-- who is inside: rarest first, silhouettes until you own them
		local pool: { string } = {}
		for i = #Rarity.order, 1, -1 do
			local ids = CasesData.pools[case.id][Rarity.order[i]]
			if ids and case.weights[Rarity.order[i]] > 0 then
				table.move(ids, 1, #ids, #pool + 1, pool)
			end
		end
		local owned = 0
		for id in State.p.book do
			local def = Characters.get(id)
			owned += def and CasesData.contains(case, def) and 1 or 0
		end
		UI.text(box, "INSIDE", { 14, -132, 90, 14 }, { font = "title", size = 9 })
		UI.text(box, UI.short(owned) .. " of " .. UI.short(#pool) .. " found", { 80, -131, -14, 16 }, { size = 15, align = "r", color = Theme.muted })
		local strip = UI.new("ScrollingFrame", box, { At = { 12, -70, -12, 58 }, BackgroundColor3 = Theme.slot, ScrollBarThickness = 5, ScrollBarImageColor3 = Theme.trim, ScrollingDirection = Enum.ScrollingDirection.X, CanvasSize = UDim2.fromOffset(#pool * 52 + 4, 0) })
		local function cells()
			local from = math.max(math.floor(strip.CanvasPosition.X / UI.scale / 52), 0)
			local to = math.min(from + math.ceil(midW / 52) + 1, #pool)
			for _, old in strip:GetChildren() do
				local i = tonumber(old.Name)
				if i and (i <= from or i > to) then
					old:Destroy()
				end
			end
			for i = from + 1, to do
				if not strip:FindFirstChild(tostring(i)) then
					local def = Characters.get(pool[i])
					local known = State.p.book[def.id] ~= nil
					local rar = Rarity.get(def.rarity)
					local cell = UI.panel(strip, { (i - 1) * 52 + 3, 2, 49, 49 }, { name = tostring(i), color = rar.dark:Lerp(Theme.slot, 0.3), edge = rar.color, notch = 2, flat = true })
					local s = Sprite.label(cell, {})
					UI.at(s, { "c", "c", 44, 44 })
					Sprite.character(s, def.look, "Normal", 0, not known and "silhouette" or nil)
					UI.tip(cell, (known and "<b>" .. def.name .. "</b>\n" or "<b>Not found yet</b>\n") .. def.rarity .. " " .. def.role .. ", " .. def.category)
				end
			end
		end
		cells()
		strip:GetPropertyChangedSignal("CanvasPosition"):Connect(cells)

		-- open buttons
		if unlocked then
			local bw = (midW - 24 - 18) / 4
			for i, n in { 1, 10, 100 } do
				openButton(box, { 12 + (i - 1) * (bw + 6), -12, bw, 48 }, case, n, "Open" .. n, function()
					open(ctx, case, n)
				end)
			end
			-- free ones first, all in one go and without spending a coin
			local free = math.min(State.p.free[case.id] or 0, Config.MAX_OPEN_AT_ONCE)
			local most = free > 1 and free or math.max(affordable(case), 1)
			openButton(box, { 12 + 3 * (bw + 6), -12, bw, 48 }, case, most, "OpenMax", function()
				local price = case.price * math.max(most - (State.p.free[case.id] or 0), 0)
				if price == 0 or UI.confirm({ title = "OPEN " .. most .. " CASES?", text = "This opens " .. most .. " of the " .. case.name .. " at once and costs " .. UI.short(price) .. " " .. Theme.currency[case.currency].name:lower() .. "." .. (most == Config.MAX_OPEN_AT_ONCE and " That is the most you can open in one go." or ""), yes = "OPEN " .. most }) then
					open(ctx, case, most)
				end
			end)
		else
			UI.text(box, "Clear " .. Dungeons.get(case.unlock).name .. " to unlock this case.", { 14, -14, -14, 40 }, { align = "c", wrap = true, color = Theme.gold, font = "bold", size = 17 })
		end

		-- odds
		local odds = UI.panel(main, { -0.01, 0, oddsW, 0 }, { soft = true })
		UI.text(odds, "ODDS", { 14, 13, 80, 14 }, { font = "title", size = 10, color = Theme.gold })
		UI.button(odds, { -9, 7, 94, 25 }, { text = "DETAILS", name = "Details", size = 8, kind = "quiet", tip = "The chance of every hero", onClick = function()
			details(case)
		end })
		local pityH = 74
		local sc = UI.scroll(odds, { 12, 38, -8, -pityH }, { list = 1 })
		for i, o in CasesData.odds(case.id) do
			local rar = Rarity.get(o.rarity)
			local line = UI.frame(sc, { 0, 0, oddsW - 32, 21 }, nil, { LayoutOrder = -i })
			UI.frame(line, { 0, 6, 9, 9 }, rar.color)
			UI.text(line, o.rarity, { 16, 0, 110, 0 }, { size = 16, color = rar.color, font = "bold" })
			local text = o.chance >= 1 and string.format("%.1f%%", o.chance) or string.format("%.3f%%", o.chance)
			UI.text(line, text, { 90, 0, -4, 0 }, { size = 16, align = "r" })
		end
		UI.frame(odds, { 12, -pityH + 4, -12, 2 }, Theme.trim)
		UI.text(odds, "EPIC GUARANTEE", { 14, -50, -10, 12 }, { font = "title", size = 8 })
		local left = Config.PITY_LIMIT - State.p.pity
		UI.bar(odds, { 12, -28, -12, 18 }, Rarity.get("Epic").color, State.p.pity / Config.PITY_LIMIT, { text = "in " .. left .. (left == 1 and " opening" or " openings") })
		UI.text(odds, "Special finish: " .. math.round(Config.VARIATION_CHANCE * 100) .. "%", { 14, -9, -10, 16 }, { size = 15, color = Theme.muted })
	end
	drawList()
	draw()
	ctx.listen(function(changed)
		if changed.chars or changed.coins or changed.gems or changed.tokens or changed.free or changed.claimed then
			drawList()
			draw()
		end
	end)
end

return Screen
