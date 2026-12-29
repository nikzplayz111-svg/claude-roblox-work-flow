--!strict
-- Your base: rooms and furniture to buy, and the trophies that can stand on the shelf.
local RS = game:GetService("ReplicatedStorage")
local Dungeons = require(RS.DungeonData.Dungeons)
local Enemies = require(RS.DungeonData.Enemies)
local Raids = require(RS.DungeonData.Raids)
local Arena = require(RS.Shared.Arena)
local Level = require(RS.Shared.PlayerLevel)

local Base = { HEROES = 7, SHELF = 8 }

-- pattern: how the wall is laid (see the Base screen)
Base.rooms = {
	{ id = "cabin", name = "Cabin", price = 0, pattern = "planks", wall = 0x8A5A3A, wall2 = 0x774A2E, floor = 0x5E3E2C, rug = 0xB23A48, trim = 0xC98F55 },
	{ id = "loft", name = "Brick Loft", price = 5000, pattern = "bricks", wall = 0x9C4B3F, wall2 = 0x7E382F, floor = 0x57505E, rug = 0x2F6F8F, trim = 0x33334A },
	{ id = "pool", name = "Old Pool", price = 12000, pattern = "tiles", wall = 0x7CC3D9, wall2 = 0x68AEC6, floor = 0xB9CDD4, rug = 0xF28CB8, trim = 0xF2F2F7 },
	{ id = "greenhouse", name = "Greenhouse", price = 20000, pattern = "stripes", wall = 0x5F9E54, wall2 = 0x528C48, floor = 0x6A4A32, rug = 0xE8E4C9, trim = 0xE8E4C9 },
	{ id = "office", name = "Night Office", price = 35000, pattern = "tiles", wall = 0x39406B, wall2 = 0x2F3559, floor = 0x45465A, rug = 0x5E6AA8, trim = 0x8E99B0 },
	{ id = "palace", name = "Palace", price = 80000, pattern = "diamonds", wall = 0x7A2F5C, wall2 = 0x8C3B6B, floor = 0x8A6A44, rug = 0x9E2138, trim = 0xF2BE2E },
	{ id = "station", name = "Space Station", price = 200000, pattern = "panels", wall = 0x46536F, wall2 = 0x36415A, floor = 0x252C40, rug = 0x2F9E9E, trim = 0x4FD6E0 },
	{ id = "gold", name = "Too Much Gold", price = 1000000, pattern = "bricks", wall = 0xDDAA30, wall2 = 0xC08C22, floor = 0x8A5A12, rug = 0xF7F2E4, trim = 0xFFE98A },
} :: { any }

-- Two of these stand beside the window.
Base.furniture = {
	{ id = "plant", name = "Plant", price = 0, c1 = 0x4BB35A, c2 = 0xC9603A },
	{ id = "lamp", name = "Lamp", price = 0, c1 = 0xF2A73B, c2 = 0x8E99B0 },
	{ id = "books", name = "Bookcase", price = 3000, c1 = 0x8A5A3A, c2 = 0x4FA4F7 },
	{ id = "aquarium", name = "Aquarium", price = 15000, c1 = 0x4BB35A, c2 = 0x4FB6E0 },
	{ id = "piano", name = "Piano", price = 30000, c1 = 0x6B3A2A, c2 = 0xF2F2F7 },
	{ id = "arcade", name = "Arcade", price = 40000, c1 = 0x7A48C9, c2 = 0x4FD6E0 },
	{ id = "jukebox", name = "Jukebox", price = 60000, c1 = 0xB23A48, c2 = 0x4FA4F7 },
	{ id = "statue", name = "Statue", price = 120000, c1 = 0xB4BDCC, c2 = 0x6B7690 },
	{ id = "throne", name = "Throne", price = 400000, c1 = 0x9E2138, c2 = 0xF2BE2E },
} :: { any }

