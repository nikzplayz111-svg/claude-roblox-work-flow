--!strict
-- Crafting: gear, relics, evolution materials and supplies.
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
local Recipes = require(RS.ItemData.Recipes)
local Rarity = require(RS.Shared.Rarity)
local Smithing = require(RS.Shared.Smithing)

local Screen = { title = "CRAFT", song = "menu" }
local view = { tab = Recipes.tabs[1], id = nil :: string? }

local function costOf(r: any): { [string]: number }
	local cost = table.clone(r.mats)
	cost.coins = r.coins
	cost.essence = r.essence
	return cost
end

local function isOpen(r: any): boolean
	return not r.unlock or (State.p.cleared[r.unlock] or 0) >= 1
end

-- Also used by the shop when it hands over gear.
function Screen.showItem(got: any, title: string)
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
		local scroll = UI.scroll(body, { 98, 0, 0, -46 }, { auto = false })
		scroll.CanvasSize = UDim2.fromOffset(0, Cards.itemText(scroll, 0, 0, 276, item))
		UI.button(body, { 0, -0.01, 180, 38 }, { text = "VIEW IN BAG", kind = "quiet", onClick = function()
			close()
			App.go("Bag", { uid = got.uid })
		end })
		UI.button(body, { -0.01, -0.01, 150, 38 }, { text = "OK", kind = "primary", onClick = close })
	end)
end

