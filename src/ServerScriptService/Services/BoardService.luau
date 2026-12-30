--!strict
--[[
	Global leaderboards: the deepest infinity floor, the rarest hero someone owns, and the
	damage done to the boss of the week (a new store every week).
	Each is one OrderedDataStore keyed by profile (Shared.ProfileId; the UserId for the first). Scores are written within seconds
	of a change. The top is read once per server and shared: every 20 seconds while somebody here looks at
	the boards, now and then otherwise. A new score shows up on other servers in about half a minute.
	Without data stores (Studio) the boards show the players on this server.
	The boards must be full when nobody else is playing: a server reads them as soon as it starts, keeps
	the scores of players who leave, tries again soon after a failed read, and once per game
	BoardService.fill puts everybody on them who played before their score was kept.
]]
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")
local RunService = game:GetService("RunService")
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local ProfileId = require(RS.Shared.ProfileId)
local SaveCodec = require(RS.Shared.SaveCodec)
local Config = require(RS.Shared.Config)
local Rarest = require(RS.Shared.Rarest)
local WeekBoss = require(RS.DungeonData.WeekBoss)

local BoardService = { handlers = {} :: { [string]: any }, TOP = 50, guilds = nil :: any } -- guilds: set by GuildService
local TICK, WRITE, WATCHED, IDLE, RETRY = 5, 10, 20, 180, 10 -- seconds: loop, between two writes of a player, between two reads, after a failed read
local boards = { "infinity", "rarest", "weekly" }
local tops: { [string]: { any } } = { infinity = {}, rarest = {}, weekly = {} }
local topWeek = WeekBoss.week()
local written: { [number]: { [string]: number } } = {}
local names: { [number]: string } = {}
local heroes: { [string]: any } = {} -- "userId:score" -> { id, v }
local stores: any = nil
local lookedAt = -1e9 -- when somebody last opened the boards
local readAt: { [string]: number } = {}
local failed: { [string]: boolean } = {}
local readOnce = false
local refreshing = false
local wroteAt: { [Player]: number } = {}
local own: { [Player]: { at: number, scores: any, hero: any } } = setmetatable({}, { __mode = "k" }) :: any

local function open(): any
	if Data.isMemoryOnly() then
		return nil
	end
	if not stores then
		local ok, result = pcall(function()
			return {
				infinity = DataStoreService:GetOrderedDataStore("Board_Infinity_v1"),
				rarest = DataStoreService:GetOrderedDataStore("Board_Rarest_v1"),
				hero = DataStoreService:GetDataStore("Board_RarestHero_v1"),
			}
		end)
		stores = ok and result or nil
	end
	return stores
end

-- The store a board uses now, and the name its last written score is remembered under.
local function storeOf(board: string): (any, string)
	if board ~= "weekly" then
		return stores[board], board
	end
	local slot = "weekly" .. WeekBoss.week()
	if not stores[slot] then
		stores[slot] = DataStoreService:GetOrderedDataStore("Board_Weekly_v1_W" .. WeekBoss.week())
	end
	return stores[slot], slot
end

-- A player's own scores.
local function scoresOf(player: Player): (any, any)
	local p = Data.get(player)
	local score, hero = Rarest.best(p.chars)
	return { infinity = p.infinity.best, rarest = score, weekly = p.weekly.week == WeekBoss.week() and math.floor(p.weekly.dealt) or 0 }, hero and { id = hero.id, v = hero.v } or nil
end

-- The same for showing others: a few seconds old at most, so a full server does not count its heroes all day.
local function recent(player: Player): (any, any)
	local o = own[player]
	if not o or os.clock() - o.at > 4 then
		local scores, hero = scoresOf(player)
		o = { at = os.clock(), scores = scores, hero = hero }
		own[player] = o
	end
	return o.scores, o.hero
end

