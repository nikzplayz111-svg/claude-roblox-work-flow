--!strict
-- Rolls the drops. How often things drop is in ItemData.Drops; EconomyService hands them out.
local RS = game:GetService("ReplicatedStorage")
local Items = require(RS.ItemData.Items)
local Brews = require(RS.ItemData.Brews)
local Drops = require(RS.ItemData.Drops)
local Specials = require(RS.ItemData.Specials)
local Dungeons = require(RS.DungeonData.Dungeons)
local Config = require(RS.Shared.Config)
local Rarity = require(RS.Shared.Rarity)
local Rng = require(RS.Shared.Rng)

local Loot = { XP_SHARE = 0.1, TRIES = 8 }
local rng = Random.new()

-- shift tilts the table towards rarer results; floor removes tiers below it.
function Loot.rarity(shift: number, floor: string?): string
	return Rng.weighted(rng, Rarity.gearWeights(shift, floor))
end

-- fit (Fit.scorer) makes most pieces suit the team. The kind of gear and the rarity are rolled
-- first and never touched by it, so the odds in the LOOT window stay exactly true.
function Loot.gear(dungeonId: string, shift: number, slot: string?, floor: string?, fit: any?): any
	local s = slot or Rng.pick(rng, Items.slots)
	local rarity = Loot.rarity(shift, floor)
	local function any(): any
		local id = Rng.pick(rng, Items.basesBySlot[s]) .. "." .. Rng.pick(rng, Items.originsByDungeon[dungeonId]) .. "." .. Rng.pick(rng, Items.powersBySlot[s])
		return { id = id, r = rarity }
	end
	local best = any()
	if fit and rng:NextNumber() < Drops.FITS then
		local most = fit(best) or -math.huge
		for _ = 2, Loot.TRIES do
			local other = any()
			local gain = fit(other) or -math.huge
			if gain > most then
				best, most = other, gain
			end
		end
	end
	return best
end

-- The same, lifted to the minimum afterwards, so a promise does not raise the odds of the very top.
function Loot.atLeast(dungeonId: string, shift: number, least: string, fit: any?): any
	local item = Loot.gear(dungeonId, shift, nil, nil, fit)
	if Rarity.index(item.r) < Rarity.index(least) then
		item.r = least
	end
	return item
end

local SHARE = { battle = 0.6, elite = 1, treasure = 0.8, boss = 2 }

-- A special piece of this dungeon, in one of its versions, never worse than least.
function Loot.find(dungeon: any, shift: number, least: string?): any
	local thing, rarity = Rng.pick(rng, Drops.finds(dungeon)), Loot.rarity(shift)
	if least and Rarity.index(rarity) < Rarity.index(least) then
		rarity = least
	end
	return { id = Specials.id(thing, Rng.pick(rng, Drops.versions[rarity])), r = rarity }
end

-- One of the 8 uniques of a dungeon or raid, or nearly always nothing. Rolled once for every win.
function Loot.unique(home: string, mods: any): any
	local list = Specials.uniquesOf[home]
	if list and rng:NextNumber() < Drops.UNIQUE * #list * (1 + math.clamp(mods.loot, 0, 150) / 100) then
		local one = Rng.pick(rng, list)
		return { id = one.id, r = one.rarity }
	end
	return nil
end

