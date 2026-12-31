--!strict
--[[
	Several save profiles for one player, normal or ironman. Only one is open at a time; the
	saving itself is in DataService. An ironman profile is chosen when it is made and stays one.
]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local QuestService = require(script.Parent.QuestService)
local DungeonService = require(script.Parent.DungeonService)
local TradeService = require(script.Parent.TradeService)
local GuildService = require(script.Parent.GuildService)
local GiftService = require(script.Parent.GiftService)
local FunnelService = require(script.Parent.FunnelService)
local Config = require(RS.Shared.Config)
local Ironman = require(RS.Shared.Ironman)
local Quests = require(RS.QuestData.Quests)

-- settle and sync come from Main: finish everything half done, and what the client loads.
local ProfileService = { handlers = {} :: { [string]: any }, settle = nil :: any, sync = nil :: any }
local H = ProfileService.handlers
local last: { [Player]: number } = {}
local PAUSE = 4

-- Right after a profile is opened, new or old.
function ProfileService.begin(player: Player)
	local p = Data.get(player)
	local fresh = not p.started
	if fresh then
		p.started = true
		for _, id in Config.STARTER_CASES do
			p.free[id] = 1
		end
		-- Whoever has played on another profile knows the game. The start screen lets people pick any place
		-- first, so an empty profile next to this one says nothing.
		local account = Data.account(player)
		for slot, info in account and account.info or {} do
			if tonumber(slot) ~= Data.slot(player) and info.heroes > 0 then
				p.tutorial = 99
			end
		end
		if p.iron then
			for _, q in Quests.journey do
				if Ironman.noQuest[q.stat] then
					p.claimed[q.id] = true -- this step cannot be done, so it does not stand in the way
				end
			end
		end
	end
	FunnelService.begin(player, fresh and p.tutorial == 0) -- heroes on another profile: not a new player
	GiftService.deliver(player)
	QuestService.refresh(player)
end

function ProfileService.count(player: Player): number
	local owned = Economy.passes[player]
	return owned and owned.profiles and Config.PROFILES_PASS or Config.PROFILES
end

local function view(player: Player): any
	local account, open = Data.account(player), Data.slot(player)
	local list = {}
	for i = 1, Config.PROFILES_PASS do
		list[i] = i == open and Data.summary(Data.get(player)) or account and account.info[tostring(i)] or false
	end
	return { open = open, count = ProfileService.count(player), list = list }
end

H["profile.list"] = function(player: Player)
	return true, view(player)
end

local function change(player: Player, slot: number, iron: boolean?): (boolean, any)
	if DungeonService.inRun(player) then
		return false, "Finish your dungeon first."
	elseif TradeService._sessions[player] or Data.get(player).pend then
		return false, "Finish your trade first."
	elseif os.clock() - (last[player] or -1e9) < PAUSE then
		return false, "Give it a moment."
	end
	last[player] = os.clock()
	if ProfileService.settle then
		ProfileService.settle(player)
	end
	local ok, why = Data.move(player, slot, iron)
	if not Data.get(player) then
		return false, why
	end
	ProfileService.begin(player)
	task.spawn(GuildService.reconcile, player)
	Data.takePatch(player) -- the client gets the whole profile instead
	if not ok then
		return false, why
	end
	return true, ProfileService.sync and ProfileService.sync(player) or {}
end

local function known(a: any): boolean
	return type(a.slot) == "number" and a.slot == math.floor(a.slot) and a.slot >= 1 and a.slot <= Config.PROFILES_PASS
end

H["profile.open"] = function(player: Player, a: any)
	if not known(a) or not view(player).list[a.slot] then
		return false, "There is no such profile."
	elseif a.slot == Data.slot(player) then
		return false, "You are playing this one."
	end
	return change(player, a.slot)
end

H["profile.new"] = function(player: Player, a: any)
	if not known(a) or a.slot > ProfileService.count(player) then
		return false, "You have no room for another profile."
	elseif view(player).list[a.slot] then
		return false, "That place is taken."
	end
	return change(player, a.slot, a.iron == true)
end

function ProfileService.cleanup(player: Player)
	last[player] = nil
end

return ProfileService
