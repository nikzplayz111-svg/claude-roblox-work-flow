--!strict
--[[
	Guilds. One record per guild holds everything: name, sign, members and points. A profile
	only remembers which guild it belongs to and is checked against the record on joining.
	Members are profiles (Economy.id), so a player's two profiles can be in different guilds.
	Points come from QuestService events. Each server saves them up and adds them to the
	record once a minute, so a busy guild does not write all the time.
	Names go through Roblox's text filter before anybody sees them.
	Without data stores (Studio) guilds live as long as the server.
]]
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local QuestService = require(script.Parent.QuestService)
local BoardService = require(script.Parent.BoardService)
local WeekBoss = require(RS.DungeonData.WeekBoss)
local Guilds = require(RS.Shared.Guilds)

local GuildService = { handlers = {} :: { [string]: any }, _offline = false }
local H = GuildService.handlers
local EVERY, TOP = 20, 30
local store: any = nil
local mem: { [string]: any } = {} -- stands in for the store in Studio
local cache: { [string]: any } = {} -- id -> { rec, at }
local pending: { [string]: { [string]: number } } = {} -- id -> user id -> points
local invited: { [Player]: { [string]: number } } = {}
local top: { any } = {}
local boardStores: { [number]: any } = {}
local boardAt = -1e9

local function offline(): boolean
	return GuildService._offline or not GuildService._test and Data.isMemoryOnly()
end
local function open(): any
	store = store or DataStoreService:GetDataStore("Guilds_v1")
	return store
end

local function push(player: Player, kind: string, data: any)
	if player.Parent == Players then
		(RS.Remotes.Push :: RemoteEvent):FireClient(player, kind, data)
	end
end

-- Moves a record on to the current week.
local function roll(rec: any): any
	local week = WeekBoss.week()
	if rec.week ~= week then
		rec.last = { week = rec.week, pts = rec.wpts }
		rec.week, rec.wpts = week, 0
	end
	return rec
end

-- Returns the record, or nil; the second value is true when the store could not be reached.
local function fetch(id: string, age: number?): (any, boolean?)
	if offline() then
		return mem["G_" .. id] and roll(mem["G_" .. id])
	end
	local c = cache[id]
	if c and os.clock() - c.at < (age or 20) then
		return c.rec and roll(c.rec)
	end
	local ok, rec = pcall(function()
		return open():GetAsync("G_" .. id)
	end)
	if not ok then
		return c and c.rec or nil, true
	end
	cache[id] = { rec = rec, at = os.clock() }
	return rec and roll(rec)
end

-- fn changes the record and returns it, or returns nil and the reason to stop.
local function change(id: string, fn: (any) -> (any, string?)): (any, string?)
	local why: string? = nil
	local function apply(old: any): (any, any)
		why = nil
		local new, err = fn(old and roll(old))
		why = err
		if not new then
			return nil
		end
		local ids = {}
		for user in new.members do
			table.insert(ids, tonumber(user))
		end
		return new, ids
	end
	if offline() then
		local old = mem["G_" .. id]
		local new = apply(old and HttpService:JSONDecode(HttpService:JSONEncode(old)))
		if new then
			mem["G_" .. id] = new
		end
		return new, why
	end
	local ok, rec = pcall(function()
		return open():UpdateAsync("G_" .. id, apply)
	end)
	if not ok then
		return nil, "Guilds are out of reach right now. Try again in a minute."
	elseif why or not rec then
		return nil, why or "That guild is gone."
	end
	cache[id] = { rec = rec, at = os.clock() }
	return rec
end

local function brief(rec: any): any
	return { id = rec.id, name = rec.name, icon = rec.icon, color = rec.color, open = rec.open, members = Economy.count(rec.members), level = (Guilds.level(rec.pts)), points = rec.wpts }
end

local function waitingFor(id: string): number
	local n = 0
	for _, pts in pending[id] or {} do
		n += pts
	end
	return n
end

