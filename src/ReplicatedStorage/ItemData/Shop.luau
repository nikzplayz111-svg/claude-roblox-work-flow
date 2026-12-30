--!strict
-- Shop offers. The daily shelf is seeded by player and day, so server and client agree
-- on it without sending anything.
local RS = game:GetService("ReplicatedStorage")
local Items = require(script.Parent.Items)
local Materials = require(script.Parent.Materials)
local Dungeons = require(RS.DungeonData.Dungeons)
local Categories = require(RS.CharacterData.Categories)
local Rng = require(RS.Shared.Rng)

local Shop = { list = {} :: { any }, byId = {} :: { [string]: any } }

local function add(id: string, tab: string, icon: string, color: string, name: string, cost: any, give: any)
	local o = { id = id, tab = tab, icon = icon, color = color, name = name, cost = cost, give = give }
	table.insert(Shop.list, o)
	Shop.byId[id] = o
end

for _, fam in Categories.familyOrder do
	local m = Materials.get(Categories.families[fam].material)
	if Shop.byId["t_" .. m.id] then
		continue -- Media and Anime share one
	end
	add("t_" .. m.id, "Tokens", m.icon, m.color, "2 " .. m.name, { tokens = 5 }, { [m.id] = 2 })
end
add("t_sigil", "Tokens", "sigil", "red", "Boss Sigil", { tokens = 6 }, { boss_sigil = 1 })
add("t_key", "Tokens", "key", "violet", "Rift Key", { tokens = 18 }, { rift_key = 1 })
add("t_tome", "Tokens", "book", "blue", "Training Manual", { tokens = 4 }, { tome_large = 1 })
-- Swaps. A gem must always cost more coins than it can be swapped back for, or players could
-- make coins out of nothing (there is a check for that in Tests).
add("s_gems1", "Swap", "gem", "cyan", "10 Gems", { coins = 1200 }, { gems = 10 })
add("s_gems2", "Swap", "gem", "cyan", "55 Gems", { coins = 6000 }, { gems = 55 })
add("s_gems3", "Swap", "gem", "cyan", "200 Gems", { coins = 20000 }, { gems = 200 })
add("g_coins1", "Swap", "coin", "gold", "600 Coins", { gems = 10 }, { coins = 600 })
add("g_coins2", "Swap", "coin", "gold", "4,000 Coins", { gems = 55 }, { coins = 4000 })
add("g_coins3", "Swap", "coin", "gold", "16,000 Coins", { gems = 200 }, { coins = 16000 })
add("g_essence", "Goods", "spark", "violet", "60 Essence", { gems = 15 }, { essence = 60 })
add("g_codex", "Goods", "book", "purple", "Master's Codex", { gems = 25 }, { tome_grand = 1 })
add("c_notes", "Goods", "scroll", "cream", "3 Training Notes", { coins = 240 }, { tome_small = 3 })
add("c_might", "Goods", "potion", "red", "Might Potion", { coins = 160 }, { potion_might = 1 })
add("c_stone", "Goods", "potion", "slate", "Stone Potion", { coins = 160 }, { potion_stone = 1 })
add("c_luck", "Goods", "potion", "lime", "Luck Potion", { coins = 300 }, { potion_luck = 1 })

function Shop.today(): number
	return math.floor(workspace:GetServerTimeNow() / 86400)
end

function Shop.shelf(userId: number, day: number, cleared: { [string]: number }): { any }
	local best = Dungeons.list[1]
	for _, d in Dungeons.list do
		if (cleared[d.id] or 0) >= 1 then
			best = d
		end
	end
	local out = {}
	for i = 1, 4 do
		local rng = Rng.from("shelf/" .. userId .. "/" .. day .. "/" .. i .. "/" .. best.id)
		local slot = Rng.pick(rng, Items.slots)
		local rarity = Rng.weighted(rng, { { "Uncommon", 40 }, { "Rare", 36 }, { "Epic", 19 }, { "Legendary", 5 } })
		local item = { id = Rng.pick(rng, Items.basesBySlot[slot]) .. "." .. Rng.pick(rng, Items.originsByDungeon[best.id]) .. "." .. Rng.pick(rng, Items.powersBySlot[slot]), r = rarity, lv = 0 }
		table.insert(out, { item = item, price = Items.sellValue(item) * 6 })
	end
	return out
end

return Shop
