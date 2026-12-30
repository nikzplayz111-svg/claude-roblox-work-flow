--!strict
-- One hero in full: stats, skills, gear and growth.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sfx = require(Client.Sfx)
local Sprite = require(Client.Sprite)
local Cards = require(Client.Cards)
local Roster = require(Client.Roster)
local Items = require(RS.ItemData.Items)
local Materials = require(RS.ItemData.Materials)
local Characters = require(RS.CharacterData.Characters)
local Describe = require(RS.AbilityData.Describe)
local Config = require(RS.Shared.Config)
local Progress = require(RS.Shared.Progress)
local Rarity = require(RS.Shared.Rarity)
local Stats = require(RS.Shared.Stats)
local Rarest = require(RS.Shared.Rarest)
local Variation = require(RS.Shared.Variation)
local Duos = require(RS.Shared.Duos)

local Screen = { title = "HERO", song = "menu" }
local TABS = { "STATS", "SKILLS", "GEAR", "GROW" }

-- Item picker for one of the four slots, with a live before / after of the final stats.
local function pickItem(uid: string, slot: string)
	local c, def = State.p.chars[uid], State.def(uid)
	local gear = slot == "Gear1" or slot == "Gear2"
	local otherUid = gear and c.eq[slot == "Gear1" and "Gear2" or "Gear1"] or nil
	local taken = otherUid and State.p.items[otherUid] and Items.get(State.p.items[otherUid].id).slot or nil
	local what = gear and "gear" or slot:lower()
	UI.modal({ title = "CHOOSE " .. (gear and "GEAR" or slot:upper()), w = 800, h = 450 }, function(body, close)
		local list = {}
		local hidden = 0
		for itemUid, item in State.p.items do
			local kind = Items.get(item.id).slot
			if gear and Items.isGear[kind] and kind ~= taken or kind == slot then
				if Items.canEquip(item.id, def.role) then
					local eq = table.clone(c.eq)
					eq[slot] = itemUid
					table.insert(list, { uid = itemUid, power = Stats.power(State.statsOf(uid, eq)) })
				else
					hidden += 1
				end
			end
		end
		local current = c.eq[slot]
		-- what is worn now comes first, then the strongest
		table.sort(list, function(a, b)
			if (a.uid == current) ~= (b.uid == current) then
				return a.uid == current
			elseif a.power ~= b.power then
				return a.power > b.power
			end
			return a.uid < b.uid
		end)
		local selected = current or (list[1] and list[1].uid)
		local gridW = 212
		local note = taken and "The other gear slot has the " .. taken:lower() .. "." or hidden > 0 and hidden .. " more a " .. def.role .. " cannot use." or nil
		local scroll = UI.scroll(body, { 0, 0, gridW, note and -40 or 0 })
		if note then
			UI.text(body, note, { 0, -0.01, gridW, 34 }, { size = 14, color = Theme.muted, wrap = true })
		end
		local detail = UI.frame(body, { gridW + 12, 0, 0, 0 })
		local set: any
		local function draw()
			UI.clear(detail)
			if not selected then
				UI.text(detail, "You have no " .. what .. " this hero can use. Dungeons drop items" .. (State.p.iron and "." or ", and you can forge them on the Craft screen."), { 10, 30, -10, 80 }, { wrap = true, align = "c", size = 17, color = Theme.muted })
				return
			end
			local item = State.p.items[selected]
			local dw = math.min(800, UI.W - 20) - 28 - gridW - 12
			local left = dw * 0.52
			local textScroll = UI.scroll(detail, { 0, 0, left - 6, -46 }, { auto = false })
			local top = 0
			if selected == current then
				local tag = UI.frame(textScroll, { 0, 0, left - 20, 20 }, Theme.onTeam)
				UI.icon(tag, "check", 0xFFFFFF, { 4, 1, 18, 18 })
				UI.text(tag, "WEARING THIS NOW", { 26, 0, -4, 0 }, { size = 15, font = "bold", stroke = 1.5 })
				top = 26
			end
			local h = Cards.itemText(textScroll, 0, top, left - 20, item, selected ~= current and current and State.p.items[current] or nil, c.lv)
			textScroll.CanvasSize = UDim2.fromOffset(0, h + top)
			local eq = table.clone(c.eq)
			eq[slot] = selected
			local before, after = State.statsOf(uid), State.statsOf(uid, eq)
			local p0, p1 = Stats.power(before), Stats.power(after)
			UI.text(detail, "HERO POWER", { left, 0, 130, 14 }, { font = "title", size = 9, color = Theme.gold })
			UI.text(detail, p0 .. (p1 ~= p0 and " > " .. p1 or ""), { left, 17, -4, 18 }, { size = 17, font = "bold", color = p1 > p0 and Theme.good or p1 < p0 and Theme.bad or Theme.text })
			local statScroll = UI.scroll(detail, { left, 40, 0, -46 }, { auto = false })
			Cards.compare(statScroll, 0, 0, after, before, 1, dw - left - 4)
			statScroll.CanvasSize = UDim2.fromOffset(0, 12 * 19 + 4)
			local who = State.wearer(selected)
			if selected == current then
				UI.button(detail, { 0, -0.01, 180, 38 }, { text = "TAKE OFF", kind = "danger", sound = "equip", onClick = function()
					if State.request("char.equip", { uid = uid, item = "", slot = slot }) then
						UI.toast(def.name .. " took off " .. Items.get(item.id).name .. ".", "info")
						close()
					end
				end })
			else
				UI.button(detail, { 0, -0.01, 180, 38 }, { text = "EQUIP", kind = "primary", sound = "equip", onClick = function()
					if State.request("char.equip", { uid = uid, item = selected, slot = slot }) then
						UI.toast(def.name .. " equipped " .. Items.get(item.id).name .. ".", "good", "check", 0x74DB74)
						close()
					end
				end })
				if who then
					UI.text(detail, "Takes it from " .. State.def(who).name, { 190, -0.01, -4, 38 }, { size = 15, color = Theme.gold, wrap = true })
				end
			end
		end
		local function refresh(keep: boolean?)
			local items = {}
			for i, e in list do
				items[i] = { uid = e.uid, selected = e.uid == selected, owner = uid }
			end
			set(items, keep)
			draw()
		end
		set = UI.vgrid(scroll, { w = 62, h = 62, gap = 6, make = function(parent)
			return Cards.item(parent, function(d)
				selected = d.uid
				refresh(true)
			end)
		end })
		refresh()
	end)
