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
local function drawCase(parent: Instance, x: any, y: number, scale: number, case: any, locked: boolean?): any
	local w, h = 28 * scale, 24 * scale
	local f = UI.frame(parent, { x, y, w, h })
	local color = locked and 0x4A4160 or case.color
	local second = locked and 0x3A3350 or 0xF6F0DE
	local body = Sprite.label(f, { ZIndex = 2, Position = UDim2.fromOffset(0, 9 * scale), Size = UDim2.fromOffset(28 * scale, 13 * scale) })
	Sprite.scene(body, "caseBody", color, second, true)
	local lid = Sprite.label(f, { ZIndex = 3, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(28 * scale, 12 * scale) })
	Sprite.scene(lid, "caseLid", color, second, true)
	local emblem = UI.icon(f, locked and "lock" or case.icon, locked and 0x8E99B0 or 0xF2BE2E, { "c", -1.5 * scale, 11 * scale, 11 * scale }, { ZIndex = 5 })
	emblem.Position = UDim2.fromOffset(8.5 * scale, 0.5 * scale)
	return { gui = f, lid = lid, body = body, emblem = emblem }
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
local function summary(layer: Frame, results: { any }, case: any, again: (() -> ())?, done: () -> ())
	UI.clear(layer)
	startRush()
	local W, H = UI.W, UI.H
	local count = #results
	UI.text(layer, count == 1 and "YOU GOT" or count .. " CASES OPENED", { 0, 14, 0, 22 }, { font = "title", size = 14, align = "c", color = Theme.gold })
	if count > 1 then
		UI.text(layer, tally(results), { 10, 38, -10, 18 }, { align = "c", size = 15, font = "bold", rich = true })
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
			if UI.motion then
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
		draw = function(label: ImageLabel, dark: boolean)
			Sprite.character(label, def.look, dark and "Normal" or r.v, 0, dark and "silhouette" or nil)
		end,
	})
end

