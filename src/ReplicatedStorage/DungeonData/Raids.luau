--!strict
--[[
	Raids: one long dungeon with three wings and three bosses, for up to four players on the
	same server. Everyone brings part of their team and everyone gets their own loot.
	unlock = dungeon that each member has cleared.
]]
local Dungeons = require(script.Parent.Dungeons)

local Raids = { MAX_PLAYERS = 4, SPEED = 2 }

-- Heroes each player brings, by number of teams in the raid.
Raids.heroes = { 5, 5, 4, 3 }

Raids.list = {
	{ id = "vault", name = "The Sunken Vault", unlock = "forest", level = 8, wings = { "forest", "castle", "crypt" }, color = 0x4CC97B, desc = "A tree, a throne and a grave, stacked on top of each other." },
	{ id = "ash", name = "Fortress of Ash", unlock = "frozen", level = 26, wings = { "desert", "frozen", "lava" }, color = 0xF0833A, desc = "Too hot, too cold, then much too hot." },
	{ id = "night", name = "The Long Night", unlock = "shadow", level = 50, wings = { "cyber", "shadow", "cosmic" }, color = 0xB36BF2, desc = "The lights go out one wing at a time." },
} :: { any }

local WING = { "battle", "battle", "elite", "treasure", "boss" }
Raids.byId = {} :: { [string]: any }
local function lay(raid: any): any
	raid.rooms, raid.places = {}, {}
	for _, wing in raid.wings do
		for _, kind in WING do
			table.insert(raid.rooms, kind)
			table.insert(raid.places, wing)
		end
	end
	return raid
end
for i, raid in Raids.list do
	raid.i = i
	Raids.byId[raid.id] = lay(raid)
end

--[[ The guild raid: only for members of one guild, three other places every week, and as
	strong as the heroes who go in. ]]
function Raids.guild(week: number, level: number): any
	local wings, pool = {}, {}
	for _, d in Dungeons.list do
		table.insert(pool, d.id)
	end
	local rng = Random.new(week)
	for i = 1, 3 do
		wings[i] = table.remove(pool, rng:NextInteger(1, #pool))
	end
	level = math.max(math.floor(level), 1)
	return lay({ id = "guild", name = "Guild Raid", unlock = "forest", level = level, i = math.clamp(math.ceil(level / 20), 1, 3), wings = wings, color = 0x4FA4F7, desc = "Your guild against three places at once." })
end
Raids.byId.guild = Raids.guild(0, 1)

function Raids.isUnlocked(cleared: { [string]: number }, id: string): boolean
	local raid = Raids.byId[id]
	return raid ~= nil and (cleared[raid.unlock] or 0) >= 1
end

-- One room in the shape of a dungeon, so loot and enemies use the same rules.
function Raids.room(raid: any, index: number): (any, any)
	local wing = math.floor((index - 1) / #WING)
	local theme = Dungeons.get(raid.places[index])
	local dungeon = setmetatable({ level = raid.level + wing * 2, coins = 24 + raid.level * 2.8 }, { __index = theme })
	return dungeon, { i = 2, levels = 0, reward = 1.8, rarityShift = 0.6 + raid.i * 0.7, rooms = raid.rooms }
end

return Raids
