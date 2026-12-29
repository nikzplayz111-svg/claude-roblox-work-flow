--!strict
--[[
	What dungeons and raids drop, and how often. LootService rolls with these numbers, and the
	LOOT window shows them, so what players read is what the server does.
	Chances are for one room and without any loot bonus.
]]
local RS = game:GetService("ReplicatedStorage")
local Items = require(script.Parent.Items)
local Specials = require(script.Parent.Specials)
local Materials = require(script.Parent.Materials)
local Brews = require(script.Parent.Brews)
local Rarity = require(RS.Shared.Rarity)

local Drops = {
	GEAR = { battle = 0.22, elite = 0.55, treasure = 0.75, boss = 1 },
	RARE_MAT = { battle = 0.2, elite = 0.55, treasure = 0.55, boss = 0.55 },
	ELITE_EVO = 0.35, -- evolution material from an elite; a boss always has some
	MARK = 0.1, RELIC = 0.025, -- times the difficulty, 1 to 4
	KEY = 0.4, -- a Rift Key, on Expert
	FIND = 0.12, -- one of the special pieces of this place, from the boss
	JOKE = 0.015, -- something silly, from the boss
	BREW = 0.35, TREASURE = 0.12, -- from treasure rooms and bosses
	BIG_BOOK = 0.12, -- times the difficulty: how often a book is the bigger one
}

-- how much rarer than usual the gear of a room is
function Drops.shift(dungeon: any, difficulty: any, kind: string): number
	return difficulty.rarityShift + (dungeon.pay and dungeon.pay.shift or 0) + (kind == "boss" and 0.9 or kind == "elite" and 0.4 or 0)
end

-- The two books of a place: the usual one and the bigger one.
function Drops.books(place: number): (string, string)
	if place > 16 then
		return "tome_grand", "tome_life"
	elseif place > 10 then
		return "tome_large", "tome_grand"
	end
	return "tome_small", "tome_large"
end

-- The plain potions found in a place: its own and those of earlier ones.
function Drops.potions(place: number): { string }
	local out = {}
	for _, kind in Brews.kinds do
		if kind.place <= place then
			table.insert(out, Brews.id(kind.key, nil, 1))
		end
	end
	return out
end

-- The odds of each treasure, once there is one: { { id, weight } }.
function Drops.treasures(place: number): { { any } }
	local out = {}
	for _, id in Materials.treasures do
		local i = Rarity.index(Materials.get(id).rarity)
		table.insert(out, { id, 1 / 2.4 ^ (i - 1) * (1 + 0.15 * place * (i - 1)) } :: { any })
	end
	return out
end

--[[ Special pieces can be crafted, and each dungeon also drops four of the hundred. The first ten
	lands have their own. Later places share them, and there they are never weak: special pieces
	grow with their hero. ]]
