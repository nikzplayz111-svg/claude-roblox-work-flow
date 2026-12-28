--!strict
-- The boss of the week: the giant itself, the level everyone is working on, and the rewards.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Client = script.Parent.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Scene = require(Client.Scene)
local Sprite = require(Client.Sprite)
local Faces = require(Client.Faces)
local Cards = require(Client.Cards)
local Sfx = require(Client.Sfx)
local Categories = require(RS.CharacterData.Categories)
local Characters = require(RS.CharacterData.Characters)
local Dungeons = require(RS.DungeonData.Dungeons)
local Enemies = require(RS.DungeonData.Enemies)
local WeekBoss = require(RS.DungeonData.WeekBoss)
local ProfileId = require(RS.Shared.ProfileId)
local Items = require(RS.ItemData.Items)
local Rarity = require(RS.Shared.Rarity)

local Screen = { title = "BOSS OF THE WEEK", song = "boss" }

local function span(seconds: number): string
	local d, h, m = seconds // 86400, seconds % 86400 // 3600, seconds % 3600 // 60
	return d > 0 and d .. "d " .. h .. "h" or h > 0 and h .. "h " .. m .. "m" or m .. "m"
end

local function showResult(duel: any)
	local r = duel.result
	UI.modal({ title = r.record and "NEW RECORD!" or "GOOD HIT!", w = 460, h = 300, edge = Theme.gold, titleColor = Theme.gold }, function(body, close)
		local count = UI.text(body, "0", { 0, 8, 0, 40 }, { font = "title", size = 28, align = "c", color = Theme.gold, stroke = 2 })
		UI.text(body, r.down and "damage before your team went down" or "damage in one minute", { 0, 50, 0, 20 }, { size = 17, align = "c", color = Theme.muted })
		local was, now = WeekBoss.progress(r.before), WeekBoss.progress(r.total)
		UI.text(body, now > was and "You all beat level " .. now .. "! Claim your reward." or "It counts for everybody.", { 0, 80, 0, 22 }, { size = 18, font = "bold", align = "c", color = now > was and Theme.good or Theme.text })
		local holder = UI.frame(body, { "c", 124, 10, 40 })
		local w = Cards.bundle(holder, 0, 0, r.reward, { size = 34 })
		holder.Size = UDim2.fromOffset(w, 40)
		holder.Position = UDim2.new(0.5, -w / 2, 0, 124)
		UI.button(body, { "c", -0.01, 170, 40 }, { text = "OK", name = "HitOk", kind = "primary", onClick = close })
		Sfx.fanfare(r.record and 5 or 3)
		task.spawn(function()
			local from = os.clock()
			while count.Parent do
				local k = UI.motion and math.min((os.clock() - from) / 0.9, 1) or 1
				count.Text = UI.short(math.floor(r.dealt * (1 - (1 - k) ^ 3)))
				if k >= 1 then
					break
				end
				task.wait()
			end
			if count.Parent then
				UI.burst(body, 216, 28, Theme.gold, 22)
			end
		end)
	end)
end

local function rewardText(level: number): string
	local bits = {}
	for key, n in State.prize(WeekBoss.rewards[level]) do
		table.insert(bits, key == "gear" and "an item, " .. n .. " or better" or n .. " " .. select(3, Cards.info(key)))
	end
	table.sort(bits)
	return table.concat(bits, "\n")
end

