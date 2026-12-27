--!strict
--[[
	The boss of the week: one giant that everyone in the game hits together. It has levels
	instead of a last breath. Every level the players beat unlocks a reward for each of them
	who joined in, however small their part. A new boss arrives every Monday, 00:00 UTC.
	The fighters themselves are in Enemies (the weekly list).
]]
local WeekBoss = { TRIES = 3, FAMILY_BONUS = 40, SECONDS = 60, UNLOCK = "forest" }

WeekBoss.list = {
	{ id = "wb_monday", weak = "Media", place = "shadow", line = "It was always going to come back.", why = "They never had a normal Monday." },
	{ id = "wb_rush_hour", weak = "Athletics", place = "cyber", line = "Four lanes wide and not moving.", why = "They are faster on foot." },
	{ id = "wb_landlord", weak = "Civic", place = "lava", line = "The rent went up while you read this.", why = "They know their rights." },
	{ id = "wb_queue", weak = "Wilds", place = "desert", line = "You are number 4,118.", why = "Nobody asks a bear to wait." },
	{ id = "wb_printer", weak = "Future", place = "frozen", line = "PC LOAD LETTER. Again.", why = "They have turned it off and on before." },
	{ id = "wb_audit", weak = "Legends", place = "castle", line = "It would like to see the receipts from 1997.", why = "No taxes on treasure." },
} :: { any }

-- Damage that beats each level, on top of the levels before it.
WeekBoss.levels = { 1e5, 4e5, 1.5e6, 6e6, 2.5e7, 1e8, 4e8, 1.5e9, 5e9, 2e10 } :: { number }

-- What each beaten level pays. gear: an item at least that rare.
WeekBoss.rewards = {
	{ gems = 10, essence = 10 },
	{ tokens = 6, tome_small = 3 },
	{ gems = 20, boss_sigil = 2 },
	{ gear = "Epic", essence = 25 },
	{ gems = 30, tome_large = 2 },
	{ rift_key = 1, tokens = 12 },
	{ gear = "Legendary", essence = 50 },
	{ gems = 60, tome_grand = 1 },
	{ rift_key = 3, essence = 100 },
	{ gear = "Mythic", gems = 120 },
} :: { any }

function WeekBoss.week(now: number?): number
	return ((now or os.time()) - 4 * 86400) // 604800
end
function WeekBoss.secondsLeft(): number
	return 604800 - (os.time() - 4 * 86400) % 604800
end
function WeekBoss.of(week: number): any
	return WeekBoss.list[week % #WeekBoss.list + 1]
end

-- Levels beaten with this much damage, then how far into the next one and how much it takes.
-- After the last level the boss just keeps taking it.
function WeekBoss.progress(total: number): (number, number, number)
	for i, need in WeekBoss.levels do
		if total < need then
			return i - 1, total, need
		end
		total -= need
	end
	return #WeekBoss.levels, total, 0
end

return WeekBoss
