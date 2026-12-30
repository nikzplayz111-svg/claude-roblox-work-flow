--!strict
-- The ten rarity tiers. `budget` is how much power a hero of that rarity starts with next to
-- a Common one. Factory sets every hero to it, so a rarer hero always has the higher number.
export type Rarity = {
	name: string, i: number, color: Color3, dark: Color3, budget: number,
	essence: number, coins: number, burst: number,
}

local list: { { any } } = {
	{ "Common", 0xB8B8C8, 0x55556B, 1.00, 1, 10, 0 },
	{ "Uncommon", 0x6BD66B, 0x2A6B3C, 1.13, 2, 20, 6 },
	{ "Rare", 0x4FA4F7, 0x23478F, 1.28, 4, 45, 10 },
	{ "Epic", 0xB36BF2, 0x55298F, 1.46, 9, 100, 16 },
	{ "Legendary", 0xFFC13B, 0x99591C, 1.68, 20, 240, 24 },
	{ "Mythic", 0xFF5C5C, 0x8F1F3A, 1.95, 45, 550, 30 },
	{ "Divine", 0xFFF3A6, 0xA8873A, 2.28, 90, 1200, 36 },
	{ "Celestial", 0x7DF3F0, 0x1F6F8F, 2.70, 170, 2500, 42 },
	{ "Transcendent", 0xFF8AE2, 0x8A2C86, 3.20, 320, 5000, 50 },
	{ "Secret", 0xF4F4F4, 0x1A1022, 3.85, 600, 10000, 64 },
}

local Rarity = { order = {} :: { string }, byName = {} :: { [string]: Rarity } }

for i, r in list do
	local name = r[1] :: string
	Rarity.order[i] = name
	Rarity.byName[name] = {
		name = name, i = i, color = Color3.fromHex(string.format("%06X", r[2])),
		dark = Color3.fromHex(string.format("%06X", r[3])), budget = r[4],
		essence = r[5], coins = r[6], burst = r[7],
	}
end

function Rarity.get(name: string): Rarity
	return Rarity.byName[name] or Rarity.byName.Common
end

function Rarity.index(name: string): number
	return Rarity.get(name).i
end

-- How often gear of each rarity turns up, as { name, weight }. shift tilts the table towards
-- rarer results; floor leaves out everything below it. Everything that drops gear uses this one table.
-- Epic and up is mostly for the smithy: finding one is a good day (the owner's wish).
local GEAR = { 54, 28, 10, 2.4, 0.5, 0.1, 0.022, 0.006, 0.0013, 0.0003 }
local STEP = 1.35 -- what one step of shift is worth
-- How much each rarity gains from shift. The top gains less and less per step, or the best
-- places would hand out Secrets in every other run.
local TILT = { 0, 1, 1.8, 2.5, 3.1, 3.6, 4, 4.3, 4.5, 4.6 }
function Rarity.gearWeights(shift: number, floor: string?): { { any } }
	local out, low = {}, floor and Rarity.index(floor) or 1
	for i, name in Rarity.order do
		if i >= low then
			table.insert(out, { name, GEAR[i] * STEP ^ (shift * TILT[i]) } :: { any })
		end
	end
	return out
end

return Rarity
