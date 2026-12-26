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
	add("t_" .. m.id, "Tokens", m.icon, m.color, "2 " .. m.name, { tokens = 5 }, { [m.id] = 2 })
end
add("t_sigil", "Tokens", "sigil", "red", "Boss Sigil", { tokens = 6 }, { boss_sigil = 1 })
add("t_key", "Tokens", "key", "violet", "Rift Key", { tokens = 18 }, { rift_key = 1 })
add("t_tome", "Tokens", "book", "blue", "Training Manual", { tokens = 4 }, { tome_large = 1 })
add("g_coins1", "Gems", "coin", "gold", "600 Coins", { gems = 10 }, { coins = 600 })
add("g_coins2", "Gems", "coin", "gold", "4,000 Coins", { gems = 55 }, { coins = 4000 })
add("g_essence", "Gems", "spark", "violet", "60 Essence", { gems = 15 }, { essence = 60 })
add("g_codex", "Gems", "book", "purple", "Master's Codex", { gems = 25 }, { tome_grand = 1 })
add("c_notes", "Coins", "scroll", "cream", "3 Training Notes", { coins = 240 }, { tome_small = 3 })
add("c_might", "Coins", "potion", "red", "Might Potion", { coins = 160 }, { potion_might = 1 })
add("c_stone", "Coins", "potion", "slate", "Stone Potion", { coins = 160 }, { potion_stone = 1 })
add("c_luck", "Coins", "potion", "lime", "Lucky Potion", { coins = 300 }, { potion_luck = 1 })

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
