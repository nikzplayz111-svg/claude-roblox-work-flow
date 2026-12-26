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

return Describe
