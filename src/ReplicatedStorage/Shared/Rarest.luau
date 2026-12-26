--!strict
-- How rare one hero is: the rarity of the character times the rarity of its finish, as
-- "1 in N" for a basic case.
local Rarity = require(script.Parent.Rarity)
local Variation = require(script.Parent.Variation)
local Config = require(script.Parent.Config)
local Characters = require(script.Parent.Parent.CharacterData.Characters)

local CHANCE: { [string]: number } = { Common = 46, Uncommon = 29, Rare = 15.5, Epic = 6.5, Legendary = 2.3, Mythic = 0.5, Divine = 0.15, Celestial = 0.04, Transcendent = 0.008, Secret = 0.002 }

local Rarest = {}

function Rarest.of(rarity: string, finish: string): number
	local v = Variation.get(finish)
	local share = v.weight > 0 and Config.VARIATION_CHANCE * v.weight / Variation.totalWeight or 1 - Config.VARIATION_CHANCE
	return math.floor(100 / CHANCE[Rarity.get(rarity).name] / share + 0.5)
end

function Rarest.score(id: string, finish: string): number
	local def = Characters.get(id)
	return def and Rarest.of(def.rarity, finish) or 0
end

-- The rarest hero someone owns: score, hero.
function Rarest.best(chars: { [string]: any }): (number, any)
	local top, hero = 0, nil
	for _, c in chars do
		local score = Rarest.score(c.id, c.v)
		if score > top then
			top, hero = score, c
		end
	end
	return top, hero
end

return Rarest
