--!strict
-- Equipment: wearing, upgrading, locking, selling. Also crafting, since it makes items.
local RS = game:GetService("ReplicatedStorage")
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local QuestService = require(script.Parent.QuestService)
local Characters = require(RS.CharacterData.Characters)
local Items = require(RS.ItemData.Items)
local Materials = require(RS.ItemData.Materials)
local Recipes = require(RS.ItemData.Recipes)
local Config = require(RS.Shared.Config)
local Rarity = require(RS.Shared.Rarity)
local Stats = require(RS.Shared.Stats)
local Smithing = require(RS.Shared.Smithing)
local Crafting = require(RS.Shared.Crafting)
local Bulk = require(RS.Shared.Bulk)
local Dungeons = require(RS.DungeonData.Dungeons)

local InventoryService = { handlers = {} :: { [string]: any } }
local H = InventoryService.handlers
local seeds = Random.new()

local function takeOff(player: Player, itemUid: string)
	local p = Data.get(player)
	local wearer, slot = Economy.wearer(p, itemUid)
	if wearer and slot then
		p.chars[wearer].eq[slot] = nil
		Data.mark(player, "chars", wearer)
	end
end

local function afterEquip(player: Player, c: any)
	QuestService.bump(player, "equips")
	if not c.full then
		for _, slot in Items.loadout do
			if not c.eq[slot] then
				return
			end
		end
		c.full = true
		QuestService.bump(player, "fullset")
	end
end

H["char.equip"] = function(player: Player, a: any)
	local p = Data.get(player)
	local c = type(a.uid) == "string" and p.chars[a.uid]
	if not c then
		return false, "That character is not yours."
	end
	if a.item == "" then
		if not table.find(Items.loadout, a.slot) then
			return false, "Unknown slot."
		end
		c.eq[a.slot] = nil
		Data.mark(player, "chars", a.uid)
		return true, {}
	end
	local item = type(a.item) == "string" and p.items[a.item]
	if not item then
		return false, "That item is not yours."
	elseif not Items.canEquip(item.id, Characters.get(c.id).role) then
		return false, "This role cannot use that weapon."
	elseif table.find(Items.loadout, a.slot) and c.eq[a.slot] == a.item then
		return false, "Already equipped."
	end
	takeOff(player, a.item)
	local slot, why = Items.slotFor(c.eq, p.items, item.id, a.slot)
	if not slot then
		return false, why
	end
	c.eq[slot] = a.item
	Data.mark(player, "chars", a.uid)
	afterEquip(player, c)
	return true, { slot = slot }
end

-- Fills the four slots with whatever raises power the most, using unworn items.
H["char.autoequip"] = function(player: Player, a: any)
	local p = Data.get(player)
	local c = type(a.uid) == "string" and p.chars[a.uid]
	if not c then
		return false, "That character is not yours."
	end
	local def = Characters.get(c.id)
	local worn = {}
	for uid, other in p.chars do
		if uid ~= a.uid then
			for _, item in other.eq do
				worn[item] = true
			end
		end
	end
	local function powerWith(eq: any): number
		return Stats.power(Stats.compute(def, c, (Items.gear({ eq = eq, lv = c.lv }, p.items))))
	end
	-- the best of each type on its own, then the two best types of gear
	local bare = powerWith({})
	local best: { [string]: any } = {}
	for uid, item in p.items do
		if not worn[uid] and Items.canEquip(item.id, def.role) then
			local kind = Items.get(item.id).slot
			local power = powerWith({ Charm = uid }) - bare
			local old = best[kind]
			if not old or power > old.power or power == old.power and uid < old.uid then
				best[kind] = { uid = uid, power = power }
			end
		end
	end
	local gear = {}
	for kind in Items.isGear do
		table.insert(gear, best[kind])
	end
	table.sort(gear, function(x, y)
		return if x.power ~= y.power then x.power > y.power else x.uid < y.uid
	end)
	local eq: { [string]: string } = { Weapon = best.Weapon and best.Weapon.uid, Charm = best.Charm and best.Charm.uid, Gear1 = gear[1] and gear[1].uid, Gear2 = gear[2] and gear[2].uid }
	if eq.Gear1 and eq.Gear1 == c.eq.Gear2 or eq.Gear2 and eq.Gear2 == c.eq.Gear1 then
		eq.Gear1, eq.Gear2 = eq.Gear2, eq.Gear1 -- same pieces, so leave them where they are
	end
	local changed = 0
	for _, slot in Items.loadout do
		changed += eq[slot] ~= c.eq[slot] and 1 or 0
	end
	if changed == 0 or powerWith(eq) <= powerWith(c.eq) then
		return false, "Already wearing the best you have."
	end
	c.eq = eq
	Data.mark(player, "chars", a.uid)
	afterEquip(player, c)
	return true, { changed = changed }
