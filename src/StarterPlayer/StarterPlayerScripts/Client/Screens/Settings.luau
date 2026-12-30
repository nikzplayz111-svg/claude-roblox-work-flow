--!strict
-- Sound, motion and battle options, plus a short guide.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Characters = require(RS.CharacterData.Characters)
local Items = require(RS.ItemData.Items)
local Categories = require(RS.CharacterData.Categories)

local Screen = { title = "OPTIONS", song = "menu" }

local GUIDE = {
	{ "chest", 0xC9603A, "Open cases to meet heroes. Odds are listed beside every case, and an Epic or better is guaranteed within 30 openings." },
	{ "banner", 0xE0803A, "Put up to five on a team. Tanks and fighters in front, healers and casters behind. Matching families and roles add bonuses." },
	{ "door", 0x8E99B0, "Heroes fight on their own. After each room you choose a blessing. Infinity spins for one every 3 floors. Beat the boss to open the next dungeon and new cases." },
	{ "plate", 0xB4BDCC, "Each hero wears four items: a weapon, two different pieces of gear, and a charm. A green EQUIPPED ribbon marks what is in use." },
	{ "anvil", 0x8E99B0, "The Craft screen has about 25,000 recipes. Each always makes the same thing. Good hammering makes its stats higher and trains your smith, who then learns rarer recipes." },
	{ "trophy", 0xF2BE2E, "Fight other teams in the Arena. The game pays the prize, so you never lose your own things." },
	{ "door", 0xB36BF2, "The Infinity Dungeon never ends: go as deep as you can. Raids are 45 huge dungeons with 12 to 20 enemies in every fight, for up to four players or for you and a hired team." },
	{ "heart", 0xFF6B8A, "Stuck? Every time you lose a dungeon your team hits harder there next time, up to +50%." },
	{ "bag", 0xC98F55, "Trading opens at level 10, after about half an hour of playing." },
	{ "iron", 0xB4BDCC, "PROFILE on the main menu starts a second game next to this one. An ironman profile cannot buy, craft or trade, and gets half the prizes." },
	{ "star", 0x74DB74, "Raise skills, evolve at the level cap, and use spare copies to awaken stars." },
}

