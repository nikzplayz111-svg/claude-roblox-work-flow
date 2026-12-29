--!strict
--[[
	The new player guide. It never blocks anything: it dims the screen around the next useful
	button, points at it, and moves on when the thing has really been done, in whatever order
	the player does it. Where to point depends on the step and on the screen that is open.
]]
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sfx = require(Client.Sfx)
local Cards = require(Client.Cards)
local Daily = require(Client.Daily)
local Quests = require(RS.QuestData.Quests)
local Cases = require(RS.CaseData.Cases)

local Guide = { active = false, step = 1, replaying = false, visited = false }

local function onTeam(): number
	return State.count(State.p.teams[State.p.team].slots) - (function()
		local empty = 0
		for _, uid in State.p.teams[State.p.team].slots do
			empty += uid == "" and 1 or 0
		end
		return empty
	end)()
end
local function freeCase(): string?
	local free = State.p.free
	if App.shown and (free[App.shown] or 0) > 0 then
		return App.shown -- the open one first, then from the top of the shelf
	end
	for _, case in Cases.list do
		if (free[case.id] or 0) > 0 then
			return case.id
		end
	end
	return nil
end

type Hint = { on: string | (() -> any), say: string, at: string? }
type Step = { name: string, visit: string, done: () -> boolean, hints: { [string]: Hint } }

local function openHint(say: string): Hint
	return { on = function()
		local id = freeCase()
		-- App.shown is the case that is open on the shelf
		return id and App.shown ~= id and id or "Open1"
	end, say = say }
end

local STEPS: { Step } = {
	{ name = "MEET A HERO", visit = "Cases", done = function()
		return next(State.p.chars) ~= nil
	end, hints = {
		Home = { on = "Cases", say = "Welcome! Heroes come out of cases, and your first ones are free. Open the case shelf." },
		Cases = openHint("This case is free. Open it and see who steps out. The odds are always listed on the right."),
	} },
	{ name = "MORE FREE CASES", visit = "Cases", done = function()
		return freeCase() == nil
	end, hints = {
		Home = { on = "Cases", say = "You still have free cases waiting." },
		Cases = openHint("Good start. Cases marked FREE are still yours to open."),
	} },
	{ name = "BUILD A TEAM", visit = "Team", done = function()
		return onTeam() >= math.min(5, State.count(State.p.chars))
	end, hints = {
		Home = { on = "Team", say = "Heroes only fight when they are on your team. Let's put them there." },
		Team = { on = "AutoFill", say = "AUTO FILL places your strongest heroes. You can also tap a place and pick by hand." },
	} },
	{ name = "FIRST DUNGEON", visit = "Dungeons", done = function()
		return (State.p.stats.runs or 0) > 0
	end, hints = {
		Home = { on = "Dungeons", say = "Your team is ready. Time to fight." },
		Team = { on = "ToDungeons", say = "Your team is ready. Time to fight." },
		Dungeons = { on = "Enter", say = "Heroes fight by themselves. Between rooms you choose a blessing for them." },
		Battle = { on = "Boon1", say = "Pick any blessing. It lasts for the rest of this run." },
		Results = { on = "ResultsHome", say = "" },
	} },
	{ name = "WEAR YOUR LOOT", visit = "Inspect", done = function()
		if next(State.p.items) == nil then
			return true
		end
		for _, c in State.p.chars do
			if next(c.eq) then
				return true
			end
		end
		return false
	end, hints = {
		Results = { on = "ResultsHome", say = "The loot is in your bag. Go home and give it to someone." },
		Home = { on = "Characters", say = "Your loot does nothing in the bag. Open your heroes to equip it." },
		Characters = { on = function()
			-- the top left card
			local screen = UI.screenLayer:FindFirstChild("Characters")
			local grid = screen and screen:FindFirstChildWhichIsA("ScrollingFrame", true)
			local best: GuiObject? = nil
			for _, g in grid and grid:GetChildren() or {} do
				if g:IsA("GuiObject") and g.Visible and (not best or g.AbsolutePosition.Y + g.AbsolutePosition.X < best.AbsolutePosition.Y + best.AbsolutePosition.X) then
					best = g
				end
			end
			return best
		end, say = "Heroes on your team come first and have a green ON TEAM ribbon. Tap one." },
		Inspect = { on = function()
			return Guide.find("AutoEquip") and "AutoEquip" or "TabGEAR"
		end, say = "Each hero wears 4 items: a weapon, 2 gear and a charm. AUTO EQUIP on the GEAR page fills them." },
		Bag = { on = "Equip", say = "Pick an item, then choose who wears it." },
	} },
	{ name = "CLAIM A GOAL", visit = "Home", done = function()
		return State.journeyStep() ~= Quests.journey[1]
	end, hints = {
		Home = { on = "Goal", say = "This box always shows your next goal. You finished one, so claim the reward." },
	} },
}

