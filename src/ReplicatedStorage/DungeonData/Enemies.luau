--!strict
--[[
	Enemies and bosses use the same ability language as characters.
	key = { name, look, multipliers "hp atk def spd", attack style, skill, hooks, ai }
	ai: brute (nearest), hunter (weakest), caster (area), guard (protects), mender (heals)
	Bosses add phases: { hpFraction, title, effects cast once, buff hooks from then on }
]]
local RS = game:GetService("ReplicatedStorage")
local Ability = require(RS.AbilityData.Ability)

local rows: { [string]: { any } } = {
	-- Forgotten Forest
	mossling = { "Mossling", "beast=slime c=green/lime", "0.9 0.9 0.8 90", "smash", "Sticky Spores|9|enemy:dmg 1,slow 20/3", "", "brute" },
	thorn_wolf = { "Thorn Wolf", "beast=wolf c=olive/lime", "0.8 1.1 0.7 118", "bite", "Lunge|7|weak:leap,dmg 1.4", "", "hunter" },
	capspitter = { "Capspitter", "beast=frog c=red/white", "0.7 1 0.6 95", "orb", "Spore Cough|8|splash:mag 0.6,poison 0.12/4", "", "caster" },
	grove_shaman = { "Grove Shaman", "s4 hair=braids:olive hat=feather top=robe legs=robe held=staff c=green/brown", "0.85 0.8 0.8 92", "leaf", "Regrowth|9|ally:heal 1.4", "", "mender" },
	bark_brute = { "Bark Brute", "beast=treant c=brown/olive", "2.6 1.2 1.4 82", "smash", "Root Slam|9|splash:dmg 1.2,root 1.2", "onhurt cd3 > self:sdef 4/8", "brute" },
	-- Ancient Castle
	rust_knight = { "Rust Knight", "s2 hat=knight top=armor held=sword c=rust/slate", "1.1 1 1.2 88", "slash", "Shield Up|10|self:shield 1.4", "", "guard" },
	crossbow_guard = { "Crossbow Guard", "s3 hair=short:black hat=hood top=tunic held=bow c=navy/silver", "0.75 1.15 0.7 96", "arrow", "Pinning Bolt|8|far:dmg 1.4,root 1.2", "", "hunter" },
	stone_gargoyle = { "Stone Gargoyle", "beast=bat c=slate/silver", "0.9 1 1.4 104", "claw", "Dive|8|weak:leap,dmg 1.3,sunder 15/4", "", "hunter" },
	court_hexer = { "Court Hexer", "s1 hair=long:white hat=crown top=robe legs=robe held=wand c=purple/gold", "0.75 1.05 0.7 94", "orb", "Royal Curse|9|all:mag 0.45,weaken 12/4", "", "caster" },
	portcullis = { "Living Portcullis", "beast=golem c=slate/amber", "2.9 1.1 1.8 76", "smash", "Lockdown|10|all:taunt 3; self:guard 30/4", "", "guard" },
	-- Haunted Crypt
	bone_soldier = { "Bone Soldier", "beast=skeleton c=cream/rust", "0.95 1.05 0.9 98", "slash", "Rattle|9|splash:dmg 0.8,weaken 12/4", "onlow > self:shield 1", "brute" },
	weeping_shade = { "Weeping Shade", "beast=ghost c=sky/white", "0.7 1.1 0.4 108", "orb", "Wail|9|all:mag 0.4,silence 1.5", "", "caster" },
	crypt_spider = { "Crypt Spider", "beast=spider c=black/crimson", "0.75 1.05 0.7 120", "bite", "Venom Bite|7|enemy:dmg 1,poison 0.2/4", "", "hunter" },
	candle_monk = { "Candle Monk", "s1 hat=hood top=robe legs=robe held=torch c=brown/amber", "0.85 0.8 0.8 92", "flame", "Last Rites|9|allies:heal 0.7", "", "mender" },
	tomb_warden = { "Tomb Warden", "beast=golem c=olive/sky", "2.8 1.25 1.4 84", "smash", "Bury|10|enemy:dmg 1.9,stun 1.2", "onallydeath > self:satk 10/6", "brute" },
	-- Desert Ruins
	dune_raider = { "Dune Raider", "s4 hat=bandana face=mask top=vest held=cutlass c=tan/crimson", "0.9 1.15 0.8 112", "slash", "Sand Slash|7|enemy:dmg 1.2,blind 20/3", "", "brute" },
	scarab_guard = { "Scarab Guard", "beast=turtle c=teal/gold", "1.2 0.9 1.7 84", "smash", "Shell Turn|9|self:thorns 30/5,shield 1.2", "", "guard" },
	sand_viper = { "Sand Viper", "beast=snake c=amber/brown", "0.7 1.2 0.6 124", "bite", "Neurotoxin|8|weak:dmg 0.9,poison 0.22/4", "", "hunter" },
	sun_priest = { "Sun Priest", "s5 hat=mitre top=robe legs=robe held=orb c=gold/orange", "0.8 1.05 0.8 94", "flame", "Noon|9|all:mag 0.4,burn 0.12/4", "", "caster" },
	obelisk = { "Walking Obelisk", "beast=crystal c=amber/teal", "2.7 1.3 1.5 86", "laser", "Solar Beam|9|enemy:mag 2,sunder 20/4", "", "caster" },
	-- Frozen Kingdom
	ice_imp = { "Ice Imp", "beast=bat c=cyan/white", "0.75 1.1 0.7 118", "ice", "Snowball|7|enemy:mag 1.1,slow 20/3", "", "brute" },
	frost_wolf = { "Frost Wolf", "beast=wolf c=white/cyan", "0.9 1.2 0.8 122", "bite", "Pack Hunt|8|weak:leap,dmg 1.3,bleed 0.15/4", "perally: dmg 3", "hunter" },
	snow_witch = { "Snow Witch", "s1 hair=long:white hat=wizard top=robe legs=robe held=staff c=sky/white", "0.8 1.1 0.8 96", "ice", "Cold Snap|10|rand*2:mag 0.6,freeze 0.9", "", "caster" },
	glacier_knight = { "Glacier Knight", "s2 hat=knight top=armor held=shield c=cyan/navy", "1.3 0.95 1.6 84", "slash", "Ice Wall|10|allies:shield 0.8", "", "guard" },
	yeti = { "Yeti", "beast=bear c=white/sky", "3 1.35 1.3 92", "claw", "Avalanche|10|all:dmg 0.8,slow 25/3", "lowhp: spd 25", "brute" },
	-- Lava Caverns
	ember_slime = { "Ember Slime", "beast=slime c=orange/yellow", "1 1.05 0.8 92", "flame", "Splutter|8|splash:mag 0.7,burn 0.14/3", "", "brute" },
	ash_bat = { "Ash Bat", "beast=bat c=black/red", "0.7 1.2 0.6 128", "bite", "Drink Deep|7|weak:dmg 1.2,leech 60", "", "hunter" },
	lava_mage = { "Lava Mage", "s6 hair=mohawk:orange top=robe legs=robe held=orb c=crimson/orange", "0.8 1.2 0.8 98", "flame", "Eruption|9|all:mag 0.5,burn 0.14/4", "", "caster" },
	forge_tender = { "Forge Tender", "s5 hat=headband face=bigbeard top=apron held=hammer c=brown/orange", "1.1 0.9 1.1 92", "smash", "Stoke|9|allies:atkup 18/5,shield 0.5", "", "mender" },
	magma_golem = { "Magma Golem", "beast=golem c=black/orange", "3 1.3 1.7 80", "smash", "Molten Fist|9|splash:dmg 1.2,burn 0.18/4", "onhurt 20% cd2 > rand:mag 0.6", "brute" },
	-- Cyber City
	patrol_drone = { "Patrol Drone", "beast=eye c=cyan/slate", "0.75 1.1 0.9 120", "laser", "Scan|8|weak:mark 20/5,mag 0.8", "", "hunter" },
	street_ronin = { "Street Ronin", "s2 hair=spiky:magenta face=shades top=coat held=katana c=black/magenta", "0.95 1.25 0.8 124", "slash", "Neon Cut|7|enemy*3:dmg 0.55", "", "hunter" },
	riot_bot = { "Riot Bot", "beast=robot c=navy/yellow", "1.4 1 1.7 86", "smash", "Suppress|10|all:taunt 2.5; self:shield 1.4", "", "guard" },
	netrunner = { "Netrunner", "s3 hair=bob:lime hat=visor top=hoodie held=phone c=purple/lime", "0.8 1.1 0.8 104", "spark", "Jam Signal|9|strong:silence 3,drain 25", "", "caster" },
	mech_walker = { "Mech Walker", "beast=mech c=amber/slate", "3.1 1.4 1.7 88", "laser", "Missile Rack|9|rand*5:dmg 0.55", "", "brute" },
	-- Sky Temple
	gale_harpy = { "Gale Harpy", "beast=bird c=sky/white", "0.8 1.2 0.7 130", "claw", "Updraft|8|weak:leap,dmg 1.2,knock 2", "", "hunter" },
	temple_monk = { "Temple Monk", "s4 hair=none top=gi held=baton c=orange/white", "1.05 1.15 1 118", "punch", "Hundred Palms|8|enemy*4:dmg 0.42", "", "brute" },
	storm_caller = { "Storm Caller", "s2 hair=swept:white hat=halo top=robe legs=robe held=staff c=navy/yellow", "0.8 1.25 0.8 100", "spark", "Chain Lightning|9|rand*4:mag 0.55", "", "caster" },
	cloud_keeper = { "Cloud Keeper", "beast=ghost c=white/sky", "0.95 0.85 0.9 98", "orb", "Soft Rain|9|allies:hot 0.16/5,cleanse", "", "mender" },
	thunder_statue = { "Thunder Statue", "beast=golem c=gold/sky", "3.2 1.35 1.8 84", "smash", "Judgement|10|all:mag 0.8,stun 0.7", "", "guard" },
	-- Shadow Realm
	nightmare = { "Nightmare", "beast=wolf c=purple/magenta", "0.95 1.3 0.8 128", "bite", "Dread Pounce|7|weak:leap,dmg 1.4,weaken 15/4", "", "hunter" },
	void_acolyte = { "Void Acolyte", "s1 hat=hood face=mask top=robe legs=robe held=scythe c=black/purple", "0.85 1.3 0.8 102", "orb", "Unmake|9|splash:mag 1,mark 15/4", "", "caster" },
	mimic = { "Hungry Mimic", "beast=mimic c=brown/gold", "1.3 1.2 1.3 90", "bite", "Swallow|9|enemy:dmg 1.6,leech 50,silence 2", "", "brute" },
	gloom_eye = { "Gloom Eye", "beast=eye c=violet/crimson", "0.9 1.15 0.9 104", "laser", "Hateful Stare|9|strong:mag 1.2,wound 40/5", "", "caster" },
	dread_knight = { "Dread Knight", "s1 hat=horns top=armor back=cape held=greatsword c=black/crimson", "3.2 1.5 1.6 96", "slash", "Execution|9|weak:leap,dmg 1.8,exec 60", "onkill > self:satk 10/5", "hunter" },
	-- Cosmic Dimension
	star_jelly = { "Star Jelly", "beast=ghost c=violet/pink", "0.95 1.2 0.8 108", "star", "Glitter Sting|8|splash:mag 0.8,blind 20/4", "", "caster" },
	comet_hound = { "Comet Hound", "beast=wolf c=blue/yellow", "0.95 1.35 0.9 134", "bite", "Burn Up|7|weak:leap,dmg 1.2,burn 0.18/4", "", "hunter" },
	null_sentinel = { "Null Sentinel", "beast=robot c=white/violet", "1.5 1.1 1.8 90", "laser", "Zero Field|10|allies:shield 0.9,resup 25/5", "", "guard" },
	astral_choir = { "Astral Choir", "beast=crystal c=pink/cyan", "0.95 0.95 1 100", "note", "Harmony|9|allies:heal 0.8,spdup 12/4", "", "mender" },
	planet_eater = { "Planet Eater", "beast=dragon c=navy/violet", "3.4 1.5 1.6 98", "bite", "Gravity Bite|9|splash:dmg 1.4,slow 30/4", "late: dmg 20", "brute" },
}

