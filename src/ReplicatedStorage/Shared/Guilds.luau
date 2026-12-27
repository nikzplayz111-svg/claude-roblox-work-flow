--!strict
-- Guild rules: what earns points, what the weekly chests need, and what levels give.
local Guilds = { MAX_MEMBERS = 30, COST = 5000, NAME_MIN = 3, NAME_MAX = 20, MAX_LEVEL = 10 }

Guilds.icons = { "banner", "sword", "shield", "crown", "skull", "flame", "star", "heart", "anvil", "feather", "fang", "compass" }
Guilds.colors = { 0xE0506A, 0xF0833A, 0xF2BE2E, 0x74DB74, 0x2F9E8F, 0x4FA4F7, 0x7F8CFF, 0xB36BF2, 0xF28CB8, 0xB4BDCC }

-- Points per event (see Quests for the event names).
Guilds.points = { clears = 10, floors = 2, duelwins = 5, weekhits = 25, raids = 40, guildraids = 80 } :: { [string]: number }
Guilds.pointText = { { "Clear a dungeon", 10 }, { "Infinity floor", 2 }, { "Win a duel", 5 }, { "Weekly boss hit", 25 }, { "Win a raid", 40 }, { "Win a guild raid", 120 } } :: { any }

-- Weekly chests: the points of all members together. Everyone who added some can open them.
Guilds.goals = {
	{ at = 250, reward = { gems = 10, tome_small = 5 } },
	{ at = 1000, reward = { tokens = 8, essence = 20 } },
	{ at = 3000, reward = { gems = 30, tome_large = 3 } },
	{ at = 8000, reward = { rift_key = 1, boss_sigil = 3, essence = 40 } },
	{ at = 20000, reward = { gems = 80, tome_grand = 2, rift_key = 1 } },
} :: { any }

function Guilds.needs(level: number): number
	return 1000 * level * level
end

-- Level from all points ever, how far into it, and what the next one takes (0 at the top).
function Guilds.level(points: number): (number, number, number)
	local level = 1
	while level < Guilds.MAX_LEVEL and points >= Guilds.needs(level) do
		points -= Guilds.needs(level)
		level += 1
	end
	return level, points, level < Guilds.MAX_LEVEL and Guilds.needs(level) or 0
end

-- Members find this many percent more coins and XP.
function Guilds.perk(level: number): number
	return level
end
function Guilds.hooks(level: number): { any }
	return { { kind = "static", when = "always", mods = { coins = Guilds.perk(level), xp = Guilds.perk(level) } } }
end

-- Goals reached with these points.
function Guilds.reached(points: number): number
	local n = 0
	for i, goal in Guilds.goals do
		if points >= goal.at then
			n = i
		end
	end
	return n
end

-- A tidy name, or nil and what is wrong with it.
function Guilds.cleanName(text: any): (string?, string?)
	if type(text) ~= "string" or #text > 100 then
		return nil, "Pick a name."
	end
	local name = text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	if #name < Guilds.NAME_MIN or #name > Guilds.NAME_MAX then
		return nil, "Use " .. Guilds.NAME_MIN .. " to " .. Guilds.NAME_MAX .. " letters."
	elseif name:find("[^%w ]") then
		return nil, "Only letters, numbers and spaces."
	end
	return name
end

return Guilds
