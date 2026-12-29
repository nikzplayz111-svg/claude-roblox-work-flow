--!strict
--[[
	Gear with something of its own. A smith can make all of it; each dungeon boss also drops a few of
	the special pieces now and then (Drops), and each raid has one as its prize.
		things    100 special pieces, ten from every place, each with an effect of its own
		versions  50 ways to finish one. The version decides the rarity and adds a second effect.
		          Every thing in every version is an item: "special.katana.venomous", 5,000 in all.
		wonders   22 one-of-a-kind pieces, the strongest gear in the game: "wonder.crown_of_kings"
		jokes     30 one-of-a-kind silly pieces, most of them weak: "joke.pet_rock"
		uniques   8 for each of the 50 dungeons and 45 raids, 760 in all (Uniques, RaidUniques). Nobody can make
		          them, and each drops 1 time in 40,000 in its one place: "unique.first_branch"
	Stats are for tier 1, Common, like in Items. [a+b] in an effect grows with the rarity.
	Items turns all of this into items, Recipes into recipes.
]]
local DungeonData = game:GetService("ReplicatedStorage").DungeonData
local Dungeons = require(DungeonData.Dungeons)
local Raids = require(DungeonData.Raids)

local Specials = {}

-- { key, name, slot, icon, colour, stats, effect, line }. Ten for each place, in order.
local THINGS = {
	-- Forgotten Forest
	{ "hatchet", "Woodsman's Hatchet", "Weapon", "axe", "brown", { atk = 9, spd = 2 }, "always: dmg [2+1]", "It has split ten thousand logs." },
	{ "boar_spear", "Boar Spear", "Weapon", "spear", "silver", { atk = 10, acc = 2 }, "onhit [6+1]% cd2 > enemy:knock 2", "The crossbar keeps the boar at the far end." },
	{ "shortbow", "Yew Shortbow", "Weapon", "bow", "olive", { atk = 7, range = 0.8, crit = 2 }, "vshigh: dmg [4+1.5]", "The first arrow is the one that counts." },
	{ "antler_helm", "Antler Helm", "Helmet", "antlers", "olive", { hp = 30, def = 5 }, "onlow > self:shield [1+0.1]", "Stags fight for these too." },
	{ "leaf_hood", "Leaf Hood", "Helmet", "hood", "green", { eva = 2, hp = 20 }, "every 9 > self:energy [4+1]", "Stand still and you are a bush." },
	{ "druid_robe", "Druid Robe", "Armor", "robe", "green", { hp = 34, res = 5 }, "every 7 > self:heal [0.3+0.05]", "It grows back where it tears." },
	{ "ranger_cloak", "Ranger Cloak", "Armor", "cloak", "olive", { def = 6, eva = 2 }, "early: eva [3+0.7]", "The same colour as the forest, on both sides." },
	{ "trapper_boots", "Trapper Boots", "Boots", "boots", "brown", { hp = 18, spd = 3 }, "onhurt [6+1]% cd3 > rand:slow 20/3", "Somebody always steps where you just stepped." },
	{ "rune_stone", "Rune Stone", "Charm", "runestone", "slate", { def = 7, hp = 20 }, "always: taken -[1+0.6]", "The stone is worn smooth. The rune is not." },
	{ "clover", "Four-Leaf Clover", "Charm", "clover", "green", { crit = 3, regen = 0.2 }, "always: loot [4+1.5]", "Pressed between two pages for luck." },
	-- Ancient Castle
	{ "flail", "Spiked Flail", "Weapon", "flail", "silver", { atk = 11, def = 3 }, "onhit [4+0.8]% cd4 > enemy:stun 0.6", "Swing it once and there is no stopping." },
	{ "war_pick", "War Pick", "Weapon", "pickaxe", "silver", { atk = 10, cdmg = 5 }, "onhit [8+2]% > enemy:sunder 14/4", "Made for one job: getting through plate." },
	{ "steel_fan", "Steel Fan", "Weapon", "fan", "crimson", { sp = 9, spd = 3 }, "onhit [8+1.5]% > enemy:weaken 10/3", "It looks like silk until it opens." },
	{ "great_helm", "Great Helm", "Helmet", "helm", "silver", { def = 6, hp = 26 }, "always: taken -[1+0.6]", "A narrow view, but nothing gets in." },
	{ "jousting_helm", "Jousting Helm", "Helmet", "plume", "slate", { def = 8, acc = -2 }, "always: def [4+1.5]", "You only ever look straight ahead." },
	{ "tournament_tabard", "Tournament Tabard", "Armor", "vest", "crimson", { hp = 30, atk = 3 }, "onkill > self:heal [0.6+0.1]", "Washed after every win." },
	{ "court_cloak", "Court Cloak", "Armor", "cloak", "purple", { res = 9, eva = 1 }, "always: res [4+1.5]", "Fur at the collar, spells at the hem." },
	{ "riding_boots", "Riding Boots", "Boots", "spurs", "brown", { spd = 7, def = -2 }, "early: spd [7+2]", "The first hundred steps are the fastest." },
	{ "castle_key", "Castle Key", "Charm", "key", "gold", { crit = 4, spd = 2 }, "onstart > self:energy [8+2]", "It opens every door but one." },
	{ "silver_chalice", "Silver Chalice", "Charm", "chalice", "silver", { hp = 26, regen = 0.3 }, "every 8 > allies:heal [0.15+0.03]", "Passed around the table, and never empty." },
	-- Haunted Crypt
	{ "gravedigger_spade", "Gravedigger's Spade", "Weapon", "shovel", "slate", { atk = 9, acc = 3 }, "onhit [5+1]% cd4 > enemy:root 1.2", "The ground does as it is told." },
	{ "bone_sickle", "Bone Sickle", "Weapon", "sickle", "cream", { atk = 8, crit = 3 }, "onhit [8+1.5]% > enemy:poison 0.12/4", "Never cleaned. That is the trick." },
	{ "skull_staff", "Skull Staff", "Weapon", "skullstaff", "cream", { sp = 9, res = 4 }, "onstart > self:shield [0.6+0.1]", "The skull on top still gives advice." },
	{ "plague_mask", "Plague Mask", "Helmet", "plague", "black", { hp = 36, crit = 1 }, "onstart > all:weaken [5+1]/6", "The beak is full of herbs. The wrong herbs." },
	{ "executioner_hood", "Executioner's Hood", "Helmet", "hood", "black", { eva = 3, spd = 2 }, "ondodge > self:critup [6+2]/4", "Two holes for the eyes, none for questions." },
	{ "burial_shroud", "Burial Shroud", "Armor", "cloak", "white", { eva = 3, res = 5 }, "onlow > self:evaup [12+2]/6", "Somebody will want it back." },
	{ "ribcage_armor", "Ribcage Armor", "Armor", "ribs", "cream", { hp = 32, atk = 4 }, "onkill [30+4]% > self:summon skeleton 1", "One rib is not from the same person." },
	{ "mourner_shoes", "Mourner's Shoes", "Boots", "slipper", "black", { hp = 22, regen = 0.3 }, "every 6 > self:heal [0.25+0.04]", "Made for walking on marble without a sound." },
	{ "music_box", "Silent Music Box", "Charm", "box", "purple", { sp = 7, res = 3 }, "every 10 > rand:silence [0.8+0.1]", "It plays, and the whole room stops talking." },
	{ "raven_skull", "Raven Skull", "Charm", "skull", "cream", { atk = 5, crit = 2 }, "always: crit [2+0.7]", "It still looks for shiny things." },
	-- Desert Ruins
	{ "khopesh", "Khopesh", "Weapon", "khopesh", "gold", { atk = 12, def = 2 }, "vsstrong: dmg [4+1.5]", "The curve hooks a shield and pulls it down." },
	{ "barbed_whip", "Barbed Whip", "Weapon", "whip", "rust", { atk = 9, hp = 18 }, "onhit [10+2]% > enemy:bleed 0.14/4", "The crack comes first, then the sting." },
	{ "sand_scepter", "Sand Scepter", "Weapon", "scepter", "amber", { sp = 8, range = 0.6 }, "onhit [10+2]% > enemy:slow 16/3", "The sand goes where it points." },
	{ "pharaoh_headdress", "Pharaoh's Headdress", "Helmet", "nemes", "gold", { hp = 30, res = 5 }, "onstart > all:taunt 1.5; self:guard [10+2]/5", "Made to be looked at." },
	{ "desert_turban", "Desert Turban", "Helmet", "turban", "cream", { spd = 3, regen = 0.2 }, "highhp: dmg [3+1]", "Twelve feet of linen and a cool head." },
	{ "linen_wraps", "Linen Wraps", "Armor", "robe", "cream", { hp = 28, res = 6 }, "always: heal [6+2]", "Worn by the living, for once." },
	{ "camel_coat", "Camel Hide Coat", "Armor", "vest", "tan", { hp = 44 }, "onlow > self:heal [1+0.15]", "It saves something for later." },
	{ "dune_sandals", "Dune Sandals", "Boots", "sandals", "tan", { spd = 5, eva = 1 }, "oncast > self:spdup [5+2]/4", "The sand hardly notices." },
	{ "eye_amulet", "Eye Amulet", "Charm", "eye", "teal", { crit = 3, cdmg = 6 }, "always: cdmg [5+2]", "It never blinks first." },
	{ "sun_disc", "Sun Disc", "Charm", "sun", "gold", { res = 8, hp = 12 }, "onstart > allies:shield [0.2+0.04]", "Held up high, it covers everybody." },
	-- Frozen Kingdom
	{ "harpoon", "Whaler's Harpoon", "Weapon", "harpoon", "blue", { atk = 11, def = 2 }, "onhit [5+1]% cd3 > splash:dmg 0.6", "Forty feet of rope are still tied to it." },
	{ "icicle_rapier", "Icicle Rapier", "Weapon", "rapier", "cyan", { atk = 9, cdmg = 7 }, "oncrit cd3 > enemy:freeze [0.4+0.05]", "Thin, cold and gone by spring." },
	{ "winter_harp", "Winter Harp", "Weapon", "harp", "sky", { sp = 10, regen = 0.2 }, "oncast [20+3]% cd3 > weak:mag 0.8,slow 20/3", "The strings are ice. They cut a little." },
	{ "fur_hat", "Fur Hat", "Helmet", "furhat", "red", { hp = 28, res = 4 }, "always: hp [3+1]", "Two flaps, both useful." },
	{ "ice_tiara", "Ice Tiara", "Helmet", "circlet", "cyan", { sp = 6, hp = 18 }, "every 8 > self:energy [4+1]", "Take it off slowly." },
	{ "bear_coat", "Polar Bear Coat", "Armor", "furcoat", "white", { hp = 36, def = 4 }, "onhurt [8+1.5]% cd3 > rand:blind 18/3", "The bear did not give it up easily." },
	{ "iceberg_plate", "Iceberg Plate", "Armor", "plate", "sky", { def = 7, spd = 2 }, "always: def [3+1], res [3+1]", "Most of it is under the surface." },
	{ "ice_skates", "Ice Skates", "Boots", "skates", "white", { spd = 5, atk = 3 }, "onkill > self:spdup [10+3]/5", "The blades were sharpened for more than ice." },
	{ "snowflake_pendant", "Snowflake Pendant", "Charm", "snowflake", "cyan", { sp = 6, res = 4 }, "every 9 > all:slow [8+2]/3", "It never melts, not even in your hand." },
	{ "fire_flask", "Fire Flask", "Charm", "bottle", "orange", { hp = 24, regen = 0.4 }, "every 8 > ally:heal [0.4+0.06]", "One sip and your fingers work again." },
	-- Lava Caverns
	{ "red_hot_sabre", "Red-Hot Sabre", "Weapon", "sabre", "orange", { atk = 10, hp = 20 }, "onhit [10+2]% > enemy:burn 0.15/4", "It has never once cooled down." },
	{ "devil_trident", "Devil's Trident", "Weapon", "trident", "red", { atk = 11, range = 0.4 }, "vsdebuff: dmg [5+1.5]", "It goes for whoever already hurts." },
	{ "ash_cannon", "Ash Cannon", "Weapon", "cannon", "slate", { sp = 11, def = 3 }, "oncast [20+3]% cd4 > all:blind 12/3", "Nobody sees the second shot." },
	{ "smith_mask", "Smith's Mask", "Helmet", "gasmask", "slate", { def = 7, atk = 3 }, "always: atk [2+1]", "Worn for thirty years next to an open furnace." },
	{ "phoenix_headdress", "Phoenix Headdress", "Helmet", "headdress", "red", { sp = 6, regen = 0.2 }, "team: heal [3+1]", "Everybody near it feels warm." },
	{ "spiked_plate", "Spiked Plate", "Armor", "spikeplate", "black", { def = 9, hp = 24, spd = -2 }, "onstart > self:thorns [10+2]/20", "Whoever hits it learns something." },
	{ "dragonscale_coat", "Dragonscale Coat", "Armor", "mail", "red", { res = 8, hp = 22 }, "onhurt [8+2]% cd3 > self:shield 0.7", "Every scale was shed, not taken." },
	{ "coal_walkers", "Coal Walkers", "Boots", "treads", "orange", { spd = 4, atk = 4 }, "onkill > self:atkup [8+3]/5", "They leave a line of small fires." },
	{ "dragon_egg", "Dragon Egg", "Charm", "egg", "crimson", { atk = 5, sp = 5 }, "every 8 > self:atkup [8+2]/4,spup [8+2]/4", "It moves when it hears fighting." },
	{ "war_horn", "War Horn", "Charm", "horn", "cream", { spd = 3, res = 4 }, "onstart > all:stun [0.5+0.05]", "Heard from three valleys away." },
	-- Cyber City
	{ "stun_baton", "Stun Baton", "Weapon", "baton", "slate", { sp = 9, crit = 2 }, "oncast [18+3]% cd3 > rand:mag 0.8,stun 0.4", "Press the button and hold on." },
	{ "chainsaw", "Chainsaw", "Weapon", "chainsaw", "orange", { atk = 9, spd = 4 }, "onhit cd1 > self:satk [1+0.2]/6", "The longer it runs, the better it cuts." },
	{ "laser_rifle", "Laser Rifle", "Weapon", "rifle", "silver", { atk = 8, range = 0.8 }, "oncrit cd2 > self:energy [4+1]", "A clean hit charges the next one." },
	{ "targeting_visor", "Targeting Visor", "Helmet", "visor", "silver", { eva = 3, sp = 4 }, "early: dmg [5+2]", "It has already picked somebody." },
	{ "radio_headset", "Radio Headset", "Helmet", "headset", "slate", { sp = 5, acc = 4 }, "every 10 > self:energy [6+1.5]", "Somebody is always on the line." },
	{ "armored_vest", "Armored Vest", "Armor", "vest", "navy", { hp = 32, def = 4 }, "onhurt [10+2]% cd2 > self:shield 0.5", "The steel plates slide out for washing." },
	{ "power_suit", "Power Suit", "Armor", "mecha", "silver", { def = 6, crit = 2 }, "always: crit [2+0.6], acc 3", "It aims better than you do." },
	{ "hover_boots", "Hover Boots", "Boots", "stompers", "cyan", { spd = 5, eva = 2 }, "always: spd [3+1]", "They float a hand above the floor." },
	{ "shield_chip", "Shield Chip", "Charm", "chip", "blue", { def = 6, acc = 3 }, "always: taken -[2+0.6]", "A small part that stops large things." },
	{ "backup_battery", "Backup Battery", "Charm", "battery", "lime", { regen = 0.4, sp = 4 }, "onlow > self:energy [15+3]", "It starts when everything else is empty." },
	-- Sky Temple
	{ "thunder_gauntlet", "Thunder Gauntlet", "Weapon", "gauntlet", "yellow", { atk = 10, hp = 24 }, "onhit [4+0.7]% cd5 > enemy:stun 0.8", "You hear the punch a second later." },
	{ "lightning_javelin", "Lightning Javelin", "Weapon", "javelin", "yellow", { sp = 9, range = 0.7 }, "oncast [22+3]% cd2 > far:mag 0.9", "Throw it. It comes back on its own." },
	{ "chakram", "Chakram", "Weapon", "chakram", "silver", { atk = 8, spd = 5 }, "onkill > self:spdup [12+3]/5", "Back in your hand before you miss it." },
	{ "winged_helm", "Winged Helm", "Helmet", "winghelm", "gold", { spd = 4, eva = 2 }, "always: eva [1+0.5]", "The feathers are real, and so is the lift." },
	{ "eagle_mask", "Eagle Mask", "Helmet", "mask", "tan", { hp = 24, res = 5 }, "late: dmg [5+2]", "It waits a long time, then it does not." },
	{ "feather_cloak", "Feather Cloak", "Armor", "cloak", "sky", { hp = 30, eva = 2 }, "onlow > self:shield [1.2+0.12]", "Falling is much slower in this." },
	{ "temple_robe", "Temple Robe", "Armor", "robe", "sky", { hp = 34, regen = 0.2 }, "highhp: taken -[3+1]", "Folded the same way for a thousand years." },
	{ "thunder_boots", "Thunder Boots", "Boots", "stompers", "yellow", { atk = 5, spd = 3 }, "onhit [6+1]% cd3 > splash:dmg 0.5", "Every step lands twice." },
	{ "temple_bell", "Temple Bell", "Charm", "bell", "gold", { acc = 5, spd = 3 }, "every 11 > strong:silence [1+0.15]", "When it rings, the loudest one goes quiet." },
	{ "falcon_feather", "Falcon Feather", "Charm", "feather", "tan", { spd = 4, eva = 2 }, "ondodge > self:spdup [8+2]/4", "The falcon kept the other ones." },
	-- Shadow Realm
	{ "black_candle", "Black Candle", "Weapon", "candle", "slate", { sp = 10, acc = 4 }, "onhit [12+2]% > enemy:blind 14/3", "It gives off dark instead of light." },
	{ "shadow_claws", "Shadow Claws", "Weapon", "claws", "purple", { atk = 9, crit = 3 }, "onhit [5+1]% cd4 > enemy:root 1,sunder 12/4", "Three blades on each hand." },
	{ "marionette", "Marionette", "Weapon", "doll", "violet", { sp = 8, hp = 20 }, "oncast [14+2]% cd8 > self:summon clone 1", "The strings go up, and nobody is holding them." },
	{ "thief_mask", "Thief's Mask", "Helmet", "mask", "black", { eva = 3, crit = 2 }, "early: eva [3+0.6], crit [3+1]", "Nobody remembers the face behind it." },
	{ "bandit_hood", "Bandit Hood", "Helmet", "hood", "crimson", { atk = 5, eva = 2 }, "always: coins [8+3]", "Whatever you find is yours." },
	{ "shadow_coat", "Shadow Coat", "Armor", "cloak", "black", { hp = 48 }, "onlow > self:summon spirit 1; self:heal [0.6+0.1]", "Something else is wearing it too." },
	{ "silent_garb", "Silent Garb", "Armor", "vest", "black", { eva = 3, atk = 4 }, "ondodge cd1 > rand:dmg [0.5+0.06]", "No buttons, no buckles, no noise." },
	{ "phantom_boots", "Phantom Boots", "Boots", "boots", "purple", { hp = 24, spd = 2, eva = 1 }, "onhurt [7+1]% cd4 > rand:stun 0.5", "The footprints appear behind somebody else." },
	{ "crystal_ball", "Crystal Ball", "Charm", "orb", "purple", { sp = 7, acc = 3 }, "always: eva [1+0.4], crit [1+0.6]", "It shows the next two seconds." },
	{ "bottomless_purse", "Bottomless Purse", "Charm", "bag", "brown", { spd = 3, hp = 20 }, "always: loot [4+1.5], coins [4+1.5]", "Reach in as far as you like." },
	-- Cosmic Dimension
	{ "comet_katana", "Comet Katana", "Weapon", "katana", "violet", { atk = 10, spd = 3 }, "always: spd [3+1], dmg [1+0.7]", "One cut, seen from very far away." },
	{ "moon_scythe", "Moon Scythe", "Weapon", "scythe", "silver", { atk = 9, hp = 24 }, "onhit [8+1.5]% cd1 > self:heal 0.5", "What it takes, it hands to you." },
	{ "time_scepter", "Time Scepter", "Weapon", "scepter", "teal", { sp = 11, spd = 2 }, "oncast [12+2]% cd6 > strong:stun 1", "It stops the clock for one of you." },
	{ "space_helmet", "Space Helmet", "Helmet", "spacehelm", "white", { def = 5, res = 5, hp = 16 }, "always: taken -[1+0.6]", "There is still air in it." },
	{ "star_hood", "Star Hood", "Helmet", "hood", "navy", { res = 9, sp = 3 }, "always: res [5+2]", "The points of light move at night." },
	{ "space_suit", "Space Suit", "Armor", "mecha", "white", { hp = 34, def = 5 }, "always: hp [3+1]", "Built for places without a floor." },
	{ "asteroid_shell", "Asteroid Shell", "Armor", "shell", "violet", { hp = 28, sp = 4 }, "onhurt [8+1.5]% cd3 > rand:mag 0.8", "Still hot from the fall." },
	{ "moon_boots", "Moon Boots", "Boots", "wingboots", "silver", { spd = 4, hp = 20 }, "always: eva [1+0.4], spd [2+0.8]", "Every jump is a long one." },
	{ "moonstone", "Crescent Moonstone", "Charm", "moon", "yellow", { hp = 40 }, "every 6 > self:heal [0.3+0.05]", "It goes through its phases in your pocket." },
	{ "bottled_black_hole", "Bottled Black Hole", "Charm", "jar", "violet", { atk = 5, sp = 5 }, "every 10 > all:mag [0.3+0.05]", "Keep the cork in." },
} :: { { any } }

