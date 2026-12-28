--!strict
-- Daily login, daily quests, the guided journey, and achievements.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Cards = require(Client.Cards)
local Quests = require(RS.QuestData.Quests)
local Ironman = require(RS.Shared.Ironman)

local Screen = { title = "QUESTS", song = "menu" }
local TABS = { "DAILY", "JOURNEY", "ACHIEVEMENTS" }
local view = { tab = "DAILY" }

function Screen.build(ctx: any, params: any)
	local root, W = ctx.root, ctx.W
	UI.frame(root, { 0, 0, 0, 0 }, Theme.night)
	if params.tab then
		view.tab = params.tab
	end
	local body = UI.frame(root, { 10, 50, -10, -8 })
	local bw = W - 20
	local draw: () -> ()

	-- One quest line. state: "ready" | "claimed" | "open" | "later"
	local function row(parent: Instance, y: number, w: number, q: any, n: number, state: string)
		local box = UI.panel(parent, { 0, y, w, 62 }, { color = state == "claimed" and Theme.panel or Theme.raised, edge = state == "ready" and Theme.gold or nil, notch = 2 })
		local faded = state == "claimed" or state == "later"
		UI.text(box, q.name, { 14, 7, 250, 14 }, { font = "title", size = 9, color = faded and Theme.muted or Theme.gold })
		UI.text(box, q.desc, { 14, 23, w * 0.42, 16 }, { size = 15, color = faded and Theme.muted or Theme.text })
		if state ~= "later" then
			UI.bar(box, { 14, 42, w * 0.38, 13 }, state == "open" and Theme.info or Theme.good, n / q.goal, { text = UI.short(n) .. " / " .. UI.short(q.goal), size = 13 })
		end
		Cards.bundle(box, w * 0.47, 19, State.prize(q.reward), { width = w * 0.5 - 130 })
		if state == "claimed" then
			UI.icon(box, "check", 0x74DB74, { -24, "c", 30, 30 })
		elseif state == "later" then
			UI.icon(box, "lock", 0x6E6A80, { -26, "c", 26, 26 })
		elseif state == "ready" or q.go then
			UI.button(box, { -10, 13, 104, 36 }, { text = state == "ready" and "CLAIM" or "GO", kind = state == "ready" and "primary" or "quiet", name = q.id, sound = state == "ready" and "claim" or nil, onClick = function()
				if state ~= "ready" then
					App.go(q.go)
					return
				end
				local ok, r = State.request("quest.claim", { id = q.id })
				if ok then
					Cards.toastReward(r.reward)
				end
			end })
		end
	end

	local pages: { [string]: () -> () } = {}

	function pages.DAILY()
		local p = State.p
		local scroll = UI.scroll(body, { 0, 0, 0, 0 }, { auto = false })
		local w = bw - 12
		UI.text(scroll, "DAILY GIFT", { 4, 4, 200, 14 }, { font = "title", size = 10, color = Theme.gold })
		UI.text(scroll, "One gift a day. If you miss a day, it waits for you.", { 150, 2, -10, 18 }, { size = 15, color = Theme.muted })
		local cw = w / 7
		for i, full in Quests.login do
			local reward = State.prize(full)
			local today = i == p.login.streak
			local got = i < p.login.streak or today and p.login.claimed
			local box = UI.panel(scroll, { (i - 1) * cw, 26, cw - 5, 92 }, { color = today and Theme.raised or Theme.panel, edge = today and Theme.gold or nil, notch = 2 })
			UI.text(box, "DAY " .. i, { 0, 7, 0, 12 }, { font = "title", size = 8, align = "c", color = today and Theme.gold or Theme.muted })
			local y = 24
			for _, key in Cards.sortedKeys(reward) do
				if y < 70 then
					local icon, color, name = Cards.info(key)
					UI.icon(box, icon, color, { cw / 2 - 32, y, 20, 20 })
					local t = UI.text(box, UI.short(reward[key]), { cw / 2 - 8, y, 50, 20 }, { size = 16, font = "bold" })
					UI.tip(t, name)
					y += 21
				end
			end
			if got then
				UI.frame(box, { 3, 3, -3, -3 }, Theme.ink, { BackgroundTransparency = 0.45, ZIndex = 5 })
				UI.icon(box, "check", 0x74DB74, { "c", "c", 40, 40 }, { ZIndex = 6 })
			end
		end
		UI.button(scroll, { w / 2 - 110, 124, 220, 38 }, { text = p.login.claimed and "CLAIMED TODAY" or "CLAIM DAY " .. p.login.streak, name = "Login", kind = "primary", sound = "claim", disabled = p.login.claimed, onClick = function()
			local ok, r = State.request("login.claim")
			if ok then
				Cards.toastReward(r.reward)
			end
		end })
		UI.text(scroll, "TODAY'S QUESTS", { 4, 176, 200, 14 }, { font = "title", size = 10, color = Theme.gold })
		local left = 86400 - os.time() % 86400
		UI.text(scroll, string.format("New ones in %dh %02dm", math.floor(left / 3600), math.floor(left / 60) % 60), { 200, 174, -14, 18 }, { size = 15, align = "r", color = Theme.muted })
		local y = 198
		for _, q in Quests.daily do
			if table.find(p.daily.list, q.id) then
				local n, ready, claimed = State.quest(q, true)
				row(scroll, y, w, q, n, claimed and "claimed" or ready and "ready" or "open")
				y += 68
			end
		end
		local all = Quests.dailyAll
		local done, ready, claimed = State.dailyAll()
		row(scroll, y, w, all, done, claimed and "claimed" or ready and "ready" or "open")
		y += 68
		scroll.CanvasSize = UDim2.fromOffset(0, y)
	end

	function pages.JOURNEY()
		local scroll = UI.scroll(body, { 0, 0, 0, 0 }, { auto = false })
		local step = State.journeyStep()
		local focus = 0
		for i, q in Quests.journey do
			local n, ready, claimed = State.quest(q)
			if q == step then
				focus = (i - 1) * 68
			end
			row(scroll, (i - 1) * 68, bw - 12, q, n, claimed and "claimed" or q == step and (ready and "ready" or "open") or "later")
		end
		scroll.CanvasSize = UDim2.fromOffset(0, #Quests.journey * 68)
		task.defer(function()
			scroll.CanvasPosition = Vector2.new(0, math.max(focus - 68, 0) * UI.scale)
		end)
	end

	function pages.ACHIEVEMENTS()
		local scroll = UI.scroll(body, { 0, 0, 0, 0 }, { auto = false })
		local rows = {}
		for i, q in Quests.achievements do
			local n, ready, claimed = State.quest(q)
			if not (State.p.iron and Ironman.noQuest[q.stat]) then
				table.insert(rows, { q = q, n = n, state = claimed and "claimed" or ready and "ready" or "open", key = (ready and 0 or claimed and 2 or 1) * 1000 + i })
			end
		end
		table.sort(rows, function(a, b)
			return a.key < b.key
		end)
		for i, r in rows do
			row(scroll, (i - 1) * 68, bw - 12, r.q, r.n, r.state)
		end
		scroll.CanvasSize = UDim2.fromOffset(0, #rows * 68)
	end

	function draw()
		local old = body:FindFirstChildOfClass("ScrollingFrame")
		local at = old and old.CanvasPosition
		UI.clear(body)
		pages[view.tab]()
		if at then
			(body:FindFirstChildOfClass("ScrollingFrame") :: ScrollingFrame).CanvasPosition = at
		end
	end
	UI.tabs(root, { 10, 8, -10, 34 }, TABS, view.tab, function(name)
		view.tab = name
		UI.clear(body)
		draw()
	end)
	draw()
	ctx.listen(function(changed)
		if changed.claimed or changed.daily or changed.login or changed.stats then
			draw()
		end
	end)
end

return Screen
