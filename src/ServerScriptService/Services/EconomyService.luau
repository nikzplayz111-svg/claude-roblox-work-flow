--!strict
-- The only place that adds or removes currency, materials, items and characters.
local RS = game:GetService("ReplicatedStorage")
local Data = require(script.Parent.DataService)
local Config = require(RS.Shared.Config)
local Ironman = require(RS.Shared.Ironman)
local ProfileId = require(RS.Shared.ProfileId)
local Characters = require(RS.CharacterData.Characters)
local Materials = require(RS.ItemData.Materials)

local Economy = {}
Economy.currencies = { coins = true, gems = true, tokens = true, essence = true } :: { [string]: boolean }
Economy.passes = {} :: { [Player]: { [string]: boolean } } -- what the player bought, whatever profile is open
Economy.policy = {} :: { [Player]: any } -- what Roblox allows for this player: { sell, trade } (see ShopService)

-- Does this pass work right now? It never does for an ironman.
function Economy.pass(player: Player, key: string): boolean
	local owned = Economy.passes[player]
	local p = Data.get(player)
	return owned ~= nil and owned[key] == true and not (p and p.iron)
end

-- 3x is free for everyone until the pass is set up.
function Economy.topSpeed(player: Player): number
	return (Config.pass("speed").id == 0 or Economy.pass(player, "speed")) and Config.MAX_PLAYBACK_SPEED or Config.FREE_PLAYBACK_SPEED
end

-- The number leaderboards and guilds know this profile by.
function Economy.id(player: Player): number
	local p = Data.get(player)
	return ProfileId.make(player.UserId, Data.slot(player), p ~= nil and p.iron == true)
end

function Economy.itemCapacity(player: Player): number
	return Config.ITEM_CAPACITY + (Economy.pass(player, "storage") and Config.CAPACITY_PASS_BONUS or 0)
end

function Economy.count(map: { [any]: any }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

-- Amount held of a currency or material.
function Economy.has(player: Player, key: string): number
	local p = Data.get(player)
	if Economy.currencies[key] then
		return p[key]
	end
	return p.mats[key] or 0
end

function Economy.add(player: Player, key: string, amount: number)
	local p = Data.get(player)
	amount = math.floor(amount)
	if Economy.currencies[key] then
		p[key] = math.clamp(p[key] + amount, 0, 1e12)
		Data.mark(player, key)
	else
		assert(Materials.get(key), "unknown reward " .. key)
		local n = math.min((p.mats[key] or 0) + amount, 1e6)
		p.mats[key] = n > 0 and n or nil
		Data.mark(player, "mats", key)
	end
end

-- Takes every cost or nothing. cost = { key = amount }
function Economy.spend(player: Player, cost: { [string]: number }): (boolean, string?)
	for key, n in cost do
		if Economy.has(player, key) < n then
			local m = Materials.get(key)
			return false, "Not enough " .. (m and m.name or key) .. "."
		end
	end
	for key, n in cost do
		if n > 0 then
			Economy.add(player, key, -n)
		end
	end
	return true
end

function Economy.grant(player: Player, reward: { [string]: number })
	for key, n in reward do
		Economy.add(player, key, n)
	end
end

-- For prizes, not for sales or refunds: an ironman gets less. Returns what was really paid.
function Economy.reward(player: Player, reward: { [string]: number }): { [string]: number }
	if Data.get(player).iron then
		reward = Ironman.cut(reward)
	end
	Economy.grant(player, reward)
	return reward
end

function Economy.addItem(player: Player, item: { id: string, r: string, q: number?, b: string? }): string
	local p = Data.get(player)
	local uid = Data.newUid(player, "i")
	p.items[uid] = { id = item.id, r = item.r, lv = 0, q = item.q, b = item.b }
	Data.mark(player, "items", uid)
	return uid
end

-- Adds a character and records it in the Collection Book.
function Economy.addCharacter(player: Player, id: string, variation: string): (string, boolean, boolean)
	local p = Data.get(player)
	assert(Characters.get(id), "unknown character " .. id)
	local uid = Data.newUid(player, "c")
	p.chars[uid] = { id = id, v = variation, lv = 1, xp = 0, st = 0, ev = 0, sk = 1, eq = {} }
	Data.mark(player, "chars", uid)
	local entry = p.book[id]
	local isNew = entry == nil
	if not entry then
		entry = { n = 0, v = {} }
		p.book[id] = entry
	end
	entry.n += 1
	local newVariation = not entry.v[variation]
	entry.v[variation] = true
	Data.mark(player, "book", id)
	return uid, isNew, newVariation
end

-- True when a character may be consumed or released.
function Economy.isDisposable(player: Player, uid: string): (boolean, string?)
	local p = Data.get(player)
	local c = p.chars[uid]
	if not c then
		return false, "That character is not yours."
	elseif c.lk then
		return false, "That character is locked."
	elseif c.fv then
		return false, "That character is a favorite."
	end
	for _, team in p.teams do
		if table.find(team.slots, uid) then
			return false, "That character is on a team."
		end
	end
	return true
end

-- Removes a character; whatever it wore goes back to the bag.
function Economy.removeCharacter(player: Player, uid: string)
	Data.get(player).chars[uid] = nil
	Data.mark(player, "chars", uid)
end

function Economy.wearer(p: any, itemUid: string): (string?, string?)
	for uid, c in p.chars do
		for slot, worn in c.eq or {} do
			if worn == itemUid then
				return uid, slot
			end
		end
	end
	return nil, nil
end

return Economy