--[[ { key, word, rarity, colour or nil to keep the thing's own, effect, potions }
	From Uncommon on a potion is worked into the metal: the first kind when its place comes no later than
	the thing's, or else the second, which everybody can brew. ]]
local VERSIONS = {
	{ "waxed", "Waxed", "Common", nil, "always: res 3" },
	{ "padded", "Padded", "Common", nil, "always: taken -1" },
	{ "riveted", "Riveted", "Common", nil, "always: def 4" },
	{ "traders", "Trader's", "Common", nil, "always: coins 5" },
	{ "weighted", "Weighted", "Common", nil, "onhit 6% > enemy:slow 10/2" },
	{ "slender", "Slender", "Common", nil, "always: eva 1" },
	{ "rushed", "Rushed", "Common", nil, "always: spd 4, acc -2" },
	{ "chilled", "Chilled", "Common", "cyan", "onhurt 6% cd3 > rand:slow 12/2" },
	{ "heavy", "Heavy", "Uncommon", nil, "always: hp 5, spd -1", "stone", "health" },
	{ "healers", "Healer's", "Uncommon", nil, "always: heal 6", "healing", "health" },
	{ "guards", "Guard's", "Uncommon", nil, "onstart > all:taunt 1.5; self:shield 0.6", "shield", "health" },
	{ "heated", "Heated", "Uncommon", "red", "onhit 9% > enemy:burn 0.12/3", "fire", "might" },
	{ "patient", "Patient", "Uncommon", nil, "late: dmg 7", "courage", "might" },
	{ "gilded", "Gilded", "Uncommon", nil, "always: coins 12", "luck", "speed" },
	{ "oiled", "Oiled", "Uncommon", nil, "always: eva 2", "dodge", "speed" },
	{ "grim", "Grim", "Uncommon", "olive", "onstart > all:weaken 7/6", "blood", "might" },
	{ "burning", "Burning", "Rare", "orange", "onhit 12% > enemy:burn 0.16/4", "fire", "might" },
	{ "haunted", "Haunted", "Rare", "sky", "onkill 45% > self:summon spirit 1", "ward", "health" },
	{ "swift", "Swift", "Rare", nil, "always: spd 9", "speed", "speed" },
	{ "furious", "Furious", "Rare", "red", "lowhp: dmg 20", "courage", "might" },
	{ "cunning", "Cunning", "Rare", nil, "ondodge > self:critup 15/4", "eye", "speed" },
	{ "explorers", "Explorer's", "Rare", nil, "always: loot 10, xp 10", "luck", "speed" },
	{ "guardian", "Guardian", "Rare", nil, "onlow > self:shield 1.5", "shield", "health" },
	{ "soothing", "Soothing", "Rare", "mint", "every 8 > allies:heal 0.25", "healing", "health" },
	{ "captains", "Captain's", "Rare", nil, "onstart > allies:energy 8", "energy", "might" },
	{ "charged", "Charged", "Epic", "yellow", "every 7 > rand*2:mag 0.5,stun 0.3", "storm", "might" },
	{ "ghostly", "Ghostly", "Epic", "white", "early: eva 14", "dodge", "speed" },
	{ "tireless", "Tireless", "Epic", "teal", "oncast > self:spdup 16/4", "rush", "speed" },
	{ "vampiric", "Vampiric", "Epic", "crimson", "onhit 20% > self:heal 0.6", "blood", "health" },
	{ "hunters", "Hunter's", "Epic", nil, "onhit 14% cd2 > enemy:mark 14/4", "eye", "might" },
	{ "frozen", "Frozen", "Epic", "cyan", "onhit 8% cd4 > enemy:freeze 0.9", "frost", "speed" },
	{ "explosive", "Explosive", "Epic", "orange", "onkill > all:mag 0.7", "fire", "might" },
	{ "proud", "Proud", "Epic", nil, "highhp: dmg 9, taken -6", "strength", "might" },
	{ "golden", "Golden", "Legendary", "gold", "always: coins 45, loot 20", "luck", "speed" },
	{ "venomous", "Venomous", "Legendary", "lime", "every 5 > all:poison 0.2/4", "thorn", "might" },
	{ "magnetic", "Magnetic", "Legendary", "slate", "onstart > all:slow 25/6 & vsdebuff: dmg 12", "steel", "might" },
	{ "mirrored", "Mirrored", "Legendary", "silver", "onstart > self:summon clone 1", "mind", "speed" },
	{ "unbreakable", "Unbreakable", "Legendary", "silver", "always: taken -12", "stone", "health" },
	{ "undying", "Undying", "Legendary", "teal", "onlow > self:heal 3,cleanse 3", "regrowth", "health" },
	{ "volcanic", "Volcanic", "Mythic", "orange", "onhit 25% > enemy:burn 0.28/4 & onkill > all:mag 1", "fire", "might" },
	{ "possessed", "Possessed", "Mythic", "purple", "onstart > self:summon spirit 1 & onkill > self:summon spirit 1", "ward", "health" },
	{ "champions", "Champion's", "Mythic", "gold", "vsboss: dmg 24 & always: crit 6", "giant", "might" },
	{ "fortress", "Fortress", "Mythic", "navy", "always: taken -15 & onhurt 14% cd2 > self:shield 1.2", "stone", "health" },
	{ "holy", "Holy", "Divine", "cream", "every 6 > allies:heal 0.8 & always: taken -10", "healing", "health" },
	{ "skyborn", "Skyborn", "Divine", "sky", "always: spd 20 & oncast > self:critup 20/5", "storm", "speed" },
	{ "dragonfire", "Dragonfire", "Divine", "crimson", "every 5 > all:mag 0.8,burn 0.25/4", "fire", "might" },
	{ "meteor", "Meteor", "Celestial", "orange", "every 6 > all:dmg 0.9,mag 0.9 & always: dmg 14", "heavy", "might" },
	{ "immortal", "Immortal", "Celestial", "mint", "onlow > self:heal 5,guard 45/6 & always: taken -14", "regrowth", "health" },
	{ "forbidden", "Forbidden", "Transcendent", "black", "always: dmg 26, crit 12 & onhit 20% > self:heal 1", "blood", "might" },
	{ "godslayer", "Godslayer", "Secret", "violet", "always: dmg 34, taken -18, spd 14 & onkill > allies:heal 1.2", "giant", "might" },
} :: { { any } }

-- { key, name, slot, icon, colour, rarity, place, stats, effect, line, what else it takes }
-- They cost far more than gear of the same rarity, see Recipes.
local WONDERS = {
	{ "mountain_breaker", "Mountain Breaker", "Weapon", "hammer", "slate", "Mythic", 7, { atk = 20, hp = 50 }, "always: dmg 38, taken -8 & onhit 20% cd3 > splash:dmg 1.2 & onhit 15% cd4 > enemy:stun 1.2 & onkill > self:atkup 25/6", "There used to be a mountain here.", { iron_badge = 40 } },
	{ "vest_of_thorns", "Vest of a Thousand Thorns", "Armor", "spikeplate", "crimson", "Mythic", 6, { hp = 100, def = 10 }, "always: taken -20 & onstart > self:thorns 80/60 & onhurt 30% cd1 > self:heal 1.6", "Hitting it is the mistake.", { potion_thorn_4 = 5 } },
	{ "storm_bottle", "Storm in a Bottle", "Charm", "jar", "sky", "Divine", 8, { spd = 12, regen = 1 }, "always: spd 24, regen 60 & onult > self:energy 45", "Never open it indoors.", { potion_speed_5 = 5, meal_sky_tea = 50 } },
	{ "crown_of_kings", "Crown of Ten Kings", "Helmet", "crown", "gold", "Divine", 8, { hp = 70, def = 8, res = 8 }, "team: atk 14, sp 14, def 14", "All ten swore to be the last one.", { royal_seal = 150 } },
	{ "yesterday_boots", "Boots of Yesterday", "Boots", "treads", "cyan", "Divine", 8, { spd = 14, eva = 4 }, "early: spd 45, dmg 25 & always: eva 10 & onkill > self:spdup 30/5", "You arrive before you leave.", { potion_rush_5 = 5 } },
	{ "demon_scythe", "Scythe of the First Demon", "Weapon", "scythe", "red", "Divine", 6, { atk = 22, crit = 6 }, "onhit > enemy:bleed 0.35/4 & vsdebuff: dmg 45 & always: atk 20, sp 20, crit 15", "It is always a little hungry.", { potion_blood_5 = 5, magma_heart = 150 } },
	{ "sun_heart", "Heart of the Sun", "Charm", "sun", "amber", "Celestial", 10, { sp = 18, atk = 18 }, "every 4 > all:mag 1.8,burn 0.5/4 & always: atk 25, sp 25", "Do not hold it for long.", { potion_fire_5 = 8, cosmic_crystal = 200 } },
	{ "last_gate", "Armor of the Last Gate", "Armor", "plate", "navy", "Celestial", 9, { hp = 90, def = 16, res = 16 }, "always: taken -30 & onhurt 20% cd2 > self:shield 2", "Nothing has ever come through.", { potion_stone_5 = 8, potion_shield_5 = 8 } },
	{ "last_words", "Book of Last Words", "Weapon", "book", "violet", "Celestial", 9, { sp = 24, res = 8 }, "onult > all:mag 3,silence 3 & always: sp 28, dmg 18", "Read it out loud and it gets very quiet.", { tome_life = 3 } },
	{ "army_horn", "Horn of the Old Army", "Charm", "horn", "gold", "Celestial", 7, { hp = 60, sp = 10, atk = 10 }, "onstart > self:summon skeleton 2,summon spirit 2 & every 9 > self:summon skeleton 1 & always: dmg 40, taken -15", "They still come when it is blown.", { myth_ember = 150 } },
	{ "unmatched_blade", "The Unmatched Blade", "Weapon", "katana", "white", "Transcendent", 10, { atk = 26, crit = 8, cdmg = 20 }, "always: dmg 45, crit 18, cdmg 45 & onhit 30% > enemy:sunder 45/5", "It has cut through every sword it met.", { potion_strength_5 = 10, potion_heavy_5 = 10 } },
	{ "phoenix_heart", "Phoenix Heart", "Charm", "heart", "orange", "Transcendent", 10, { hp = 140, regen = 0.8 }, "onallydeath > allies:heal 3,guard 40/6 & team: hp 20 & onlow > self:heal 6", "It has stopped many times and always started again.", { potion_health_5 = 10, potion_healing_5 = 10 } },
	{ "seeing_hood", "Hood of the Seer", "Helmet", "hood", "teal", "Transcendent", 9, { hp = 80, sp = 14, atk = 14 }, "always: taken -22, eva 10 & oncast > self:energy 14 & team: crit 8", "It saw you make it, a year ago.", { potion_mind_5 = 10, tome_life = 3 } },
	{ "lightning_runners", "Lightning Runners", "Boots", "spurs", "yellow", "Transcendent", 10, { spd = 18, atk = 12, sp = 12 }, "always: spd 35, dmg 22 & onkill > self:energy 35", "The thunder tries to keep up.", { potion_speed_5 = 10, potion_rush_5 = 10 } },
	{ "erasing_staff", "Staff of Erasing", "Weapon", "staff", "red", "Secret", 10, { sp = 30, crit = 8 }, "onhit 8% cd3 > enemy:mag 8 & always: sp 45, dmg 35 & vslow: dmg 60", "Where it points, there was never anything.", { quantum_chip = 200, data_cell = 300, potion_mind_5 = 20 } },
	{ "kingslayer", "Kingslayer", "Weapon", "greatsword", "crimson", "Secret", 10, { atk = 32, crit = 10, cdmg = 20 }, "always: dmg 105, crit 25, cdmg 70 & vsboss: dmg 50 & onkill > allies:heal 2,energy 15", "Ten kings had it made. For each other.", { first_coin = 5, soul_lantern = 300, potion_giant_5 = 20 } },
	{ "titan_armor", "Armor of the First Titan", "Armor", "mecha", "gold", "Secret", 10, { hp = 160, def = 18, res = 18 }, "always: taken -38, hp 40 & onlow > self:shield 5,guard 60/8 & every 8 > self:heal 1.5", "It was made for somebody much larger.", { tome_life = 10, potion_stone_5 = 20, potion_health_5 = 20 } },
	{ "endless_feast", "The Endless Feast", "Charm", "chalice", "gold", "Secret", 10, { hp = 120, atk = 14, sp = 14, def = 10, res = 10 }, "team: atk 11, sp 11, def 11, hp 11 & every 8 > allies:heal 0.7", "Every dish from the first ten lands on one table.", {} },
	{ "sleeping_eye", "The Sleeping Eye", "Charm", "eye", "red", "Secret", 10, { atk = 20, sp = 20, spd = 10 }, "onstart > all:stun 3,sunder 60/12; self:energy 60 & always: dmg 60, taken -15", "It opens once, at the very start.", { wonder_core = 5, scarab_eye = 300 } },
	{ "fallen_god_crown", "Crown of the Fallen God", "Helmet", "crown", "crimson", "Secret", 10, { hp = 150, atk = 16, sp = 16, def = 12 }, "always: dmg 30, taken -25 & onstart > all:weaken 35/12", "It chose him. It can choose again.", { boss_sigil = 400 } },
	{ "wind_shoes", "Shoes of the Wind", "Boots", "wingboots", "mint", "Secret", 10, { spd = 24, eva = 8, hp = 60 }, "always: spd 45, eva 18 & ondodge cd1 > rand:dmg 1.5,mag 1.5", "Nobody has seen them standing still.", { potion_dodge_5 = 20, potion_speed_5 = 20 } },
	{ "first_spellbook", "The First Spellbook", "Weapon", "book", "gold", "Secret", 10, { sp = 28, regen = 1.2 }, "team: sp 10, regen 30 & every 6 > all:mag 2,weaken 20/4 & always: sp 30", "All the others are copies.", { tome_life = 15, meal_cosmic_tea = 100 } },
} :: { { any } }

-- The same, only for laughs. The last three are as strong as wonders, and cost as much.
local JOKES = {
	{ "just_a_rock", "Just a Rock", "Weapon", "rock", "slate", "Common", 1, { atk = 1 }, "always: acc 1", "It does nothing. It is very proud of that.", { mossbark = 1 } },
	{ "cardboard_sword", "Cardboard Sword +1", "Weapon", "sword", "tan", "Common", 1, { atk = 7, spd = 3 }, "always: dmg 1", "The +1 is drawn on.", {} },
	{ "cardboard_box", "Cardboard Box", "Armor", "box", "tan", "Common", 1, { def = 6, eva = 2 }, "early: eva 4", "Nobody ever checks the box.", {} },
	{ "pet_rock", "Pet Rock", "Charm", "rock", "olive", "Common", 1, { def = 7, hp = 20 }, "always: taken -2", "Its name is Steve. It is a good listener.", {} },
	{ "participation_trophy", "Participation Trophy", "Charm", "trophy", "gold", "Uncommon", 2, { hp = 10 }, "always: xp 14", "You were there!", { old_rivet = 5 } },
	{ "left_shoe", "Only the Left Shoe", "Boots", "boots", "brown", "Uncommon", 2, { spd = 9 }, "always: spd 6, eva -2", "Fast, but only in circles.", { old_rivet = 5 } },
	{ "wet_fish", "Wet Fish", "Weapon", "fish", "sky", "Uncommon", 5, { atk = 10, acc = 2 }, "onhit 12% cd2 > enemy:knock 2", "Slaps harder than you would think.", {} },
	{ "plunger", "Plunger", "Weapon", "plunger", "red", "Uncommon", 3, { atk = 9, acc = 3 }, "onhit 10% cd4 > enemy:root 1.2", "It sticks to vampires.", {} },
	{ "traffic_cone", "Traffic Cone", "Helmet", "cone", "orange", "Uncommon", 4, { hp = 30, res = 5 }, "onstart > all:taunt 1.5; self:guard 16/5", "Everybody goes around you.", {} },
	{ "homework", "Eaten Homework", "Weapon", "scroll", "white", "Rare", 3, { sp = 10 }, "onstart > all:weaken 12/6", "The dog did it. The dog is a skeleton.", { tome_small = 5 } },
	{ "long_spoon", "Ten-Foot Spoon", "Weapon", "spear", "silver", "Rare", 3, { atk = 8, range = 2 }, "always: heal 10", "Soup is for sharing. From over there.", { meal_crypt_soup = 5 } },
	{ "expired_coupon", "Expired Coupon", "Charm", "scroll", "yellow", "Rare", 4, { acc = 4 }, "always: coins 50", "Try it anyway. The cashier is tired.", { tome_small = 5 } },
	{ "loading_bar", "Stuck Loading Bar", "Weapon", "staff", "lime", "Rare", 7, { sp = 12, spd = -4 }, "late: sp 30, dmg 15", "99 percent since Tuesday.", { circuit = 50 } },
	{ "haunted_duck", "Haunted Rubber Duck", "Charm", "duck", "sky", "Rare", 3, { hp = 26, regen = 0.3 }, "every 8 > allies:heal 0.3 & onkill 45% > self:summon spirit 1", "Squeaks at midnight.", {} },
	{ "stale_baguette", "Stale Baguette", "Weapon", "baguette", "tan", "Rare", 4, { atk = 12, def = 2 }, "vsstrong: dmg 14", "Three weeks old. Harder than iron.", {} },
	{ "banana", "Banana", "Weapon", "banana", "yellow", "Rare", 9, { atk = 9, crit = 3 }, "onhit 10% cd4 > enemy:root 1,sunder 12/4", "The peel is the dangerous part.", {} },
	{ "kids_in_coat", "Three Kids in a Coat", "Armor", "robe", "tan", "Rare", 9, { hp = 48 }, "onlow > self:summon fan 1; self:heal 1", "One adult ticket, please.", {} },
	{ "microwaved_pizza", "Microwaved Pizza Slice", "Weapon", "pizza", "gold", "Rare", 7, { atk = 9, hp = 24 }, "onhit 14% cd1 > self:heal 0.5 & onhit 12% > enemy:burn 0.16/4", "Burning outside, frozen inside.", {} },
	{ "kings_new_armor", "The King's New Armor", "Armor", "robe", "white", "Epic", 2, { eva = 9 }, "early: eva 12 & always: res 10", "Everyone says it looks wonderful.", { royal_seal = 12 } },
	{ "wet_floor", "Wet Floor Sign", "Charm", "cone", "yellow", "Epic", 5, { def = 6, res = 6 }, "onhurt 16% cd3 > rand:stun 0.8", "They were warned.", { frost_sliver = 60 } },
	{ "intern", "Unpaid Intern", "Charm", "badge", "sky", "Epic", 7, { regen = 0.4, sp = 5 }, "every 14 > self:summon crew 1", "Gets college credit. Allegedly.", { meal_cyber_tea = 10 } },
	{ "folding_chair", "Folding Chair", "Weapon", "chair", "slate", "Epic", 4, { atk = 13, def = 4 }, "onhit 18% cd3 > enemy:stun 0.9", "Banned in eleven arenas.", { iron_badge = 10 } },
	{ "missing_sock", "The Missing Sock", "Charm", "sock", "white", "Epic", 9, { spd = 3, hp = 20 }, "always: loot 20, coins 20", "So this is where it went.", {} },
	{ "alarm_clock", "Alarm Clock for Monday", "Charm", "hourglass", "red", "Legendary", 6, { spd = 6, regen = 0.3 }, "every 9 > all:silence 1.2 & always: spd 10", "Nobody is happy now.", { meal_lava_tea = 15 } },
	{ "grandmas_slipper", "Grandma's Slipper", "Weapon", "slipper", "magenta", "Legendary", 5, { atk = 12, acc = 12, range = 1.2 }, "vshigh: dmg 35 & onhit 10% cd4 > enemy:stun 0.8", "She has never missed.", { meal_frozen_pie = 20 } },
	{ "gaming_chair", "Gaming Chair", "Armor", "chair", "red", "Legendary", 7, { def = 6, crit = 2 }, "always: crit 10, acc 5, spd 8", "It is not cheating. It is just comfortable.", {} },
	{ "rocket_clown_shoes", "Rocket-Powered Clown Shoes", "Boots", "boots", "red", "Mythic", 9, { hp = 24, spd = 5, eva = 1 }, "always: spd 18 & onkill > all:mag 1", "Size 74. Honk.", {} },
	-- as strong as wonders
	{ "ban_hammer", "The Ban Hammer", "Weapon", "hammer", "red", "Mythic", 7, { atk = 20, hp = 50 }, "always: dmg 35, taken -8 & vslow: dmg 60 & onkill > all:silence 2 & onhit 15% cd4 > enemy:stun 1.2", "Reason: yes.", { iron_badge = 40 } },
	{ "golden_brush", "The Golden Toilet Brush", "Weapon", "brush", "gold", "Secret", 10, { atk = 32, crit = 10, cdmg = 20 }, "always: dmg 90, crit 25 & team: atk 10, sp 10 & onkill > allies:heal 2,energy 20", "The strongest weapon ever made. Yes, this one.", { first_coin = 5, soul_lantern = 300, potion_strength_5 = 20 } },
	{ "plot_armor", "Plot Armor", "Armor", "mail", "gold", "Secret", 10, { hp = 160, def = 18, res = 18 }, "always: taken -38, hp 40 & onlow > self:heal 6,guard 60/8,cleanse 9", "You cannot lose yet. There are more episodes.", { tome_life = 10, potion_stone_5 = 20, potion_health_5 = 20 } },
} :: { { any } }

Specials.things, Specials.versions, Specials.wonders, Specials.jokes = {} :: { any }, {} :: { any }, {} :: { any }, {} :: { any }
Specials.thing, Specials.version = {} :: { [string]: any }, {} :: { [string]: any }
Specials.single = {} :: { [string]: any } -- wonders and jokes, by item id
for i, t in THINGS do
	local thing = { key = t[1], name = t[2], slot = t[3], icon = t[4], color = t[5], stats = t[6], effect = t[7], line = t[8], place = math.ceil(i / 10) }
	Specials.things[i] = thing
	Specials.thing[thing.key] = thing
end
for i, v in VERSIONS do
	local version = { key = v[1], name = v[2], rarity = v[3], color = v[4], effect = v[5], brew = v[6], brew2 = v[7] }
	Specials.versions[i] = version
	Specials.version[version.key] = version
end
local function single(kind: string, w: any, strong: boolean): any
	local one = { id = kind .. "." .. w[1], key = w[1], name = w[2], slot = w[3], icon = w[4], color = w[5], rarity = w[6], place = w[7], stats = w[8], effect = w[9], line = w[10], extra = w[11], strong = strong }
	Specials.single[one.id] = one
	return one
end
for i, w in WONDERS do
	Specials.wonders[i] = single("wonder", w, true)
end
for i, w in JOKES do
	Specials.jokes[i] = single("joke", w, i > #JOKES - 3)
end

-- What a unique is worth at tier 1, Common, and what every one of its slot does. Strong, but the
-- best wonders stay better. magic: a weapon for casters.
local UNIQUE: { [string]: { any } } = {
	Weapon = { { atk = 26, crit = 6, cdmg = 12 }, "always: dmg 60, crit 12, cdmg 25" },
	Magic = { { sp = 26, regen = 0.8, crit = 4 }, "always: dmg 42, sp 32, crit 10" },
	Helmet = { { hp = 110, atk = 12, sp = 12, def = 10 }, "always: dmg 26, taken -16" },
	Armor = { { hp = 130, def = 15, res = 15 }, "always: taken -28, hp 28" },
	Boots = { { spd = 18, eva = 5, hp = 50 }, "always: spd 32, eva 10, dmg 14" },
	Charm = { { atk = 16, sp = 16, hp = 60 }, "always: atk 22, sp 22, dmg 18" },
}
-- The second half of the effect: on a weapon or charm, and on what is worn.
local KINDS: { [string]: { string } } = {
	fire = { "every 5 > all:mag 1.2,burn 0.4/4", "onhurt 25% cd3 > all:burn 0.35/4" },
	ice = { "onhit 20% cd4 > enemy:freeze 1.4 & vsdebuff: dmg 25", "onhurt 20% cd4 > rand:freeze 1.5 & onstart > all:slow 30/8" },
	poison = { "onhit 35% > enemy:poison 0.4/5 & vsdebuff: dmg 20", "every 6 > all:poison 0.35/5" },
	blood = { "onhit 30% > enemy:bleed 0.4/4 & onkill > self:heal 1.5", "onhurt 25% cd1 > self:heal 1.2" },
	heavy = { "onhit 20% cd3 > splash:dmg 1.3,knock 2", "onstart > self:thorns 60/30 & onhurt 15% cd3 > all:dmg 0.7" },
	holy = { "every 6 > allies:heal 0.9 & team: atk 5, sp 5", "every 7 > allies:heal 0.8,cleanse 1" },
	storm = { "onhit 25% cd1 > rand*3:mag 0.7", "every 7 > all:mag 1,slow 20/4" },
	dark = { "onhit 20% cd4 > enemy:weaken 30/5,sunder 30/5 & vslow: dmg 30", "onstart > all:weaken 25/10 & always: eva 6" },
	stun = { "onhit 14% cd4 > enemy:stun 1.3 & vsdebuff: dmg 20", "onhurt 18% cd4 > all:stun 0.8" },
	guard = { "onhit 12% cd4 > self:shield 1 & always: taken -14", "onlow > self:shield 4,guard 50/7 & always: def 20, res 20" },
	life = { "onhit 12% cd1 > self:heal 0.8 & always: heal 25", "every 5 > self:heal 0.9 & onlow > self:heal 3" },
	speed = { "always: spd 28 & onkill > self:spdup 30/5", "early: spd 30 & ondodge cd1 > rand:dmg 1.2,mag 1.2" },
	call = { "onstart > self:summon spirit 2 & every 14 > self:summon skeleton 1", "onstart > self:summon spirit 2 & every 14 > self:summon skeleton 1" },
	boss = { "vsboss: dmg 45 & vsstrong: dmg 20", "vsboss: dmg 25, taken -12" },
	luck = { "always: loot 25, coins 25, crit 8", "always: loot 25, coins 25 & onlow > self:heal 2" },
	power = { "onkill > self:atkup 25/6,spup 25/6 & team: atk 6, sp 6", "team: atk 8, sp 8, def 8" },
	magic = { "oncast > rand*2:mag 1 & always: sp 20", "oncast > self:energy 8 & always: sp 20, res 15" },
	energy = { "always: regen 40 & oncast > self:energy 10", "always: regen 45 & onstart > self:energy 40" },
}
function Specials.uniqueEffect(slot: string, kind: string): string
	return UNIQUE[slot][2] .. " & " .. KINDS[kind][(slot == "Weapon" or slot == "Magic" or slot == "Charm") and 1 or 2]
end

Specials.unique = {} :: { [string]: any } -- by item id
Specials.uniquesOf = {} :: { [string]: { any } } -- the 8 of each dungeon or raid, by its id
for _, list in { require(script.Parent.Uniques), require(script.Parent.RaidUniques) } do
	for home, rows in list do
		local raid = Raids.byId[home]
		local place = (raid and raid.land or Dungeons.byId[home]).i
		Specials.uniquesOf[home] = {}
		for i, u in rows do
			local one = { id = "unique." .. u[1], key = u[1], name = u[2], slot = u[3] == "Magic" and "Weapon" or u[3], icon = u[4], color = u[5], rarity = "Secret", place = place, home = home, raid = raid ~= nil,
				stats = UNIQUE[u[3]][1], effect = Specials.uniqueEffect(u[3], u[6]), line = u[7], unique = true }
			Specials.unique[one.id] = one
			Specials.uniquesOf[home][i] = one
		end
	end
end

-- The dungeon or raid a unique is from.
function Specials.homeOf(one: any): any
	return one.raid and Raids.byId[one.home] or Dungeons.byId[one.home]
end

function Specials.id(thing: any, version: any): string
	return "special." .. thing.key .. "." .. version.key
end

-- The thing and the version behind an id, or nil.
function Specials.split(id: string): (any, any)
	local a, b = id:match("^special%.([%a_]+)%.([%a_]+)$")
	local thing, version = Specials.thing[a or ""], Specials.version[b or ""]
	if thing and version then
		return thing, version
	end
	return nil, nil
end

-- The one rarity a piece from this list has, or nil when it is something else.
function Specials.rarityOf(id: string): string?
	local one = Specials.single[id] or Specials.unique[id]
	if one then
		return one.rarity
	end
	local _, version = Specials.split(id)
	return version and version.rarity
end

function Specials.count(): number
	local uniques = 0
	for _, list in Specials.uniquesOf do
		uniques += #list
	end
	return #Specials.things * #Specials.versions + #Specials.wonders + #Specials.jokes + uniques
end

return Specials
