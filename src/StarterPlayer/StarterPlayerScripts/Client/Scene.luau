--!strict
-- Layered pixel backdrops for dungeons, with light weather.
local RunService = game:GetService("RunService")
local Theme = require(script.Parent.Theme)
local UI = require(script.Parent.UI)
local Sprite = require(script.Parent.Sprite)

local Scene = {}

local weatherStyles: { [string]: any } = {
	leaves = { n = 14, w = 5, h = 3, vx = -26, vy = 24, sway = 20, color = 0x8FD14F },
	dust = { n = 16, w = 3, h = 3, vx = 34, vy = 5, sway = 6, color = 0xF5E3BC, alpha = 0.5 },
	fog = { n = 7, w = 170, h = 16, vx = 9, vy = 0, sway = 4, color = 0xCFE0F0, alpha = 0.88 },
	snow = { n = 26, w = 3, h = 3, vx = -12, vy = 36, sway = 14, color = 0xFFFFFF },
	embers = { n = 18, w = 3, h = 3, vx = 8, vy = -34, sway = 12, color = 0xF0833A },
	rain = { n = 26, w = 2, h = 12, vx = -40, vy = 330, sway = 0, color = 0x9FD8FF, alpha = 0.5 },
	clouds = { n = 5, w = 90, h = 30, vx = -14, vy = 0, sway = 0, color = 0xFFFFFF, sprite = "cloud" },
	bubbles = { n = 18, w = 4, h = 4, vx = 3, vy = -26, sway = 10, color = 0xBFEFFF, alpha = 0.45 },
	stars = { n = 26, w = 3, h = 3, vx = -5, vy = 0, sway = 0, color = 0xFFFFFF, twinkle = true },
}

--[[ Fills parent. horizon = share of the height above the floor. Returns a table with
	root and floorY (pixels). calm = no weather. ]]
function Scene.build(parent: Instance, w: number, h: number, dungeon: any, horizon: number?, calm: boolean?): any
	local hex = Theme.hex
	local pal = dungeon.palette
	local root = UI.frame(parent, { 0, 0, 0, 0 }, hex(pal[1]), { ClipsDescendants = true, Name = "Scene", ZIndex = 0 })
	local floorY = math.floor(h * (horizon or 0.52))
	-- sky bands
	for i = 1, 4 do
		UI.frame(root, { 0, floorY - (5 - i) * floorY * 0.17, 0, floorY * 0.17 + 1 }, hex(pal[1]):Lerp(hex(pal[2]), i * 0.22))
	end
	local rng = Random.new((dungeon.seed or dungeon.i) * 77)
	-- far silhouettes, then near scenery
	local layers = {}
	local function row(size: number, y: number, step: number, c1: any, c2: any, fade: number, z: number)
		local layer = UI.frame(root, { 0, 0, 0, floorY + 8 }, nil, { ZIndex = z })
		table.insert(layers, layer)
		local x = -rng:NextInteger(0, 60)
		while x < w do
			local s = size * rng:NextNumber(0.8, 1.2)
			local art = Sprite.label(layer, { ZIndex = z, ImageTransparency = fade })
			UI.at(art, { math.floor(x), math.floor(y - s + 4), math.floor(s), math.floor(s) })
			Sprite.scene(art, dungeon.scenery, c1, c2, false, rng:NextInteger(0, 1) == 1)
			art.ScaleType = Enum.ScaleType.Fit
			x += step * rng:NextNumber(0.75, 1.3)
		end
	end
	local far = hex(pal[2]):Lerp(hex(pal[3]), 0.35)
	row(floorY * 0.62, floorY, floorY * 0.42, far, far, 0, 1)
	row(floorY * 0.92, floorY + 5, floorY * 0.95, pal[3], pal[5], 0, 2)
	-- floor
	local floor = UI.frame(root, { 0, floorY, 0, 0 }, hex(pal[4]), { ZIndex = 3 })
	UI.frame(floor, { 0, 0, 0, 4 }, Theme.lighter(hex(pal[4]), 0.25))
	local depth = h - floorY
	local y, gap = 12, 12
	while y < depth do
		local shade = Theme.darker(hex(pal[4]), 0.12)
		UI.frame(floor, { 0, y, 0, 3 }, shade)
		local x = rng:NextInteger(0, 50)
		while x < w do
			UI.frame(floor, { x, y - gap + 3, 3, gap - 3 }, shade)
			x += math.floor(gap * rng:NextNumber(3, 6))
		end
		gap = math.floor(gap * 1.35)
		y += gap
	end
	for _ = 1, 10 do
		UI.frame(floor, { rng:NextInteger(0, math.floor(w)), rng:NextInteger(8, math.max(math.floor(depth) - 6, 9)), 6, 3 }, hex(pal[5]):Lerp(hex(pal[4]), 0.5))
	end

	-- weather
	local style = not calm and not UI.low and weatherStyles[dungeon.weather] or nil
	local bits = {}
	if style then
		for i = 1, UI.motion and style.n or math.ceil(style.n / 3) do
			local f: any
			if style.sprite then
				f = Sprite.label(root, { ZIndex = 1, ImageTransparency = 0.25 })
				Sprite.scene(f, style.sprite, 0xE4F2FC, 0xFFFFFF)
			else
				f = UI.frame(root, { 0, 0, style.w, style.h }, hex(style.color), { ZIndex = 4, BackgroundTransparency = style.alpha or 0.15 })
			end
			f.Size = UDim2.fromOffset(style.w, style.h)
			bits[i] = { f = f, x = rng:NextNumber(0, w), y = rng:NextNumber(0, style.sprite and floorY * 0.5 or style.twinkle and floorY or h), p = rng:NextNumber(0, 6), k = rng:NextNumber(0.6, 1.3) }
		end
	end
	local t = 0
	local function place(dt: number)
		t += dt
		for _, b in bits do
			b.x += style.vx * b.k * dt
			b.y += style.vy * b.k * dt
			if b.x < -style.w then
				b.x = w
			elseif b.x > w then
				b.x = -style.w
			end
			if b.y > h then
				b.y = -style.h
			elseif b.y < -style.h then
				b.y = h
			end
			b.f.Position = UDim2.fromOffset(math.floor(b.x + math.sin(t * 1.5 + b.p) * style.sway), math.floor(b.y))
			if style.twinkle then
				b.f.BackgroundTransparency = 0.5 + 0.45 * math.sin(t * 2 + b.p)
			end
		end
	end
	place(0)
	local conn: RBXScriptConnection? = nil
	if UI.motion and #bits > 0 then
		conn = RunService.RenderStepped:Connect(place)
		root.Destroying:Connect(function()
			if conn then
				conn:Disconnect()
			end
		end)
	end
	-- Far things move along with the camera a little, which gives the picture depth.
	local panned = 0
	local function pan(by: number)
		by = math.floor(by / 2 + 0.5) * 2
		if by ~= panned then
			panned = by
			layers[1].Position = UDim2.fromOffset(by, 0)
		end
	end
	return { root = root, floorY = floorY, pan = pan }
end

return Scene
