--!strict
-- Choose a dungeon, a difficulty, and a potion and a meal if you like, then enter.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Scene = require(Client.Scene)
local Sprite = require(Client.Sprite)
local Cards = require(Client.Cards)
local LootList = require(Client.LootList)
local Dungeons = require(RS.DungeonData.Dungeons)
local Enemies = require(RS.DungeonData.Enemies)
local Items = require(RS.ItemData.Items)
local Materials = require(RS.ItemData.Materials)
local Characters = require(RS.CharacterData.Characters)
local Describe = require(RS.AbilityData.Describe)
local Ability = require(RS.AbilityData.Ability)
local Config = require(RS.Shared.Config)
local Rarity = require(RS.Shared.Rarity)

local Screen = { title = "DUNGEONS", song = "menu" }

-- Shared with the results screen's "again" button.
function Screen.enter(dungeon: string, difficulty: string, potion: string?, meal: string?): boolean
	UI.loading(true, "ENTERING")
	local args = { dungeon = dungeon, difficulty = difficulty, potion = potion, meal = meal }
	local ok, r = State.request("run.start", args, true)
	if not ok and r == "You are already in a dungeon." then
		-- a run that never reached its results screen: settle it, then start over
		State.request("run.leave", nil, true)
		ok, r = State.request("run.start", args, true)
	end
	UI.loading(false)
	if not ok then
		UI.toast(tostring(r), "bad")
	else
		App.go("Battle", { run = r })
	end
	return ok
end

