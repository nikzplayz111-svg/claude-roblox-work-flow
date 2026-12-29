--!strict
--[[
	The recipe book. Every recipe makes one fixed thing: what you see is what you get.
		gear     every weapon, helmet, armor, boots and charm there is, each at one fixed rarity (19,008)
		relics   the boss relics, from Legendary up to Secret
		special  100 special pieces in 50 versions each (Specials)
		wonders  22 one-of-a-kind pieces, the strongest gear there is
		jokes    30 silly pieces
		potions  24 kinds in 5 strengths, and every mix of two
		food     four dishes from every place
		parts    ingots, refined finds, evolution materials
		books    experience for heroes, and the Rift Key

	A recipe: { id, name, tab, rarity, smith = level needed, unlock = dungeon to clear, place = 1..22,
	icon, color, mats = { id = n }, coins, essence, xp, out }.
	out is { item = item id, r = rarity } or { mat = material id, n }.

	Gear recipes have the id of the item. They are built when somebody asks for one: get(id).
	The book itself shows light entries, see book(tab).
]]
local RS = game:GetService("ReplicatedStorage")
local Dungeons = require(RS.DungeonData.Dungeons)
local Rarity = require(RS.Shared.Rarity)
local Items = require(script.Parent.Items)
local Materials = require(script.Parent.Materials)
local Brews = require(script.Parent.Brews)
local Specials = require(script.Parent.Specials)

local Recipes = { tabs = { "Weapon", "Helmet", "Armor", "Boots", "Charm", "Special", "Relic", "Wonder", "Potion", "Food", "Part", "Book", "Joke" } }

-- Smith level a rarity takes.
Recipes.SMITH = { Common = 1, Uncommon = 1, Rare = 4, Epic = 8, Legendary = 12, Mythic = 15, Divine = 17, Celestial = 18, Transcendent = 19, Secret = 20 } :: { [string]: number }
-- Smithing XP for making one by hand.
Recipes.XP = { Common = 8, Uncommon = 14, Rare = 30, Epic = 70, Legendary = 150, Mythic = 300, Divine = 500, Celestial = 800, Transcendent = 1200, Secret = 2000 } :: { [string]: number }

--[[ What a piece of gear costs, by rarity.
	common, rare  the two finds of its place
	i1, i2, i3    ingots of its place, plain, fine and perfect
	mark, shard, sigil   what bosses drop
	coins = { base, more per place }
	all           perfect ingots from ten places: this one and the nine before it, or the first ten ]]
local BILL = {
	Common = { common = 6, coins = { 30, 15 } },
	Uncommon = { common = 9, rare = 2, coins = { 50, 25 } },
	Rare = { rare = 4, i1 = 2, coins = { 150, 70 } },
	Epic = { rare = 4, i2 = 2, sigil = 3, essence = 20, coins = { 600, 200 } },
	Legendary = { i2 = 3, i3 = 1, mark = 1, sigil = 8, essence = 60, coins = { 2500, 700 } },
	Mythic = { i3 = 4, mark = 4, sigil = 15, essence = 150, coins = { 10000, 2500 } },
	Divine = { i3 = 7, mark = 8, shard = 3, sigil = 25, essence = 300, coins = { 30000, 6000 } },
	Celestial = { i3 = 10, mark = 12, shard = 8, sigil = 40, essence = 600, coins = { 80000, 12000 } },
	Transcendent = { i3 = 14, mark = 18, shard = 16, sigil = 60, essence = 1200, coins = { 200000, 25000 } },
	Secret = { i3 = 8, all = 2, mark = 25, shard = 30, sigil = 100, essence = 3000, coins = { 600000, 50000 } },
} :: { [string]: any }

-- How many of a place's 864 pieces have each rarity. Everything left over is Common.
local QUOTA = { { "Secret", 1 }, { "Transcendent", 3 }, { "Celestial", 8 }, { "Divine", 17 }, { "Mythic", 35 }, { "Legendary", 70 }, { "Epic", 120 }, { "Rare", 190 }, { "Uncommon", 210 } } :: { { any } }

local function bill(rarity: string, place: number): ({ [string]: number }, number, number?)
	local b, d = BILL[rarity], Dungeons.list[place]
	local mats: { [string]: number } = {}
	local function need(id: string, n: number?)
		if n then
			mats[id] = (mats[id] or 0) + n
		end
	end
	need(d.mats[1], b.common)
	need(d.mats[2], b.rare)
	need("ingot_" .. d.id, b.i1)
	need("ingot_" .. d.id .. "_2", b.i2)
	need("ingot_" .. d.id .. "_3", b.i3)
	need("mark_" .. d.id, b.mark)
	need("nightmare_shard", b.shard)
	need("boss_sigil", b.sigil)
	if b.all then
		for i = math.max(place, 10) - 9, math.max(place, 10) do
			need("ingot_" .. Dungeons.list[i].id .. "_3", b.all)
		end
	end
	return mats, b.coins[1] + b.coins[2] * place, b.essence
