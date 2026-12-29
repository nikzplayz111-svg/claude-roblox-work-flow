--!strict
--[[
	The start screen: the title crashes down in front of a dungeon gate, your team runs up to it,
	a tap brings the profiles, and PLAY sends the team through the gate.
	params.menu: straight to the profiles (after the window changed size).
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Scene = require(Client.Scene)
local Sprite = require(Client.Sprite)
local Smithy = require(Client.Smithy)
local Sfx = require(Client.Sfx)
local Characters = require(RS.CharacterData.Characters)

local Screen = { title = "PIXEL RAID", bare = true, song = "menu" }
local hex = Theme.hex

local NIGHT = { i = 3, seed = 21, palette = { 0x0D0A1C, 0x35265C, 0x1C1733, 0x2B2640, 0x2A2148 }, scenery = "spikes", weather = "embers" }
local DRAGON = "beast=dragon c=violet/navy"
local BAT = "beast=bat c=black/violet"
local STAND_INS = { "captain_ada", "theo", "sumi", "solace", "velvet" } -- before you have a team

-- the title, in blocks -------------------------------------------------------------------
local LETTERS: { [string]: { string } } = {
	P = { "11111.", "11..11", "11..11", "11111.", "11....", "11....", "11...." },
	I = { "1111", ".11.", ".11.", ".11.", ".11.", ".11.", "1111" },
	X = { "11..11", "11..11", ".1111.", "..11..", ".1111.", "11..11", "11..11" },
	E = { "111111", "11....", "11....", "11111.", "11....", "11....", "111111" },
	L = { "11....", "11....", "11....", "11....", "11....", "11....", "111111" },
	R = { "11111.", "11..11", "11..11", "11111.", "1111..", "11.11.", "11..11" },
	A = { ".1111.", "11..11", "11..11", "111111", "11..11", "11..11", "11..11" },
	D = { "1111..", "11.11.", "11..11", "11..11", "11..11", "11.11.", "1111.." },
}
local ICE = { 0xFFFFFF, 0xF2F6FF, 0xDCE6FA, 0xBFD0F2, 0x9FB6E6, 0x7F98D2, 0x647CB8 }
local GOLD = { 0xFFF6B8, 0xFFE874, 0xFFD23C, 0xF9B52C, 0xEB9322, 0xD2731E, 0xB0561C }

local function letter(parent: Instance, ch: string, x: number, u: number, ramp: { number }, side: number): Frame
	local g = UI.new("Frame", parent, { Name = ch, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(#LETTERS[ch][1] * u, 7 * u), BackgroundTransparency = 1 })
	local function block(bx: number, by: number, w: number, h: number, color: Color3, z: number)
		UI.new("Frame", g, { Position = UDim2.fromOffset(math.floor(bx * u), math.floor(by * u)), Size = UDim2.fromOffset(math.ceil(w * u), math.ceil(h * u)), BackgroundColor3 = color, ZIndex = z })
	end
	local rows = LETTERS[ch]
	for y, row in rows do
		local at = 1
		while at <= #row do
			local from, to = row:find("1+", at)
			if not from or not to then
				break
			end
			local bx, w = from - 1, to - from + 1
			block(bx - 0.5, y - 1.5, w + 1, 2.7, Theme.ink, 1)
			block(bx, y - 0.4, w, 1, hex(side), 2)
			block(bx, y - 1, w, 1, hex(ramp[y]), 3)
			for i = from, to do
				-- light along every upper edge
				if y == 1 or rows[y - 1]:sub(i, i) ~= "1" then
					block(i - 1, y - 1, 1, 0.3, Theme.lighter(hex(ramp[y]), 0.65), 4)
				end
			end
			at = to + 1
		end
	end
	return g
end

-- the gate ---------------------------------------------------------------------------------
-- 44 blocks wide, 50 high. Returns open(k), 0 shut to 1 open, and light(k).
local function gate(parent: Instance, x: number, y: number, u: number, z: number): any
	local STONE, LIGHT, DARK = 0x5E5878, 0x7C7599, 0x433E5A
	local _, box = Smithy.brush(parent, x, y, u, z)
	Smithy.solid(box, { { 0, 8, 10, 38, STONE }, { 34, 8, 10, 38, STONE }, { 8, 0, 28, 12, STONE }, { 13, -4, 18, 5, STONE }, { -2, 5, 14, 4, LIGHT }, { 32, 5, 14, 4, LIGHT }, { -3, 43, 15, 4, LIGHT }, { 32, 43, 15, 4, LIGHT } })
	box(10, 9, 24, 38, 0x07050F)
	local hall = UI.new("Frame", parent, { Name = "Hall", Position = UDim2.fromOffset(x + 10 * u, y + 9 * u), Size = UDim2.fromOffset(24 * u, 38 * u), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = z })
	local rays = {}
	for i = 1, 5 do
		rays[i] = UI.new("Frame", hall, { Position = UDim2.fromOffset(i * 2 * u, (3 + i * 5) * u), Size = UDim2.fromOffset((24 - i * 4) * u, (35 - i * 5) * u), BackgroundColor3 = hex(0xB46CFF) })
	end
	-- the iron bars
	local bars = UI.new("Frame", hall, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 })
	local function iron(bx: number, by: number, w: number, h: number, color: number)
		UI.new("Frame", bars, { Position = UDim2.fromOffset(bx * u, by * u), Size = UDim2.fromOffset(w * u, h * u), BackgroundColor3 = hex(color) })
	end
	for i = 0, 5 do
		iron(1 + i * 4, 0, 2, 36, 0x34313F)
		iron(1 + i * 4, 0, 0.7, 36, 0x6C687A)
		iron(1.5 + i * 4, 36, 1, 2, 0x34313F)
	end
	for _, by in { 8, 18, 28 } do
		iron(0, by, 24, 1.6, 0x34313F)
		iron(0, by, 24, 0.5, 0x6C687A)
	end
	-- round the opening off, then joints and light on the stones
	for _, s in { { 10, 9, 5, 2 }, { 29, 9, 5, 2 }, { 10, 11, 3, 2 }, { 31, 11, 3, 2 }, { 10, 13, 1, 3 }, { 33, 13, 1, 3 } } do
		UI.new("Frame", hall, { Position = UDim2.fromOffset((s[1] - 10) * u, (s[2] - 9) * u), Size = UDim2.fromOffset(s[3] * u, s[4] * u), BackgroundColor3 = hex(DARK), ZIndex = 3 })
	end
	for i, py in { 14, 20, 26, 32, 38 } do
		for _, px in { 0, 34 } do
			box(px, py, 10, 0.7, DARK)
			box(px + (i % 2 == 0 and 3 or 6), py - 5.3, 0.7, 5.3, DARK)
			box(px, py + 0.7, 10, 0.5, LIGHT)
		end
	end
	for _, s in { { 0, 9, 1, 34 }, { 34, 9, 1, 34 }, { 13, -4, 18, 1 }, { 8, 0, 5, 1 }, { 31, 0, 5, 1 }, { -2, 5, 14, 1 }, { 32, 5, 14, 1 }, { -3, 43, 15, 1 }, { 32, 43, 15, 1 } } do
		box(s[1], s[2], s[3], s[4], 0x9A93B8)
	end
	UI.icon(parent, "skull", 0xE8E0D0, { x + 17 * u, y - 3 * u, 10 * u, 10 * u }, { ZIndex = z + 1 })
	local function light(k: number)
		for i, r in rays do
			r.BackgroundTransparency = math.clamp(1 - k * (0.05 + i * 0.035), 0, 1)
		end
	end
	light(1)
	return { light = light, open = function(k: number)
		bars.Position = UDim2.fromOffset(0, math.floor(-36 * u * k))
	end }
end

function Screen.build(ctx: any, params: any)
	local root, safeW, safeH = ctx.root, ctx.W, ctx.H
	local small = safeH < 450
	-- the picture runs on beside a phone's notch; buttons and words stay clear of it
	local bl, bt, br, bb = UI.bleed(true)
	ctx.track(function()
		UI.bleed(false)
	end)
	local W, H = safeW + bl + br, safeH + bt + bb
	local stage = UI.frame(root, { 0, 0, 0, 0 }, hex(NIGHT.palette[1]), { ClipsDescendants = true })
	stage.Position, stage.Size = UDim2.fromOffset(-bl, -bt), UDim2.fromOffset(W, H)
	local world = UI.frame(stage, { 0, 0, W, H })
	local scene = Scene.build(world, W, H, NIGHT, small and 0.8 or 0.78)
	local floorY, cx = scene.floorY, bl + math.floor(safeW / 2)

	-- the sky: moon, stars, bats
	local moonX, moonY, moonR = math.floor(W * 0.1), math.floor(H * 0.47), small and 26 or 36
	Smithy.glow(scene.root, moonX, moonY, moonR * 4, hex(0xB9A8FF), 1)(0.55)
	for _, s in { { 0.5, 1 }, { 0.8, 0.8 }, { 1, 0.5 } } do
		local mw, mh = math.floor(moonR * s[1]), math.floor(moonR * s[2])
		UI.new("Frame", scene.root, { Position = UDim2.fromOffset(moonX - mw, moonY - mh), Size = UDim2.fromOffset(mw * 2, mh * 2), BackgroundColor3 = hex(0xF1EAD2), ZIndex = 1 })
	end
	for _, s in { { -0.45, -0.3, 0.4 }, { 0.2, 0.15, 0.5 }, { -0.2, 0.45, 0.25 } } do
		UI.new("Frame", scene.root, { Position = UDim2.fromOffset(moonX + s[1] * moonR, moonY + s[2] * moonR), Size = UDim2.fromOffset(s[3] * moonR, s[3] * moonR * 0.8), BackgroundColor3 = hex(0xD8CDB0), ZIndex = 1 })
	end
	local r = Random.new(4)
	local stars = {}
	for i = 1, 34 do
		stars[i] = UI.new("Frame", scene.root, { Position = UDim2.fromOffset(r:NextInteger(0, math.floor(W)), r:NextInteger(0, math.floor(floorY * 0.6))), Size = UDim2.fromOffset(i % 4 == 0 and 4 or 2, i % 4 == 0 and 4 or 2), BackgroundColor3 = hex(0xE8E2FF), ZIndex = 1 })
	end
	local bats = {}
	for i = 1, 3 do
		local art = Sprite.label(scene.root, { ZIndex = 2 })
		art.Size = UDim2.fromOffset(34, 34)
		Sprite.character(art, BAT, "Normal", 0, "silhouette", i == 2)
		bats[i] = { art = art, y = floorY * (0.2 + i * 0.13), v = (i == 2 and -1 or 1) * (40 + i * 14), p = i * 0.37 }
	end

	-- the dragon behind the gate
	local ds = small and 264 or 336
	local dragonLight = Smithy.glow(world, cx + 20, floorY - math.floor(ds * 0.5), math.floor(ds * 0.8), hex(0x9A4DFF), 3)
	local dragon = Sprite.label(world, { ZIndex = 4 })
	dragon.Size = UDim2.fromOffset(ds, ds)
	Sprite.character(dragon, DRAGON, "Normal", 0)
	local dusk = Smithy.glow(world, cx + 10, floorY, math.floor(ds * 0.62), hex(NIGHT.palette[1]), 4) -- its feet are lost in the dark
	local eye = UI.new("Frame", dragon, { Position = UDim2.fromScale(17 / 24, 6 / 24), Size = UDim2.fromScale(1 / 24, 1 / 24), BackgroundColor3 = hex(0xFFE25A), ZIndex = 3 })
	local dragonX, dragonY = cx - math.floor(ds * 0.42), floorY - math.floor(ds * 0.93)
	dusk(1.3)

	-- the gate and its torches
	local u = 4
	local gx, gy = cx - 22 * u, floorY + 10 - 47 * u
	local door = gate(world, gx, gy, u, 5)
	for _, tx in { gx + 5 * u - 7, gx + 39 * u - 7 } do
		Smithy.glow(world, tx + 7, gy + 19 * u, 74, hex(0xFF9A3A), 6)(0.8)
		UI.torch(world, tx, gy + 17 * u, 7)
	end
	local hallLight = Smithy.glow(world, cx, floorY + 6, 150, hex(0xB46CFF), 6)

	-- your team, or five others while you have none
	local size = small and 84 or 108
	local party = {}
	local team = State.p.teams[State.p.team]
	for i, uid in team.slots do
		local c = State.p.chars[uid]
		if c then
			table.insert(party, { look = Characters.get(c.id).look, v = c.v, stage = State.look(c) })
		end
	end
	if #party == 0 then
		for i, id in STAND_INS do
			local def = Characters.get(id)
			if def then
				table.insert(party, { look = def.look, v = "Normal", stage = 0 })
			end
		end
	end
	for i, h in party :: { any } do
		local right = i % 2 == 0
		local n = math.floor((i - 1) / 2)
		h.x = cx + (right and 1 or -1) * (22 * u + size * 0.56 + n * size * 0.74)
		h.y = floorY + (n % 2 == 0 and 40 or 24) * (small and 0.7 or 1)
		h.from = right and W + size or -size
		h.wait = i * 0.09
		h.shadow = UI.frame(world, { 0, 0, math.floor(size * 0.6), 8 }, Theme.ink, { BackgroundTransparency = 0.55, ZIndex = 8 })
		h.art = Sprite.label(world, { ZIndex = n % 2 == 0 and 11 or 9 })
		Sprite.character(h.art, h.look, h.v, h.stage, nil, right)
	end
	local function stand(h: any, x: number, lift: number, scale: number)
		local s = math.floor(size * scale)
		h.art.Size = UDim2.fromOffset(s, s)
		h.art.Position = UDim2.fromOffset(math.floor(x - s / 2), math.floor(h.y - s - lift))
		h.shadow.Position = UDim2.fromOffset(math.floor(x - size * 0.3), math.floor(h.y - 6))
	end

	-- the title
	local lu = math.floor(math.min(safeW * 0.8 / 60, safeH * 0.2 / 8))
	local logoW, logoY = 60 * lu, bt + math.floor(safeH * (small and 0.09 or 0.1))
	local logo = UI.new("Frame", stage, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(cx, logoY), Size = UDim2.fromOffset(logoW, 7 * lu), BackgroundTransparency = 1, ZIndex = 20 })
	local logoScale = UI.new("UIScale", logo)
	local letters = {}
	local at = 0
	for i, ch in { "P", "I", "X", "E", "L", " ", "R", "A", "I", "D" } do
		if ch == " " then
			at += 2 * lu
		else
			table.insert(letters, { g = letter(logo, ch, at, lu, i <= 5 and ICE or GOLD, i <= 5 and 0x35457E or 0x6E2F16), x = at, w = #LETTERS[ch][1] * lu, landed = false })
			at += (#LETTERS[ch][1] + 1) * lu
		end
	end
	local slash = UI.new("Frame", stage, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, logoY + 3.5 * lu), Size = UDim2.fromOffset(0, 6), Rotation = -7, BackgroundColor3 = Theme.text, Visible = false, ZIndex = 24 })
	local flash = UI.frame(stage, { 0, 0, 0, 0 }, Theme.text, { BackgroundTransparency = 1, ZIndex = 40 })
	local dark = UI.frame(stage, { 0, 0, 0, 0 }, Theme.night, { ZIndex = 39 })
	local tapText = UI.text(stage, "TAP TO START", { bl, bt + safeH - (small and 44 or 62), safeW, 24 }, { font = "title", size = small and 16 or 18, align = "c", stroke = 3, z = 22, color = Theme.text })
	tapText.Visible = false

	-- what happens when -----------------------------------------------------------------------
	local FALL, LAND = 0.5, 0.3
	local SLASH = FALL + #letters * 0.09 + LAND + 0.12
	local RUN, READY = SLASH + 0.15, SLASH + 1.35
	local mode = "intro" -- intro, title, menu, leave
	local clock = (params.menu or not UI.motion) and READY or 0
	local quiet = clock > 0
	local slashed, shake = quiet, 0
	local left = 0 -- how far the team is through the gate
	local nextFire = READY + 3
	dark.BackgroundTransparency = quiet and 1 or 0
	local menu: () -> ()

	local function frame(dt: number)
		dt = math.min(dt, 0.05)
		clock += dt
		local t = clock
		dark.BackgroundTransparency = math.clamp(t / 0.6, 0, 1)
		-- sky
		for i, s in stars do
			s.BackgroundTransparency = 0.45 + 0.4 * math.sin(t * 1.7 + i * 1.9)
		end
		for _, b in bats do
			local span = W + 80
			local x = (b.p * span + b.v * t) % span - 40
			b.art.Position = UDim2.fromOffset(math.floor(x), math.floor(b.y + math.sin(t * 5 + b.p * 9) * 9))
		end
		scene.pan(math.sin(t * 0.25) * 14)
		-- dragon
		local up = 1 - (1 - math.clamp((t - 0.3) / 1.4, 0, 1)) ^ 3
		dragon.Position = UDim2.fromOffset(dragonX, math.floor(dragonY + (1 - up) * ds * 0.6 + math.sin(t * 1.4) * 4))
		dragonLight(up * (0.75 + math.sin(t * 2) * 0.12))
		eye.Visible = t > SLASH and t % 4.3 > 0.14
		-- letters
		for i, l in letters do
			local k = (t - FALL - i * 0.09) / LAND
			local y = 0
			if k < 1 then
				y = -(1 - math.clamp(k, 0, 1) ^ 2) * (logoY + 9 * lu)
			else
				if not l.landed then
					l.landed = true
					if not quiet then
						Sfx.play("land", 0.8 + i * 0.05, 1.1)
						UI.burst(stage, cx - logoW / 2 + l.x + l.w / 2, logoY + 7 * lu, i <= 5 and hex(0xBFD0F2) or Theme.gold, 6, 170)
						shake = math.max(shake, 4)
					end
				end
				local b = (k - 1) * LAND
				y = b < 0.24 and -math.sin(b / 0.24 * math.pi) * lu * 0.9 or 0
				-- now and then a wave runs through the title
				local wave = (t - READY) % 5 - i * 0.07
				if mode ~= "intro" and wave > 0 and wave < 0.3 then
					y = -math.sin(wave / 0.3 * math.pi) * lu * 0.7
				end
			end
			l.g.Position = UDim2.fromOffset(l.x, math.floor(y))
		end
		-- the cut
		if not slashed and t > SLASH then
			slashed = true
			shake = 9
			Sfx.play("slash", 0.8, 2.2)
			Sfx.play("thunder", 1, 1.2)
			UI.burst(stage, cx, logoY + 4 * lu, Theme.gold, 34, 420)
		end
		local c = (t - SLASH) / 0.26
		slash.Visible = not quiet and c > 0 and c < 1
		if slash.Visible then
			slash.Size = UDim2.fromOffset(math.floor(logoW * 1.25 * math.min(c * 2.4, 1)), math.max(math.floor(10 * (1 - c)), 2))
		end
		flash.BackgroundTransparency = mode == "leave" and 1 - math.clamp((left - 0.75) / 0.4, 0, 1) * 0.85 or quiet and 1 or c > 0 and math.clamp(0.25 + c * 0.75, 0, 1) or 1
		-- the team
		if mode == "leave" then
			left += dt
		end
		for i, h in party :: { any } do
			local k = math.clamp((t - RUN - h.wait) / 0.85, 0, 1)
			if mode == "leave" and left > 0.3 then
				local go = math.clamp((left - 0.3 - h.wait * 0.8) / 0.5, 0, 1)
				stand(h, h.x + (cx - h.x) * go, math.abs(math.sin(left * 18 + i)) * 8 + go * 14, 1 - go * 0.45)
				h.art.Visible, h.shadow.Visible = go < 1, go < 1
			else
				local ease = 1 - (1 - k) ^ 2
				stand(h, h.from + (h.x - h.from) * ease, k < 1 and math.abs(math.sin(t * 15 + i)) * 9 or math.sin(t * 3 + i * 1.3) > 0.2 and 3 or 0, 1)
			end
		end
		door.open(mode == "leave" and math.clamp(left / 0.35, 0, 1) or 0)
		local glow = mode == "leave" and 1 + math.min(left * 2.6, 3) or 1 + math.sin(t * 2.2) * 0.25
		door.light(glow)
		hallLight(0.35 * glow)
		-- the dragon breathes
		if t > nextFire and mode ~= "leave" then
			nextFire = t + 6 + math.random() * 3
			for n = 0, 3 do
				task.delay(n * 0.09, function()
					if ctx.alive() then
						local mx, my = dragon.Position.X.Offset + ds * 0.97, dragon.Position.Y.Offset + ds * 0.4
						UI.burst(world, mx, my, n % 2 == 0 and hex(0xFF8A2A) or hex(0xB46CFF), 9, 260)
					end
				end)
			end
			if mode == "title" then
				Sfx.play("ult", 0.7, 0.5)
			end
		end
		shake = math.max(shake - dt * 26, 0)
		local s = UI.motion and math.floor(shake) or 0
		world.Position = UDim2.fromOffset(math.random(-1, 1) * s, math.random(-1, 1) * s)
		if mode == "intro" and t >= READY then
			mode = "title"
		end
		tapText.Visible = mode == "title" and t % 1.1 < 0.75
	end
	ctx.track(RunService.RenderStepped:Connect(frame))

	-- through the gate --------------------------------------------------------------------------
	local function play()
		if mode == "leave" then
			return
		end
		mode = "leave"
		Sfx.play("open", 0.6, 2)
		Sfx.play("heavy", 0.7, 1.4)
		for _, g in stage:GetChildren() do
			if g.Name == "Menu" then
				g:Destroy()
			end
		end
		task.wait(UI.motion and 0.35 or 0)
		if UI.motion then
			Sfx.play("jump")
			task.wait(0.55)
		end
		Sfx.play("magic", 0.6, 2)
		task.wait(UI.motion and 0.2 or 0)
		if ctx.alive() then
			App.go("Home")
		end
	end

	-- the profiles --------------------------------------------------------------------------------
	local data: any = nil
	local asked = false
	task.spawn(function()
		local ok, res = State.request("profile.list", nil, true)
		data, asked = ok and res or nil, true
	end)
	function menu()
		if mode == "menu" or mode == "leave" then
			return
		end
		mode = "menu"
		params.menu = true
		local fast = UI.motion and 0.3 or 0
		UI.tween(logoScale, fast, { Scale = small and 0.55 or 0.66 }, Enum.EasingStyle.Back)
		UI.tween(logo, fast, { Position = UDim2.fromOffset(cx, bt + (small and 14 or 24)) })
		local box = UI.new("Frame", stage, { Name = "Menu", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 21 })
		local shade = UI.frame(box, { 0, 0, 0, 0 }, Theme.ink, { BackgroundTransparency = 1, ZIndex = 0 })
		UI.tween(shade, fast, { BackgroundTransparency = 0.45 })
		logo.ZIndex = 22
		local top = bt + (small and 14 or 24) + math.floor(8.5 * lu * (small and 0.55 or 0.66)) + 8
		UI.text(box, "WHO IS PLAYING?", { bl, top, safeW, 18 }, { font = "title", size = small and 12 or 14, align = "c", color = Theme.gold, stroke = 2 })
		while not asked and ctx.alive() do
			task.wait()
		end
		if not ctx.alive() then
			return
		elseif not data then
			play() -- no list, but the open profile is here: just play
			return
		end
		local Profiles = App.screen("Profiles")
		local rows = math.ceil(data.count / 3)
		top += 28
		local room = bt + safeH - top - 12
		local cw = math.min(math.floor((safeW - 48) / 3), 262)
		local ch = math.min(math.floor(room / rows) - 8, 204)
		local x0, y0 = bl + math.floor((safeW - 3 * cw - 24) / 2), top + math.floor((room - rows * (ch + 10)) * 0.4)
		local tight = ch < 160
		for i = 1, data.count do
			local info = data.list[i]
			local open = i == data.open
			local iron = info and info.iron
			local fresh = info and info.heroes == 0 and info.level <= 1
			local y = y0 + (i - 1) // 3 * (ch + 10)
			local card = UI.panel(box, { x0 + (i - 1) % 3 * (cw + 12), y, cw, ch }, { color = info and Theme.panel or Theme.slot, edge = open and Theme.gold or iron and hex(0xB4BDCC) or Theme.trim, notch = 4 })
			if UI.motion and not quiet then
				local goal = card.Position
				card.Position = goal + UDim2.fromOffset(0, H - y + 20)
				task.delay((i - 1) * 0.07, function()
					UI.tween(card, 0.32, { Position = goal }, Enum.EasingStyle.Back)
					Sfx.play("swing", 1 + i * 0.1, 0.6)
				end)
			end
			UI.text(card, "PROFILE " .. i, { 14, 13, -60, 14 }, { font = "title", size = 11, color = info and Theme.gold or Theme.muted })
			local ps = tight and 40 or 52
			local pad = UI.panel(card, { 14, 36, ps, ps }, { color = Theme.slot, notch = 2, flat = true })
			UI.icon(pad, not info and "plus" or iron and "iron" or "team", not info and 0x74DB74 or iron and 0xB4BDCC or 0x4FA4F7, { "c", "c", ps - 14, ps - 14 })
			local tx = ps + 26
			if info then
				UI.text(card, fresh and "New game" or "Level " .. info.level, { tx, 35, -8, 22 }, { size = 20, font = "bold", trunc = true })
				UI.text(card, iron and "Ironman" or fresh and "Free cases are waiting" or info.heroes .. (info.heroes == 1 and " hero" or " heroes"), { tx, 57, -8, 18 }, { size = 15, color = iron and hex(0xB4BDCC) or Theme.muted, trunc = true })
				if not tight then
					local line = fresh and "Your adventure starts here." or (iron and info.heroes .. " heroes, " or "") .. (info.floor > 0 and "Infinity floor " .. info.floor or iron and "no Infinity yet" or "Not in Infinity yet")
					UI.text(card, line, { 14, 98, -12, 18 }, { size = 15, color = Theme.muted, trunc = true })
					if open and not fresh then
						UI.text(card, "Played last", { 14, 118, -12, 18 }, { size = 15, font = "bold", color = Theme.good })
					end
				end
			else
				UI.text(card, "Empty", { tx, 35, -8, 22 }, { size = 20, font = "bold", color = Theme.muted })
				UI.text(card, "Normal or ironman", { tx, 57, -8, 18 }, { size = 15, color = Theme.muted, trunc = true })
				if not tight then
					UI.text(card, "Start fresh. Your other profiles stay as they are.", { 14, 98, -12, 38 }, { size = 15, color = Theme.muted, wrap = true })
				end
			end
			UI.button(card, { 12, -11, -12, tight and 36 or 46 }, { text = not info and "NEW GAME" or fresh and "START" or "PLAY", name = "Play" .. i, size = 12, kind = open and "primary" or info and "good" or "plain", icon = info and "play" or nil, iconColor = open and 0x5B3A10 or 0xF6F0DE, iconSize = 20, onClick = function()
				if open then
					play()
				elseif info then
					Profiles.change("profile.open", { slot = i })
				else
					Profiles.create(i)
				end
			end })
		end
	end

	-- a tap skips the opening, the next one goes on
	local function tap()
		if mode == "intro" then
			quiet, slashed, clock = true, true, READY
		elseif mode == "title" then
			Sfx.play("claim")
			quiet = false
			menu()
		end
	end
	UI.new("TextButton", stage, { At = { 0, 0, 0, 0 }, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 19, Selectable = false, Name = "TitleTap" }).Activated:Connect(tap)
	ctx.track(UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA) then
			tap()
		end
	end))
	frame(0)
	if params.menu then
		mode = "title"
		task.spawn(menu)
	end
end

return Screen
