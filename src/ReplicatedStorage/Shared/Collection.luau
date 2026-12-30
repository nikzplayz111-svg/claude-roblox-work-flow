--!strict
--[[
	Collection bonuses: a finished set (every hero of one category found, and its reward
	claimed in the Book) makes your whole team better for good.
	The thirty core categories and the twelve anime ones each have a perk of their own. Every job adds to the bonus of
	its family, more for bigger jobs, up to a limit.
	They count in dungeons, the infinity dungeon, raids and boss fights, not in duels.
]]
local RS = game:GetService("ReplicatedStorage")
local Ability = require(RS.AbilityData.Ability)
local Describe = require(RS.AbilityData.Describe)
local Categories = require(RS.CharacterData.Categories)

local Collection = {}

Collection.perks = {
	Basketball = { "Full Court", "always: spd 2" }, Soccer = { "Home Crowd", "early: dmg 5" }, Football = { "Goal Line", "always: def 4" },
	Baseball = { "Extra Innings", "late: dmg 6" }, Hockey = { "Power Play", "crowd: dmg 4" }, Tennis = { "Match Point", "vslow: dmg 5" },
	["Video Makers"] = { "Monetized", "always: coins 6" }, Streamers = { "Loyal Chat", "always: regen 4" }, Musicians = { "Good Rhythm", "always: spd 2" }, Gamers = { "Practice Mode", "always: xp 6" },
	Construction = { "Solid Ground", "always: hp 3" }, Chefs = { "Home Cooking", "always: heal 5" }, Scientists = { "Peer Review", "always: sp 3" }, Police = { "Backup", "perally: dmg 1" },
	Firefighters = { "Fireproof", "always: taken -2" }, Doctors = { "House Call", "always: heal 5" }, Leaders = { "Treasury", "always: coins 6" },
	Knights = { "The Oath", "always: def 4" }, Wizards = { "Old Magic", "always: sp 3" }, Pirates = { "Plunder", "always: loot 4" }, Ninjas = { "Quick Hands", "always: crit 2" },
	Mythology = { "Blessed", "always: atk 2, sp 2" }, Historical = { "Lessons Learned", "always: xp 6" },
	Animals = { "The Pack", "perally: dmg 1" }, Monsters = { "Fear Itself", "vsstrong: dmg 4" }, Explorers = { "Keen Eye", "always: loot 4" },
	Robots = { "Steel Plating", "always: res 5" }, Astronauts = { "Zero Gravity", "always: eva 1" }, Superheroes = { "Never Give Up", "lowhp: taken -5" }, Villains = { "Cruelty", "vsdebuff: dmg 4" },
	["Spirit Fighters"] = { "Training Arc", "always: atk 3" }, ["Ninja Academy"] = { "Graduation Day", "early: spd 4" }, ["Magical Girls"] = { "Power of Love", "always: regen 4" },
	["Mech Pilots"] = { "Spare Armour", "always: def 4" }, ["Demon Hunters"] = { "Until Dawn", "vsboss: dmg 4" }, ["Power School"] = { "Class President", "always: sp 3" },
	["Magic Guild"] = { "Open Library", "always: xp 6" }, ["Monster Tamers"] = { "Good Company", "perally: dmg 1" }, ["Sky Pirates"] = { "Sky Treasure", "always: coins 6" },
	["Blade Masters"] = { "Sharp Edge", "always: cdmg 5" }, ["Pop Idols"] = { "Fan Club", "always: spd 2" }, Yokai = { "Lucky Lantern", "always: loot 4" },
} :: { [string]: { string } }

Collection.LIMIT = 30 -- percent per family, from jobs
Collection.families = {
	Athletics = { stat = "atk", name = "Attack" }, Media = { stat = "coins", name = "coins found" }, Civic = { stat = "hp", name = "HP" },
	Legends = { stat = "sp", name = "Skill Power" }, Wilds = { stat = "def", name = "Defense" }, Future = { stat = "xp", name = "XP gained" },
} :: { [string]: any }

-- Percent for a finished job with so many people.
function Collection.worth(people: number): number
	return people >= 30 and 2 or people >= 16 and 1.5 or people >= 10 and 1 or people >= 5 and 0.5 or 0.3
end

local function percent(n: number): string
	return "+" .. (math.abs(n - math.round(n)) < 0.05 and tostring(math.round(n)) or string.format("%.1f", n)) .. "%"
end
Collection.percent = percent

-- What finishing a category is worth: { name, text }.
function Collection.bonus(cat: string): { name: string, text: string }
	local perk = Collection.perks[cat]
	if perk then
		return { name = perk[1], text = Describe.hooks(Ability.parseHooks(perk[2])) }
	end
	local job = Categories.jobs[cat]
	return { name = "Team bonus", text = percent(Collection.worth(job and job.count or 1)) .. " " .. Collection.families[Categories.familyOf[cat]].name .. "." }
end

--[[ Everything a profile's finished sets give: { sets, perks = { { cat, name, text } },
	families = { [key] = percent } }. claimed: the profile's claimed rewards. ]]
function Collection.total(claimed: { [string]: boolean }): any
	local out: any = { sets = 0, perks = {}, families = {} }
	for id in claimed do
		local cat = id:match("^cat:(.+)$")
		local family = cat and Categories.familyOf[cat]
		if family then
			out.sets += 1
			if Collection.perks[cat] then
				table.insert(out.perks, { cat = cat, name = Collection.perks[cat][1], text = Collection.bonus(cat).text })
			elseif Categories.jobs[cat] then
				out.families[family] = math.min((out.families[family] or 0) + Collection.worth(Categories.jobs[cat].count), Collection.LIMIT)
			end
		end
	end
	table.sort(out.perks, function(a, b)
		return a.cat < b.cat
	end)
	return out
end

-- The same as hooks for a fight, one per condition. Always a new list.
function Collection.hooks(claimed: { [string]: boolean }): { any }
	local total = Collection.total(claimed)
	local by: { [string]: { [string]: number } } = {}
	local function add(when: string, stat: string, n: number)
		by[when] = by[when] or {}
		by[when][stat] = (by[when][stat] or 0) + n
	end
	for _, perk in total.perks do
		for _, h in Ability.parseHooks(Collection.perks[perk.cat][2]) do
			for stat, n in h.mods or {} do
				add(h.when :: string, stat, n)
			end
		end
	end
	for family, n in total.families do
		add("always", Collection.families[family].stat, n)
	end
	local out = {}
	for when, mods in by do
		table.insert(out, { kind = "static", when = when, mods = mods })
	end
	return out
end

return Collection
