--!strict
--[[
	Raids: a group forms, the leader starts, and the server runs fifteen rooms for everyone at
	once. Each room is simulated a single time and sent to each member with their own heroes
	marked. The next room begins when every member is ready, or when time runs out, so one
	sleeping player cannot hold up the rest. Someone who leaves is paid for what was cleared;
	their heroes stay until the end.
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Combat = game:GetService("ServerScriptService").Combat
local Data = require(script.Parent.DataService)
local DungeonService = require(script.Parent.DungeonService)
local Loot = require(script.Parent.LootService)
local Simulator = require(Combat.Simulator)
local UnitBuilder = require(Combat.UnitBuilder)
local Cases = require(RS.CaseData.Cases)
local Characters = require(RS.CharacterData.Characters)
local Raids = require(RS.DungeonData.Raids)
local WeekBoss = require(RS.DungeonData.WeekBoss)
local Config = require(RS.Shared.Config)
local Synergy = require(RS.Shared.Synergy)
local Rng = require(RS.Shared.Rng)
local Push = RS.Remotes.Push :: RemoteEvent

local RaidService = { handlers = {} :: { [string]: any } }
local H = RaidService.handlers
local groups: { [Player]: any } = {} -- by member
local called: { [Player]: number } = {}
local rng = Random.new()
local nextId = 0

local AFK_SECONDS = 30
-- How much tougher enemies are, by number of teams, and how many more there are. Checked
-- with Tools.Bot. Four teams bring three heroes each, so they have fewer team bonuses.
RaidService.tune = { tough = { 2.1, 2.1, 1.95, 1.75 }, more = 2 }

local function push(player: Player, kind: string, data: any)
	if player.Parent == Players then
		Push:FireClient(player, kind, data)
	end
end

local function describe(group: any): any
	local members = {}
	for i, m in group.members do
		members[i] = { id = m.UserId, name = m.DisplayName, iron = Data.get(m) and Data.get(m).iron or nil }
	end
	return { id = group.id, raid = group.raid.id, guild = group.guild, guildName = group.guildName, leader = group.members[1].UserId, members = members, started = group.started }
end

local function tell(group: any)
	for _, m in group.members do
		push(m, "raidGroup", describe(group))
	end
end

-- Takes someone out of a waiting group; the next in line leads.
local function drop(player: Player)
	local group = groups[player]
	groups[player] = nil
	if not group then
		return
	end
	local at = table.find(group.members, player)
	if at then
		table.remove(group.members, at)
	end
	if not group.started then
		tell(group)
	end
end

H["raid.open"] = function(player: Player)
	local list, seen = {}, {}
	for _, group in groups do
		if not seen[group] and not group.started then
			seen[group] = true
			table.insert(list, describe(group))
		end
	end
	return true, { groups = list, mine = groups[player] and describe(groups[player]) or nil }
end

H["raid.create"] = function(player: Player, a: any)
	local raid = type(a.raid) == "string" and Raids.byId[a.raid]
	if not raid then
		return false, "Unknown raid."
	elseif DungeonService.inRun(player) then
		return false, "Finish your dungeon first."
	elseif groups[player] then
		return false, "You are already in a group."
	elseif not Raids.isUnlocked(Data.get(player).cleared, raid.id) then
		return false, "This raid is still locked."
	elseif raid.id == "guild" and Data.get(player).guild.id == "" then
		return false, "Join a guild first."
	end
	nextId += 1
	local group: any = { id = nextId, raid = raid, members = { player }, started = false }
	if raid.id == "guild" then
		group.guild, group.guildName = Data.get(player).guild.id, Data.get(player).guild.name
	end
	groups[player] = group
	-- let the server know, at most once a minute per player
	if os.clock() - (called[player] or -1e9) > 60 then
		called[player] = os.clock()
		for _, other in Players:GetPlayers() do
			if other ~= player and Data.get(other) and not groups[other] and not DungeonService.inRun(other) and (not group.guild or Data.get(other).guild.id == group.guild) then
				push(other, "raidCall", { name = player.DisplayName, raid = raid.id })
			end
		end
	end
	return true, { mine = describe(group) }
end

H["raid.join"] = function(player: Player, a: any)
	if DungeonService.inRun(player) then
		return false, "Finish your dungeon first."
	elseif groups[player] then
		return false, "You are already in a group."
	end
	for _, group in groups do
		if group.id == a.id and not group.started then
			if #group.members >= Raids.MAX_PLAYERS then
				return false, "That group is full."
			elseif not Raids.isUnlocked(Data.get(player).cleared, group.raid.id) then
				return false, "You have not unlocked this raid yet."
			elseif group.guild and Data.get(player).guild.id ~= group.guild then
				return false, "Only members of " .. group.guildName .. " can join."
			end
			table.insert(group.members, player)
			groups[player] = group
			tell(group)
			return true, { mine = describe(group) }
		end
	end
	return false, "That group is gone."
end

H["raid.quit"] = function(player: Player)
	drop(player)
	return true, {}
end

-- a raid on your own gets a hired team, so it is never out of reach
local function hired(run: any): any
	local levels, n = 0, 0
	for _, m in run.team do
		if m then
			levels += m.inst.lv
			n += 1
		end
	end
	local best = 1
	for _, m in run.team do
		best = m and math.max(best, table.find({ "Common", "Uncommon", "Rare", "Epic" }, Characters.get(m.inst.id).rarity) or 4) or best
	end
	local team, stats, used = {}, {}, {}
	while #team < Config.TEAM_SIZE do
		local pool = Cases.pools.everyone[({ "Common", "Uncommon", "Rare", "Epic" })[math.clamp(best - rng:NextInteger(0, 1), 1, 4)]]
		local id = pool[rng:NextInteger(1, #pool)]
		if not used[id] then
			used[id] = true
			local uid = "h" .. #team + 1
			table.insert(team, { uid = uid, inst = { id = id, v = "Normal", lv = math.max(math.floor(levels / n), 1), xp = 0, st = 0, ev = 0, sk = 2, eq = {} } })
			stats[uid] = { dealt = 0, healed = 0, taken = 0, kills = 0 }
		end
	end
	return { team = team, stats = stats, formation = Rng.pick(rng, Synergy.formationOrder), extra = {}, items = {}, taken = {} }
end

-- The rooms, one after another. Returns nothing; everyone is paid through finish.
local function play(raid: any)
	local data = raid.data
	local function active(): { any }
		local out = {}
		for _, run in raid.runs do
			if run.player and DungeonService._runs[run.player] == run then
				table.insert(out, run)
			end
		end
		return out
	end
	local tune = RaidService.tune
	local tough = tune.tough[#raid.runs]
	for index = 1, #data.rooms do
		local kind = data.rooms[index]
		local dungeon, difficulty = Raids.room(data, index)
		local present = active()
		if #present == 0 then
			return
		end
		local result: any = nil
		if kind ~= "treasure" then
			local units: { any } = {}
			local teams = #raid.runs
			for i, run in raid.runs do
				for _, u in UnitBuilder.team(run.team, run.items, run.formation, run.extra, run.carry) do
					u.member = i
					u.x = u.x + (i % 2) * 0.7 -- side by side instead of on top of each other
					u.y = (i - 1 + u.y / 6) * 6 / teams
					table.insert(units, u)
				end
			end
			for _, foe in DungeonService.enemies(dungeon, difficulty, kind, 1, rng, { tough = tough, more = tune.more }) do
				table.insert(units, foe)
			end
			result = Simulator.run({ units = units, seed = rng:NextInteger(1, 2 ^ 31 - 1), budget = 0.006 })
		end
		local won = result == nil or result.win
		local now = os.clock()
		for _, run in raid.runs do
			run.index, run.dungeon, run.difficulty = index, dungeon, difficulty
			run.startedAt, run.won, run.ready, run.boons, run.roomLoot = now, won, false, nil, nil
			run.minTime = result and result.time / Config.MAX_PLAYBACK_SPEED - 0.6 or 0.8
			if result then
				DungeonService.absorb(run, result.units)
			end
		end
		local choices = nil
		if won and index < #data.rooms then
			choices = DungeonService.offer(raid.boons)
		end
		for _, run in active() do
			if won then
				run.roomLoot = Loot.room(dungeon, difficulty, kind, DungeonService.economyMods(Data.get(run.player), run))
				run.boons = choices
			end
			local views = nil
			if result then
				views = {}
				for i, v in result.views do
					local u = result.units[i]
					if v.uid and u.member ~= run.member then
						v = table.clone(v)
						v.uid, v.ally = nil, raid.names[u.member] or true
					end
					views[i] = v
				end
			end
			push(run.player, "raidRoom", { index = index, kind = kind, views = views, events = result and result.events, time = result and result.time or 0, win = won, loot = run.roomLoot, boons = choices, place = data.places[index] })
		end
		-- wait for everyone, but not forever
		local deadline = now + (result and result.time or 3) + AFK_SECONDS
		while os.clock() < deadline do
			local waiting = false
			for _, run in active() do
				waiting = waiting or not run.ready
			end
			if not waiting then
				break
			end
			task.wait(0.1)
		end
		for _, run in active() do
			DungeonService.bank(run.player, run)
			if choices then
				DungeonService.bless(run, table.find(choices, run.pick) and run.pick or choices[1])
				run.pick = nil
			end
		end
		if raid.runs[2] and not raid.runs[2].player and choices then
			DungeonService.bless(raid.runs[2], choices[1])
		end
		if not won or index == #data.rooms then
			for _, run in active() do
				local results = DungeonService.finish(run.player, won and "won" or "lost", 1)
				push(run.player, "patch", Data.takePatch(run.player) or {})
				push(run.player, "raidEnd", results)
			end
			return
		end
	end
end

H["raid.start"] = function(player: Player)
	local group = groups[player]
	if not group or group.members[1] ~= player or group.started then
		return false, "Only the leader can start."
	end
	for _, m in group.members do
		if DungeonService.inRun(m) then
			return false, m.DisplayName .. " is still in a dungeon."
		end
	end
	local data = group.raid
	if group.guild then
		-- as strong as the heroes who go in
		local levels, n = 0, 0
		for _, m in group.members do
			local p = Data.get(m)
			for _, uid in p.teams[p.team].slots do
				if p.chars[uid] then
					levels += p.chars[uid].lv
					n += 1
				end
			end
		end
		data = Raids.guild(WeekBoss.week(), levels / math.max(n, 1))
	end
	local raid: any = { data = data, runs = {}, names = {}, boons = { taken = {}, mode = "infinity" } }
	local teams = math.max(#group.members, 2)
	for i, m in group.members do
		local run, none = DungeonService.prepare(m, Raids.heroes[teams])
		if not run then
			return false, m == player and none or m.DisplayName .. " has no team yet."
		end
		run.mode, run.player, run.member, run.items = "raid", m, i, Data.get(m).items
		run.raidId, run.raidTier, run.rooms, run.difficultyName = data.id, data.i, data.rooms, "Raid"
		run.dungeon, run.difficulty = Raids.room(data, 1)
		run.startedAt, run.minTime = os.clock(), 1e9 -- nothing to bank before the first room
		run.next = function(a: any)
			if os.clock() - run.startedAt < run.minTime then
				return false, "The fight is not over yet."
			end
			run.ready, run.pick = true, a.boon
			return true, { waiting = true }
		end
		raid.runs[i], raid.names[i] = run, m.DisplayName
	end
	if #raid.runs == 1 then
		local help = hired(raid.runs[1])
		help.member = 2
		raid.runs[2], raid.names[2] = help, "Hired help"
	end
	group.started = true
	for _, run in raid.runs do
		if run.player then
			DungeonService._runs[run.player] = run
			groups[run.player] = nil
			push(run.player, "raidStart", { mode = "raid", raid = data.id, dungeon = data.places[1], difficulty = "Normal", rooms = data.rooms, names = raid.names })
		end
	end
	task.spawn(function()
		local ok, err = pcall(play, raid)
		if not ok then
			warn("[Raid] " .. tostring(err))
			for _, run in raid.runs do
				if run.player and DungeonService._runs[run.player] == run then
					local results = DungeonService.finish(run.player, "left", 1)
					push(run.player, "patch", Data.takePatch(run.player) or {})
					push(run.player, "raidEnd", results)
				end
			end
		end
	end)
	return true, {}
end

function RaidService.cleanup(player: Player)
	drop(player)
	called[player] = nil
end

RaidService._groups = groups

return RaidService
