--!strict
--[[
	Pixel UI kit. Everything on screen is built from these pieces.

	Layout shorthand At = { x, y, w, h } in virtual pixels:
		x < 0   measured from the right edge (-10 = 10px right margin)
		x = "c" centred
		w <= 0  stretches to the parent, leaving -w as the far margin
	The same goes for y and h. The whole interface sits under one UIScale, so these
	numbers mean the same on a phone and a monitor.
]]
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Theme = require(script.Parent.Theme)
local Sprite = require(script.Parent.Sprite)
local Sfx = require(script.Parent.Sfx)

local UI = { motion = true, low = false, W = 960, H = 540, scale = 1, topLeft = 0, topRight = 0, topHeight = 44 }

-- basics ------------------------------------------------------------------------
local function axis(p: any, s: number): (UDim, UDim)
	if p == "c" then
		return UDim.new(0.5, -s / 2), UDim.new(0, s)
	elseif p < 0 then
		return UDim.new(1, p - s), UDim.new(0, s)
	end
	return UDim.new(0, p), if s > 0 then UDim.new(0, s) else UDim.new(1, s - p)
end

function UI.at(o: any, at: { any })
	local px, sx = axis(at[1], at[3])
	local py, sy = axis(at[2], at[4])
	o.Position = UDim2.new(px, py)
	o.Size = UDim2.new(sx, sy)
end

function UI.new(class: string, parent: Instance?, props: { [string]: any }?): any
	local o: any = Instance.new(class)
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	for k, v in props or {} do
		if k == "At" then
			UI.at(o, v)
		else
			o[k] = v
		end
	end
	o.Parent = parent
	return o
end
local new = UI.new

function UI.frame(parent: Instance, at: { any }, color: Color3?, props: { [string]: any }?): Frame
	local f = new("Frame", nil, { At = at, BackgroundColor3 = color or Theme.panel, BackgroundTransparency = color and 0 or 1 })
	for k, v in props or {} do
		f[k] = v
	end
	f.Parent = parent
	return f
end

local ALIGN = { l = Enum.TextXAlignment.Left, c = Enum.TextXAlignment.Center, r = Enum.TextXAlignment.Right }
local VALIGN = { t = Enum.TextYAlignment.Top, c = Enum.TextYAlignment.Center, b = Enum.TextYAlignment.Bottom }

-- o: size, color, font ("title" | "body" | "bold"), align, valign, wrap, rich, stroke, trunc
function UI.text(parent: Instance, text: string, at: { any }, o: any?): TextLabel
	o = o or {}
	local title, bold = o.font == "title", o.font == "bold"
	local size = o.size or (title and 10 or 16)
	-- The pixel font turns to mush when small. It is twice as wide as the body font, so a
	-- larger bold label always fits in the same place.
	if title and size * UI.scale < 11.5 then
		title, bold, size = false, true, size + 6
	end
	local l = new("TextLabel", nil, {
		At = at, BackgroundTransparency = 1, Text = text, FontFace = title and Theme.title or bold and Theme.bold or Theme.body,
		TextSize = size, TextColor3 = o.color or Theme.text, TextXAlignment = ALIGN[o.align or "l"], TextYAlignment = VALIGN[o.valign or "c"],
		TextWrapped = o.wrap or false, RichText = o.rich or false, ZIndex = o.z or 1,
	})
	if title and o.wrap then
		l.LineHeight = 1.4
	end
	if o.trunc then
		l.TextTruncate = Enum.TextTruncate.AtEnd
	end
	if o.stroke then
		new("UIStroke", l, { Color = Theme.ink, Thickness = o.stroke, LineJoinMode = Enum.LineJoinMode.Miter })
	end
	l.Parent = parent
	return l
end

function UI.icon(parent: Instance, name: string, color: any, at: { any }, props: any?): ImageLabel
	local l = Sprite.label(parent, props)
	UI.at(l, at)
	Sprite.icon(l, name, color)
	return l
end

function UI.clear(parent: Instance)
	for _, c in parent:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

