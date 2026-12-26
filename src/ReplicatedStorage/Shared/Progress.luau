--!strict
-- Growth costs, shared so prices on screen match what the server charges.
local RS = game:GetService("ReplicatedStorage")
local Config = require(script.Parent.Config)
local Rarity = require(script.Parent.Rarity)
local Categories = require(RS.CharacterData.Categories)

local Progress = {}

function Progress.levelForSkill(skillLevel: number): number
	return (skillLevel - 1) * 5
end

function Progress.skillCap(c: any): number
	return math.min(1 + math.floor(c.lv / 5), Config.MAX_SKILL_LEVEL)
end

-- Lower rarities evolve for less, which keeps a favourite Common worth raising.
function Progress.evolveCost(def: any, stage: number): { [string]: number }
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
		or (hero.source == "job" and hero.category == spare.category and Rarity.index(spare.rarity) >= Rarity.index(hero.rarity))
end

function Progress.awakenCost(stars: number): number
	return 150 * (stars + 1) ^ 2
end

function Progress.releaseValue(def: any, c: any): (number, number)
	local r = Rarity.get(def.rarity)
	local k = 1 + 0.05 * (c.lv - 1) + 0.5 * c.st + (c.v ~= "Normal" and 0.5 or 0)
	return math.floor(r.coins * k), math.max(1, math.floor(r.essence * k))
end

return Progress
