--!strict
--[[
	The rules of crafting, for both sides: what a smith may do at which level and what everything
	costs. The Craft screen shows these numbers, and the server charges by the same ones. Which
	things can be made is in ItemData.Recipes. The hammering itself is in Smithing.

	Nothing here is up to chance. A recipe always makes the same item in the same rarity; the
	quality of the work only makes its stats higher or lower.
]]
local RS = game:GetService("ReplicatedStorage")
local Items = require(RS.ItemData.Items)
local Recipes = require(RS.ItemData.Recipes)
local Dungeons = require(RS.DungeonData.Dungeons)
local Rarity = require(script.Parent.Rarity)
local Bulk = require(script.Parent.Bulk)
local Smithing = require(script.Parent.Smithing)

local Crafting = { MAX_LEVEL = 20, MAX_BATCH = 100, FEED = 3, MAX_PINS = 12 }

-- the smith ---------------------------------------------------------------------------
-- { level, key, icon, colour, what it lets you do }
Crafting.perks = {
	{ 1, "forge", "anvil", 0x8E99B0, "Make Common gear, simple potions and food" },
	{ 2, "bath", "flask", 0x9FD8FF, "Press ingots. Quench gear in oil, brine or honey" },
	{ 3, "reforge", "hammer", 0xCBD7E6, "Reforge old gear to raise its quality" },
	{ 3, "uncommon", "sword", 0x74DB74, "Make Uncommon things" },
	{ 6, "rare", "sword", 0x4FA4F7, "Make Rare things" },
	{ 6, "effect", "scroll", 0xF3E2B8, "Fold fine ingots. Give old gear a different effect" },
	{ 7, "merge", "plus", 0x74DB74, "Merge four pieces into a better one, up to Epic" },
	{ 9, "epic", "sword", 0xB36BF2, "Make Epic things" },
	{ 10, "quick55", "bolt", 0xFFE55A, "Forge perfect ingots. Quick craft reaches quality 55" },
	{ 12, "legendary", "sword", 0xFFC13B, "Make Legendary gear. Make boss relics you found better" },
	{ 14, "top", "plus", 0xFFC13B, "Merge Epic pieces into a Legendary one" },
	{ 15, "mythic", "sword", 0xFF5C5C, "Make Mythic things" },
	{ 16, "quick70", "bolt", 0xFFE55A, "Quick craft reaches quality 70" },
	{ 17, "divine", "sword", 0xFFF3A6, "Make Divine things" },
	{ 18, "celestial", "sword", 0x7DF3F0, "Make Celestial gear" },
	{ 19, "transcendent", "sword", 0xFF8AE2, "Make Transcendent gear" },
	{ 20, "secret", "crown", 0xF4F4F4, "Make the Secret pieces, one in every place" },
} :: { { any } }
Crafting.at = {} :: { [string]: number }
for _, perk in Crafting.perks do
	Crafting.at[perk[2] ] = perk[1]
end

-- XP from this level to the next. Half of what it was: the owner found levels too slow. What
-- things cost is what keeps strong gear hard to make, not the level.
function Crafting.need(level: number): number
	return 15 + 12 * (level - 1)
end

-- Level, XP into it, XP it takes.
function Crafting.level(xp: number?): (number, number, number)
	local level, left = 1, xp or 0
	while level < Crafting.MAX_LEVEL and left >= Crafting.need(level) do
		left -= Crafting.need(level)
		level += 1
	end
	return level, left, Crafting.need(level)
end

function Crafting.can(level: number, key: string): boolean
	return level >= Crafting.at[key]
end

-- Quality without lifting the hammer.
function Crafting.quick(level: number): number
	return Crafting.can(level, "quick70") and 70 or Crafting.can(level, "quick55") and 55 or Smithing.QUICK
end

Crafting.COIN_CUT = 0.02 -- off every coin price per level
function Crafting.coins(coins: number, level: number): number
	return math.ceil(coins * (1 - Crafting.COIN_CUT * (level - 1)))
end

Crafting.QUICK_XP = 0.7 -- what a quick craft teaches, next to one by hand
-- Smithing XP for a new piece, for work on an old one. The first time counts double.
function Crafting.xpForge(r: any, quality: number, byHand: boolean, first: boolean): number
	local base = Recipes.XP[r.rarity] + 2 * r.place
	return math.floor(base * (byHand and (quality >= 90 and 1.5 or quality >= 72 and 1.25 or 1) or Crafting.QUICK_XP) * (first and 2 or 1))
end
function Crafting.xpBench(tier: number): number
	return 6 + 2 * tier
end

-- making things --------------------------------------------------------------------------
-- What a recipe costs; n = how many times. Works for a smith of this level.
function Crafting.cost(r: any, level: number, n: number?): { [string]: number }
	local cost: { [string]: number } = table.clone(r.mats)
	cost.coins = Crafting.coins(r.coins, level)
	cost.essence = r.essence
	for key, amount in cost do
		cost[key] = amount * (n or 1)
	end
	return cost
end

--[[ Finished gear that recipes may use up, by item id, the least good first: { uid, i = rarity, q }.
	Worn, locked and upgraded pieces are never taken. ]]
