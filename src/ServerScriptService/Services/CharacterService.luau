--!strict
-- Character growth: XP, skill levels, evolution, awakening, flags, release. Also teams.
local RS = game:GetService("ReplicatedStorage")
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local QuestService = require(script.Parent.QuestService)
local Characters = require(RS.CharacterData.Characters)
local Progress = require(RS.Shared.Progress)
local Materials = require(RS.ItemData.Materials)
local Config = require(RS.Shared.Config)
local Rarity = require(RS.Shared.Rarity)
local Synergy = require(RS.Shared.Synergy)

local CharacterService = { handlers = {} :: { [string]: any } }
local H = CharacterService.handlers

local function own(player: Player, uid: any): any
	return type(uid) == "string" and Data.get(player).chars[uid] or nil
end

-- Adds XP and returns levels gained.
function CharacterService.addXp(player: Player, uid: string, amount: number): number
	local c = Data.get(player).chars[uid]
	if not c then
		return 0
	end
	local cap = Config.LEVEL_CAPS[c.ev + 1]
	local gained = 0
	if c.lv < cap then
		c.xp += math.floor(amount * (1 + Config.PRESTIGE_XP * (c.pr or 0)))
		while c.lv < cap and c.xp >= Config.xpForLevel(c.lv) do
			c.xp -= Config.xpForLevel(c.lv)
			c.lv += 1
			gained += 1
		end
		if c.lv >= cap then
			c.xp = 0
		end
	end
	if gained > 0 then
		QuestService.bump(player, "levels", gained)
		local top = Data.get(player).stats.toplevel or 0
		if c.lv > top then
			QuestService.bump(player, "toplevel", c.lv - top)
		end
	end
	Data.mark(player, "chars", uid)
	return gained
end

H["char.study"] = function(player: Player, a: any)
	local c = own(player, a.uid)
	local m = type(a.mat) == "string" and Materials.get(a.mat)
	if not c or not m or not m.use or not m.use.xp then
		return false, "Nothing to study."
	end
	if c.lv >= Config.LEVEL_CAPS[c.ev + 1] then
		return false, "Level cap reached. Evolve to continue."
	end
	local ok, err = Economy.spend(player, { [m.id] = 1 })
	if not ok then
		return false, err
	end
	return true, { levels = CharacterService.addXp(player, a.uid, m.use.xp) }
end

H["char.skill"] = function(player: Player, a: any)
	local c = own(player, a.uid)
	if not c then
		return false, "That character is not yours."
	elseif c.sk >= Config.MAX_SKILL_LEVEL then
		return false, "Skills are at their maximum."
	elseif c.sk >= Progress.skillCap(c) then
		return false, "Reach level " .. Progress.levelForSkill(c.sk + 1) .. " first."
	end
	local coins, essence = Config.skillCost(c.sk)
	local ok, err = Economy.spend(player, { coins = coins, essence = essence })
	if not ok then
		return false, err
	end
	c.sk += 1
	QuestService.bump(player, "skillups")
	Data.mark(player, "chars", a.uid)
	return true, {}
end

H["char.evolve"] = function(player: Player, a: any)
	local c = own(player, a.uid)
	if not c then
		return false, "That character is not yours."
	elseif c.ev >= 2 then
		return false, "Already at the final stage."
	elseif c.lv < Config.LEVEL_CAPS[c.ev + 1] then
		return false, "Reach level " .. Config.LEVEL_CAPS[c.ev + 1] .. " first."
	end
	local ok, err = Economy.spend(player, Progress.evolveCost(Characters.get(c.id), c.ev, c.pr))
	if not ok then
		return false, err
	end
	c.ev += 1
	QuestService.bump(player, "evolves")
	Data.mark(player, "chars", a.uid)
	return true, {}
end

H["char.prestige"] = function(player: Player, a: any)
	local c = own(player, a.uid)
	if not c then
		return false, "That character is not yours."
	end
	local ready, why = Progress.canPrestige(c)
	if not ready then
		return false, why
	end
	local ok, err = Economy.spend(player, Progress.prestigeCost(c.pr or 0))
	if not ok then
		return false, err
	end
	c.pr = (c.pr or 0) + 1
	c.lv, c.xp, c.ev = 1, 0, 0
	QuestService.bump(player, "prestiges")
	Data.mark(player, "chars", a.uid)
	return true, { prestige = c.pr }
