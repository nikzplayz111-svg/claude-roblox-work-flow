--!strict
--[[
	The boss of the week. Each fight is simulated here; the HP your team takes off is added to
	one total for the whole game.
	The total is spread over several keys, so many servers can add to it at once, and each
	server saves up its damage and writes it once a minute. Nothing in those keys belongs to a
	single player. Your own part is in your save, and in this week's leaderboard.
	Without data stores (Studio) the total counts this server only.
]]
local DataStoreService = game:GetService("DataStoreService")
local RS = game:GetService("ReplicatedStorage")
local Combat = game:GetService("ServerScriptService").Combat
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local QuestService = require(script.Parent.QuestService)
local DungeonService = require(script.Parent.DungeonService)
local BoardService = require(script.Parent.BoardService)
local Loot = require(script.Parent.LootService)
local Simulator = require(Combat.Simulator)
local UnitBuilder = require(Combat.UnitBuilder)
local Categories = require(RS.CharacterData.Categories)
local Characters = require(RS.CharacterData.Characters)
local Dungeons = require(RS.DungeonData.Dungeons)
local WeekBoss = require(RS.DungeonData.WeekBoss)
local Enemies = require(RS.DungeonData.Enemies)
local Items = require(RS.ItemData.Items)
local Arena = require(RS.Shared.Arena)

local WeeklyService = { handlers = {} :: { [string]: any }, SHARDS = 10 }
local H = WeeklyService.handlers
local EVERY = 60
local BOSS_HP = 1e12 -- more than anyone can do
WeeklyService.ATTACK = 3.6 -- hits like the giant it is; good teams last the whole minute
local rng = Random.new()
local known: { [number]: number } = {} -- week -> damage read from the store
local readAt: { [number]: number } = {}
local pending: { [number]: number } = {} -- week -> damage not written yet
local store: any = nil

local function open(): any
	if WeeklyService._test then
		return WeeklyService._test
	elseif Data.isMemoryOnly() then
		return nil
	end
	if not store then
		local ok, s = pcall(function()
			return DataStoreService:GetDataStore("WeekBoss_v1")
		end)
		store = ok and s or nil
	end
	return store
end

local function total(week: number): number
	return (known[week] or 0) + (pending[week] or 0)
end

local function read(week: number)
	local s = open()
	if not s then
		return
	end
	readAt[week] = os.clock()
	local sum = 0
	for i = 1, WeeklyService.SHARDS do
		local ok, value = pcall(function()
			return s:GetAsync("W" .. week .. "_" .. i)
		end)
		if not ok then
			return -- keep the last good total
		end
		sum += tonumber(value) or 0
	end
	known[week] = math.max(known[week] or 0, sum)
end

-- Writes what this server saved up. What fails to write stays for the next try.
function WeeklyService.flush()
	local s = open()
	for week, amount in table.clone(pending) do
		if not s then
			known[week] = (known[week] or 0) + amount
			pending[week] = nil
		elseif amount > 0 then
			local key = "W" .. week .. "_" .. rng:NextInteger(1, WeeklyService.SHARDS)
			local ok = pcall(function()
				s:UpdateAsync(key, function(old: any)
					return (tonumber(old) or 0) + amount
				end)
			end)
			if ok then
				pending[week] -= amount
				known[week] = (known[week] or 0) + amount
				if pending[week] <= 0 then
					pending[week] = nil
				end
			end
		end
	end
end

-- A new week starts clean; rewards of the last one a player fought in stay claimable.
function WeeklyService.refresh(player: Player)
	local p = Data.get(player)
	local w = p.weekly
	local week, day = WeekBoss.week(), os.time() // 86400
	if w.week ~= week then
		p.weekly = { week = week, dealt = 0, best = 0, hits = 0, got = 0, day = day, used = 0, last = (w.hits or 0) > 0 and { week = w.week, got = w.got, dealt = w.dealt } or nil }
		Data.mark(player, "weekly")
	elseif w.day ~= day then
		w.day, w.used = day, 0
		Data.mark(player, "weekly")
	end
end

local function furthest(p: any): number
	local best = 1
	for i, d in Dungeons.list do
		if Dungeons.isUnlocked(p.cleared, d.id, "Normal") then
			best = i
		end
	end
	return best
end

-- Last week's total is read when somebody still has rewards from it.
local function totals(p: any): (number, number?)
	local week, last = p.weekly.week, p.weekly.last
	if not known[week] and not readAt[week] then
		read(week)
	end
	if last and os.clock() - (readAt[last.week] or -1e9) > 300 then
		read(last.week)
	end
	return total(week), last and total(last.week) or nil
end

local function describe(player: Player): any
	local p = Data.get(player)
	local now, before = totals(p)
	return { total = now, last = before, live = open() ~= nil, top = BoardService.top("weekly", 5) }
end

H["weekly.open"] = function(player: Player)
	WeeklyService.refresh(player)
	return true, describe(player)
end