end

-- the fixed rarity of every piece of gear ------------------------------------------------
-- The same everywhere and forever: it only depends on the id.
local function number(id: string): number
	local h = 7
	for i = 1, #id do
		h = (h * 131 + id:byte(i)) % 2147483647
	end
	for _ = 1, 3 do
		h = h * 48271 % 2147483647
	end
	return h
end

local rarities: { [string]: string } = {}
local ranked: { [string]: boolean } = {}
local function rankPlace(dungeonId: string)
	ranked[dungeonId] = true
	local all = {}
	for _, slot in Items.slots do
		-- shuffled within its type first, so every type gets its fair share of every rarity
		local list = {}
		for _, origin in Items.originsByDungeon[dungeonId] do
			for _, base in Items.basesBySlot[slot] do
				for _, power in Items.powersBySlot[slot] do
					local id = base .. "." .. origin .. "." .. power
					table.insert(list, { id = id, key = number(id) })
				end
			end
		end
		table.sort(list, function(a, b)
			return if a.key ~= b.key then a.key < b.key else a.id < b.id
		end)
		for i, e in list do
			e.key = (i - 1 + e.key % 1000 / 1000) / #list
			table.insert(all, e)
		end
	end
	table.sort(all, function(a, b)
		return if a.key ~= b.key then a.key < b.key else a.id < b.id
	end)
	local at = 1
	for _, q in QUOTA do
		for _ = 1, q[2] do
			rarities[all[at].id] = q[1]
			at += 1
		end
	end
	for i = at, #all do
		rarities[all[i].id] = "Common"
	end
end

function Recipes.rarityOf(itemId: string): string?
	if rarities[itemId] then
		return rarities[itemId]
	elseif Specials.rarityOf(itemId) then
		return Specials.rarityOf(itemId)
	end
	local origin = Items.origins[itemId:match("^[%a_]+%.([%a_]+)%.") or ""]
	if origin and not ranked[origin[2] ] then
		rankPlace(origin[2])
	end
	return rarities[itemId]
end

-- everything that is not gear --------------------------------------------------------------
local byId: { [string]: any } = {}
local rest: { [string]: { any } } = { Relic = {}, Wonder = {}, Joke = {}, Potion = {}, Food = {}, Part = {}, Book = {} }
local makers: { [string]: any } = {}

local function add(tab: string, r: any)
	r.tab = tab
	r.smith = r.smith or Recipes.SMITH[r.rarity]
	r.low = r.name:lower()
	byId[r.id] = r
	table.insert(rest[tab], r)
end
local function make(tab: string, id: string, place: number?, mats: { [string]: number }, coins: number, o: any?)
	local m = Materials.get(id)
	local r = { id = id, name = m.name, icon = m.icon, color = m.color, desc = m.desc, rarity = m.rarity, place = place, unlock = place and Dungeons.list[place].id,
		mats = mats, coins = coins, xp = 2, out = { mat = id, n = 1 } } :: any
	for k, v in o or {} do
		r[k] = v
	end
	add(tab, r)
	makers[id] = r
end

for i, d in Dungeons.list do
	local common, rare = d.mats[1], d.mats[2]
	local ingot = "ingot_" .. d.id
	make("Part", ingot, i, { [common] = 8, [rare] = 1 }, 10 * i, { smith = 2, xp = 3 })
	make("Part", ingot .. "_2", i, { [ingot] = 3, [rare] = 3 }, 50 * i, { smith = 6, xp = 8, essence = 3 })
	make("Part", ingot .. "_3", i, { [ingot .. "_2"] = 4, boss_sigil = 1 }, 250 * i, { smith = 10, xp = 25, essence = 15 })
	make("Part", rare, i, { [common] = 6 }, 15 * i, { smith = 1 })
	for _, evo in d.evo do
		if not makers[evo] then
			make("Part", evo, i, { [rare] = 2 }, 80 + 30 * i, { smith = 1, essence = 6, out = { mat = evo, n = 2 } })
		end
	end
	for _, dish in Brews.dishes do
		local id = "meal_" .. d.id .. "_" .. dish.key
		make("Food", id, i, { [common] = 5, [rare] = 1 }, 25 + 15 * i, { xp = 3 })
	end
	local relic = Items.relicByDungeon[d.id]
	local def = Items.get(relic)
	for r = Rarity.index("Legendary"), #Rarity.order do
		local rarity = Rarity.order[r]
		local mats, coins, essence = bill(rarity, i)
		mats[rare] = (mats[rare] or 0) + 12
		mats["mark_" .. d.id] += 2
		add("Relic", { id = "relic." .. relic .. "." .. rarity, name = def.name, icon = def.icon, color = def.color, rarity = rarity, place = i, unlock = d.id, mats = mats, coins = coins, essence = essence, out = { item = relic, r = rarity } })
	end