function Screen.build(ctx: any, params: any)
	if params.got then
		-- a piece finished without you
		local got = params.got
		params.got = nil
		task.delay(0.5, function()
			if ctx.alive() then
				Screen.showItem(got, "FINISHED PLAINLY")
			end
		end)
	end
	local root, W = ctx.root, ctx.W
	UI.frame(root, { 0, 0, 0, 0 }, Theme.night)
	local listW = math.floor((W - 28) * 0.46)
	local list = UI.scroll(root, { 10, 50, listW, -8 }, { auto = false })
	local panel = UI.panel(root, { listW + 18, 50, -10, -8 }, { soft = true })
	local detail = UI.frame(panel, { 16, 14, -14, -14 })
	local dw = W - listW - 28 - 30
	local draw: (boolean?) -> ()

	local function drawDetail()
		UI.clear(detail)
		local r = view.id and Recipes.byId[view.id]
		if not r then
			return
		end
		local open = isOpen(r)
		local cost = costOf(r)
		local tile = UI.panel(detail, { 0, 0, 72, 72 }, { color = Theme.slot, notch = 3 })
		UI.icon(tile, r.icon, r.color, { "c", "c", 56, 56 })
		UI.text(detail, r.name, { 84, 2, -4, 40 }, { size = 19, font = "bold", wrap = true, valign = "t", color = Theme.gold })
		UI.text(detail, r.desc, { 84, 44, -4, 36 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		if r.out.relic then
			UI.text(detail, Items.describe({ id = r.out.relic, r = "Legendary", lv = 0 }), { 0, 84, -4, 52 }, { size = 15, wrap = true, valign = "t", color = Theme.info })
		end
		local top = r.out.relic and 140 or 90
		UI.text(detail, "NEEDS", { 0, top, 100, 12 }, { font = "title", size = 9, color = Theme.gold })
		local needs = UI.scroll(detail, { 0, top + 18, 0, r.out.mat == nil and open and -86 or -50 }, { auto = false })
		local y = 0
		for _, key in Cards.sortedKeys(cost) do
			local icon, color, name, tip = Cards.info(key)
			local have, need = State.has(key), cost[key]
			local row = UI.frame(needs, { 0, y, -4, 26 }, Theme.raised)
			UI.icon(row, icon, color, { 4, 1, 24, 24 })
			UI.text(row, name, { 36, 0, 180, 0 }, { size = 15 })
			UI.text(row, UI.short(have) .. " / " .. UI.short(need), { -8, 0, 150, 0 }, { size = 16, font = "bold", align = "r", color = have >= need and Theme.good or Theme.bad })
			UI.tip(row, "<b>" .. name .. "</b>\n" .. tip)
			y += 29
		end
		needs.CanvasSize = UDim2.fromOffset(0, y)
		local forge = r.out.mat == nil
		if forge and open then
			-- what your hands decide
			local lo, hi = Items.quality(0), Items.quality(100)
			UI.text(detail, "Your smithing sets the strength: " .. math.floor(lo * 100 + 0.5) .. "% to " .. math.floor(hi * 100 + 0.5) .. "%. Quick craft always gives " .. math.floor(Items.quality(Smithing.QUICK) * 100 + 0.5) .. "%.", { 0, -48, -4, 34 }, { size = 14, wrap = true, valign = "c", color = Theme.info })
			UI.button(detail, { dw - 122, -0.01, 118, 44 }, { text = "QUICK CRAFT", name = "QuickCraft", size = 8, kind = "quiet", disabled = not State.canPay(cost), why = "You are missing something.", onClick = function()
				local ok, got = State.request("craft", { id = r.id })
				if ok then
					Screen.showItem(got.item, "CRAFTED!")
				end
			end })
		end
		UI.button(detail, { 0, -0.01, forge and open and dw - 128 or dw - 4, 44 }, { text = open and (forge and "FORGE IT" or "CRAFT") or "CLEAR " .. Dungeons.get(r.unlock).name:upper(), name = "CraftIt", size = open and 13 or 9, kind = "primary", sound = "upgrade", disabled = not open or not State.canPay(cost), why = open and "You are missing something. Hover or hold a line to see where it is found." or "Clear that dungeon first.", onClick = function()
			if forge then
				App.screen("Forge").start(r.id)
				return
			end
			local ok, got = State.request("craft", { id = r.id })
			if ok then
				Cards.toastReward(got.reward)
			end
		end })
	end

	function draw(keep: boolean?)
		local at = list.CanvasPosition
		UI.clear(list)
		local rows = {}
		for _, r in Recipes.list do
			if r.tab == view.tab then
				table.insert(rows, r)
			end
		end
		-- craftable first, then unlocked, then the rest
		local rank = {}
		for i, r in rows do
			rank[r] = (isOpen(r) and (State.canPay(costOf(r)) and 0 or 1) or 2) * 1000 + i
		end
		table.sort(rows, function(a, b)
			return rank[a] < rank[b]
		end)
		local current = view.id and Recipes.byId[view.id]
		if not current or current.tab ~= view.tab then
			view.id = rows[1] and rows[1].id
		end
		for i, r in rows do
			local open = isOpen(r)
			local on = view.id == r.id
			local ready = open and State.canPay(costOf(r))
			local b = UI.button(list, { 0, (i - 1) * 48, listW - 14, 43 }, { text = "", name = r.id, kind = on and "primary" or "quiet", onClick = function()
				view.id = r.id
				draw(true)
			end })
			UI.icon(b.body, open and r.icon or "lock", open and r.color or 0x6E6A80, { 7, "c", 30, 30 })
			UI.text(b.body, r.name, { 44, 0, -76, 0 }, { size = 15, font = "bold", wrap = true, color = on and Theme.ink or open and Theme.text or Theme.muted })
			if ready then
				UI.text(b.body, "READY", { -10, 0, 64, 0 }, { font = "title", size = 8, align = "r", color = on and Theme.ink or Theme.good })
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, #rows * 48)
		list.CanvasPosition = keep and at or Vector2.zero
		drawDetail()
	end

	local names = {}
	for i, t in Recipes.tabs do
		names[i] = t:upper()
	end
	UI.tabs(root, { 10, 8, -10, 34 }, names, view.tab:upper(), function(name)
		view.tab = Recipes.tabs[table.find(names, name) :: number]
		draw()
	end)
	draw()
	ctx.listen(function(changed)
		if changed.mats or changed.coins or changed.essence then
			draw(true)
		end
	end)
end

return Screen
