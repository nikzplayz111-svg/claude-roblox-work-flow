--!strict
--[[
	The ability language. Every skill, passive, trait, item power, boon and boss move is a
	short string that compiles to data, which the combat simulator runs and Describe turns
	into text. New content never needs engine changes, and descriptions cannot lie.

	SKILL EFFECTS      target[*hits]:op value[/duration],op ... ; target:op ...
		"enemy:dmg 2.2,stun 1; self:shield 0.8"
		"rand*4:mag 0.7,burn 0.2/3"

	HOOKS (passives, traits, item powers), joined with " & "
		trigger:  onhit 25% cd3 > self:satk 3/10
		static:   lowhp: taken -25, atk 10

	dmg scales with ATK and is reduced by DEF. mag, heal and shield scale with SKILL POWER;
	mag is reduced by RESISTANCE. Percent values are whole numbers (20 = 20%).
]]
local Ability = {}

export type Op = { op: string, v: number, d: number, s: string? }
export type Seg = { target: string, hits: number, ops: { Op } }
export type Hook = {
	kind: string, on: string?, chance: number?, cd: number?, every: number?, segs: { Seg }?,
	when: string?, mods: { [string]: number }?,
}

Ability.Targets = {
	enemy = "the target", weak = "the weakest enemy", far = "the farthest enemy", strong = "the strongest enemy",
	splash = "the target and enemies around it", all = "all enemies", rand = "a random enemy",
	self = "self", ally = "the most injured ally", allies = "all allies",
}
Ability.Friendly = { self = true, ally = true, allies = true }

-- kind: damage | mod (modifies the damage in its segment) | heal | dot | cc | debuff | buff | stack | misc
-- max is the validator's ceiling for v.
Ability.Ops = {
	dmg = { kind = "damage", max = 8 }, mag = { kind = "damage", max = 8 },
	leech = { kind = "mod", max = 100 }, exec = { kind = "mod", max = 150 }, pierce = { kind = "mod", max = 100 },
	heal = { kind = "heal", max = 6 }, shield = { kind = "heal", max = 6 }, hot = { kind = "dot", max = 1.5, name = "Mending", good = true },
	burn = { kind = "dot", max = 1.2, name = "Burn" }, poison = { kind = "dot", max = 1.2, name = "Poison" }, bleed = { kind = "dot", max = 1.2, name = "Bleed" },
	stun = { kind = "cc", max = 4, name = "Stun" }, freeze = { kind = "cc", max = 4, name = "Freeze" },
	silence = { kind = "cc", max = 8, name = "Silence" }, root = { kind = "cc", max = 6, name = "Root" }, taunt = { kind = "cc", max = 8, name = "Taunt" },
	slow = { kind = "debuff", max = 70, name = "Slow", stat = "spd" }, blind = { kind = "debuff", max = 60, name = "Blind", stat = "acc" },
	weaken = { kind = "debuff", max = 60, name = "Weaken", stat = "power" }, sunder = { kind = "debuff", max = 70, name = "Sunder", stat = "def" },
	mark = { kind = "debuff", max = 50, name = "Mark" }, wound = { kind = "debuff", max = 80, name = "Wound" },
	atkup = { kind = "buff", max = 80, name = "ATK", stat = "atk" }, spup = { kind = "buff", max = 80, name = "SP", stat = "sp" },
	defup = { kind = "buff", max = 120, name = "DEF", stat = "def" }, resup = { kind = "buff", max = 120, name = "RES", stat = "res" },
	spdup = { kind = "buff", max = 80, name = "SPD", stat = "spd" }, critup = { kind = "buff", max = 80, name = "CRIT", stat = "crit" },
	evaup = { kind = "buff", max = 60, name = "EVA", stat = "eva" }, regenup = { kind = "buff", max = 150, name = "REGEN", stat = "regen" },
	guard = { kind = "buff", max = 70, name = "Guard" }, thorns = { kind = "buff", max = 80, name = "Thorns" },
	satk = { kind = "stack", max = 15, name = "ATK", stat = "atk" }, ssp = { kind = "stack", max = 15, name = "SP", stat = "sp" },
	sdef = { kind = "stack", max = 15, name = "DEF", stat = "def" }, sspd = { kind = "stack", max = 12, name = "SPD", stat = "spd" },
	scrit = { kind = "stack", max = 12, name = "CRIT", stat = "crit" }, seva = { kind = "stack", max = 8, name = "EVA", stat = "eva" },
	energy = { kind = "misc", max = 60 }, drain = { kind = "misc", max = 80 }, cleanse = { kind = "misc", max = 9 }, dispel = { kind = "misc", max = 9 },
	knock = { kind = "misc", max = 8 }, leap = { kind = "misc", max = 1 }, selfhurt = { kind = "misc", max = 40 },
	revive = { kind = "misc", max = 80 }, summon = { kind = "misc", max = 4 },
} :: { [string]: any }

