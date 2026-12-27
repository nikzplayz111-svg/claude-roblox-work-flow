--!strict
-- Team bonuses: families, role mixes and formations. Shared so the team screen shows
-- exactly what the server applies.
local RS = game:GetService("ReplicatedStorage")
local Ability = require(RS.AbilityData.Ability)
local Describe = require(RS.AbilityData.Describe)
local Categories = require(RS.CharacterData.Categories)
local Duos = require(script.Parent.Duos)

local Synergy = {}

-- Slot layout per formation: { x (0 back .. 2 front), y (0..6) }
Synergy.formations = {
	Balanced = { i = 1, name = "Balanced", bonus = "always: regen 8", slots = { { 2, 1.5 }, { 2, 4.5 }, { 1, 3 }, { 0, 1.5 }, { 0, 4.5 } } },
	Phalanx = { i = 2, name = "Phalanx", bonus = "always: def 12, res 12", slots = { { 2, 0.8 }, { 2, 3 }, { 2, 5.2 }, { 0, 1.8 }, { 0, 4.2 } } },
	Spearhead = { i = 3, name = "Spearhead", bonus = "always: spd 7", slots = { { 2, 3 }, { 1, 1.4 }, { 1, 4.6 }, { 0, 1.8 }, { 0, 4.2 } } },
	Crossfire = { i = 4, name = "Crossfire", bonus = "always: crit 7", slots = { { 2, 3 }, { 1, 3 }, { 0, 0.8 }, { 0, 3 }, { 0, 5.2 } } },
} :: { [string]: any }
Synergy.formationOrder = { "Balanced", "Phalanx", "Spearhead", "Crossfire" }
Synergy.rowNames = { [2] = "Front", [1] = "Middle", [0] = "Back" }

local FRONT = { Tank = true, Warrior = true, Berserker = true }
local DAMAGE = { Warrior = true, Berserker = true, Assassin = true, Marksman = true, Mage = true, Specialist = true }

local roleRules: { any } = {
	{ name = "Holy Trinity", need = "1 Tank, 1 Support, 1 damage dealer", bonus = "always: hp 8, dmg 6", test = function(c)
		local damage = 0
		for role, n in c do
			if DAMAGE[role] then
				damage += n
			end
		end
		return (c.Tank or 0) > 0 and (c.Support or 0) > 0 and damage > 0
	end },
	{ name = "Mixed Company", need = "5 different roles", bonus = "always: atk 7, sp 7, spd 4", test = function(c)
		local n = 0
		for _ in c do
			n += 1
		end
		return n >= 5
	end },
	{ name = "Spell Circle", need = "3 of Mage, Controller, Summoner", bonus = "always: sp 12, regen 10", test = function(c)
		return (c.Mage or 0) + (c.Controller or 0) + (c.Summoner or 0) >= 3
	end },
	{ name = "Shield Wall", need = "3 of Tank, Warrior, Berserker", bonus = "always: def 14, hp 6", test = function(c)
		local n = 0
		for role, k in c do
			if FRONT[role] then
				n += k
			end
		end
		return n >= 3
	end },
	{ name = "Hit Squad", need = "3 of Assassin, Marksman", bonus = "always: crit 8, cdmg 20", test = function(c)
		return (c.Assassin or 0) + (c.Marksman or 0) >= 3
	end },
}
Synergy.roleRules = roleRules

-- defs: list of character definitions on the team. Returns active bonuses.
function Synergy.compute(defs: { any }, formation: string?): { any }
	local families, roles, cats = {}, {}, {}
	for _, d in defs do
		families[d.family] = (families[d.family] or 0) + 1
		roles[d.role] = (roles[d.role] or 0) + 1
		cats[d.category] = (cats[d.category] or 0) + 1
	end
	local out = {}
	local function push(name: string, note: string, text: string, color: number)
		table.insert(out, { name = name, note = note, text = Describe.hooks(Ability.parseHooks(text)), hooks = Ability.parseHooks(text), color = color })
	end
	for _, key in Categories.familyOrder do
		local n = families[key] or 0
		local fam = Categories.families[key]
		local tier = n >= 5 and 5 or n >= 3 and 3 or n >= 2 and 2 or nil
		if tier then
			push(fam.name, n .. " on team", fam.synergy[tier], fam.color)
		end
	end
	for cat, n in cats do -- five slots, so only one crew is possible
		if n >= 3 then
			push(cat .. " Crew", "3 from one category", "always: dmg 5, taken -5", 0xF4F4F4)
		end
	end
	if #defs >= 3 then
		for _, rule in roleRules do
			if rule.test(roles) then
				push(rule.name, rule.need, rule.bonus, 0xFFC13B)
			end
		end
	end
	for _, pair in Duos.find(defs) do
		local duo = pair.duo
		table.insert(out, { name = duo.name, note = "Hero pair", hooks = {}, color = duo.color, duo = duo,
			text = "Team-up of " .. defs[pair.a].name .. " and " .. defs[pair.b].name .. ", every " .. duo.cd .. "s. Each " .. duo.text:sub(1, 1):lower() .. duo.text:sub(2) })
	end
	local f = Synergy.formations[formation or "Balanced"]
	if f and #defs > 0 then
		push(f.name .. " formation", "Formation", f.bonus, 0x9FF0FF)
	end
	return out
end

return Synergy
