--!strict
-- Numbers and names of the duel arena, shared by the server and the Arena screen.
local Arena = {}

Arena.LEVEL = 30 -- everyone fights at this level, so gear, stars, skills and teamwork decide
Arena.DAILY_PRIZES = 5 -- duels per UTC day that pay a prize; after that they are for trophies only
Arena.INVITE_SECONDS = 20

Arena.prizes = {
	{ id = "coins", name = "Coins", icon = "coin", color = 0xF2BE2E },
	{ id = "gear", name = "Gear", icon = "sword", color = 0xB4BDCC },
	{ id = "hero", name = "A hero", icon = "team", color = 0x4FA4F7 },
}

-- power: rival strength against yours. floor: the least rarity a gear or hero prize can have.
Arena.tiers = {
	{ name = "Rookie", power = 0.8, trophies = 10, pay = 1, floor = "Uncommon", color = 0x74DB74 },
	{ name = "Rival", power = 1, trophies = 20, pay = 1.7, floor = "Rare", color = 0x4FA4F7 },
	{ name = "Champion", power = 1.18, trophies = 35, pay = 2.8, floor = "Epic", color = 0xF0833A },
}
Arena.LIVE_TIER = 2 -- what a duel against a real player pays
Arena.LOSS = 5 -- trophies lost, never below zero

Arena.ranks = {
	{ name = "Unranked", at = 0, color = 0x8E99B0, gems = 0 }, { name = "Bronze", at = 40, color = 0xC98F55, gems = 10 }, { name = "Silver", at = 150, color = 0xCBD7E6, gems = 20 },
	{ name = "Gold", at = 350, color = 0xF2BE2E, gems = 35 }, { name = "Platinum", at = 700, color = 0x7FE3FF, gems = 60 }, { name = "Diamond", at = 1200, color = 0xB36BF2, gems = 100 },
	{ name = "Grandmaster", at = 2000, color = 0xE0506A, gems = 200 },
}

function Arena.rank(trophies: number): (number, any, any)
	local index = 1
	for i, r in Arena.ranks do
		if trophies >= r.at then
			index = i
		end
	end
	return index, Arena.ranks[index], Arena.ranks[index + 1]
end

function Arena.coins(tier: number, furthest: number): number
	return math.floor((90 + 55 * furthest) * Arena.tiers[tier].pay)
end

return Arena