local function view(rec: any): any
	local out = brief(rec)
	local here = {}
	for _, player in Players:GetPlayers() do
		here[tostring(Economy.id(player))] = true
	end
	out.total, out.points, out.owner = rec.pts + waitingFor(rec.id), rec.wpts + waitingFor(rec.id), rec.owner
	out.members = {}
	for user, m in rec.members do
		table.insert(out.members, { id = tonumber(user), name = m.n, pts = (m.w == rec.week and m.p or 0) + (pending[rec.id] and pending[rec.id][user] or 0), here = here[user] })
	end
	table.sort(out.members, function(a, b)
		return if a.pts ~= b.pts then a.pts > b.pts else a.id < b.id
	end)
	return out
end

-- your own part --------------------------------------------------------------------
function GuildService.refresh(player: Player)
	local g = Data.get(player).guild
	local week = WeekBoss.week()
	if g.week ~= week then
		g.last = (g.mine or 0) > 0 and { week = g.week, id = g.id, got = g.got } or nil
		g.week, g.mine, g.got = week, 0, 0
		Data.mark(player, "guild")
	end
end

-- Writes into the profile what its guild looks like now.
local function adopt(player: Player, rec: any?)
	local p = Data.get(player)
	if not p then
		return
	end
	local g = p.guild
	if rec and rec.members[tostring(Economy.id(player))] then
		if g.id ~= rec.id then
			g.mine = 0
		end
		g.id, g.name, g.icon, g.color, g.level = rec.id, rec.name, rec.icon, rec.color, (Guilds.level(rec.pts))
	elseif g.id ~= "" then
		g.id, g.name, g.icon, g.color, g.level, g.mine = "", nil, nil, nil, nil, 0
	else
		return
	end
	Data.mark(player, "guild")
end

-- After loading: was the player thrown out, or did the guild end, while away?
function GuildService.reconcile(player: Player)
	local p = Data.get(player)
	if not p or p.guild.id == "" then
		return
	end
	local rec, failed = fetch(p.guild.id)
	if not failed and Data.get(player) == p then
		adopt(player, rec)
	end
end

QuestService.onBump = function(player: Player, stat: string, n: number)
	local p = Data.get(player)
	local each = Guilds.points[stat]
	if not each or p.guild.id == "" then
		return
	end
	GuildService.refresh(player)
	local id, user = p.guild.id, tostring(Economy.id(player))
	pending[id] = pending[id] or {}
	pending[id][user] = (pending[id][user] or 0) + each * n
	p.guild.mine += each * n
	Data.mark(player, "guild")
end

function GuildService.flush()
	for id, users in table.clone(pending) do
		pending[id] = nil
		local rec, why = change(id, function(rec)
			if not rec then
				return nil, "gone"
			end
			for user, pts in users do
				local m = rec.members[user]
				if m then
					m.p = (m.w == rec.week and m.p or 0) + pts
					m.w = rec.week
					rec.pts += pts
					rec.wpts += pts
				end
			end
			return rec
		end)
		if not rec and why ~= "gone" then
			-- keep them for the next try
			local now = pending[id] or {}
			for user, pts in users do
				now[user] = (now[user] or 0) + pts
			end
			pending[id] = now
		elseif rec and not offline() then
			pcall(function()
				local week = WeekBoss.week()
				boardStores[week] = boardStores[week] or DataStoreService:GetOrderedDataStore("Board_Guilds_v1_W" .. week)
				boardStores[week]:SetAsync(id, rec.wpts)
			end)
		end
	end
end

-- the board ------------------------------------------------------------------------
local function readTop()
	if offline() or os.clock() - boardAt < (BoardService.watched() and 20 or 180) then
		return
	end
	boardAt = os.clock()
	local week = WeekBoss.week()
	local ok, page = pcall(function()
		boardStores[week] = boardStores[week] or DataStoreService:GetOrderedDataStore("Board_Guilds_v1_W" .. week)
		return boardStores[week]:GetSortedAsync(false, TOP):GetCurrentPage()
	end)
	if not ok then
		boardAt = os.clock() - (BoardService.watched() and 10 or 170) -- try again in ten seconds
		return
	end
	local list = {}
	for _, e in page do
		local rec = fetch(e.key, 1200) -- names hardly change, so an old copy will do
		if rec and next(rec.members) then
			local b = brief(rec)
			b.points = e.value
			table.insert(list, b)
		end
	end
	top = list
