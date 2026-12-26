--!strict
-- Collection Book: every character by category, silhouettes until found, rewards.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sprite = require(Client.Sprite)
local Cards = require(Client.Cards)
local CasesData = require(RS.CaseData.Cases)
local Categories = require(RS.CharacterData.Categories)
local Characters = require(RS.CharacterData.Characters)
local Describe = require(RS.AbilityData.Describe)
local Quests = require(RS.QuestData.Quests)
local Rarity = require(RS.Shared.Rarity)
local Variation = require(RS.Shared.Variation)

local Screen = { title = "COLLECTION BOOK", song = "menu" }
-- The sidebar: core families first, then the fields of work. One group is open at a time.
local groups: { any } = {}
local groupOf: { [string]: any } = {}
for _, key in Categories.familyOrder do
	table.insert(groups, { name = Categories.families[key].name, color = Categories.families[key].color, cats = Categories.families[key].cats })
end
for _, field in Categories.fields do
	table.insert(groups, { name = field.name, color = field.color, cats = field.jobs, shelf = field.shelf })
end
local shelfName: { [string]: string } = {}
for _, shelf in Categories.shelves do
	shelfName[shelf.id] = shelf.name
end
for _, group in groups do
	group.total = 0
	for _, cat in group.cats do
		groupOf[cat] = group
		group.total += #Characters.byCategory[cat]
	end
end

local MAX_RESULTS = 400
local view = { cat = Categories.order[1], open = groups[1] :: any, text = "" }

-- How many heroes were found in each category.
local function tally(): { [string]: number }
	local n = {}
	for id in State.p.book do
		local def = Characters.get(id)
		if def then
			n[def.category] = (n[def.category] or 0) + 1
		end
	end
	return n
end

-- Jobs and categories by name, and heroes by name once you have met them.
local function search(text: string): { any }
	local out = {}
	local hit: { [string]: boolean } = {}
	for _, cat in Categories.all do
		hit[cat] = cat:lower():find(text, 1, true) ~= nil
	end
	for _, def in Characters.list do
		if hit[def.category] or (State.p.book[def.id] and def.name:lower():find(text, 1, true)) then
			table.insert(out, def)
			if #out >= MAX_RESULTS then
				break
			end
		end
	end
	return out
end

local function casesFor(def: any): string
	local names = {}
	for _, case in CasesData.list do
		if CasesData.contains(case, def) then
			table.insert(names, case.name)
		end
	end
	return #names > 0 and table.concat(names, ", ") or "Not in any case yet"
end

