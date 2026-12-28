--!strict
-- Raids: pick one, gather a group, start.
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Client = script.Parent.Parent
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Scene = require(Client.Scene)
local Social = require(Client.Social)
local Cards = require(Client.Cards)
local Dungeons = require(RS.DungeonData.Dungeons)
local Raids = require(RS.DungeonData.Raids)

local Screen = { title = "RAIDS", song = "menu" }

function Screen.build(ctx: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.frame(root, { 0, 0, 0, 0 }, Theme.night)
	local groups: { any } = {}
	local topH = math.floor((H - 28) * 0.56)
	local top = UI.frame(root, { 10, 8, -10, topH })
	local bottom = UI.panel(root, { 10, topH + 16, -10, -8 }, { soft = true })
	local bh = H - topH - 24
	local draw: () -> ()

	local function drawRaids()
		UI.clear(top)
		local cw = (W - 20 - 16) / 3
		for i, raid in Raids.list do
			local open = Raids.isUnlocked(State.p.cleared, raid.id)
			local box = UI.panel(top, { (i - 1) * (cw + 8), 0, cw, topH }, { edge = Theme.hex(raid.color) })
			local artH = math.max(topH - 128, 52)
			local art = UI.frame(box, { 3, 3, -3, artH }, nil, { ClipsDescendants = true, ZIndex = 2 })
			for w, id in raid.wings do
				local part = UI.frame(art, { (w - 1) * (cw - 6) / 3, 0, (cw - 6) / 3, artH }, nil, { ClipsDescendants = true })
				Scene.build(part, (cw - 6) / 3, artH, Dungeons.get(id), 0.65, true)
			end
			UI.text(box, raid.name, { 12, artH + 8, -10, 20 }, { size = 18, font = "bold", color = Theme.hex(raid.color), trunc = true, z = 3 })
			local wins = State.p.raids[raid.id] or 0
			UI.text(box, "Level " .. raid.level .. "   " .. #raid.rooms .. " rooms, 3 bosses" .. (wins > 0 and "   Won " .. wins or ""), { 12, artH + 29, -10, 16 }, { size = 15, color = Theme.muted, trunc = true, z = 3 })
			UI.text(box, raid.desc, { 12, artH + 46, -10, 32 }, { size = 14, wrap = true, valign = "t", z = 3, trunc = true })
			UI.button(box, { 10, -8, 100, 36 }, { text = open and "START A GROUP" or "LOCKED", name = "Raid" .. raid.id, size = 9, icon = not open and "lock" or nil, iconColor = 0x8E99B0, kind = open and "good" or "quiet", disabled = not open or Social.group ~= nil, z = 3,
				why = not open and "Clear " .. Dungeons.get(raid.unlock).name .. " first." or "You are already in a group.", onClick = function()
				local ok, r = State.request("raid.create", { raid = raid.id })
				if ok then
					Social.setGroup(r.mine)
				end
			end }).gui.Size = UDim2.new(1, -20, 0, 36)
		end
	end

	local function drawGroup(group: any)
		local raid = Raids.byId[group.raid]
		local mine = group.leader == game:GetService("Players").LocalPlayer.UserId
		UI.text(bottom, "YOUR GROUP: " .. raid.name:upper(), { 16, 12, -16, 14 }, { font = "title", size = 11, color = Theme.gold, trunc = true })
		local n = #group.members
		local size = math.clamp(bh - 96, 40, 60)
		for i = 1, Raids.MAX_PLAYERS do
			local m = group.members[i]
			local x = 16 + (i - 1) * 128
			local tile = UI.panel(bottom, { x, 34, size, size }, { color = Theme.slot, edge = m and m.id == group.leader and Theme.gold or nil, notch = 2, flat = true })
			if m then
				UI.new("ImageLabel", tile, { At = { 3, 3, -3, -3 }, BackgroundTransparency = 1, Image = m.id > 0 and "rbxthumb://type=AvatarHeadShot&id=" .. m.id .. "&w=60&h=60" or "" })
			end
			Cards.name(bottom, m and m.name or "Open", { x, 36 + size, 122, 16 }, { size = 14, trunc = true, color = m and Theme.text or Theme.muted }, m and m.iron)
		end
		local bring = Raids.heroes[math.max(n, 2)]
		UI.text(bottom, raid.id == "guild" and n == 1 and "Only guild members can join. Or go alone: a hired team comes along." or n == 1 and "Go alone and a hired team comes along, or wait for others to join." or "Each player brings their " .. bring .. " strongest heroes.", { 540, 34, -16, 40 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		UI.button(bottom, { -14, -12, 180, 42 }, { text = mine and "START RAID" or "WAITING", name = "StartRaid", kind = "good", disabled = not mine, why = "The leader starts the raid.", onClick = function()
			State.request("raid.start")
		end })
		UI.button(bottom, { -202, -12, 120, 42 }, { text = "LEAVE", name = "QuitRaid", kind = "quiet", sound = "back", onClick = function()
			if State.request("raid.quit") then
				Social.setGroup(nil)
			end
		end })
	end

	local function drawList()
		UI.text(bottom, "GROUPS ON THIS SERVER", { 16, 12, -16, 14 }, { font = "title", size = 11, color = Theme.gold })
		if #groups == 0 then
			UI.text(bottom, "No groups yet. Start one and everyone here gets a call. Up to four players fight together, and each gets their own loot.", { 16, 34, -16, 44 }, { size = 16, wrap = true, valign = "t", color = Theme.muted })
			return
		end
		local scroll = UI.scroll(bottom, { 14, 34, -8, -10 }, { list = 6 })
		for i, g in groups do
			local raid = Raids.byId[g.raid]
			local line = UI.panel(scroll, { 0, 0, W - 50, 42 }, { color = Theme.raised, notch = 2, flat = true, order = i })
			UI.text(line, g.guildName or g.members[1].name .. "'s group", { 12, 0, 220, 0 }, { size = 16, font = "bold", trunc = true })
			UI.text(line, raid.name .. "   " .. #g.members .. "/" .. Raids.MAX_PLAYERS, { 240, 0, 260, 0 }, { size = 15, color = Theme.hex(raid.color) })
			UI.button(line, { -5, "c", 110, 34 }, { text = "JOIN", name = "Join", kind = "good", disabled = not Raids.isUnlocked(State.p.cleared, g.raid) or g.guild ~= nil and g.guild ~= State.p.guild.id, why = g.guild and g.guild ~= State.p.guild.id and "Only for members of this guild." or "Clear " .. Dungeons.get(raid.unlock).name .. " first.", onClick = function()
				local ok, r = State.request("raid.join", { id = g.id })
				if ok then
					Social.setGroup(r.mine)
				end
			end })
		end
	end

	local inGroup: boolean? = nil
	function draw()
		-- the pictures on top are heavy, and only change when you join or leave a group
		if inGroup ~= (Social.group ~= nil) then
			inGroup = Social.group ~= nil
			drawRaids()
		end
		-- the panel's own pieces are named "_"
		for _, c in bottom:GetChildren() do
			if c:IsA("GuiObject") and c.Name ~= "_" then
				c:Destroy()
			end
		end
		if Social.group then
			drawGroup(Social.group)
		else
			drawList()
		end
	end
	draw()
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
