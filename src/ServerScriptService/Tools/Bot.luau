--!nonstrict
--[[
	A pretend player that plays through the real server handlers, for balance and
	regression checks. Studio command bar:
		print(require(game.ServerScriptService.Tools.Bot).play(80, 1))
	Nothing it does touches a DataStore or a real player.
]]
local RS = game:GetService("ReplicatedStorage")
local Services = game:GetService("ServerScriptService").Services
local Data = require(Services.DataService)
local Economy = require(Services.EconomyService)
local QuestService = require(Services.QuestService)
local DungeonService = require(Services.DungeonService)
local Characters = require(RS.CharacterData.Characters)
local Items = require(RS.ItemData.Items)
local Dungeons = require(RS.DungeonData.Dungeons)
local Cases = require(RS.CaseData.Cases)
local Quests = require(RS.QuestData.Quests)
local Config = require(RS.Shared.Config)
local Stats = require(RS.Shared.Stats)
local Progress = require(RS.Shared.Progress)

local Bot = {}
local handlers = {}
Bot.handlers = handlers
for _, name in { "QuestService", "CaseService", "CharacterService", "InventoryService", "DungeonService", "ShopService", "DuelService", "RaidService", "TradeService", "BoardService", "WeeklyService", "GuildService", "BaseService", "ProfileService", "GiftService", "FunnelService" } do
	for action, fn in require(Services[name]).handlers do
		handlers[action] = fn
	end
end

function Bot.new(id)
	local player = { UserId = -id, Name = "Bot" .. id, DisplayName = "Bot" .. id, Parent = game }
	local profile = Data._newProfile()
	Data._repair(profile)
	for _, case in Config.STARTER_CASES do
		profile.free[case] = 1
	end
	Data._profiles[player], Data._marks[player] = profile, {}
	QuestService.refresh(player)
	return player, profile
end

function Bot.call(player, action, args)
	return handlers[action](player, args or {})
end

local function power(p, c)
	return Stats.power(Stats.compute(Characters.get(c.id), c, (Items.gear(c, p.items))))
end
Bot.power = power

-- Best five by power, one copy each, at least one healer and one frontliner if owned.
local function buildTeam(player, p)
	local list = {}
	for uid, c in p.chars do
		table.insert(list, { uid = uid, c = c, def = Characters.get(c.id), pow = power(p, c) + c.lv * 8 })
	end
	table.sort(list, function(a, b)
		return a.pow > b.pow
	end)
	local pick, used = {}, {}
	local function take(test)
		for _, e in list do
			if #pick < 5 and not used[e.c.id] and test(e.def) then
				used[e.c.id] = true
				table.insert(pick, e)
				return
			end
		end
	end
	take(function(d) return d.role == "Tank" or d.role == "Warrior" end)
	take(function(d) return d.role == "Support" end)
	for _ = 1, 5 do
		take(function() return true end)
	end
	table.sort(pick, function(a, b)
		return (a.def.melee and 1 or 0) * 1e6 + a.c.lv > (b.def.melee and 1 or 0) * 1e6 + b.c.lv
	end)
	for s = 1, 5 do
		p.teams[1].slots[s] = pick[s] and pick[s].uid or ""
	end
	return pick
end

function Bot.runDungeon(player, dungeon, difficulty, pickBoon)
	local ok, r = Bot.call(player, "run.start", { dungeon = dungeon, difficulty = difficulty })
	if not ok then
		return nil, r
	end
	local room, time = r.room, r.room.time
	while true do
		DungeonService._runs[player].minTime = -1
		local ok2, n = Bot.call(player, "run.next", { boon = room.boons and room.boons[pickBoon or 1] })
		assert(ok2, n)
		if n.results then
			return n.results, time
		end
		room = n.room
		time += room.time
	end
end

-- One infinity run until the team falls. Returns the floor reached and the fight time.
function Bot.infinity(player, from, limit)
	local ok, r = Bot.call(player, "run.infinity", { from = from })
	assert(ok, r)
	local time, room = r.room.time, r.room
	while true do
		local run = DungeonService._runs[player]
		run.minTime = -1
		if run.index >= (limit or 1000) then
			local _, l = Bot.call(player, "run.leave", {})
			return l.results, time
		end
		local ok2, n = Bot.call(player, "run.next", { boon = room.boons and room.boons[1] })
		assert(ok2, n)
		if n.results then
			return n.results, time
		end
		room = n.room
		time += room.time
	end
end

-- A raid with these players. Returns each one's results and the last room.
function Bot.raid(players, id)
	local Raid = require(Services.RaidService)
	assert(Bot.call(players[1], "raid.create", { raid = id }))
	local group = Raid._groups[players[1]].id
	for i = 2, #players do
		assert(Bot.call(players[i], "raid.join", { id = group }))
	end
	assert(Bot.call(players[1], "raid.start"))
	local before, last = {}, 0
	for i, player in players do
		before[i] = Data.get(player).stats.runs or 0
	end
	local from = os.clock()
	while os.clock() - from < 50 do
		local busy = false
		for _, player in players do
			local run = DungeonService._runs[player]
			if run then
				busy = true
				last = run.index
				if run.minTime < 1e8 and not run.ready then
					run.minTime = -1
					Bot.call(player, "run.next", { room = run.index - 1 }) -- too late, must not count
					Bot.late = Bot.late or run.ready
					Bot.call(player, "run.next", { room = run.index })
				end
			end
		end
		if not busy then
			break
		end
		task.wait()
	end
	return last, Data.get(players[1]).raids[id] or 0