Base.byId = {} :: { [string]: any }
for kind, list in { room = Base.rooms, furniture = Base.furniture } do
	for _, thing in list do
		thing.kind = kind
		Base.byId[thing.id] = thing
	end
end

-- trophies: { id, name, text, icon, color, has(profile) } -------------------------------
Base.trophies = {} :: { any }
local function add(id: string, name: string, text: string, icon: string, color: number, has: (any) -> boolean)
	local t = { id = id, name = name, text = text, icon = icon, color = color, has = has }
	table.insert(Base.trophies, t)
	Base.byId["t:" .. id] = t
end
local function stat(key: string, n: number): (any) -> boolean
	return function(p)
		return (p.stats[key] or 0) >= n
	end
end
local BOSS_ICON = { "wood", "crown", "bell", "idol", "gem", "flame", "chip", "feather", "mask", "star", "trident", "gear", "doll", "whip", "icecream", "fang", "sabre", "claws", "battery", "egg", "sun", "key" }
local BOSS_COLOR = { 0x7C8442, 0xF2BE2E, 0x8E99B0, 0xE8B923, 0x9FF0FF, 0xF0833A, 0xD1459F, 0x6DB9F2, 0xA878F0, 0xF2F2F7 }
for i, d in Dungeons.list do
	add("boss_" .. d.id, Enemies.get(d.boss).name, "Beat the boss of " .. d.name, BOSS_ICON[i] or "skull", BOSS_COLOR[i] or d.palette[5], function(p)
		return (p.cleared[d.id] or 0) >= 1
	end)
end
for _, raid in Raids.list do
	add("raid_" .. raid.id, raid.name, "Win this raid", raid.icon, raid.color, function(p)
		return (p.raids[raid.id] or 0) >= 1
	end)
end
for i, floor in { 10, 30, 60, 100 } do
	add("floor_" .. floor, "Floor " .. floor, "Clear floor " .. floor .. " of the Infinity Dungeon", "orb", ({ 0x4FA4F7, 0xB36BF2, 0xF0833A, 0xE0506A })[i], function(p)
		return p.infinity.best >= floor
	end)
end
for i, rank in Arena.ranks do
	if i > 1 then
		add("rank_" .. i, rank.name .. " Cup", "Reach " .. rank.name .. " in the Arena", "trophy", rank.color, function(p)
			return p.claimed["rank:" .. i] == true
		end)
	end
end
add("week_1", "Team Player", "Hit the boss of the week", "sword", 0xC98F55, stat("weekhits", 1))
add("week_50", "Giant Slayer", "Hit the boss of the week 50 times", "axe", 0xE0506A, stat("weekhits", 50))
add("prestige_1", "Second Life", "Prestige a hero", "star", 0xFF5C72, stat("prestiges", 1))
add("prestige_10", "Ten Lives", "Prestige 10 times", "star", 0xFFE27A, stat("prestiges", 10))
add("guild_1", "Good Company", "Win a guild raid", "banner", 0x4FA4F7, stat("guildraids", 1))
add("guild_30", "Regulars", "Win 30 guild raids", "banner", 0xF2BE2E, stat("guildraids", 30))
add("smith", "Golden Hammer", "Forge 10 Masterworks", "hammer", 0xF2BE2E, stat("masterworks", 10))
add("sets", "Curator", "Finish 5 categories of the Book", "book", 0xB36BF2, function(p)
	local n = 0
	for id in p.claimed do
		n += id:sub(1, 4) == "cat:" and 1 or 0
	end
	return n >= 5
end)
add("secret", "Well Kept", "Find a Secret hero", "lock", 0xF2F2F7, stat("rarity:Secret", 1))
add("transcendent", "Out of This World", "Find a Transcendent hero", "sigil", 0x7FE3FF, stat("rarity:Transcendent", 1))
add("level_25", "Old Hand", "Reach level 25 yourself", "badge", 0x74DB74, function(p)
	return (Level.of(p.pxp)) >= 25
end)

return Base