local function entry(def: any)
	local known = State.p.book[def.id]
	local r = Rarity.get(def.rarity)
	UI.modal({ title = known and def.name:upper() or "???", w = 640, h = 430, edge = r.color, titleColor = r.color }, function(body, close)
		local show = "Normal"
		local window = UI.panel(body, { 0, 0, 176, 176 }, { color = r.dark, edge = r.color })
		local art = Sprite.label(window, { ZIndex = 2 })
		UI.at(art, { "c", "c", 144, 144 })
		local function draw()
			Sprite.character(art, def.look, show, 0, not known and "silhouette" or nil)
		end
		draw()
		local x = 192
		UI.text(body, def.rarity .. " " .. def.role, { x, 0, 0, 20 }, { size = 18, font = "bold", color = r.color })
		UI.text(body, def.category .. ", " .. Categories.families[def.family].name .. " family", { x, 22, 0, 18 }, { size = 16 })
		UI.text(body, "Found in: " .. casesFor(def), { x, 42, 0, 34 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		if known then
			UI.text(body, def.bio, { x, 78, 0, 50 }, { size = 16, wrap = true, valign = "t" })
			UI.text(body, "Ultimate: " .. def.ult.name, { x, 130, 0, 16 }, { size = 16, font = "bold", color = Theme.gold })
			UI.text(body, Describe.effects(def.ult.segs), { x, 147, 0, 34 }, { size = 14, wrap = true, valign = "t", color = Theme.muted })
		else
			UI.text(body, "Nobody has written this page yet. Open the right case to meet them.", { x, 78, 0, 50 }, { size = 16, wrap = true, valign = "t" })
		end
		local owned = known and State.count(known.v) or 0
		UI.text(body, "FINISHES " .. owned .. "/" .. #Variation.order .. (known and "   DRAWN " .. known.n .. "x" or ""), { 0, 190, 0, 14 }, { font = "title", size = 9, color = Theme.gold })
		local cw = math.floor((math.min(640, UI.W - 20) - 28) / 5)
		for i, v in Variation.order do
			local have = known and known.v[v]
			local cx, cy = (i - 1) % 5 * cw, 210 + math.floor((i - 1) / 5) * 80
			local cell = UI.panel(body, { cx, cy, cw - 5, 75 }, { color = Theme.slot, edge = have and Variation.get(v).color or Theme.ink, notch = 2 })
			local s = Sprite.label(cell, {})
			UI.at(s, { "c", 5, 48, 48 })
			Sprite.character(s, def.look, v, 0, not have and "silhouette" or nil)
			UI.text(cell, v, { 0, 54, 0, 16 }, { size = 14, align = "c", color = have and Variation.get(v).color or Theme.muted })
			if have then
				UI.hit(cell, function()
					show = v
					draw()
				end)
			end
		end
	end)
end

local function rewards(ctx: any)
	UI.modal({ title = "BOOK REWARDS", w = 560, h = 430 }, function(body)
		local scroll = UI.scroll(body, { 0, 0, 0, 0 }, { auto = false })
		local w = math.min(560, UI.W - 20) - 44
		local function draw()
			UI.clear(scroll)
			local n = State.count(State.p.book)
			for i, m in Quests.bookMilestones do
				local claimed = State.p.claimed[m.id]
				local ready = n >= m.count and not claimed
				local row = UI.panel(scroll, { 0, (i - 1) * 56, w, 50 }, { color = Theme.raised, edge = ready and Theme.gold or nil, notch = 2 })
				UI.text(row, UI.short(m.count), { 12, 0, 72, 0 }, { font = "title", size = 12, color = Theme.gold })
				Cards.bundle(row, 92, 13, m.reward)
				if claimed then
					UI.icon(row, "check", 0x74DB74, { -14, "c", 28, 28 })
				else
					UI.button(row, { -8, 8, 104, 34 }, { text = ready and "CLAIM" or UI.short(m.count - n) .. " TO GO", size = 9, kind = "primary", sound = "claim", disabled = not ready, onClick = function()
						local ok, r = State.request("book.claim", { id = m.id })
						if ok then
							Cards.toastReward(r.reward)
							draw()
						end
					end })
				end
			end
			scroll.CanvasSize = UDim2.fromOffset(0, #Quests.bookMilestones * 56)
		end
		draw()
	end)
end

function Screen.build(ctx: any)
	local root, W = ctx.root, ctx.W
	UI.frame(root, { 0, 0, 0, 0 }, Theme.night)
	local total = #Characters.list
	local head = UI.panel(root, { 10, 8, -10, 46 }, {})
	local progress = UI.bar(head, { 14, "c", W - 260, 22 }, Theme.gold, 0, { text = "", size = 15 })
	local rewardBtn = UI.button(head, { -8, 6, 190, 32 }, { text = "REWARDS", icon = "gift", iconColor = 0xE0506A, iconSize = 22, onClick = function()
		rewards(ctx)
	end })
	local listW = 216
	local searchBox = UI.panel(root, { 10, 62, listW - 8, 32 }, { color = Theme.slot, notch = 2, flat = true })
	UI.icon(searchBox, "search", 0xB4BDCC, { 6, "c", 20, 20 })
	local input = UI.new("TextBox", searchBox, { At = { 30, 0, -6, 0 }, BackgroundTransparency = 1, Text = view.text, PlaceholderText = "Find a job or hero", PlaceholderColor3 = Theme.muted, TextColor3 = Theme.text, FontFace = Theme.body, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false })
	local list = UI.scroll(root, { 10, 100, listW, -8 }, { auto = false })
	local main = UI.frame(root, { listW + 18, 62, -8, -8 })
	local title = UI.text(main, "", { 0, 0, 360, 24 }, { font = "title", size = 12, color = Theme.gold })
	local sub = UI.text(main, "", { 0, 24, -170, 18 }, { size = 15, color = Theme.muted })
	local claimHolder = UI.frame(main, { -4, 0, 170, 40 })
	local grid = UI.scroll(main, { 0, 48, 0, 0 })
	local set = UI.vgrid(grid, { w = Cards.W, h = Cards.H, gap = 7, make = function(parent)
		return Cards.character(parent, function(d)
			entry(Characters.get(d.id))
		end)
	end })

	local drawList: () -> ()
	local function drawPage(keep: boolean?)
		UI.clear(claimHolder)
		local defs: { any }
		if view.text ~= "" then
			defs = search(view.text:lower())
			title.Text = "SEARCH"
			sub.Text = #defs == 0 and "No job or hero you have met matches." or #defs .. (#defs >= MAX_RESULTS and "+" or "") .. " matches"
		else
			local cat = view.cat
			defs = table.clone(Characters.byCategory[cat])
			local n, of = tally()[cat] or 0, #defs
			title.Text = cat:upper()
			sub.Text = n .. " of " .. of .. " found, " .. Categories.families[Categories.familyOf[cat]].name .. " family"
			local id = "cat:" .. cat
			if State.p.claimed[id] then
				UI.text(claimHolder, "COMPLETE", { 0, 0, 0, 0 }, { font = "title", size = 10, align = "r", color = Theme.good })
			else
				local b = UI.button(claimHolder, { 0, 0, 0, 36 }, { text = n == of and "CLAIM" or "COMPLETE IT", size = 9, kind = "primary", sound = "claim", disabled = n < of, why = "Find all " .. of .. " for a reward.", onClick = function()
					local ok, r = State.request("book.claim", { id = id })
					if ok then
						Cards.toastReward(r.reward)
					end
				end })
				local pay = Quests.categoryPay(of)
				UI.tip(b.gui, "Reward: " .. pay.gems .. " Gems and " .. pay.essence .. " Essence")
			end
			table.sort(defs, function(a, b)
				local i, j = Rarity.index(a.rarity), Rarity.index(b.rarity)
				if i ~= j then
					return i > j
				end
				return a.name < b.name
			end)
		end
		local items = {}
		for i, def in defs do
			local b = State.p.book[def.id]
			items[i] = { id = def.id, unknown = b == nil, note = b and State.count(b.v) > 1 and State.count(b.v) .. " finishes" or nil, noteColor = Theme.info }
		end
		set(items, keep)
	end

	local function show(cat: string)
		view.cat, view.open = cat, groupOf[cat]
		if view.text ~= "" then
			view.text = ""
			input.Text = ""
		end
		local at = list.CanvasPosition
		drawList()
		list.CanvasPosition = at
		drawPage()
	end

	function drawList()
		UI.clear(list)
		local n, by = State.count(State.p.book), tally()
		progress(n / total, string.format("%s of %s characters  (%.1f%%)", UI.short(n), UI.short(total), n / total * 100))
		local _, ready = State.claimable()
		rewardBtn.set({ kind = ready > 0 and "primary" or "plain" })
		local y = 0
		local heading: string? = nil
		for _, group in groups do
			local open = view.open == group
			local under = group.shelf and shelfName[group.shelf] or "FIRST CASES"
			if under ~= heading then
				heading = under
				UI.text(list, under:upper(), { 4, y + 4, listW - 20, 18 }, { font = "title", size = 8, color = Theme.gold })
				y += 26
			end
			local got = 0
			for _, cat in group.cats do
				got += by[cat] or 0
			end
			local head = UI.button(list, { 0, y, listW - 14, 34 }, { text = "", name = "Group " .. group.name, kind = open and "plain" or "quiet", onClick = function()
				view.open = not open and group or nil
				local at = list.CanvasPosition
				drawList()
				list.CanvasPosition = at
			end })
			UI.frame(head.body, { 7, 9, 5, 13 }, Theme.hex(group.color))
			UI.text(head.body, group.name, { 18, 0, -62, 0 }, { size = 15, font = "bold", trunc = true })
			UI.text(head.body, UI.short(got) .. "/" .. group.total, { -8, 0, 60, 0 }, { size = 14, align = "r", color = got == group.total and Theme.good or Theme.muted })
			y += 38
			if open then
				for _, cat in group.cats do
					local have, of = by[cat] or 0, #Characters.byCategory[cat]
					local on = view.cat == cat and view.text == ""
					local b = UI.button(list, { 10, y, listW - 24, 30 }, { text = "", name = cat, kind = on and "primary" or "quiet", onClick = function()
						show(cat)
					end })
					UI.text(b.body, cat, { 8, 0, -50, 0 }, { size = 15, font = "bold", trunc = true, color = on and Theme.ink or Theme.text })
					UI.text(b.body, have .. "/" .. of, { -8, 0, 50, 0 }, { size = 14, align = "r", color = on and Theme.ink or have == of and Theme.good or Theme.muted })
					y += 34
				end
				y += 4
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, y)
	end
	local typed = 0
	input:GetPropertyChangedSignal("Text"):Connect(function()
		if #input.Text > 24 then
			input.Text = input.Text:sub(1, 24)
		end
		typed += 1
		local mine = typed
		task.delay(0.25, function() -- wait for a pause in typing
			if mine == typed and ctx.alive() and view.text ~= input.Text then
				view.text = input.Text
				drawPage()
			end
		end)
	end)
	drawList()
	drawPage()
	ctx.listen(function(changed)
		if changed.book or changed.claimed then
			drawList()
			drawPage(true)
		end
	end)
end

return Screen
