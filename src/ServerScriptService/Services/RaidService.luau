--!strict
--[[
	Raids: a group forms, the leader starts, and the server runs all rooms for everyone at once.
	Members can invite players on this server, and friends who are elsewhere: whoever comes in
	through such an invitation is brought to the right server and asked to join. Each room is simulated a single time and sent to each member with their own heroes
	marked. The next room begins when every member is ready, or when time runs out, so one
	sleeping player cannot hold up the rest. Someone who leaves is paid for what was cleared;
	their heroes stay until the end.
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local Combat = game:GetService("ServerScriptService").Combat
local Data = require(script.Parent.DataService)
local DungeonService = require(script.Parent.DungeonService)
local Loot = require(script.Parent.LootService)
local Simulator = require(Combat.Simulator)
local UnitBuilder = require(Combat.UnitBuilder)
local Cases = require(RS.CaseData.Cases)
local Characters = require(RS.CharacterData.Characters)
local Raids = require(RS.DungeonData.Raids)
local Dungeons = require(RS.DungeonData.Dungeons)
local Items = require(RS.ItemData.Items)
local WeekBoss = require(RS.DungeonData.WeekBoss)
local Config = require(RS.Shared.Config)
local Progress = require(RS.Shared.Progress)
local Synergy = require(RS.Shared.Synergy)
local Rng = require(RS.Shared.Rng)
local Push = RS.Remotes.Push :: RemoteEvent

local RaidService = { handlers = {} :: { [string]: any } }
local H = RaidService.handlers
local groups: { [Player]: any } = {} -- by member
local called: { [Player]: number } = {}
local asked: { [Player]: { [number]: number } } = {} -- group id -> when they may be asked again
local rng = Random.new()
local nextId = 0

local AFK_SECONDS = 30
local ASK_SECONDS = 40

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
	return { id = group.id, job = game.JobId, raid = group.raid.id, guild = group.guild, guildName = group.guildName, leader = group.members[1].UserId, members = members, started = group.started }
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

-- Why someone cannot come along, or nil.
local function barred(group: any, other: Player): string?
	local p = Data.get(other)
	return groups[other] and "In another group"
		or DungeonService.inRun(other) and "In a dungeon"
		or not Raids.isUnlocked(p.cleared, group.raid.id) and "Has not cleared " .. Dungeons.get(group.raid.unlock).name
		or group.guild and p.guild.id ~= group.guild and "Not in your guild"
		or nil
end

-- Everyone on this server who is not in the group yet.
H["raid.people"] = function(player: Player)
	local group, list = groups[player], {}
	if not group then
		return false, "Start a group first."
	end
	for _, other in Players:GetPlayers() do
		if not table.find(group.members, other) and Data.get(other) then
			table.insert(list, { id = other.UserId, name = other.DisplayName, iron = Data.get(other).iron or nil, why = barred(group, other) })
		end
	end
	return true, { players = list }
end

function RaidService.invite(player: Player, other: Player): (boolean, any)
	local group = groups[player]
	if not group or group.started then
		return false, "Start a group first."
	elseif #group.members >= Raids.MAX_PLAYERS then
		return false, "Your group is full."
	elseif other == player or not Data.get(other) then
		return false, "They have left."
	end
	local why = barred(group, other)
	if why then
		return false, other.DisplayName .. ": " .. why .. "."
	end
	asked[other] = asked[other] or {}
	if (asked[other][group.id] or 0) > os.clock() then
		return false, "Already asked. Give them a moment."
	end
	asked[other][group.id] = os.clock() + ASK_SECONDS
	push(other, "raidAsk", { id = group.id, raid = group.raid.id, name = player.DisplayName, seconds = ASK_SECONDS - 5 })
	return true, {}
end

H["raid.invite"] = function(player: Player, a: any)
	for _, other in Players:GetPlayers() do
		if other.UserId == a.id then
			return RaidService.invite(player, other)
		end
	end
	return false, "They have left."
end

--[[ Someone came in through a friend's invitation. The launch data says which server and group.
	Roblox may put them on another server than their friend, so they are sent on once. ]]
function RaidService.arrive(player: Player)
	local text = ""
	for _ = 1, 8 do -- it can take a few seconds to show up
		text = player:GetJoinData().LaunchData or ""
		if text ~= "" or player.Parent ~= Players then
			break
		end
		task.wait(1)
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, text)
	if not ok or type(data) ~= "table" or type(data.raid) ~= "number" or type(data.job) ~= "string" then
		return
	end
	if data.job ~= game.JobId then
		local came = player:GetJoinData().TeleportData
		if data.job ~= "" and not (type(came) == "table" and came.raid) then
			local options = Instance.new("TeleportOptions")
			options.ServerInstanceId = data.job
			options:SetTeleportData({ raid = data.raid })
			pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, { player }, options)
		end
		return
	end
	RaidService.welcome(player, data.raid)