Ability.Triggers = {
	onstart = "At the start of battle", onhit = "On hit", oncrit = "On a critical hit", onkill = "On a kill", onhurt = "When hit",
	ondodge = "On a dodge", oncast = "After using a skill", onult = "After using the ultimate", onheal = "After healing or shielding an ally",
	onallydeath = "When an ally falls", onlow = "The first time HP drops below 40%", every = "Every",
}

Ability.Conditions = {
	always = "", team = "All allies gain", lowhp = "Below 40% HP:", highhp = "Above 70% HP:", vsboss = "Against bosses:",
	vslow = "Against enemies below 40% HP:", vshigh = "Against enemies above 70% HP:", vsstrong = "Against enemies with more HP:",
	vsdebuff = "Against debuffed enemies:", perdead = "Per fallen ally:", perally = "Per living ally:", perfoe = "Per living enemy:",
	alone = "When last standing:", early = "First 12s of battle:", late = "After 20s of battle:", shielded = "While shielded:",
	crowd = "With 3+ enemies alive:", duel = "With 1 enemy alive:",
}

-- Static modifier stats. unit "%" multiplies, "+" adds flat points.
Ability.ModNames = {
	dmg = "damage dealt", taken = "damage taken", hp = "HP", atk = "ATK", sp = "SP", def = "DEF", res = "RES", spd = "SPD", regen = "REGEN",
	crit = "CRIT", cdmg = "CRIT DMG", eva = "EVA", acc = "ACC", heal = "healing done", loot = "loot luck", coins = "coins found", xp = "XP gained",
}

local function trim(s: string): string
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local cache: { [string]: any } = {}

function Ability.parse(text: string): { Seg }
	local hit = cache[text]
	if hit then
		return hit
	end
	local segs: { Seg } = {}
	for part in text:gmatch("[^;]+") do
		local head, body = part:match("^%s*([%a%*%d]+)%s*:%s*(.+)$")
		assert(head and body, "bad effect segment: " .. part)
		local target, hits = (head :: string):match("^(%a+)%*?(%d*)$")
		assert(target and (Ability.Targets :: any)[target], "unknown target: " .. tostring(head))
		local ops: { Op } = {}
		for opText in (body :: string):gmatch("[^,]+") do
			local name, rest = trim(opText):match("^(%a+)%s*(.*)$")
			assert(name and Ability.Ops[name], "unknown op: " .. opText)
			if name == "summon" then
				local what, n = (rest :: string):match("^([%w_]+)%s*(%d*)$")
				assert(what, "bad summon: " .. opText)
				table.insert(ops, { op = name :: string, v = tonumber(n) or 1, d = 0, s = what })
			else
				local v, d = (rest :: string):match("^([%d%.]*)/?([%d%.]*)$")
				assert(v, "bad op value: " .. opText)
				table.insert(ops, { op = name :: string, v = tonumber(v) or 1, d = tonumber(d) or 0 })
			end
		end
		table.insert(segs, { target = target :: string, hits = tonumber(hits) or 1, ops = ops })
	end
	cache[text] = segs
	return segs
