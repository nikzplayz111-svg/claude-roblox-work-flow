--!strict
--[[
	Faces that react. A face covers the eyes and mouth painted on a sprite and draws its own
	in the same 24 x 24 pixel grid.
		local face = Faces.attach(holder, look, variation, evo, flip)   nil if the look has no rig
		face.set("angry")   face.step(time)   each frame, for blinking and laughing
]]
local RS = game:GetService("ReplicatedStorage")
local SpriteArt = require(RS.UIAssets.SpriteArt)
local Theme = require(script.Parent.Theme)
local UI = require(script.Parent.UI)

local Faces = {}

local INK, WHITE, RED = Theme.hex(0x1A1424), Color3.new(1, 1, 1), Theme.hex(0xE0506A)

--[[ eyes = { x, y, w, h } of each painted eye; mouth = { x, y, w, h }; skin = a pixel to copy the
	face colour from; ink = colour of the features when black would not show. ]]
local HUMAN = { eyes = { { 11, 8, 1, 2 }, { 14, 8, 1, 2 } }, mouth = { 11, 11, 4, 1 }, skin = { 12, 9 } }
local RIGS: { [string]: any } = {
	treant = { eyes = { { 8, 10, 2, 2 }, { 13, 10, 2, 2 } }, mouth = { 8, 14, 7, 2 }, skin = { 11, 13 } },
	ghost = { eyes = { { 10, 8, 2, 3 }, { 15, 8, 2, 3 } }, mouth = { 11, 12, 4, 2 }, skin = { 13, 9 } },
	cat = { eyes = { { 16, 7, 1, 2 }, { 19, 7, 1, 2 } }, mouth = { 16, 10, 4, 1 }, skin = { 18, 9 } },
	dragon = { eyes = { { 16, 5, 2, 2 } }, mouth = { 18, 9, 4, 1 }, skin = { 15, 7 }, ink = 0xFFE27A, profile = true },
	mech = { eyes = { { 8, 7, 3, 1 }, { 14, 7, 3, 1 } }, mouth = { 10, 9, 5, 1 }, skin = { 12, 6 }, ink = 0xFF5AC8 },
	eye = { eyes = { { 12, 10, 2, 2 } }, skin = { 5, 10 }, iris = true },
	snake = { eyes = { { 15, 6, 1, 2 } }, mouth = { 16, 9, 3, 1 }, skin = { 14, 6 }, profile = true },
	spider = { eyes = { { 14, 16, 2, 2 }, { 17, 16, 2, 2 } }, mouth = { 15, 19, 3, 1 }, skin = { 13, 14 } },
	shroom = { eyes = { { 9, 14, 2, 2 }, { 13, 14, 2, 2 } }, mouth = { 10, 17, 4, 1 }, skin = { 12, 15 } },
	octopus = { eyes = { { 8, 9, 3, 2 }, { 13, 9, 3, 2 } }, mouth = { 10, 12, 4, 1 }, skin = { 11, 8 } },
	owl = { eyes = { { 7, 9, 2, 2 }, { 14, 9, 2, 2 } }, skin = { 6, 8 } },
	bell = { eyes = { { 9, 12, 2, 2 }, { 13, 12, 2, 2 } }, mouth = { 9, 15, 6, 1 }, skin = { 11, 13 } },
	vault = { eyes = { { 8, 8, 2, 2 }, { 14, 8, 2, 2 } }, mouth = { 8, 14, 8, 1 }, skin = { 10, 8 } },
	clock = { eyes = { { 8, 8, 2, 2 }, { 13, 8, 2, 2 } }, mouth = { 10, 12, 4, 1 }, skin = { 7, 8 } },
	penguin = { eyes = { { 13, 6, 1, 1 } }, skin = { 12, 6 }, profile = true },
	mimic = { eyes = { { 5, 13, 2, 2 }, { 14, 13, 2, 2 } }, skin = { 9, 13 }, ink = 0xFFE27A }, -- its whole front is the mouth
}

-- expression = { eyes, brows, mouth }
Faces.moods = {
	calm = { "open", nil, "flat" }, smug = { "half", nil, "grin" }, laugh = { "happy", nil, "laugh" }, angry = { "open", "down", "frown" }, rage = { "glare", "down", "roar" },
	roar = { "open", "down", "roar" }, hurt = { "shut", nil, "wavy" }, scared = { "wide", "up", "wavy" }, panic = { "wide", "up", "o" }, dizzy = { "cross", nil, "o" }, dead = { "cross", nil, "frown" },
	shock = { "wide", nil, "o" }, focus = { "half", "down", "flat" },
} :: { [string]: { any } }

