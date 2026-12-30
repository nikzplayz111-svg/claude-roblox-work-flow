--!strict
--[[
	Raids: 45 long dungeons for up to four players on the same server, from level 8 to 100. Each
	has three wings with a boss at the end of each, a rule of its own, something it pays best, and
	one prize that drops nowhere else. Everyone brings four heroes, and gets their own loot.
	Every fight is against 12 to 20 enemies.
	unlock = land that each member has cleared.
]]
local Dungeons = require(script.Parent.Dungeons)

local Raids = { MAX_PLAYERS = 4, HEROES = 4, SPEED = 1.5, PRIZE = 0.125, MIN_FOES = 12, MAX_FOES = 20 }

-- The rooms of one wing.
local LAYOUT = {
	full = { "battle", "battle", "elite", "treasure", "boss" },
	short = { "battle", "elite", "boss" },
	hoard = { "battle", "treasure", "battle", "treasure", "boss" },
	guards = { "elite", "elite", "treasure", "boss" },
	march = { "battle", "battle", "battle", "boss" },
}

-- { id, name, level, unlock, wings, layout, icon, colour, line, rule, pay, prize }
-- rule and pay read like those of the hidden dungeons, the prize is "thing.version" from Specials
local LIST: { { any } } = {
	{ "vault", "The Sunken Vault", 8, "forest", { "forest", "castle", "crypt" }, "full", "door", 0x4CC97B, "A tree, a throne and a grave, stacked on top of each other.", { all = "every 10 > self:heal 0.3" }, { coins = 1.4 }, "castle_key.captains" },
	{ "robbers", "Rats and Robbers", 12, "castle", { "rat_sewers", "castle_kitchens", "treasure_vault" }, "hoard", "coin", 0xF2BE2E, "They dug from the sewer to the kitchen. The vault is next.", { foes = "onhit 8% > enemy:drain 6" }, { coins = 1.8 }, "war_pick.gilded" },
	{ "hungry_dead", "The Hungry Dead", 16, "crypt", { "plague_pit", "bone_library", "vampire_cellar" }, "full", "skull", 0xB4BDCC, "Nobody has brought them dinner in three hundred years.", { all = "onhit 10% > self:heal 0.3" }, { xp = 1.5 }, "bone_sickle.haunted" },
	{ "bites", "Bites and Stings", 20, "desert", { "giant_beehive", "snake_pit", "sun_tomb" }, "march", "fang", 0x9BC53D, "Bees, then snakes, then a scorpion the size of a cart.", { foes = "onhit 10% > enemy:poison 0.08/4" }, { brews = 2 }, "eye_amulet.swift" },
	{ "ash", "Fortress of Ash", 26, "frozen", { "desert", "frozen", "lava" }, "full", "flame", 0xF0833A, "Too hot, too cold, then much too hot.", { all = "every 9 > rand:burn 0.08/4" }, { essence = 1.5 }, "devil_trident.burning" },
	{ "under_ice", "Under the Ice", 30, "lava", { "frozen_harbor", "ice_mine", "hall_of_mirrors" }, "short", "snowflake", 0x9FF0FF, "The lake froze over. The things in it did not.", { all = "always: spd -15, crit 10" }, { mats = 2 }, "icicle_rapier.charged" },
	{ "boilers", "The Boiler Works", 34, "cyber", { "hot_springs", "smelting_works", "robot_factory" }, "full", "gear", 0xC98F55, "Steam makes the iron, iron makes the robots, robots make more steam.", { foes = "onstart > self:shield 0.3" }, { mats = 1.8 }, "power_suit.guardian" },
	{ "last_train_home", "Last Train Home", 38, "cyber", { "server_room", "rooftop_club", "subway_line" }, "short", "lantern", 0xD1459F, "It left at midnight. It is still coming.", { all = "always: spd 20" }, { xp = 1.7 }, "hover_boots.tireless" },
	{ "storm_front", "Storm Front", 42, "sky", { "bird_roost", "cloud_prison", "lightning_works" }, "guards", "bolt", 0xFFE55A, "Hold on to your hat. Then hold on to the floor.", { all = "every 7 > rand:mag 0.3" }, { essence = 1.6 }, "thunder_gauntlet.charged" },
	{ "detention", "Detention", 46, "shadow", { "old_prison", "house_no_doors", "night_school" }, "full", "book", 0x8E99B0, "You talked in class. The door locked behind you.", { all = "every 12 > rand*2:silence 1" }, { books = 1, xp = 1.4 }, "black_candle.ghostly" },
	{ "night", "The Long Night", 50, "shadow", { "cyber", "shadow", "cosmic" }, "full", "moon", 0xB36BF2, "The lights go out one wing at a time.", { all = "late: dmg 35" }, { shift = 0.4 }, "moon_scythe.vampiric" },
	{ "strings", "Strings Attached", 55, "cosmic", { "hall_of_mirrors", "bottomless_well", "puppet_theater" }, "guards", "doll", 0xE0506A, "Every one of them used to be an audience.", { foes = "onlow > self:summon puppet 1" }, { coins = 1.9 }, "marionette.possessed" },
	{ "lost_in_space", "Lost in Space", 60, "cosmic", { "space_station", "moon_quarry", "alien_zoo" }, "full", "spacehelm", 0x7FE3FF, "The map is upside down. So is the crew.", { all = "always: eva 10" }, { mats = 1.9 }, "asteroid_shell.magnetic" },
	-- the lands past level 60
	{ "low_tide", "Low Tide", 61, "sunken", { "flooded_mill", "coral_garden", "flooded_museum" }, "hoard", "shell", 0x3FD0C9, "The water went out. Everything it was hiding stayed.", { all = "always: def 25, res 25" }, { mats = 2 }, "harpoon.frozen" },
	{ "dead_in_water", "Dead in the Water", 62, "sunken", { "submarine_wreck", "sunken", "the_trench" }, "full", "trident", 0x2F6FC4, "No engine, no lights, and something is knocking on the hull.", { all = "early: dmg 25" }, { xp = 1.8 }, "falcon_feather.hunters" },
	{ "overtime", "Overtime", 64, "clockwork", { "robot_factory", "gear_pit", "steam_laundry" }, "march", "gear", 0xF0B45A, "The whistle blew an hour ago. Nobody stopped.", { all = "every 8 > self:energy 8" }, { coins = 1.9 }, "chainsaw.furious" },
	{ "stop_the_clock", "Stop the Clock", 65, "clockwork", { "bell_tower", "gear_pit", "clock_face" }, "short", "hourglass", 0xF2BE2E, "Up the tower, through the gears, out on the minute hand.", { all = "always: spd 25" }, { xp = 1.9 }, "time_scepter.golden" },
	{ "wind_it_up", "Wind It Up", 66, "clockwork", { "steam_laundry", "clockwork", "winding_room" }, "full", "key", 0xE8B923, "One more turn. It can take one more turn.", { all = "every 6 > self:satk 4/30,ssp 4/30" }, { shift = 0.4 }, "stun_baton.explosive" },
	{ "pillow_fight", "Pillow Fight", 67, "toybox", { "toybox", "marble_run", "cardboard_fort" }, "march", "pillow", 0xFF9EC4, "It started as a game. Then the fort got a drawbridge.", { all = "onhit 12% > enemy:knock 2" }, { coins = 2 }, "bear_coat.proud" },
	{ "missing_pieces", "Missing Pieces", 69, "toybox", { "puppet_theater", "marble_run", "puzzle_room" }, "hoard", "question", 0x4FA4F7, "Nine hundred and ninety-nine pieces, and one that hides.", { all = "oncast > self:energy 8" }, { books = 1, essence = 1.6 }, "crystal_ball.mirrored" },
	{ "past_bedtime", "Past Bedtime", 70, "toybox", { "night_school", "house_no_doors", "under_the_bed" }, "guards", "lantern", 0x7A5BD1, "Do not let your feet hang over the edge.", { all = "early: eva 18" }, { shift = 0.5 }, "phantom_boots.ghostly" },
	{ "opening_night", "Opening Night", 71, "circus", { "ticket_booth", "trapeze_tent", "lion_house" }, "full", "banner", 0xE0506A, "Tickets are free. Getting out costs extra.", { foes = "lowhp: dmg 20, spd 15" }, { coins = 2 }, "barbed_whip.champions" },
	{ "last_show", "The Last Show", 72, "circus", { "ghost_ride", "trapeze_tent", "circus" }, "guards", "mask", 0xD8344E, "He has been taking the same bow for a hundred years.", { all = "onult > self:heal 1" }, { essence = 2 }, "executioner_hood.possessed" },
	{ "sugar_rush", "Sugar Rush", 74, "sweets", { "cookie_factory", "sweets", "chocolate_mine" }, "march", "heart", 0xFF6FAE, "Everything in here is fast, sticky and angry.", { all = "early: spd 40" }, { xp = 2 }, "ice_skates.swift" },
	{ "cold_dessert", "Cold Dessert", 75, "sweets", { "frozen", "chocolate_mine", "ice_cream_cave" }, "hoard", "icecream", 0x9FF0FF, "Eat it slowly. It is eating you slowly.", { all = "onhit 10% > enemy:slow 25/3" }, { brews = 3 }, "winter_harp.soothing" },
	{ "root_canal", "Root Canal", 76, "sweets", { "ice_mine", "cookie_factory", "tooth_cave" }, "full", "fang", 0xF2F2F7, "This will hurt a little. That was a lie.", { all = "always: heal -30, dmg 10" }, { shift = 0.5 }, "war_pick.volcanic" },
	{ "stampede", "Stampede", 77, "dino", { "wolf_den", "egg_fields", "tar_pits" }, "march", "horn", 0xC98246, "The ground shakes. Then it does not stop.", { foes = "perally: dmg 1.5" }, { xp = 2.1 }, "jousting_helm.champions" },
	{ "old_bones", "Old Bones", 79, "dino", { "bone_library", "tar_pits", "fossil_dig" }, "hoard", "ribs", 0xF5E3BC, "Please do not touch the exhibits. They touch back.", { foes = "onlow > self:guard 30/5" }, { books = 2 }, "ribcage_armor.undying" },
	{ "last_day", "The Last Day", 80, "dino", { "dragon_nursery", "dino", "meteor_crater" }, "full", "star", 0xF0833A, "Everybody in the valley is looking up.", { all = "every 9 > rand*2:mag 0.4" }, { essence = 2.2 }, "comet_katana.meteor" },
	{ "x_marks", "X Marks the Spot", 81, "pirates", { "buried_ship", "singing_rocks", "treasure_island" }, "hoard", "map", 0xF2BE2E, "Four people have this map. Three of them are skeletons.", { foes = "always: taken -8" }, { coins = 2.3 }, "bottomless_purse.golden" },
	{ "big_squid", "The Big Squid", 82, "pirates", { "ghost_ship_deck", "the_trench", "kraken_nest" }, "short", "harpoon", 0x3F7CA8, "First it took the crew. Then it took the anchor.", { all = "every 8 > rand:slow 25/4" }, { shift = 0.6 }, "harpoon.fortress" },
	{ "pest_control", "Pest Control", 84, "giant", { "giant_beehive", "greenhouse", "giants_shoe" }, "march", "flask", 0x9BC53D, "The giant asked nicely. The bugs did not.", { all = "every 9 > rand:poison 0.05/4" }, { mats = 2.3 }, "fire_flask.venomous" },
	{ "dirty_dishes", "Dirty Dishes", 85, "giant", { "castle_kitchens", "giant", "kitchen_sink" }, "full", "bowl", 0x8FD3F4, "A week of plates, each as wide as a lake.", { all = "always: spd 15, eva 6" }, { brews = 3 }, "iceberg_plate.frozen" },
	{ "bird_and_cat", "Bird Against Cat", 86, "giant", { "bird_roost", "giants_shoe", "bird_bath" }, "guards", "feather", 0xF0B45A, "They have been at war for years. You are standing in the middle.", { foes = "always: eva 6" }, { xp = 2.2 }, "eagle_mask.skyborn" },
	{ "burning_rubber", "Burning Rubber", 87, "scrap", { "smelting_works", "scrap", "tire_fire" }, "short", "flame", 0xF2702B, "It has been on fire since before you were born.", { all = "onhit 12% > enemy:burn 0.1/4" }, { mats = 2.4 }, "coal_walkers.dragonfire" },
	{ "spare_parts", "Spare Parts", 89, "scrap", { "robot_factory", "magnet_field", "robot_graveyard" }, "full", "battery", 0x9AE66E, "They are building something. They are short one hero.", { foes = "onlow > self:heal 1.5" }, { books = 2 }, "laser_rifle.magnetic" },
	{ "meltdown", "Meltdown", 90, "scrap", { "lightning_works", "magnet_field", "old_reactor" }, "guards", "bolt", 0xC6F24A, "The alarm stopped. That is worse.", { all = "every 6 > self:energy 8,selfhurt 2" }, { shift = 0.7 }, "backup_battery.volcanic" },
	{ "nest_robbers", "Nest Robbers", 91, "peaks", { "dragon_nursery", "frozen_pass", "ash_nest" }, "full", "egg", 0xE0563A, "Take one egg. Walk. Do not run.", { foes = "onallydeath > self:satk 4/8,ssp 4/8" }, { xp = 2.3 }, "dragon_egg.dragonfire" },
	{ "dragon_job", "The Dragon Bank Job", 92, "peaks", { "peaks", "dragon_graves", "dragon_bank" }, "hoard", "coin", 0xF2BE2E, "In through the graves, out through the front door.", { foes = "always: taken -10" }, { coins = 2.6 }, "dragonscale_coat.unbreakable" },
	{ "bad_harvest", "Bad Harvest", 94, "oldgods", { "greenhouse", "oldgods", "harvest_altar" }, "march", "sickle", 0xE8B923, "He asked for one tenth. Now he wants the farmers.", { all = "every 6 > self:heal 0.4" }, { mats = 2.6 }, "khopesh.holy" },
	{ "high_water", "High Water", 95, "oldgods", { "kraken_nest", "harvest_altar", "tide_altar" }, "short", "bottle", 0x4FA4F7, "The sea has come up the stairs to complain.", { all = "every 10 > rand:knock 3,slow 20/4" }, { essence = 2.4 }, "temple_bell.skyborn" },
	{ "war_of_gods", "War of the Gods", 96, "oldgods", { "tide_altar", "empty_altar", "war_altar" }, "guards", "sword", 0xF2F2F7, "Two sides, both wrong, and you have been drafted.", { all = "always: dmg 25" }, { shift = 0.8 }, "lightning_javelin.immortal" },
	{ "ever_lost", "Everything Ever Lost", 97, "bottom", { "submarine_wreck", "trap_hall", "lost_things" }, "hoard", "sock", 0xB8A6E8, "Your other sock is in here. So is what took it.", { all = "always: eva 8, crit 10" }, { coins = 2.7 }, "bottled_black_hole.meteor" },
	{ "payday", "Monster Payday", 99, "bottom", { "trap_hall", "lost_things", "break_room" }, "march", "bag", 0x74DB74, "They work nights, they work weekends, and they want a word.", { foes = "lowhp: taken -20" }, { xp = 2.5 }, "sun_disc.immortal" },
	{ "way_out", "The Way Out", 100, "bottom", { "break_room", "bottom", "last_room" }, "full", "door", 0xFF5C72, "One door left. Somebody is leaning on it from the other side.", { all = "late: dmg 50" }, { shift = 1, marks = 2 }, "shadow_claws.godslayer" },
}

