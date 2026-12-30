--!strict
--[[
	The recipe book. Every recipe makes one fixed thing: what you see is what you get.
		gear     weapons, helmets, armor, boots and charms, each at one fixed rarity
		relics   a boss relic somebody found, made one rarity better, from Legendary up to Secret
		special  100 special pieces in 45 versions each (Specials)
		wonders  22 one-of-a-kind pieces, the strongest gear there is
		jokes    30 silly pieces
		potions  24 kinds in 5 strengths, and every mix of two
		food     four dishes from every place
		parts    ingots, refined finds, evolution materials
		books    experience for heroes, and the Rift Key

	A recipe: { id, name, tab, rarity, smith = level needed, unlock = dungeon to clear, clears = how often, place = 1..22,
	icon, color, mats = { id = n }, coins, essence, xp, out, pieces }.
	pieces: finished gear that goes in as well, { { id = item id, r = its rarity, n, rid = its recipe, or nil when it has to be found, most = no rarer than this } }. See Crafting.pieces.

	Not everything has a recipe (the owner's wish): Recipes.FOUND lists what only dungeons and raids give, on top
	of the uniques, the treasures and the boss relics, which have to be found before they can be made better.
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

-- The effects and versions no smith can make. None of them is in one of the 22 Secret pieces or goes into something else.
local FOUND = {
	powers = { echoes = true, command = true, giants = true, haste = true, greed = true, learning = true } :: { [string]: boolean },
	versions = { chilled = true, gilded = true, grim = true, explorers = true, guardian = true } :: { [string]: boolean },
}

local Recipes = { FOUND = FOUND, tabs = { "Weapon", "Helmet", "Armor", "Boots", "Charm", "Special", "Relic", "Wonder", "Potion", "Food", "Part", "Book", "Joke" } }

-- Whether something can only be found. A relic is not on this list: found once, a smith can make it better.
function Recipes.foundOnly(id: string): boolean
	if Specials.unique[id] then
		return true
	end
	local kind, last = id:match("^([%a_]+)%.[%a_]+%.([%a_]+)$")
	return kind ~= nil and (if kind == "special" then FOUND.versions[last] else FOUND.powers[last]) == true
end

-- Smith level a rarity takes.
Recipes.SMITH = { Common = 1, Uncommon = 3, Rare = 6, Epic = 9, Legendary = 12, Mythic = 15, Divine = 17, Celestial = 18, Transcendent = 19, Secret = 20 } :: { [string]: number }
--[[ A place shows its recipes step by step: how often it has to be beaten for its first, second and
	third kind of gear, like Dewglass, Mossbound and Thornwood in the forest. Its special pieces open the same way. ]]
Recipes.CLEARS = { 1, 3, 6 }
local function kindClears(origin: string): number
	return Recipes.CLEARS[table.find(Items.originsByDungeon[Items.origins[origin][2] ], origin) :: number]
end
local THING_STEP = { 1, 1, 1, 1, 2, 2, 2, 3, 3, 3 } -- the ten special pieces of a place
local thingClears: { [string]: number } = {}
for i, thing in Specials.things do
	thingClears[thing.key] = Recipes.CLEARS[THING_STEP[(i - 1) % 10 + 1] ]
end
-- Smithing XP for making one by hand.
Recipes.XP = { Common = 8, Uncommon = 14, Rare = 30, Epic = 70, Legendary = 150, Mythic = 300, Divine = 500, Celestial = 800, Transcendent = 1200, Secret = 2000 } :: { [string]: number }

--[[ What a piece of gear costs, by rarity.
	common, rare  the two finds of its place
	i1, i2, i3    ingots of its place, plain, fine and perfect
	mark, shard, sigil   what bosses drop
	coins = { base, more per place }
	all           perfect ingots from ten places: this one and the nine before it, or the first ten ]]
local BILL = {
	Common = { common = 10, coins = { 40, 20 } },
	Uncommon = { common = 16, rare = 3, coins = { 100, 50 } },
	Rare = { rare = 8, i1 = 4, coins = { 350, 140 } },
	Epic = { rare = 8, i2 = 4, sigil = 6, essence = 35, coins = { 1200, 380 } },
	Legendary = { i2 = 4, i3 = 2, mark = 2, sigil = 12, essence = 90, coins = { 4000, 1100 } },
	Mythic = { i3 = 7, mark = 6, sigil = 22, essence = 220, coins = { 16000, 4000 } },
	Divine = { i3 = 12, mark = 10, shard = 5, sigil = 35, essence = 420, coins = { 45000, 9000 } },
	Celestial = { i3 = 18, mark = 15, shard = 11, sigil = 55, essence = 850, coins = { 120000, 18000 } },
	Transcendent = { i3 = 26, mark = 22, shard = 22, sigil = 80, essence = 1700, coins = { 300000, 38000 } },
	Secret = { i3 = 12, all = 3, mark = 32, shard = 42, sigil = 140, essence = 4200, coins = { 900000, 75000 } },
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

--[[ Finished pieces that go into a better one. Always less rare than what comes out, from the same
	place or an earlier one, and open no later, so there is always a way there. ]]
-- a special piece from Epic on starts as the same piece with an easier finish
local GROWS = {
	charged = "swift", ghostly = "haunted", tireless = "swift", vampiric = "furious", hunters = "cunning", frozen = "soothing", explosive = "burning", proud = "captains",
	golden = "proud", venomous = "vampiric", magnetic = "charged", mirrored = "ghostly", unbreakable = "frozen", undying = "tireless",
	volcanic = "venomous", possessed = "mirrored", champions = "golden", fortress = "unbreakable",
	holy = "possessed", skyborn = "champions", dragonfire = "volcanic", meteor = "dragonfire", immortal = "holy", forbidden = "meteor", godslayer = "forbidden",
} :: { [string]: string }
-- wonders and a few jokes are put together from these
local PUT_IN = {
	mountain_breaker = { "special.war_pick.explosive", "special.flail.charged" }, vest_of_thorns = { "special.spiked_plate.vampiric", "special.ribcage_armor.hunters" },
	storm_bottle = { "special.backup_battery.magnetic", "special.falcon_feather.golden" }, crown_of_kings = { "special.ice_tiara.golden", "special.pharaoh_headdress.golden", "special.great_helm.unbreakable" },
	yesterday_boots = { "special.thunder_boots.mirrored", "special.riding_boots.undying" }, demon_scythe = { "special.bone_sickle.venomous", "special.devil_trident.undying" },
	sun_heart = { "special.sun_disc.golden", "special.fire_flask.magnetic" }, last_gate = { "special.castle_key.unbreakable", "special.iceberg_plate.unbreakable" },
	last_words = { "special.music_box.undying", "special.black_candle.mirrored" }, army_horn = { "special.war_horn.golden", "special.skull_staff.undying" },
	unmatched_blade = { "special.comet_katana.champions", "special.red_hot_sabre.volcanic" }, phoenix_heart = { "special.phoenix_headdress.volcanic", "special.dragon_egg.fortress" },
	seeing_hood = { "special.crystal_ball.possessed", "special.executioner_hood.champions" }, lightning_runners = { "special.thunder_boots.volcanic", "special.moon_boots.champions" },
	erasing_staff = { "special.time_scepter.holy", "special.sand_scepter.dragonfire" }, kingslayer = { "special.comet_katana.dragonfire", "special.pharaoh_headdress.holy" },
	titan_armor = { "special.power_suit.holy", "special.dragonscale_coat.dragonfire" }, endless_feast = { "special.silver_chalice.holy" },
	sleeping_eye = { "special.eye_amulet.skyborn", "special.bottled_black_hole.dragonfire" }, fallen_god_crown = { "special.antler_helm.dragonfire", "special.winged_helm.holy" },
	wind_shoes = { "special.hover_boots.skyborn", "special.phantom_boots.skyborn" }, first_spellbook = { "special.crystal_ball.holy", "special.rune_stone.skyborn" },
	pet_rock = { "joke.just_a_rock" }, kids_in_coat = { "joke.cardboard_box" }, wet_floor = { "joke.wet_fish" }, kings_new_armor = { "joke.cardboard_box" }, gaming_chair = { "joke.folding_chair" },
	rocket_clown_shoes = { "joke.left_shoe", "joke.left_shoe" }, ban_hammer = { "joke.grandmas_slipper" }, golden_brush = { "joke.plunger", "joke.ban_hammer" }, plot_armor = { "joke.participation_trophy", "joke.kings_new_armor" },
} :: { [string]: { string } }
local TOP = Rarity.index("Legendary")

-- The best less rare piece of the same kind from the same place that opens no later.
local function below(id: string): string?
	local base, origin, power = id:match("^([%a_]+)%.([%a_]+)%.([%a_]+)$")
	local mine, clears = Rarity.index(Recipes.rarityOf(id) :: string), kindClears(origin)
	local best: string?, most = nil, 0
	for _, other in Items.originsByDungeon[Items.origins[origin][2] ] do
		if kindClears(other) <= clears then
			for _, p in Items.powersBySlot[Items.powers[power][2] ] do
				local key = base .. "." .. other .. "." .. p
				local i = Rarity.index(Recipes.rarityOf(key) :: string)
				if i < mine and not FOUND.powers[p] then
					local worth = i * 4 + (other == origin and 2 or 0) + (p == power and 1 or 0)
					if worth > most then
						best, most = key, worth
					end
				end
			end
		end
	end
	return best
end

local function piecesFor(id: string, rarity: string): { any }?
	local ids: { string }
	local thing, version = id:match("^special%.([%a_]+)%.([%a_]+)$")
	if thing then
		ids = { GROWS[version] and "special." .. thing .. "." .. GROWS[version] }
	elseif Specials.single[id] then
		ids = PUT_IN[Specials.single[id].key] or {}
	elseif Rarity.index(rarity) >= TOP then
		ids = { below(id) }
	else
		return nil
	end
	local out: { any } = {}
	for _, key in ids do
		if out[1] and out[#out].id == key then
			out[#out].n += 1
		else
			table.insert(out, { id = key, r = Recipes.rarityOf(key), n = 1, rid = key })
		end
	end
	return #out > 0 and out or nil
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
		add("Relic", { id = "relic." .. relic .. "." .. rarity, name = def.name, icon = def.icon, color = def.color, rarity = rarity, place = i, unlock = d.id, mats = mats, coins = coins, essence = essence, out = { item = relic, r = rarity },
			-- the first step takes the relic itself, which only its boss has; a better one is never used up by mistake
			pieces = { { id = relic, r = Rarity.order[r - 1], n = 1, most = r - 1, rid = r > Rarity.index("Legendary") and "relic." .. relic .. "." .. Rarity.order[r - 1] or nil } } })
	end
end

-- What holds the jokes together, and what a wonder is built around.
make("Part", "duct_tape", 1, { mossbark = 3 }, 20, { smith = 1, out = { mat = "duct_tape", n = 2 } })
make("Part", "googly_eyes", 1, { duct_tape = 2, heartwood = 1 }, 80, { smith = 3, xp = 4 })
make("Part", "glitter", 1, { googly_eyes = 2, boss_sigil = 1 }, 400, { smith = 7, xp = 12, essence = 8 })
make("Part", "wonder_core", 2, { ingot_castle_2 = 5, boss_sigil = 9, nightmare_shard = 1 }, 16000, { smith = 14, xp = 80, essence = 180 })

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
	add(w.id:match("^joke") and "Joke" or "Wonder", { id = w.id, name = w.name, icon = w.icon, color = w.color, rarity = w.rarity, place = w.place, unlock = Dungeons.list[w.place].id, mats = mats, coins = coins, essence = essence, out = { item = w.id, r = w.rarity }, pieces = piecesFor(w.id, w.rarity) })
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
			mats.boss_sigil = ({ 1, 3, 6 })[s - 2]
		end
		if s == 5 then
			mats["mark_" .. d.id] = 2
		end
		local price = ({ 30, 60, 250, 1000, 3500 })[s]
		make("Potion", Brews.id(a.key, nil, s), a.place, mats, math.floor(price * (0.8 + 0.2 * a.place)), { smith = s == 1 and 1 or nil, essence = ({ 0, 2, 5, 15, 60 })[s], xp = ({ 3, 6, 14, 40, 120 })[s] })
		for j = i + 1, #Brews.kinds do
			local b = Brews.kinds[j]
			make("Potion", Brews.id(a.key, b.key, s), math.max(a.place, b.place), { [Brews.id(a.key, nil, s)] = 1, [Brews.id(b.key, nil, s)] = 1 }, math.floor(price * 0.5), { essence = ({ 3, 6, 12, 30, 90 })[s], xp = ({ 4, 8, 18, 50, 150 })[s] })
		end
	end
end

make("Book", "tome_small", nil, {}, 60, { essence = 3, smith = 1 })
make("Book", "tome_large", nil, { tome_small = 4 }, 120, { essence = 5, smith = 2, xp = 4 })
make("Book", "tome_grand", nil, { tome_large = 4, boss_sigil = 1 }, 500, { essence = 15, smith = 6, xp = 10 })
make("Book", "tome_life", nil, { tome_grand = 4, boss_sigil = 8 }, 6000, { essence = 110, smith = 12, xp = 60 })
make("Book", "tome_master", 11, { tome_life = 4, boss_sigil = 20 }, 60000, { essence = 400, smith = 15, xp = 200 })
make("Book", "rift_key", 1, { boss_sigil = 7 }, 800, { essence = 30, smith = 6, xp = 12 })

--[[ The work already in a finished piece counts: a recipe that takes one asks for less of
	everything else, so all steps together cost about 15% more than the recipe would without it. ]]
local plain: { [string]: boolean } = {}
for _, d in Dungeons.list do
	plain[d.mats[1] ], plain[d.mats[2] ] = true, true
end
local weights: { [string]: number } = {}
local function ownWeight(r: any): number
	local n = 0
	for id, amount in r.mats do
		local maker = makers[id]
		if maker then
			weights[id] = weights[id] or ownWeight(maker) / maker.out.n
			n += weights[id] * amount
		elseif plain[id] then
			n += amount
		end
	end
	return n
end
local function weight(r: any): number
	local n = ownWeight(r)
	for _, piece in r.pieces or {} do
		n += piece.rid and weight(Recipes.get(piece.rid)) * piece.n or 0
	end
	return n
end
Recipes.weight = weight -- how many finds of dungeons go into it, over all steps
local function lighten(r: any)
	local own = ownWeight(r)
	if not r.pieces or own <= 0 then
		return
	end
	local k = math.clamp(1.15 - (weight(r) - own) / own, 0.3, 1)
	for id, n in r.mats do
		r.mats[id] = math.max(math.ceil(n * k), 1)
	end
	r.coins, r.essence = math.floor(r.coins * math.max(k, 0.5)), r.essence and math.floor(r.essence * math.max(k, 0.5))
end

-- reading ----------------------------------------------------------------------------------
-- The whole recipe, or nil.
function Recipes.get(id: any): any
	if type(id) ~= "string" or Recipes.foundOnly(id) then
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
	local r = { id = id, name = def.name, tab = version and "Special" or def.slot, icon = def.icon, color = def.color, rarity = rarity, place = place, unlock = def.dungeon, clears = version and thingClears[id:match("^special%.([%a_]+)%.") ] or not version and def.origin and kindClears(def.origin) or 1, smith = Recipes.SMITH[rarity], mats = mats, coins = coins, essence = essence, out = { item = id, r = rarity }, pieces = piecesFor(id, rarity) }
	lighten(r)
	byId[id] = r
	return r
end

-- a wonder opens together with the last of its pieces
for _, tab in { "Wonder", "Joke" } do
	for _, r in rest[tab] do
		for _, piece in r.pieces or {} do
			local under = Recipes.get(piece.rid)
			if under.unlock == r.unlock then
				r.clears = math.max(r.clears or 1, under.clears or 1)
			end
		end
	end
end

-- the boss relics, from Legendary up: each takes the one below it
for _, r in rest.Relic do
	lighten(r)
end

--[[ Whether a recipe takes one of these things: { [material or item id] = true }. Takes a light entry
	from book(), and does not build the recipe, so the whole book can be searched. ]]
local bills: { [string]: any } = {}
function Recipes.uses(e: any, keys: { [string]: boolean }): boolean
	local r = byId[e.id]
	local mats = r and r.mats
	if not mats then
		local key = e.rarity .. e.place
		bills[key] = bills[key] or bill(e.rarity, e.place)
		mats = bills[key]
	end
	for id in mats do
		if keys[id] then
			return true
		end
	end
	if r then
		for _, piece in r.pieces or {} do
			if keys[piece.id] then
				return true
			end
		end
		return false
	end
	local thing, version = Specials.split(e.id)
	if not version then
		return false
	end
	local brew = BREW[e.rarity]
	local kind = brew and Brews.byKey[version.brew]
	return kind ~= nil and keys[Brews.id(if kind.place <= e.place then kind.key else version.brew2, nil, brew[1])] or GROWS[version.key] ~= nil and keys["special." .. thing.key .. "." .. GROWS[version.key] ] or false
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
				if FOUND.versions[version.key] then
					continue
				end
				local name = version.name .. " " .. thing.name
				table.insert(list, { id = Specials.id(thing, version), name = name, first = version.name, second = thing.name, low = name:lower() .. " " .. thing.slot:lower(), tab = tab, rarity = version.rarity, place = thing.place,
					unlock = Dungeons.list[thing.place].id, clears = thingClears[thing.key], smith = Recipes.SMITH[version.rarity], icon = thing.icon, color = version.color or thing.color, power = version.key,
					mix = (j - i) % #Specials.versions * 1000 + i }) -- the order to show them in, so neighbours differ
			end
		end
	elseif not list then
		list = {}
		for i, d in Dungeons.list do
			for _, origin in Items.originsByDungeon[d.id] do
				local o, clears = Items.origins[origin], kindClears(origin)
				for _, base in Items.basesBySlot[tab] do
					local b = Items.bases[base]
					for _, power in Items.powersBySlot[tab] do
						if FOUND.powers[power] then
							continue
						end
						local id = base .. "." .. origin .. "." .. power
						local rarity = Recipes.rarityOf(id) :: string
						local name = o[1] .. " " .. b[1] .. " " .. Items.powers[power][1]
						table.insert(list, { id = id, name = name, low = name:lower(), tab = tab, rarity = rarity, place = i, unlock = d.id, clears = clears, smith = Recipes.SMITH[rarity], icon = b[3], color = o[5], base = base, power = power })
					end
				end
			end
		end
	end
	books[tab] = list
	return list
end

function Recipes.count(): number
	local versions = 0
	for _, v in Specials.versions do
		versions += FOUND.versions[v.key] and 0 or 1
	end
	local n = #Specials.things * versions
	for _, list in rest do
		n += #list
	end
	for _, slot in Items.slots do
		local powers = 0
		for _, power in Items.powersBySlot[slot] do
			powers += FOUND.powers[power] and 0 or 1
		end
		n += #Items.basesBySlot[slot] * powers * #Dungeons.list * 3
	end
	return n
end

return Recipes
