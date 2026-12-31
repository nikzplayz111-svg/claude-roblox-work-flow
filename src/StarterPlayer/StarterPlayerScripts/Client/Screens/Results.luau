--!strict
-- After a run: loot, levels and who did what.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sfx = require(Client.Sfx)
local Sprite = require(Client.Sprite)
local Cards = require(Client.Cards)
local Reveal = require(Client.Reveal)
local SpriteArt = require(RS.UIAssets.SpriteArt)
local Dungeons = require(RS.DungeonData.Dungeons)
local Characters = require(RS.CharacterData.Characters)
local Items = require(RS.ItemData.Items)
local Fit = require(RS.Shared.Fit)
local Rarity = require(RS.Shared.Rarity)
local CasesData = require(RS.CaseData.Cases)
local Raids = require(RS.DungeonData.Raids)
local Config = require(RS.Shared.Config)

local Screen = { title = "RESULTS", song = "menu" }

-- Epic or better gear is shown off one piece at a time, the best last. Yields.
local function showOff(ctx: any, items: { any })
	local best = {}
	for _, item in items do -- sorted, best first
		if #best < 3 and Rarity.index(item.r) >= Reveal.FROM then
			table.insert(best, 1, item)
		end
	end
	if #best == 0 or State.p.settings.skip then
		return
	end
	local layer = UI.frame(UI.overlayLayer, { 0, 0, 0, 0 }, Theme.night, { Name = "Loot" })
	local _, world = Reveal.backdrop(layer, Rarity.get(best[1].r).color)
	local stage = UI.frame(layer, { 0, 0, 0, 0 })
	local show: any = { skip = false, dead = false, world = world }
	local shield = UI.new("TextButton", layer, { At = { 0, 0, 0, 0 }, BackgroundTransparency = 1, Text = "", Selectable = false, ZIndex = 50 })
	shield.Activated:Connect(function()
		show.skip = true
	end)
	ctx.track(function()
		show.dead = true
		layer:Destroy()
	end)
	-- a chest shakes itself open
	local W, H = UI.W, UI.H
	local spot = { W / 2 - 84, H / 2 - 84, 168, 168 }
	local chest: GuiObject
	if world then
		chest = UI.frame(stage, spot)
		world.figure(chest, "chest", SpriteArt.icon("chest", 0xC9603A), 168, { deep = 9, turn = function()
			return math.sin(world.time * 2) * 24
		end })
	else
		chest = UI.icon(stage, "chest", 0xC9603A, spot)
	end
	UI.text(stage, "RARE LOOT!", { 0, H * 0.18, 0, 24 }, { font = "title", size = 18, align = "c", color = Theme.gold, stroke = 3 })
	for i = 1, 14 do
		chest.Rotation = UI.motion and (i % 2 == 0 and 1 or -1) * i * 0.8 or 0
		if i % 3 == 0 then
			Sfx.play("shake", 0.8 + i * 0.06)
			UI.burst(stage, W / 2, H / 2, Theme.gold, 5, 240)
			if world then
				world.wave(W / 2, H * 0.7, Theme.gold, 200 + i * 20, 0.6)
			end
		end
		if not Reveal.wait(show, 0.05) then
			break
		end
	end
	for _, item in best do
		if show.dead then
			return
		end
		show.skip = false
		local def, rarity = Items.get(item.id), Rarity.get(item.r)
		Reveal.play(show, stage, {
			tier = rarity.i, color = rarity.color, dark = rarity.dark, rarity = item.r, name = def.name, line = def.unique and def.slot .. "  |  1 in 40,000" or def.slot .. "  |  Dungeon loot",
			grid = function()
				return "item" .. def.icon .. tostring(def.color), SpriteArt.icon(def.icon, Sprite.number(def.color))
			end,
			draw = function(label: ImageLabel, dark: boolean)
				Sprite.icon(label, def.icon, dark and 0x1A1022 or def.color)
			end,
		})
	end
	layer:Destroy()
end