end

function RaidService.welcome(player: Player, id: number)
	for _, group in groups do
		if group.id == id and not group.started and not groups[player] then
			push(player, "raidAsk", { id = id, raid = group.raid.id, name = group.members[1].DisplayName, seconds = 120 })
			return
		end
	end
	push(player, "notice", { text = "Your friend's raid has already started. Meet them at RAIDS for the next one." })
end

H["raid.quit"] = function(player: Player)
	drop(player)
	return true, {}
end

-- a raid on your own gets a hired team, so it is never out of reach
local function hired(run: any, land: string): any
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
	local team, stats, used, items = {}, {}, {}, {}
	local lv = math.max(math.floor(levels / n), 1)
	while #team < Raids.HEROES do
		local pool = Cases.pools.everyone[({ "Common", "Uncommon", "Rare", "Epic" })[math.clamp(best - rng:NextInteger(0, 1), 1, 4)]]
		local id = pool[rng:NextInteger(1, #pool)]
		if not used[id] then
			used[id] = true
			local uid = "h" .. #team + 1
			-- as good as an ordinary team of that level
			local inst: any = { id = id, v = "Normal", lv = lv, xp = 0, st = 0, ev = lv > Config.LEVEL_CAPS[2] and 2 or lv > Config.LEVEL_CAPS[1] and 1 or 0, sk = 2, eq = {} }
			inst.sk = math.max(math.floor(Progress.skillCap(inst) * 0.7), 1)
			for place, slot in { Weapon = "Weapon", Gear1 = "Helmet", Gear2 = "Armor" } do
				local item = Loot.gear(land, 0, slot)
				if Items.canEquip(item.id, Characters.get(id).role) then
					item.r, item.lv = "Uncommon", 2
					items[uid .. place], inst.eq[place] = item, uid .. place
				end
			end
			table.insert(team, { uid = uid, inst = inst })
			stats[uid] = { dealt = 0, healed = 0, taken = 0, kills = 0 }
		end
	end
	return { team = team, stats = stats, formation = Rng.pick(rng, Synergy.formationOrder), extra = {}, items = items, taken = {} }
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
	local power = Raids.strength(data, raid.runs[2].player and #raid.runs or 1)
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
			for _, foe in DungeonService.enemies(dungeon, difficulty, kind, 1, rng, { foes = Raids.foes(data, index, teams), tough = power.tough, hit = power.hit, boss = power.boss }) do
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
	for i, m in group.members do
		local run, none = DungeonService.prepare(m, Raids.HEROES)
		if not run then
			return false, m == player and none or m.DisplayName .. " has no team yet."
		end
		run.mode, run.player, run.member, run.items = "raid", m, i, Data.get(m).items
		for _, h in Dungeons.ruleHooks(data, "team") do
			table.insert(run.extra, h)
		end
		run.raidId, run.rooms, run.difficultyName = data.id, data.rooms, "Raid"
		run.dungeon, run.difficulty = Raids.room(data, 1)
		run.startedAt, run.minTime = os.clock(), 1e9 -- nothing to bank before the first room
		run.next = function(a: any)
			if a.room ~= nil and a.room ~= run.index then
				return true, { waiting = true } -- an answer about an earlier room, the others went on
			elseif os.clock() - run.startedAt < run.minTime then
				return false, "The fight is not over yet."
			end
			run.ready, run.pick = true, a.boon
			return true, { waiting = true }
		end
		raid.runs[i], raid.names[i] = run, m.DisplayName
	end
	if #raid.runs == 1 then
		local help = hired(raid.runs[1], data.land.id)
		help.member = 2
		help.extra = Dungeons.ruleHooks(data, "team")
		raid.runs[2], raid.names[2] = help, "Hired"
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
	called[player], asked[player] = nil, nil
end

RaidService._groups = groups
RaidService._hired = hired

return RaidService
