--!strict
-- Server entry point: joins, leaves, and the single request router every client action
-- goes through (rate limit, one action at a time per player, handler lookup, patch push).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Services = script.Parent.Services
local Config = require(RS.Shared.Config)
local Data = require(Services.DataService)
local Economy = require(Services.EconomyService)
local QuestService = require(Services.QuestService)
local DungeonService = require(Services.DungeonService)
local ShopService = require(Services.ShopService)
local InventoryService = require(Services.InventoryService)
local DuelService = require(Services.DuelService)
local RaidService = require(Services.RaidService)
local TradeService = require(Services.TradeService)
local BoardService = require(Services.BoardService)
local LevelService = require(Services.LevelService)
local SaveCodec = require(RS.Shared.SaveCodec)
local Request = RS.Remotes.Request :: RemoteFunction

local handlers: { [string]: any } = {}
for _, name in { "QuestService", "CaseService", "CharacterService", "InventoryService", "DungeonService", "ShopService", "DuelService", "RaidService", "TradeService", "BoardService" } do
	for action, fn in (require :: any)(Services[name]).handlers do
		assert(not handlers[action], "duplicate handler " .. action)
		handlers[action] = fn
	end
end

handlers["sync"] = function(player: Player)
	QuestService.refresh(player)
	DuelService.refresh(player)
	return true, { profile = SaveCodec.pack(Data.get(player)), passes = Economy.passes[player] or {}, memoryOnly = Data.isMemoryOnly() }
end

-- Changing the roster or bag mid-run could desync a fight in progress.
local BLOCKED_IN_RUN = { "^char%.", "^item%.", "^team%.", "^craft$", "^forge%.", "^case%.", "^trade%.[^co]" }

local buckets: { [Player]: { tokens: number, t: number } } = {}
local busy: { [Player]: boolean } = {}

local function allowed(player: Player): boolean
	local b = buckets[player]
	local now = os.clock()
	if not b then
		b = { tokens = 15, t = now }
		buckets[player] = b
	end
	b.tokens = math.min(b.tokens + (now - b.t) * 7, 15)
	b.t = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

Request.OnServerInvoke = function(player: Player, action: any, args: any)
	if type(action) ~= "string" or not handlers[action] or (args ~= nil and type(args) ~= "table") then
		return false, "Bad request."
	end
	if not allowed(player) then
		return false, "Slow down a little."
	end
	local deadline = os.clock() + 60
	while not Data.get(player) or busy[player] do
		if os.clock() > deadline or not player.Parent then
			return false, "Still loading."
		end
		task.wait()
	end
	if DungeonService.inRun(player) then
		for _, pattern in BLOCKED_IN_RUN do
			if action:match(pattern) then
				return false, "Finish your dungeon first."
			end
		end
	end
	busy[player] = true
	LevelService.seen[player] = os.clock()
	local ok, success, result = pcall(handlers[action], player, args or {})
	busy[player] = nil
	local patch = Data.takePatch(player)
	if not ok then
		warn("[Request] " .. action .. " failed: " .. tostring(success))
		return false, "Something went wrong. Please try again.", patch
	end
	return success, result, patch
end

local function join(player: Player)
	local profile, why = Data.load(player)
	if not profile then
		if player.Parent then
			player:Kick(why)
		end
		return
	end
	if not profile.started then
		profile.started = true
		for _, id in Config.STARTER_CASES do
			profile.free[id] = 1
		end
	end
	QuestService.refresh(player)
	task.spawn(ShopService.checkPasses, player)
end

-- Anything half finished is settled before the last save.
local function settle(player: Player)
	pcall(DungeonService.cleanup, player)
	pcall(InventoryService.cleanup, player)
	pcall(DuelService.cleanup, player)
	pcall(RaidService.cleanup, player)
	pcall(TradeService.cleanup, player)
end

local function leave(player: Player)
	if Data.get(player) then
		settle(player)
		pcall(BoardService.cleanup, player)
		Data.release(player)
	end
	buckets[player], busy[player], Economy.passes[player], LevelService.seen[player] = nil, nil, nil, nil
end

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(leave)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end
game:BindToClose(function()
	Data.closeAll(settle)
end)
Data.start()
LevelService.start()
BoardService.start()

--[[ Studio only: lets you jump ahead while testing. From the server command bar:
	game.ServerScriptService.Dev:Invoke(game.Players.YourName, { coins = 5000, gems = 100 })
	game.ServerScriptService.Dev:Invoke(game.Players.YourName, { unlock = 5 })   clears dungeons 1-5
	game.ServerScriptService.Dev:Invoke(game.Players.YourName, { heroes = { "nyx_carter", "nyx_carter:Galaxy" } })
	game.ServerScriptService.Dev:Invoke(game.Players.YourName, { level = 40, playerXp = 500, floor = 30 })
	It does not exist in a live game. ]]
if game:GetService("RunService"):IsStudio() then
	local dev = Instance.new("BindableFunction")
	dev.Name = "Dev"
	dev.OnInvoke = function(player: Player, give: any)
		give = table.clone(give)
		local unlock = give.unlock
		for _, hero in give.heroes or {} do
			local id, variation = table.unpack(hero:split(":"))
			Economy.addCharacter(player, id, variation or "Normal")
		end
		if give.level then
			-- everyone at this level
			for uid, c in Data.get(player).chars do
				c.lv, c.ev = give.level, give.level > 40 and 2 or give.level > 20 and 1 or 0
			end
			Data.mark(player, "chars")
		end
		LevelService.add(player, give.playerXp or 0)
		Data.get(player).infinity.best = give.floor or Data.get(player).infinity.best
		Data.mark(player, "infinity")
		give.unlock, give.heroes, give.level, give.playerXp, give.floor = nil, nil, nil, nil, nil
		for i, d in require(RS.DungeonData.Dungeons).list do
			if unlock and i <= unlock then
				Data.get(player).cleared[d.id] = 1
				Data.mark(player, "cleared", d.id)
			end
		end
		Economy.grant(player, give)
		RS.Remotes.Push:FireClient(player, "patch", Data.takePatch(player))
	end
	dev.Parent = script.Parent
end