end

-- Awakening consumes one spare per star: a copy, or for working people a colleague.
H["char.awaken"] = function(player: Player, a: any)
	local c, f = own(player, a.uid), own(player, a.fodder)
	if not c or not f or a.uid == a.fodder then
		return false, "Pick a spare copy."
	elseif not Progress.canAwaken(Characters.get(c.id), Characters.get(f.id)) then
		return false, "It has to be another copy, or a colleague of equal or better rarity."
	elseif c.st >= Config.MAX_STARS then
		return false, "Already at five stars."
	end
	local free, why = Economy.isDisposable(player, a.fodder)
	if not free then
		return false, why
	end
	local ok, err = Economy.spend(player, { coins = Progress.awakenCost(c.st) })
	if not ok then
		return false, err
	end
	Economy.removeCharacter(player, a.fodder)
	c.st += 1
	QuestService.bump(player, "stars")
	Data.mark(player, "chars", a.uid)
	return true, {}
end

H["char.flag"] = function(player: Player, a: any)
	local c = own(player, a.uid)
	if not c or (a.key ~= "lk" and a.key ~= "fv") then
		return false, "That character is not yours."
	end
	c[a.key] = not c[a.key] or nil
	Data.mark(player, "chars", a.uid)
	return true, {}
end

H["char.release"] = function(player: Player, a: any)
	if type(a.uids) ~= "table" or #a.uids == 0 or #a.uids > 100 then
		return false, "Pick characters to release."
	end
	local seen, coins, essence = {}, 0, 0
	for _, uid in a.uids do
		if type(uid) ~= "string" or seen[uid] then
			return false, "Bad selection."
		end
		seen[uid] = true
		local free, why = Economy.isDisposable(player, uid)
		if not free then
			return false, why
		end
	end
	if Economy.count(Data.get(player).chars) - #a.uids < 1 then
		return false, "Keep at least one character."
	end
	for uid in seen do
		local c = own(player, uid)
		local gotCoins, gotEssence = Progress.releaseValue(Characters.get(c.id), c)
		coins += gotCoins
		essence += gotEssence
		Economy.removeCharacter(player, uid)
	end
	Economy.grant(player, { coins = coins, essence = essence })
	return true, { reward = { coins = coins, essence = essence } }
end

-- teams -------------------------------------------------------------------------
function CharacterService.presetCount(player: Player): number
	return Economy.pass(player, "presets") and Config.TEAM_PRESETS_PASS or Config.TEAM_PRESETS
end

local function presetOf(player: Player, i: any): any
	if type(i) ~= "number" or i ~= math.floor(i) or i < 1 or i > CharacterService.presetCount(player) then
		return nil
	end
	return Data.get(player).teams[i]
end

H["team.set"] = function(player: Player, a: any)
	local team = presetOf(player, a.preset)
	local slot = a.slot
	if not team or type(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 or slot > Config.TEAM_SIZE then
		return false, "Unknown team slot."
	end
	if a.uid == "" then
		team.slots[slot] = ""
	else
		local c = own(player, a.uid)
		if not c then
			return false, "That character is not yours."
		end
		local at = table.find(team.slots, a.uid)
		if at then
			team.slots[at] = team.slots[slot] -- swap places
		else
			for s, uid in team.slots do
				local other = s ~= slot and Data.get(player).chars[uid]
				if other and other.id == c.id then
					return false, "Only one copy of a character per team."
				end
			end
		end
		team.slots[slot] = a.uid
	end
	Data.mark(player, "teams", a.preset)
	return true, {}
end

H["team.form"] = function(player: Player, a: any)
	local team = presetOf(player, a.preset)
	if not team or type(a.form) ~= "string" or not Synergy.formations[a.form] then
		return false, "Unknown formation."
	end
	team.form = a.form
	Data.mark(player, "teams", a.preset)
	return true, {}
end

H["team.select"] = function(player: Player, a: any)
	if not presetOf(player, a.preset) then
		return false, "Unknown team."
	end
	Data.get(player).team = a.preset
	Data.mark(player, "team")
	return true, {}
end

return CharacterService
