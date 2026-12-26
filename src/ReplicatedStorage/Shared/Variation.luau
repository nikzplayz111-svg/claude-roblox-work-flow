--!strict
-- Collectible finishes. Apart from Rainbow's tiny all-round bump they are sidegrades:
-- something goes up, something goes down. `tint` drives the sprite recolour.
export type Variation = {
	name: string, i: number, weight: number, color: Color3, mods: { [string]: number }, note: string,
}

local list: { any } = {
	{ "Normal", 0, 0xD8D8E8, {}, "The original look." },
	{ "Gold", 30, 0xFFD23F, { coins = 12, spd = -2 }, "+12% coins found, -2% SPD" },
	{ "Shadow", 18, 0x5A4A8A, { eva = 5, hp = -4 }, "+5 EVA, -4% HP" },
	{ "Neon", 16, 0x39FF9F, { spd = 6, def = -4 }, "+6% SPD, -4% DEF" },
	{ "Ancient", 12, 0xC9A66B, { hp = 7, spd = -3 }, "+7% HP, -3% SPD" },
	{ "Corrupted", 9, 0xD0305A, { atk = 7, sp = 7, hp = -7 }, "+7% ATK and SP, -7% HP" },
	{ "Diamond", 7, 0x9FF0FF, { def = 8, res = 8, atk = -4 }, "+8% DEF and RES, -4% ATK" },
	{ "Rainbow", 4, 0xFF7AC8, { hp = 2, atk = 2, sp = 2, def = 2 }, "+2% HP, ATK, SP and DEF" },
	{ "Galaxy", 3, 0x7B5CFF, { sp = 8, atk = -4 }, "+8% SP, -4% ATK" },
	{ "Cosmic", 1, 0xFFFFFF, { regen = 10, acc = 4, def = -4 }, "+10% REGEN, +4 ACC, -4% DEF" },
}

local Variation = { order = {} :: { string }, byName = {} :: { [string]: Variation }, totalWeight = 0 }
for i, v in list do
	Variation.order[i] = v[1]
	Variation.byName[v[1]] = {
		name = v[1], i = i, weight = v[2], color = Color3.fromHex(string.format("%06X", v[3])), mods = v[4], note = v[5],
	}
	Variation.totalWeight += v[2]
end

function Variation.get(name: string?): Variation
	return Variation.byName[name or "Normal"] or Variation.byName.Normal
end

-- Picks a non-normal variation by weight.
function Variation.roll(rng: Random): string
	local r = rng:NextNumber() * Variation.totalWeight
	for _, name in Variation.order do
		r -= Variation.byName[name].weight
		if r < 0 and Variation.byName[name].weight > 0 then
			return name
		end
	end
	return "Gold"
end

return Variation