function UI.tween(o: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(o, TweenInfo.new(UI.motion and time or math.min(time, 0.05), style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

-- 1234567 -> 1.23M
function UI.short(n: number): string
	if n >= 1e9 then
		return string.format("%.2fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.2fM", n / 1e6)
	elseif n >= 1e5 then
		return string.format("%.0fK", n / 1e3)
	end
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-- panels ------------------------------------------------------------------------
-- A box with stepped pixel corners. Returns the frame (put content in it) and a
-- recolour function.
function UI.panel(parent: Instance, at: { any }, o: any?): (Frame, (fill: Color3, edge: Color3?) -> ())
	o = o or {}
	local n = o.notch or 3
	local root = UI.frame(parent, at, nil, { Name = o.name or "Panel", ZIndex = o.z or 1, LayoutOrder = o.order or 0 })
	local function part(x: number, y: number, z: number): Frame
		return new("Frame", root, { Name = "_", Position = UDim2.fromOffset(x, y), Size = UDim2.new(1, -2 * x, 1, -2 * y), ZIndex = z })
	end
	local e1, e2 = part(0, n, 0), part(n, 0, 0)
	local f1: Frame, f2: Frame?, inner: Frame? = part(n, n, 0), nil, nil
	if o.soft then
		-- one more step for big panels
		f1:Destroy()
		f1, f2 = part(n, n * 2, 0), part(n * 2, n, 0)
		inner = part(n, n, -1)
	end
	local hi = new("Frame", root, { Name = "_", Position = UDim2.fromOffset(o.soft and n * 2 or n, n), Size = UDim2.new(1, o.soft and -4 * n or -2 * n, 0, math.min(n, 3)), ZIndex = 0 })
	local lo = new("Frame", root, { Name = "_", Position = UDim2.new(0, o.soft and n * 2 or n, 1, -n - math.min(n, 3)), Size = UDim2.new(1, o.soft and -4 * n or -2 * n, 0, math.min(n, 3)), ZIndex = 0 })
	local function paint(fill: Color3, edge: Color3?)
		local line = edge or o.edge or Theme.ink
		e1.BackgroundColor3, e2.BackgroundColor3, f1.BackgroundColor3 = line, line, fill
		if f2 and inner then
			f2.BackgroundColor3 = fill
			inner.BackgroundColor3 = line
		end
		hi.BackgroundColor3, lo.BackgroundColor3 = Theme.lighter(fill, o.flat and 0 or 0.16), Theme.darker(fill, o.flat and 0 or 0.3)
	end
	paint(o.color or Theme.panel)
	if o.soft and not o.bare then
		-- big panels are bolted to the wall
		for i = 0, 3 do
			UI.rivet(root, n * 2 + 1, n * 2 + 1, i % 2 == 1, i > 1)
		end
	end
	return root, paint
end

-- the dungeon itself ---------------------------------------------------------------
--[[ A stone wall that fills its parent. o: w, h (its size), bw, bh (size of a stone),
	stone and mortar (colours), seed ]]
function UI.wall(parent: Instance, o: any?): Frame
	o = o or {}
	local w, h, bw, bh = o.w or UI.W, o.h or UI.H, o.bw or 116, o.bh or 50
	local stone = o.stone or Theme.night
	local wall = UI.frame(parent, { 0, 0, 0, 0 }, o.mortar or Theme.mortar, { Name = "Wall", ClipsDescendants = true, ZIndex = 0 })
	local r = Random.new(o.seed or 7)
	for row = 0, math.ceil(h / bh) do
		local x = -(row % 2) * bw / 2 - r:NextInteger(0, 2) * 4
		while x < w do
			local long = bw + r:NextInteger(-3, 3) * 6
			local shade = r:NextNumber()
			local fill = shade < 0.3 and Theme.darker(stone, 0.14) or shade > 0.86 and Theme.lighter(stone, 0.05) or stone
			local b = UI.frame(wall, { 0, 0, 1, 1 }, fill)
			b.Position, b.Size = UDim2.fromOffset(x, row * bh), UDim2.fromOffset(long - 3, bh - 3)
			if shade > 0.55 then
				-- light on the upper edge
				UI.frame(b, { 0, 0, 0, 2 }, Theme.lighter(fill, 0.07))
			end
			x += long
		end
	end
	return wall
end

-- A burning torch, 14 by 34, with its light on the wall around it.
function UI.torch(parent: Instance, x: number, y: number, z: number?): Frame
	local t = UI.frame(parent, { x, y, 14, 34 }, nil, { Name = "Torch", ZIndex = z or 2 })
	local function bit(bx: number, by: number, w: number, h: number, color: number, clear: number?): Frame
		local f = UI.new("Frame", t, { Position = UDim2.fromOffset(bx, by), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Theme.hex(color), BackgroundTransparency = clear or 0 })
		return f
	end
	local glow = bit(-14, -14, 42, 40, 0xF0833A, 0.92)
	local near = bit(-6, -8, 26, 28, 0xF7B84C, 0.9)
	bit(5, 14, 4, 20, 0x6E4A30)
	bit(5, 14, 2, 20, 0x8C6242)
	bit(2, 14, 10, 4, 0x8C7A5C)
	local flames = { bit(2, 6, 10, 8, 0xE0503A), bit(4, 2, 6, 10, 0xF0833A), bit(5, 6, 4, 7, 0xF7D94C) }
	if UI.motion then
		task.spawn(function()
			local r = Random.new()
			while t.Parent and task.wait(0.14) do
				local up = r:NextInteger(0, 2) * 2
				flames[2].Position, flames[2].Size = UDim2.fromOffset(3 + r:NextInteger(0, 1) * 2, 2 - up), UDim2.fromOffset(6, 10 + up)
				flames[3].Position = UDim2.fromOffset(4 + r:NextInteger(0, 1) * 2, 6 - up / 2)
				glow.BackgroundTransparency, near.BackgroundTransparency = 0.91 + r:NextNumber() * 0.03, 0.88 + r:NextNumber() * 0.05
			end
		end)
	end
	return t
end

-- An iron chain hanging down from y to y + h.
function UI.chain(parent: Instance, x: number, y: number, h: number, z: number?)
	local chain = UI.frame(parent, { 0, 0, 1, 1 }, nil, { Name = "Chain", ZIndex = z or 1 })
	chain.Position, chain.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(10, h)
	local iron, dark = Theme.hex(0x8A8791), Theme.hex(0x55525E)
	local at, side = h, false
	while at > 0 do
		-- from the bottom up, so the last link always sits on what it holds
		if side then
			UI.new("Frame", chain, { Position = UDim2.fromOffset(4, at - 10), Size = UDim2.fromOffset(3, 12), BackgroundColor3 = iron })
			at -= 8
		else
			local link = UI.new("Frame", chain, { Position = UDim2.fromOffset(1, at - 12), Size = UDim2.fromOffset(9, 12), BackgroundColor3 = dark })
			UI.new("Frame", link, { Position = UDim2.fromOffset(2, 2), Size = UDim2.fromOffset(5, 8), BackgroundColor3 = Theme.ink })
			UI.new("Frame", link, { Size = UDim2.fromOffset(2, 12), BackgroundColor3 = iron })
			at -= 10
		end
		side = not side
	end
end

-- An iron rivet, 6 by 6.
function UI.rivet(parent: Instance, x: number, y: number, right: boolean?, bottom: boolean?)
	local f = UI.new("Frame", parent, { Name = "_", Position = UDim2.new(right and 1 or 0, right and -x - 6 or x, bottom and 1 or 0, bottom and -y - 6 or y), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = Theme.ink, ZIndex = 0 })
	UI.new("Frame", f, { Size = UDim2.fromOffset(5, 5), BackgroundColor3 = Theme.trim })
	UI.new("Frame", f, { Position = UDim2.fromOffset(1, 1), Size = UDim2.fromOffset(2, 2), BackgroundColor3 = Theme.lighter(Theme.trim, 0.5) })
end

-- buttons -----------------------------------------------------------------------
local KINDS = {
	primary = { Theme.gold, Theme.ink },
	good = { Theme.hex(0x4BB35A), Theme.text },
	danger = { Theme.hex(0xC23B4E), Theme.text },
	plain = { Theme.hex(0x6E4A30), Theme.text }, -- wood
	quiet = { Theme.raised, Theme.text },
}

--[[ o: text, icon, iconColor, kind, size (text), onClick, tip, disabled
	Returns a table: gui, set{ text, disabled, kind, icon }, body ]]
function UI.button(parent: Instance, at: { any }, o: any): any
	local b = new("TextButton", nil, { At = at, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = o.z or 1, LayoutOrder = o.order or 0, Name = o.name or o.text or "Button" })
	local shadow = UI.frame(b, { 3, 5, -3, 0 }, Theme.ink, { ZIndex = 0, Name = "_shadow" })
	shadow.Size = UDim2.new(1, -6, 1, -3)
	local body, paint = UI.panel(b, { 0, 0, 0, 0 }, { name = "body", z = 1, notch = 3 })
	local self = { gui = b, body = body, disabled = false, busy = false }
	local kind = o.kind or "plain"
	local hovered, pressed = false, false
	local label: TextLabel? = nil
	local icon: ImageLabel? = nil
	local grain: { Frame } = {}
	if kind == "plain" then
		-- two joints between planks
		for i = 1, 2 do
			grain[i] = new("Frame", body, { Name = "_", Position = UDim2.new(0, 6, i / 3, 0), Size = UDim2.new(1, -12, 0, 1), ZIndex = 0 })
		end
	end

	local function look()
		local k = (KINDS :: any)[kind]
		local fill = k[1]
		if self.disabled then
			fill = fill:Lerp(Theme.panel, 0.72)
		elseif hovered then
			fill = Theme.lighter(fill, 0.22)
		end
		paint(fill)
		for _, g in grain do
			g.BackgroundColor3, g.Visible = Theme.darker(fill, 0.3), kind == "plain"
		end
		if label then
			label.TextColor3 = self.disabled and Theme.muted or o.textColor or k[2]
		end
		if icon then
			icon.ImageTransparency = self.disabled and 0.5 or 0
		end
		body.Position = UDim2.fromOffset(0, pressed and 3 or 0)
	end

	local function content()
		if label then
			label:Destroy()
		end
		if icon then
			icon:Destroy()
		end
		label, icon = nil, nil
		local hasText = o.text and o.text ~= ""
		local isize = o.iconSize or 24
		if o.icon then
			icon = UI.icon(body, o.icon, o.iconColor or 0xF6F0DE, if hasText then { 8, "c", isize, isize } else { "c", "c", isize, isize })
		end
		if hasText then
			label = UI.text(body, o.text, { o.icon and isize + 12 or 6, 0, -6, 0 }, { font = o.font or "title", size = o.size or 10, align = o.icon and "l" or "c", wrap = o.wrap })
		end
		look()
	end
	content()

	function self.set(props: any)
		local rebuild = false
		for k, v in props do
			if k == "disabled" then
				self.disabled = v
			elseif k == "kind" then
				kind = v
			elseif k == "text" and label and v ~= "" then
				o.text = v
				label.Text = v
			else
				o[k] = v
				rebuild = true
			end
		end
		if rebuild then
			content()
		else
			look()
		end
	end

	b.MouseEnter:Connect(function()
		hovered = true
		if not self.disabled and UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			Sfx.play("hover")
		end
		look()
	end)
	b.MouseLeave:Connect(function()
		hovered, pressed = false, false
		look()
	end)
	b.SelectionGained:Connect(function()
		hovered = true
		look()
	end)
	b.SelectionLost:Connect(function()
		hovered = false
		look()
	end)
	b.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			pressed = true
			look()
		end
	end)
	b.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			pressed = false
			if input.UserInputType == Enum.UserInputType.Touch then
				hovered = false
			end
			look()
		end
	end)
	b.Activated:Connect(function()
		if self.busy then
			return
		end
		if self.disabled then
			Sfx.play("deny")
			if o.why then
				UI.toast(type(o.why) == "function" and o.why() or o.why, "bad")
			end
			return
		end
		Sfx.play(o.sound or "click")
		if o.onClick then
			self.busy = true -- a second tap while the first is working does nothing
			local ok, err = pcall(o.onClick, self)
			self.busy = false
			if not ok then
				warn(err)
			end
		end
	end)
	if o.tip then
		UI.tip(b, o.tip)
	end
	if o.disabled then
		self.disabled = true
		look()
	end
	b.Parent = parent
	return self
end

-- An invisible click area with hover sound; for cards.
function UI.hit(parent: Instance, onClick: () -> (), onHover: ((boolean) -> ())?): TextButton
	local b = new("TextButton", parent, { At = { 0, 0, 0, 0 }, BackgroundTransparency = 1, Text = "", ZIndex = 20, Name = "Hit" })
	b.MouseEnter:Connect(function()
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			Sfx.play("hover")
			if onHover then
				onHover(true)
			end
		end
	end)
	b.MouseLeave:Connect(function()
		if onHover then
			onHover(false)
		end
	end)
	if onHover then
		b.SelectionGained:Connect(function()
			onHover(true)
		end)
		b.SelectionLost:Connect(function()
			onHover(false)
		end)
	end
	b.Activated:Connect(function()
		Sfx.play("click")
		onClick()
	end)
	return b
end

-- bars, scrolls, tabs -------------------------------------------------------------
function UI.bar(parent: Instance, at: { any }, color: Color3, frac: number, o: any?): (number, string?) -> ()
	o = o or {}
	local root = UI.frame(parent, at, Theme.ink, { ZIndex = o.z or 1 })
	local inner = UI.frame(root, { 2, 2, -2, -2 }, Theme.slot)
	local fill = UI.frame(inner, { 0, 0, 0, 0 }, color)
	UI.frame(fill, { 0, 0, 0, 2 }, Theme.lighter(color, 0.35))
	local label = o.text and UI.text(root, o.text, { 0, 0, 0, 0 }, { align = "c", size = o.size or 14, font = "bold", stroke = 1.5, z = 3 }) or nil
	local function set(f: number, text: string?)
		fill.Size = UDim2.fromScale(math.clamp(f, 0, 1), 1)
		if label and text then
			label.Text = text
		end
	end
	set(frac)
	return set
end

function UI.scroll(parent: Instance, at: { any }, o: any?): ScrollingFrame
	o = o or {}
	local s = new("ScrollingFrame", parent, {
		At = at, BackgroundTransparency = 1, ScrollBarThickness = 8, ScrollBarImageColor3 = Theme.trim, ScrollBarImageTransparency = 0,
		TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png", BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		CanvasSize = UDim2.new(), AutomaticCanvasSize = o.auto == false and Enum.AutomaticSize.None or Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
	})
	if o.list then
		new("UIListLayout", s, { Padding = UDim.new(0, o.list), SortOrder = Enum.SortOrder.LayoutOrder })
	end
	return s
end

-- Only builds the cells you can see, and reuses them. cells come from make(parent) ->
-- { gui, set(item, index) }.
function UI.vgrid(scroll: ScrollingFrame, o: any): (items: { any }, keepScroll: boolean?) -> ()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	local items: { any } = {}
	local pool: { any } = {}
	local shown: { [number]: any } = {}
	local cw, ch, gap = o.w, o.h, o.gap or 6
	local function refresh(force: boolean?)
		local w = scroll.AbsoluteWindowSize.X / UI.scale
		local h = scroll.AbsoluteWindowSize.Y / UI.scale
		if w < 10 then
			return
		end
		local cols = math.max(math.floor((w + gap) / (cw + gap)), 1)
		local left = math.floor((w - cols * (cw + gap) + gap) / 2)
		scroll.CanvasSize = UDim2.fromOffset(0, math.ceil(#items / cols) * (ch + gap) + 6)
		local top = scroll.CanvasPosition.Y / UI.scale
		local first = math.max(math.floor(top / (ch + gap)) * cols + 1, 1)
		local last = math.min((math.floor((top + h) / (ch + gap)) + 1) * cols, #items)
		for i, cell in shown do
			if i < first or i > last then
				cell.gui.Visible = false
				table.insert(pool, cell)
				shown[i] = nil
			end
		end
		for i = first, last do
			local cell = shown[i]
			local fresh = false
			if not cell then
				cell = table.remove(pool) or o.make(scroll)
				shown[i] = cell
				cell.gui.Visible = true
				fresh = true
			end
			local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
			cell.gui.Position = UDim2.fromOffset(left + col * (cw + gap), row * (ch + gap) + 3)
			cell.gui.Size = UDim2.fromOffset(cw, ch)
			if fresh or force then
				cell.set(items[i], i)
			end
		end
	end
	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		refresh()
	end)
	scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(function()
		refresh()
	end)
	return function(list: { any }, keepScroll: boolean?)
		items = list
		if not keepScroll then
			scroll.CanvasPosition = Vector2.zero
		end
		refresh(true)
	end
end

function UI.tabs(parent: Instance, at: { any }, names: { string }, first: string, onPick: (string) -> (), size: number?): (string) -> ()
	local row = UI.frame(parent, at)
	local buttons = {}
	local n = #names
	local function select(name: string)
		for k, b in buttons do
			b.set({ kind = k == name and "primary" or "quiet" })
		end
	end
	for i, name in names do
		local b = UI.button(row, { 0, 0, 10, 0 }, { text = name, name = "Tab" .. name, kind = "quiet", size = size or 9, onClick = function()
			select(name)
			onPick(name)
		end })
		b.gui.Position = UDim2.new((i - 1) / n, i > 1 and 2 or 0, 0, 0)
		b.gui.Size = UDim2.new(1 / n, -3, 1, 0)
		buttons[name] = b
	end
	select(first)
	return select
end

-- layers ------------------------------------------------------------------------
local player = Players.LocalPlayer
local gui: ScreenGui
local root: Frame
local uiscale: UIScale
UI.resized = {} :: { () -> () }

function UI.start()
	gui = new("ScreenGui", nil, { Name = "Game", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets })
	local back = new("ScreenGui", nil, { Name = "Backdrop", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = -1 })
	local rim = UI.frame(back, { 0, 0, 0, 0 }, Theme.night)
	back.Parent = player:WaitForChild("PlayerGui")
	root = UI.frame(gui, { 0, 0, 0, 0 }, Theme.night, { Name = "Root", ClipsDescendants = true })
	uiscale = new("UIScale", root)
	UI.root = root
	-- Lets the 3D world show through behind the screens (see Board).
	function UI.window(on: boolean)
		root.BackgroundTransparency = on and 1 or 0
		rim.BackgroundTransparency = 0
	end
	-- How much of that world shows beside the notch and the home bar of a phone.
	function UI.rim(transparency: number)
		if rim.BackgroundTransparency ~= transparency then
			rim.BackgroundTransparency = transparency
		end
	end
	-- Lets a screen paint beside the notch and the home bar too. Returns how far that is: left, top, right, bottom.
	function UI.bleed(on: boolean): (number, number, number, number)
		gui.ClipToDeviceSafeArea = not on
		root.ClipsDescendants = not on
		local from, to = back.AbsolutePosition, back.AbsolutePosition + back.AbsoluteSize
		local a, b = gui.AbsolutePosition, gui.AbsolutePosition + gui.AbsoluteSize
		local function room(px: number): number
			return math.ceil(math.max(px, 0) / UI.scale)
		end
		return room(a.X - from.X), room(a.Y - from.Y), room(to.X - b.X), room(to.Y - b.Y)
	end
	for i, name in { "screen", "top", "modal", "overlay", "toast", "wipe", "tooltip" } do
		(UI :: any)[name .. "Layer"] = UI.frame(root, { 0, 0, 0, 0 }, nil, { Name = name, ZIndex = i * 10 })
	end
	gui.Parent = player.PlayerGui

	local function fit()
		local view = gui.AbsoluteSize
		if view.X < 50 then
			return
		end
		-- short screens keep a denser canvas so text stays large enough to read
		local minH = math.clamp(390 + (view.Y - 390) * 0.36, 390, 540)
		UI.scale = math.min(view.X / 850, view.Y / minH)
		uiscale.Scale = UI.scale
		UI.W, UI.H = view.X / UI.scale, view.Y / UI.scale
		root.Size = UDim2.fromOffset(UI.W, UI.H)
		local bar = GuiService.TopbarInset
		UI.topLeft = math.max(bar.Min.X - gui.AbsolutePosition.X, 0) / UI.scale
		UI.topRight = math.max(view.X - (bar.Max.X - gui.AbsolutePosition.X), 0) / UI.scale
		UI.topHeight = math.max(44, bar.Height / UI.scale)
	end
	fit()
	local pending = false
	local function changed()
		if pending then
			return
		end
		pending = true
		task.delay(0.15, function()
			pending = false
			fit()
			for _, fn in UI.resized do
				task.spawn(fn)
			end
		end)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(changed)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(changed)
end

-- Mouse position in virtual pixels.
function UI.pointer(): Vector2
	local m = UserInputService:GetMouseLocation()
	return (m - root.AbsolutePosition - Vector2.new(0, 0)) / UI.scale
end

-- tooltips ----------------------------------------------------------------------
local tipBox: Frame? = nil
local tipOwner: any = nil

function UI.hideTip()
	if tipBox then
		tipBox:Destroy()
	end
	tipBox, tipOwner = nil, nil
end

local function showTip(owner: GuiObject, text: string)
	UI.hideTip()
	if text == "" then
		return
	end
	tipOwner = owner
	local width = 240
	local box = UI.panel(UI.tooltipLayer, { 0, 0, width, 40 }, { color = Theme.ink, edge = Theme.trim, notch = 2, flat = true })
	local label = UI.text(box, text, { 9, 7, -9, 10 }, { wrap = true, valign = "t", rich = true, size = 15 })
	label.AutomaticSize = Enum.AutomaticSize.Y
	tipBox = box
	task.defer(function()
		if tipBox ~= box then
			return
		end
		local h = label.AbsoluteSize.Y / UI.scale + 14
		box.Size = UDim2.fromOffset(width, h)
		local pos = (owner.AbsolutePosition - root.AbsolutePosition) / UI.scale
		local size = owner.AbsoluteSize / UI.scale
		local x = math.clamp(pos.X + size.X / 2 - width / 2, 6, UI.W - width - 6)
		local y = pos.Y - h - 6
		if y < 6 then
			y = math.min(pos.Y + size.Y + 6, UI.H - h - 6)
		end
		box.Position = UDim2.fromOffset(x, y)
	end)
end

-- Hover on desktop, press and hold on touch.
function UI.tip(o: GuiObject, text: any)
	local token = 0
	local function get(): string
		return type(text) == "function" and text() or text
	end
	o.MouseEnter:Connect(function()
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			return
		end
		token += 1
		local mine = token
		task.delay(0.3, function()
			local covered = #UI.modalLayer:GetChildren() > 0 and not o:IsDescendantOf(UI.modalLayer)
			if token == mine and o.Parent and not covered then
				showTip(o, get())
			end
		end)
	end)
	o.MouseLeave:Connect(function()
		token += 1
		if tipOwner == o then
			UI.hideTip()
		end
	end)
	o.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			token += 1
			local mine = token
			task.delay(0.35, function()
				if token == mine and o.Parent then
					showTip(o, get())
				end
			end)
		end
	end)
	o.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			token += 1
			if tipOwner == o then
				UI.hideTip()
			end
		end
	end)
	o.Destroying:Connect(function()
		token += 1
		if tipOwner == o then
			UI.hideTip()
		end
	end)
end

-- toasts ------------------------------------------------------------------------
local toasts: { any } = {}
function UI.toast(text: string, kind: string?, icon: string?, iconColor: any?)
	local color = kind == "bad" and Theme.bad or kind == "good" and Theme.good or kind == "gold" and Theme.gold or Theme.info
	if kind == "bad" then
		Sfx.play("deny")
	end
	-- the same message twice in a row just refreshes
	for _, t in toasts do
		if t.text == text then
			t.dies = os.clock() + 2.6
			return
		end
	end
	if #toasts >= 4 then
		toasts[1].dies = 0
	end
	local w = math.clamp(#text * 8.2 + (icon and 62 or 36), 160, 420)
	local lines = math.ceil(#text * 8.2 / (w - (icon and 60 or 34)))
	local h = 20 + lines * 17
	local box = UI.panel(UI.toastLayer, { "c", 0, w, h }, { color = Theme.panel, edge = color, notch = 3 })
	if icon then
		UI.icon(box, icon, iconColor or color, { 9, "c", 28, 28 })
	end
	UI.text(box, text, { icon and 44 or 14, 4, -12, -4 }, { wrap = true, align = icon and "l" or "c", size = 16 })
	local t = { gui = box, text = text, dies = os.clock() + 2.6, h = h, y = -h }
	box.Position = UDim2.new(0.5, -w / 2, 0, -h)
	table.insert(toasts, t)
end

RunService.Heartbeat:Connect(function(dt)
	local y = UI.topHeight + 6
	local now = os.clock()
	for i = #toasts, 1, -1 do
		local t = toasts[i]
		if now > t.dies + 0.25 then
			t.gui:Destroy()
			table.remove(toasts, i)
		end
	end
	for _, t in toasts do
		local goal = now > t.dies and -t.h - 10 or y
		t.y += (goal - t.y) * math.min(dt * 14, 1)
		t.gui.Position = UDim2.new(0.5, t.gui.Position.X.Offset, 0, math.floor(t.y))
		y += t.h + 5
	end
end)

-- modals ------------------------------------------------------------------------
local modals: { any } = {}

--[[ build(body, close). o: title, w, h, sticky (no outside click), onClose ]]
function UI.modal(o: any, build: (body: Frame, close: () -> ()) -> ()): () -> ()
	local shade = new("TextButton", UI.modalLayer, { At = { 0, 0, 0, 0 }, BackgroundColor3 = Theme.ink, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = #modals + 1, Modal = true, Selectable = false })
	UI.tween(shade, 0.15, { BackgroundTransparency = 0.3 })
	local w, h = math.min(o.w or 420, UI.W - 20), math.min(o.h or 260, UI.H - 20)
	local block = new("TextButton", shade, { At = { "c", "c", w, h }, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false })
	-- it hangs from the ceiling
	local room = math.floor((UI.H - h) / 2)
	if room > 14 then
		UI.chain(block, math.floor(w * 0.18), -room, room + 4, 0)
		UI.chain(block, math.floor(w * 0.82) - 10, -room, room + 4, 0)
	end
	local box = UI.panel(block, { 0, 0, 0, 0 }, { color = o.color or Theme.panel, edge = o.edge or Theme.trim, soft = true })
	local pop = new("UIScale", block, { Scale = UI.motion and 0.86 or 1 })
	UI.tween(pop, 0.16, { Scale = 1 }, Enum.EasingStyle.Back)
	Sfx.play("open")
	UI.hideTip()
	local entry: any = {}
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		local i = table.find(modals, entry)
		if i then
			table.remove(modals, i)
		end
		shade:Destroy()
		if o.onClose then
			o.onClose()
		end
	end
	entry.close = close
	entry.sticky = o.sticky
	table.insert(modals, entry)
	if o.title then
		UI.text(box, o.title, { 16, 12, -50, 20 }, { font = "title", size = 12, color = o.titleColor or Theme.gold, trunc = true })
	end
	if not o.sticky then
		UI.button(box, { -9, 8, 30, 28 }, { icon = "cross", iconSize = 18, kind = "danger", sound = "back", onClick = close, name = "Close", z = 5 })
		shade.Activated:Connect(close)
	end
	build(UI.frame(box, { 14, o.title and 40 or 14, -14, -14 }), close)
	return close
end

function UI.closeModals()
	for _, m in table.clone(modals) do
		m.close()
	end
end

-- Closes the top modal; returns false when there was none.
function UI.popModal(): boolean
	local m = modals[#modals]
	if not m then
		return false
	end
	if not m.sticky then
		m.close()
	end
	return true
end

-- Yields until answered.
function UI.confirm(o: any): boolean
	local answer: boolean? = nil
	UI.modal({ title = o.title, w = o.w or 400, h = o.h or 200, onClose = function()
		if answer == nil then
			answer = false
		end
	end }, function(body, close)
		UI.text(body, o.text, { 0, 0, 0, -50 }, { wrap = true, valign = "t", size = 17 })
		UI.button(body, { 0, -0.01, 140, 38 }, { text = o.no or "CANCEL", kind = "quiet", sound = "back", onClick = close })
		UI.button(body, { -0.01, -0.01, 170, 38 }, { text = o.yes or "CONFIRM", kind = o.danger and "danger" or "primary", onClick = function()
			answer = true
			close()
		end })
	end)
	while answer == nil do
		task.wait()
	end
	return answer :: boolean
end

-- transitions and loading -----------------------------------------------------------
-- Pixel wipe: blocks grow over the screen, the swap happens, blocks shrink away.
function UI.wipe(swap: () -> ())
	if not UI.motion then
		swap()
		return
	end
	local layer = UI.wipeLayer
	local shield = new("TextButton", layer, { At = { 0, 0, 0, 0 }, BackgroundTransparency = 1, Text = "", Selectable = false })
	local cols, rows = 12, 7
	local blocks = {}
	for c = 0, cols - 1 do
		for r = 0, rows - 1 do
			local f = new("Frame", shield, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((c + 0.5) / cols, (r + 0.5) / rows), BackgroundColor3 = Theme.ink, Size = UDim2.new() })
			table.insert(blocks, { f = f, d = (c / cols + r / rows) * 0.09 })
		end
	end
	local function run(from: number, to: number)
		local t0 = os.clock()
		while true do
			local t = os.clock() - t0
			for _, b in blocks do
				local k = from + (to - from) * math.clamp((t - b.d) / 0.09, 0, 1)
				b.f.Size = UDim2.new(k * 1.02 / cols, k > 0 and 1 or 0, k * 1.02 / rows, k > 0 and 1 or 0)
			end
			if t > 0.28 then
				break
			end
			RunService.RenderStepped:Wait()
		end
	end
	run(0, 1)
	local ok, err = pcall(swap)
	if not ok then
		warn(err)
	end
	RunService.RenderStepped:Wait()
	run(1, 0)
	shield:Destroy()
end

local loading: any = nil
function UI.loading(on: boolean, text: string?)
	if loading then
		loading:Destroy()
		loading = nil
	end
	if not on then
		return
	end
	local shield = new("TextButton", UI.wipeLayer, { At = { 0, 0, 0, 0 }, BackgroundColor3 = Theme.ink, BackgroundTransparency = 0.45, Text = "", AutoButtonColor = false, Selectable = false })
	loading = shield
	local box = UI.panel(shield, { "c", "c", 230, 84 }, { edge = Theme.trim })
	local ic = UI.icon(box, "hourglass", 0xF2BE2E, { "c", 10, 36, 36 })
	UI.text(box, text or "LOADING", { 6, 50, -6, 22 }, { font = "title", align = "c", size = 10 })
	task.spawn(function()
		while shield.Parent do
			ic.Rotation = (ic.Rotation + 90) % 360
			task.wait(0.25)
		end
	end)
end

-- Square pixel burst, used for reveals and claims. x, y in virtual pixels of `parent`.
function UI.burst(parent: Instance, x: number, y: number, color: Color3, n: number, speed: number?)
	if not UI.motion then
		n = math.min(n, 6)
	end
	local bits = {}
	for i = 1, n do
		local size = math.random(1, 3) * 3
		local a = math.random() * math.pi * 2
		local v = (speed or 240) * (0.35 + math.random() * 0.9)
		bits[i] = { f = new("Frame", parent, { BackgroundColor3 = i % 3 == 0 and Theme.lighter(color, 0.6) or color, Size = UDim2.fromOffset(size, size), ZIndex = 30 }), x = x, y = y, vx = math.cos(a) * v, vy = math.sin(a) * v - 60, life = 0.5 + math.random() * 0.5 }
	end
	local t = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		t += dt
		local alive = false
		for _, b in bits do
			if t < b.life then
				alive = true
				b.vy += 420 * dt
				b.x += b.vx * dt
				b.y += b.vy * dt
				b.f.Position = UDim2.fromOffset(math.floor(b.x / 3) * 3, math.floor(b.y / 3) * 3)
			else
				b.f.Visible = false
			end
		end
		if not alive then
			conn:Disconnect()
			for _, b in bits do
				b.f:Destroy()
			end
		end
	end)
end

return UI
