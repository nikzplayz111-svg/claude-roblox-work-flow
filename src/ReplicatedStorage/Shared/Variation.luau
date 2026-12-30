--!strict
-- Mutations: a rare version of a hero, with colours of its own and real strength. `boost` is what
-- it adds to all five main stats, in percent, at every level, so base power grows with it too. The
-- rarer the mutation, the stronger (there is a check for that in Tests). `tint` drives the recolour.
export type Variation = {
	name: string, i: number, weight: number, color: Color3, boost: number, mods: { [string]: number }, note: string,
}

local MAIN = { "hp", "atk", "def", "sp", "res" }

-- name, weight, colour, boost, extras on top, what the extras do
local list: { any } = {
	{ "Normal", 0, 0xD8D8E8, 0, {}, "The original look." },
	{ "Gold", 30, 0xFFD23F, 10, { coins = 12 }, "Finds 12% more coins." },
	{ "Shadow", 18, 0x5A4A8A, 14, { eva = 5 }, "+5 EVA." },
	{ "Neon", 16, 0x39FF9F, 18, { spd = 6 }, "+6% SPD." },
	{ "Ancient", 12, 0xC9A66B, 23, { hp = 7 }, "+7% more HP." },
	{ "Corrupted", 9, 0xD0305A, 28, { atk = 7, sp = 7 }, "+7% more ATK and SP." },
	{ "Diamond", 7, 0x9FF0FF, 35, { def = 10, res = 10 }, "+10% more DEF and RES." },
	{ "Rainbow", 4, 0xFF7AC8, 45, { crit = 5 }, "+5 CRIT." },
	{ "Galaxy", 3, 0x7B5CFF, 60, { sp = 8, spd = 4 }, "+8% more SP, +4% SPD." },
	{ "Cosmic", 1, 0xFFFFFF, 80, { regen = 10, acc = 4 }, "+10% REGEN, +4 ACC." },
}

local Variation = { order = {} :: { string }, byName = {} :: { [string]: Variation }, totalWeight = 0 }
for i, v in list do
	local mods = table.clone(v[5])
	for _, stat in MAIN do
		mods[stat] = (mods[stat] or 0) + v[4]
	end
	Variation.order[i] = v[1]
	Variation.byName[v[1]] = {
		name = v[1], i = i, weight = v[2], color = Color3.fromHex(string.format("%06X", v[3])), boost = v[4], mods = mods,
		note = v[4] > 0 and "+" .. v[4] .. "% HP, ATK, DEF, SP and RES. " .. v[6] or v[6],
	}
	Variation.totalWeight += v[2]
end

function Variation.get(name: string?): Variation
	return Variation.byName[name or "Normal"] or Variation.byName.Normal
end

-- "GOLD MUTATION +10%", or nil for a plain hero.
function Variation.title(name: string?): string?
	local v = Variation.get(name)
	return v.boost > 0 and v.name:upper() .. " MUTATION +" .. v.boost .. "%" or nil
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
