--!strict
-- Trades for earned currencies, today's gear shelf, and optional game passes.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Cards = require(Client.Cards)
local Config = require(RS.Shared.Config)
local Items = require(RS.ItemData.Items)
local Rarity = require(RS.Shared.Rarity)
local ShopData = require(RS.ItemData.Shop)

local Screen = { title = "SHOP", song = "menu" }
local view = { tab = "TODAY" }

function Screen.build(ctx: any)
	local root, W = ctx.root, ctx.W
	UI.frame(root, { 0, 0, 0, 0 }, Theme.night)
	local tabs = { "TODAY", "TOKENS", "GEMS", "COINS" }
	for _, pass in Config.PASSES do
		if pass.id > 0 and not table.find(tabs, "PASSES") then
			table.insert(tabs, "PASSES")
		end
	end
	local body = UI.frame(root, { 10, 50, -10, -8 })
	local bw = W - 20

	-- A price button that sits at the bottom of a tile.
	local function price(box: Instance, w: number, cost: { [string]: number }, name: string, disabled: boolean, why: string, onClick: () -> ())
		local ok = State.canPay(cost)
		local b = UI.button(box, { 8, -9, w - 16, 36 }, { text = "", name = name, kind = "primary", disabled = disabled or not ok, why = disabled and why or "You cannot afford that yet.", onClick = onClick })
		if disabled then
			UI.text(b.body, "SOLD", { 0, 0, 0, 0 }, { font = "title", size = 10, align = "c", color = Theme.muted })
			return
		end
		local key, n = next(cost)
		local icon, color = Cards.info(key :: string)
		local label = UI.short(n :: number)
		local tw = 26 + #label * 9
		UI.icon(b.body, icon, color, { (w - 16 - tw) / 2, "c", 22, 22 })
		UI.text(b.body, label, { (w - 16 - tw) / 2 + 26, 0, 100, 0 }, { size = 18, font = "bold", color = ok and Theme.ink or Theme.bad })
	end

	local function offers(tab: string)
		local scroll = UI.scroll(body, { 0, 0, 0, 0 }, { auto = false })
		local per = math.max(math.floor((bw - 10) / 170), 1)
		local cw = math.floor((bw - 12) / per)
		local i = 0
		for _, o in ShopData.list do
			if o.tab:upper() == tab then
				local box = UI.panel(scroll, { i % per * cw, math.floor(i / per) * 146, cw - 7, 140 }, {})
				UI.icon(box, o.icon, o.color, { "c", 10, 48, 48 })
				local label = UI.text(box, o.name, { 6, 60, -6, 34 }, { size = 15, font = "bold", align = "c", wrap = true })
				local key = next(o.give)
				if key then
					local _, _, name, tip = Cards.info(key)
					UI.tip(label, "<b>" .. name .. "</b>\n" .. tip .. "\nYou have " .. UI.short(State.has(key)) .. ".")
				end
				price(box, cw - 7, o.cost, o.id, false, "", function()
					local ok, r = State.request("shop.buy", { id = o.id })
					if ok then
						Cards.toastReward(r.reward)
					end
				end)
				i += 1
			end
		end
		scroll.CanvasSize = UDim2.fromOffset(0, math.ceil(i / per) * 146)
	end

	local function shelf()
		local day = ShopData.today()
		local bought = State.p.shop.day == day and State.p.shop.bought or {}
		local left = 86400 - os.time() % 86400
		UI.text(body, "Four pieces of gear, new every day. They follow the dungeons you have cleared.", { 4, 0, -160, 20 }, { size = 15, color = Theme.muted })
		UI.text(body, string.format("New in %dh %02dm", math.floor(left / 3600), math.floor(left / 60) % 60), { -4, 0, 150, 20 }, { size = 15, align = "r", color = Theme.gold })
		local cw = math.floor(bw / 4)
		for i, offer in ShopData.shelf(Players.LocalPlayer.UserId, day, State.p.cleared) do
			local r = Rarity.get(offer.item.r)
			local box = UI.panel(body, { (i - 1) * cw, 26, cw - 7, 0 }, { edge = r.color, color = r.dark:Lerp(Theme.panel, 0.7) })
			local cell = Cards.item(box)
			UI.at(cell.gui, { "c", 12, 62, 62 })
			cell.set({ item = offer.item })
			local scroll = UI.scroll(box, { 12, 82, -8, -54 }, { auto = false })
			scroll.CanvasSize = UDim2.fromOffset(0, Cards.itemText(scroll, 0, 0, cw - 40, offer.item))
			price(box, cw - 7, { coins = offer.price }, "Shelf" .. i, bought[tostring(i)] == true, "Sold out until tomorrow.", function()
				local ok, got = State.request("shop.shelf", { i = i })
				if ok then
					App.screen("Craft").showItem(got.item, "YOURS NOW")
				end
			end)
		end
	end

	local function passes()
		UI.text(body, "Optional extras. Every hero, item and dungeon can be earned by playing.", { 4, 0, 0, 20 }, { size = 15, color = Theme.muted })
		local i = 0
		for _, pass in Config.PASSES do
			if pass.id > 0 then
				local box = UI.panel(body, { 0, 28 + i * 70, 0, 64 }, {})
				UI.text(box, pass.name, { 16, 10, -170, 18 }, { font = "title", size = 11, color = Theme.gold })
				UI.text(box, pass.desc, { 16, 32, -170, 20 }, { size = 16 })
				local owned = State.passes[pass.key]
				UI.button(box, { -12, 13, 140, 38 }, { text = owned and "OWNED" or "SEE PRICE", size = 9, kind = "primary", disabled = owned, onClick = function()
					State.request("pass.buy", { key = pass.key })
				end })
				i += 1
			end
		end
	end

	local function draw()
		local old = body:FindFirstChildOfClass("ScrollingFrame")
		local at = old and old.CanvasPosition
		UI.clear(body)
		if view.tab == "TODAY" then
			shelf()
		elseif view.tab == "PASSES" then
			passes()
		else
			offers(view.tab)
			if at then
				(body:FindFirstChildOfClass("ScrollingFrame") :: ScrollingFrame).CanvasPosition = at
			end
		end
	end
	UI.tabs(root, { 10, 8, -10, 34 }, tabs, view.tab, function(name)
		view.tab = name
		UI.clear(body)
		draw()
	end)
	draw()
	ctx.listen(function(changed)
		if changed.coins or changed.gems or changed.tokens or changed.shop or changed.passes then
			draw()
		end
	end)
end

return Screen