-- finding and pointing ----------------------------------------------------------------
function Guide.find(name: string): GuiObject?
	for _, layer in { UI.screenLayer, UI.topLayer } do
		local g = layer:FindFirstChild(name, true)
		if g and g:IsA("GuiObject") and g.Visible and g.AbsoluteSize.X > 4 then
			return g
		end
	end
	return nil
end

local layer: Frame
local dims: { Frame } = {}
local ring: Frame
local arrow: ImageLabel
local bubble: Frame
local bubbleText: TextLabel
local bubbleTitle: TextLabel
local shownText = ""
local bw, bh = 380, 88

local function make()
	layer = UI.frame(UI.root, { 0, 0, 0, 0 }, nil, { Name = "guide", ZIndex = 25, Visible = false })
	for i = 1, 4 do
		dims[i] = UI.frame(layer, { 0, 0, 0, 0 }, Theme.ink, { BackgroundTransparency = 0.45 })
	end
	ring = UI.frame(layer, { 0, 0, 10, 10 }, nil, { ZIndex = 3 })
	UI.new("UIStroke", ring, { Color = Theme.gold, Thickness = 3, LineJoinMode = Enum.LineJoinMode.Miter })
	arrow = UI.icon(layer, "play", 0xF2BE2E, { 0, 0, 34, 34 }, { ZIndex = 4, AnchorPoint = Vector2.new(0.5, 0.5) })
	bubble = UI.panel(layer, { 0, 0, bw, bh }, { edge = Theme.gold, soft = true, z = 5 })
	UI.icon(bubble, "compass", 0xF2BE2E, { 10, 10, 40, 40 })
	bubbleTitle = UI.text(bubble, "", { 60, 10, -100, 14 }, { font = "title", size = 9, color = Theme.gold })
	bubbleText = UI.text(bubble, "", { 60, 27, -12, 56 }, { size = 16, wrap = true, valign = "t" })
	UI.button(bubble, { -8, 6, 82, 22 }, { text = "SKIP GUIDE", size = 7, kind = "quiet", name = "SkipGuide", onClick = function()
		Guide.finish(false)
	end })
end

local function place(target: GuiObject?, dim: boolean)
	local W, H = UI.W, UI.H
	if not target then
		for _, d in dims do
			d.Visible = false
		end
		ring.Visible, arrow.Visible = false, false
		bubble.Position = UDim2.fromOffset(math.floor((W - bw) / 2), math.floor(H - bh - 10))
		return
	end
	local p = (target.AbsolutePosition - UI.root.AbsolutePosition) / UI.scale
	local s = target.AbsoluteSize / UI.scale
	local pulse = UI.motion and math.sin(os.clock() * 5) * 2 or 0
	local x, y = math.floor(p.X - 5), math.floor(p.Y - 5)
	local w, h = math.ceil(s.X + 10), math.ceil(s.Y + 10)
	local rects = { { 0, 0, W, y }, { 0, y + h, W, H - y - h }, { 0, y, x, h }, { x + w, y, W - x - w, h } }
	for i, r in rects do
		dims[i].Visible = dim
		dims[i].Position, dims[i].Size = UDim2.fromOffset(r[1], r[2]), UDim2.fromOffset(math.max(r[3], 0), math.max(r[4], 0))
	end
	ring.Visible, arrow.Visible = true, true
	ring.Position, ring.Size = UDim2.fromOffset(x - pulse, y - pulse), UDim2.fromOffset(w + pulse * 2, h + pulse * 2)
	-- the bubble goes under the target, or over it when there is no room
	local below = y + h + 40 + bh < H
	local cx = x + w / 2
	local gap = 22 + pulse * 2
	bubble.Position = UDim2.fromOffset(math.floor(math.clamp(cx - bw / 2, 8, W - bw - 8)), below and y + h + 40 or math.max(y - 40 - bh, 4))
	arrow.Position = UDim2.fromOffset(math.floor(cx), math.floor(below and y + h + gap or y - gap))
	arrow.Rotation = below and -90 or 90
	if App.current == "Battle" then
		-- the loot sits above the blessings, so stay off it
		bubble.Position, arrow.Visible = UDim2.fromOffset(math.floor((W - bw) / 2), math.floor(H - bh - 4)), false
	end
end

local function reveal(target: GuiObject)
	-- scroll a hidden list entry into view
	local scroll = target:FindFirstAncestorOfClass("ScrollingFrame")
	if scroll then
		local top = target.AbsolutePosition.Y - scroll.AbsolutePosition.Y
		if top < 0 or top + target.AbsoluteSize.Y > scroll.AbsoluteSize.Y then
			scroll.CanvasPosition += Vector2.new(0, top - scroll.AbsoluteSize.Y * 0.3)
		end
	end
end