function Screen.build(ctx: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.wall(root)
	local half = (W - 28) / 2
	local left = UI.panel(root, { 10, 10, half, -10 }, { soft = true })
	local right = UI.panel(root, { half + 18, 10, half, -10 }, { soft = true })
	local scroll = UI.scroll(left, { 16, 14, -10, -12 }, { auto = false })
	local w = half - 36

	local function draw()
		UI.clear(scroll)
		local s = State.p.settings
		local y = 0
		local function set(key: string, value: any)
			State.request("settings.set", { key = key, value = value })
		end
		local function volume(name: string, key: string)
			local on = s[key .. "On"] ~= false
			UI.text(scroll, name, { 0, y + 6, 150, 20 }, { size = 17, font = "bold" })
			UI.button(scroll, { w - 82, y, 80, 32 }, { text = on and "ON" or "OFF", name = key .. "On", kind = on and "good" or "quiet", onClick = function()
				set(key .. "On", not on)
			end })
			y += 14
			UI.button(scroll, { 0, y + 24, 38, 34 }, { text = "-", size = 14, kind = "quiet", name = key .. "Down", disabled = s[key] <= 0, onClick = function()
				set(key, State.p.settings[key] - 1)
			end })
			local cell = (w - 92) / 10
			for i = 1, 10 do
				local pip = UI.frame(scroll, { 46 + (i - 1) * cell, y + 28, cell - 4, 24 }, i <= s[key] and (on and Theme.gold or Theme.trim) or Theme.slot)
				UI.hit(pip, function()
					set(key, i)
				end)
			end
			UI.button(scroll, { w - 40, y + 24, 38, 34 }, { text = "+", size = 14, kind = "quiet", name = key .. "Up", disabled = s[key] >= 10, onClick = function()
				set(key, State.p.settings[key] + 1)
			end })
			y += 68
		end
		local function toggle(name: string, note: string, key: string)
			UI.text(scroll, name, { 0, y, w - 96, 20 }, { size = 17, font = "bold" })
			UI.text(scroll, note, { 0, y + 20, w - 96, 18 }, { size = 14, color = Theme.muted })
			UI.button(scroll, { w - 82, y + 2, 80, 34 }, { text = s[key] and "ON" or "OFF", name = key, kind = s[key] and "good" or "quiet", onClick = function()
				set(key, not State.p.settings[key])
			end })
			y += 50
		end
		volume("Sound effects", "sfx")
		volume("Music", "music")
		toggle("Low effects", "Smoother fights on a weak phone or PC", "low")
		toggle("Motion", "Shaking, weather and screen wipes", "motion")
		toggle("Skip case animation", "Go straight to what you got", "skip")
		toggle("Auto blessings", "The game picks the best one for your team", "autoBoon")
		toggle("Duel challenges", "Let players here challenge you", "duels")
		toggle("Trade requests", "Let players here ask to trade", "trades")
		UI.text(scroll, "Battle speed", { 0, y, 150, 20 }, { size = 17, font = "bold" })
		for i = 1, 3 do
			local top = State.topSpeed()
			local shut = i > top
			local b = UI.button(scroll, { w - 184 + (i - 1) * 62, y - 4, 58, 34 }, { text = i .. "x", size = 11, name = "speed" .. i, kind = math.min(s.speed, top) == i and "primary" or "quiet", tip = shut and not State.p.iron and "<b>3x Speed</b>\nIn the shop." or nil, disabled = shut and State.p.iron, why = "Game passes do not count for an ironman.", onClick = function()
				if shut then
					App.go("Shop", { tab = "ROBUX" })
				else
					set("speed", i)
				end
			end })
			if shut then
				UI.icon(b.body, "lock", 0xF2BE2E, { -2, 2, 16, 16 }, { ZIndex = 4 })
			end
		end
		y += 44
		UI.button(scroll, { 0, y, w, 38 }, { text = "REPLAY THE GUIDE", name = "Replay", size = 10, kind = "plain", icon = "compass", iconColor = 0xF2BE2E, onClick = function()
			require(Client.Guide).replay()
		end })
		scroll.CanvasSize = UDim2.fromOffset(0, y + 46)
	end
	draw()
	ctx.listen(function(changed)
		if changed.settings or changed.passes then
			draw()
		end
	end)

	UI.text(right, "HOW TO PLAY", { 16, 14, -16, 14 }, { font = "title", size = 11, color = Theme.gold })
	local guide = UI.scroll(right, { 16, 38, -10, -12 }, { auto = false })
	local y = 0
	for _, g in GUIDE do
		local lines = math.ceil(#g[3] * 8.2 / (half - 90))
		UI.icon(guide, g[1], g[2], { 0, y, 36, 36 })
		UI.text(guide, g[3], { 46, y, half - 86, lines * 17 + 2 }, { size = 16, wrap = true, valign = "t" })
		y += math.max(lines * 17, 36) + 12
	end
	local made = { authored = 0, anime = 0, echo = 0, job = 0 }
	for _, d in Characters.list do
		made[d.source] += 1
	end
	local jobs = #Categories.all - #Categories.order - #Categories.anime
	local text = made.authored .. " hand-written heroes, " .. made.anime .. " anime heroes, " .. UI.short(made.job) .. " working people generated from " .. UI.short(jobs) .. " real jobs, " .. made.echo .. " generated Echoes, " .. UI.short(Items.count()) .. " items."
	text ..= "\nMusic: APM Music, from Roblox's free audio library."
	if State.memoryOnly then
		text ..= "\nProgress is not being saved in this session."
	end
	UI.text(guide, text, { 0, y, half - 40, 72 }, { size = 14, wrap = true, valign = "t", color = Theme.muted })
	guide.CanvasSize = UDim2.fromOffset(0, y + 74)
end

return Screen
