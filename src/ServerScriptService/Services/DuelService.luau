--!strict
--[[
	Team duels. Two kinds of opponent, always told apart on screen:
		house teams  three computer teams built around your own strength
		players      anyone on the same server who accepts your challenge

	Nobody puts anything of their own at stake. Players pick what they play FOR and the game
	pays it to the winner, a few times a day. Roblox does not allow wagering items, heroes or
	currency of value on an outcome, so do not add a stake here.
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Combat = game:GetService("ServerScriptService").Combat
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local QuestService = require(script.Parent.QuestService)
local DungeonService = require(script.Parent.DungeonService)
local Loot = require(script.Parent.LootService)
local Simulator = require(Combat.Simulator)
local UnitBuilder = require(Combat.UnitBuilder)
local Characters = require(RS.CharacterData.Characters)
local Cases = require(RS.CaseData.Cases)
local Dungeons = require(RS.DungeonData.Dungeons)
local Arena = require(RS.Shared.Arena)
local Config = require(RS.Shared.Config)
local Rarity = require(RS.Shared.Rarity)
local Rng = require(RS.Shared.Rng)
local Stats = require(RS.Shared.Stats)
local Synergy = require(RS.Shared.Synergy)

local DuelService = { handlers = {} :: { [string]: any } }
local H = DuelService.handlers
local rng = Random.new()
local rivals: { [Player]: { any } } = {}
local invites: { [Player]: { [Player]: any } } = {} -- [who was asked][who asks]
local Push = RS:WaitForChild("Remotes"):WaitForChild("Push") :: RemoteEvent

local function today(): number
	return math.floor(os.time() / 86400)
end

function DuelService.refresh(player: Player)
	local a = Data.get(player).arena
	if a.day ~= today() then
		a.day, a.used, a.met = today(), 0, {}
		Data.mark(player, "arena")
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

-- The active team as units on the left side, everyone at the arena level.
local function teamOf(p: any): ({ any }, { any })
	local preset = p.teams[p.team]
	local team, list = {}, {}
	for slot = 1, Config.TEAM_SIZE do
		local inst = p.chars[preset.slots[slot] ]
		if inst then
			inst = table.clone(inst)
			inst.lv = Arena.LEVEL
			team[slot] = { uid = preset.slots[slot], inst = inst }
			table.insert(list, inst)
		else
			team[slot] = false
		end
	end
	return #list > 0 and UnitBuilder.team(team, p.items, preset.form, {}) or {}, list
end

local function powerOf(units: { any }): number
	local sum = 0
	for _, u in units do
		sum += Stats.power(u.stats)
	end
	return sum
end

-- Puts a team on the right side.
local function face(units: { any }): { any }
	for _, u in units do
		u.side, u.x = 2, 24 - u.x
	end
	return units
end

-- The same fight seen from the other corner.
local function mirror(views: { any }, events: { any }): ({ any }, { any })
	local function flip(v: any): any
		v = table.clone(v)
		v.side, v.x = 3 - v.side, 24 - v.x
		return v
	end
	local outViews, outEvents = {}, {}
	for i, v in views do
		outViews[i] = flip(v)
	end
	for i, e in events do
		if e[2] == "mv" then
			e = table.clone(e)
			e[4] = 24 - e[4]
		elseif e[2] == "sum" then
			e = table.clone(e)
			e[3] = flip(e[3])
		end
		outEvents[i] = e
	end
	return outViews, outEvents
end

local WANT = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

local function makeRivals(player: Player): { any }
	local _, mine = teamOf(Data.get(player))
	local best = 1
	for _, inst in mine do
		best = math.max(best, Rarity.index(Characters.get(inst.id).rarity))
	end
	local out = {}
	for t = 1, #Arena.tiers do
		local heroes, used = {}, {}
		while #heroes < Config.TEAM_SIZE do
			local rarity = WANT[math.clamp(rng:NextInteger(best - 2, best) + t - 2, 1, #WANT)]
			local pool = Cases.pools.everyone[rarity]
			local id = pool[rng:NextInteger(1, #pool)]
			if not used[id] then
				used[id] = true
				table.insert(heroes, { id = id, v = "Normal", ev = t == 3 and 1 or 0 })
			end
		end
		table.sort(heroes, function(a, b)
			return Stats.roles[Characters.get(a.id).role].threat > Stats.roles[Characters.get(b.id).role].threat
		end)
		local captain = Characters.get(heroes[rng:NextInteger(1, #heroes)].id).name
		out[t] = { name = "Team " .. (captain:match("(%S+)$") or captain), heroes = heroes, form = Rng.pick(rng, Synergy.formationOrder) }
	end
	rivals[player] = out
	return out
end

local function rivalUnits(rival: any, target: number): { any }
	local team = {}
	for i, h in rival.heroes do
		team[i] = { uid = "r" .. i, inst = { id = h.id, v = h.v, lv = Arena.LEVEL, xp = 0, st = 0, ev = h.ev, sk = 3, eq = {} } }
	end
	local units = UnitBuilder.team(team, {}, rival.form, {})
	-- stand in for gear: stretch the stats until the team is as strong as it should be
	local k = math.clamp(target / math.max(powerOf(units), 1), 0.5, 4)
	for _, u in units do
		for _, stat in { "hp", "atk", "sp", "def", "res" } do
			u.stats[stat] *= k
		end
		u.maxhp, u.hp = u.stats.hp, u.stats.hp
	end
	return units
end

-- Pays a finished duel. Returns what the result screen shows.
local function settle(player: Player, won: boolean, tier: number, prize: string, paid: boolean): any
	local p = Data.get(player)
	local a = p.arena
	local before = Arena.rank(a.pts)
	local gain = won and Arena.tiers[tier].trophies or -math.min(Arena.LOSS, a.pts)
	a.pts += gain
	if won then
		a.wins += 1
		QuestService.bump(player, "duelwins")
	else
		a.losses += 1
	end
	QuestService.bump(player, "duels")
	local out: any = { trophies = gain, total = a.pts, paid = paid, reward = {} }
	if paid then
		a.used += 1
		local far = furthest(p)
		if not won then
			out.reward = { coins = math.floor(Arena.coins(tier, far) * 0.25), essence = 2 }
		elseif prize == "gear" and Economy.count(p.items) < Economy.itemCapacity(player) then
			local item = Loot.gear(Dungeons.list[far].id, 0.3 * tier, nil, Arena.tiers[tier].floor)
			out.item = { id = item.id, r = item.r, uid = Economy.addItem(player, item) }
		elseif prize == "hero" then
			local rarity = Loot.rarity(0.2 * tier, Arena.tiers[tier].floor)
			local pool = Cases.pools.everyone[rarity]
			local id = pool[rng:NextInteger(1, #pool)]
			local uid, new = Economy.addCharacter(player, id, "Normal")
			if new then
				QuestService.bump(player, "discover")
			end
			out.hero = { id = id, uid = uid, new = new }
		else
			out.reward = { coins = Arena.coins(tier, far) }
		end
	end
	-- the first time a rank is reached it pays gems
	local after = Arena.rank(a.pts)
	for i = before + 1, after do
		local key = "rank:" .. i
		if not p.claimed[key] then
			p.claimed[key] = true
			Data.mark(player, "claimed", key)
			out.reward.gems = (out.reward.gems or 0) + Arena.ranks[i].gems
		end
		out.rankUp = i
	end
	out.reward = Economy.reward(player, out.reward)
	Data.mark(player, "arena")
	return out
end

local function prizeOf(v: any): string
	return (v == "gear" or v == "hero") and v or "coins"
end

H["duel.open"] = function(player: Player, a: any)
	DuelService.refresh(player)
	local list = not a.fresh and rivals[player] or makeRivals(player)
	local units = teamOf(Data.get(player))
	local others = {}
	for _, other in Players:GetPlayers() do
		local p = other ~= player and Data.get(other)
		if p then
			local theirs = teamOf(p)
			table.insert(others, { id = other.UserId, name = other.DisplayName, iron = p.iron or nil, trophies = p.arena.pts, power = powerOf(theirs), busy = DungeonService.inRun(other), empty = #theirs == 0, met = Data.get(player).arena.met[tostring(other.UserId)] == true })
		end
	end
	return true, { power = powerOf(units), rivals = list, players = others }
end

H["duel.house"] = function(player: Player, a: any)
	if DungeonService.inRun(player) then
		return false, "Finish your dungeon first."
	end
	DuelService.refresh(player)
	local p = Data.get(player)
	local tier = a.tier
	local rival = rivals[player] and (tier == 1 or tier == 2 or tier == 3) and rivals[player][tier]
	if not rival then
		return false, "That team has left. Look again."
	end
	local units = teamOf(p)
	if #units == 0 then
		return false, "Put someone on your team first."
	end
	rivals[player] = nil
	local foes = face(rivalUnits(rival, powerOf(units) * Arena.tiers[tier].power))
	table.move(foes, 1, #foes, #units + 1, units)
	local result = Simulator.run({ units = units, seed = rng:NextInteger(1, 2 ^ 31 - 1), budget = 0.006 })
	local paid = p.arena.used < Arena.DAILY_PRIZES
	return true, { duel = { foe = rival.name, house = true, tier = tier, views = result.views, events = result.events, time = result.time, win = result.win, place = Dungeons.list[furthest(p)].id, result = settle(player, result.win, tier, prizeOf(a.prize), paid) } }
end

-- players -----------------------------------------------------------------------------
H["duel.ask"] = function(player: Player, a: any)
	local other: Player? = nil
	for _, o in Players:GetPlayers() do
		if o.UserId == a.id and o ~= player then
			other = o
		end
	end
	if not other or not Data.get(other) then
		return false, "They have left."
	elseif Data.get(other).settings.duels == false then
		return false, "They are not taking challenges."
	elseif DungeonService.inRun(player) then
		return false, "Finish your dungeon first."
	elseif DungeonService.inRun(other) then
		return false, "They are in a dungeon right now."
	elseif #(teamOf(Data.get(player))) == 0 then
		return false, "Put someone on your team first."
	end
	invites[other] = invites[other] or {}
	local old = invites[other][player]
	if old and os.clock() - old.t < Arena.INVITE_SECONDS then
		return false, "Already asked. Give them a moment."
	end
	invites[other][player] = { t = os.clock(), prize = prizeOf(a.prize) }
	Push:FireClient(other, "duelAsk", { id = player.UserId, name = player.DisplayName, power = powerOf((teamOf(Data.get(player)))) })
	return true, {}
end

H["duel.answer"] = function(player: Player, a: any)
	local from: Player? = nil
	for o in invites[player] or {} do
		if o.UserId == a.id then
			from = o
		end
	end
	local invite = from and invites[player][from]
	if not from or not invite then
		return false, "That challenge is gone."
	end
	invites[player][from] = nil
	if not from.Parent or not Data.get(from) then
		return false, "They have left."
	elseif not a.yes then
		Push:FireClient(from, "duelNo", { name = player.DisplayName })
		return true, {}
	elseif os.clock() - invite.t > Arena.INVITE_SECONDS + 5 then
		return false, "Too late, that challenge ran out."
	elseif DungeonService.inRun(player) or DungeonService.inRun(from) then
		return false, "One of you is in a dungeon."
	end
	local mine, theirs = Data.get(player), Data.get(from)
	local units, foes = teamOf(theirs), teamOf(mine)
	if #units == 0 or #foes == 0 then
		return false, "Both sides need a team."
	end
	face(foes)
	table.move(foes, 1, #foes, #units + 1, units)
	local result = Simulator.run({ units = units, seed = rng:NextInteger(1, 2 ^ 31 - 1), budget = 0.006 })
	DuelService.refresh(player)
	DuelService.refresh(from)
	-- the same two players get one prize duel a day, so friends cannot trade wins
	local key1, key2 = tostring(from.UserId), tostring(player.UserId)
	local fresh = not mine.arena.met[key1] and not theirs.arena.met[key2]
	mine.arena.met[key1], theirs.arena.met[key2] = true, true
	local place = Dungeons.list[math.min(furthest(mine), furthest(theirs))].id
	local function report(who: Player, p: any, won: boolean, prize: string, foe: Player, views: any, events: any): any
		local r = settle(who, won, Arena.LIVE_TIER, prize, fresh and p.arena.used < Arena.DAILY_PRIZES)
		return { foe = foe.DisplayName, house = false, tier = Arena.LIVE_TIER, views = views, events = events, time = result.time, win = won, place = place, again = not fresh, result = r }
	end
	local flippedViews, flippedEvents = mirror(result.views, result.events)
	local forAsker = report(from, theirs, result.win, invite.prize, player, result.views, result.events)
	Push:FireClient(from, "patch", Data.takePatch(from) or {})
	Push:FireClient(from, "duelStart", forAsker)
	return true, { duel = report(player, mine, not result.win, prizeOf(a.prize), from, flippedViews, flippedEvents) }
end

function DuelService.cleanup(player: Player)
	rivals[player], invites[player] = nil, nil
	for _, from in invites do
		from[player] = nil
	end
end

DuelService._mirror, DuelService._teamOf, DuelService._powerOf, DuelService._rivals = mirror, teamOf, powerOf, rivals

return DuelService
