--!strict
-- The infinity dungeon: your best floor and where to start from.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Scene = require(Client.Scene)
local Endless = require(RS.DungeonData.Endless)

local Screen = { title = "INFINITY DUNGEON", song = "menu" }

local RULES = {
	{ "door", 0x8E99B0, "Every floor is one level deeper than the last, and there is no end." },
	{ "skull", 0xE0506A, "An elite waits on every floor ending in 5 and a boss on every tenth floor." },
	{ "star", 0xF2BE2E, "Every 3 floors a spin gives your team one random blessing. They stack until you fall." },
	{ "coin", 0xF2BE2E, "Each floor adds 2% more coins and drops, up to 200%. Loot gets rarer too, and deep bosses drop the best gear." },
	{ "chest", 0xC9603A, "You always keep everything from the floors you cleared, even when you fall." },
}

-- Shared with the results screen.
function Screen.enter(from: number): boolean
	UI.loading(true, "ENTERING")
	local ok, r = State.request("run.infinity", { from = from }, true)
	if not ok and r == "You are already in a dungeon." then
		State.request("run.leave", nil, true)
		ok, r = State.request("run.infinity", { from = from }, true)
	end
	UI.loading(false)
	if ok then
		App.go("Battle", { run = r })
	else
		UI.toast(tostring(r), "bad")
	end
	return ok
end

function Screen.build(ctx: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	UI.frame(root, { 0, 0, 0, 0 }, Theme.night)
	local best = State.p.infinity.best
	local from = Endless.checkpoint(best)
	local lw = math.floor((W - 28) * 0.52)
	local frame = UI.panel(root, { 10, 10, lw, -10 }, { edge = Theme.gold })
	local art = UI.frame(frame, { 3, 3, -3, -3 }, nil, { ClipsDescendants = true, ZIndex = 2 })
	Scene.build(art, lw - 6, H - 26, Endless.theme(math.max(best, 1)), 0.62)
	UI.text(art, "BEST FLOOR", { 0, H * 0.12, 0, 18 }, { font = "title", size = 13, align = "c", stroke = 3, z = 10 })
	UI.text(art, tostring(best), { 0, H * 0.12 + 26, 0, 60 }, { font = "title", size = 44, align = "c", color = Theme.gold, stroke = 4, z = 10 })
	UI.text(art, best > 0 and "Loot +" .. math.floor(Endless.bonus(best) * 100 + 0.5) .. "% on that floor. Go deeper for more." or "How deep can your team go?", { 0, H * 0.12 + 94, 0, 20 }, { size = 17, font = "bold", align = "c", stroke = 2, z = 10 })
	local empty = true
	for _, uid in State.p.teams[State.p.team].slots do
		empty = empty and State.p.chars[uid] == nil
	end
	local bw = lw - 46
	local function start(at: { any }, floor: number, kind: string, text: string)
		UI.button(art, at, { text = text, name = "Start" .. floor, size = 12, kind = kind, z = 12, disabled = empty, why = "Put someone on your team first.", onClick = function()
			Screen.enter(floor)
		end })
	end
	if from > 1 then
		start({ 20, -14, bw * 0.36, 48 }, 1, "plain", "FLOOR 1")
		start({ 20 + bw * 0.36 + 8, -14, bw * 0.64 - 8, 48 }, from, "good", "START AT FLOOR " .. from)
	else
		start({ 20, -14, bw, 48 }, 1, "good", "ENTER")
	end

	local right = UI.panel(root, { lw + 18, 10, -10, -10 }, { soft = true })
	local rw = W - lw - 28
	UI.text(right, "HOW IT WORKS", { 16, 14, -16, 14 }, { font = "title", size = 11, color = Theme.gold })
	local scroll = UI.scroll(right, { 16, 38, -10, -66 }, { auto = false })
	local y = 0
	for _, rule in RULES do
		local lines = math.ceil(#rule[3] * 8.4 / (rw - 92))
		UI.icon(scroll, rule[1], rule[2], { 0, y, 34, 34 })
		UI.text(scroll, rule[3], { 44, y, rw - 86, lines * 17 + 2 }, { size = 16, wrap = true, valign = "t" })
		y += math.max(lines * 17, 34) + 12
	end
	if from > 1 then
		UI.text(scroll, "Starting deeper gives you the blessings of the floors you skip, picked at random.", { 0, y, rw - 40, 38 }, { size = 15, wrap = true, valign = "t", color = Theme.info })
		y += 40
	end
	scroll.CanvasSize = UDim2.fromOffset(0, y)
	UI.button(right, { 16, -14, -16, 42 }, { text = "LEADERBOARD", name = "Boards", icon = "crown", iconColor = 0xF2BE2E, kind = "plain", onClick = function()
		App.go("Boards", { tab = "infinity" })
	end }).gui.Size = UDim2.new(1, -32, 0, 42)
end

return Screen