-- mods: { loot, coins, xp } percentages from traits, gear and blessings; coinsX, xpX and
-- tokensX multiply the result (passes, ironman); fit makes the gear suit the team
function Loot.room(dungeon: any, difficulty: any, kind: string, mods: any): any
	local luck = 1 + math.clamp(mods.loot, 0, 150) / 100 + (difficulty.bonus or 0)
	local out = { coins = 0, xp = 0, tokens = 0, essence = 0, mats = {}, items = {} }
	-- hidden dungeons drop what their land drops, and more of one thing
	local land, pay = dungeon.land or dungeon.id, dungeon.pay or {}
	local function mat(id: string, n: number)
		out.mats[id] = (out.mats[id] or 0) + n
	end
	local function chance(p: number): boolean
		return rng:NextNumber() < p * luck
	end
	local share = SHARE[kind]
	out.coins = math.floor(dungeon.coins * difficulty.reward * (difficulty.coins or 1) * share * (pay.coins or 1) * (1 + mods.coins / 100) * (mods.coinsX or 1) * rng:NextNumber(0.9, 1.1))
	local level = Dungeons.levelOf(dungeon, difficulty)
	out.xp = kind ~= "treasure" and math.floor((14 + Config.xpBase(level) * Loot.XP_SHARE) * share * (pay.xp or 1) * (1 + mods.xp / 100) * (mods.xpX or 1)) or 0

	mat(dungeon.mats[1], math.floor((rng:NextInteger(1, 2) + (kind == "boss" and 3 or kind == "treasure" and 2 or 0) + difficulty.i - 1) * (pay.mats or 1)))
	if chance(Drops.RARE_MAT[kind]) then
		mat(dungeon.mats[2], (1 + (kind == "boss" and 1 or 0)) * (pay.mats or 1))
	end
	if kind == "boss" or (kind == "elite" and chance(Drops.ELITE_EVO)) then
		mat(Rng.pick(rng, dungeon.evo), kind == "boss" and rng:NextInteger(1, 2) + math.floor(difficulty.i / 2) or 1)
	end
	-- exact copies of a hero are rare with this many people, so Essence has to come from play
	if kind == "boss" or kind == "elite" then
		out.essence = math.floor((kind == "boss" and 4 + dungeon.i * 1.5 or 1 + dungeon.i * 0.5) * (1 + 0.5 * (difficulty.i - 1)) * (pay.essence or 1))
	end
	-- deep in the infinity dungeon the chance passes 100%, which means more than one drop
	local drops = difficulty.bonus and Drops.GEAR[kind] * luck or chance(Drops.GEAR[kind]) and 1 or 0
	while rng:NextNumber() < drops do
		drops -= 1
		local item = Loot.gear(land, Drops.shift(dungeon, difficulty, kind), pay.slot, nil, mods.fit)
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
		if chance(Drops.MARK * difficulty.i * (pay.marks or 1)) then
			mat("mark_" .. land, 1)
		end
		if difficulty.i >= 4 then
			mat("nightmare_shard", 1)
		end
		if chance(Drops.FIND) then
			table.insert(out.items, Loot.find(dungeon, 0.4 + difficulty.rarityShift + Drops.far(dungeon, difficulty), difficulty.bossGear))
		end
		if Drops.joke(dungeon) and chance(Drops.JOKE) then
			local joke = Drops.joke(dungeon).id
			table.insert(out.items, { id = joke, r = Specials.rarityOf(joke) })
		end
		if chance(Drops.RELIC * difficulty.i) then
			table.insert(out.items, { id = Items.relicByDungeon[land], r = Loot.rarity(difficulty.rarityShift + Drops.far(dungeon, difficulty), "Epic") })
		end
		if difficulty.i == 3 and chance(Drops.KEY) then
			mat("rift_key", 1)
		end
	end
	if kind == "treasure" or kind == "boss" then
		local small, big = Drops.books(dungeon.i)
		for _ = 1, pay.books or 0 do
			mat(rng:NextNumber() < Drops.BIG_BOOK * difficulty.i and big or small, 1)
		end
		for i = 1, 1 + (pay.brews or 0) do
			if i == 1 and not chance(Drops.BREW) then
				continue
			end
			local roll = rng:NextInteger(i == 1 and 1 or 2, 4)
			if roll == 1 then
				mat(small, 1)
			elseif roll == 2 then
				mat("meal_" .. land .. "_" .. Rng.pick(rng, Brews.dishes).key, 1)
			else
				mat(Rng.pick(rng, Drops.potions(dungeon)), 1)
			end
		end
		for _, t in Drops.treasures(dungeon) do
			if chance(t[2]) then
				mat(t[1], 1)
			end
		end
	end
	return out
end

return Loot
