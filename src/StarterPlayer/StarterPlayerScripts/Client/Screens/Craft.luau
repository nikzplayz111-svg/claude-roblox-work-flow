--!strict
--[[
	Crafting. GEAR: pick a place and a type, then as many wishes as your smith level allows, and see
	the exact odds and numbers before you pay. WORKBENCH: improve gear you already have. The other
	tabs make relics, evolution materials and supplies. The rules and prices are in Shared.Crafting.
]]
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sfx = require(Client.Sfx)
local Cards = require(Client.Cards)
local Dungeons = require(RS.DungeonData.Dungeons)
local Items = require(RS.ItemData.Items)
local Materials = require(RS.ItemData.Materials)
local Recipes = require(RS.ItemData.Recipes)
local Crafting = require(RS.Shared.Crafting)
local Rarity = require(RS.Shared.Rarity)
local Stats = require(RS.Shared.Stats)

local Screen = { title = "CRAFT", song = "menu" }
local TABS = { "GEAR", "WORKBENCH", "RELICS", "EVOLUTION", "SUPPLIES" }
local TAB_OF = { RELICS = "Relics", EVOLUTION = "Evolution", SUPPLIES = "Supplies" } :: { [string]: string }
local order: { any }? = nil -- the list on screen, sorted when its tab was opened
local view = { tab = "GEAR", place = nil :: string?, slot = "Weapon", kind = nil :: string?, power = nil :: string?, bath = nil :: string?, sigils = 0, id = nil :: string?, item = nil :: string?, filter = "All", n = 1 }

-- which recipe makes a material
local makes: { [string]: any } = {}
for _, r in Recipes.list do
	if r.out.mat then
		makes[r.out.mat] = r
	end
end

local function smith(): number
	return (Crafting.level(State.p.smith))
end

local function isOpen(r: any): boolean
	return not r.unlock or (State.p.cleared[r.unlock] or 0) >= 1
end

-- "Attack, Health, less Speed"
local function statWords(stats: { [string]: number }): string
	local words = {}
	for _, stat in Stats.order do
		if stats[stat] then
			table.insert(words, (stats[stat] < 0 and "less " or "") .. Stats.info[stat].name)
		end
	end
	return table.concat(words, ", ")
end

-- shared pop-ups ----------------------------------------------------------------------
-- Tells the player what their smith learned.
function Screen.learned(got: any)
	if not got or got.gain <= 0 then
		return
	end
	if got.to > got.from then
		Sfx.fanfare(5)
		UI.toast("Smith level " .. got.to .. "!", "gold", "anvil", 0xF2BE2E)
		for _, perk in Crafting.perks do
			if perk[1] > got.from and perk[1] <= got.to then
				UI.toast("New: " .. perk[5], "good", perk[3], perk[4])
			end
		end
	end
end

-- Also used by the shop when it hands over gear.
function Screen.showItem(got: any, title: string, before: any?)
	local item = State.p.items[got.uid]
	if not item then
		return
	end
	local r = Rarity.get(item.r)
	Sfx.fanfare(r.i)
	UI.modal({ title = title, w = 420, h = 390, edge = r.color }, function(body, close)
		local cell = Cards.item(body)
		UI.at(cell.gui, { 0, 0, 84, 84 })
		cell.set({ uid = got.uid })
		UI.burst(body, 42, 42, r.color, 20, 200)
		if got.smith then
			UI.text(body, "+" .. got.smith.gain .. " XP", { 0, 90, 84, 18 }, { size = 15, font = "bold", align = "c", color = Theme.good })
			UI.text(body, "for your smith", { 0, 106, 90, 16 }, { size = 13, align = "c", color = Theme.muted })
		end
		local scroll = UI.scroll(body, { 98, 0, 0, -46 }, { auto = false })
		scroll.CanvasSize = UDim2.fromOffset(0, Cards.itemText(scroll, 0, 0, 276, item, before))
		UI.button(body, { 0, -0.01, 180, 38 }, { text = "VIEW IN BAG", kind = "quiet", onClick = function()
			close()
			App.go("Bag", { uid = got.uid })
		end })
		UI.button(body, { -0.01, -0.01, 150, 38 }, { text = "OK", kind = "primary", onClick = close })
	end)
	Screen.learned(got.smith)
end

