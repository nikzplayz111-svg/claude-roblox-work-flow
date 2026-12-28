--!strict
-- The duel arena: house teams, players on this server, trophies and prizes.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sfx = require(Client.Sfx)
local Sprite = require(Client.Sprite)
local Cards = require(Client.Cards)
local Arena = require(RS.Shared.Arena)
local Rarity = require(RS.Shared.Rarity)
local Characters = require(RS.CharacterData.Characters)
local Dungeons = require(RS.DungeonData.Dungeons)
local Items = require(RS.ItemData.Items)

local Screen = { title = "ARENA", song = "menu" }
local view = { prize = "coins" }

local function furthest(): number
	local best = 1
	for i, d in Dungeons.list do
		if Dungeons.isUnlocked(State.p.cleared, d.id, "Normal") then
			best = i
		end
	end
	return best
end

-- What a win pays, in words.
local function prizeText(tier: number): string
	if view.prize == "coins" then
		return UI.short(State.prize({ coins = Arena.coins(tier, furthest()) }).coins) .. " coins"
	end
	return Arena.tiers[tier].floor .. " or better " .. view.prize
end

local function showResult(duel: any)
	local r = duel.result
	local index, rank = Arena.rank(r.total)
	UI.modal({ title = duel.win and "VICTORY!" or "DEFEAT", w = 440, h = 330, edge = duel.win and Theme.gold or Theme.bad, titleColor = duel.win and Theme.gold or Theme.bad }, function(body, close)
		UI.text(body, (duel.win and "You beat " or "You lost to ") .. duel.foe .. ".", { 0, 0, 0, 20 }, { size = 18, font = "bold", align = "c" })
		if duel.win then
			Sfx.fanfare(6)
			UI.burst(body, 206, 60, Theme.gold, 30)
		end
		local y = 34
		if r.item then
			local cell = Cards.item(body)
			UI.at(cell.gui, { "c", y, 76, 76 })
			cell.set({ item = r.item })
			UI.text(body, Items.get(r.item.id).name, { 0, y + 80, 0, 18 }, { size = 17, font = "bold", align = "c", color = Rarity.get(r.item.r).color })
		elseif r.hero then
			local def = Characters.get(r.hero.id)
			local art = Sprite.label(body, {})
			UI.at(art, { "c", y - 6, 84, 84 })
			Sprite.character(art, def.look, "Normal", 0)
			UI.text(body, def.name .. ", " .. def.rarity .. " " .. def.category .. (r.hero.new and " (new!)" or ""), { 0, y + 80, 0, 18 }, { size = 16, font = "bold", align = "c", color = Rarity.get(def.rarity).color, trunc = true })
		elseif next(r.reward) then
			UI.text(body, duel.win and "YOU WON" or "FOR SHOWING UP", { 0, y + 6, 0, 14 }, { font = "title", size = 9, align = "c", color = Theme.muted })
			local holder = UI.frame(body, { "c", y + 34, 10, 40 })
			local w = Cards.bundle(holder, 0, 0, r.reward, { size = 36 })
			holder.Size = UDim2.fromOffset(w, 40)
			holder.Position = UDim2.new(0.5, -w / 2, 0, y + 34)
		else
			UI.text(body, duel.again and "You two already had a prize duel today. This one was for trophies." or "Today's prize duels are used up. This one was for trophies.", { 20, y + 10, -20, 50 }, { size = 16, align = "c", wrap = true, color = Theme.muted })
		end
		UI.icon(body, "trophy", rank.color, { 100, 146, 40, 40 })
		UI.text(body, (r.trophies >= 0 and "+" or "") .. r.trophies .. " trophies", { 150, 146, 200, 20 }, { size = 18, font = "bold", color = r.trophies >= 0 and Theme.good or Theme.bad })
		UI.text(body, rank.name .. ", " .. UI.short(r.total) .. " in total", { 150, 168, 220, 18 }, { size = 16, color = Theme.hex(rank.color) })
		if r.rankUp then
			UI.text(body, "NEW RANK: " .. Arena.ranks[index].name:upper() .. (r.reward.gems and "  +" .. r.reward.gems .. " gems" or ""), { 0, 200, 0, 16 }, { font = "title", size = 10, align = "c", color = Theme.gold })
		end
		UI.button(body, { "c", -0.01, 170, 40 }, { text = "OK", name = "DuelOk", kind = "primary", onClick = close })
	end)
end

