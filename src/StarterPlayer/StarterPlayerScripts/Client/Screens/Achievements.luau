--!strict
-- Long goals that count from the first day. The ones you can claim come first, then the closest.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Row = require(script.Parent.Quests).row
local Quests = require(RS.QuestData.Quests)
local Ironman = require(RS.Shared.Ironman)

local Screen = { title = "ACHIEVEMENTS", song = "menu" }

function Screen.build(ctx: any)
	local root, W = ctx.root, ctx.W
	UI.wall(root)
	local head = UI.text(root, "", { 14, 10, -14, 20 }, { size = 16, color = Theme.muted })
	local body = UI.frame(root, { 10, 38, -10, -8 })
	local function draw()
		local old = body:FindFirstChildOfClass("ScrollingFrame")
		local at = old and old.CanvasPosition or Vector2.zero
		UI.clear(body)
		local scroll = UI.scroll(body, { 0, 0, 0, 0 }, { auto = false })
		local rows, done = {}, 0
		for i, q in Quests.achievements do
			local n, ready, claimed = State.quest(q)
			if not (State.p.iron and Ironman.noQuest[q.stat]) then
				done += claimed and 1 or 0
				local place = ready and 0 or claimed and 2000 or 1000 - math.floor(math.min(n / q.goal, 1) * 900)
				table.insert(rows, { q = q, n = n, state = claimed and "claimed" or ready and "ready" or "open", key = place + i / 1000 })
			end
		end
		table.sort(rows, function(a, b)
			return a.key < b.key
		end)
		for i, r in rows do
			Row(scroll, (i - 1) * 68, W - 32, r.q, r.n, r.state)
		end
		head.Text = done .. " of " .. #rows .. " done"
		scroll.CanvasSize = UDim2.fromOffset(0, #rows * 68)
		scroll.CanvasPosition = at
	end
	draw()
	ctx.listen(function(changed)
		if changed.claimed or changed.stats then
			draw()
		end
	end)
end

return Screen
