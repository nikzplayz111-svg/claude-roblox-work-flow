--!strict
-- Cases. Odds shown to players come from Cases.odds, the same table the server rolls on.
local RS = game:GetService("ReplicatedStorage")
local Characters = require(RS.CharacterData.Characters)
local Categories = require(RS.CharacterData.Categories)
local Rarity = require(RS.Shared.Rarity)
local Config = require(RS.Shared.Config)

local Cases = {}

local function weights(c: number, u: number, r: number, e: number, l: number, m: number, d: number, ce: number, t: number, s: number)
	return { Common = c, Uncommon = u, Rare = r, Epic = e, Legendary = l, Mythic = m, Divine = d, Celestial = ce, Transcendent = t, Secret = s }
end
local BASIC = weights(46, 29, 15.5, 6.5, 2.3, 0.5, 0.15, 0.04, 0.008, 0.002)
local FINE = weights(30, 30, 22, 11.5, 4.8, 1.2, 0.36, 0.11, 0.024, 0.006)
local GRAND = weights(0, 24, 36, 25, 11, 2.8, 0.85, 0.27, 0.06, 0.02)
local SECRET = weights(0, 0, 34, 38, 19, 6, 2, 0.75, 0.18, 0.07)

-- unlock = dungeon id that must be cleared once
Cases.list = {
	{ id = "sports", name = "Sports Case", cats = Categories.families.Athletics.cats, currency = "coins", price = 100, weights = BASIC, color = 0xE8743B, icon = "basketball", desc = "Six sports, one very crowded locker room." },
	{ id = "internet", name = "Internet Legends Case", cats = Categories.families.Media.cats, currency = "coins", price = 100, weights = BASIC, color = 0xE84A8A, icon = "camera", desc = "Creators, streamers, musicians and people who are good at games." },
	{ id = "construction", name = "Construction Case", cats = { "Construction", "Firefighters", "Police", "Chefs" }, currency = "coins", price = 100, weights = BASIC, color = 0xE8B83B, icon = "hammer", desc = "The people who actually keep the city standing." },
	{ id = "fantasy", name = "Fantasy Case", cats = { "Knights", "Wizards", "Pirates", "Ninjas" }, currency = "coins", price = 260, weights = FINE, color = 0x8D5BE8, icon = "sword", unlock = "forest", desc = "Steel, spells, ships and silence." },
	{ id = "civic", name = "Bright Minds Case", cats = { "Scientists", "Doctors", "Leaders" }, currency = "coins", price = 260, weights = FINE, color = 0x4CC97B, icon = "flask", unlock = "castle", desc = "Lab coats, stethoscopes and strong opinions." },
	{ id = "dungeon", name = "Dungeon Case", cats = { "Animals", "Monsters", "Explorers" }, currency = "tokens", price = 6, weights = FINE, color = 0x4DB35A, icon = "torch", unlock = "forest", desc = "Things found below, and the people who found them." },
	{ id = "mythology", name = "Mythology Case", cats = { "Mythology", "Historical" }, currency = "coins", price = 700, weights = GRAND, color = 0xFFC13B, icon = "trident", unlock = "crypt", desc = "Old stories with fresh legs. No Commons." },
	{ id = "cosmic", name = "Cosmic Case", cats = Categories.families.Future.cats, currency = "coins", price = 900, weights = GRAND, color = 0x3BC7E8, icon = "star", unlock = "desert", desc = "Robots, rockets, capes and grudges. No Commons." },
	{ id = "everyone", name = "Everyone Case", cats = Categories.all, currency = "coins", price = 150, weights = BASIC, color = 0x7F8CA8, icon = "team", desc = "Anyone at all, from any job or category in the game." },
	{ id = "secret", name = "Secret Case", cats = Categories.all, currency = "gems", price = 60, weights = SECRET, color = 0xF4F4F4, icon = "key", unlock = "frozen", desc = "Every category. Rare or better." },
} :: { any }

-- One case per field of work, placed after the first three.
local FIELDS: { [string]: { any } } = {
	trades = { "Building Trades Case", 100, BASIC, "hammer", nil, "Bricks, pipes, paint and very early mornings." },
	food = { "Food and Drink Case", 100, BASIC, "cup", nil, "Bakers, baristas, butchers and one harsh critic." },
	schools = { "Schools Case", 100, BASIC, "book", nil, "Teachers, librarians and everyone who keeps a town kind." },
	farms = { "Outdoors Case", 100, BASIC, "wood", nil, "Fields, forests, boats and a lot of animals." },
	transport = { "Travel Case", 100, BASIC, "compass", nil, "Planes, trains, taxis and the people at the wheel." },
	health = { "Healthcare Case", 260, FINE, "heart", "forest", "From the ambulance to the operating room." },
	safety = { "Public Safety Case", 260, FINE, "badge", "forest", "Lifeguards, detectives, sailors and storm chasers." },
	fitness = { "Fitness Case", 260, FINE, "trophy", "forest", "Boxers, skaters, swimmers and one strict referee." },
	stage = { "Showbiz Case", 260, FINE, "camera", "castle", "Actors, clowns, stylists and people on the air." },
	arts = { "Old Crafts Case", 260, FINE, "amulet", "castle", "Painters, potters, poets and patient hands." },
	business = { "Business Case", 260, FINE, "scroll", "castle", "Judges, bankers, shopkeepers and fine print." },
	science = { "Science Case", 260, FINE, "flask", "crypt", "Volcanoes, fossils, black holes and the deep sea." },
	industry = { "Industry Case", 260, FINE, "gear", "crypt", "Miners, mechanics, shipbuilders and hot steel." },
	tech = { "Technology Case", 260, FINE, "battery", "crypt", "Programmers, hackers, drones and too much coffee." },
}
for i, field in Categories.fields do
	if field.shelf then
		continue
	end
	local f = FIELDS[field.id]
	assert(f, "no case for field " .. field.id)
	table.insert(Cases.list, 3 + i, { id = "job_" .. field.id, name = f[1], cats = field.jobs, currency = "coins", price = f[2], weights = f[3], color = field.color, icon = f[4], unlock = f[5], desc = f[6] })
