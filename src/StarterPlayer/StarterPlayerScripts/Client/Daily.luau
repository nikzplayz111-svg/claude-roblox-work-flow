--!strict
-- The daily gift calendar.
local RS = game:GetService("ReplicatedStorage")
local UI = require(script.Parent.UI)
local Theme = require(script.Parent.Theme)
local State = require(script.Parent.State)
local Sfx = require(script.Parent.Sfx)
local Cards = require(script.Parent.Cards)
local Quests = require(RS.QuestData.Quests)

local Daily = {}
local shownOn = 0

-- "5h 12m" until the next gift (midnight UTC).
function Daily.countdown(): string
	local left = 86400 - os.time() % 86400
	return left >= 3600 and string.format("%dh %02dm", math.floor(left / 3600), math.floor(left / 60) % 60) or string.format("%dm %02ds", math.floor(left / 60), left % 60)
end

function Daily.ready(): boolean
	return not State.p.login.claimed
end

-- Lets the server roll the day over when midnight passed while playing.
function Daily.check()
	if State.p.login.day ~= math.floor(os.time() / 86400) then
		State.request("day.check", nil, true)
	end
end

function Daily.show()
	Daily.check()
	local w = math.min(UI.W - 20, 690)
	UI.modal({ title = "DAILY GIFT", w = w, h = 300, edge = Theme.gold }, function(body, close)
		local iw = w - 28
		local line = UI.text(body, "", { 0, 0, 0, 20 }, { size = 16, color = Theme.muted })
		local row = UI.frame(body, { 0, 28, 0, 150 })
		local foot = UI.frame(body, { 0, -0.01, 0, 44 })
		local cw = iw / 7
		local boxes = {}
		local function draw()
			UI.clear(row)
			UI.clear(foot)
			local login = State.p.login
			for i, full in Quests.login do
				local reward = State.prize(full)
				local today = i == login.streak
				local got = i < login.streak or today and login.claimed
				local grand = i == #Quests.login
				local box = UI.panel(row, { (i - 1) * cw, today and 0 or 8, cw - 6, today and 146 or 130 }, { color = today and Theme.raised or grand and Theme.hex(0x4A3A22) or Theme.slot, edge = today and Theme.gold or nil, notch = 3 })
				boxes[i] = box
				UI.text(box, today and "TODAY" or "DAY " .. i, { 0, 9, 0, 12 }, { font = "title", size = 8, align = "c", color = today and Theme.gold or Theme.muted })
				local keys = Cards.sortedKeys(reward)
				local size = #keys == 1 and 44 or #keys == 2 and 32 or 24
				local y = 28
				for _, key in keys do
					local icon, color, name, tip = Cards.info(key)
					local art = UI.icon(box, icon, color, { #keys == 1 and "c" or 10, y, size, size })
					UI.tip(art, "<b>" .. name .. "</b>\n" .. tip)
					if #keys == 1 then
						UI.text(box, UI.short(reward[key]), { 0, y + size + 4, 0, 20 }, { size = 19, font = "bold", align = "c" })
					else
						UI.text(box, UI.short(reward[key]), { size + 14, y, -4, size }, { size = 16, font = "bold" })
					end
					y += size + 3
				end
				if got then
					UI.frame(box, { 3, 3, -3, -3 }, Theme.ink, { BackgroundTransparency = 0.4, ZIndex = 5 })
					UI.icon(box, "check", 0x74DB74, { "c", "c", 52, 52 }, { ZIndex = 6 })
				end
			end
			if login.claimed then
				UI.text(foot, "Next gift in " .. Daily.countdown(), { 0, 0, -160, 0 }, { size = 17, font = "bold" }).Name = "Timer"
				UI.button(foot, { -0.01, 2, 150, 40 }, { text = "CLOSE", name = "DailyClose", kind = "quiet", onClick = close })
			else
				UI.button(foot, { "c", 0, 260, 44 }, { text = "CLAIM TODAY'S GIFT", name = "DailyClaim", kind = "primary", size = 11, sound = "claim", onClick = function()
					local day = State.p.login.streak
					local ok, r = State.request("login.claim")
					if not ok or not body.Parent then
						return
					end
					Sfx.fanfare(day == 7 and 7 or 3)
					local x, y = (day - 0.5) * cw, 28 + 70
					UI.burst(body, x, y, Theme.gold, day == 7 and 50 or 26, 260)
					Cards.toastReward(r.reward)
					draw()
					local pop = UI.new("UIScale", boxes[day], { Scale = 1.18 })
					UI.tween(pop, 0.3, { Scale = 1 }, Enum.EasingStyle.Bounce)
				end })
			end
			line.Text = login.claimed and "Claimed! The next one is ready tomorrow." or "One gift a day, the big one on day 7. If you miss a day, it waits for you."
		end
		draw()
		task.spawn(function()
			while body.Parent do
				local timer = foot:FindFirstChild("Timer")
				if timer then
					(timer :: TextLabel).Text = "Next gift in " .. Daily.countdown()
				end
				task.wait(1)
				if State.p.login.day ~= math.floor(os.time() / 86400) then
					Daily.check()
					if body.Parent then
						draw()
					end
				end
			end
		end)
	end)
end

-- Another profile has its own gift.
function Daily.again()
	shownOn = 0
end

-- Pops up by itself once per day, when a gift is waiting.
function Daily.offer()
	Daily.check()
	local today = math.floor(os.time() / 86400)
	if Daily.ready() and shownOn ~= today then
		shownOn = today
		Daily.show()
	end
end

return Daily
