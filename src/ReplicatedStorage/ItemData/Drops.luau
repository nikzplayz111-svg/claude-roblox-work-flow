--!strict
--[[
	What dungeons and raids drop, and how often. LootService rolls with these numbers, and the
	LOOT window shows them, so what players read is what the server does.
	Chances are for one room and without any loot bonus.

	Almost everything belongs to two or three dungeons, never more (the owner's wish):
		gear, materials, food, relics   a land and the hidden dungeons behind it
		special pieces                  two dungeons
		potions                         at most three
		jokes and treasures             the rarer, the fewer: from three down to a single one
		uniques                         one dungeon or one raid
	Only what everybody always needs drops widely: books, keys, sigils, shards and what heroes evolve with.
]]
local RS = game:GetService("ReplicatedStorage")
local Items = require(script.Parent.Items)
local Specials = require(script.Parent.Specials)
local Materials = require(script.Parent.Materials)
local Brews = require(script.Parent.Brews)
local Recipes = require(script.Parent.Recipes)
local Rarity = require(RS.Shared.Rarity)

local Drops = {
	GEAR = { battle = 0.15, elite = 0.45, treasure = 0.5, boss = 1 },
	RARE_MAT = { battle = 0.25, elite = 0.6, treasure = 0.75, boss = 0.75 },
	ELITE_EVO = 0.35, -- evolution material from an elite; a boss always has some
	MARK = 0.13, RELIC = 0.035, -- times the difficulty, 1 to 4
	KEY = 0.4, -- a Rift Key, on Expert
	FIND = 0.12, -- one of the special pieces of this place, from the boss
	JOKE = 0.015, -- something silly, from the boss
	FITS = 0.75, -- how much of the gear is picked to suit the heroes of the team
	BREW = 0.35, -- from treasure rooms and bosses
	-- each treasure of the place, from treasure rooms and bosses
	TREASURE = { Common = 0.2, Uncommon = 0.15, Rare = 0.1, Epic = 0.05, Legendary = 0.02, Mythic = 0.01 } :: { [string]: number },
	-- the piece every raid win ends with: never worse than this
	WIN = "Rare", WIN_SHIFT = 0,
	UNIQUE = 1 / 40000, -- each of the 8 uniques of a dungeon or raid, once for every win
	BIG_BOOK = 0.12, -- times the difficulty: how often a book is the bigger one
}

-- The farther, the better: every land finds rarer things than the one before, and the hidden
-- dungeons behind it a little more. Less of it on the hard difficulties, which are generous already.
function Drops.far(dungeon: any, difficulty: any): number
	return (0.07 * (dungeon.i - 1) + 0.15 * (dungeon.nr or 0)) * math.clamp(1 - difficulty.rarityShift / 6, 0, 1)
end

-- how much rarer than usual the gear of a room is
function Drops.shift(dungeon: any, difficulty: any, kind: string): number
	return Drops.far(dungeon, difficulty) + difficulty.rarityShift + (dungeon.pay and dungeon.pay.shift or 0) + (kind == "boss" and 0.9 or kind == "elite" and 0.4 or 0)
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

-- Where each treasure is. The place fits the thing, and the rarer it is the fewer places it has.
local TREASURES: { [string]: { string } } = {
	cracked_teacup = { "forest", "castle", "kitchen_sink" },
	brass_compass = { "treasure_vault", "desert", "edge_of_map" },
	jade_frog = { "mushroom_cellar", "tar_pits", "giant" },
	painted_mask = { "puppet_theater", "circus", "ticket_booth" },
	ghost_ship = { "sunken", "pirates" },
	moon_music_box = { "winding_room", "under_the_bed" },
	first_coin = { "treasure_island", "dragon_bank" },
	forgotten_relic = { "last_room" },
}
local MOST = { Common = 3, Uncommon = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1, Divine = 1, Celestial = 1, Transcendent = 1, Secret = 1 } :: { [string]: number } -- dungeons per joke

--[[ Which dungeon has what: { [dungeon id] = { potions, finds, jokes, treasures } }, dealt out once,
	always the same way. Every dungeon takes what the fewest others have so far, and of those what
	is from closest by. Nothing drops earlier than its own place. ]]
local homes: { [string]: any }? = nil
local placesOf: { [string]: { any } } = {} -- thing -> dungeons
local function dealt(): { [string]: any }
	if homes then
		return homes
	end
	local all = {}
	for _, land in require(RS.DungeonData.Dungeons).list do
		table.insert(all, land)
		for _, d in land.hidden do
			table.insert(all, d)
		end
	end
	local new: { [string]: any } = {}
	for _, d in all do
		new[d.id] = { potions = {}, finds = {}, jokes = {}, treasures = {} }
	end
	-- things: { { key, place, most, thing } }; want: how many of them a dungeon takes
	local function deal(kind: string, things: { any }, want: (any) -> number)
		local used: { [string]: number } = {}
		for _, d in all do
			for _ = 1, want(d) do
				local best: any = nil
				for _, t in things do
					local n = used[t.key] or 0
					if t.place <= d.i and n < t.most and not table.find(new[d.id][kind], t.thing) then
						local m = best and (used[best.key] or 0)
						if not best or n < m or n == m and t.place > best.place then
							best = t
						end
					end
				end
				if best then
					used[best.key] = (used[best.key] or 0) + 1
					table.insert(new[d.id][kind], best.thing)
					placesOf[best.key] = placesOf[best.key] or {}
					table.insert(placesOf[best.key], d)
				end
			end
		end
	end
	local potions, finds, jokes = {}, {}, {}
	for _, kind in Brews.kinds do
		local id = Brews.id(kind.key, nil, 1)
		table.insert(potions, { key = id, place = kind.place, most = 3, thing = id })
	end
	for _, thing in Specials.things do
		table.insert(finds, { key = "special." .. thing.key, place = thing.place, most = 3, thing = thing })
	end
	for _, joke in Specials.jokes do
		table.insert(jokes, { key = joke.id, place = joke.place, most = MOST[Specials.rarityOf(joke.id) :: string], thing = joke })
	end
	deal("potions", potions, function(d)
		return d.pay and d.pay.brews and 3 or 1
	end)
	deal("finds", finds, function()
		return 4
	end)
	deal("jokes", jokes, function()
		return 1
	end)
	for id, where in TREASURES do
		placesOf[id] = {}
		for _, d in all do
			if table.find(where, d.id) then
				table.insert(new[d.id].treasures, { id, Drops.TREASURE[Materials.get(id).rarity] })
				table.insert(placesOf[id], d)
			end
		end
	end
	homes = new
	return new
end

-- Rooms of raids can be from places that are not dungeons of their own: those have what their land has.
local function homeOf(dungeon: any): any
	local all = dealt()
	return all[dungeon.id] or all[dungeon.land]
end

-- The plain potions found in a dungeon.
function Drops.potions(dungeon: any): { string }
	return homeOf(dungeon).potions
end

-- The treasures of a dungeon: { { id, chance } }. Most have none.
function Drops.treasures(dungeon: any): { { any } }
	return homeOf(dungeon).treasures
end

-- The four special pieces of a dungeon. They grow with their hero, so they are never weak.
function Drops.finds(dungeon: any): { any }
	return homeOf(dungeon).finds
end

-- The silly thing of a dungeon, if it has one.
function Drops.joke(dungeon: any): any
	return homeOf(dungeon).jokes[1]
end

-- The dungeons a material or an item drops in, or nil when it is none or many.
function Drops.where(id: string): { any }?
	dealt()
	if Specials.unique[id] then
		return { Specials.homeOf(Specials.unique[id]) }
	end
	local special = id:match("^special%.[%a_]+")
	if placesOf[special or id] then
		return placesOf[special or id]
	end
	local Dungeons = require(RS.DungeonData.Dungeons)
	local def = Items.get(id)
	local land = def and not def.single and def.dungeon or id:match("^mark_(.+)$")
	for _, d in Dungeons.list do
		if not land and (table.find(d.mats, id) or id:sub(1, #d.id + 6) == "meal_" .. d.id .. "_") then
			land = d.id
		end
	end
	local d = land and Dungeons.get(land)
	if not d then
		return nil
	end
	local out = { d }
	for _, other in d.hidden do
		table.insert(out, other)
	end
	return out
end

-- The same in words, and whether that is the only way to get it.
function Drops.whereText(id: string): string?
	local list = Drops.where(id)
	if not list or #list == 0 then
		return nil
	end
	local text = Specials.unique[id] and Specials.unique[id].raid and "Drops in the raid " or "Drops in "
	for i, d in list do
		text ..= (i == 1 and "" or i == #list and " and " or ", ") .. d.name
	end
	return text .. "." .. (Recipes.foundOnly(id) and " Nobody can make it." or Items.relics[id] and " Once you have it, a smith can make it better." or "")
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
	home: the id of the dungeon or raid, to list its uniques too.
	rarity: per rarity the chance of at least one piece of ordinary gear. pieces: how many on average.
	raid: also count the piece at the end of a raid. ]]
function Drops.list(steps: { any }, raid: boolean?, home: string?): any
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
			local joke = Drops.joke(d)
			if joke then
				add("item:" .. joke.id, Drops.JOKE)
			end
		end
		if kind == "boss" or kind == "treasure" then
			local small, big = Drops.books(d.i)
			for _ = 1, pay.books or 0 do
				add(big, Drops.BIG_BOOK * diff.i)
				add(small, 1 - Drops.BIG_BOOK * diff.i)
			end
			local potions = Drops.potions(d)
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
			for _, t in Drops.treasures(d) do
				add(t[1], t[2])
			end
		end
	end

	if raid then
		local least, low, sum = Rarity.index(Drops.WIN), 0, 0
		local weights = Rarity.gearWeights(steps[#steps].difficulty.rarityShift + Drops.WIN_SHIFT)
		for i, w in weights do
			sum += w[2]
			low += i <= least and w[2] or 0
		end
		for i, w in weights do
			if i >= least then
				gear[w[1]] = (gear[w[1]] or 1) * (1 - (i == least and low or w[2]) / sum)
			end
		end
		for _, slot in Items.slots do
			add("slot:" .. slot, 1 / #Items.slots)
		end
		pieces += 1
	end

	local sections, byTitle = {}, {}
	for _, title in { "ONE OF A KIND", "GEAR", "SPECIAL PIECES", "MATERIALS", "BOOKS AND KEYS", "FOOD", "POTIONS", "TREASURE" } do
		byTitle[title] = {}
		table.insert(sections, { title = title, rows = byTitle[title] })
	end
	for _, one in home and Specials.uniquesOf[home] or {} do
		table.insert(byTitle["ONE OF A KIND"], { item = one.id, name = one.id, chance = Drops.UNIQUE })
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
	return { sections = sections, rarity = gear, pieces = pieces, places = places, last = raid and Drops.WIN or nil }
end

return Drops
