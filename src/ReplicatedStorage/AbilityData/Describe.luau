--!strict
-- Turns compiled ability data into player-facing text. `scale` is the skill-level multiplier.
local Ability = require(script.Parent.Ability)

local Describe = {}

local function num(n: number): string
	if math.abs(n - math.round(n)) < 0.05 then
		return tostring(math.round(n))
	end
	return string.format("%.1f", n)
end

local function join(list: { string }): string
	if #list <= 1 then
		return list[1] or ""
	end
	return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

local function pct(v: number, scale: number): string
	return num(v * 100 * scale) .. "%"
end

function Describe.effects(segs: any, scale: number?): string
	local k = scale or 1
	local sentences: { string } = {}
	for _, seg in segs do
		local who = (Ability.Targets :: any)[seg.target]
		local hits = if seg.hits > 1 then " x" .. seg.hits else ""
		local deals: { string }, extras: { string }, inflicts: { string }, gains: { string }, others: { string } = {}, {}, {}, {}, {}
		for _, op in seg.ops do
			local info = Ability.Ops[op.op]
			local o, v, d = op.op, op.v, op.d
			if o == "dmg" then
				table.insert(deals, pct(v, k) .. " ATK damage" .. hits)
			elseif o == "mag" then
				table.insert(deals, pct(v, k) .. " SP magic damage" .. hits)
			elseif o == "leech" then
				table.insert(extras, "healing self for " .. num(v) .. "% of it")
			elseif o == "exec" then
				table.insert(extras, "+" .. num(v) .. "% against targets below 40% HP")
			elseif o == "pierce" then
				table.insert(extras, "ignoring " .. num(v) .. "% of defenses")
			elseif o == "heal" then
				table.insert(others, "heals " .. who .. " for " .. pct(v, k) .. " SP")
			elseif o == "shield" then
				table.insert(others, "shields " .. who .. " for " .. pct(v, k) .. " SP")
			elseif o == "hot" then
				table.insert(others, "mends " .. who .. " for " .. pct(v, k) .. " SP per second for " .. num(d) .. "s")
			elseif info.kind == "dot" then
				table.insert(inflicts, info.name .. " (" .. pct(v, k) .. " per second, " .. num(d) .. "s)")
			elseif info.kind == "cc" then
				table.insert(if o == "taunt" then others else inflicts, if o == "taunt" then "taunts enemies for " .. num(v) .. "s" else info.name .. " (" .. num(v) .. "s)")
			elseif info.kind == "debuff" then
				table.insert(inflicts, num(v) .. "% " .. info.name .. " (" .. num(d) .. "s)")
			elseif o == "guard" then
				table.insert(gains, num(v) .. "% damage reduction (" .. num(d) .. "s)")
			elseif o == "thorns" then
				table.insert(gains, num(v) .. "% thorns (" .. num(d) .. "s)")
			elseif info.kind == "buff" then
				local flat = o == "critup" or o == "evaup"
				table.insert(gains, "+" .. num(v) .. (flat and " " or "% ") .. info.name .. " (" .. num(d) .. "s)")
			elseif info.kind == "stack" then
				local flat = o == "scrit" or o == "seva"
				table.insert(gains, "+" .. num(v) .. (flat and " " or "% ") .. info.name .. " (stacks " .. num(math.max(d, 1)) .. "x)")
			elseif o == "energy" then
				table.insert(gains, num(v) .. " energy")
			elseif o == "drain" then
				table.insert(others, "drains " .. num(v) .. " energy from " .. who)
			elseif o == "cleanse" then
				table.insert(others, "cleanses " .. who)
			elseif o == "dispel" then
				table.insert(others, "strips buffs from " .. who)
			elseif o == "knock" then
				table.insert(others, "knocks " .. who .. " back")
			elseif o == "leap" then
				table.insert(others, "leaps to " .. who)
			elseif o == "selfhurt" then
				table.insert(others, "costs " .. num(v) .. "% of current HP")
			elseif o == "revive" then
				table.insert(others, "revives a fallen ally at " .. num(v) .. "% HP")
			elseif o == "summon" then
				table.insert(others, "summons " .. (v > 1 and num(v) .. " " or "a ") .. ((op.s or "helper"):gsub("_", " ")))
			end
		end
		local parts: { string } = {}
		if #deals > 0 then
			local s = "deals " .. join(deals) .. " to " .. who
			if #extras > 0 then
				s ..= " (" .. table.concat(extras, ", ") .. ")"
			end
			table.insert(parts, s)
		end
		if #inflicts > 0 then
			table.insert(parts, "inflicts " .. join(inflicts) .. (#deals > 0 and "" or " on " .. who))
		end
		if #gains > 0 then
			table.insert(parts, (seg.target == "self" and "gains " or "grants " .. who .. " ") .. join(gains))
		end
		for _, o in others do
			table.insert(parts, o)
		end
		if #parts > 0 then
			local s = join(parts)
			table.insert(sentences, s:sub(1, 1):upper() .. s:sub(2) .. ".")
		end
	end
	return table.concat(sentences, " ")
end

local FLAT = { crit = true, cdmg = true, eva = true, acc = true }
function Describe.mods(mods: { [string]: number }): string
	local keys = {}
	for stat in mods do
		table.insert(keys, stat)
	end
	table.sort(keys)
	local out = {}
	for _, stat in keys do
		local v = mods[stat]
		local name = (Ability.ModNames :: any)[stat]
		table.insert(out, name == "damage taken" and num(math.abs(v)) .. (v < 0 and "% less " or "% more ") .. name or (v >= 0 and "+" or "") .. num(v) .. (FLAT[stat] and " " or "% ") .. name)
	end
	return join(out)
end

function Describe.hooks(hooks: any): string
	local out = {}
	for _, h in hooks do
		if h.kind == "static" then
			local pre = (Ability.Conditions :: any)[h.when]
			table.insert(out, (pre ~= "" and pre .. " " or "") .. Describe.mods(h.mods) .. ".")
		else
			local pre = (Ability.Triggers :: any)[h.on]
			if h.on == "every" then
				pre ..= " " .. num(h.every) .. "s"
			end
			if h.chance < 100 then
				pre ..= " (" .. num(h.chance) .. "% chance)"
			end
			if h.cd > 0 then
				pre ..= ", at most every " .. num(h.cd) .. "s"
			end
			table.insert(out, pre .. ": " .. Describe.effects(h.segs))
		end
	end
	return table.concat(out, " ")
end

-- the same in full words, for items and potions ----------------------------------------------
local LONG = { dmg = "damage", hp = "Health", atk = "Attack", sp = "Skill Power", def = "Defense", res = "Resistance", spd = "Speed", regen = "Energy Regen",
	crit = "Critical Rate", cdmg = "Critical Damage", eva = "Evasion", acc = "Accuracy", heal = "healing", loot = "loot luck", coins = "coins", xp = "XP" } :: { [string]: string }
local WHEN = { always = "", team = "The whole team: ", lowhp = "Below 40% health: ", highhp = "Above 70% health: ", vsboss = "Against bosses: ",
	vslow = "Against enemies below 40% health: ", vshigh = "Against enemies above 70% health: ", vsstrong = "Against enemies with more health than the wearer: ",
	vsdebuff = "Against enemies that are burning, slowed or weakened in any way: ", perdead = "For every fallen ally: ", early = "In the first 12 seconds: ",
	late = "After 20 seconds: ", shielded = "While shielded: " } :: { [string]: string }
local ON = { onstart = "At the start of a fight", onhit = "On hit", oncrit = "On a critical hit", onkill = "After beating an enemy", onhurt = "When hit", ondodge = "After a dodge",
	oncast = "After a skill", onult = "After the ultimate", onheal = "After healing or shielding an ally", onallydeath = "When an ally falls", onlow = "The first time health drops below 40%" } :: { [string]: string }
local LOWERS = { blind = "Accuracy", weaken = "damage", sunder = "Defense" } :: { [string]: string }
local STOPS = { stun = "stuns", freeze = "freezes", silence = "silences", root = "holds" } :: { [string]: string }
local DOTS = { burn = "burns", poison = "poisons", bleed = "wounds" } :: { [string]: string }

local function plainMods(mods: { [string]: number }): string
	local keys, list = {}, {}
	for stat in mods do
		table.insert(keys, stat)
	end
	table.sort(keys)
	for _, stat in keys do
		local v = mods[stat]
		table.insert(list, stat == "taken" and "takes " .. num(math.abs(v)) .. "% " .. (v < 0 and "less" or "more") .. " damage" or (v >= 0 and "+" or "") .. num(v) .. "% " .. LONG[stat])
	end
	return join(list)
end

local function plainEffects(segs: any, wearer: string): string
	local list: { string } = {}
	for _, seg in segs do
		local who = seg.target == "self" and wearer or (Ability.Targets :: any)[seg.target]
		local many = seg.target == "all" or seg.target == "allies"
		local function add(text: string)
			table.insert(list, text)
		end
		local hits: { string }, extras: { string } = {}, {}
		for _, op in seg.ops do
			if op.op == "dmg" or op.op == "mag" then
				table.insert(hits, num(op.v * 100) .. "% " .. (op.op == "dmg" and "Attack" or "Skill Power"))
			elseif op.op == "leech" then
				table.insert(extras, "healing " .. wearer .. " for " .. num(op.v) .. "% of it")
			elseif op.op == "exec" then
				table.insert(extras, num(op.v) .. "% more below 40% health")
			elseif op.op == "pierce" then
				table.insert(extras, "ignoring " .. num(op.v) .. "% of defenses")
			end
		end
		if #hits > 0 then
			add("hits " .. who .. " for " .. join(hits) .. (seg.hits > 1 and ", " .. seg.hits .. " times" or "") .. (#extras > 0 and " (" .. table.concat(extras, ", ") .. ")" or ""))
		end
		for _, op in seg.ops do
			local info = Ability.Ops[op.op]
			local o, v, time = op.op, num(op.v), " for " .. num(op.d) .. "s"
			if o == "heal" or o == "shield" then
				add((o == "heal" and "heals " or "shields ") .. who .. " for " .. num(op.v * 100) .. "% Skill Power")
			elseif o == "hot" then
				add("heals " .. who .. " for " .. num(op.v * 100) .. "% Skill Power a second" .. time)
			elseif DOTS[o] then
				add(DOTS[o] .. " " .. who .. " for " .. num(op.v * 100) .. "% power a second" .. time)
			elseif o == "taunt" then
				add("makes enemies attack " .. wearer .. " for " .. v .. "s")
			elseif STOPS[o] then
				add(STOPS[o] .. " " .. who .. (o == "root" and " in place" or "") .. " for " .. v .. "s")
			elseif o == "slow" then
				add("slows " .. who .. " by " .. v .. "%" .. time)
			elseif LOWERS[o] then
				add("lowers the " .. LOWERS[o] .. " of " .. who .. " by " .. v .. "%" .. time)
			elseif o == "mark" then
				add("makes " .. who .. " take " .. v .. "% more damage" .. time)
			elseif o == "wound" then
				add("lowers healing on " .. who .. " by " .. v .. "%" .. time)
			elseif o == "guard" then
				add(who .. (many and " take " or " takes ") .. v .. "% less damage" .. time)
			elseif o == "thorns" then
				add("sends " .. v .. "% of basic attacks on " .. who .. " back" .. time)
			elseif info.kind == "buff" then
				add("gives " .. who .. " +" .. v .. "% " .. LONG[info.stat] .. time)
			elseif info.kind == "stack" then
				add("gives " .. who .. " +" .. v .. "% " .. LONG[info.stat] .. ", up to " .. num(math.max(op.d, 1)) .. " times")
			elseif o == "energy" then
				add("gives " .. who .. " " .. v .. " energy")
			elseif o == "drain" then
				add("takes " .. v .. " energy from " .. who)
			elseif o == "cleanse" then
				add("removes everything bad from " .. who)
			elseif o == "dispel" then
				add("removes everything good from " .. who)
			elseif o == "knock" then
				add("pushes " .. who .. " back")
			elseif o == "leap" then
				add("leaps to " .. who)
			elseif o == "selfhurt" then
				add("costs " .. v .. "% of current health")
			elseif o == "revive" then
				add("brings back a fallen ally with " .. v .. "% health")
			elseif o == "summon" then
				add("calls " .. (op.v > 1 and v or "a") .. " " .. ((op.s or "helper"):gsub("_", " ")) .. (op.v > 1 and "s" or "") .. " to help")
			end
		end
	end
	return join(list)
end

-- One sentence for each hook. wearer: what to call the hero who has it.
function Describe.plain(hooks: any, wearer: string?): { string }
	local out = {}
	for _, h in hooks do
		local text
		if h.kind == "static" then
			text = (WHEN[h.when] or (Ability.Conditions :: any)[h.when] .. " ") .. plainMods(h.mods)
		else
			text = (h.on == "every" and "Every " .. num(h.every) .. " seconds" or ON[h.on]) .. (h.chance < 100 and ", " .. num(h.chance) .. "% chance" or "")
				.. (h.cd > 0 and " (at most every " .. num(h.cd) .. "s)" or "") .. ": " .. plainEffects(h.segs, wearer or "the wearer")
		end
		table.insert(out, text:sub(1, 1):upper() .. text:sub(2) .. ".")
	end
	return out
end

return Describe
