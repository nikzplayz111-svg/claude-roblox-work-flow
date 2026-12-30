--!strict
-- The twelve stats, combat roles, limits, and the one formula that turns a character
-- instance plus gear into final numbers. Used by the server for combat and by the client
-- for display, so the numbers on screen are the numbers that fight.
local Config = require(script.Parent.Config)
local Variation = require(script.Parent.Variation)

local Stats = {}

Stats.order = { "hp", "atk", "def", "spd", "crit", "cdmg", "acc", "eva", "range", "sp", "res", "regen" }
Stats.info = {
	hp = { short = "HP", name = "Health", tip = "Damage taken before falling." },
	atk = { short = "ATK", name = "Attack", tip = "Power of physical hits." },
	def = { short = "DEF", name = "Defense", tip = "Reduces physical damage." },
	spd = { short = "SPD", name = "Speed", tip = "Attack rate, cooldowns and movement." },
	crit = { short = "CRIT", name = "Critical Rate", tip = "Chance to land a critical hit.", pct = true },
	cdmg = { short = "C.DMG", name = "Critical Damage", tip = "Damage of critical hits.", pct = true },
	acc = { short = "ACC", name = "Accuracy", tip = "Chance to hit, before enemy evasion.", pct = true },
	eva = { short = "EVA", name = "Evasion", tip = "Chance to dodge attacks.", pct = true },
	range = { short = "RNG", name = "Range", tip = "How far attacks reach." },
	sp = { short = "SP", name = "Skill Power", tip = "Power of magic, healing and shields." },
	res = { short = "RES", name = "Resistance", tip = "Reduces magic damage and debuff time." },
	regen = { short = "REGEN", name = "Energy Regen", tip = "Energy per second towards the ultimate." },
} :: { [string]: any }

-- Allowed base values after character bias; the validator enforces these.
Stats.limits = {
	hp = { 200, 5200 }, atk = { 12, 460 }, def = { 6, 190 }, spd = { 60, 175 }, crit = { 0, 45 }, cdmg = { 130, 230 },
	acc = { 80, 115 }, eva = { 0, 28 }, range = { 1.2, 14 }, sp = { 8, 480 }, res = { 6, 150 }, regen = { 3, 11 },
} :: { [string]: { number } }

Stats.main = { hp = true, atk = true, def = true, sp = true, res = true } :: { [string]: boolean }
Stats.growth = { hp = 0.060, atk = 0.055, def = 0.045, sp = 0.055, res = 0.042, spd = 0.0028 } :: { [string]: number }

Stats.SPEED_UNTIL = 60 -- speed stops growing here, or everyone would end up at the limit

local function role(name: string, color: number, tip: string, threat: number, s: { number }): any
	local base = {}
	for i, key in Stats.order do
		base[key] = s[i]
	end
	return { name = name, color = Color3.fromHex(string.format("%06X", color)), tip = tip, threat = threat, base = base }
end

--                                                                           hp   atk def spd crit cdmg acc eva rng sp res regen
Stats.roles = {
	Tank = role("Tank", 0x5B8DEF, "Draws attacks and shields the team.", 3.2, { 920, 42, 62, 88, 5, 150, 94, 4, 1.6, 40, 46, 5.5 }),
	Warrior = role("Warrior", 0xE0803A, "Balanced frontline fighter.", 1.6, { 720, 64, 44, 100, 10, 155, 95, 6, 1.6, 38, 32, 5.0 }),
	Assassin = role("Assassin", 0x9B4DCA, "Dashes to the weakest enemy.", 0.7, { 480, 76, 24, 128, 20, 175, 97, 14, 1.6, 34, 22, 5.0 }),
	Berserker = role("Berserker", 0xD83A3A, "Trades safety for heavy damage.", 1.4, { 640, 82, 28, 112, 14, 165, 92, 6, 1.6, 28, 22, 4.6 }),
	Mage = role("Mage", 0x5D6BFF, "Hits groups with magic.", 0.9, { 470, 36, 22, 94, 8, 150, 96, 5, 9, 88, 34, 6.4 }),
	Support = role("Support", 0x4CC97B, "Heals, shields and empowers allies.", 0.8, { 560, 34, 30, 98, 5, 150, 96, 7, 8, 74, 40, 7.2 }),
	Summoner = role("Summoner", 0xB08CFF, "Calls helpers to fight.", 0.9, { 540, 38, 28, 92, 6, 150, 95, 6, 9, 76, 34, 6.6 }),
	Marksman = role("Marksman", 0xE8C547, "Steady damage from far away.", 0.9, { 470, 72, 22, 108, 16, 165, 98, 8, 11, 34, 22, 5.0 }),
	Controller = role("Controller", 0x3FB8C9, "Weakens and disables enemies.", 0.9, { 560, 44, 32, 102, 7, 150, 98, 8, 7, 70, 38, 6.6 }),
	Specialist = role("Specialist", 0xC9A27A, "Unusual kit; takes on the strongest foe.", 1.1, { 600, 60, 34, 104, 11, 160, 96, 8, 4, 56, 32, 5.6 }),
} :: { [string]: any }
Stats.roleOrder = { "Tank", "Warrior", "Berserker", "Assassin", "Marksman", "Mage", "Controller", "Support", "Summoner", "Specialist" }

