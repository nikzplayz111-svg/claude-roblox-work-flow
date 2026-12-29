--!strict
-- Every tunable number that is not content lives here.
local Config = {}

Config.DATA_VERSION = 3
Config.STORE_NAME = "PixelDungeon_v1"
Config.AUTOSAVE_SECONDS = 120

-- Generated "Echo" characters per category, on top of the authored roster.
-- They are always labelled as Echoes in game. 0 turns them off; the validator
-- can be run at any size (see ServerScriptService.Tools.Validate).
Config.ECHOES_PER_CATEGORY = 10
-- Heroes per real-world job (CharacterData.Professions). 252 jobs x 40 = 10,080. At most 64.
Config.PEOPLE_PER_JOB = 40

Config.TEAM_SIZE = 5
Config.TEAM_PRESETS = 3
Config.TEAM_PRESETS_PASS = 6
-- Save profiles per player, and how many with the pass. Saves keep the number: never lower it.
Config.PROFILES = 3
Config.PROFILES_PASS = 6
-- There is no cap on heroes. This only stops a save from outgrowing its DataStore key, far
-- beyond one of everything.
Config.CHAR_SAFETY = 60000
Config.ITEM_CAPACITY = 400
Config.CAPACITY_PASS_BONUS = 300

-- Progression
Config.LEVEL_CAPS = { 20, 40, 100 } -- by evolution stage 0,1,2
Config.MAX_STARS = 5 -- awakening
Config.STAR_BONUS = 0.08
Config.EVO_BONUS = 0.12
Config.PRESTIGE_MAX = 5
Config.PRESTIGE_LEVELS = { 60, 70, 80, 90, 100 } -- the level each prestige takes
Config.PRESTIGE_BONUS = 0.25 -- main stats, for good, per prestige
Config.PRESTIGE_XP = 0.5 -- and this much faster levels
Config.MAX_SKILL_LEVEL = 15
Config.SKILL_LEVEL_BONUS = 0.05
Config.MAX_ITEM_LEVEL = 15
Config.ITEM_LEVEL_BONUS = 0.08

-- What dungeons pay goes by this gentler curve, so the later levels really take longer.
function Config.xpBase(level: number): number
	return math.floor(24 * level ^ 1.55)
end

function Config.xpForLevel(level: number): number
	-- from level 15 on every level is harder than the curve alone: a level takes about 2.8 runs at 40,
	-- 4.3 at 60, 7 at 80 and 12 at the very top
	return math.floor(24 * level ^ 1.55 * (1 + 4 * (math.max(level - 15, 0) / 85) ^ 2.5))
end

function Config.skillCost(level: number): (number, number) -- coins, essence
	local late = level >= 10 and level - 7 or 1 -- the last five are for heroes from level 60 on
	return math.floor(80 * level ^ 1.6 * late), (2 + level * 2) * late
end

function Config.itemUpgradeCost(level: number, rarityIndex: number): number
	return math.floor((40 + 25 * rarityIndex) * (level + 1) ^ 1.35)
end

-- Starting state
Config.START_COINS = 150
Config.START_GEMS = 20
Config.STARTER_CASES = { "sports", "internet", "construction" }

-- Cases
Config.PITY_LIMIT = 30 -- an Epic or better is guaranteed by this many openings
Config.VARIATION_CHANCE = 0.12
Config.MAX_OPEN_AT_ONCE = 1000

-- Dungeon
Config.GRIT_BONUS = 10 -- each loss in a row at one dungeon adds this much damage and HP there
Config.GRIT_MAX = 5
Config.REPEAT_COINS = 0.85 -- coins of a dungeon already beaten on that difficulty
Config.ROOM_HEAL = 0.22
Config.MAX_PLAYBACK_SPEED = 3 -- with the pass
Config.FREE_PLAYBACK_SPEED = 2
Config.BATTLE_LIMIT = 90
Config.SUDDEN_DEATH_AT = 45
Config.LEVEL_GAP = 0.045 -- damage change per level of difference
Config.FAR_BELOW = 14 -- further below than this, every level takes this much of what is left
Config.FAR_LOSS = 0.92

-- For Robux. An id of 0 means "not set up on Roblox": the shop hides it and the server never
-- grants it. robux is what it was set up with; the shop shows the live price from Roblox.
-- None of these may change the odds of a case.
Config.PASSES = {
	{ key = "speed", id = 2134617070, robux = 300, name = "3x Speed", desc = "Watch every fight at 3x speed.", icon = "bolt", color = 0xFFE55A },
	{ key = "coins", id = 2134938330, robux = 399, name = "Double Coins", desc = "Twice the coins from every fight.", icon = "coin", color = 0xF2BE2E },
	{ key = "xp", id = 2134533188, robux = 249, name = "Double XP", desc = "Heroes get twice the XP from fights.", icon = "star", color = 0x74DB74 },
	{ key = "profiles", id = 2134527257, robux = 99, name = "More Profiles", desc = "6 save profiles instead of 3.", icon = "team", color = 0x4FA4F7 },
	{ key = "storage", id = 2134890556, robux = 99, name = "Deep Pockets", desc = "Room for 300 more items.", icon = "bag", color = 0xC98F55 },
	{ key = "presets", id = 2134664851, robux = 79, name = "Tactician", desc = "6 saved teams instead of 3.", icon = "banner", color = 0xE0803A },
} :: { any }
-- Packs of coins or gems: { key, id, robux, give = { gems = 80 } }. Empty on purpose: the owner
-- does not want them sold for Robux, players swap one for the other in the shop. Anything in here
-- would make cases count as paid random items on Roblox.
Config.PRODUCTS = {} :: { any }

function Config.pass(key: string): any
	for _, pass in Config.PASSES do
		if pass.key == key then
			return pass
		end
	end
	return nil
end

-- Are coins and gems for sale? Then cases count as paid random items on Roblox, with rules
-- about odds, regions and trading (see ShopService).
function Config.sellsCurrency(): boolean
	for _, product in Config.PRODUCTS do
		if product.id > 0 then
			return true
		end
	end
	return false
end

return Config
