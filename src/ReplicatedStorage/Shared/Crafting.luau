--!strict
--[[
	The rules of crafting, for both sides: what a smith may do at which level, what everything
	costs, and how likely each rarity is. The Craft screen shows these numbers, and the server
	charges and rolls by the same ones. The hammering itself is in Smithing.

	opts, the wishes for a new piece: { kind = base key?, power = power key?, bath = key?, sigils = 0..3? }
]]
local RS = game:GetService("ReplicatedStorage")
local Items = require(RS.ItemData.Items)
local Recipes = require(RS.ItemData.Recipes)
local Dungeons = require(RS.DungeonData.Dungeons)
local Rarity = require(script.Parent.Rarity)
local Bulk = require(script.Parent.Bulk)
local Smithing = require(script.Parent.Smithing)

local Crafting = { MAX_LEVEL = 20, MAX_BATCH = 100, FEED = 3 }

-- the smith ---------------------------------------------------------------------------
-- { level, key, icon, colour, what it lets you do }
Crafting.perks = {
	{ 1, "forge", "anvil", 0x8E99B0, "Forge gear from every place you have cleared" },
	{ 2, "kind", "bow", 0xC98F55, "Choose the exact kind: a bow, a dagger, a staff" },
	{ 3, "bath", "flask", 0x9FD8FF, "Quench in oil, brine or honey for an extra stat" },
	{ 4, "reforge", "hammer", 0xCBD7E6, "Reforge old gear to raise its quality" },
	{ 5, "power", "spark", 0xC08CFF, "Choose the effect of a new piece" },
	{ 6, "sigil1", "sigil", 0xE0506A, "Add a Boss Sigil for better rarity" },
	{ 7, "effect", "scroll", 0xF3E2B8, "Give old gear a different effect" },
	{ 8, "merge", "plus", 0x74DB74, "Merge four pieces into a better one, up to Legendary" },
	{ 10, "sigil2", "sigil", 0xE0506A, "Add up to 2 Boss Sigils" },
	{ 12, "quick55", "bolt", 0xFFE55A, "Quick craft reaches quality 55" },
	{ 14, "sigil3", "sigil", 0xE0506A, "Add up to 3 Boss Sigils" },
	{ 16, "mythic", "plus", 0xFF5C5C, "Merge Legendary pieces into a Mythic one" },
	{ 18, "quick70", "bolt", 0xFFE55A, "Quick craft reaches quality 70" },
	{ 20, "epic", "crown", 0xF2BE2E, "All gear you forge is Epic or better" },
} :: { { any } }
Crafting.at = {} :: { [string]: number }
for _, perk in Crafting.perks do
	Crafting.at[perk[2] ] = perk[1]
end

-- XP from this level to the next.
function Crafting.need(level: number): number
	return 30 + 25 * (level - 1)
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

function Crafting.maxSigils(level: number): number
	return Crafting.can(level, "sigil3") and 3 or Crafting.can(level, "sigil2") and 2 or Crafting.can(level, "sigil1") and 1 or 0
end

-- Quality without lifting the hammer.
function Crafting.quick(level: number): number
	return Crafting.can(level, "quick70") and 70 or Crafting.can(level, "quick55") and 55 or Smithing.QUICK
end

Crafting.COIN_CUT = 0.02 -- off every coin price per level
function Crafting.coins(coins: number, level: number): number
	return math.ceil(coins * (1 - Crafting.COIN_CUT * (level - 1)))
end

-- Smithing XP for a new piece, for work on an old one, and for one batch of supplies.
function Crafting.xpForge(tier: number, quality: number, byHand: boolean): number
	local base = 16 + 4 * tier
	return math.floor(base * (byHand and (quality >= 90 and 1.5 or quality >= 72 and 1.25 or 1) or 0.5))
end
function Crafting.xpBench(tier: number): number
	return 6 + 2 * tier
end
Crafting.XP_SUPPLY = 2

-- new pieces ---------------------------------------------------------------------------
function Crafting.place(r: any): any
	return Dungeons.get(r.out.dungeon or Items.get(r.out.relic).dungeon)
end

