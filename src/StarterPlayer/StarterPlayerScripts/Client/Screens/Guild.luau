--!strict
-- Guilds: found one or join one; then members, weekly chests and guild raids.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Social = require(Client.Social)
local Cards = require(Client.Cards)
local Guilds = require(RS.Shared.Guilds)
local ProfileId = require(RS.Shared.ProfileId)

local Screen = { title = "GUILD", song = "menu" }
local draft = { name = "", icon = Guilds.icons[1], color = Guilds.colors[6] }

local function field(parent: Instance, at: { any }, text: string, hint: string, name: string): TextBox
	local box = UI.panel(parent, at, { color = Theme.slot, notch = 2, flat = true })
	local input = UI.new("TextBox", box, { Name = name, At = { 12, 0, -8, 0 }, BackgroundTransparency = 1, Text = text, PlaceholderText = hint, PlaceholderColor3 = Theme.muted, TextColor3 = Theme.text, FontFace = Theme.bold, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false })
	input:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = input.Text:gsub("[^%w ]", ""):sub(1, Guilds.NAME_MAX)
		if clean ~= input.Text then
			input.Text = clean
		end
	end)
	return input
end

function Screen.build(ctx: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.frame(root, { 0, 0, 0, 0 }, Theme.night)
	local leftW = math.floor(W * 0.47)
	local left = UI.frame(UI.panel(root, { 10, 8, leftW - 14, -8 }, { soft = true }), { 14, 12, -12, -12 })
	local right = UI.frame(UI.panel(root, { leftW + 6, 8, -10, -8 }, { soft = true }), { 14, 12, -10, -12 })
	local lw, rw, h = leftW - 14 - 26, W - leftW - 16 - 24, H - 16 - 24
	local data: any = nil
	local draw: () -> ()

	local function take(ok: boolean, r: any)
		if ok and ctx.alive() and r.mine then
			data = data or { list = {}, players = {} }
			data.mine = r.mine
			draw()
		end
	end
	local function refresh(quiet: boolean?)
		local ok, r = State.request("guild.open", nil, quiet)
		if ok and ctx.alive() then
			data = r
			draw()
		end
	end

	-- without a guild --------------------------------------------------------------
	local function drawFound()
		UI.text(left, "START A GUILD", { 0, 0, 0, 16 }, { font = "title", size = 11, color = Theme.gold })
		local holder = UI.frame(left, { 0, 26, 76, 76 })
		local function sign()
			UI.clear(holder)
			Cards.sign(holder, { 0, 0, 76, 76 }, draft.icon, draft.color)
		end
		sign()
		local input = field(left, { 88, 26, 0, 38 }, draft.name, "Guild name", "GuildName")
		input:GetPropertyChangedSignal("Text"):Connect(function()
			draft.name = input.Text
		end)
		UI.text(left, "Members find more coins and XP, open weekly chests and play guild raids.", { 88, 68, 0, 36 }, { size = 14, wrap = true, valign = "t", color = Theme.muted })
		local n = #Guilds.icons
		local s = math.min(math.floor(lw / 6) - 5, 50)
		local y = 114
		local marks = {}
		local rows: { any } = { { Guilds.icons, 6, "icon" }, { Guilds.colors, 10, "color" } }
		for _, row in rows do
			local per = row[2]
			local size = row[3] == "icon" and math.min(s, math.floor((h - 114 - 60 - 40) / 2) - 5) or math.floor(lw / 10) - 4
			local high = row[3] == "icon" and size or 30
			for i, value in row[1] do
				local b = UI.panel(left, { ((i - 1) % per) * (size + 5), y + math.floor((i - 1) / per) * (high + 5), size, high }, { color = row[3] == "icon" and Theme.raised or Theme.hex(value), notch = 2, flat = true })
				if row[3] == "icon" then
					UI.icon(b, value, 0xF2F2F7, { "c", "c", math.min(size - 8, 32), math.min(size - 8, 32) })
				end
				local frame = UI.frame(b, { 0, 0, 0, 0 }, nil, { ZIndex = 6, Visible = draft[row[3]] == value })
				UI.new("UIStroke", frame, { Color = Theme.gold, Thickness = 3, LineJoinMode = Enum.LineJoinMode.Miter })
				marks[row[3] .. tostring(value)] = frame
				UI.hit(b, function()
					marks[row[3] .. tostring(draft[row[3]])].Visible = false
					draft[row[3]] = value
					frame.Visible = true
					sign()
				end).Name = "Pick" .. row[3] .. i
			end
			y += math.ceil(#row[1] / per) * (high + 5) + 6
		end
		assert(n > 0)
		Cards.bundle(left, 0, h - 36, { coins = Guilds.COST }, { cost = true, size = 26 })
		UI.button(left, { -0.01, -0.01, 180, 42 }, { text = "CREATE", name = "GuildCreate", kind = "good", disabled = State.p.coins < Guilds.COST, why = "You need " .. UI.short(Guilds.COST) .. " coins.", onClick = function()
			local name, wrong = Guilds.cleanName(input.Text)
			if not name then
				UI.toast(wrong :: string, "bad")
				return
			end
			local ok, r = State.request("guild.create", { name = name, icon = draft.icon, color = draft.color })
			if ok then
				UI.toast(name .. " is open. Invite your friends!", "gold", draft.icon, draft.color)
				refresh(true)
			end
			return r
		end })
	end

	local function guildRow(parent: Instance, y: number, g: any, wide: number)
		local row = UI.panel(parent, { 0, y, wide, 52 }, { color = Theme.raised, notch = 2 })
		Cards.sign(row, { 7, 7, 38, 38 }, g.icon, g.color)
		UI.text(row, g.name, { 54, 6, -108, 20 }, { size = 17, font = "bold", trunc = true })
		UI.text(row, "Level " .. g.level .. "   " .. g.members .. "/" .. Guilds.MAX_MEMBERS .. " members", { 54, 27, -108, 17 }, { size = 14, color = Theme.muted, trunc = true })
		local why = not g.open and "By invitation only." or g.members >= Guilds.MAX_MEMBERS and "This guild is full." or nil
		UI.button(row, { -8, "c", 92, 36 }, { text = "JOIN", name = "GuildJoin", kind = "good", size = 10, disabled = why ~= nil, why = why, onClick = function()
			local ok = State.request("guild.join", { id = g.id })
			if ok then
				UI.toast("Welcome to " .. g.name .. "!", "gold", g.icon, g.color)
				refresh(true)
			end
		end })
	end

	local function drawFind()
		UI.text(right, "JOIN A GUILD", { 0, 0, 200, 16 }, { font = "title", size = 11, color = Theme.gold })
		local input = field(right, { 0, 26, -104, 38 }, "", "Exact guild name", "GuildSearch")
		local list = UI.scroll(right, { 0, 74, 0, 0 }, { auto = false })
		local function fill(items: { any })
			UI.clear(list)
			for i, g in items do
				guildRow(list, (i - 1) * 58, g, rw - 12)
			end
			list.CanvasSize = UDim2.fromOffset(0, #items * 58)
			if #items == 0 then
				UI.text(list, data and "No open guilds yet. Start the first one, or type a name to look for it." or "Loading...", { 0, 6, rw - 14, 44 }, { size = 16, wrap = true, valign = "t", color = Theme.muted })
			end
		end
		UI.button(right, { -0.01, 26, 96, 38 }, { text = "FIND", name = "GuildFind", size = 10, icon = "search", iconSize = 20, iconColor = 0xB4BDCC, onClick = function()
			local ok, r = State.request("guild.find", { name = input.Text })
			if ok and ctx.alive() then
				fill({ r.found })
			end
		end })
		fill(data and data.list or {})
	end

	-- with a guild -----------------------------------------------------------------
	local function invite()
		UI.modal({ title = "INVITE", w = 440, h = 340 }, function(body, close)
			UI.text(body, "Players on this server without a guild. Friends elsewhere can type your guild's name to find it.", { 0, 0, -34, 36 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
			local scroll = UI.scroll(body, { 0, 46, 0, 0 }, { auto = false })
			for i, other in data.players do
				local row = UI.panel(scroll, { 0, (i - 1) * 46, 398, 42 }, { color = Theme.raised, notch = 2 })
				UI.text(row, other.name, { 12, 0, -130, 0 }, { size = 17, font = "bold", trunc = true })
				local b: any
				b = UI.button(row, { -6, "c", 104, 32 }, { text = "INVITE", name = "InviteOne", size = 9, kind = "good", onClick = function()
					if State.request("guild.invite", { id = other.id }) then
						b.set({ text = "SENT", disabled = true })
					end
				end })
			end
			scroll.CanvasSize = UDim2.fromOffset(0, #data.players * 46)
			if #data.players == 0 then
				UI.text(scroll, "Nobody here needs a guild right now.", { 0, 10, 398, 24 }, { size = 16, align = "c", color = Theme.muted })
			end
			assert(close)
		end)
	end

	local function drawMine()
		local g, me = data.mine, State.p.guild
		local color = Theme.hex(g.color)
		local lead = g.owner == State.id
		Cards.sign(left, { 0, 0, 72, 72 }, g.icon, g.color)
		UI.text(left, g.name, { 84, 0, 0, 26 }, { size = 24, font = "bold", color = color, trunc = true })
		local level, into, need = Guilds.level(g.total)
		UI.bar(left, { 84, 30, 0, 20 }, color, need > 0 and into / need or 1, { text = "Level " .. level .. (need > 0 and "   " .. UI.short(into) .. "/" .. UI.short(need) or " (top)"), size = 14 })
		UI.text(left, "Members find +" .. Guilds.perk(level) .. "% coins and XP", { 84, 54, 0, 18 }, { size = 15, color = Theme.good, trunc = true })

		-- weekly chests
		UI.text(left, "CHESTS THIS WEEK", { 0, 86, 200, 14 }, { size = 16, font = "bold", color = Theme.gold })
		UI.text(left, UI.short(g.points) .. " points, " .. UI.short(me.mine) .. " from you", { 150, 84, 0, 18 }, { size = 15, align = "r", color = Theme.muted })
		local n = #Guilds.goals
		local cw = (lw + 6) / n
		local ch = math.clamp(h - 106 - 104, 80, 112)
		local ready = 0
		local reached = Guilds.reached(g.points)
		for i, goal in Guilds.goals do
			local got, done = me.got >= i, reached >= i
			local can = done and not got and me.mine > 0
			ready += can and 1 or 0
			local tile = UI.panel(left, { (i - 1) * cw, 106, cw - 6, ch }, { color = done and Theme.raised or Theme.slot, edge = can and Theme.gold or nil, notch = 2, flat = true })
			local s = math.min(cw - 26, ch - 46, 56)
			UI.icon(tile, "chest", done and 0xC9603A or 0x5A5478, { "c", 8, s, s })
			if got then
				UI.icon(tile, "check", 0x74DB74, { -4, 4, 20, 20 }, { ZIndex = 5 })
			end
			UI.bar(tile, { 7, -8, -7, 16 }, Theme.gold, math.min(g.points / goal.at, 1), { text = UI.short(goal.at), size = 13 })
			local bits = {}
			local reward = State.prize(goal.reward)
			for _, key in Cards.sortedKeys(reward) do
				table.insert(bits, reward[key] .. " " .. select(3, Cards.info(key)))
			end
			UI.tip(tile, "<b>" .. UI.short(goal.at) .. " guild points</b>\n" .. table.concat(bits, "\n") .. (got and "\nOpened" or done and me.mine == 0 and "\nEarn some points yourself first" or ""))
		end
		local y = 106 + ch + 10
		if ready > 0 or me.last then
			UI.button(left, { 0, y, 0, 40 }, { text = ready > 0 and "OPEN " .. ready .. (ready == 1 and " CHEST" or " CHESTS") or "LAST WEEK'S CHESTS", name = "GuildClaim", kind = "primary", sound = "claim", onClick = function()
				local ok, r = State.request("guild.claim")
				if ok then
					Cards.toastReward(r.reward)
				end
				refresh(true)
			end })
		else
			local bits = {}
			local tall = h - y - 54 >= 26 + 3 * 24
			if tall then
				UI.text(left, "HOW TO EARN POINTS", { 0, y, 0, 18 }, { size = 16, font = "bold", color = Theme.gold })
			end
			for i, p in Guilds.pointText do
				if tall then
					local half = (lw - 16) / 2
					local cx, cy = (i - 1) % 2 * (half + 16), y + 24 + (i - 1) // 2 * 24
					UI.text(left, p[1], { cx, cy, half - 44, 22 }, { size = 15, trunc = true })
					UI.text(left, "+" .. p[2], { cx + half - 44, cy, 44, 22 }, { size = 15, font = "bold", align = "r", color = Theme.gold })
				end
				table.insert(bits, p[1] .. " <font color='#F2BE2E'>+" .. p[2] .. "</font>")
			end
			if not tall then
				UI.text(left, table.concat(bits, ",  "), { 0, y, 0, 38 }, { size = 14, wrap = true, valign = "t", color = Theme.muted }).RichText = true
			end
		end
		local third = (lw - 8) / 2
		UI.button(left, { 0, -0.01, third, 44 }, { text = "GUILD RAID", name = "GuildRaid", kind = "good", size = 11, icon = "skull", iconColor = 0xF0833A, iconSize = 24, tip = "Three new places every week, as strong as your heroes. The first win each day pays a Legendary item.", disabled = (State.p.cleared.forest or 0) < 1, why = "Clear the Forgotten Forest first.", onClick = function()
			if Social.group then
				App.go("Raids")
				return
			end
			local ok, r = State.request("raid.create", { raid = "guild" })
			if ok then
				Social.setGroup(r.mine)
				App.go("Raids")
			end
		end })
		UI.button(left, { third + 8, -0.01, third, 44 }, { text = "INVITE", name = "GuildInvite", size = 11, icon = "team", iconColor = 0x4FA4F7, iconSize = 24, disabled = #g.members >= Guilds.MAX_MEMBERS, why = "Your guild is full.", onClick = invite })

		-- members
		UI.text(right, "MEMBERS  " .. #g.members .. "/" .. Guilds.MAX_MEMBERS, { 0, 0, 220, 16 }, { font = "title", size = 11, color = Theme.gold })
		UI.button(right, { -0.01, 0, 96, 28 }, { text = "LEAVE", name = "GuildLeave", size = 8, kind = "quiet", sound = "back", onClick = function()
			if UI.confirm({ title = "LEAVE " .. g.name:upper() .. "?", text = #g.members == 1 and "You are the only member, so the guild ends when you go." or "Your points stay with the guild." .. (lead and " The oldest member becomes the leader." or ""), yes = "LEAVE", danger = true }) and State.request("guild.leave") then
				refresh(true)
			end
		end })
		local list = UI.scroll(right, { 0, 32, 0, lead and -44 or 0 }, { auto = false })
		for i, m in g.members do
			local row = UI.panel(list, { 0, (i - 1) * 46, rw - 12, 42 }, { color = Theme.raised, edge = m.id == State.id and Theme.gold or nil, notch = 2 })
			UI.new("ImageLabel", row, { At = { 6, "c", 32, 32 }, ZIndex = 2, BackgroundColor3 = Theme.slot, Image = m.id > 0 and "rbxthumb://type=AvatarHeadShot&id=" .. ProfileId.user(m.id) .. "&w=60&h=60" or "" })
			Cards.name(row, m.name, { 46, 0, rw * 0.42, 0 }, { size = 16, font = "bold", trunc = true, color = m.here and Theme.good or Theme.text }, ProfileId.iron(m.id))
			if m.id == g.owner then
				UI.icon(row, "crown", 0xF2BE2E, { 50 + rw * 0.42, "c", 20, 20 })
			end
			UI.text(row, UI.short(m.pts) .. " pts", { lead and -48 or -12, 0, 110, 0 }, { size = 16, align = "r", color = m.pts > 0 and Theme.gold or Theme.muted })
			if lead and m.id ~= g.owner then
				UI.button(row, { -6, "c", 34, 30 }, { icon = "cross", iconSize = 14, kind = "quiet", name = "Kick", tip = "Remove from the guild", onClick = function()
					if UI.confirm({ title = "REMOVE " .. m.name:upper() .. "?", text = "They lose their place. You can invite them again later.", yes = "REMOVE", danger = true }) then
						take(State.request("guild.kick", { id = m.id }))
					end
				end })
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, #g.members * 46)
		if lead then
			UI.button(right, { 0, -0.01, 0, 36 }, { text = g.open and "Anyone can join" or "By invitation only", name = "GuildOpen", font = "bold", size = 16, kind = "quiet", icon = g.open and "door" or "lock", iconColor = g.open and 0x74DB74 or 0xF2BE2E, iconSize = 20, tip = "Tap to change who can join", onClick = function()
				take(State.request("guild.set", { open = not g.open }))
			end })
		end
	end

	local typing = false
	function draw()
		UI.clear(left)
		UI.clear(right)
		typing = false
		if data and data.mine then
			drawMine()
		elseif State.p.guild.id == "" then
			typing = true
			drawFound()
			drawFind()
		else
			UI.text(left, "Loading...", { 0, 0, 0, 24 }, { size = 16, color = Theme.muted })
		end
	end
	draw()
	task.spawn(function()
		while ctx.alive() do
			-- while a name is being typed nothing is drawn again
			if not typing or not data or #data.list == 0 and not game:GetService("UserInputService"):GetFocusedTextBox() and draft.name == "" then
				refresh(data ~= nil)
			end
			task.wait(15)
		end
	end)
	ctx.listen(function(changed)
		if changed.guild and data and (data.mine ~= nil) ~= (State.p.guild.id ~= "") then
			task.spawn(refresh, true)
		end
	end)
end

return Screen
