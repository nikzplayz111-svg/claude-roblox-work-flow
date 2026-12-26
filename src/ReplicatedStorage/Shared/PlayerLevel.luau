--!strict
-- The player's own level. It grows from time spent playing and from rooms cleared, so it
-- cannot be bought or rushed. Trading opens at Level.TRADE, about half an hour in.
local Level = { TRADE = 10, PER_MINUTE = 10, PER_ROOM = 5 }

function Level.need(level: number): number
	return 20 + 8 * (level - 1)
end

-- level, XP into it, XP it needs
function Level.of(xp: number): (number, number, number)
	local level = 1
	while xp >= Level.need(level) do
		xp -= Level.need(level)
		level += 1
	end
	return level, xp, Level.need(level)
end

function Level.reward(level: number): { [string]: number }
	return { coins = 60 + 30 * level, gems = level % 5 == 0 and 15 or 3 }
end

-- Rough minutes of play left until trading opens.
function Level.minutesToTrade(xp: number): number
	local total = 0
	for l = 1, Level.TRADE - 1 do
		total += Level.need(l)
	end
	return math.max(math.ceil((total - xp) / (Level.PER_MINUTE + Level.PER_ROOM * 1.2)), 0)
end

return Level