local bosses: { [string]: { any } } = {
	oldroot = { "Oldroot, the Sleeping Wood", "beast=treant c=olive/crimson", "7.5 1.4 1.2 84", "smash", "Falling Timber|8|splash:dmg 1.4,stun 0.8", "every 10 > self:heal 1.2",
		{ { 0.6, "The Roots Wake", "self:summon sprout 2; all:root 1.4", "always: atk 10" }, { 0.25, "Autumn Rage", "all:dmg 1,poison 0.14/5", "always: spd 25, atk 15" } } },
	hollow_king = { "The Hollow King", "s1 hair=long:white hat=crown face=bigbeard top=armor back=cape held=greatsword c=purple/gold", "7.6 1.45 1.5 92", "slash", "Royal Decree|9|strong:dmg 2,sunder 25/5", "onhurt 12% cd3 > self:shield 0.8",
		{ { 0.65, "Knights, to Me!", "self:summon skeleton 2,shield 2.5", "always: def 20" }, { 0.3, "Long Live the King", "all:dmg 1.3,weaken 20/6", "always: atk 25, spd 15" } } },
	gravemother = { "The Gravemother", "beast=ghost c=olive/white", "7.4 1.5 1 98", "orb", "Lullaby|9|rand*2:mag 1,stun 1.2", "onkill > self:heal 3",
		{ { 0.7, "Open Graves", "self:summon skeleton 3", "always: sp 12" }, { 0.35, "Mourning Bell", "all:mag 1.1,silence 2.5", "always: spd 20" } } },
	the_sphinx = { "The Great Sphinx", "beast=cat c=gold/teal", "7.8 1.5 1.4 96", "claw", "Riddle|8|strong:mag 1.6,silence 3", "highhp: taken -20",
		{ { 0.65, "Wrong Answer", "all:mag 0.9,burn 0.14/5", "always: sp 15, atk 10" }, { 0.3, "Final Question", "all:mark 25/8,blind 25/8", "always: atk 25, spd 20" } } },
	ice_queen = { "Queen Ysolde of Winter", "s1 hair=long:sky hat=crown top=robe legs=robe back=cape held=staff c=cyan/white", "8 1.55 1.3 100", "ice", "Absolute Cold|9|rand*2:mag 1.1,freeze 1.2", "every 9 > all:slow 18/4",
		{ { 0.65, "Winter Court", "self:summon wisp 2,shield 2.5", "always: res 25" }, { 0.3, "The Long Night", "all:mag 1.2,freeze 1", "always: sp 25, spd 20" } } },
	embermaw = { "Embermaw", "beast=dragon c=crimson/amber", "8.4 1.6 1.5 98", "flame", "Fire Breath|8|all:mag 0.9,burn 0.16/4", "onhit 15% > enemy:burn 0.15/4",
		{ { 0.65, "Molten Scales", "self:thorns 30/12,shield 2.5", "always: def 25" }, { 0.3, "Meltdown", "all:mag 1.4,burn 0.22/5", "always: atk 25, sp 25, spd 15" } } },
	zero_day = { "ZERO-DAY", "beast=mech c=black/magenta", "8.6 1.6 1.7 104", "laser", "Exploit Chain|8|strong*4:mag 0.55,drain 10", "every 8 > rand:silence 2",
		{ { 0.7, "Forked Process", "self:summon drone 3", "always: regen 40" }, { 0.35, "Kernel Panic", "all:mag 1.3,stun 1.2", "always: spd 30, sp 20" } } },
	tempest = { "Aerion, Lord of Tempests", "s3 hair=swept:white hat=laurel top=armor back=wings held=trident c=gold/sky", "8.8 1.65 1.5 110", "spark", "Skyfall|8|rand*4:mag 0.7,knock 2", "oncrit cd2 > rand*2:mag 0.5",
		{ { 0.65, "Eye of the Storm", "self:guard 40/6,summon wisp 2", "always: spd 15" }, { 0.3, "Heaven Breaks", "all:mag 1.5,stun 0.9", "always: atk 25, sp 25, crit 15" } } },
	nobody = { "The Faceless", "beast=ghost c=black/violet", "9 1.75 1.3 116", "orb", "Steal Face|8|strong:mag 1.8,weaken 30/5; self:atkup 25/5,spup 25/5", "ondodge > self:energy 10 & always: eva 10",
		{ { 0.7, "Who Are You?", "self:summon clone 3", "always: eva 8" }, { 0.35, "No One Left", "all:mag 1.4,wound 50/8", "always: sp 30, spd 20" } } },
	the_end = { "The End", "beast=eye c=navy/white", "10 1.8 1.6 108", "star", "Entropy|8|all:mag 1,sunder 20/5", "every 12 > all:drain 20",
		{ { 0.7, "Heat Death", "all:burn 0.2/8; self:summon wisp 3", "always: sp 15" }, { 0.4, "Silence Between Stars", "all:silence 2.5,mark 25/8", "always: spd 20, sp 20" }, { 0.15, "Not Yet", "self:shield 5,hot 0.5/6", "always: dmg 25" } } },
}

