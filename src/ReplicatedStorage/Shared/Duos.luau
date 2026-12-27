--!strict
--[[
	Hero pairs: two heroes who belong together fight as a pair and share a team-up attack.
	Each side is a list of categories; "@id" stands for every job in that field.

	A row: id | name | what one is | who counts | what the other is | who counts | effects | vfx | colour | what they shout
	In effects, X is damage from whichever is higher, ATK or SKILL POWER. Both heroes apply it.
]]
local RS = game:GetService("ReplicatedStorage")
local Ability = require(RS.AbilityData.Ability)
local Describe = require(RS.AbilityData.Describe)
local Categories = require(RS.CharacterData.Categories)

local Duos = { list = {} :: { any }, byId = {} :: { [string]: any }, errors = {} :: { string } }

Duos.EVERY = 15 -- seconds between team-ups of one pair
Duos.FIRST = 7
Duos.PER_TEAM = 2 -- pairs active at once

local ROWS = [[
dinner|Order Up!|Cook|Chefs,Pizza Maker,Sushi Chef,Bread Baker,Cake Decorator,@land_kitchen|Server|Waiter,Barista,Dishwasher,Food Critic,@civic_lodge|all:X 0.8,burn 0.12/4;allies:heal 0.4|fire|F0833A|Dinner is served!
codered|Code Red|Firefighter|Firefighters,Fire Investigator,@civic_rescue|Medic|Doctors,Emergency Nurse,Ambulance Driver,Anesthetist,Emergency Dispatcher,@science_ward|all:X 0.7,slow 25/4;allies:heal 0.6|water|4FA4F7|Help is here!
caught|Caught Red-Handed|Police|Police,@safety|Court|Judge,Prosecutor,Defense Lawyer,@civic_court|strong:X 2.2,stun 1,sunder 30/6|slam|5B8DEF|Case closed!
halftime|Halftime Show|Athlete|Basketball,Soccer,Football,Baseball,Hockey,Tennis,@arts_athletes|Coach or referee|Referee,Sports Commentator,Personal Trainer,Gym Teacher,@arts_crew|rand*4:X 0.75;allies:spdup 20/6|ball|E8743B|Go team, go!
encore|Encore|Musician|Musicians,Trumpet Player,@arts_players|Instrument maker or conductor|Orchestra Conductor,@arts_makers,@makers_toys|all:X 0.8,silence 1.2;allies:regenup 40/6|note|E84A8A|One more time!
viral|Going Viral|Creator|Video Makers,Streamers,Live Streamer|Gamer|Gamers,Esports Player,Game Designer,@world_play|all:X 0.9,weaken 20/5|star|FF6BC8|Smash that button!
blueprint|To the Blueprint|Builder|Construction,Bricklayer,Crane Driver,@industry_build,@trades|Engineer or architect|Architect,Civil Engineer,@science_engine|splash:X 1.5,stun 0.8|slam|E8B83B|Measure twice!
decree|Royal Decree|Ruler|Leaders,@civic_state,@history_court|Knight|Knights,Squire|all:X 0.7;allies:defup 35/6,atkup 20/6|shield|F2BE2E|For the crown!
vanish|Now You See Us|Wizard|Wizards,Stage Magician|Ninja|Ninjas|weak:X 2.4,exec 50;allies:evaup 15/5|smoke|9B4DCA|Behind you!
treasure|X Marks the Spot|Sailor|Pirates,Ship Captain,@industry_sea|Explorer|Explorers,Archaeologist,@science_map,@science_dig|all:X 0.9,mark 20/6|coin|F2BE2E|Dig here!
friends|Best Friends|Animal|Animals|Animal keeper|Vet,Zookeeper,Dog Trainer,Horse Trainer,Horse Jockey,Shepherd,@land_care,@land_herd|rand*5:X 0.6,bleed 0.1/4|slash|C98F55|Good boy!
legends|Old Legends|Monster|Monsters|Myth|Mythology|all:X 1,poison 0.15/5|hex|7A4FD0|Run while you can!
history|History Repeats|Figure from history|Historical|Historian|History Teacher,Librarian,Paleontologist,@science_dig,@schools|all:X 0.9,silence 1.5|arcane|C9A27A|We wrote the book!
liftoff|Lift-Off|Astronaut|Astronauts|Ground crew|Robots,Aerospace Engineer,Astrophysicist,@industry_sky,@world_orbit|splash:X 1.5,knock 3|beam|6DB9F2|Three, two, one!
nemesis|Best Enemies|Superhero|Superheroes|Villain|Villains|strong:X 2.7|star|E0506A|Just this once!
eureka|Eureka!|Scientist|Scientists,@science,@science_bench|Machine or its maker|Robots,Robot Designer,@world_lab|all:X 0.9,freeze 0.8|storm|3BC7E8|It is alive!
quiz|Pop Quiz|Teacher|@schools,@civic_class|Book person|Librarian,Novelist,Bookbinder,@makers_paper,@arts_studio|all:X 0.8,blind 25/5|leaves|74DB74|Pencils down!
takeoff|Cleared for Takeoff|Pilot|Airline Pilot,Stunt Pilot,Bush Pilot,Astronauts,@industry_sky|Air crew|Flight Attendant,Air Traffic Controller,Travel Agent,Tour Guide,@transport|all:X 0.8,knock 2;allies:spdup 20/6|beam|9FC4FF|Seatbelts on!
aboard|All Aboard|Railway worker|Train Driver,@industry_rail,@history_road|Conductor or post|Train Conductor,Mail Carrier,@civic_post|all:X 0.9,knock 3|smoke|8E99B0|Mind the gap!
pitstop|Pit Stop|Driver|Race Car Driver,Truck Driver,Taxi Driver,Bike Courier,@industry_road|Mechanic|Mechanic,@industry_fix|splash:X 1.3;allies:spdup 30/6|fire|D83A3A|Four new tires!
farmfresh|Farm Fresh|Farmer|@farms,@land_field,@land_herd,@land_orchard|Food maker|Butcher Shop Owner,Cheesemaker,Chefs,@land_larder,@makers_food,@food|all:X 0.5;allies:heal 0.7,atkup 15/6|leaves|8FD14F|Straight from the field!
bigtop|Under the Big Top|Circus star|Circus Clown,Acrobat,Ringmaster,@arts_ring|Show person|Stage Magician,Stunt Performer,@arts_stage,@stage|rand*5:X 0.62,burn 0.1/3|fire|E0506A|Ladies and gentlemen!
action|Lights, Camera, Action|Film crew|Film Director,@arts_screen,@history_reel|Performer|Stage Actor,Stunt Performer,Makeup Artist,Stand-Up Comedian,Superheroes|all:X 0.9,blind 25/4|beam|FFE55A|And... cut!
takeover|Hostile Takeover|Money person|Banker,Accountant,Stockbroker,@business,@civic_money|Office or shop|Office Secretary,Auctioneer,@civic_shop,@civic_post|strong:X 2,drain 40|coin|F2BE2E|You are fired!
breach|Total Breach|Coder|Programmer,Security Hacker,@tech|Data expert|Data Scientist,Robots,@world_code|all:X 0.9,silence 2|storm|74DB74|We are in!
catch|Catch of the Day|Fisher|Fisherman,@land_shore,@industry_sea|Fish seller or cook|Fishmonger,Sushi Chef,@land_larder,Chefs|all:X 0.8,slow 30/5|water|3FB8C9|Reel it in!
forged|Forged in Fire|Smith|Blacksmith's Heir,@makers_metal|Warrior or weapon maker|Knights,Bowyer,Fletcher,@history_guild|splash:X 1.2,burn 0.15/4;allies:atkup 25/6|fire|F0833A|Strike while it is hot!
deepdig|Deep Dig|Miner|Coal Miner,Gold Prospector,@industry_mine,@history_pit|Rock expert|Volcanologist,Jeweler,Paleontologist,@science_earth,@makers_fine|splash:X 1.5,sunder 30/6|slam|A08A6C|Fire in the hole!
timber|Timber!|Forest worker|Lumberjack,Forester,@land_forest,@history_field|Woodworker|Carpenter,@makers_wood|splash:X 1.6,stun 0.8|leaves|5FA35A|Look out below!
runway|Runway Ready|Clothes maker|Fashion Designer,Tailor,Weaver,@makers_thread,@history_mill|Style star|Fashion Model,Photographer,Makeup Artist,@arts_studio|all:X 0.8,weaken 25/5|star|FF8AE2|Strike a pose!
beach|Beach Rescue|Lifesaver|Lifeguard,Coast Guard Officer,Rescue Swimmer|Water sport|Surfer,Swimmer,Marine Biologist,@land_shore|all:X 0.8,knock 2;allies:heal 0.4|water|5FD0F5|Surf's up!
best|Personal Best|Fighter or lifter|Boxer,Wrestler,@fitness|Trainer|Personal Trainer,Yoga Instructor,Physical Therapist,Referee,@arts_crew|strong:X 2.3,leech 30|slam|D83A3A|One more rep!
sayaah|Say Aah|Dentist or therapist|Dentist,@science_clinic|Care team|Pharmacy Clerk,Family Doctor,Emergency Nurse,@health|all:X 0.5,poison 0.12/4;allies:shield 0.6|heal|A8F0C8|Open wide!
playtime|Playtime|Toy maker|@makers_toys|Playmate|Kindergarten Teacher,Gamers,Game Designer,@civic_class|rand*5:X 0.62|star|FF8A5C|My turn!
masterpiece|Masterpiece|Artist|Portrait Painter,Sculptor,@arts|Studio maker|Photographer,Jeweler,@arts_studio,@makers_clay|all:X 0.8;allies:critup 15/6|arcane|B36BF2|Do not touch the art!
surge|Power Surge|Electrician|Electrician's Mate,@industry_power|Machine or factory|Robots,Factory Worker,@industry,@world_orbit|rand*5:X 0.62,stun 0.3|storm|FFE55A|Watts up!
street|Street Party|Street seller|@world_street,@history_street|Entertainer|Musicians,Breakdancer,Circus Clown,@arts_players,@arts_ring|all:X 0.8;allies:spdup 20/6,regenup 25/6|note|FFB23E|Dance!
tour|World Tour|Traveler|Tour Guide,@world_routes,@transport,Explorers|Local maker|@world_workshop,@world_land|all:X 0.8,mark 15/6;allies:evaup 10/6|portal|3FB8C9|Next stop: you!
makeover|Home Makeover|Handy person|House Painter,Plumber,Glazier,Tiler,@trades|Host or shop|Estate Agent,@civic_lodge,@civic_shop|all:X 0.5;allies:shield 0.7|shield|C98F55|Mind the wet paint!
butler|The Butler Did It|Detective|Private Detective,Digital Forensics Analyst,Store Detective,Police|Suspect|Butler,Hotel Doorman,Novelist,@civic_lodge|weak:X 2.1,mark 30/6|hex|7D8AA8|I knew it!
greenthumb|Green Thumb|Gardener|Gardener,Florist,Beekeeper,@land_orchard|Plant expert|Botanist,Zoologist,Entomologist,@science_life|all:X 0.7,poison 0.12/5,root 1|venom|74DB74|It is alive and hungry!
]]