Stats.caps = { crit = 80, cdmg = 400, acc = 140, eva = 45, range = 16, spd = 280, regen = 20 } :: { [string]: number }

-- def: compiled character; inst: { lv, st (stars), ev, v }; gear: { [stat]: flat amount }
function Stats.compute(def: any, inst: any, gear: { [string]: number }?): { [string]: number }
	local lv, stars, evo = inst.lv or 1, inst.st or 0, inst.ev or 0
	local mods = Variation.get(inst.v).mods
	local out: { [string]: number } = {}
	for _, stat in Stats.order do
		local value = def.base[stat]
		local growth = def.growth[stat]
		if growth then
			value *= 1 + growth * ((stat == "spd" and math.min(lv, Stats.SPEED_UNTIL) or lv) - 1)
		end
		if Stats.main[stat] then
			value *= (1 + Config.STAR_BONUS * stars) * (1 + Config.EVO_BONUS * evo) * (1 + Config.PRESTIGE_BONUS * (inst.pr or 0))
		end
		local m = mods[stat]
		if m then
			if stat == "crit" or stat == "eva" or stat == "acc" or stat == "cdmg" then
				value += m
			else
				value *= 1 + m / 100
			end
		end
		if gear and gear[stat] then
			value += gear[stat]
		end
		local cap = Stats.caps[stat]
		if cap then
			value = math.min(value, cap)
		end
		out[stat] = math.max(value, 0)
	end
	return out
end

-- Power of a Common hero at level 1; the other rarities are Rarity.budget times this.
Stats.BASE_POWER = 440
-- ...and how many times that it is at level 40, for everyone.
Stats.POWER_AT_40 = 3.9

-- A single readable number. Offence and durability both count.
function Stats.power(s: { [string]: number }): number
	local critMult = 1 + math.min(s.crit, 100) / 100 * (s.cdmg - 100) / 100
	local offence = math.max(s.atk, s.sp * 0.8) * critMult * (0.5 + s.spd / 200) * math.min(s.acc, 100) / 100 + s.sp * 0.7
	local bulk = s.hp * (1 + s.def / 160 + s.res / 300) * (1 + s.eva / 150)
	return math.round(offence * 2.2 + bulk * 0.22 + s.regen * 6)
end

-- What a hero is worth on its own: level 1, no items, no evolution, stars or prestige. Only the
-- mutation counts. This is the number to compare a fresh hero with one that has been trained.
Stats.BASE_TIP = "<b>Base power</b>\nPower at level 1, without items or upgrades. Mutations count. Use it to compare a new hero with a trained one."
function Stats.baseOf(def: any, variation: string?): { [string]: number }
	return Stats.compute(def, { lv = 1, v = variation or "Normal" })
end

local known: { [string]: number } = {}
function Stats.basePower(def: any, variation: string?): number
	local key = def.id .. ":" .. (variation or "Normal")
	local power = known[key]
	if not power then
		power = Stats.power(Stats.baseOf(def, variation))
		known[key] = power
	end
	return power
end

-- What a hero is drawn as: the evolution stage, plus ten per prestige (see SpriteArt).
function Stats.look(inst: any): number
	return (inst.ev or 0) + 10 * (inst.pr or 0)
end

function Stats.format(stat: string, value: number): string
	if stat == "range" or stat == "regen" then
		return string.format("%.1f", value)
	elseif Stats.info[stat].pct then
		return math.round(value) .. "%"
	end
	return tostring(math.round(value))
end

return Stats