-- Bosses of the week. Nobody beats them alone, so their phases start at a time in seconds
-- instead of at a share of their HP. They must not summon or heal.
local weekly: { [string]: { any } } = {
	wb_monday = { "The Monday", "beast=eye c=slate/navy", "1 1.35 1.2 100", "orb", "Alarm Clock|8|all:mag 0.6,stun 0.5", "every 11 > all:slow 15/4",
		{ { 14, "Snooze Denied", "all:mag 0.7,silence 1.5", "always: sp 15" }, { 30, "Second Coffee", "all:mag 0.9,burn 0.1/5", "always: spd 20, sp 20" }, { 45, "It Is Only 9:15", "all:mag 1.2,mark 20/8", "always: sp 40, spd 15" } } },
	wb_rush_hour = { "Rush Hour", "beast=mech c=amber/black", "1 1.4 1.4 92", "smash", "Honk|8|splash:dmg 1.1,stun 0.7", "every 10 > rand*2:dmg 0.6",
		{ { 14, "Merging Without Looking", "all:dmg 0.8,sunder 15/6", "always: atk 15" }, { 30, "Road Work Ahead", "all:dmg 0.9,root 1.2", "always: atk 20, spd 15" }, { 45, "All Lanes Closed", "all:dmg 1.3", "always: atk 40, spd 15" } } },
	wb_landlord = { "The Landlord", "beast=dragon c=green/gold", "1 1.4 1.3 96", "flame", "Rent Is Due|8|rand*3:mag 0.7,weaken 12/4", "every 12 > strong:mag 0.9",
		{ { 14, "No Pets", "all:mag 0.7,weaken 15/6", "always: sp 15, atk 10" }, { 30, "Heating Not Included", "all:mag 0.8,slow 25/5", "always: sp 20, atk 15" }, { 45, "Final Notice", "all:mag 1.3,burn 0.12/6", "always: sp 40, atk 30" } } },
	wb_queue = { "The Long Queue", "beast=snake c=teal/amber", "1 1.4 1.2 110", "bite", "Take a Number|8|strong:dmg 1.5,poison 0.1/4", "every 9 > rand*2:poison 0.1/3",
		{ { 14, "Window Four Is Closed", "all:dmg 0.7,slow 20/5", "always: atk 15" }, { 30, "Wrong Form", "all:dmg 0.8,silence 2", "always: atk 20, spd 15" }, { 45, "Lunch Break", "all:dmg 1.3", "always: atk 40, spd 20" } } },
	wb_printer = { "Printer Jam", "beast=mimic c=silver/cyan", "1 1.35 1.5 96", "laser", "Low on Magenta|8|rand*4:mag 0.5,blind 12/4", "every 10 > rand:mag 0.8,silence 1.5",
		{ { 14, "Paper Jam", "all:mag 0.7,root 1", "always: sp 15" }, { 30, "Tray Two", "all:mag 0.9,sunder 15/6", "always: sp 20, spd 15" }, { 45, "Printing All 900 Pages", "all:mag 1.3", "always: sp 40, spd 20" } } },
	wb_audit = { "The Audit", "beast=spider c=crimson/cream", "1 1.4 1.3 104", "stab", "Cross-Reference|8|splash:dmg 1,mark 12/5", "every 11 > weak:dmg 1",
		{ { 14, "Missing Receipts", "all:dmg 0.7,mark 15/6", "always: atk 15" }, { 30, "Penalty Interest", "all:dmg 0.8,bleed 0.12/5", "always: atk 20, spd 15" }, { 45, "Assets Frozen", "all:dmg 1.2,freeze 0.8", "always: atk 40, spd 15" } } },
}

