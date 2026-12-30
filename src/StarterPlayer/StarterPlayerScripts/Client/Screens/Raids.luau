--!strict
-- Raids: pick one from the list, gather a group, start.
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Client = script.Parent.Parent
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Scene = require(Client.Scene)
local Sprite = require(Client.Sprite)
local Social = require(Client.Social)
local Cards = require(Client.Cards)
local LootList = require(Client.LootList)
local Dungeons = require(RS.DungeonData.Dungeons)
local Raids = require(RS.DungeonData.Raids)
local Ironman = require(RS.Shared.Ironman)
local Enemies = require(RS.DungeonData.Enemies)
local WeekBoss = require(RS.DungeonData.WeekBoss)
local Describe = require(RS.AbilityData.Describe)

local Screen = { title = "RAIDS", song = "menu" }

local function face(parent: Instance, id: number, at: { any })
	UI.new("ImageLabel", parent, { At = at, BackgroundTransparency = 1, Image = id > 0 and "rbxthumb://type=AvatarHeadShot&id=" .. id .. "&w=60&h=60" or "" })
end

-- Who can come along: people on this server, and Roblox friends who are somewhere else.
local function invite()
	local ok, r = State.request("raid.people")
	if not ok then
		return
	end
	UI.modal({ title = "INVITE TO YOUR RAID", w = 480, h = 380 }, function(body)
		UI.button(body, { 0, 0, 0, 44 }, { text = "INVITE ROBLOX FRIENDS", name = "InviteFriends", size = 11, kind = "good", icon = "team", iconColor = 0xF6F0DE, iconSize = 24, onClick = Social.inviteFriends })
		UI.text(body, "They get a message on Roblox and join your group.", { 2, 48, -2, 18 }, { size = 14, color = Theme.muted, trunc = true })
		UI.text(body, "ON THIS SERVER", { 2, 78, -2, 14 }, { font = "title", size = 9, color = Theme.gold })
		local scroll = UI.scroll(body, { 0, 98, 0, 0 }, { auto = false })
		for i, other in r.players do
			local row = UI.panel(scroll, { 0, (i - 1) * 48, 438, 44 }, { color = Theme.raised, notch = 2, flat = true })
			face(UI.panel(row, { 5, "c", 34, 34 }, { color = Theme.slot, notch = 2, flat = true }), other.id, { 2, 2, -2, -2 })
			Cards.name(row, other.name, { 48, other.why and 4 or 0, -124, other.why and 20 or 0 }, { size = 16, font = "bold", trunc = true }, other.iron)
			if other.why then
				UI.text(row, other.why, { 48, 23, -124, 17 }, { size = 14, color = Theme.muted, trunc = true })
			end
			local b: any
			b = UI.button(row, { -5, "c", 108, 34 }, { text = "INVITE", name = "InviteOne", size = 9, kind = "good", disabled = other.why ~= nil, why = other.why, onClick = function()
				if State.request("raid.invite", { id = other.id }) then
					b.set({ text = "SENT", disabled = true })
				end
			end })
		end
		scroll.CanvasSize = UDim2.fromOffset(0, #r.players * 48)
		if #r.players == 0 then
			UI.text(scroll, "Nobody else is here right now.", { 0, 14, 438, 24 }, { size = 16, align = "c", color = Theme.muted })
		end
	end)
end

local function teamLevel(p: any): number
	local levels, n = 0, 0
	for _, uid in p.teams[p.team].slots do
		if p.chars[uid] then
			levels += p.chars[uid].lv
			n += 1
		end
	end
	return levels / math.max(n, 1)
end

function Screen.build(ctx: any, params: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.wall(root)
	local p = State.p
	local small = H < 450
	local groups: { any } = {}
	local selected = Raids.byId[Social.group and Social.group.raid or params and params.id or ""]
	if not selected then
		-- the deepest open one your heroes are ready for
		local level = teamLevel(p)
		for _, raid in Raids.list do
			if Raids.isUnlocked(p.cleared, raid.id) and raid.level <= level + 4 then
				selected = raid
			end
		end
		selected = selected or Raids.list[1]
	end

	-- the guild raid is not in the list: other places every week, as strong as your team
	if selected.id == "guild" then
		selected = Raids.guild(WeekBoss.week(), teamLevel(p))
	end

	local listW = 236
	local list = UI.scroll(root, { 10, 8, listW, -8 }, { auto = false })
	local mx, mw = listW + 18, W - listW - 28
	local bannerH = small and 108 or math.clamp(math.floor(H * 0.29), 130, 170)
	local infoH = small and 84 or 112
	local top = UI.frame(root, { mx, 8, -10, bannerH + infoH + 6 })
	local bottom = UI.panel(root, { mx, bannerH + infoH + 22, -10, -8 }, { soft = true })
	local bh = H - bannerH - infoH - 30
	local rowH = 52
	local rows: { [string]: any } = {}
	local drawTop: () -> ()
	local draw: () -> ()

	local function drawList()
		UI.clear(list)
		for i, raid in Raids.list do
			local open = Raids.isUnlocked(p.cleared, raid.id)
			local on = selected.id == raid.id
			local b = UI.button(list, { 0, (i - 1) * rowH, listW - 12, rowH - 4 }, { text = "", name = raid.id, kind = on and "primary" or "quiet", onClick = function()
				if selected.id ~= raid.id then
					selected = raid
					drawList()
					drawTop()
					draw()
				end
			end })
			local ink = on and Theme.ink or open and Theme.text or Theme.muted
			UI.icon(b.body, open and raid.icon or "lock", open and raid.color or 0x8E99B0, { 7, "c", 32, 32 })
			UI.text(b.body, raid.name, { 46, 4, -6, 19 }, { size = 15, font = "bold", color = ink, trunc = true })
			UI.text(b.body, "Level " .. raid.level, { 46, 23, 90, 16 }, { size = 14, color = on and ink or Theme.muted })
			local wins = p.raids[raid.id] or 0
			if wins > 0 then
				UI.icon(b.body, "check", on and 0x120D22 or 0x74DB74, { -34, 22, 18, 18 })
				UI.text(b.body, UI.short(wins), { -8, 23, 24, 16 }, { size = 14, font = "bold", align = "r", color = ink })
			end
			rows[raid.id] = b
		end
		list.CanvasSize = UDim2.fromOffset(0, #Raids.list * rowH)
	end

	function drawTop()
		UI.clear(top)
		local raid = selected
		local open = Raids.isUnlocked(p.cleared, raid.id)
		-- the three wings side by side, each with its boss
		local frame = UI.panel(top, { 0, 0, 0, bannerH }, { edge = Theme.hex(raid.color) })
		local art = UI.frame(frame, { 3, 3, -3, -3 }, nil, { ClipsDescendants = true, ZIndex = 2 })
		local ww, ah = math.ceil((mw - 6) / 3), bannerH - 6
		for i, id in raid.wings do
			local d = Dungeons.get(id)
			local part = UI.frame(art, { (i - 1) * ww, 0, ww, ah }, nil, { ClipsDescendants = true })
			Scene.build(part, ww, ah, d, 0.65, true)
			if i > 1 then
				UI.frame(part, { 0, 0, 3, 0 }, Theme.ink, { ZIndex = 9 })
			end
			local boss = Enemies.get(d.boss)
			local s = small and 60 or 72
			local seen = open and ((p.stats["clear:" .. id] or 0) > 0 or (p.raids[raid.id] or 0) > 0)
			local pic = Sprite.label(part, { ZIndex = 8 })
			UI.at(pic, { "c", ah - s - (small and 4 or 10), s, s })
			Sprite.character(pic, boss.look, "Normal", 0, not seen and "silhouette" or nil, true)
			UI.tip(pic, "<b>" .. (seen and boss.name or "Unknown boss") .. "</b>\nWaits at the end of the " .. ({ "first", "second", "last" })[i] .. " wing.")
		end
		UI.text(art, raid.name:upper(), { 12, 9, -12, 18 }, { font = "title", size = 14, color = Theme.gold, stroke = 3, z = 10 })
		UI.text(art, raid.desc, { 12, small and 27 or 32, -12, 18 }, { size = 16, font = "bold", stroke = 1.5, z = 10, trunc = true })

		-- rule, what it pays best, the prize
		local info = UI.panel(top, { 0, bannerH + 6, 0, infoH }, {})
		local pw = 214
		local best = raid.id == "guild" and "guild chests" or not raid.pay.coins and Dungeons.bestFor(raid) or nil
		local coins = math.round(raid.coins * (p.iron and Ironman.SHARE or 1) / 100) * 100
		local lines: { { any } } = {
			{ "FIGHTS", #raid.rooms .. " rooms, " .. Raids.MIN_FOES .. " to " .. Raids.MAX_FOES .. " enemies each", Theme.info },
			{ "PAYS", "About " .. UI.short(coins) .. " coins" .. (best and ", " .. best or ""), Theme.good },
			{ "RULE", raid.rule and table.concat(Dungeons.ruleText(raid, Describe.hooks), " ") or "None", Theme.bad },
		}
		for i, line in lines do
			local y = 8 + (i - 1) * 24
			UI.text(info, line[1], { 12, y, 70, 18 }, { size = 14, font = "bold", color = line[3] })
			-- the rule may need a second and a third line
			local text = UI.text(info, line[2], { 84, y, -(pw + 12), i == 3 and not small and 50 or 18 }, { size = 15, trunc = true, wrap = i == 3 and not small, valign = i == 3 and "t" or nil })
			if i == 3 then
				UI.tip(text, "<b>Rule of this raid</b>\n" .. line[2])
			end
		end
		local prize = raid.prize and LootList.prize(raid) or { tint = Theme.info, icon = "banner", color = raid.color, name = "Guild chest", rarity = "every week", tip = "<b>Guild raid</b>\nThe first win each day pays the most, and fills the weekly chests of your guild." }
		local cell = UI.panel(info, { -8, 7, pw - 6, small and 32 or 48 }, { color = Theme.slot, edge = prize.tint, notch = 2, flat = true })
		UI.icon(cell, prize.icon, prize.color, { 5, "c", small and 24 or 36, small and 24 or 36 })
		UI.text(cell, prize.name, { small and 34 or 48, small and 0 or 5, -4, small and 0 or 19 }, { size = 14.5, font = "bold", color = prize.tint, trunc = true })
		if not small then
			UI.text(cell, raid.prize and "Raid prize, " .. prize.rarity or "Fills up with every win", { 48, 25, -4, 16 }, { size = 13.5, color = Theme.muted, trunc = true })
		end
		UI.tip(cell, prize.tip)
		UI.button(info, { -8, -7, pw - 6, small and 34 or 40 }, { text = "SEE ALL LOOT", name = "Loot", size = 9, icon = "chest", iconColor = 0xF2BE2E, iconSize = 24, kind = "plain", onClick = function()
			LootList.raid(raid)
		end })
	end

	-- the group you are in: four places, open ones invite
	local function drawGroup(group: any)
		local raid = Raids.byId[group.raid]
		local mine = group.leader == Players.LocalPlayer.UserId
		UI.text(bottom, "YOUR GROUP: " .. raid.name:upper(), { 16, 12, -16, 14 }, { font = "title", size = 10, color = Theme.gold, trunc = true })
		local n = #group.members
		local sw = math.floor((mw - 32 - 3 * 8) / Raids.MAX_PLAYERS)
		local tight = bh < 160 -- a phone: the text goes beside the buttons
		local ty = tight and 28 or 34
		local sh = tight and math.clamp(bh - 84, 44, 52) or math.clamp(bh - 100, 52, 84)
		for i = 1, Raids.MAX_PLAYERS do
			local m = group.members[i]
			local at = { 16 + (i - 1) * (sw + 8), ty, sw, sh }
			if m then
				local tile = UI.panel(bottom, at, { color = Theme.slot, edge = m.id == group.leader and Theme.gold or nil, notch = 2, flat = true })
				local s = math.min(sh - 12, 48)
				face(tile, m.id, { 6, "c", s, s })
				Cards.name(tile, m.name, { s + 14, sh / 2 - 19, -4, 19 }, { size = 15, font = "bold", trunc = true }, m.iron)
				UI.text(tile, m.id == group.leader and "Leader" or "Ready", { s + 14, sh / 2, -4, 17 }, { size = 14, color = m.id == group.leader and Theme.gold or Theme.good })
			else
				UI.button(bottom, at, { text = "INVITE", name = "Invite" .. i, size = 9, icon = "plus", iconColor = 0x74DB74, iconSize = 20, kind = "quiet", onClick = invite })
			end
		end
		UI.text(bottom, n == 1 and "Everyone brings 4 heroes. Alone, a hired team helps you." or n .. " players, 4 heroes each. More players, stronger enemies.", tight and { 16, -8, mw - 350, 40 } or { 16, 40 + sh, -16, 18 }, { size = 14.5, color = Theme.muted, wrap = tight, trunc = true })
		UI.button(bottom, { -14, tight and -6 or -10, 190, 44 }, { text = mine and "START RAID" or "WAITING", name = "StartRaid", kind = "good", disabled = not mine, why = "The leader starts the raid.", onClick = function()
			State.request("raid.start")
		end })
		UI.button(bottom, { -212, tight and -6 or -10, 110, 44 }, { text = "LEAVE", name = "QuitRaid", size = 11, kind = "quiet", sound = "back", onClick = function()
			if State.request("raid.quit") then
				Social.setGroup(nil)
			end
		end })
	end

	-- no group yet: start one here, or join one
	local function drawOpen()
		local raid = selected
		local open = Raids.isUnlocked(p.cleared, raid.id)
		local bw = 218
		UI.button(bottom, { -14, "c", bw, 56 }, { text = open and "MAKE A GROUP" or "LOCKED", name = "Raid" .. raid.id, size = 11, icon = not open and "lock" or nil, iconColor = 0x8E99B0, kind = "good", disabled = not open, why = "Clear " .. Dungeons.get(raid.unlock).name .. " first.", onClick = function()
			local ok, r = State.request("raid.create", { raid = raid.id })
			if ok then
				Social.setGroup(r.mine)
			end
		end })
		UI.text(bottom, open and "Invite friends or go alone" or "Clear " .. Dungeons.get(raid.unlock).name .. " first", { -14, bh / 2 + 32, bw, 18 }, { size = 14, align = "c", color = Theme.muted, trunc = true })
		local lw = mw - bw - 44
		UI.text(bottom, "GROUPS TO JOIN", { 16, 12, lw, 14 }, { font = "title", size = 10, color = Theme.gold })
		if #groups == 0 then
			UI.text(bottom, "None right now. Make a group and everyone here gets a call. Up to four players fight together, and each gets their own loot.", { 16, 34, lw - 10, 72 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
			return
		end
		local scroll = UI.scroll(bottom, { 14, 34, lw, -10 }, { list = 6 })
		for i, g in groups do
			local other = Raids.byId[g.raid]
			local line = UI.panel(scroll, { 0, 0, lw - 14, 44 }, { color = Theme.raised, notch = 2, flat = true, order = i })
			UI.icon(line, other.icon, other.color, { 6, "c", 30, 30 })
			UI.text(line, other.name, { 44, 4, -104, 19 }, { size = 15, font = "bold", trunc = true })
			UI.text(line, "Level " .. other.level .. ", " .. #g.members .. " of " .. Raids.MAX_PLAYERS .. ", " .. (g.guildName or g.members[1].name), { 44, 23, -104, 17 }, { size = 14, color = Theme.muted, trunc = true })
			local locked = not Raids.isUnlocked(p.cleared, g.raid)
			UI.button(line, { -5, "c", 92, 34 }, { text = "JOIN", name = "Join", size = 10, kind = "good", disabled = locked or g.guild ~= nil and g.guild ~= p.guild.id, why = locked and "Clear " .. Dungeons.get(other.unlock).name .. " first." or "Only for members of this guild.", onClick = function()
				local ok, r = State.request("raid.join", { id = g.id })
				if ok then
					Social.setGroup(r.mine)
				end
			end })
		end
	end

	function draw()
		-- the panel's own pieces are named "_"
		for _, c in bottom:GetChildren() do
			if c:IsA("GuiObject") and c.Name ~= "_" then
				c:Destroy()
			end
		end
		if Social.group then
			drawGroup(Social.group)
		else
			drawOpen()
		end
	end
	drawList()
	drawTop()
	draw()
	task.defer(function()
		list.CanvasPosition = Vector2.new(0, math.max(((selected.i or 1) - 1) * rowH - H * 0.35, 0) * UI.scale)
	end)
	ctx.track(Social.listen(function()
		if ctx.alive() then
			draw()
		end
	end))
	local last = ""
	task.spawn(function()
		while ctx.alive() do
			local ok, r = State.request("raid.open", nil, true)
			if ok and ctx.alive() then
				local now = HttpService:JSONEncode({ r.groups, r.mine or false })
				groups = r.groups
				if now ~= last then
					last = now
					Social.setGroup(r.mine)
				end
			end
			task.wait(4)
		end
	end)
end

return Screen