end

local function celebrate(title: string, look: string, v: string, evo: number, line: string)
	UI.modal({ title = title, w = 380, h = 300, edge = Theme.gold }, function(body, close)
		local art = Sprite.label(body, {})
		UI.at(art, { "c", 0, 144, 144 })
		Sprite.character(art, look, v, evo, "flash")
		task.delay(0.3, function()
			if art.Parent then
				Sprite.character(art, look, v, evo)
				UI.burst(body, 176, 72, Theme.gold, 26)
			end
		end)
		Sfx.fanfare(6)
		UI.text(body, line, { 0, 152, 0, 40 }, { align = "c", size = 17, font = "bold", wrap = true })
		UI.button(body, { "c", -0.01, 150, 38 }, { text = "NICE", kind = "primary", onClick = close })
	end)
end

function Screen.build(ctx: any, params: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.wall(root)
	local uid = params.uid
	ctx.root:SetAttribute("uid", uid)
	if not State.p.chars[uid] then
		UI.text(root, "This hero has left.", { 0, 60, 0, 30 }, { align = "c", size = 18 })
		return
	end
	local tab = params.tab or "STATS"
	local leftW = 250
	local left = UI.frame(root, { 10, 8, leftW, -8 })
	local right = UI.panel(root, { leftW + 18, 48, -10, -8 }, { soft = true })
	local page = UI.frame(right, { 14, 12, -10, -12 })
	local pw, ph = W - leftW - 28 - 24, H - 56 - 24

	local function drawLeft()
		UI.clear(left)
		local c, def = State.p.chars[uid], State.def(uid)
		local r = Rarity.get(def.rarity)
		local box = UI.panel(left, { 0, 0, 0, 0 }, { color = r.dark:Lerp(Theme.panel, 0.45), edge = r.color, soft = true })
		local artH = math.min(H - 16 - 198, 168)
		local window = UI.frame(box, { 10, 10, -10, artH }, Theme.slot, { ClipsDescendants = true })
		UI.frame(window, { 0, artH * 0.62, 0, 0 }, r.color, { BackgroundTransparency = 0.6 })
		local size = math.floor(artH / 24) * 24
		local art = Sprite.label(window, { ZIndex = 2 })
		UI.at(art, { "c", artH - size, size, size })
		Sprite.character(art, def.look, c.v, State.look(c))
		UI.button(window, { 5, 5, 34, 32 }, { icon = "heart", iconColor = c.fv and 0xFF6B8A or 0x5A5478, iconSize = 20, kind = "quiet", z = 5, name = "Favorite", tip = "Favorite: easy to find, and cannot be released.", onClick = function()
			State.request("char.flag", { uid = uid, key = "fv" })
		end })
		UI.button(window, { -5, 5, 34, 32 }, { icon = "lock", iconColor = c.lk and 0xF2BE2E or 0x5A5478, iconSize = 20, kind = "quiet", z = 5, name = "Lock", tip = "Lock: cannot be released or used up.", onClick = function()
			State.request("char.flag", { uid = uid, key = "lk" })
		end })
		Cards.stars(window, 6, artH - 34, c.st, 8)
		if c.pr then
			local rank = Progress.ranks[c.pr]
			local tag = UI.panel(window, { -5, artH - 52, 108, 22 }, { color = Theme.ink, edge = Theme.hex(rank.color), notch = 2, z = 5 })
			UI.icon(tag, "star", rank.color, { 3, 2, 18, 18 }, { ZIndex = 6 })
			UI.text(tag, rank.name .. " " .. c.pr, { 22, 0, -2, 0 }, { size = 14, font = "bold", color = Theme.hex(rank.color), z = 6 })
		end
		local number, spot = State.place(uid)
		local active = number == State.p.team
		local status = UI.frame(window, { 0, artH - 20, 0, 20 }, number and (active and Theme.onTeam or Theme.otherTeam) or Theme.ink, { ZIndex = 5 })
		if number then
			UI.icon(status, "check", 0xFFFFFF, { 6, 1, 18, 18 })
		end
		UI.text(status, number and "ON TEAM " .. number .. ", PLACE " .. spot or "NOT ON A TEAM", { 0, 0, 0, 0 }, { size = 15, font = "bold", align = "c", stroke = 1.5, color = number and Theme.text or Theme.muted })
		local y = artH + 16
		UI.text(box, def.name, { 10, y, -10, 20 }, { size = 19, font = "bold", align = "c", trunc = true })
		UI.text(box, def.rarity .. (c.v ~= "Normal" and " " .. c.v or "") .. ", 1 in " .. UI.short(Rarest.score(c.id, c.v)) .. (c.ev > 0 and ", " .. def.evo[c.ev].title or ""), { 10, y + 21, -10, 16 }, { size = 15, align = "c", color = r.color, trunc = true })
		Cards.role(box, def.role, { 14, y + 42, 22, 22 })
		local info = UI.text(box, def.role .. ", " .. def.category, { 42, y + 44, -10, 18 }, { size = 15, trunc = true })
		UI.tip(info, "<b>" .. def.role .. "</b>\n" .. Stats.roles[def.role].tip)
		local cap = Config.LEVEL_CAPS[c.ev + 1]
		local need = Config.xpForLevel(c.lv)
		UI.text(box, "LEVEL " .. c.lv .. "/" .. cap, { 14, y + 72, 130, 14 }, { font = "title", size = 9 })
		UI.text(box, "PWR " .. UI.short(State.powerOf(uid)), { 100, y + 70, -14, 18 }, { size = 17, font = "bold", align = "r", color = Theme.gold })
		local base = UI.frame(box, { 14, y + 90, -14, 18 })
		UI.text(base, "BASE POWER", { 0, 2, 130, 14 }, { font = "title", size = 9 })
		UI.text(base, UI.short(Stats.basePower(def, c.v)), { 100, 0, 0, 18 }, { size = 17, font = "bold", align = "r", color = Theme.info })
		UI.tip(base, Stats.BASE_TIP)
		UI.bar(box, { 12, y + 112, -12, 18 }, Theme.info, c.lv >= cap and 1 or c.xp / need, { text = c.lv >= cap and (c.ev < 2 and "Ready to evolve" or Progress.canPrestige(c) and "Ready to prestige" or "Maximum") or UI.short(c.xp) .. " / " .. UI.short(need) .. " XP" })
		UI.button(box, { 12, y + 138, 134, 34 }, { text = active and "LEAVE TEAM" or "ADD TO TEAM", name = "TeamToggle", kind = active and "quiet" or "good", size = 9, onClick = function()
			if State.place(uid) == State.p.team then
				Roster.leave(uid)
			else
				Roster.join(uid)
			end
		end })
		UI.button(box, { 150, y + 138, -12, 34 }, { text = "COMPARE", kind = "quiet", size = 8, onClick = function()
			Roster.pick({ title = "COMPARE WITH", only = function(other)
				return other ~= uid
			end, empty = "You need a second hero to compare." }, function(other)
				Roster.compare(uid, other)
			end)
		end })
	end

	local pages: { [string]: () -> () } = {}

	function pages.STATS()
		local c, def = State.p.chars[uid], State.def(uid)
		local bare = Stats.compute(def, c)
		local full = State.statsOf(uid)
		local colW = math.min(pw / 2, 280)
		Cards.compare(page, 0, 0, full, bare, 2, colW)
		local y = 6 * 19 + 4
		UI.text(page, "Green numbers come from gear.", { 0, y, 0, 16 }, { size = 14, color = Theme.muted })
		y += 24
		local scroll = UI.scroll(page, { 0, y, 0, 0 }, { auto = false })
		local cy = 0
		local function block(title: string, text: string, color: Color3)
			UI.text(scroll, title, { 0, cy, -10, 16 }, { size = 16, font = "bold", color = color })
			local lines = math.ceil(#text * 7.9 / (pw - 20))
			UI.text(scroll, text, { 0, cy + 18, -12, lines * 17 + 2 }, { size = 16, wrap = true, valign = "t" })
			cy += lines * 17 + 26
		end
		block("Trait: " .. def.trait.name, Describe.hooks(def.trait.hooks), Theme.gold)
		block("Passive: " .. def.passive.name, Describe.hooks(def.passive.hooks), Theme.info)
		if c.v ~= "Normal" then
			block(c.v .. " mutation", Variation.get(c.v).note .. " Base power " .. UI.short(Stats.basePower(def, c.v)) .. ", without it " .. UI.short(Stats.basePower(def)) .. ".", Variation.get(c.v).color)
		end
		local mates = {}
		for _, e in Duos.ofHero(def) do
			table.insert(mates, e.duo.who[3 - e.side] .. " (" .. e.duo.name .. ")")
		end
		if #mates > 0 then
			block("Teams up with", table.concat(mates, ", ") .. ".", Theme.good)
		end
		block("Story", def.bio .. (def.source == "echo" and " (Echo: a generated visitor.)" or ""), Theme.muted)
		scroll.CanvasSize = UDim2.fromOffset(0, cy)
	end

	function pages.SKILLS()
		local c, def = State.p.chars[uid], State.def(uid)
		local k = 1 + Config.SKILL_LEVEL_BONUS * (c.sk - 1)
		local head = UI.panel(page, { 0, 0, -4, 50 }, { color = Theme.raised })
		UI.text(head, "SKILL LEVEL " .. c.sk, { 12, 9, 200, 14 }, { font = "title", size = 10, color = Theme.gold })
		UI.text(head, "+" .. math.round((k - 1) * 100) .. "% skill effect", { 12, 27, 200, 16 }, { size = 15, color = Theme.muted })
		if c.sk < Config.MAX_SKILL_LEVEL then
			local coins, essence = Config.skillCost(c.sk)
			local cost = { coins = coins, essence = essence }
			Cards.bundle(head, pw - 330, 13, cost, { cost = true })
			local capped = c.sk >= Progress.skillCap(c)
			UI.button(head, { -8, 8, 130, 34 }, { text = capped and "LV " .. Progress.levelForSkill(c.sk + 1) .. " NEEDED" or "UPGRADE", name = "SkillUp", size = 9, kind = "primary", sound = "upgrade", disabled = capped or not State.canPay(cost), why = capped and "Raise this hero's level first." or "Not enough coins or Essence.", onClick = function()
				if State.request("char.skill", { uid = uid }) then
					UI.toast("Skills are now level " .. State.p.chars[uid].sk .. ".", "good", "star", 0xF2BE2E)
				end
			end })
		else
			UI.text(head, "MAXIMUM", { 0, 0, -16, 0 }, { font = "title", size = 10, align = "r", color = Theme.gold })
		end
		local scroll = UI.scroll(page, { 0, 58, 0, 0 }, { auto = false })
		local cy = 0
		local function row(icon: string, color: any, name: string, note: string, text: string, dimmed: boolean?)
			local lines = math.max(math.ceil(#text * 8.1 / (pw - 80)), 1)
			local h = 34 + lines * 17
			local box = UI.panel(scroll, { 0, cy, -14, h }, { color = Theme.raised, notch = 2 })
			UI.icon(box, icon, color, { 8, 9, 32, 32 }, { ImageTransparency = dimmed and 0.6 or 0 })
			UI.text(box, name, { 50, 7, -140, 18 }, { size = 17, font = "bold", color = dimmed and Theme.muted or Theme.text })
			UI.text(box, note, { -10, 7, 180, 18 }, { size = 14, align = "r", color = Theme.muted })
			UI.text(box, text, { 50, 26, -10, lines * 17 + 2 }, { size = 16, wrap = true, valign = "t", color = dimmed and Theme.muted or Theme.text })
			cy += h + 5
		end
		row("sword", 0xCBD7E6, def.basic.name, "Basic attack", Describe.effects(def.basic.segs, k))
		for i, s in def.skills do
			row(i == 1 and "spark" or "orb", i == 1 and 0x4FA4F7 or 0xB36BF2, s.name, "Every " .. s.cd .. "s", Describe.effects(s.segs, k))
		end
		row("star", 0xF2BE2E, def.ult.name, "Ultimate, " .. def.ult.energy .. " energy", Describe.effects(def.ult.segs, k))
		row("book", 0x74DB74, def.passive.name, "Passive", Describe.hooks(def.passive.hooks))
		row("gem", 0xF28CB8, def.trait.name, "Trait, stronger with stars", Describe.hooks(def.trait.hooks))
		for i, e in def.evo do
			row("crown", 0xF0833A, e.title, c.ev >= i and "Evolution " .. i or "Locked: evolution " .. i, Describe.hooks(e.hooks), c.ev < i)
		end
		scroll.CanvasSize = UDim2.fromOffset(0, cy)
	end

	-- Four slots: a weapon, two pieces of gear, and a charm.
	function pages.GEAR()
		local c = State.p.chars[uid]
		local cw = (pw - 8) / 2
		local rh = math.min((ph - 74) / 2, 128)
		local worn = 0
		for i, slot in Items.loadout do
			local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
			local itemUid = c.eq[slot]
			local item = itemUid and State.p.items[itemUid]
			local box = UI.panel(page, { col * (cw + 6), row * rh, cw, rh - 6 }, { color = Theme.raised, edge = item and Theme.good or nil, notch = 2 })
			UI.text(box, Items.loadoutName[slot]:upper(), { 10, 6, 130, 12 }, { font = "title", size = 8, color = Theme.gold })
			local s = math.min(rh - 36, 62)
			local cell = Cards.item(box)
			UI.at(cell.gui, { 9, 23, s, s })
			cell.set(item and { uid = itemUid, hideWorn = true } or { slot = slot })
			if item then
				worn += 1
				local def = Items.get(item.id)
				local tag = UI.frame(box, { -8, 5, 78, 15 }, Theme.onTeam)
				UI.text(tag, "EQUIPPED", { 0, 0, 0, 0 }, { size = 12, font = "bold", align = "c", stroke = 1.5 })
				UI.text(box, def.name, { s + 18, 23, -8, 34 }, { size = 15, font = "bold", wrap = true, valign = "t", color = Rarity.get(item.r).color })
				local bits = {}
				local stats = Items.stats(item, State.p.chars[uid].lv)
				for _, stat in Stats.order do
					if stats[stat] and #bits < 4 then
						table.insert(bits, Stats.info[stat].short .. " " .. (stats[stat] >= 0 and "+" or "") .. stats[stat])
					end
				end
				UI.text(box, table.concat(bits, "  "), { s + 18, 59, -6, rh > 100 and 34 or 17 }, { size = 14, color = Theme.good, wrap = true, valign = "t" })
			else
				UI.text(box, "EMPTY", { s + 18, 24, -8, 16 }, { size = 15, font = "bold", color = Theme.muted })
				UI.text(box, ({ Weapon = "Tap to choose a weapon.", Gear1 = "Helmet, armor or boots.", Gear2 = "A different kind from the first.", Charm = "Buffs one stat. Legendary ones do more." } :: any)[slot], { s + 18, 42, -8, 34 }, { size = 14, color = Theme.muted, wrap = true, valign = "t" })
			end
			UI.hit(box, function()
				pickItem(uid, slot)
			end).Name = "Slot" .. slot
		end
		UI.text(page, worn .. " of 4 equipped", { 0, 2 * rh + 1, 0, 18 }, { size = 16, font = "bold", color = worn == 4 and Theme.good or Theme.text })
		UI.button(page, { 0, -0.01, 200, 38 }, { text = "AUTO EQUIP", name = "AutoEquip", kind = "primary", sound = "equip", tip = "Fills the four slots with your best spare items.", onClick = function()
			local ok, r = State.request("char.autoequip", { uid = uid })
			if ok then
				UI.toast(r.changed .. (r.changed == 1 and " slot" or " slots") .. " improved.", "good", "check", 0x74DB74)
			end
		end })
		UI.button(page, { 210, -0.01, 150, 38 }, { text = "UPGRADE", kind = "quiet", tip = "Open the bag to upgrade gear.", onClick = function()
			App.go("Bag")
		end })
	end

	function pages.GROW()
		local c, def = State.p.chars[uid], State.def(uid)
		local scroll = UI.scroll(page, { 0, 0, 0, 0 }, { auto = false })
		local cap = Config.LEVEL_CAPS[c.ev + 1]
		local w = pw - 14

		-- study
		local a = UI.panel(scroll, { 0, 0, w, 92 }, { color = Theme.raised })
		UI.text(a, "STUDY", { 12, 10, 100, 12 }, { font = "title", size = 10, color = Theme.gold })
		UI.text(a, c.lv >= cap and "At the level cap. Evolve to go further." or "Tomes give XP right away. Dungeons give XP too.", { 90, 7, -10, 18 }, { size = 15, color = Theme.muted })
		for i, id in { "tome_small", "tome_large", "tome_grand" } do
			local m = Materials.get(id)
			local bw = (w - 32) / 3
			local have = State.has(id)
			local b = UI.button(a, { 12 + (i - 1) * (bw + 4), 32, bw, 48 }, { text = "", name = id, kind = "plain", sound = "upgrade", disabled = have == 0 or c.lv >= cap, why = c.lv >= cap and "Level cap reached." or "You have none. Quests, crafting and the shop have more.", onClick = function()
				local ok, r = State.request("char.study", { uid = uid, mat = id })
				if ok and r.levels > 0 then
					UI.toast("Level " .. State.p.chars[uid].lv .. "!", "gold", "star", 0xF2BE2E)
				end
			end })
			UI.icon(b.body, m.icon, m.color, { 8, "c", 30, 30 })
			UI.text(b.body, "+" .. UI.short(m.use.xp) .. " XP", { 44, 5, -4, 18 }, { size = 16, font = "bold" })
			UI.text(b.body, "Have " .. have, { 44, 23, -4, 16 }, { size = 14, color = Theme.muted })
		end

		-- evolve
		local b = UI.panel(scroll, { 0, 98, w, 120 }, { color = Theme.raised })
		UI.text(b, "EVOLVE", { 12, 10, 100, 12 }, { font = "title", size = 10, color = Theme.gold })
		if c.ev >= 2 then
			UI.text(b, def.name .. " has reached the final stage: " .. def.evo[2].title .. ".", { 12, 34, -12, 60 }, { size = 16, wrap = true, valign = "t" })
		else
			local nowArt, nextArt = Sprite.label(b, {}), Sprite.label(b, {})
			UI.at(nowArt, { 10, 32, 72, 72 })
			UI.at(nextArt, { 108, 32, 72, 72 })
			Sprite.character(nowArt, def.look, c.v, State.look(c))
			Sprite.character(nextArt, def.look, c.v, State.look(c) + 1)
			UI.text(b, ">", { 82, 50, 26, 30 }, { font = "title", size = 14, align = "c", color = Theme.gold })
			local e = def.evo[c.ev + 1]
			UI.text(b, e.title .. ": level cap " .. Config.LEVEL_CAPS[c.ev + 2] .. ", +12% main stats", { 192, 8, -10, 18 }, { size = 15, font = "bold", trunc = true })
			UI.text(b, Describe.hooks(e.hooks), { 192, 27, -10, 34 }, { size = 14, wrap = true, valign = "t", color = Theme.info })
			local cost = Progress.evolveCost(def, c.ev, c.pr)
			Cards.bundle(b, 192, 62, cost, { cost = true, size = 20, width = w - 200 - 130 })
			local low = c.lv < cap
			UI.button(b, { -10, -10, 126, 38 }, { text = low and "LV " .. cap .. " NEEDED" or "EVOLVE", size = 9, kind = "primary", disabled = low or not State.canPay(cost), why = low and "Reach level " .. cap .. " first." or "You are missing materials. Tap one to see where it comes from.", onClick = function()
				if UI.confirm({ title = "EVOLVE?", text = def.name .. " becomes stronger for good. The materials are used up.", yes = "EVOLVE" }) and State.request("char.evolve", { uid = uid }) then
					celebrate("EVOLVED!", def.look, c.v, State.look(State.p.chars[uid]), def.name .. ", " .. e.title)
				end
			end })
		end

		-- awaken
		local d = UI.panel(scroll, { 0, 224, w, 88 }, { color = Theme.raised })
		UI.text(d, "AWAKEN", { 12, 10, 100, 12 }, { font = "title", size = 10, color = Theme.gold })
		Cards.stars(d, 100, 11, c.st, 9)
		if c.st >= Config.MAX_STARS then
			UI.text(d, "Five stars. There is nothing left to awaken.", { 12, 36, -12, 30 }, { size = 16 })
		else
			local function spare(other: string): boolean
				return other ~= uid and Progress.canAwaken(def, State.def(other)) and State.protected(other) == nil
			end
			local spares = 0
			for other in State.p.chars do
				spares += spare(other) and 1 or 0
			end
			UI.text(d, ((def.source == "job" or def.source == "anime") and "Uses up a copy or an equal or rarer colleague per star. +8% main stats, stronger trait. You have " or "Uses up one spare copy per star. +8% main stats and a stronger trait. You have ") .. spares .. (spares == 1 and " spare." or " spares."), { 12, 30, -150, 50 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
			local cost = { coins = Progress.awakenCost(c.st) }
			Cards.bundle(d, w - 130, 10, cost, { cost = true })
			UI.button(d, { -10, -10, 126, 38 }, { text = "AWAKEN", size = 9, kind = "primary", disabled = spares == 0 or not State.canPay(cost), why = spares == 0 and ((def.source == "job" or def.source == "anime") and "You need another copy, or another " .. def.category .. " of equal or better rarity." or "You need another copy of this hero.") or "Not enough coins.", onClick = function()
				Roster.pick({ title = "WHO IS USED UP?", only = spare }, function(other)
					local o = State.p.chars[other]
					if UI.confirm({ title = "AWAKEN?", text = "The level " .. o.lv .. (o.v ~= "Normal" and " " .. o.v or "") .. " " .. State.def(other).name .. " is used up for good. Any gear returns to your bag.", yes = "AWAKEN", danger = o.v ~= "Normal" or o.lv >= 10 }) and State.request("char.awaken", { uid = uid, fodder = other }) then
						celebrate("AWAKENED!", def.look, c.v, State.look(c), def.name .. " now has " .. State.p.chars[uid].st .. (State.p.chars[uid].st == 1 and " star" or " stars"))
					end
				end)
			end })
		end
		-- prestige
		local pr = c.pr or 0
		local e = UI.panel(scroll, { 0, 318, w, 136 }, { color = Theme.raised, edge = Progress.canPrestige(c) and Theme.gold or nil })
		UI.text(e, "PRESTIGE", { 12, 10, 120, 12 }, { font = "title", size = 10, color = Theme.gold })
		for i, rank in Progress.ranks do
			UI.icon(e, "star", i <= pr and rank.color or 0x4A4270, { 108 + (i - 1) * 22, 5, 22, 22 })
		end
		local after = Progress.ranks[pr + 1]
		if not after then
			UI.text(e, def.name .. " has all five prestiges: +" .. math.round(pr * Config.PRESTIGE_BONUS * 100) .. "% main stats for good. Nobody gets further than this.", { 12, 36, -12, 60 }, { size = 16, wrap = true, valign = "t" })
		else
			local nowArt, nextArt = Sprite.label(e, {}), Sprite.label(e, {})
			UI.at(nowArt, { 10, 42, 72, 72 })
			UI.at(nextArt, { 108, 42, 72, 72 })
			Sprite.character(nowArt, def.look, c.v, State.look(c))
			Sprite.character(nextArt, def.look, c.v, 10 * (pr + 1))
			UI.text(e, ">", { 82, 60, 26, 30 }, { font = "title", size = 14, align = "c", color = Theme.gold })
			UI.text(e, "Next: " .. after.name, { 228, 8, -10, 18 }, { size = 16, font = "bold", color = Theme.hex(after.color) })
			UI.text(e, "Back to level 1 in a new color. Main stats +" .. math.round(Config.PRESTIGE_BONUS * 100) .. "% for good, levels " .. math.round(Config.PRESTIGE_XP * 100) .. "% faster, evolving costs half. Keeps stars, skills and gear.", { 192, 30, -10, 52 }, { size = 14, wrap = true, valign = "t", color = Theme.info })
			local cost = Progress.prestigeCost(pr)
			Cards.bundle(e, 192, 100, cost, { cost = true, size = 20 })
			local ready, why = Progress.canPrestige(c)
			UI.button(e, { -10, -10, 126, 38 }, { text = ready and "PRESTIGE" or "LV " .. Progress.prestigeLevel(c) .. " NEEDED", name = "Prestige", size = 9, kind = "primary", disabled = not ready or not State.canPay(cost), why = why or "Not enough coins or Essence.", onClick = function()
				if UI.confirm({ title = "PRESTIGE?", h = 230, text = def.name .. " goes back to level 1 and has to evolve again, and is weaker until then. In return: +" .. math.round(Config.PRESTIGE_BONUS * 100) .. "% main stats for good and the " .. after.name .. " look. Stars, skills and gear stay.", yes = "PRESTIGE" }) and State.request("char.prestige", { uid = uid }) then
					celebrate(after.name:upper() .. " PRESTIGE!", def.look, c.v, 10 * (pr + 1), def.name .. " starts over, stronger than ever.")
				end
			end })
		end
		scroll.CanvasSize = UDim2.fromOffset(0, 460)
	end

	local function drawPage()
		UI.clear(page)
		pages[tab]()
	end
	UI.tabs(root, { leftW + 18, 8, -10, 34 }, TABS, tab, function(name)
		tab = name
		params.tab = name
		drawPage()
	end, 10)
	drawLeft()
	drawPage()
	ctx.listen(function(changed)
		if not State.p.chars[uid] then
			App.back()
		elseif changed.chars or changed.teams or changed.items or changed.mats or changed.coins or changed.essence then
			drawLeft()
			drawPage()
		end
	end)
end

return Screen
