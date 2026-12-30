--!strict
-- Heroes and team in one place: the team on the left, everyone you own on the right.
-- Tap a hero to look at them, or tap a place on the team first to put someone there.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Cards = require(Client.Cards)
local Roster = require(Client.Roster)
local TeamPanel = require(Client.TeamPanel)
local Characters = require(RS.CharacterData.Characters)
local Progress = require(RS.Shared.Progress)
local Rarity = require(RS.Shared.Rarity)

local Screen = { title = "HEROES & TEAM", song = "menu" }

local filter = Roster.newFilter()
filter.teamFirst = true

function Screen.build(ctx: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.wall(root)
	local releasing = false
	local picked: { [string]: boolean } = {}
	local refresh: (boolean?) -> ()
	local place: number? = nil -- the place on the team that waits for a hero
	local drawTeam: () -> ()
	local sideW = 300
	local left = sideW + 18
	local room = W - left - 10

	-- toolbar
	local bar = UI.frame(root, { left, 8, -10, 36 })
	local sw = math.max(room - 386, 110)
	local search = UI.panel(bar, { 0, 0, sw, 34 }, { color = Theme.slot, notch = 2, flat = true })
	UI.icon(search, "search", 0xB4BDCC, { 6, "c", 20, 20 })
	local box = UI.new("TextBox", search, { At = { 30, 0, -6, 0 }, BackgroundTransparency = 1, Text = filter.text, PlaceholderText = sw > 150 and "Name or job" or "Search", PlaceholderColor3 = Theme.muted, TextColor3 = Theme.text, FontFace = Theme.body, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false })
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if #box.Text > 24 then
			box.Text = box.Text:sub(1, 24)
		end
		filter.text = box.Text
		refresh()
	end)
	local sortBtn: any
	sortBtn = UI.button(bar, { sw + 5, 0, 138, 34 }, { text = "Sort: " .. filter.sort, font = "bold", size = 16, kind = "quiet", onClick = function()
		local i = table.find(Roster.sorts, filter.sort) or 1
		filter.sort = Roster.sorts[i % #Roster.sorts + 1]
		sortBtn.set({ text = "Sort: " .. filter.sort })
		refresh()
	end })
	local filterBtn: any
	local function filterText(): string
		local n = Roster.count(filter)
		return n > 0 and "Filter " .. n or "Filter"
	end
	filterBtn = UI.button(bar, { sw + 148, 0, 80, 34 }, { text = filterText(), font = "bold", size = 16, kind = "quiet", onClick = function()
		Roster.openFilter(filter, function()
			if ctx.alive() then
				filterBtn.set({ text = filterText() })
				refresh()
			end
		end)
	end })
	local favBtn: any
	favBtn = UI.button(bar, { sw + 233, 0, 38, 34 }, { icon = "heart", iconColor = 0xFF6B8A, iconSize = 22, kind = filter.fav and "primary" or "quiet", tip = "Favorites only", onClick = function()
		filter.fav = not filter.fav
		favBtn.set({ kind = filter.fav and "primary" or "quiet" })
		filterBtn.set({ text = filterText() })
		refresh()
	end })

	local grid = UI.scroll(root, { left, 52, -6, -6 })
	grid.Name = "HeroGrid"
	local prompt = UI.frame(root, { left, 48, -10, 40 }) -- says what a tap does while a place waits
	local footer = UI.panel(root, { left, -8, -10, 52 }, { edge = Theme.bad })
	footer.Visible = false
	local empty = UI.text(root, "", { left + 20, 130, -30, 60 }, { align = "c", wrap = true, size = 17, color = Theme.muted })

	local set = UI.vgrid(grid, { w = Cards.W, h = Cards.H, gap = 8, make = function(parent)
		return Cards.character(parent, function(d)
			if place then
				local slot = place
				local team = State.p.teams[State.p.team]
				local was = team.slots[slot]
				if State.request("team.set", { preset = State.p.team, slot = slot, uid = d.uid }) then
					UI.toast(State.def(d.uid).name .. " is on Team " .. State.p.team .. ", place " .. slot .. ".", "good", "check", 0x74DB74)
					-- filling an empty team: the next empty place waits right away
					place = was == "" and table.find(State.p.teams[State.p.team].slots, "") or nil
					drawTeam()
					refresh()
				end
				return
			elseif not releasing then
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
		local top = place and 94 or 52
		grid.Position = UDim2.fromOffset(left, top)
		grid.Size = UDim2.new(1, -left - 6, 1, -top - (releasing and 68 or 6))
		if not releasing then
			return
		end
		-- UI.clear removed the panel art too, so repaint a plain one
		local box2 = UI.panel(footer, { 0, 0, 0, 0 }, { edge = Theme.bad })
		local n, coins, essence = value()
		UI.text(box2, n == 0 and "Tap heroes" or n .. " chosen", { 12, 0, 100, 0 }, { size = 16, font = "bold" })
		if n > 0 then
			Cards.bundle(box2, 100, 13, { coins = coins, essence = essence })
		end
		UI.button(box2, { -124, 8, 126, 36 }, { text = "PICK SPARES", size = 8, kind = "quiet", tip = "Picks extra copies of heroes you own more than once. Keeps your best copy, special finishes, and anything protected.", onClick = function()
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
		UI.button(box2, { -10, 8, 108, 36 }, { text = "RELEASE", size = 9, kind = "danger", disabled = n == 0, onClick = function()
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

	local function drawPrompt()
		UI.clear(prompt)
		prompt.Visible = place ~= nil
		if not place then
			return
		end
		local slot: number = place
		local uid = State.p.teams[State.p.team].slots[slot]
		local c = State.p.chars[uid]
		local box2 = UI.panel(prompt, { 0, 0, 0, 0 }, { color = Theme.hex(0x54451C), edge = Theme.gold, notch = 2 })
		UI.text(box2, c and "Tap who takes over from " .. State.def(uid).name .. ", or another place to swap." or "Tap a hero for place " .. slot .. ".", { 12, 0, c and -244 or -92, 0 }, { size = 14, font = "bold", wrap = true })
		UI.button(box2, { -5, 4, 78, 31 }, { text = "CANCEL", name = "PlaceCancel", size = 8, kind = "quiet", onClick = function()
			place = nil
			drawTeam()
			refresh()
		end })
		if c then
			UI.button(box2, { -87, 4, 78, 31 }, { text = "TAKE OFF", name = "PlaceEmpty", size = 8, kind = "quiet", onClick = function()
				if State.request("team.set", { preset = State.p.team, slot = slot, uid = "" }) then
					drawTeam()
					refresh()
				end
			end })
			UI.button(box2, { -169, 4, 70, 31 }, { text = "LOOK", name = "PlaceLook", size = 8, kind = "primary", tip = "Level, gear and skills of this hero.", onClick = function()
				App.go("Inspect", { uid = uid })
			end })
		end
	end

	function refresh(keep: boolean?)
		local team = State.p.teams[State.p.team]
		local uids = Roster.list(filter, place and function(uid, c)
			-- one copy of a hero per team, and whoever is on it already moves by tapping the places
			for s, other in team.slots do
				if other == uid or s ~= place and State.p.chars[other] and State.p.chars[other].id == c.id then
					return false
				end
			end
			return true
		end or nil)
		local items = {}
		for i, uid in uids do
			items[i] = { uid = uid, selected = picked[uid], note = picked[uid] and "RELEASE" or nil, noteColor = picked[uid] and Theme.bad or nil }
		end
		set(items, keep)
		local n = State.count(State.p.chars)
		empty.Text = #uids > 0 and "" or n == 0 and "No heroes yet. Open a case to find some." or place and Roster.count(filter) == 0 and filter.text == "" and "No other heroes yet. Open some cases!" or "Nobody matches that filter."
		drawPrompt()
		drawFooter()
	end

	releaseBtn = UI.button(bar, { -0.01, 0, 108, 34 }, { text = "RELEASE", kind = "quiet", size = 9, tip = "Trade spare heroes for coins and Essence.", onClick = function()
		releasing = not releasing
		if place then
			place = nil
			drawTeam()
		end
		picked = {}
		releaseBtn.set({ text = releasing and "CANCEL" or "RELEASE", kind = releasing and "danger" or "quiet" })
		refresh(true)
	end })

	-- the team
	local side = UI.panel(root, { 10, 8, sideW, -8 }, { soft = true })
	drawTeam = TeamPanel.build(side, sideW - 24, H - 16 - 20, function()
		return place
	end, function(slot)
		if releasing then
			UI.toast("Press CANCEL first. You are releasing heroes.", "info")
			return
		end
		local team = State.p.teams[State.p.team]
		local from = place
		if from and from ~= slot and State.p.chars[team.slots[from]] then
			if State.request("team.set", { preset = State.p.team, slot = slot, uid = team.slots[from] }) then
				place = nil
			end
		else
			place = from ~= slot and slot or nil
		end
		drawTeam()
		refresh()
	end)
	drawTeam()
	refresh()
	ctx.listen(function(changed)
		if changed.team then
			place = nil
		end
		if changed.chars or changed.items or changed.teams or changed.team or changed.passes then
			drawTeam()
			refresh(true)
		end
	end)
end

return Screen