end

-- The top with the guilds of everyone on this server mixed in.
local function ranked(): { any }
	local list, seen = {}, {}
	for _, player in Players:GetPlayers() do
		local p = Data.get(player)
		local id = p and p.guild.id or ""
		if id ~= "" and not seen[id] then
			local rec = fetch(id, 300)
			if rec then
				seen[id] = true
				local b = brief(rec)
				b.points += waitingFor(id)
				table.insert(list, b)
			end
		end
	end
	if offline() then
		for key, rec in mem do
			if key:sub(1, 2) == "G_" and not seen[rec.id] then
				table.insert(list, brief(roll(rec)))
			end
		end
	end
	for _, b in top do
		if not seen[b.id] then
			table.insert(list, b)
		end
	end
	table.sort(list, function(a, b)
		return if a.points ~= b.points then a.points > b.points else a.id < b.id
	end)
	return list
end

BoardService.guilds = function(player: Player): any
	local mine = Data.get(player).guild.id
	local out: any = { value = 0, list = {} }
	for i, b in ranked() do
		if b.points > 0 then
			local e = { id = b.id, name = b.name, value = b.points, icon = b.icon, color = b.color, level = b.level, members = b.members }
			if b.id == mine then
				out.value, out.rank, out.mine = b.points, i, e
			end
			if #out.list < TOP then
				table.insert(out.list, e)
			end
		end
	end
	return out
end

-- actions ----------------------------------------------------------------------------
-- Replaced in tests, which have no real player to filter for.
function GuildService._filter(text: string, userId: number): string?
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, userId, Enum.TextFilterContext.PublicChat):GetNonChatStringForBroadcastAsync()
	end)
	return ok and result or nil
end

H["guild.open"] = function(player: Player)
	GuildService.refresh(player)
	local p = Data.get(player)
	local out: any = { live = not offline(), list = {}, players = {} }
	if p.guild.id ~= "" then
		local rec, failed = fetch(p.guild.id, 8)
		if failed and not rec then
			return false, "Guilds are out of reach right now. Try again in a minute."
		end
		adopt(player, rec)
		if p.guild.id ~= "" then
			out.mine = view(rec)
			for _, other in Players:GetPlayers() do
				local o = Data.get(other)
				if o and other ~= player and o.guild.id == "" then
					table.insert(out.players, { id = other.UserId, name = other.DisplayName })
				end
			end
			return true, out
		end
	end
	for _, b in ranked() do
		if b.open and b.members < Guilds.MAX_MEMBERS and #out.list < 20 then
			table.insert(out.list, b)
		end
	end
	return true, out
end