end

H["item.upgrade"] = function(player: Player, a: any)
	local item = type(a.uid) == "string" and Data.get(player).items[a.uid]
	if not item then
		return false, "That item is not yours."
	elseif item.lv >= Config.MAX_ITEM_LEVEL then
		return false, "Fully upgraded."
	end
	local ok, err = Economy.spend(player, { coins = Config.itemUpgradeCost(item.lv, Rarity.index(item.r)) })
	if not ok then
		return false, err
	end
	item.lv += 1
	QuestService.bump(player, "upgrades")
	Data.mark(player, "items", a.uid)
	return true, {}
end

H["item.lock"] = function(player: Player, a: any)
	local item = type(a.uid) == "string" and Data.get(player).items[a.uid]
	if not item then
		return false, "That item is not yours."
	end
	item.lk = not item.lk or nil
	Data.mark(player, "items", a.uid)
	return true, {}
end

H["item.sell"] = function(player: Player, a: any)
	local p = Data.get(player)
	if type(a.uids) ~= "table" or #a.uids == 0 or #a.uids > 200 then
		return false, "Pick items to sell."
	end
	local seen, coins = {}, 0
	for _, uid in a.uids do
		local item = type(uid) == "string" and p.items[uid]
		if not item or seen[uid] then
			return false, "Bad selection."
		elseif item.lk then
			return false, "One of those is locked."
		elseif Economy.wearer(p, uid) then
			return false, "One of those is being worn."
		end
		seen[uid] = true
		coins += Items.sellValue(item)
	end
	for uid in seen do
		p.items[uid] = nil
		Data.mark(player, "items", uid)
	end
	Economy.add(player, "coins", coins)
	return true, { reward = { coins = coins } }
end

