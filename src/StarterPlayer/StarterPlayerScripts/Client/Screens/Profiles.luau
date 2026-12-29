--!strict
-- Save profiles: pick one to play, or start a new one, normal or ironman.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Config = require(RS.Shared.Config)
local Ironman = require(RS.Shared.Ironman)

local Screen = { title = "PROFILES", song = "menu" }

local function ago(t: number): string
	local s = math.max(os.time() - t, 0)
	if s < 3600 then
		return math.max(s // 60, 1) .. " min ago"
	elseif s < 86400 then
		return s // 3600 .. (s // 3600 == 1 and " hour ago" or " hours ago")
	end
	return s // 86400 .. (s // 86400 == 1 and " day ago" or " days ago")
end

-- Both the server and this screen start over with the other profile.
local function change(action: string, args: any)
	local busy = UI.modal({ title = "ONE MOMENT", w = 360, h = 120, sticky = true }, function(body)
		UI.text(body, "Saving, then opening the other profile...", { 0, 0, 0, 0 }, { size = 17, align = "c", wrap = true })
	end)
	local ok, r = State.request(action, args)
	if ok then
		State.take(r)
		App.restart()
		require(Client.Social).setGroup(nil)
		require(Client.Guide).follow()
		UI.toast("Playing profile " .. State.slot .. ".", "good", State.p.iron and "iron" or "team", State.p.iron and 0xB4BDCC or 0x4FA4F7)
	end
	busy()
end

local function create(slot: number)
	UI.modal({ title = "NEW PROFILE", w = 660, h = 390 }, function(body, close)
		local w = (math.min(660, UI.W - 20) - 28 - 12) / 2
		local function side(x: number, title: string, icon: string, color: number, lines: { any }, button: string, kind: string, onClick: () -> ())
			local box = UI.panel(body, { x, 0, w, 0 }, { color = Theme.raised, edge = Theme.hex(color) })
			UI.icon(box, icon, color, { 12, 10, 40, 40 })
			UI.text(box, title, { 62, 22, -8, 16 }, { font = "title", size = 13, color = Theme.hex(color) })
			for i, line in lines do
				UI.icon(box, line[1], line[2], { 14, 62 + (i - 1) * 42, 28, 28 })
				UI.text(box, line[3], { 50, 58 + (i - 1) * 42, -8, 38 }, { size = 15, wrap = true })
			end
			UI.button(box, { 12, -12, -12, 42 }, { text = button, name = button:gsub(" ", ""), size = 10, kind = kind, onClick = onClick })
		end
		side(0, "NORMAL", "team", 0x4FA4F7, {
			{ "chest", 0xC9603A, "A fresh start with free cases" },
			{ "coin", 0xF2BE2E, "Shop, crafting and trading are open" },
			{ "star", 0x74DB74, "Your game passes work here too" },
		}, "START NORMAL", "good", function()
			close()
			change("profile.new", { slot = slot })
		end)
		side(w + 12, "IRONMAN", "iron", 0xB4BDCC, Ironman.rules, "START IRONMAN", "primary", function()
			if UI.confirm({ title = "START AN IRONMAN?", text = "This profile stays an ironman for good. Your other profiles do not change.", yes = "START" }) then
				close()
				change("profile.new", { slot = slot, iron = true })
			end
		end)
	end)
end

Screen.change, Screen.create = change, create -- the start screen uses them too

function Screen.build(ctx: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.wall(root)
	UI.text(root, "Each profile has its own heroes, items, coins and progress. You play one at a time.", { 14, 10, -14, 20 }, { size = 16, color = Theme.muted, trunc = true })
	local grid = UI.frame(root, { 10, 38, -10, -10 })
	local cw, ch = (W - 20) / 3, (H - 48) / 2
	local data: any = nil

	local function draw()
		UI.clear(grid)
		if not data then
			UI.text(grid, "Loading...", { 0, 0, 0, 0 }, { size = 17, align = "c", color = Theme.muted })
			return
		end
		for i = 1, Config.PROFILES_PASS do
			local info = data.list[i]
			local open = i == data.open
			local free = not info and i <= data.count
			local iron = info and info.iron
			local box = UI.panel(grid, { (i - 1) % 3 * cw, (i - 1) // 3 * ch, cw - 8, ch - 8 }, { color = info and Theme.raised or Theme.panel, edge = open and Theme.gold or iron and Theme.hex(0xB4BDCC) or nil })
			UI.text(box, "PROFILE " .. i, { 14, 14, -60, 14 }, { font = "title", size = 11, color = info and Theme.gold or Theme.muted })
			if info then
				if iron then
					local helmet = UI.icon(box, "iron", 0xB4BDCC, { -12, 8, 42, 42 })
					UI.tip(helmet, "<b>Ironman</b>\nNo buying, no crafting, no trading, half the prizes.")
				end
				UI.text(box, "Level " .. info.level .. (iron and " ironman" or ""), { 14, 36, -60, 22 }, { size = 20, font = "bold" })
				local heroes = UI.short(info.heroes) .. (info.heroes == 1 and " hero" or " heroes")
				local floor = info.floor > 0 and "Infinity floor " .. info.floor or "Not in Infinity yet"
				local small = ch < 170 -- a phone: one line instead of three
				UI.text(box, small and heroes .. (info.floor > 0 and ", " .. floor or "") or heroes, { 14, 60, -14, 18 }, { size = 16, color = Theme.muted, trunc = true })
				if not small then
					UI.text(box, floor, { 14, 79, -14, 18 }, { size = 16, color = Theme.muted })
				end
				if not open and not small then
					UI.text(box, "Played " .. ago(info.t), { 14, 98, -14, 18 }, { size = 15, color = Theme.muted })
				end
				UI.button(box, { 12, -11, -12, 40 }, { text = open and "PLAYING NOW" or "PLAY", name = "Play" .. i, size = 10, kind = open and "quiet" or "good", disabled = open, why = "You are playing this one.", onClick = function()
					change("profile.open", { slot = i })
				end })
			elseif free then
				UI.text(box, "Empty. Start again from the beginning, or try an ironman.", { 14, 38, -14, 60 }, { size = 16, wrap = true, valign = "t", color = Theme.muted })
				UI.button(box, { 12, -11, -12, 40 }, { text = "NEW", name = "New" .. i, size = 10, kind = "primary", onClick = function()
					create(i)
				end })
			else
				local onSale = Config.pass("profiles").id > 0
				UI.icon(box, "lock", 0x6E6A80, { -12, 8, 32, 32 })
				UI.text(box, onSale and "Opens with the More Profiles pass." or "Not open yet.", { 14, 38, -14, 40 }, { size = 16, wrap = true, valign = "t", color = Theme.muted })
				if onSale and not State.p.iron then
					UI.button(box, { 12, -11, -12, 40 }, { text = "SEE THE PASS", size = 9, kind = "quiet", onClick = function()
						App.go("Shop", { tab = "ROBUX" })
					end })
				end
			end
		end
	end
	draw()
	local function refresh()
		local ok, r = State.request("profile.list")
		if ok and ctx.alive() then
			data = r
			draw()
		end
	end
	task.spawn(refresh)
	ctx.listen(function(changed)
		if changed.passes then
			refresh()
		end
	end)
end

return Screen
