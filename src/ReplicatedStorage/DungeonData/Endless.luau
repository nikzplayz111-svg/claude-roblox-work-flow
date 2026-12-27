--!strict
--[[
	The infinity dungeon: floors that never end, one enemy level deeper each time. The
	scenery moves on every ten floors. Every tenth floor has a boss, the fifth an elite and
	the seventh a treasure. Every third floor a spin gives one random blessing, and they stack.
	The deeper the floor, the more coins and drops, and the rarer they are.
]]
local Dungeons = require(script.Parent.Dungeons)

local Endless = { BOON_EVERY = 3, CHECKPOINT = 10 }

function Endless.kind(floor: number): string
	return floor % 10 == 0 and "boss" or floor % 10 == 5 and "elite" or floor % 10 == 7 and "treasure" or "battle"
end

function Endless.theme(floor: number): any
	return Dungeons.list[math.floor((floor - 1) / 10) % #Dungeons.list + 1]
end

-- Extra coins and drop chance of a floor: 0.4 is 40% more.
function Endless.bonus(floor: number): number
	return math.min((floor - 1) * 0.02, 2)
end

-- The gear a boss drops is never worse than this.
function Endless.bossGear(floor: number): string
	return floor >= 100 and "Mythic" or floor >= 60 and "Legendary" or floor >= 40 and "Epic" or floor >= 20 and "Rare" or "Uncommon"
end

-- A floor in the shape of a dungeon, so loot and enemies use the same rules.
function Endless.floor(floor: number): (any, any)
	local theme = Endless.theme(floor)
	local dungeon = setmetatable({ level = floor, coins = 24 + floor * 2.8, i = math.min(1 + math.floor((floor - 1) / 10), #Dungeons.list) }, { __index = theme })
	return dungeon, { i = 1, levels = 0, reward = 1 + Endless.bonus(floor), rarityShift = math.min(floor / 32, 4), rooms = {}, bonus = Endless.bonus(floor), bossGear = Endless.bossGear(floor) }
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
