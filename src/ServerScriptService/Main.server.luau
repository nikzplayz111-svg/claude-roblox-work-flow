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
local WeeklyService = require(Services.WeeklyService)
local GuildService = require(Services.GuildService)
local ProfileService = require(Services.ProfileService)
local FunnelService = require(Services.FunnelService)
local Ironman = require(RS.Shared.Ironman)
local SaveCodec = require(RS.Shared.SaveCodec)
local Request = RS.Remotes.Request :: RemoteFunction

local handlers: { [string]: any } = {}
for _, name in { "QuestService", "CaseService", "CharacterService", "InventoryService", "DungeonService", "ShopService", "DuelService", "RaidService", "TradeService", "BoardService", "WeeklyService", "GuildService", "BaseService", "ProfileService", "GiftService", "FunnelService" } do
	for action, fn in (require :: any)(Services[name]).handlers do
		assert(not handlers[action], "duplicate handler " .. action)
		handlers[action] = fn
	end
end

-- Everything the client needs to show the open profile.
local function sync(player: Player): any
	QuestService.refresh(player)
	DuelService.refresh(player)
	WeeklyService.refresh(player)
	GuildService.refresh(player)
	return { profile = SaveCodec.pack(Data.get(player)), passes = Economy.passes[player] or {}, memoryOnly = Data.isMemoryOnly(), slot = Data.slot(player), id = Economy.id(player), policy = Economy.policy[player] }
end
ProfileService.sync = sync
handlers["sync"] = function(player: Player)
	return true, sync(player)
end

-- Changing the roster or bag mid-run could desync a fight in progress.
local BLOCKED_IN_RUN = { "^char%.", "^item%.", "^team%.", "^craft", "^forge%.", "^case%.", "^trade%.[^co]" }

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
	local no = Data.get(player).iron and Ironman.blocks(action)
	if no then
		return false, no
	end
	busy[player] = true
	if action ~= "board.open" and action ~= "weekly.open" then -- those screens ask by themselves
		LevelService.seen[player] = os.clock()
	end
	local ok, success, result = pcall(handlers[action], player, args or {})
	local counted, why = pcall(FunnelService.check, player) -- must never spoil a request
	if not counted then
		warn("[Funnel] " .. tostring(why))
	end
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
	ProfileService.begin(player)
	task.spawn(ShopService.checkPasses, player)
	task.spawn(ShopService.checkPolicy, player)
	task.spawn(GuildService.reconcile, player)
	task.spawn(RaidService.arrive, player)
end

-- Anything half finished is settled before the last save.
local function settle(player: Player)
	pcall(DungeonService.cleanup, player)
	pcall(InventoryService.cleanup, player)
	pcall(DuelService.cleanup, player)
	pcall(RaidService.cleanup, player)
	pcall(TradeService.cleanup, player)
	pcall(GuildService.cleanup, player)
end
ProfileService.settle = function(player: Player)
	settle(player)
	pcall(BoardService.cleanup, player)
end

local function leave(player: Player)
	if Data.get(player) then
		settle(player)
		pcall(BoardService.cleanup, player)
		Data.release(player)
	end
	buckets[player], busy[player], Economy.passes[player], LevelService.seen[player] = nil, nil, nil, nil
	Economy.policy[player] = nil
	ProfileService.cleanup(player)
	FunnelService.cleanup(player)
end

ShopService.start()
Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(leave)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end
game:BindToClose(function()
	Data.closeAll(function(player)
		settle(player)
		task.spawn(pcall, BoardService.cleanup, player) -- beside the saving, which must not wait for it
	end)
end)
Data.start()
LevelService.start()
BoardService.start()
WeeklyService.start()
GuildService.start()

