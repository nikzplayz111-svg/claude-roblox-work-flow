--!strict
-- The player's own level: time played, rooms cleared, and the gift for each level.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local Level = require(RS.Shared.PlayerLevel)

local LevelService = { seen = {} :: { [Player]: number } } -- when each player last did something
local IDLE = 180

function LevelService.of(player: Player): number
	return (Level.of(Data.get(player).pxp))
end

function LevelService.add(player: Player, xp: number)
	local p = Data.get(player)
	local before = Level.of(p.pxp)
	p.pxp += xp
	Data.mark(player, "pxp")
	local after = Level.of(p.pxp)
	if after > before then
		local reward = { coins = 0, gems = 0 }
		for level = before + 1, after do
			for key, n in Level.reward(level) do
				reward[key] = (reward[key] or 0) + n
			end
		end
		reward = Economy.reward(player, reward) :: any
		if player.Parent == Players then
			RS.Remotes.Push:FireClient(player, "level", { level = after, before = before, reward = reward })
		end
	end
end

function LevelService.start()
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				if Data.get(player) and os.clock() - (LevelService.seen[player] or -1e9) < IDLE then
					LevelService.add(player, Level.PER_MINUTE)
					RS.Remotes.Push:FireClient(player, "patch", Data.takePatch(player) or {})
				end
			end
		end
	end)
end

return LevelService
