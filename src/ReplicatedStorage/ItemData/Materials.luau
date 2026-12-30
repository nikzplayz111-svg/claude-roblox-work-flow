--!strict
-- Stackable things: crafting materials, evolution materials, consumables, keys, treasures.
-- Ingots, boss marks, potions and meals are made from the lists of dungeons and brews below.
-- key = { name, kind, rarity, icon, colour, description, sell, use? }
local RS = game:GetService("ReplicatedStorage")
local Dungeons = require(RS.DungeonData.Dungeons)
local Enemies = require(RS.DungeonData.Enemies)
local Brews = require(script.Parent.Brews)
local ItemText = require(script.Parent.ItemText)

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
	sea_glass = { "Sea Glass", "material", "Common", "shard", "mint", "It used to be a window. Sunken City.", 24 },
	black_pearl = { "Black Pearl", "material", "Rare", "orb", "black", "The oyster did not give it up gladly. Sunken City.", 104 },
	brass_cog = { "Brass Cog", "material", "Common", "gear", "gold", "Fits everything, except the thing you need. Clockwork Town.", 26 },
	steel_spring = { "Steel Spring", "material", "Rare", "ring", "slate", "Point it away from your face. Clockwork Town.", 116 },
	toy_block = { "Toy Block", "material", "Common", "box", "red", "Hurts more than a sword when you step on it. Lost Toy Box.", 28 },
	glass_eye = { "Glass Eye", "material", "Rare", "eye", "blue", "One size fits all dolls. Lost Toy Box.", 128 },
	tent_cloth = { "Tent Cloth", "material", "Common", "banner", "crimson", "Smells of popcorn and lions. Night Circus.", 30 },
	silver_ticket = { "Silver Ticket", "material", "Rare", "scroll", "silver", "Admits one. It does not say one what. Night Circus.", 140 },
	rock_sugar = { "Rock Sugar", "material", "Common", "rock", "pink", "Mined by hand, eaten on the way out. Sugar Mountain.", 32 },
	dark_chocolate = { "Dark Chocolate", "material", "Rare", "heart", "brown", "Ninety-nine percent. It bites back. Sugar Mountain.", 152 },
	old_bone = { "Old Bone", "material", "Common", "fang", "cream", "Older than every king put together. Dinosaur Valley.", 34 },
	amber_drop = { "Amber Drop", "material", "Rare", "gem", "amber", "There is a mosquito in it. It looks angry. Dinosaur Valley.", 164 },
	ship_rope = { "Ship Rope", "material", "Common", "thread", "tan", "Tied in a knot nobody can undo. Pirate Sea.", 36 },
	gold_tooth = { "Gold Tooth", "material", "Rare", "fang", "gold", "The captain wants it back. Pirate Sea.", 176 },
	clay_shard = { "Flowerpot Shard", "material", "Common", "shard", "rust", "From a pot as big as a church. Giant's Garden.", 38 },
	dew_drop = { "Dew Drop", "material", "Rare", "flask", "sky", "Heavy as a bucket, and still round. Giant's Garden.", 188 },
	bent_nail = { "Bent Nail", "material", "Common", "javelin", "rust", "Somebody missed. Scrap Planet.", 40 },
	copper_coil = { "Copper Coil", "material", "Rare", "belt", "orange", "Everyone on this planet steals it. Scrap Planet.", 200 },
	dragon_scale = { "Dragon Scale", "material", "Common", "shell", "crimson", "They shed. Do not ask where. Dragon Peaks.", 42 },
	dragon_tear = { "Dragon Tear", "material", "Rare", "orb", "cyan", "They only cry at weddings. Dragon Peaks.", 212 },
	marble_chip = { "Marble Chip", "material", "Common", "rock", "white", "Part of a nose. Hall of the Old Gods.", 44 },
	god_blood = { "Blood of a God", "material", "Rare", "flask", "gold", "Gold, warm, and offended. Hall of the Old Gods.", 224 },
	first_brick = { "First Brick", "material", "Common", "runestone", "crimson", "Everything else was put on top of this one. Bottom of the Dungeon.", 46 },
	dungeon_heart = { "Beating Stone", "material", "Rare", "heart", "magenta", "Hold it to a wall and the wall answers. Bottom of the Dungeon.", 240 },
	boss_sigil = { "Boss Sigil", "material", "Epic", "sigil", "red", "Proof that you beat a boss. Goes into Epic gear and better.", 60 },
	-- evolution materials, one per family
	trophy_shard = { "Trophy Shard", "evolution", "Rare", "trophy", "gold", "Heroes of the Athletics family need it to evolve.", 40 },
	viral_spark = { "Viral Spark", "evolution", "Rare", "spark", "pink", "Heroes of the Media and Anime families need it to evolve.", 40 },
	iron_badge = { "Iron Badge", "evolution", "Rare", "badge", "silver", "Heroes of the Civic family need it to evolve.", 40 },
	myth_ember = { "Myth Ember", "evolution", "Rare", "flame", "orange", "Heroes of the Legends family need it to evolve.", 40 },
	primal_fang = { "Primal Fang", "evolution", "Rare", "fang", "cream", "Heroes of the Wilds family need it to evolve.", 40 },
	quantum_chip = { "Quantum Chip", "evolution", "Rare", "chip", "cyan", "Heroes of the Future family need it to evolve.", 40 },
	-- consumables
	tome_small = { "Training Notes", "consumable", "Common", "scroll", "cream", "Gives one hero 150 XP. Use it on the hero's Grow page.", 10, { xp = 150 } },
	tome_large = { "Training Manual", "consumable", "Rare", "book", "blue", "Gives one hero 900 XP. Use it on the hero's Grow page.", 50, { xp = 900 } },
	tome_grand = { "Master's Codex", "consumable", "Epic", "book", "purple", "Gives one hero 5,000 XP. Use it on the hero's Grow page.", 240, { xp = 5000 } },
	tome_life = { "Book of a Lifetime", "consumable", "Legendary", "book", "gold", "Gives one hero 25,000 XP. Use it on the hero's Grow page.", 900, { xp = 25000 } },
	tome_master = { "The Whole Library", "consumable", "Mythic", "book", "crimson", "Gives one hero 120,000 XP. Use it on the hero's Grow page.", 5000, { xp = 120000 } },
	-- keys
	rift_key = { "Rift Key", "key", "Epic", "key", "violet", "Opens one Nightmare dungeon run. Dropped by Expert bosses, or crafted.", 100 },
	nightmare_shard = { "Nightmare Shard", "material", "Mythic", "shard", "magenta", "Only Nightmare bosses drop it. The best gear cannot be made without.", 400 },
	-- what jokes are made of
	duct_tape = { "Duct Tape", "material", "Common", "tape", "silver", "Fixes anything once. Holds joke items together.", 1 },
	googly_eyes = { "Googly Eyes", "material", "Rare", "eyes", "white", "Now it looks back at you.", 12 },
	glitter = { "Glitter", "material", "Epic", "dust", "pink", "It never comes off. Never.", 60 },
	-- what wonders are built around
	wonder_core = { "Wonder Core", "material", "Mythic", "spark", "magenta", "It is warm, and it hums. Every wonder is built around these.", 900 },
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