-- A board that cannot be written or read says so in the server log, but not every few seconds.
local toldAt: { [string]: number } = {}
local function tell(what: string, err: any)
	if os.clock() - (toldAt[what] or -1e9) > 300 then
		toldAt[what] = os.clock()
		warn("[Boards] " .. what .. ": " .. tostring(err))
	end
end

-- Puts a score that was just written into the list this server shows, so it stays there when the player leaves.
local function keep(board: string, id: number, value: number, hero: any)
	local list = tops[board]
	for i, e in list do
		if e.id == id then
			table.remove(list, i)
			break
		end
	end
	if value > 0 then
		local at = 1
		while list[at] and list[at].value >= value do
			at += 1
		end
		table.insert(list, at, { id = id, value = value })
		if board == "rarest" and hero then
			heroes[id .. ":" .. value] = hero
		end
	end
end

-- Writes what changed. The hero goes first, so a score never points at nothing.
function BoardService.publish(player: Player)
	local s = open()
	if not s or not Data.get(player) then
		return
	end
	local scores, hero = scoresOf(player)
	local id = Economy.id(player)
	names[player.UserId] = player.DisplayName
	local old = written[id] or {}
	written[id] = old
	local key = tostring(id)
	if scores.rarest ~= old.rarest and hero then
		local ok, err = pcall(function()
			s.hero:SetAsync(key, hero, { player.UserId })
		end)
		if not ok then
			tell("hero not written", err)
		end
	end
	for _, board in boards do
		local where, slot = storeOf(board)
		if scores[board] ~= old[slot] and (scores[board] > 0 or old[slot]) then
			-- an ordered store refuses a list of owners as third value (error 517): then nobody gets on the board
			local ok, err = pcall(function()
				where:SetAsync(key, scores[board])
			end)
			if ok then
				old[slot] = scores[board]
				keep(board, id, scores[board], hero)
			else
				tell(board .. " not written", err)
			end
		end
	end
end

local function lookUpNames(ids: { number })
	if #ids == 0 then
		return
	end
	pcall(function()
		for _, info in UserService:GetUserInfosByUserIdsAsync(ids) do
			names[info.Id] = info.DisplayName
		end
	end)
	-- one closed account can spoil the whole question, so ask for the missing ones alone
	for _, id in ids do
		if not names[id] then
			local ok, name = pcall(function()
				return Players:GetNameFromUserIdAsync(id)
			end)
			names[id] = ok and name or nil
		end
	end
end

-- May the server read another sorted page now? One is left for the guild board.
local function mayRead(): boolean
	local ok, left = pcall(function()
		return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.GetSortedAsync)
	end)
	return not ok or left >= 2
end

local function refresh(age: number)
	local s = open()
	if not s then
		return
	end
	if topWeek ~= WeekBoss.week() then
		topWeek, tops.weekly = WeekBoss.week(), {}
	end
	-- the one read longest ago goes first, or a small server's few reads would all go to the first board
	local order, unknown = table.clone(boards), {}
	table.sort(order, function(a, b)
		return (readAt[a] or -1e9) < (readAt[b] or -1e9)
	end)
	for _, board in order do
		if os.clock() - (readAt[board] or -1e9) < (failed[board] and math.min(RETRY, age) or age) or not mayRead() then
			continue
		end
		readAt[board] = os.clock()
		local ok, page = pcall(function()
			return (storeOf(board)):GetSortedAsync(false, BoardService.TOP):GetCurrentPage()
		end)
		failed[board] = not ok
		if ok then
			local list = {}
			for _, e in page do
				local id = tonumber(e.key)
				if id and e.value > 0 then
					table.insert(list, { id = id, value = e.value })
					local user = ProfileId.user(id)
					if not names[user] and not table.find(unknown, user) then
						table.insert(unknown, user)
					end
				end
			end
			tops[board] = list
		else
			tell(board .. " not read", page)
		end
	end
	-- the lists are shown already; names and heroes follow
	lookUpNames(unknown)
	for _, e in table.clone(tops.rarest) do
		local key = e.id .. ":" .. e.value
		if heroes[key] == nil then
			local ok, hero = pcall(function()
				return s.hero:GetAsync(tostring(e.id))
			end)
			if ok then
				heroes[key] = hero or false
			end
		end
	end
