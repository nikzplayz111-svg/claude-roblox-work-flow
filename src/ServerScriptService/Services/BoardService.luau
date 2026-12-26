--!strict
--[[
	Global leaderboards: the deepest infinity floor, and the rarest hero someone owns.
	Each is one OrderedDataStore keyed by UserId. Scores are written when they change, at most
	every couple of minutes, and the top is read once per server and shared.
	Without data stores (Studio) the boards show the players on this server.
]]
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")
local Data = require(script.Parent.DataService)
local Rarest = require(RS.Shared.Rarest)

local BoardService = { handlers = {} :: { [string]: any }, TOP = 50 }
local EVERY = 120
local boards = { "infinity", "rarest" }
local tops: { [string]: { any } } = { infinity = {}, rarest = {} }
local written: { [number]: { [string]: number } } = {}
local names: { [number]: string } = {}
local heroes: { [string]: any } = {} -- "userId:score" -> { id, v }
local stores: any = nil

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

-- A player's own scores.
local function scoresOf(player: Player): (any, any)
	local p = Data.get(player)
	local score, hero = Rarest.best(p.chars)
	return { infinity = p.infinity.best, rarest = score }, hero and { id = hero.id, v = hero.v } or nil
end

-- Writes what changed. The hero goes first, so a score never points at nothing.
function BoardService.publish(player: Player)
	local s = open()
	if not s or not Data.get(player) then
		return
	end
	local scores, hero = scoresOf(player)
	local id = player.UserId
	local old = written[id] or {}
	written[id] = old
	local key = tostring(id)
	if scores.rarest ~= old.rarest and hero then
		pcall(function()
			s.hero:SetAsync(key, hero, { id })
		end)
	end
	for _, board in boards do
		if scores[board] ~= old[board] and (scores[board] > 0 or old[board]) then
			if pcall(function()
				s[board]:SetAsync(key, scores[board], { id })
			end) then
				old[board] = scores[board]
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
end

function BoardService.refresh()
	local s = open()
	if not s then
		return
	end
	for _, board in boards do
		local ok, page = pcall(function()
			return s[board]:GetSortedAsync(false, BoardService.TOP):GetCurrentPage()
		end)
		if ok then
			local list, unknown = {}, {}
			for _, e in page do
				local id = tonumber(e.key)
				if id and e.value > 0 then
					table.insert(list, { id = id, value = e.value })
					if not names[id] then
						table.insert(unknown, id)
					end
				end
			end
			lookUpNames(unknown)
			for _, e in list do
				if board == "rarest" then
					local key = e.id .. ":" .. e.value
					if heroes[key] == nil then
						local okHero, hero = pcall(function()
							return s.hero:GetAsync(tostring(e.id))
						end)
						if okHero then
							heroes[key] = hero or false
						end
					end
				end
			end
			tops[board] = list
		end
		task.wait(1)
	end
end

-- The stored top with everyone on this server mixed in, so your own score is never stale.
BoardService.handlers["board.open"] = function(player: Player)
	local out: any = { live = open() ~= nil, me = player.UserId }
	local here = {}
	for _, other in Players:GetPlayers() do
		if Data.get(other) then
			local scores, hero = scoresOf(other)
			here[other.UserId] = { scores = scores, hero = hero, name = other.DisplayName }
		end
	end
	if not here[player.UserId] then
		local scores, hero = scoresOf(player)
		here[player.UserId] = { scores = scores, hero = hero, name = player.Name }
	end
	for _, board in boards do
		local list = {}
		for _, e in tops[board] do
			if not here[e.id] then
				table.insert(list, { id = e.id, value = e.value, name = names[e.id] or "Player", hero = board == "rarest" and heroes[e.id .. ":" .. e.value] or nil })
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
		out[board] = { value = here[player.UserId].scores[board], hero = board == "rarest" and here[player.UserId].hero or nil, list = {} }
		for i, e in list do
			if e.id == player.UserId then
				out[board].rank = i
			end
			if i <= BoardService.TOP then
				out[board].list[i] = e
			end
		end
	end
	return true, out
end

function BoardService.cleanup(player: Player)
	written[player.UserId] = written[player.UserId] or {}
	BoardService.publish(player)
	written[player.UserId] = nil
end

function BoardService.start()
	task.spawn(function()
		task.wait(8)
		while true do
			for _, player in Players:GetPlayers() do
				BoardService.publish(player)
				task.wait(0.2)
			end
			BoardService.refresh()
			task.wait(EVERY + math.random(0, 20))
		end
	end)
end

return BoardService