H["guild.create"] = function(player: Player, a: any)
	local p = Data.get(player)
	if p.guild.id ~= "" then
		return false, "Leave your guild first."
	end
	local name, wrong = Guilds.cleanName(a.name)
	if not name then
		return false, wrong
	elseif not table.find(Guilds.icons, a.icon) or not table.find(Guilds.colors, a.color) then
		return false, "Pick a sign and a color."
	elseif not Economy.has(player, "coins") or Economy.has(player, "coins") < Guilds.COST then
		return false, "Not enough coins."
	end
	local clean = GuildService._filter(name, player.UserId)
	if not clean then
		return false, "The name could not be checked. Try again."
	elseif clean ~= name then
		return false, "That name is not allowed. Pick another one."
	end
	local id = HttpService:GenerateGUID(false):gsub("%-", ""):sub(1, 12):lower()
	local key = "N_" .. name:lower()
	-- the name first, so two guilds can never share it
	local taken = false
	if offline() then
		taken = mem[key] ~= nil
		mem[key] = mem[key] or id
	else
		local ok = pcall(function()
			open():UpdateAsync(key, function(old: any)
				taken = old ~= nil
				return if old ~= nil then nil else id
			end)
		end)
		if not ok then
			return false, "Guilds are out of reach right now. Try again in a minute."
		end
	end
	if taken then
		return false, "That name is taken."
	end
	local function giveNameBack()
		if offline() then
			mem[key] = nil
		else
			pcall(function()
				open():RemoveAsync(key)
			end)
		end
	end
	local paid, short = Economy.spend(player, { coins = Guilds.COST })
	if not paid then
		giveNameBack()
		return false, short
	end
	local week = WeekBoss.week()
	local rec, err = change(id, function()
		return { id = id, name = name, icon = a.icon, color = a.color, owner = Economy.id(player), made = os.time(), open = true, pts = 0, week = week, wpts = 0,
			members = { [tostring(Economy.id(player))] = { n = player.DisplayName, p = 0, w = week, j = os.time() } } }
	end)
	if not rec then
		giveNameBack()
		Economy.grant(player, { coins = Guilds.COST })
		return false, err
	end
	adopt(player, rec)
	return true, { mine = view(rec) }
end

H["guild.join"] = function(player: Player, a: any)
	local p = Data.get(player)
	if type(a.id) ~= "string" or #a.id > 20 then
		return false, "Unknown guild."
	elseif p.guild.id ~= "" then
		return false, "Leave your guild first."
	end
	local asked = invited[player] and (invited[player][a.id] or 0) > os.clock()
	local rec, err = change(a.id, function(rec)
		if not rec or not next(rec.members) then
			return nil, "That guild is gone."
		elseif not rec.open and not asked then
			return nil, "This guild is by invitation only."
		elseif Economy.count(rec.members) >= Guilds.MAX_MEMBERS then
			return nil, "That guild is full."
		end
		rec.members[tostring(Economy.id(player))] = { n = player.DisplayName, p = 0, w = rec.week, j = os.time() }
		return rec
	end)
	if not rec then
		return false, err
	end
	GuildService.refresh(player)
	adopt(player, rec)
	return true, { mine = view(rec) }
end

local function remove(id: string, user: string): (any, string?)
	local rec, err = change(id, function(rec)
		if not rec or not rec.members[user] then
			return nil, "gone"
		end
		rec.members[user] = nil
		if tostring(rec.owner) == user then
			-- whoever has been here longest takes over
			local first: any, since = nil, math.huge
			for other, m in rec.members do
				if m.j < since or m.j == since and (not first or other < first) then
					first, since = other, m.j
				end
			end
			rec.owner = first and tonumber(first) or 0
		end
		return rec
	end)
	if rec and not next(rec.members) then
		if offline() then
			mem["G_" .. id], mem["N_" .. rec.name:lower()] = nil, nil
		else
			pcall(function()
				open():RemoveAsync("G_" .. id)
				open():RemoveAsync("N_" .. rec.name:lower())
			end)
			cache[id] = nil
		end
	end
	return rec, err
end

H["guild.leave"] = function(player: Player)
	local p = Data.get(player)
	if p.guild.id == "" then
		return false, "You are not in a guild."
	end
	GuildService.flush() -- what you earned stays with the guild
	local rec, err = remove(p.guild.id, tostring(Economy.id(player)))
	if not rec and err ~= "gone" then
		return false, err
	end
	adopt(player, nil)
	return true, {}
end

-- The guild's record when this player leads it.
local function led(player: Player): (string?, string?)
	local id = Data.get(player).guild.id
	local rec = id ~= "" and fetch(id)
	if not rec or rec.owner ~= Economy.id(player) then
		return nil, "Only the leader can do that."
	end
	return id
end