end

-- One read at a time; one mistake must not stop the boards for good.
function BoardService.refresh(age: number)
	if refreshing then
		return
	end
	refreshing = true
	local ok, err = pcall(refresh, age)
	refreshing, readOnce = false, true
	if not ok then
		tell("refresh", err)
	end
end

--[[ Everybody who played before their score was kept. Reads every save once (it never writes to one)
	and adds the scores that are missing. A score that is already there is newer, so it stays.
	One server does it, page by page; if that server closes, another one goes on where it stopped. ]]
local FILL, LEASE = "Board_Fill_v1", 150
function BoardService.fill(saves: any, marks: any, pause: (() -> ())?): number
	local me, added = tostring(os.time()) .. ":" .. math.random(1, 1e9), 0
	local function turn(change: (any) -> any): any
		local mine = nil
		marks:UpdateAsync("state", function(old: any)
			mine = nil
			old = old or {}
			if old.done or old.by and old.by ~= me and os.time() - old.t < LEASE then
				return nil
			end
			mine = change(old) or old
			mine.by, mine.t = me, os.time()
			return mine
		end)
		return mine
	end
	local state = turn(function() end)
	if not state then
		return 0
	end
	local s = open()
	local pages = saves:ListKeysAsync("User_", 50, state.cursor or "")
	while true do
		for _, entry in pages:GetCurrentPage() do
			local user, slot = entry.KeyName:match("^User_(%-?%d+)_?(%d*)$")
			local ok, err = pcall(function()
				local save = user and saves:GetAsync(entry.KeyName)
				if not save or type(save.data) ~= "table" then
					return
				end
				local p = SaveCodec.unpack(save.data)
				local id = ProfileId.make(tonumber(user) :: number, tonumber(slot) or 1, p.iron == true)
				local rarest, hero = Rarest.best(p.chars or {})
				local week = p.weekly and p.weekly.week == WeekBoss.week() and p.weekly.dealt or 0
				local scores: { [string]: number } = { infinity = p.infinity and p.infinity.best or 0, rarest = rarest, weekly = week }
				for _, board in boards do
					local value = math.floor(scores[board])
					if value > 0 then
						local new = false
						if board == "rarest" then
							s.hero:UpdateAsync(tostring(id), function(old: any)
								if old then
									return nil
								end
								return { id = hero.id, v = hero.v }, { tonumber(user) }
							end)
						end
						(storeOf(board)):UpdateAsync(tostring(id), function(old: any)
							new = not old
							return new and value or nil
						end)
						added += new and 1 or 0
					end
				end
			end)
			if not ok then
				tell("save not counted", err)
			end
			if pause then
				pause()
			end
		end
		local last = pages.IsFinished
		if not last then
			pages:AdvanceToNextPageAsync()
		end
		if not turn(function(old)
			old.done, old.cursor = last or nil, not last and pages.Cursor or nil
		end) or last then
			return added
		end
	end
end

local function onServer(): { [number]: any }
	local here = {}
	for _, other in Players:GetPlayers() do
		if Data.get(other) then
			local scores, hero = recent(other)
			here[Economy.id(other)] = { scores = scores, hero = hero, name = other.DisplayName }
		end
	end
	return here
end

-- The first n of one board: { id, value, name }.
function BoardService.top(board: string, n: number): { any }
	lookedAt = os.clock()
	local here, list = onServer(), {}
	for _, e in tops[board] do
		if not here[e.id] then
			table.insert(list, { id = e.id, value = e.value, name = names[ProfileId.user(e.id)] or "Player" })
		end
	end
	for id, h in here do
		if h.scores[board] > 0 then
			table.insert(list, { id = id, value = h.scores[board], name = h.name })
		end
	end
	table.sort(list, function(a, b)
		return if a.value ~= b.value then a.value > b.value else a.id < b.id
	end)
	return table.move(list, 1, n, 1, {})
