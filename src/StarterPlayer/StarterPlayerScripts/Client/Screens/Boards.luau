--!strict
-- Leaderboards: deepest infinity floor, rarest hero, and damage to the boss of the week.
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sprite = require(Client.Sprite)
local Cards = require(Client.Cards)
local Characters = require(RS.CharacterData.Characters)
local Rarity = require(RS.Shared.Rarity)
local Variation = require(RS.Shared.Variation)

local ProfileId = require(RS.Shared.ProfileId)

local Screen = { title = "LEADERBOARDS", song = "menu" }
local MEDAL = { 0xF2BE2E, 0xB4BDCC, 0xC98F55 }
-- the rarest hero comes first: everybody has one, so that board is never empty
local TABS = { { "RAREST HERO", "rarest" }, { "INFINITY", "infinity" }, { "WEEK BOSS", "weekly" }, { "GUILDS", "guilds" } }
local NOTE = {
	infinity = { "The deepest floor each player has cleared.", "Nobody has cleared a floor yet. Be the first!" },
	rarest = { "How rare your best find is: the hero's rarity times its finish.", "Nobody here has a hero yet." },
	guilds = { "Points each guild earned this week. Starts over every Monday.", "No guild has points yet this week." },
	weekly = { "All damage done to the boss of the week. Starts over every Monday.", "Nobody has hit the boss this week. Go first!" },
}

function Screen.build(ctx: any, params: any)
	local root, W = ctx.root, ctx.W
	UI.wall(root)
	params.tab = params.tab or "rarest"
	local data: any = nil
	local note = UI.text(root, "", { 14, 50, -14, 20 }, { size = 15, color = Theme.muted, trunc = true })
	local scroll = UI.scroll(root, { 10, 74, -6, -64 }, { auto = false })
	local foot = UI.frame(root, { 10, -8, -10, 50 })

	local function row(parent: Instance, y: number, rank: number?, e: any, mine: boolean)
		local guild = params.tab == "guilds"
		local box = UI.panel(parent, { 0, y, W - 32, 48 }, { edge = mine and Theme.gold or nil, notch = 2, flat = true })
		UI.text(box, rank and "#" .. rank or "-", { 8, 0, 62, 0 }, { font = "title", size = 13, align = "c", color = rank and MEDAL[rank] and Theme.hex(MEDAL[rank]) or Theme.muted })
		if guild then
			Cards.sign(box, { 74, "c", 38, 38 }, e.icon, e.color, 2)
			UI.text(box, "Level " .. e.level .. "   " .. e.members .. (e.members == 1 and " member" or " members"), { 340, 0, 220, 0 }, { size = 15, color = Theme.muted, trunc = true })
			UI.text(box, UI.short(e.value) .. " points", { -16, 0, 200, 0 }, { size = 20, font = "bold", align = "r" })
		else
			local head = UI.new("ImageLabel", box, { At = { 74, "c", 38, 38 }, BackgroundColor3 = Theme.slot, Image = e.id > 0 and "rbxthumb://type=AvatarHeadShot&id=" .. ProfileId.user(e.id) .. "&w=60&h=60" or "" })
			head.ZIndex = 2
		end
		Cards.name(box, e.name, { 122, 0, 200, 0 }, { size = 18, font = "bold", trunc = true, color = mine and Theme.gold or Theme.text }, not guild and ProfileId.iron(e.id))
		if guild then
			return
		elseif params.tab == "infinity" then
			UI.text(box, "Floor " .. e.value, { -16, 0, 200, 0 }, { size = 20, font = "bold", align = "r" })
			return
		elseif params.tab == "weekly" then
			UI.text(box, UI.short(e.value) .. " damage", { -16, 0, 240, 0 }, { size = 20, font = "bold", align = "r" })
			return
		end
		UI.text(box, "1 in " .. UI.short(e.value), { -16, 0, 190, 0 }, { size = 20, font = "bold", align = "r", color = Theme.gold })
		local def = e.hero and Characters.get(e.hero.id)
		if def then
			local art = Sprite.label(box, { ZIndex = 2 })
			UI.at(art, { 330, "c", 42, 42 })
			Sprite.character(art, def.look, e.hero.v, 0)
			UI.text(box, def.name, { 380, 6, W - 32 - 380 - 200, 18 }, { size = 16, font = "bold", trunc = true, color = Rarity.get(def.rarity).color })
			UI.text(box, def.rarity .. (e.hero.v ~= "Normal" and "  |  " .. e.hero.v or ""), { 380, 25, W - 32 - 380 - 200, 16 }, { size = 15, trunc = true, color = e.hero.v ~= "Normal" and Variation.get(e.hero.v).color or Theme.muted })
		end
	end

	local function draw()
		UI.clear(scroll)
		UI.clear(foot)
		if not data then
			note.Text = "Loading..."
			return
		end
		local board = data[params.tab]
		note.Text = NOTE[params.tab][1] .. (data.live and "" or " Showing this server only.")
		for i, e in board.list do
			row(scroll, (i - 1) * 54, i, e, e.id == data.me or e.id == State.p.guild.id)
		end
		scroll.CanvasSize = UDim2.fromOffset(0, #board.list * 54)
		if #board.list == 0 then
			UI.text(scroll, NOTE[params.tab][2], { 0, 40, W - 32, 24 }, { align = "c", size = 17, color = Theme.muted })
		end
		if board.mine then
			row(foot, 0, board.rank, board.mine, true)
		elseif board.value > 0 then
			row(foot, 0, board.rank, { id = data.me, name = "You", value = board.value, hero = board.hero }, true)
		end
	end

	local titles, open = {}, TABS[1][1]
	for i, t in TABS do
		titles[i] = t[1]
		open = t[2] == params.tab and t[1] or open
	end
	UI.tabs(root, { 10, 8, math.min(W - 20, 170 * #TABS), 36 }, titles, open, function(name)
		for _, t in TABS do
			if t[1] == name then
				params.tab = t[2]
			end
		end
		draw()
	end, 10)
	draw()
	-- asks every few seconds, draws only what is new
	task.spawn(function()
		local shown = ""
		while ctx.alive() do
			local ok, r = State.request("board.open", nil, data ~= nil)
			if ok and ctx.alive() then
				local now = HttpService:JSONEncode(r)
				if now ~= shown then
					shown, data = now, r
					draw()
				end
			end
			task.wait(5)
		end
	end)
end

return Screen
