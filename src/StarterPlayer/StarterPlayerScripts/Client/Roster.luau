--!strict
-- Sorting, filtering and picking from owned heroes.
local RS = game:GetService("ReplicatedStorage")
local Characters = require(RS.CharacterData.Characters)
local Categories = require(RS.CharacterData.Categories)
local Rarity = require(RS.Shared.Rarity)
local Stats = require(RS.Shared.Stats)
local Variation = require(RS.Shared.Variation)
local Theme = require(script.Parent.Theme)
local UI = require(script.Parent.UI)
local State = require(script.Parent.State)
local Cards = require(script.Parent.Cards)

local Roster = {}

Roster.sorts = { "Power", "Base power", "Rarity", "Level", "Newest", "Name" }

function Roster.newFilter(): any
	return { sort = "Power", text = "", rarity = {}, role = {}, category = {}, variation = {}, fav = false }
end

local function passes(set: { [string]: boolean }, value: string): boolean
	return next(set) == nil or set[value] == true
end

function Roster.count(f: any): number
	local n = f.fav and 1 or 0
	for _, set in { f.rarity, f.role, f.category, f.variation } do
		n += State.count(set)
	end
	return n
end

-- Owned uids that match the filter, sorted, favorites kept in place.
function Roster.list(f: any, only: ((string, any, any) -> boolean)?): { string }
	local out, key = {}, {}
	local text = f.text:lower()
	for uid, c in State.p.chars do
		local def = Characters.get(c.id)
		if def and passes(f.rarity, def.rarity) and passes(f.role, def.role) and passes(f.category, def.category) and passes(f.variation, c.v) and (not f.fav or c.fv)
			and (text == "" or def.name:lower():find(text, 1, true) or def.category:lower():find(text, 1, true)) and (not only or only(uid, c, def)) then
			table.insert(out, uid)
			key[uid] = if f.sort == "Power" then State.powerOf(uid)
				elseif f.sort == "Base power" then Stats.basePower(def, c.v)
				elseif f.sort == "Rarity" then Rarity.index(def.rarity) * 1000 + c.lv
				elseif f.sort == "Level" then c.lv
				elseif f.sort == "Newest" then tonumber(uid:match("%d+")) or 0
				else def.name
		end
	end
	local spots = {}
	if f.teamFirst and f.sort ~= "Base power" then -- there the team is measured against the rest
		for i, uid in State.p.teams[State.p.team].slots do
			spots[uid] = i
		end
	end
	table.sort(out, function(a, b)
		if spots[a] or spots[b] then
			return (spots[a] or 99) < (spots[b] or 99)
		elseif key[a] == key[b] then
			return a < b
		elseif f.sort == "Name" then
			return key[a] < key[b]
		end
		return key[a] > key[b]
	end)
	return out
end

function Roster.openFilter(f: any, onChange: () -> ())
	UI.modal({ title = "FILTER HEROES", w = 720, h = 460, onClose = onChange }, function(body, close)
		local scroll = UI.scroll(body, { 0, 0, 0, -48 }, { auto = false })
		local width = math.min(720, UI.W - 20) - 44
		local function draw()
			UI.clear(scroll)
			local y = 0
			local function group(title: string, set: { [string]: boolean }, names: { string }, colorOf: ((string) -> Color3?)?)
				UI.text(scroll, title, { 0, y, 200, 14 }, { font = "title", size = 9, color = Theme.gold })
				y += 19
				y += Cards.chips(scroll, 0, y, width, names, function(n)
					return set[n] == true
				end, function(n)
					set[n] = not set[n] or nil
					draw()
				end, colorOf) + 8
			end
			group("RARITY", f.rarity, Rarity.order, function(n)
				return Rarity.get(n).color
			end)
			group("ROLE", f.role, Stats.roleOrder)
			group("MUTATION", f.variation, Variation.order)
			-- only what you own: there are hundreds of jobs
			local owned, seen = {}, {}
			for _, c in State.p.chars do
				seen[Characters.get(c.id).category] = true
			end
			for _, cat in Categories.all do
				if seen[cat] or f.category[cat] then
					table.insert(owned, cat)
				end
			end
			if #owned > 0 then
				group("CATEGORY", f.category, owned)
			end
			scroll.CanvasSize = UDim2.fromOffset(0, y)
		end
		draw()
		UI.button(body, { 0, -0.01, 150, 38 }, { text = "CLEAR ALL", kind = "quiet", onClick = function()
			f.rarity, f.role, f.category, f.variation, f.fav = {}, {}, {}, {}, false
			draw()
		end })
		UI.button(body, { -0.01, -0.01, 150, 38 }, { text = "DONE", kind = "primary", onClick = close })
	end)
end

-- Puts a hero on the active team. Asks who leaves when it is full. Says what happened.
function Roster.join(uid: string)
	local number = State.p.team
	local team = State.p.teams[number]
	local id = State.p.chars[uid].id
	local name = Characters.get(id).name
	local function put(slot: number)
		if State.request("team.set", { preset = number, slot = slot, uid = uid }) then
			UI.toast(name .. " joined Team " .. number .. ", place " .. slot .. ".", "good", "check", 0x74DB74)
		end
	end
	for slot, other in team.slots do
		if other ~= "" and State.p.chars[other] and State.p.chars[other].id == id then
			-- a team takes one copy of each hero, so the copies trade places
			put(slot)
			return
		end
	end
	local free = table.find(team.slots, "")
	if free then
		put(free)
		return
	end
	Roster.pick({ title = "TEAM FULL: WHO LEAVES?", only = function(other)
		return table.find(team.slots, other) ~= nil
	end }, function(other)
		put(table.find(team.slots, other) :: number)
	end)