function Screen.build(ctx: any, params: any)
	local root, W, H = ctx.root, ctx.W, ctx.H
	local boss = WeekBoss.of(WeekBoss.week())
	local def = Enemies.get(boss.id)
	local family = Categories.families[boss.weak]
	if params.result then
		local result = params.result
		params.result = nil
		task.delay(0.35, function()
			if ctx.alive() then
				showResult(result)
			end
		end)
	end
	local data: any = nil

	-- the giant
	local sideW = math.clamp(W * 0.31, 250, 310)
	local stageW = W - sideW
	local trackH = 92
	local scene = Scene.build(root, W, H, Dungeons.get(boss.place), 0.6)
	local size = math.floor(math.clamp(H - trackH - 128, 120, 288) / 24) * 24
	local cx, feet = stageW * 0.5, H - trackH - 14
	UI.frame(scene.root, { cx - size * 0.32, feet - 10, size * 0.64, 14 }, Theme.ink, { BackgroundTransparency = 0.5, ZIndex = 8 })
	local art = Sprite.label(scene.root, { ZIndex = 9, Size = UDim2.fromOffset(size, size) })
	Sprite.character(art, def.look, "Normal", 0)
	local face = Faces.attach(art, def.look, "Normal", 0, false, 10)
	local moods = { "smug", "angry", "smug", "laugh", "focus" }
	ctx.track(RunService.RenderStepped:Connect(function()
		local t = os.clock()
		local bob = UI.motion and math.floor(math.sin(t * 2.2) * 5) or 0
		art.Position = UDim2.fromOffset(math.floor(cx - size / 2), math.floor(feet - size + bob - 4))
		if face then
			face.set(moods[math.floor(t / 2.5) % #moods + 1])
			face.step(t)
		end
	end))

	-- its name and the shared bar
	local head = UI.panel(root, { 10, 8, stageW - 16, 84 }, { edge = Theme.bad, z = 12 })
	UI.text(head, def.name:upper(), { 14, 9, -120, 18 }, { font = "title", size = 14, color = Theme.bad, trunc = true })
	local clockText = UI.text(head, "", { -14, 9, 130, 18 }, { size = 15, align = "r", font = "bold", color = Theme.muted })
	UI.text(head, '"' .. boss.line .. '"', { 14, 29, -14, 18 }, { size = 15, color = Theme.muted, trunc = true })
	local bar = UI.bar(head, { 12, 52, -12, 22 }, Theme.hex(0xD8344E), 0, { text = "Loading...", size = 16 })

	-- weakness
	local weak = UI.panel(root, { 10, 98, math.min(stageW - 16, 330), 44 }, { edge = Theme.hex(family.color), notch = 2, z = 12 })
	UI.icon(weak, "sword", family.color, { 8, "c", 28, 28 })
	UI.text(weak, family.name .. " heroes do +" .. WeekBoss.FAMILY_BONUS .. "% damage", { 42, 5, -8, 18 }, { size = 16, font = "bold", color = Theme.hex(family.color), trunc = true })
	UI.text(weak, boss.why, { 42, 22, -8, 16 }, { size = 14, color = Theme.muted, trunc = true })

	-- rewards along the bottom
	local track = UI.frame(UI.panel(root, { 10, -8, stageW - 16, trackH - 6 }, { z = 12 }), { 0, 0, 0, 0 })
	local side = UI.frame(UI.panel(root, { -10, 8, sideW - 10, -8 }, { soft = true, z = 12 }), { 0, 0, 0, 0 })
	local draw: () -> ()

	local function refresh()
		local ok, r = State.request("weekly.open", nil, data ~= nil)
		if ok and ctx.alive() then
			data = r
			draw()
		end
	end

	function draw()
		local w = State.p.weekly
		local total = data and data.total or 0
		local level, into, need = WeekBoss.progress(total)
		if data then
			bar(need > 0 and 1 - into / need or 0, need > 0 and "Level " .. level + 1 .. ":  " .. UI.short(need - into) .. " HP left" or "Every level beaten! " .. UI.short(total) .. " damage")
		end
		-- track
		UI.clear(track)
		local ready = 0
		local tw = (stageW - 16 - 20) / #WeekBoss.rewards
		for i, reward in WeekBoss.rewards do
			local beaten, got = level >= i, w.got >= i
			if beaten and not got and w.hits > 0 then
				ready += 1
			end
			local tile = UI.panel(track, { 10 + (i - 1) * tw, 10, tw - 5, trackH - 26 }, { color = beaten and Theme.raised or Theme.slot, edge = beaten and not got and w.hits > 0 and Theme.gold or nil, notch = 2, flat = true })
			local s = math.min(tw - 14, 34)
			local key = reward.gear and "gear" or reward.rift_key and "rift_key" or reward.gems and "gems" or reward.boss_sigil and "boss_sigil" or "tokens"
			if key == "gear" then
				UI.icon(tile, "sword", Rarity.get(reward.gear).color, { "c", 4, s, s })
			else
				local icon, color = Cards.info(key)
				UI.icon(tile, icon, color, { "c", 4, s, s })
			end
			UI.text(tile, "LV " .. i, { 0, -4, 0, 12 }, { font = "title", size = 8, align = "c", color = beaten and Theme.gold or Theme.muted })
			if got then
				UI.icon(tile, "check", 0x74DB74, { -2, 2, 18, 18 }, { ZIndex = 5 })
			end
			UI.tip(tile, "<b>Level " .. i .. "</b>\n" .. rewardText(i) .. (got and "\nClaimed" or beaten and w.hits == 0 and "\nHit the boss once to claim it" or ""))
		end
		-- side
		UI.clear(side)
		local iw = sideW - 10 - 28
		local last = w.last and data and data.last and math.max(WeekBoss.progress(data.last) - w.last.got, 0) or 0
		UI.text(side, "YOUR PART THIS WEEK", { 14, 12, -14, 12 }, { font = "title", size = 9, color = Theme.gold })
		UI.text(side, UI.short(w.dealt), { 14, 28, -14, 28 }, { size = 28, font = "bold" })
		UI.text(side, w.hits > 0 and "Best hit " .. UI.short(w.best) or "Not hit yet", { 14, 56, -14, 18 }, { size = 15, color = Theme.muted })
		UI.text(side, "TOP THIS WEEK", { 14, 84, -14, 12 }, { font = "title", size = 9, color = Theme.gold })
		local top = data and data.top or {}
		local rows = math.clamp(math.floor((H - 16 - 104 - 172) / 22), 1, 5)
		for i = 1, math.min(#top, rows) do
			Cards.name(side, i .. ". " .. top[i].name, { 14, 100 + (i - 1) * 22, iw * 0.66, 20 }, { size = 16, trunc = true, font = "bold", color = i == 1 and Theme.gold or Theme.text }, ProfileId.iron(top[i].id))
			UI.text(side, UI.short(top[i].value), { -14, 100 + (i - 1) * 22, iw * 0.34, 20 }, { size = 16, align = "r" })
		end
		if #top == 0 then
			UI.text(side, data and "Nobody yet. Go first!" or "...", { 14, 100, -14, 20 }, { size = 15, color = Theme.muted })
		end
		if last + ready > 0 then
			UI.button(side, { 14, -118, -14, 40 }, { text = "CLAIM " .. last + ready .. (last + ready == 1 and " REWARD" or " REWARDS"), name = "WeeklyClaim", kind = "primary", size = 11, sound = "claim", onClick = function()
				local ok, r = State.request("weekly.claim")
				if ok then
					Cards.toastReward(r.reward)
					for _, item in r.items do
						UI.toast("New item: " .. Items.get(item.id).name .. " (" .. item.r .. ")", "gold", "sword", Rarity.get(item.r).color)
					end
					refresh()
				end
			end })
		else
			UI.text(side, "Each level you all beat pays everyone who hit the boss.", { 14, -114, -14, 36 }, { size = 14, wrap = true, color = Theme.muted })
		end
		local left = WeekBoss.TRIES - w.used
		for i = 1, WeekBoss.TRIES do
			UI.icon(side, "sword", i <= left and 0xF2BE2E or 0x3D3557, { 14 + (i - 1) * 26, -84, 24, 24 })
		end
		UI.text(side, left > 0 and left .. " left today" or "Back in " .. span(86400 - os.time() % 86400), { -14, -86, iw - 86, 24 }, { size = 15, align = "r", color = Theme.muted })
		local locked = (State.p.cleared[WeekBoss.UNLOCK] or 0) < 1
		UI.button(side, { 14, -12, -14, 58 }, { text = locked and "LOCKED" or "ATTACK", name = "WeeklyAttack", icon = locked and "lock" or "sword", iconColor = 0xFFFFFF, iconSize = 28, size = 15, kind = "good", disabled = locked or left <= 0, why = locked and "Clear " .. Dungeons.get(WeekBoss.UNLOCK).name .. " first." or "No attacks left today.", onClick = function()
			local ok, r = State.request("weekly.fight")
			if ok then
				App.go("Battle", { duel = r.duel })
			end
		end })
	end
	draw()
	task.spawn(function()
		while ctx.alive() do
			refresh()
			for _ = 1, 20 do
				clockText.Text = "Leaves in " .. span(WeekBoss.secondsLeft())
				task.wait(1)
				if not ctx.alive() then
					return
				end
			end
		end
	end)
	ctx.listen(function(changed)
		if changed.weekly or changed.cleared then
			draw()
		end
	end)
end

return Screen
