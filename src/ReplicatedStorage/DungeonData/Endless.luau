--!strict
--[[
	The infinity dungeon: floors that never end, one enemy level deeper each time. The
	scenery moves on every ten floors. Every tenth floor has a boss, the fifth an elite and
	the seventh a treasure. A blessing is offered every fifth floor, and they stack.
]]
local Dungeons = require(script.Parent.Dungeons)

local Endless = { BOON_EVERY = 5, CHECKPOINT = 10 }

function Endless.kind(floor: number): string
	return floor % 10 == 0 and "boss" or floor % 10 == 5 and "elite" or floor % 10 == 7 and "treasure" or "battle"
end

function Endless.theme(floor: number): any
	return Dungeons.list[math.floor((floor - 1) / 10) % #Dungeons.list + 1]
end

-- A floor in the shape of a dungeon, so loot and enemies use the same rules.
function Endless.floor(floor: number): (any, any)
	local theme = Endless.theme(floor)
	local dungeon = setmetatable({ level = floor, coins = 24 + floor * 2.8, i = math.min(1 + math.floor((floor - 1) / 10), #Dungeons.list) }, { __index = theme })
	return dungeon, { i = 1, levels = 0, reward = 1, rarityShift = math.min(floor / 25, 4), rooms = {} }
end

-- The deepest floor someone may start from: just after the last boss they beat.
function Endless.checkpoint(best: number): number
	return math.floor(best / Endless.CHECKPOINT) * Endless.CHECKPOINT + 1
end

-- Gems for reaching a floor for the first time.
function Endless.gems(floor: number): number
	return floor % 5 == 0 and 4 + math.floor(floor / 5) or 0
end

return Endless