end

function Ability.parseHooks(text: string): { Hook }
	local key = "#" .. text
	if cache[key] then
		return cache[key]
	end
	local hooks: { Hook } = {}
	for _, raw in text:split("&") do
		local part = trim(raw)
		local head, body = part:match("^(.-)>(.+)$")
		if head and body then
			local words = trim(head):split(" ")
			assert((Ability.Triggers :: any)[words[1]], "unknown trigger: " .. words[1])
			local hook: Hook = { kind = "trigger", on = words[1], chance = 100, cd = 0, segs = Ability.parse(body) }
			for i = 2, #words do
				local w = words[i]
				if w:match("^[%d%.]+%%$") then
					hook.chance = tonumber(w:sub(1, -2))
				elseif w:match("^cd[%d%.]+$") then
					hook.cd = tonumber(w:sub(3))
				elseif w:match("^[%d%.]+$") then
					hook.every = tonumber(w)
				elseif w ~= "" then
					error("bad trigger word: " .. w)
				end
			end
			assert(hook.on ~= "every" or hook.every, "every needs seconds: " .. part)
			table.insert(hooks, hook)
		else
			local when, list = part:match("^(%a+)%s*:%s*(.+)$")
			assert(when and (Ability.Conditions :: any)[when], "unknown condition: " .. part)
			local mods: { [string]: number } = {}
			for m in (list :: string):gmatch("[^,]+") do
				local stat, v = trim(m):match("^(%a+)%s+(%-?[%d%.]+)$")
				assert(stat and (Ability.ModNames :: any)[stat], "bad modifier: " .. m)
				mods[stat :: string] = tonumber(v) :: number
			end
			table.insert(hooks, { kind = "static", when = when, mods = mods })
		end
	end
	cache[key] = hooks
	return hooks
end

-- "Name|cooldown|effects|vfx" (ultimates pass energy instead of a cooldown)
function Ability.parseSkill(text: string, isUlt: boolean?): any
	local f = text:split("|")
	assert(#f >= 3, "skill needs Name|cd|effects: " .. text)
	local segs = Ability.parse(f[3])
	local n = tonumber(f[2]) or (isUlt and 100 or 8)
	return {
		name = trim(f[1]), cd = isUlt and 0 or n, energy = isUlt and n or 0, fx = f[3], segs = segs,
		vfx = f[4] and trim(f[4]) or Ability.guessVfx(segs),
	}
end

local VFX_BY_OP = { burn = "fire", freeze = "ice", slow = "ice", poison = "venom", bleed = "slash", heal = "heal", hot = "heal", shield = "shield", stun = "slam", mark = "hex", silence = "hex", weaken = "hex", summon = "portal", taunt = "shout" }
function Ability.guessVfx(segs: { Seg }): string
	for _, seg in segs do
		for _, op in seg.ops do
			if (VFX_BY_OP :: any)[op.op] then
				return (VFX_BY_OP :: any)[op.op]
			end
		end
	end
	for _, seg in segs do
		for _, op in seg.ops do
			if op.op == "mag" then
				return "arcane"
			elseif op.op == "dmg" then
				return "slash"
			end
		end
	end
	return "buff"
end

-- What the AI should wait for before casting.
function Ability.intent(segs: { Seg }): string
	local damage, heal, area, buff = false, false, false, false
	for _, seg in segs do
		local friendly = (Ability.Friendly :: any)[seg.target]
		for _, op in seg.ops do
			if op.op == "dmg" or op.op == "mag" then
				damage = true
				if seg.target == "all" or seg.target == "splash" then
					area = true
				end
			elseif (op.op == "heal" or op.op == "hot") and friendly then
				heal = true
			elseif op.op == "revive" then
				return "revive"
			elseif friendly then
				buff = true
			end
		end
	end
	if heal and not damage then
		return "heal"
	elseif area then
		return "area"
	elseif damage then
		return "attack"
	elseif buff then
		return "buff"
	end
	return "control"
end

return Ability
