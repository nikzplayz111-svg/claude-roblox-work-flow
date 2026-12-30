--!strict
-- Categories belong to families. Families drive team synergy, evolution materials and
-- evolution titles. Add a category here, then add its rows to a Roster module.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Categories = {}

Categories.families = {
	Athletics = { name = "Athletics", color = 0xE8743B, material = "trophy_shard", titles = { "All-Star", "Hall of Famer" },
		cats = { "Basketball", "Soccer", "Football", "Baseball", "Hockey", "Tennis" },
		synergy = { [2] = "always: spd 6", [3] = "always: spd 10, crit 5", [5] = "always: spd 16, crit 10, dmg 10" } },
	Media = { name = "Media", color = 0xE84A8A, material = "viral_spark", titles = { "Verified", "Icon" },
		cats = { "Video Makers", "Streamers", "Musicians", "Gamers" },
		synergy = { [2] = "always: regen 12", [3] = "always: regen 20, sp 6", [5] = "always: regen 35, sp 14" } },
	Civic = { name = "Civic", color = 0xE8B83B, material = "iron_badge", titles = { "Veteran", "Paragon" },
		cats = { "Construction", "Chefs", "Scientists", "Police", "Firefighters", "Doctors", "Leaders" },
		synergy = { [2] = "always: hp 7", [3] = "always: hp 11, def 8", [5] = "always: hp 18, def 15, taken -8" } },
	Legends = { name = "Legends", color = 0x8D5BE8, material = "myth_ember", titles = { "Fabled", "Immortal" },
		cats = { "Knights", "Wizards", "Pirates", "Ninjas", "Mythology", "Historical" },
		synergy = { [2] = "always: atk 6, sp 6", [3] = "always: atk 10, sp 10", [5] = "always: atk 16, sp 16, cdmg 20" } },
	Wilds = { name = "Wilds", color = 0x4DB35A, material = "primal_fang", titles = { "Alpha", "Apex" },
		cats = { "Animals", "Monsters", "Explorers" },
		synergy = { [2] = "onkill > self:heal 0.6", [3] = "onkill > self:heal 0.9,spdup 15/5 & always: hp 6", [5] = "onkill > allies:heal 0.5 & always: hp 12, dmg 10" } },
	Future = { name = "Future", color = 0x3BC7E8, material = "quantum_chip", titles = { "Mk II", "Omega" },
		cats = { "Robots", "Astronauts", "Superheroes", "Villains" },
		synergy = { [2] = "always: acc 5, res 10", [3] = "always: dmg 7, res 15", [5] = "always: dmg 14, res 25, taken -6" } },
	Anime = { name = "Anime", color = 0xFF7AB8, material = "viral_spark", titles = { "Season Two", "Final Form" },
		cats = { "Spirit Fighters", "Ninja Academy", "Magical Girls", "Mech Pilots", "Demon Hunters", "Power School", "Magic Guild", "Monster Tamers", "Sky Pirates", "Blade Masters", "Pop Idols", "Yokai" },
		synergy = { [2] = "always: cdmg 12", [3] = "always: cdmg 20, spd 5", [5] = "always: cdmg 35, spd 9, dmg 8" } },
} :: { [string]: any }
Categories.familyOrder = { "Athletics", "Media", "Civic", "Legends", "Wilds", "Future", "Anime" }
-- Categories of their own: no Echoes, no special case weights, and last in every list (Echoes and names depend on the order).
Categories.anime = Categories.families.Anime.cats :: { string }

Categories.order = {} :: { string }
Categories.familyOf = {} :: { [string]: string }
for _, fam in Categories.familyOrder do
	for _, cat in Categories.families[fam].cats do
		if fam ~= "Anime" then
			table.insert(Categories.order, cat)
		end
		Categories.familyOf[cat] = fam
	end
end

-- Real-world jobs. Each is a category too, grouped into fields for browsing, and the fields
-- from CharacterData.Jobs into shelves.
export type Field = { id: string, name: string, family: string, color: number, jobs: { string }, shelf: string? }
Categories.fields = {} :: { Field }
Categories.fieldOf = {} :: { [string]: Field }
Categories.jobs = {} :: { [string]: { parts: { string }, slot: number, place: number, count: number, first: number, field: Field, fact: string? } }
Categories.all = table.clone(Categories.order) -- the core categories, then every job
for f, field in require(script.Parent.Professions) do
	local out: Field = { id = field.id, name = field.name, family = field.family, color = field.color, jobs = {} }
	for line in field.jobs:gmatch("[^\n]+") do
		local parts = line:split("|")
		local job = parts[1]
		assert(not Categories.familyOf[job] and #parts == 7 and #out.jobs < 32, "bad job: " .. line)
		table.insert(out.jobs, job)
		table.insert(Categories.all, job)
		Categories.familyOf[job] = field.family
		Categories.fieldOf[job] = out
		Categories.jobs[job] = { parts = parts, slot = (f - 1) * 32 + #out.jobs - 1, place = #out.jobs, count = Config.PEOPLE_PER_JOB, first = 0, field = out }
	end
	table.insert(Categories.fields, out)
end

--[[ The larger job lists, researched from real occupation indexes. Each line is
		name | how many people | hats | clothes | tools | colours | attack styles | six skill words | fact
	The order here decides people's names, so add new modules at the end. ]]
Categories.shelves = {
	{ id = "history", module = "History", name = "Lost Trades" }, { id = "makers", module = "Makers", name = "Makers" }, { id = "industry", module = "Industry", name = "Heavy Industry" },
	{ id = "land", module = "Land", name = "Land and Sea" }, { id = "science", module = "Science", name = "Science and Medicine" }, { id = "arts", module = "Arts", name = "Arts and Sport" },
	{ id = "civic", module = "Civic", name = "Public Life" }, { id = "world", module = "World", name = "World and Tomorrow" },
} :: { any }
Categories.researched = 0 -- people in these lists
for _, shelf in Categories.shelves do
	shelf.jobs = {}
	for _, field in (require :: any)(script.Parent.Jobs:WaitForChild(shelf.module)) do
		local out: Field = { id = field.id, name = field.name, family = field.family, color = field.color, jobs = {}, shelf = shelf.id }
		shelf.color = shelf.color or field.color
		local people = 0
		for line in field.jobs:gmatch("[^\n]+") do
			local p = line:split("|")
			local job = p[1]
			assert(not Categories.familyOf[job] and #p == 9, "bad job: " .. line)
			table.insert(out.jobs, job)
			table.insert(shelf.jobs, job)
			table.insert(Categories.all, job)
			Categories.familyOf[job] = field.family
			Categories.fieldOf[job] = out
			local count = tonumber(p[2]) :: number
			-- first: people listed before this job, over all lists. within: the same inside the field.
			Categories.jobs[job] = { parts = { job, p[3], p[4], p[5], p[6], p[7], p[8] }, slot = 0, place = #out.jobs, count = count, first = Categories.researched, within = people, field = out, fact = p[9] } :: any
			Categories.researched += count
			people += count
		end
		(out :: any).people = people
		table.insert(Categories.fields, out)
	end
end
table.move(Categories.anime, 1, #Categories.anime, #Categories.all + 1, Categories.all)

return Categories