Raids.list, Raids.byId = {} :: { any }, {} :: { [string]: any }

local function lay(raid: any): any
	raid.rooms, raid.places, raid.at = {}, {}, {}
	for w, wing in raid.wings do
		for k, kind in (LAYOUT :: any)[raid.layout] do
			table.insert(raid.rooms, kind)
			table.insert(raid.places, wing)
			table.insert(raid.at, { wing = w, room = k })
		end
	end
	raid.land = Dungeons.get(raid.unlock)
	return raid
end
for i, r in LIST do
	local raid = lay({ i = i, id = r[1], name = r[2], level = r[3], unlock = r[4], wings = r[5], layout = r[6], icon = r[7], color = r[8], desc = r[9], rule = r[10], pay = r[11], prize = "special." .. r[12] })
	Raids.list[i], Raids.byId[raid.id] = raid, raid
end

function Raids.isUnlocked(cleared: { [string]: number }, id: string): boolean
	local raid = Raids.byId[id]
	return raid ~= nil and (cleared[raid.unlock] or 0) >= 1
end

-- Gems for the first win, and for each one after that.
function Raids.gems(raid: any, first: boolean): number
	return first and 34 + 2 * raid.i or 5 + math.floor(raid.i / 4)
end

-- One room in the shape of a dungeon, so loot and enemies use the same rules. The gear is always
-- as good as the raid is deep, also when a wing goes back to an early place.
function Raids.room(raid: any, index: number): (any, any)
	local theme = Dungeons.get(raid.places[index])
	local land = theme.i > raid.land.i and Dungeons.list[theme.i] or raid.land
	local dungeon = setmetatable({ level = raid.level + (raid.at[index].wing - 1) * (raid.level < 60 and 2 or 1), coins = land.coins, i = land.i, land = land.id, rule = raid.rule or false, pay = raid.pay }, { __index = theme })
	return dungeon, { i = 2, levels = 0, reward = 1.8, coins = raid.rate or 1, rarityShift = 0.3 + 0.55 * (raid.i - 1) / (#Raids.list - 1), rooms = raid.rooms }
end

--[[ Coins of a whole raid, `raid.coins`. Twice what the rooms alone would pay, and never less than
	any raid before it: the ones that pay coins best jump ahead, the next ones keep up. ]]
Raids.COINS = 2
Raids.COIN_STEP = 1.04
local function price(raid: any, least: number)
	local bare = 0
	for index, kind in raid.rooms do
		local d, difficulty = Raids.room(raid, index)
		bare += d.coins * difficulty.reward * Dungeons.SHARE[kind] * (raid.pay.coins or 1)
	end
	raid.coins = math.max(bare * Raids.COINS, least)
	raid.rate = raid.coins / bare
end
for i, raid in Raids.list do
	price(raid, i > 1 and Raids.list[i - 1].coins * Raids.COIN_STEP or 0)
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
	local i, land = 1, "forest"
	for k, raid in Raids.list do
		if raid.level <= level then
			i, land = k, raid.unlock
		end
	end
	local raid = lay({ id = "guild", name = "Guild Raid", unlock = land, level = level, i = i, wings = wings, layout = "full", icon = "banner", color = 0x4FA4F7, desc = "Your guild against three places at once.", pay = {} })
	price(raid, 0)
	raid.unlock = "forest" -- anyone in the guild may come
	return raid
end
Raids.byId.guild = Raids.guild(0, 1)

-- How many enemies wait in a room: 12 in the first, 20 at the end of a full group.
function Raids.foes(raid: any, index: number, teams: number): number
	local at = raid.at[index]
	return math.clamp(Raids.MIN_FOES + (at.wing - 1) * 2 + math.floor(at.room / 2) + teams - 2, Raids.MIN_FOES, Raids.MAX_FOES)
end

-- How tough one enemy of the crowd is and how hard it hits, and how strong a boss is, by number of
-- players (1 = with hired help). Skills reach many of them at once, so they need a lot of HP, and
-- there are 12 to 20 of them, so each hits softly. Measured with simulated teams of that level:
-- they win about four of five raids before any blessings.
Raids.POWER = { { 1.8, 0.45, 1.9 }, { 3, 0.43, 2.7 }, { 5, 0.43, 4.5 }, { 7.5, 0.43, 6.5 } }
function Raids.strength(raid: any, players: number): { tough: number, hit: number, boss: number }
	local early = math.clamp(0.68 + raid.level / 190, 0.72, 1) -- the first ones are gentler
	local power = Raids.POWER[players]
	return { tough = power[1] * early, hit = power[2], boss = power[3] * early }
end

return Raids