-- What the finds of a dungeon are for. The screens add where they are found.
for _, d in Dungeons.list do
	for i, use in { "Goes into Common and Uncommon gear of that place, and into its ingots.", "Goes into the better gear of that place, from Uncommon on." } do
		local m = list[d.mats[i] ]
		local text = m[6] :: string
		local tail = " " .. d.name .. "."
		if text:sub(-#tail) == tail then
			text = text:sub(1, -#tail - 1)
		end
		m[6] = text .. " " .. use
	end
end

-- What the smith makes in three steps on the way to good gear, and the mark of each boss.
local SHORT = { "Forest", "Castle", "Crypt", "Desert", "Frozen", "Lava", "Cyber", "Sky", "Shadow", "Cosmic" }
for i, d in Dungeons.list do
	local common, rare = list[d.mats[1] ], list[d.mats[2] ]
	local worth = 8 * (common[7] :: number) + (rare[7] :: number)
	local short = d.short or SHORT[i]
	list["ingot_" .. d.id] = { short .. " Ingot", "material", "Uncommon", "ingot", common[5], "Pressed from " .. common[1] .. ". Goes into Rare gear.", math.floor(worth * 0.5) }
	list["ingot_" .. d.id .. "_2"] = { "Fine " .. short .. " Ingot", "material", "Epic", "ingot", rare[5], "Three ingots folded into one. Goes into Epic gear.", math.floor(worth * 1.6) }
	list["ingot_" .. d.id .. "_3"] = { "Perfect " .. short .. " Ingot", "material", "Legendary", "ingot", "gold", "The best metal " .. d.name .. " can give. Goes into Legendary gear and better.", math.floor(worth * 6.5) }
	local boss = Enemies.get(d.boss).name:match("^[^,]+") :: string
	list["mark_" .. d.id] = { "Mark of " .. (boss:gsub("^The ", "the ")), "material", "Legendary", "skull", rare[5], boss .. " in " .. d.name .. " drops it now and then, more often on harder difficulties.", 180 + 30 * i }
end

-- Potions: every kind in five strengths, then every pair.
local SINGLE = { "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
local MIXED = { "Rare", "Epic", "Legendary", "Mythic", "Divine" }
local PRICE = { 12, 30, 80, 220, 650 }
local extra: { [string]: any } = {}
for s, word in Brews.STRENGTHS do
	for i, a in Brews.kinds do
		local id = Brews.id(a.key, nil, s)
		list[id] = { word .. a.name .. " Potion", "consumable", SINGLE[s], "potion", a.color, ItemText.potion[a.key] .. " Drink it before a dungeon. It lasts one run.", PRICE[s], { run = Brews.effect(a, s), slot = "potion" } }
		extra[id] = { a = a, strength = s }
		for j = i + 1, #Brews.kinds do
			local b = Brews.kinds[j]
			id = Brews.id(a.key, b.key, s)
			list[id] = { word .. a.name .. " and " .. b.name .. " Potion", "consumable", MIXED[s], "flask", a.color, a.name .. " and " .. b.name .. " in one bottle, so you get both. Drink it before a dungeon. It lasts one run.", PRICE[s] * 2, { run = Brews.effect(a, s) .. " & " .. Brews.effect(b, s), slot = "potion" } }
			extra[id] = { a = a, b = b, strength = s }
		end
	end
end
local MEAL = { "Common", "Common", "Uncommon", "Uncommon", "Rare", "Rare", "Rare", "Epic", "Epic", "Epic" }
for i, d in Dungeons.list do
	for _, dish in Brews.dishes do
		local id = "meal_" .. d.id .. "_" .. dish.key
		list[id] = { Brews.foods[i] .. " " .. dish.name, "consumable", MEAL[i] or i <= 16 and "Epic" or "Legendary", dish.icon, dish.color, ItemText.dish[dish.key] .. " Eat it before a dungeon. It lasts one run, and you can drink a potion too.", 10 + 5 * i, { run = Brews.dish(dish, i), slot = "meal" } }
		extra[id] = { place = i, dish = dish }
	end
end

local Materials = { byId = {} :: { [string]: any }, order = {} :: { string }, treasures = {} :: { string }, brew = extra }
for id, m in list do
	Materials.byId[id] = { id = id, name = m[1], kind = m[2], rarity = m[3], icon = m[4], color = m[5], desc = m[6], sell = m[7], use = m[8] }
	table.insert(Materials.order, id)
	if m[2] == "treasure" then
		Materials.byId[id].desc ..= " No recipe needs it, so sell it or keep it."
		table.insert(Materials.treasures, id)
	end
end
table.sort(Materials.order)
table.sort(Materials.treasures)

function Materials.get(id: string): any
	return Materials.byId[id]
end

return Materials
