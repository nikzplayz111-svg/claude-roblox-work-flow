--!strict
--[[
	Dungeon runs. The server owns the run: it builds each room, simulates the fight, holds
	the loot, and pays out at the end. The client plays back what it is sent and asks for
	the next room. A room cannot be finished faster than its fight at top playback speed.
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Combat = game:GetService("ServerScriptService").Combat
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local QuestService = require(script.Parent.QuestService)
local CharacterService = require(script.Parent.CharacterService)
local Loot = require(script.Parent.LootService)
local Fit = require(RS.Shared.Fit)
local LevelService = require(script.Parent.LevelService)
local Simulator = require(Combat.Simulator)
local UnitBuilder = require(Combat.UnitBuilder)
local Ability = require(RS.AbilityData.Ability)
local Characters = require(RS.CharacterData.Characters)
local Dungeons = require(RS.DungeonData.Dungeons)
local Endless = require(RS.DungeonData.Endless)
local Raids = require(RS.DungeonData.Raids)
local Items = require(RS.ItemData.Items)
local Drops = require(RS.ItemData.Drops)
local Specials = require(RS.ItemData.Specials)
local Materials = require(RS.ItemData.Materials)
local Quests = require(RS.QuestData.Quests)
local Config = require(RS.Shared.Config)
local Stats = require(RS.Shared.Stats)
local Collection = require(RS.Shared.Collection)
local Guilds = require(RS.Shared.Guilds)
local Rng = require(RS.Shared.Rng)
local PlayerLevel = require(RS.Shared.PlayerLevel)
local Ironman = require(RS.Shared.Ironman)

local DungeonService = { handlers = {} :: { [string]: any } }
local H = DungeonService.handlers
local runs: { [Player]: any } = {}
local rng = Random.new()

local boonById = {}
for _, b in Dungeons.boons do
	boonById[b.id] = b
end

local function addLoot(into: any, loot: any)
	into.coins += loot.coins
	into.xp += loot.xp
	into.tokens += loot.tokens
	into.essence += loot.essence
	for id, n in loot.mats do
		into.mats[id] = (into.mats[id] or 0) + n
	end
	for _, item in loot.items do
		table.insert(into.items, item)
	end
end

-- Loot, coin and XP bonuses: each character's own hooks once, shared hooks once.
local function economyMods(p: any, run: any): any
	local mods: any = { loot = 0, coins = 0, xp = 0 }
	local function scan(hooks: any)
		for _, h in hooks do
			if h.kind == "static" and (h.when == "always" or h.when == "team") then
				for _, key in { "loot", "coins", "xp" } do
					mods[key] += (h.mods[key] or 0) * (h.k or 1)
				end
			end
		end
	end
	for _, m in run.team do
		if m then
			scan(UnitBuilder.ownHooks(Characters.get(m.inst.id), m.inst))
			local _, gearHooks = Items.gear(m.inst, p.items)
			scan(gearHooks)
			if m.inst.v == "Gold" then
				mods.coins += 12
			end
		end
	end
	scan(run.extra)
	local event = Quests.activeEvent(os.time())
	if event then
		mods.coins += ((event.coins or 1) - 1) * 100
		mods.xp += ((event.xp or 1) - 1) * 100
		mods.loot += event.loot or 0
	end
	-- on top of all that: half for an ironman, double with a pass, a little less in a beaten dungeon
	mods.coinsX = (p.iron and Ironman.SHARE or run.owner and Economy.pass(run.owner, "coins") and 2 or 1) * (run.again and Config.REPEAT_COINS or 1)
	mods.xpX = run.owner and Economy.pass(run.owner, "xp") and 2 or 1
	mods.tokensX = p.iron and Ironman.SHARE or 1
	local insts = {}
	for _, m in run.team do
		if m then
			table.insert(insts, m.inst)
		end
	end
	mods.fit = Fit.scorer(insts, p.items)
	return mods
end

-- The enemies of a room. Public so balance tests use the real thing.
-- raid: { foes, tough, hit, boss } makes a room for several teams: how many there are in all, how
-- tough the crowd is and how hard it hits, and how strong the boss is. Just { tough } makes an
-- ordinary room harder.
function DungeonService.enemies(dungeon: any, difficulty: any, kind: string, roomIndex: number, r: Random, raid: any?): { any }
	local level = Dungeons.levelOf(dungeon, difficulty) + math.floor((roomIndex - 1) / 2)
	local out = {}
	local function place(id: string, row: number, y: number, tough: number?)
		local k = raid and (id == dungeon.boss and raid.boss or raid.tough) or 1 -- raid.boss is only there in a raid
		local foe = UnitBuilder.enemy(id, level, 22 - row * 2.6, y, (tough or 1) * k * (dungeon.tough or 1))
		if raid and raid.hit and id ~= dungeon.boss then
			foe.stats.atk *= raid.hit
			foe.stats.sp *= raid.hit
		end
		if dungeon.rule then
			for _, h in Dungeons.ruleHooks(dungeon, "foes") do
				table.insert(foe.hooks, h)
			end
		end
		table.insert(out, foe)
	end
	if raid and raid.foes then
		-- a crowd: one kind of enemy leads the room, and it stands in one of four ways
		local lead, way, n = Rng.pick(r, dungeon.foes), r:NextInteger(1, 4), raid.foes
		if kind == "boss" then
			place(dungeon.boss, 1, 3)
			n -= 1
		elseif kind == "elite" then
			place(dungeon.elite, 1.5, 2)
			place(dungeon.elite, 1.5, 4)
			n -= 2
		end
		for i = 1, n do
			local id = r:NextNumber() < 0.45 and lead or Rng.pick(r, dungeon.foes)
			local part = (i - 0.5) / n
			if way == 1 then -- four lines
				place(id, i % 4, part * 6)
			elseif way == 2 then -- a wedge with its tip at your team
				place(id, 3.4 - math.abs(part - 0.5) * 6.4, part * 6)
			elseif way == 3 then -- two groups, one at the top and one at the bottom
				place(id, i % 5 * 0.8, i % 2 == 0 and part * 2 or 4 + part * 2)
			else -- a ring
				place(id, 1.7 + math.cos(part * math.pi * 2) * 1.7, 3 + math.sin(part * math.pi * 2) * 2.8)
			end
		end
		return out
	end
	if kind == "boss" then
		place(dungeon.boss, 1, 3, 1 + 0.12 * (difficulty.i - 1))
		if difficulty.i >= 2 then
			place(Rng.pick(r, dungeon.foes), 0, 1)
		end
		if difficulty.i >= 3 then
			place(Rng.pick(r, dungeon.foes), 0, 5)
		end
		return out
	end
	if kind == "elite" then
		place(dungeon.elite, 2, 3, 1)
	end
	local n = kind == "elite" and 2 or math.min(3 + math.floor((roomIndex + difficulty.i + dungeon.i / 3) / 3), 5)
	for i = 1, n do
		local id = Rng.pick(r, dungeon.foes)
		place(id, i % 3, (i - 0.5) / n * 6)
	end
	return out
end

-- Remembers what a finished fight did to one player's team.
local function absorb(run: any, units: { any })
	run.roomKills, run.roomLoot = 0, nil
	run.carry = {}
	for _, u in units do
		if u.uid and u.member == run.member then
			local s = run.stats[u.uid]
			s.dealt += u.dealt
			s.healed += u.healed
			s.taken += u.taken
			s.kills += u.kills or 0
			local fraction = u.dead and 0.25 or math.min(u.hp / u.maxhp + Config.ROOM_HEAL, 1)
			run.carry[u.uid] = { hp = fraction, en = math.floor(u.en * 0.6) }
			run.fell = run.fell or u.dead or nil
		elseif u.side == 2 and u.dead and u.defId then
			run.roomKills += 1
		end
	end
end

-- One blessing by luck; the rarer ones come up less often.
local function draw(list: { any }): any
	local weights = {}
	for _, b in list do
		table.insert(weights, { b, Dungeons.boonTiers[b.tier].weight })
	end
	return Rng.weighted(rng, weights)
end

-- Three blessings to choose from. In the infinity dungeon they may come up again and stack.
-- lucky: at least one is rare or better. skip: ids not to show again.
local function offer(run: any, lucky: boolean?, skip: { string }?): { string }
	local pool, out = {}, {}
	for _, b in Dungeons.boons do
		if (not run.taken[b.id] or b.heal or run.mode == "infinity") and not (skip and table.find(skip, b.id)) then
			table.insert(pool, b)
		end
	end
	for i = 1, 3 do
		local from = pool
		if lucky and i == 1 then
			from = {}
			for _, b in pool do
				if b.tier > 1 then
					table.insert(from, b)
				end
			end
		end
		local b = draw(#from > 0 and from or pool)
		table.remove(pool, table.find(pool, b))
		table.insert(out, b.id)
	end
	return Rng.shuffle(rng, out)
end

local function bless(run: any, id: string)
	local boon = boonById[id]
	run.taken[id] = true
	if boon.heal then
		for _, c in run.carry or {} do
			c.hp = math.min(math.max(c.hp + boon.heal, 0.3), 1)
		end
	else
		for _, h in Ability.parseHooks(boon.hooks) do
			table.insert(run.extra, h)
		end
	end
end

local function enterFloor(run: any)
	run.dungeon, run.difficulty = Endless.floor(run.index)
	run.rooms[run.index] = Endless.kind(run.index)
end

local function playRoom(player: Player, run: any): any
	local p = Data.get(player)
	if run.mode == "infinity" then
		enterFloor(run)
	end
	local kind = run.rooms[run.index]
	run.startedAt = os.clock()
	run.boons = nil
	local dare = run.dare
	run.dare, run.dared = nil, dare
	if kind == "treasure" then
		run.minTime, run.won = 0.8, true
		run.roomLoot = Loot.room(run.dungeon, run.difficulty, kind, economyMods(p, run))
		if run.mode ~= "infinity" then
			run.boons = offer(run)
		end
		return { index = run.index, kind = kind, loot = run.roomLoot, time = 0, boons = run.boons, place = run.dungeon.id }
	end
	local units = UnitBuilder.team(run.team, p.items, run.formation, run.extra, run.carry)
	local foes = DungeonService.enemies(run.dungeon, run.difficulty, kind, run.index, rng, dare and { tough = Dungeons.DARE.tough } or nil)
	for _, foe in foes do
		table.insert(units, foe)
	end
	local result = Simulator.run({ units = units, seed = rng:NextInteger(1, 2 ^ 31 - 1), budget = 0.006 })
	run.minTime, run.won = result.time / Economy.topSpeed(player) - 0.6, result.win
	absorb(run, result.units)
	if kind == "boss" then
		run.bossTime = result.time
	end
	if run.won then
		run.roomLoot = Loot.room(run.dungeon, run.difficulty, kind, economyMods(p, run))
		if dare then
			addLoot(run.roomLoot, Loot.room(run.dungeon, run.difficulty, kind, economyMods(p, run)))
		end
		if run.mode == "infinity" then
			-- a spin: one blessing, and luck decides which
			run.boons = run.index % Endless.BOON_EVERY == 0 and { draw(Dungeons.boons).id } or nil
		elseif run.index < #run.rooms then
			run.boons = offer(run, dare)
		end
	end
	return { dared = dare, index = run.index, kind = kind, views = result.views, events = result.events, time = result.time, win = result.win, loot = run.roomLoot, boons = run.boons, place = run.dungeon.id }
end

-- Banks the room that just finished.
local function bank(player: Player, run: any)
	if run.banked == run.index then
		return
	end
	run.banked = run.index
	if run.won and run.roomLoot then
		addLoot(run.loot, run.roomLoot)
		LevelService.add(player, PlayerLevel.PER_ROOM)
		if run.mode == "infinity" then
			local record = Data.get(player).infinity
			if run.index > record.best then
				record.best = run.index
				Data.mark(player, "infinity")
				run.newBest = true
				run.gems = (run.gems or 0) + Endless.gems(run.index)
			end
		end
	end
	if (run.roomKills or 0) > 0 then
		QuestService.bump(player, "kills", run.roomKills)
		run.kills += run.roomKills
		run.roomKills = 0
	end
	if run.won and run.rooms[run.index] == "boss" then
		QuestService.bump(player, "bosses")
	end
	if run.won and run.dared then
		QuestService.bump(player, "dares")
	end
end

local function finish(player: Player, outcome: string, rate: number): any
	local run = runs[player]
	runs[player] = nil
	local p = Data.get(player)
	local loot = run.loot
	loot.coins = math.floor(loot.coins * rate)
	loot.xp = math.floor(loot.xp * rate)
	local firstClear = false
	loot.gems = run.gems or 0
	if outcome == "won" and run.mode ~= "infinity" then
		local unique = Loot.unique(run.mode == "raid" and run.raidId or run.dungeon.id, economyMods(p, run))
		if unique then
			table.insert(loot.items, unique)
		end
	end
	if run.mode == "raid" then
		if outcome == "won" then
			firstClear = (p.raids[run.raidId] or 0) == 0
			p.raids[run.raidId] = (p.raids[run.raidId] or 0) + 1
			Data.mark(player, "raids", run.raidId)
			QuestService.bump(player, "raids")
			local best = Drops.WIN
			if run.raidId == "guild" then
				-- the first one each day pays the most
				local day = os.time() // 86400
				firstClear = false
				loot.gems += p.guild.raidDay ~= day and 20 or 4
				best = p.guild.raidDay ~= day and "Epic" or best
				p.guild.raidDay = day
				Data.mark(player, "guild")
				QuestService.bump(player, "guildraids")
			else
				loot.gems += Raids.gems(Raids.byId[run.raidId], firstClear)
				-- the first win always brings the prize of this raid
				if firstClear or rng:NextNumber() < Raids.PRIZE then
					local prize = Raids.byId[run.raidId].prize
					table.insert(loot.items, { id = prize, r = Specials.rarityOf(prize) })
				end
			end
			table.insert(loot.items, Loot.atLeast(run.dungeon.land, run.difficulty.rarityShift + Drops.WIN_SHIFT, best, economyMods(p, run).fit))
		end
	elseif run.mode == "infinity" then
		QuestService.bump(player, "floors", run.won and run.banked == run.index and run.index - run.from + 1 or run.index - run.from)
	elseif outcome == "won" then
		p.grit[run.grit] = nil
		Data.mark(player, "grit", run.grit)
		QuestService.bump(player, "clears")
		QuestService.bump(player, "clear:" .. run.dungeon.id)
		if run.dungeon.land then
			QuestService.bump(player, "hiddenruns")
		end
		if (p.cleared[run.dungeon.id] or 0) < run.difficulty.i then
			p.cleared[run.dungeon.id] = run.difficulty.i
			Data.mark(player, "cleared", run.dungeon.id)
			firstClear = true
			loot.gems = run.dungeon.land and 3 + 2 * run.difficulty.i or 8 + 4 * run.difficulty.i + 2 * run.dungeon.i
			if run.dungeon.land and run.difficulty.i == 1 then
				QuestService.bump(player, "hidden")
			end
		end
		-- stars stay once earned, and each new one pays
		local had = p.stars[run.grit] or 0
		local now = bit32.bor(had, 1, run.fell and 0 or 2, (run.bossTime or math.huge) <= Dungeons.STAR_SECONDS and 4 or 0)
		run.stars = { had = had, now = now }
		if now ~= had then
			local new = Dungeons.starCount(now) - Dungeons.starCount(had)
			p.stars[run.grit] = now
			Data.mark(player, "stars", run.grit)
			QuestService.bump(player, "chstars", new)
			loot.gems += new * Dungeons.starGems(run.dungeon)
		end
	end
	if run.grit and outcome == "lost" then
		p.grit[run.grit] = math.min((p.grit[run.grit] or 0) + 1, Config.GRIT_MAX)
		Data.mark(player, "grit", run.grit)
	end
	QuestService.bump(player, "runs")
	if p.iron then
		loot.gems = Ironman.cut({ gems = loot.gems }).gems -- coins and tokens were halved room by room
	end
	Economy.grant(player, { coins = loot.coins, tokens = loot.tokens, gems = loot.gems, essence = loot.essence })
	Economy.grant(player, loot.mats)
	local space = Economy.itemCapacity(player) - Economy.count(p.items)
	local sold = 0
	for _, item in loot.items do
		if space > 0 or Specials.unique[item.id] then -- a full bag never costs anyone a unique
			item.uid = Economy.addItem(player, item)
			space -= 1
		else
			item.sold = true
			local value = Items.sellValue({ id = item.id, r = item.r, lv = 0 })
			sold += value
			Economy.add(player, "coins", value)
		end
	end
	local team = {}
	for _, m in run.team do
		if m then
			local levels = CharacterService.addXp(player, m.uid, loot.xp)
			local s = run.stats[m.uid]
			table.insert(team, { uid = m.uid, id = m.inst.id, v = m.inst.v, ev = Stats.look(m.inst), lv = m.inst.lv, levels = levels, dealt = math.floor(s.dealt), healed = math.floor(s.healed), taken = math.floor(s.taken), kills = s.kills })
		end
	end
	return { outcome = outcome, dungeon = run.dungeon.id, difficulty = run.difficultyName, loot = loot, team = team, firstClear = firstClear, kills = run.kills, rooms = run.won and run.banked == run.index and run.index or run.index - 1, total = #run.rooms, time = math.floor(os.clock() - run.began), soldOverflow = sold > 0 and sold or nil,
		mode = run.mode, best = run.mode == "infinity" and p.infinity.best or nil, newBest = run.newBest, raid = run.raidId, from = run.from, stars = run.stars }
end

-- A run with the active team in it, not started yet. count: only the strongest so many.
local function prepare(player: Player, count: number?): (any, string?)
	local p = Data.get(player)
	local preset = p.teams[p.team]
	local list = {}
	for slot = 1, Config.TEAM_SIZE do
		local uid = preset.slots[slot]
		local inst = p.chars[uid]
		if inst then
			table.insert(list, { slot = slot, uid = uid, inst = inst, power = Stats.power(Stats.compute(Characters.get(inst.id), inst, (Items.gear(inst, p.items)))) })
		end
	end
	if #list == 0 then
		return nil, "Put someone on your team first."
	end
	table.sort(list, function(a, b)
		return a.power > b.power
	end)
	local team, stats = { false, false, false, false, false } :: { any }, {}
	for i, m in list do
		if i <= (count or Config.TEAM_SIZE) then
			team[m.slot] = { uid = m.uid, inst = m.inst }
			stats[m.uid] = { dealt = 0, healed = 0, taken = 0, kills = 0 }
		end
	end
	local extra = Collection.hooks(p.claimed)
	if p.guild.id ~= "" then
		table.move(Guilds.hooks(p.guild.level or 1), 1, 1, #extra + 1, extra)
	end
	return {
		owner = player, index = 1, team = team, formation = preset.form, extra = extra, stats = stats, taken = {}, kills = 0, began = os.clock(),
		loot = { coins = 0, xp = 0, tokens = 0, essence = 0, mats = {}, items = {} },
	}
end

-- Starts the first room; gives the cost back if something breaks.
local function launch(player: Player, run: any, cost: { [string]: number }): (boolean, any)
	runs[player] = run
	local okRoom, room = pcall(playRoom, player, run)
	if runs[player] ~= run then
		return false, "The run has ended." -- left while the fight was being worked out
	end
	if not okRoom then
		runs[player] = nil
		Economy.grant(player, cost)
		error(room)
	end
	return true, room
end

H["run.start"] = function(player: Player, a: any)
	local p = Data.get(player)
	if runs[player] then
		return false, "You are already in a dungeon."
	end
	local dungeon = type(a.dungeon) == "string" and Dungeons.get(a.dungeon)
	local difficulty = type(a.difficulty) == "string" and Dungeons.difficulties[a.difficulty]
	if not dungeon or not difficulty then
		return false, "Unknown dungeon."
	elseif not Dungeons.isUnlocked(p.cleared, a.dungeon, a.difficulty) then
		return false, "This dungeon is still locked."
	end
	local run, none = prepare(player)
	if not run then
		return false, none
	end
	local extra, cost = run.extra, {}
	for _, slot in { "potion", "meal" } do
		local id = a[slot]
		if id ~= nil then
			local m = type(id) == "string" and Materials.get(id)
			if not m or not m.use or m.use.slot ~= slot then
				return false, "That is not a " .. slot .. "."
			end
			cost[m.id] = 1
			for _, h in Ability.parseHooks(m.use.run) do
				table.insert(extra, h)
			end
		end
	end
	if difficulty.key then
		cost[difficulty.key] = 1
	end
	local ok, err = Economy.spend(player, cost)
	if not ok then
		return false, err
	end
	run.dungeon, run.difficulty, run.difficultyName, run.rooms = dungeon, difficulty, a.difficulty, Dungeons.rooms(dungeon, difficulty)
	run.again = (p.cleared[dungeon.id] or 0) >= difficulty.i
	if dungeon.rule then
		for _, h in Dungeons.ruleHooks(dungeon, "team") do
			table.insert(extra, h)
		end
	end
	-- losing makes the next try at the same place easier, so nobody can get stuck
	run.grit = dungeon.id .. ":" .. a.difficulty
	local grit = (p.grit[run.grit] or 0) * Config.GRIT_BONUS
	if grit > 0 then
		for _, h in Ability.parseHooks(("always: dmg %d, hp %d"):format(grit, grit)) do
			table.insert(extra, h)
		end
	end
	local started, room = launch(player, run, cost)
	if not started then
		return false, room
	end
	return true, { dungeon = dungeon.id, difficulty = a.difficulty, rooms = run.rooms, room = room }
end

-- The infinity dungeon. from: 1, or any floor just after a boss already beaten.
H["run.infinity"] = function(player: Player, a: any)
	local p = Data.get(player)
	if runs[player] then
		return false, "You are already in a dungeon."
	end
	local from = a.from == nil and 1 or a.from
	if type(from) ~= "number" or from < 1 or from ~= math.floor(from) or (from - 1) % Endless.CHECKPOINT ~= 0 or from > Endless.checkpoint(p.infinity.best) then
		return false, "You have not reached that floor yet."
	end
	local run, none = prepare(player)
	if not run then
		return false, none
	end
	run.mode, run.index, run.from, run.rooms, run.difficultyName = "infinity", from, from, {}, "Infinity"
	-- the blessings of the floors that were skipped
	local gifts = {}
	for _ = 1, math.floor((from - 1) / Endless.BOON_EVERY) do
		local pick
		repeat
			pick = draw(Dungeons.boons)
		until not pick.heal
		bless(run, pick.id)
		gifts[pick.id] = (gifts[pick.id] or 0) + 1
	end
	local started, room = launch(player, run, {})
	if not started then
		return false, room
	end
	return true, { mode = "infinity", dungeon = room.place, difficulty = "Normal", rooms = {}, room = room, best = p.infinity.best, gifts = gifts }
end

H["run.next"] = function(player: Player, a: any)
	local run = runs[player]
	if not run then
		return false, "You are not in a dungeon."
	end
	if run.mode == "raid" then
		return run.next(a)
	end
	if os.clock() - run.startedAt < run.minTime then
		return false, "The fight is not over yet."
	end
	bank(player, run)
	if not run.won then
		return true, { results = finish(player, "lost", run.mode and 1 or 0.6) }
	elseif run.mode ~= "infinity" and run.index >= #run.rooms then
		return true, { results = finish(player, "won", 1) }
	end
	if run.boons then
		bless(run, table.find(run.boons, a.boon) and a.boon or run.boons[1])
	end
	run.index += 1
	run.dare = a.dare == true and not run.mode and run.rooms[run.index] ~= "treasure" or nil
	run.won, run.roomLoot = false, nil
	local room = playRoom(player, run)
	if runs[player] ~= run then
		return false, "The run has ended."
	end
	return true, { room = room }
end

-- Three other blessings, once per run.
H["run.reroll"] = function(player: Player)
	local run = runs[player]
	if not run or run.mode or not run.boons then
		return false, "There is nothing to choose right now."
	elseif run.rerolled then
		return false, "You can only do that once per run."
	end
	run.rerolled = true
	run.boons = offer(run, run.dared, run.boons)
	return true, { boons = run.boons }
end

H["run.leave"] = function(player: Player)
	local run = runs[player]
	if not run then
		return false, "You are not in a dungeon."
	end
	local over = os.clock() - run.startedAt >= run.minTime
	if over then
		bank(player, run)
	end
	-- walking away after the last fight was won still counts as a clear
	local done = over and run.won and not run.mode and run.index >= #run.rooms
	return true, { results = finish(player, done and "won" or "left", (run.mode or over and run.won) and 1 or 0.6) }
end

-- Called before the final save, so leaving mid-run keeps what was earned.
function DungeonService.cleanup(player: Player)
	if runs[player] and Data.get(player) then
		H["run.leave"](player)
	end
	runs[player] = nil
end

function DungeonService.inRun(player: Player): boolean
	return runs[player] ~= nil
end

DungeonService._runs = runs -- used by Tools.Bot
-- used by RaidService
DungeonService.prepare, DungeonService.absorb, DungeonService.offer, DungeonService.bless, DungeonService.bank, DungeonService.finish, DungeonService.economyMods = prepare, absorb, offer, bless, bank, finish, economyMods

Players.PlayerRemoving:Connect(function(player)
	task.delay(30, function()
		runs[player] = nil
	end)
end)

return DungeonService
