--!strict
--[[
	Screen router and top bar. A screen module returns:
		{ title, song?, bare? (no top bar), solid? (never rebuilt on resize), build(ctx, params) }
	ctx: root (frame), W, H, listen(fn) for state changes, track(connection), alive()
]]
local Theme = require(script.Parent.Theme)
local UI = require(script.Parent.UI)
local State = require(script.Parent.State)
local Sfx = require(script.Parent.Sfx)
local Cards = require(script.Parent.Cards)

local App = { current = nil :: string?, shown = nil :: string? }

local screens: { [string]: any } = {}
local history: { any } = {}
local active: any = nil
local activeParams: any = nil
local moving = false
local queued: any = nil

function App.screen(name: string): any
	local s = screens[name]
	if not s then
		s = (require :: any)(script.Parent.Screens:WaitForChild(name))
		screens[name] = s
	end
	return s
end

-- top bar -----------------------------------------------------------------------
local amounts: { [string]: any } = {}
local function buildTop(def: any)
	UI.clear(UI.topLayer)
	amounts = {}
	if def.bare then
		return
	end
	local h = UI.topHeight
	local bar = UI.frame(UI.topLayer, { 0, 0, 0, h }, Theme.ink)
	UI.wall(bar, { h = h, bw = 84, bh = 21, stone = Theme.hex(0x2A2731), seed = 3 })
	UI.frame(bar, { 0, -0.01, 0, 5 }, Theme.ink)
	UI.frame(bar, { 0, -2, 0, 3 }, Theme.trim)
	local x = UI.topLeft + 8
	local cy = math.floor((h - 3) / 2)
	if App.current ~= "Home" then
		UI.button(bar, { x, cy - 17, 46, 32 }, { icon = "back", kind = "quiet", sound = "back", name = "Back", onClick = function()
			App.back()
		end })
		x += 54
	end
	UI.torch(bar, x + 4, 7)
	UI.text(bar, def.title, { x + 30, 0, 300, h - 3 }, { font = "title", size = 12, color = Theme.gold, stroke = 2, z = 3 })
	UI.torch(bar, x + 38 + #def.title * (UI.scale < 0.96 and 9 or 7), 7)
	local right = UI.topRight + 8
	for i = #Theme.currencyOrder, 1, -1 do
		local key = Theme.currencyOrder[i]
		local cur = Theme.currency[key]
		local w = i == 1 and 104 or 80
		local chip = UI.panel(bar, { -right, cy - 14, w, 28 }, { color = Theme.slot, notch = 2, flat = true })
		UI.icon(chip, cur.icon, cur.color, { 3, "c", 24, 24 })
		local label = UI.text(chip, "0", { 28, 0, -7, 0 }, { size = 16, font = "bold", align = "r" })
		UI.tip(chip, "<b>" .. cur.name .. "</b>\n" .. cur.tip)
		amounts[key] = { label = label, shown = State.p[key], goal = State.p[key] }
		label.Text = UI.short(State.p[key])
		right += w + 5
	end
end

local function rollAmounts()
	for key, a in amounts do
		local goal = State.p[key]
		if a.goal ~= goal then
			local from = a.goal
			a.goal = goal
			a.label.TextColor3 = goal > from and Theme.good or Theme.bad
			task.spawn(function()
				for i = 1, 10 do
					if a.goal ~= goal or not a.label.Parent then
						return
					end
					a.label.Text = UI.short(from + (goal - from) * i / 10)
					task.wait(0.03)
				end
				a.label.TextColor3 = Theme.text
			end)
		end
	end
end

-- navigation ----------------------------------------------------------------------
local function close()
	if active then
		active.dead = true
		for _, stop in active.cleanups do
			pcall(stop)
		end
		active.root:Destroy()
		active = nil
	end
	UI.hideTip()
end

local function mount(name: string, params: any)
	close()
	UI.closeModals()
	UI.clear(UI.overlayLayer)
	local def = App.screen(name)
	App.current = name
	activeParams = params
	buildTop(def)
	local top = def.bare and 0 or UI.topHeight
	local root = UI.frame(UI.screenLayer, { 0, top, 0, 0 }, nil, { Name = name })
	local ctx: any = { root = root, W = UI.W, H = UI.H - top, cleanups = {}, dead = false }
	function ctx.track(c: any)
		table.insert(ctx.cleanups, function()
			if type(c) == "function" then
				c()
			else
				c:Disconnect()
			end
		end)
	end
	function ctx.alive(): boolean
		return not ctx.dead
	end
	function ctx.listen(fn: (changed: { [string]: boolean }) -> ())
		ctx.track(State.listen(function(changed)
			if not ctx.dead then
				fn(changed)
			end
		end))
	end
	active = ctx
	if def.song then
		Sfx.song(def.song)
	end
	local ok, err = pcall(def.build, ctx, params or {})
	if not ok then
		warn("[UI] " .. name .. ": " .. tostring(err))
		UI.text(root, "This screen hit a problem. Go back and try again.", { 20, 20, -20, 40 }, { color = Theme.bad })
	end
end

local function travel(name: string, params: any)
	if moving then
		queued = { name, params }
		return
	end
	moving = true
	UI.wipe(function()
		mount(name, params)
	end)
	moving = false
	if queued then
		local q = queued
		queued = nil
		travel(q[1], q[2])
	end
end

function App.go(name: string, params: any?)
	if moving then
		return
	end
	if App.current and not App.screen(App.current).bare then
		table.insert(history, { App.current, activeParams })
		if #history > 12 then
			table.remove(history, 1)
		end
	end
	local last = history[#history]
	if last and last[1] == name then
		table.remove(history) -- returning from a fight should not stack the same screen twice
	end
	if name == "Home" then
		history = {}
	end
	travel(name, params)
end

-- params replaces what the earlier screen was opened with.
function App.back(params: any?)
	if moving then
		return
	end
	local last = table.remove(history)
	if last then
		travel(last[1], params or last[2])
	elseif App.current ~= "Home" then
		travel("Home", nil)
	end
end

-- After changing profiles: nothing on screen belongs to this one any more.
function App.restart()
	while moving do
		task.wait()
	end
	history, queued = {}, nil
	travel("Home", nil)
end

function App.start()
	State.listen(function(changed)
		if changed.coins or changed.gems or changed.tokens or changed.essence then
			rollAmounts()
		end
	end)
	table.insert(UI.resized, function()
		if App.current and not moving and not App.screen(App.current).solid then
			mount(App.current, activeParams)
		end
	end)
	mount("Title", {})
end

return App
