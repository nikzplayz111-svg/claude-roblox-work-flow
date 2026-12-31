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
local Dungeons = require(RS.DungeonData.Dungeons)
local Config = require(RS.Shared.Config)
local Progress = require(RS.Shared.Progress)

local Guide = { active = false, step = 1, replaying = false, visited = false, lesson = nil :: string?, chosen = false }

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
-- look: instead of hints, for a step that must look at more than the open screen. Returns { say, target }.
type Step = { name: string, visit: string, done: () -> boolean, hints: { [string]: Hint }, look: (() -> (string?, GuiObject?))? }

local function openHint(say: string): Hint
	return { on = function()
		local id = freeCase()
		-- App.shown is the case that is open on the shelf
		if id and App.shown ~= id then
			return id
		end
		return id and State.p.free[id] > 1 and "OpenMax" or "Open1" -- many free ones: all at once
	end, say = say }
end

-- Leads to the first hidden dungeon that is open and not beaten yet. They only show in the list
-- under the land that is picked, so a new player walks right past them.
local function toHidden(): (string?, GuiObject?)
	local p, at = State.p, App.current
	if at == "Results" then
		return "", nil
	elseif at ~= "Home" and at ~= "Dungeons" then
		return nil, nil
	end
	local aim: any = nil
	for _, d in Dungeons.hidden do
		if (p.cleared[d.id] or 0) == 0 and Dungeons.isUnlocked(p.cleared, d.id, "Normal") then
			aim = d
			break
		end
	end
	if not aim then
		local land = Dungeons.list[1]
		for _, d in Dungeons.list do
			if Dungeons.isUnlocked(p.cleared, d.id, "Normal") then
				land = d
			end
		end
		return "Clear " .. land.name .. " first. A hidden dungeon opens right behind it.", Guide.find(at == "Home" and "Dungeons" or "Enter")
	end
	local land = Dungeons.get(aim.land)
	if at == "Home" then
		return "There are hidden dungeons too! Beating " .. land.name .. " opened one. Let's find it.", Guide.find("Dungeons")
	end
	local screen = UI.screenLayer:FindFirstChild("Dungeons")
	if screen and screen:GetAttribute("id") == aim.id then
		return "Hidden dungeons have their own RULE and pay more of one thing. Read it, then press ENTER.", Guide.find("Enter")
	end
	local button = Guide.find(aim.id)
	if button then
		return "There it is: " .. aim.name .. ". The small ones under a land are its hidden dungeons. Tap it.", button
	end
	return "Tap " .. land.name .. ". Its hidden dungeons show up right under it.", Guide.find(land.id)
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
	{ name = "BUILD A TEAM", visit = "Characters", done = function()
		return onTeam() >= math.min(5, State.count(State.p.chars))
	end, hints = {
		Home = { on = "Characters", say = "Heroes only fight when they are on your team. Let's put them there." },
		Characters = { on = "AutoFill", say = "AUTO FILL places your strongest heroes. You can also tap a place on the team, then a hero." },
	} },
	{ name = "FIRST DUNGEON", visit = "Dungeons", done = function()
		return (State.p.stats.runs or 0) > 0
	end, hints = {
		Home = { on = "Dungeons", say = "Your team is ready. Time to fight." },
		Characters = { on = "ToDungeons", say = "Your team is ready. Time to fight." },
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
			local grid = screen and screen:FindFirstChild("HeroGrid", true)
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
	{ name = "HIDDEN DUNGEON", visit = "Dungeons", done = function()
		-- going in once is enough, won or lost
		local screen = App.current == "Dungeons" and UI.screenLayer:FindFirstChild("Dungeons")
		if screen then
			local d = Dungeons.byId[screen:GetAttribute("id") or ""]
			Guide.chosen = d ~= nil and d.land ~= nil
		end
		return (State.p.stats.hiddenruns or 0) > 0 or Guide.chosen and App.current == "Battle"
	end, hints = {}, look = toHidden },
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
local skip: any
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
	skip = UI.button(bubble, { -8, 6, 82, 22 }, { text = "SKIP GUIDE", size = 7, kind = "quiet", name = "SkipGuide", onClick = function()
		if Guide.lesson then
			Guide.lesson = nil
			layer.Visible = false
		else
			Guide.finish(false)
		end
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
			State.p.iron and { "iron", 0xB4BDCC, "Ironman: everything you have, you earned yourself." } or { "anvil", 0x8E99B0, "Craft: 22,000 recipes for gear, potions and food." },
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

-- lessons ---------------------------------------------------------------------------------
-- A short guide for one quest, started by its GO button. It looks at where you are and what you
-- have, and returns { say, target } or nil to stay out of the way. Over when the prize is claimed.
local LESSONS: { [string]: { name: string, look: () -> (string?, GuiObject?) } } = {}

local function canLearn(c: any): boolean
	return c.sk < Progress.skillCap(c)
end

LESSONS.j6 = { name = "HOW TO UPGRADE A SKILL", look = function()
	local p, at = State.p, App.current
	local _, ready = State.quest((State.journeyStep()))
	if ready then
		if at == "Home" then
			return "You did it! Claim your reward.", Guide.find("Goal")
		elseif at == "Quests" then
			return "You did it! Claim your reward.", Guide.find("j6")
		end
		return "Skill upgraded! Every skill of this hero hits harder now. Go back and claim your reward.", Guide.find("Back")
	end
	local need = Progress.levelForSkill(2)
	local able, top: any, topUid = false, nil, nil
	for uid, c in p.chars do
		able = able or canLearn(c)
		if not top or c.lv > top.lv then
			top, topUid = c, uid
		end
	end
	if not top then
		return "You need a hero first. Open a case.", at == "Home" and Guide.find("Cases") or Guide.find("Back")
	end
	local screen = UI.screenLayer:FindFirstChild(at or "")
	local open = at == "Inspect" and screen and screen:GetAttribute("uid") or nil
	local books = State.has("tome_small") + State.has("tome_large") + State.has("tome_grand") > 0
	local function card(good: (string) -> boolean): GuiObject?
		local best: GuiObject? = nil
		for _, g in screen and screen:GetDescendants() or {} do
			local uid = g:GetAttribute("uid")
			if uid and g:IsA("GuiObject") and g.Visible and p.chars[uid] and good(uid) then
				if not best or g.AbsolutePosition.Y * 4 + g.AbsolutePosition.X < best.AbsolutePosition.Y * 4 + best.AbsolutePosition.X then
					best = g
				end
			end
		end
		return best
	end
	if not able and not books then
		local say = "A hero needs level " .. need .. " to upgrade skills. Your best one is level " .. top.lv .. ". Win some dungeons first."
		if at == "Home" then
			return say, Guide.find("Dungeons")
		elseif at == "Characters" or at == "Inspect" then
			return say, Guide.find("Back")
		end
		return nil
	end
	if at == "Home" then
		return "Skills belong to a hero. Open your heroes.", Guide.find("Characters")
	elseif at == "Characters" then
		if able then
			return "Tap a hero who is level " .. need .. " or higher. Only they can upgrade skills.", card(function(uid)
				return canLearn(p.chars[uid])
			end)
		end
		return "A hero needs level " .. need .. " to upgrade skills. Tap your best one, you have tomes to train them.", card(function(uid)
			return uid == topUid
		end)
	elseif open and p.chars[open] then
		local c = p.chars[open]
		if canLearn(c) then
			local button = Guide.find("SkillUp")
			if not button then
				return "This page is about the skills. Open it.", Guide.find("TabSKILLS")
			end
			local coins, essence = Config.skillCost(c.sk)
			if not State.canPay({ coins = coins, essence = essence }) then
				return "This costs " .. coins .. " coins and " .. essence .. " Essence, and you do not have enough yet. Dungeons pay both.", button
			end
			return "Press UPGRADE. It costs " .. coins .. " coins and " .. essence .. " Essence, and makes all skills of this hero stronger.", button
		elseif able then
			return "This hero cannot upgrade right now. Go back and pick one with a higher level.", Guide.find("Back")
		end
		for _, id in { "tome_small", "tome_large", "tome_grand" } do
			if State.has(id) > 0 and Guide.find(id) then
				return "Tomes give XP. Use them until this hero is level " .. need .. ".", Guide.find(id)
			end
		end
		return "This hero needs level " .. need .. ". The GROW page is where you train them.", Guide.find("TabGROW")
	end
	return nil
end }

-- the two quests about hidden dungeons
for _, id in { "j27", "j28" } do
	LESSONS[id] = { name = "HOW TO FIND HIDDEN DUNGEONS", look = function()
		local _, ready = State.quest((State.journeyStep()))
		if ready then
			if App.current == "Home" then
				return "You did it! Claim your reward.", Guide.find("Goal")
			elseif App.current == "Quests" then
				return "You did it! Claim your reward.", Guide.find(id)
			end
			return nil, nil
		end
		local say, target = toHidden()
		return say ~= "" and say or nil, target
	end }
end

-- The GO button of a quest: opens the right screen, and shows how when there is a lesson for it.
function Guide.go(q: any)
	if LESSONS[q.id] and not Guide.active then
		Guide.lesson = q.id
	end
	App.go(q.go or "Dungeons")
end

local function teach()
	local lesson = LESSONS[Guide.lesson :: string]
	local q = State.journeyStep()
	if not q or q.id ~= Guide.lesson then
		Guide.lesson = nil
		layer.Visible = false
		return
	end
	local say: string?, target: GuiObject? = nil, nil
	if not busyScreen() then
		say, target = lesson.look()
	end
	if not say then
		layer.Visible = false
		return
	end
	if target then
		reveal(target)
	end
	layer.Visible, bubble.Visible = true, true
	bubbleTitle.Text = lesson.name
	if say ~= shownText then
		shownText = say
		bubbleText.Text = say
		skip.set({ text = "CLOSE" })
		Sfx.play("hover")
	end
	place(target, target ~= nil)
end

local function tick()
	local step = STEPS[Guide.step]
	if Guide.replaying then
		if step and App.current == step.visit then
			Guide.visited = true
		elseif step and Guide.visited then
			Guide.step += 1
			Guide.visited = false
			if STEPS[Guide.step] and STEPS[Guide.step].visit == "Home" then
				Guide.step += 1 -- nothing to walk to
			end
		end
	else
		while step and step.done() do
			Guide.step += 1
			step = STEPS[Guide.step]
			task.spawn(State.request, "tutorial.set", { step = Guide.step }, true)
		end
	end
	step = STEPS[Guide.step]
	if not step then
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
	local hint: Hint? = step.hints[App.current or ""]
	if step.look then
		local words, spot = step.look()
		hint = if words then { say = words, on = function()
			return spot
		end } else nil
	end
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
		skip.set({ text = "SKIP GUIDE" })
		Sfx.play("hover")
	end
	-- somewhere else entirely: only the back button glows, so looking around stays easy
	bubble.Visible = hint ~= nil
	place(target, hint ~= nil and App.current ~= "Battle" and App.current ~= "Cases" and App.current ~= "Results")
end

-- Picks up where the open profile is.
function Guide.follow()
	Guide.active, Guide.replaying, Guide.visited, Guide.lesson, Guide.chosen = false, false, false, nil, false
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
	if (State.p.funnel or 0) > 0 then -- a first visit: the server counts how far new players get
		task.spawn(function()
			while App.current == nil or App.current == "Title" do
				task.wait(0.1)
			end
			State.request("play", nil, true)
		end)
	end
	task.spawn(function()
		local calm = 0
		while true do
			if Guide.active then
				calm = 0
				tick()
				task.wait(0.05)
			elseif Guide.lesson then
				calm = 0
				teach()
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
