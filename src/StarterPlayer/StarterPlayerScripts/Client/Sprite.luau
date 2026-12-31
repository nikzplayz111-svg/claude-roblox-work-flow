--!strict
--[[
	Draws SpriteArt grids. Sprites are packed into shared EditableImage pages, so hundreds
	of cards cost a handful of textures. If the image API is unavailable (it needs "Allow
	Mesh / Image APIs" in a published game) sprites are built from Frames instead.
]]
local AssetService = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")
local SpriteArt = require(RS.UIAssets.SpriteArt)

local Sprite = { fallback = false }

local PAGE = 1024
local MAX_PAGES = 4
type Cell = { content: Content?, x: number, y: number, w: number, h: number, page: number, grid: any }
local cells: { [string]: Cell } = {}
local pages: { any } = {}
local nextPage = 0

local function openPage(): any
	if #pages >= MAX_PAGES then
		-- recycle the oldest page
		nextPage = nextPage % MAX_PAGES + 1
		local page = pages[nextPage]
		for key, cell in cells do
			if cell.page == nextPage then
				cells[key] = nil
			end
		end
		page.x, page.y, page.shelf = 0, 0, 0
		return page
	end
	-- Without the permission, creating can succeed and only the first write fails, so test both.
	local ok, img = pcall(function()
		local made = AssetService:CreateEditableImage({ Size = Vector2.new(PAGE, PAGE) })
		made:WritePixelsBuffer(Vector2.zero, Vector2.one, buffer.create(4))
		return made
	end)
	if not ok or not img then
		Sprite.fallback = true
		return nil
	end
	local page = { img = img, content = Content.fromObject(img), x = 0, y = 0, shelf = 0, i = #pages + 1 }
	table.insert(pages, page)
	return page
end

local current: any = nil

local function place(key: string, grid: any): Cell
	local w, h = grid.w, grid.h
	if not Sprite.fallback then
		current = current or openPage()
		if current and current.x + w + 1 > PAGE then
			current.x, current.y, current.shelf = 0, current.y + current.shelf + 1, 0
		end
		if current and current.y + h + 1 > PAGE then
			current = openPage()
		end
	end
	if Sprite.fallback or not current then
		local cell: Cell = { content = nil, x = 0, y = 0, w = w, h = h, page = 0, grid = grid }
		cells[key] = cell
		return cell
	end
	-- one spare pixel right and below stops neighbours bleeding in
	local buf = buffer.create((w + 1) * (h + 1) * 4)
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local c = grid.px[y * w + x + 1]
			if c >= 0 then
				local o = (y * (w + 1) + x) * 4
				buffer.writeu8(buf, o, bit32.rshift(c, 16))
				buffer.writeu8(buf, o + 1, bit32.band(bit32.rshift(c, 8), 255))
				buffer.writeu8(buf, o + 2, bit32.band(c, 255))
				buffer.writeu8(buf, o + 3, 255)
			end
		end
	end
	current.img:WritePixelsBuffer(Vector2.new(current.x, current.y), Vector2.new(w + 1, h + 1), buf)
	local cell: Cell = { content = current.content, x = current.x, y = current.y, w = w, h = h, page = current.i, grid = nil }
	current.x += w + 1
	current.shelf = math.max(current.shelf, h)
	cells[key] = cell
	return cell
end

-- Fallback: rectangles of one colour become Frames. They are painted back to front, big
-- areas first with details on top, which takes a third fewer Frames than cutting around
-- every detail. See-through sprites are cut exactly, or the layers would shine through.
-- Each sprite is worked out once and then cloned.
local templates: { [string]: Frame } = {}
local templateCount = 0

local function template(grid: any, flip: boolean, key: string, exact: boolean): Frame
	local known = templates[key]
	if known then
		return known
	end
	local holder = Instance.new("Frame")
	holder.Name = "px"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	local w, h, px = grid.w, grid.h, grid.px
	local count: { [number]: number } = {}
	local order: { number } = {}
	for _, c in px do
		if c >= 0 then
			if not count[c] then
				count[c] = 0
				table.insert(order, c)
			end
			count[c] += 1
		end
	end
	table.sort(order, function(a, b)
		if count[a] ~= count[b] then
			return count[a] > count[b]
		end
		return a < b
	end)
	local rank: { [number]: number } = {}
	for i, c in order do
		rank[c] = i
	end
	for layer, c in order do
		local done: { [number]: boolean } = {}
		-- may this colour lie here? on its own pixels, or under something painted later
		local function open(j: number): boolean
			local q = px[j]
			return q == c or (not exact and q >= 0 and rank[q] > layer)
		end
		for y = 0, h - 1 do
			for x = 0, w - 1 do
				local i = y * w + x + 1
				if px[i] == c and not done[i] then
					local rw, k = 1, 1
					while x + k < w and open(i + k) do
						if px[i + k] == c and not done[i + k] then
							rw = k + 1
						elseif exact then
							break
						end
						k += 1
					end
					local rh = 1
					k = 1
					while y + k < h do
						local ok, own = true, false
						for a = 0, rw - 1 do
							local j = i + k * w + a
							if not open(j) or (exact and done[j]) then
								ok = false
								break
							end
							own = own or (px[j] == c and not done[j])
						end
						if not ok then
							break
						end
						if own then
							rh = k + 1
						end
						k += 1
					end
					for a = 0, rh - 1 do
						for b = 0, rw - 1 do
							done[i + a * w + b] = true
						end
					end
					local f = Instance.new("Frame")
					f.BorderSizePixel = 0
					f.BackgroundColor3 = Color3.fromRGB(bit32.rshift(c, 16), bit32.band(bit32.rshift(c, 8), 255), bit32.band(c, 255))
					f.Position = UDim2.fromScale((flip and w - x - rw or x) / w, y / h)
					f.Size = UDim2.fromScale(rw / w, rh / h)
					f.Parent = holder
				end
			end
		end
	end
	holder:SetAttribute("key", key)
	if templateCount >= 900 then
		for _, t in templates do
			t:Destroy()
		end
		templates, templateCount = {}, 0
	end
	templates[key] = holder
	templateCount += 1
	return holder
end

local function buildFrames(label: GuiObject, grid: any, flip: boolean, key: string)
	local old = label:FindFirstChild("px")
	if old then
		old:Destroy()
	end
	local px = template(grid, flip, key, (label :: ImageLabel).ImageTransparency > 0):Clone()
	local function fade()
		local holder = label:FindFirstChild("px")
		for _, f in holder and holder:GetChildren() or {} do
			(f :: Frame).BackgroundTransparency = (label :: ImageLabel).ImageTransparency
		end
	end
	px.Parent = label
	if (label :: ImageLabel).ImageTransparency > 0 then
		fade()
	end
	if not label:GetAttribute("fades") then
		-- frames do not follow ImageTransparency by themselves
		label:SetAttribute("fades", true)
		label:GetPropertyChangedSignal("ImageTransparency"):Connect(fade)
	end
end

local function show(label: ImageLabel, key: string, make: () -> any, flip: boolean?)
	local cell = cells[key] or place(key, make())
	if cell.content then
		label.ImageContent = cell.content
		if flip then
			label.ImageRectOffset = Vector2.new(cell.x + cell.w, cell.y)
			label.ImageRectSize = Vector2.new(-cell.w, cell.h)
		else
			label.ImageRectOffset = Vector2.new(cell.x, cell.y)
			label.ImageRectSize = Vector2.new(cell.w, cell.h)
		end
	else
		local id = key .. (flip and "<" or ">") .. (label.ImageTransparency > 0 and "~" or "")
		local px = label:FindFirstChild("px")
		if not px or px:GetAttribute("key") ~= id then
			buildFrames(label, cell.grid, flip == true, id)
		end
	end
end

function Sprite.label(parent: Instance, props: { [string]: any }?): ImageLabel
	local l = Instance.new("ImageLabel")
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.ResampleMode = Enum.ResamplerMode.Pixelated
	l.Image = ""
	for k, v in props or {} do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

function Sprite.character(label: ImageLabel, look: string, variation: string?, evo: number?, mode: string?, flip: boolean?)
	local key = look .. "|" .. (variation or "Normal") .. "|" .. (evo or 0) .. "|" .. (mode or "")
	show(label, key, function()
		return SpriteArt.character(look, variation, evo, mode)
	end, flip)
end

-- Prepares every picture of a fighter, so it can appear in mid-fight without a hitch.
function Sprite.warm(look: string, variation: string?, evo: number?, armed: boolean, flip: boolean)
	local l = Instance.new("ImageLabel")
	for _, mode in armed and { "body", "bodyflash", "arm", "armflash" } or { "", "flash" } do
		Sprite.character(l, look, variation, evo, mode ~= "" and mode or nil, flip)
	end
	l:Destroy()
end

local function number(c: any): number
	if typeof(c) == "Color3" then
		return math.round(c.R * 255) * 65536 + math.round(c.G * 255) * 256 + math.round(c.B * 255)
	elseif type(c) == "string" then
		return require(RS.UIAssets.LookSpec).colors[c] or 0xFFFFFF
	end
	return c or 0xFFFFFF
end

-- Any other picture: make returns a grid. Big ones are worth dropping when their screen closes.
function Sprite.grid(label: ImageLabel, key: string, make: () -> any, flip: boolean?)
	show(label, key, make, flip)
end

function Sprite.drop(prefix: string)
	for id, t in templates do
		if id:sub(1, #prefix) == prefix then
			t:Destroy()
			templates[id] = nil
			templateCount -= 1
		end
	end
	for key, cell in cells do
		if key:sub(1, #prefix) == prefix and not cell.content then
			cells[key] = nil
		end
	end
end

Sprite.number = number -- items keep their colour as text

function Sprite.icon(label: ImageLabel, name: string, color: any?)
	local c = number(color)
	show(label, "i|" .. name .. "|" .. c, function()
		return SpriteArt.icon(name, c)
	end)
end

function Sprite.scene(label: ImageLabel, name: string, c1: any, c2: any, outlined: boolean?, flip: boolean?)
	local a, b = number(c1), number(c2)
	show(label, "s|" .. name .. "|" .. a .. "|" .. b .. (outlined and "o" or ""), function()
		return SpriteArt.scene(name, a, b, outlined)
	end, flip)
end

return Sprite