end

-- One case per shelf of researched jobs, after those.
local SHELVES: { [string]: { any } } = {
	history = { "Lost Trades Case", 100, BASIC, "lantern", nil, "Knocker-uppers, link boys and jobs nobody has done for a century." },
	land = { "Land and Sea Case", 100, BASIC, "shell", nil, "Seaweed farmers, reindeer herders, cheese agers and truffle hunters." },
	makers = { "Makers Case", 100, BASIC, "hammer", nil, "Glass, bells, felt, soap, chocolate: somebody makes all of it." },
	civic = { "Public Life Case", 100, BASIC, "bell", nil, "Lighthouse inspectors, court ushers, stamp cutters and sign readers." },
	arts = { "Arts and Sport Case", 260, FINE, "mask", "forest", "Foley artists, fire eaters, luthiers and pit crews." },
	industry = { "Heavy Industry Case", 260, FINE, "gear", "castle", "Tugboats, tunnels, blast furnaces and wind farms." },
	science = { "Science and Medicine Case", 260, FINE, "flask", "castle", "Ice corers, prosthetists, map makers and people who dig carefully." },
	world = { "World and Tomorrow Case", 260, FINE, "compass", "crypt", "Street trades from every continent, and jobs invented last week." },
}
for i, shelf in Categories.shelves do
	local f = SHELVES[shelf.id]
	assert(f, "no case for shelf " .. shelf.id)
	table.insert(Cases.list, 17 + i, { id = "shelf_" .. shelf.id, name = f[1], cats = shelf.jobs, currency = "coins", price = f[2], weights = f[3], color = shelf.color, icon = f[4], unlock = f[5], desc = f[6] })
end

-- Famous people only: no Echoes. It stands right after the first three.
table.insert(Cases.list, 4, { id = "history", name = "History Case", cats = { "Historical" }, only = "authored", fresh = true, currency = "coins", price = 260, weights = FINE, color = 0xC23B4E, icon = "crown", desc = "Napoleon, Cleopatra, Alexander the Great and many more real people from the past." })

table.insert(Cases.list, 5, { id = "anime", name = "Anime Case", cats = Categories.anime, fresh = true, currency = "coins", price = 260, weights = FINE, color = 0xFF7AB8, icon = "star", desc = "600 heroes in anime style: ninjas, mech pilots, magical girls, demon hunters and more." })

Cases.byId = {} :: { [string]: any }
Cases.pools = {} :: { [string]: { [string]: { string } } }

for i, case in Cases.list do
	case.i = i
	Cases.byId[case.id] = case
	local pool: { [string]: { string } } = {}
	for _, cat in case.cats do
		for _, def in Characters.byCategory[cat] or {} do
			if not case.only or case.only == def.source then
				pool[def.rarity] = pool[def.rarity] or {}
				table.insert(pool[def.rarity], def.id)
			end
		end
	end
	Cases.pools[case.id] = pool
	case.has = {}
	for _, cat in case.cats do
		case.has[cat] = true
	end
end

-- Whether a case can give this hero.
function Cases.contains(case: any, def: any): boolean
	return case.has[def.category] == true and case.weights[def.rarity] > 0 and (not case.only or case.only == def.source)
end

-- Exact chance per rarity, in percent. Rarities with no characters in the pool are
-- removed and the rest rescaled, so the list always sums to 100.
function Cases.odds(caseId: string): { { rarity: string, chance: number, count: number } }
	local case, pool = Cases.byId[caseId], Cases.pools[caseId]
	local total = 0
	for _, r in Rarity.order do
		if pool[r] then
			total += case.weights[r]
		end
	end
	local out = {}
	for _, r in Rarity.order do
		if pool[r] and case.weights[r] > 0 then
			table.insert(out, { rarity = r, chance = case.weights[r] / total * 100, count = #pool[r] })
		end
	end
	return out
end

function Cases.roll(caseId: string, rng: Random, pity: boolean): string
	local odds = Cases.odds(caseId)
	if pity then
		local high = {}
		for _, o in odds do
			if Rarity.index(o.rarity) >= 4 then
				table.insert(high, o)
			end
		end
		if #high > 0 then
			odds = high
		end
	end
	local total = 0
	for _, o in odds do
		total += o.chance
	end
	local r = rng:NextNumber() * total
	local picked = odds[1].rarity
	for _, o in odds do
		r -= o.chance
		if r < 0 then
			picked = o.rarity
			break
		end
	end
	local pool = Cases.pools[caseId][picked]
	return pool[rng:NextInteger(1, #pool)]
end

function Cases.isUnlocked(cleared: { [string]: number }, caseId: string): boolean
	local case = Cases.byId[caseId]
	return case ~= nil and (case.unlock == nil or (cleared[case.unlock] or 0) >= 1)
end

Cases.pityText = "An Epic or better is guaranteed within " .. Config.PITY_LIMIT .. " openings."

return Cases
