--!strict
-- Every tunable number that is not content lives here.
local Config = {}

Config.DATA_VERSION = 2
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
-- There is no cap on heroes. This only stops a save from outgrowing its DataStore key, far
-- beyond one of everything.
Config.CHAR_SAFETY = 60000
Config.ITEM_CAPACITY = 400
Config.CAPACITY_PASS_BONUS = 300

-- Progression
Config.LEVEL_CAPS = { 20, 40, 60 } -- by evolution stage 0,1,2
Config.MAX_STARS = 5 -- awakening
Config.STAR_BONUS = 0.08
Config.EVO_BONUS = 0.12
Config.PRESTIGE_MAX = 5
Config.PRESTIGE_BONUS = 0.25 -- main stats, for good, per prestige
Config.PRESTIGE_XP = 0.5 -- and this much faster levels
Config.MAX_SKILL_LEVEL = 10
Config.SKILL_LEVEL_BONUS = 0.05
Config.MAX_ITEM_LEVEL = 15
Config.ITEM_LEVEL_BONUS = 0.08

function Config.xpForLevel(level: number): number
	return math.floor(24 * level ^ 1.55)
end

function Config.skillCost(level: number): (number, number) -- coins, essence
	return math.floor(80 * level ^ 1.6), 2 + level * 2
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
Config.ROOM_HEAL = 0.22
Config.MAX_PLAYBACK_SPEED = 3
Config.BATTLE_LIMIT = 90
Config.SUDDEN_DEATH_AT = 45
Config.LEVEL_GAP = 0.045 -- damage change per level of difference

-- Optional game passes. An id of 0 means "not set up": the shop hides it and
-- the server never grants it. Create passes on the Creator Dashboard, then paste ids.
Config.PASSES = {
	{ key = "storage", id = 0, name = "Deep Pockets", desc = "+300 item storage." },
	{ key = "presets", id = 0, name = "Tactician", desc = "6 team presets instead of 3." },
	{ key = "frame", id = 0, name = "Gilded Frame", desc = "A golden cosmetic frame around your profile and team." },
}

return Config
