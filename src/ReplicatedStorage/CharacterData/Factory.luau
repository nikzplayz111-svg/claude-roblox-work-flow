--!strict
--[[
	Compiles one authored (or generated) row into a full character definition.

	ROW: { name, rarity, role, bias, look, basic, skill1, skill2, ultimate, passive, trait, bio }
		bias    "atk++ hp+ spd-"           each + is +9%, each - is -8%, on top of the role
		basic   "Quick Shot|ball"          name | attack style [| effects]
		skill   "Power Dunk|8|enemy:dmg 2.2,stun 1|slam"   name | cooldown | effects [| vfx]
		ult     "Slam Arena|100|all:dmg 1.8,stun 1"        name | energy | effects [| vfx]
		passive "Momentum|onhit > self:satk 3/10"          name | hooks
		trait   "Showtime|vsstrong: dmg 15"                name | hooks
]]
local RS = game:GetService("ReplicatedStorage")
local Ability = require(RS.AbilityData.Ability)
local Rarity = require(RS.Shared.Rarity)
local Stats = require(RS.Shared.Stats)
local Rng = require(RS.Shared.Rng)
local Categories = require(script.Parent.Categories)

local Factory = {}

Factory.MELEE = { slash = true, punch = true, smash = true, stab = true, bite = true, claw = true, kick = true }
local MAGIC_ROLES = { Mage = true, Support = true, Summoner = true, Controller = true }

-- Evolution is personal: stage 1 sharpens the character's best stat, stage 2 grants a new
-- hook drawn from a role pool. Both are shown before evolving.
local STAGE2 = {
	Tank = { "onstart > allies:shield 0.8", "onlow > self:guard 40/6,heal 1.5", "every 9 > all:taunt 2; self:defup 25/4", "onhurt 20% cd2 > self:shield 0.6", "always: taken -10" },
	Warrior = { "onkill > self:satk 8/5", "onhit 15% > enemy:sunder 20/4", "onlow > self:atkup 30/8,heal 1.2", "every 8 > splash:dmg 0.8", "onult > allies:atkup 15/6" },
	Assassin = { "onkill > self:energy 25,spdup 20/5", "oncrit 30% > enemy:bleed 0.25/4", "ondodge > self:critup 15/5", "vslow: dmg 25", "onstart > self:evaup 25/6" },
	Berserker = { "onhurt cd1 > self:satk 2/15", "lowhp: dmg 25, spd 15", "onkill > self:heal 1.6", "oncrit cd2 > self:sspd 4/6", "onhit 12% > splash:dmg 0.7" },
	Mage = { "oncast > self:ssp 4/8", "onult > all:burn 0.2/5", "every 10 > rand*3:mag 0.6", "onhit 15% > enemy:slow 25/3", "onkill > self:energy 20" },
	Support = { "onheal cd3 > ally:cleanse 1,resup 25/4", "onult > allies:regenup 40/6", "every 10 > allies:heal 0.5", "onallydeath > allies:shield 1.2", "onstart > allies:energy 15" },
	Summoner = { "onstart > self:summon spirit 1", "onult > allies:spup 20/6", "every 14 > self:summon wisp 1", "onallydeath > self:energy 40", "perally: sp 4" },
	Marksman = { "onhit 20% > far:dmg 0.6", "every 7 > strong:dmg 1.2,pierce 40", "highhp: dmg 15", "oncrit 40% cd1 > self:sspd 3/8", "onkill > self:critup 20/6" },
	Controller = { "oncast > strong:drain 15", "onhit 12% cd3 > enemy:stun 0.8", "every 11 > all:slow 25/3", "onult > all:mark 15/5", "vsdebuff: dmg 20" },
	Specialist = { "every 9 > rand:mark 25/5,sunder 20/5", "onult > self:energy 25", "onhit 10% > rand*2:dmg 0.6", "duel: dmg 25", "oncast cd4 > ally:shield 0.8" },
} :: { [string]: { string } }

function Factory.id(name: string): string
	return (name:lower():gsub("['%.]", ""):gsub("[^%w]+", "_"):gsub("^_+", ""):gsub("_+$", ""))
end

local function named(text: string): (string, string)
	local name, body = text:match("^%s*(.-)%s*|%s*(.+)$")
	assert(name and body, "expected Name|hooks: " .. text)
	return name :: string, body :: string
end

local function parseBias(text: string): { [string]: number }
	local out = {}
	for word in text:gmatch("%S+") do
		local stat, signs = word:match("^(%a+)([%+%-]+)$")
		assert(stat and Stats.limits[stat], "bad bias: " .. word)
		local up = select(2, (signs :: string):gsub("%+", ""))
		local down = select(2, (signs :: string):gsub("%-", ""))
		out[stat :: string] = up * 0.09 - down * 0.08
	end
	return out
end

