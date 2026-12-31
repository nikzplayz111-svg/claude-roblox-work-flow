--!strict
--[[
	The start screen. The ground is cut open, so you see the people at work in the dungeon under the grass.
	It opens at the bottom, with the dragon, climbs up past the rooms, and the title falls into the sky.
	PLAY sends the team down the shaft. All pictures come from UIAssets.TitleArt and share one size of pixel;
	things only ever move by whole pixels of that size.
	params.menu: no opening (after the window changed size).
	That flat picture is what you get with low effects; otherwise the start screen is built of blocks (BlockTitle).
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sprite = require(Client.Sprite)
local Puppet = require(Client.Puppet)
local Moves = require(Client.Moves)
local Sfx = require(Client.Sfx)
local BlockTitle = require(Client.BlockTitle)
local Art = require(RS.UIAssets.TitleArt)
local Characters = require(RS.CharacterData.Characters)
local Level = require(RS.Shared.PlayerLevel)

local Screen = { title = "EVERYTHING PIXEL", bare = true, song = "menu" }
local hex = Theme.hex

local COOK = "s1 hair=ponytail:white hat=chef top=uniform held=pan c=red/gold"
local PLUMBER = "s3 hair=bun:slate hat=cap top=overalls held=wrench c=red/gold"
local SMITH = "s3 hair=afro:slate hat=cap top=apron held=hammer face=beard c=blue/slate"
local SQUIRE = "s5 hair=swept:crimson hat=cap top=tunic held=sword c=silver/navy"
local HANDYMAN = "s2 hair=bob:white hat=cap top=overalls held=hammer face=beard c=green/silver"
local DENTIST = "s4 hair=braids:crimson hat=scrubcap top=labcoat face=mask held=wrench c=mint/navy"
local ARCHER = "s5 hair=curly:brown hat=hood top=tunic held=axe face=glasses c=green/gold"
local QUEUE = { SQUIRE, COOK, HANDYMAN, DENTIST, ARCHER } -- before you have a team

-- Who is down there. x from the shaft, y of the floor, left: looks left. does: see act().
local CAST = {
	{ look = COOK, x = -45, y = 52, left = true, does = "hit" },
	{ look = "beast=slime c=green/lime", x = -66, y = 52, does = "hurt" },
	{ look = "beast=slime c=teal/cyan", x = -86, y = 52, does = "hop" },
	{ look = PLUMBER, x = 42, y = 52, does = "scare" },
	{ look = "beast=mimic c=brown/gold", x = 72, y = 52, left = true, does = "snap" },
	{ look = SMITH, x = -40, y = 105, left = true, does = "hit" },
	{ icon = "anvil", color = 0x8E99B0, x = -60, y = 105, does = "spark" },
	{ look = "beast=skeleton c=cream/slate", x = 88, y = 105, left = true, does = "hop" },
	{ look = DENTIST, x = 44, y = 105, does = "hit" },
	{ look = "beast=skeleton c=cream/slate", x = 65, y = 105, left = true, does = "hurt" },
}

local OPEN, RISE = 0.7, 1.9 -- when the camera leaves the dragon, and how long it climbs
local WORDS, SWORD, READY = OPEN + RISE - 0.25, OPEN + RISE + 0.45, OPEN + RISE + 0.85

local function ease(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- The two buttons. Returns their frame and how high it is.
local function buttons(parent: Instance, x: number, y: number, small: boolean, play: () -> ()): (Frame, number)
	local p = State.p
	local bh = small and 48 or 58
	local bar = UI.new("Frame", parent, { Name = "Bar", Position = UDim2.fromOffset(x - 222, y), Size = UDim2.fromOffset(444, bh), BackgroundTransparency = 1, ZIndex = 21 })
	UI.button(bar, { 0, 0, 236, bh }, { text = "PLAY", name = "Play", kind = "primary", size = 18, onClick = play })
	local pick = UI.button(bar, { 248, 0, 196, bh }, { text = "", name = "Profile", kind = "plain" , onClick = function()
		Screen.pick(play)
	end })
	local heroes = State.count(p.chars)
	UI.icon(pick.body, p.iron and "iron" or "team", p.iron and 0xB4BDCC or 0x4FA4F7, { 10, "c", 30, 30 })
	UI.text(pick.body, "Profile " .. State.slot, { 50, bh / 2 - 19, -8, 19 }, { size = 17, font = "bold" })
	UI.text(pick.body, heroes == 0 and "New game" or (p.iron and "Ironman, level " or "Level ") .. Level.of(p.pxp), { 50, bh / 2, -8, 17 }, { size = 15, color = Theme.text, trunc = true })
	return bar, bh
end

-- A tap during the opening skips it; Space, Enter and A do that too, and start the game afterwards.
local function taps(ctx: any, parent: Instance, ready: () -> boolean, skip: () -> (), play: () -> ())
	UI.new("TextButton", parent, { At = { 0, 0, 0, 0 }, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 19, Selectable = false, Name = "Skip" }).Activated:Connect(skip)
	ctx.track(UserInputService.InputBegan:Connect(function(input, processed)
		if processed or #UI.modalLayer:GetChildren() > 0 then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA then
			if ready() then
				play()
			else
				skip()
			end
		end
	end))
end

local function solid(ctx: any, params: any)
	local W, H = ctx.W, ctx.H
	local small = H < 450
	local looks = {}
	local p = State.p
	for _, uid in p.teams[p.team].slots do
		local c = p.chars[uid]
		if c then
			table.insert(looks, { look = Characters.get(c.id).look, v = c.v, ev = State.look(c) })
		end
	end
	if #looks == 0 then
		for i, look in QUEUE do
			looks[i] = { look = look, v = "Normal", ev = 0 }
		end
	end
	local title: any
	local function play()
		if UI.motion and not title.leave() then
			return
		end
		if ctx.alive() then
			App.go("Home")
		end
	end
	local bar, bh = buttons(ctx.root, W / 2, H, small, play)
	title = BlockTitle.build(ctx, { looks = looks, menu = params.menu, show = function(up: number)
		bar.Position = UDim2.fromOffset(W / 2 - 222, H - (bh + (small and 14 or 24)) * up)
		bar.Visible = up > 0
	end })
	params.menu = true
	taps(ctx, ctx.root, title.ready, title.skip, play)
end

function Screen.build(ctx: any, params: any)
	if not UI.low then
		solid(ctx, params)
		return
	end
	local root, safeW, safeH = ctx.root, ctx.W, ctx.H
	-- the picture runs on beside a phone's notch; buttons and title stay clear of it
	local bl, bt, br, bb = UI.bleed(true)
	ctx.track(function()
		UI.bleed(false)
		Sprite.drop("title|")
	end)
	local W, H = safeW + bl + br, safeH + bt + bb
	local stage = UI.frame(root, { 0, 0, 0, 0 }, hex(Art.SOIL), { ClipsDescendants = true, Name = "Stage" })
	stage.Position, stage.Size = UDim2.fromOffset(-bl, -bt), UDim2.fromOffset(W, H)

	-- one pixel of the picture is a whole number of screen pixels, or the rows would come out uneven
	local px = math.max(math.round(3 * UI.scale), 2)
	while px > 2 and Art.LOGO.w * px / UI.scale > safeW * 0.94 do
		px -= 1
	end
	local q = px / UI.scale
	local cols, rows = math.ceil(W / q), math.ceil(H / q)
	local above = math.floor(rows * 0.585) -- rows of sky
	local mid = math.floor((bl + safeW / 2) / q)
	local function at(x: number, y: number): UDim2
		return UDim2.fromOffset(math.floor(x) * q, math.floor(y) * q)
	end
	local function picture(parent: Instance, name: string, make: () -> any, z: number, flip: boolean?): (ImageLabel, any)
		local grid = make()
		local label = Sprite.label(parent, { ZIndex = z, Name = name })
		label.Size = at(grid.w, grid.h)
		Sprite.grid(label, "title|" .. name .. cols .. (UI.low and "low" or ""), function()
			return grid
		end, flip)
		return label, grid
	end
	local function person(parent: Instance, look: string, z: number, left: boolean?, v: string?, stageOf: number?): any
		local rig = UI.new("Frame", parent, { Name = "Person", BackgroundTransparency = 1, ZIndex = z, Size = at(24, 24) })
		local pup = Puppet.new(rig, look, v or "Normal", stageOf or 0, left == true, 24 * q)
		pup.snap = q
		return pup
	end

	-- sky, clouds, hills
	local band = math.ceil((above + 6) / 5.6)
	for i, c in Art.SKY do
		UI.new("Frame", stage, { Name = "Sky", Position = at(0, (i - 1) * band), Size = at(cols + 1, i == #Art.SKY and above or band), BackgroundColor3 = hex(c), ZIndex = 1 })
	end
	local clouds = {}
	for i, c in { { 3, 0.06, 0.1, 1.3 }, { 1, 0.52, 0.04, 0.8 }, { 2, 0.86, 0.3, 1.1 } } do
		local n = c[1]
		local label, grid = picture(stage, "cloud" .. n, function()
			return Art.cloud(n)
		end, 2)
		clouds[i] = { label = label, w = grid.w, x = c[2], y = math.floor(c[3] * above) + 3, v = c[4] }
	end
	local far = picture(stage, "far", function()
		return Art.hills(cols + 1, true)
	end, 3)
	local near = picture(stage, "near", function()
		return Art.hills(cols + 1, false)
	end, 4)

	-- the ground and everybody in it; its zero is the grass at the shaft
	local land = UI.new("Frame", stage, { Name = "Land", Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 1, ZIndex = 5 })
	local wide = cols + (cols % 2) + 2
	local ground = picture(land, "ground", function()
		return Art.ground(wide, UI.low)
	end, 1)
	ground.Position = at(-wide / 2, -Art.UP)
	local flames = {}
	for _, r in Art.ROOMS do
		for _, tx in r.torch do
			local pair = {}
			for i = 1, 2 do
				pair[i] = picture(land, "flame" .. i, function()
					return Art.flame(i)
				end, 2)
				pair[i].Position = at(r.x + tx - 2, r.top + (r.up or 15) - 6)
				pair[i].Visible = i == 1
			end
			table.insert(flames, pair)
		end
	end
	local dragon = picture(land, "dragon", Art.dragon, 3)
	local hoard = picture(land, "hoard", Art.hoard, 4)
	hoard.Position = at(-52, 190 - 17)
	dragon.Position = at(-20, 190 - 46)

	local cast = {}
	for i, c in CAST :: { any } do
		local label, pup = nil :: any, nil :: any
		if c.look then
			pup = person(land, c.look, 3, c.left)
		else
			label = Sprite.label(land, { ZIndex = 2 })
			label.Size = at(16, 16)
			Sprite.icon(label, c.icon, c.color)
		end
		local size = c.look and 24 or 16
		cast[i] = { label = label, pup = pup, look = c.look, x = c.x - size / 2, y = c.y - size + (c.look and 1 or 0), dir = c.left and -1 or 1, does = c.does, clock = c.y == 52 and (c.x > 0 and 0.9 or 0) or c.x > 0 and 1.3 or 0.5 }
	end
	-- a small star where a blow lands
	local hits = {}
	for i, h in { { -57, 42, 0 }, { -58, 96, 0.5 }, { 57, 94, 1.3 } } do
		local star = UI.new("Frame", land, { Name = "Hit", Size = UDim2.fromOffset(1, 1), Position = at(h[1], h[2]), BackgroundTransparency = 1, ZIndex = 6, Visible = false })
		for _, b in { { -3, 0, 7, 1 }, { 0, -3, 1, 7 }, { -1, -1, 3, 3 } } do
			UI.new("Frame", star, { Position = at(b[1], b[2]), Size = at(b[3], b[4]), BackgroundColor3 = hex(b[3] == 3 and 0xFFFFFF or 0xFFD36A) })
		end
		hits[i] = { star = star, clock = h[3] }
	end
	local BEAT = 1.9
	local function act(a: any, t: number, dt: number)
		local k = (t + a.clock) % BEAT
		local dx, dy = 0, 0
		local turn = (t + a.clock) // BEAT
		if a.does == "hit" then -- the blow lands when the star shows, two different ones in turn
			if a.turn ~= turn then
				a.turn = turn
				local list = Moves.list[a.look == COOK and "swing" or "heavy"]
				a.pup.act(list[turn % 2 == 0 and 1 or 2], t - k + 0.22, 5)
			end
		elseif a.does == "hurt" then
			dx = k >= 0.24 and k < 0.42 and -4 or k >= 0.42 and k < 0.56 and -2 or 0
			dy = k >= 0.24 and k < 0.36 and -3 or 0
		elseif a.does == "hop" then
			dy = (k > 0.8 and k < 0.95 or k > 1.15 and k < 1.3) and -3 or 0
		elseif a.does == "snap" then
			dx = k < 0.1 and 3 or k < 0.24 and 6 or k < 0.4 and 3 or 0
			dy = k < 0.14 and -4 or 0
		elseif a.does == "scare" then
			dx = k < 0.1 and 0 or k < 0.7 and -9 or k < 1.2 and -5 or k < 1.5 and -2 or 0
			dy = k >= 0.06 and k < 0.24 and -5 or 0
		end
		if a.pup then
			a.pup.run = a.does == "scare" and (k > 0.7 and k < 1.5 or k > 0.02 and k < 0.24) and 0.8 or 0
			local spot = at(a.x + dx * a.dir, a.y + dy)
			a.pup.live(t, dt, spot.X.Offset, spot.Y.Offset, a.x * 0.37)
			if a.does == "hurt" and dx ~= 0 then
				a.pup.bend, a.pup.spread = -14, 0.8
				a.pup.pose(t, dt)
			end
		else
			a.label.Position = at(a.x + dx * a.dir, a.y + dy)
		end
	end

	-- your team, waiting in line at the shaft
	local line = {}
	local p = State.p
	for _, uid in p.teams[p.team].slots do
		local c = p.chars[uid]
		if c then
			table.insert(line, { pup = person(land, Characters.get(c.id).look, 7, false, c.v, State.look(c)) })
		end
	end
	if #line == 0 then
		for i, look in QUEUE do
			line[i] = { pup = person(land, look, 7) }
		end
	end
	for i, h in line :: { any } do
		h.x = -26 - i * 21
		h.from = h.x - 150
	end

	-- the title
	local lx, ly = mid - math.floor(Art.LOGO.w / 2), math.max(math.floor(bt / q) + 2, math.floor((above - 30 - Art.LOGO.h) * 0.45))
	local logo = UI.new("Frame", stage, { Name = "Logo", Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 1, ZIndex = 20 })
	local parts = {}
	for i, part in Art.logo() do
		local label = picture(logo, "logo" .. i, function()
			return part.grid
		end, part.side and 1 or 2)
		parts[i] = { label = label, x = part.x, y = part.y, w = part.grid.w, side = part.side, when = part.side and SWORD or WORDS + (i - 1) * 0.24, landed = false }
	end

	local flash = UI.new("Frame", stage, { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = hex(0xFFF6DC), BackgroundTransparency = 1, ZIndex = 40 })
	local dark = UI.new("Frame", stage, { Name = "Dark", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.night, ZIndex = 39 })

	-- the two buttons
	local small = safeH < 450
	local play: () -> ()
	local bar, bh = buttons(stage, mid * q, bt + safeH, small, function()
		play()
	end)

	-- time -----------------------------------------------------------------------------------
	local bottom = above + Art.DEPTH - rows - 1 -- how far down the camera can go
	local clock = (params.menu or not UI.motion) and READY + 1 or 0
	local quiet = clock > 0
	params.menu = true
	local leaving: number? = nil
	local shake = 0
	local roared = quiet

	local function frame(dt: number)
		dt = math.min(dt, 0.05)
		clock += dt
		local t = clock
		if leaving then
			leaving += dt
		end
		local down = 0
		if t < OPEN + RISE then
			down = bottom * (1 - ease((t - OPEN) / RISE))
		end
		if leaving then
			down = bottom * math.clamp((leaving - 0.55) / 0.95, 0, 1) ^ 2
		end
		shake = math.max(shake - dt * 9, 0)
		local jolt = shake > 0 and (math.floor(t * 30) % 2 == 0 and 1 or -1) * math.ceil(shake) or 0
		-- the camera moves by screen pixels, or the climb would stutter
		local view = math.floor(down * px + 0.5) / px
		land.Position = UDim2.fromOffset(mid * q, (above - view + jolt) * q)
		far.Position = UDim2.fromOffset(0, (above - 66 - math.floor(view * 0.4)) * q)
		near.Position = UDim2.fromOffset(0, (above - 56 - math.floor(view * 0.7)) * q)
		dark.BackgroundTransparency = math.clamp(t / 0.45, 0, 1)
		for _, c in clouds do
			local x = (c.x * (cols + c.w) + t * c.v) % (cols + c.w) - c.w
			c.label.Position = at(x, c.y - view * 0.3)
		end

		-- the title: two words drop, then the sword goes in from the side
		for i, l in parts do
			local k = (t - l.when) / 0.2
			local x, y = 0, 0
			if k < 1 then
				local left = 1 - math.clamp(k, 0, 1) ^ 2
				if l.side then
					x = -left * (lx + l.w)
				else
					y = -left * (ly + 70)
				end
			elseif not l.landed then
				l.landed = true
				if not quiet then
					shake = l.side and 3 or 1.5
					if l.side then
						Sfx.play("slash", 0.8, 2)
						Sfx.play("heavy", 0.8, 1.4)
						UI.burst(stage, (lx + l.x + l.w - 6) * q, (ly + l.y + 11) * q, hex(0xF4F8F6), 14, 260)
					else
						Sfx.play("land", 0.75 + i * 0.1, 1.5)
					end
				end
			elseif not l.side then
				local b = t - SWORD - 0.2 -- the words jump when the sword hits
				y = b > 0 and b < 0.06 and 1 or b >= 0.06 and b < 0.14 and -2 or 0
			end
			l.label.Visible = k > 0
			l.label.Position = at(l.x + x, l.y + y)
		end
		logo.Position = at(lx, ly - (leaving and view * 1.2 or 0))

		-- the line of people
		for i, h in line :: { any } do
			local k = math.clamp((t - OPEN - RISE * 0.62 - i * 0.05) / 1.15, 0, 1)
			local x, y = h.from + (h.x - h.from) * k, 0
			h.pup.run = k > 0 and k < 1 and 1 or 0
			if k >= 1 and not leaving and t > (h.show or READY + i * 0.9) then -- somebody warms up
				h.show = t + 5 + math.random() * 5
				h.pup.act(h.pup.held and math.random() < 0.7 and Moves.ready or Moves.cheers[4], t)
			end
			if leaving then
				local run = -h.x / 210
				local s = leaving - (i - 1) * 0.02
				if s > 0 and s < run then
					x, y = h.x + s * 210, 0
					h.pup.run = 1
				elseif s >= run then -- over the edge
					local f = s - run
					x, y = 0, math.min(-60 * f + 420 * f * f, 200)
					h.pup.run = 0.6
				end
			end
			local spot = at(x - 12, y - 23)
			h.pup.live(t, dt, spot.X.Offset, spot.Y.Offset, i * 0.8)
		end

		-- down below
		if UI.motion then
			for _, a in cast do
				act(a, t, dt)
			end
			for _, h in hits do
				local k = (t + h.clock) % BEAT
				h.star.Visible = k >= 0.2 and k < 0.3
			end
			dragon.Position = at(-20, 190 - 46 + (t % 2.4 < 1.1 and 0 or 1))
			for i, pair in flames do
				local first = math.floor(t * 6 + i * 0.7) % 2 == 0
				pair[1].Visible, pair[2].Visible = first, not first
			end
		end
		if not roared and t > 0.35 then
			roared = true
			Sfx.play("ult", 0.6, 0.8)
			for n = 0, 3 do
				task.delay(n * 0.07, function()
					if ctx.alive() then
						UI.burst(land, 27 * q, 158 * q, hex(n % 2 == 0 and 0xE8622A or 0xFFB93A), 8, 220)
					end
				end)
			end
		end

		local up = ease((t - READY) / 0.3)
		bar.Position = UDim2.fromOffset(bar.Position.X.Offset, bt + safeH - (bh + (small and 14 or 24)) * up)
		bar.Visible = not leaving and up > 0
		flash.BackgroundTransparency = leaving and 1 - math.clamp((leaving - 1.3) / 0.25, 0, 1) or 1
	end
	for _, a in cast do
		act(a, 1.7, 0)
	end
	frame(0)
	ctx.track(RunService.RenderStepped:Connect(frame))

	function play()
		if leaving then
			return
		end
		if not UI.motion then
			App.go("Home")
			return
		end
		leaving = 0
		Sfx.play("claim")
		task.delay(0.35, Sfx.play, "jump")
		task.delay(0.9, Sfx.play, "swing", 0.6, 1.4)
		task.wait(1.5)
		if ctx.alive() then
			App.go("Home")
		end
	end

	-- a tap during the opening skips it
	local function skip()
		if clock < READY then
			quiet, roared, clock = true, true, READY
		end
	end
	taps(ctx, stage, function()
		return clock >= READY
	end, skip, play)
end

-- The list of profiles. onPlay: the one that is already open was chosen.
function Screen.pick(onPlay: () -> ())
	local Profiles = App.screen("Profiles")
	UI.modal({ title = "CHOOSE A PROFILE", w = 520, h = 348 }, function(body, close)
		local note = UI.text(body, "Loading...", { 0, 0, 0, 0 }, { size = 17, align = "c", color = Theme.muted })
		local ok, data = State.request("profile.list")
		if not body.Parent then
			return
		elseif not ok then
			note.Text = "The list could not be loaded. Try again in a moment."
			return
		end
		note:Destroy()
		local list = UI.scroll(body, { 0, 0, 0, 0 }, { auto = false })
		for i = 1, data.count do
			local info = data.list[i]
			local open = i == data.open
			local row = UI.panel(list, { 0, (i - 1) * 62, -12, 56 }, { color = info and Theme.raised or Theme.panel, edge = open and Theme.gold or nil, notch = 2 })
			UI.icon(row, not info and "plus" or info.iron and "iron" or "team", not info and 0x6E6A80 or info.iron and 0xB4BDCC or 0x4FA4F7, { 12, "c", 34, 34 })
			UI.text(row, "Profile " .. i .. (info and info.iron and ", ironman" or ""), { 58, 8, -140, 20 }, { size = 18, font = "bold", color = info and Theme.text or Theme.muted })
			local line = "Empty. Start fresh here."
			if info then
				line = info.heroes == 0 and "New game" or "Level " .. info.level .. ", " .. UI.short(info.heroes) .. (info.heroes == 1 and " hero" or " heroes")
			end
			UI.text(row, line, { 58, 29, -140, 18 }, { size = 15, color = Theme.muted, trunc = true })
			UI.button(row, { -9, 9, 116, 38 }, { text = info and "PLAY" or "NEW", name = "Play" .. i, size = 10, kind = open and "primary" or info and "good" or "plain", onClick = function()
				close()
				if open then
					onPlay()
				elseif info then
					Profiles.change("profile.open", { slot = i })
				else
					Profiles.create(i)
				end
			end })
		end
		list.CanvasSize = UDim2.fromOffset(0, data.count * 62)
	end)
end

return Screen