local function rigOf(look: string): any
	local beast = look:match("beast=(%a+)")
	if beast then
		return RIGS[beast]
	end
	return HUMAN
end

-- Where the face is on the sprite, 0 to 1, for zoomed portraits.
function Faces.center(look: string): (number, number)
	local rig = rigOf(look)
	if not rig then
		return 0.5, 0.45
	end
	local a, b = rig.eyes[1], rig.eyes[#rig.eyes]
	return ((a[1] + b[1] + b[3]) / 2) / 24, (a[2] + 2) / 24
end

function Faces.attach(holder: Instance, look: string, variation: string?, evo: number?, flip: boolean?, z: number?): any
	local rig = rigOf(look)
	if not rig then
		return nil
	end
	local grid = SpriteArt.character(look, variation, evo)
	local c = grid.px[rig.skin[2] * grid.w + rig.skin[1] + 1]
	local skin = c >= 0 and Theme.hex(c) or INK
	local dark = skin.R + skin.G + skin.B < 0.75
	local ink = rig.ink and Theme.hex(rig.ink) or dark and Theme.hex(0xC79BFF) or INK
	local blank = dark and look:find("beast=ghost") ~= nil -- the Faceless only shows a face when it feels something
	local root = UI.frame(holder, { 0, 0, 0, 0 }, nil, { Name = "Face", ZIndex = z or 3 })
	root.Size = UDim2.fromScale(1, 1)
	local frames: { Frame } = {}
	local used = 0
	local function px(x: number, y: number, w: number, h: number, color: Color3)
		used += 1
		local f = frames[used]
		if not f then
			f = UI.frame(root, { 0, 0, 1, 1 }, color, { ZIndex = used })
			frames[used] = f
		end
		f.BackgroundColor3 = color
		f.Position = UDim2.fromScale((flip and 24 - x - w or x) / 24, y / 24)
		f.Size = UDim2.fromScale(w / 24, h / 24)
		f.Visible = true
	end

	local function eyeball(kind: string, brow: string?)
		-- The End is one giant eye: its feelings are in the lids and the pupil.
		px(10, 8, 6, 6, kind == "glare" and RED or Theme.hex(0x7FC4FF))
		if kind == "wide" then
			px(12, 10, 2, 2, INK)
		elseif kind == "cross" then
			for i = 0, 3 do
				px(11 + i, 9 + i, 1, 1, INK)
				px(14 - i, 9 + i, 1, 1, INK)
			end
		else
			px(11, 9, 4, 4, INK)
			px(12, 9, 1, 1, WHITE)
		end
		if kind == "shut" then
			px(4, 6, 15, 9, skin)
			px(5, 10, 13, 1, INK)
		elseif kind == "happy" then
			px(5, 11, 13, 5, skin)
			px(5, 11, 13, 1, INK)
		elseif kind == "half" then
			px(5, 6, 13, 4, skin)
			px(5, 9, 13, 1, INK)
		end
		if brow == "down" then
			for i = 0, 5 do
				px(6 + i, 6, 1, 1 + math.floor(i / 2), skin)
				px(17 - i, 6, 1, 1 + math.floor(i / 2), skin)
			end
			px(8, 6, 8, 1, INK)
		end
	end

	local function eye(e: { number }, side: number, kind: string)
		local x, y, w, h = e[1], e[2], e[3], e[4]
		local cx = x + (w - 1) / 2
		if kind == "open" or kind == "glare" then
			px(x, y, w, h, kind == "glare" and RED or ink)
			if w > 1 and h > 1 or kind == "glare" then
				px(x + w - 1, y, 1, 1, WHITE)
			end
		elseif kind == "half" then
			px(x - (w == 1 and 1 or 0), y + (h > 1 and 0 or -1), w + (w == 1 and 1 or 0), 1, ink)
			px(x, y + math.max(h - 1, 0), w, 1, ink)
		elseif kind == "happy" then
			px(cx - 1, y + 1, 1, 1, ink)
			px(cx, y, 1, 1, ink)
			px(cx + 1, y + 1, 1, 1, ink)
		elseif kind == "shut" then
			px(cx + side, y - 1, 1, 1, ink)
			px(cx, y, 1, 1, ink)
			px(cx + side, y + 1, 1, 1, ink)
		elseif kind == "wide" then
			px(x - (w == 1 and 1 or 0), y - 1, w + 1, h + 1, WHITE)
			px(cx, y + (h > 2 and 1 or 0), 1, 1, INK)
		elseif kind == "cross" then
			for _, o in { { -1, -1 }, { 1, -1 }, { 0, 0 }, { -1, 1 }, { 1, 1 } } do
				px(cx + o[1], y + o[2], 1, 1, ink)
			end
		end
	end

	local function mouth(kind: string, open: boolean)
		local m = rig.mouth
		local x, y, w = m[1], m[2], m[3]
		if kind == "flat" then
			px(x, y, w, 1, ink)
		elseif kind == "grin" then
			px(x - 1, y - 1, 1, 1, ink)
			px(x, y, w, 1, ink)
			px(x + w, y - 1, 1, 1, ink)
			px(x + 1, y, w - 2, 1, WHITE)
		elseif kind == "frown" then
			px(x, y, w, 1, ink)
			px(x - 1, y + 1, 1, 1, ink)
			px(x + w, y + 1, 1, 1, ink)
		elseif kind == "wavy" then
			for i = 0, w - 1 do
				px(x + i, y + i % 2, 1, 1, ink)
			end
		elseif kind == "o" then
			px(x + (w - 2) / 2, y, 2, 2, ink)
			px(x + (w - 2) / 2, y + 1, 2, 1, RED)
		elseif kind == "laugh" then
			px(x - 1, y - 1, 1, 1, ink)
			px(x + w, y - 1, 1, 1, ink)
			px(x, y - (open and 1 or 0), w, open and 3 or 1, ink)
			if open then
				px(x + 1, y - 1, w - 2, 1, WHITE)
				px(x + 1, y + 1, w - 2, 1, RED)
			end
		elseif kind == "roar" then
			px(x - 1, y - 1, w + 2, 4, ink == INK and INK or ink:Lerp(INK, 0.75))
			px(x, y + 1, w, 1, RED)
			for i = 0, w - 1, 2 do
				px(x + i, y - 1, 1, 1, WHITE)
				px(x + math.min(i + 1, w - 1), y + 2, 1, 1, WHITE)
			end
		end
	end

	local self: any = { root = root, mood = "" }
	local shown = ""
	local function draw(blink: boolean, open: boolean)
		local mood = Faces.moods[self.mood]
		local id = self.mood .. (blink and "b" or "") .. (open and mood and mood[3] == "laugh" and "o" or "")
		if id == shown or not mood then
			return
		end
		shown = id
		used = 0
		if rig.iris then
			eyeball(blink and "shut" or mood[1], mood[2])
		else
			for _, e in rig.eyes do
				px(e[1], e[2], e[3], e[4], skin)
			end
			if rig.mouth then
				px(rig.mouth[1], rig.mouth[2], rig.mouth[3], rig.mouth[4], skin)
			end
			if not (blank and (self.mood == "calm" or self.mood == "focus")) then
				for i, e in rig.eyes do
					local side = i == 1 and -1 or 1
					if blink and (mood[1] == "open" or mood[1] == "glare") then
						px(e[1], e[2] + e[4] - 1, e[3], 1, ink)
					else
						eye(e, side, mood[1])
					end
					if mood[2] then
						-- brows: down towards the nose when angry, up when afraid
						local inner = e[1] + (side < 0 and e[3] - 1 or 0)
						local outer = inner + side * math.max(e[3], 2)
						local up = mood[2] == "up"
						px(inner, e[2] - (up and 3 or 1), 1, 1, ink)
						px((inner + outer) / 2, e[2] - 2, 1, 1, ink)
						px(outer, e[2] - (up and 1 or 3), 1, 1, ink)
					end
				end
				if rig.mouth then
					mouth(mood[3], open)
				end
			end
		end
		for i = used + 1, #frames do
			frames[i].Visible = false
		end
	end
	function self.set(mood: string)
		if mood ~= self.mood then
			self.mood = mood
			draw(false, true)
		end
	end
	local offset = math.random() * 3
	function self.step(t: number)
		draw((t + offset) % 3.1 < 0.12, math.floor(t * 7) % 2 == 0)
	end
	self.set("calm")
	return self
end

return Faces