--[[ Studio only: lets you jump ahead while testing. From the server command bar:
	game.ServerScriptService.Dev:Invoke(game.Players.YourName, { coins = 5000, gems = 100 })
	game.ServerScriptService.Dev:Invoke(game.Players.YourName, { unlock = 5 })   clears dungeons 1-5
	game.ServerScriptService.Dev:Invoke(game.Players.YourName, { heroes = { "nyx_carter", "nyx_carter:Galaxy" } })
	game.ServerScriptService.Dev:Invoke(game.Players.YourName, { level = 40, playerXp = 500, floor = 30 })
	game.ServerScriptService.Dev:Invoke(game.Players.YourName, { team = true, prestige = 2, noGuide = true, gear = 40 })   newest heroes on the team
	game.ServerScriptService.Dev:Invoke(game.Players.YourName, { passes = { "speed", "coins" } })   as if they were bought
	game.ServerScriptService.Dev:Invoke(game.Players.YourName, { smith = 1000, mossbark = 50 })   smithing XP, any material
	game.ServerScriptService.Dev:Invoke(game.Players.YourName, { items = { "axe.dewglass.shattering:Epic" }, unique = true })   one exact item, and a one of a kind item for every win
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
		local profile = Data.get(player)
		if give.team then
			local list = {}
			for uid in profile.chars do
				table.insert(list, uid)
			end
			table.sort(list, function(a, b)
				return tonumber(a:sub(2)) :: number > tonumber(b:sub(2)) :: number
			end)
			for i = 1, 5 do
				profile.teams[profile.team].slots[i] = list[i] or ""
			end
			Data.mark(player, "teams")
		end
		if give.passes then
			local owned = {}
			for _, key in give.passes do
				owned[key] = true
			end
			ShopService._give(player, owned)
			give.passes = nil
		end
		if give.smith then
			profile.smith, give.smith = give.smith, nil
			Data.mark(player, "smith")
		end
		if give.prestige then
			for i, uid in profile.teams[profile.team].slots do
				local c = profile.chars[uid]
				if c then
					c.pr = math.clamp(give.prestige + i - 1, 1, Config.PRESTIGE_MAX)
				end
			end
			Data.mark(player, "chars")
		end
		if give.journey then
			-- as if this many quests of the journey were claimed
			for i, q in require(RS.QuestData.Quests).journey do
				if i <= give.journey then
					profile.claimed[q.id] = true
				end
			end
			give.journey = nil
			Data.mark(player, "claimed")
		end
		if give.noGuide then
			profile.tutorial = 99
			Data.mark(player, "tutorial")
		end
		if give.sets then
			for _, cat in give.sets do
				for _, def in require(RS.CharacterData.Characters).byCategory[cat] do
					profile.book[def.id] = profile.book[def.id] or { n = 1, v = { Normal = true } }
				end
			end
			Data.mark(player, "book")
		end
		if give.unique then -- every win of this playtest brings a 1 in 40,000 item
			require(game.ReplicatedStorage.ItemData.Drops).UNIQUE, give.unique = 1, nil
		end
		for _, what in give.items or {} do
			local id, rarity = table.unpack(what:split(":"))
			Economy.addItem(player, { id = id, r = rarity, lv = 0 })
		end
		give.items = nil
		for _ = 1, give.gear or 0 do
			Economy.addItem(player, require(script.Parent.Services.LootService).gear("forest", 0.5))
		end
		give.team, give.prestige, give.noGuide, give.sets, give.gear = nil, nil, nil, nil, nil
		LevelService.add(player, give.playerXp or 0)
		Data.get(player).infinity.best = give.floor or Data.get(player).infinity.best
		Data.mark(player, "infinity")
		give.unlock, give.heroes, give.level, give.playerXp, give.floor = nil, nil, nil, nil, nil
		for i, d in require(RS.DungeonData.Dungeons).list do
			if unlock and i <= unlock then
				Data.get(player).cleared[d.id] = 1
				Data.mark(player, "cleared", d.id)
				for _, h in give.hidden and d.hidden or {} do
					Data.get(player).cleared[h.id] = 1
					Data.mark(player, "cleared", h.id)
				end
			end
		end
		give.hidden = nil
		Economy.grant(player, give)
		RS.Remotes.Push:FireClient(player, "patch", Data.takePatch(player))
	end
	dev.Parent = script.Parent
end
