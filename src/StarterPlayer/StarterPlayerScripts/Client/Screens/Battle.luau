--!strict
--[[
	Plays back the fights the server worked out, room by room, and handles what happens in
	between: blessings, treasure, leaving, and the hand-over to the results screen.
	params.run is the answer of run.start.
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sfx = require(Client.Sfx)
local Scene = require(Client.Scene)
local Board = require(Client.Board)
local Blocks = require(Client.Blocks)
local Sprite = require(Client.Sprite)
local Cards = require(Client.Cards)
local Effects = require(Client.Effects)
local Moves = require(Client.Moves)
local Puppet = require(Client.Puppet)
local Duos = require(RS.Shared.Duos)
local Faces = require(Client.Faces)
local SpriteArt = require(RS.UIAssets.SpriteArt)
local Dungeons = require(RS.DungeonData.Dungeons)
local Endless = require(RS.DungeonData.Endless)
local Raids = require(RS.DungeonData.Raids)
local WeekBoss = require(RS.DungeonData.WeekBoss)
local Social = require(Client.Social)
local Describe = require(RS.AbilityData.Describe)
local Ability = require(RS.AbilityData.Ability)
local Rarity = require(RS.Shared.Rarity)
local Config = require(RS.Shared.Config)

local Battle = { hinted = false, title = "BATTLE", bare = true, solid = true, song = "battle" }

local ROOM_NAME = { battle = "SKIRMISH", elite = "ELITE", boss = "BOSS", treasure = "TREASURE", duel = "DUEL" }
local ROOM_ICON = { battle = "sword", elite = "skull", boss = "crown", treasure = "chest", duel = "trophy" }

local statusIcon: { [string]: { any } } = {
	burn = { "flame", 0xF0833A }, poison = { "potion", 0x8FD14F }, bleed = { "fang", 0xE0506A }, hot = { "heart", 0x74DB74 },
	stun = { "spark", 0xFFE55A }, freeze = { "gem", 0x9FF0FF }, root = { "wood", 0x8A6A4A }, silence = { "lock", 0xB4BDCC }, taunt = { "banner", 0xE0506A },
	sunder = { "plate", 0x8E7A6A }, weaken = { "sword", 0x6E6A80 }, slow = { "hourglass", 0x4FA4F7 }, blind = { "mask", 0x4A4660 }, mark = { "skull", 0xE0506A }, wound = { "heart", 0x8A3A6A },
	atkup = { "sword", 0xF0833A }, spup = { "orb", 0xB36BF2 }, defup = { "shield", 0x4FA4F7 }, resup = { "robe", 0x7F8CFF }, guard = { "shield", 0xF2BE2E }, spdup = { "boots", 0x7FE3FF },
	critup = { "star", 0xFFE27A }, evaup = { "feather", 0xD6FFD6 }, regenup = { "battery", 0x4FE0D0 }, thorns = { "fang", 0x8FD14F },
}
local HARD = { stun = true, freeze = true, root = true, silence = true }

function Battle.build(ctx: any, params: any)
	local W, H = ctx.W, ctx.H
	local duel = params.duel
	local run = params.run
	if duel then
		-- a duel is one room with another team in it
		run = { dungeon = duel.place, difficulty = "Normal", rooms = { duel.weekly and "boss" or "duel" }, room = { index = 1, kind = duel.weekly and "boss" or "duel", views = duel.views, events = duel.events, time = duel.time, win = duel.win } }
	end
	local weekly = duel and duel.weekly -- the boss of the week: its bar is the one everybody shares
	local infinity, raid = run.mode == "infinity", run.mode == "raid" and Raids.byId[run.raid] or nil
	local dungeon = Dungeons.get(run.dungeon)
	local difficulty = Dungeons.difficulties[run.difficulty]
	local hex = Theme.hex

	-- the stage keeps the size it was built at and scales if the window changes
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

	local hudH = 62
	-- a world of blocks; with low effects the flat picture
	local solid = not UI.low
	local board = Board.new(stage, W, H, solid)
	ctx.track(board.close)
	local world = board.world
	-- The scenery is wider than the fight, so it reaches past the notch of a phone.
	local side = math.floor(W * 0.12)
	local back = UI.new("Frame", world, { Position = UDim2.fromOffset(-side, -40), Size = UDim2.fromOffset(W + side * 2, H + 120), BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true })
	local function scenery(): any
		UI.clear(back)
		if solid then
			return { floorY = board.place(dungeon, 0.42), pan = function() end }
		end
		UI.frame(back, { 0, 0, 0, 44 }, hex(dungeon.palette[1]))
		UI.frame(back, { 0, H + 36, 0, 0 }, hex(dungeon.palette[4]))
		return Scene.build(UI.frame(back, { 0, 40, 0, H }), W + side * 2, H, dungeon, 0.42)
	end
	local scene = scenery()
	-- long runs move on to other places
	local function travel(place: string?)
		if place and place ~= dungeon.id then
			dungeon = Dungeons.get(place)
			scene = scenery()
		end
	end
	local field = UI.frame(world, { 0, 0, 0, 0 }, nil, { ZIndex = 5 })
	local fx = Effects.new(field)
	-- the light of an ultimate on the walls; never a dark one, ultimates come every second
	local tint = UI.new("Frame", world, { Position = back.Position, Size = back.Size, BackgroundColor3 = Theme.gold, BorderSizePixel = 0, ZIndex = 4, BackgroundTransparency = 1 })
	local hud = UI.frame(stage, { 0, 0, 0, 0 }, nil, { ZIndex = 10 })
	local popup = UI.frame(stage, { 0, 0, 0, 0 }, nil, { ZIndex = 30 })

	local yTop, yBottom = scene.floorY + 34, H - hudH - 16
	local xLeft, xRight = W * 0.07, W * 0.93
	local function sx(x: number): number
		return xLeft + x / 24 * (xRight - xLeft)
	end
	local function sy(y: number): number
		return yTop + y / 6 * (yBottom - yTop)
	end
	local unitSize = raid and (H >= 470 and 60 or 48) or H >= 470 and 72 or 60
	function fx.dust(...)
		if not UI.low then
			fx.bit(...)
		end
	end
	fx.px = math.floor(unitSize / 24 + 0.5) -- effects use pixels as big as the fighters'
	if solid then -- a heavy landing makes the ground jump
		local quake = fx.quake
		function fx.quake(x: number, y: number, r: number, color: Color3)
			quake(x, y, r, color)
			board.wave(x, y, hex(dungeon.palette[5]), r * 2.6, r >= 100 and 1.5 or 0.7)
			board.burst(x, y, { hex(dungeon.palette[4]), hex(dungeon.palette[3]), hex(dungeon.palette[5]) }, r >= 100 and 34 or 10, r >= 100 and 17 or 10, r >= 100 and 0.55 or 0.3)
		end
	end
	Effects.prepare()

	-- top strip -----------------------------------------------------------------
	local speed = raid and Raids.SPEED or math.min(State.p.settings.speed or 1, State.topSpeed())
	local clock, playing, paused = 0, false, false
	local left = UI.topLeft + 10
	UI.text(hud, weekly and "BOSS OF THE WEEK" or duel and "VS " .. duel.foe:upper() or infinity and "INFINITY DUNGEON" or raid and raid.name:upper() or dungeon.name:upper(), { left, 8, 260, 16 }, { font = "title", size = 10, color = Theme.gold, stroke = 2 })
	UI.text(hud, weekly and "Everyone together" or duel and (duel.house and "House team" or "Player") or infinity and "" or raid and "Raid" or run.difficulty, { left, 26, weekly and 200 or 100, 16 }, { size = 15, font = "bold", color = hex(difficulty.color), stroke = 1.5 })
	local floorText = infinity and UI.text(hud, "", { left, 26, 420, 18 }, { size = 17, font = "bold", stroke = 1.5 }) or nil
	local pips = {}
	for i, kind in weekly and {} or run.rooms do
		local pip = UI.panel(hud, { left + 84 + (i - 1) * 27, 25, 24, 22 }, { color = Theme.panel, notch = 2, flat = true })
		UI.icon(pip, (ROOM_ICON :: any)[kind], kind == "boss" and 0xF2BE2E or kind == "elite" and 0xE0506A or 0xB4BDCC, { "c", "c", 16, 16 })
		pips[i] = pip
	end
	local here = UI.frame(hud, { left + 84, 50, 24, 3 }, Theme.gold, { Visible = not infinity and not weekly })
	-- the blessings of this run, next to the rooms
	local blessed = 0
	local function showBlessing(boon: any)
		if infinity or boon.heal then
			return
		end
		local cell = UI.panel(hud, { left + 96 + #run.rooms * 27 + blessed * 25, 25, 23, 22 }, { color = Theme.slot, notch = 2, flat = true })
		UI.icon(cell, boon.icon, boon.color, { "c", "c", 18, 18 })
		UI.tip(cell, "<b>" .. boon.name .. "</b>\n" .. (boon.text or Describe.hooks(Ability.parseHooks(boon.hooks))))
		blessed += 1
	end
	if not duel and not infinity and (raid or dungeon).rule then
		local cell = UI.panel(hud, { left + 96 + #run.rooms * 27, 25, 23, 22 }, { color = Theme.slot, edge = Theme.bad, notch = 2, flat = true })
		UI.icon(cell, "scroll", 0xFF7272, { "c", "c", 18, 18 })
		UI.tip(cell, "<b>Rule of this place</b>\n" .. table.concat(Dungeons.ruleText(raid or dungeon, Describe.hooks), "\n"))
		blessed = 1
	end
	local right = UI.topRight + 10
	local leaveBtn: any, speedBtn: any
	speedBtn = UI.button(hud, { -(right + 48), 8, 56, 34 }, { text = speed .. "x", kind = "plain", size = 12, name = "Speed", tip = raid and "A raid runs at one speed for everyone" or State.topSpeed() < Config.MAX_PLAYBACK_SPEED and not State.p.iron and "Playback speed. 3x is in the shop." or "Playback speed", disabled = raid ~= nil, why = "A raid runs at one speed for everyone.", onClick = function()
		speed = speed % State.topSpeed() + 1
		speedBtn.set({ text = speed .. "x" })
		task.spawn(State.request, "settings.set", { key = "speed", value = speed }, true)
	end })

	local lowBtn: any
	lowBtn = UI.button(hud, { -(right + 110), 8, 56, 34 }, { text = "FX", name = "LowEffects", size = 11, kind = State.p.settings.low and "quiet" or "plain", tip = "Low effects: a calmer picture that runs smoother", onClick = function()
		local low = not State.p.settings.low
		UI.low = low
		board.calm(low)
		lowBtn.set({ kind = low and "quiet" or "plain" })
		UI.toast(low and (solid and "Low effects on. Your next fight is flat and even smoother." or "Low effects on. Fights run smoother.") or solid and "All effects are back." or "All effects are back. Blocks return in your next fight.", "info", "bolt", 0xFFE55A)
		task.spawn(State.request, "settings.set", { key = "low", value = low }, true)
	end })
	local slow = 0 -- seconds of poor frame rate

	-- boss bar
	local bossBox = UI.frame(hud, { "c", 52, math.min(W * 0.5, 440), 30 }, nil, { Visible = false })
	local bossName = UI.text(bossBox, "", { 0, 0, 0, 12 }, { font = "title", size = 10, align = "c", stroke = 2, color = Theme.bad })
	local portrait = UI.panel(bossBox, { 0, 0, 52, 52 }, { color = Theme.panel, edge = Theme.bad, notch = 2 })
	portrait.Position = UDim2.fromOffset(-60, -8)
	local bossBar = UI.bar(bossBox, { 0, 15, 0, 14 }, Theme.hex(0xD8344E), 1, { text = "" , size = 13 })

	-- banner for warnings and phases
	local banner = UI.frame(hud, { 0, 92, 0, 36 }, Theme.ink, { BackgroundTransparency = 0.25, Visible = false, ZIndex = 5 })
	local bannerText = UI.text(banner, "", { 0, 0, 0, 0 }, { font = "title", size = 14, align = "c", color = Theme.bad, stroke = 2 })
	local bannerUntil = 0
	local function say(text: string, color: Color3, time: number, big: boolean?)
		if big and solid then
			board.words(text, color, time)
			return
		end
		banner.Visible = true
		bannerText.Text, bannerText.TextColor3 = text, color
		bannerUntil = clock + time
	end

	local comboText = UI.text(hud, "", { left, 56, 150, 26 }, { font = "title", size = 18, stroke = 2 })
	local comboSub = UI.text(hud, "HITS", { left, 82, 150, 12 }, { font = "title", size = 8, stroke = 1.5, color = Theme.muted })
	comboSub.Visible = false

	-- The name of a room, on a band across the picture. The place stays visible all the time.
	local BAND = 62
	local band = UI.frame(hud, { 0, 0, 0, BAND }, Theme.ink, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(0, math.floor(math.max(H * 0.36, 150))), BackgroundTransparency = 0.28, Visible = false, ZIndex = 6, ClipsDescendants = true })
	local bandLines = { UI.frame(band, { 0, 0, 0, 3 }, Theme.trim), UI.frame(band, { 0, -0.01, 0, 3 }, Theme.trim) }
	local bandText = UI.text(band, "", { 0, 10, 0, 22 }, { font = "title", size = 18, align = "c", stroke = 2 })
	local bandSub = UI.text(band, "", { 0, 35, 0, 18 }, { size = 17, align = "c", font = "bold", stroke = 1.5 })
	local bandNo = 0
	local function curtain(text: string, sub: string, color: Color3)
		bandNo += 1
		bandText.Text, bandText.TextColor3, bandSub.Text = text, color, sub
		for _, line in bandLines do
			line.BackgroundColor3 = color
		end
		band.Size = UDim2.new(1, 0, 0, 4)
		band.Visible = true
		UI.tween(band, 0.16, { Size = UDim2.new(1, 0, 0, BAND) }, Enum.EasingStyle.Back)
		bandText.Position = UDim2.fromOffset(-60, 10)
		UI.tween(bandText, 0.25, { Position = UDim2.fromOffset(0, 10) }, Enum.EasingStyle.Quint)
	end
	local function openCurtain(after: number)
		local no = bandNo
		task.delay(after, function()
			if no == bandNo and band.Parent then
				UI.tween(band, 0.14, { Size = UDim2.new(1, 0, 0, 0) }, nil, Enum.EasingDirection.In).Completed:Wait()
				if no == bandNo then
					band.Visible = false
				end
			end
		end)
	end

	-- units -----------------------------------------------------------------------
	--[[ A fighter is a rig with a puppet in it: legs, torso, front arm with its weapon, and white
		copies that show for a moment when hit. Moves has the poses, Puppet the steps. ]]
	local units: { [number]: any } = {}
	local cards: { [string]: any } = {}
	local boss: any = nil
	local anim = 0 -- like clock, but never reset and running between rooms

	local function addUnit(v: any)
		local size = v.giant and math.floor(math.min(unitSize * 2.75, H * 0.38) / 24) * 24 or v.boss and math.floor(unitSize * 1.75) or v.summon and math.floor(unitSize * 0.78) or unitSize
		local f = UI.frame(field, { 0, 0, size, size })
		local flip = v.side == 2
		local u: any = {
			view = v, size = size, f = f, x = sx(v.x), y = sy(v.y), hp = v.hp, max = v.max, sh = v.sh, en = v.en, status = {}, px = 0, py = 0, gx = 0, gy = 0, phase = math.random() * 6, dead = v.dead,
			leg = 1, step = 0,
			dir = flip and -1 or 1, held = SpriteArt.heldBy(v.look), queue = {}, combo = 0, kx = 0, kv = 0, sq = 0, sv = 0, flash = 0,
			bend = 0, bv = 0, lean = 0, lv = 0, wind = 0, wv = 0, leap = 0, reach = 0, high = 0, walked = 0,
		}
		-- a few of its own colours, to burst into
		u.colors = {}
		local grid = SpriteArt.character(v.look, v.v, v.ev)
		for _ = 1, 60 do
			local c = grid.px[math.random(1, #grid.px)]
			if c > 0x222222 and #u.colors < 6 then
				table.insert(u.colors, hex(c))
			end
		end
		if #u.colors == 0 then
			u.colors[1] = Theme.text
		end
		u.shadow = UI.frame(f, { math.floor(size * 0.2), size - 7, math.floor(size * 0.6), 7 }, Theme.ink, { BackgroundTransparency = solid and 1 or 0.6 })
		u.rig = UI.frame(f, { 0, 0, size, size }, nil, { ZIndex = 2 })
		local full = UDim2.fromScale(1, 1)
		local build: any = nil
		if solid then
			local dot = size / 24 * board.px
			local pool = Blocks.part(Vector3.new(size * 0.66 * board.px, 9 * board.px, 0.05), Theme.ink, nil)
			pool.Transparency, pool.CastShadow = 0.5, false
			board.solid(f, u.shadow, pool, 2.4)
			-- the front of everything is just behind the board, so what is drawn on it stays in sight
			local FRONT = { arm = { 0.7, 3 }, torso = { 1.5, 4 }, leg = { 2.1, 3 }, back = { 4.4, 2 } } :: { [string]: { number } }
			function build(label: GuiObject, mode: string, layer: string)
				local l = FRONT[layer]
				local root = Blocks.hero(v.look, v.v, v.ev, dot, mode ~= "" and mode or nil, l[2], flip)
				for _, p in root:GetChildren() do
					(p :: BasePart).CastShadow = false
				end
				board.solid(f, label, root, (l[1] + l[2] / 2) * dot)
			end
		end
		u.pup = Puppet.new(u.rig, v.look, v.v, v.ev, flip, size, build)
		u.art, u.arm = u.pup.art, u.pup.arm
		u.white = Sprite.label(u.pup.torso, { Size = full, ZIndex = 6, Visible = false })
		Sprite.character(u.white, v.look, v.v, v.ev, u.held and "bodyflash" or "flash", flip)
		if u.held then
			u.armWhite = Sprite.label(u.arm, { Size = full, ZIndex = 7, Visible = false })
			Sprite.character(u.armWhite, v.look, v.v, v.ev, "armflash", flip)
			u.armWhite.Parent = nil
		end
		-- a hidden picture still costs time when its fighter moves, so it is taken out
		u.white.Parent = nil
		f.Destroying:Connect(function()
			for _, b in u.badges or {} do
				b:Destroy()
			end
			if u.card then
				u.card:Destroy()
			end
			u.white:Destroy()
			if u.armWhite then
				u.armWhite:Destroy()
			end
		end)
		if not v.boss then
			local w = v.summon and 36 or 50
			local back = UI.frame(f, { "c", -9, w, 8 }, Theme.ink, { ZIndex = 8 })
			back.Position = UDim2.new(0.5, -w / 2, 0, -9)
			u.fill = UI.frame(back, { 1, 1, w - 2, 6 }, v.side == 1 and Theme.good or Theme.hex(0xE0506A))
			u.shield = UI.frame(back, { 1, 1, 0, 3 }, Theme.hex(0xD6EEFF), { ZIndex = 2 })
			u.shield.Size = UDim2.fromOffset(0, 3)
			u.barW = w - 2
		end
		u.icons = UI.frame(f, { "c", 0, 72, 16 }, nil, { ZIndex = 9 })
		u.icons.Position = UDim2.new(0.5, -36, 0, v.boss and -14 or -27)
		units[v.i] = u
		if v.boss then
			boss = u
			bossBox.Visible = true
			comboText.Position, comboSub.Position = UDim2.fromOffset(left, 116), UDim2.fromOffset(left, 142)
			bossName.Text = v.name:upper()
			UI.clear(portrait)
			local window = UI.frame(portrait, { 3, 3, -3, -3 }, Theme.slot, { ClipsDescendants = true })
			local cx, cy = Faces.center(v.look)
			if flip then
				cx = 1 - cx
			end
			local big = Sprite.label(window, { Size = UDim2.fromOffset(96, 96), Position = UDim2.fromOffset(23 - cx * 96, 23 - cy * 96) })
			Sprite.character(big, v.look, v.v, v.ev, nil, flip)
			u.faces = {}
			for _, holder in { u.pup.torso, big } do
				local face = Faces.attach(holder, v.look, v.v, v.ev, flip, 4)
				if face then
					table.insert(u.faces, face)
				end
			end
		end
		if v.dead then
			f.Visible = false
		end
		if type(v.ally) == "string" then
			-- whose hero this is
			local tag = UI.text(f, v.ally, { "c", size - 2, 90, 13 }, { size = 12, align = "c", stroke = 1.5, color = Theme.info, z = 9, trunc = true })
			tag.Position = UDim2.new(0.5, -45, 0, size - 2)
		end
		return u
	end

	local function bars(u: any)
		local k = math.clamp(u.hp / u.max, 0, 1)
		if u.fill then
			u.fill.Size = UDim2.fromOffset(math.ceil(u.barW * k), 6)
			u.shield.Size = UDim2.fromOffset(math.ceil(u.barW * math.clamp(u.sh / u.max, 0, 1)), 3)
		end
		if u == boss and weekly then
			local dealt = math.max(u.max - u.hp, 0)
			local level, into, need = WeekBoss.progress(weekly.total + dealt)
			bossBar(need > 0 and 1 - into / need or 1, (need > 0 and "Level " .. level + 1 or "All levels beaten") .. "   You: " .. UI.short(dealt))
			if weekly.level and level > weekly.level then
				say("LEVEL " .. level .. " BEATEN!", Theme.gold, 1.8)
				Sfx.play("claim")
				fx.flash(Color3.new(1, 1, 1), 0.25)
			end
			weekly.level = level
		elseif u == boss then
			bossBar(k, UI.short(math.max(u.hp, 0)) .. (u.sh > 0 and " +" .. UI.short(u.sh) or ""))
		end
		local c = u.view.uid and cards[u.view.uid]
		if c then
			c.hp(k)
			c.en(u.en / (u.view.ult or 100))
			c.portrait.ImageTransparency = u.dead and 0.65 or 0
		end
	end

	local function statuses(u: any)
		-- badges are made once per fighter and then only shown, hidden and moved
		u.badges = u.badges or {}
		local i, on = 0, {}
		for kind, till in u.status do
			if till <= clock then
				u.status[kind] = nil
			elseif i < 4 then
				local b = u.badges[kind]
				if not b then
					local s = statusIcon[kind]
					b = UI.icon(u.icons, s[1], s[2], { 0, 0, 16, 16 })
					u.badges[kind] = b
				end
				b.Position = UDim2.fromOffset(i * 18, 0)
				b.Parent = u.icons
				on[kind] = true
				i += 1
			end
		end
		for kind, b in u.badges do
			if not on[kind] then
				b.Parent = nil
			end
		end
		u.nextStatus = clock + 0.4
	end

	local function center(u: any): (number, number)
		return u.x + u.px, u.y + u.py - u.size * 0.45
	end
	local function hand(u: any): (number, number)
		local x, y = center(u)
		return x + u.dir * u.size * 0.32, y + u.size * 0.04
	end

	-- the camera ----------------------------------------------------------------------
	--[[ Frames everyone still standing and leans in as the fight gets smaller. On top of that:
		short looks at one fighter (cam.look), little kicks on big hits (cam.punch), and one
		side only once it is over (cam.side). It never shows past the edge of the scene.
		Low effects and reduced motion keep it still. ]]
	local cam = { x = W / 2, y = H / 2, z = 1, vx = 0, vy = 0, vz = 0, kick = 0, kx = 0, roll = 0, rest = 0, px = 0, py = 0, now = 1, shot = nil :: any, side = nil :: number?, ax = W / 2, ay = H / 2, still = false, yaw = 0, vyaw = 0, pitch = 0, vpitch = 0 }
	local CAM_Y = (46 + H - hudH) / 2 -- the middle of what the cards and the top strip leave free
	-- Settles on the goal without overshooting.
	local function glide(now: number, goal: number, v: number, time: number, dt: number): (number, number)
		local w = 2 / time
		local k = w * dt
		local fade = 1 / (1 + k + 0.48 * k * k + 0.235 * k * k * k)
		local off = now - goal
		local temp = (v + w * off) * dt
		return goal + (off + temp) * fade, (v - w * temp) * fade
	end
	local function camInside(x: number, y: number, z: number): (number, number)
		local rim = (z - 1) * 0.25 * H / z -- room for a tilt or a shake at the edge
		return math.clamp(x, W / 2 / z + rim, W - W / 2 / z - rim), math.clamp(y, CAM_Y / z + rim, H - (H - CAM_Y) / z - rim)
	end
	-- Looks at a fighter: push = how much closer, time in real seconds, ease = how fast it gets there.
	function cam.look(u: any, push: number, time: number, ease: number, rank: number, after: any?)
		if cam.shot and cam.shot.rank > rank or rank < 2 and cam.rest > 0 then
			return
		end
		cam.shot = { u = u, push = push, t = time, ease = ease, rank = rank, after = after }
		cam.rest = time + 1.4
	end
	function cam.punch(amount: number, away: number?)
		if cam.kick < amount * 0.5 then
			cam.kick, cam.kx = amount, (away or 0) * amount * W * 0.3
			cam.roll = (away or 0) * math.min(amount * 24, 1.1)
		end
	end
	local function stepCam(real: number)
		if not UI.motion then
			cam.now, cam.px, cam.py = 1, 0, 0
			board.show(0, 0, 1)
			return
		end
		local x1, x2, y1, y2 = math.huge, -math.huge, math.huge, -math.huge
		for _, u in units do
			if not u.dead and (not cam.side or u.view.side == cam.side) then
				local ux, uy = u.x + u.px, u.y + u.py
				x1, x2 = math.min(x1, ux - u.size * 0.7), math.max(x2, ux + u.size * 0.7)
				y1, y2 = math.min(y1, uy - u.size * 1.25), math.max(y2, uy + 12)
			end
		end
		local gx, gy, gz, ease = W / 2, H / 2, 1.05, 0.75
		if x1 < x2 and not cam.still then
			gz = math.clamp(math.min(W / (x2 - x1), (H - hudH - 46) / (y2 - y1)) * 0.94, 1.05, cam.side and 1.42 or 1.3)
			gx, gy = (x1 + x2) / 2, (y1 + y2) / 2
			if not cam.side then
				gx, gy = gx + (cam.ax - gx) * 0.3, gy + (cam.ay - gy) * 0.3
			end
		end
		cam.rest = math.max(cam.rest - real, 0)
		local s = cam.shot
		if s then
			s.t -= real
			if s.t <= 0 then
				cam.shot = s.after and not s.after.dead and { u = s.after, push = s.push * 0.8, t = 0.45, ease = 0.24, rank = s.rank } or nil
			end
			local x, y = center(s.u)
			gx, gy = gx + (x - gx) * 0.8, gy + (y - gy) * 0.8
			gz, ease = math.min(gz * (1 + s.push), 1.55), s.ease
		end
		-- a hand-held breath, so the picture is never quite still
		local t, sway = os.clock(), playing and 1 or 0
		gx, gy = camInside(gx + math.sin(t * 0.55) * W * 0.008 * sway, gy + math.sin(t * 0.8) * H * 0.006 * sway, gz)
		cam.x, cam.vx = glide(cam.x, gx, cam.vx, ease, real)
		cam.y, cam.vy = glide(cam.y, gy, cam.vy, ease, real)
		cam.z, cam.vz = glide(cam.z, gz, cam.vz, ease, real)
		local fade = math.exp(-9 * real)
		cam.kick *= fade
		cam.kx *= fade
		cam.roll *= fade
		local z = math.max(cam.z * (1 + cam.kick), 1)
		cam.now = z
		local shake = fx.shake
		cam.px = math.clamp(W / 2 - (cam.x + cam.kx) * z + (math.random() * 2 - 1) * shake, W - W * z, 0)
		cam.py = math.clamp(CAM_Y - cam.y * z + (math.random() * 2 - 1) * shake * 0.6, H - H * z, 0)
		if solid then
			-- it also goes around whoever it looks at
			local look = cam.shot
			local yaw = look and look.u.dir * (look.rank >= 3 and 9 or 6) or math.sin(t * 0.37) * 2.2
			cam.yaw, cam.vyaw = glide(cam.yaw, yaw, cam.vyaw, look and 0.5 or 1.3, real)
			cam.pitch, cam.vpitch = glide(cam.pitch, look and look.rank >= 3 and -5 or 0, cam.vpitch, 0.7, real)
		end
		board.show(cam.px, cam.py, z, cam.roll, cam.yaw, cam.pitch)
		fx.view = { 6 - cam.px / z, (W - cam.px) / z - 6, (52 - cam.py) / z }
		-- what is far away moves less
		scene.pan((cam.x - W / 2) * 0.12)
	end

	-- moods: bosses react to the fight -----------------------------------------------
	-- Holds an expression for a while; a stronger feeling is not replaced by a weaker one.
	local function feel(u: any, mood: string, time: number, strength: number)
		if u.faces and (anim > (u.moodTill or 0) or strength >= (u.moodPower or 0)) then
			u.mood, u.moodTill, u.moodPower = mood, anim + time, strength
		end
	end
	local function resting(u: any): string
		if u.status.stun then
			return "dizzy"
		elseif u.status.freeze then
			return "shock"
		elseif u.charge then
			return "rage"
		end
		local k = weekly and 1 - clock / WeekBoss.SECONDS or u.hp / u.max
		return k > 0.75 and "smug" or k > 0.45 and "angry" or k > 0.18 and "focus" or "panic"
	end

	-- team strip at the bottom
	local function buildCards(views: { any })
		cards = {}
		local old = hud:FindFirstChild("Team")
		if old then
			old:Destroy()
		end
		local strip = UI.frame(hud, { 0, H - hudH, W, hudH }, Theme.ink, { Name = "Team", BackgroundTransparency = 0.12 })
		UI.frame(strip, { 0, 0, 0, 3 }, Theme.trim)
		local team = {}
		for _, v in views do
			if v.uid then
				table.insert(team, v)
			end
		end
		local cw = math.min((W - 16) / 5, 190)
		for i, v in team do
			local box = UI.panel(strip, { math.floor(W / 2 - #team * cw / 2 + (i - 1) * cw + 3), 8, cw - 6, hudH - 13 }, { color = Rarity.get(v.rarity).dark:Lerp(Theme.panel, 0.5), notch = 2, flat = true })
			local art = Sprite.label(box, {})
			UI.at(art, { 3, "c", 44, 44 })
			Sprite.character(art, v.look, v.v, v.ev)
			UI.text(box, v.name, { 50, 4, -4, 14 }, { size = math.clamp((cw - 64) / #v.name * 2, 11, 14), font = "bold" }).TextTruncate = Enum.TextTruncate.SplitWord
			cards[v.uid] = { portrait = art, box = box, hp = UI.bar(box, { 50, 20, -7, 11 }, Theme.good, 1), en = UI.bar(box, { 50, 33, -7, 9 }, Theme.hex(0x4FA4F7), 0) }
		end
	end
	-- timing tricks ---------------------------------------------------------------------
	local stopT, stopRest, slowT = 0, 0, 0 -- hit-stop and slow motion, in real seconds
	local function hitStop(time: number)
		if UI.motion and stopRest <= 0 then
			stopT, stopRest = time / math.sqrt(speed), 0.28
		end
	end
	local cues: { any } = {} -- things to do at a moment of the battle clock
	local function cue(t: number, fn: () -> ())
		if t <= clock then
			fn()
		else
			table.insert(cues, { t = t, fn = fn })
		end
	end
	local function act(u: any, keys: any, target: any?)
		u.act = { keys = keys, t0 = anim, target = target }
	end

	-- hits in a row by your team
	local combo = { n = 0, till = 0, pop = 0 }
	local function countHit()
		combo.n = clock < combo.till and combo.n + 1 or 1
		combo.till, combo.pop = clock + 1.3, 1
		if combo.n >= 5 then
			comboText.Text = tostring(combo.n)
			comboText.TextColor3 = combo.n >= 60 and hex(0xFF6B8A) or combo.n >= 30 and hex(0xF0833A) or combo.n >= 15 and Theme.gold or Theme.text
			comboSub.Visible = true
			if combo.n % 10 == 0 then
				Sfx.play("combo", math.min(0.8 + combo.n / 60, 2))
				combo.pop = combo.n % 50 == 0 and 2.2 or 1.6
				UI.burst(hud, left + 30, 70, comboText.TextColor3, combo.n % 50 == 0 and 16 or 7, 170)
			end
		end
	end

	-- ultimates: a card with the hero slides in behind the fighters. The fight never waits for it.
	local cineW, cineH = math.floor(W * 0.46), math.floor(math.clamp(H * 0.14, 50, 84))
	local cine = UI.frame(world, { 0, 0, cineW, cineH }, Theme.gold, { ZIndex = 4, Visible = false })
	local cineDark = UI.frame(cine, { 0, 4, 0, cineH - 8 }, Theme.ink, { ClipsDescendants = true })
	local streaks = {}
	for i = 1, 6 do
		streaks[i] = { f = UI.frame(cineDark, { 0, 0, math.random(50, 130), 3 }, Theme.gold, { BackgroundTransparency = 0.45 }), x = math.random(), y = (i - 0.5) / 6, v = math.random(9, 20) / 10 }
	end
	local cutName = UI.text(cine, "", { 0, 0, 10, 20 }, { font = "title", size = 14, stroke = 2, z = 6 })
	local cutWho = UI.text(cine, "", { 0, 0, 10, 18 }, { size = 15, font = "bold", stroke = 1.5, z = 6 })
	local cut: any = nil
	local function closeCut()
		if cut then
			cut.hero.Parent = nil
			if cut.mate then
				cut.mate.Parent = nil
			end
			cut = nil
		end
		cine.Visible = false
	end
	-- drawn once per fighter, so a later ultimate costs nothing
	local function cardOf(u: any, size: number)
		if not u.card then
			u.card = Sprite.label(cine, { Name = "Hero", Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 1), ZIndex = 5 })
			Sprite.character(u.card, u.view.look, u.view.v, u.view.ev, nil, u.dir < 0)
			if u.faces then
				u.cardFace = Faces.attach(u.card, u.view.look, u.view.v, u.view.ev, u.dir < 0, 4)
			end
		end
	end
	-- mate: the other half of a pair, shown beside the first
	local function cutIn(u: any, title: string, sub: string, color: Color3, mood: string, mate: any?)
		if UI.low or cut and cut.t < 0.4 then
			return
		end
		closeCut()
		local dir = u.dir
		local size = H >= 470 and 96 or 72
		cardOf(u, size)
		if u.cardFace then
			u.cardFace.set(mood)
		end
		u.card.Parent = cine
		local edge = size * 0.5 + 8
		u.card.Position = UDim2.fromOffset(dir > 0 and edge or cineW - edge, cineH - 4)
		local extra = 0
		if mate then
			cardOf(mate, size)
			extra = math.floor(size * 0.62)
			mate.card.Parent = cine
			mate.card.Position = UDim2.fromOffset(dir > 0 and edge + extra or cineW - edge - extra, cineH - 4)
		end
		cine.BackgroundColor3 = color
		cineDark.BackgroundColor3 = color:Lerp(Theme.ink, 0.7)
		for _, s in streaks do
			s.f.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.3)
		end
		local room = cineW - size - 30 - extra
		local align = dir > 0 and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right
		local x = dir > 0 and size + 18 + extra or 12
		cutName.Text, cutWho.Text = title:upper(), sub
		cutName.TextSize = math.floor(math.clamp(room / math.max(#title, 1), 8, 16))
		cutName.TextXAlignment, cutWho.TextXAlignment = align, align
		cutName.Size, cutWho.Size = UDim2.fromOffset(room, 20), UDim2.fromOffset(room, 18)
		cutName.Position, cutWho.Position = UDim2.fromOffset(x, cineH / 2 - 21), UDim2.fromOffset(x, cineH / 2 + 1)
		cut = { t = 0, time = 1.2 / (1 + (speed - 1) * 0.3), dir = dir, hero = u.card, mate = mate and mate.card }
		Sfx.play("ult")
	end
	local function stepCut(real: number)
		cut.t += real
		local t, time, dir = cut.t, cut.time, cut.dir
		if t >= time then
			closeCut()
			return
		end
		local enter = 1 - (1 - math.clamp(t / 0.14, 0, 1)) ^ 3
		local leave = math.clamp((t - time + 0.14) / 0.14, 0, 1) ^ 2
		if not UI.motion then
			enter, leave = 1, 0
		end
		local out = (1 - enter + leave) * (cineW + 20)
		-- it lives behind the fighters but sticks to the edge of the screen, wherever the camera is
		local z = cam.now
		cine.Position = UDim2.fromOffset(math.floor(dir > 0 and -cam.px / z - out or (W - cam.px) / z - cineW + out), math.floor(math.max(scene.floorY - cineH - 4, (60 - cam.py) / z)))
		cine.Visible = true
		if UI.motion then
			for _, s in streaks do
				s.x = (s.x + real * s.v * dir) % 1.3
				s.f.Position = UDim2.new(s.x - 0.25, 0, s.y, 0)
			end
		end
	end

	-- impact frames: the world is replaced by a few flat drawings of the final blow --------
	local shock = UI.frame(stage, { 0, 0, 0, 0 }, Theme.ink, { ZIndex = 16, Visible = false, ClipsDescendants = true })
	local shot: any = nil
	-- background, drawing, seconds, size, tilt. Only three, so it never strobes.
	local SHOTS = {
		{ hex(0x4B2A8C), Color3.new(1, 1, 1), 0.13, 0.95, -5 },
		{ Color3.new(1, 1, 1), Theme.ink, 0.13, 1.2, 4 },
		{ hex(0xD8344E), Theme.ink, 0.2, 1.45, -3 },
	}
	local function impactFrames(u: any)
		if not UI.motion or UI.low then
			return
		end
		UI.clear(shock)
		local cx, cy = W * 0.5, H * 0.5
		local rays, cracks, art = {}, {}, {}
		for i = 1, 30 do
			rays[i] = { f = UI.frame(shock, { 0, 0, 1, 1 }, Theme.text, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2 }), a = i / 30 * math.pi * 2 }
		end
		for i, mode in { "flash", "silhouette" } do
			art[i] = Sprite.label(shock, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), ZIndex = 4 })
			Sprite.character(art[i], u.view.look, u.view.v, u.view.ev, mode, u.dir < 0)
		end
		-- a jagged cut straight through the middle
		local px, py = -20, H * 0.82
		for i = 1, 8 do
			local nx, ny = W * i / 8 + 10, H * (0.82 - 0.64 * i / 8) + (i % 2 == 0 and 26 or -26)
			local f = UI.frame(shock, { 0, 0, 1, 1 }, Theme.text, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 6, Rotation = math.deg(math.atan2(ny - py, nx - px)) })
			f.Position = UDim2.fromOffset((px + nx) / 2, (py + ny) / 2)
			cracks[i] = { f = f, len = math.sqrt((nx - px) ^ 2 + (ny - py) ^ 2) + 6 }
			px, py = nx, ny
		end
		shot = { t = 0, i = 0, rays = rays, cracks = cracks, art = art, cx = cx, cy = cy }
		shock.Visible = true
		Sfx.play("ko")
		Sfx.play("boom", 0.6, 1.6)
	end
	local function stepShot(real: number)
		shot.t -= real
		if shot.t > 0 then
			return
		end
		shot.i += 1
		local s = SHOTS[shot.i]
		if not s then
			shot = nil
			shock.Visible = false
			UI.clear(shock)
			fx.flash(Color3.new(1, 1, 1), 0.5)
			fx.shake = 16
			return
		end
		shot.t = s[3]
		shock.BackgroundColor3 = s[1]
		local size = math.floor(H * 0.62 * s[4])
		for i, a in shot.art do
			a.Visible = (i == 1) == (shot.i == 1)
			a.Size, a.Rotation = UDim2.fromOffset(size, size), s[5]
		end
		local reach = math.sqrt(W * W + H * H) / 2
		for i, r in shot.rays do
			local from = size * (0.5 + math.random() * 0.35)
			local a = r.a + (math.random() - 0.5) * 0.16
			local len = math.max(reach - from, 10) * 1.15
			r.f.BackgroundColor3 = s[2]
			r.f.Rotation = math.deg(a)
			r.f.Size = UDim2.fromOffset(len, math.random(3, 7 + shot.i * 6))
			r.f.Position = UDim2.fromOffset(shot.cx + math.cos(a) * (from + len / 2), shot.cy + math.sin(a) * (from + len / 2))
		end
		for _, c in shot.cracks do
			c.f.Visible = shot.i > 1
			c.f.BackgroundColor3 = shot.i == 2 and hex(0xD8344E) or Color3.new(1, 1, 1)
			c.f.Size = UDim2.fromOffset(c.len, shot.i == 2 and 8 or 18)
		end
		Sfx.play(shot.i == 3 and "crit" or "slash", 0.6, 1.4)
	end

	-- where everyone walks -----------------------------------------------------------------
	--[[ The whole fight is known in advance, so every fighter gets its exact route:
		{ time, x, y, dash? } and glides along it at a steady pace. ]]
	local paths: { [number]: { { any } } } = {}
	local pathClock, march = 0, false
	local function buildPaths(room: any)
		paths = {}
		for _, v in room.views do
			paths[v.i] = { { 0, sx(v.x), sy(v.y) } }
		end
		for _, e in room.events do
			local t = e[1]
			if e[2] == "sum" then
				paths[e[3].i] = { { t, sx(e[3].x), sy(e[3].y) } }
			elseif e[2] == "mv" and paths[e[3]] then
				local path = paths[e[3]]
				local last = path[#path]
				local x, y = sx(e[4]), sy(e[5])
				local from, to = t, t
				if e[6] == 2 then
					from = t - 0.14 -- a leap lands with its blow
				elseif e[6] then
					to = t + 0.14
				elseif t - last[1] > 0.45 then
					from = t - 0.1 -- it stood still until now
				else
					from = last[1]
				end
				if to <= last[1] then
					last[2], last[3] = x, y
				else
					if from > last[1] then
						table.insert(path, { from, last[2], last[3] })
					end
					table.insert(path, { to, x, y, e[6] })
				end
			end
		end
	end
	local function place(u: any, dt: number)
		local path = paths[u.view.i]
		if not path then
			return
		end
		while path[u.leg + 1] and path[u.leg + 1][1] <= pathClock do
			u.leg += 1
		end
		local a, b = path[u.leg], path[u.leg + 1]
		u.x, u.y, u.walking, u.arc = a[2], a[3], false, 0
		if b and pathClock > a[1] then
			local k = (pathClock - a[1]) / (b[1] - a[1])
			u.x, u.y = a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
			u.walking = not b[4] and math.abs(b[2] - a[2]) + math.abs(b[3] - a[3]) > 2
			if b[4] then
				u.fromX, u.fromY = a[2], a[3]
				u.arc = b[4] == 2 and math.sin(k * math.pi) or 0
			end
		end
		if u.lead then -- running in at the start
			if march then
				u.lead += dt * u.leadV
			end
			if u.lead >= 0 then
				u.lead = nil
			else
				u.x += u.lead
				u.walking = true
			end
		elseif u.exit then
			u.exit += dt * u.exitV
			u.x += u.exit
			u.walking = true
		end
	end

	-- events -----------------------------------------------------------------------
	local events: { any } = {}
	local nextEvent, peekEvent, endTime = 1, 1, 0
	local LEAD = 0.8 -- how far ahead attacks are prepared
	local wins = false
	local CLOSE = { slash = true, slam = true, ball = true } :: { [string]: boolean }
	local SHOT = { bolt = "zap", spark = "zap", laser = "zap", flame = "swing", water = "splash", note = "claim", coin = "coin", arrow = "swing" } :: { [string]: string }

	-- Runs shortly before an event: starts the wind-up and lets go of shots, so blows and
	-- projectiles arrive exactly when the damage does.
	local function foresee(e: any, index: number)
		if e[2] == "atk" then
			local u, t = units[e[3]], units[e[4]]
			if not u or not t then
				return
			end
			local style, melee = e[5], u.view.melee
			local strong = false
			local i = index + 1
			while events[i] and events[i][1] <= e[1] + 0.001 do
				local h = events[i]
				if h[2] == "hit" and h[3] == e[3] and h[6] % 2 == 1 then
					strong = true
					break
				end
				i += 1
			end
			e.class = Moves.classOf(style, melee, u.held)
			local versions = Moves.list[e.class]
			u.combo = u.combo % (#versions - 1) + 1
			e.move = strong and 3 or u.combo == 3 and 4 or u.combo
			if melee then
				-- kicks up dust when it sets off
				cue(e[1] - 0.07, function()
					if not u.dead then
						fx.film("dust", strong and 12 or 9, u.x + u.px, u.y + u.py + 2, hex(0xB9AE9C), { z = 9 })
					end
				end)
			end
			local flight = melee and 0 or Effects.flight(style)
			table.insert(u.queue, { keys = Moves.list[e.class][e.move], t0 = e[1] - flight, target = t, strong = strong })
			if not melee then
				cue(e[1] - flight, function()
					if u.dead then
						return
					end
					local ax, ay = hand(u)
					local bx, by = center(t)
					local item = Moves.throwsItem(style, u.held) and { u.view.look, u.view.v } or nil
					if item then
						u.empty = clock + flight + 0.12
					end
					fx.shoot(style, ax, ay, bx, by, item, strong)
					Sfx.play(SHOT[style] or "swing", 1.2, 0.8)
				end)
			end
		elseif e[2] == "cast" then
			local u = units[e[3]]
			if not u then
				return
			end
			local ult, vfx = e[4] == 3, e[6]
			e.ready = true
			local target: any = nil
			for _, id in e[7] do
				local t = units[id]
				if t and t.view.side ~= u.view.side then
					target = target or t
				end
			end
			local class = "cast"
			if CLOSE[vfx] and u.view.melee and target then
				class = u.held == nil and "pounce" or u.held == "none" and "punch" or u.held == "bow" and "bow" or vfx == "slam" and "heavy" or "swing"
			elseif vfx == "note" then
				class = "play"
			end
			table.insert(u.queue, { keys = Moves.list[class][3], t0 = e[1], target = target, strong = true })
			if ult then
				cue(e[1] - 0.36, function()
					if not u.dead then
						local gx, gy = center(u)
						fx.gather(gx, gy, u.size * 1.5, Rarity.get(u.view.rarity).color, 16, 0.34)
						cutIn(u, e[5], u.view.name, u.view.side == 1 and Rarity.get(u.view.rarity).color or Theme.bad, "roar")
					end
				end)
			end
			local shown = 0
			for _, id in e[7] do
				local t = units[id]
				if t and shown < 5 then
					shown += 1
					local tx, ty = center(t)
					fx.omen(vfx, tx, ty, e[1] - clock, ult)
				end
			end
		end
	end

	-- a hero pair leaps in from both sides at once
	local function foreseeDuo(e: any)
		local a, b, duo = units[e[3]], units[e[4]], Duos.byId[e[5]]
		if not a or not b then
			return
		end
		e.ready = true
		local target: any = nil
		for _, id in e[6] do
			local t = units[id]
			if t and t.view.side ~= a.view.side then
				target = target or t
			end
		end
		for _, u in { a, b } do
			table.insert(u.queue, { keys = Moves.list.pounce[u == a and 3 or 1], t0 = e[1], target = target, strong = true })
			cue(e[1] - 0.3, function()
				if not u.dead then
					fx.film("dust", 12, u.x + u.px, u.y + u.py + 2, hex(0xB9AE9C), { z = 9 })
				end
			end)
		end
		cue(e[1] - 0.45, function()
			if not a.dead and not b.dead then
				local color = hex(duo.color)
				cutIn(a, duo.name, "\"" .. duo.shout .. "\"", color, "roar", b)
				for _, u in { a, b } do
					fx.film("aura", 14, u.x + u.px, u.y + u.py, color, { life = 0.5 })
				end
			end
		end)
	end

	local function prepare(e: any, index: number)
		if e[2] == "duo" then
			foreseeDuo(e)
		else
			foresee(e, index)
		end
	end

	local handlers: { [string]: (e: any) -> () } = {}
	function handlers.duo(e)
		local a, b, duo = units[e[3]], units[e[4]], Duos.byId[e[5]]
		if not a or not b then
			return
		end
		if not e.ready then
			foreseeDuo(e)
		end
		local color = hex(duo.color)
		feel(a, "roar", 1, 2)
		feel(b, "roar", 1, 2)
		fx.flash(color, 0.25)
		fx.shake = math.max(fx.shake, 10)
		cam.look(a, 0.12, 0.35, 0.16, 1, units[e[6][1]])
		cam.punch(0.05)
		-- a bond of light between the two
		local ax, ay = center(a)
		local bx, by = center(b)
		fx.line((ax + bx) / 2, (ay + by) / 2, math.atan2(by - ay, bx - ax), math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2), 7, color, 0.4, "thin", 0, 0, 8)
		local shown = 0
		for _, id in e[6] do
			local t = units[id]
			if t and shown < 6 then
				shown += 1
				local first = shown == 1
				local tx, ty = center(t)
				fx.after((shown - 1) * 0.05, function()
					fx.play(duo.vfx, tx, ty, t.view.side ~= a.view.side, ax, ay)
				end)
				if t.view.side ~= a.view.side then
					fx.after(0.12 + (shown - 1) * 0.05, function()
						fx.film("cut1", 20, tx, ty, color, { dir = a.dir })
						fx.film("crit", 20, tx, ty, Color3.new(1, 1, 1), { dir = -a.dir })
						if first then
							hitStop(0.07)
							Sfx.play("boom", 1.1)
						end
					end)
				end
			end
		end
		Sfx.play("ult")
	end
	function handlers.mv(e)
		local u = units[e[3]]
		if u then
			-- walking follows the route; a leap leaves a trail
			if e[6] == 2 then
				local x, y = u.fromX or u.x, u.fromY or u.y
				local dx, dy = sx(e[4]) - x, sy(e[5]) - y
				local len = math.sqrt(dx * dx + dy * dy)
				fx.play("smoke", x, y - 6)
				for i = -1, 1 do
					fx.line(x + dx / 2, y + dy / 2 - u.size * 0.4 + i * 14, math.atan2(dy, dx), len, i == 0 and 9 or 4, i == 0 and Color3.new(1, 1, 1) or hex(0x9FC4FF), 0.26, "thin", 0, 0, 8)
				end
				Sfx.play("lunge")
			end
		end
	end
	function handlers.en(e)
		local u = units[e[3]]
		if u then
			u.en = e[4]
			bars(u)
		end
	end
	function handlers.atk(e)
		local u, t = units[e[3]], units[e[4]]
		if not u or not t then
			return
		end
		if not e.class then
			foresee(e, nextEvent - 1) -- a helper that has only just appeared
		end
		local bx, by = center(t)
		fx.attack(e[5], e.class, bx - u.dir * t.size * 0.12, by, u.dir, e.move)
		feel(u, "roar", 0.3, 1)
	end
	function handlers.hit(e)
		local u, from = units[e[4]], units[e[3]]
		if not u then
			return
		end
		local flags = e[6]
		local crit, magic, dot = flags % 2 == 1, math.floor(flags / 2) % 2 == 1, math.floor(flags / 4) % 2 == 1
		u.hp, u.sh = e[7], e[8]
		bars(u)
		-- several hits at the same instant land one after another
		local wait = 0
		if not dot then
			if u.lastHit == e[1] then
				u.stack += 1
			else
				u.lastHit, u.stack = e[1], 0
			end
			wait = math.min(u.stack, 8) * 0.06
		end
		local heavy = e[5] > u.max * 0.12
		fx.after(wait, function()
			local x, y = center(u)
			if not dot then
				if not u.view.boss or anim > (u.flashAt or 0) then -- a boss is hit all the time, so it only blinks now and then
					u.flash, u.flashAt = 0.07, anim + 0.5
				end
				local away = from and (u.x >= from.x and 1 or -1) or -u.dir
				local push = (crit and 330 or heavy and 240 or 120) * (u.view.boss and 0.35 or 1)
				u.kv += away * push
				u.sv += (crit or heavy) and 5 or 2.4
				u.bv += away * u.dir * (crit and 640 or heavy and 430 or 190) * (u.view.boss and 0.35 or 1) -- the torso snaps back
				u.fling = crit and 1.4 or heavy and 1.15 or 1
				Sfx.play(crit and "crit" or "hit")
				if crit then
					fx.shake = math.max(fx.shake, 5)
					cam.punch(heavy and 0.04 or 0.022, away)
					fx.film("crit", 18, x, y, Theme.gold, { dir = away })
					fx.glow(x, y, 74, Theme.gold, 0.28)
					fx.rays(x, y, heavy and 96 or 62, Theme.gold, heavy and 9 or 6)
					hitStop(0.055)
				else
					fx.spray(x, y, 4, { magic and hex(0x9FC4FF) or hex(0xFFE0B0), Color3.new(1, 1, 1) }, 170, 420, 0.3, 2, away > 0 and -0.4 or math.pi + 0.4, 1.4)
				end
				cam.ax, cam.ay = cam.ax + (x - cam.ax) * 0.18, cam.ay + (y - cam.ay) * 0.18
				if u.view.side == 2 then
					countHit()
				end
				if crit or heavy then
					feel(u, "hurt", 0.4, 2)
				end
			end
			local color = dot and hex(0xD6A0FF) or crit and Theme.gold or magic and hex(0x9FC4FF) or u.view.side == 1 and hex(0xFF9AA8) or Theme.text
			fx.text(x, y - u.size * 0.45, crit and UI.short(e[5]) .. "!" or UI.short(e[5]), color, crit and 18 or dot and 9 or heavy and 14 or 11, e[4] .. "n", e[5])
		end)
	end
	function handlers.miss(e)
		local u, from = units[e[4]], units[e[3]]
		if u then
			local x, y = center(u)
			if not fx.reading(e[4] .. "n") then
				fx.text(x, y - u.size * 0.45, "MISS", Theme.muted, 9, e[4] .. "n")
			end
			u.kv += (from and (u.x >= from.x and 1 or -1) or -u.dir) * 230 -- a quick hop aside
			u.hop = 1
			u.bv -= 420
			feel(u, "laugh", 0.7, 2)
		end
	end
	function handlers.heal(e)
		local u = units[e[3]]
		if u then
			u.hp = e[5]
			bars(u)
			local x, y = center(u)
			fx.text(x, y - u.size * 0.45, "+" .. UI.short(e[4]), Theme.good, 11, e[3] .. "h", e[4])
			if e[4] > u.max * 0.04 then
				fx.play("heal", x, y)
				Sfx.play("heal")
			end
		end
	end
	function handlers.sh(e)
		local u = units[e[3]]
		if u then
			if e[4] > u.sh then
				local x, y = center(u)
				fx.stamp("shield", x, y, 50, hex(0x7FC4FF), { life = 0.35 })
				Sfx.play("shield")
			elseif u.sh > 0 and e[4] <= 0 then
				local x, y = center(u)
				fx.spray(x, y, 9, { hex(0x7FC4FF), Color3.new(1, 1, 1) }, 200, 480, 0.4, 2)
				Sfx.play("shatter", 1.3, 0.7)
			end
			u.sh = e[4]
			bars(u)
		end
	end
	function handlers.st(e)
		local u, kind = units[e[3]], e[4]
		if not u then
			return
		end
		if kind == "cleanse" then
			for k in u.status do
				if not k:find("up$") and k ~= "guard" and k ~= "hot" and k ~= "thorns" then
					u.status[k] = nil
				end
			end
			statuses(u)
		elseif statusIcon[kind] then
			if HARD[kind] and not u.status[kind] then
				local x, y = center(u)
				fx.text(x, y - u.size * 0.55, Ability.Ops[kind].name:upper(), hex(statusIcon[kind][2]), 9)
				if kind == "freeze" then
					fx.play("ice", x, y)
				end
			end
			u.status[kind] = math.max(u.status[kind] or 0, clock + math.max(e[6], 0.5))
			statuses(u)
		end
	end
	function handlers.die(e)
		local u = units[e[3]]
		if not u then
			return
		end
		u.dead, u.hp = true, 0
		u.status, u.queue, u.act = {}, {}, nil
		u.fall, u.fallTime, u.landed = 0, u.view.boss and 1.25 or 0.78, false
		statuses(u)
		bars(u)
		local x, y = center(u)
		fx.impact(x, y, Theme.text, u.size * 0.4, 8)
		fx.glow(x, y, u.size * 1.3, u.colors[1], 0.5)
		fx.rays(x, y, u.size * 1.4, u.colors[1], 8)
		Sfx.play("die", u.view.boss and 0.6 or 1)
		if u.faces then
			for _, face in u.faces do
				face.set("dead")
			end
		elseif u.view.side == 1 and boss and not boss.dead then
			local bx, by = center(boss)
			feel(boss, "laugh", 1.5, 3)
			fx.text(bx, by - boss.size * 0.6, "HA HA!", hex(0xFFB38A), 12)
		end
		if u.view.side == 2 then
			local left_ = 0
			for _, o in units do
				left_ += o.view.side == 2 and not o.dead and 1 or 0
			end
			if left_ == 0 and wins then
				-- the last one falls in slow motion
				slowT = UI.motion and (u.view.boss and 1.5 or 0.7) or 0
				fx.flash(Color3.new(1, 1, 1), 0.35)
				fx.shake = 8
				cam.look(u, u.view.boss and 0.3 or 0.26, u.view.boss and 1.9 or 0.85, 0.16, 4)
				if u.view.boss then
					impactFrames(u)
				else
					Sfx.play("ko")
				end
			end
		end
	end
	function handlers.up(e)
		local u = units[e[3]]
		if u then
			u.dead, u.fall, u.hp = false, nil, e[4]
			u.f.Visible, u.rig.Visible = true, true
			bars(u)
			local x, y = center(u)
			fx.play("heal", x, y, true)
			fx.text(x, y - 30, "REVIVED", Theme.good, 10)
			act(u, Moves.cheer)
		end
	end
	function handlers.sum(e)
		local u = addUnit(e[3])
		bars(u)
		local x, y = center(u)
		fx.play("portal", x, y)
		u.sq = -0.5
	end
	function handlers.cast(e)
		local u = units[e[3]]
		if not u then
			return
		end
		if not e.ready then
			foresee(e, nextEvent - 1)
		end
		local slot, name, vfx, targets = e[4], e[5], e[6], e[7]
		local ult = slot == 3
		local x, y = center(u)
		-- an ultimate has its card; of the other skills one name per side is enough at a time
		local tag = "skill" .. u.view.side
		if (not ult or UI.low) and not fx.reading(tag) then
			fx.text(x, y - u.size * 0.75, name, ult and Theme.gold or u.view.side == 1 and hex(0x9FF0FF) or hex(0xFFB38A), ult and 13 or 9, tag)
		end
		if ult then
			tint.BackgroundColor3 = Rarity.get(u.view.rarity).color
			tint.BackgroundTransparency = UI.low and 1 or 0.82
			fx.film("circle", 27, u.x + u.px, u.y + u.py, Rarity.get(u.view.rarity).color, { life = 0.65 })
			fx.film("aura", 15, u.x + u.px, u.y + u.py, Rarity.get(u.view.rarity).color, { life = 0.6 })
			fx.flash(Rarity.get(u.view.rarity).color, 0.25)
			if solid then
				board.wave(u.x + u.px, u.y + u.py, Rarity.get(u.view.rarity).color, 230, 0.9)
			end
			fx.shake = math.max(fx.shake, 9)
			fx.after(0.12, cam.punch, 0.045, u.dir)
			if u.view.side == 1 or u.view.boss or duel then
				cam.look(u, 0.16, 0.42, 0.17, 1, units[targets[1]])
			end
		else
			Sfx.play("magic")
		end
		feel(u, "roar", ult and 1 or 0.6, 2)
		local shown = 0
		local hx, hy = hand(u)
		for _, id in targets do
			local t = units[id]
			if t and shown < (not fx.calm and 5 or ult and 3 or 2) then
				shown += 1
				local tx, ty = center(t)
				fx.after((shown - 1) * 0.05, function()
					fx.play(vfx, tx, ty, ult, hx, hy)
				end)
			end
		end
	end
	function handlers.warn(e)
		local u = units[e[3]]
		if u then
			say("! " .. e[5]:upper() .. " !", Theme.bad, e[4])
			cam.look(u, 0.14, math.min(e[4] / speed, 1.6), 0.5, 2) -- creeps closer while it charges
			u.charge = clock + e[4]
			local x, y = center(u)
			fx.ring(x, y, 170, Theme.bad, e[4], true)
			fx.stamp("eye", x, y - u.size * 0.75, 44, Theme.bad, { life = math.max(e[4], 0.4) })
			feel(u, "rage", e[4], 3)
			Sfx.play("warn")
		end
	end
	function handlers.phase(e)
		local u = units[e[3]]
		if u then
			closeCut()
			cutIn(u, e[4], u.view.name .. " is furious", Theme.bad, "rage")
			say(e[4]:upper(), Theme.gold, 1.6)
			fx.shake = 11
			cam.look(u, 0.24, 1, 0.18, 3)
			u.angry = true
			feel(u, "rage", 2.2, 4)
			local x, y = center(u)
			fx.ring(x, y, 220, Theme.bad, 0.6)
			fx.quake(x, u.y, 120, hex(0xA08A6C))
			Sfx.play("thunder")
		end
	end

	-- frame loop ----------------------------------------------------------------------
	local finished: (() -> ())? = nil
	local pose = table.create(8, 0)
	local REST = table.create(8, 0)

	-- The pose a fighter is in now, and who it reaches for.
	local function poseOf(u: any): (any, any, any, number?, boolean?)
		local a = u.act
		if a then
			if Moves.sample(a.keys, anim - a.t0, pose) then
				return pose, a.target, a.keys, anim - a.t0, a.strong
			end
			u.act = nil
		end
		local q = u.queue
		while q[2] and clock - q[2].t0 >= q[2].keys[1][1] do
			table.remove(q, 1)
		end
		local m = q[1]
		if m and clock - m.t0 >= m.keys[1][1] then
			if Moves.sample(m.keys, clock - m.t0, pose) then
				return pose, m.target, m.keys, clock - m.t0, m.strong
			end
			table.remove(q, 1)
		end
		return nil, nil
	end

	-- A pale copy that stays behind for a moment where somebody dashes past.
	local echoes: { any } = {}
	local function echo(u: any, thin: number)
		if UI.low or not UI.motion or fx.calm then
			return
		end
		local e, key = nil :: any, u.view.look .. u.dir .. u.size
		for _, o in echoes do
			if not o.t and (not e or o.key == key) then
				e = o
			end
		end
		if not e then
			if #echoes >= 9 then
				return
			end
			-- a group fades as one picture, so no lines show between its pieces
			local group = UI.new("CanvasGroup", field, { BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false })
			e = { f = group, art = Sprite.label(group, { Size = UDim2.fromScale(1, 1) }) }
			table.insert(echoes, e)
		end
		local f, art = e.f, e.art
		if e.key ~= key then
			e.key = key
			Sprite.character(art, u.view.look, nil, 0, "flash", u.dir < 0)
		end
		local tint = u.view.side == 1 and Rarity.get(u.view.rarity).color:Lerp(Color3.new(1, 1, 1), 0.35) or hex(0xFF9A8A)
		local dots = art:FindFirstChild("px")
		for _, d in dots and dots:GetChildren() or {} do
			(d :: Frame).BackgroundColor3 = tint
		end
		art.ImageColor3 = tint
		e.t, e.thin = 0.2, thin
		f.GroupTransparency = thin
		f.Size = u.rig.Size
		f.Position = u.f.Position + u.rig.Position
		f.Rotation = u.rig.Rotation
		f.ZIndex = 9
		f.Visible = true
	end
	local function stepEchoes(dt: number)
		for _, e in echoes do
			if e.t then
				e.t -= dt
				if e.t <= 0 then
					e.t = nil
					e.f.Visible = false
				elseif e.t < 0.09 and e.f.GroupTransparency < e.thin + 0.05 then
					e.f.GroupTransparency = e.thin + (1 - e.thin) * 0.55
				end
			end
		end
	end

	local function stepUnit(u: any, dt: number)
		local size, dir = u.size, u.dir
		local ease = 1 - math.exp(-dt * 9)
		u.gy = math.clamp(u.y + u.gy, yTop - 6, yBottom + 6) - u.y
		u.px += (u.gx - u.px) * ease
		u.py += (u.gy - u.py) * ease
		place(u, dt)
		local moving = u.walking
		-- recoil and squash are springs
		u.kv += (-u.kx * 260 - u.kv * 22) * dt
		u.kx = math.clamp(u.kx + u.kv * dt, -44, 44)
		u.sv += (-u.sq * 420 - u.sv * 20) * dt
		u.sv = math.clamp(u.sv, -5, 5)
		u.sq = math.clamp(u.sq + u.sv * dt, -0.5, u.view.boss and 0.1 or 0.22)

		-- how fast it is going, forward and at all
		local pup = u.pup
		local wx, wy = u.x + u.px, u.y + u.py
		if dt > 0.0005 then
			local vx, vy = (wx - (u.wasX or wx)) / dt, (wy - (u.wasY or wy)) / dt
			u.go = (u.go or 0) + (vx * dir - (u.go or 0)) * math.min(dt * 14, 1)
			u.pace = (u.pace or 0) + (math.sqrt(vx * vx + vy * vy) - (u.pace or 0)) * math.min(dt * 14, 1)
		end
		u.wasX, u.wasY = wx, wy
		local ahead = u.go >= -8 and 1 or -1

		local ox, oy, turn, squash = u.kx, 0, 0, u.sq
		local lift = (u.arc or 0) * size * 0.45
		local p, target, keys, when, strong = nil, nil, nil, nil, nil
		if not u.dead then
			p, target, keys, when, strong = poseOf(u)
		end
		local held = u.status.freeze or u.status.stun
		local lean, wind, bend = 0, 0, 0 -- where the body, the cape and the hip want to be
		local run, kick, spread, tuck, dip = 0, 0, 0, 0, 0
		local tired = not u.dead and not u.view.boss and u.hp < u.max * 0.28
		local reach = 0
		if p then
			if target and p[6] ~= 0 then
				local dx, dy = target.x + target.px - u.x - u.px, target.y + target.py - u.y - u.py
				local d = math.max(math.sqrt(dx * dx + dy * dy), 1)
				local go = math.clamp(d - (size + target.size) * 0.3, 16, W * 0.45) * p[6]
				ox += dx / d * go
				oy += dy / d * go
				reach = p[6]
			end
			lift += p[7] * size / 72
			squash += p[8]
			-- small leans bend at the hip over planted feet, big ones turn everything
			local hip = 0.6 * math.clamp(1 - (math.abs(p[5]) - 40) / 40, 0, 1)
			bend += p[5] * hip
			turn += p[5] * (1 - hip) * dir
			if math.abs(p[5]) < 60 then
				spread = math.clamp(math.abs(reach) * 1.6 - 0.6, 0, 1)
			end
			kick = keys and Moves.legUp(keys, when or 0) or 0
			run = math.max(u.run or 0, 0)
			run -= run * math.min(dt * 16, 1)
			wind = -p[5] * 0.4
		elseif not u.dead and not held then
			run = (u.run or 0) + ((moving and 1 or 0) - (u.run or 0)) * math.min(dt * 13, 1)
			if moving then
				u.walked += dt
				lean = ahead > 0 and 9 or -7
				wind = 24 + math.sin(pup.stride * 2) * 7
			else
				if u.walked > 0.22 and UI.motion then -- it stops with a little slide
					for i = 1, 3 do
						fx.dust(wx + dir * size * 0.16, wy - 3, dir * ahead * (50 + i * 28), -20 - i * 12, 60, 0.3, 6, hex(0xB9AE9C), 0, true)
					end
				end
				u.walked = 0
				wind = math.sin(anim * 1.7 + u.phase) * 3
				lean = tired and 4 or 0
				bend = tired and 7 or 0
				if not UI.low then
					dip = math.sin(anim * (u.angry and 9 or tired and 7.5 or 4.2) + u.phase) > 0.2 and 1 or 0
				end
			end
		elseif u.status.stun then
			turn += math.sin(anim * 5) * 8
			bend += math.sin(anim * 5 + 1.2) * 10
		end
		u.run = run < 0.02 and 0 or run

		-- a dash: legs stretched on the way in, a short hop on the way back
		if dt > 0.0005 then
			local rush = (reach - u.reach) / dt
			u.reach = reach
			u.leap += (math.clamp(math.abs(rush) / 5, 0, 1) - u.leap) * math.min(dt * 22, 1)
			u.back = rush < -0.5
			if rush > 3 and strong or (u.arc or 0) > 0.05 then
				if anim > (u.echoAt or 0) then
					u.echoAt = anim + 0.045
					echo(u, 0.45)
				end
			end
		end
		if u.leap > 0.05 then
			spread = math.max(spread, u.back and 0 or u.leap)
			if u.back then
				lift += u.leap * size * 0.07
				tuck = u.leap * 0.7
			end
			wind += (u.back and -14 or 34) * u.leap
		end

		-- the step itself
		if u.run > 0 then
			local before = pup.stride // math.pi
			local gait = pup.gait
			local beat = math.clamp(u.pace / (size * 1.15), gait == "stomp" and 1.2 or 1.8, gait == "stomp" and 2.1 or gait == "scuttle" and 5 or 3.2)
			pup.stride += beat * math.pi * 2 * dt * ahead * (gait == "hop" and 0.55 or 1)
			local s = math.abs(math.sin(pup.stride))
			if gait == "hop" then
				lift += s * size * 0.2 * u.run
				squash += (0.13 - s * 0.24) * u.run
			elseif gait == "float" then
				lift += size * 0.05 * u.run
			elseif gait == "crawl" then
				squash += math.sin(pup.stride) * 0.11 * u.run
				bend += math.sin(pup.stride) * 5 * u.run
			elseif gait == "roll" then
				lift += (math.sin(pup.stride * 3) > 0 and 2 or 0) * u.run
			elseif gait == "scuttle" then
				lift += (math.sin(pup.stride * 2) > 0 and 2 or 0) * u.run
			else
				lift += s * size * (gait == "stomp" and 0.035 or 0.055) * u.run
				bend += math.cos(pup.stride) * (gait == "stomp" and 4 or 2) * u.run
			end
			if pup.stride // math.pi ~= before and moving then -- a foot comes down
				fx.dust(wx - dir * size * 0.14, wy - 4, -dir * ahead * 50, -26, 40, 0.3, gait == "stomp" and 8 or 6, hex(0xB9AE9C), 0, true)
				if gait == "stomp" and u.view.boss then
					fx.shake = math.max(fx.shake, 1.5)
				end
			end
		end
		if pup.gait == "float" and not u.dead then
			lift += (3.5 + math.floor(math.sin(anim * 2.6 + u.phase) * 1.4 + 0.5)) * size / 48
			dip = 0
		end
		p = p or REST
		if u.hop and u.hop > 0 then
			lift += math.sin(u.hop * math.pi) * 14
			u.hop = math.max(u.hop - dt * 4.5, 0)
		end
		if u.charge then
			if clock > u.charge then
				u.charge = nil
			else
				ox += math.sin(clock * 60) * 3
				squash += 0.08
				spread = math.max(spread, 0.7)
			end
		end
		if u.flash > 0 then
			u.flash -= dt
		end
		local lit = u.flash > 0
		if lit ~= u.lit then
			u.lit = lit
			u.white.Visible, u.white.Parent = lit, lit and u.pup.torso or nil
			if u.armWhite then
				u.armWhite.Visible, u.armWhite.Parent = lit, lit and u.arm or nil
			end
		end

		if u.fall then
			u.fall += dt
			local f = math.min(u.fall / u.fallTime, 1)
			if u.view.boss then
				-- a boss goes down slowly, with explosions all over it
				ox += math.sin(anim * 70) * 5
				squash += f * 0.25
				u.flash = math.floor(anim * 14) % 2 == 0 and 0.03 or 0
				u.boomAt = (u.boomAt or 0) - dt
				if u.boomAt <= 0 then
					u.boomAt = 0.13
					local x, y = center(u)
					x, y = x + math.random(-40, 40), y + math.random(-40, 40)
					fx.play("fire", x, y)
				end
			else
				-- everyone else is knocked off their feet, lands on their back and bounces once
				local far = u.fling or 1
				local a, b = math.min(f / 0.46, 1), math.clamp((f - 0.46) / 0.2, 0, 1)
				ox -= dir * (92 * a + 20 * b) * far
				lift += math.sin(a * math.pi) * 50 * far + math.sin(b * math.pi) * 11 - size * 0.24 * a
				turn -= dir * (90 + (far > 1.3 and 360 or 0)) * (1 - (1 - a) ^ 1.6)
				bend = math.sin(b * math.pi) * 12
				tuck, wind = 1 - b, 40 * (1 - a)
				if a >= 1 and not u.landed then
					u.landed = true
					Sfx.play("land", 0.9, 0.7)
					fx.film("dust", 12, wx + ox, wy + 2, hex(0xB9AE9C), { z = 9 })
				end
				if f > 0.8 then
					u.flash = math.floor(anim * 22) % 2 == 0 and 0.03 or 0
				end
			end
			if f >= 1 then
				u.fall = nil
				u.f.Visible = false
				local x, y = u.x + u.px + ox, u.y + u.py - size * 0.4
				fx.spray(x, y, u.view.boss and 60 or 16, u.colors, u.view.boss and 420 or 230, 620, u.view.boss and 1 or 0.6, 4)
				fx.embers(x, y + size * 0.3, math.floor(size * 0.3), u.colors[1]:Lerp(Color3.new(1, 1, 1), 0.4), u.view.boss and 30 or 8, 0.5) -- what rises from it
				if solid then -- falls apart into its blocks
					board.burst(x, y, u.colors, u.view.boss and 100 or 26, u.view.boss and 21 or 11, size / 24 * board.px * 2.2)
					board.wave(x, y + size * 0.3, u.colors[1], u.view.boss and 520 or 90, u.view.boss and 1.8 or 0.5)
				end
				fx.ring(x, y, u.view.boss and 220 or 60, Theme.text, 0.35)
				if u.view.boss then
					fx.play("star", x, y, true)
					fx.flash(Color3.new(1, 1, 1), 0.5)
					fx.shake = 14
					Sfx.play("boom", 0.7, 1.6)
				end
				return
			end
		end
		if u.nextStatus and clock > u.nextStatus and next(u.status) then
			statuses(u)
		end

		if u.faces and not u.dead then
			local mood = anim < (u.moodTill or 0) and u.mood or resting(u)
			for _, face in u.faces do
				face.set(mood)
				face.step(anim)
			end
			u.sweat = (u.sweat or 0) - dt
			if u.sweat <= 0 then
				local x, y = center(u)
				if mood == "panic" then
					u.sweat = 0.3
					fx.bit(x + math.random(-24, 24), y - size * 0.35, math.random(-60, 60), -90, 420, 0.5, 6, hex(0x7FD4FF))
				elseif u.angry then
					u.sweat = 0.12
					fx.bit(x + math.random(-30, 30), y - size * 0.3, math.random(-10, 10), -70, 0, 0.5, 6, math.random() < 0.5 and Theme.bad or hex(0xF0833A), 0, true)
				end
			end
		end

		-- what a fighter suffers from shows on the body too
		if not u.dead and not UI.low and not fx.calm and next(u.status) then
			u.auraAt = (u.auraAt or 0) - dt
			if u.auraAt <= 0 then
				u.auraAt = 0.09
				local st, r = u.status, math.floor(size * 0.3)
				local ax, ay = wx + math.random(-r, r), wy - math.random(4, math.floor(size * 0.7))
				if st.burn then
					fx.bit(ax, ay, math.random(-10, 10), -math.random(60, 130), 0, 0.45, math.random(2, 3) * 3, hex(math.random() < 0.4 and 0xF2BE2E or 0xF0833A), 0, true)
				end
				if st.poison then
					fx.bit(ax, ay, math.random(-8, 8), -math.random(24, 60), 0, 0.55, math.random(1, 3) * 3, hex(math.random() < 0.3 and 0xD6FFB0 or 0x7CC23F), 0, true)
				end
				if st.bleed and math.random() < 0.6 then
					fx.bit(ax, ay, math.random(-20, 20), -20, 420, 0.4, math.random(1, 2) * 3, hex(0xE0304E), 0, true)
				end
				if st.freeze or st.slow and math.random() < 0.3 then
					fx.bit(ax, ay, 0, math.random(10, 26), 0, 0.5, math.random(1, 2) * 3, hex(math.random() < 0.5 and 0xFFFFFF or 0x9FF0FF), 0, true)
				end
				if st.hot or st.regenup then
					fx.bit(ax, ay, 0, -math.random(30, 60), 0, 0.5, 3, hex(0x9FF59F), 0, true)
				end
				if st.stun then -- stars around the head
					local a = anim * 7
					fx.bit(wx + math.cos(a) * size * 0.34, wy - size * 0.98 + math.sin(a) * 5, 0, 0, 0, 0.3, 6, hex(0xFFE55A), 0, true)
					fx.bit(wx - math.cos(a) * size * 0.34, wy - size * 0.98 - math.sin(a) * 5, 0, 0, 0, 0.3, 6, Color3.new(1, 1, 1), 0, true)
				end
			end
		end

		-- lean, bend and cape follow like springs, so they swing past and settle
		u.lv += ((lean - u.lean) * 170 - u.lv * 15) * dt
		u.lean = math.clamp(u.lean + u.lv * dt, -22, 22)
		u.bv += (-u.bend * 250 - u.bv * 17) * dt
		u.bend = math.clamp(u.bend + u.bv * dt, -32, 32)
		u.wv += ((wind - u.wind) * 95 - u.wv * 9) * dt
		u.wind = math.clamp(u.wind + u.wv * dt, -14, 58)
		if not u.dead then
			turn += (u.lean * 0.45 + math.clamp(u.kx * dir * 0.3, -12, 12)) * dir
			bend += u.lean * 0.55 + u.bend
			-- in the air the legs come up; a hard landing stirs the floor
			if u.run < 0.3 and pup.gait ~= "float" then
				tuck = math.max(tuck, math.clamp((lift - 6) / (size * 0.24), 0, 1))
			end
			if u.high > size * 0.3 and lift < 4 then
				fx.film("dust", 9, wx + ox, wy + oy + 2, hex(0xB9AE9C), { z = 9 })
				u.high = 0
			end
			u.high = lift < 4 and 0 or math.max(u.high, lift)
			if squash > 0.1 then
				spread = math.max(spread, math.min((squash - 0.1) * 6, 0.7))
			end
			-- small turns go around the feet, a somersault around the middle
			local foot = math.clamp(1 - (math.abs(turn) - 45) / 60, 0, 1)
			local fxx, fyy = Puppet.around(turn, 0, size * 0.46)
			ox += fxx * foot
			oy += fyy * foot
		end
		pup.run, pup.spread, pup.tuck, pup.kick = u.run, spread, tuck * (1 - kick), kick
		pup.bend, pup.dip, pup.wind = bend, dip, u.wind
		pup.busy = (moving or p ~= REST or u.fall) and 1 or u.angry and 0.6 or 0
		if u.dead and u.fall then
			pup.run = u.landed and 0 or 0.7
			pup.stride += dt * 22
		end
		if not (u.status.freeze and not u.dead) then
			pup.pose(anim + u.phase, dt)
		end
		if dip > 0 and not pup.stepping then
			squash += 0.035 -- no legs to sink on
		end
		squash = UI.low and 0 or math.clamp(squash, -0.28, 0.3) -- resizing redraws the whole fighter
		local w, h = size * (1 + squash), size * (1 - squash)
		u.rig.Size = UDim2.fromOffset(math.floor(w), math.floor(h))
		u.rig.Position = UDim2.fromOffset(math.floor(size / 2 - w / 2 + ox), math.floor(size - h + oy - lift))
		u.rig.Rotation = UI.low and math.floor(turn / 15 + 0.5) * 15 or math.floor(turn + 0.5)
		u.shadow.Position = UDim2.fromOffset(math.floor(size * 0.2 + ox), math.floor(size - 7 + oy))
		if u.arm then
			-- the weapon swings against the step, breathes a little later than the body, and flops when hit
			local late = p == REST and not moving and math.sin(anim * 4.2 + u.phase - 1.1) > 0.2 and 1 or 0
			local sway = p ~= REST and p[2] or u.run > 0.05 and math.sin(pup.stride) * 20 * u.run or late * 5 - 2
			sway -= u.bend * 0.9
			u.arm.Visible = not (u.empty and clock < u.empty)
			pup.hand(p[3], p[4] + late * 0.4, sway)
		end
		u.f.Position = UDim2.fromOffset(math.floor(u.x + u.px - size / 2), math.floor(u.y + u.py - size + 4))
		u.f.ZIndex = 10 + math.floor((u.y + u.py) / 4) + (p ~= REST and p[6] > 0.3 and 40 or 0)
	end

	ctx.track(RunService.RenderStepped:Connect(function(real)
		if paused then
			return
		end
		fx.watch(real)
		UI.rim(shot and 0 or 1)
		if playing and not UI.low and not Battle.hinted then
			slow = math.max(slow + (real > 1 / 24 and real or -real), 0)
			if slow > 6 then
				Battle.hinted = true
				UI.toast("Is it laggy? Tap FX at the top right for low effects.", "info", "bolt", 0xFFE55A)
			end
		end
		real = math.min(real, 0.1)
		local dt = real * (playing and speed or 1)
		stopRest = math.max(stopRest - real, 0)
		if stopT > 0 then
			stopT -= real
			dt *= 0.06
		end
		if slowT > 0 then
			slowT -= real
			dt *= 0.35
		end
		if cut then
			stepCut(real)
		end
		if shot then
			stepShot(real)
			dt = 0
		end
		clock += dt
		if playing then
			pathClock = clock
		end
		anim += dt
		if playing and not shot then
			while peekEvent <= #events and events[peekEvent][1] <= clock + LEAD do
				local ok, err = pcall(prepare, events[peekEvent], peekEvent)
				if not ok then
					warn("[Battle] foresee: " .. tostring(err))
				end
				peekEvent += 1
			end
		end
		for i = #cues, 1, -1 do
			local c = cues[i]
			if c.t <= clock then
				table.remove(cues, i)
				c.fn()
			end
		end
		if playing then
			while nextEvent <= #events and events[nextEvent][1] <= clock and not shot do
				local e = events[nextEvent]
				nextEvent += 1
				local ok, err = pcall(handlers[e[2]], e)
				if not ok then
					warn("[Battle] " .. e[2] .. ": " .. tostring(err))
				end
			end
			if nextEvent > #events and clock >= endTime then
				playing = false
				if finished then
					task.spawn(finished)
				end
			end
		end
		fx.step(dt)
		stepCam(real)
		if solid then
			board.step(real)
		end
		if tint.BackgroundTransparency < 1 then
			tint.BackgroundTransparency = math.min(tint.BackgroundTransparency + dt * 0.4, 1)
		end
		if banner.Visible then
			if clock > bannerUntil then
				banner.Visible = false
			else
				bannerText.TextTransparency = math.floor(clock * 6) % 2 == 0 and 0 or 0.25
			end
		end
		if combo.n > 0 then
			combo.pop = math.max(combo.pop - real * 7, 0)
			comboText.Visible, comboSub.Visible = cut == nil, cut == nil and comboText.Text ~= ""
			comboText.TextSize = 18 + math.floor(combo.pop * 8)
			if clock > combo.till then
				combo.n, comboText.Text, comboSub.Visible = 0, "", false
			end
		end
		-- Fighters bunch up on one target. Nudge the drawings apart so everyone stays visible.
		local standing = {}
		for _, u in units do
			if not u.dead then
				u.gx, u.gy = u.gx * 0.94, u.gy * 0.94
				table.insert(standing, u)
			end
		end
		local crowd = math.clamp(12 / math.max(#standing, 1), 0.55, 1) -- a full raid has less room each
		for _ = 1, 2 do
			for i, a in standing do
				for j = i + 1, #standing do
					local b = standing[j]
					local rx, ry = (a.size + b.size) * 0.58 * crowd, (a.size + b.size) * 0.43 * crowd
					local dx, dy = (b.x + b.gx - a.x - a.gx) / rx, (b.y + b.gy - a.y - a.gy) / ry
					local d = math.sqrt(dx * dx + dy * dy)
					if d < 1 then
						if d < 0.05 then
							dx, dy, d = 0.3, (i + j) % 2 == 0 and 1 or -1, 1.04
						end
						local push = (1 - math.min(d, 0.9)) * 0.4
						local wx, wy = dx / d * push * rx, dy / d * push * ry
						a.gx -= wx
						a.gy -= wy
						b.gx += wx
						b.gy += wy
					end
				end
			end
			for _, u in standing do -- the edges of the floor push back
				if not u.lead and not u.exit then
					u.gx = math.clamp(u.x + u.gx, xLeft - 10, xRight + 10) - u.x
				end
				u.gy = math.clamp(u.y + u.gy, yTop - 6, yBottom + 6) - u.y
			end
		end
		stepEchoes(dt)
		for _, u in units do
			if not u.dead or u.fall then
				stepUnit(u, dt)
			end
		end
	end))

	-- between rooms -------------------------------------------------------------------
	local function lootRow(parent: Instance, y: number, loot: any)
		local bundle = table.clone(loot.mats)
		bundle.coins, bundle.xp, bundle.tokens, bundle.essence = loot.coins, loot.xp, loot.tokens, loot.essence
		Cards.bundle(parent, 0, y, bundle, { width = 580 })
		local rows = 0
		for i, item in loot.items do
			if i <= 11 then
				local slot = Cards.item(parent)
				slot.gui.Position = UDim2.fromOffset((i - 1) * 50, y + 52)
				slot.gui.Size = UDim2.fromOffset(46, 46)
				slot.set({ item = item })
				rows = 1
			end
		end
		return rows
	end

	--[[ The infinity dungeon spins for its blessing: a light runs around all of them, slows
		down and stops on the one the server drew. A tap ends the spin, another one goes on. ]]
	local function spin(room: any): string
		local w, h = math.min(W - 30, 620), math.min(H - 20, 340)
		local box = UI.panel(popup, { "c", "c", w, h }, { soft = true, edge = Theme.gold })
		UI.text(box, room.kind == "treasure" and "TREASURE!" or "FLOOR CLEARED", { 0, 14, 0, 16 }, { font = "title", size = 14, align = "c", color = Theme.gold })
		lootRow(UI.frame(box, { 20, 38, -20, 116 }), 0, room.loot)
		local all = Dungeons.boons
		local per = math.ceil(#all / 2)
		local cw = math.min(math.floor((w - 40) / per), 72)
		local x0, y0 = math.floor((w - cw * per) / 2), h - 162
		local cells, goal = {}, 1
		for i, b in all do
			-- along the top, then back along the bottom, so neighbours touch
			local col, row = i <= per and i - 1 or 2 * per - i, i <= per and 0 or 1
			cells[i] = { x = x0 + col * cw, y = y0 + row * 52 }
			UI.icon(UI.panel(box, { cells[i].x + 3, cells[i].y + 3, cw - 6, 46 }, { color = Theme.slot, notch = 2, flat = true }), b.icon, b.color, { "c", "c", 32, 32 })
			if b.id == room.boons[1] then
				goal = i
			end
		end
		local light = UI.frame(box, { 0, 0, cw - 4, 48 }, nil, { ZIndex = 8 })
		UI.new("UIStroke", light, { Color = Theme.gold, Thickness = 4, LineJoinMode = Enum.LineJoinMode.Miter })
		local title = UI.text(box, "BLESSING SPIN", { 0, h - 54, 0, 16 }, { font = "title", size = 12, align = "c", color = Theme.gold })
		local info = UI.text(box, "", { 16, h - 36, -16, 32 }, { size = 15, align = "c", valign = "t", wrap = true })
		local taps = 0
		UI.hit(box, function()
			taps += 1
		end).Name = "Spin"
		local function lightAt(i: number)
			light.Position = UDim2.fromOffset(cells[i].x + 2, cells[i].y + 2)
		end
		local hops = #all * 2 + goal - 1
		local t0, shown = os.clock(), -1
		while ctx.alive() and UI.motion and taps == 0 do
			local k = math.min((os.clock() - t0) / 2.4, 1)
			local hop = math.floor(hops * (1 - (1 - k) ^ 2.6) + 0.02)
			if hop ~= shown then
				shown = hop
				lightAt(hop % #all + 1)
				Sfx.play("combo", 0.8 + 0.6 * k, 0.5)
			end
			if k >= 1 then
				break
			end
			task.wait()
		end
		local boon = all[goal]
		lightAt(goal)
		if ctx.alive() then
			title.Text = boon.name:upper()
			info.Text = boon.text or Describe.hooks(Ability.parseHooks(boon.hooks))
			Sfx.play("claim")
			UI.burst(box, cells[goal].x + cw / 2, cells[goal].y + 26, Theme.gold, 14)
			local seen, before = os.clock(), taps
			while ctx.alive() and taps == before and os.clock() - seen < 2.6 do
				task.wait()
			end
		end
		box:Destroy()
		return boon.id
	end

	local TIER_COLOR = { Theme.muted, Theme.info, hex(0xD9A2FF) }
	local rerolled = false
	-- How healthy the team came out of the last fight, 0 to 1. Fallen heroes count as 0.
	local health = 1
	local function checkHealth()
		local sum, n = 0, 0
		for _, u in units do
			if u.view.uid then
				sum += u.dead and 0 or math.clamp(u.hp / u.max, 0, 1)
				n += 1
			end
		end
		health = n > 0 and sum / n or health
	end
	-- Yields until a choice is made; returns the blessing id and whether the next fight is a harder one.
	local function choose(room: any): (string?, boolean?)
		if not room.boons then
			return nil
		elseif infinity then
			return spin(room)
		end
		checkHealth()
		local picked: string? = nil
		local dare = false
		-- the very first run stays simple: just the blessings
		local more = not raid and (State.p.stats.runs or 0) > 0
		local coming = run.rooms[room.index + 1]
		local w, h = math.min(W - 30, 680), math.min(H - 20, (more and 376 or 326) - (#room.loot.items == 0 and 54 or 0))
		local top = h - (more and 208 or 156) -- of the cards
		local box = UI.panel(popup, { "c", "c", w, h }, { soft = true, edge = Theme.gold })
		UI.text(box, room.kind == "treasure" and "TREASURE!" or "ROOM CLEARED", { 0, 14, 0, 16 }, { font = "title", size = 14, align = "c", color = Theme.gold })
		local strip = UI.frame(box, { 20, 36, -20, 100 })
		lootRow(strip, 0, room.loot)
		local ask = UI.text(box, "", { 0, top - 22, 0, 18 }, { align = "c", size = 16, font = "bold" })
		-- letting the game choose: it marks the best one, waits a moment, then takes it.
		-- Any tap on this window's other buttons stops the clock for this room.
		local auto, due, best = false, 0, 1
		local offered = room.boons
		local autoBtn: any
		local mark: Frame? = nil
		local function setAuto(on: boolean)
			auto, due = on, os.clock() + 1.2 + 2 / speed
			if autoBtn then
				autoBtn.set({ text = State.p.settings.autoBoon and "AUTO: ON" or "AUTO: OFF", kind = State.p.settings.autoBoon and "good" or "quiet" })
			end
			if mark then
				mark.Visible = on
			end
		end
		if more or raid then
			autoBtn = UI.button(box, { -12, 8, 104, 28 }, { text = "", name = "AutoBoon", size = 9, kind = "quiet", tip = "<b>Auto blessings</b>\nThe game picks the best blessing for your team after a moment. You can still tap another one.", onClick = function()
				local on = not State.p.settings.autoBoon
				State.p.settings.autoBoon = on
				task.spawn(State.request, "settings.set", { key = "autoBoon", value = on }, true)
				setAuto(on)
			end })
		end
		local cw = (w - 40) / 3
		local cards = UI.frame(box, { 16, top, -16, 140 })
		local function deal(ids: { string })
			UI.clear(cards)
			offered = ids
			local ahead = {}
			for i = room.index + 1, #run.rooms do
				table.insert(ahead, run.rooms[i])
			end
			best = table.find(ids, Dungeons.bestBoon(ids, health, ahead)) or 1
			for i, id in ids do
				local boon: any
				for _, b in Dungeons.boons do
					if b.id == id then
						boon = b
					end
				end
				local b = UI.button(cards, { (i - 1) * (cw + 4), 0, cw, 140 }, { text = "", kind = "quiet", name = "Boon" .. i, sound = "claim", onClick = function()
					if not picked then
						picked = id
						showBlessing(boon)
					end
				end })
				if boon.tier > 1 then
					UI.frame(b.body, { 3, 3, -3, 3 }, TIER_COLOR[boon.tier])
				end
				UI.icon(b.body, boon.icon, boon.color, { 9, 10, 34, 34 })
				UI.text(b.body, boon.name, { 50, 11, -4, 16 }, { font = "title", size = 10, color = Theme.gold })
				UI.text(b.body, Dungeons.boonTiers[boon.tier].name, { 50, 28, -4, 16 }, { size = 14, font = "bold", color = TIER_COLOR[boon.tier] })
				UI.text(b.body, boon.text or Describe.hooks(Ability.parseHooks(boon.hooks)), { 10, 50, -8, -6 }, { size = 15, valign = "t", wrap = true })
			end
			local frame = UI.frame(cards, { (best - 1) * (cw + 4) + 2, 2, cw - 4, 136 }, nil, { ZIndex = 8, Visible = auto })
			UI.new("UIStroke", frame, { Color = Theme.gold, Thickness = 4, LineJoinMode = Enum.LineJoinMode.Miter })
			mark = frame
		end
		deal(room.boons)
		setAuto((more or raid ~= nil) and State.p.settings.autoBoon == true)
		if more then
			-- under the cards: a harder next fight, and other blessings once per run
			local bw = w - 32 - 164
			if coming and coming ~= "treasure" then
				local what = coming == "boss" and "HARDER BOSS" or "HARDER ENEMIES"
				local b: any, title: any, line: any
				local function look()
					b.set({ kind = dare and "danger" or "quiet" })
					title.Text = what .. (dare and ": ON" or "?")
					title.TextColor3 = dare and Theme.text or Theme.gold
					line.Text = Dungeons.DARE.text .. (coming == "boss" and "." or ", rare blessing.")
				end
				b = UI.button(box, { 16, top + 146, bw, 50 }, { text = "", name = "Dare", kind = "quiet", onClick = function()
					setAuto(false)
					dare = not dare
					look()
				end })
				UI.icon(b.body, (ROOM_ICON :: any)[coming], 0xF2BE2E, { 8, "c", 30, 30 })
				title = UI.text(b.body, "", { 48, 7, -4, 14 }, { font = "title", size = 10, color = Theme.gold })
				line = UI.text(b.body, "", { 48, 24, -4, 18 }, { size = 15, trunc = true })
				look()
			else
				UI.text(box, "Next room: treasure", { 16, top + 146, bw, 50 }, { size = 16, align = "c", color = Theme.muted })
			end
			local again: any
			again = UI.button(box, { w - 16 - 158, top + 146, 158, 50 }, { text = "NEW CHOICES", name = "Reroll", size = 10, kind = "plain", disabled = rerolled, why = "You already did this once in this run.", tip = "Shows three other blessings. Once per run.", onClick = function()
				if picked or rerolled then
					return
				end
				setAuto(false)
				local ok, r = State.request("run.reroll")
				if ok and box.Parent then
					rerolled = true
					again.set({ disabled = true })
					deal(r.boons)
				end
			end })
		end
		local function boonOf(id: string): any
			for _, b in Dungeons.boons do
				if b.id == id then
					return b
				end
			end
			return nil
		end
		while not picked and ctx.alive() and not (raid and Social.hasRoom()) do
			if auto then
				local left = due - os.clock()
				local boon = boonOf(offered[best])
				ask.Text = "Auto picks " .. boon.name .. " in " .. math.max(math.ceil(left), 1)
				if left <= 0 then
					picked = boon.id
					showBlessing(boon)
					Sfx.play("claim")
				end
			else
				ask.Text = "Choose a blessing for the rest of this run"
			end
			task.wait()
		end
		box:Destroy()
		return picked, dare
	end

	-- Off to the next room: everyone still standing runs out on the right within half a second.
	local function runOut()
		cam.side, cam.shot, cam.still = nil, nil, true
		for _, u in units do
			if u.view.side == 1 and not u.dead then
				u.queue, u.act = {}, nil
				u.exit, u.exitV = 0, (W + 70 - u.x) / 0.5
				fx.film("dust", 12, u.x + u.px, u.y + u.py + 2, hex(0xB9AE9C), { z = 9 })
			end
		end
		Sfx.play("swing", 0.8)
	end

	local function showResults(results: any)
		if ctx.alive() then
			App.go("Results", { results = results })
		end
	end

	-- Plays one room; returns when it is over.
	local function playRoom(room: any)
		here.Position = UDim2.fromOffset(left + 84 + (room.index - 1) * 27, 50)
		if floorText then
			floorText.Text = "Floor " .. room.index .. "   Best " .. math.max(run.best or 0, State.p.infinity.best) .. "   Loot +" .. math.floor(Endless.bonus(room.index) * 100 + 0.5) .. "%"
		elseif room.index > 1 and pips[room.index - 1] then
			UI.frame(pips[room.index - 1], { 0, 0, 0, 0 }, Theme.ink, { BackgroundTransparency = 0.5, ZIndex = 5 })
		end
		curtain(weekly and duel.foe:upper() or duel and "YOU  VS  " .. duel.foe:upper() or infinity and "FLOOR " .. room.index or "ROOM " .. room.index .. " OF " .. #run.rooms, weekly and "One minute. Hit it as hard as you can!" or room.index == 1 and not duel and not raid and not infinity and dungeon.rule and Dungeons.ruleText(dungeon, Describe.hooks)[1] or (ROOM_NAME :: any)[room.kind] .. (room.dared and ", HARDER: DOUBLE LOOT" or ""), room.kind == "boss" and Theme.bad or room.kind == "elite" and Theme.hex(0xB36BF2) or Theme.gold)
		Sfx.play("step")
		Sfx.song(duel and not weekly and "duel" or room.kind == "boss" and "boss" or "battle")
		for _, u in units do
			u.f:Destroy()
		end
		travel(room.place)
		closeCut()
		cues, combo.till = {}, 0
		units, boss = {}, nil
		bossBox.Visible, banner.Visible = false, false
		clock, pathClock, march = 0, 0, false
		cam.shot, cam.side, cam.rest, cam.kick, cam.still = nil, nil, 0, 0, false
		cam.ax, cam.ay = W / 2, (yTop + yBottom) / 2
		if room.kind == "treasure" then
			cam.still = true
			task.wait(0.35)
			openCurtain(0.7)
			local chest: GuiObject
			if solid then
				chest = UI.frame(field, { "c", scene.floorY - 40, 168, 168 }, nil, { ZIndex = 50 })
				local grid = SpriteArt.icon("chest", 0xC9603A)
				local home = chest.Position
				board.solid(chest, chest, Blocks.figure("chest", grid, 168 / grid.w * board.px, 7), 1.6)
				chest.Position = home - UDim2.fromOffset(0, 300)
				UI.tween(chest, 0.24, { Position = home }, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed:Wait()
				board.wave(W / 2, scene.floorY + 110, Theme.gold, 420, 1.4)
				board.burst(W / 2, scene.floorY + 40, { Theme.gold, hex(0xFFE27A), Color3.new(1, 1, 1) }, 70, 17, 0.36, true)
			else
				chest = UI.icon(field, "chest", 0xC9603A, { "c", scene.floorY - 40, 144, 144 }, { ZIndex = 50 })
				UI.tween(chest, 0.3, { Size = UDim2.fromOffset(152, 152) }, Enum.EasingStyle.Back)
			end
			fx.play("coin", W / 2, scene.floorY + 30, true)
			fx.ring(W / 2, scene.floorY + 10, 200, Theme.gold, 0.6)
			Sfx.fanfare(3)
			task.wait(1)
			chest:Destroy()
			return
		end
		buildPaths(room)
		local warm: { [string]: boolean } = {}
		for _, e in room.events do -- helpers called in mid-fight: draw them now
			if e[2] == "sum" and not warm[e[3].look] then
				local v = e[3]
				warm[v.look] = true
				Puppet.warm(v.look, v.v, v.ev, v.side == 2)
			end
		end
		for _, v in room.views do
			if v.side == 2 then
				v.uid = nil -- only your own team gets cards
			end
			bars(addUnit(v))
		end
		fx.calm = #room.views > 12
		buildCards(room.views)
		for _, u in units do
			bars(u)
		end
		-- heroes run in, enemies wait
		for _, u in units do
			if u.view.side == 1 then
				u.lead = -(u.x + 70)
				u.leadV = -u.lead / 0.55
			elseif not duel or u.view.boss then
				u.f.Visible = false -- drops in from above in a moment
			end
		end
		task.wait(0.4) -- time to draw everybody
		-- leans in on the enemies, then pulls back to show everyone
		if boss then
			cam.shot = { u = boss, push = 0.4, t = 2, ease = 0.3, rank = 5 }
		else
			for _, u in units do
				if u.view.side == 2 and not u.dead then
					cam.shot = { u = u, push = 0.12, t = 0.6, ease = 0.3, rank = 5 }
					break
				end
			end
		end
		if boss then
			-- the boss drops in from above, roars, and laughs at you
			local b = boss
			act(b, Moves.drop)
			b.act.t0 = anim + 0.25
			feel(b, "angry", 0.6, 3)
			b.f.Visible = not b.dead
			openCurtain(0.4)
			march = true
			task.wait(0.57)
			fx.shake = 14
			fx.quake(b.x, b.y, 130, hex(0xA08A6C))
			Sfx.play("boom", 0.8, 1.4)
			feel(b, "roar", 0.8, 4)
			say(b.view.name:upper(), hex(0xFFD23A), 1.6, true)
			task.wait(0.55)
			Sfx.play("thunder")
			feel(b, "laugh", 0.9, 4)
			local bx, by = center(b)
			fx.text(bx, by - b.size * 0.6, "HA HA!", hex(0xFFB38A), 13)
			task.wait(0.5)
		else
			openCurtain(0.65)
			march = true
		end
		-- the others land one after another
		local n = 0
		for _, u in units do
			if u.view.side == 2 and u ~= boss and not u.dead and not duel then
				n += 1
				local first = n <= 4
				task.delay(math.min(n * 0.05, 0.35), function()
					if not u.f.Parent then
						return
					end
					u.f.Visible = true
					act(u, Moves.drop)
					task.wait(0.32)
					if u.f.Parent and ctx.alive() then
						fx.film("dust", 12, u.x + u.px, u.y + u.py + 2, hex(0xB9AE9C), { z = 9 })
						if first then
							Sfx.play("land", 0.8, 0.7)
						end
					end
				end)
			end
		end
		task.wait(0.5)
		if not ctx.alive() then
			return
		end
		events, nextEvent, peekEvent, endTime, clock, wins = room.events, 1, 1, room.time, 0, room.win
		banner.Visible = false
		local done = false
		finished = function()
			done = true
		end
		pathClock = 0
		playing = true
		while not done and ctx.alive() do
			task.wait()
		end
		if not ctx.alive() then
			return
		end
		cam.side = room.win and 1 or 2 -- the winners
		if room.win then
			Sfx.play("win")
			if room.kind == "boss" then
				Sfx.buzz("boom")
				local paper = { Theme.gold, hex(0xFF6B8A), hex(0x6DB9F2), hex(0x74DB74), Color3.new(1, 1, 1) }
				for i = 1, fx.amount(70) do
					fx.bit(math.random(0, math.floor(W)), -20, math.random(-30, 30), math.random(110, 230), 40, 2.2, math.random(2, 3) * 3, paper[i % #paper + 1], math.random() * 0.8)
				end
			end
			say(weekly and UI.short(duel.result.dealt) .. " DAMAGE!" or room.kind == "boss" and "BOSS DEFEATED!" or "VICTORY!", Theme.gold, room.kind == "boss" and 1.5 or 0.85, true)
			for _, u in units do
				if u.view.side == 1 and not u.dead then
					task.delay(math.random() * 0.25, act, u, Moves.cheers[math.random(#Moves.cheers)])
				end
			end
		else
			Sfx.play("lose")
			say("DEFEATED", Theme.bad, 1.2, true)
			if boss and not boss.dead then
				feel(boss, "laugh", 3, 5)
			end
		end
		task.wait(room.kind == "boss" and 1.9 or 1.1)
	end

	local leaving = false
	local room = run.room
	leaveBtn = UI.button(hud, { -right, 8, 42, 34 }, { icon = "cross", iconSize = 20, kind = "danger", name = "Leave", tip = duel and "Skip to the result" or "Leave the dungeon", onClick = function()
		if duel then
			if not leaving then
				leaving = true
				App.go(duel.back or "Arena", { result = duel })
			end
			return
		end
		paused = true
		local yes = UI.confirm({ title = "LEAVE THE DUNGEON?", text = not infinity and not raid and not duel and room.index == #run.rooms and room.win and nextEvent > #room.events and "The boss is beaten. You keep everything." or (infinity or raid) and "You keep everything from the rooms you cleared." .. (raid and " The others go on without you." or "") or "You keep the gear and materials from cleared rooms. Walking out of an unfinished fight costs 40% of the coins and XP.", yes = "LEAVE", no = "KEEP GOING", danger = true })
		paused = false
		if yes and not leaving and ctx.alive() then
			leaving = true
			local ok, r = State.request("run.leave")
			if ok then
				showResults(r.results)
			else
				leaving = false
			end
		end
	end })

	task.spawn(function()
		-- the next message of a raid: a room to play or the results
		local function raidRoom(): any
			local waited = os.clock()
			while ctx.alive() and not leaving and not Social.hasRoom() do
				task.wait(0.05)
				if os.clock() - waited > 150 then
					return nil
				end
			end
			return ctx.alive() and not leaving and Social.takeRoom() or nil
		end
		if raid then
			curtain(raid.name:upper(), table.concat(run.names, ", "), Theme.gold)
			local first = raidRoom()
			if not first then
				return
			elseif first.results then
				showResults(first.results)
				return
			end
			run.room = first
		elseif infinity and next(run.gifts or {}) then
			local list = {}
			for _, b in Dungeons.boons do
				if run.gifts[b.id] then
					table.insert(list, b.name .. (run.gifts[b.id] > 1 and " x" .. run.gifts[b.id] or ""))
				end
			end
			UI.toast("You start with: " .. table.concat(list, ", ") .. ".", "gold", "star", 0xF2BE2E)
		end
		room = run.room
		while ctx.alive() and not leaving do
			playRoom(room)
			if not ctx.alive() or leaving then
				return
			end
			if duel then
				leaving = true
				App.go(duel.back or "Arena", { result = duel })
				return
			end
			local boon, dare = choose(room)
			if not ctx.alive() or leaving then
				return
			end
			-- while the server is asked, the heroes are already on their way
			local goesOn = room.win and not raid and (infinity or room.index < #run.rooms)
			local left_ = os.clock()
			if raid then
				curtain("WAITING FOR THE OTHERS", "", Theme.muted)
			elseif goesOn then
				runOut()
			end
			local ok, r
			for _ = 1, 6 do
				ok, r = State.request("run.next", { boon = boon, dare = dare, room = raid and room.index or nil }, true)
				if ok or r ~= "The fight is not over yet." then
					break
				end
				task.wait(0.5)
			end
			if leaving or not ctx.alive() then
				return
			elseif raid then
				r = raidRoom()
				if not r then
					if ctx.alive() and not leaving then
						App.go("Home")
					end
					return
				end
				r = { results = r.results, room = r }
			elseif not ok then
				UI.toast(tostring(r), "bad")
				App.go("Home")
				return
			end
			if r.results then
				showResults(r.results)
				return
			end
			if raid then
				openCurtain(0)
				runOut()
				left_ = os.clock()
			end
			while (goesOn or raid) and os.clock() - left_ < 0.5 and ctx.alive() do
				task.wait()
			end
			room = r.room
		end
	end)
end

return Battle