local function sideOf(id: string, text: string): { [string]: boolean }
	local set = {}
	for name in text:gmatch("[^,]+") do
		if name:sub(1, 1) == "@" then
			local found = false
			for _, field in Categories.fields do
				if field.id == name:sub(2) then
					found = true
					for _, job in field.jobs do
						set[job] = true
					end
				end
			end
			if not found then
				table.insert(Duos.errors, id .. ": no field " .. name)
			end
		elseif Categories.familyOf[name] then
			set[name] = true
		else
			table.insert(Duos.errors, id .. ": no category " .. name)
		end
	end
	return set
end

for line in ROWS:gmatch("[^\n]+") do
	local f = line:split("|")
	assert(#f == 10, "bad pair: " .. line)
	local duo = {
		i = #Duos.list + 1, id = f[1], name = f[2], who = { f[3], f[5] }, sides = { sideOf(f[1], f[4]), sideOf(f[1], f[6]) },
		segs = { dmg = Ability.parse((f[7]:gsub("X", "dmg"))), mag = Ability.parse((f[7]:gsub("X", "mag"))) },
		vfx = f[8], color = tonumber(f[9], 16) :: number, shout = f[10], cd = Duos.EVERY, first = Duos.FIRST,
	}
	duo.text = Describe.effects(duo.segs.dmg):gsub("ATK damage", "damage"):gsub(" SP%f[%A]", " Skill Power")
	table.insert(Duos.list, duo)
	Duos.byId[duo.id] = duo
end

-- Can these two be this pair? 1 when a is the first half, 2 when b is.
function Duos.fits(duo: any, a: string, b: string): number?
	if duo.sides[1][a] and duo.sides[2][b] then
		return 1
	elseif duo.sides[1][b] and duo.sides[2][a] then
		return 2
	end
	return nil
end

-- The pairs in a team. Everyone is in one pair at most. Returns { { duo, a, b } }, a and b
-- being places in the list (which may have gaps, marked false).
function Duos.find(defs: { any }): { any }
	local out, used = {}, {}
	for _, duo in Duos.list do
		for a = 1, #defs do
			for b = a + 1, #defs do
				if #out < Duos.PER_TEAM and defs[a] and defs[b] and not used[a] and not used[b] then
					local way = Duos.fits(duo, defs[a].category, defs[b].category)
					if way then
						used[a], used[b] = true, true
						table.insert(out, { duo = duo, a = way == 1 and a or b, b = way == 1 and b or a })
					end
				end
			end
		end
	end
	return out
end

-- Every pair a category belongs to: { { duo, side } }.
local of: { [string]: { any } } = {}
function Duos.of(category: string): { any }
	local known = of[category]
	if not known then
		known = {}
		for _, duo in Duos.list do
			for side = 1, 2 do
				if duo.sides[side][category] then
					table.insert(known, { duo = duo, side = side })
					break
				end
			end
		end
		of[category] = known
	end
	return known
end

return Duos
