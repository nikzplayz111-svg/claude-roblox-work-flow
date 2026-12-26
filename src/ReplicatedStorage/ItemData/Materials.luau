--!strict
-- Stackable things: crafting materials, evolution materials, consumables, keys, treasures.
-- key = { name, kind, rarity, icon, colour, description, sell, use? }
local list: { [string]: { any } } = {
	-- dungeon materials: common and rare
	mossbark = { "Mossbark", "material", "Common", "bark", "green", "Peels off in one satisfying strip. Forgotten Forest.", 4 },
	heartwood = { "Heartwood", "material", "Rare", "wood", "brown", "The part the axe never reached. Forgotten Forest.", 18 },
	old_rivet = { "Old Rivet", "material", "Common", "gear", "silver", "Outlived the wall it held. Ancient Castle.", 6 },
	royal_seal = { "Royal Seal", "material", "Rare", "coin", "gold", "Wax from a letter nobody opened. Ancient Castle.", 24 },
	grave_dust = { "Grave Dust", "material", "Common", "dust", "slate", "Do not sneeze. Haunted Crypt.", 8 },
	soul_lantern = { "Soul Lantern", "material", "Rare", "lantern", "sky", "Someone is home. Haunted Crypt.", 30 },
	sun_shard = { "Sun Shard", "material", "Common", "shard", "amber", "Hot on one side only. Desert Ruins.", 10 },
	scarab_eye = { "Scarab Eye", "material", "Rare", "gem", "teal", "Follows you around the room. Desert Ruins.", 38 },
	frost_sliver = { "Frost Sliver", "material", "Common", "shard", "cyan", "Will not melt, only sulk. Frozen Kingdom.", 12 },
	frozen_core = { "Frozen Core", "material", "Rare", "orb", "white", "Winter, compressed. Frozen Kingdom.", 46 },
	cinder = { "Cinder Chunk", "material", "Common", "rock", "orange", "Carry with tongs. Lava Caverns.", 14 },
	magma_heart = { "Magma Heart", "material", "Rare", "heart", "red", "Beats twice a day. Lava Caverns.", 54 },
	circuit = { "Circuit Scrap", "material", "Common", "chip", "green", "Mostly working. Cyber City.", 16 },
	data_cell = { "Data Cell", "material", "Rare", "battery", "magenta", "Contains one very good secret. Cyber City.", 62 },
	cloud_thread = { "Cloud Thread", "material", "Common", "thread", "white", "Spun at altitude. Sky Temple.", 18 },
	storm_feather = { "Storm Feather", "material", "Rare", "feather", "yellow", "Hums before rain. Sky Temple.", 70 },
	shade_silk = { "Shade Silk", "material", "Common", "thread", "purple", "Only visible from the side. Shadow Realm.", 20 },
	night_pearl = { "Night Pearl", "material", "Rare", "orb", "navy", "Darkness with a polish. Shadow Realm.", 80 },
	star_grit = { "Star Grit", "material", "Common", "dust", "violet", "Gets everywhere. Cosmic Dimension.", 22 },
	cosmic_crystal = { "Cosmic Crystal", "material", "Rare", "gem", "pink", "Refracts tomorrow. Cosmic Dimension.", 92 },
	boss_sigil = { "Boss Sigil", "material", "Epic", "sigil", "red", "Proof of a very bad day for someone large.", 60 },
	-- evolution materials, one per family
	trophy_shard = { "Trophy Shard", "evolution", "Rare", "trophy", "gold", "Evolves Athletics characters. Desert Ruins, Cyber City.", 40 },
	viral_spark = { "Viral Spark", "evolution", "Rare", "spark", "pink", "Evolves Media characters. Frozen Kingdom, Cyber City.", 40 },
	iron_badge = { "Iron Badge", "evolution", "Rare", "badge", "silver", "Evolves Civic characters. Ancient Castle, Sky Temple.", 40 },
	myth_ember = { "Myth Ember", "evolution", "Rare", "flame", "orange", "Evolves Legends characters. Haunted Crypt, Shadow Realm.", 40 },
	primal_fang = { "Primal Fang", "evolution", "Rare", "fang", "cream", "Evolves Wilds characters. Forgotten Forest, Sky Temple.", 40 },
	quantum_chip = { "Quantum Chip", "evolution", "Rare", "chip", "cyan", "Evolves Future characters. Lava Caverns, Cosmic Dimension.", 40 },
	-- consumables
	tome_small = { "Training Notes", "consumable", "Common", "scroll", "cream", "Gives a character 150 XP.", 10, { xp = 150 } },
	tome_large = { "Training Manual", "consumable", "Rare", "book", "blue", "Gives a character 900 XP.", 50, { xp = 900 } },
	tome_grand = { "Master's Codex", "consumable", "Epic", "book", "purple", "Gives a character 5,000 XP.", 240, { xp = 5000 } },
	potion_might = { "Might Potion", "consumable", "Uncommon", "potion", "red", "Drink before a dungeon: team deals 12% more damage for the run.", 25, { run = "always: dmg 12" } },
	potion_stone = { "Stone Potion", "consumable", "Uncommon", "potion", "slate", "Drink before a dungeon: team takes 12% less damage for the run.", 25, { run = "always: taken -12" } },
	potion_luck = { "Lucky Potion", "consumable", "Rare", "potion", "lime", "Drink before a dungeon: 25% more loot luck for the run.", 40, { run = "always: loot 25" } },
	-- keys
	rift_key = { "Rift Key", "key", "Epic", "key", "violet", "Opens one Nightmare dungeon run. Dropped by Expert bosses, or crafted.", 100 },
	-- treasures: made to be sold, or kept for the shelf
	cracked_teacup = { "Cracked Teacup", "treasure", "Common", "cup", "white", "The set is complete, except for all the others.", 40 },
	brass_compass = { "Brass Compass", "treasure", "Uncommon", "compass", "gold", "Points at regret.", 90 },
	painted_mask = { "Painted Mask", "treasure", "Rare", "mask", "red", "Different expression every morning.", 220 },
	jade_frog = { "Jade Frog", "treasure", "Rare", "frog", "green", "Croaks at liars.", 260 },
	ghost_ship = { "Ship in a Bottle", "treasure", "Epic", "bottle", "sky", "The crew waves if you tilt it.", 600 },
	first_coin = { "The First Coin", "treasure", "Legendary", "coin", "gold", "Heads on both sides. Nobody has asked why.", 1800 },
	moon_music_box = { "Moon Music Box", "treasure", "Legendary", "box", "navy", "Plays the tide.", 2200 },
	forgotten_relic = { "Forgotten Relic", "treasure", "Mythic", "idol", "violet", "You had it a second ago.", 6000 },
}

local Materials = { byId = {} :: { [string]: any }, order = {} :: { string }, treasures = {} :: { string } }
for id, m in list do
	Materials.byId[id] = { id = id, name = m[1], kind = m[2], rarity = m[3], icon = m[4], color = m[5], desc = m[6], sell = m[7], use = m[8] }
	table.insert(Materials.order, id)
	if m[2] == "treasure" then
		table.insert(Materials.treasures, id)
	end
end
table.sort(Materials.order)
table.sort(Materials.treasures)

function Materials.get(id: string): any
	return Materials.byId[id]
end

return Materials
