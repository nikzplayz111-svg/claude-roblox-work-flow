--!strict
-- Dungeons, difficulties and blessings. Each dungeon needs the previous one cleared.
local Dungeons = {}

Dungeons.difficulties = {
	Normal = { i = 1, levels = 0, reward = 1, rarityShift = 0, rooms = { "battle", "battle", "treasure", "elite", "boss" }, color = 0x6BD66B },
	Advanced = { i = 2, levels = 9, reward = 1.9, rarityShift = 0.9, rooms = { "battle", "battle", "treasure", "elite", "battle", "boss" }, color = 0x4FA4F7 },
	Expert = { i = 3, levels = 19, reward = 3.2, rarityShift = 1.8, rooms = { "battle", "elite", "treasure", "battle", "elite", "boss" }, color = 0xB36BF2 },
	Nightmare = { i = 4, levels = 30, reward = 5.5, rarityShift = 3, rooms = { "elite", "battle", "treasure", "elite", "elite", "boss" }, color = 0xFF5C5C, key = "rift_key" },
} :: { [string]: any }
Dungeons.difficultyOrder = { "Normal", "Advanced", "Expert", "Nightmare" }

-- palette: sky, back, mid, floor, accent (hex). weather is a client particle style.
Dungeons.list = {
	{ id = "forest", name = "Forgotten Forest", level = 1, boss = "oldroot", elite = "bark_brute", foes = { "mossling", "thorn_wolf", "capspitter", "grove_shaman" }, mats = { "mossbark", "heartwood" }, evo = { "primal_fang" }, coins = 26,
		desc = "The trees moved in after everyone left.", palette = { 0x16302B, 0x1F4A3A, 0x2F6B45, 0x3E7A3F, 0xA5DB4B }, scenery = "trees", weather = "leaves" },
	{ id = "castle", name = "Ancient Castle", level = 5, boss = "hollow_king", elite = "portcullis", foes = { "rust_knight", "crossbow_guard", "stone_gargoyle", "court_hexer" }, mats = { "old_rivet", "royal_seal" }, evo = { "iron_badge" }, coins = 34,
		desc = "The guards were never told the war ended.", palette = { 0x1B1B33, 0x2E2E52, 0x46466E, 0x5A5570, 0xE8B923 }, scenery = "pillars", weather = "dust" },
	{ id = "crypt", name = "Haunted Crypt", level = 10, boss = "gravemother", elite = "tomb_warden", foes = { "bone_soldier", "weeping_shade", "crypt_spider", "candle_monk" }, mats = { "grave_dust", "soul_lantern" }, evo = { "myth_ember" }, coins = 44,
		desc = "Visiting hours are over, permanently.", palette = { 0x10151F, 0x1C2A33, 0x2C4148, 0x37464A, 0x6DB9F2 }, scenery = "graves", weather = "fog" },
	{ id = "desert", name = "Desert Ruins", level = 15, boss = "the_sphinx", elite = "obelisk", foes = { "dune_raider", "scarab_guard", "sand_viper", "sun_priest" }, mats = { "sun_shard", "scarab_eye" }, evo = { "trophy_shard" }, coins = 56,
		desc = "The sand is only borrowing the city.", palette = { 0xE0874A, 0xC96F3F, 0xD99A56, 0xE3B76E, 0x2F9E8F }, scenery = "ruins", weather = "dust" },
	{ id = "frozen", name = "Frozen Kingdom", level = 20, boss = "ice_queen", elite = "yeti", foes = { "ice_imp", "frost_wolf", "snow_witch", "glacier_knight" }, mats = { "frost_sliver", "frozen_core" }, evo = { "viral_spark" }, coins = 70,
		desc = "A palace that forgot how to be warm.", palette = { 0x24406E, 0x3B6AA0, 0x7FB4D9, 0xD5EAF5, 0x4FD6E0 }, scenery = "spikes", weather = "snow" },
	{ id = "lava", name = "Lava Caverns", level = 26, boss = "embermaw", elite = "magma_golem", foes = { "ember_slime", "ash_bat", "lava_mage", "forge_tender" }, mats = { "cinder", "magma_heart" }, evo = { "quantum_chip" }, coins = 86,
		desc = "Bring water. It will not help.", palette = { 0x1E0E14, 0x3B1519, 0x6B221C, 0x3A2428, 0xF0833A }, scenery = "spikes", weather = "embers" },
	{ id = "cyber", name = "Cyber City", level = 32, boss = "zero_day", elite = "mech_walker", foes = { "patrol_drone", "street_ronin", "riot_bot", "netrunner" }, mats = { "circuit", "data_cell" }, evo = { "trophy_shard", "viral_spark" }, coins = 104,
		desc = "The lights are on because nobody can find the switch.", palette = { 0x120B28, 0x26164D, 0x3D2272, 0x2B2B45, 0xFF4FD8 }, scenery = "towers", weather = "rain" },
	{ id = "sky", name = "Sky Temple", level = 38, boss = "tempest", elite = "thunder_statue", foes = { "gale_harpy", "temple_monk", "storm_caller", "cloud_keeper" }, mats = { "cloud_thread", "storm_feather" }, evo = { "iron_badge", "primal_fang" }, coins = 124,
		desc = "Mind the edge. There is a lot of it.", palette = { 0x5AA7E8, 0x8CC8F2, 0xD8EEFA, 0xF5E3BC, 0xF7D94C }, scenery = "pillars", weather = "clouds" },
	{ id = "shadow", name = "Shadow Realm", level = 45, boss = "nobody", elite = "dread_knight", foes = { "nightmare", "void_acolyte", "mimic", "gloom_eye" }, mats = { "shade_silk", "night_pearl" }, evo = { "myth_ember", "viral_spark" }, coins = 146,
		desc = "Everything here is the back of something else.", palette = { 0x0B0714, 0x1A1030, 0x2E1A4D, 0x231733, 0xA878F0 }, scenery = "graves", weather = "fog" },
	{ id = "cosmic", name = "Cosmic Dimension", level = 52, boss = "the_end", elite = "planet_eater", foes = { "star_jelly", "comet_hound", "null_sentinel", "astral_choir" }, mats = { "star_grit", "cosmic_crystal" }, evo = { "quantum_chip", "trophy_shard" }, coins = 170,
		desc = "The last place, for now.", palette = { 0x07071C, 0x14143D, 0x2C2470, 0x1D1D45, 0xF28CB8 }, scenery = "crystals", weather = "stars" },
} :: { any }