end

-- The stored top with everyone on this server mixed in, so your own score is never stale.
BoardService.handlers["board.open"] = function(player: Player)
	lookedAt = os.clock()
	if open() then
		-- do not wait for the next round; only a server that knows nothing yet makes anybody wait
		task.spawn(BoardService.refresh, WATCHED)
		local till = os.clock() + 5
		while not readOnce and os.clock() < till do
			task.wait(0.1)
		end
	end
	own[player] = nil -- your own score is always counted afresh
	local me = Economy.id(player)
	local out: any = { live = open() ~= nil, me = me }
	local here = onServer()
	if not here[me] then
		local scores, hero = scoresOf(player)
		here[me] = { scores = scores, hero = hero, name = player.Name }
	end
	for _, board in boards do
		local list = {}
		for _, e in tops[board] do
			if not here[e.id] then
				table.insert(list, { id = e.id, value = e.value, name = names[ProfileId.user(e.id)] or "Player", hero = board == "rarest" and heroes[e.id .. ":" .. e.value] or nil })
			end
		end
		for id, h in here do
			if h.scores[board] > 0 then
				table.insert(list, { id = id, value = h.scores[board], name = h.name, hero = board == "rarest" and h.hero or nil })
			end
		end
		table.sort(list, function(a, b)
			return if a.value ~= b.value then a.value > b.value else a.id < b.id
		end)
		out[board] = { value = here[me].scores[board], hero = board == "rarest" and here[me].hero or nil, list = {} }
		for i, e in list do
			if e.id == me then
				out[board].rank = i
			end
			if i <= BoardService.TOP then
				out[board].list[i] = e
			end
		end
	end
	out.guilds = BoardService.guilds and BoardService.guilds(player) or { value = 0, list = {} }
	return true, out
end

-- for the tests: other stores, and everything read before forgotten
function BoardService._setStores(mock: any)
	stores = mock
	table.clear(readAt)
	table.clear(written)
	table.clear(failed)
	readOnce = false
	for _, board in boards do
		tops[board] = {}
	end
end

function BoardService.cleanup(player: Player)
	local id = Economy.id(player)
	written[id] = written[id] or {}
	BoardService.publish(player)
	written[id], wroteAt[player] = nil, nil
end

-- Is somebody looking at the boards right now?
function BoardService.watched(): boolean
	return os.clock() - lookedAt < 60
end

function BoardService.start()
	task.spawn(function()
		-- in Studio the first save tells whether there are data stores at all
		while RunService:IsStudio() and not next(Data._profiles) do
			task.wait(1)
		end
		while true do
			BoardService.refresh(BoardService.watched() and WATCHED or IDLE)
			for _, player in Players:GetPlayers() do
				if os.clock() - (wroteAt[player] or -1e9) >= WRITE then
					wroteAt[player] = os.clock()
					local ok, err = pcall(BoardService.publish, player)
					if not ok then
						tell("publish", err)
					end
				end
			end
			task.wait(TICK)
		end
	end)
	task.spawn(function()
		if RunService:IsStudio() then
			return -- never touch the live boards from a test
		end
		task.wait(30)
		for _ = 1, 5 do
			local ok, err = pcall(function()
				BoardService.fill(DataStoreService:GetDataStore(Config.STORE_NAME), DataStoreService:GetDataStore(FILL), function()
					-- players who are loading or saving go first
					repeat
						task.wait(0.2)
					until DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.StandardRead) > 40
						and DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.OrderedWrite) > 15
				end)
			end)
			if ok then
				return
			end
			tell("fill", err)
			task.wait(LEASE + 30)
		end
	end)
end

return BoardService