-- progress ------------------------------------------------------------------------------
local function closing(gift: any?)
	UI.modal({ title = "YOU KNOW THE ROPES", w = 500, h = 306, edge = Theme.gold }, function(body, close)
		for i, line in {
			State.p.iron and { "iron", 0xB4BDCC, "Ironman: everything you have, you earned yourself." } or { "anvil", 0x8E99B0, "Craft: 15,000 recipes for gear, potions and food." },
			{ "trophy", 0xF2BE2E, "Arena: duel other teams for prizes. You never lose your own things." },
			{ "gift", 0xE0506A, "Daily gift: one every day, and a big one on day seven." },
			{ "book", 0xB36BF2, "Book: every job you complete pays Gems and Essence." },
		} do
			UI.icon(body, line[1] :: any, line[2], { 0, (i - 1) * 42, 34, 34 })
			UI.text(body, line[3] :: any, { 46, (i - 1) * 42, 0, 36 }, { size = 16, wrap = true })
		end
		if gift then
			UI.text(body, "A little something to start with:", { 0, 174, 230, 24 }, { size = 15, color = Theme.muted })
			Cards.bundle(body, 236, 172, gift, {})
		end
		UI.button(body, { "c", -0.01, 200, 42 }, { text = "LET'S GO", name = "GuideDone", kind = "primary", onClick = close })
	end)
	Sfx.fanfare(4)
end

function Guide.finish(completed: boolean)
	if not Guide.active then
		return
	end
	Guide.active = false
	layer.Visible = false
	local ok, r = State.request(completed and "tutorial.finish" or "tutorial.set", { step = 99 }, true)
	if completed then
		closing(ok and r.reward or nil)
	else
		UI.toast("Guide off. You can replay it in Options.", "info")
	end
end

-- From the options screen: walks through the same places, moving on when you have seen each.
function Guide.replay()
	Guide.active, Guide.replaying, Guide.step = true, true, 2
	Guide.visited = false
	App.go("Home")
end

local function busyScreen(): boolean
	return #UI.modalLayer:GetChildren() > 0 or #UI.overlayLayer:GetChildren() > 0
end

local function tick()
	local step = STEPS[Guide.step]
	if Guide.replaying then
		if step and App.current == step.visit then
			Guide.visited = true
		elseif step and Guide.visited then
			Guide.step += 1
			Guide.visited = false
		end
	else
		while step and step.done() do
			Guide.step += 1
			step = STEPS[Guide.step]
			task.spawn(State.request, "tutorial.set", { step = Guide.step }, true)
		end
	end
	step = STEPS[Guide.step]
	if not step or Guide.replaying and Guide.step == #STEPS then
		if not busyScreen() and App.current ~= "Battle" and App.current ~= "Results" then
			Guide.finish(true)
		else
			layer.Visible = false
		end
		return
	end
	if busyScreen() or App.current == "Forge" or App.current == "Title" then
		layer.Visible = false
		return
	end
	local hint = step.hints[App.current or ""]
	local name: any
	local say = "Go back to carry on."
	if hint then
		say = hint.say
		name = type(hint.on) == "function" and (hint.on :: any)() or hint.on :: any
	elseif App.current ~= "Battle" then
		name = "Back"
	end
	local target = typeof(name) == "Instance" and name or name and Guide.find(name)
	if Guide.replaying and Guide.visited and say ~= "" then
		target = Guide.find("Back") or target
	end
	if Guide.replaying and Guide.step == 2 and hint then
		say = App.current == "Home" and "New heroes come out of cases. Open the case shelf." or "Every case lists its odds on the right. Go back when you have looked around."
	end
	if App.current == "Battle" and not target or say == "" then
		layer.Visible = false
		return
	end
	if target then
		reveal(target)
	end
	layer.Visible = true
	bubbleTitle.Text = "STEP " .. Guide.step .. " OF " .. #STEPS .. "  " .. step.name
	if say ~= shownText then
		shownText = say
		bubbleText.Text = say
		Sfx.play("hover")
	end
	-- somewhere else entirely: only the back button glows, so looking around stays easy
	bubble.Visible = hint ~= nil
	place(target, hint ~= nil and App.current ~= "Battle" and App.current ~= "Cases" and App.current ~= "Results")
end

-- Picks up where the open profile is.
function Guide.follow()
	Guide.active, Guide.replaying, Guide.visited = false, false, false
	layer.Visible = false
	Daily.again()
	local p = State.p
	if p.tutorial < 99 then
		if p.tutorial == 0 and (p.stats.runs or 0) > 0 then
			task.spawn(State.request, "tutorial.set", { step = 99 }, true) -- played before the guide existed
		else
			Guide.active, Guide.step = true, math.max(p.tutorial, 1)
		end
	end
end

function Guide.start()
	make()
	Guide.follow()
	task.spawn(function()
		local calm = 0
		while true do
			if Guide.active then
				calm = 0
				tick()
				task.wait(0.05)
			else
				-- the gift calendar waits until Home has been quiet for a moment
				calm = App.current == "Home" and not busyScreen() and calm + 0.25 or 0
				if calm >= 1 then
					calm = 0
					Daily.offer()
				end
				task.wait(0.25)
			end
		end
	end)
end

return Guide
