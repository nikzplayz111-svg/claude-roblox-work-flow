--!strict
-- Main menu: your team in front of the latest dungeon, the next goal, and navigation.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Scene = require(Client.Scene)
local Sprite = require(Client.Sprite)
local Puppet = require(Client.Puppet)
local Moves = require(Client.Moves)
local Sfx = require(Client.Sfx)
local Cards = require(Client.Cards)
local Daily = require(Client.Daily)
local Arena = require(RS.Shared.Arena)
local Level = require(RS.Shared.PlayerLevel)
local Characters = require(RS.CharacterData.Characters)
local Dungeons = require(RS.DungeonData.Dungeons)
local WeekBoss = require(RS.DungeonData.WeekBoss)
local Synergy = require(RS.Shared.Synergy)
local Quests = require(RS.QuestData.Quests)
local Ironman = require(RS.Shared.Ironman)
local History = require(RS.Shared.History)

local Home = { title = "EVERYTHING PIXEL", song = "menu" }

local NAV = {
	{ "Characters", "HEROES & TEAM", "team", 0x4FA4F7 }, { "Book", "BOOK", "book", 0xB36BF2 }, { "Bag", "BAG", "bag", 0xC98F55 },
	{ "Craft", "CRAFT", "anvil", 0x8E99B0, "An ironman cannot craft." }, { "Quests", "QUESTS", "scroll", 0x74DB74 }, { "Shop", "SHOP", "coin", 0xF2BE2E, "An ironman cannot buy anything." }, { "Settings", "OPTIONS", "gear", 0xB4BDCC },
}

