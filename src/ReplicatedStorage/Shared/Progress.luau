--!strict
-- Growth costs, shared so prices on screen match what the server charges.
local RS = game:GetService("ReplicatedStorage")
local Config = require(script.Parent.Config)
local Rarity = require(script.Parent.Rarity)
local Categories = require(RS.CharacterData.Categories)

local Progress = {}

function Progress.levelForSkill(skillLevel: number): number
	return if skillLevel <= 10 then (skillLevel - 1) * 5 else 50 + (skillLevel - 10) * 10
end

function Progress.skillCap(c: any): number
	return math.min(math.min(1 + math.floor(c.lv / 5), 10) + math.max(math.floor(c.lv / 10) - 5, 0), Config.MAX_SKILL_LEVEL)
end

-- Lower rarities evolve for less, which keeps a favourite Common worth raising.
-- A hero who has prestiged knows the way, and evolves for half.
function Progress.evolveCost(def: any, stage: number, prestige: number?): { [string]: number }
	local cost = Progress.fullEvolveCost(def, stage)
	if (prestige or 0) > 0 then
		for key, n in cost do
			cost[key] = math.ceil(n / 2)
		end
	end
	return cost
end

function Progress.fullEvolveCost(def: any, stage: number): { [string]: number }
	local i = Rarity.index(def.rarity)
	local material = Categories.families[def.family].material
	if stage == 0 then
		return { coins = 400 + 150 * i, essence = 8 + 3 * i, [material] = 2 + math.ceil(i / 2) }
	end
	return { coins = 3000 + 900 * i, essence = 40 + 12 * i, [material] = 8 + 2 * i, boss_sigil = 3 + math.ceil(i / 2) }
end

-- What may be used up to awaken a hero: another copy or, since each job has 40 people and
-- exact copies are rare, a colleague from the same job of equal or better rarity.
function Progress.canAwaken(hero: any, spare: any): boolean
	return hero.id == spare.id
		or ((hero.source == "job" or hero.source == "anime") and hero.category == spare.category and Rarity.index(spare.rarity) >= Rarity.index(hero.rarity))
end

function Progress.awakenCost(stars: number): number
	return 150 * (stars + 1) ^ 2
end

--[[ Prestige: a hero who got far enough starts over at level 1 and is stronger for good, in a
	new colour. Stars, skill levels and gear stay. ]]
Progress.ranks = {
	{ name = "Crimson", color = 0xFF5C72 }, { name = "Azure", color = 0x5AA8FF }, { name = "Emerald", color = 0x4FE08A },
	{ name = "Violet", color = 0xB98CFF }, { name = "Radiant", color = 0xFFE27A },
} :: { any }

-- The level the next prestige takes.
function Progress.prestigeLevel(c: any): number
	return Config.PRESTIGE_LEVELS[math.min((c.pr or 0) + 1, Config.PRESTIGE_MAX)]
end

function Progress.canPrestige(c: any): (boolean, string?)
	if (c.pr or 0) >= Config.PRESTIGE_MAX then
		return false, "This hero has every prestige."
	elseif c.ev < 2 or c.lv < Progress.prestigeLevel(c) then
		return false, "Reach level " .. Progress.prestigeLevel(c) .. " at the final stage first."
	end
	return true
end

function Progress.prestigeCost(prestige: number): { [string]: number }
	return { coins = 10000 * (prestige + 1), essence = 100 * (prestige + 1) }
end

function Progress.releaseValue(def: any, c: any): (number, number)
	local r = Rarity.get(def.rarity)
	local k = 1 + 0.05 * (c.lv - 1) + 0.5 * c.st + 4 * (c.pr or 0) + (c.v ~= "Normal" and 0.5 or 0)
	return math.floor(r.coins * k), math.max(1, math.floor(r.essence * k))
end

return Progress