H["guild.kick"] = function(player: Player, a: any)
	local id, no = led(player)
	if not id then
		return false, no
	elseif type(a.id) ~= "number" or a.id == Economy.id(player) then
		return false, "Unknown member."
	end
	local rec, err = remove(id, tostring(a.id))
	if not rec then
		return false, err == "gone" and "They already left." or err
	end
	for _, other in Players:GetPlayers() do
		if Data.get(other) and Economy.id(other) == a.id then
			adopt(other, nil)
			push(other, "patch", Data.takePatch(other) or {})
			push(other, "guildNote", { text = "You are no longer in " .. rec.name .. "." })
		end
	end
	return true, { mine = view(rec) }
end

H["guild.set"] = function(player: Player, a: any)
	local id, no = led(player)
	if not id then
		return false, no
	end
	local rec, err = change(id, function(rec)
		if not rec or rec.owner ~= Economy.id(player) then
			return nil, "Only the leader can do that."
		end
		rec.open = a.open == true
		return rec
	end)
	if not rec then
		return false, err
	end
	return true, { mine = view(rec) }
end

H["guild.invite"] = function(player: Player, a: any)
	local g = Data.get(player).guild
	if g.id == "" then
		return false, "You are not in a guild."
	end
	for _, other in Players:GetPlayers() do
		local o = other.UserId == a.id and other ~= player and Data.get(other)
		if o then
			if o.guild.id ~= "" then
				return false, "They already have a guild."
			end
			invited[other] = invited[other] or {}
			if (invited[other][g.id] or 0) > os.clock() then
				return false, "Already asked. Give them a moment."
			end
			invited[other][g.id] = os.clock() + 90
			push(other, "guildAsk", { id = g.id, guild = g.name, icon = g.icon, color = g.color, name = player.DisplayName, seconds = 85 })
			return true, {}
		end
	end
	return false, "They have left."
end

H["guild.find"] = function(_player: Player, a: any)
	local name = Guilds.cleanName(a.name)
	if not name then
		return false, "Type the whole name of the guild."
	end
	local id = nil
	if offline() then
		id = mem["N_" .. name:lower()]
	else
		local ok, value = pcall(function()
			return open():GetAsync("N_" .. name:lower())
		end)
		id = ok and value or nil
	end
	local rec = type(id) == "string" and fetch(id) or nil
	if not rec then
		return false, "No guild has that name."
	end
	return true, { found = brief(rec) }
end

-- Opens every chest that is ready: this week's, and last week's if they were forgotten.
H["guild.claim"] = function(player: Player)
	GuildService.refresh(player)
	local g = Data.get(player).guild
	local rec = g.id ~= "" and fetch(g.id) or nil
	if not rec then
		return false, "You are not in a guild."
	end
	local sum: { [string]: number }, n = {}, 0
	local function pay(from: number, to: number)
		for i = from + 1, to do
			n += 1
			for key, amount in Guilds.goals[i].reward do
				sum[key] = (sum[key] or 0) + amount
			end
		end
	end
	if g.last then
		if g.last.id == g.id and rec.last and rec.last.week == g.last.week then
			pay(g.last.got, Guilds.reached(rec.last.pts))
		end
		g.last = nil
	end
	if g.mine > 0 then
		local reached = Guilds.reached(rec.wpts + waitingFor(g.id))
		pay(g.got, reached)
		g.got = math.max(g.got, reached)
	end
	Data.mark(player, "guild")
	if n == 0 then
		return false, g.mine == 0 and "Earn some points this week first." or "Nothing to open yet."
	end
	sum = Economy.reward(player, sum)
	return true, { reward = sum, n = n }
end

function GuildService.cleanup(player: Player)
	invited[player] = nil
end

function GuildService.start()
	task.spawn(function()
		task.wait(12)
		while true do
			GuildService.flush()
			readTop()
			task.wait(EVERY + math.random(0, 5))
		end
	end)
	game:BindToClose(GuildService.flush)
end

GuildService._mem, GuildService._pending = mem, pending
-- For tests: a made-up store and board. nil goes back to normal.
function GuildService._use(s: any)
	GuildService._test, store = s, s
	table.clear(cache)
	table.clear(pending)
	boardStores[WeekBoss.week()] = s and s.board or nil
end

return GuildService
