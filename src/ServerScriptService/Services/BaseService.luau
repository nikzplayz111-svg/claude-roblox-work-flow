--!strict
-- The base: what stands where, buying rooms and furniture, visits and likes.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local Base = require(RS.Shared.Base)
local Config = require(RS.Shared.Config)
local Level = require(RS.Shared.PlayerLevel)
local Stats = require(RS.Shared.Stats)

local BaseService = { handlers = {} :: { [string]: any } }
local H = BaseService.handlers

local function owns(p: any, thing: any): boolean
	return thing.price == 0 or p.base.own[thing.id] == true
end

-- A base as anyone may see it. Without chosen heroes the team stands there.
function BaseService.view(player: Player, viewer: Player?): any
	local p = Data.get(player)
	local b = p.base
	local heroes: { any }, any_ = {}, false
	for i = 1, Base.HEROES do
		any_ = any_ or p.chars[b.heroes[i] or ""] ~= nil
	end
	for i = 1, Base.HEROES do
		local uid = any_ and b.heroes[i] or not any_ and i <= Config.TEAM_SIZE and p.teams[p.team].slots[i] or ""
		local c = p.chars[uid]
		heroes[i] = c and { uid = uid, id = c.id, v = c.v, ev = Stats.look(c), lv = c.lv, st = c.st, pr = c.pr } or false
	end
	local trophies = {}
	for i = 1, Base.SHELF do
		trophies[i] = b.trophies[i] or ""
	end
	local seen = viewer and Data.get(viewer).base.liked
	return { id = player.UserId, name = player.DisplayName, iron = p.iron or nil, room = b.room, left = b.left, right = b.right, likes = b.likes, level = (Level.of(p.pxp)), heroes = heroes, trophies = trophies, chosen = any_,
		guild = p.guild.id ~= "" and { name = p.guild.name, icon = p.guild.icon, color = p.guild.color } or nil, liked = seen and seen.day == os.time() // 86400 and seen.who[tostring(player.UserId)] == true or false }
end

local function find(id: any): Player?
	for _, other in Players:GetPlayers() do
		if other.UserId == id and Data.get(other) then
			return other
		end
	end
	return nil
end

H["base.open"] = function(player: Player, a: any)
	local host = a.id ~= nil and find(a.id) or player
	if a.id ~= nil and not find(a.id) then
		return false, "They have left."
	end
	local people = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and Data.get(other) then
			table.insert(people, { id = other.UserId, name = other.DisplayName, iron = Data.get(other).iron or nil, likes = Data.get(other).base.likes, level = (Level.of(Data.get(other).pxp)) })
		end
	end
	return true, { base = BaseService.view(host :: Player, player), people = people }
end

H["base.hero"] = function(player: Player, a: any)
	local p = Data.get(player)
	local b = p.base
	if type(a.slot) ~= "number" or a.slot % 1 ~= 0 or a.slot < 1 or a.slot > Base.HEROES then
		return false, "Unknown place."
	elseif a.uid ~= "" and (type(a.uid) ~= "string" or not p.chars[a.uid]) then
		return false, "That character is not yours."
	end
	-- the first change starts from what stood there: the team
	if not BaseService.view(player).chosen then
		for i = 1, Base.HEROES do
			b.heroes[i] = i <= Config.TEAM_SIZE and p.teams[p.team].slots[i] or ""
		end
	end
	for i = 1, Base.HEROES do
		b.heroes[i] = b.heroes[i] or ""
		if a.uid ~= "" and b.heroes[i] == a.uid then
			b.heroes[i] = b.heroes[a.slot] or "" -- trade places
		end
	end
	b.heroes[a.slot] = a.uid
	Data.mark(player, "base")
	return true, {}
end

-- The strongest different heroes on every place.
H["base.best"] = function(player: Player)
	local p = Data.get(player)
	local Characters = require(RS.CharacterData.Characters)
	local Items = require(RS.ItemData.Items)
	local list, used = {}, {}
	for uid, c in p.chars do
		table.insert(list, { uid = uid, id = c.id, power = Stats.power(Stats.compute(Characters.get(c.id), c, (Items.gear(c, p.items)))) })
	end
	table.sort(list, function(x, y)
		return if x.power ~= y.power then x.power > y.power else x.uid < y.uid
	end)
	local slot = 0
	local out = {}
	for _, e in list do
		if not used[e.id] and slot < Base.HEROES then
			used[e.id] = true
			slot += 1
			out[slot] = e.uid
		end
	end
	for i = slot + 1, Base.HEROES do
		out[i] = ""
	end
	p.base.heroes = out
	Data.mark(player, "base")
	return true, {}
end

H["base.trophy"] = function(player: Player, a: any)
	local p = Data.get(player)
	local b = p.base
	local trophy = type(a.id) == "string" and Base.byId["t:" .. a.id]
	if type(a.slot) ~= "number" or a.slot % 1 ~= 0 or a.slot < 1 or a.slot > Base.SHELF then
		return false, "Unknown place."
	elseif a.id ~= "" and not trophy then
		return false, "Unknown trophy."
	elseif trophy and not trophy.has(p) then
		return false, trophy.text .. " first."
	end
	for i = 1, Base.SHELF do
		b.trophies[i] = b.trophies[i] or ""
		if a.id ~= "" and b.trophies[i] == a.id then
			b.trophies[i] = b.trophies[a.slot] or ""
		end
	end
	b.trophies[a.slot] = a.id
	Data.mark(player, "base")
	return true, {}
end

-- Puts up a room or a piece of furniture, and buys it first if needed.
H["base.set"] = function(player: Player, a: any)
	local p = Data.get(player)
	local b = p.base
	local side = a.side
	if a.id == "" and (side == "left" or side == "right") then
		b[side] = ""
		Data.mark(player, "base")
		return true, {}
	end
	local thing = type(a.id) == "string" and a.id:sub(1, 2) ~= "t:" and Base.byId[a.id]
	if not thing or thing.kind == "furniture" and side ~= "left" and side ~= "right" then
		return false, "Unknown thing."
	end
	local bought = false
	if not owns(p, thing) then
		if p.iron then
			return false, "An ironman cannot buy anything."
		end
		local ok, err = Economy.spend(player, { coins = thing.price })
		if not ok then
			return false, err
		end
		b.own[thing.id] = true
		bought = true
	end
	if thing.kind == "room" then
		b.room = thing.id
	else
		local other = side == "left" and "right" or "left"
		if b[other] == thing.id then
			b[other] = b[side]
		end
		b[side] = thing.id
	end
	Data.mark(player, "base")
	return true, { bought = bought }
end

-- One like per base and day.
H["base.like"] = function(player: Player, a: any)
	local host = find(a.id)
	if not host or host == player then
		return false, "They have left."
	end
	local mine, theirs = Data.get(player).base, Data.get(host).base
	local day = os.time() // 86400
	if mine.liked.day ~= day then
		mine.liked = { day = day, who = {} }
	end
	local key = tostring(host.UserId)
	if mine.liked.who[key] then
		return false, "You already liked this base today."
	end
	mine.liked.who[key] = true
	theirs.likes += 1
	Data.mark(host, "base")
	if host.Parent == Players then
		local Push = RS.Remotes.Push :: RemoteEvent
		Push:FireClient(host, "patch", Data.takePatch(host) or {})
		Push:FireClient(host, "baseLike", { name = player.DisplayName })
	end
	return true, { likes = theirs.likes }
end

return BaseService
