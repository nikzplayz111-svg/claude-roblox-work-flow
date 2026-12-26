--!strict
-- Deterministic randomness for content, so server and client build identical data.
local Rng = {}

function Rng.hash(text: string): number
	local h = 2166136261
	for i = 1, #text do
		h = bit32.bxor(h, string.byte(text, i))
		-- h * 16777619 mod 2^32, split so doubles stay exact
		local lo, hi = bit32.band(h, 0xFFFF), bit32.rshift(h, 16)
		h = (lo * 16777619 + bit32.lshift(bit32.band(hi * 403, 0xFFFF), 16)) % 4294967296
	end
	return h
end

function Rng.from(text: string): Random
	return Random.new(Rng.hash(text))
end

function Rng.pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- Weighted pick from { {value, weight}, ... }
function Rng.weighted(rng: Random, list: { { any } }): any
	local total = 0
	for _, e in list do
		total += e[2]
	end
	local r = rng:NextNumber() * total
	for _, e in list do
		r -= e[2]
		if r < 0 then
			return e[1]
		end
	end
	return list[#list][1]
end

function Rng.shuffle<T>(rng: Random, list: { T }): { T }
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

return Rng