end

-- What holds the jokes together, and what a wonder is built around.
make("Part", "duct_tape", 1, { mossbark = 3 }, 20, { smith = 1, out = { mat = "duct_tape", n = 2 } })
make("Part", "googly_eyes", 1, { duct_tape = 2, heartwood = 1 }, 80, { smith = 3, xp = 4 })
make("Part", "glitter", 1, { googly_eyes = 2, boss_sigil = 1 }, 400, { smith = 7, xp = 12, essence = 8 })
make("Part", "wonder_core", 2, { ingot_castle_2 = 4, boss_sigil = 6, nightmare_shard = 1 }, 12000, { smith = 14, xp = 80, essence = 140 })

-- What a joke takes on top of the usual price of its rarity.
local SILLY = { Common = { duct_tape = 1 }, Uncommon = { duct_tape = 3 }, Rare = { googly_eyes = 1 }, Epic = { googly_eyes = 3 }, Legendary = { glitter = 2 }, Mythic = { glitter = 5 } } :: { [string]: { [string]: number } }
-- The potion worked into a special piece: { strength, how many }.
local BREW = { Uncommon = { 1, 1 }, Rare = { 2, 1 }, Epic = { 2, 2 }, Legendary = { 3, 2 }, Mythic = { 4, 2 }, Divine = { 5, 2 }, Celestial = { 5, 3 }, Transcendent = { 5, 5 }, Secret = { 5, 10 } } :: { [string]: { number } }
-- Wonders cost twice the usual, and this many cores.
local CORES = { Mythic = 2, Divine = 5, Celestial = 9, Transcendent = 14, Secret = 25 } :: { [string]: number }
for _, w in Specials.single do
	local mats, coins, essence = bill(w.rarity, w.place)
	if w.strong then
		for key, n in mats do
			mats[key] = n * 2
		end
		coins *= 2
		essence = (essence or 0) * 2
		mats.wonder_core = CORES[w.rarity]
	else
		for key, n in SILLY[w.rarity] do
			mats[key] = n
		end
	end
	for key, n in w.extra do
		mats[key] = (mats[key] or 0) + n
	end
	if w.key == "endless_feast" then
		for i = 1, 10 do
			local d = Dungeons.list[i]
			for _, dish in Brews.dishes do
				mats["meal_" .. d.id .. "_" .. dish.key] = 5
			end
		end
	end
	add(w.id:match("^joke") and "Joke" or "Wonder", { id = w.id, name = w.name, icon = w.icon, color = w.color, rarity = w.rarity, place = w.place, unlock = Dungeons.list[w.place].id, mats = mats, coins = coins, essence = essence, out = { item = w.id, r = w.rarity } })
end

-- Potions. A stronger one takes two of the strength below; a mix takes one of each.
for s = 1, #Brews.STRENGTHS do
	for i, a in Brews.kinds do
		local d = Dungeons.list[a.place]
		local mats: { [string]: number } = { [d.mats[1] ] = s <= 2 and 4 or nil, [d.mats[2] ] = s <= 2 and 1 or nil }
		if s > 1 then
			mats[Brews.id(a.key, nil, s - 1)] = 2
		end
		if s >= 3 then
			mats["ingot_" .. d.id .. (s > 3 and "_" .. s - 2 or "")] = 1
			mats.boss_sigil = ({ 1, 2, 4 })[s - 2]
		end
		if s == 5 then
			mats["mark_" .. d.id] = 1
		end
		local price = ({ 30, 60, 200, 700, 2500 })[s]
		make("Potion", Brews.id(a.key, nil, s), a.place, mats, math.floor(price * (0.8 + 0.2 * a.place)), { essence = ({ 0, 2, 5, 15, 60 })[s], xp = ({ 3, 6, 14, 40, 120 })[s] })
		for j = i + 1, #Brews.kinds do
			local b = Brews.kinds[j]
			make("Potion", Brews.id(a.key, b.key, s), math.max(a.place, b.place), { [Brews.id(a.key, nil, s)] = 1, [Brews.id(b.key, nil, s)] = 1 }, math.floor(price * 0.5), { essence = ({ 3, 6, 12, 30, 90 })[s], xp = ({ 4, 8, 18, 50, 150 })[s] })
		end
	end
