--!strict
-- Turns owned characters and enemy definitions into simulator units.
local RS = game:GetService("ReplicatedStorage")
local Ability = require(RS.AbilityData.Ability)
local Characters = require(RS.CharacterData.Characters)
local Items = require(RS.ItemData.Items)
local Enemies = require(RS.DungeonData.Enemies)
local Config = require(RS.Shared.Config)
local Stats = require(RS.Shared.Stats)
local Synergy = require(RS.Shared.Synergy)
local Duos = require(RS.Shared.Duos)

local UnitBuilder = {}

local function extend(into: { any }, hooks: { any }, k: number?)
	for _, h in hooks do
		if k and k ~= 1 then
			h = table.clone(h)
			h.k = k
		end
		table.insert(into, h)
	end
end

local function copySkill(s: any): any
	return { name = s.name, cd = s.cd, energy = s.energy, segs = s.segs, vfx = s.vfx }
end

-- Hooks a character brings on its own: passive, trait (stronger with stars), evolutions.
function UnitBuilder.ownHooks(def: any, inst: any): { any }
	local hooks = {}
	extend(hooks, def.passive.hooks)
	extend(hooks, def.trait.hooks, 1 + 0.1 * (inst.st or 0))
	for stage = 1, inst.ev or 0 do
		if def.evo[stage] then
			extend(hooks, def.evo[stage].hooks)
		end
	end
	return hooks
end

--[[ team: ordered list of { uid, inst } (nil gaps allowed as false), items: owned items,
	extra: hooks for everyone (blessings, potions). carry: { [uid]: { hp = fraction, en } } ]]
function UnitBuilder.team(team: { any }, items: { [string]: any }, formation: string, extra: { any }, carry: { [string]: any }?): { any }
	local units, defs, auras = {}, {}, {}
	local cast, bySlot = {}, {}
	for i, m in team do
		cast[i] = m and Characters.get(m.inst.id) or false
		if m then
			table.insert(defs, Characters.get(m.inst.id))
		end
	end
	local shared = {}
	for _, s in Synergy.compute(defs, formation) do
		extend(shared, s.hooks)
	end
	extend(shared, extra)
	local slots = Synergy.formations[formation].slots
	for index, m in team do
		if not m then
			continue
		end
		local inst = m.inst
		local def = Characters.get(inst.id)
		local gear, gearHooks = Items.gear(inst, items)
		local stats = Stats.compute(def, inst, gear)
		local hooks = UnitBuilder.ownHooks(def, inst)
		extend(hooks, gearHooks)
		extend(hooks, shared)
		local state = carry and carry[m.uid]
		local skills = {}
		for s, skill in def.skills do
			skills[s] = copySkill(skill)
		end
		local pos = slots[index]
		local unit: any = {
			uid = m.uid, side = 1, name = def.name, look = def.look, role = def.role, rarity = def.rarity, variation = inst.v, evo = Stats.look(inst), level = inst.lv,
			stats = stats, maxhp = stats.hp, hp = stats.hp * (state and state.hp or 1), en = state and state.en or 0, dead = state and state.hp <= 0 or nil,
			skills = skills, ult = copySkill(def.ult), basic = def.basic, style = def.style, melee = def.melee,
			hooks = hooks, threat = Stats.roles[def.role].threat, scale = 1 + Config.SKILL_LEVEL_BONUS * ((inst.sk or 1) - 1),
			x = 2 + pos[1] * 2.6, y = pos[2],
		}
		table.insert(units, unit)
		bySlot[index] = unit
	end
	for _, pair in Duos.find(cast) do
		bySlot[pair.a].duo = { mate = bySlot[pair.b], def = pair.duo }
	end
	-- auras reach every teammate, including the owner
	for _, u in units do
		for i = #u.hooks, 1, -1 do
			local h = u.hooks[i]
			if h.kind == "static" and h.when == "team" then
				table.insert(auras, h)
				table.remove(u.hooks, i)
			end
		end
	end
	for _, u in units do
		extend(u.hooks, auras)
	end
	return units
end

local BASE = { hp = 400, atk = 36, def = 28, sp = 36, res = 24 }

-- Enemies outgrow a bare character of the same level, because players also bring gear,
-- synergies and blessings. Per-level extra growth, checked with Tools.Bot.
-- early: a step up over the first few levels, once players have a team and some gear.
UnitBuilder.tune = { hp = 1.05, atk = 1.25, early = 0.6, hpRamp = 0.009, atkRamp = 0.0112, late = 1.6, boss = 1.2 }
-- late: past level 60 gear grows faster than heroes do, so enemies get this many times the extra there.

function UnitBuilder.enemy(id: string, level: number, x: number, y: number, tough: number?): any
	local def = Enemies.get(id)
	local tune = UnitBuilder.tune
	local ramp = math.min(level, 60) - 1 + tune.late * math.max(level - 60, 0)
	local early = 1 + tune.early * (1 - math.exp(-(level - 1) / 5))
	local function grow(stat: string, mult: number): number
		local value = BASE[stat] * mult * (1 + Stats.growth[stat] * (level - 1))
		if stat == "hp" then
			return value * tune.hp * early * (1 + tune.hpRamp * ramp)
		elseif stat == "atk" or stat == "sp" then
			return value * tune.atk * early * (1 + tune.atkRamp * ramp)
		end
		return value
	end
	local k = (tough or 1) * (def.boss and tune.boss or 1)
	local stats = {
		hp = grow("hp", def.hp) * k, atk = grow("atk", def.atk) * (1 + (k - 1) * 0.5), def = grow("def", def.def), sp = grow("sp", def.atk) * (1 + (k - 1) * 0.5), res = grow("res", (def.def + 1) / 2),
		spd = def.spd, crit = def.boss and 10 or 5, cdmg = 150, acc = 95, eva = 4, range = def.melee and 1.7 or 8, regen = 0,
	}
	if def.boss and def.melee then
		stats.range = 2.6
	end
	return {
		side = 2, defId = id, name = def.name, look = def.look, role = "Enemy", ai = def.ai, boss = def.boss or nil, giant = def.giant, level = level,
		stats = stats, maxhp = stats.hp, hp = stats.hp, skills = { copySkill(def.skill) }, basic = { segs = Ability.parse(def.melee and "enemy:dmg 1" or "enemy:mag 0.9") },
		style = def.style, melee = def.melee, hooks = table.clone(def.hooks), threat = def.ai == "guard" and 2.4 or 1, scale = 1, phases = def.phases, x = x, y = y,
	}
end

return UnitBuilder