end

function Roster.leave(uid: string)
	local number, slot = State.place(uid)
	if number and State.request("team.set", { preset = number, slot = slot, uid = "" }) then
		UI.toast(State.def(uid).name .. " left Team " .. number .. ".", "info")
	end
end

--[[ Modal picker. o: title, only(uid, c, def), sort, empty (text), sub(uid) text,
	extra = { text, onClick } for a second button. ]]
function Roster.pick(o: any, onPick: (string) -> ())
	UI.modal({ title = o.title, w = 740, h = 440 }, function(body, close)
		local f = Roster.newFilter()
		f.sort = o.sort or "Power"
		local uids = Roster.list(f, o.only)
		local scroll = UI.scroll(body, { 0, 0, 0, o.extra and -46 or 0 })
		if #uids == 0 then
			UI.text(body, o.empty or "Nobody fits here yet.", { 20, 40, -20, 60 }, { align = "c", wrap = true, size = 17, color = Theme.muted })
		end
		local set = UI.vgrid(scroll, { w = Cards.W, h = Cards.H, gap = 7, make = function(parent)
			return Cards.character(parent, function(d)
				close()
				onPick(d.uid)
			end)
		end })
		local items = {}
		for _, uid in uids do
			table.insert(items, { uid = uid, sub = o.sub and o.sub(uid) })
		end
		set(items)
		if o.extra then
			UI.button(body, { "c", -0.01, 200, 38 }, { text = o.extra.text, kind = "quiet", onClick = function()
				close()
				o.extra.onClick()
			end })
		end
	end)
end

-- Two heroes side by side, as they are now or both at level 1 without items.
local asBase = false
function Roster.compare(a: string, b: string)
	UI.modal({ title = "COMPARE", w = 700, h = 440 }, function(body)
		local w = math.min(700, UI.W - 20) - 28
		local half = w / 2
		for i, uid in { a, b } do
			local c, def = State.p.chars[uid], State.def(uid)
			local x = (i - 1) * half
			local card = Cards.character(body, function() end)
			card.gui.Position = UDim2.fromOffset(x, 0)
			card.set({ uid = uid })
			UI.text(body, def.name, { x + 104, 2, half - 112, 34 }, { size = 17, font = "bold", wrap = true, valign = "t", color = Rarity.get(def.rarity).color })
			UI.text(body, def.rarity .. " " .. def.role, { x + 104, 38, half - 112, 16 }, { size = 15, color = Theme.muted })
			UI.text(body, "Level " .. c.lv .. ", stage " .. c.ev + 1 .. ", " .. c.st .. " stars", { x + 104, 56, half - 112, 16 }, { size = 15, color = Theme.muted })
			local power, other = State.powerOf(uid), State.powerOf(i == 1 and b or a)
			UI.text(body, "Power " .. UI.short(power), { x + 104, 77, half - 112, 18 }, { font = "bold", size = 16, color = power >= other and Theme.good or Theme.bad })
			local rival = State.p.chars[i == 1 and b or a]
			local base, against = Stats.basePower(def, c.v), Stats.basePower(Characters.get(rival.id), rival.v)
			UI.tip(UI.text(body, "Base power " .. UI.short(base), { x + 104, 97, half - 112, 18 }, { font = "bold", size = 16, color = base >= against and Theme.good or Theme.bad }), Stats.BASE_TIP)
		end
		local now, plain: any, any = nil, nil
		local scroll = UI.scroll(body, { 0, 178, 0, 0 }, { auto = false })
		local function draw()
			now.set({ kind = asBase and "quiet" or "primary" })
			plain.set({ kind = asBase and "primary" or "quiet" })
			UI.clear(scroll)
			local function of(uid: string): any
				return asBase and Stats.baseOf(State.def(uid), State.p.chars[uid].v) or State.statsOf(uid)
			end
			local sa, sb = of(a), of(b)
			for i, stat in Stats.order do
				Cards.statLine(scroll, { 0, (i - 1) * 20, half - 10, 18 }, stat, sa[stat], sb[stat])
				Cards.statLine(scroll, { half, (i - 1) * 20, half - 20, 18 }, stat, sb[stat], sa[stat])
			end
			scroll.CanvasSize = UDim2.fromOffset(0, #Stats.order * 20)
		end
		now = UI.button(body, { 0, 140, half - 6, 30 }, { text = "AS THEY ARE NOW", name = "CompareNow", size = 9, onClick = function()
			asBase = false
			draw()
		end })
		plain = UI.button(body, { half, 140, half - 6, 30 }, { text = "LEVEL 1, NO ITEMS", name = "CompareBase", size = 9, onClick = function()
			asBase = true
			draw()
		end })
		draw()
	end)
end

return Roster