-- Everything a smith learns, and what comes next.
local function showSmith()
	local level, into, need = Crafting.level(State.p.smith)
	UI.modal({ title = "SMITH LEVEL " .. level, w = 580, h = 440, edge = Theme.gold }, function(body)
		local top = level >= Crafting.MAX_LEVEL
		UI.bar(body, { 0, 0, 0, 22 }, Theme.gold, top and 1 or into / need, { text = top and "Master smith" or into .. " / " .. need .. " XP to level " .. level + 1, size = 15 })
		UI.text(body, "Everything you make gives XP. Forging by hand gives twice as much as quick craft, good work even more. Each level also makes it 2% cheaper in coins" .. (level > 1 and " (now " .. (level - 1) * 2 .. "%)." or "."), { 0, 28, 0, 52 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		local scroll = UI.scroll(body, { 0, 86, 0, 0 }, { auto = false })
		for i, perk in Crafting.perks do
			local has = level >= perk[1]
			local row = UI.frame(scroll, { 0, (i - 1) * 34, -12, 30 }, has and Theme.raised or Theme.slot)
			UI.text(row, tostring(perk[1]), { 4, 0, 30, 0 }, { size = 17, font = "bold", align = "c", color = has and Theme.gold or Theme.muted })
			UI.icon(row, perk[3], perk[4], { 40, "c", 24, 24 }, { ImageTransparency = has and 0 or 0.5 })
			UI.text(row, perk[5], { 74, 0, -34, 0 }, { size = 14.5, color = has and Theme.text or Theme.muted, trunc = true })
			UI.icon(row, has and "check" or "lock", has and 0x74DB74 or 0x6E6A80, { -6, "c", 20, 20 })
		end
		scroll.CanvasSize = UDim2.fromOffset(0, #Crafting.perks * 34)
	end)
end

--[[ A list to pick one thing from. rows: { key, icon, color, name, text, note }.
	Yields nothing; onPick gets the key. ]]
local function choose(title: string, hint: string, rows: { any }, current: any, onPick: (any) -> ())
	UI.modal({ title = title, w = 560, h = 460 }, function(body, close)
		UI.text(body, hint, { 0, 0, -30, 34 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		local scroll = UI.scroll(body, { 0, 38, 0, 0 }, { auto = false })
		for i, row in rows do
			local on = row.key == current
			local b = UI.button(scroll, { 0, (i - 1) * 60, -14, 55 }, { text = "", name = "Pick" .. tostring(row.key or "Any"), kind = on and "primary" or "quiet", onClick = function()
				close()
				onPick(row.key)
			end })
			UI.icon(b.body, row.icon, row.color, { 9, "c", 36, 36 })
			UI.text(b.body, row.name, { 56, 5, -110, 18 }, { size = 17, font = "bold", color = on and Theme.ink or Theme.text, trunc = true })
			UI.text(b.body, row.text, { 56, 23, -10, 28 }, { size = 14, wrap = true, valign = "t", color = on and Theme.ink or Theme.muted }).LineHeight = 0.95
			if row.note then
				UI.text(b.body, row.note, { -10, 5, 150, 18 }, { size = 14, align = "r", color = on and Theme.ink or Theme.info })
			end
		end
		scroll.CanvasSize = UDim2.fromOffset(0, #rows * 60)
	end)
end

-- the screen ---------------------------------------------------------------------------
function Screen.build(ctx: any, params: any)
	local got = params.got
	if got then
		-- a piece finished without you
		params.got = nil
		task.delay(0.5, function()
			if ctx.alive() then
				Screen.showItem(got, got.again and "BACK FROM THE FORGE" or "FINISHED PLAINLY")
			end
		end)
	end
	if params.uid and State.p.items[params.uid] then
		view.tab, view.item, view.filter = "WORKBENCH", params.uid, "All"
		params.uid = nil
	end
	order = nil
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.frame(root, { 0, 0, 0, 0 }, Theme.night)
	local page = UI.frame(root, { 10, 50, -10, -8 })
	local pw, ph = W - 20, H - 58
	local small = ph < 330 -- a phone
	local draw: () -> ()
	local pickTab: (string) -> ()

	-- the smith, top right
	local badge = UI.button(root, { -10, 8, 158, 34 }, { text = "", name = "Smith", kind = "quiet", tip = "What your smith can do, and what comes next.", onClick = showSmith })
	UI.icon(badge.body, "anvil", 0xF2BE2E, { 7, "c", 24, 24 })
	local badgeText = UI.text(badge.body, "", { 38, 4, -6, 16 }, { size = 15, font = "bold" })
	local badgeBar = UI.bar(badge.body, { 38, 21, 108, 8 }, Theme.gold, 0)
	local function drawSmith()
		local level, into, need = Crafting.level(State.p.smith)
		badgeText.Text = "Smith level " .. level
		badgeBar(level >= Crafting.MAX_LEVEL and 1 or into / need)
	end

	-- where a material comes from, with a way to get there
	local function where(key: string)
		local icon, color, name, tip = Cards.info(key)
		local places = {}
		for _, d in Dungeons.list do
			if table.find(d.mats, key) or table.find(d.evo, key) then
				table.insert(places, d)
			end
		end
		local maker = makes[key]
		UI.modal({ title = name:upper(), w = 460, h = 170 + (#places + (maker and 1 or 0)) * 46 }, function(body, close)
			UI.icon(body, icon, color, { 0, 0, 52, 52 })
			UI.text(body, "You have " .. UI.short(State.has(key)), { 64, 0, 0, 18 }, { size = 17, font = "bold" })
			UI.text(body, tip, { 64, 20, 0, 66 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
			local y = 92
			for _, d in places do
				local open = Dungeons.isUnlocked(State.p.cleared, d.id, "Normal")
				UI.button(body, { 0, y, 0, 40 }, { text = "GO TO " .. d.name:upper(), size = 9, kind = "good", disabled = not open, why = "That dungeon is not open yet.", onClick = function()
					close()
					App.go("Dungeons", { id = d.id })
				end })
				y += 46
			end
			if maker then
				UI.button(body, { 0, y, 0, 40 }, { text = "MAKE IT HERE", size = 9, kind = "primary", disabled = not isOpen(maker), why = "Clear the dungeon it comes from first.", onClick = function()
					close()
					view.id, view.n = maker.id, 1
					pickTab(maker.tab:upper())
				end })
			end
		end)
	end

	-- The price, one line each: what it is, what you have, what it takes. Tap a line to see where
	-- to find it. On a phone two share a line, without their names. Returns the height.
	local function needs(parent: Instance, y: number, cost: { [string]: number }, width: number): number
		local keys = Cards.sortedKeys(cost)
		local half = (width - 14) / 2
		for i, key in keys do
			local right = small and i % 2 == 0
			local icon, color, name = Cards.info(key)
			local have, need = State.has(key), cost[key]
			local row = UI.button(parent, small and { right and half + 4 or 0, y, half, 27 } or { 0, y, -10, 27 }, { text = "", name = "Need_" .. key, kind = "quiet", onClick = function()
				where(key)
			end })
			UI.icon(row.body, icon, color, { 6, "c", 22, 22 })
			if not small then
				UI.text(row.body, name, { 34, 0, -120, 0 }, { size = 15, trunc = true })
			end
			UI.text(row.body, UI.short(have) .. " / " .. UI.short(need), { -8, 0, 130, 0 }, { size = 16, font = "bold", align = "r", color = have >= need and Theme.good or Theme.bad })
			if not small or right or i == #keys then
				y += 31
			end
		end
		return y
	end

	local function heading(parent: Instance, y: number, text: string, note: string?)
		UI.text(parent, text, { 0, y, 200, 14 }, { font = "title", size = 9, color = Theme.gold })
		if note then
			UI.text(parent, note, { -12, y - 1, 260, 16 }, { size = 14, align = "r", color = Theme.muted })
		end
	end

	local function gated(key: string): string?
		return not Crafting.can(smith(), key) and "Opens at smith level " .. Crafting.at[key] or nil
	end

	local function powerRows(slot: string, any: boolean): { any }
		local rows: { any } = any and { { icon = "question", color = 0x8E99B0, name = "Any effect", text = "Every effect is equally likely." } } or {}
		local base = Items.basesBySlot[slot][1]
		local r = slot == "Charm" and "Legendary" or "Epic"
		for _, key in Items.powersBySlot[slot] do
			local name = Items.powers[key][1]
			table.insert(rows, { key = key, icon = "spark", color = 0xC08CFF, name = name:sub(1, 1):upper() .. name:sub(2), text = Items.describe({ id = base .. ".mossbound." .. key, r = r }) })
		end
		return rows
	end
	local function powerHint(slot: string): string
		return slot == "Charm" and "A charm's effect wakes up at Legendary. The numbers are for a Legendary charm." or "The numbers are for an Epic piece. They grow with the rarity."
	end
	local function bathRows(any: boolean): { any }
		local rows: { any } = any and { { icon = "flask", color = 0x3E8FD8, name = "Plain water", text = "Costs nothing and adds nothing." } } or {}
		for _, bath in Items.baths do
			table.insert(rows, { key = bath.key, icon = bath.icon, color = bath.color, name = bath.name, text = bath.desc, note = "+ " .. statWords(bath.stats) })
		end
		return rows
	end

	-- gear --------------------------------------------------------------------------------
	local function gearTab()
		local level = smith()
		-- the furthest open place first
		if not view.place then
			view.place = "forest"
			for _, d in Dungeons.list do
				if (State.p.cleared[d.id] or 0) >= 1 then
					view.place = d.id
				end
			end
		end
		local place = Dungeons.get(view.place)
		local r = Recipes.byId["gear_" .. place.id .. "_" .. view.slot:lower()]
		local open = isOpen(r)
		-- wishes from before (another profile, say) only count if this smith can do them
		local function may(key: string, value: any): any
			return Crafting.can(level, key) and value or nil
		end
		local opts = { kind = may("kind", view.kind), power = may("power", view.power), bath = may("bath", view.bath), sigils = math.min(view.sigils, Crafting.maxSigils(level)) }
		local cost = Crafting.cost(r, opts, level)
		local ready = open and State.canPay(cost)

		-- 1: where the metal comes from
		local aw = 190
		local places = UI.scroll(page, { 0, 0, aw, 0 }, { auto = false })
		for i, d in Dungeons.list do
			local clear = (State.p.cleared[d.id] or 0) >= 1
			local on = d == place
			local b = UI.button(places, { 0, (i - 1) * 42, aw - 12, 38 }, { text = "", name = "Place" .. d.id, kind = on and "primary" or "quiet", onClick = function()
				view.place = d.id
				draw()
			end })
			local mat = Materials.get(d.mats[1])
			UI.icon(b.body, clear and mat.icon or "lock", clear and mat.color or 0x6E6A80, { 7, "c", 26, 26 })
			UI.text(b.body, d.name, { 40, 0, -4, 0 }, { size = 15, font = "bold", trunc = true, color = on and Theme.ink or clear and Theme.text or Theme.muted })
		end
		places.CanvasSize = UDim2.fromOffset(0, #Dungeons.list * 42)

		-- 2: what it should be
		local bx = aw + 6
		local bw = math.floor((pw - bx - 8) * 0.44)
		local mid = UI.frame(page, { bx, 0, bw, 0 })
		local sw = (bw - 16) / 5
		for i, slot in Items.slots do
			UI.button(mid, { (i - 1) * (sw + 4), 0, sw, 38 }, { icon = Cards.slotIcon[slot], iconSize = 26, name = "Type" .. slot, kind = view.slot == slot and "primary" or "quiet", tip = slot, onClick = function()
				if view.slot ~= slot then
					view.slot, view.kind, view.power = slot, nil, nil
					draw()
				end
			end })
		end
		local rowH = 46
		local function option(i: number, key: string, icon: string, color: any, label: string, value: string, onClick: () -> ())
			local why = gated(key)
			local b = UI.button(mid, { 0, 46 + (i - 1) * (rowH + 4), 0, rowH }, { text = "", name = "Wish" .. key, kind = "quiet", disabled = why ~= nil, why = why, onClick = onClick })
			UI.icon(b.body, why and "lock" or icon, why and 0x6E6A80 or color, { 9, "c", 28, 28 })
			UI.text(b.body, label, { 48, 4, 120, 16 }, { size = 14, color = Theme.muted })
			UI.text(b.body, why or value, { 48, 20, -10, 20 }, { size = 16, font = "bold", trunc = true, color = why and Theme.muted or Theme.text })
			return b
		end
		local base = opts.kind and Items.bases[opts.kind]
		option(1, "kind", base and base[3] or "question", 0xCBD7E6, "Kind", base and base[1] or "Any " .. view.slot:lower(), function()
			local rows: { any } = { { icon = "question", color = 0x8E99B0, name = "Any " .. view.slot:lower(), text = "Every kind is equally likely." } }
			for _, key in Items.basesBySlot[view.slot] do
				local b = Items.bases[key]
				table.insert(rows, { key = key, icon = b[3], color = 0xCBD7E6, name = b[1], text = statWords(b[4]) .. "." .. (b[5] and " For " .. table.concat(b[5], ", ") .. "." or " For everyone.") })
			end
			choose("WHICH KIND?", "Asking for one kind takes 4 more " .. Materials.get(place.mats[1]).name .. " and some coins.", rows, view.kind, function(key)
				view.kind = key
				draw()
			end)
		end)
		local power = opts.power and Items.powers[opts.power]
		option(3, "power", "spark", power and 0xC08CFF or 0x8E99B0, "Effect", power and power[1]:sub(1, 1):upper() .. power[1]:sub(2) or "Any effect", function()
			choose("WHICH EFFECT?", powerHint(view.slot) .. " Costs 2 more " .. Materials.get(place.mats[2]).name .. " and some coins.", powerRows(view.slot, true), view.power, function(key)
				view.power = key
				draw()
			end)
		end)
		local bath = opts.bath and Items.bath[opts.bath]
		option(2, "bath", bath and bath.icon or "flask", bath and bath.color or 0x3E8FD8, "Quench in", bath and bath.name .. ": + " .. statWords(bath.stats) or "Plain water", function()
			choose("QUENCH IN WHAT?", "The bath adds a stat that grows with the item. Costs 1 more " .. Materials.get(place.mats[2]).name .. " and some coins.", bathRows(true), view.bath, function(key)
				view.bath = key
				draw()
			end)
		end)
		-- sigils: a counter
		local most = Crafting.maxSigils(level)
		local sigilWhy = gated("sigil1")
		if sigilWhy then
			option(4, "sigil1", "sigil", 0xE0506A, "Boss Sigils", "", function() end)
		else
			local box = UI.panel(mid, { 0, 46 + 3 * (rowH + 4), 0, rowH }, { color = Theme.raised })
			UI.icon(box, "sigil", 0xE0506A, { 9, "c", 28, 28 })
			UI.text(box, "Boss Sigils", { 48, 4, 120, 16 }, { size = 14, color = Theme.muted })
			UI.text(box, opts.sigils .. " of " .. most, { 48, 20, 100, 20 }, { size = 16, font = "bold" })
			UI.tip(box, "<b>Boss Sigils</b>\nEach one tilts the rarity in your favour. Look at the odds.")
			UI.button(box, { -52, 5, 40, 34 }, { text = "-", name = "SigilLess", font = "bold", size = 22, kind = "plain", disabled = opts.sigils <= 0, onClick = function()
				view.sigils = opts.sigils - 1
				draw()
			end })
			UI.button(box, { -8, 5, 40, 34 }, { text = "+", name = "SigilMore", font = "bold", size = 22, kind = "plain", disabled = opts.sigils >= most, why = most < 3 and "More sigils open at smith level " .. (most == 1 and Crafting.at.sigil2 or Crafting.at.sigil3) .. "." or "Three is the most.", onClick = function()
				view.sigils = opts.sigils + 1
				draw()
			end })
		end
		if not small then
			-- room to spare: what else is up to chance
			local names = {}
			for _, key in Items.originsByDungeon[place.id] do
				table.insert(names, Items.origins[key][1])
			end
			UI.text(mid, "Metal from " .. place.name .. " comes out " .. table.concat(names, ", ", 1, #names - 1) .. " or " .. names[#names] .. ". Each adds its own small stat.", { 4, 46 + 4 * (rowH + 4) + 4, -4, 54 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		end

		-- 3: price, odds and numbers
		local panel = UI.panel(page, { bx + bw + 8, 0, 0, 0 }, { soft = true })
		local detail = UI.frame(panel, { 14, 10, -12, -12 })
		local tile = UI.panel(detail, { 0, 0, 50, 50 }, { color = Theme.slot, notch = 3 })
		UI.icon(tile, base and base[3] or r.icon, r.color, { "c", "c", 38, 38 })
		UI.text(detail, place.name .. " " .. (base and base[1] or view.slot), { 60, 2, 0, 22 }, { size = 17, font = "bold", color = Theme.gold, trunc = true })
		UI.text(detail, power and power[1] or "with any effect", { 60, 25, 0, 18 }, { size = 15, color = power and Theme.info or Theme.muted, trunc = true })
		local info = UI.scroll(detail, { 0, 58, 0, -50 }, { auto = false })
		info.Name = "Info"
		local dw = pw - (bx + bw + 8) - 26
		local y = needs(info, 0, cost, dw) + (small and 1 or 6)

		local quick = Crafting.quick(level)
		local floor = Crafting.floor(level, r.out.floor)
		heading(info, y, "ODDS")
		UI.text(info, "Quick", { -76, y - 1, 60, 16 }, { size = 14, align = "r", color = Theme.muted })
		UI.text(info, "Perfect", { -12, y - 1, 60, 16 }, { size = 14, align = "r", color = Theme.muted })
		y += 18
		local best = Crafting.odds(100, opts.sigils, floor)
		local function percent(n: number): string
			return n >= 10 and string.format("%.0f%%", n) or n >= 0.1 and string.format("%.1f%%", n) or string.format("%.3f%%", n)
		end
		for i, e in Crafting.odds(quick, opts.sigils, floor) do
			local c = Rarity.get(e[1]).color
			local row = UI.frame(info, { 0, y, -10, 19 }, i % 2 == 1 and Theme.slot or nil)
			UI.frame(row, { 4, 5, 9, 9 }, c)
			UI.text(row, e[1], { 20, 0, 120, 0 }, { size = 15, font = "bold", color = c })
			UI.text(row, percent(e[2]), { -66, 0, 60, 0 }, { size = 15, align = "r" })
			UI.text(row, percent(best[i][2]), { -2, 0, 60, 0 }, { size = 15, align = "r", color = Theme.good })
			y += 19
		end
		UI.text(info, "Perfect is quality 100 at the forge. Worse work gets odds between the two, never below quick.", { 0, y + 2, -12, 32 }, { size = 13, wrap = true, valign = "t", color = Theme.muted })
		y += 40

		heading(info, y, "NUMBERS", "quality 0 to 100")
		y += 18
		if base then
			local charm = view.slot == "Charm"
			local shown = charm and { "Legendary", "Mythic" } or { "Rare", "Legendary" }
			local x1, x2 = -98, -12
			UI.text(info, shown[1], { x1, y, 80, 16 }, { size = 14, align = "r", color = Rarity.get(shown[1]).color })
			UI.text(info, shown[2], { x2, y, 80, 16 }, { size = 14, align = "r", color = Rarity.get(shown[2]).color })
			y += 18
			-- every origin this place has, from the worst work to the best
			local ranges: { any } = {}
			local known = table.clone(base[4])
			for stat, v in bath and bath.stats or {} do
				known[stat] = (known[stat] or 0) + v
			end
			for i, rarity in shown do
				local lo, hi = {}, {}
				for _, origin in Items.originsByDungeon[place.id] do
					local id = opts.kind .. "." .. origin .. "." .. (opts.power or Items.powersBySlot[view.slot][1])
					for stat, v in Items.stats({ id = id, r = rarity, q = 0, b = opts.bath }) do
						lo[stat] = math.min(lo[stat] or v, v)
					end
					for stat, v in Items.stats({ id = id, r = rarity, q = 100, b = opts.bath }) do
						hi[stat] = math.max(hi[stat] or v, v)
					end
				end
				ranges[i] = { lo, hi }
			end
			for _, stat in Stats.order do
				if known[stat] then
					local row = UI.frame(info, { 0, y, -10, 19 })
					UI.text(row, Stats.info[stat].name, { 4, 0, 130, 0 }, { size = 15 })
					for i, x in { x1 + 10, x2 + 10 } do
						local a, b = ranges[i][1][stat], ranges[i][2][stat]
						if a > b then
							a, b = b, a
						end
						UI.text(row, Stats.format(stat, a) .. " - " .. Stats.format(stat, b), { x, 0, 90, 0 }, { size = 15, font = "bold", align = "r" })
					end
					y += 19
				end
			end
			if charm then
				UI.text(info, "Below Legendary a charm buffs only one stat.", { 0, y + 2, -12, 18 }, { size = 13, color = Theme.muted })
				y += 20
			end
			if opts.power then
				local text = "As a Legendary: " .. Items.describe({ id = opts.kind .. "." .. Items.originsByDungeon[place.id][1] .. "." .. opts.power, r = "Legendary" })
				local lines = math.ceil(#text * 7.4 / (pw - (bx + bw + 8) - 50)) + 1
				UI.text(info, text, { 0, y + 4, -12, lines * 16 }, { size = 14, wrap = true, valign = "t", color = Theme.info })
				y += lines * 16 + 4
			end
		else
			UI.text(info, Crafting.can(level, "kind") and "Choose a kind to see its numbers." or "At smith level 2 you can choose the kind and see its numbers here.", { 0, y, -12, 34 }, { size = 14, wrap = true, valign = "t", color = Theme.muted })
			y += 36
		end
		info.CanvasSize = UDim2.fromOffset(0, y)

		if not open then
			UI.button(detail, { 0, -0.01, 0, 42 }, { text = "CLEAR " .. place.name:upper(), name = "ClearFirst", size = 9, kind = "good", onClick = function()
				App.go("Dungeons", { id = place.id })
			end })
			return
		end
		local request = { id = r.id, kind = opts.kind, power = opts.power, bath = opts.bath, sigils = opts.sigils }
		UI.button(detail, { 0, -0.01, dw * 0.56, 42 }, { text = "FORGE IT", name = "CraftIt", size = 12, kind = "primary", sound = "upgrade", disabled = not ready, why = "You are missing something. Tap a red line to see where to find it.", onClick = function()
			App.screen("Forge").start(request)
		end })
		UI.button(detail, { dw * 0.56 + 6, -0.01, dw * 0.44 - 6, 42 }, { text = "QUICK CRAFT", name = "QuickCraft", size = 8, kind = "quiet", disabled = not ready, why = "You are missing something.", tip = "Skips the forge. Always quality " .. quick .. ", and half the smithing XP.", onClick = function()
			local ok, res = State.request("craft", request)
			if ok then
				Screen.showItem(res.item, "CRAFTED!")
			end
		end })
	end

	-- the workbench ------------------------------------------------------------------------
	local function benchTab()
		local level = smith()
		local lw = math.floor(pw * 0.4)
		local left = UI.frame(page, { 0, 0, lw, 0 })
		local filters = { "All" }
		for _, s in Items.slots do
			table.insert(filters, s)
		end
		for i, s in filters do
			UI.button(left, { (i - 1) * 46, 0, 42, 34 }, { icon = s == "All" and "bag" or Cards.slotIcon[s], iconSize = 24, name = "Only" .. s, kind = view.filter == s and "primary" or "quiet", tip = s == "All" and "All gear" or s, onClick = function()
				view.filter = s
				draw()
			end })
		end
		local list = {}
		for uid, item in State.p.items do
			if view.filter == "All" or Items.get(item.id).slot == view.filter then
				table.insert(list, { uid = uid, worn = State.wearer(uid) ~= nil, score = Rarity.index(item.r) * 100 + Items.get(item.id).tier * 5 + item.lv })
			end
		end
		table.sort(list, function(a, b)
			if a.worn ~= b.worn then
				return a.worn
			elseif a.score ~= b.score then
				return a.score > b.score
			end
			return a.uid < b.uid
		end)
		local uid = view.item
		if not uid or not State.p.items[uid] then
			uid = list[1] and list[1].uid
			view.item = uid
		end
		local grid = UI.scroll(left, { 0, 42, 0, 0 })
		grid.Name = "Grid"
		if #list == 0 then
			UI.text(left, "No gear here yet. Dungeons drop it, and the GEAR tab makes it.", { 20, 90, -20, 60 }, { size = 16, wrap = true, align = "c", color = Theme.muted })
		end
		local set
		local function show(keep: boolean?)
			local cells = {}
			for i, e in list do
				cells[i] = { uid = e.uid, selected = e.uid == view.item }
			end
			set(cells, keep)
		end
		set = UI.vgrid(grid, { w = 62, h = 62, gap = 6, make = function(parent)
			return Cards.item(parent, function(d)
				view.item = d.uid
				draw()
			end)
		end })
		show()

		local panel = UI.panel(page, { lw + 8, 0, 0, 0 }, { soft = true })
		local item = uid and State.p.items[uid]
		if not uid or not item then
			return
		end
		local dw = pw - lw - 8 - 26
		local detail = UI.scroll(panel, { 14, 12, -8, -10 }, { auto = false })
		local def, rar = Items.get(item.id), Rarity.get(item.r)
		local cell = Cards.item(detail)
		UI.at(cell.gui, { 0, 0, 66, 66 })
		cell.set({ uid = uid })
		UI.text(detail, def.name, { 78, 0, dw - 90, 20 }, { size = 17, font = "bold", color = rar.color, trunc = true })
		UI.text(detail, item.r .. " " .. def.slot .. (item.lv > 0 and " +" .. item.lv or "") .. (item.b and ", " .. Items.bath[item.b].name:lower() .. " bath" or ""), { 78, 20, dw - 90, 16 }, { size = 14, color = Theme.muted, trunc = true })
		local q = Items.qualityOf(item)
		local grade, gradeColor = Items.grade(q)
		UI.bar(detail, { 78, 38, 170, 16 }, Theme.hex(gradeColor), q / 100, { text = item.q and grade .. " " .. q .. "/100" or "Found, counts as " .. q, size = 13 })
		local words = {}
		local stats = Items.stats(item)
		for _, stat in Stats.order do
			if stats[stat] then
				table.insert(words, Stats.info[stat].short .. " " .. Stats.format(stat, stats[stat]))
			end
		end
		UI.text(detail, table.concat(words, "   "), { 78, 55, dw - 90, 16 }, { size = 14, font = "bold", trunc = true })

		local y = small and 73 or 78
		local rh = small and 44 or 58
		local function work(op: string, icon: string, color: any, name: string, text: string, button: string, onClick: () -> ())
			local why = Crafting.benchWhy(op, item, level)
			local cost = Crafting.benchCost(op, item, level)
			local row = UI.panel(detail, { 0, y, dw - 10, rh }, { color = why and Theme.slot or Theme.raised, flat = why ~= nil })
			UI.icon(row, why and "lock" or icon, why and 0x6E6A80 or color, { 9, "c", 32, 32 })
			UI.text(row, name, { 52, small and 3 or 6, -128, 18 }, { size = 16, font = "bold", color = why and Theme.muted or Theme.text })
			if why or not small then
				UI.text(row, why or text, { 52, why and rh / 2 - 3 or 22, -128, 16 }, { size = 13.5, color = Theme.muted, trunc = true })
			end
			if not why then
				Cards.bundle(row, 52, rh - 20, cost, { cost = true, size = 16, gap = 7 })
			end
			UI.button(row, { -8, "c", 112, small and 34 or 38 }, { text = button, name = "Work" .. op, size = 9, kind = "plain", disabled = why ~= nil or not State.canPay(cost), why = why or "You are missing something.", onClick = onClick })
			y += rh + (small and 4 or 5)
		end
		local function finished(ok: boolean, res: any, title: string, before: any)
			if ok then
				Screen.showItem(res.item, title, before)
			end
		end
		work("reforge", "hammer", 0xCBD7E6, "Reforge", "Hammer it again. The better work stays.", "REFORGE", function()
			App.screen("Forge").start({ uid = uid })
		end)
		work("bath", "flask", 0x9FD8FF, "Quench", item.b and "Replaces the " .. Items.bath[item.b].name:lower() .. " bath." or "Adds a stat that grows with the item.", "QUENCH", function()
			choose("QUENCH IN WHAT?", "A new bath replaces the old one.", bathRows(false), item.b, function(key)
				if key ~= item.b then
					local before = table.clone(item)
					local ok, res = State.request("craft.bath", { uid = uid, bath = key })
					finished(ok, res, "FRESH FROM THE BATH", before)
				end
			end)
		end)
		work("effect", "scroll", 0xF3E2B8, "New effect", def.power and "Now " .. Items.powers[def.power][1] .. ". Pick another." or "", "CHANGE", function()
			choose("WHICH EFFECT?", powerHint(def.slot), powerRows(def.slot, false), def.power, function(key)
				if key ~= def.power then
					local before = table.clone(item)
					local ok, res = State.request("craft.effect", { uid = uid, power = key })
					finished(ok, res, "NEW EFFECT", before)
				end
			end)
		end)
		local nextRarity = Rarity.order[math.min(rar.i + 1, #Rarity.order)]
		local spares = #Crafting.feed(State.p, uid)
		work("merge", "plus", 0x74DB74, small and "Merge: " .. spares .. " of 3 spares" or "Merge", "3 spare " .. item.r .. " make it " .. nextRarity .. ". You have " .. spares .. ".", "MERGE", function()
			local feed = Crafting.feed(State.p, uid)
			if #feed < Crafting.FEED then
				UI.toast("You have " .. #feed .. " of 3 spare " .. item.r .. " pieces of this type. Worn, locked, upgraded and masterwork ones do not count.", "bad")
				return
			end
			UI.modal({ title = "MERGE TO " .. nextRarity:upper(), w = 500, h = 306, edge = Rarity.get(nextRarity).color }, function(body, close)
				UI.text(body, "These three are used up for good:", { 0, 0, 0, 18 }, { size = 16 })
				for i, other in feed do
					local c = Cards.item(body)
					UI.at(c.gui, { (i - 1) * 74, 26, 66, 66 })
					c.set({ uid = other })
				end
				UI.icon(body, "play", 0xF2BE2E, { 232, 42, 34, 34 })
				local after = table.clone(item)
				after.r = nextRarity
				local c = Cards.item(body)
				UI.at(c.gui, { 278, 26, 66, 66 })
				c.set({ item = after })
				UI.text(body, nextRarity, { 354, 28, 0, 20 }, { size = 17, font = "bold", color = Rarity.get(nextRarity).color })
				local now, soon, lines = Items.stats(item), Items.stats(after), {}
				for _, stat in Stats.order do
					if soon[stat] and #lines < 4 then
						table.insert(lines, Stats.info[stat].short .. " " .. Stats.format(stat, now[stat] or 0) .. " > " .. Stats.format(stat, soon[stat]))
					end
				end
				UI.text(body, table.concat(lines, "\n"), { 354, 50, 0, 70 }, { size = 15, valign = "t", color = Theme.good })
				UI.text(body, "It keeps its level, effect, bath and quality.", { 0, 128, 0, 18 }, { size = 15, color = Theme.muted })
				Cards.bundle(body, 0, 156, Crafting.benchCost("merge", item, level), { cost = true })
				UI.button(body, { 0, -0.01, 150, 40 }, { text = "CANCEL", kind = "quiet", sound = "back", onClick = close })
				UI.button(body, { -0.01, -0.01, 190, 40 }, { text = "MERGE", name = "MergeYes", kind = "primary", sound = "upgrade", onClick = function()
					local before = table.clone(item)
					local ok, res = State.request("craft.merge", { uid = uid, feed = feed })
					close()
					finished(ok, res, nextRarity:upper() .. "!", before)
				end })
			end)
		end)
		detail.CanvasSize = UDim2.fromOffset(0, y)
	end

	-- relics, evolution materials and supplies -----------------------------------------------
	local function listTab()
		local level = smith()
		local rows = order or {}
		for _, r in Recipes.list do
			if not order and r.tab == TAB_OF[view.tab] then
				table.insert(rows, r)
			end
		end
		-- craftable first, then unlocked, then the rest
		local rank = {}
		for i, r in rows do
			rank[r] = (isOpen(r) and (State.canPay(Crafting.cost(r, {}, level)) and 0 or 1) or 2) * 1000 + i
		end
		if not order then
			table.sort(rows, function(a, b)
				return rank[a] < rank[b]
			end)
			order = rows
		end
		local current = view.id and Recipes.byId[view.id]
		if not current or current.tab ~= TAB_OF[view.tab] then
			view.id, view.n = rows[1].id, 1
		end
		local lw = math.floor(pw * 0.44)
		local list = UI.scroll(page, { 0, 0, lw, 0 }, { auto = false })
		list.Name = "List"
		for i, r in rows do
			local open = isOpen(r)
			local on = view.id == r.id
			local ready = rank[r] < 1000
			local b = UI.button(list, { 0, (i - 1) * 48, lw - 14, 43 }, { text = "", name = r.id, kind = on and "primary" or "quiet", onClick = function()
				view.id, view.n = r.id, 1
				draw()
			end })
			UI.icon(b.body, open and r.icon or "lock", open and r.color or 0x6E6A80, { 7, "c", 30, 30 })
			UI.text(b.body, r.name, { 44, 0, -110, 0 }, { size = 15, font = "bold", wrap = true, color = on and Theme.ink or open and Theme.text or Theme.muted })
			if r.out.mat then
				UI.text(b.body, "have " .. UI.short(State.has(r.out.mat)), { -10, ready and 4 or 0, 90, ready and 16 or 0 }, { size = 13, align = "r", color = on and Theme.ink or Theme.muted })
			end
			if ready then
				UI.text(b.body, "READY", { -10, r.out.mat and 22 or 0, 64, r.out.mat and 14 or 0 }, { font = "title", size = 8, align = "r", color = on and Theme.ink or Theme.good })
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, #rows * 48)

		local r = Recipes.byId[view.id :: string]
		local open = isOpen(r)
		local relic = r.out.relic
		local opts = { bath = relic and Crafting.can(level, "bath") and view.bath or nil }
		local one = Crafting.cost(r, opts, level)
		-- how many batches the bag allows
		local most = relic and 1 or Crafting.MAX_BATCH
		if not relic then
			for key, n in one do
				if n > 0 then
					most = math.min(most, math.floor(State.has(key) / n))
				end
			end
		end
		view.n = relic and 1 or math.clamp(view.n, 1, math.max(most, 1))
		local cost = Crafting.cost(r, opts, level, view.n)
		local ready = open and State.canPay(cost)

		local panel = UI.panel(page, { lw + 8, 0, 0, 0 }, { soft = true })
		local detail = UI.frame(panel, { 14, 12, -12, -12 })
		local dw = pw - lw - 8 - 26
		local tile = UI.panel(detail, { 0, 0, 60, 60 }, { color = Theme.slot, notch = 3 })
		UI.icon(tile, r.icon, r.color, { "c", "c", 46, 46 })
		UI.text(detail, r.name, { 72, 0, 0, 22 }, { size = 18, font = "bold", color = Theme.gold, trunc = true })
		UI.text(detail, r.desc, { 72, 23, 0, 36 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		local info = UI.scroll(detail, { 0, 68, 0, relic and -50 or -96 }, { auto = false })
		local y = 0
		if relic then
			local text = Items.describe({ id = relic, r = "Legendary", lv = 0 })
			local lines = math.ceil(#text * 7.4 / (dw - 14))
			UI.text(info, text, { 0, 0, -12, lines * 16 }, { size = 15, wrap = true, valign = "t", color = Theme.info })
			y = lines * 16 + 6
			local why = gated("bath")
			local bath = not why and view.bath and Items.bath[view.bath]
			local b = UI.button(info, { 0, y, -10, 36 }, { text = "", name = "RelicBath", kind = "quiet", disabled = why ~= nil, why = why, onClick = function()
				choose("QUENCH IN WHAT?", "The bath adds a stat that grows with the item.", bathRows(true), view.bath, function(key)
					view.bath = key
					draw()
				end)
			end })
			UI.icon(b.body, why and "lock" or bath and bath.icon or "flask", why and 0x6E6A80 or bath and bath.color or 0x3E8FD8, { 7, "c", 24, 24 })
			UI.text(b.body, why or "Quench in " .. (bath and bath.name:lower() .. ": + " .. statWords(bath.stats) or "plain water"), { 40, 0, -8, 0 }, { size = 15, font = "bold", trunc = true, color = why and Theme.muted or Theme.text })
			y += 42
		end
		y = needs(info, y, cost, dw)
		if relic then
			heading(info, y + 6, "NUMBERS", "quality 0 to 100")
			y += 24
			local lo, hi = Items.stats({ id = relic, r = "Legendary", q = 0, b = opts.bath }), Items.stats({ id = relic, r = "Legendary", q = 100, b = opts.bath })
			for _, stat in Stats.order do
				if lo[stat] then
					UI.text(info, Stats.info[stat].name, { 4, y, 150, 19 }, { size = 15 })
					UI.text(info, Stats.format(stat, lo[stat]) .. " - " .. Stats.format(stat, hi[stat]), { -12, y, 130, 19 }, { size = 15, font = "bold", align = "r" })
					y += 19
				end
			end
		end
		info.CanvasSize = UDim2.fromOffset(0, y)

		if not open then
			UI.button(detail, { 0, -0.01, 0, 42 }, { text = "CLEAR " .. Dungeons.get(r.unlock).name:upper(), name = "ClearFirst", size = 9, kind = "good", onClick = function()
				App.go("Dungeons", { id = r.unlock })
			end })
			return
		end
		local missing = "You are missing something. Tap a red line to see where to find it."
		if relic then
			local request = { id = r.id, bath = opts.bath }
			UI.button(detail, { 0, -0.01, dw * 0.6, 42 }, { text = "FORGE IT", name = "CraftIt", size = 12, kind = "primary", sound = "upgrade", disabled = not ready, why = missing, onClick = function()
				App.screen("Forge").start(request)
			end })
			UI.button(detail, { dw * 0.6 + 6, -0.01, dw * 0.4 - 6, 42 }, { text = "QUICK CRAFT", name = "QuickCraft", size = 8, kind = "quiet", disabled = not ready, why = missing, tip = "Skips the forge. Always quality " .. Crafting.quick(level) .. ", and half the smithing XP.", onClick = function()
				local ok, res = State.request("craft", request)
				if ok then
					Screen.showItem(res.item, "CRAFTED!")
				end
			end })
			return
		end
		-- how many
		local function step(x: number, w: number, text: string, name: string, to: number)
			UI.button(detail, { x, -48, w, 38 }, { text = text, name = name, font = "bold", size = 17, kind = "quiet", disabled = to == view.n, onClick = function()
				view.n = to
				draw()
			end })
		end
		local top = math.max(most, 1)
		step(0, 44, "-", "Less", math.max(view.n - 1, 1))
		UI.text(detail, view.n .. " x", { 48, -48, 60, 38 }, { size = 18, font = "bold", align = "c" })
		step(112, 44, "+", "More", math.min(view.n + 1, top))
		step(162, 56, "+10", "MoreTen", math.min(view.n + 10, top))
		step(224, 60, "MAX", "Most", top)
		UI.button(detail, { 0, -0.01, 0, 42 }, { text = "MAKE " .. r.out.n * view.n, name = "CraftIt", size = 12, kind = "primary", sound = "upgrade", disabled = not ready, why = missing, onClick = function()
			local ok, res = State.request("craft", { id = r.id, n = view.n })
			if ok then
				Cards.toastReward(res.reward)
				Screen.learned(res.smith)
			end
		end })
	end

	-- drawing -------------------------------------------------------------------------------
	function draw()
		-- lists stay where they were scrolled to
		local at: { [string]: Vector2 } = {}
		for _, o in page:GetDescendants() do
			if o:IsA("ScrollingFrame") and o.Name ~= "ScrollingFrame" then
				at[o.Name] = o.CanvasPosition
			elseif o:IsA("ScrollingFrame") and o.Parent == page then
				at.first = o.CanvasPosition
			end
		end
		UI.clear(page)
		drawSmith()
		if view.tab == "GEAR" then
			gearTab()
		elseif view.tab == "WORKBENCH" then
			benchTab()
		else
			listTab()
		end
		for _, o in page:GetDescendants() do
			if o:IsA("ScrollingFrame") then
				local pos = o.Name ~= "ScrollingFrame" and at[o.Name] or o.Parent == page and at.first
				if pos then
					o.CanvasPosition = pos
				end
			end
		end
	end

	local select
	function pickTab(name: string)
		if view.tab ~= name then
			view.tab, order = name, nil
			UI.clear(page) -- so no old scroll place is kept
		end
		select(name)
		draw()
	end
	select = UI.tabs(root, { 10, 8, -178, 34 }, TABS, view.tab, pickTab, 8)
	draw()
	local waiting = false
	ctx.listen(function(changed)
		if (changed.mats or changed.coins or changed.essence or changed.items or changed.smith) and not waiting then
			-- one request changes several of these: draw once
			waiting = true
			task.defer(function()
				waiting = false
				if ctx.alive() then
					draw()
				end
			end)
		end
	end)
end

return Screen
