--!strict
-- Trading: choose someone, put things on the table, agree twice.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Cards = require(Client.Cards)
local Roster = require(Client.Roster)
local Social = require(Client.Social)
local Characters = require(RS.CharacterData.Characters)
local Items = require(RS.ItemData.Items)
local Level = require(RS.Shared.PlayerLevel)
local Rarest = require(RS.Shared.Rarest)
local Rarity = require(RS.Shared.Rarity)

local Screen = { title = "TRADE", song = "menu" }
local MAX = 8

local function describeHero(c: any): string
	local def = Characters.get(c.id)
	return "<b>" .. def.name .. "</b>\n" .. def.rarity .. (c.v ~= "Normal" and ", " .. c.v .. " finish" or "") .. "\n" .. def.category .. ", " .. def.role
		.. "\nLevel " .. c.lv .. ", stage " .. c.ev + 1 .. ", " .. c.st .. " stars\n1 in " .. UI.short(Rarest.score(c.id, c.v))
end

local function describeItem(item: any): string
	local def = Items.get(item.id)
	return "<b>" .. def.name .. "</b>\n" .. item.r .. " " .. def.slot .. ((item.lv or 0) > 0 and " +" .. item.lv or "") .. (item.q and "\nCraft " .. item.q .. "/100" or "") .. (item.b and "\nQuenched in " .. Items.bath[item.b].name:lower() or "") .. "\n" .. Items.describe(item)
end

-- Pick several items at once.
local function pickItems(chosen: { string }, onDone: ({ string }) -> ())
	local on: { [string]: boolean } = {}
	for _, uid in chosen do
		on[uid] = true
	end
	UI.modal({ title = "ITEMS TO TRADE", w = 720, h = 440 }, function(body, close)
		local list = {}
		for uid, item in State.p.items do
			if not item.lk and not State.wearer(uid) then
				table.insert(list, uid)
			end
		end
		table.sort(list, function(a, b)
			local x, y = State.p.items[a], State.p.items[b]
			local rx, ry = Rarity.index(x.r), Rarity.index(y.r)
			if rx ~= ry then
				return rx > ry
			end
			return a < b
		end)
		if #list == 0 then
			UI.text(body, "Nothing to trade. Worn and locked items stay with you.", { 20, 40, -20, 60 }, { align = "c", wrap = true, size = 17, color = Theme.muted })
		end
		local scroll = UI.scroll(body, { 0, 0, 0, -92 })
		local info = UI.text(body, "", { 0, -46, 0, 40 }, { size = 15, wrap = true, valign = "t", color = Theme.info })
		local refresh: () -> ()
		local grid = UI.vgrid(scroll, { w = 62, h = 62, gap = 6, make = function(parent)
			return Cards.item(parent, function(d)
				if on[d.uid] then
					on[d.uid] = nil
				elseif State.count(on) >= MAX then
					UI.toast("Up to " .. MAX .. " items per trade.", "bad")
					return
				else
					on[d.uid] = true
				end
				local item = State.p.items[d.uid]
				info.Text = Items.get(item.id).name .. " (" .. item.r .. "): " .. Items.describe(item)
				refresh()
			end)
		end })
		function refresh()
			local cells = {}
			for i, uid in list do
				cells[i] = { uid = uid, selected = on[uid] }
			end
			-- chosen ones first would jump around under the finger, so they only light up
			grid(cells, true)
		end
		refresh()
		UI.button(body, { -0.01, -0.01, 170, 38 }, { text = "DONE", name = "ItemsDone", kind = "primary", onClick = function()
			local out = {}
			for uid in on do
				table.insert(out, uid)
			end
			close()
			onDone(out)
		end })
	end)
end

local function pickCoins(now: number, onDone: (number) -> ())
	UI.modal({ title = "COINS TO TRADE", w = 380, h = 200 }, function(body, close)
		UI.text(body, "You have " .. UI.short(State.p.coins) .. ".", { 0, 0, 0, 18 }, { size = 16, color = Theme.muted })
		local field = UI.panel(body, { 0, 26, 0, 40 }, { color = Theme.slot, notch = 2, flat = true })
		local box = UI.new("TextBox", field, { At = { 10, 0, -10, 0 }, BackgroundTransparency = 1, Text = now > 0 and tostring(now) or "", PlaceholderText = "0", PlaceholderColor3 = Theme.muted, TextColor3 = Theme.text, FontFace = Theme.bold, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false })
		box:GetPropertyChangedSignal("Text"):Connect(function()
			local clean = box.Text:gsub("%D", ""):sub(1, 12)
			if clean ~= box.Text then
				box.Text = clean
			end
		end)
		UI.button(body, { -0.01, -0.01, 170, 38 }, { text = "DONE", name = "CoinsDone", kind = "primary", onClick = function()
			local n = math.min(tonumber(box.Text) or 0, State.p.coins)
			close()
			onDone(n)
		end })
	end)