function Screen.build(ctx: any, params: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.wall(root)
	local r = params.results
	local dungeon = Dungeons.get(r.dungeon)
	local won = r.outcome == "won"
	local infinity, raid = r.mode == "infinity", r.mode == "raid" and Raids.byId[r.raid] or nil
	local title = raid and won and "RAID CLEARED!" or won and "DUNGEON CLEARED!" or infinity and (r.newBest and "NEW RECORD: FLOOR " .. r.best .. "!" or "YOU MADE IT TO FLOOR " .. r.rooms) or r.outcome == "left" and "YOU LEFT THE DUNGEON" or "DEFEATED"
	local gold = won or infinity and r.newBest
	UI.text(root, title, { 0, 10, 0, 24 }, { font = "title", size = 18, align = "c", color = gold and Theme.gold or (infinity or r.outcome == "left") and Theme.info or Theme.bad, stroke = 3 })
	local where = infinity and string.format("Infinity Dungeon   Floors cleared %d   Best %d", math.max(r.rooms - r.from + 1, 0), r.best) or string.format("%s   Rooms %d/%d", raid and raid.name or dungeon.name .. ", " .. r.difficulty, r.rooms, r.total)
	UI.text(root, string.format("%s   Foes beaten %d   Time %d:%02d", where, r.kills, math.floor(r.time / 60), r.time % 60), { 0, 36, 0, 18 }, { size = 16, align = "c", color = Theme.muted })

	local bodyH = H - 62 - 58
	local lw = math.floor((W - 28) * 0.42)
	local loot = UI.panel(root, { 10, 60, lw, bodyH }, { soft = true })
	UI.text(loot, "LOOT", { 14, 12, 100, 14 }, { font = "title", size = 11, color = Theme.gold })
	local fresh = {}
	if r.stars then
		for i, s in Dungeons.stars do
			local got = bit32.band(r.stars.now, s.bit) ~= 0
			local art = UI.icon(loot, "star", got and 0xF2BE2E or 0x4A4168, { lw - 100 + (i - 1) * 29, 6, 26, 26 })
			UI.tip(art, "<b>" .. s.name .. "</b>\n" .. s.text)
			if got and bit32.band(r.stars.had, s.bit) == 0 then
				table.insert(fresh, { art = art, star = s })
			end
		end
		UI.text(loot, "STARS", { lw - 172, 12, 66, 14 }, { font = "title", size = 9, align = "r", color = Theme.muted })
	end
	local bundle = table.clone(r.loot.mats)
	bundle.coins, bundle.tokens, bundle.gems, bundle.essence = r.loot.coins, r.loot.tokens, r.loot.gems, r.loot.essence
	bundle.xp = r.loot.xp
	local scroll = UI.scroll(loot, { 12, 34, -8, -10 }, { auto = false })
	Cards.bundle(scroll, 0, 0, bundle, { width = lw - 40, gap = 12 })
	local n = 0
	local width = 0
	local rows = 1
	for _, key in Cards.sortedKeys(bundle) do
		local w = 24 + 5 + #UI.short(bundle[key]) * 8.2 + 12
		if width > 0 and width + w > lw - 40 then
			width, rows = 0, rows + 1
		end
		width += w
		n += 1
	end
	local y = rows * 28 + 8
	table.sort(r.loot.items, function(a, b)
		return Rarity.index(a.r) > Rarity.index(b.r)
	end)
	local per = math.max(math.floor((lw - 36) / 62), 1)
	-- which pieces beat what the team wears now
	local uids, insts = {}, {}
	for _, uid in State.p.teams[State.p.team].slots do
		if State.p.chars[uid] then
			table.insert(uids, uid)
			table.insert(insts, State.p.chars[uid])
		end
	end
	local gainOf = Fit.scorer(insts, State.p.items)
	local better = 0
	for i, item in r.loot.items do
		local cell = Cards.item(scroll, function()
			if item.uid and State.p.items[item.uid] then
				App.go("Bag", { uid = item.uid })
			end
		end)
		cell.gui.Position = UDim2.fromOffset((i - 1) % per * 62, y + math.floor((i - 1) / per) * 62)
		cell.gui.Size = UDim2.fromOffset(57, 57)
		local mine = item.uid and State.p.items[item.uid]
		local gain, who = nil, nil
		if mine and not State.wearer(item.uid) then
			gain, who = gainOf(mine)
		end
		local good = gain ~= nil and gain > 0
		better += good and 1 or 0
		cell.set({ item = item, better = good })
		UI.tip(cell.gui:FindFirstChild("Hit"), "<b>" .. Items.get(item.id).name .. "</b>\n" .. item.r .. " " .. Items.get(item.id).slot .. (good and "\nBetter than what " .. Characters.get(State.p.chars[uids[who] ].id).name .. " wears now: +" .. UI.short(gain) .. " power." or "") .. (item.sold and "\nSold: your bag was full." or ""))
	end
	if #r.loot.items == 0 then
		UI.text(scroll, "No gear this time.", { 0, y, 200, 20 }, { size = 15, color = Theme.muted })
	end
	y += math.ceil(#r.loot.items / per) * 62 + 4
	if better > 0 then
		UI.text(scroll, better == 1 and "One piece makes your team stronger. Tap it to put it on." or better .. " pieces make your team stronger. Tap one to put it on.", { 0, y, lw - 40, 34 }, { size = 15, wrap = true, valign = "t", color = Theme.good })
		y += 36
	end
	if r.soldOverflow then
		UI.text(scroll, "Bag full: some gear was sold for " .. UI.short(r.soldOverflow) .. " coins.", { 0, y, lw - 40, 34 }, { size = 15, wrap = true, color = Theme.gold })
		y += 36
	end
	scroll.CanvasSize = UDim2.fromOffset(0, y + 6)

	-- performance
	local perf = UI.panel(root, { lw + 18, 60, -10, bodyH }, { soft = true })
	local pw = W - lw - 28
	UI.text(perf, "TEAM", { 14, 12, 100, 14 }, { font = "title", size = 11, color = Theme.gold })
	local cols = { { "Healing", -150 }, { "Taken", -78 }, { "Kills", -14 } }
	UI.text(perf, "Damage", { 172, 11, 80, 16 }, { size = 14, color = Theme.muted })
	for _, c in cols do
		UI.text(perf, c[1], { c[2], 11, 64, 16 }, { size = 14, align = "r", color = Theme.muted })
	end
	local most, best = 1, nil
	for _, t in r.team do
		if t.dealt + t.healed > most then
			most, best = t.dealt + t.healed, t
		end
	end
	local top = 1
	for _, t in r.team do
		top = math.max(top, t.dealt)
	end
	local rh = math.min((bodyH - 44) / 5, 58)
	for i, t in r.team do
		local def = Characters.get(t.id)
		local row = UI.frame(perf, { 12, 32 + (i - 1) * rh, -12, rh - 4 }, Theme.raised)
		local s = math.min(rh - 6, 48)
		local art = Sprite.label(row, {})
		UI.at(art, { 4, "c", s, s })
		Sprite.character(art, def.look, t.v, t.ev)
		local tight = rh < 44
		local line2 = tight and 14 or 20
		UI.text(row, def.name, { 58, tight and 0 or 3, 190, 16 }, { size = 15, font = "bold", trunc = true, color = Rarity.get(def.rarity).color })
		if t.levels > 0 then
			UI.text(row, "Lv" .. t.lv .. " (+" .. t.levels .. ")", { 58, line2, 100, 16 }, { size = 15, font = "bold", color = Theme.good })
		else
			UI.text(row, "Lv" .. t.lv, { 58, line2, 100, 16 }, { size = 15, color = Theme.muted })
		end
		if t == best then
			UI.icon(row, "crown", 0xF2BE2E, { 134, line2 - 3, 18, 18 })
		end
		local barX = 160
		UI.bar(row, { barX, line2, pw - 24 - barX - 216, tight and 14 or 16 }, Theme.hex(0xE0803A), t.dealt / top, { text = UI.short(t.dealt), size = 14 })
		UI.text(row, UI.short(t.healed), { -138, 0, 64, 0 }, { size = 15, align = "r", color = Theme.good })
		UI.text(row, UI.short(t.taken), { -66, 0, 64, 0 }, { size = 15, align = "r" })
		UI.text(row, tostring(t.kills), { -6, 0, 44, 0 }, { size = 15, align = "r" })
	end

	-- what next
	local canGoOn = nil
	if won and not r.mode then
		canGoOn = dungeon.land and Dungeons.byId[dungeon.land].hidden[dungeon.nr + 1] or not dungeon.land and Dungeons.list[dungeon.i + 1] or nil
	end
	local bw = math.min((W - 40) / 3, 230)
	local x0 = W / 2 - (bw * 3 + 16) / 2
	UI.button(root, { x0, -10, bw, 42 }, { text = "HOME", name = "ResultsHome", kind = "quiet", onClick = function()
		App.go("Home")
	end })
	UI.button(root, { x0 + bw + 8, -10, bw, 42 }, { text = "AGAIN", kind = "plain", onClick = function()
		if infinity then
			App.screen("Infinity").enter(r.from)
		elseif raid then
			App.go("Raids", { id = r.raid })
		else
			App.screen("Dungeons").enter(r.dungeon, r.difficulty)
		end
	end })
	if won and canGoOn and r.firstClear and r.difficulty == "Normal" then
		UI.button(root, { x0 + 2 * (bw + 8), -10, bw, 42 }, { text = "NEXT DUNGEON", kind = "good", onClick = function()
			App.go("Dungeons", { id = canGoOn.id })
		end })
	else
		UI.button(root, { x0 + 2 * (bw + 8), -10, bw, 42 }, { text = infinity and "LEADERBOARD" or won and (raid and "RAIDS" or "DUNGEONS") or "GROW STRONGER", kind = won and "good" or "primary", onClick = function()
			App.go(infinity and "Boards" or won and (raid and "Raids" or "Dungeons") or "Characters", infinity and { tab = "infinity" } or nil)
		end })
	end

	if not params.seen then
		params.seen = true
		task.spawn(function()
		showOff(ctx, r.loot.items)
		if not ctx.alive() then
			return
		end
		if gold then
			Sfx.fanfare(7)
			UI.burst(root, W / 2, 20, Theme.gold, 40, 300)
			for _, f in fresh do
				if not ctx.alive() then
					return
				end
				local pop = UI.new("UIScale", f.art, { Scale = 2 })
				UI.tween(pop, 0.35, { Scale = 1 }, Enum.EasingStyle.Bounce)
				Sfx.play("claim", 1.1)
				UI.toast("New star: " .. f.star.name .. ". +" .. Dungeons.starGems(dungeon) .. " gems", "gold", "star", 0xF2BE2E)
				task.wait(0.3)
			end
			if not r.mode and r.firstClear and r.difficulty == "Normal" then
				if canGoOn then
					UI.toast((dungeon.land and "The way goes deeper: " or "New dungeon: ") .. canGoOn.name, "gold", "door", 0x8E99B0)
				end
				if dungeon.hidden then
					UI.toast("You found a hidden dungeon: " .. dungeon.hidden[1].name, "gold", "map", 0xC9A66B)
				elseif dungeon.land and not canGoOn then
					UI.toast("You found everything behind the " .. Dungeons.byId[dungeon.land].name .. ".", "gold", "map", 0xC9A66B)
				end
				for _, case in CasesData.list do
					if case.unlock == r.dungeon then
						UI.toast("New case: " .. case.name, "gold", "chest", case.color)
					end
				end
			end
		elseif not won then
			task.delay(0.6, function()
				if ctx.alive() and r.outcome == "lost" then
					local grit = not r.mode and State.p.grit[r.dungeon .. ":" .. r.difficulty] or 0
					if grit > 0 then
						UI.toast("Second wind! Your team gets +" .. grit * Config.GRIT_BONUS .. "% damage and HP here next time.", "good", "heart", 0xFF6B8A)
					elseif not infinity then
						UI.toast("Tip: level up, equip gear, or fill every team place.", "info")
					end
				end
			end)
		end
		end)
	end
end

return Screen