function Home.build(ctx: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	local p = State.p
	local place = Dungeons.list[1]
	for _, d in Dungeons.list do
		if Dungeons.isUnlocked(p.cleared, d.id, "Normal") then
			place = d
		end
	end
	local navH = 62
	local scene = Scene.build(root, W, H, place, 0.55)

	-- team on the floor
	local team = p.teams[p.team]
	local slots = Synergy.formations[team.form].slots
	local bobbers = {}
	local size = math.floor(math.clamp(H * 0.3, 96, 144) / 24) * 24
	local floorH = H - navH - scene.floorY
	for i = 1, 5 do
		local uid = team.slots[i]
		local c = p.chars[uid]
		if c then
			local def = Characters.get(c.id)
			local s = slots[i]
			local x = W * 0.12 + s[1] * W * 0.115 + s[2] * 7
			local y = scene.floorY + 14 + s[2] / 6 * (floorH - 40)
			local z = 10 + math.floor(s[2] * 2)
			UI.frame(scene.root, { math.floor(x + size * 0.18), math.floor(y - 4), math.floor(size * 0.62), 8 }, Theme.ink, { BackgroundTransparency = 0.6, ZIndex = z })
			local art = UI.frame(scene.root, { math.floor(x), math.floor(y - size + 4), size, size }, nil, { ZIndex = z + 1 })
			local pup = Puppet.new(art, def.look, c.v, State.look(c), false, size)
			local hit = UI.hit(art, function()
				App.go("Inspect", { uid = uid })
			end)
			UI.tip(hit, "<b>" .. def.name .. "</b>\nLevel " .. c.lv .. " " .. def.role)
			table.insert(bobbers, { pup = pup, y = math.floor(y - size + 4), x = math.floor(x), p = i * 1.3 })
		end
	end
	if UI.motion then
		-- they breathe, and now and then one of them shows a move
		local nextMove, last = os.clock() + 1.2, 0
		ctx.track(RunService.RenderStepped:Connect(function(dt)
			local t = os.clock()
			if t > nextMove and #bobbers > 0 then
				nextMove = t + 1.6 + math.random() * 2.4
				last = (last + math.random(1, math.max(#bobbers - 1, 1)) - 1) % #bobbers + 1
				local b = bobbers[last]
				local moves = { Moves.ready, Moves.ready, Moves.cheers[2], Moves.cheers[3], Moves.cheers[4], Moves.list.play[1] }
				b.pup.act(b.pup.held and moves[math.random(#moves)] or Moves.cheers[4], t)
			end
			for _, b in bobbers do
				b.pup.live(t, dt, b.x, b.y, b.p)
			end
		end))
	end
	if #bobbers == 0 then
		UI.text(scene.root, State.count(p.chars) == 0 and "Nobody here yet.\nOpen a case to meet your first hero!" or "Your team is empty.\nTap HEROES & TEAM below and pick up to five.", { W * 0.06, scene.floorY + 10, W * 0.5, 60 }, { size = 18, font = "bold", stroke = 2, z = 20, wrap = true })
	end

	-- right side: the two things you do most
	local rw = math.min(W * 0.34, 330)
	local bx = W - rw - 14
	local bh = math.min((H - navH - 24) * 0.3, 84)
	local midY = math.max(H - navH - bh * 2 - 26, 102)
	local free = 0
	for _, n in p.free do
		free += n
	end
	local play = UI.button(root, { bx, midY, rw, bh }, { text = "", kind = "good", name = "Dungeons", onClick = function()
		App.go("Dungeons")
	end, z = 5 })
	UI.icon(play.body, "door", 0x8E99B0, { 14, "c", bh * 0.68, bh * 0.68 })
	UI.text(play.body, "DUNGEONS", { bh * 0.68 + 28, bh * 0.2, -8, 18 }, { font = "title", size = 16 })
	UI.text(play.body, "Next: " .. place.name, { bh * 0.68 + 28, bh * 0.52, -8, 18 }, { size = 16, trunc = true })
	local cases = UI.button(root, { bx, midY + bh + 12, rw, bh }, { text = "", kind = "primary", name = "Cases", onClick = function()
		App.go("Cases")
	end, z = 5 })
	UI.icon(cases.body, "chest", 0xC9603A, { 14, "c", bh * 0.68, bh * 0.68 })
	UI.text(cases.body, "OPEN CASES", { bh * 0.68 + 28, bh * 0.2, -8, 18 }, { font = "title", size = 16, color = Theme.ink })
	UI.text(cases.body, free > 0 and free .. " free " .. (free == 1 and "case" or "cases") .. " waiting" or "New faces from 100 coins", { bh * 0.68 + 28, bh * 0.52, -8, 18 }, { size = 16, color = Theme.ink, font = "bold" })

	-- next goal
	local goal = UI.frame(root, { 12, 10, math.min(W - rw - 44, 430), 60 }, nil, { ZIndex = 6 })
	local function drawGoal()
		UI.clear(goal)
		local q = State.journeyStep()
		if not q then
			return
		end
		local n, ready = State.quest(q)
		local box = UI.panel(goal, { 0, 0, 0, 0 }, { edge = ready and Theme.gold or Theme.trim })
		UI.icon(box, "compass", 0xF2BE2E, { 10, "c", 38, 38 })
		UI.text(box, q.name, { 58, 8, -120, 16 }, { font = "title", size = 10, color = Theme.gold, trunc = true })
		UI.text(box, q.desc .. (q.goal > 1 and " (" .. n .. "/" .. q.goal .. ")" or ""), { 58, 27, -112, 26 }, { size = 15, wrap = true, valign = "t" })
		UI.button(box, { -9, 11, 94, 36 }, { text = ready and "CLAIM" or "GO", kind = ready and "primary" or "plain", sound = ready and "claim" or "click", name = "Goal", onClick = function()
			if ready then
				local ok, r = State.request("quest.claim", { id = q.id })
				if ok then
					Cards.toastReward(r.reward)
				end
			else
				require(Client.Guide).go(q)
			end
		end })
	end
	drawGoal()

	-- everything else to do, in two rows
	local gw = math.min(W - rw - 44, 540)
	local cell = (gw - 4 * 6) / 5
	local function spot(i: number, name: string, text: string, icon: string, color: any, tip: any, onClick: () -> (), why: string?): any
		local b = UI.button(root, { 12 + (i - 1) % 5 * (cell + 6), 78 + (i - 1) // 5 * 44, cell, 40 }, { text = "", kind = "plain", name = name, z = 6, tip = tip, disabled = why ~= nil, why = why, onClick = onClick })
		UI.icon(b.body, icon, color, { 5, "c", 26, 26 })
		UI.text(b.body, text, { 34, 0, -2, 0 }, { font = "title", size = 8 })
		return b
	end
	local function open(name: string): () -> ()
		return function()
			App.go(name)
		end
	end
	local _, rank = Arena.rank(p.arena.pts)
	spot(4, "Arena", "ARENA", "trophy", rank.color, "<b>Arena</b>\nFight other teams. Your rank: " .. rank.name, open("Arena"))
	local daily = spot(6, "Daily", "DAILY", "gift", 0xE0506A, function()
		return "<b>Daily gift</b>\n" .. (Daily.ready() and "Ready!" or "In " .. Daily.countdown())
	end, Daily.show)
	spot(1, "Infinity", "INFINITY", "orb", 0xB36BF2, function()
		return "<b>Infinity Dungeon</b>\nBest floor: " .. State.p.infinity.best
	end, open("Infinity"))
	spot(2, "Raids", "RAIDS", "skull", 0xF0833A, "<b>Raids</b>\nHuge dungeons with up to four players.", open("Raids"))
	local tradeButton = spot(7, "Trade", "TRADE", "ring", 0x74DB74, "<b>Trade</b>\nSwap heroes, items and coins. Opens at level " .. Level.TRADE .. ".", open("Trade"), p.iron and "An ironman cannot trade." or nil)
	spot(8, "Boards", "TOP", "crown", 0xF2BE2E, "<b>Leaderboards</b>\nDeepest floor, rarest hero, best guild and more.", open("Boards"))
	local weekly = spot(3, "WeekBoss", "BOSS", "skull", 0xE0506A, function()
		return "<b>Boss of the week</b>\nEveryone in the game fights " .. require(RS.DungeonData.Enemies).get(WeekBoss.of(WeekBoss.week()).id).name .. " together."
	end, open("WeekBoss"))
	spot(5, "Guild", "GUILD", "banner", 0x4FA4F7, "<b>Guild</b>\nTeam up with friends for guild raids.", open("Guild"))
	spot(9, "Base", "BASE", "home", 0xC98F55, "<b>Your base</b>\nShow off your best heroes and trophies.", open("Base"))
	spot(10, "Profiles", "PROFILE", p.iron and "iron" or "team", p.iron and 0xB4BDCC or 0x4FA4F7, "<b>Profiles</b>\nStart again without losing this one, or play as an ironman. This is profile " .. State.slot .. ".", open("Profiles"))
	local tradeLock = UI.icon(tradeButton.body, "lock", 0xF2BE2E, { -4, 3, 16, 16 }, { ZIndex = 4 })
	local function mark(button: any): Frame
		local badge = UI.panel(button.gui, { 0, 0, 22, 20 }, { color = Theme.hex(0xC23B4E), notch = 2, z = 8 })
		badge.Position = UDim2.new(1, -18, 0, -6)
		UI.text(badge, "!", { 0, 0, 0, 0 }, { font = "title", size = 10, align = "c", z = 9 })
		return badge
	end
	local dailyBadge, weeklyBadge = mark(daily), mark(weekly)
	local function drawDaily()
		local w = State.p.weekly
		dailyBadge.Visible = Daily.ready()
		weeklyBadge.Visible = (State.p.cleared[WeekBoss.UNLOCK] or 0) > 0 and (w.day ~= os.time() // 86400 or w.used < WeekBoss.TRIES)
	end
	task.spawn(function()
		while ctx.alive() do
			drawDaily()
			task.wait(1)
		end
	end)

	-- the history update; on a low screen it shares a row with the achievements
	local low = midY < 148
	local half = (rw - 6) / 2
	local past = UI.button(root, low and { bx + half + 6, 61, half, 35 } or { bx, 101, rw, 40 }, { text = "", kind = "plain", name = "History", z = 6, onClick = function()
		require(Client.HistoryRoad).show()
	end })
	for i, id in low and { "napoleon_bonaparte" } or { "napoleon_bonaparte", "cleopatra", "alexander_the_great" } do
		local face = UI.frame(past.body, { 5 + (i - 1) * 40, 3, 38, -3 }, nil, { ClipsDescendants = true, ZIndex = 2 })
		local art = Sprite.label(face, {})
		UI.at(art, { -4, 0, 48, 48 })
		Sprite.character(art, Characters.get(id).look, "Normal", 0)
	end
	if low then
		UI.text(past.body, "History", { 46, 0, -4, 0 }, { size = 14, font = "bold" })
	else
		UI.text(past.body, "ROAD OF HISTORY", { 132, 0, -70, 0 }, { font = "title", size = 9 })
	end
	local pastText = UI.text(past.body, "", { -12, 0, 70, 0 }, { size = 15, align = "r" })
	pastText.Visible = not low
	local pastBadge = mark(past)
	local function drawPast()
		pastText.Text = History.found(State.p.book) .. "/" .. #History.list
		pastBadge.Visible = History.ready(State.p) > 0
	end
	drawPast()

	-- your own level
	local levelBox = UI.panel(root, { bx, 10, rw, 46 }, { z = 6 })
	local levelText = Cards.name(levelBox, "", { 12, 5, 110, 16 }, { size = 16, font = "bold", color = Theme.gold }, p.iron)
	local levelNote = UI.text(levelBox, "", { p.iron and 124 or 88, 5, -10, 16 }, { size = 14, align = "r", color = Theme.muted, trunc = true })
	local levelBar = UI.bar(levelBox, { 10, 25, rw - 20, 14 }, Theme.info, 0, { text = "", size = 12 })
	local function drawLevel()
		local level, into, need = Level.of(p.pxp)
		levelText.Text = "Level " .. level
		levelNote.Text = p.iron and "Ironman" or level < Level.TRADE and "Trading opens at level " .. Level.TRADE or "Gift every level"
		levelBar(into / need, into .. "/" .. need)
		tradeLock.Visible = level < Level.TRADE or p.iron == true
	end
	drawLevel()

	local medals = UI.button(root, { bx, 61, low and half or rw, 35 }, { text = "", kind = "plain", name = "Achievements", z = 6, onClick = open("Achievements") })
	UI.icon(medals.body, "trophy", 0xF2BE2E, { 8, "c", 24, 24 })
	if low then
		UI.text(medals.body, "Achievements", { 36, 0, -2, 0 }, { size = 14, font = "bold" })
	else
		UI.text(medals.body, "ACHIEVEMENTS", { 40, 0, -80, 0 }, { font = "title", size = 9 })
	end
	local medalText = UI.text(medals.body, "", { -12, 0, 80, 0 }, { size = 15, align = "r" })
	medalText.Visible = not low
	local medalBadge = mark(medals)

	-- navigation
	local bar = UI.frame(root, { 0, -0.01, 0, navH }, Theme.ink, { ZIndex = 6 })
	UI.wall(bar, { h = navH, bw = 84, bh = 21, stone = Theme.hex(0x2A2731), seed = 5 })
	UI.frame(bar, { 0, 0, 0, 3 }, Theme.trim)
	local badges = {}
	for i, n in NAV do
		local b = UI.button(bar, { 0, 8, 10, navH - 14 }, { text = "", kind = "quiet", name = n[1], disabled = p.iron and n[5] ~= nil, why = n[5], onClick = function()
			App.go(n[1])
		end })
		b.gui.Position = UDim2.new((i - 1) / #NAV, 5, 0, 8)
		b.gui.Size = UDim2.new(1 / #NAV, -10, 0, navH - 15)
		UI.icon(b.body, n[3], n[4], { "c", 3, 28, 28 })
		if p.iron and n[5] then
			UI.icon(b.body, "lock", 0xF2BE2E, { -4, 3, 16, 16 }, { ZIndex = 4 })
		end
		UI.text(b.body, n[2], { 0, 31, 0, 12 }, { font = "title", size = 8, align = "c" })
		badges[n[1]] = UI.panel(b.gui, { 2, -3, 22, 20 }, { color = Theme.hex(0xC23B4E), notch = 2, z = 8 })
		badges[n[1]].Position = UDim2.new(1, -20, 0, -5)
		UI.text(badges[n[1]], "!", { 0, 0, 0, 0 }, { font = "title", size = 10, align = "c", z = 9 })
		badges[n[1]].Visible = false
	end
	local function drawBadges()
		local quests, book, achievements = State.claimable()
		medalBadge.Visible = achievements > 0
		local done, all = 0, 0
		for _, q in Quests.achievements do
			if not (State.p.iron and Ironman.noQuest[q.stat]) then
				all += 1
				done += State.p.claimed[q.id] and 1 or 0
			end
		end
		medalText.Text = done .. "/" .. all
		badges.Quests.Visible, badges.Book.Visible = quests > 0, book > 0
		local empty = table.find(p.teams[p.team].slots, "")
		badges.Characters.Visible = empty ~= nil and State.count(p.chars) > 5 - State.count(p.teams[p.team].slots) and #bobbers < math.min(State.count(p.chars), 5)
	end
	drawBadges()
	-- a present from the owner of the game
	for _, state in p.gifts or {} do
		if state == 1 then
			task.delay(0.6, function()
				if not ctx.alive() then
					return
				end
				local ok, r = State.request("gift.open", nil, true)
				if ok and #r.lines > 0 then
					Sfx.play("claim")
					if UI.confirm({ title = "A GIFT FOR YOU!", text = "You got " .. table.concat(r.lines, " and ") .. ". They are waiting for you under OPEN CASES.", yes = "OPEN CASES", no = "LATER" }) then
						App.go("Cases", { id = r.case })
					end
				end
			end)
			break
		end
	end
	ctx.listen(function()
		drawGoal()
		drawPast()
		drawDaily()
		drawLevel()
		drawBadges()
	end)
end

return Home
