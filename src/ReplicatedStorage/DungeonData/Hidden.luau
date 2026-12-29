--!strict
--[[
	The hidden dungeons. 28 of them are open: one or two behind each land, see `open` at the end. With the 22 lands
	that makes 50 dungeons. The others are closed: nobody can enter them any more, but raids still use them as rooms, and
	saves of players who cleared them stay good. Never delete one. Those of the lands past level 60 are in DeepLands.
	The first opens when the land is cleared, each next one when the one before it is. They drop what their land drops, but every
	one has its own boss, rule, order of rooms and thing it is best for.
		rule   { all = hooks for everybody, team = hooks for the player's heroes, foes = hooks for enemies }
		pay    what it is best for. coins, xp, mats, essence, tokens, marks multiply; slot = every piece of
		       gear is of that type; shift = rarer gear; brews and books = extra finds per boss or treasure
		rooms  instead of the rooms of the difficulty
		up     levels above its land
		tough  makes its enemies stronger or weaker. Measured with teams that had just cleared the land:
		       they win about 85, 65, 45 and 20 of 100 tries at its first, second, third and fourth place
	The deep ones are the hardest, and their gear is always of one type.
]]
local NEST = { "battle", "battle", "treasure", "battle", "battle", "boss" }
local ELITES = { "elite", "elite", "treasure", "elite", "boss" }
local VAULT = { "battle", "treasure", "elite", "treasure", "treasure", "boss" }
local SHORT = { "elite", "battle", "boss" }
local LONG = { "battle", "battle", "treasure", "elite", "battle", "treasure", "elite", "boss" }

local Hidden = {}

Hidden.list = {
	forest = {
		{ id = "mushroom_cellar", tough = 1.15, name = "Mushroom Cellar", up = 1, boss = "big_cap", elite = "bark_brute", foes = { "cap_walker", "capspitter", "mossling", "grove_shaman" }, scenery = "mushrooms", weather = "dust",
			desc = "Do not eat anything. Do not breathe much either.", palette = { 0x1A1420, 0x33233A, 0x5B3A52, 0x4A3B33, 0xE86A5A }, rule = { all = "every 8 > rand:poison 0.08/4" }, pay = { brews = 2 } },
		{ id = "wolf_den", tough = 1.2, name = "Wolf Den", up = 2, boss = "greyback", elite = "old_bear", foes = { "grey_wolf", "thorn_wolf", "grey_wolf", "thorn_wolf" }, rooms = NEST, scenery = "spikes", weather = "leaves",
			desc = "You are the only thing here without a pack.", palette = { 0x141B26, 0x232F3E, 0x3D4B57, 0x4A5248, 0xB4BDCC }, rule = { foes = "perally: dmg 3" }, pay = { xp = 1.7 } },
		{ id = "flooded_mill", tough = 1.2, name = "Flooded Mill", up = 3, boss = "pond_eel", elite = "bark_brute", foes = { "mill_frog", "capspitter", "mill_frog", "grove_shaman" }, scenery = "barrels", weather = "rain",
			desc = "The wheel still turns. Nobody asked it to.", palette = { 0x13262E, 0x1E3D47, 0x2F6069, 0x2C4F55, 0x8FE3B8 }, rule = { all = "always: spd -15" }, pay = { mats = 2 } },
		{ id = "giant_beehive", tough = 1.3, name = "Giant Beehive", up = 5, deep = true, boss = "queen_bee", elite = "old_bear", foes = { "guard_bee", "guard_bee", "guard_bee", "capspitter" }, scenery = "hives", weather = "dust",
			desc = "Everything is sticky and everyone is busy.", palette = { 0x3A2208, 0x6B4210, 0xB5782A, 0xD99A3B, 0xF7D94C }, rule = { foes = "onallydeath > self:satk 5/8" }, pay = { slot = "Charm", shift = 0.4 } },
	},
	castle = {
		{ id = "rat_sewers", tough = 1.15, name = "Rat Sewers", up = 1, boss = "rat_king", elite = "portcullis", foes = { "sewer_rat", "sewer_rat", "sewer_rat", "rust_knight" }, rooms = NEST, scenery = "pipes", weather = "fog",
			desc = "It smells like the castle's secrets.", palette = { 0x121A14, 0x1F2E22, 0x37503A, 0x2F3B2C, 0x8FD14F }, rule = { foes = "always: eva 6" }, pay = { coins = 1.6 } },
		{ id = "castle_kitchens", tough = 1.2, name = "Castle Kitchens", up = 2, boss = "head_cook", elite = "castle_armor", foes = { "angry_cook", "sewer_rat", "angry_cook", "court_hexer" }, scenery = "shelves", weather = "embers",
			desc = "Dinner was called off. The ovens were not.", palette = { 0x2B1512, 0x4A241A, 0x7A4A32, 0x8A6A4A, 0xF0833A }, rule = { all = "onhit 10% > enemy:burn 0.1/3" }, pay = { brews = 2 } },
		{ id = "treasure_vault", tough = 1.25, name = "Treasure Vault", up = 3, boss = "vault_door", elite = "castle_armor", foes = { "coin_chest", "rust_knight", "coin_chest", "stone_gargoyle" }, rooms = VAULT, scenery = "barrels", weather = "dust",
			desc = "Some of the chests are locked. Some of them bite.", palette = { 0x1F1A10, 0x3B3018, 0x6B5524, 0x5A4A2A, 0xF2BE2E }, rule = { foes = "always: taken -10" }, pay = { coins = 1.7, xp = 0.8 } },
		{ id = "old_prison", tough = 1.3, name = "Old Prison", up = 5, deep = true, boss = "jailer", elite = "castle_armor", foes = { "escaped_prisoner", "crossbow_guard", "escaped_prisoner", "court_hexer" }, scenery = "cages", weather = "dust",
			desc = "Everyone here is innocent. Just ask them.", palette = { 0x15151C, 0x25252F, 0x40404E, 0x3B3B45, 0xB4BDCC }, rule = { all = "always: eva -30" }, pay = { slot = "Armor", shift = 0.4 } },
	},
	crypt = {
		{ id = "candle_chapel", tough = 1.15, name = "Candle Chapel", up = 1, boss = "father_wick", elite = "tomb_warden", foes = { "wax_man", "candle_monk", "wax_man", "weeping_shade" }, scenery = "candles", weather = "embers",
			desc = "Four hundred candles. Nobody ever lights them.", palette = { 0x1E1410, 0x3A2618, 0x6A4526, 0x4A382A, 0xF2BE2E }, rule = { all = "always: heal 50" }, pay = { xp = 1.7 } },
		{ id = "bone_library", tough = 1.2, name = "Bone Library", up = 2, boss = "the_librarian", elite = "coffin", foes = { "bone_reader", "bone_soldier", "bone_reader", "weeping_shade" }, scenery = "shelves", weather = "dust",
			desc = "Every book is about somebody who came in here.", palette = { 0x161522, 0x292640, 0x4A4060, 0x4B4038, 0xC9A66B }, rule = { all = "oncast > self:energy 8" }, pay = { books = 1, essence = 1.4 } },
		{ id = "plague_pit", tough = 1.2, name = "Plague Pit", up = 3, boss = "doctor_beak", elite = "tomb_warden", foes = { "plague_rat", "crypt_spider", "plague_rat", "bone_soldier" }, scenery = "graves", weather = "fog",
			desc = "The doctor is in. That is the problem.", palette = { 0x141B0E, 0x26331A, 0x44552A, 0x3A4228, 0xA5DB4B }, rule = { all = "every 7 > self:selfhurt 3" }, pay = { mats = 2 } },
		{ id = "vampire_cellar", tough = 1.25, name = "Vampire's Cellar", up = 5, deep = true, boss = "count_morrow", elite = "coffin", foes = { "cellar_bat", "cellar_bat", "weeping_shade", "bone_soldier" }, scenery = "barrels", weather = "fog",
			desc = "The labels say red. None of them say wine.", palette = { 0x1A0A12, 0x33121F, 0x5C1F33, 0x3A2028, 0xE0506A }, rule = { all = "onhit 15% > self:heal 0.4" }, pay = { slot = "Weapon", shift = 0.4 } },
	},
	desert = {
		{ id = "snake_pit", tough = 0.7, name = "Snake Pit", up = 1, boss = "mother_cobra", elite = "obelisk", foes = { "young_cobra", "sand_viper", "young_cobra", "sand_viper" }, rooms = NEST, scenery = "ruins", weather = "dust",
			desc = "It is not a rope. None of them are ropes.", palette = { 0x3A2A14, 0x5E4420, 0x8F6A33, 0x7A5A2E, 0xA5DB4B }, rule = { foes = "onhit 10% > enemy:poison 0.07/4" }, pay = { brews = 2 } },
		{ id = "bandit_camp", tough = 0.8, name = "Bandit Camp", up = 2, boss = "red_salma", elite = "sand_worm", foes = { "camp_bandit", "dune_raider", "camp_bandit", "sun_priest" }, scenery = "houses", weather = "embers",
			desc = "They were just about to come and visit you.", palette = { 0x2A1A33, 0x5A2F4A, 0xA0563F, 0xB07A48, 0xF0833A }, rule = { foes = "onhit 12% > enemy:drain 8" }, pay = { coins = 1.8 } },
		{ id = "buried_ship", tough = 1.1, name = "Buried Ship", up = 3, boss = "captain_barnacle", elite = "sand_worm", foes = { "sand_crab", "dune_raider", "sand_crab", "scarab_guard" }, scenery = "barrels", weather = "dust",
			desc = "The sea left. The crew is still waiting for it.", palette = { 0x8F6238, 0xB07F4A, 0xC99A5E, 0xD9B377, 0x3F6FE0 }, rule = { all = "every 10 > rand:blind 18/3" }, pay = { mats = 2 } },
		{ id = "sun_tomb", tough = 1, name = "Sun Tomb", up = 5, deep = true, boss = "sun_scorpion", elite = "obelisk", foes = { "tomb_scorpion", "sun_priest", "tomb_scorpion", "scarab_guard" }, scenery = "pillars", weather = "embers",
			desc = "Buried with everything he owned, and everyone he knew.", palette = { 0x3B2208, 0x6B430F, 0xA8741F, 0xC79A3F, 0xF7D94C }, rule = { all = "every 6 > rand:mag 0.35" }, pay = { slot = "Helmet", shift = 0.4 } },
	},
	frozen = {
		{ id = "frozen_harbor", tough = 1.05, name = "Frozen Harbor", up = 1, boss = "frozen_octopus", elite = "snow_crab", foes = { "dock_penguin", "ice_imp", "dock_penguin", "snow_witch" }, scenery = "houses", weather = "snow",
			desc = "All ships are late. About nine hundred years late.", palette = { 0x1B2E4F, 0x2C4C78, 0x5C86AD, 0xBFD9EA, 0xF2A73B }, rule = { all = "always: spd -12" }, pay = { mats = 2 } },
		{ id = "ice_mine", tough = 0.85, name = "Ice Mine", up = 2, boss = "foreman_frost", elite = "yeti", foes = { "ice_miner", "glacier_knight", "ice_miner", "ice_imp" }, scenery = "crystals", weather = "dust",
			desc = "They dig for ice. In the ice. It pays badly.", palette = { 0x0F1D33, 0x1B3557, 0x35618F, 0x4F6F94, 0x4FD6E0 }, rule = { all = "always: crit 12" }, pay = { essence = 2 } },
		{ id = "bear_cave", tough = 0.95, name = "Bear Cave", up = 3, boss = "mother_bear", elite = "yeti", foes = { "bear_cub", "bear_cub", "frost_wolf", "bear_cub" }, rooms = ELITES, scenery = "spikes", weather = "snow",
			desc = "It is winter. They should be asleep. You woke them.", palette = { 0x1C1A24, 0x322E3C, 0x55505F, 0x6B6266, 0xCFA06B }, rule = { foes = "lowhp: dmg 25" }, pay = { xp = 1.8 } },
		{ id = "hall_of_mirrors", tough = 0.95, name = "Hall of Mirrors", up = 5, deep = true, boss = "your_reflection", elite = "snow_crab", foes = { "mirror_ghost", "snow_witch", "mirror_ghost", "glacier_knight" }, scenery = "pillars", weather = "stars",
			desc = "One of these is really you.", palette = { 0x1E2A44, 0x3A4F78, 0x8FB4D9, 0x9FB8D0, 0xFFFFFF }, rule = { all = "onstart > self:summon clone 1" }, pay = { slot = "Boots", shift = 0.4 } },
	},
	lava = {
		{ id = "coal_mine", tough = 1, name = "Coal Mine", up = 1, boss = "cave_in", elite = "magma_golem", foes = { "coal_miner", "ash_bat", "coal_miner", "forge_tender" }, scenery = "cages", weather = "dust",
			desc = "The lamps went out first. Then the miners.", palette = { 0x0C0A0E, 0x1C181C, 0x342C2C, 0x28221F, 0xF2A73B }, rule = { all = "always: acc -15" }, pay = { mats = 2 } },
		{ id = "smelting_works", tough = 0.85, name = "Smelting Works", up = 2, boss = "the_crucible", elite = "lava_worm", foes = { "smelter", "forge_tender", "smelter", "lava_mage" }, scenery = "pipes", weather = "embers",
			desc = "Three shifts a day, and nobody goes home.", palette = { 0x1F0F0C, 0x40201A, 0x7A3A24, 0x4F332A, 0xF7D94C }, rule = { all = "always: def -25, res -25" }, pay = { essence = 2 } },
		{ id = "hot_springs", tough = 0.9, name = "Hot Springs", up = 4, boss = "old_boiler", elite = "lava_worm", foes = { "bath_crab", "ember_slime", "bath_crab", "lava_mage" }, scenery = "mushrooms", weather = "fog",
			desc = "Please shower before the fight.", palette = { 0x2B3B40, 0x4A6A70, 0x7FA5A5, 0x5F8F95, 0xF28CB8 }, rule = { all = "every 5 > self:heal 0.4" }, pay = { xp = 1.8 } },
		{ id = "dragon_nursery", tough = 0.95, name = "Dragon Nursery", up = 5, deep = true, boss = "nest_mother", elite = "magma_golem", foes = { "dragon_chick", "dragon_chick", "ash_bat", "dragon_chick" }, scenery = "hives", weather = "embers",
			desc = "Very cute. Very many. Very on fire.", palette = { 0x24120E, 0x47221A, 0x7D3E22, 0x8A5530, 0xA5DB4B }, rule = { foes = "onallydeath > self:satk 7/8,ssp 7/8" }, pay = { slot = "Weapon", shift = 0.5 } },
	},
	cyber = {
		{ id = "subway_line", tough = 0.7, name = "Subway Line 9", up = 1, boss = "last_train", elite = "security_gate", foes = { "track_rat", "street_ronin", "track_rat", "patrol_drone" }, scenery = "pipes", weather = "dust",
			desc = "The next train is not going to stop.", palette = { 0x10131C, 0x1E2433, 0x3B4560, 0x2F3444, 0xF7D94C }, rule = { all = "every 11 > rand:dmg 0.35,knock 3" }, pay = { coins = 1.8 } },
		{ id = "server_room", tough = 1, name = "Server Room", up = 2, boss = "the_backup", elite = "mech_walker", foes = { "loose_cable", "netrunner", "loose_cable", "patrol_drone" }, scenery = "shelves", weather = "stars",
			desc = "Have you tried turning it off?", palette = { 0x07131C, 0x0F2A38, 0x1C4F5C, 0x1B2E38, 0x74DB74 }, rule = { all = "always: regen 45" }, pay = { xp = 1.8 } },
		{ id = "robot_factory", tough = 0.7, name = "Robot Factory", up = 4, boss = "assembly_line", elite = "security_gate", foes = { "half_robot", "riot_bot", "half_robot", "half_robot" }, rooms = NEST, scenery = "pipes", weather = "embers",
			desc = "Made by robots, for robots, out of visitors.", palette = { 0x1C1610, 0x3B2C1C, 0x6B5030, 0x4A4038, 0xF2A73B }, rule = { foes = "onstart > self:shield 0.4" }, pay = { mats = 2 } },
		{ id = "rooftop_club", tough = 0.8, name = "Rooftop Club", up = 5, deep = true, boss = "dj_overload", elite = "mech_walker", foes = { "club_guest", "street_ronin", "club_guest", "netrunner" }, scenery = "towers", weather = "stars",
			desc = "You are not on the list.", palette = { 0x1A0833, 0x3A1266, 0x7A1F99, 0x331A4D, 0x4FD6E0 }, rule = { all = "always: spd 25" }, pay = { slot = "Charm", shift = 0.5 } },
	},
	sky = {
		{ id = "bird_roost", tough = 0.7, name = "Bird Roost", up = 1, boss = "great_owl", elite = "storm_ram", foes = { "young_owl", "cloud_keeper", "gale_harpy", "young_owl" }, rooms = NEST, scenery = "trees", weather = "clouds",
			desc = "Watch your head. And your hat.", palette = { 0x3F5F9F, 0x6F95CF, 0x9FBFA8, 0xB59A6B, 0xF5E3BC }, rule = { foes = "always: eva 5" }, pay = { mats = 2 } },
		{ id = "bell_tower", tough = 1, name = "Bell Tower", up = 2, boss = "cracked_bell", elite = "thunder_statue", foes = { "bell_ringer", "temple_monk", "bell_ringer", "cloud_keeper" }, scenery = "pillars", weather = "clouds",
			desc = "It rings every hour. Nobody knows which hour.", palette = { 0x7A4A5A, 0xB5786B, 0xE0B080, 0xC9A07A, 0xF2BE2E }, rule = { all = "every 12 > rand:stun 0.7" }, pay = { essence = 2 } },
		{ id = "cloud_prison", tough = 0.95, name = "Cloud Prison", up = 4, boss = "warden_thunderhead", elite = "thunder_statue", foes = { "cloud_guard", "storm_caller", "cloud_guard", "gale_harpy" }, rooms = ELITES, scenery = "cages", weather = "rain",
			desc = "There are no walls. Look down and you will see why.", palette = { 0x2A3650, 0x46587C, 0x7F95B5, 0x8FA0B5, 0xF7D94C }, rule = { team = "always: spd -10, dmg 10" }, pay = { coins = 1.9 } },
		{ id = "lightning_works", tough = 0.8, name = "Lightning Works", up = 5, deep = true, boss = "the_generator", elite = "storm_ram", foes = { "spark_bug", "storm_caller", "spark_bug", "temple_monk" }, scenery = "pipes", weather = "rain",
			desc = "All the lightning in the world is made here, by hand.", palette = { 0x161B3A, 0x293370, 0x4A5BB0, 0x3F4670, 0xFFE55A }, rule = { all = "oncrit cd2 > rand:mag 0.5" }, pay = { slot = "Boots", shift = 0.5 } },
	},
	shadow = {
		{ id = "house_no_doors", tough = 0.8, name = "House With No Doors", up = 1, boss = "the_caretaker", elite = "grandfather_clock", foes = { "coat_rack", "gloom_eye", "coat_rack", "mimic" }, scenery = "houses", weather = "fog",
			desc = "You do not remember coming in.", palette = { 0x100C14, 0x201828, 0x3B2E45, 0x33262A, 0xF2A73B }, rule = { all = "early: eva 15" }, pay = { xp = 1.9 } },
		{ id = "night_school", tough = 0.7, name = "Night School", up = 2, boss = "headmistress_grey", elite = "dread_knight", foes = { "late_student", "void_acolyte", "late_student", "nightmare" }, scenery = "shelves", weather = "dust",
			desc = "The bell went years ago. They are still inside.", palette = { 0x0E0F1E, 0x1D2040, 0x353A6B, 0x3B3548, 0xA878F0 }, rule = { all = "every 9 > self:energy 12" }, pay = { books = 2, essence = 1.6 } },
		{ id = "puppet_theater", tough = 0.7, name = "Puppet Theater", up = 4, boss = "the_puppeteer", elite = "grandfather_clock", foes = { "wooden_puppet", "mimic", "wooden_puppet", "void_acolyte" }, scenery = "pillars", weather = "stars",
			desc = "Please stay in your seat. Please.", palette = { 0x24080F, 0x4A1020, 0x851C33, 0x4F2A20, 0xF2BE2E }, rule = { foes = "onlow > self:summon puppet 1" }, pay = { coins = 2 } },
		{ id = "bottomless_well", tough = 0.7, name = "Bottomless Well", up = 5, deep = true, boss = "well_thing", elite = "dread_knight", foes = { "well_hand", "nightmare", "well_hand", "void_acolyte" }, rooms = LONG, scenery = "spikes", weather = "rain",
			desc = "You dropped a coin. Something said thank you.", palette = { 0x05080F, 0x0C1624, 0x18293F, 0x15212E, 0x7A48C9 }, rule = { all = "late: dmg 40" }, pay = { slot = "Helmet", shift = 0.6 } },
	},
	cosmic = {
		{ id = "space_station", tough = 0.7, name = "Empty Space Station", up = 1, boss = "station_computer", elite = "broken_satellite", foes = { "stray_astronaut", "null_sentinel", "stray_astronaut", "star_jelly" }, scenery = "pipes", weather = "stars",
			desc = "The crew left in a hurry. The coffee is still warm.", palette = { 0x0A0E1A, 0x1A2338, 0x3B4A6B, 0x55607A, 0xFF7272 }, rule = { all = "always: eva 10" }, pay = { mats = 2 } },
		{ id = "moon_quarry", tough = 0.7, name = "Moon Quarry", up = 2, boss = "moon_worm", elite = "broken_satellite", foes = { "moon_digger", "null_sentinel", "moon_digger", "comet_hound" }, scenery = "spikes", weather = "stars",
			desc = "Half the moon is missing. You are standing in that half.", palette = { 0x08090F, 0x15171F, 0x5A5F6E, 0x9096A5, 0x6DB9F2 }, rule = { foes = "always: def 30" }, pay = { essence = 2.2 } },
		{ id = "alien_zoo", tough = 0.7, name = "Alien Zoo", up = 4, boss = "exhibit_nine", elite = "planet_eater", foes = { "space_squid", "star_jelly", "comet_hound", "space_squid" }, rooms = NEST, scenery = "cages", weather = "stars",
			desc = "The visitors were on the wrong side of the glass.", palette = { 0x0A1A1F, 0x143B3A, 0x2C6B5A, 0x2F4F45, 0xF28CB8 }, rule = { foes = "perally: dmg 2" }, pay = { xp = 2 } },
		{ id = "edge_of_map", tough = 0.7, name = "Edge of the Map", up = 6, deep = true, boss = "blank_page", elite = "planet_eater", foes = { "blank_one", "null_sentinel", "blank_one", "astral_choir" }, rooms = LONG, scenery = "crystals", weather = "snow",
			desc = "Nobody has drawn this part yet.", palette = { 0x8A8FA5, 0xB5BACB, 0xDDE1EC, 0xF2F2F7, 0x33334A }, rule = { all = "always: dmg 25" }, pay = { shift = 1, marks = 2 } },
	},
} :: { [string]: { any } }
for land, list in require(script.Parent.DeepLands).hidden do
	Hidden.list[land] = list
end

-- The ones players can enter.
Hidden.open = {} :: { [string]: boolean }
for _, id in {
	"mushroom_cellar", "treasure_vault", "bone_library", "sun_tomb", "bear_cave", "dragon_nursery", "robot_factory", "bell_tower", "puppet_theater", "edge_of_map",
	"submarine_wreck", "the_trench", "winding_room", "under_the_bed", "ticket_booth", "ghost_ride", "tooth_cave", "tar_pits", "meteor_crater", "treasure_island", "kraken_nest",
	"kitchen_sink", "old_reactor", "dragon_bank", "war_altar", "empty_altar", "trap_hall", "last_room",
} do
	Hidden.open[id] = true
end

return Hidden
