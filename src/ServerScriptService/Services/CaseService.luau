--!strict
-- Case openings. The roll happens here, on the same table the client shows as odds.
local RS = game:GetService("ReplicatedStorage")
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local QuestService = require(script.Parent.QuestService)
local Cases = require(RS.CaseData.Cases)
local Characters = require(RS.CharacterData.Characters)
local Config = require(RS.Shared.Config)
local Rarity = require(RS.Shared.Rarity)
local Variation = require(RS.Shared.Variation)

local CaseService = { handlers = {} :: { [string]: any } }
local rng = Random.new()

CaseService.handlers["case.open"] = function(player: Player, a: any)
	local p = Data.get(player)
	local case = type(a.id) == "string" and Cases.byId[a.id]
	local n = a.n
	if not case or type(n) ~= "number" or n ~= math.floor(n) or n < 1 or n > Config.MAX_OPEN_AT_ONCE then
		return false, "Unknown case."
	end
	if not Cases.isUnlocked(p.cleared, case.id) then
		return false, "This case is still locked."
	end
	if Economy.count(p.chars) + n > Config.CHAR_SAFETY then
		return false, "Your roster is full. Release some characters first."
	end
	local free = p.free[case.id] or 0
	local useFree = math.min(free, n)
	local ok, err = Economy.spend(player, { [case.currency] = case.price * (n - useFree) })
	if not ok then
		return false, err
	end
	if useFree > 0 then
		p.free[case.id] = free - useFree
		Data.mark(player, "free", case.id)
	end

	local results = {}
	local seen: { [string]: number } = {} -- quest progress, added up once at the end
	local function bump(key: string)
		seen[key] = (seen[key] or 0) + 1
	end
	for _ = 1, n do
		local id = Cases.roll(case.id, rng, p.pity >= Config.PITY_LIMIT - 1)
		local def = Characters.get(id)
		p.pity = Rarity.index(def.rarity) >= 4 and 0 or p.pity + 1
		local variation = rng:NextNumber() < Config.VARIATION_CHANCE and Variation.roll(rng) or "Normal"
		local uid, isNew, newVariation = Economy.addCharacter(player, id, variation)
		table.insert(results, { uid = uid, id = id, v = variation, new = isNew or nil, newV = (newVariation and variation ~= "Normal") or nil })
		if isNew then
			bump("discover")
		end
		if variation ~= "Normal" then
			bump("variation")
		end
		bump("rarity:" .. def.rarity)
	end
	bump("cases")
	seen.cases = n
	for key, amount in seen do
		QuestService.bump(player, key, amount)
	end
	Data.mark(player, "pity")
	return true, { results = results }
end

return CaseService
