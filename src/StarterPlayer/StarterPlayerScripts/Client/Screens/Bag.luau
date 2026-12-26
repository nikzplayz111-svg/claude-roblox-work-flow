--!strict
-- Equipment, materials, consumables and special items.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Cards = require(Client.Cards)
local Sprite = require(Client.Sprite)
local Roster = require(Client.Roster)
local Items = require(RS.ItemData.Items)
local Materials = require(RS.ItemData.Materials)
local Config = require(RS.Shared.Config)
local Rarity = require(RS.Shared.Rarity)
local Stats = require(RS.Shared.Stats)
local Describe = require(RS.AbilityData.Describe)
local Ability = require(RS.AbilityData.Ability)

local Screen = { title = "BAG", song = "menu" }
local TABS = { "GEAR", "MATERIALS", "CONSUMABLES", "SPECIAL" }
local KINDS = { MATERIALS = { material = true, evolution = true }, CONSUMABLES = { consumable = true }, SPECIAL = { treasure = true, key = true } } :: { [string]: { [string]: boolean } }
local SORTS = { "Rarity", "Level", "Newest" }
local view = { tab = "GEAR", slot = "All", sort = "Rarity" }

function Screen.build(ctx: any, params: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.frame(root, { 0, 0, 0, 0 }, Theme.night)
	if params.uid then
		view.tab = "GEAR"
		view.slot = "All"
	end
	local selected: string? = params.uid
	local selling = false
	local picked: { [string]: boolean } = {}
	local sideW = 300
	local body = UI.frame(root, { 10, 48, W - sideW - 28, -8 })
	local side = UI.panel(root, { -10, 48, sideW, -8 }, { soft = true })
	local detail = UI.frame(side, { 14, 12, -12, -12 })
	local dw = sideW - 26
	local draw: () -> ()

	-- gear ------------------------------------------------------------------------
	local function gearDetail()
		UI.clear(detail)
		if selling then
			local n, coins, best = 0, 0, 0
			for uid in picked do
				local item = State.p.items[uid]
				if item then
					n += 1
					coins += Items.sellValue(item)
					best = math.max(best, Rarity.index(item.r))
				end
			end
			UI.text(detail, "SELL GEAR", { 0, 0, 0, 14 }, { font = "title", size = 11, color = Theme.gold })
			UI.text(detail, "Tap items, or pick every spare up to a rarity. Worn, locked and upgraded gear is never picked for you.", { 0, 22, 0, 54 }, { wrap = true, valign = "t", size = 15, color = Theme.muted })
			Cards.chips(detail, 0, 82, dw, { "Common", "Uncommon", "Rare", "Epic" }, function()
				return false
			end, function(name)
				local limit = Rarity.index(name)
				picked = {}
				for uid, item in State.p.items do
					if Rarity.index(item.r) <= limit and not item.lk and item.lv == 0 and not State.wearer(uid) and State.count(picked) < 200 then
						picked[uid] = true
					end
				end
				draw()
			end, function(name)
				return Rarity.get(name).color
			end)
			UI.text(detail, n .. (n == 1 and " item" or " items") .. " chosen", { 0, 156, 0, 18 }, { size = 17, font = "bold" })
			Cards.bundle(detail, 0, 180, { coins = coins })
			UI.button(detail, { 0, -46, 0, 38 }, { text = "SELL", kind = "danger", disabled = n == 0, onClick = function()
				if best < 4 and n < 10 or UI.confirm({ title = "SELL GEAR?", text = "Sell " .. n .. " items for " .. UI.short(coins) .. " coins?" .. (best >= 4 and " The best of them is " .. Rarity.order[best] .. "." or ""), yes = "SELL", danger = true }) then
					local uids = {}
					for uid in picked do
						table.insert(uids, uid)
					end
					local ok, r = State.request("item.sell", { uids = uids })
					if ok then
						picked = {}
						selected = nil
						Cards.toastReward(r.reward)
						if ctx.alive() then
							draw()
						end
					end
				end
			end })
			UI.button(detail, { 0, -0.01, 0, 38 }, { text = "CANCEL", kind = "quiet", sound = "back", onClick = function()
				selling, picked = false, {}
				draw()
			end })
			return
		end
		local uid = selected
		local item = uid and State.p.items[uid]
		if not uid or not item then
			UI.text(detail, "Tap an item to see what it does.", { 0, 40, 0, 40 }, { wrap = true, align = "c", size = 16, color = Theme.muted })
			UI.button(detail, { 0, -0.01, 0, 38 }, { text = "SELL SEVERAL", kind = "quiet", onClick = function()
				selling = true
				draw()
			end })
			return
		end
		local def = Items.get(item.id)
		local who = State.wearer(uid)
		local scroll = UI.scroll(detail, { 0, 0, 0, -132 }, { auto = false })
		local tag = UI.frame(scroll, { 0, 0, dw - 14, 22 }, who and Theme.onTeam or Theme.slot)
		if who then
			local c = State.p.chars[who]
			local face = Sprite.label(tag, { ZIndex = 2 })
			UI.at(face, { 1, -2, 26, 26 })
			Sprite.character(face, State.def(who).look, c.v, c.ev)
		end
		UI.text(tag, who and "EQUIPPED: " .. State.def(who).name or "NOT EQUIPPED", { who and 30 or 8, 0, -4, 0 }, { size = 14, font = "bold", stroke = 1.5, trunc = true, color = who and Theme.text or Theme.muted })
		local h = 28 + Cards.itemText(scroll, 0, 28, dw - 14, item)
		scroll.CanvasSize = UDim2.fromOffset(0, h)
		if item.lv < Config.MAX_ITEM_LEVEL then
			local cost = { coins = Config.itemUpgradeCost(item.lv, Rarity.index(item.r)) }
			local up = UI.button(detail, { 0, -84, 0, 42 }, { text = "", name = "Upgrade", kind = "primary", sound = "upgrade", disabled = not State.canPay(cost), why = "Not enough coins.", tip = function()
				local nextItem = table.clone(item)
				nextItem.lv += 1
				local a, b = Items.stats(item), Items.stats(nextItem)
				local lines = { "<b>Level " .. nextItem.lv .. "</b>" }
				for _, stat in Stats.order do
					if a[stat] and b[stat] ~= a[stat] then
						table.insert(lines, Stats.info[stat].name .. " " .. a[stat] .. " > " .. b[stat])
					end
				end
				return table.concat(lines, "\n")
			end, onClick = function()
				State.request("item.upgrade", { uid = uid })
			end })
			local ink = State.canPay(cost) and Theme.ink or Theme.muted
			UI.text(up.body, "UPGRADE TO +" .. item.lv + 1, { 12, 0, 160, 0 }, { font = "title", size = 9, color = ink })
			local label = UI.short(cost.coins)
			UI.icon(up.body, "coin", 0xF2BE2E, { -(#label * 9 + 14), "c", 20, 20 })
			UI.text(up.body, label, { -10, 0, 80, 0 }, { size = 17, font = "bold", align = "r", color = ink })
		else
			UI.text(detail, "FULLY UPGRADED", { 0, -84, 0, 42 }, { font = "title", size = 10, align = "c", color = Theme.gold })
		end
		if who then
			UI.button(detail, { dw - 104, -42, 104, 36 }, { text = "TAKE OFF", size = 9, kind = "danger", sound = "equip", onClick = function()
				local _, slot = State.wearer(uid)
				if State.request("char.equip", { uid = who, item = "", slot = slot }) then
					UI.toast(State.def(who).name .. " took it off.", "info")
				end
			end })
		end
		UI.button(detail, { 0, -42, who and dw - 108 or dw, 36 }, { text = who and "GIVE TO ANOTHER" or "EQUIP ON A HERO", size = who and 8 or 10, kind = "good", onClick = function()
			Roster.pick({ title = "WHO WEARS IT?", only = function(other, _, d)
				return other ~= who and Items.canEquip(item.id, d.role)
			end, sub = function(other)
				local c = State.p.chars[other]
				local eq = table.clone(c.eq)
				eq[Items.slotFor(eq, State.p.items, item.id) :: string] = uid
				local d = Stats.power(State.statsOf(other, eq)) - State.powerOf(other)
				return "PWR " .. (d >= 0 and "+" or "") .. d
			end, empty = "None of your heroes can use this." }, function(other)
				if State.request("char.equip", { uid = other, item = uid }) then
					UI.toast(State.def(other).name .. " equipped " .. def.name .. ".", "good", "check", 0x74DB74)
				end
			end)
		end })
		local third = (dw - 8) / 3
		UI.button(detail, { 0, -0.01, third, 36 }, { text = item.lk and "UNLOCK" or "LOCK", size = 9, kind = "quiet", onClick = function()
			State.request("item.lock", { uid = uid })
		end })
		local value = Items.sellValue(item)
		UI.button(detail, { third + 4, -0.01, third, 36 }, { text = "SELL", size = 9, kind = "danger", tip = "Sells for " .. UI.short(value) .. " coins.", disabled = item.lk == true or who ~= nil, why = item.lk and "Unlock it first." or "Take it off first.", onClick = function()
			if Rarity.index(item.r) < 3 and item.lv == 0 or UI.confirm({ title = "SELL THIS?", text = "Sell " .. def.name .. " for " .. UI.short(value) .. " coins?", yes = "SELL", danger = true }) then
				local ok, r = State.request("item.sell", { uids = { uid } })
				if ok then
					selected = nil
					Cards.toastReward(r.reward)
				end
			end
		end })
		UI.button(detail, { 2 * (third + 4), -0.01, third, 36 }, { text = "SEVERAL", size = 9, kind = "quiet", tip = "Sell several at once.", onClick = function()
			selling = true
			draw()
		end })
	end

	local function gear()
		local slots = { "All" }
		for _, s in Items.slots do
			table.insert(slots, s)
		end
		local x = 0
		for _, s in slots do
			UI.button(body, { x, 0, 42, 34 }, { icon = s == "All" and "bag" or Cards.slotIcon[s], iconSize = 24, kind = view.slot == s and "primary" or "quiet", name = "Slot" .. s, tip = s == "All" and "All gear" or s, onClick = function()
				view.slot = s
				draw()
			end })
			x += 46
		end
		UI.button(body, { x + 6, 0, 134, 34 }, { text = "Sort: " .. view.sort, font = "bold", size = 15, kind = "quiet", onClick = function()
			view.sort = SORTS[(table.find(SORTS, view.sort) or 1) % #SORTS + 1]
			draw()
		end })
		if W >= 900 then
			UI.text(body, State.count(State.p.items) .. "/" .. State.itemCapacity(), { -4, 0, 80, 34 }, { size = 15, align = "r", color = Theme.muted })
		end
		local list = {}
		for uid, item in State.p.items do
			if view.slot == "All" or Items.get(item.id).slot == view.slot then
				table.insert(list, uid)
			end
		end
		local function key(uid: string): number
			local item = State.p.items[uid]
			if view.sort == "Rarity" then
				return Rarity.index(item.r) * 100 + Items.get(item.id).tier * 5 + item.lv
			elseif view.sort == "Level" then
				return item.lv * 100 + Rarity.index(item.r)
			end
			return tonumber(uid:match("%d+")) or 0
		end
		table.sort(list, function(a, b)
			local x1, y1 = key(a), key(b)
			if x1 ~= y1 then
				return x1 > y1
			end
			return a < b
		end)
		local scroll = UI.scroll(body, { 0, 42, 0, 0 })
		if #list == 0 then
			UI.text(body, "Nothing here yet. Dungeons drop gear, and the Craft screen makes it.", { 30, 100, -30, 50 }, { wrap = true, align = "c", size = 17, color = Theme.muted })
		end
		local set: any
		local function show(keep: boolean?)
			local items = {}
			for i, uid in list do
				items[i] = { uid = uid, selected = selling and picked[uid] or not selling and uid == selected }
			end
			set(items, keep)
		end
		set = UI.vgrid(scroll, { w = 62, h = 62, gap = 6, make = function(parent)
			return Cards.item(parent, function(d)
				if selling then
					if State.p.items[d.uid].lk then
						UI.toast("Locked: unlock it first.", "bad")
					elseif State.wearer(d.uid) then
						UI.toast("Someone is wearing that.", "bad")
					else
						picked[d.uid] = not picked[d.uid] or nil
					end
				else
					selected = d.uid
				end
				show(true)
				gearDetail()
			end)
		end })
		show()
		gearDetail()
		return scroll
	end

	-- everything else --------------------------------------------------------------
	local selectedMat: string? = nil
	local function matDetail()
		UI.clear(detail)
		local m = selectedMat and Materials.get(selectedMat)
		local have = selectedMat and State.has(selectedMat) or 0
		if not m or have == 0 then
			UI.text(detail, "Tap something to read about it.", { 0, 40, 0, 40 }, { wrap = true, align = "c", size = 16, color = Theme.muted })
			return
		end
		local _, _, _, tip = Cards.info(m.id)
		UI.icon(detail, m.icon, m.color, { "c", 0, 80, 80 })
		UI.text(detail, m.name, { 0, 86, 0, 20 }, { size = 19, font = "bold", align = "c", color = Rarity.get(m.rarity).color })
		UI.text(detail, "You have " .. UI.short(have), { 0, 108, 0, 18 }, { size = 16, align = "c" })
		UI.text(detail, tip, { 0, 134, 0, 74 }, { size = 16, wrap = true, valign = "t", align = "c", color = Theme.muted })
		if m.use and m.use.xp then
			UI.text(detail, "Use it on a hero's Grow page.", { 0, 210, 0, 40 }, { size = 15, wrap = true, align = "c", valign = "t", color = Theme.info })
			UI.button(detail, { 0, -46, 0, 38 }, { text = "CHOOSE A HERO", kind = "good", onClick = function()
				Roster.pick({ title = "WHO STUDIES?", sort = "Power", only = function(_, c)
					return c.lv < Config.LEVEL_CAPS[c.ev + 1]
				end, sub = function(uid)
					return "Level " .. State.p.chars[uid].lv
				end }, function(uid)
					App.go("Inspect", { uid = uid, tab = "GROW" })
				end)
			end })
		elseif m.use and m.use.run then
			UI.text(detail, "One dungeon run: " .. Describe.hooks(Ability.parseHooks(m.use.run)), { 0, 210, 0, 40 }, { size = 15, wrap = true, align = "c", valign = "t", color = Theme.info })
			UI.button(detail, { 0, -46, 0, 38 }, { text = "TO THE DUNGEONS", kind = "good", onClick = function()
				App.go("Dungeons")
			end })
		end
		if m.sell and m.sell > 0 then
			local function sell(n: number)
				if m.kind ~= "treasure" and not UI.confirm({ title = "SELL " .. m.name:upper() .. "?", text = "Sell " .. UI.short(n) .. " for " .. UI.short(n * m.sell) .. " coins? Crafting and evolution may need them later.", yes = "SELL", danger = true }) then
					return
				end
				local ok, r = State.request("mat.sell", { id = m.id, n = n })
				if ok then
					Cards.toastReward(r.reward)
				end
			end
			UI.button(detail, { 0, -0.01, dw / 2 - 3, 38 }, { text = "SELL 1", size = 9, kind = "quiet", tip = "Worth " .. m.sell .. " coins each.", onClick = function()
				sell(1)
			end })
			UI.button(detail, { dw / 2 + 3, -0.01, dw / 2 - 3, 38 }, { text = "SELL ALL", size = 9, kind = "quiet", onClick = function()
				sell(State.has(m.id))
			end })
		end
	end

	local function mats()
		local scroll = UI.scroll(body, { 0, 0, 0, 0 }, { auto = false })
		local ids = {}
		for _, id in Materials.order do
			if KINDS[view.tab][Materials.get(id).kind] and State.has(id) > 0 then
				table.insert(ids, id)
			end
		end
		table.sort(ids, function(a, b)
			local x, y = Rarity.index(Materials.get(a).rarity), Rarity.index(Materials.get(b).rarity)
			if x ~= y then
				return x > y
			end
			return a < b
		end)
		local cw = 156
		local per = math.max(math.floor((W - sideW - 40) / (cw + 6)), 1)
		for i, id in ids do
			local m = Materials.get(id)
			local b = UI.button(scroll, { (i - 1) % per * (cw + 6), math.floor((i - 1) / per) * 60, cw, 54 }, { text = "", kind = selectedMat == id and "plain" or "quiet", name = id, onClick = function()
				selectedMat = id
				draw()
			end })
			UI.icon(b.body, m.icon, m.color, { 7, "c", 38, 38 })
			UI.text(b.body, m.name, { 50, 6, -4, 30 }, { size = 14, font = "bold", wrap = true, valign = "t", color = Rarity.get(m.rarity).color })
			UI.text(b.body, UI.short(State.has(id)), { 50, -5, -8, 16 }, { size = 16, font = "bold", align = "r" })
		end
		scroll.CanvasSize = UDim2.fromOffset(0, math.ceil(#ids / per) * 60)
		if #ids == 0 then
			local text = { MATERIALS = "Dungeons drop crafting and evolution materials.", CONSUMABLES = "Tomes and potions come from quests, crafting and the shop.", SPECIAL = "Treasures and keys turn up in treasure rooms and achievements." } :: { [string]: string }
			UI.text(body, text[view.tab], { 30, 90, -30, 50 }, { wrap = true, align = "c", size = 17, color = Theme.muted })
		end
		matDetail()
		return scroll
	end

	function draw()
		local old = body:FindFirstChildOfClass("ScrollingFrame")
		local at = old and old.CanvasPosition or Vector2.zero
		UI.clear(body)
		local scroll = view.tab == "GEAR" and gear() or mats()
		scroll.CanvasPosition = at
	end
	UI.tabs(root, { 10, 8, -10, 34 }, TABS, view.tab, function(name)
		view.tab = name
		selling, picked = false, {}
		draw()
		local s = body:FindFirstChildOfClass("ScrollingFrame")
		if s then
			s.CanvasPosition = Vector2.zero
		end
	end)
	draw()
	ctx.listen(function(changed)
		if changed.items or changed.mats or changed.chars then
			draw()
		elseif changed.coins and view.tab == "GEAR" then
			gearDetail()
		end
	end)
end

return Screen
