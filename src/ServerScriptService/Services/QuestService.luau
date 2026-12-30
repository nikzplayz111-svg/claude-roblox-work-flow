--!strict
-- Counts progress events and pays quests, achievements, book milestones and login rewards.
local RS = game:GetService("ReplicatedStorage")
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local Quests = require(RS.QuestData.Quests)
local Characters = require(RS.CharacterData.Characters)
local Rng = require(RS.Shared.Rng)
local Collection = require(RS.Shared.Collection)
local Ironman = require(RS.Shared.Ironman)
local History = require(RS.Shared.History)

local QuestService = { handlers = {} :: { [string]: any }, onBump = nil :: any } -- onBump: GuildService listens here

local function today(): number
	return math.floor(os.time() / 86400)
end

function QuestService.bump(player: Player, stat: string, n: number?)
	local p = Data.get(player)
	p.stats[stat] = (p.stats[stat] or 0) + (n or 1)
	Data.mark(player, "stats", stat)
	if QuestService.onBump then
		QuestService.onBump(player, stat, n or 1)
	end
end

-- Rolls the daily quests and login streak over when the UTC day changes.
function QuestService.refresh(player: Player)
	local p = Data.get(player)
	local day = today()
	if p.daily.day ~= day then
		local rng = Rng.from("daily/" .. player.UserId .. "/" .. day)
		local ids, base = {}, {}
		for _, q in Quests.daily do
			if not (p.iron and Ironman.noQuest[q.stat]) then
				table.insert(ids, q.id)
			end
			base[q.stat] = p.stats[q.stat] or 0
		end
		Rng.shuffle(rng, ids)
		p.daily = { day = day, list = { ids[1], ids[2], ids[3] }, base = base, claimed = {} }
		Data.mark(player, "daily")
	end
	if p.login.day ~= day then
		-- only a claimed gift moves on to the next one; days away change nothing
		local streak = p.login.claimed and p.login.streak or p.login.streak - 1
		p.login = { day = day, streak = math.max(streak, 0) % #Quests.login + 1, claimed = false }
		Data.mark(player, "login")
	end
end

local function find(list: { any }, id: any): any
	for _, q in list do
		if q.id == id then
			return q
		end
	end
	return nil
end

local function claimOnce(player: Player, q: any): (boolean, any)
	local p = Data.get(player)
	if p.claimed[q.id] then
		return false, "Already claimed."
	end
	if (p.stats[q.stat] or 0) < q.goal then
		return false, "Not finished yet."
	end
	p.claimed[q.id] = true
	Data.mark(player, "claimed", q.id)
	return true, { reward = Economy.reward(player, q.reward) }
end

QuestService.handlers["quest.claim"] = function(player: Player, a: any)
	local p = Data.get(player)
	QuestService.refresh(player)
	if a.id == Quests.dailyAll.id then
		if p.daily.claimed[a.id] then
			return false, "Already claimed."
		end
		for _, id in p.daily.list do
			if not p.daily.claimed[id] then
				return false, "Claim all three quests first."
			end
		end
		p.daily.claimed[a.id] = true
		Data.mark(player, "daily")
		return true, { reward = Economy.reward(player, Quests.dailyAll.reward) }
	end
	local daily = find(Quests.daily, a.id)
	if daily then
		if not table.find(p.daily.list, daily.id) then
			return false, "That quest is not active today."
		elseif p.daily.claimed[daily.id] then
			return false, "Already claimed."
		elseif (p.stats[daily.stat] or 0) - (p.daily.base[daily.stat] or 0) < daily.goal then
			return false, "Not finished yet."
		end
		p.daily.claimed[daily.id] = true
		Data.mark(player, "daily")
		return true, { reward = Economy.reward(player, daily.reward) }
	end
	for i, q in Quests.journey do
		if q.id == a.id then
			if i > 1 and not p.claimed[Quests.journey[i - 1].id] then
				return false, "Finish the earlier step first."
			end
			return claimOnce(player, q)
		end
	end
	local ach = find(Quests.achievements, a.id)
	if ach then
		return claimOnce(player, ach)
	end
	return false, "Unknown quest."
end

-- The guide remembers its step, so it carries on after a rejoin. It only moves forward,
-- except that the options screen may start it over.
QuestService.handlers["tutorial.set"] = function(player: Player, a: any)
	local p = Data.get(player)
	if type(a.step) ~= "number" or a.step ~= math.floor(a.step) or a.step < 0 or a.step > 99 then
		return false, "Bad step."
	end
	if a.step > p.tutorial or a.step == 0 then
		p.tutorial = a.step
		Data.mark(player, "tutorial")
	end
	return true, {}
end

-- Finishing the guide for the first time pays a small gift.
QuestService.handlers["tutorial.finish"] = function(player: Player)
	local p = Data.get(player)
	p.tutorial = 99
	Data.mark(player, "tutorial")
	if p.claimed.tutorial or (p.stats.runs or 0) < 1 then
		return true, {}
	end
	p.claimed.tutorial = true
	Data.mark(player, "claimed", "tutorial")
	return true, { reward = Economy.reward(player, { gems = 25 }) }
end

-- The client asks for this when midnight passes while it is open.
QuestService.handlers["day.check"] = function(player: Player)
	QuestService.refresh(player)
	return true, {}
end

QuestService.handlers["login.claim"] = function(player: Player)
	QuestService.refresh(player)
	local p = Data.get(player)
	if p.login.claimed then
		return false, "Come back tomorrow."
	end
	p.login.claimed = true
	Data.mark(player, "login")
	return true, { reward = Economy.reward(player, Quests.login[p.login.streak]) }
end

QuestService.handlers["book.claim"] = function(player: Player, a: any)
	local p = Data.get(player)
	local id, reward = a.id, nil
	if type(id) ~= "string" then
		return false, "Unknown reward."
	end
	if p.claimed[id] then
		return false, "Already claimed."
	end
	local milestone = find(Quests.bookMilestones, id)
	if milestone then
		if Economy.count(p.book) < milestone.count then
			return false, "Not there yet."
		end
		reward = milestone.reward
	else
		local list = Characters.byCategory[id:match("^cat:(.+)$") or ""]
		if not list or #list == 0 then
			return false, "Unknown reward."
		end
		for _, def in list do
			if not p.book[def.id] then
				return false, "This category is not complete."
			end
		end
		reward = Quests.categoryPay(#list)
	end
	p.claimed[id] = true
	Data.mark(player, "claimed", id)
	reward = Economy.reward(player, reward)
	-- a finished set also helps the whole team for good (see Shared.Collection)
	local cat = not milestone and id:sub(5) or nil
	return true, { reward = reward, bonus = cat and Collection.bonus(cat).text or nil }
end

-- One step of the Road of History (see Shared.History).
QuestService.handlers["history.claim"] = function(player: Player, a: any)
	local p = Data.get(player)
	local step = History.step(a.id)
	if not step then
		return false, "Unknown reward."
	elseif p.claimed[step.id] then
		return false, "Already claimed."
	elseif History.found(p.book) < step.count then
		return false, "Meet more people from history first."
	end
	p.claimed[step.id] = true
	Data.mark(player, "claimed", step.id)
	local out: any = { cases = step.cases }
	if step.cases then
		p.free[History.CASE] = (p.free[History.CASE] or 0) + step.cases
		Data.mark(player, "free", History.CASE)
	end
	if step.hero then
		local uid, isNew = Economy.addCharacter(player, step.hero, "Normal")
		out.hero = { uid = uid, id = step.hero, new = isNew or nil }
		if isNew then
			QuestService.bump(player, "discover")
		end
		QuestService.bump(player, "rarity:" .. Characters.get(step.hero).rarity)
	end
	if step.reward then
		out.reward = Economy.reward(player, step.reward)
	end
	return true, out
end

return QuestService