-- A big order: one case empties itself in a fountain of heroes, then the best get their moment.
local function fountain(ctx: any, layer: Frame, case: any, results: { any })
	UI.clear(layer)
	local W, H = UI.W, UI.H
	local scale = math.max(math.floor(H * 0.34 / 24), 4)
	local cx, cy = W / 2, H * 0.66
	local ranked = table.clone(results)
	table.sort(ranked, function(a, b)
		local x, y = Rarity.index(Characters.get(a.id).rarity), Rarity.index(Characters.get(b.id).rarity)
		if x ~= y then
			return x > y
		end
		return a.uid < b.uid
	end)
	local best = Rarity.get(Characters.get(ranked[1].id).rarity)
	local counter = UI.text(layer, "0 / " .. #results, { 0, 24, 0, 26 }, { font = "title", size = 18, align = "c", color = Theme.gold, stroke = 3, z = 20 })
	UI.text(layer, "Tap to skip", { 0, -10, 0, 18 }, { align = "c", size = 15, color = Theme.muted })
	local art = drawCase(layer, cx - 14 * scale, cy - 12 * scale, scale, case)
	art.gui.ZIndex = 10
	local home = art.gui.Position
	for s = 1, 10 do
		if UI.motion then
			art.gui.Position = home + UDim2.fromOffset((s % 2 == 0 and 1 or -1) * s, 0)
		end
		if s % 3 == 0 then
			Sfx.play("shake", 0.8 + s * 0.08)
		end
		if not wait(ctx, 0.05) then
			break
		end
	end
	art.gui.Position = home
	Sfx.play("burst")
	Sfx.play("boom", 1.1)
	art.emblem.Visible = false
	UI.tween(art.lid, 0.4, { Position = UDim2.fromOffset(9 * scale, -26 * scale), Rotation = 70 })
	UI.burst(layer, cx, cy, best.color, 40, 460)
	-- 18 sprites take turns flying out
	local flyers = {}
	local time, spawned, nextAt = 0, 0, 0
	local TIME = math.min(1.4 + #results / 160, 3)
	while time < TIME and not ctx.skip and not ctx.dead do
		local dt = math.min(RunService.RenderStepped:Wait(), 0.05)
		time += dt
		counter.Text = math.min(math.floor(time / TIME * #results) + 1, #results) .. " / " .. #results
		if time > nextAt then
			nextAt = time + 0.06
			spawned += 1
			local slot = spawned % 18 + 1
			local f = flyers[slot]
			if not f then
				f = { art = Sprite.label(layer, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(72, 72) }) }
				flyers[slot] = f
			end
			local r = results[(spawned - 1) % #results + 1]
			Sprite.character(f.art, Characters.get(r.id).look, r.v, 0)
			f.art.ZIndex = 5 + spawned % 4
			f.x, f.y, f.vx, f.vy, f.spin = cx, cy - 20, math.random(-430, 430), -math.random(520, 860), math.random(-260, 260)
			Sfx.play("combo", 0.8 + time / TIME)
			if spawned % 4 == 0 then
				UI.burst(layer, cx, cy - 30, Rarity.get(Characters.get(r.id).rarity).color, 6, 360)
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

local function reveal(ctx: any, layer: Frame, case: any, r: any, index: number, total: number)
	UI.clear(layer)
	local W, H = UI.W, UI.H
	local def = Characters.get(r.id)
	local rarity = Rarity.get(def.rarity)
	local scale = math.max(math.floor(H * 0.42 / 24), 5)
	local cx, cy = W / 2, H * 0.44
	if total > 1 then
		UI.text(layer, index .. " / " .. total, { -16, 14, 100, 20 }, { font = "title", size = 10, align = "r", color = Theme.muted })
	end
	UI.text(layer, "Tap to skip", { 0, -10, 0, 18 }, { align = "c", size = 15, color = Theme.muted })

	-- tapping skips the wait, but never the hero worth waiting for
	local function hurry()
		if rarity.i >= 5 and not ctx.all and not ctx.dead then
			ctx.skip = false
			showHero(ctx, layer, r)
		end
	end

	-- the case drops in and shakes harder each time; its glow hints at the rarity
	local glow = UI.frame(layer, { cx - 10, cy - 10, 20, 20 }, Theme.trim, { ZIndex = 1, BackgroundTransparency = 0.75 })
	local art = drawCase(layer, cx - 14 * scale, cy - 12 * scale, scale, case)
	art.gui.ZIndex = 3
	local home = art.gui.Position
	art.gui.Position = home - UDim2.fromOffset(0, H)
	UI.tween(art.gui, 0.38, { Position = home }, Enum.EasingStyle.Bounce)
	if not wait(ctx, 0.42) then
		return hurry()
	end
	local shakes = rarity.i >= 5 and 4 or 3
	for s = 1, shakes do
		Sfx.play("shake", 1 + s * 0.12)
		local hint = s == shakes and rarity.color or s == shakes - 1 and rarity.color:Lerp(Theme.trim, 0.5) or Theme.trim
		local g = (s + 1) * 16 * scale / 4
		glow.BackgroundColor3 = hint
		UI.tween(glow, 0.14, { Size = UDim2.fromOffset(g * 2, g * 2), Position = UDim2.fromOffset(cx - g, cy - g), Rotation = s * 45 })
		for k = 1, 6 do
			if UI.motion then
				art.gui.Position = home + UDim2.fromOffset((k % 2 == 0 and 1 or -1) * (1 + s) * 2, k % 3 == 0 and -3 or 0)
			end
			if not wait(ctx, 0.035) then
				return hurry()
			end
		end
		art.gui.Position = home
		if not wait(ctx, 0.14 + (rarity.i >= 5 and 0.08 or 0)) then
			return hurry()
		end
	end

	-- lid off, light out
	Sfx.play("burst")
	art.emblem.Visible = false
	UI.tween(art.lid, 0.4, { Position = UDim2.fromOffset(9 * scale, -26 * scale), Rotation = 70 })
	if rarity.i >= Reveal.FROM then
		UI.burst(layer, cx, cy, rarity.color, 24, 380)
		wait(ctx, 0.18)
		showHero(ctx, layer, r)
		return
	end
	UI.tween(art.lid, 0.4, { ImageTransparency = 1 })
	local rays = UI.frame(layer, { 0, 0, 0, 0 }, nil, { ZIndex = 1 })
	local nRays = 6 + rarity.i
	for i = 1, nRays do
		local ray = UI.new("Frame", rays, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(W * 1.3, 6 + rarity.i * 1.5), Rotation = i / nRays * 180, BackgroundColor3 = i % 2 == 0 and rarity.color or rarity.dark, BackgroundTransparency = 0.45 })
		UI.tween(ray, 0.3, { BackgroundTransparency = 0.72 })
	end
	if UI.motion then
		task.spawn(function()
			while rays.Parent do
				for _, ray in rays:GetChildren() do
					(ray :: any).Rotation += 0.25
				end
				RunService.RenderStepped:Wait()
			end
		end)
	end
	local flash = UI.frame(layer, { 0, 0, 0, 0 }, UI.motion and rarity.color or Theme.night, { ZIndex = 40, BackgroundTransparency = 0.25 })
	UI.tween(flash, 0.35, { BackgroundTransparency = 1 })
	UI.burst(layer, cx, cy, rarity.color, 14 + rarity.burst, 260 + rarity.i * 22)
	UI.tween(art.body, 0.3, { ImageTransparency = 1 })

	-- silhouette first, then the hero
	local size = scale * 24 * 0.9
	local hero = Sprite.label(layer, { ZIndex = 6, Position = UDim2.fromOffset(cx - size / 2, cy - size / 2 + 20), Size = UDim2.fromOffset(size, size) })
	Sprite.character(hero, def.look, r.v, 0, "flash")
	UI.tween(hero, 0.3, { Position = UDim2.fromOffset(cx - size / 2, cy - size / 2 - 8) }, Enum.EasingStyle.Back)
	if rarity.i >= 6 then
		Sfx.play("thunder")
	end
	wait(ctx, rarity.i >= 4 and 0.45 or 0.2)
	Sprite.character(hero, def.look, r.v, 0)
	Sfx.fanfare(rarity.i)
	UI.burst(layer, cx, cy, Theme.text, 10, 200)

	local y = H * 0.7
	UI.text(layer, def.rarity:upper(), { 0, y - 4, 0, 18 }, { font = "title", size = 12, align = "c", color = rarity.color, stroke = 2, z = 8 })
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
	Reveal.odds(layer, cx - size * 0.42, cy - size * 0.45, Rarest.score(r.id, r.v), rarity.color)
	ctx.skip = false
	wait(ctx, rarity.i >= 5 and 2.6 or 1.5)
end

local function open(screen: any, case: any, n: number)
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
	local shield = UI.new("TextButton", layer, { At = { 0, 0, 0, 0 }, BackgroundTransparency = 1, Text = "", Selectable = false, ZIndex = 50 })
	local stage = UI.frame(layer, { 0, 0, 0, 0 })
	local ctx: any = { skip = false, dead = false }
	layer.Destroying:Connect(function()
		ctx.dead = true
	end)
	shield.Activated:Connect(function()
		ctx.skip = true
	end)
	local all: any = nil
	if n > 1 then
		all = UI.button(layer, { 14, UI.topHeight + 8, 120, 34 }, { text = "SKIP ALL", kind = "quiet", z = 60, onClick = function()
			ctx.all, ctx.skip = true, true
		end })
	end
	if State.p.settings.skip then
		local best = 1
		for _, res in r.results do
			best = math.max(best, Rarity.index(Characters.get(res.id).rarity))
		end
		Sfx.fanfare(best)
	elseif n > 10 then
		fountain(ctx, stage, case, r.results)
	else
		for i, res in r.results do
			if ctx.all or ctx.dead then
				break
			end
			ctx.skip = false
			reveal(ctx, stage, case, res, i, #r.results)
		end
	end
	if ctx.dead then
		return
	end
	shield:Destroy()
	if all then
		all.gui:Destroy()
	end
	local function done()
		layer:Destroy()
	end
	summary(stage, r.results, case, function()
		done()
		task.spawn(open, screen, case, n)
	end, done)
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
