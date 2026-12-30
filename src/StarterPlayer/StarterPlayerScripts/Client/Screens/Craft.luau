--!strict
--[[
	Crafting, inside the smithy (Client.Smithy). Left: what kind of thing. Middle: the recipe book, about 22,000 recipes, to search and
	filter; READY has everything you can make right now. Right: the recipe itself, what it needs and what comes out. IMPROVE is the workbench for
	gear you already have. The rules and prices are in Shared.Crafting, the recipes in ItemData.Recipes.
	A recipe always makes the same item; good work at the forge only makes its stats higher.
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sfx = require(Client.Sfx)
local Cards = require(Client.Cards)
local Sprite = require(Client.Sprite)
local Smithy = require(Client.Smithy)
local RecipeTree = require(Client.RecipeTree)
local Dungeons = require(RS.DungeonData.Dungeons)
local Items = require(RS.ItemData.Items)
local Drops = require(RS.ItemData.Drops)
local Materials = require(RS.ItemData.Materials)
local ItemText = require(RS.ItemData.ItemText)
local Recipes = require(RS.ItemData.Recipes)
local Brews = require(RS.ItemData.Brews)
local Specials = require(RS.ItemData.Specials)
local Crafting = require(RS.Shared.Crafting)
local Fit = require(RS.Shared.Fit)
local Rarity = require(RS.Shared.Rarity)
local Characters = require(RS.CharacterData.Characters)
local Stats = require(RS.Shared.Stats)
local Ability = require(RS.AbilityData.Ability)
local Describe = require(RS.AbilityData.Describe)

local Screen = { title = "CRAFT", song = "menu" }

-- { tab, words on the button, icon, colour }
local TABS = {
	{ "Ready", "Ready", "check", 0x74DB74 }, { "Pins", "Pinned", "star", 0xF2BE2E }, { "Weapon", "Weapons", "sword", 0xCBD7E6 }, { "Helmet", "Helmets", "helm", 0x8FB4E0 }, { "Armor", "Armor", "plate", 0x9AA7C8 },
	{ "Boots", "Boots", "boots", 0xC98F55 }, { "Charm", "Charms", "ring", 0xF2BE2E }, { "Special", "Special", "katana", 0xA878F0 }, { "Relic", "Relics", "heart", 0xE0506A }, { "Wonder", "Wonders", "sun", 0xF2A73B },
	{ "Potion", "Potions", "potion", 0xE86AD0 },
	{ "Food", "Food", "meat", 0xE08A3A }, { "Part", "Parts", "ingot", 0xCBD7E6 }, { "Book", "Books", "book", 0x4FA4F7 }, { "Joke", "Jokes", "duck", 0xF7D94C },
} :: { { any } }
local SORTS = { "Ready first", "Easiest first", "Rarest first" }
local view = { tab = "Weapon", place = nil :: any, rarity = nil :: string?, effect = nil :: string?, text = "", ready = false, kind = nil :: string?, sort = 1, id = nil :: string?, n = 1, item = nil :: string?, filter = "All", trail = {} :: { string } }

local function smith(): number
	return (Crafting.level(State.p.smith))
end

-- Finished pieces a recipe may use up. Counted again only when the bag or the heroes change.
local spareList: { [string]: { any } }? = nil
local function spares(): { [string]: { any } }
	spareList = spareList or Crafting.spares(State.p)
	return spareList :: any
end
-- Everything there to make it n times?
local function payable(r: any, level: number, n: number?): boolean
	if r.pieces and not select(2, Crafting.pieces(r, spares())) then
		return false
	end
	return State.canPay(Crafting.cost(r, level, n))
end

-- Short enough for a tile: 950, 1.2K, 54K, 1.3M
local function tiny(n: number): string
	if n >= 1e6 then
		return (string.format("%.1fM", math.floor(n / 1e5) / 10):gsub("%.0M", "M"))
	elseif n >= 1e4 then
		return math.floor(n / 1000) .. "K"
	elseif n >= 1000 then
		return (string.format("%.1fK", math.floor(n / 100) / 10):gsub("%.0K", "K"))
	end
	return tostring(math.floor(n))
end

local function capital(text: string): string
	return text:sub(1, 1):upper() .. text:sub(2)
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
			if got.first then
				UI.text(body, "First time: double XP", { 0, 126, 88, 34 }, { size = 14, font = "bold", align = "c", wrap = true, valign = "t", color = Theme.gold })
			end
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

-- What no smith can make, and how to get it instead.
local function showFound()
	local rows: { any } = {}
	for _, slot in Items.slots do
		for _, key in Items.powersBySlot[slot] do
			if Recipes.FOUND.powers[key] then
				local r = slot == "Charm" and "Legendary" or "Epic"
				table.insert(rows, { icon = Cards.slotIcon[slot], color = 0xC08CFF, name = capital(Items.powers[key][1]), note = "On " .. ({ Weapon = "weapons", Helmet = "helmets", Armor = "armor", Boots = "boots", Charm = "charms" } :: any)[slot],
					text = Items.describe({ id = Items.basesBySlot[slot][1] .. ".mossbound." .. key, r = r }) })
			end
		end
	end
	for _, v in Specials.versions do
		if Recipes.FOUND.versions[v.key] then
			table.insert(rows, { icon = "katana", color = Rarity.get(v.rarity).color, name = v.name, nameColor = Rarity.get(v.rarity).color, note = "Special pieces", text = Describe.hooks(Ability.parseHooks(v.effect)) })
		end
	end
	table.insert(rows, { icon = "heart", color = 0xE0506A, name = "Boss relics", note = "Found first", text = "Each boss drops its own. Once you have one, your smith can make it better." })
	table.insert(rows, { icon = "crown", color = 0xF4F4F4, name = "One of a kind", note = "8 in each place", text = "Every dungeon and raid has 8 of its own. Look at SEE ALL LOOT." })
	UI.modal({ title = "FOUND ONLY", w = 560, h = 460, edge = Theme.info }, function(body)
		UI.text(body, "No smith can make these. Dungeons and raids drop them.", { 0, 0, -30, 20 }, { size = 15, color = Theme.muted })
		local scroll = UI.scroll(body, { 0, 28, 0, 0 }, { auto = false })
		for i, row in rows do
			local f = UI.frame(scroll, { 0, (i - 1) * 58, -14, 54 }, Theme.slot)
			UI.icon(f, row.icon, row.color, { 9, "c", 36, 36 })
			UI.text(f, row.name, { 56, 4, -150, 18 }, { size = 16, font = "bold", color = row.nameColor or Theme.text, trunc = true })
			UI.text(f, row.note, { -10, 4, 140, 18 }, { size = 14, align = "r", color = Theme.info })
			UI.text(f, row.text, { 56, 22, -10, 30 }, { size = 14, wrap = true, valign = "t", color = Theme.muted }).LineHeight = 0.95
		end
		scroll.CanvasSize = UDim2.fromOffset(0, #rows * 58)
	end)
end

-- Everything a smith learns, and what comes next.
local function showSmith()
	local level, into, need = Crafting.level(State.p.smith)
	UI.modal({ title = "SMITH LEVEL " .. level, w = 580, h = 440, edge = Theme.gold }, function(body)
		local top = level >= Crafting.MAX_LEVEL
		UI.bar(body, { 0, 0, 0, 22 }, Theme.gold, top and 1 or into / need, { text = top and "Master smith" or into .. " / " .. need .. " XP to level " .. level + 1, size = 15 })
		UI.text(body, "Rarer things give more XP. Forging by hand gives twice as much as quick craft, and the first time you make something counts double. Each level also makes everything 2% cheaper in coins" .. (level > 1 and " (now " .. (level - 1) * 2 .. "%)." or "."), { 0, 28, 0, 52 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		UI.button(body, { 0, -0.01, 0, 34 }, { text = "WHAT CAN ONLY BE FOUND?", name = "FoundOnly", size = 9, kind = "quiet", onClick = showFound })
		local scroll = UI.scroll(body, { 0, 86, 0, -40 }, { auto = false })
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

--[[ A list to pick one thing from. rows: { key, icon, color, name, nameColor, text, note }.
	Yields nothing; onPick gets the key. ]]
local function choose(title: string, hint: string, rows: { any }, current: any, onPick: (any) -> ())
	UI.modal({ title = title, w = 560, h = 460 }, function(body, close)
		UI.text(body, hint, { 0, 0, -30, 34 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		local scroll = UI.scroll(body, { 0, hint == "" and 0 or 38, 0, 0 }, { auto = false })
		local y = 0
		for _, row in rows do
			local on = row.key == current
			local h = row.text and 55 or 40
			local b = UI.button(scroll, { 0, y, -14, h }, { text = "", name = "Pick" .. tostring(row.key or "Any"), kind = on and "primary" or "quiet", onClick = function()
				close()
				onPick(row.key)
			end })
			local s = row.text and 36 or 28
			UI.icon(b.body, row.icon, row.color, { 9, "c", s, s })
			UI.text(b.body, row.name, row.text and { 56, 5, -110, 18 } or { 48, 0, -150, 0 }, { size = 17, font = "bold", color = on and Theme.ink or row.nameColor or Theme.text, trunc = true })
			if row.text then
				UI.text(b.body, row.text, { 56, 23, -10, 28 }, { size = 14, wrap = true, valign = "t", color = on and Theme.ink or Theme.muted }).LineHeight = 0.95
			end
			if row.note then
				UI.text(b.body, row.note, { -10, row.text and 5 or 0, 150, row.text and 18 or 0 }, { size = 14, align = "r", color = on and Theme.ink or Theme.info })
			end
			y += h + 5
		end
		scroll.CanvasSize = UDim2.fromOffset(0, y)
	end)
end

--[[ What has to be made first for a recipe, as steps { recipe, n } in the right order, when
	everything can come from what is in the bag right now. Nil when something has to be found. ]]
local function plan(r: any, n: number, level: number): { any }?
	local stock: { [string]: number } = {}
	local spent: { [string]: number } = {}
	local steps: { any } = {}
	local all: (any, number, number) -> boolean
	local function take(key: string, amount: number, depth: number): boolean
		local have = stock[key] or State.has(key)
		if have >= amount then
			stock[key] = have - amount
			return true
		end
		local maker = Recipes.maker(key)
		if not maker or depth > 12 or Crafting.why(State.p, maker, level) then
			return false
		end
		local times = math.ceil((amount - have) / maker.out.n)
		stock[key] = have + times * maker.out.n - amount
		if not all(maker, times, depth + 1) then
			return false
		end
		table.insert(steps, { r = maker, n = times })
		return true
	end
	local function takePiece(want: any, times: number, depth: number): boolean
		local used = spent[want.id] or 0
		local have = math.max(Crafting.countPiece(spares(), want) - used, 0)
		local short = want.n * times - have
		spent[want.id] = used + math.min(have, want.n * times)
		if short <= 0 then
			return true
		end
		local maker = Recipes.get(want.rid)
		if not maker or depth > 12 or Crafting.why(State.p, maker, level) or not all(maker, short, depth + 1) then
			return false
		end
		table.insert(steps, { r = maker, n = short })
		return true
	end
	function all(of: any, times: number, depth: number): boolean
		for _, want in of.pieces or {} do
			if not takePiece(want, times, depth) then
				return false
			end
		end
		for key, amount in Crafting.cost(of, level, times) do
			if not take(key, amount, depth) then
				return false
			end
		end
		return true
	end
	return all(r, n, 1) and steps or nil
end

-- Which places a search word may mean, and what an effect says, in small letters.
local placeLow: { [string]: string } = {}
for _, d in Dungeons.list do
	placeLow[d.id] = d.name:lower()
end
local effectLow: { [string]: string } = {}
for _, from in { ItemText.power, ItemText.version } do
	for key, text in from do
		effectLow[key] = text:lower()
	end
end
local function brewLow(id: string): string
	local brew = Materials.brew[id]
	return brew and brew.a and (ItemText.potion[brew.a.key] .. " " .. (brew.b and ItemText.potion[brew.b.key] or "")):lower() or brew and brew.dish and ItemText.dish[brew.dish.key]:lower() or ""
end
-- Every find, part and special piece with this in its name.
local function namesWith(text: string): { [string]: boolean }
	local keys = {}
	for id, m in Materials.byId do
		if m.name:lower():find(text, 1, true) then
			keys[id] = true
		end
	end
	for _, tab in { "Special", "Wonder", "Joke" } do
		for _, e in Recipes.book(tab) do
			if e.name:lower():find(text, 1, true) then
				keys[e.id] = true
			end
		end
	end
	return keys
end

--[[ What goes into a recipe, as a list to draw: finished pieces first, then coins and finds.
	{ key or item, icon, color, name, have, need, enough, maker } ]]
local function needs(r: any, level: number, n: number?): { any }
	local list = {}
	for _, want in r.pieces or {} do
		local def = Items.get(want.id)
		local have = Crafting.countPiece(spares(), want)
		table.insert(list, { item = want.id, rarity = want.r, most = want.most, icon = def.icon, color = def.color, name = def.name, have = have, need = want.n, enough = have >= want.n, maker = Recipes.get(want.rid) })
	end
	local cost = Crafting.cost(r, level, n)
	for _, key in Cards.sortedKeys(cost) do
		local icon, color, name = Cards.info(key)
		local have = State.has(key)
		table.insert(list, { key = key, icon = icon, color = color, name = name, have = have, need = cost[key], enough = have >= cost[key], maker = Recipes.maker(key) })
	end
	return list
end

-- What a potion or meal does, one line for each effect.
local function useLines(m: any): { string }
	return m.use and m.use.run and Describe.plain(Ability.parseHooks(m.use.run), "Every hero") or {}
end

-- the paper the recipes are written on
local INK = Theme.hex(0x2B1C12)
local PAPER, PAPER_ON, PAPER_SHUT = Theme.hex(0xD9C296), Theme.hex(0xF9EBC4), Theme.hex(0x927F60)
-- A rarity colour that can be read on paper.
local function inked(r: any): Color3
	return r.dark:Lerp(INK, r.i == 7 and 0.5 or 0.25)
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
		view.tab, view.item, view.filter = "Improve", params.uid, "All"
		params.uid = nil
	elseif params.id and Recipes.get(params.id) then
		view.id, view.tab, view.text, view.trail = params.id, Recipes.get(params.id).tab, "", {}
		view.place, view.rarity, view.effect, view.ready = "all", nil, nil, false
		params.id = nil
	end
	spareList = nil
	local root, W, H = ctx.root, ctx.W, ctx.H
	Smithy.wall(root)
	local small = H < 390 -- a phone
	local RAIL = small and 96 or 118
	local left = RAIL + 20 -- where the rest starts
	local pw = W - left - 10
	local head = UI.frame(root, { left, 8, pw - 166, 34 })
	local page = UI.frame(root, { left, 48, -10, -8 })
	local ph = H - 56
	local drawTab: () -> ()
	local drawBook: (keep: boolean?) -> ()
	local drawDetail: () -> ()
	local refreshCards: () -> () = function() end
	local benchAt = Vector2.zero
	-- the drawn smithies are kept, only what lies on the anvil changes
	local scenes: { [string]: any } = {}
	local function scene(key: string, w: number, h: number, mini: boolean?): any
		scenes[key] = scenes[key] or Smithy.scene(w, h, mini)
		return scenes[key]
	end
	local function putAway()
		for _, s in scenes do
			s.gui.Parent = nil
		end
	end
	ctx.track(function()
		for _, s in scenes do
			s.gui:Destroy()
		end
	end)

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

	-- the rail ----------------------------------------------------------------------------
	local rail = UI.frame(root, { 10, 8, RAIL, -8 }, nil, { Name = "Rail" })
	local railButtons: { [string]: any } = {}
	local function paintRail()
		for key, b in railButtons do
			local on = key == view.tab
			b.button.set({ kind = on and "primary" or b.kind })
			if b.label then
				b.label.TextColor3 = on and Theme.ink or Theme.text
			end
		end
	end
	local function pickTab(tab: string)
		if view.tab ~= tab then
			view.tab, view.effect, view.kind, view.id, view.n, view.trail, view.text = tab, nil, nil, nil, 1, {}, ""
		end
		paintRail()
		drawTab()
	end
	-- a wide one above and below, the kinds of things between them in two rows
	local function wide(at: { any }, tab: string, words: string, icon: string, color: any, kind: string)
		local b = UI.button(rail, at, { text = "", name = "Tab" .. tab, kind = kind, onClick = function()
			pickTab(tab)
		end })
		local s = small and 22 or 28
		UI.icon(b.body, icon, color, { small and 8 or 11, "c", s, s })
		railButtons[tab] = { button = b, kind = kind, label = UI.text(b.body, words, { small and 35 or 47, 0, -2, 0 }, { size = small and 14.5 or 17, font = "bold" }) }
	end
	local WIDE = small and 34 or 42
	local th = math.floor((H - 16 - 2 * (WIDE + 6)) / math.ceil((#TABS - 1) / 2))
	local tw = math.floor(RAIL / 2)
	for i, t in TABS do
		if t[1] == "Ready" then
			wide({ 0, 0, 0, WIDE }, "Ready", "Ready", t[3], t[4], "good")
		else
			local named = th >= 52
			local col, row = i % 2, math.floor(i / 2) - 1
			local b = UI.button(rail, { col * tw, WIDE + 6 + row * th, tw - 3, th - 5 }, { text = "", name = "Tab" .. t[1], kind = "quiet", tip = not named and t[2] or nil, onClick = function()
				pickTab(t[1])
			end })
			local s = named and 28 or math.min(th - 14, 26)
			UI.icon(b.body, t[3], t[4], { "c", named and math.floor((th - 5 - 45) / 2) + 1 or "c", s, s })
			railButtons[t[1] ] = { button = b, kind = "quiet", label = named and UI.text(b.body, t[2], { 0, -math.floor((th - 5 - 45) / 2) - 2, 0, 14 }, { size = 13, font = "bold", align = "c" }) or nil }
		end
	end
	wide({ 0, -0.01, 0, WIDE }, "Improve", "Improve", "hammer", 0xF2BE2E, "plain")

	-- shows everything with this name, or made from it
	local function lookFor(name: string)
		view.text, view.id, view.trail, view.rarity, view.ready, view.effect = name, nil, {}, nil, false, nil
		if view.tab == "Ready" or view.tab == "Pins" or view.tab == "Improve" then
			view.tab = "Weapon"
		end
		paintRail()
		drawTab()
	end

	-- where a material comes from, with a way to get there
	local function where(key: string)
		local icon, color, name, tip = Cards.info(key)
		local places = table.clone(Drops.where(key) or {})
		for _, d in #places > 0 and {} or Dungeons.list do
			if table.find(d.mats, key) or table.find(d.evo, key) or key == "mark_" .. d.id or key == "nightmare_shard" and (State.p.cleared[d.id] or 0) >= 3 or key == "boss_sigil" and (State.p.cleared[d.id] or 0) >= 1 then
				table.insert(places, d)
				for _, h in d.hidden do
					if h.pay.mats and table.find(d.mats, key) or h.pay.marks and key == "mark_" .. d.id then
						table.insert(places, h)
					end
				end
			end
		end
		-- the hardest one that is open pays best
		if #places > 3 then
			places = { places[#places], places[#places - 1] }
		end
		local th = math.max(Cards.textHeight(tip, 368, 15), 40)
		UI.modal({ title = name:upper(), w = 460, h = 134 + th + #places * 46 }, function(body, close)
			UI.icon(body, icon, color, { 0, 0, 52, 52 })
			local have = State.has(key)
			if Items.relics[key] then
				have = 0
				for _, item in State.p.items do
					have += item.id == key and 1 or 0
				end
			end
			UI.text(body, "You have " .. UI.short(have), { 64, 0, 0, 18 }, { size = 17, font = "bold" })
			UI.text(body, tip, { 64, 20, 0, th }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
			local y = 28 + th
			UI.button(body, { 0, -0.01, 0, 36 }, { text = "WHAT CAN I MAKE FROM IT?", name = "MadeFrom", size = 9, kind = "quiet", onClick = function()
				UI.closeModals()
				lookFor(name)
			end })
			for _, d in places do
				local open = Dungeons.isUnlocked(State.p.cleared, d.id, "Normal")
				UI.button(body, { 0, y, 0, 40 }, { text = "GO TO " .. d.name:upper(), size = 9, kind = "good", disabled = not open, why = "That dungeon is not open yet.", onClick = function()
					close()
					App.go("Dungeons", { id = d.id })
				end })
				y += 46
			end
		end)
	end

	-- how far the recipes of a place are open
	local function placeNote(id: string): string
		local clears = Crafting.clears(State.p, id)
		for _, need in Recipes.CLEARS do
			if clears < need then
				return clears == 0 and "Not cleared yet" or "More at " .. need .. " clears (" .. clears .. ")"
			end
		end
		return "All recipes open"
	end

	-- the book ----------------------------------------------------------------------------
	local setGrid: any = nil
	local list: { any } = {}
	local countText: TextLabel
	local headText: TextLabel
	local empty: TextLabel
	local foundButton: any
	local detailBox: Frame

	local function placeKey(): any
		if view.place == nil then
			-- the furthest place that is cleared
			view.place = "forest"
			for _, d in Dungeons.list do
				if (State.p.cleared[d.id] or 0) >= 1 then
					view.place = d.id
				end
			end
		end
		return view.place
	end
	-- Potions, books, relics and pins are few enough to show from everywhere at once.
	local function hasPlaces(): boolean
		return view.tab ~= "Ready" and view.tab ~= "Pins" and view.tab ~= "Book" and view.tab ~= "Relic" and view.tab ~= "Potion" and view.tab ~= "Wonder" and view.tab ~= "Joke"
	end
	local function hasEffects(): boolean
		return Items.powersBySlot[view.tab] ~= nil or view.tab == "Potion" or view.tab == "Special"
	end

	local kinds: { [string]: number } = {} -- on the READY tab: how many of each kind are ready
	local function gather()
		local source: { any } = {}
		local text = view.text:lower()
		local all = view.tab == "Ready" -- every kind and every place, but only what can be made now
		table.clear(kinds)
		if all or #text >= 2 then
			for _, tab in Recipes.tabs do
				table.move(Recipes.book(tab), 1, #Recipes.book(tab), #source + 1, source)
			end
		elseif view.tab == "Pins" then
			for id in State.p.pins do
				table.insert(source, Recipes.get(id))
			end
		else
			source = Recipes.book(view.tab)
		end
		local words = text:split(" ")
		local place = hasPlaces() and #text < 2 and placeKey() or "all"
		local level = smith()
		local out, rank = {}, {}
		-- a search finds names first, then what is made from a thing with that name, then effects and places
		local keys = #text >= 3 and namesWith(text) or {}
		local anyKey = next(keys) ~= nil
		for _, e in source do
			local ok = (place == "all" or e.unlock == place) and (not view.rarity or e.rarity == view.rarity)
			local far = 0
			if ok and view.effect and #text < 2 then
				local brew = Materials.brew[e.id]
				ok = e.power == view.effect or brew ~= nil and (brew.a and brew.a.key == view.effect or brew.b and brew.b.key == view.effect)
			end
			if ok and #text >= 2 then
				local name = (e.low or e.name:lower()) .. " " .. e.rarity:lower()
				for _, word in words do
					if name:find(word, 1, true) then
						continue
					end
					far = 2
					if not ((e.unlock and placeLow[e.unlock]:find(word, 1, true)) or e.tab:lower():find(word, 1, true) or (e.power and effectLow[e.power] or brewLow(e.id)):find(word, 1, true)) then
						ok = false
						break
					end
				end
				if (not ok or far > 0) and anyKey and Recipes.uses(e, keys) then
					ok, far = true, 1
				end
			end
			if ok then
				local open = Crafting.why(State.p, e, level) == nil
				local ready = open and payable(Recipes.get(e.id), level)
				if ready then
					kinds[e.tab] = (kinds[e.tab] or 0) + 1
				end
				if (ready or not view.ready and not all) and not (all and view.kind and view.kind ~= e.tab) then
					table.insert(out, e)
					local i = Rarity.index(e.rarity)
					rank[e] = far * 1e7 + (all and (view.sort == 2 and 1 or -1) * (i * 100 + (e.place or 0)) or view.sort == 3 and -i * 100 + e.place or (view.sort == 1 and (ready and 0 or open and 1e5 or 2e5) or 0) + (ready and view.sort == 1 and 1000 - i * 100 or i * 100) + (e.place or 0))
				end
			end
		end
		table.sort(out, function(a, b)
			if rank[a] ~= rank[b] then
				return rank[a] < rank[b]
			elseif a.mix and b.mix then
				return a.mix < b.mix
			end
			return a.name < b.name
		end)
		list = out
	end

	local function openRecipe(id: string, from: string?, n: number?)
		if from then
			table.insert(view.trail, from)
		else
			table.clear(view.trail)
		end
		view.id, view.n = id, n or 1
		refreshCards()
		drawDetail()
	end

	-- Notes on old paper: the thing, what it is, and small pictures of what goes in.
	local CARD_H = 80
	local wordsW = math.floor((math.floor(pw * 0.56) - 30) / 2) - 68 -- room for the name
	local function fit(label: TextLabel, text: string, size: number)
		label.Text = text
		label.TextSize = math.clamp(math.floor(wordsW / math.max(#text, 1) * 4) / 2, 11, size) -- a letter is half as wide as high
	end
	local function card(parent: Instance): any
		local gui, paint = UI.panel(parent, { 0, 0, 180, CARD_H }, { notch = 2 })
		local tile, tilePaint = UI.panel(gui, { 8, 9, 46, 46 }, { notch = 2, flat = true })
		local art = UI.icon(tile, "sword", 0xFFFFFF, { "c", "c", 38, 38 })
		local name = UI.text(gui, "", { 61, 8, -5, 17 }, { size = 14.5, font = "bold", color = INK, trunc = true })
		local second = UI.text(gui, "", { 61, 24, -5, 16 }, { size = 14, font = "bold", trunc = true })
		local note = UI.text(gui, "", { 61, 41, -6, 14 }, { size = 13, color = INK, trunc = true })
		local lock = UI.icon(tile, "lock", 0xF2BE2E, { -1, -1, 18, 18 }, { ZIndex = 3 })
		-- a stamp when it can be made, a tick when it was
		local stamp = UI.frame(gui, { -7, -6, 50, 17 }, Theme.hex(0x2F7A3A), { Rotation = -4, ZIndex = 3 })
		local stampText = UI.text(stamp, "READY", { 0, 0, 0, 0 }, { size = 13, font = "bold", align = "c", color = PAPER_ON })
		local made = UI.icon(gui, "check", 0x2F7A3A, { -6, 6, 15, 15 }, { ZIndex = 3 })
		-- the pin it hangs on
		UI.frame(gui, { "c", 6, 9, 3 }, INK, { BackgroundTransparency = 0.6, ZIndex = 3 })
		local pin = UI.frame(gui, { "c", 0, 9, 8 }, Theme.muted, { ZIndex = 4 })
		UI.frame(pin, { 2, 1, 3, 2 }, Theme.text, { BackgroundTransparency = 0.25 })
		local parts = {}
		for i = 1, 7 do
			local x = 9 + (i - 1) * 19
			local pic = UI.icon(gui, "coin", 0xFFFFFF, { x, 58, 15, 15 })
			parts[i] = { pic = pic, line = UI.frame(gui, { x, 74, 15, 2 }, INK) }
		end
		local self: any = { gui = gui }
		local base, edge = PAPER, Theme.ink
		function self.set(e: any)
			self.e = e
			local r, level = Rarity.get(e.rarity), smith()
			local why = Crafting.why(State.p, e, level)
			local list = needs(Recipes.get(e.id), level)
			local on = view.id == e.id
			base, edge = on and PAPER_ON or why and PAPER_SHUT or PAPER, on and Theme.gold or Theme.ink
			paint(base, edge)
			pin.BackgroundColor3 = r.color
			Sprite.icon(art, e.icon, e.color)
			art.ImageTransparency = why and 0.45 or 0
			tilePaint(r.dark:Lerp(Theme.ink, why and 0.7 or 0.4), why and Theme.ink or r.color:Lerp(Theme.ink, 0.25))
			-- the piece on the first line, its effect or its kind on the second
			local first, last = e.first, e.second
			if not last then
				first, last = e.name:match("^(.-) (of .+)$")
			end
			if not last then
				first, last = e.name:match("^(.- and) (.+)$")
			end
			if not last and #e.name > 19 then
				first, last = e.name:sub(1, 20):match("^(.+) "), nil
				last = first and e.name:sub(#first + 2)
			end
			local mat = e.out and e.out.mat
			fit(name, last and first or e.name, 14.5)
			fit(second, last or e.rarity .. " " .. e.tab:lower(), 14)
			second.TextColor3 = inked(r)
			local clears = e.unlock and Crafting.clears(State.p, e.unlock) or 0
			note.Text = why and (clears > 0 and clears < (e.clears or 1) and clears .. "/" .. e.clears .. " clears of " .. Dungeons.get(e.unlock).name or why:gsub("%.$", ""):gsub(" first$", "")) or mat and "You have " .. UI.short(State.has(mat)) or e.rarity .. " " .. (e.tab == "Special" and "" or e.tab:lower())
			lock.Visible, made.Visible = why ~= nil, State.p.made[e.id] ~= nil
			local there = 0
			for _, need in list do
				there += need.enough and 1 or 0
			end
			local ready = not why and there == #list
			stamp.BackgroundTransparency = ready and 0 or 1
			stampText.Text = ready and "READY" or there .. "/" .. #list
			stampText.TextColor3 = ready and PAPER_ON or INK
			for i, part in parts do
				local need = list[i]
				part.pic.Visible, part.line.Visible = need ~= nil, need ~= nil
				if need then
					Sprite.icon(part.pic, need.icon, need.color)
					part.pic.ImageTransparency = need.enough and 0 or 0.4
					part.line.BackgroundColor3 = need.enough and Theme.hex(0x2F7A3A) or Theme.hex(0xB03A2E)
				end
			end
		end
		UI.hit(gui, function()
			if self.e then
				openRecipe(self.e.id)
			end
		end, function(on)
			paint(on and Theme.lighter(base, 0.3) or base, on and Theme.gold or edge)
		end)
		return self
	end

	-- When nothing is there because no smith can make it: say so.
	local function foundWord(): string?
		local text = view.text:lower()
		local name: string? = nil
		if #text >= 3 then
			for key in Recipes.FOUND.powers do
				name = Items.powers[key][1]:lower():find(text, 1, true) and "Gear " .. Items.powers[key][1] or name
			end
			for key in Recipes.FOUND.versions do
				name = (Specials.version[key].name:lower() .. " "):find(text, 1, true) and Specials.version[key].name .. " pieces" or name
			end
			for _, one in Specials.unique do
				name = one.name:lower():find(text, 1, true) and one.name or name
			end
		elseif view.effect and Recipes.FOUND.powers[view.effect] and view.tab ~= "Special" then
			name = "Gear " .. Items.powers[view.effect][1]
		elseif view.effect and Recipes.FOUND.versions[view.effect] and view.tab == "Special" then
			name = Specials.version[view.effect].name .. " pieces"
		end
		return name and name .. ": no smith can make this. Dungeons and raids drop it."
	end

	function drawBook(keep: boolean?)
		gather()
		if not view.id or not keep and not table.find(list, view.id) then
			local found = false
			for _, e in list do
				found = found or e.id == view.id
			end
			if not found and #view.trail == 0 then
				view.id, view.n = list[1] and list[1].id, 1
			end
		end
		local done = 0
		for _, e in list do
			done += State.p.made[e.id] and 1 or 0
		end
		countText.Text = UI.short(#list) .. (view.tab == "Ready" and " things you can make now" or #list == 1 and " recipe" or " recipes") .. (done > 0 and ", " .. UI.short(done) .. " made" or "")
		empty.Visible = #list == 0
		foundButton.gui.Visible = #list == 0 and foundWord() ~= nil
		empty.Text = view.tab == "Ready" and ((view.kind or view.rarity or #view.text >= 2) and "Nothing like that is ready right now." or "Nothing is ready yet. Dungeons drop what you need, the other tabs show what each recipe takes.") or view.tab == "Pins" and #view.text < 2 and "Tap the star on a recipe to keep it here." or foundWord() or view.ready and "Nothing you can make here right now. Pick another place, or turn off ONLY READY." or "No recipe like that."
		-- a search looks through the whole book
		for _, t in TABS do
			if t[1] == view.tab then
				headText.Text = #view.text >= 2 and "FOUND" or t[2]:upper()
			end
		end
		setGrid(list, keep)
		drawDetail()
	end

	-- the recipe --------------------------------------------------------------------------
	local halo: { any }? = nil
	ctx.track(RunService.RenderStepped:Connect(function()
		local h = halo
		if not h or not h.art.Parent or not UI.motion then
			return
		end
		local now = os.clock()
		h.step()
		h.art.Position = UDim2.fromOffset(h.x, math.floor(h.y + math.sin(now * 2) * 2.5 + 0.5))
		for i, m in h.motes do
			local t = (now * (0.22 + i * 0.03) + i * 0.37) % 1
			m.Position = UDim2.fromOffset(h.x + (i * 0.29 % 1) * h.size, h.y + h.size * (1 - t))
			m.BackgroundTransparency = 0.25 + t * 0.75
		end
		-- the metal in the channels glows from the parts towards the anvil
		for i, f in h.flow or {} do
			f.BackgroundColor3 = h.cool:Lerp(h.hot, 0.55 + math.sin(now * 4 - i * 0.7) * 0.45)
		end
	end))
	-- Hangs a thing above the anvil in a drawn smithy. Returns its picture, and where it is.
	local function onAnvil(stage: Frame, s: any, icon: string, color: any, light: Color3, size: number, bits: number, dim: boolean?): (ImageLabel, number, number)
		s.gui.Parent = stage
		local ax, ay = s.x - size / 2, s.y - size - 3
		Smithy.glow(stage, s.x, s.y - math.floor(size / 2), math.floor(size * 0.95), light, 2)
		local art = UI.icon(stage, icon, color, { ax, ay, size, size }, { ZIndex = 4, ImageTransparency = dim and 0.35 or 0 })
		local motes = {}
		for i = 1, bits do
			motes[i] = UI.frame(stage, { ax, ay, 3, 3 }, light, { ZIndex = 3 })
		end
		halo = { art = art, size = size, motes = motes, x = ax, y = ay, step = s.step }
		return art, s.x, s.y - size / 2
	end

	local making = false
	local shownAt: { any } = {} -- the recipe on screen and how far it was scrolled
	function drawDetail()
		local before = detailBox:FindFirstChild("Info", true)
		if before and shownAt[1] == view.id then
			shownAt[2] = (before :: ScrollingFrame).CanvasPosition
		else
			shownAt = { view.id, Vector2.zero }
		end
		putAway()
		UI.clear(detailBox)
		halo = nil
		local r = view.id and Recipes.get(view.id)
		if not r then
			return
		end
		local level = smith()
		local rar = Rarity.get(r.rarity)
		local why = Crafting.why(State.p, r, level)
		local gear = r.out.item ~= nil
		local dw = pw - math.floor(pw * 0.56) - 8
		local list = needs(r, level, view.n)
		local panel = UI.panel(detailBox, { 0, 0, 0, 0 }, { soft = true, edge = Theme.trim })
		local inner = UI.frame(panel, { 12, 10, -12, -12 })
		local iw = dw - 24
		local y = 0

		-- the way back when you came from another recipe
		local from = view.trail[#view.trail]
		if from then
			UI.button(inner, { 0, 0, 0, 26 }, { text = "Back to " .. Recipes.get(from).name, name = "Trail", font = "bold", size = 14, icon = "back", iconSize = 16, kind = "plain", sound = "back", onClick = function()
				view.id, view.n = table.remove(view.trail) :: string, 1
				refreshCards()
				drawDetail()
			end })
			y = 31
		end

		-- the piece itself, above the anvil
		local sh = small and 84 or 128
		local stage = UI.frame(inner, { 0, y, 0, sh }, Theme.slot, { ClipsDescendants = true })
		local size = small and 42 or 50
		local art = onAnvil(stage, small and scene("mini", 96, sh, true) or scene("book", iw, sh), r.icon, r.color, rar.color, size, 3 + rar.i, why ~= nil)
		local kind = gear and Items.get(r.out.item).slot or r.tab == "Part" and "Part" or r.tab == "Book" and (r.id == "rift_key" and "Key" or "Book") or r.tab
		local kindText = r.rarity .. " " .. (r.tab == "Relic" and "relic" or (r.tab == "Wonder" or r.tab == "Joke") and r.tab:lower() .. ", " .. kind:lower() or kind:lower())
		local made = State.p.made[r.id]
		local madeText = made and "Made " .. UI.short(made) .. (made == 1 and " time" or " times") or "First time: double XP"
		if small then
			UI.text(stage, r.name, { 104, 5, -36, 34 }, { size = 14.5, font = "bold", wrap = true, valign = "c", color = rar.color })
			UI.text(stage, kindText, { 104, 43, -6, 16 }, { size = 14.5, font = "bold" })
			UI.text(stage, madeText, { 104, 60, -6, 15 }, { size = 13.5, color = made and Theme.muted or Theme.gold })
			y += sh + 6
		else
			y += sh
			-- a name plate, with a stone for every step of rarity
			local rows = #r.name * 8.7 > iw - 20 and 2 or 1
			local plate = UI.panel(inner, { 0, y, 0, rows * 19 + 28 }, { color = rar.dark:Lerp(Theme.ink, 0.35), edge = rar.color:Lerp(Theme.ink, 0.2), notch = 2, flat = true })
			UI.text(plate, r.name, { 10, 4, -10, rows * 19 }, { size = 17, font = "bold", wrap = true, color = rar.i == 10 and Theme.text or rar.color:Lerp(Theme.text, 0.25) }).LineHeight = 0.95
			UI.text(plate, kindText, { 10, rows * 19 + 6, -100, 16 }, { size = 14.5, trunc = true })
			for i = 1, #Rarity.order do
				UI.frame(plate, { iw - 10 - (11 - i) * 8.5, rows * 19 + 11, 5, 5 }, i <= rar.i and rar.color or Theme.ink, { Rotation = 45 })
			end
			y += rows * 19 + 33
		end
		local pinned = State.p.pins[r.id] == true
		UI.button(stage, { -4, 5, 30, 30 }, { icon = "star", iconColor = pinned and 0xF2BE2E or 0x6E6A80, iconSize = 20, name = "Pin", z = 6, kind = "quiet", tip = pinned and "Pinned. Tap to take it off your list." or "Pin this recipe to find it again under Pinned.", onClick = function()
			if State.request("craft.pin", { id = r.id }) then
				UI.toast(State.p.pins[r.id] and "Pinned." or "Pin removed.", "good", "star", 0xF2BE2E)
				if view.tab == "Pins" then
					drawBook(true)
				else
					drawDetail()
				end
			end
		end })

		-- how many
		local bottom = 44
		local cost1 = Crafting.cost(r, level)
		local most = 1
		if not gear then
			most = Crafting.MAX_BATCH
			for key, n in cost1 do
				if n > 0 then
					most = math.min(most, math.floor(State.has(key) / n))
				end
			end
			view.n = math.clamp(view.n, 1, Crafting.MAX_BATCH)
			bottom = 86
		else
			view.n = 1
		end
		local ready = why == nil and payable(r, level, view.n)

		local info = UI.scroll(inner, { 0, y, 0, -bottom - 4 }, { auto = false })
		info.Name = "Info"
		local iy = 0
		local full = iw - 12 -- next to the scroll bar
		local function head(text: string, right: string?)
			UI.text(info, text, { 0, iy + 4, 170, 14 }, { font = "title", size = 8, color = Theme.gold })
			if right then
				UI.text(info, right, { full - 170, iy + 2, 170, 16 }, { size = 13.5, align = "r", color = made and Theme.muted or Theme.gold })
			end
			iy += 23
		end

		-- What goes in: iron sockets on the workbench. A channel runs from each to the anvil, and glows
		-- when there is enough. Tap one to make it or to see where it drops.
		if RecipeTree.has(r) then
			UI.button(info, { full - 118, iy, 118, 24 }, { text = "Recipe tree", name = "TreeOpen", font = "bold", size = 14, kind = "plain", tip = "Everything this takes, step by step, and what you still have to find.", onClick = function()
				RecipeTree.open(r, level, { where = where, openRecipe = function(id: string)
					openRecipe(id, r.id)
				end })
			end })
			head("WHAT IT TAKES")
			iy += 5
		else
			head("WHAT IT TAKES", not small and madeText or nil)
		end
		local per = #list <= 4 and 4 or 5
		local gap = 6
		local tw = math.floor((full - 14 - (per - 1) * gap) / per)
		local th = small and 48 or 58
		local lane = 11
		local rows = math.ceil(#list / per)
		local bench = UI.panel(info, { 0, iy, full, rows * (th + lane) + 9 }, { color = Theme.hex(0x4E3524), edge = Theme.ink, notch = 2 })
		local HOT, COOL = Theme.hex(0xFFC04A), Theme.hex(0x24160F)
		local flow = {}
		local function channel(x: number, cy: number, w: number, h: number, lit: boolean)
			local f = UI.frame(bench, { x, cy, w, h }, lit and Theme.hex(0xF08A2A) or COOL)
			if lit then
				table.insert(flow, f)
			end
		end
		local mid = 7 + 2 * (tw + gap) - gap / 2 - 2
		for row = 1, rows do
			local top = (row - 1) * (th + lane) + 5
			local last = math.min(#list - (row - 1) * per, per)
			local all = true
			for i = 1, last do
				all = all and list[(row - 1) * per + i].enough
			end
			channel(mid, row == 1 and 0 or top - th - lane + 4, 4, row == 1 and 5 or th + lane - 4, ready)
			local x0, x1 = 7 + tw / 2 - 2, 7 + (last - 1) * (tw + gap) + tw / 2 + 2
			channel(math.min(x0, mid), top, math.max(x1, mid + 4) - math.min(x0, mid), 4, all)
			for i = 1, last do
				channel(7 + (i - 1) * (tw + gap) + tw / 2 - 2, top + 4, 4, lane - 4, list[(row - 1) * per + i].enough)
			end
		end
		if halo then
			(halo :: any).flow, (halo :: any).hot, (halo :: any).cool = flow, HOT, Theme.hex(0xE0601E)
		end
		local tiles: { any } = {}
		for i, need in list do
			local coin = need.key == "coins"
			local tint = need.item and Rarity.get(need.rarity).color or nil
			local tile = UI.panel(bench, { 7 + (i - 1) % per * (tw + gap), 5 + lane + math.floor((i - 1) / per) * (th + lane), tw, th }, { color = need.enough and Theme.hex(0x33231C) or Theme.slot, edge = not need.enough and Theme.bad or tint or Theme.hex(0x74717F), notch = 2, flat = true, name = "Need_" .. (need.key or "piece") })
			local pic = UI.icon(tile, need.icon, need.color, { "c", 4, th - 24, th - 24 }, { ZIndex = 2, ImageTransparency = need.enough and 0 or 0.3 })
			local words = coin and tiny(need.need) or tiny(need.have) .. "/" .. tiny(need.need)
			UI.text(tile, words, { 1, -3, -1, 15 }, { size = #words > 7 and 11.5 or 13.5, font = "bold", align = "c", stroke = 1.5, z = 3, color = need.enough and Theme.good or Theme.bad })
			if need.maker then
				UI.icon(tile, "anvil", 0xF2BE2E, { -3, 3, 15, 15 }, { ZIndex = 3 })
			end
			UI.tip(tile, "<b>" .. need.name .. "</b>\n" .. (need.item and need.rarity .. (need.most and "" or " or better") .. ". You have " .. need.have .. " to spare. Worn, locked and upgraded ones are never used.\n" .. (need.maker and "Tap to see its recipe." or "Nobody can make this one. Tap to see which boss has it.") or "You have " .. UI.short(need.have) .. ", this takes " .. UI.short(need.need) .. "." .. (need.maker and "\nTap to make it." or "\nTap to see where to get it.")))
			UI.hit(tile, function()
				if need.item then
					if need.maker then
						openRecipe(need.maker.id, r.id)
					else
						where(need.item)
					end
				elseif need.maker then
					openRecipe(need.maker.id, r.id, math.clamp(math.ceil((need.need - need.have) / need.maker.out.n), 1, Crafting.MAX_BATCH))
				else
					where(need.key)
				end
			end)
			tiles[i] = pic
		end
		iy += rows * (th + lane) + 14

		-- what comes out
		local quick = Crafting.quick(level)
		local function words(text: string, size: number, color: Color3)
			local h = Cards.textHeight(text, full, size)
			UI.text(info, text, { 0, iy, full, h }, { size = size, wrap = true, valign = "t", color = color })
			iy += h + 5
		end
		if gear then
			local id, rarity = r.out.item, r.out.r
			local def = Items.get(id)
			words(Items.about(id), 15, Theme.text)
			-- would anybody be better off with it?
			local uids, insts = {}, {}
			for _, uid in State.p.teams[State.p.team].slots do
				if State.p.chars[uid] then
					table.insert(uids, uid)
					table.insert(insts, State.p.chars[uid])
				end
			end
			local gain, who = Fit.scorer(insts, State.p.items)({ id = id, r = rarity, q = quick, lv = 0 })
			if gain and gain > 0 then
				words("Better than what " .. Characters.get(State.p.chars[uids[who :: number] ].id).name .. " wears now: +" .. UI.short(gain) .. " power.", 14.5, Theme.good)
			else
				words(gain and "Your team already wears better." or "Nobody on your team can wear this.", 14.5, Theme.muted)
			end
			local lo, hi = Items.stats({ id = id, r = rarity, q = quick }), Items.stats({ id = id, r = rarity, q = 100 })
			head("WHAT YOU GET")
			UI.text(info, "Quick", { full - 118, iy - 21, 56, 16 }, { size = 13.5, align = "r", color = Theme.muted })
			UI.text(info, "Perfect", { full - 60, iy - 21, 60, 16 }, { size = 13.5, align = "r", color = Theme.muted })
			for _, stat in Stats.order do
				if lo[stat] then
					local row = UI.frame(info, { 0, iy, full, 21 }, Theme.slot)
					-- how much of the best result quick work gives
					local part = hi[stat] > 0 and lo[stat] > 0 and math.clamp(lo[stat] / hi[stat], 0, 1) or 0
					UI.frame(row, { 0, -0.01, full, 3 }, Theme.good:Lerp(Theme.ink, 0.45))
					UI.frame(row, { 0, -0.01, math.floor(full * part), 3 }, Theme.info:Lerp(Theme.ink, 0.15))
					UI.text(row, Stats.info[stat].name, { 6, 0, 130, -3 }, { size = 15 })
					UI.text(row, Stats.format(stat, lo[stat]), { -62, 0, 60, -3 }, { size = 15, align = "r" })
					UI.text(row, Stats.format(stat, hi[stat]), { -4, 0, 58, -3 }, { size = 15, font = "bold", align = "r", color = Theme.good })
					iy += 24
				end
			end
			iy += 4
			words(string.format("Stronger than a found one: +%d%% quick, +%d%% perfect.", (Items.quality(quick) - 1) * 100 + 0.5, (Items.quality(100) - 1) * 100 + 0.5), 14.5, Theme.gold)
			iy += Cards.effectLines(info, 0, iy, full, Items.effects({ id = id, r = rarity, lv = 0 }), 14.5) + 3
			if def.roles then
				words("For: " .. table.concat(def.roles, ", "), 14, Theme.muted)
			end
			local from = Drops.whereText(id)
			if from then
				words(from, 14, Theme.muted)
			end
		else
			local m = Materials.get(r.out.mat)
			local lines = useLines(m)
			if #lines > 0 then
				head("WHAT IT DOES")
				iy += Cards.effectLines(info, 0, iy, full, lines, 14.5) + 4
			end
			words(m.desc, 14.5, Theme.text)
			local from = Drops.whereText(r.out.mat)
			if from then
				words(from, 14, Theme.muted)
			end
			if m.kind ~= "consumable" or m.name:find("Potion") then
				UI.button(info, { 0, iy, 176, 28 }, { text = "What can I make from it?", name = "MadeFrom", font = "bold", size = 13.5, kind = "quiet", onClick = function()
					lookFor(m.name)
				end })
				iy += 34
			end
		end
		info.CanvasSize = UDim2.fromOffset(0, iy)
		info.CanvasPosition = shownAt[2]

		-- the buttons ---------------------------------------------------------------------
		if why then
			local clears = r.unlock and Crafting.clears(State.p, r.unlock) or 0
			local closed = r.unlock and clears < (r.clears or 1)
			UI.button(inner, { 0, -0.01, 0, 42 }, { text = closed and (clears > 0 and "CLEAR IT AGAIN (" .. clears .. "/" .. r.clears .. ")" or "CLEAR " .. Dungeons.get(r.unlock).name:upper()) or "NEEDS SMITH LEVEL " .. r.smith, name = "ClearFirst", size = 9, kind = closed and "good" or "quiet", icon = "lock", onClick = function()
				if closed then
					App.go("Dungeons", { id = r.unlock })
				else
					showSmith()
				end
			end })
			return
		end
		-- everything flies into the piece, then it flashes
		local function combine(after: () -> ())
			making = true
			local target = (art.AbsolutePosition - panel.AbsolutePosition) / UI.scale + Vector2.new(size / 2, size / 2)
			Sfx.play("open")
			for i, pic in tiles do
				if pic.Parent and pic.AbsolutePosition.Y > info.AbsolutePosition.Y - 10 and UI.motion then
					local at = (pic.AbsolutePosition - panel.AbsolutePosition) / UI.scale
					local fly = UI.icon(panel, list[i].icon, list[i].color, { at.X, at.Y, 30, 30 }, { ZIndex = 40 })
					task.delay((i - 1) * 0.04, function()
						if fly.Parent then
							UI.tween(fly, 0.28, { Position = UDim2.fromOffset(target.X - 8, target.Y - 8), Size = UDim2.fromOffset(16, 16) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
						end
						task.wait(0.28)
						Sfx.play("combo", 1 + i * 0.08, 0.8)
						fly:Destroy()
					end)
				end
			end
			task.wait(UI.motion and 0.3 + #tiles * 0.04 or 0)
			making = false
			if ctx.alive() then
				local flash = UI.frame(stage, { 0, 0, 0, 0 }, Theme.text, { ZIndex = 8, BackgroundTransparency = 0.2 })
				UI.tween(flash, 0.3, { BackgroundTransparency = 1 })
				UI.burst(panel, target.X, target.Y, rar.color, 10 + rar.i * 3, 160 + rar.i * 14)
				after()
			end
		end
		local missing = "You are missing something. Tap a red tile to make it or see where it drops."
		local steps = not ready and plan(r, view.n, level) or nil
		local function makeParts()
			local lines = {}
			for i, s in steps :: any do
				lines[i] = s.n * (s.r.out.n or 1) .. " x " .. s.r.name
			end
			if UI.confirm({ title = "MAKE THE PARTS?", text = "You have everything for: " .. table.concat(lines, ", ") .. ". They are used up when you make the " .. r.name .. ".", yes = "MAKE THEM", no = "NOT NOW" }) then
				for _, s in steps :: any do
					local left = s.n
					while left > 0 do
						local n = s.r.out.mat and math.min(left, Crafting.MAX_BATCH) or 1
						local ok, res = State.request("craft", { id = s.r.id, n = n })
						if not ok then
							return
						end
						Screen.learned(res.smith or res.item and res.item.smith)
						left -= n
					end
				end
				Sfx.fanfare(3)
				UI.toast("The parts are ready.", "good", "ingot", 0xCBD7E6)
			end
		end
		-- a very good piece should not vanish by accident
		local function sure(): boolean
			local used, best = Crafting.pieces(r, spares()), nil
			for _, uid in used do
				local item = State.p.items[uid]
				if Items.qualityOf(item) >= 90 then
					best = item
				end
			end
			return best == nil or UI.confirm({ title = "USE A MASTERWORK?", text = "This uses up your " .. Items.get(best.id).name .. ", and it is a masterwork (" .. Items.qualityOf(best) .. "/100). Lock it in your bag if you want to keep it.", yes = "USE IT", no = "KEEP IT" })
		end
		if gear then
			if steps then
				UI.button(inner, { 0, -0.01, 0, 42 }, { text = "MAKE THE PARTS FIRST", name = "MakeParts", size = 10, kind = "good", onClick = makeParts })
				return
			end
			UI.button(inner, { 0, -0.01, iw * 0.56, 42 }, { text = "FORGE IT", name = "CraftIt", size = 12, icon = "hammer", iconColor = 0x5B6378, iconSize = small and 22 or 26, kind = "primary", sound = "upgrade", disabled = not ready, why = missing, tip = "Heat, hammer and quench it yourself. The better you work, the higher its stats.", onClick = function()
				if sure() then
					App.screen("Forge").start({ id = r.id })
				end
			end })
			UI.button(inner, { iw * 0.56 + 6, -0.01, iw * 0.44 - 6, 42 }, { text = "QUICK CRAFT", name = "QuickCraft", size = 8, kind = "quiet", disabled = not ready, why = missing, tip = "Skips the forge. Always quality " .. quick .. ", and " .. Crafting.QUICK_XP * 100 .. "% of the smithing XP.", onClick = function()
				if making then
					return
				end
				if not sure() then
					return
				end
				local ok, res = State.request("craft", { id = r.id })
				if ok then
					combine(function()
						Screen.showItem(res.item, "CRAFTED!")
					end)
				end
			end })
			return
		end
		local function step(x: number, w: number, text: string, name: string, to: number)
			UI.button(inner, { x, -48, w, 36 }, { text = text, name = name, font = "bold", size = 17, kind = "quiet", disabled = to == view.n, onClick = function()
				view.n = to
				drawDetail()
			end })
		end
		local top = math.max(most, 1)
		step(0, 42, "-", "Less", math.max(view.n - 1, 1))
		UI.text(inner, view.n .. " x", { 46, -48, 56, 36 }, { size = 18, font = "bold", align = "c" })
		step(106, 42, "+", "More", math.min(view.n + 1, Crafting.MAX_BATCH))
		step(154, 52, "+10", "MoreTen", math.min(view.n + 10, Crafting.MAX_BATCH))
		step(212, math.min(iw - 212, 64), "MAX", "Most", top)
		if steps then
			UI.button(inner, { 0, -0.01, 0, 42 }, { text = "MAKE THE PARTS FIRST", name = "MakeParts", size = 10, kind = "good", onClick = makeParts })
			return
		end
		UI.button(inner, { 0, -0.01, 0, 42 }, { text = "MAKE " .. r.out.n * view.n, name = "CraftIt", size = 12, kind = "primary", sound = "upgrade", disabled = not ready, why = missing, onClick = function()
			if making then
				return
			end
			local ok, res = State.request("craft", { id = r.id, n = view.n })
			if ok then
				combine(function()
					Sfx.fanfare(math.min(rar.i, 5))
					Cards.toastReward(res.reward)
					Screen.learned(res.smith)
				end)
			end
		end })
	end

	-- filters across the top --------------------------------------------------------------
	local function bookTab()
		local gw = math.floor(pw * 0.56)
		-- find by name, in the whole book
		local fx = 0
		local hw = pw - 166
		local readyTab = view.tab == "Ready"
		local parts = 2 + ((hasPlaces() or readyTab) and 1 or 0) + (hasEffects() and 1 or 0)
		local sw = math.floor(hw * (parts == 2 and 0.5 or parts == 3 and 0.38 or 0.31))
		local searchBox = UI.panel(head, { 0, 0, sw, 34 }, { color = Theme.slot, notch = 2, flat = true })
		UI.icon(searchBox, "search", 0x8E99B0, { 7, "c", 18, 18 })
		local input = UI.new("TextBox", searchBox, { Name = "Find", At = { 30, 0, -6, 0 }, BackgroundTransparency = 1, Text = view.text, PlaceholderText = "Item or part", PlaceholderColor3 = Theme.muted, TextColor3 = Theme.text, FontFace = Theme.body, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 3 })
		local token = 0
		input:GetPropertyChangedSignal("Text"):Connect(function()
			if #input.Text > 40 then
				input.Text = input.Text:sub(1, 40)
			end
			view.text = input.Text
			token += 1
			local mine = token
			task.delay(0.25, function()
				if token == mine and input.Parent then
					table.clear(view.trail)
					drawBook()
				end
			end)
		end)
		fx = sw + 6
		local fw = math.floor((hw - fx - (parts - 2) * 6) / (parts - 1))
		local function filter(name: string, icon: string, color: any, text: string, on: boolean, onClick: () -> ())
			local b = UI.button(head, { fx, 0, fw, 34 }, { text = "", name = "Filter" .. name, kind = "quiet", onClick = onClick })
			UI.icon(b.body, icon, color, { 6, "c", 20, 20 })
			UI.text(b.body, text, { 31, 0, -17, 0 }, { size = 14.5, font = "bold", trunc = true, color = on and Theme.gold or Theme.text })
			UI.frame(b.body, { -7, 14, 8, 2 }, Theme.muted)
			UI.frame(b.body, { -9, 16, 4, 2 }, Theme.muted)
			fx += fw + 6
		end
		if hasPlaces() then
			local key = placeKey()
			local d = Dungeons.get(key)
			local mat = d and Materials.get(d.mats[1])
			filter("Place", mat and mat.icon or "compass", mat and mat.color or 0xF2BE2E, d and d.name:match("^%S+") or "All places", d ~= nil, function()
				local rows: { any } = { { key = "all", icon = "compass", color = 0xF2BE2E, name = "All places" } }
				for _, other in Dungeons.list do
					local m = Materials.get(other.mats[1])
					local open = (State.p.cleared[other.id] or 0) >= 1
					table.insert(rows, { key = other.id, icon = m.icon, color = m.color, name = other.name, note = placeNote(other.id) })
				end
				choose("WHICH PLACE?", "Later places make a little stronger gear. Rarity counts far more.", rows, key, function(pick)
					view.place = pick
					drawTab()
				end)
			end)
		end
		if readyTab then
			local at: any
			for _, t in TABS do
				at = t[1] == view.kind and t or at
			end
			filter("Kind", at and at[3] or "bag", at and at[4] or 0x8E99B0, at and at[2] or "Kind", at ~= nil, function()
				local rows: { any } = { { icon = "bag", color = 0x8E99B0, name = "All kinds" } }
				for _, t in TABS do
					if t[1] ~= "Ready" and t[1] ~= "Pins" then
						table.insert(rows, { key = t[1], icon = t[3], color = t[4], name = t[2], note = kinds[t[1]] and UI.short(kinds[t[1]]) .. " ready" or "None" })
					end
				end
				choose("WHICH KIND?", "Only what you can make right now.", rows, view.kind, function(pick)
					view.kind = pick
					drawTab()
				end)
			end)
		end
		filter("Rarity", "gem", view.rarity and Rarity.get(view.rarity).color or 0x8E99B0, view.rarity or "Rarity", view.rarity ~= nil, function()
			local rows: { any } = { { icon = "gem", color = 0x8E99B0, name = "All rarities" } }
			for _, rarity in Rarity.order do
				table.insert(rows, { key = rarity, icon = "gem", color = Rarity.get(rarity).color, name = rarity, nameColor = Rarity.get(rarity).color, note = "Smith level " .. Recipes.SMITH[rarity] })
			end
			choose("WHICH RARITY?", "Rarer things have better stats and stronger effects, and take far more to make.", rows, view.rarity, function(pick)
				view.rarity = pick
				drawTab()
			end)
		end)
		if hasEffects() then
			local potion, special = view.tab == "Potion", view.tab == "Special"
			local name = view.effect and (special and Specials.version[view.effect].name or potion and Brews.byKey[view.effect].name or capital(Items.powers[view.effect][1]))
			filter("Effect", "spark", view.effect and 0xC08CFF or 0x8E99B0, name or special and "Version" or "Effect", view.effect ~= nil, function()
				local rows: { any } = { { icon = "spark", color = 0x8E99B0, name = "All effects", text = "Show everything." } }
				if special then
					rows[1].name = "All versions"
					for _, v in Specials.versions do
						table.insert(rows, { key = v.key, icon = "spark", color = Rarity.get(v.rarity).color, name = v.name, nameColor = Rarity.get(v.rarity).color, note = Recipes.FOUND.versions[v.key] and "Found only" or v.rarity, text = Describe.hooks(Ability.parseHooks(v.effect)) })
					end
				elseif potion then
					for _, kind in Brews.kinds do
						table.insert(rows, { key = kind.key, icon = "potion", color = kind.color, name = kind.name, text = Describe.hooks(Ability.parseHooks(Brews.effect(kind, 1))) })
					end
				else
					local r = view.tab == "Charm" and "Legendary" or "Epic"
					for _, key in Items.powersBySlot[view.tab] do
						table.insert(rows, { key = key, icon = "spark", color = 0xC08CFF, name = capital(Items.powers[key][1]), note = Recipes.FOUND.powers[key] and "Found only" or nil, text = Items.describe({ id = Items.basesBySlot[view.tab][1] .. ".mossbound." .. key, r = r }) })
					end
				end
				choose(special and "WHICH VERSION?" or "WHICH EFFECT?", special and "The version adds a second effect and decides the rarity. A few versions can only be found." or potion and "A mix has two of these at once." or view.tab == "Charm" and "A charm's effect wakes up at Legendary. The numbers are for a Legendary charm." or "The numbers are for an Epic piece. They grow with the rarity.", rows, view.effect, function(pick)
					view.effect = pick
					drawTab()
				end)
			end)
		end

		-- the line above the cards
		local heading = "READY"
		for _, t in TABS do
			heading = t[1] == view.tab and t[2]:upper() or heading
		end
		local hx = #heading * (small and 10 or 8.6) + 10
		headText = UI.text(page, heading, { 2, 0, hx, 26 }, { font = "title", size = 13, color = Theme.gold })
		countText = UI.text(page, "", { hx, 0, gw - hx - (readyTab and 118 or 228), 26 }, { size = 14.5, color = Theme.muted, trunc = true })
		UI.button(page, { gw - (readyTab and 112 or 222), 0, 112, 26 }, { text = readyTab and (view.sort == 2 and "Easiest first" or "Best first") or SORTS[view.sort], name = "Sort", font = "bold", size = 14, kind = "quiet", onClick = function()
			view.sort = if readyTab then (if view.sort == 2 then 1 else 2) else view.sort % #SORTS + 1
			drawTab()
		end })
		if not readyTab then
			UI.button(page, { gw - 106, 0, 106, 26 }, { text = "Only ready", name = "OnlyReady", font = "bold", size = 14, icon = view.ready and "check" or nil, iconSize = 14, iconColor = Theme.ink, kind = view.ready and "good" or "quiet", tip = "Show only what you can make right now. The Ready tab has all kinds together.", onClick = function()
				view.ready = not view.ready
				drawTab()
			end })
		end
		Smithy.board(page, { 0, 32, gw, 0 }, ph - 32)
		local scroll = UI.scroll(page, { 8, 39, gw - 13, -8 }, { auto = false })
		scroll.Name = "Recipes"
		empty = UI.text(page, "", { 30, 110, gw - 60, 80 }, { size = 16, font = "bold", wrap = true, align = "c", color = Theme.text })
		empty.Visible = false
		foundButton = UI.button(page, { math.floor(gw / 2) - 130, 200, 260, 34 }, { text = "WHAT CAN ONLY BE FOUND?", name = "FoundOnly", size = 9, kind = "quiet", onClick = showFound })
		foundButton.gui.Visible = false
		local cw = math.floor((gw - 30) / 2)
		setGrid = UI.vgrid(scroll, { w = cw, h = CARD_H, gap = 6, make = card })
		detailBox = UI.frame(page, { gw + 8, 0, 0, 0 }, nil, { Name = "Detail" })
		refreshCards = function()
			setGrid(list, true)
		end
		drawBook()
	end

	-- the workbench ------------------------------------------------------------------------
	local function powerRows(slot: string): { any }
		local rows: { any } = {}
		local base = Items.basesBySlot[slot][1]
		local r = slot == "Charm" and "Legendary" or "Epic"
		for _, key in Items.powersBySlot[slot] do
			if Recipes.FOUND.powers[key] then
				continue -- only found, never put on
			end
			table.insert(rows, { key = key, icon = "spark", color = 0xC08CFF, name = capital(Items.powers[key][1]), text = Items.describe({ id = base .. ".mossbound." .. key, r = r }) })
		end
		return rows
	end
	local function powerHint(slot: string): string
		return slot == "Charm" and "A charm's effect wakes up at Legendary. The numbers are for a Legendary charm." or "The numbers are for an Epic piece. They grow with the rarity."
	end
	local function bathRows(): { any }
		local rows: { any } = {}
		for _, bath in Items.baths do
			table.insert(rows, { key = bath.key, icon = bath.icon, color = bath.color, name = bath.name, text = bath.desc, note = "+ " .. statWords(bath.stats) })
		end
		return rows
	end
	local function benchTab()
		local level = smith()
		local lw = math.floor(pw * 0.36)
		local side = UI.frame(page, { 0, 0, lw, 0 })
		local benchIcons: { [string]: any } = { All = 0xC98F55 }
		for _, t in TABS do
			benchIcons[t[1] ] = t[4]
		end
		local filters = { "All" }
		for _, s in Items.slots do
			table.insert(filters, s)
		end
		for i, s in filters do
			UI.button(head, { (i - 1) * 52, 0, 48, 34 }, { icon = s == "All" and "bag" or Cards.slotIcon[s], iconColor = benchIcons[s], iconSize = 24, name = "Only" .. s, kind = view.filter == s and "primary" or "quiet", tip = s == "All" and "All gear" or s, onClick = function()
				view.filter = s
				drawTab()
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
		local grid = UI.scroll(side, { 0, 0, 0, 0 })
		grid.Name = "Grid"
		if benchAt.Y > 0 then
			task.defer(function()
				grid.CanvasPosition = benchAt
			end)
		end
		grid:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			if grid.Parent then
				benchAt = grid.CanvasPosition
			end
		end)
		if #list == 0 then
			UI.text(side, "No gear here yet. Dungeons drop it, and you can make it here.", { 14, 60, -14, 80 }, { size = 16, wrap = true, align = "c", color = Theme.muted })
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
				drawTab()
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
		local under = item.r .. " " .. def.slot .. (item.lv > 0 and " +" .. item.lv or "") .. (item.b and ", " .. Items.bath[item.b].name:lower() .. " bath" or "")
		local q = Items.qualityOf(item)
		local grade, gradeColor = Items.grade(q)
		local gradeText = item.q and grade .. " " .. q .. "/100" or "Found, no smith's work"
		local words = {}
		local stats = Items.stats(item)
		for _, stat in Stats.order do
			if stats[stat] then
				table.insert(words, Stats.info[stat].short .. " " .. Stats.format(stat, stats[stat]))
			end
		end
		local statText = table.concat(words, "   ")
		local y
		if small then
			local cell = Cards.item(detail)
			UI.at(cell.gui, { 0, 0, 66, 66 })
			cell.set({ uid = uid })
			UI.text(detail, def.name, { 78, 0, dw - 90, 20 }, { size = 17, font = "bold", color = rar.color, trunc = true })
			UI.text(detail, under, { 78, 20, dw - 90, 16 }, { size = 14, color = Theme.muted, trunc = true })
			UI.bar(detail, { 78, 38, 170, 16 }, Theme.hex(gradeColor), q / 100, { text = gradeText, size = 13 })
			UI.text(detail, statText, { 78, 55, dw - 90, 16 }, { size = 14, font = "bold", trunc = true })
			y = 73
		else
			local stage = UI.frame(detail, { 0, 0, dw - 10, 112 }, Theme.slot, { ClipsDescendants = true })
			onAnvil(stage, scene("bench", dw - 10, 112), def.icon, def.color, rar.color, 50, 3 + rar.i)
			UI.text(detail, def.name, { 0, 115, dw - 10, 20 }, { size = 17, font = "bold", color = rar.color, trunc = true })
			UI.text(detail, under, { 0, 135, dw - 200, 17 }, { size = 14, color = Theme.muted, trunc = true })
			UI.bar(detail, { dw - 190, 135, 180, 17 }, Theme.hex(gradeColor), q / 100, { text = gradeText, size = 13 })
			UI.text(detail, statText, { 0, 153, dw - 10, 16 }, { size = 14, font = "bold", trunc = true })
			y = 173
		end
		local rh = small and 44 or 57
		local function work(op: string, icon: string, color: any, name: string, text: string, button: string, onClick: () -> ())
			local why = Crafting.benchWhy(op, item, level)
			local cost = Crafting.benchCost(op, item, level)
			local row = UI.panel(detail, { 0, y, dw - 10, rh }, { color = why and Theme.slot or Theme.raised:Lerp(Theme.panel, 0.45), flat = why ~= nil })
			local pad = UI.frame(row, { 7, 6, 38, -7 }, Theme.slot)
			UI.icon(pad, why and "lock" or icon, why and 0x6E6A80 or color, { "c", "c", 30, 30 })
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
		work("reforge", "hammer", 0xCBD7E6, "Reforge", "Hammer again. Never gets worse.", "REFORGE", function()
			App.screen("Forge").start({ uid = uid })
		end)
		work("bath", "flask", 0x9FD8FF, "Quench", item.b and "Replaces the " .. Items.bath[item.b].name:lower() .. " bath." or "Adds a stat that grows with it.", "QUENCH", function()
			choose("QUENCH IN WHAT?", "A new bath replaces the old one.", bathRows(), item.b, function(key)
				if key ~= item.b then
					local before = table.clone(item)
					local ok, res = State.request("craft.bath", { uid = uid, bath = key })
					finished(ok, res, "FRESH FROM THE BATH", before)
				end
			end)
		end)
		work("effect", "scroll", 0xF3E2B8, "New effect", def.power and "Now " .. Items.powers[def.power][1] .. ". Pick another." or "", "CHANGE", function()
			choose("WHICH EFFECT?", powerHint(def.slot), powerRows(def.slot), def.power, function(key)
				if key ~= def.power then
					local before = table.clone(item)
					local ok, res = State.request("craft.effect", { uid = uid, power = key })
					finished(ok, res, "NEW EFFECT", before)
				end
			end)
		end)
		local nextRarity = Rarity.order[math.min(rar.i + 1, #Rarity.order)]
		local spares = #Crafting.feed(State.p, uid)
		work("merge", "plus", 0x74DB74, small and "Merge: " .. spares .. " of 3 spares" or "Merge to " .. nextRarity, "Takes 3 spare " .. item.r .. ". You have " .. spares .. ".", "MERGE", function()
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

	-- drawing -----------------------------------------------------------------------------
	function drawTab()
		putAway()
		UI.clear(head)
		UI.clear(page)
		halo = nil
		refreshCards = function() end
		if view.tab == "Improve" then
			benchTab()
		else
			bookTab()
		end
	end
	drawSmith()
	paintRail()
	drawTab()
	-- materials, coins or smithing changed: new numbers, same place in the book
	local waiting = false
	ctx.listen(function(changed)
		if changed.items or changed.chars then
			spareList = nil
		end
		if waiting or not (changed.mats or changed.coins or changed.essence or changed.items or changed.smith) then
			return
		end
		waiting = true
		task.defer(function()
			waiting = false
			while making and ctx.alive() do
				task.wait()
			end
			if not ctx.alive() then
				return
			end
			drawSmith()
			if view.tab == "Improve" then
				drawTab()
			elseif view.tab == "Ready" or view.ready then
				drawBook(true) -- what can no longer be made leaves the list
			else
				refreshCards()
				drawDetail()
			end
		end)
	end)
end

return Screen