function Crafting.spares(p: any): { [string]: { any } }
	local worn: { [string]: boolean } = {}
	for _, c in p.chars do
		for _, uid in c.eq or {} do
			worn[uid] = true
		end
	end
	local out: { [string]: { any } } = {}
	for uid, item in p.items do
		if not worn[uid] and not item.lk and (item.lv or 0) == 0 then
			out[item.id] = out[item.id] or {}
			table.insert(out[item.id], { uid = uid, i = Rarity.index(item.r), q = Items.qualityOf(item) })
		end
	end
	for _, list in out do
		table.sort(list, function(a, b)
			return if a.i ~= b.i then a.i < b.i elseif a.q ~= b.q then a.q < b.q else a.uid < b.uid
		end)
	end
	return out
end
local function fits(s: any, piece: any): boolean
	return s.i >= Rarity.index(piece.r) and s.i <= (piece.most or #Rarity.order)
end
-- How many of a piece could go in. One of a better rarity is fine too, unless the piece says most.
function Crafting.countPiece(spares: { [string]: { any } }, piece: any): number
	local n = 0
	for _, s in spares[piece.id] or {} do
		n += fits(s, piece) and 1 or 0
	end
	return n
end
-- The pieces a recipe would use up now, and whether that is all it needs. Screen and server both ask this.
function Crafting.pieces(r: any, spares: { [string]: { any } }): ({ string }, boolean)
	local out: { string } = {}
	local all = true
	for _, piece in r.pieces or {} do
		local left = piece.n
		for _, s in spares[piece.id] or {} do
			if left > 0 and fits(s, piece) and not table.find(out, s.uid) then
				table.insert(out, s.uid)
				left -= 1
			end
		end
		all = all and left == 0
	end
	return out, all
end

-- How often a place was beaten, on any difficulty.
function Crafting.clears(p: any, id: string): number
	return math.max(p.stats["clear:" .. id] or 0, p.cleared[id] or 0)
end

-- Why this profile cannot make it yet, or nil when only the price is left.
function Crafting.why(p: any, r: any, level: number): string?
	local left = r.unlock and (r.clears or 1) - Crafting.clears(p, r.unlock) or 0
	if left > 0 then
		return "Clear " .. Dungeons.get(r.unlock).name .. (left == r.clears and left > 1 and " " .. left .. " times" or (r.clears or 1) > 1 and (left == 1 and " once more" or " " .. left .. " more times") or " first") .. "."
	elseif level < r.smith then
		return "Opens at smith level " .. r.smith .. "."
	end
	return nil
end

-- the workbench ------------------------------------------------------------------------
-- What work on a piece you own costs. op: "reforge" | "effect" | "bath" | "merge"
function Crafting.benchCost(op: string, item: any, level: number): { [string]: number }
	local place = Dungeons.get(Items.get(item.id).dungeon)
	local common, rare, i = place.mats[1], place.mats[2], Rarity.index(item.r)
	if op == "reforge" then
		return { [common] = 4, [rare] = 1, coins = Crafting.coins(40 + 30 * place.i, level) }
	elseif op == "effect" then
		return { [rare] = 3, essence = 4 + 2 * i, coins = Crafting.coins(100 + 60 * place.i, level) }
	elseif op == "bath" then
		return { [common] = 4, [rare] = 1, coins = Crafting.coins(30 + 20 * place.i, level) }
	end
	local cost = { essence = Rarity.get(item.r).essence * 2, coins = Crafting.coins(80 * i * i, level) } :: { [string]: number }
	if i == 3 then
		cost.boss_sigil = 3
	elseif i == 4 then
		cost.boss_sigil, cost["mark_" .. place.id] = 8, 2
	end
	return cost
end

-- Why this work is not possible, or nil when only the price is left.
function Crafting.benchWhy(op: string, item: any, level: number): string?
	if not Crafting.can(level, op) then
		return "Opens at smith level " .. Crafting.at[op] .. "."
	end
	local def, i = Items.get(item.id), Rarity.index(item.r)
	if op == "reforge" and Items.qualityOf(item) >= 100 then
		return "This piece is already perfect."
	elseif op == "effect" and def.fixed then
		return "This piece keeps its own effect."
	elseif op == "merge" then
		if def.fixed then
			return "There is only one kind of this. It does not merge."
		elseif i >= 5 then
			return "Merging goes up to Legendary."
		elseif i == 4 and not Crafting.can(level, "top") then
			return "To Legendary: smith level " .. Crafting.at.top .. "."
		end
	end
	return nil
end

--[[ The pieces a merge uses up: the weakest spares of the same type and rarity. Worn, locked,
	upgraded, relic, odd and masterwork pieces are never taken. The screen shows this list and the
	server picks it again, so what you see is what goes. ]]
function Crafting.feed(p: any, uid: string): { string }
	local target = p.items[uid]
	local slot = Items.get(target.id).slot
	local worn: { [string]: boolean } = {}
	for _, c in p.chars do
		for _, itemUid in c.eq or {} do
			worn[itemUid] = true
		end
	end
	local list = {}
	for other, item in p.items do
		if other ~= uid and item.r == target.r and item.lv == 0 and not item.lk and not worn[other] and (item.q or 0) < Bulk.MASTERWORK then
			local def = Items.get(item.id)
			if def.slot == slot and not def.fixed then
				table.insert(list, { uid = other, score = Items.sellValue(item) * Items.quality(item.q) })
			end
		end
	end
	table.sort(list, function(a, b)
		return if a.score ~= b.score then a.score < b.score else a.uid < b.uid
	end)
	local out = {}
	for i = 1, math.min(#list, Crafting.FEED) do
		out[i] = list[i].uid
	end
	return out
end

return Crafting
