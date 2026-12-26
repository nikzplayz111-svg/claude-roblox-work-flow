--!strict
-- Crafting recipes. Gear and conversion recipes are derived from dungeon data, so a new
-- dungeon gets its recipes automatically; special recipes are listed by hand.
-- { id, name, tab, icon, color, mats = {id=n}, coins, essence?, unlock?, out }
-- out: { mat, n } or { gear = slot, dungeon, floor = rarity } or { relic = id }
local RS = game:GetService("ReplicatedStorage")
local Dungeons = require(RS.DungeonData.Dungeons)
local Items = require(script.Parent.Items)
local Materials = require(script.Parent.Materials)

local Recipes = { list = {} :: { any }, byId = {} :: { [string]: any }, tabs = { "Gear", "Relics", "Evolution", "Supplies" } }

local function add(r: any)
	table.insert(Recipes.list, r)
	Recipes.byId[r.id] = r
end

local SLOT_ICON = { Weapon = "sword", Helmet = "helm", Armor = "plate", Boots = "boots", Charm = "ring" }

for _, d in Dungeons.list do
	local common, rare = d.mats[1], d.mats[2]
	for _, slot in Items.slots do
		add({ id = "gear_" .. d.id .. "_" .. slot:lower(), name = d.name .. " " .. slot, tab = "Gear", icon = SLOT_ICON[slot], color = Materials.get(common).color,
			desc = "Forge a " .. (slot == "Armor" and "suit of armor" or slot == "Boots" and "pair of boots" or slot:lower()) .. " from " .. d.name .. ", Rare or better.", mats = { [common] = 8, [rare] = 2 }, coins = 60 + 45 * d.i, unlock = d.id,
			out = { gear = slot, dungeon = d.id, floor = "Rare" } })
	end
	local relic = Items.relicByDungeon[d.id]
	add({ id = "relic_" .. d.id, name = Items.get(relic).name, tab = "Relics", icon = Items.get(relic).icon, color = Items.get(relic).color,
		desc = "Reforge the relic of " .. d.name .. ", always Legendary.", mats = { [rare] = 12, boss_sigil = 6 }, coins = 900 + 500 * d.i, unlock = d.id, out = { relic = relic } })
	add({ id = "refine_" .. d.id, name = "Refine " .. Materials.get(rare).name, tab = "Supplies", icon = Materials.get(rare).icon, color = Materials.get(rare).color,
		desc = "Compress common finds into the good stuff.", mats = { [common] = 6 }, coins = 15 * d.i, unlock = d.id, out = { mat = rare, n = 1 } })
	for _, evo in d.evo do
		local m = Materials.get(evo)
		local id = "evo_" .. evo
		if not Recipes.byId[id] then
			add({ id = id, name = m.name, tab = "Evolution", icon = m.icon, color = m.color, desc = m.desc, mats = { [rare] = 2 }, coins = 80 + 30 * d.i, essence = 6, unlock = d.id, out = { mat = evo, n = 2 } })
		end
	end
end

add({ id = "tome_small", name = "Training Notes", tab = "Supplies", icon = "scroll", color = "cream", desc = "Bottled experience: 150 XP.", mats = {}, coins = 60, essence = 3, out = { mat = "tome_small", n = 1 } })
add({ id = "tome_large", name = "Training Manual", tab = "Supplies", icon = "book", color = "blue", desc = "900 XP, with diagrams.", mats = { tome_small = 4 }, coins = 120, essence = 5, out = { mat = "tome_large", n = 1 } })
add({ id = "tome_grand", name = "Master's Codex", tab = "Supplies", icon = "book", color = "purple", desc = "5,000 XP and a stern look.", mats = { tome_large = 4, boss_sigil = 1 }, coins = 500, essence = 15, out = { mat = "tome_grand", n = 1 } })
add({ id = "potion_might", name = "Might Potion", tab = "Supplies", icon = "potion", color = "red", desc = Materials.get("potion_might").desc, mats = { mossbark = 5, heartwood = 1 }, coins = 40, unlock = "forest", out = { mat = "potion_might", n = 1 } })
add({ id = "potion_stone", name = "Stone Potion", tab = "Supplies", icon = "potion", color = "slate", desc = Materials.get("potion_stone").desc, mats = { old_rivet = 5, royal_seal = 1 }, coins = 40, unlock = "castle", out = { mat = "potion_stone", n = 1 } })
add({ id = "potion_luck", name = "Lucky Potion", tab = "Supplies", icon = "potion", color = "lime", desc = Materials.get("potion_luck").desc, mats = { grave_dust = 6, soul_lantern = 2 }, coins = 90, unlock = "crypt", out = { mat = "potion_luck", n = 1 } })
add({ id = "rift_key", name = "Rift Key", tab = "Supplies", icon = "key", color = "violet", desc = "One Nightmare run, if you insist.", mats = { boss_sigil = 4 }, coins = 400, essence = 20, unlock = "forest", out = { mat = "rift_key", n = 1 } })

return Recipes