end

function Bot.spend(player, p)
	-- claim whatever is ready
	for _, q in Quests.journey do
		Bot.call(player, "quest.claim", { id = q.id })
	end
	for _, id in p.daily.list do
		Bot.call(player, "quest.claim", { id = id })
	end
	for _, q in Quests.achievements do
		if not p.claimed[q.id] then
			Bot.call(player, "quest.claim", { id = q.id })
		end
	end
	local team = buildTeam(player, p)
	-- hold back coins while someone is waiting to evolve
	local reserve, wantTokens, saving = 0, false, false
	for _, e in team do
		if e.c.ev < 2 and e.c.lv >= Config.LEVEL_CAPS[e.c.ev + 1] then
			local cost = Progress.evolveCost(e.def, e.c.ev, e.c.pr)
			reserve = math.max(reserve, cost.coins)
			saving = true
			for id, n in cost do
				if not Economy.currencies[id] and id ~= "boss_sigil" then
					while (p.mats[id] or 0) < n do
						if not Bot.call(player, "shop.buy", { id = "t_" .. id }) then
							wantTokens = true
							break
						end
					end
				end
			end
		end
	end
	for _, e in team do
		Bot.call(player, "char.autoequip", { uid = e.uid })
		Bot.call(player, "char.evolve", { uid = e.uid })
		if p.essence > 5 and not saving then
			Bot.call(player, "char.skill", { uid = e.uid })
		end
	end
	for _, tome in { "tome_grand", "tome_large", "tome_small" } do
		for _, e in team do
			if (p.mats[tome] or 0) > 0 then
				Bot.call(player, "char.study", { uid = e.uid, mat = tome })
			end
		end
	end
	-- half the coins go to gear upgrades, the rest to the best open case
	for _ = 1, 3 do
		for _, e in team do
			local weapon = e.c.eq.Weapon
			if weapon and p.coins > 500 + reserve then
				Bot.call(player, "item.upgrade", { uid = weapon })
			end
		end
	end
	for i = #Cases.list, 1, -1 do
		local case = Cases.list[i]
		if Cases.isUnlocked(p.cleared, case.id) and not (wantTokens and case.currency == "tokens") then
			while Economy.has(player, case.currency) >= case.price + (case.currency == "coins" and case.price * 0.5 + reserve or 0) and Economy.count(p.chars) < 600 do
				if not Bot.call(player, "case.open", { id = case.id, n = 1 }) then
					break
				end
			end
		end
	end
	-- release spares, sell unworn gear when the bag is getting full
	local byId, spare = {}, {}
	for uid, c in p.chars do
		if byId[c.id] or Economy.count(p.chars) > 200 and c.lv == 1 then
			table.insert(spare, uid)
		end
		byId[c.id] = uid
	end
	for _, uid in spare do
		Bot.call(player, "char.release", { uids = { uid } })
	end
	if Economy.count(p.items) > 60 then
		for uid in table.clone(p.items) do
			Bot.call(player, "item.sell", { uids = { uid } })
		end
	end
	buildTeam(player, p)
end

-- Plays n runs, always trying the furthest dungeon and stepping back after losses.
function Bot.play(n, id)
	local player, p = Bot.new(id or 1)
	local log = {}
	for _, case in Config.STARTER_CASES do
		assert(Bot.call(player, "case.open", { id = case, n = 1 }))
	end
	Bot.spend(player, p)
	local back, clock = 0, 0
	local firsts = {}
	for i = 1, n do
		local reach = 1
		for k, d in Dungeons.list do
			if Dungeons.isUnlocked(p.cleared, d.id, "Normal") then
				reach = k
			end
		end
		local d = Dungeons.list[math.max(reach - back, 1)]
		-- after a loss, or now and then: a hidden dungeon that is open and not cleared yet
		if back > 0 or i % 4 == 0 then
			for _, h in Dungeons.hidden do
				if (p.cleared[h.id] or 0) == 0 and Dungeons.isUnlocked(p.cleared, h.id, "Normal") and h.level <= Dungeons.list[reach].level and (p.grit[h.id .. ":Normal"] or 0) < 2 then
					d = h
					break
				end
			end
		end
		local res, time = Bot.runDungeon(player, d.id, "Normal", i % 3 + 1)
		assert(res, time)
		clock += time
		local lv, pow, k = 0, 0, 0
		for _, uid in p.teams[1].slots do
			local c = p.chars[uid]
			if c then
				lv += c.lv
				pow += power(p, c)
				k += 1
			end
		end
		if i <= 6 or i % math.max(math.floor(n / 25), 1) == 0 or res.firstClear then
			table.insert(log, ("%3d %-15s %-4s rooms %d/%d fight %3ds avgLv %.1f power %d coins %d gems %d chars %d items %d"):format(i, d.id, res.outcome, res.rooms, res.total, time, lv / k, pow, p.coins, p.gems, Economy.count(p.book), Economy.count(p.items)))
		end
		if res.firstClear and not d.land then
			table.insert(firsts, d.id .. "@" .. i)
		end
		if res.outcome == "won" then
			back = 0
		else
			back = math.min(back + 1, 2)
		end
		Bot.spend(player, p)
		if i % 5 == 0 then
			task.wait()
		end
	end
	Data._profiles[player], Data._marks[player] = nil, nil
	return table.concat(log, "\n") .. ("\nfight time total %.0f min"):format(clock / 60), p, table.concat(firsts, " ")
end

return Bot