-- Clears out weak gear. The server does the picking, so nothing precious can slip in.
H["item.bulk"] = function(player: Player, a: any)
	if type(a.limit) ~= "number" or a.limit ~= math.floor(a.limit) or a.limit < 1 or a.limit > Bulk.MAX_RARITY then
		return false, "Pick a rarity."
	elseif a.mode ~= "sell" and a.mode ~= "melt" then
		return false, "Sell or melt?"
	end
	local p = Data.get(player)
	local found = Bulk.pick(p, a.limit, a.keep ~= false)
	if #found.uids == 0 then
		return false, "There is nothing to clear out."
	end
	for _, uid in found.uids do
		p.items[uid] = nil
		Data.mark(player, "items", uid)
	end
	local reward = a.mode == "sell" and { coins = found.coins } or { essence = found.essence }
	Economy.grant(player, reward)
	return true, { reward = reward, n = #found.uids }
end

H["mat.sell"] = function(player: Player, a: any)
	local m = type(a.id) == "string" and Materials.get(a.id)
	if not m or type(a.n) ~= "number" or a.n ~= math.floor(a.n) or a.n < 1 or a.n > 1e6 then
		return false, "Nothing to sell."
	end
	local ok, err = Economy.spend(player, { [m.id] = a.n })
	if not ok then
		return false, err
	end
	Economy.add(player, "coins", m.sell * a.n)
	return true, { reward = { coins = m.sell * a.n } }
end

-- crafting ----------------------------------------------------------------------------
local function levelOf(player: Player): number
	return (Crafting.level(Data.get(player).smith))
end

-- Smithing XP. Returns what the screen shows: { gain, from, to }.
local function learn(player: Player, xp: number): any
	local p = Data.get(player)
	local from = Crafting.level(p.smith)
	p.smith += xp
	Data.mark(player, "smith")
	local to = Crafting.level(p.smith)
	local counted = p.stats.smithlevel or 0
	if to > counted and to > 1 then
		QuestService.bump(player, "smithlevel", to - counted)
	end
	return { gain = xp, from = from, to = to }
end

-- Checks a recipe and takes the cost. Returns the recipe, or nil and why not.
local function payFor(player: Player, a: any, n: number?): (any, string?)
	local p = Data.get(player)
	local r = Recipes.get(a.id)
	if not r then
		return nil, "Unknown recipe."
	end
	local level = levelOf(player)
	local why = Crafting.why(p, r, level)
	if why then
		return nil, why
	end
	-- finished pieces that go in: only spare ones, the least good first
	local uids: { string }, all = {}, true
	if r.pieces then
		uids, all = Crafting.pieces(r, Crafting.spares(p))
		if not all then
			return nil, "You need the finished pieces first. Worn, locked and upgraded ones are not used."
		end
	end
	if r.out.item and Economy.count(p.items) - #uids >= Economy.itemCapacity(player) then
		return nil, "Your bag is full. Sell some gear first."
	end
	local ok, err = Economy.spend(player, Crafting.cost(r, level, n))
	if not ok then
		return nil, err
	end
	for _, uid in uids do
		p.items[uid] = nil
		Data.mark(player, "items", uid)
	end
	return r
end

-- Writes it down in the player's recipe book. True the first time.
local function noted(player: Player, r: any, n: number): boolean
	local p = Data.get(player)
	local first = p.made[r.id] == nil
	p.made[r.id] = (p.made[r.id] or 0) + n
	Data.mark(player, "made", r.id)
	QuestService.bump(player, "crafts", n)
	if first then
		QuestService.bump(player, "recipes")
	end
	return first
end

-- Hands over a new piece: always the item and rarity of the recipe. Quality only moves its stats.
local function forged(player: Player, r: any, quality: number, byHand: boolean): any
	local first = noted(player, r, 1)
	if quality >= 90 then
		QuestService.bump(player, "masterworks")
	end
	local uid = Economy.addItem(player, { id = r.out.item, r = r.out.r, q = quality })
	return { uid = uid, id = r.out.item, r = r.out.r, q = quality, first = first, smith = learn(player, Crafting.xpForge(r, quality, byHand, first)) }
end

-- An old piece hammered again. The better work of the two stays.
local function reforged(player: Player, uid: string, quality: number): any
	local item = Data.get(player).items[uid]
	if not item then
		return nil
	end
	local was = Items.qualityOf(item)
	if quality > was then
		item.q = quality
		Data.mark(player, "items", uid)
	end
	if quality >= 90 and was < 90 then
		QuestService.bump(player, "masterworks")
	end
	return { uid = uid, id = item.id, r = item.r, q = quality, was = was, again = true, smith = learn(player, Crafting.xpBench(Items.get(item.id).tier)) }
end

H["craft"] = function(player: Player, a: any)
	local n = a.n == nil and 1 or a.n
	if type(n) ~= "number" or n ~= math.floor(n) or n < 1 or n > Crafting.MAX_BATCH then
		return false, "Make 1 to " .. Crafting.MAX_BATCH .. " at a time."
	end
	local known = Recipes.get(a.id)
	if known and known.out.item then
		n = 1 -- gear is made one by one
	end
	local r, err = payFor(player, a, n)
	if not r then
		return false, err
	end
	if r.out.mat then
		local first = noted(player, r, n)
		Economy.add(player, r.out.mat, r.out.n * n)
		return true, { reward = { [r.out.mat] = r.out.n * n }, first = first, smith = learn(player, r.xp * (n + (first and 1 or 0))) }
	end
	return true, { item = forged(player, r, Crafting.quick(levelOf(player)), false) }
end

-- Pins a recipe as a goal, or takes the pin out again.
H["craft.pin"] = function(player: Player, a: any)
	local p = Data.get(player)
	if not Recipes.get(a.id) then
		return false, "Unknown recipe."
	elseif p.pins[a.id] then
		p.pins[a.id] = nil
	elseif Economy.count(p.pins) >= Crafting.MAX_PINS then
		return false, "You can pin " .. Crafting.MAX_PINS .. " recipes. Take one out first."
	else
		p.pins[a.id] = true
	end
	Data.mark(player, "pins", a.id)
	return true
end

-- The forge: begin takes the materials, finish hands over the item. Nothing is ever lost:
-- walking away finishes the piece at plain quality. A session is a new piece { recipe }
-- or an old one { uid }.
local sessions: { [Player]: any } = {}

local function finish(player: Player, s: any, quality: number, byHand: boolean): any
	return s.uid and reforged(player, s.uid, quality) or s.recipe and forged(player, s.recipe, quality, byHand) or nil
end

local function wrapUp(player: Player)
	local s = sessions[player]
	sessions[player] = nil
	if s and Data.get(player) then
		finish(player, s, Crafting.quick(levelOf(player)), false)
	end
end
InventoryService.cleanup = wrapUp

H["forge.begin"] = function(player: Player, a: any)
	wrapUp(player)
	local known = Recipes.get(a.id)
	if known and known.out.mat then
		return false, "That one needs no hammer."
	end
	local r, err = payFor(player, a)
	if not r then
		return false, err
	end
	local tier = r.place
	local seed = seeds:NextInteger(1, 2 ^ 31 - 1)
	sessions[player] = { recipe = r, plan = Smithing.plan(seed, tier), began = os.clock() }
	return true, { seed = seed, tier = tier }
end

-- Work on a piece you own: checks it, takes the price. Returns the item, or nil and why not.
local function bench(player: Player, op: string, uid: any): (any, string?)
	local item = type(uid) == "string" and Data.get(player).items[uid]
	if not item then
		return nil, "That item is not yours."
	end
	local level = levelOf(player)
	local why = Crafting.benchWhy(op, item, level)
	if why then
		return nil, why
	end
	local ok, err = Economy.spend(player, Crafting.benchCost(op, item, level))
	if not ok then
		return nil, err
	end
	return item
end

H["forge.again"] = function(player: Player, a: any)
	wrapUp(player)
	local item, err = bench(player, "reforge", a.uid)
	if not item then
		return false, err
	end
	local tier = Items.get(item.id).tier
	local seed = seeds:NextInteger(1, 2 ^ 31 - 1)
	sessions[player] = { uid = a.uid, plan = Smithing.plan(seed, tier), began = os.clock() }
	return true, { seed = seed, tier = tier }
end

H["craft.effect"] = function(player: Player, a: any)
	local item = type(a.uid) == "string" and Data.get(player).items[a.uid]
	local def = item and Items.get(item.id)
	local power = type(a.power) == "string" and Items.powers[a.power]
	if def and not def.fixed and (not power or power[2] ~= def.slot) then
		return false, "That effect does not fit."
	elseif def and not def.fixed and Recipes.FOUND.powers[a.power] then
		return false, "That effect can only be found."
	elseif def and def.power == a.power then
		return false, "It already has that effect."
	end
	local paid, err = bench(player, "effect", a.uid)
	if not paid then
		return false, err
	end
	paid.id = def.base .. "." .. def.origin .. "." .. a.power
	Data.mark(player, "items", a.uid)
	return true, { item = { uid = a.uid, smith = learn(player, Crafting.xpBench(def.tier)) } }
end

H["craft.bath"] = function(player: Player, a: any)
	local item = type(a.uid) == "string" and Data.get(player).items[a.uid]
	if type(a.bath) ~= "string" or not Items.bath[a.bath] then
		return false, "Nobody quenches in that."
	elseif item and item.b == a.bath then
		return false, "It has been in that already."
	end
	local paid, err = bench(player, "bath", a.uid)
	if not paid then
		return false, err
	end
	paid.b = a.bath
	Data.mark(player, "items", a.uid)
	return true, { item = { uid = a.uid, smith = learn(player, Crafting.xpBench(Items.get(paid.id).tier)) } }
end

-- Three spares go into a fourth, which becomes one rarity better and keeps everything else.
-- feed is the list the player was shown: if it is not what would go now, nothing happens.
H["craft.merge"] = function(player: Player, a: any)
	local p = Data.get(player)
	if type(a.uid) ~= "string" or not p.items[a.uid] then
		return false, "That item is not yours."
	end
	local feed = Crafting.feed(p, a.uid)
	if #feed < Crafting.FEED then
		return false, "You need three spare pieces of the same type and rarity."
	elseif type(a.feed) ~= "table" or #a.feed ~= #feed then
		return false, "Your bag changed. Look again."
	end
	for i, uid in feed do
		if a.feed[i] ~= uid then
			return false, "Your bag changed. Look again."
		end
	end
	local item, err = bench(player, "merge", a.uid)
	if not item then
		return false, err
	end
	for _, uid in feed do
		p.items[uid] = nil
		Data.mark(player, "items", uid)
	end
	item.r = Rarity.order[Rarity.index(item.r) + 1]
	Data.mark(player, "items", a.uid)
	return true, { item = { uid = a.uid, smith = learn(player, Crafting.xpBench(Items.get(item.id).tier)) } }
end

-- For the tests: as if the hammering had taken this many seconds longer.
function InventoryService._age(player: Player, seconds: number)
	sessions[player].began -= seconds
end

H["forge.finish"] = function(player: Player, a: any)
	local s = sessions[player]
	if not s then
		return false, "The forge is cold. Start again."
	end
	local quality, parts = Smithing.judge(s.plan, a, os.clock() - s.began)
	sessions[player] = nil
	-- bad work is never worse than quick craft
	local quick = Crafting.quick(levelOf(player))
	local got = finish(player, s, math.max(quality or 0, quick), quality ~= nil)
	if not got then
		return false, "That piece is no longer in your bag."
	end
	if quality and quality < quick then
		got.lifted = quality
	end
	return true, { item = got, parts = parts }
end

return InventoryService