function Screen.build(ctx: any, params: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.frame(root, { 0, 0, 0, 0 }, Theme.night)
	if params.result then
		local result = params.result
		params.result = nil
		task.delay(0.35, function()
			if ctx.alive() then
				showResult(result)
			end
		end)
	end
	local leftW = 236
	local left = UI.panel(root, { 10, 8, leftW, -8 }, { soft = true })
	local side = UI.frame(left, { 14, 12, -12, -12 })
	local main = UI.frame(root, { leftW + 18, 8, -10, -8 })
	local mw, mh = W - leftW - 28, H - 16
	local data: any = nil

	local function drawSide()
		UI.clear(side)
		local a = State.p.arena
		local _, rank, nextRank = Arena.rank(a.pts)
		UI.icon(side, "trophy", rank.color, { 0, 0, 54, 54 })
		UI.text(side, rank.name:upper(), { 62, 6, 0, 16 }, { font = "title", size = 11, color = Theme.hex(rank.color) })
		UI.text(side, UI.short(a.pts) .. " trophies", { 62, 26, 0, 18 }, { size = 16, font = "bold" })
		if nextRank then
			UI.bar(side, { 0, 60, 0, 18 }, Theme.hex(nextRank.color), (a.pts - rank.at) / (nextRank.at - rank.at), { text = nextRank.at - a.pts .. " to " .. nextRank.name })
		end
		UI.text(side, "Won " .. a.wins .. ", lost " .. a.losses, { 0, 84, 0, 18 }, { size = 15, color = Theme.muted })
		UI.text(side, "PRIZE DUELS TODAY", { 0, 112, 0, 12 }, { font = "title", size = 8, color = Theme.gold })
		local left_ = Arena.DAILY_PRIZES - a.used
		for i = 1, Arena.DAILY_PRIZES do
			UI.icon(side, "gift", i <= left_ and 0xE0506A or 0x3D3557, { (i - 1) * 32, 128, 28, 28 })
		end
		UI.text(side, left_ > 0 and left_ .. (left_ == 1 and " more duel pays a prize." or " more duels pay a prize.") or "All claimed. Duels still give trophies.", { 0, 160, 0, 18 }, { size = 14, color = Theme.muted, trunc = true })
		if mh > 330 then
			UI.text(side, "Everyone fights at level " .. Arena.LEVEL .. ", so gear, skills and teamwork decide. You never lose heroes, items or coins here.", { 0, 186, 0, 76 }, { size = 14, wrap = true, valign = "t", color = Theme.info })
		end
		UI.text(side, "TEAM POWER", { 0, -52, 120, 14 }, { font = "title", size = 8, color = Theme.gold })
		UI.text(side, data and UI.short(data.power) or "...", { 0, -48, 0, 20 }, { size = 18, font = "bold", align = "r" })
		UI.button(side, { 0, -0.01, 0, 38 }, { text = "CHANGE TEAM", size = 9, kind = "plain", onClick = function()
			App.go("Team")
		end })
	end

	local function draw()
		drawSide()
		UI.clear(main)
		-- what you play for
		UI.text(main, "PLAY FOR", { 0, 0, 110, 38 }, { font = "title", size = 10, color = Theme.gold })
		local pw = (mw - 116) / 3
		for i, prize in Arena.prizes do
			UI.button(main, { 116 + (i - 1) * pw, 0, pw - 6, 38 }, { text = prize.name:upper(), size = 9, icon = prize.icon, iconColor = prize.color, name = "Prize" .. prize.id, kind = view.prize == prize.id and "primary" or "quiet", textColor = view.prize ~= prize.id and Theme.text or nil, onClick = function()
				view.prize = prize.id
				draw()
			end })
		end
		if not data then
			UI.text(main, "Finding opponents...", { 0, 100, 0, 20 }, { align = "c", size = 17, color = Theme.muted })
			return
		end
		-- house teams
		UI.text(main, "HOUSE TEAMS", { 0, 50, 200, 14 }, { font = "title", size = 9, color = Theme.gold })
		UI.text(main, "Computer opponents, made for you", { 130, 48, 300, 18 }, { size = 14, color = Theme.muted })
		UI.button(main, { -0.01, 44, 110, 26 }, { text = "NEW TEAMS", size = 8, kind = "quiet", onClick = function()
			local ok, r = State.request("duel.open", { fresh = true })
			if ok and ctx.alive() then
				data = r
				draw()
			end
		end })
		local cw = mw / 3
		local ch = math.clamp(mh - 76 - 112, 150, 190)
		for t, rival in data.rivals do
			local tier = Arena.tiers[t]
			local box = UI.panel(main, { (t - 1) * cw, 74, cw - 6, ch }, { edge = Theme.hex(tier.color) })
			UI.text(box, rival.name, { 10, 8, -72, 18 }, { size = 16, font = "bold", trunc = true })
			UI.text(box, tier.name, { -9, 8, 80, 18 }, { size = 14, font = "bold", align = "r", color = Theme.hex(tier.color) })
			local s = math.min((cw - 24) / 5, 46)
			for i, h in rival.heroes do
				local def = Characters.get(h.id)
				local tile = UI.frame(box, { 9 + (i - 1) * s, 30, s - 3, s }, Rarity.get(def.rarity).dark, { ClipsDescendants = true })
				local art = Sprite.label(tile, {})
				UI.at(art, { "c", 2, s - 4, s - 4 })
				Sprite.character(art, def.look, h.v, h.ev, nil, true)
				UI.tip(tile, "<b>" .. def.name .. "</b>\n" .. def.rarity .. " " .. def.role .. ", " .. def.category)
			end
			UI.text(box, data.power == 0 and "Pick your team first" or "Power " .. UI.short(data.power * tier.power), { 10, ch - 66 - (ch >= 150 and 18 or 0), -10, 16 }, { size = 15, color = tier.power > 1 and Theme.bad or tier.power < 1 and Theme.good or Theme.text })
			if ch >= 150 then
				UI.text(box, "Win: " .. prizeText(t), { 10, ch - 66, -8, 16 }, { size = 14, color = Theme.gold, trunc = true })
			end
			UI.button(box, { 8, ch - 45, cw - 22, 38 }, { text = "FIGHT", name = "Fight" .. t, kind = "good", tip = "Win: " .. prizeText(t) .. ", +" .. tier.trophies .. " trophies", disabled = data.power == 0, why = "Put someone on your team first.", onClick = function()
				local ok, r = State.request("duel.house", { tier = t, prize = view.prize })
				if ok then
					App.go("Battle", { duel = r.duel })
				end
			end })
		end
		-- real players
		local y = 74 + ch + 8
		UI.text(main, "PLAYERS HERE", { 0, y, 200, 14 }, { font = "title", size = 9, color = Theme.gold })
		local list = UI.scroll(main, { 0, y + 20, 0, 0 }, { auto = false })
		if #data.players == 0 then
			UI.text(list, "Nobody else is on this server right now. When someone joins you can challenge them here.", { 0, 0, -12, 40 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		end
		for i, other in data.players do
			local row = UI.panel(list, { 0, (i - 1) * 46, mw - 14, 42 }, { color = Theme.raised, notch = 2 })
			local _, rank = Arena.rank(other.trophies)
			UI.icon(row, "trophy", rank.color, { 8, "c", 28, 28 })
			Cards.name(row, other.name, { 44, 0, mw * 0.32, 0 }, { size = 16, font = "bold", trunc = true }, other.iron)
			UI.text(row, "Power " .. UI.short(other.power), { mw * 0.42, 0, 130, 0 }, { size = 15, color = Theme.muted })
			local why = other.empty and "They have no team yet." or other.busy and "They are in a dungeon." or nil
			UI.button(row, { -8, 4, 150, 34 }, { text = why and (other.empty and "NO TEAM" or "BUSY") or "CHALLENGE", size = 9, name = "Challenge", kind = other.met and "plain" or "good", tip = other.met and "You already had today's prize duel. This one is for trophies." or "Win: " .. prizeText(Arena.LIVE_TIER), disabled = why ~= nil, why = why, onClick = function()
				if State.request("duel.ask", { id = other.id, prize = view.prize }) then
					UI.toast("Challenge sent to " .. other.name .. ".", "good", "trophy", 0xF2BE2E)
				end
			end })
		end
		list.CanvasSize = UDim2.fromOffset(0, #data.players * 46)
	end
	draw()
	task.spawn(function()
		-- players come and go, so look again now and then
		while ctx.alive() do
			local ok, r = State.request("duel.open", {}, data ~= nil)
			if not ctx.alive() then
				return
			elseif ok then
				local before = data and #data.players or -1
				data = r
				if before ~= #r.players or before > 0 then
					draw()
				end
			end
			task.wait(8)
		end
	end)
	ctx.listen(function(changed)
		if changed.arena or changed.teams then
			drawSide()
		end
	end)
end

return Screen
