--!strict
--[[
	The rules of the forge. The client plays it, the server works the score out again from the
	raw taps, so both use this one module and nobody can send a made-up score.

	Three stages, each scored 0..1:
		heat    hold to pump the bellows, keep the metal inside the moving glow zone
		hammer  a marker swings along the metal, strike when it crosses the hot spot
		quench  the metal cools, plunge it at the marked colour
	Total quality is 0..100.
]]
local Smithing = {}

Smithing.STEP = 1 / 60
Smithing.HEAT_STEPS = 330 -- 5.5 seconds
Smithing.HEAT_WARMUP = 75 -- not scored: time to get up to temperature
Smithing.STRIKES = 7
Smithing.QUICK = 40 -- quality when you skip the work
Smithing.SWINGS = 2 -- how often the marker crosses before a strike counts as missed

export type Plan = { heat: any, strikes: { any }, quench: any }

-- tier 1..10 makes the windows a little smaller for better materials.
function Smithing.plan(seed: number, tier: number): Plan
	local rng = Random.new(seed)
	local tight = 1 - 0.028 * (tier - 1)
	local strikes = {}
	local last = 0.5
	for i = 1, Smithing.STRIKES do
		local spot
		repeat
			spot = rng:NextNumber(0.14, 0.86)
		until math.abs(spot - last) > 0.18
		last = spot
		strikes[i] = { spot = spot, period = 2.3 - 0.12 * i - 0.03 * tier, perfect = 0.045 * tight, good = 0.21 }
	end
	return {
		heat = { base = rng:NextNumber(0.6, 0.68), sway = rng:NextNumber(0.1, 0.15), speed = rng:NextNumber(1.1, 1.5), phase = rng:NextNumber(0, 6), half = 0.115 * tight },
		strikes = strikes,
		quench = { at = rng:NextNumber(0.42, 0.78), time = 2.8 - 0.05 * tier, perfect = 0.035 * tight, good = 0.24 },
	}
end

-- heat ------------------------------------------------------------------------------
function Smithing.newHeat(): any
	return { temp = 0.12, speed = 0, step = 0, sum = 0, n = 0 }
end

function Smithing.zone(plan: Plan, step: number): number
	local h = plan.heat
	return h.base + math.sin(step * Smithing.STEP * h.speed + h.phase) * h.sway
end

-- One fixed step; returns how well the metal sits in the zone right now, 0..1.
function Smithing.stepHeat(plan: Plan, s: any, held: boolean): number
	local dt = Smithing.STEP
	s.step += 1
	s.speed = (s.speed + (held and 1.3 or -1.05) * dt) * 0.965
	s.temp += s.speed * dt
	if s.temp < 0 or s.temp > 1 then
		s.temp, s.speed = math.clamp(s.temp, 0, 1), 0
	end
	local off = math.abs(s.temp - Smithing.zone(plan, s.step))
	local fit = math.clamp(1 - (off - plan.heat.half) / (plan.heat.half * 1.6), 0, 1)
	if s.step > Smithing.HEAT_WARMUP then
		s.sum += fit
		s.n += 1
	end
	return fit
end

-- toggles: the steps at which the bellows changed between pressed and released, starting released.
function Smithing.scoreHeat(plan: Plan, toggles: { number }): number
	local s = Smithing.newHeat()
	local held, at = false, 1
	for step = 1, Smithing.HEAT_STEPS do
		while toggles[at] and toggles[at] <= step do
			held = not held
			at += 1
		end
		Smithing.stepHeat(plan, s, held)
	end
	return s.sum / math.max(s.n, 1)
end

-- hammer ----------------------------------------------------------------------------
function Smithing.marker(strike: any, t: number): number
	return 0.5 - 0.5 * math.cos(t / strike.period * math.pi * 2)
end

local function window(off: number, w: any): number
	return off <= w.perfect and 1 or math.clamp(1 - (off - w.perfect) / (w.good - w.perfect), 0, 1) * 0.9
end

-- t: seconds after the marker started, or a negative number for no strike at all.
function Smithing.scoreStrike(strike: any, t: number): number
	if t < 0 then
		return 0
	end
	return window(math.abs(Smithing.marker(strike, t) - strike.spot), strike)
end

-- quench ----------------------------------------------------------------------------
function Smithing.scoreQuench(plan: Plan, t: number): number
	return window(math.abs(t / plan.quench.time - plan.quench.at), plan.quench)
end

function Smithing.total(heat: number, hammer: number, quench: number): number
	return math.floor((heat * 0.3 + hammer * 0.5 + quench * 0.2) * 100 + 0.5)
end

--[[ Server side: input = { heat = { steps }, hits = { seconds }, quench = seconds }.
	Returns quality and the parts, or nil when the input is not possible. elapsed is how long
	the player has really been at it. ]]
function Smithing.judge(plan: Plan, input: any, elapsed: number): (number?, any)
	local function number(v: any, lo: number, hi: number): boolean
		return type(v) == "number" and v == v and v >= lo and v <= hi
	end
	if type(input) ~= "table" or type(input.heat) ~= "table" or type(input.hits) ~= "table" or #input.heat > Smithing.HEAT_STEPS or #input.hits ~= Smithing.STRIKES or not number(input.quench, 0, plan.quench.time) then
		return nil
	end
	local last = 0
	for _, step in input.heat do
		if not number(step, last, Smithing.HEAT_STEPS) then
			return nil
		end
		last = step
	end
	local needed = Smithing.HEAT_STEPS * Smithing.STEP + input.quench
	local sum, parts = 0, {}
	for i, strike in plan.strikes do
		local t = input.hits[i]
		if not number(t, -1, strike.period * Smithing.SWINGS) then
			return nil
		end
		needed += t < 0 and strike.period * Smithing.SWINGS or t
		parts[i] = Smithing.scoreStrike(strike, t)
		sum += parts[i]
	end
	if elapsed < needed * 0.93 - 0.5 then
		return nil
	end
	local heat, hammer, quench = Smithing.scoreHeat(plan, input.heat), sum / Smithing.STRIKES, Smithing.scoreQuench(plan, input.quench)
	return Smithing.total(heat, hammer, quench), { heat = heat, hammer = hammer, quench = quench }
end

return Smithing