function Screen.build(ctx: any, params: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.wall(root)
	local p = State.p
	local selected = params.id and Dungeons.get(params.id)
	if not selected then
		selected = Dungeons.list[1]
		for _, d in Dungeons.list do
			if Dungeons.isUnlocked(p.cleared, d.id, "Normal") then
				selected = d
			end
		end
	end
	local difficulty = params.difficulty or "Normal"
	local brews: { [string]: string? } = {} -- { potion, meal } picked for the next run
	local listW = 220
	local list = UI.scroll(root, { 10, 8, listW, -8 }, { list = 6 })
	local main = UI.frame(root, { listW + 16, 8, -10, -8 })
	local mw, mh = W - listW - 26, H - 16
	local draw: () -> ()
	local drawList: () -> ()

	local function pick(d: any)
		selected, difficulty = d, "Normal"
		drawList()
		draw()
	end

	-- the hidden dungeons, under the land they belong to
	local function drawHidden(land: any)
		for _, d in land.hidden do
			local open = Dungeons.isUnlocked(p.cleared, d.id, "Normal")
			local on = selected == d
			local b = UI.button(list, { 0, 0, listW - 12, 40 }, { text = "", kind = on and "primary" or "quiet", order = land.i * 10 + d.nr, name = d.id, onClick = function()
				pick(d)
			end })
			local ink = on and Theme.ink or open and Theme.text or Theme.muted
			UI.frame(b.body, { 12, 3, 3, -3 }, Theme.hex(land.palette[5]))
			UI.icon(b.body, open and (d.deep and "skull" or "door") or "lock", open and d.palette[5] or 0x6E6A80, { 21, "c", 24, 24 })
			UI.text(b.body, d.name, { 50, 3, -4, 18 }, { size = 14, font = "bold", color = ink, trunc = true })
			local cleared = p.cleared[d.id] or 0
			for k = 1, 4 do
				UI.frame(b.body, { 51 + (k - 1) * 13, 23, 8, 8 }, k <= cleared and Theme.hex(Dungeons.difficulties[Dungeons.difficultyOrder[k]].color) or Theme.ink)
			end
			UI.text(b.body, "Lv " .. d.level, { 110, 19, -6, 16 }, { size = 13, align = "r", color = on and ink or Theme.muted })
		end
	end

	function drawList()
		UI.clear(list)
		for i, d in Dungeons.list do
			local open = Dungeons.isUnlocked(p.cleared, d.id, "Normal")
			local on = selected == d
			local b = UI.button(list, { 0, 0, listW - 12, 54 }, { text = "", kind = on and "primary" or "quiet", order = i * 10, name = d.id, onClick = function()
				pick(d)
			end })
			local ink = on and Theme.ink or Theme.text
			local thumb = UI.frame(b.body, { 7, 6, 40, 38 }, Theme.hex(d.palette[1]), { ClipsDescendants = true })
			UI.frame(thumb, { 0, 28, 0, 0 }, Theme.hex(d.palette[4]))
			local art = Sprite.label(thumb, { ImageTransparency = open and 0 or 0.7 })
			UI.at(art, { "c", 2, 28, 28 })
			Sprite.scene(art, d.scenery, d.palette[3], d.palette[5])
			if not open then
				UI.icon(thumb, "lock", 0x8E99B0, { "c", "c", 24, 24 }, { ZIndex = 3 })
			end
			UI.text(b.body, d.name, { 54, 5, -4, 18 }, { size = 15, font = "bold", color = ink, trunc = true })
			local cleared = p.cleared[d.id] or 0
			for k = 1, 4 do
				UI.frame(b.body, { 55 + (k - 1) * 15, 28, 10, 10 }, k <= cleared and Theme.hex(Dungeons.difficulties[Dungeons.difficultyOrder[k]].color) or Theme.ink)
			end
			local stars = 0
			for _, name in Dungeons.difficultyOrder do
				stars += Dungeons.starCount(p.stars[d.id .. ":" .. name])
			end
			if open then
				UI.icon(b.body, "star", on and 0x120D22 or 0xF2BE2E, { 119, 26, 14, 14 })
				UI.text(b.body, tostring(stars), { 135, 25, 24, 16 }, { size = 14, font = "bold", color = ink })
			end
			UI.text(b.body, "Lv " .. d.level, { 120, 25, -6, 16 }, { size = 14, align = "r", color = on and ink or Theme.muted })
			if on or selected.land == d.id then
				drawHidden(d)
			end
		end
	end

	function draw()
		UI.clear(main)
		local d = selected
		root:SetAttribute("id", d.id) -- the guide looks at this
		local diff = Dungeons.difficulties[difficulty]
		local open = Dungeons.isUnlocked(p.cleared, d.id, "Normal")
		-- on a phone a hidden dungeon needs the room for its rule
		local tight = d.land ~= nil and open and mh < 400
		local bannerH = tight and 100 or math.clamp(mh * 0.34, 112, 168)

		-- banner with the residents
		local frame = UI.panel(main, { 0, 0, 0, bannerH }, { edge = Theme.hex(d.palette[5]) })
		local banner = UI.frame(frame, { 3, 3, -3, -3 }, nil, { ClipsDescendants = true, ZIndex = 2 })
		Scene.build(banner, mw - 6, bannerH - 6, d, 0.62)
		UI.text(banner, d.name:upper(), { 12, 10, -12, 18 }, { font = "title", size = 14, color = Theme.gold, stroke = 3, z = 10 })
		UI.text(banner, d.desc, { 12, tight and 27 or 32, open and (bannerH < 140 and -90 or -170) or -12, 18 }, { size = 16, stroke = 1.5, z = 10, font = "bold", trunc = true })
		if open then
			local mask = p.stars[d.id .. ":" .. difficulty] or 0
			local small = bannerH < 140 -- phones: just the stars, held down for the text
			local box = UI.frame(banner, small and { -6, 6, 74, 24 } or { -6, 6, 152, 62 }, Theme.ink, { BackgroundTransparency = 0.35, ZIndex = 9 })
			for i, s in Dungeons.stars do
				local got = bit32.band(mask, s.bit) ~= 0
				local art: GuiObject = UI.icon(box, "star", got and 0xF2BE2E or 0x6E6A70, small and { 4 + (i - 1) * 23, 2, 20, 20 } or { 5, 3 + (i - 1) * 19, 18, 18 }, { ZIndex = 10 })
				if not small then
					art = UI.text(box, s.name, { 28, 3 + (i - 1) * 19, -4, 18 }, { size = 15, font = "bold", z = 10, color = got and Theme.gold or Theme.text })
				end
				UI.tip(art, "<b>" .. s.name .. "</b>\n" .. s.text .. "\n" .. (got and "Done." or "Pays " .. Dungeons.starGems(d) .. (d.land and " gem." or " gems.")))
			end
		end
		local grit = p.grit[d.id .. ":" .. difficulty] or 0
		if grit > 0 then
			UI.text(banner, "Second wind: +" .. grit * Config.GRIT_BONUS .. "% damage and HP here until you win", { 12, 52, -12, 18 }, { size = 15, stroke = 1.5, z = 10, font = "bold", color = Theme.good })
		end
		local seen = (p.stats["clear:" .. d.id] or 0) > 0
		local cast = {}
		for _, id in d.foes do
			if not table.find(cast, id) then
				table.insert(cast, id)
			end
		end
		table.insert(cast, d.elite)
		table.insert(cast, d.boss)
		local step = (mw - 40) / #cast
		for i, id in cast do
			local e = Enemies.get(id)
			local s = e.boss and (tight and 60 or 72) or tight and 42 or 48
			local art = Sprite.label(banner, { ZIndex = 8 })
			UI.at(art, { math.floor(20 + (i - 0.5) * step - s / 2), bannerH - (tight and 9 or 14) - s, s, s })
			Sprite.character(art, e.look, "Normal", 0, not open and "silhouette" or e.boss and not seen and "silhouette" or nil, true)
			if open then
				UI.tip(art, "<b>" .. (e.boss and not seen and "Unknown boss" or e.name) .. "</b>\n" .. (e.boss and not seen and "Beat it to learn its name." or (e.boss and "Boss. " or id == d.elite and "Elite. " or "") .. e.skill.name .. ": " .. Describe.effects(e.skill.segs)))
			end
		end

		local y = bannerH + 8
		if not open then
			UI.icon(main, "lock", 0x8E99B0, { "c", y + 30, 64, 64 })
			UI.text(main, "Clear " .. (d.land and Dungeons.byId[d.needs] or Dungeons.list[d.i - 1]).name .. " to open the way here.", { 20, y + 104, -20, 24 }, { align = "c", size = 18, font = "bold" })
			return
		end

		-- what is different in a hidden dungeon
		if d.land then
			local words = Dungeons.ruleText(d, Describe.hooks)
			local strip = UI.panel(main, { 0, y, 0, tight and 24 or 44 }, { color = Theme.slot, edge = Theme.hex(d.palette[5]) })
			UI.text(strip, "RULE", { 12, tight and 4 or 5, 60, 16 }, { size = 14, font = "bold", color = Theme.bad })
			UI.text(strip, table.concat(words, " "), { tight and 56 or 84, tight and 4 or 5, -10, 16 }, { size = 15, trunc = true })
			if not tight then
				UI.text(strip, "BEST FOR", { 12, 23, 70, 16 }, { size = 14, font = "bold", color = Theme.good })
				UI.text(strip, Dungeons.bestFor(d) or "", { 84, 23, -10, 16 }, { size = 15, trunc = true })
			end
			UI.tip(strip, "<b>Rule of this place</b>\n" .. table.concat(words, "\n"))
			y += tight and 29 or 50
		end

		-- difficulties
		local bw = (mw - 18) / 4
		for i, name in Dungeons.difficultyOrder do
			local info = Dungeons.difficulties[name]
			local unlocked = Dungeons.isUnlocked(p.cleared, d.id, name)
			local on = name == difficulty
			local b = UI.button(main, { (i - 1) * (bw + 6), y, bw, tight and 42 or 46 }, { text = "", name = name, kind = on and "primary" or "quiet", disabled = not unlocked, why = "Clear " .. (Dungeons.difficultyOrder[i - 1] or "") .. " here first.", onClick = function()
				difficulty = name
				draw()
			end })
			UI.text(b.body, name:upper(), { 0, tight and 6 or 8, 0, 12 }, { font = "title", size = 9, align = "c", color = on and Theme.ink or unlocked and Theme.hex(info.color) or Theme.muted })
			UI.text(b.body, unlocked and "Level " .. Dungeons.levelOf(d, info) or "Locked", { 0, tight and 21 or 23, 0, 16 }, { size = 15, align = "c", color = on and Theme.ink or Theme.muted })
		end
		y += tight and 48 or 54

		-- what waits, what drops
		local half = (mw - 8) / 2
		local ph = mh - y - 58
		local a = UI.panel(main, { 0, y, half, ph }, {})
		UI.text(a, "REWARDS", { 12, 9, 120, 12 }, { font = "title", size = 9, color = Theme.gold })
		UI.text(a, (tight and Dungeons.bestFor(d) .. "   " or "") .. "x" .. diff.reward, { 88, 7, -12, 16 }, { size = tight and 14 or 16, trunc = true, align = "r", font = "bold", color = Theme.hex(diff.color) })
		local x = 10
		local drops = table.clone(d.mats)
		for _, m in d.evo do
			table.insert(drops, m)
		end
		local wide = ph >= 160 -- room for a proper button below
		-- without that room the LOOT button stands beside the icons, and its window shows the rest
		local fit = wide and #drops or math.clamp(math.floor((half - 102) / 46) - 1, 1, #drops)
		for i, id in drops do
			if i > fit then
				break
			end
			local m = Materials.get(id)
			local cell = UI.panel(a, { x, 28, 42, 42 }, { color = Theme.slot, notch = 2, flat = true })
			UI.icon(cell, m.icon, m.color, { "c", "c", 32, 32 })
			UI.tip(cell, "<b>" .. m.name .. "</b>\n" .. m.desc)
			x += 46
		end
		local more = UI.button(a, wide and { 10, -10, -10, 44 } or { -8, 28, math.min(half - x - 58, 110), 42 }, { text = wide and "SEE ALL LOOT" or "LOOT", name = "Loot", size = 10, icon = (wide or half - x > 150) and "chest" or nil, iconColor = 0xF2BE2E, iconSize = 28, kind = "plain", tip = "Everything this dungeon can drop, with the chances", onClick = function()
			LootList.dungeon(d, difficulty)
		end })
		local relic = Items.get(Items.relicByDungeon[d.land or d.id])
		local cell = UI.panel(a, { x, 28, 42, 42 }, { color = Theme.slot, edge = Theme.gold, notch = 2, flat = true })
		UI.icon(cell, relic.icon, relic.color, { "c", "c", 32, 32 })
		UI.tip(cell, "<b>" .. relic.name .. "</b>\nRare boss relic. " .. Items.describe({ id = relic.id, r = "Legendary", lv = 0 }))
		local new = (p.cleared[d.id] or 0) < diff.i
		local less = math.floor((1 - Config.REPEAT_COINS) * 100 + 0.5)
		if ph >= 90 then
			UI.text(a, #Dungeons.rooms(d, diff) .. " rooms" .. (ph >= 112 and (new and ", then gear, coins, XP and first-clear gems." or ", then gear, XP and coins. " .. less .. "% fewer coins than the first time.") or new and ", first-clear gems" or ", " .. less .. "% fewer coins now"), { 12, 73, -10, ph >= 112 and 34 or 17 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		end
		if ph >= 200 then
			UI.text(a, d.i > 1 and "Gear is " .. math.floor(Items.step(d.i) * 100 + 0.5) .. "% stronger than in " .. Dungeons.list[d.i - 1].name .. ", and rarer." or "The farther you go, the stronger and rarer the gear gets.", { 12, 112, -10, 34 }, { size = 15, wrap = true, valign = "t", color = Theme.good })
		end

		local b = UI.panel(main, { half + 8, y, half, ph }, {})
		UI.text(b, "POTION AND MEAL", { 12, 9, 190, 12 }, { font = "title", size = 9, color = Theme.gold })
		UI.text(b, "For one run", { 150, 7, -10, 16 }, { size = 14, align = "r", color = Theme.muted })
		local note = UI.text(b, "", { 12, 73, -10, ph >= 112 and 34 or 17 }, { size = 15, wrap = true, trunc = true, valign = "t", color = Theme.muted })
		note.Visible = ph >= 90
		local bw2 = (half - 26) / 2
		local function drawBrews()
			local words = {}
			for i, slot in { "potion", "meal" } do
				local old = b:FindFirstChild("Brew" .. slot)
				if old then
					old:Destroy()
				end
				local m = brews[slot] and Materials.get(brews[slot])
				if m then
					table.insert(words, Describe.hooks(Ability.parseHooks(m.use.run)))
				end
				local owned = {}
				for id, n in p.mats do
					local other = Materials.get(id)
					if n > 0 and other and other.use and other.use.slot == slot then
						table.insert(owned, other)
					end
				end
				table.sort(owned, function(x, y)
					local rx, ry = Rarity.index(x.rarity), Rarity.index(y.rarity)
					return if rx ~= ry then rx > ry else x.name < y.name
				end)
				local pb = UI.button(b, { 10 + (i - 1) * (bw2 + 6), 27, bw2, 44 }, { text = "", name = "Brew" .. slot, kind = m and "plain" or "quiet", disabled = #owned == 0, why = p.iron and "You have no " .. slot .. ". Treasure rooms drop them now and then." or "You have no " .. slot .. ". Make one on the Craft screen.", onClick = function()
					UI.modal({ title = slot == "potion" and "WHICH POTION?" or "WHICH MEAL?", w = 540, h = 440 }, function(body, close)
						local scroll = UI.scroll(body, { 0, 0, 0, 0 }, { auto = false })
						for k = 0, #owned do
							local other = owned[k]
							local on = other == m
							local row = UI.button(scroll, { 0, k * 60, -14, 55 }, { text = "", name = other and other.id or "None", kind = on and "primary" or "quiet", onClick = function()
								brews[slot] = other and other.id or nil
								close()
								drawBrews()
							end })
							local ink = on and Theme.ink or nil
							UI.icon(row.body, other and other.icon or "cross", other and other.color or 0x8E99B0, { 9, "c", 36, 36 })
							UI.text(row.body, other and other.name or "None", { 56, 5, -70, 18 }, { size = 16, font = "bold", trunc = true, color = ink or other and Rarity.get(other.rarity).color or Theme.text })
							UI.text(row.body, other and Describe.hooks(Ability.parseHooks(other.use.run)) or "Go without.", { 56, 23, -10, 28 }, { size = 14, wrap = true, trunc = true, valign = "t", color = ink or Theme.muted }).LineHeight = 0.95
							if other then
								UI.text(row.body, "have " .. UI.short(p.mats[other.id] or 0), { -10, 5, 80, 18 }, { size = 14, align = "r", color = ink or Theme.info })
							end
						end
						scroll.CanvasSize = UDim2.fromOffset(0, (#owned + 1) * 60)
					end)
				end })
				UI.icon(pb.body, m and m.icon or slot == "potion" and "potion" or "bowl", m and m.color or 0x8E99B0, { 6, "c", 28, 28 }, { ImageTransparency = #owned == 0 and 0.5 or 0 })
				UI.text(pb.body, m and m.name or slot == "potion" and "Potion" or "Meal", { 39, m and 0 or 4, -4, m and 0 or 18 }, { size = m and 13.5 or 15, font = "bold", wrap = true, color = m and Rarity.get(m.rarity).color or Theme.text })
				if not m then
					UI.text(pb.body, #owned == 0 and "none yet" or #owned .. (#owned == 1 and " kind" or " kinds"), { 39, 22, -4, 15 }, { size = 13, color = Theme.muted })
				end
			end
			note.Text = #words > 0 and table.concat(words, " ") or "Optional. Each lasts one run."
		end
		drawBrews()

		-- team and enter
		local team = p.teams[p.team]
		local n, tx, power = 0, 0, 0
		for i = 1, 5 do
			local c = p.chars[team.slots[i]]
			local tile = UI.panel(main, { tx, -0.01, 48, 48 }, { color = Theme.slot, notch = 2, flat = true })
			if c then
				n += 1
				power += State.powerOf(team.slots[i])
				local art = Sprite.label(tile, {})
				UI.at(art, { "c", "c", 44, 44 })
				Sprite.character(art, Characters.get(c.id).look, c.v, State.look(c))
			end
			UI.hit(tile, function()
				App.go("Team")
			end)
			tx += 52
		end
		UI.text(main, "POWER", { tx + 6, -28, 90, 12 }, { font = "title", size = 8, color = Theme.muted })
		UI.text(main, UI.short(power), { tx + 6, -6, 90, 20 }, { size = 20, font = "bold" })
		local key = diff.key
		if key then
			Cards.bundle(main, mw - 290, mh - 38, { [key] = 1 }, { cost = true })
		end
		UI.button(main, { -0.01, -0.01, 210, 48 }, { text = "ENTER", name = "Enter", size = 14, kind = "good", disabled = n == 0 or key ~= nil and State.has(key) < 1, why = n == 0 and "Put someone on your team first." or "Nightmare needs a Rift Key.", onClick = function()
			local capacity = State.itemCapacity() - State.count(p.items)
			if capacity < 10 and not UI.confirm({ title = "BAG ALMOST FULL", text = "You have room for " .. math.max(capacity, 0) .. " more items. Extra gear found in the dungeon is sold for coins automatically.", yes = "GO ANYWAY", no = "BACK" }) then
				return
			end
			Screen.enter(d.id, difficulty, brews.potion, brews.meal)
		end })
	end
	drawList()
	draw()
	-- bring the chosen one into view
	local land = selected.i
	if land > 4 or selected.land then
		task.defer(function()
			list.CanvasPosition = Vector2.new(0, math.max((land - 1) * 60 + (selected.nr or 0) * 46 - H * 0.35, 0) * UI.scale)
		end)
	end
end

return Screen