-- One fight. Returns the simulation and the damage done. Public for balance tests.
function WeeklyService.fight(run: any, items: any, boss: any): (any, number)
	local units = UnitBuilder.team(run.team, items, run.formation, run.extra)
	local levels = 0
	local ids = {}
	for _, m in run.team do
		if m then
			ids[m.uid] = m.inst.id
		end
	end
	for _, u in units do
		levels += u.level
		if Categories.familyOf[Characters.get(ids[u.uid]).category] == boss.weak then
			table.insert(u.hooks, { kind = "static", when = "always", mods = { dmg = WeekBoss.FAMILY_BONUS } })
		end
	end
	local foe = UnitBuilder.enemy(boss.id, math.max(math.floor(levels / #units + 0.5), 1), 19, 3)
	foe.maxhp, foe.hp, foe.stats.hp = BOSS_HP, BOSS_HP, BOSS_HP
	foe.stats.atk *= WeeklyService.ATTACK
	foe.stats.sp *= WeeklyService.ATTACK
	table.insert(units, foe)
	local result = Simulator.run({ units = units, limit = WeekBoss.SECONDS, seed = rng:NextInteger(1, 2 ^ 31 - 1), budget = 0.006 })
	return result, math.floor(foe.maxhp - foe.hp)
end

H["weekly.fight"] = function(player: Player)
	if DungeonService.inRun(player) then
		return false, "Finish your dungeon first."
	end
	WeeklyService.refresh(player)
	local p = Data.get(player)
	if (p.cleared[WeekBoss.UNLOCK] or 0) < 1 then
		return false, "Clear " .. Dungeons.get(WeekBoss.UNLOCK).name .. " first."
	elseif p.weekly.used >= WeekBoss.TRIES then
		return false, "No attacks left today. You get " .. WeekBoss.TRIES .. " new ones at midnight UTC."
	end
	local run, none = DungeonService.prepare(player)
	if not run then
		return false, none
	end
	local w = p.weekly
	local boss = WeekBoss.of(w.week)
	local before = totals(p)
	w.used += 1 -- first, so two requests cannot share one attack
	local ok, result, dealt = pcall(WeeklyService.fight, run, p.items, boss)
	if not ok then
		w.used -= 1
		error(result)
	end
	local record = dealt > w.best
	w.dealt += dealt
	w.hits += 1
	w.best = math.max(w.best, dealt)
	pending[w.week] = (pending[w.week] or 0) + dealt
	Data.mark(player, "weekly")
	QuestService.bump(player, "weekhits")
	local reward = { coins = Arena.coins(2, furthest(p)), essence = 6, tokens = 2 }
	reward = Economy.reward(player, reward) :: any
	return true, { duel = { foe = Enemies.get(boss.id).name, back = "WeekBoss", weekly = { total = before, boss = boss.id }, views = result.views, events = result.events, time = result.time, win = true, place = boss.place,
		result = { dealt = dealt, record = record, before = before, total = total(w.week), reward = reward, down = result.time < WeekBoss.SECONDS - 0.5 } } }
end

-- Pays every beaten level that was not paid yet, this week's and last week's.
H["weekly.claim"] = function(player: Player)
	WeeklyService.refresh(player)
	local p = Data.get(player)
	local w = p.weekly
	local now, before = totals(p)
	local sum: { [string]: number }, items = {}, {}
	local function pay(from: number, to: number)
		for level = from + 1, to do
			for key, n in WeekBoss.rewards[level] do
				if key == "gear" then
					local item = Loot.gear(Dungeons.list[furthest(p)].id, 0.15 * level, nil, n)
					if Economy.count(p.items) < Economy.itemCapacity(player) then
						item.uid = Economy.addItem(player, item)
						table.insert(items, item)
					else
						sum.coins = (sum.coins or 0) + Items.sellValue({ id = item.id, r = item.r, lv = 0 })
					end
				else
					sum[key] = (sum[key] or 0) + n
				end
			end
		end
	end
	local paid = 0
	if w.last and before then
		local reached = WeekBoss.progress(before)
		paid += math.max(reached - w.last.got, 0)
		pay(w.last.got, reached)
		w.last = nil
	end
	if w.hits > 0 then
		local reached = WeekBoss.progress(now)
		paid += math.max(reached - w.got, 0)
		pay(w.got, reached)
		w.got = math.max(w.got, reached)
	end
	Data.mark(player, "weekly")
	if paid == 0 then
		return false, w.hits == 0 and "Hit the boss once first." or "Nothing to claim yet."
	end
	sum = Economy.reward(player, sum)
	return true, { reward = sum, items = items, levels = paid }
end

function WeeklyService.start()
	task.spawn(function()
		task.wait(5)
		while true do
			WeeklyService.flush()
			read(WeekBoss.week())
			task.wait(EVERY + math.random(0, 15))
		end
	end)
	game:BindToClose(WeeklyService.flush)
end

WeeklyService._known, WeeklyService._pending, WeeklyService._total = known, pending, total

return WeeklyService
