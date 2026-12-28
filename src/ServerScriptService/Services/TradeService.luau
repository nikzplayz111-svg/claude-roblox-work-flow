--!strict
--[[
	Trading between two players on the same server. Both need player level Level.TRADE.
	The server owns the table: clients send what they want to put on it, and every change
	takes both READY marks away. When both are ready there is a pause, then each confirms.
	Coins and gems can be bought for Robux, so Roblox decides per player whether they may
	trade at all (Economy.policy). An ironman never trades.
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local QuestService = require(script.Parent.QuestService)
local DungeonService = require(script.Parent.DungeonService)
local Level = require(RS.Shared.PlayerLevel)
local Characters = require(RS.CharacterData.Characters)
local Push = RS.Remotes.Push :: RemoteEvent

local TradeService = { handlers = {} :: { [string]: any }, MAX = 8, PAUSE = 3 }
local H = TradeService.handlers
local sessions: { [Player]: any } = {}
local invites: { [Player]: { [Player]: number } } = {}
local INVITE_SECONDS = 25

local function push(player: Player, kind: string, data: any)
	if player.Parent == Players then
		Push:FireClient(player, kind, data)
	end
end

local function levelOf(player: Player): number
	return (Level.of(Data.get(player).pxp))
end

local function sideOf(session: any, player: Player): (any, any)
	if session.sides[1].player == player then
		return session.sides[1], session.sides[2]
	end
	return session.sides[2], session.sides[1]
end

-- What the other player sees: the real things, straight from the owner's profile.
local function showing(side: any): any
	local p = Data.get(side.player)
	local out = { chars = {}, items = {}, coins = side.coins }
	for _, uid in side.chars do
		local c = p.chars[uid]
		if c then
			table.insert(out.chars, { uid = uid, id = c.id, v = c.v, lv = c.lv, st = c.st, ev = c.ev, sk = c.sk, pr = c.pr })
		end
	end
	for _, uid in side.items do
		local item = p.items[uid]
		if item then
			table.insert(out.items, { uid = uid, id = item.id, r = item.r, lv = item.lv, q = item.q, b = item.b })
		end
	end
	return out
end

local function tell(session: any)
	for _, side in session.sides do
		local other = select(2, sideOf(session, side.player))
		push(side.player, "trade", {
			foe = other.player.DisplayName, mine = showing(side), theirs = showing(other), ready = side.ready, foeReady = other.ready,
			sure = side.sure, foeSure = other.sure, version = session.version, both = side.ready and other.ready,
			wait = math.max(session.openAt - os.clock(), 0), busy = session.busy,
		})
	end
end

local function close(session: any, text: string)
	for _, side in session.sides do
		if sessions[side.player] == session then
			sessions[side.player] = nil
			push(side.player, "tradeEnd", { text = text })
		end
	end
end

-- Why something cannot go on the table, or nil.
local function problem(player: Player, side: any): string?
	local p = Data.get(player)
	for _, uid in side.chars do
		local free, why = Economy.isDisposable(player, uid)
		if not free then
			return why
		end
	end
	for _, uid in side.items do
		local item = p.items[uid]
		if not item then
			return "That item is not yours."
		elseif item.lk then
			return "That item is locked."
		elseif Economy.wearer(p, uid) then
			return "Take the item off first."
		end
	end
	if side.coins > p.coins then
		return "You do not have that many coins."
	end
	return nil
end

-- Checks that hold only at the end: room for what comes in, and somebody left to play with.
local function unfit(side: any, other: any): string?
	local p = Data.get(side.player)
	if not p then
		return "They have left."
	elseif DungeonService.inRun(side.player) then
		return side.player.DisplayName .. " is in a dungeon."
	elseif #other.items > 0 and Economy.count(p.items) - #side.items + #other.items > Economy.itemCapacity(side.player) then
		return side.player.DisplayName .. " has no room in the bag."
	elseif Economy.count(p.chars) - #side.chars + #other.chars < 1 then
		return side.player.DisplayName .. " has to keep at least one hero."
	end
	local why = problem(side.player, side)
	return why and side.player.DisplayName .. ": " .. why or nil
end

H["trade.open"] = function(player: Player)
	local list = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and Data.get(other) then
			table.insert(list, { id = other.UserId, name = other.DisplayName, level = levelOf(other), iron = Data.get(other).iron or nil, busy = sessions[other] ~= nil or DungeonService.inRun(other) })
		end
	end
	local session = sessions[player]
	if session then
		task.defer(tell, session)
	end
	return true, { players = list, trading = session ~= nil }
end

local function blocked(player: Player, other: Player): string?
	local mine, theirs = Economy.policy[player], Economy.policy[other]
	if Data.get(player).iron then
		return "An ironman cannot trade."
	elseif Data.get(other).iron then
		return other.DisplayName .. " is an ironman and cannot trade."
	elseif mine and not mine.trade then
		return "Roblox does not allow trading for your account."
	elseif theirs and not theirs.trade then
		return "Roblox does not allow trading for " .. other.DisplayName .. "."
	elseif levelOf(player) < Level.TRADE then
		return "Trading opens at level " .. Level.TRADE .. "."
	elseif levelOf(other) < Level.TRADE then
		return other.DisplayName .. " is not level " .. Level.TRADE .. " yet."
	elseif sessions[player] or Data.get(player).pend then
		return "You are already trading."
	elseif sessions[other] or Data.get(other).pend then
		return other.DisplayName .. " is already trading."
	elseif DungeonService.inRun(player) then
		return "Finish your dungeon first."
	elseif DungeonService.inRun(other) then
		return other.DisplayName .. " is in a dungeon right now."
	end
	return nil
end

H["trade.ask"] = function(player: Player, a: any)
	local other: Player? = nil
	for _, o in Players:GetPlayers() do
		if o.UserId == a.id and o ~= player then
			other = o
		end
	end
	if not other or not Data.get(other) then
		return false, "They have left."
	end
	local why = blocked(player, other)
	if why then
		return false, why
	elseif Data.get(other).settings.trades == false then
		return false, "They are not taking trade requests."
	end
	invites[other] = invites[other] or {}
	local last = invites[other][player]
	if last and os.clock() - last < INVITE_SECONDS then
		return false, "Already asked. Give them a moment."
	end
	invites[other][player] = os.clock()
	push(other, "tradeAsk", { id = player.UserId, name = player.DisplayName, level = levelOf(player), seconds = INVITE_SECONDS })
	return true, {}
end

function TradeService.begin(a: Player, b: Player): any
	local function side(player: Player): any
		return { player = player, chars = {}, items = {}, coins = 0, ready = false, sure = false }
	end
	local session = { sides = { side(a), side(b) }, version = 1, openAt = 0, busy = false }
	sessions[a], sessions[b] = session, session
	return session
end

H["trade.answer"] = function(player: Player, a: any)
	for from, t in invites[player] or {} do
		if from.UserId == a.id then
			invites[player][from] = nil
			if not a.yes then
				push(from, "tradeNo", { name = player.DisplayName })
				return true, {}
			elseif not Data.get(from) then
				return false, "They have left."
			elseif os.clock() - t > INVITE_SECONDS + 5 then
				return false, "Too late, that request ran out."
			end
			local why = blocked(player, from)
			if why then
				return false, why
			end
			tell(TradeService.begin(from, player))
			return true, {}
		end
	end
	return false, "That request is gone."
end

local function listOf(value: any): { string }?
	if type(value) ~= "table" or #value > TradeService.MAX then
		return nil
	end
	local seen, out = {}, {}
	for i = 1, #value do
		local uid = value[i]
		if type(uid) ~= "string" or seen[uid] then
			return nil
		end
		seen[uid] = true
		out[i] = uid
	end
	return out
end

-- Replaces everything the player has on the table.
H["trade.offer"] = function(player: Player, a: any)
	local session = sessions[player]
	if not session or session.busy then
		return false, "You are not trading."
	end
	local chars, items, coins = listOf(a.chars), listOf(a.items), a.coins
	if not chars or not items or type(coins) ~= "number" or coins ~= coins or coins < 0 or coins > 1e12 or coins ~= math.floor(coins) then
		return false, "That offer does not work."
	end
	local why = problem(player, { chars = chars, items = items, coins = coins })
	if why then
		return false, why
	end
	local mine, other = sideOf(session, player)
	mine.chars, mine.items, mine.coins = chars, items, coins
	mine.ready, other.ready, mine.sure, other.sure = false, false, false, false
	session.version += 1
	tell(session)
	return true, {}
end

H["trade.ready"] = function(player: Player, a: any)
	local session = sessions[player]
	if not session or session.busy then
		return false, "You are not trading."
	elseif a.version ~= session.version then
		return false, "The offer changed. Look again."
	end
	local mine, other = sideOf(session, player)
	mine.ready = a.on == true
	mine.sure, other.sure = false, false
	if mine.ready and other.ready then
		if #mine.chars + #mine.items + #other.chars + #other.items + mine.coins + other.coins == 0 then
			mine.ready = false
			return false, "There is nothing on the table."
		end
		session.openAt = os.clock() + TradeService.PAUSE
	end
	tell(session)
	return true, {}
end

-- Moves what a side gives out of its profile.
local function take(side: any): any
	local p = Data.get(side.player)
	local bundle = { chars = {}, items = {}, coins = side.coins }
	for _, uid in side.chars do
		local c = p.chars[uid]
		Economy.removeCharacter(side.player, uid)
		c.eq, c.lk, c.fv = {}, nil, nil
		table.insert(bundle.chars, c)
	end
	for _, uid in side.items do
		table.insert(bundle.items, p.items[uid])
		p.items[uid] = nil
		Data.mark(side.player, "items", uid)
	end
	p.coins -= side.coins
	Data.mark(side.player, "coins")
	return bundle
end

local function copy(bundle: any): any
	return HttpService:JSONDecode(HttpService:JSONEncode(bundle))
end

-- Yields while both profiles are saved.
local function commit(session: any)
	local a, b = session.sides[1], session.sides[2]
	local id = HttpService:GenerateGUID(false)
	local fromA, fromB = take(a), take(b)
	Data.get(a.player).pend = { id = id, give = fromA, get = copy(fromB) }
	Data.get(b.player).pend = { id = id, give = fromB, get = copy(fromA) }
	local saved, left = true, 2
	for _, side in { a, b } do
		task.spawn(function()
			local ok = Data.save(side.player)
			saved, left = saved and ok, left - 1
		end)
	end
	while left > 0 do
		task.wait()
	end
	local done = Data.decide(id, saved)
	for _, side in { a, b } do
		local p = Data.get(side.player)
		sessions[side.player] = nil
		if p and p.pend and done ~= nil then
			local before = {}
			for _, c in p.pend.get.chars do
				before[c.id] = p.book[c.id] ~= nil
			end
			local got = Data.settle(p, done)
			for _, uid in got.chars do
				local cid = p.chars[uid].id
				Data.mark(side.player, "chars", uid)
				Data.mark(side.player, "book", cid)
				if done and not before[cid] then
					QuestService.bump(side.player, "discover")
					before[cid] = true
				end
			end
			for _, uid in got.items do
				Data.mark(side.player, "items", uid)
			end
			Data.mark(side.player, "coins")
			if done then
				QuestService.bump(side.player, "trades")
			end
			if side.player.Parent == Players then
				push(side.player, "patch", Data.takePatch(side.player) or {})
			end
			push(side.player, "tradeEnd", { done = done, got = done and got or nil, text = not done and "The trade could not be saved, so everyone got their things back." or nil })
			task.spawn(Data.save, side.player)
		else
			push(side.player, "tradeEnd", { text = "Saving is slow right now. Your trade is safe and finishes when you rejoin." })
		end
	end
end

H["trade.confirm"] = function(player: Player, a: any)
	local session = sessions[player]
	if not session or session.busy then
		return false, "You are not trading."
	end
	local mine, other = sideOf(session, player)
	if a.version ~= session.version or not mine.ready or not other.ready then
		return false, "The offer changed. Look again."
	elseif os.clock() < session.openAt then
		return false, "Take a second to look it over."
	end
	mine.sure = true
	if not other.sure then
		tell(session)
		return true, {}
	end
	local why = unfit(mine, other) or unfit(other, mine)
	if why then
		mine.ready, other.ready, mine.sure, other.sure = false, false, false, false
		session.version += 1
		tell(session)
		push(other.player, "tradeNote", { text = why })
		return false, why
	end
	session.busy = true
	tell(session)
	commit(session)
	return true, {}
end

H["trade.cancel"] = function(player: Player)
	local session = sessions[player]
	if session and not session.busy then
		close(session, player.DisplayName .. " ended the trade.")
	end
	return true, {}
end

function TradeService.cleanup(player: Player)
	local session = sessions[player]
	if session and not session.busy then
		close(session, player.DisplayName .. " left.")
	end
	sessions[player], invites[player] = nil, nil
	for _, from in invites do
		from[player] = nil
	end
end

TradeService._sessions = sessions

return TradeService
