--!strict
-- Team building: formation, five places, power and synergies.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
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

local Screen = { title = "TEAM", song = "menu" }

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

function Screen.build(ctx: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.wall(root)
	local sideW = 290
	local fieldW = W - sideW - 28
	local main = UI.frame(root, { 10, 8, fieldW, -8 })
	local side = UI.panel(root, { -10, 8, sideW, -8 }, { soft = true })
	local sideBody = UI.frame(side, { 14, 12, -8, -10 })
	local draw: () -> ()

	local function pick(slot: number)
		local team = State.p.teams[State.p.team]
		local current = team.slots[slot]
		Roster.pick({ title = "PLACE A HERO", only = function(uid, c)
			if uid == current then
				return false
			end
			-- one copy of a character per team; heroes already placed can swap
			for s, other in team.slots do
				if other ~= "" and s ~= slot and other ~= uid and State.p.chars[other] and State.p.chars[other].id == c.id then
					return false
				end
			end
			return true
		end, sub = function(uid)
			return table.find(team.slots, uid) and "Swap places" or nil
		end, empty = "No other heroes yet. Open some cases!", extra = current ~= "" and { text = "LEAVE EMPTY", onClick = function()
			State.request("team.set", { preset = State.p.team, slot = slot, uid = "" })
		end } or nil }, function(uid)
			if State.request("team.set", { preset = State.p.team, slot = slot, uid = uid }) then
				UI.toast(State.def(uid).name .. " is on Team " .. State.p.team .. ", place " .. slot .. ".", "good", "check", 0x74DB74)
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

	function draw()
		UI.clear(main)
		UI.clear(sideBody)
		local preset = State.p.team
		local team = State.p.teams[preset]
		local formation = Synergy.formations[team.form]

		-- presets and auto fill
		local count = State.pass("presets") and Config.TEAM_PRESETS_PASS or Config.TEAM_PRESETS
		for i = 1, count do
			UI.button(main, { (i - 1) * 60, 0, 56, 32 }, { text = "T" .. i, kind = i == preset and "primary" or "quiet", name = "Preset" .. i, onClick = function()
				State.request("team.select", { preset = i })
			end })
		end
		UI.button(main, { -0.01, 0, 130, 32 }, { text = "AUTO FILL", name = "AutoFill", size = 9, kind = "good", tip = "Places your five strongest heroes.", onClick = autoFill })

		-- field
		local fh = H - 16 - 40 - 74
		local field = UI.panel(main, { 0, 40, 0, fh }, { color = Theme.hex(0x2C4A3A), soft = true })
		for row = 0, 2 do
			local x = 14 + row * (fieldW - 28) / 3
			UI.frame(field, { x, 26, (fieldW - 28) / 3 - 4, fh - 40 }, Theme.hex(row == 2 and 0x3E6A4C or row == 1 and 0x365C44 or 0x2F513D), { BackgroundTransparency = 0.2 })
			UI.text(field, Synergy.rowNames[row]:upper(), { x, 9, (fieldW - 28) / 3 - 4, 14 }, { font = "title", size = 8, align = "c", color = Theme.muted })
		end
		local defs = {}
		local power = 0
		local size = fh > 290 and 72 or 60
		-- use the height there is, without scattering the team on tall screens
		local lo, hi = 6, 0
		for _, pos in formation.slots do
			lo, hi = math.min(lo, pos[2]), math.max(hi, pos[2])
		end
		local room = fh - 28 - size - 24
		local spread = math.min(room, size * 3)
		for i = 1, Config.TEAM_SIZE do
			local pos = formation.slots[i]
			local uid = team.slots[i]
			local c = State.p.chars[uid]
			local cx = 14 + (pos[1] + 0.5) * (fieldW - 28) / 3
			local cy = 28 + (room - spread) / 2 + (hi > lo and (pos[2] - lo) / (hi - lo) or 0.5) * spread
			local cell = UI.frame(field, { math.floor(cx - 62), math.floor(cy), 124, size + 18 }, nil, { ZIndex = 5 + i })
			local pad = UI.panel(cell, { math.floor(62 - size / 2), size - 14, size, 16 }, { color = Theme.hex(0x1E3528), notch = 2, flat = true })
			if c then
				local def = Characters.get(c.id)
				table.insert(defs, def)
				power += State.powerOf(uid)
				local art = Sprite.label(cell, { ZIndex = 3 })
				UI.at(art, { "c", 0, size, size })
				Sprite.character(art, def.look, c.v, State.look(c))
				Cards.role(cell, def.role, { 8, 2, 20, 20 }, { ZIndex = 4 })
				UI.text(cell, def.name, { 0, size, 0, 16 }, { size = 14, font = "bold", align = "c", stroke = 1.5, trunc = true, z = 4, color = Rarity.get(def.rarity).color })
				UI.text(cell, "Lv" .. c.lv, { -4, 2, 40, 16 }, { size = 14, font = "bold", align = "r", stroke = 1.5, z = 4 })
			else
				pad.ZIndex = 2
				UI.icon(cell, "plus", 0x74DB74, { "c", size / 2 - 22, 32, 32 }, { ZIndex = 3 })
			end
			local hit = UI.hit(cell, function()
				pick(i)
			end)
			hit.Name = "Slot" .. i
			if c then
				local def = Characters.get(c.id)
				UI.tip(hit, "<b>" .. def.name .. "</b>\n" .. def.role .. ": " .. Stats.roles[def.role].tip)
			end
		end

		-- formations
		local fw = (fieldW - 18) / 4
		for i, name in Synergy.formationOrder do
			local f = Synergy.formations[name]
			local on = name == team.form
			local b = UI.button(main, { (i - 1) * (fw + 6), -0.01, fw, 64 }, { text = "", kind = on and "primary" or "quiet", name = name, onClick = function()
				State.request("team.form", { preset = preset, form = name })
			end })
			local ink = on and Theme.ink or Theme.text
			for _, s in f.slots do
				UI.frame(b.body, { 10 + s[1] * 11, 14 + s[2] / 6 * 28, 6, 6 }, ink)
			end
			UI.text(b.body, name, { 50, 8, -4, 16 }, { size = 15, font = "bold", color = ink })
			UI.text(b.body, Describe.hooks(Ability.parseHooks(f.bonus)):gsub("%.$", ""):gsub(" and ", "\n"), { 50, 25, -4, 32 }, { size = 14, wrap = true, valign = "t", color = ink })
		end

		-- power and synergies
		UI.text(sideBody, "TEAM POWER", { 0, 0, 160, 14 }, { font = "title", size = 10, color = Theme.gold })
		UI.text(sideBody, UI.short(power), { 0, -3, -8, 20 }, { size = 20, font = "bold", align = "r" }).Position = UDim2.fromOffset(0, -3)
		UI.button(sideBody, { 0, 24, -6, 34 }, { text = "HERO PAIRS", name = "HeroPairs", size = 10, kind = "primary", icon = "heart", iconColor = 0xFF6B8A, iconSize = 20, tip = "Heroes who fit together get a team-up attack.", onClick = pairsWindow })
		local scroll = UI.scroll(sideBody, { 0, 64, 0, -48 }, { auto = false })
		local y = 0
		local wide = sideW - 40
		local active = Synergy.compute(defs, team.form)
		local names = {}
		for _, s in active do
			names[s.name] = true
			local lines = math.ceil(#s.text * 7.7 / (wide - 16))
			local h = 28 + lines * 16
			local box = UI.panel(scroll, { 0, y, wide, h }, { color = Theme.raised, edge = Theme.hex(s.color), notch = 2 })
			UI.text(box, s.name, { 9, 5, -8, 16 }, { size = 15, font = "bold", color = Theme.hex(s.color), trunc = true })
			UI.text(box, s.text, { 9, 22, -8, lines * 16 + 2 }, { size = 15, wrap = true, valign = "t" })
			y += h + 5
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
			local text = table.concat(bits, ", ") .. "."
			local lines = math.ceil(#text * 7.7 / (wide - 16))
			local box = UI.panel(scroll, { 0, y, wide, 28 + lines * 16 }, { color = Theme.raised, edge = Theme.gold, notch = 2 })
			UI.text(box, "Collection: " .. sets.sets .. (sets.sets == 1 and " set" or " sets"), { 9, 5, -8, 16 }, { size = 15, font = "bold", color = Theme.gold })
			UI.text(box, text, { 9, 22, -8, lines * 16 + 2 }, { size = 15, wrap = true, valign = "t" })
			y += 33 + lines * 16
		end
		UI.text(scroll, "MORE TO TRY", { 0, y + 4, wide, 14 }, { font = "title", size = 8, color = Theme.muted })
		y += 24
		for _, rule in Synergy.roleRules do
			if not names[rule.name] then
				UI.text(scroll, rule.name .. ": " .. rule.need, { 0, y, wide, 32 }, { size = 14, wrap = true, valign = "t", color = Theme.muted })
				y += 34
			end
		end
		UI.text(scroll, "Also: 2, 3 or 5 from one family, 3 with one job, or a hero pair.", { 0, y, wide, 32 }, { size = 14, wrap = true, valign = "t", color = Theme.muted })
		scroll.CanvasSize = UDim2.fromOffset(0, y + 36)
		UI.button(sideBody, { 0, -0.01, -6, 40 }, { text = "TO THE DUNGEONS", name = "ToDungeons", kind = "good", disabled = #defs == 0, why = "Put someone on the team first.", onClick = function()
			App.go("Dungeons")
		end })
	end
	draw()
	ctx.listen(function(changed)
		if changed.teams or changed.team or changed.chars or changed.passes then
			draw()
		end
	end)
end

return Screen
