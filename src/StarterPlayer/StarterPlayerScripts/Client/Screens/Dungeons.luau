--!strict
-- Choose a dungeon, a difficulty and an optional potion, then enter.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Scene = require(Client.Scene)
local Sprite = require(Client.Sprite)
local Cards = require(Client.Cards)
local Dungeons = require(RS.DungeonData.Dungeons)
local Enemies = require(RS.DungeonData.Enemies)
local Items = require(RS.ItemData.Items)
local Materials = require(RS.ItemData.Materials)
local Characters = require(RS.CharacterData.Characters)
local Describe = require(RS.AbilityData.Describe)
local Ability = require(RS.AbilityData.Ability)
local Config = require(RS.Shared.Config)

local Screen = { title = "DUNGEONS", song = "menu" }

local POTIONS = { "potion_might", "potion_stone", "potion_luck" }

-- Shared with the results screen's "again" button.
function Screen.enter(dungeon: string, difficulty: string, potion: string?): boolean
	UI.loading(true, "ENTERING")
	local args = { dungeon = dungeon, difficulty = difficulty, potion = potion }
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
	UI.frame(root, { 0, 0, 0, 0 }, Theme.night)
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
	local potion: string? = nil
	local listW = 220
	local list = UI.scroll(root, { 10, 8, listW, -8 }, { list = 6 })
	local main = UI.frame(root, { listW + 16, 8, -10, -8 })
	local mw, mh = W - listW - 26, H - 16
	local draw: () -> ()

	local function drawList()
		UI.clear(list)
		for i, d in Dungeons.list do
			local open = Dungeons.isUnlocked(p.cleared, d.id, "Normal")
			local on = selected == d
			local b = UI.button(list, { 0, 0, listW - 12, 54 }, { text = "", kind = on and "primary" or "quiet", order = i, name = d.id, onClick = function()
				selected, difficulty = d, "Normal"
				drawList()
				draw()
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
		end
	end

	function draw()
		UI.clear(main)
		local d = selected
		local diff = Dungeons.difficulties[difficulty]
		local open = Dungeons.isUnlocked(p.cleared, d.id, "Normal")
		local bannerH = math.clamp(mh * 0.34, 112, 168)

		-- banner with the residents
		local frame = UI.panel(main, { 0, 0, 0, bannerH }, { edge = Theme.hex(d.palette[5]) })
		local banner = UI.frame(frame, { 3, 3, -3, -3 }, nil, { ClipsDescendants = true, ZIndex = 2 })
		Scene.build(banner, mw - 6, bannerH - 6, d, 0.62)
		UI.text(banner, d.name:upper(), { 12, 10, -12, 18 }, { font = "title", size = 14, color = Theme.gold, stroke = 3, z = 10 })
		UI.text(banner, d.desc, { 12, 32, open and (bannerH < 140 and -90 or -170) or -12, 18 }, { size = 16, stroke = 1.5, z = 10, font = "bold", trunc = true })
		if open then
			local mask = p.stars[d.id .. ":" .. difficulty] or 0
			local small = bannerH < 140 -- phones: just the stars, held down for the text
			local box = UI.frame(banner, small and { -6, 6, 74, 24 } or { -6, 6, 152, 62 }, Theme.ink, { BackgroundTransparency = 0.35, ZIndex = 9 })
			for i, s in Dungeons.stars do
				local got = bit32.band(mask, s.bit) ~= 0
				local art: GuiObject = UI.icon(box, "star", got and 0xF2BE2E or 0x6E6A80, small and { 4 + (i - 1) * 23, 2, 20, 20 } or { 5, 3 + (i - 1) * 19, 18, 18 }, { ZIndex = 10 })
				if not small then
					art = UI.text(box, s.name, { 28, 3 + (i - 1) * 19, -4, 18 }, { size = 15, font = "bold", z = 10, color = got and Theme.gold or Theme.text })
				end
				UI.tip(art, "<b>" .. s.name .. "</b>\n" .. s.text .. "\n" .. (got and "Done." or "Pays " .. Dungeons.STAR_GEMS .. " gems."))
			end
		end
		local grit = p.grit[d.id .. ":" .. difficulty] or 0
		if grit > 0 then
			UI.text(banner, "Second wind: +" .. grit * Config.GRIT_BONUS .. "% damage and HP here until you win", { 12, 52, -12, 18 }, { size = 15, stroke = 1.5, z = 10, font = "bold", color = Theme.good })
		end
		local seen = (p.stats["clear:" .. d.id] or 0) > 0
		local cast = table.clone(d.foes)
		table.insert(cast, d.elite)
		table.insert(cast, d.boss)
		local step = (mw - 40) / #cast
		for i, id in cast do
			local e = Enemies.get(id)
			local s = e.boss and 72 or 48
			local art = Sprite.label(banner, { ZIndex = 8 })
			UI.at(art, { math.floor(20 + (i - 0.5) * step - s / 2), bannerH - 14 - s, s, s })
			Sprite.character(art, e.look, "Normal", 0, not open and "silhouette" or e.boss and not seen and "silhouette" or nil, true)
			if open then
				UI.tip(art, "<b>" .. (e.boss and not seen and "Unknown boss" or e.name) .. "</b>\n" .. (e.boss and not seen and "Beat it to learn its name." or (e.boss and "Boss. " or id == d.elite and "Elite. " or "") .. e.skill.name .. ": " .. Describe.effects(e.skill.segs)))
			end
		end

		local y = bannerH + 8
		if not open then
			UI.icon(main, "lock", 0x8E99B0, { "c", y + 30, 64, 64 })
			UI.text(main, "Clear " .. Dungeons.list[d.i - 1].name .. " to open the way here.", { 20, y + 104, -20, 24 }, { align = "c", size = 18, font = "bold" })
			return
		end

		-- difficulties
		local bw = (mw - 18) / 4
		for i, name in Dungeons.difficultyOrder do
			local info = Dungeons.difficulties[name]
			local unlocked = Dungeons.isUnlocked(p.cleared, d.id, name)
			local on = name == difficulty
			local b = UI.button(main, { (i - 1) * (bw + 6), y, bw, 46 }, { text = "", name = name, kind = on and "primary" or "quiet", disabled = not unlocked, why = "Clear " .. (Dungeons.difficultyOrder[i - 1] or "") .. " here first.", onClick = function()
				difficulty = name
				draw()
			end })
			UI.text(b.body, name:upper(), { 0, 8, 0, 12 }, { font = "title", size = 9, align = "c", color = on and Theme.ink or unlocked and Theme.hex(info.color) or Theme.muted })
			UI.text(b.body, unlocked and "Level " .. d.level + info.levels or "Locked", { 0, 23, 0, 16 }, { size = 15, align = "c", color = on and Theme.ink or Theme.muted })
		end
		y += 54

		-- what waits, what drops
		local half = (mw - 8) / 2
		local ph = mh - y - 58
		local a = UI.panel(main, { 0, y, half, ph }, {})
		UI.text(a, "REWARDS", { 12, 9, 120, 12 }, { font = "title", size = 9, color = Theme.gold })
		UI.text(a, "x" .. diff.reward, { 100, 7, -12, 16 }, { size = 16, align = "r", font = "bold", color = Theme.hex(diff.color) })
		local x = 10
		local drops = table.clone(d.mats)
		for _, m in d.evo do
			table.insert(drops, m)
		end
		for _, id in drops do
			local m = Materials.get(id)
			local cell = UI.panel(a, { x, 28, 42, 42 }, { color = Theme.slot, notch = 2, flat = true })
			UI.icon(cell, m.icon, m.color, { "c", "c", 32, 32 })
			UI.tip(cell, "<b>" .. m.name .. "</b>\n" .. m.desc)
			x += 46
		end
		local relic = Items.get(Items.relicByDungeon[d.id])
		local cell = UI.panel(a, { x, 28, 42, 42 }, { color = Theme.slot, edge = Theme.gold, notch = 2, flat = true })
		UI.icon(cell, relic.icon, relic.color, { "c", "c", 32, 32 })
		UI.tip(cell, "<b>" .. relic.name .. "</b>\nRare boss relic. " .. Items.describe({ id = relic.id, r = "Legendary", lv = 0 }))
		local new = (p.cleared[d.id] or 0) < diff.i
		if ph >= 90 then
			UI.text(a, ph >= 112 and #diff.rooms .. " rooms, then gear, coins, XP" .. (new and " and first-clear gems." or ".") or #diff.rooms .. " rooms" .. (new and ", first-clear gems" or ""), { 12, 73, -10, ph >= 112 and 34 or 17 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		end

		local b = UI.panel(main, { half + 8, y, half, ph }, {})
		UI.text(b, "POTION", { 12, 9, 120, 12 }, { font = "title", size = 9, color = Theme.gold })
		UI.text(b, "Optional, lasts one run", { 90, 7, -10, 16 }, { size = 14, align = "r", color = Theme.muted })
		local note = UI.text(b, "", { 12, 73, -10, ph >= 112 and 34 or 17 }, { size = 15, wrap = true, trunc = true, valign = "t", color = Theme.muted })
		local function potionNote()
			note.Text = potion and Materials.get(potion).name .. ": " .. Describe.hooks(Ability.parseHooks(Materials.get(potion).use.run)) or "Brew more on the Craft screen."
			if ph < 90 then
				note.Visible = false
			end
		end
		local buttons = {}
		for i, id in POTIONS do
			local m = Materials.get(id)
			local have = State.has(id)
			local pb = UI.button(b, { 10 + (i - 1) * 76, 28, 70, 42 }, { text = "", kind = potion == id and "primary" or "quiet", name = id, disabled = have == 0, why = "You have no " .. m.name .. ".", onClick = function()
				potion = potion ~= id and id or nil
				for other, ob in buttons do
					ob.set({ kind = potion == other and "primary" or "quiet" })
				end
				potionNote()
			end, tip = "<b>" .. m.name .. "</b>\n" .. Describe.hooks(Ability.parseHooks(m.use.run)) })
			UI.icon(pb.body, m.icon, m.color, { 5, "c", 28, 28 })
			UI.text(pb.body, tostring(have), { 34, 0, -6, 0 }, { size = 16, font = "bold", align = "c", stroke = 1.5 })
			buttons[id] = pb
		end
		potionNote()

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
			Screen.enter(d.id, difficulty, potion)
		end })
	end
	drawList()
	draw()
end

return Screen