-- Checks the wishes. Returns a clean copy, or nil and why not.
function Crafting.wishes(r: any, opts: any, level: number): (any, string?)
	local out: any = { sigils = 0 }
	if r.out.mat then
		return out
	end
	if opts.kind ~= nil then
		local base = type(opts.kind) == "string" and Items.bases[opts.kind]
		if not base or base[2] ~= r.out.gear then
			return nil, "That kind does not fit."
		elseif not Crafting.can(level, "kind") then
			return nil, "Choosing the kind opens at smith level " .. Crafting.at.kind .. "."
		end
		out.kind = opts.kind
	end
	if opts.power ~= nil then
		local power = type(opts.power) == "string" and Items.powers[opts.power]
		if not power or power[2] ~= r.out.gear then
			return nil, "That effect does not fit."
		elseif not Crafting.can(level, "power") then
			return nil, "Choosing the effect opens at smith level " .. Crafting.at.power .. "."
		end
		out.power = opts.power
	end
	if opts.bath ~= nil then
		if type(opts.bath) ~= "string" or not Items.bath[opts.bath] then
			return nil, "Nobody quenches in that."
		elseif not Crafting.can(level, "bath") then
			return nil, "Quenching baths open at smith level " .. Crafting.at.bath .. "."
		end
		out.bath = opts.bath
	end
	if opts.sigils ~= nil and opts.sigils ~= 0 then
		local n = opts.sigils
		if type(n) ~= "number" or n ~= math.floor(n) or n < 0 or n > 3 or r.out.relic then
			return nil, "That many sigils do not fit."
		elseif n > Crafting.maxSigils(level) then
			return nil, "Your smith level is too low for that many sigils."
		end
		out.sigils = n
	end
	return out
end

-- What a recipe costs with these wishes; n = how many batches of supplies.
function Crafting.cost(r: any, opts: any, level: number, n: number?): { [string]: number }
	local cost: { [string]: number } = table.clone(r.mats)
	local coins = r.coins
	if not r.out.mat then
		local place = Crafting.place(r)
		local common, rare = place.mats[1], place.mats[2]
		if opts.kind then
			cost[common] = (cost[common] or 0) + 4
			coins += r.coins * 0.25
		end
		if opts.power then
			cost[rare] = (cost[rare] or 0) + 2
			coins += r.coins * 0.5
		end
		if opts.bath then
			cost[rare] = (cost[rare] or 0) + 1
			coins += 20 + 10 * place.i
		end
		if (opts.sigils or 0) > 0 then
			cost.boss_sigil = (cost.boss_sigil or 0) + opts.sigils
		end
	end
	cost.coins = Crafting.coins(coins, level)
	cost.essence = r.essence
	for key, amount in cost do
		cost[key] = amount * (n or 1)
	end
	return cost
end

-- Better work and Boss Sigils tilt the rarity.
function Crafting.shift(quality: number, sigils: number): number
	return 0.2 + quality / 100 * 0.8 + 0.25 * sigils
end
function Crafting.floor(level: number, floor: string): string
	return Crafting.can(level, "epic") and Rarity.index(floor) < 4 and "Epic" or floor
end

-- The exact chances, in percent: { { rarity, chance } }.
function Crafting.odds(quality: number, sigils: number, floor: string): { { any } }
	local list = Rarity.gearWeights(Crafting.shift(quality, sigils), floor)
	local sum = 0
	for _, e in list do
		sum += e[2]
	end
	for _, e in list do
		e[2] = e[2] / sum * 100
	end
	return list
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
	local cost = { essence = Rarity.get(item.r).essence * 2, coins = Crafting.coins(60 * i * i, level) } :: { [string]: number }
	if i >= 4 then
		cost.boss_sigil = (i - 3) * 2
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
	elseif op == "effect" and def.relic then
		return "A relic keeps its own effect."
	elseif op == "merge" then
		if def.relic then
			return "Relics do not merge."
		elseif i >= 6 then
			return "Mythic is as far as merging goes."
		elseif i == 5 and not Crafting.can(level, "mythic") then
			return "To Mythic: smith level " .. Crafting.at.mythic .. "."
		end
	end
	return nil
end

--[[ The pieces a merge uses up: the weakest spares of the same type and rarity. Worn, locked,
	upgraded, relic and masterwork pieces are never taken. The screen shows this list and the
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
			if def.slot == slot and not def.relic then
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
