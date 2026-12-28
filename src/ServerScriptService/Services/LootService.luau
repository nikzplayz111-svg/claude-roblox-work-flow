--!strict
-- Drop tables. Rolls only; EconomyService hands the results out.
local RS = game:GetService("ReplicatedStorage")
local Items = require(RS.ItemData.Items)
local Materials = require(RS.ItemData.Materials)
local Brews = require(RS.ItemData.Brews)
local Dungeons = require(RS.DungeonData.Dungeons)
local Config = require(RS.Shared.Config)
local Rarity = require(RS.Shared.Rarity)
local Rng = require(RS.Shared.Rng)

local Loot = { XP_SHARE = 0.1 }
local rng = Random.new()

-- shift tilts the table towards rarer results; floor removes tiers below it.
function Loot.rarity(shift: number, floor: string?): string
	return Rng.weighted(rng, Rarity.gearWeights(shift, floor))
end

function Loot.gear(dungeonId: string, shift: number, slot: string?, floor: string?): any
	local s = slot or Rng.pick(rng, Items.slots)
	local id = Rng.pick(rng, Items.basesBySlot[s]) .. "." .. Rng.pick(rng, Items.originsByDungeon[dungeonId]) .. "." .. Rng.pick(rng, Items.powersBySlot[s])
	return { id = id, r = Loot.rarity(shift, floor) }
end

local SHARE = { battle = 0.6, elite = 1, treasure = 0.8, boss = 2 }
local GEAR_CHANCE = { battle = 0.22, elite = 0.55, treasure = 0.75, boss = 1 }

-- mods: { loot, coins, xp } percentages from traits, gear and blessings; coinsX, xpX and
-- tokensX multiply the result (passes, ironman)
function Loot.room(dungeon: any, difficulty: any, kind: string, mods: any): any
	local luck = 1 + math.clamp(mods.loot, 0, 150) / 100 + (difficulty.bonus or 0)
	local out = { coins = 0, xp = 0, tokens = 0, essence = 0, mats = {}, items = {} }
	local function mat(id: string, n: number)
		out.mats[id] = (out.mats[id] or 0) + n
	end
	local function chance(p: number): boolean
		return rng:NextNumber() < p * luck
	end
	local share = SHARE[kind]
	out.coins = math.floor(dungeon.coins * difficulty.reward * share * (1 + mods.coins / 100) * (mods.coinsX or 1) * rng:NextNumber(0.9, 1.1))
	local level = dungeon.level + difficulty.levels
	out.xp = kind ~= "treasure" and math.floor((14 + Config.xpForLevel(level) * Loot.XP_SHARE) * share * (1 + mods.xp / 100) * (mods.xpX or 1)) or 0

	mat(dungeon.mats[1], rng:NextInteger(1, 2) + (kind == "boss" and 2 or 0) + difficulty.i - 1)
	if chance(kind == "battle" and 0.2 or 0.55) then
		mat(dungeon.mats[2], 1 + (kind == "boss" and 1 or 0))
	end
	if kind == "boss" or (kind == "elite" and chance(0.35)) then
		mat(Rng.pick(rng, dungeon.evo), kind == "boss" and rng:NextInteger(1, 2) + math.floor(difficulty.i / 2) or 1)
	end
	-- exact copies of a hero are rare with this many people, so Essence has to come from play
	if kind == "boss" or kind == "elite" then
		out.essence = math.floor((kind == "boss" and 4 + dungeon.i * 1.5 or 1 + dungeon.i * 0.5) * (1 + 0.5 * (difficulty.i - 1)))
	end
	-- deep in the infinity dungeon the chance passes 100%, which means more than one drop
	local drops = difficulty.bonus and GEAR_CHANCE[kind] * luck or chance(GEAR_CHANCE[kind]) and 1 or 0
	while rng:NextNumber() < drops do
		drops -= 1
		local item = Loot.gear(dungeon.id, difficulty.rarityShift + (kind == "boss" and 0.9 or kind == "elite" and 0.4 or 0))
		-- lifted to the minimum afterwards, so a promise does not raise the odds of the very top
		if kind == "boss" and difficulty.bossGear and Rarity.index(item.r) < Rarity.index(difficulty.bossGear) then
			item.r = difficulty.bossGear
		end
		table.insert(out.items, item)
	end
	if kind == "boss" then
		out.tokens = math.max(math.floor((1 + difficulty.i + math.floor(difficulty.bonus or 0)) * (mods.tokensX or 1)), 1)
		mat("boss_sigil", difficulty.i >= 3 and 2 or 1)
		-- what the best recipes ask for
		if chance(0.1 * difficulty.i) then
			mat("mark_" .. dungeon.id, 1)
		end
		if difficulty.i >= 4 then
			mat("nightmare_shard", 1)
		end
		if chance(0.025 * difficulty.i) then
			table.insert(out.items, { id = Items.relicByDungeon[dungeon.id], r = Loot.rarity(1 + difficulty.i, "Epic") })
		end
		if difficulty.i == 3 and chance(0.4) then
			mat("rift_key", 1)
		end
	end
	if kind == "treasure" or kind == "boss" then
		if chance(0.35) then
			local roll = rng:NextInteger(1, 4)
			if roll == 1 then
				mat("tome_small", 1)
			elseif roll == 2 then
				mat("meal_" .. dungeon.id .. "_" .. Rng.pick(rng, Brews.dishes).key, 1)
			else
				-- a plain potion from this place or an earlier one
				local kinds = {}
				for _, kind in Brews.kinds do
					if kind.place <= dungeon.i then
						table.insert(kinds, kind.key)
					end
				end
				mat(Brews.id(Rng.pick(rng, kinds), nil, 1), 1)
			end
		end
		if chance(0.12) then
			local best = Rng.weighted(rng, (function()
				local list = {}
				for _, id in Materials.treasures do
					local i = Rarity.index(Materials.get(id).rarity)
					table.insert(list, { id, 1 / 2.4 ^ (i - 1) * (1 + 0.15 * dungeon.i * (i - 1)) })
				end
				return list
			end)())
			mat(best, 1)
		end
	end
	return out
end

return Loot
