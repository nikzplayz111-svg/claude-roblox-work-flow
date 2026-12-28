--!strict
-- The base: a room with your heroes, a trophy shelf and furniture. Others can visit and like it.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Client = script.Parent.Parent
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sprite = require(Client.Sprite)
local Cards = require(Client.Cards)
local Roster = require(Client.Roster)
local Sfx = require(Client.Sfx)
local Base = require(RS.Shared.Base)
local Rarity = require(RS.Shared.Rarity)
local Characters = require(RS.CharacterData.Characters)
local SceneArt = require(RS.UIAssets.SceneArt)

local Screen = { title = "BASE", song = "menu" }

-- where the heroes stand: share of the width, and 0 (back) to 1 (front) of the floor
local SPOTS = { { 0.5, 0.86 }, { 0.3, 0.8 }, { 0.7, 0.8 }, { 0.4, 0.05 }, { 0.6, 0.05 }, { 0.205, 0.05 }, { 0.795, 0.05 } }
local EMOTES = { { "heart", 0xE0506A }, { "star", 0xF2BE2E }, { "spark", 0x7FE3FF }, { "flame", 0xF0833A } }

local function artSize(name: string): (number, number)
	local lines = SceneArt[name]:split("\n")
	return #lines[1], #lines
end

-- Paints wall and floor. Also used for the small pictures in the room shop.
local function paint(parent: Frame, w: number, h: number, wallH: number, room: any, unit: number)
	local c1, c2 = Theme.hex(room.wall), Theme.hex(room.wall2)
	local wall = UI.frame(parent, { 0, 0, 0, wallH }, c1, { ClipsDescendants = true, ZIndex = 1 })
	local cols, rows = math.ceil(w / unit), math.ceil(wallH / unit)
	if room.pattern == "planks" then
		for i = 0, cols do
			UI.frame(wall, { i * unit, 0, 3, 0 }, c2)
			UI.frame(wall, { i * unit + 3, (i * 37) % math.max(wallH, 1), unit - 3, 3 }, c2)
		end
	elseif room.pattern == "bricks" then
		local bh = unit * 0.5
		for r = 0, math.ceil(wallH / bh) do
			UI.frame(wall, { 0, math.floor(r * bh), 0, 3 }, c2)
			for i = 0, cols do
				UI.frame(wall, { math.floor((i + (r % 2) * 0.5) * unit), math.floor(r * bh), 3, math.ceil(bh) }, c2)
			end
		end
	elseif room.pattern == "tiles" then
		for i = 0, cols do
			UI.frame(wall, { i * unit, 0, 2, 0 }, c2)
		end
		for r = 0, rows do
			UI.frame(wall, { 0, r * unit, 0, 2 }, c2)
		end
	elseif room.pattern == "stripes" then
		for i = 0, cols, 2 do
			UI.frame(wall, { i * unit, 0, unit, 0 }, c2)
		end
	elseif room.pattern == "diamonds" then
		for r = 0, rows do
			for i = 0, cols do
				local s = math.floor(unit * 0.36)
				UI.frame(wall, { math.floor((i + (r % 2) * 0.5) * unit), math.floor(r * unit * 0.8), s, s }, c2, { Rotation = 45 })
			end
		end
	else
		for i = 0, math.ceil(cols / 2) do
			for r = 0, math.ceil(rows / 2) do
				local box = UI.frame(wall, { i * unit * 2 + 3, r * unit * 2 + 3, unit * 2 - 6, unit * 2 - 6 }, c1:Lerp(c2, (i + r) % 2 == 0 and 0.35 or 0.8))
				UI.frame(box, { 4, 4, 4, 4 }, Theme.hex(room.trim))
			end
		end
	end
	local trim = Theme.hex(room.trim)
	UI.frame(parent, { 0, 0, 0, math.max(math.floor(unit * 0.14), 2) }, trim, { ZIndex = 2 })
	local floor = Theme.hex(room.floor)
	UI.frame(parent, { 0, wallH, 0, 0 }, floor, { ZIndex = 1 })
	UI.frame(parent, { 0, wallH - math.floor(unit * 0.2), 0, math.floor(unit * 0.2) }, trim, { ZIndex = 2 })
	UI.frame(parent, { 0, wallH, 0, 3 }, Theme.darker(floor, 0.35), { ZIndex = 2 })
	local y, gap = wallH + unit * 0.35, unit * 0.35
	while y < h do
		UI.frame(parent, { 0, math.floor(y), 0, 2 }, Theme.darker(floor, 0.14), { ZIndex = 1 })
		gap *= 1.3
		y += gap
	end
	-- rug, wider towards the front
	local rug = Theme.hex(room.rug)
	local depth = h - wallH
	local steps = 7
	for i = 0, steps - 1 do
		local half = w * (0.24 + 0.13 * i / steps)
		local top = math.floor(wallH + depth * (0.2 + 0.62 * i / steps))
		local high = math.ceil(depth * 0.62 / steps) + 1
		UI.frame(parent, { math.floor(w / 2 - half), top, math.floor(half * 2), high }, (i == 0 or i == steps - 1) and trim or rug, { ZIndex = 2 })
		if i > 0 and i < steps - 1 then
			for _, side in { -1, 1 } do
				UI.frame(parent, { math.floor(w / 2 + side * (half - 14) - 3), top, 6, high }, trim, { ZIndex = 2 })
			end
		end
	end