end

function Screen.build(ctx: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	local people: { any }? = nil
	local draw: () -> ()
	local shown = 0

	-- choosing a partner ---------------------------------------------------------------
	local function drawLobby()
		local level, into, need = Level.of(State.p.pxp)
		local box = UI.panel(root, { 10, 10, -10, -10 }, { soft = true })
		if level < Level.TRADE then
			UI.icon(box, "lock", 0xF2BE2E, { "c", H * 0.14, 72, 72 })
			UI.text(box, "TRADING OPENS AT LEVEL " .. Level.TRADE, { 0, H * 0.14 + 84, 0, 20 }, { font = "title", size = 14, align = "c", color = Theme.gold })
			UI.text(box, "You are level " .. level .. ". Keep playing: you get there in about " .. Level.minutesToTrade(State.p.pxp) .. " minutes. Time counts, and so does every room you clear.", { "c", H * 0.14 + 110, 600, 48 }, { size = 17, align = "c", wrap = true, valign = "t" })
			UI.bar(box, { "c", H * 0.14 + 164, 320, 24 }, Theme.gold, into / need, { text = "Level " .. level .. "   " .. into .. "/" .. need, size = 15 })
			return
		end
		if State.policy and not State.policy.trade then
			UI.text(box, "Roblox does not allow trading for your account.", { 20, H * 0.36, -20, 24 }, { size = 17, align = "c", color = Theme.muted })
			return
		end
		UI.text(box, "PLAYERS HERE", { 16, 14, 300, 14 }, { font = "title", size = 11, color = Theme.gold })
		UI.text(box, "Trade heroes, items and coins. You can change your mind until both of you confirm.", { 16, 32, -16, 18 }, { size = 15, color = Theme.muted, trunc = true })
		if not people or #people == 0 then
			UI.text(box, people and "Nobody else is here right now." or "Loading...", { 20, H * 0.36, -20, 24 }, { size = 17, align = "c", color = Theme.muted })
			return
		end
		local scroll = UI.scroll(box, { 14, 58, -8, -10 }, { list = 6 })
		for i, o in people do
			local line = UI.panel(scroll, { 0, 0, W - 50, 50 }, { color = Theme.raised, notch = 2, flat = true, order = i })
			UI.new("ImageLabel", line, { At = { 6, "c", 38, 38 }, BackgroundColor3 = Theme.slot, Image = o.id > 0 and "rbxthumb://type=AvatarHeadShot&id=" .. o.id .. "&w=60&h=60" or "" })
			Cards.name(line, o.name, { 54, 0, 260, 0 }, { size = 18, font = "bold", trunc = true }, o.iron)
			UI.text(line, "Level " .. o.level, { 330, 0, 100, 0 }, { size = 16, color = Theme.muted })
			local low = o.level < Level.TRADE or o.iron == true
			UI.button(line, { -6, "c", 130, 38 }, { text = o.busy and "BUSY" or "ASK", name = "Ask", kind = "good", disabled = o.busy or low, why = o.iron and o.name .. " is an ironman and cannot trade." or low and o.name .. " is not level " .. Level.TRADE .. " yet." or o.name .. " is busy right now.", onClick = function()
				if State.request("trade.ask", { id = o.id }) then
					UI.toast("Asked " .. o.name .. " to trade.", "info")
				end
			end })
		end
	end

	-- the table --------------------------------------------------------------------------
	local function send(chars: { string }, items: { string }, coins: number)
		State.request("trade.offer", { chars = chars, items = items, coins = coins })
	end

	local function drawTable(t: any)
		local half = (W - 28) / 2
		local ph = H - 76
		local mineChars, mineItems = {}, {}
		for _, c in t.mine.chars do
			table.insert(mineChars, c.uid)
		end
		for _, i in t.mine.items do
			table.insert(mineItems, i.uid)
		end
		local function side(x: number, title: string, offer: any, ready: boolean, sure: boolean, own: boolean)
			local box = UI.panel(root, { x, 8, half, ph }, { soft = true, edge = ready and Theme.good or Theme.trim })
			UI.text(box, title, { 16, 13, half - 150, 14 }, { font = "title", size = 11, color = Theme.gold, trunc = true })
			UI.text(box, sure and "CONFIRMED" or ready and "READY" or "Choosing...", { -16, 11, 120, 18 }, { size = 15, font = "bold", align = "r", color = ready and Theme.good or Theme.muted })
			local top = 36
			if own then
				local bw = (half - 40) / 3
				local locked = t.busy
				UI.button(box, { 14, top, bw, 34 }, { text = "HEROES", name = "AddHero", size = 9, icon = "team", iconColor = 0x4FA4F7, disabled = locked, onClick = function()
					if #mineChars >= MAX then
						UI.toast("Up to " .. MAX .. " heroes per trade.", "bad")
						return
					end
					Roster.pick({ title = "OFFER A HERO", empty = "Nobody to offer. Heroes on a team, locked heroes and favorites stay with you.", only = function(uid)
						return State.protected(uid) == nil and not table.find(mineChars, uid)
					end }, function(uid)
						table.insert(mineChars, uid)
						send(mineChars, mineItems, t.mine.coins)
					end)
				end })
				UI.button(box, { 14 + bw + 6, top, bw, 34 }, { text = "ITEMS", name = "AddItem", size = 9, icon = "bag", iconColor = 0xC98F55, disabled = locked, onClick = function()
					pickItems(mineItems, function(list)
						send(mineChars, list, t.mine.coins)
					end)
				end })
				UI.button(box, { 14 + 2 * (bw + 6), top, bw, 34 }, { text = "COINS", name = "AddCoins", size = 9, icon = "coin", iconColor = 0xF2BE2E, disabled = locked, onClick = function()
					pickCoins(t.mine.coins, function(n)
						send(mineChars, mineItems, n)
					end)
				end })
			end
			top += 42
			UI.icon(box, "coin", 0xF2BE2E, { 14, top - (own and 0 or 40), 24, 24 })
			UI.text(box, UI.short(offer.coins), { 42, top - (own and 0 or 40), 160, 24 }, { size = 19, font = "bold" })
			local from = own and top + 28 or top - 12
			local scroll = UI.scroll(box, { 14, from, -8, -10 }, { auto = false })
			local wide = half - 36
			local per = math.max(math.floor((wide + 6) / (Cards.W + 6)), 1)
			for i, c in offer.chars do
				local card = Cards.character(scroll, function()
					if own and not t.busy then
						table.remove(mineChars, i)
						send(mineChars, mineItems, t.mine.coins)
					end
				end)
				card.gui.Position = UDim2.fromOffset((i - 1) % per * (Cards.W + 6), math.floor((i - 1) / per) * (Cards.H + 6))
				card.set({ id = c.id, v = c.v, sub = "Lv" .. c.lv .. (c.st > 0 and " " .. c.st .. (c.st == 1 and " star" or " stars") or "") })
				UI.tip(card.gui:FindFirstChild("Hit"), describeHero(c) .. (own and "\nTap to take it back." or ""))
			end
			local y = math.ceil(#offer.chars / per) * (Cards.H + 6)
			local perItem = math.max(math.floor((wide + 6) / 68), 1)
			for i, item in offer.items do
				local cell = Cards.item(scroll, function()
					if own and not t.busy then
						table.remove(mineItems, i)
						send(mineChars, mineItems, t.mine.coins)
					end
				end)
				cell.gui.Position = UDim2.fromOffset((i - 1) % perItem * 68, y + math.floor((i - 1) / perItem) * 68)
				cell.set({ item = item })
				UI.tip(cell.gui:FindFirstChild("Hit"), describeItem(item) .. (own and "\nTap to take it back." or ""))
			end
			scroll.CanvasSize = UDim2.fromOffset(0, y + math.ceil(#offer.items / perItem) * 68)
		end
		side(10, "YOU GIVE", t.mine, t.ready, t.sure, true)
		side(half + 18, t.foe:upper() .. " GIVES", t.theirs, t.foeReady, t.foeSure, false)

		UI.button(root, { 10, -10, 130, 46 }, { text = "CANCEL", name = "CancelTrade", kind = "danger", sound = "back", disabled = t.busy, onClick = function()
			State.request("trade.cancel")
		end })
		local note = t.busy and "Saving the trade..." or t.both and "Look at both sides once more, then confirm. This cannot be undone." or t.ready and "Waiting for " .. t.foe .. "." or "Press READY when you like the deal. Any change starts it over."
		UI.text(root, note, { 152, -10, W - 152 - 220, 46 }, { size = 16, wrap = true, align = "c", color = t.both and Theme.gold or Theme.muted })
		if t.both and not t.sure then
			local confirm = UI.button(root, { -10, -10, 200, 46 }, { text = "CONFIRM", name = "ConfirmTrade", kind = "good", disabled = true, why = "Take a second to look it over.", onClick = function()
				State.request("trade.confirm", { version = t.version })
			end })
			local mine = shown
			task.spawn(function()
				while ctx.alive() and shown == mine do
					local left = math.ceil(t.openAt - os.clock() + 0.15)
					if left <= 0 then
						confirm.set({ text = "CONFIRM", disabled = t.busy })
						return
					end
					confirm.set({ text = "WAIT " .. left })
					task.wait(0.1)
				end
			end)
		else
			UI.button(root, { -10, -10, 200, 46 }, { text = t.sure and "CONFIRMED" or t.ready and "NOT READY" or "READY", name = "ReadyTrade", kind = t.ready and "quiet" or "primary", disabled = t.busy or t.sure, onClick = function()
				State.request("trade.ready", { on = not t.ready, version = t.version })
			end })
		end
	end

	-- what came in -------------------------------------------------------------------------
	local function drawResult(got: any)
		UI.text(root, "TRADE COMPLETE", { 0, 18, 0, 24 }, { font = "title", size = 18, align = "c", color = Theme.gold, stroke = 3 })
		local scroll = UI.scroll(root, { 20, 56, -14, -70 }, { auto = false })
		local x, y = 0, 0
		for _, uid in got.chars do
			if State.p.chars[uid] then
				local card = Cards.character(scroll, function() end)
				card.gui.Position = UDim2.fromOffset(x, y)
				card.set({ uid = uid })
				x += Cards.W + 8
				if x + Cards.W > W - 40 then
					x, y = 0, y + Cards.H + 8
				end
			end
		end
		for _, uid in got.items do
			if State.p.items[uid] then
				local cell = Cards.item(scroll, function() end)
				cell.gui.Position = UDim2.fromOffset(x, y)
				cell.set({ uid = uid })
				x += 70
				if x + 62 > W - 40 then
					x, y = 0, y + Cards.H + 8
				end
			end
		end
		scroll.CanvasSize = UDim2.fromOffset(0, y + Cards.H + 8)
		if got.coins > 0 then
			Cards.bundle(root, 24, H - 48, { coins = got.coins })
		elseif #got.chars + #got.items == 0 then
			UI.text(root, "You gave this one away. Kind of you!", { 0, H * 0.4, 0, 22 }, { size = 18, align = "c" })
		end
		UI.button(root, { "c", -12, 200, 44 }, { text = "DONE", name = "TradeDone", kind = "good", onClick = function()
			Social.result = nil
			draw()
		end })
	end

	function draw()
		shown += 1
		UI.clear(root)
		UI.hideTip()
		UI.frame(root, { 0, 0, 0, 0 }, Theme.night)
		if Social.trade then
			drawTable(Social.trade)
		elseif Social.result then
			drawResult(Social.result)
		else
			drawLobby()
		end
	end
	draw()
	local version = -1
	ctx.track(Social.listen(function()
		if ctx.alive() then
			-- a picker opened for an older offer would undo the newer one
			if not Social.trade or Social.trade.version ~= version and Social.trade.busy then
				UI.closeModals()
			end
			version = Social.trade and Social.trade.version or -1
			draw()
		end
	end))
	ctx.listen(function(changed)
		if changed.pxp and not Social.trade and not Social.result then
			draw()
		end
	end)
	ctx.track(function()
		if not Social.trade then
			Social.result = nil
		end
	end)
	task.spawn(function()
		while ctx.alive() do
			if not Social.trade and not Social.result then
				local ok, r = State.request("trade.open", nil, true)
				if ok and ctx.alive() and not Social.trade and not Social.result then
					local before = people
					people = r.players
					if game:GetService("HttpService"):JSONEncode(before or {}) ~= game:GetService("HttpService"):JSONEncode(r.players) or not before then
						draw()
					end
				end
			end
			task.wait(3)
		end
	end)
end

return Screen