-- the hidden dungeons
local HiddenFoes = require(script.Parent.HiddenFoes)
for id, r in HiddenFoes.rows do
	rows[id] = r
end
for id, r in HiddenFoes.bosses do
	bosses[id] = r
end

-- the lands past level 60
local DeepLands = require(script.Parent.DeepLands)
for id, r in DeepLands.foes do
	rows[id] = r
end
for id, r in DeepLands.bosses do
	bosses[id] = r
end

local Enemies = { byId = {} :: { [string]: any }, errors = {} :: { string } }

local function build(id: string, r: { any }, boss: boolean, giant: boolean?): any
	local m = {}
	for n in (r[3] :: string):gmatch("%S+") do
		table.insert(m, tonumber(n) :: number)
	end
	local melee = r[4] == "slash" or r[4] == "smash" or r[4] == "bite" or r[4] == "claw" or r[4] == "punch" or r[4] == "stab"
	local def: any = {
		id = id, name = r[1], look = r[2], hp = m[1], atk = m[2], def = m[3], spd = m[4], style = r[4], melee = melee,
		skill = Ability.parseSkill(r[5]), hooks = r[6] ~= "" and Ability.parseHooks(r[6]) or {}, hookText = r[6], boss = boss, giant = giant,
	}
	if boss then
		def.ai = "brute"
		def.phases = {}
		for _, p in r[7] do
			table.insert(def.phases, { at = giant and -1 or p[1], time = giant and p[1] or nil, name = p[2], fx = p[3], segs = Ability.parse(p[3]), hooks = Ability.parseHooks(p[4]) })
		end
	else
		def.ai = r[7]
	end
	return def
end

for id, r in rows do
	local ok, def = pcall(build, id, r, false)
	if ok then
		Enemies.byId[id] = def
	else
		table.insert(Enemies.errors, id .. ": " .. tostring(def))
	end
end
for id, r in bosses do
	local ok, def = pcall(build, id, r, true)
	if ok then
		Enemies.byId[id] = def
	else
		table.insert(Enemies.errors, id .. ": " .. tostring(def))
	end
end
for id, r in weekly do
	local ok, def = pcall(build, id, r, true, true)
	if ok then
		Enemies.byId[id] = def
	else
		table.insert(Enemies.errors, id .. ": " .. tostring(def))
	end
end
if #Enemies.errors > 0 then
	warn("[Enemies] " .. table.concat(Enemies.errors, "\n"))
end

function Enemies.get(id: string): any
	return Enemies.byId[id]
end

return Enemies
