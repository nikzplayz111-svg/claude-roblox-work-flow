--!strict
-- Trades for earned currencies, today's gear shelf, and what is sold for Robux.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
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

-- What Roblox asks from this player today; it can differ per country. Asked once.
local prices: { [number]: number } = {}
local asked: { [number]: boolean } = {}
local function livePrice(id: number, kind: Enum.InfoType, show: (string) -> ())
	local function put(n: number?)
		show(utf8.char(0xE002) .. " " .. (n and UI.short(n) or "..."))
	end
	put(prices[id])
	if asked[id] then
		return
	end
	asked[id] = true
	task.spawn(function()
		local ok, info = pcall(function()
			return (MarketplaceService :: any):GetProductInfoAsync(id, kind)
		end)
		if ok and info.PriceInRobux then
			prices[id] = info.PriceInRobux
			put(info.PriceInRobux)
		else
			asked[id] = nil
			show("SEE PRICE")
		end
	end)
end

function Screen.build(ctx: any, params: any)
	local root, W = ctx.root, ctx.W
	UI.wall(root)
	local tabs = { "TODAY", "SWAP", "TOKENS", "GOODS" }
	for _, list in { Config.PASSES, Config.PRODUCTS } do
		for _, one in list do
			if one.id > 0 and not table.find(tabs, "ROBUX") then
				table.insert(tabs, "ROBUX")
			end
		end
	end
	view.tab = params.tab or view.tab
	params.tab = nil
	if not table.find(tabs, view.tab) then
		view.tab = "TODAY"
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
		local swap = tab == "SWAP" -- a row to get gems, a row to get coins
		local per = swap and 3 or math.max(math.floor((bw - 10) / 170), 1)
		local cw = math.floor((bw - 12) / per)
		local top = swap and 26 or 0
		local th = 140
		if swap then -- both rows fit on a phone: lower tiles, with the name beside the icon
			th = math.clamp(math.floor((ctx.H - 58 - top) / 2) - 6, 90, 140)
		end
		local low = th < 140
		if swap then
			UI.text(scroll, "Swap coins for gems, or gems for coins. Swapping back always gives you less.", { 4, 0, bw - 20, 20 }, { size = 15, trunc = true, color = Theme.muted })
		end
		local i = 0
		for _, o in ShopData.list do
			if o.tab:upper() == tab then
				local box = UI.panel(scroll, { i % per * cw, top + math.floor(i / per) * (th + 6), cw - 7, th }, {})
				UI.icon(box, o.icon, o.color, low and { 14, math.floor((th - 45 - 40) / 2) + 2, 40, 40 } or { "c", 10, 48, 48 })
				local label = UI.text(box, o.name, low and { 62, 2, -6, th - 47 } or { 6, 60, -6, 34 }, { size = low and 18 or 15, font = "bold", align = low and "l" or "c", wrap = true })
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
		scroll.CanvasSize = UDim2.fromOffset(0, top + math.ceil(i / per) * (th + 6))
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

	local function robux()
		local scroll = UI.scroll(body, { 0, 0, 0, 0 }, { auto = false })
		local w = bw - 12
		local y = 0
		local function heading(title: string, note: string)
			UI.text(scroll, title, { 4, y + 2, 190, 14 }, { font = "title", size = 10, color = Theme.gold })
			UI.text(scroll, note, { 194, y, w - 200, 18 }, { size = 15, color = Theme.muted, trunc = true })
			y += 24
		end

		local packs = {}
		for _, product in Config.PRODUCTS do
			if product.id > 0 then
				table.insert(packs, product)
			end
		end
		if #packs > 0 and State.policy and not State.policy.sell then
			heading("GEMS AND COINS", "Not sold where you live. You earn them by playing.")
			y += 6
		elseif #packs > 0 then
			heading("GEMS AND COINS", "Optional. Everything in the game can be earned by playing.")
			local cw = math.floor(w / #packs)
			for i, product in packs do
				local key, n = next(product.give)
				local icon, color, name = Cards.info(key)
				local box = UI.panel(scroll, { (i - 1) * cw, y, cw - 6, 128 }, { color = Theme.raised, edge = Theme.hex(color), notch = 2 })
				UI.icon(box, icon, color, { "c", 10, 44, 44 })
				UI.text(box, string.format("%d", n):reverse():gsub("(%d%d%d)(%d)", "%1,%2"):reverse(), { 0, 56, 0, 18 }, { size = 19, font = "bold", align = "c" })
				UI.text(box, name:lower(), { 0, 73, 0, 14 }, { size = 14, align = "c", color = Theme.muted })
				local b = UI.button(box, { 7, -8, cw - 20, 32 }, { text = "...", name = product.key, kind = "primary", font = "bold", size = 17, onClick = function()
					State.request("robux.buy", { key = product.key })
				end })
				livePrice(product.id, Enum.InfoType.Product, function(text)
					if box.Parent then
						b.set({ text = text })
					end
				end)
			end
			y += 138
		end

		heading("GAME PASSES", "Buy once, keep for good. They work in every profile that is not an ironman.")
		local per = w >= 700 and 3 or 2
		local cw = math.floor(w / per)
		local i = 0
		for _, pass in Config.PASSES do
			if pass.id > 0 then
				local box = UI.panel(scroll, { i % per * cw, y + i // per * 118, cw - 6, 112 }, {})
				UI.icon(box, pass.icon, pass.color, { 10, 10, 40, 40 })
				UI.text(box, pass.name, { 58, 11, -8, 14 }, { font = "title", size = 10, color = Theme.gold, trunc = true })
				UI.text(box, pass.desc, { 58, 27, -8, 36 }, { size = 15, wrap = true, valign = "t" })
				local owned = State.passes[pass.key]
				local b = UI.button(box, { 10, -9, cw - 26, 34 }, { text = owned and "OWNED" or "...", name = "Pass" .. pass.key, font = "bold", size = 17, kind = owned and "quiet" or "primary", disabled = owned, why = "You have this one.", onClick = function()
					State.request("pass.buy", { key = pass.key })
				end })
				if not owned then
					livePrice(pass.id, Enum.InfoType.GamePass, function(text)
						if box.Parent then
							b.set({ text = text })
						end
					end)
				end
				i += 1
			end
		end
		scroll.CanvasSize = UDim2.fromOffset(0, y + math.ceil(i / per) * 118)
	end

	local function draw()
		local old = body:FindFirstChildOfClass("ScrollingFrame")
		local at = old and old.CanvasPosition
		UI.clear(body)
		if view.tab == "TODAY" then
			shelf()
		elseif view.tab == "ROBUX" then
			robux()
			if at then
				(body:FindFirstChildOfClass("ScrollingFrame") :: ScrollingFrame).CanvasPosition = at
			end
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
