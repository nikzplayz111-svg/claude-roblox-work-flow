--!strict
--[[
	Tells Roblox how far each new player gets, so the owner can see on the Creator Hub (Analytics,
	Funnel) where people stop. Players notice nothing and it changes nothing in the game.
	- Only somebody whose very first visit this is gets counted. Everyone else would only blur it.
	- The server looks at the profile itself. The one thing a client reports is that PLAY was pressed.
	- `funnel` in the profile is the last step reported, 0 for a player who is not counted.
	- Roblox counts all earlier steps as done when it hears of a later one. So nothing is reported before
	  everything in front of it has really happened: who never equips anything stays at the step before.
	Changing the steps later mixes two charts: look at the days after the change only.
]]
local AnalyticsService = game:GetService("AnalyticsService")
local RunService = game:GetService("RunService")
local Data = require(script.Parent.DataService)
local DungeonService = require(script.Parent.DungeonService)

local FunnelService = { handlers = {} :: { [string]: any } }

local at: { [Player]: number | false } = {} -- the last step reported; false = not counted
local pressed: { [Player]: boolean } = {}

local function fought(p: any): boolean
	return (p.stats.runs or 0) > 0
end

local STEPS: { { name: string, done: (Player, any) -> boolean } } = {
	{ name = "Joined", done = function()
		return true
	end },
	{ name = "Game loaded", done = function()
		return true -- it asked for something, so it runs
	end },
	{ name = "Pressed PLAY", done = function(player, p)
		return pressed[player] == true or next(p.chars) ~= nil
	end },
	{ name = "Opened a case", done = function(_, p)
		return next(p.chars) ~= nil
	end },
	{ name = "Put a hero on the team", done = function(_, p)
		for _, uid in p.teams[p.team].slots do
			if uid ~= "" then
				return true
			end
		end
		return fought(p)
	end },
	{ name = "Entered a dungeon", done = function(player, p)
		return DungeonService.inRun(player) or fought(p)
	end },
	{ name = "Ended a dungeon run", done = function(_, p)
		return fought(p)
	end },
	{ name = "Equipped an item", done = function(_, p)
		return (p.stats.equips or 0) > 0
	end },
	{ name = "Entered a hidden dungeon", done = function(player, p)
		-- the rooms of a raid have a land too, but a raid has a mode
		local run = DungeonService._runs[player]
		return run ~= nil and run.mode == nil and run.dungeon.land ~= nil or (p.stats.hiddenruns or 0) > 0
	end },
}
FunnelService.steps = STEPS

-- Roblox takes these only from the published game. Replaced by the tests.
local warned = false
function FunnelService.send(player: Player, step: number, name: string)
	if RunService:IsStudio() then
		return
	end
	local ok, err = pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
	if not ok and not warned then
		warned = true
		warn("[Funnel] " .. tostring(err))
	end
end

local function report(player: Player, p: any, step: number)
	at[player], p.funnel = step, step
	FunnelService.send(player, step, STEPS[step].name)
end

-- Right after a profile is opened. fresh: it was made just now.
function FunnelService.begin(player: Player, fresh: boolean)
	local p = Data.get(player)
	local step = at[player]
	if step == nil then -- joining
		if fresh then
			report(player, p, 1)
		else
			at[player] = p.funnel > 0 and p.funnel < #STEPS and p.funnel
		end
	elseif step then -- changed profiles on the way: carry on from there
		step = math.max(step, p.funnel)
		at[player], p.funnel = step, step
	end
end

-- After every request.
function FunnelService.check(player: Player)
	local p, step = Data.get(player), at[player]
	if not step or not p then
		return
	end
	for i = step + 1, #STEPS do
		if not STEPS[i].done(player, p) then
			break
		end
		report(player, p, i)
	end
	if at[player] == #STEPS then
		at[player] = false
	end
end

FunnelService.handlers["play"] = function(player: Player)
	pressed[player] = true
	return true, {}
end

function FunnelService.cleanup(player: Player)
	at[player], pressed[player] = nil, nil
end

return FunnelService