end

make("Book", "tome_small", nil, {}, 60, { essence = 3, smith = 1 })
make("Book", "tome_large", nil, { tome_small = 4 }, 120, { essence = 5, smith = 2, xp = 4 })
make("Book", "tome_grand", nil, { tome_large = 4, boss_sigil = 1 }, 500, { essence = 15, smith = 6, xp = 10 })
make("Book", "tome_life", nil, { tome_grand = 4, boss_sigil = 6 }, 4000, { essence = 80, smith = 12, xp = 60 })
make("Book", "tome_master", 11, { tome_life = 4, boss_sigil = 15 }, 40000, { essence = 300, smith = 15, xp = 200 })
make("Book", "rift_key", 1, { boss_sigil = 4 }, 400, { essence = 20, smith = 5, xp = 12 })

-- reading ----------------------------------------------------------------------------------
-- The whole recipe, or nil.
function Recipes.get(id: any): any
	if type(id) ~= "string" then
		return nil
	elseif byId[id] then
		return byId[id]
	end
	local rarity = Recipes.rarityOf(id)
	if not rarity then
		return nil
	end
	local def = Items.get(id)
	local place = Dungeons.get(def.dungeon).i
	local mats, coins, essence = bill(rarity, place)
	local _, version = Specials.split(id)
	local brew = version and BREW[rarity]
	if brew then
		local kind = Brews.byKey[version.brew]
		mats[Brews.id(if kind.place <= place then kind.key else version.brew2, nil, brew[1])] = brew[2]
	end
	local r = { id = id, name = def.name, tab = version and "Special" or def.slot, icon = def.icon, color = def.color, rarity = rarity, place = place, unlock = def.dungeon, smith = Recipes.SMITH[rarity], mats = mats, coins = coins, essence = essence, out = { item = id, r = rarity } }
	byId[id] = r
	return r
end

-- The recipe that makes a material, or nil.
function Recipes.maker(mat: string): any
	return makers[mat]
end

--[[ Everything under a tab, for showing: { id, name, low = name in small letters, tab, rarity, place,
	smith, unlock, icon, color, base?, power? }. Gear entries leave out the price; get(id) has it. ]]
local books: { [string]: { any } } = {}
function Recipes.book(tab: string): { any }
	if books[tab] then
		return books[tab]
	end
	local list = rest[tab]
	if tab == "Special" then
		list = {}
		for i, thing in Specials.things do
			for j, version in Specials.versions do
				local name = version.name .. " " .. thing.name
				table.insert(list, { id = Specials.id(thing, version), name = name, first = version.name, second = thing.name, low = name:lower() .. " " .. thing.slot:lower(), tab = tab, rarity = version.rarity, place = thing.place,
					unlock = Dungeons.list[thing.place].id, smith = Recipes.SMITH[version.rarity], icon = thing.icon, color = version.color or thing.color, power = version.key,
					mix = (j - i) % #Specials.versions * 1000 + i }) -- the order to show them in, so neighbours differ
			end
		end
	elseif not list then
		list = {}
		for i, d in Dungeons.list do
			for _, origin in Items.originsByDungeon[d.id] do
				local o = Items.origins[origin]
				for _, base in Items.basesBySlot[tab] do
					local b = Items.bases[base]
					for _, power in Items.powersBySlot[tab] do
						local id = base .. "." .. origin .. "." .. power
						local rarity = Recipes.rarityOf(id) :: string
						local name = o[1] .. " " .. b[1] .. " " .. Items.powers[power][1]
						table.insert(list, { id = id, name = name, low = name:lower(), tab = tab, rarity = rarity, place = i, unlock = d.id, smith = Recipes.SMITH[rarity], icon = b[3], color = o[5], base = base, power = power })
					end
				end
			end
		end
	end
	books[tab] = list
	return list
end

function Recipes.count(): number
	local n = #Specials.things * #Specials.versions
	for _, list in rest do
		n += #list
	end
	for _, slot in Items.slots do
		n += #Items.basesBySlot[slot] * #Items.powersBySlot[slot] * #Dungeons.list * 3
	end
	return n
end

return Recipes
