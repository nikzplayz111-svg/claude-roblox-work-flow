--!strict
--[[
	The auto-battler. Runs one whole room on the server in a few milliseconds and returns a
	timeline of events for the client to play back. The client never decides a number.

	Simulator.run({ units, seed, limit, budget }) -> { win, time, events, views, units }
	Units come from UnitBuilder. x runs 0 (hero side) to 24, y runs 0 to 6.

	Events: { t, kind, ... }
		mv  i x y dash(1 knocked, 2 leap)   en  i energy          cast i slot name vfx targets
		atk i target style    hit src tgt amount flags hp shield     (1 crit 2 magic 4 dot 8 thorns)
		miss src tgt          heal tgt amount hp    sh  tgt shield
		st  tgt kind value dur                      die i
		sum view              warn i dur name       phase i name     up i hp (revived)
		duo i mate id targets (a hero pair's team-up)
]]
local RS = game:GetService("ReplicatedStorage")
local Ability = require(RS.AbilityData.Ability)
local Summons = require(RS.AbilityData.Summons)
local Config = require(RS.Shared.Config)

local Simulator = {}

local DT = 0.1
local FLAT = { crit = true, cdmg = true, eva = true, acc = true }
local HARD = { stun = true, freeze = true }

function Simulator.view(u: any): any
	return { i = u.i, side = u.side, name = u.name, look = u.look, role = u.role, boss = u.boss, giant = u.giant, hp = math.ceil(u.hp), max = math.ceil(u.maxhp), sh = math.ceil(u.sh), en = u.en,
		x = u.x, y = u.y, v = u.variation, ev = u.evo, rarity = u.rarity, melee = u.melee, style = u.style, lv = u.level, uid = u.uid, summon = u.summon, ult = u.ult and u.ult.energy or nil, dead = u.dead or nil }
end

function Simulator.run(args: any): any
	local units: { any } = args.units
	local rng = Random.new(args.seed)
	local limit = args.limit or Config.BATTLE_LIMIT
	local events: { any } = {}
	local t = 0
	local ramp = 1

	local function emit(...)
		table.insert(events, { math.floor(t * 100 + 0.5) / 100, ... })
	end

	-- setup -------------------------------------------------------------------
	local function prepare(u: any)
		u.sh = u.sh or 0
		u.en = u.en or 0
		u.status, u.stacks, u.cc = {}, {}, {}
		u.dealt, u.healed, u.taken = u.dealt or 0, u.healed or 0, u.taken or 0
		u.nextAtk = t + 0.4 + rng:NextNumber() * 0.5
		u.lock, u.retarget, u.nextMove, u.nextDot = 0, 0, 0, t + 1
		u.ready = {}
		for s in u.skills do
			u.ready[s] = t + (s == 1 and 2 or 4.5) + rng:NextNumber() * 1.5
		end
		u.statics, u.triggers = {}, {}
		for _, h in u.hooks do
			if h.kind == "static" then
				table.insert(u.statics, h)
			else
				table.insert(u.triggers, { h = h, at = h.on == "every" and t + h.every or 0 })
			end
		end
	end
	for i, u in units do
		u.i = i
		prepare(u)
	end

	local function alive(side: number): { any }
		local out = {}
		for _, u in units do
			if u.side == side and not u.dead then
				table.insert(out, u)
			end
		end
		return out
	end
	local function countAlive(side: number, realOnly: boolean?): number
		local n = 0
		for _, u in units do
			if u.side == side and not u.dead and not (realOnly and u.summon) then
				n += 1
			end
		end
		return n
	end
	local function countFallen(side: number): number
		local n = 0
		for _, u in units do
			if u.side == side and u.dead and not u.summon then
				n += 1
			end
		end
		return n
	end
	local function dist(a: any, b: any): number
		local dx, dy = a.x - b.x, (a.y - b.y) * 0.8
		return math.sqrt(dx * dx + dy * dy)
	end

	-- stats --------------------------------------------------------------------
	-- How strongly a static condition applies right now (0 = off; per-X conditions count).
	local function weight(u: any, when: string, target: any?): number
		if when == "always" or when == "team" then
			return 1
		elseif when == "lowhp" then
			return u.hp < u.maxhp * 0.4 and 1 or 0
		elseif when == "highhp" then
			return u.hp > u.maxhp * 0.7 and 1 or 0
		elseif when == "perdead" then
			return countFallen(u.side)
		elseif when == "perally" then
			return math.max(countAlive(u.side, true) - 1, 0)
		elseif when == "perfoe" then
			return math.min(countAlive(3 - u.side), 5)
		elseif when == "alone" then
			return countAlive(u.side, true) == 1 and 1 or 0
		elseif when == "early" then
			return t < 12 and 1 or 0
		elseif when == "late" then
			return t > 20 and 1 or 0
		elseif when == "shielded" then
			return u.sh > 0 and 1 or 0
		elseif when == "crowd" then
			return countAlive(3 - u.side) >= 3 and 1 or 0
		elseif when == "duel" then
			return countAlive(3 - u.side) == 1 and 1 or 0
		elseif not target then
			return 0
		elseif when == "vsboss" then
			return target.boss and 1 or 0
		elseif when == "vslow" then
			return target.hp < target.maxhp * 0.4 and 1 or 0
		elseif when == "vshigh" then
			return target.hp > target.maxhp * 0.7 and 1 or 0
		elseif when == "vsstrong" then
			return target.hp > u.hp and 1 or 0
		elseif when == "vsdebuff" then
			for _, s in target.status do
				if s.bad then
					return 1
				end
			end
			return 0
		end
		return 0
	end

	local function modSum(u: any, stat: string, target: any?): number
		local sum = 0
		for _, h in u.statics do
			local v = h.mods[stat]
			if v then
				sum += v * weight(u, h.when, target) * (h.k or 1)
			end
		end
		return sum
	end

	local function stat(u: any, key: string, target: any?): number
		local pct = modSum(u, key, target)
		for _, s in u.status do
			if s.stat == key then
				pct += s.bad and -s.v or s.v
			end
		end
		for _, s in u.stacks do
			if s.stat == key then
				pct += s.v * s.n
			end
		end
		local base = u.stats[key]
		local value = if FLAT[key] then base + pct else base * math.max(1 + pct / 100, 0.1)
		if key == "spd" then
			return math.clamp(value, 30, 320)
		elseif key == "eva" then
			return math.min(value, 55)
		end
		return math.max(value, 0)
	end

	for _, u in units do
		local bonus = 0
		for _, h in u.statics do
			if h.mods.hp and (h.when == "always" or h.when == "team") then
				bonus += h.mods.hp * (h.k or 1)
			end
		end
		local fraction = u.hp / u.maxhp
		u.maxhp *= 1 + bonus / 100
		u.hp = u.maxhp * fraction
	end

	local function has(u: any, kind: string): any?
		for _, s in u.status do
			if s.kind == kind then
				return s
			end
		end
		return nil
	end

	-- forward declarations
	local applySegs: (any, any, number, any?, number, any?) -> ()
	local fire: (any, string, any?, number) -> ()

	local function gainEnergy(u: any, amount: number)
		if u.ult then
			u.en = math.clamp(u.en + amount, 0, u.ult.energy)
		end
	end

	local function kill(u: any, src: any?, depth: number)
		if u.dead then
			return
		end
		u.dead, u.hp, u.sh = true, 0, 0
		u.status = {}
		u.casting = nil
		emit("die", u.i)
		if src and not src.dead and src.side ~= u.side then
			src.kills = (src.kills or 0) + 1
			fire(src, "onkill", nil, depth)
		end
		if not u.summon then
			for _, a in alive(u.side) do
				fire(a, "onallydeath", nil, depth)
			end
		end
	end

	local function giveShield(u: any, amount: number)
		u.sh = math.min(u.sh + amount, u.maxhp * 0.8)
		emit("sh", u.i, math.ceil(u.sh))
	end

	local function heal(src: any, tgt: any, amount: number)
		if tgt.dead then
			return
		end
		local wound = has(tgt, "wound")
		amount *= 1 + modSum(src, "heal") / 100
		if wound then
			amount *= 1 - wound.v / 100
		end
		local gain = math.min(amount, tgt.maxhp - tgt.hp)
		if gain < 1 then
			return
		end
		tgt.hp += gain
		src.healed += gain
		emit("heal", tgt.i, math.ceil(gain), math.ceil(tgt.hp))
	end

	-- Removes HP after shields. Shared by hits, dots and thorns.
	local function lose(src: any?, tgt: any, amount: number, flags: number, depth: number)
		local absorbed = math.min(tgt.sh, amount)
		tgt.sh -= absorbed
		local through = math.min(amount - absorbed, tgt.hp)
		tgt.hp -= through
		tgt.taken += amount
		if src then
			src.dealt += absorbed + through
		end
		emit("hit", src and src.i or 0, tgt.i, math.max(math.floor(amount), 1), flags, math.ceil(math.max(tgt.hp, 0)), math.ceil(tgt.sh))
		gainEnergy(tgt, math.min(through / tgt.maxhp * 55, 10))
		if tgt.hp <= 0.5 then
			kill(tgt, src, depth)
		elseif tgt.hp < tgt.maxhp * 0.4 and not tgt.wentLow then
			tgt.wentLow = true
			fire(tgt, "onlow", src, depth)
		end
	end

	local function mitigate(src: any, defense: number): number
		local k = 60 + 4 * src.level
		return k / (k + defense)
	end

	-- Each level of difference shifts damage, so levels stay worth having next to gear. Heroes who are
	-- very far below a place do less and less there: good gear alone must not carry anyone to the end.
	local function levelGap(src: any, tgt: any): number
		local d = src.level - tgt.level
		if d < -Config.FAR_BELOW then
			return (1 - Config.LEVEL_GAP * Config.FAR_BELOW) * Config.FAR_LOSS ^ (-d - Config.FAR_BELOW)
		end
		return math.min(1 + Config.LEVEL_GAP * d, 1.6)
	end

	-- One attack roll. Returns true when it lands.
	local function strike(src: any, tgt: any, kind: string, v: number, opts: any, depth: number): boolean
		if tgt.dead then
			return false
		end
		local evade = stat(tgt, "eva") * (opts.basic and 1 or 0.55)
		if rng:NextNumber() * 100 > math.clamp(stat(src, "acc", tgt) - evade, 35, 100) then
			emit("miss", src.i, tgt.i)
			fire(tgt, "ondodge", src, depth)
			return false
		end
		local magic = kind == "mag"
		local amount = v * stat(src, magic and "sp" or "atk", tgt)
		amount *= mitigate(src, stat(tgt, magic and "res" or "def") * (1 - (opts.pierce or 0) / 100))
		local weaken = has(src, "weaken")
		if weaken then
			amount *= 1 - weaken.v / 100
		end
		local crit = rng:NextNumber() * 100 < stat(src, "crit", tgt)
		if crit then
			amount *= stat(src, "cdmg", tgt) / 100
		end
		local more = modSum(src, "dmg", tgt)
		if opts.exec and tgt.hp < tgt.maxhp * 0.4 then
			more += opts.exec
		end
		local less = modSum(tgt, "taken", src)
		for _, s in tgt.status do
			if s.kind == "mark" then
				less += s.v
			elseif s.kind == "guard" then
				less -= s.v
			end
		end
		amount *= math.max(1 + more / 100, 0.1) * math.max(1 + less / 100, 0.2) * levelGap(src, tgt) * ramp * (0.95 + rng:NextNumber() * 0.1)
		local before = tgt.hp + tgt.sh
		lose(src, tgt, amount, (crit and 1 or 0) + (magic and 2 or 0), depth)
		if opts.leech then
			heal(src, src, math.min(amount, before) * opts.leech / 100)
		end
		local thorns = has(tgt, "thorns")
		if thorns and opts.basic and not src.dead then
			lose(tgt, src, amount * thorns.v / 100, 8, 2)
		end
		if not src.dead then
			fire(src, "onhit", tgt, depth)
			if crit then
				fire(src, "oncrit", tgt, depth)
			end
		end
		if not tgt.dead then
			fire(tgt, "onhurt", src, depth)
		end
		return true
	end

	local function addStatus(src: any, tgt: any, op: any, scale: number)
		local info = Ability.Ops[op.op]
		local cc = info.kind == "cc"
		local dur = cc and op.v or op.d
		local bad = info.kind == "debuff" or cc or (info.kind == "dot" and not info.good)
		if bad then
			local k = 60 + 4 * src.level
			local res = stat(tgt, "res")
			dur *= 1 - 0.5 * res / (res + k)
			if cc and op.op ~= "taunt" then
				if tgt.boss then
					dur *= 0.4
				end
				-- repeated control wears off: each one within 8s halves the next
				local last = tgt.cc
				if last.at and t - last.at < 8 then
					last.n += 1
				else
					last.n = 0
				end
				last.at = t
				dur *= 0.5 ^ last.n
				if dur < 0.2 then
					return
				end
			end
		end
		local value = op.v
		if info.kind == "dot" then
			local power = info.good and stat(src, "sp") or math.max(stat(src, "atk"), stat(src, "sp"))
			value = op.v * scale * power
		end
		for _, s in tgt.status do
			if s.kind == op.op and (info.kind ~= "dot" or s.src == src) then
				s.v = math.max(s.v, value)
				s.untilT = math.max(s.untilT, t + dur)
				s.src = src
				emit("st", tgt.i, op.op, info.kind == "dot" and 0 or value, math.floor(dur * 10) / 10)
				return
			end
		end
		table.insert(tgt.status, { kind = op.op, group = info.kind, v = value, untilT = t + dur, src = src, bad = bad, stat = info.stat, good = info.good })
		emit("st", tgt.i, op.op, info.kind == "dot" and 0 or value, math.floor(dur * 10) / 10)
		if HARD[op.op] and tgt.casting then
			tgt.casting = nil -- interrupted
			emit("phase", tgt.i, "Interrupted!")
		end
	end

	local function summon(owner: any, key: string, n: number)
		local def = (Summons :: any)[key]
		if not def then
			return
		end
		for _ = 1, n do
			local mine, team = 0, 0
			for _, u in units do
				if u.summon and not u.dead and u.side == owner.side then
					team += 1
					if u.owner == owner then
						mine += 1
					end
				end
			end
			if mine >= 4 or team >= 6 then
				return
			end
			local power = math.max(owner.stats.atk, owner.stats.sp)
			local bulk = owner.boss and 0.35 or 1 -- a boss's helpers are not mini bosses
			local dir = owner.side == 1 and 1 or -1
			local u: any = {
				i = #units + 1, side = owner.side, name = def.name, look = def.look, role = "Summon", ai = "brute", level = owner.level, summon = true, owner = owner,
				stats = { hp = owner.maxhp * def.hp * bulk, atk = power * def.atk, def = owner.stats.def * def.def, spd = def.spd, crit = owner.stats.crit * 0.5, cdmg = 150, acc = 95, eva = 5, range = def.range, sp = power * def.atk, res = owner.stats.res * def.def, regen = 0 },
				skills = {}, hooks = {}, style = def.style, melee = def.range < 3, rooted = def.rooted, threat = def.threat or 1, basic = { segs = Ability.parse("enemy:dmg 1") }, scale = 1,
				x = math.clamp(owner.x + dir * (1.2 + rng:NextNumber()), 1, 23), y = math.clamp(owner.y + rng:NextNumber() * 3 - 1.5, 0, 6), expires = t + def.life,
			}
			u.hp, u.maxhp = u.stats.hp, u.stats.hp
			prepare(u)
			u.nextAtk = t + 0.6
			table.insert(units, u)
			emit("sum", Simulator.view(u))
		end
	end

	local function resolve(u: any, target: string, main: any?): { any }
		if target == "self" then
			return { u }
		elseif target == "allies" then
			return alive(u.side)
		elseif target == "ally" then
			local best, low = u, 2
			for _, a in alive(u.side) do
				local f = a.hp / a.maxhp + (a.summon and 0.5 or 0)
				if f < low then
					best, low = a, f
				end
			end
			return { best }
		end
		local foes = alive(3 - u.side)
		if #foes == 0 then
			return {}
		end
		if not main or main.dead or main.side == u.side then
			main = u.target
			if not main or main.dead then
				main = foes[1]
			end
		end
		if target == "all" then
			return foes
		elseif target == "rand" then
			return { foes[rng:NextInteger(1, #foes)] }
		elseif target == "splash" then
			local out = { main }
			for _, f in foes do
				if f ~= main and dist(f, main) < 3.6 then
					table.insert(out, f)
				end
			end
			return out
		elseif target == "weak" or target == "far" or target == "strong" then
			local best, score = foes[1], -math.huge
			for _, f in foes do
				local s = if target == "weak" then -f.hp - f.sh elseif target == "far" then dist(u, f) else f.hp + f.stats.atk * 3
				if s > score then
					best, score = f, s
				end
			end
			return { best }
		end
		return { main }
	end

	function applySegs(u: any, segs: any, scale: number, main: any?, depth: number, seen: any?)
		for _, seg in segs do
			local opts: any = {}
			for _, op in seg.ops do
				if Ability.Ops[op.op].kind == "mod" then
					opts[op.op] = op.v
				end
			end
			if seen and seen.basic then
				opts.basic = true
			end
			for _ = 1, seg.hits do
				for _, tgt in resolve(u, seg.target, main) do
					local landed = true
					for _, op in seg.ops do
						if u.dead then
							return
						end
						local o = op.op
						local kind = Ability.Ops[o].kind
						if kind == "damage" then
							landed = strike(u, tgt, o, op.v * scale, opts, depth)
						elseif o == "revive" then
							for _, a in units do
								if a.side == u.side and a.dead and not a.summon then
									a.dead = nil
									a.hp = a.maxhp * op.v / 100
									a.status, a.stacks = {}, {}
									a.nextAtk, a.target = t + 0.8, nil
									emit("up", a.i, math.ceil(a.hp))
									break
								end
							end
						elseif not landed or tgt.dead then
							continue
						elseif o == "heal" then
							heal(u, tgt, op.v * scale * stat(u, "sp"))
						elseif o == "shield" then
							local amount = op.v * scale * stat(u, "sp") * (1 + modSum(u, "heal") / 100)
							u.healed += amount
							giveShield(tgt, amount)
						elseif kind == "stack" then
							local s = tgt.stacks[o]
							if not s then
								s = { stat = Ability.Ops[o].stat, v = op.v, n = 0 }
								tgt.stacks[o] = s
							end
							s.v = math.max(s.v, op.v)
							s.n = math.min(s.n + 1, math.max(op.d, 1))
						elseif kind == "dot" or kind == "cc" or kind == "debuff" or kind == "buff" then
							addStatus(u, tgt, op, scale)
						elseif o == "energy" then
							gainEnergy(tgt, op.v)
						elseif o == "drain" then
							if tgt.ult then
								gainEnergy(tgt, -op.v)
							else
								for s in tgt.ready do
									tgt.ready[s] = math.max(tgt.ready[s], t) + op.v / 20 * (tgt.boss and 0.5 or 1)
								end
							end
						elseif o == "cleanse" or o == "dispel" then
							for i = #tgt.status, 1, -1 do
								local s = tgt.status[i]
								if (o == "cleanse") == (s.bad == true) then
									table.remove(tgt.status, i)
								end
							end
							if o == "cleanse" then
								emit("st", tgt.i, "cleanse", 0, 0)
							end
						elseif o == "knock" and not tgt.boss then
							tgt.x = math.clamp(tgt.x + (tgt.side == 1 and -1 or 1) * op.v * 0.7, 0.5, 23.5)
							emit("mv", tgt.i, math.floor(tgt.x * 100) / 100, math.floor(tgt.y * 100) / 100, 1)
						elseif o == "leap" then
							local side = tgt.x > u.x and -1 or 1
							u.x, u.y = math.clamp(tgt.x + side * 1.3, 0.5, 23.5), tgt.y
							u.target, u.retarget = tgt, t + 3
							emit("mv", u.i, math.floor(u.x * 100) / 100, math.floor(u.y * 100) / 100, 2)
						elseif o == "selfhurt" then
							local cost = u.hp * op.v / 100
							u.hp -= cost
							emit("hit", u.i, u.i, math.floor(cost), 4, math.ceil(u.hp), math.ceil(u.sh))
						elseif o == "summon" then
							summon(u, op.s, op.v)
						end
					end
				end
			end
		end
	end

	-- Trigger effects run at depth + 1. Only depth 0 actions can set off hit triggers, so
	-- chains always end.
	function fire(u: any, on: string, other: any?, depth: number)
		if depth >= 1 and on ~= "onkill" and on ~= "onlow" and on ~= "onallydeath" or depth >= 3 or u.dead then
			return
		end
		for _, tr in u.triggers do
			local h = tr.h
			if h.on == on and t >= tr.at and (h.chance >= 100 or rng:NextNumber() * 100 < h.chance) then
				tr.at = t + (h.cd > 0 and h.cd or 0)
				applySegs(u, h.segs, h.k or 1, other, depth + 1)
			end
		end
	end

	-- brains -------------------------------------------------------------------
	local function pickTarget(u: any): any
		local taunt = has(u, "taunt")
		if taunt and not taunt.src.dead then
			return taunt.src
		end
		local foes = alive(3 - u.side)
		local best, score = nil, -math.huge
		local mode = u.ai or u.role
		for _, f in foes do
			local d = dist(u, f)
			local s = -d
			if mode == "Assassin" or mode == "hunter" then
				s = -(f.hp + f.sh) / u.stats.atk * 1.2 - d * 0.15 + (f.threat or 1) * 0.6
			elseif mode == "Mage" or mode == "caster" then
				local near = 0
				for _, g in foes do
					if g ~= f and dist(f, g) < 3.6 then
						near += 1
					end
				end
				s = near * 2.5 - d * 0.4 + (f.threat or 1) * 0.5
			elseif mode == "Controller" or mode == "Specialist" then
				s = f.stats.atk / 20 + f.hp / 400 - d * 0.5
			elseif mode == "Marksman" then
				s = -d * 0.5 + (1 - f.hp / f.maxhp) * 5
			elseif mode == "Tank" or mode == "guard" then
				-- step in front of whoever is bothering the weakest teammate
				s = -d + (f.target and f.target ~= u and f.target.side == u.side and (1 - f.target.hp / f.target.maxhp) * 7 or 0)
			else
				s = -d + (f.threat or 1) * 1.6
			end
			if f == u.target then
				s += 1.2
			end
			if s > score then
				best, score = f, s
			end
		end
		return best
	end

	local function hasLeap(segs: any): boolean
		for _, seg in segs do
			for _, op in seg.ops do
				if op.op == "leap" then
					return true
				end
			end
		end
		return false
	end

	local function wants(u: any, skill: any, waited: number): boolean
		skill.intent = skill.intent or Ability.intent(skill.segs)
		local intent = skill.intent
		local target = u.target
		if intent == "heal" then
			for _, a in alive(u.side) do
				if not a.summon and a.hp < a.maxhp * (skill.energy > 0 and 0.65 or 0.78) then
					return true
				end
			end
			return false
		elseif intent == "revive" then
			if countFallen(u.side) > 0 then
				return true
			end
			for _, a in alive(u.side) do
				if a.hp < a.maxhp * 0.4 then
					return waited > 4
				end
			end
			return false
		elseif intent == "buff" then
			return target ~= nil and (dist(u, target) < math.max(u.stats.range + 1, 7) or waited > 3)
		end
		if not target then
			return false
		end
		if skill.local_ == nil then
			skill.local_ = false
			for _, seg in skill.segs do
				if seg.target == "enemy" or seg.target == "splash" then
					skill.local_ = true
				end
			end
			if hasLeap(skill.segs) then
				skill.local_ = false
			end
		end
		if skill.local_ and dist(u, target) > math.max(stat(u, "range"), 3) + 0.8 then
			return false
		end
		if intent == "area" then
			return countAlive(3 - u.side) >= 2 or target.boss or waited > 2.5
		end
		return true
	end

	local function cast(u: any, slot: number, skill: any)
		local ids = {}
		for _, seg in skill.segs do
			if seg.target ~= "rand" then
				for _, x in resolve(u, seg.target, u.target) do
					if #ids < 6 and not table.find(ids, x.i) then
						table.insert(ids, x.i)
					end
				end
			end
		end
		emit("cast", u.i, slot, skill.name, skill.vfx, ids)
		u.lock = t + 0.5
		u.nextAtk = math.max(u.nextAtk, t + 0.55)
		if slot == 3 then
			u.en = 0
			emit("en", u.i, 0)
		elseif slot <= 2 then
			u.ready[slot] = t + skill.cd / (0.5 + stat(u, "spd") / 200)
		end
		local healedBefore = u.healed
		applySegs(u, skill.segs, u.scale, u.target, 0)
		if not u.dead then
			fire(u, slot == 3 and "onult" or "oncast", u.target, 0)
			if u.healed > healedBefore then
				fire(u, "onheal", nil, 0)
			end
		end
	end

	local function act(u: any)
		-- phases and wind-ups for bosses
		if u.phases then
			local p = u.phases[(u.phase or 0) + 1]
			if p and (u.hp <= u.maxhp * p.at or p.time and t >= p.time) then
				u.phase = (u.phase or 0) + 1
				emit("phase", u.i, p.name)
				for _, h in p.hooks do
					table.insert(u.statics, h)
				end
				u.casting = { at = t + 1.2, segs = p.segs, name = p.name, slot = 4, vfx = Ability.guessVfx(p.segs), forced = true }
				emit("warn", u.i, 1.2, p.name)
			end
		end
		if u.casting then
			if t >= u.casting.at then
				local c = u.casting
				u.casting = nil
				cast(u, c.slot, c)
			end
			return
		end
		if t < u.lock then
			return
		end
		if t >= u.retarget or not u.target or u.target.dead then
			u.target = pickTarget(u)
			u.retarget = t + 0.8
		end
		local target = u.target
		if not target then
			return
		end
		if not has(u, "silence") then
			if u.ult and u.en >= u.ult.energy then
				u.fullAt = u.fullAt or t
				if wants(u, u.ult, t - u.fullAt) then
					u.fullAt = nil
					cast(u, 3, u.ult)
					return
				end
			end
			for slot, skill in u.skills do
				if t >= u.ready[slot] and wants(u, skill, t - u.ready[slot]) then
					if u.boss then
						u.casting = { at = t + 1.3, segs = skill.segs, name = skill.name, slot = slot, cd = skill.cd, vfx = skill.vfx }
						emit("warn", u.i, 1.3, skill.name)
					else
						cast(u, slot, skill)
					end
					return
				end
			end
		end
		local reach = stat(u, "range")
		local d = dist(u, target)
		if d <= reach + 0.35 then
			if t >= u.nextAtk then
				u.nextAtk = t + 1.55 / (stat(u, "spd") / 100)
				emit("atk", u.i, target.i, u.style)
				applySegs(u, u.basic.segs, u.scale, target, 0, { basic = true })
				gainEnergy(u, 7)
			end
		elseif not has(u, "root") and not u.rooted then
			local step = (4.4 + stat(u, "spd") * 0.036) * DT
			local lane = ((u.i % 3) - 1) * 0.9
			local goalY = math.clamp(target.y + (u.melee and lane or 0), 0, 6)
			local dx, dy = target.x - u.x, goalY - u.y
			local len = math.max(math.sqrt(dx * dx + dy * dy), 0.01)
			u.x += dx / len * step
			u.y += dy / len * step * 0.9
			u.stepped = true
			if t >= u.nextMove or not u.walking then
				u.nextMove, u.walking = t + 0.4, true
				emit("mv", u.i, math.floor(u.x * 100) / 100, math.floor(u.y * 100) / 100)
			end
		end
	end

	-- hero pairs: when both are free, they strike together
	local duos: { any } = {}
	for _, u in units do
		if u.duo then
			table.insert(duos, { a = u, b = u.duo.mate, def = u.duo.def, at = t + u.duo.def.first + #duos * 3 + rng:NextNumber() * 2 })
		end
	end
	local function free(u: any): boolean
		return not u.dead and not u.casting and t >= u.lock and not has(u, "stun") and not has(u, "freeze") and not has(u, "silence")
	end
	local function teamUp(d: any)
		local a, b = d.a, d.b
		if t < d.at or not free(a) or not free(b) then
			return
		end
		local main = a.target and not a.target.dead and a.target or pickTarget(a)
		if not main then
			return
		end
		d.at = t + d.def.cd
		local ids = {}
		for _, seg in d.def.segs.dmg do
			if seg.target == "rand" then
				continue
			end
			for _, x in resolve(a, seg.target, main) do
				if #ids < 8 and not table.find(ids, x.i) then
					table.insert(ids, x.i)
				end
			end
		end
		if #ids == 0 then
			ids[1] = main.i
		end
		emit("duo", a.i, b.i, d.def.id, ids)
		for _, u in { a, b } do
			u.lock = t + 0.8
			u.nextAtk = math.max(u.nextAtk, t + 0.9)
			u.duos = (u.duos or 0) + 1
			applySegs(u, u.stats.sp > u.stats.atk and d.def.segs.mag or d.def.segs.dmg, u.scale, main, 0)
		end
	end

	-- run -----------------------------------------------------------------------
	local views = {}
	for _, u in units do
		table.insert(views, Simulator.view(u))
	end
	for _, u in units do
		if not u.dead then
			fire(u, "onstart", nil, 0)
		end
	end

	local win = false
	local nextEnergy = 1
	local slice = os.clock()
	while t < limit do
		t += DT
		if args.budget and os.clock() - slice > args.budget then
			task.wait() -- let the rest of the server breathe
			slice = os.clock()
		end
		if t > Config.SUDDEN_DEATH_AT then
			ramp = 1 + (t - Config.SUDDEN_DEATH_AT) * 0.05
		end
		for _, d in duos do
			teamUp(d)
		end
		local order = table.clone(units)
		for _, u in order do
			if u.dead then
				continue
			end
			if u.expires and t >= u.expires then
				kill(u, nil, 3)
				continue
			end
			for i = #u.status, 1, -1 do
				if t >= u.status[i].untilT + 0.05 then
					table.remove(u.status, i)
				end
			end
			if t >= u.nextDot then
				u.nextDot += 1
				for _, s in table.clone(u.status) do
					if s.group == "dot" and not u.dead then
						if s.good then
							heal(s.src, u, s.v)
						else
							lose(s.src, u, s.v * mitigate(s.src, stat(u, "res") * 0.5) * levelGap(s.src, u) * ramp, 4, 2)
						end
					end
				end
				if u.dead then
					continue
				end
			end
			for _, tr in u.triggers do
				if tr.h.on == "every" and t >= tr.at then
					tr.at = t + tr.h.every
					if tr.h.chance >= 100 or rng:NextNumber() * 100 < tr.h.chance then
						applySegs(u, tr.h.segs, tr.h.k or 1, u.target, 1)
					end
				end
			end
			if u.ult then
				gainEnergy(u, stat(u, "regen") * DT)
			end
			u.stepped = false
			if not u.dead and not has(u, "stun") and not has(u, "freeze") then
				act(u)
			end
			if u.walking and not u.stepped then
				-- the client walks from point to point, so it needs the last one too
				u.walking = false
				if not u.dead then
					emit("mv", u.i, math.floor(u.x * 100) / 100, math.floor(u.y * 100) / 100)
				end
			end
		end
		if t >= nextEnergy then
			nextEnergy += 1
			for _, u in units do
				if u.ult and not u.dead then
					emit("en", u.i, math.floor(u.en))
				end
			end
		end
		if countAlive(2) == 0 then
			win = true
			break
		elseif countAlive(1, true) == 0 then
			break
		end
	end
	return { win = win, time = math.floor(t * 100) / 100, events = events, views = views, units = units }
end

return Simulator