function Factory.compile(category: string, row: { string }, source: string, id: string?): any
	local name, rarity, roleName = row[1], row[2], row[3]
	local role = Stats.roles[roleName]
	assert(role, name .. ": unknown role " .. tostring(roleName))
	assert(Rarity.byName[rarity], name .. ": unknown rarity " .. tostring(rarity))
	assert(#row >= 12, name .. ": row needs 12 fields, has " .. #row)
	local key = id or Factory.id(name)
	local rng = Rng.from(key)
	local bias = parseBias(row[4])
	local budget = Rarity.byName[rarity].budget

	local base, growth = {}, {}
	local topStat, topBias = nil :: string?, -1
	for _, stat in Stats.order do
		local value = role.base[stat]
		local b = bias[stat] or 0
		local wobble = (rng:NextNumber() * 2 - 1)
		if stat == "crit" or stat == "eva" then
			value += b * 55 + wobble * 1.2
		elseif stat == "acc" then
			value += b * 30 + wobble
		elseif stat == "cdmg" then
			value += b * 160 + wobble * 3
		elseif stat == "range" then
			value *= 1 + b + wobble * 0.02
		else
			value *= (1 + b) * (1 + wobble * 0.035)
		end
		if Stats.main[stat] then
			if b > topBias then
				topStat, topBias = stat, b
			end
		end
		base[stat] = value
		local g = Stats.growth[stat]
		if g then
			growth[stat] = math.floor(g * (1 + b * 0.8 + (rng:NextNumber() * 2 - 1) * 0.08) * 100000 + 0.5) / 100000
		end
	end

	local basicParts = row[6]:split("|")
	local style = basicParts[2] or "slash"
	local melee = Factory.MELEE[style] == true
	local magic = MAGIC_ROLES[roleName] == true
	if melee then
		base.range = math.min(base.range, 2.4)
	elseif base.range < 5 then
		base.range = 6 + math.floor(rng:NextNumber() * 20) / 10
	end
	-- Rarity decides power: health, attack and skill power are scaled until the hero has
	-- exactly the power of its rarity, give or take 3%. Armour grows more slowly, because it
	-- multiplies with health.
	local goal = Stats.BASE_POWER * budget * (0.97 + rng:NextNumber() * 0.06)
	local function scaled(k: number): { [string]: number }
		local out = table.clone(base)
		local soft = math.sqrt(k)
		out.hp, out.atk, out.sp, out.def, out.res = base.hp * k, base.atk * k, base.sp * k, base.def * soft, base.res * soft
		for _, stat in Stats.order do
			local lim = Stats.limits[stat]
			out[stat] = math.floor(math.clamp(out[stat], lim[1], lim[2]) * 100 + 0.5) / 100
		end
		return out
	end
	local lo, hi = 0.3, 6
	for _ = 1, 12 do
		local mid = (lo + hi) / 2
		if Stats.power(scaled(mid)) < goal then
			lo = mid
		else
			hi = mid
		end
	end
	base = scaled((lo + hi) / 2)
	-- The same at level 40, so nobody is overtaken by a commoner on the way up.
	local rates = growth
	local function growing(k: number): { [string]: number }
		local out = {}
		for stat, g in rates do
			out[stat] = math.floor((stat == "spd" and g or g * k) * 100000 + 0.5) / 100000
		end
		return out
	end
	lo, hi = 0.4, 2.5
	for _ = 1, 10 do
		local mid = (lo + hi) / 2
		if Stats.power(Stats.compute({ base = base, growth = growing(mid) }, { lv = 40, v = "Normal" })) < goal * Stats.POWER_AT_40 then
			lo = mid
		else
			hi = mid
		end
	end
	growth = growing((lo + hi) / 2)

	local basicFx = basicParts[3] or (magic and "enemy:mag 0.8" or "enemy:dmg 1")
	local passiveName, passiveText = named(row[10])
	local traitName, traitText = named(row[11])
	local pool = STAGE2[roleName]
	local stage2 = pool[rng:NextInteger(1, #pool)]
	local family = Categories.familyOf[category]
	assert(family, name .. ": unknown category " .. category)
	local titles = Categories.families[family].titles

	return {
		id = key, name = name, category = category, family = family, rarity = rarity, role = roleName,
		source = source, look = row[5], bio = row[12], base = base, growth = growth,
		attackType = if magic then "Magic" elseif melee then "Melee" else "Ranged", melee = melee, style = style,
		basic = { name = basicParts[1], fx = basicFx, segs = Ability.parse(basicFx), style = style },
		skills = { Ability.parseSkill(row[7]), Ability.parseSkill(row[8]) },
		ult = Ability.parseSkill(row[9], true),
		passive = { name = passiveName, text = passiveText, hooks = Ability.parseHooks(passiveText) },
		trait = { name = traitName, text = traitText, hooks = Ability.parseHooks(traitText) },
		evo = {
			{ title = titles[1], text = "always: " .. (topStat or "hp") .. " 8", hooks = Ability.parseHooks("always: " .. (topStat or "hp") .. " 8") },
			{ title = titles[2], text = stage2, hooks = Ability.parseHooks(stage2) },
		},
	}
end

return Factory