local finds: { [string]: { any } } = {}
function Drops.finds(dungeon: any): { any }
	local id = dungeon.id
	if not finds[id] then
		local list, nr = {}, dungeon.nr or 0
		local place = require(RS.DungeonData.Dungeons).get(id).i
		if place <= 10 then
			local from = (place - 1) * 10 + (nr == 0 and 8 or (nr - 1) * 2)
			table.insert(list, Specials.things[from + 1])
			table.insert(list, Specials.things[from + 2])
		end
		local pool = math.min(place * 10, #Specials.things)
		local at = place * 5 + nr
		while #list < 4 do
			at += 1
			local thing = Specials.things[(at * 37) % pool + 1]
			if not table.find(list, thing) then
				table.insert(list, thing)
			end
		end
		finds[id] = list
	end
	return finds[id]
end

-- The silly thing of a place.
function Drops.joke(dungeon: any): any
	return Specials.jokes[(dungeon.seed or dungeon.i * 10) * 7 % #Specials.jokes + 1]
end

-- The versions of a special piece in one rarity.
local versions: { [string]: { any } } = {}
for _, v in Specials.versions do
	versions[v.rarity] = versions[v.rarity] or {}
	table.insert(versions[v.rarity], v)
end
Drops.versions = versions

--[[ Everything a run can drop: { { title, rows } }, each row { key } for a material or { item }
	for gear, with chance = how likely at least one is per run (1 = always).
	steps: { { dungeon, difficulty, kind } }, one for each room.
	rarity: per rarity the chance of at least one piece of ordinary gear. pieces: how many on average. ]]
function Drops.list(steps: { any }): any
	local none: { [string]: number } = {} -- the chance to get none of it
	local gear: { [string]: number } = {}
	local pieces, places = 0, {}
	local function add(key: string, p: number)
		none[key] = (none[key] or 1) * (1 - math.clamp(p, 0, 1))
	end
	for _, step in steps do
		local d, diff, kind = step.dungeon, step.difficulty, step.kind
		local land, pay = d.land or d.id, d.pay or {}
		if not table.find(places, land) then
			table.insert(places, land)
		end
		pieces += Drops.GEAR[kind]
		local weights, sum = Rarity.gearWeights(Drops.shift(d, diff, kind)), 0
		for _, w in weights do
			sum += w[2]
		end
		for _, w in weights do
			gear[w[1]] = (gear[w[1]] or 1) * (1 - Drops.GEAR[kind] * w[2] / sum)
		end
		for _, slot in Items.slots do
			add("slot:" .. slot, Drops.GEAR[kind] * (pay.slot and (pay.slot == slot and 1 or 0) or 1 / #Items.slots))
		end
		add(d.mats[1], 1)
		add(d.mats[2], Drops.RARE_MAT[kind])
		for _, id in d.evo do
			add(id, (kind == "boss" and 1 or kind == "elite" and Drops.ELITE_EVO or 0) / #d.evo)
		end
		if kind == "boss" then
			add("boss_sigil", 1)
			add("mark_" .. land, Drops.MARK * diff.i * (pay.marks or 1))
			add("nightmare_shard", diff.i >= 4 and 1 or 0)
			add("rift_key", diff.i == 3 and Drops.KEY or 0)
			add("item:" .. Items.relicByDungeon[land], Drops.RELIC * diff.i)
			for _, thing in Drops.finds(d) do
				add("find:" .. thing.key, Drops.FIND / 4)
			end
			add("item:" .. Drops.joke(d).id, Drops.JOKE)
		end
		if kind == "boss" or kind == "treasure" then
			local small, big = Drops.books(d.i)
			for _ = 1, pay.books or 0 do
				add(big, Drops.BIG_BOOK * diff.i)
				add(small, 1 - Drops.BIG_BOOK * diff.i)
			end
			local potions = Drops.potions(d.i)
			for i = 1, 1 + (pay.brews or 0) do
				local p, of = i == 1 and Drops.BREW or 1, i == 1 and 4 or 3
				add(small, i == 1 and p / of or 0)
				for _, dish in Brews.dishes do
					add("meal_" .. land .. "_" .. dish.key, p / of / #Brews.dishes)
				end
				for _, id in potions do
					add(id, p * 2 / of / #potions)
				end
			end
			local list, total = Drops.treasures(d.i), 0
			for _, t in list do
				total += t[2]
			end
			for _, t in list do
				add(t[1], Drops.TREASURE * t[2] / total)
			end
		end
	end

	local sections, byTitle = {}, {}
	for _, title in { "GEAR", "SPECIAL PIECES", "MATERIALS", "BOOKS AND KEYS", "FOOD", "POTIONS", "TREASURE" } do
		byTitle[title] = {}
		table.insert(sections, { title = title, rows = byTitle[title] })
	end
	for key, miss in none do
		local row: any = { chance = 1 - miss }
		local title = "MATERIALS"
		if row.chance <= 0 then
			continue
		elseif key:sub(1, 5) == "slot:" then
			row.slot, title = key:sub(6), "GEAR"
		elseif key:sub(1, 5) == "item:" then
			row.item, title = key:sub(6), "SPECIAL PIECES"
		elseif key:sub(1, 5) == "find:" then
			row.thing, title = Specials.thing[key:sub(6)], "SPECIAL PIECES"
		else
			row.key = key
			local m = Materials.get(key)
			title = table.find(Materials.treasures, key) and "TREASURE" or m.use and m.use.slot == "potion" and "POTIONS" or m.use and m.use.slot == "meal" and "FOOD"
				or (m.use or key == "rift_key") and "BOOKS AND KEYS" or "MATERIALS"
		end
		row.name = key
		table.insert(byTitle[title], row)
	end
	for _, s in sections do
		table.sort(s.rows, function(a, b)
			if math.abs(a.chance - b.chance) > 1e-9 then
				return a.chance > b.chance
			end
			return a.name < b.name
		end)
	end
	for name, miss in gear do
		gear[name] = 1 - miss
	end
	return { sections = sections, rarity = gear, pieces = pieces, places = places }
end

return Drops