Dungeons.byId = {} :: { [string]: any }
for i, d in Dungeons.list do
	d.i = i
	Dungeons.byId[d.id] = d
end

-- Blessings offered between rooms. They last for the run.
Dungeons.boons = {
	{ id = "fury", name = "Fury", icon = "sword", color = "red", hooks = "always: dmg 14" },
	{ id = "stoneskin", name = "Stoneskin", icon = "shield", color = "slate", hooks = "always: taken -12" },
	{ id = "quickstep", name = "Quickstep", icon = "boots", color = "sky", hooks = "always: spd 14" },
	{ id = "keen_eye", name = "Keen Eye", icon = "gem", color = "yellow", hooks = "always: crit 12, cdmg 20" },
	{ id = "deep_well", name = "Deep Well", icon = "battery", color = "blue", hooks = "always: regen 30" },
	{ id = "vitality", name = "Vitality", icon = "heart", color = "pink", hooks = "always: hp 16" },
	{ id = "vampirism", name = "Vampirism", icon = "fang", color = "crimson", hooks = "onhit 20% > self:heal 0.4" },
	{ id = "kindling", name = "Kindling", icon = "flame", color = "orange", hooks = "onhit 15% > enemy:burn 0.18/4" },
	{ id = "overture", name = "Overture", icon = "spark", color = "violet", hooks = "onstart > self:energy 45" },
	{ id = "bulwark", name = "Bulwark", icon = "plate", color = "silver", hooks = "onstart > self:shield 1.2" },
	{ id = "prospector", name = "Prospector", icon = "coin", color = "gold", hooks = "always: coins 35" },
	{ id = "scavenger", name = "Scavenger", icon = "box", color = "lime", hooks = "always: loot 20" },
	{ id = "giantbane", name = "Giantbane", icon = "axe", color = "amber", hooks = "vsboss: dmg 24" },
	{ id = "mercy", name = "Mercy", icon = "potion", color = "mint", heal = 0.45, text = "Heals the whole team for 45% HP now, and stands the fallen back up at 30%." },
} :: { any }

function Dungeons.get(id: string): any
	return Dungeons.byId[id]
end

-- cleared: { [dungeonId]: highest cleared difficulty index }
function Dungeons.isUnlocked(cleared: { [string]: number }, id: string, difficulty: string): boolean
	local d = Dungeons.byId[id]
	local diff = Dungeons.difficulties[difficulty]
	if not d or not diff then
		return false
	end
	if d.i > 1 and (cleared[Dungeons.list[d.i - 1].id] or 0) < 1 then
		return false
	end
	return (cleared[id] or 0) >= diff.i - 1
end

return Dungeons
