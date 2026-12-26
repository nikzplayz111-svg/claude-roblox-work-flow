--!strict
-- Hero inventory: browse, sort, filter, search, and release spares.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Cards = require(Client.Cards)
local Roster = require(Client.Roster)
local Characters = require(RS.CharacterData.Characters)
local Progress = require(RS.Shared.Progress)
local Rarity = require(RS.Shared.Rarity)

local Screen = { title = "HEROES", song = "menu" }

local filter = Roster.newFilter()
filter.teamFirst = true

function Screen.build(ctx: any)
	local root, W = ctx.root, ctx.W
	UI.frame(root, { 0, 0, 0, 0 }, Theme.night)
	local releasing = false
	local picked: { [string]: boolean } = {}
	local refresh: (boolean?) -> ()

	-- toolbar
	local bar = UI.frame(root, { 10, 8, -10, 36 })
	local search = UI.panel(bar, { 0, 0, 180, 34 }, { color = Theme.slot, notch = 2, flat = true })
	UI.icon(search, "search", 0xB4BDCC, { 6, "c", 20, 20 })
	local box = UI.new("TextBox", search, { At = { 30, 0, -6, 0 }, BackgroundTransparency = 1, Text = filter.text, PlaceholderText = "Name or job", PlaceholderColor3 = Theme.muted, TextColor3 = Theme.text, FontFace = Theme.body, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false })
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if #box.Text > 24 then
			box.Text = box.Text:sub(1, 24)
		end
		filter.text = box.Text
		refresh()
	end)
	local sortBtn: any
	sortBtn = UI.button(bar, { 188, 0, 150, 34 }, { text = "Sort: " .. filter.sort, font = "bold", size = 16, kind = "quiet", onClick = function()
		local i = table.find(Roster.sorts, filter.sort) or 1
		filter.sort = Roster.sorts[i % #Roster.sorts + 1]
		sortBtn.set({ text = "Sort: " .. filter.sort })
		refresh()
	end })
	local filterBtn: any
	local function filterText(): string
		local n = Roster.count(filter)
		return n > 0 and "Filter (" .. n .. ")" or "Filter"
	end
	filterBtn = UI.button(bar, { 344, 0, 110, 34 }, { text = filterText(), font = "bold", size = 16, kind = "quiet", onClick = function()
		Roster.openFilter(filter, function()
			if ctx.alive() then
				filterBtn.set({ text = filterText() })
				refresh()
			end
		end)
	end })
	local favBtn: any
	favBtn = UI.button(bar, { 460, 0, 40, 34 }, { icon = "heart", iconColor = 0xFF6B8A, iconSize = 22, kind = filter.fav and "primary" or "quiet", tip = "Favorites only", onClick = function()
		filter.fav = not filter.fav
		favBtn.set({ kind = filter.fav and "primary" or "quiet" })
		filterBtn.set({ text = filterText() })
		refresh()
	end })
	local counter = UI.text(bar, "", { 512, 0, 130, 34 }, { size = 15, color = Theme.muted })

	local grid = UI.scroll(root, { 10, 52, -6, -6 })
	local footer = UI.panel(root, { 10, -8, -10, 52 }, { edge = Theme.bad })
	footer.Visible = false
	local empty = UI.text(root, "", { 60, 130, -60, 60 }, { align = "c", wrap = true, size = 17, color = Theme.muted })

	local set = UI.vgrid(grid, { w = Cards.W, h = Cards.H, gap = 8, make = function(parent)
		return Cards.character(parent, function(d)
			if not releasing then
				App.go("Inspect", { uid = d.uid })
				return
			end
			local why = State.protected(d.uid)
			if why then
				UI.toast(why .. ": protected from release.", "bad")
				return
			end
			picked[d.uid] = not picked[d.uid] or nil
			refresh(true)
		end)
	end })

	local function value(): (number, number, number)
		local n, coins, essence = 0, 0, 0
		for uid in picked do
			local c = State.p.chars[uid]
			if c then
				local a, b = Progress.releaseValue(Characters.get(c.id), c)
				n, coins, essence = n + 1, coins + a, essence + b
			else
				picked[uid] = nil
			end
		end
		return n, coins, essence
	end

	local releaseBtn: any
	local function drawFooter()
		UI.clear(footer)
		footer.Visible = releasing
		grid.Size = UDim2.new(1, -16, 1, releasing and -120 or -58)
		if not releasing then
			return
		end
		-- UI.clear removed the panel art too, so repaint a plain one
		local box2 = UI.panel(footer, { 0, 0, 0, 0 }, { edge = Theme.bad })
		local n, coins, essence = value()
		UI.text(box2, n == 0 and "Tap heroes to release" or n .. " chosen", { 14, 0, 170, 0 }, { size = 16, font = "bold" })
		if n > 0 then
			Cards.bundle(box2, 180, 13, { coins = coins, essence = essence })
		end
		UI.button(box2, { -170, 8, 170, 36 }, { text = "PICK SPARES", kind = "quiet", tip = "Picks extra copies of heroes you own more than once. Keeps your best copy, special finishes, and anything protected.", onClick = function()
			picked = {}
			local best: { [string]: string } = {}
			for uid, c in State.p.chars do
				local b = best[c.id]
				if not b or State.powerOf(uid) > State.powerOf(b) then
					best[c.id] = uid
				end
			end
			for uid, c in State.p.chars do
				if best[c.id] ~= uid and c.v == "Normal" and c.lv < 10 and not State.protected(uid) and State.count(picked) < 100 then
					picked[uid] = true
				end
			end
			if next(picked) == nil then
				UI.toast("No spare copies right now.", "info")
			end
			refresh(true)
		end })
		UI.button(box2, { -10, 8, 150, 36 }, { text = "RELEASE", kind = "danger", disabled = n == 0, onClick = function()
			local rare = 0
			for uid in picked do
				if Rarity.index(State.def(uid).rarity) >= 5 or State.p.chars[uid].v ~= "Normal" then
					rare += 1
				end
			end
			local text = "Release " .. n .. (n == 1 and " hero" or " heroes") .. " for " .. UI.short(coins) .. " coins and " .. UI.short(essence) .. " Essence? They leave for good. Their gear returns to your bag."
			if rare > 0 then
				text ..= "\n\nCareful: " .. rare .. (rare == 1 and " of them is" or " of them are") .. " Epic or better, or has a special finish."
			end
			if UI.confirm({ title = "RELEASE HEROES?", text = text, yes = "RELEASE", danger = true, h = 230 }) then
				local uids = {}
				for uid in picked do
					table.insert(uids, uid)
				end
				local ok, r = State.request("char.release", { uids = uids })
				if ok then
					picked = {}
					Cards.toastReward(r.reward)
				end
			end
		end })
	end

	function refresh(keep: boolean?)
		local uids = Roster.list(filter)
		local items = {}
		for i, uid in uids do
			items[i] = { uid = uid, selected = picked[uid], note = picked[uid] and "RELEASE" or nil, noteColor = picked[uid] and Theme.bad or nil }
		end
		set(items, keep)
		local n = State.count(State.p.chars)
		counter.Text = UI.short(n) .. (n == 1 and " hero" or " heroes")
		empty.Text = #uids > 0 and "" or State.count(State.p.chars) == 0 and "No heroes yet. Open a case to find some." or "Nobody matches that filter."
		drawFooter()
	end

	releaseBtn = UI.button(bar, { -0.01, 0, 130, 34 }, { text = "RELEASE", kind = "quiet", size = 9, tip = "Trade spare heroes for coins and Essence.", onClick = function()
		releasing = not releasing
		picked = {}
		releaseBtn.set({ text = releasing and "CANCEL" or "RELEASE", kind = releasing and "danger" or "quiet" })
		refresh(true)
	end })
	if W < 800 then
		counter.Visible = false
	end
	refresh()
	ctx.listen(function(changed)
		if changed.chars or changed.items or changed.teams then
			refresh(true)
		end
	end)
end

return Screen
