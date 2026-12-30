--!strict
-- The team half of the HEROES & TEAM screen: five places, formation, power and team bonuses.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sprite = require(Client.Sprite)
local Cards = require(Client.Cards)
local Roster = require(Client.Roster)
local Characters = require(RS.CharacterData.Characters)
local Config = require(RS.Shared.Config)
local Rarity = require(RS.Shared.Rarity)
local Stats = require(RS.Shared.Stats)
local Synergy = require(RS.Shared.Synergy)
local Duos = require(RS.Shared.Duos)
local Collection = require(RS.Shared.Collection)
local Describe = require(RS.AbilityData.Describe)
local Ability = require(RS.AbilityData.Ability)

local TeamPanel = {}

-- Every hero pair, the ones you can make first.
local function pairsWindow()
	UI.modal({ title = "HERO PAIRS", w = 760, h = 470 }, function(body, close)
		local w = math.min(760, UI.W - 20) - 28
		UI.text(body, "Two heroes who belong together team up for a special attack every " .. Duos.EVERY .. " seconds. Up to " .. Duos.PER_TEAM .. " pairs per team.", { 0, 0, -40, 34 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		local scroll = UI.scroll(body, { 0, 40, 0, 0 }, { auto = false })
		local function draw()
			UI.clear(scroll)
			local team = State.p.teams[State.p.team]
			-- your two strongest heroes of every category
			local top: { [string]: { any } } = {}
			local exact: { [string]: any } = {} -- the strongest copy of every hero, for pairs of two exact heroes
			for uid, c in State.p.chars do
				local cat = Characters.get(c.id).category
				local e = { uid = uid, id = c.id, power = State.powerOf(uid) + (table.find(team.slots, uid) and 1e9 or 0) }
				local copy = exact["#" .. c.id]
				if not copy or e.power > copy.power then
					exact["#" .. c.id] = e
				end
				local list = top[cat]
				if not list then
					top[cat] = { e }
				elseif e.power > list[1].power then
					list[2] = list[1].id ~= e.id and list[1] or list[2]
					list[1] = e
				elseif e.id ~= list[1].id and (not list[2] or e.power > list[2].power) then
					list[2] = e
				end
			end
			local rows = {}
			for _, duo in Duos.list do
				local best: { { any } } = { {}, {} }
				for side = 1, 2 do
					for cat, list in top do
						if duo.sides[side][cat] then
							for _, e in list do
								table.insert(best[side], e)
							end
						end
					end
					if duo.exact then
						for key in duo.sides[side] do
							table.insert(best[side], exact[key])
						end
					end
					table.sort(best[side], function(a, b)
						return a.power > b.power
					end)
				end
				local a, b, sum = best[1][1], best[2][1], -1
				for i = 1, math.min(#best[1], 3) do
					for j = 1, math.min(#best[2], 3) do
						local p, q = best[1][i], best[2][j]
						if p.id ~= q.id and p.power + q.power > sum then
							a, b, sum = p, q, p.power + q.power
						end
					end
				end
				local on = sum >= 2e9
				table.insert(rows, { duo = duo, a = a, b = b, sum = sum, on = on, rank = on and 3 or sum >= 0 and 2 or (a or b) and 1 or 0 })
			end
			table.sort(rows, function(p, q)
				if p.rank ~= q.rank then
					return p.rank > q.rank
				elseif p.sum ~= q.sum then
					return p.sum > q.sum
				end
				return p.duo.i < q.duo.i
			end)
			for i, row in rows do
				local duo = row.duo
				local box = UI.panel(scroll, { 0, (i - 1) * 84, w - 16, 78 }, { color = Theme.raised, edge = row.rank >= 2 and Theme.hex(duo.color) or nil, notch = 2 })
				for side, e in { row.a or false, row.b or false } do
					local cell = UI.panel(box, { 8 + (side - 1) * 74, 7, 64, 64 }, { color = Theme.slot, notch = 2, flat = true })
					if e then
						local art = Sprite.label(cell, { ZIndex = 2 })
						UI.at(art, { "c", 2, 60, 60 })
						local c = State.p.chars[e.uid]
						Sprite.character(art, Characters.get(c.id).look, c.v, State.look(c))
						UI.tip(cell, "<b>" .. Characters.get(c.id).name .. "</b>\n" .. Characters.get(c.id).category)
					else
						UI.text(cell, "?", { 0, 0, 0, 0 }, { font = "title", size = 20, align = "c", color = Theme.muted })
					end
				end
				UI.text(box, "+", { 68, 24, 18, 30 }, { font = "title", size = 12, align = "c", color = Theme.gold, stroke = 2, z = 5 })
				UI.text(box, duo.name, { 158, 7, -120, 18 }, { size = 17, font = "bold", color = Theme.hex(duo.color), trunc = true })
				UI.text(box, duo.who[1] .. " + " .. duo.who[2], { 158, 25, -120, 16 }, { size = 15, font = "bold", trunc = true })
				UI.text(box, duo.text, { 158, 41, -120, 32 }, { size = 13, wrap = true, valign = "t", color = Theme.muted })
				if row.on then
					UI.text(box, "ON TEAM", { -10, 0, 100, 0 }, { font = "title", size = 9, align = "r", color = Theme.good })
				elseif row.rank == 2 then
					UI.button(box, { -8, "c", 104, 38 }, { text = "TEAM UP", name = "Pair" .. duo.id, size = 9, kind = "good", onClick = function()
						local number = State.p.team
						for _, uid in { row.a.uid, row.b.uid } do
							local slots = State.p.teams[number].slots
							if table.find(slots, uid) then
								continue
							end
							-- a copy already there trades places; then a free place; then the weakest leaves
							local spot: number?, low = nil, math.huge
							for s, other in slots do
								local c = State.p.chars[other]
								if c and c.id == State.p.chars[uid].id then
									spot = s
									break
								end
								local power = c and State.powerOf(other) or -1
								if other ~= row.a.uid and other ~= row.b.uid and power < low then
									spot, low = s, power
								end
							end
							if not State.request("team.set", { preset = number, slot = spot, uid = uid }) then
								return
							end
						end
						UI.toast(duo.name .. " is ready!", "good", "check", 0x74DB74)
						if scroll.Parent then
							draw()
						end
					end })
				else
					UI.text(box, row.a and "Needs: " .. duo.who[2] or row.b and "Needs: " .. duo.who[1] or "Not found yet", { -8, 0, 104, 0 }, { size = 13, wrap = true, align = "r", color = Theme.muted })
				end
			end
			scroll.CanvasSize = UDim2.fromOffset(0, #rows * 84)
		end
		draw()
	end)
end

-- What the team gets for who is on it, and what else there is to try. Returns how many bonuses are on.
local function bonusList(scroll: ScrollingFrame, wide: number): number
	UI.clear(scroll)
	local team = State.p.teams[State.p.team]
	local defs = {}
	for _, uid in team.slots do
		if State.p.chars[uid] then
			table.insert(defs, State.def(uid))
		end
	end
	local y, on = 0, 0
	local function box(title: string, text: string, color: Color3)
		local lines = math.ceil(#text * 7.7 / (wide - 16))
		local b = UI.panel(scroll, { 0, y, wide, 28 + lines * 16 }, { color = Theme.raised, edge = color, notch = 2 })
		UI.text(b, title, { 9, 5, -8, 16 }, { size = 15, font = "bold", color = color, trunc = true })
		UI.text(b, text, { 9, 22, -8, lines * 16 + 2 }, { size = 15, wrap = true, valign = "t" })
		y += 33 + lines * 16
	end
	local names = {}
	for _, s in Synergy.compute(defs, team.form) do
		names[s.name] = true
		on += 1
		box(s.name, s.text, Theme.hex(s.color))
	end
	local sets = Collection.total(State.p.claimed)
	if sets.sets > 0 then
		local bits = {}
		for _, key in require(RS.CharacterData.Categories).familyOrder do
			if sets.families[key] then
				table.insert(bits, Collection.percent(sets.families[key]) .. " " .. Collection.families[key].name)
			end
		end
		for _, perk in sets.perks do
			table.insert(bits, perk.name)
		end
		box("Collection: " .. sets.sets .. (sets.sets == 1 and " set" or " sets"), table.concat(bits, ", ") .. ".", Theme.gold)
	end
	UI.text(scroll, "MORE TO TRY", { 0, y + 4, wide, 14 }, { font = "title", size = 8, color = Theme.muted })
	y += 24
	local function try(text: string)
		local lines = math.ceil(#text * 7.4 / wide)
		UI.text(scroll, text, { 0, y, wide, lines * 16 + 2 }, { size = 14, wrap = true, valign = "t", color = Theme.muted })
		y += lines * 16 + 4
	end
	for _, rule in Synergy.roleRules do
		if not names[rule.name] then
			try(rule.name .. ": " .. rule.need)
		end
	end
	try("Also: 2, 3 or 5 from one family, 3 with one job, or a hero pair.")
	scroll.CanvasSize = UDim2.fromOffset(0, y + 4)
	return on
end

local function bonusWindow()
	UI.modal({ title = "TEAM BONUSES", w = 520, h = 430 }, function(body)
		bonusList(UI.scroll(body, { 0, 0, 0, 0 }, { auto = false }), math.min(520, UI.W - 20) - 28 - 14)
	end)
end

local function dots(parent: Instance, form: string, x: number, y: number, step: number, h: number, ink: Color3)
	for _, s in Synergy.formations[form].slots do
		UI.frame(parent, { x + s[1] * step, y + math.floor(s[2] / 6 * h), 6, 6 }, ink)
	end
end

local function bonusOf(form: string): string
	return Describe.hooks(Ability.parseHooks(Synergy.formations[form].bonus))
end

local function formationWindow()
	UI.modal({ title = "WHERE THEY STAND", w = 440, h = 318 }, function(body, close)
		local number = State.p.team
		for i, name in Synergy.formationOrder do
			local on = name == State.p.teams[number].form
			local b = UI.button(body, { 0, (i - 1) * 64, 0, 58 }, { text = "", kind = on and "primary" or "quiet", name = name, onClick = function()
				if on or State.request("team.form", { preset = number, form = name }) then
					close()
				end
			end })
			local ink = on and Theme.ink or Theme.text
			dots(b.body, name, 16, 10, 12, 30, ink)
			UI.text(b.body, name, { 66, 9, -8, 18 }, { size = 17, font = "bold", color = ink })
			UI.text(b.body, bonusOf(name), { 66, 28, -8, 18 }, { size = 15, color = ink })
		end
	end)
end

-- Strongest five different heroes, sturdy ones in front.
local function autoFill()
	local seen, best = {}, {}
	for _, uid in Roster.list(Roster.newFilter()) do
		local id = State.p.chars[uid].id
		if not seen[id] and #best < Config.TEAM_SIZE then
			seen[id] = true
			table.insert(best, uid)
		end
	end
	table.sort(best, function(a, b)
		local x, y = Stats.roles[State.def(a).role].threat, Stats.roles[State.def(b).role].threat
		if x ~= y then
			return x > y
		end
		return a < b
	end)
	local preset = State.p.team
	local team = State.p.teams[preset]
	for slot = 1, Config.TEAM_SIZE do
		if team.slots[slot] ~= "" and team.slots[slot] ~= best[slot] and not table.find(best, team.slots[slot]) then
			State.request("team.set", { preset = preset, slot = slot, uid = "" })
		end
	end
	for slot, uid in best do
		if State.p.teams[preset].slots[slot] ~= uid then
			if not State.request("team.set", { preset = preset, slot = slot, uid = uid }) then
				return
			end
		end
	end
	UI.toast("Strongest team ready.", "good")
end

--[[ Builds the panel. picked() is the place that waits for a hero, tap(slot) is called when a place is tapped.
	Returns a function that draws it again. ]]
function TeamPanel.build(panel: Frame, w: number, h: number, picked: () -> number?, tap: (slot: number) -> ()): () -> ()
	local body = UI.frame(panel, { 12, 10, w, h })
	return function()
		UI.clear(body)
		local preset = State.p.team
		local team = State.p.teams[preset]
		local formation = Synergy.formations[team.form]
		local power, count = 0, 0
		for _, uid in team.slots do
			if State.p.chars[uid] then
				power += State.powerOf(uid)
				count += 1
			end
		end

		-- which team, and how strong
		local presets = State.pass("presets") and Config.TEAM_PRESETS_PASS or Config.TEAM_PRESETS
		local pw = presets > 3 and 31 or 40
		for i = 1, presets do
			UI.button(body, { (i - 1) * (pw + 3), 0, pw, 30 }, { text = "T" .. i, size = 9, kind = i == preset and "primary" or "quiet", name = "Preset" .. i, onClick = function()
				State.request("team.select", { preset = i })
			end })
		end
		UI.text(body, "POWER", { -0.01, 0, 70, 11 }, { font = "title", size = 8, align = "r", color = Theme.gold })
		UI.text(body, UI.short(power), { -0.01, 11, 90, 20 }, { size = 20, font = "bold", align = "r" })

		-- the field takes the room there is; tall screens also show the bonuses
		local under = 38 + 38 + 42
		local room = h - 36 - under
		local fh = room > 280 and 200 or room
		local list = room - fh
		local colW = w / 3
		local field = UI.panel(body, { 0, 36, 0, fh }, { color = Theme.hex(0x2C4A3A), notch = 3 })
		for row = 0, 2 do
			UI.frame(field, { 4 + row * colW, 18, colW - 8, fh - 25 }, Theme.hex(row == 2 and 0x3E6A4C or row == 1 and 0x365C44 or 0x2F513D), { BackgroundTransparency = 0.2 })
			UI.text(field, Synergy.rowNames[row]:upper(), { row * colW, 5, colW, 11 }, { font = "title", size = 7, align = "c", color = Theme.muted })
		end
		local names = fh >= 190
		local size = 48
		local cellH = names and size + 13 or size
		local top, free = 20, fh - 20 - 8 - cellH
		for i = 1, Config.TEAM_SIZE do
			local pos = formation.slots[i]
			local uid = team.slots[i]
			local c = State.p.chars[uid]
			local y = top + math.floor(math.clamp((pos[2] - 0.8) / 4.4, 0, 1) * free)
			local cell = UI.frame(field, { math.floor(pos[1] * colW), y, math.floor(colW), cellH }, nil, { ZIndex = 5 + i })
			local waits = picked() == i
			if waits then
				UI.panel(cell, { "c", 0, size + 12, size + 2 }, { color = Theme.hex(0x54451C), edge = Theme.gold, notch = 2, flat = true })
			end
			local pad = UI.panel(cell, { "c", size - 13, size - 2, 13 }, { color = Theme.hex(0x1E3528), notch = 2, flat = true })
			if c then
				local def = Characters.get(c.id)
				local art = Sprite.label(cell, { ZIndex = 3 })
				UI.at(art, { "c", 0, size, size })
				Sprite.character(art, def.look, c.v, State.look(c))
				Cards.role(cell, def.role, { 2, 1, 17, 17 }, { ZIndex = 4 })
				UI.text(cell, tostring(c.lv), { -3, 1, 30, 14 }, { size = 13, font = "bold", align = "r", stroke = 1.5, z = 4 })
				if names then
					local first = def.name:match("^%S+") or def.name -- the full name does not fit here
					UI.text(cell, #first > 3 and first or def.name, { 0, size - 2, 0, 14 }, { size = 13, font = "bold", align = "c", stroke = 1.5, trunc = true, z = 4, color = Rarity.get(def.rarity).color })
				end
			else
				pad.ZIndex = 2
				UI.icon(cell, "plus", waits and 0xF2BE2E or 0x74DB74, { "c", size / 2 - 14, 28, 28 }, { ZIndex = 3 })
			end
			local hit = UI.hit(cell, function()
				tap(i)
			end)
			hit.Name = "Slot" .. i
			if c then
				local def = Characters.get(c.id)
				UI.tip(hit, "<b>" .. def.name .. "</b>\n" .. def.role .. ": " .. Stats.roles[def.role].tip)
			end
		end

		-- formation
		local y = 36 + fh + 5
		local form = UI.button(body, { 0, y, 0, 33 }, { text = "", kind = "quiet", name = "Formation", tip = "Where your heroes stand. Each one has its own bonus.", onClick = formationWindow })
		dots(form.body, team.form, 9, 4, 8, 19, Theme.gold)
		UI.text(form.body, team.form .. ": " .. bonusOf(team.form):gsub("%.$", ""), { 40, 0, -22, 0 }, { size = 14, font = "bold", trunc = true })
		UI.text(form.body, "...", { -4, -4, 20, 20 }, { size = 16, font = "bold", align = "c", color = Theme.muted })
		y += 38

		local bw = math.floor((w - 8) / 3)
		UI.button(body, { 0, y, bw, 33 }, { text = "AUTO FILL", name = "AutoFill", size = 8, kind = "good", tip = "Places your five strongest heroes.", onClick = autoFill })
		UI.button(body, { bw + 4, y, bw, 33 }, { text = "PAIRS", name = "HeroPairs", size = 8, kind = "quiet", icon = "heart", iconColor = 0xFF6B8A, iconSize = 18, tip = "Heroes who fit together get a team-up attack.", onClick = pairsWindow })
		UI.button(body, { bw * 2 + 8, y, w - bw * 2 - 8, 33 }, { text = "BONUSES", name = "TeamBonuses", size = 8, kind = "quiet", tip = "What your team gets for who is on it.", onClick = bonusWindow })
		y += 38
		if list > 0 then
			bonusList(UI.scroll(body, { 0, y + 2, 0, list - 6 }, { auto = false }), w - 14)
		end
		UI.button(body, { 0, h - 38, 0, 38 }, { text = "TO THE DUNGEONS", name = "ToDungeons", kind = "good", disabled = count == 0, why = "Put someone on the team first.", onClick = function()
			App.go("Dungeons")
		end })
	end
end

return TeamPanel