end

function Screen.build(ctx: any, params: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	local data: any = nil
	local host: number? = params and params.id
	local room = UI.frame(root, { 0, 0, 0, 0 }, Theme.night, { ClipsDescendants = true })
	local bar = UI.frame(root, { 0, -0.01, 0, 54 }, nil, { ZIndex = 40 })
	local fighters: { any } = {}
	local draw: () -> ()

	local function refresh(quiet: boolean?)
		local ok, r = State.request("base.open", { id = host }, quiet)
		if not ctx.alive() then
			return
		elseif ok then
			data = r
			draw()
		elseif host then
			host = nil
			refresh(true)
		end
	end
	local function act(action: string, args: any): (boolean, any)
		local ok, r = State.request(action, args)
		if ok then
			refresh(true)
		end
		return ok, r
	end

	-- pickers ------------------------------------------------------------------------
	local function pickHero(slot: number, now: any)
		local here = {}
		for _, h in data.base.heroes do
			if h then
				here[h.uid] = true
			end
		end
		Roster.pick({ title = "WHO STANDS HERE?", sort = "Power", sub = function(uid)
			return here[uid] and "In the room" or nil
		end, extra = now and { text = "LEAVE IT EMPTY", onClick = function()
			act("base.hero", { slot = slot, uid = "" })
		end } or nil }, function(uid)
			act("base.hero", { slot = slot, uid = uid })
		end)
	end

	local function pickTrophy(slot: number, now: string)
		local w = math.min(760, UI.W - 20)
		UI.modal({ title = "TROPHIES", w = w, h = 440 }, function(body, close)
			local sorted, won = {}, 0
			for i, t in Base.trophies do
				local has = t.has(State.p)
				won += has and 1 or 0
				table.insert(sorted, { t = t, has = has, i = i })
			end
			table.sort(sorted, function(a, b)
				return if a.has ~= b.has then a.has else a.i < b.i
			end)
			UI.text(body, won .. " of " .. #sorted .. " won. Tap one to put it on the shelf.", { 0, 0, -40, 20 }, { size = 16, color = Theme.muted })
			local scroll = UI.scroll(body, { 0, 28, 0, now ~= "" and -46 or 0 }, { auto = false })
			local inner = w - 28 - 14
			local cols = inner > 600 and 3 or 2
			local cw = math.floor(inner / cols)
			for i, e in sorted do
				local t = e.t
				local box = UI.panel(scroll, { (i - 1) % cols * cw, (i - 1) // cols * 66, cw - 6, 60 }, { color = e.has and Theme.raised or Theme.slot, edge = t.id == now and Theme.gold or nil, notch = 2, flat = true })
				UI.icon(box, t.icon, e.has and t.color or 0x4A4560, { 8, "c", 40, 40 })
				UI.text(box, t.name, { 56, 5, -4, 18 }, { size = 16, font = "bold", trunc = true, color = e.has and Theme.text or Theme.muted })
				UI.text(box, t.text, { 56, 23, -4, 34 }, { size = 14, wrap = true, valign = "t", color = Theme.muted })
				if e.has then
					UI.hit(box, function()
						close()
						act("base.trophy", { slot = slot, id = t.id })
					end).Name = "Trophy" .. t.id
				end
			end
			scroll.CanvasSize = UDim2.fromOffset(0, math.ceil(#sorted / cols) * 66)
			if now ~= "" then
				UI.button(body, { "c", -0.01, 200, 38 }, { text = "TAKE IT DOWN", size = 10, kind = "quiet", onClick = function()
					close()
					act("base.trophy", { slot = slot, id = "" })
				end })
			end
		end)
	end

	-- rooms (side nil) or furniture for one side
	local function shop(side: string?)
		local list = side and Base.furniture or Base.rooms
		local w = math.min(720, UI.W - 20)
		UI.modal({ title = side and "FURNITURE" or "ROOMS", w = w, h = 440 }, function(body, close)
			UI.text(body, "You have " .. UI.short(State.p.coins) .. " coins. What you buy is yours for good.", { 0, 0, -40, 20 }, { size = 16, color = Theme.muted })
			local scroll = UI.scroll(body, { 0, 28, 0, 0 }, { auto = false })
			local inner = w - 28 - 14
			local cols = inner > 560 and 4 or 3
			local cw = math.floor(inner / cols)
			local b = State.p.base
			for i, thing in list do
				local own = thing.price == 0 or b.own[thing.id] == true
				local on = side and b[side] == thing.id or not side and b.room == thing.id
				local box = UI.panel(scroll, { (i - 1) % cols * cw, (i - 1) // cols * 158, cw - 8, 150 }, { color = Theme.raised, edge = on and Theme.gold or nil, notch = 2 })
				local pw = cw - 8 - 16
				if side then
					local aw, ah = artSize(thing.id)
					local s = math.max(math.floor(76 / math.max(aw, ah)), 1)
					local art = Sprite.label(box, { ZIndex = 3 })
					UI.at(art, { math.floor((cw - 8 - aw * s) / 2), 8 + 76 - ah * s, aw * s, ah * s })
					Sprite.scene(art, thing.id, thing.c1, thing.c2)
				else
					local pic = UI.frame(box, { 8, 8, pw, 76 }, Theme.night, { ClipsDescendants = true, ZIndex = 2 })
					paint(pic, pw, 76, 44, thing, 16)
				end
				UI.text(box, thing.name, { 4, 86, -4, 20 }, { size = 16, font = "bold", align = "c", trunc = true })
				UI.button(box, { 8, -7, pw, 34 }, { text = on and "IN USE" or own and "USE" or UI.short(thing.price), name = "Buy" .. thing.id, size = 10, kind = own and "plain" or "primary",
					icon = not own and "coin" or nil, iconColor = 0xF2BE2E, iconSize = 18, disabled = on or not own and (State.p.iron or State.p.coins < thing.price), why = on and "Already there." or State.p.iron and "An ironman cannot buy anything." or "Not enough coins.", onClick = function()
						local ok, r = act("base.set", { id = thing.id, side = side })
						if ok then
							close()
							Sfx.play(r.bought and "claim" or "click")
						end
					end })
			end
			local rows = math.ceil(#list / cols)
			if side and b[side] ~= "" then
				UI.button(scroll, { 0, rows * 158, 220, 38 }, { text = "KEEP IT EMPTY", size = 10, kind = "quiet", onClick = function()
					close()
					act("base.set", { id = "", side = side })
				end })
				scroll.CanvasSize = UDim2.fromOffset(0, rows * 158 + 44)
			else
				scroll.CanvasSize = UDim2.fromOffset(0, rows * 158)
			end
		end)
	end

	local function visit()
		UI.modal({ title = "VISIT", w = 440, h = 340 }, function(body, close)
			UI.text(body, "Everyone on this server. A like costs nothing.", { 0, 0, -34, 20 }, { size = 16, color = Theme.muted })
			local scroll = UI.scroll(body, { 0, 30, 0, 0 }, { auto = false })
			for i, other in data.people do
				local row = UI.panel(scroll, { 0, (i - 1) * 50, 398, 46 }, { color = Theme.raised, notch = 2 })
				UI.new("ImageLabel", row, { At = { 6, "c", 34, 34 }, ZIndex = 2, BackgroundColor3 = Theme.slot, Image = other.id > 0 and "rbxthumb://type=AvatarHeadShot&id=" .. other.id .. "&w=60&h=60" or "" })
				Cards.name(row, other.name, { 48, 4, -180, 20 }, { size = 17, font = "bold", trunc = true }, other.iron)
				UI.text(row, "Level " .. other.level, { 48, 24, -180, 16 }, { size = 14, color = Theme.muted })
				UI.icon(row, "heart", 0xE0506A, { -146, "c", 20, 20 })
				UI.text(row, UI.short(other.likes), { -110, 0, 32, 0 }, { size = 16, font = "bold" })
				UI.button(row, { -6, "c", 98, 34 }, { text = "VISIT", name = "VisitOne", size = 9, kind = "good", onClick = function()
					close()
					host = other.id
					UI.wipe(function()
						refresh(true)
					end)
				end })
			end
			scroll.CanvasSize = UDim2.fromOffset(0, #data.people * 50)
			if #data.people == 0 then
				UI.text(scroll, "Nobody else is here right now.", { 0, 12, 398, 24 }, { size = 16, align = "c", color = Theme.muted })
			end
		end)
	end

	-- the room -----------------------------------------------------------------------
	local wallH = math.floor(H * 0.53)
	local floorH = H - wallH - 58
	local size = math.floor(math.clamp(H * 0.27, 72, 144) / 24) * 24

	local function drawWall(b: any, own: boolean)
		-- windows
		local winW, winH = math.floor(W * 0.13), math.floor(wallH * 0.36)
		local trim = Theme.hex(Base.byId[b.room].trim)
		for i, side in { "left", "right" } do
			local cx = i == 1 and W * 0.115 or W * 0.885
			local win = UI.frame(room, { math.floor(cx - winW / 2), math.floor(wallH * 0.1), winW, winH }, trim, { ZIndex = 3 })
			local glass = UI.frame(win, { 5, 5, -5, -5 }, Theme.hex(0x1B2350), { ZIndex = 3, ClipsDescendants = true })
			UI.frame(glass, { 0, math.floor(winH * 0.45), 0, 0 }, Theme.hex(0x2F3C78), { ZIndex = 3 })
			local rng = Random.new(i * 7)
			for _ = 1, 9 do
				UI.frame(glass, { rng:NextInteger(4, winW - 16), rng:NextInteger(4, winH - 16), 3, 3 }, Theme.hex(0xE8ECFF), { ZIndex = 4, BackgroundTransparency = rng:NextNumber(0, 0.5) })
			end
			if i == 2 then
				UI.frame(glass, { math.floor(winW * 0.55), math.floor(winH * 0.18), 18, 18 }, Theme.hex(0xF7F0C8), { ZIndex = 5 })
				UI.frame(glass, { math.floor(winW * 0.55) - 5, math.floor(winH * 0.18) - 3, 16, 16 }, Theme.hex(0x1B2350), { ZIndex = 6 })
			end
			UI.frame(win, { math.floor(winW / 2) - 2, 0, 4, 0 }, trim, { ZIndex = 7 })
			UI.frame(room, { math.floor(cx - winW / 2) - 5, math.floor(wallH * 0.1) + winH, winW + 10, 6 }, Theme.darker(trim, 0.25), { ZIndex = 7 })

			-- furniture below
			local thing = Base.byId[b[side]]
			local spot: any
			if thing then
				local aw, ah = artSize(thing.id)
				local s = math.max(math.floor(wallH * 0.6 / ah), 2)
				local bottom = wallH + math.floor(floorH * 0.08)
				if thing.id == "lamp" then
					for g = 1, 5 do
						UI.frame(room, { math.floor(cx - aw * s * (0.5 + g * 0.13)), math.floor(bottom - ah * s - g * 7), math.floor(aw * s * (1 + g * 0.26)), math.floor(ah * s * 0.5 + g * 14) }, Theme.hex(0xFFE9A0), { ZIndex = 7, BackgroundTransparency = 0.94 })
					end
				end
				UI.frame(room, { math.floor(cx - aw * s * 0.5), bottom - 5, aw * s, 9 }, Theme.ink, { ZIndex = 8, BackgroundTransparency = 0.6 })
				spot = Sprite.label(room, { ZIndex = 9 })
				UI.at(spot, { math.floor(cx - aw * s / 2), bottom - ah * s, aw * s, ah * s })
				Sprite.scene(spot, thing.id, thing.c1, thing.c2)
			elseif own then
				spot = UI.panel(room, { math.floor(cx - 26), wallH - 48, 52, 52 }, { color = Theme.slot, notch = 2, flat = true, z = 9 })
				UI.icon(spot, "plus", 0xB4BDCC, { "c", "c", 24, 24 })
			end
			if spot and own then
				local hit = UI.hit(spot, function()
					shop(side)
				end)
				hit.Name = "Furniture" .. side
				UI.tip(hit, "Tap to change the furniture")
			elseif spot then
				UI.tip(spot, thing.name)
			end
		end

		-- plaque
		local pw = math.min(math.floor(W * 0.46), 430)
		local plaque = UI.panel(room, { math.floor((W - pw) / 2), 12, pw, 46 }, { notch = 2, z = 10 })
		local tx = 14
		if b.guild then
			local sign = Cards.sign(plaque, { 7, "c", 34, 34 }, b.guild.icon, b.guild.color, 11)
			UI.tip(sign, "Guild: " .. b.guild.name)
			tx = 50
		end
		Cards.name(plaque, own and "Your base" or b.name .. "'s base", { tx, 4, -84, 22 }, { size = 19, font = "bold", trunc = true, z = 11 }, b.iron)
		UI.text(plaque, "Level " .. b.level .. (b.guild and "   " .. b.guild.name or ""), { tx, 25, -84, 16 }, { size = 14, color = Theme.muted, trunc = true, z = 11 })
		UI.icon(plaque, "heart", 0xE0506A, { -50, "c", 24, 24 }, { ZIndex = 11 })
		UI.text(plaque, UI.short(b.likes), { -6, 0, 40, 0 }, { size = 18, font = "bold", z = 11 })

		-- shelf
		local shelfW = math.floor(W * 0.54)
		local cell = math.floor(shelfW / Base.SHELF)
		local shelfY = math.floor(wallH * 0.7)
		local x0 = math.floor((W - cell * Base.SHELF) / 2)
		UI.frame(room, { x0 - 8, shelfY, cell * Base.SHELF + 16, 9 }, trim, { ZIndex = 10 })
		UI.frame(room, { x0 - 8, shelfY + 9, cell * Base.SHELF + 16, 5 }, Theme.darker(trim, 0.4), { ZIndex = 10 })
		for _, fx in { 0.1, 0.9 } do
			UI.frame(room, { math.floor(x0 + cell * Base.SHELF * fx), shelfY + 14, 8, 14 }, Theme.darker(trim, 0.4), { ZIndex = 10 })
		end
		local ts = math.min(math.floor((cell - 8) / 16) * 16, math.floor((shelfY - 64) / 16) * 16, 64)
		ts = math.max(ts, 24)
		for i = 1, Base.SHELF do
			local t = Base.byId["t:" .. b.trophies[i]]
			local cell_ = UI.frame(room, { x0 + (i - 1) * cell, shelfY - ts - 4, cell, ts + 4 }, nil, { ZIndex = 11 })
			if t then
				UI.frame(cell_, { "c", ts, ts - 8, 5 }, Theme.darker(Theme.hex(t.color), 0.5), { ZIndex = 11 })
				UI.icon(cell_, t.icon, t.color, { "c", 1, ts, ts }, { ZIndex = 12 })
			elseif own then
				local empty = UI.frame(cell_, { "c", ts - 24, 24, 24 }, Theme.ink, { ZIndex = 11, BackgroundTransparency = 0.6 })
				UI.icon(empty, "plus", 0xE8ECFF, { "c", "c", 14, 14 }, { ZIndex = 12, ImageTransparency = 0.3 })
			end
			if own then
				local hit = UI.hit(cell_, function()
					pickTrophy(i, b.trophies[i])
				end)
				hit.Name = "Shelf" .. i
				UI.tip(hit, t and "<b>" .. t.name .. "</b>\n" .. t.text or "Put a trophy here")
			elseif t then
				UI.tip(cell_, "<b>" .. t.name .. "</b>\n" .. t.text)
			end
		end
	end

	local function emote(f: any)
		f.hop = os.clock()
		local e = EMOTES[math.random(#EMOTES)]
		local icon = UI.icon(room, e[1], e[2], { f.x + size / 2 - 14, f.y - 22, 28, 28 }, { ZIndex = 36 })
		UI.tween(icon, 0.9, { Position = icon.Position - UDim2.fromOffset(0, 34) }, Enum.EasingStyle.Quad)
		task.delay(0.95, function()
			icon:Destroy()
		end)
	end

	local function drawHeroes(b: any, own: boolean)
		for i, spot in SPOTS do
			local h = b.heroes[i]
			local cx = W * spot[1]
			local feet = math.floor(wallH + floorH * (0.3 + 0.7 * spot[2]))
			local x, y = math.floor(cx - size / 2), feet - size + 4
			local z = 14 + math.floor(spot[2] * 8)
			if h then
				local def = Characters.get(h.id)
				local color = Rarity.get(def.rarity).color
				UI.frame(room, { math.floor(cx - size * 0.34), feet - 4, math.floor(size * 0.68), 10 }, Theme.ink, { BackgroundTransparency = 0.55, ZIndex = z })
				local art = Sprite.label(room, { ZIndex = z + 1 })
				UI.at(art, { x, y, size, size })
				Sprite.character(art, def.look, h.v, h.ev, nil, spot[1] > 0.6)
				local f = { art = art, x = x, y = y, p = i * 1.7, hop = 0, next = os.clock() + math.random(3, 14) }
				table.insert(fighters, f)
				local hit = UI.hit(art, function()
					if own then
						pickHero(i, h)
					else
						emote(f)
						Sfx.play("click")
					end
				end)
				hit.Name = "Hero" .. i
				UI.tip(hit, "<b>" .. def.name .. "</b>\n" .. (h.v ~= "Normal" and h.v .. " " or "") .. def.rarity .. " " .. def.role .. "\nLevel " .. h.lv .. ((h.pr or 0) > 0 and "\nPrestige " .. h.pr or ""))
				UI.text(room, def.name, { math.floor(cx - 80), feet + 6, 160, 16 }, { size = 14, font = "bold", align = "c", trunc = true, stroke = 2, z = z + 2, color = color })
			elseif own then
				local pad = UI.panel(room, { math.floor(cx - 24), feet - 40, 48, 44 }, { color = Theme.slot, notch = 2, flat = true, z = z })
				UI.icon(pad, "plus", 0xB4BDCC, { "c", "c", 22, 22 }, { ZIndex = z + 1 })
				UI.hit(pad, function()
					pickHero(i, nil)
				end).Name = "Hero" .. i
			end
		end
	end

	function draw()
		UI.clear(room)
		UI.clear(bar)
		table.clear(fighters)
		if not data then
			UI.text(room, "Loading...", { 0, 0, 0, 0 }, { size = 18, align = "c", color = Theme.muted })
			return
		end
		local b = data.base
		local own = host == nil or host == game:GetService("Players").LocalPlayer.UserId
		paint(room, W, H, wallH, Base.byId[b.room], math.max(math.floor(W / 22), 32))
		drawWall(b, own)
		drawHeroes(b, own)
		local list: { any }
		if own then
			list = {
				{ "ROOM", "home", 0xF2BE2E, "BaseRoom", function()
					shop(nil)
				end },
				{ "BEST HEROES", "star", 0x74DB74, "BaseBest", function()
					act("base.best")
				end },
				{ "VISIT", "team", 0x4FA4F7, "BaseVisit", visit },
			}
		else
			list = {
				{ b.liked and "LIKED" or "LIKE", "heart", 0xE0506A, "BaseLike", function()
					local ok, r = State.request("base.like", { id = host })
					if ok and ctx.alive() then
						b.likes, b.liked = r.likes, true
						Sfx.play("claim")
						draw()
						for _, f in fighters do
							emote(f)
						end
					end
				end, b.liked and "You already liked this base today." },
				{ "MY BASE", "home", 0xF2BE2E, "BaseHome", function()
					host = nil
					UI.wipe(function()
						refresh(true)
					end)
				end },
				{ "VISIT", "team", 0x4FA4F7, "BaseVisit", visit },
			}
		end
		local bw = math.min(math.floor((W - 40) / 3), 210)
		local x0 = math.floor((W - bw * 3 - 16) / 2)
		for i, e in list do
			UI.button(bar, { x0 + (i - 1) * (bw + 8), 4, bw, 44 }, { text = e[1], icon = e[2], iconColor = e[3], iconSize = 24, name = e[4], size = 11, disabled = e[6] ~= nil, why = e[6], onClick = e[5] })
		end
	end
	draw()
	task.spawn(refresh, true)

	if UI.motion then
		ctx.track(RunService.RenderStepped:Connect(function()
			local t = os.clock()
			for _, f in fighters do
				if t > f.next then
					f.hop, f.next = t, t + math.random(5, 16)
				end
				local since = t - f.hop
				local up = since < 0.4 and math.sin(since / 0.4 * math.pi) * size * 0.16 or math.sin(t * 3 + f.p) > 0.2 and 0 or -3
				f.art.Position = UDim2.fromOffset(f.x, math.floor(f.y - up))
			end
		end))
	end
end

return Screen
