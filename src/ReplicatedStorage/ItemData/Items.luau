--!strict
--[[
	Equipment catalogue. An item id is "base.origin.power", e.g. "dagger.frostiron.thirst".
		base   (36) sets type, main stats, playstyle and who can use it
		origin (66) sets the dungeon it drops in, its tier and a secondary stat
		power  (6 per type, 12 for charms) sets the special effect
	That makes 19,008 definitions that differ in numbers and effect, plus boss relics, plus
	5,052 pieces that can only be crafted (Specials).
	Definitions are built on demand, so the catalogue costs nothing until used.

	A hero carries four items: one weapon, two different pieces of gear and one charm.
	A charm buffs exactly one stat, until Legendary: from there it buffs several and its power wakes.

	An owned item is { id, r = rarity, lv = 0..15, lk = locked?, q = crafting quality 0..100?,
	b = what it was quenched in? }.
]]
local RS = game:GetService("ReplicatedStorage")
local Ability = require(RS.AbilityData.Ability)
local Describe = require(RS.AbilityData.Describe)
local Config = require(RS.Shared.Config)
local Rarity = require(RS.Shared.Rarity)
local Specials = require(script.Parent.Specials)
local ItemText = require(script.Parent.ItemText)
local Enemies = require(RS.DungeonData.Enemies)
local Dungeons = require(RS.DungeonData.Dungeons)

local Items = {}

Items.slots = { "Weapon", "Helmet", "Armor", "Boots", "Charm" } -- types of item
Items.loadout = { "Weapon", "Gear1", "Gear2", "Charm" } -- what a hero carries
Items.loadoutName = { Weapon = "Weapon", Gear1 = "Gear", Gear2 = "Gear", Charm = "Charm" } :: { [string]: string }
Items.isGear = { Helmet = true, Armor = true, Boots = true } :: { [string]: boolean }
local STRENGTH = { Weapon = 1.15, Helmet = 1.5, Armor = 1.5, Boots = 1.5, Charm = 1.35 } :: { [string]: number }
local EXTRA = 0.6 -- how much of its land's extra stat a piece gets: less than a step in rarity is worth
-- What a one-stat charm gives at tier 1, Common.
local ONE = { hp = 50, atk = 10, sp = 10, def = 12, res = 12, crit = 5, cdmg = 13, eva = 3.5, acc = 7, spd = 7, regen = 0.8 } :: { [string]: number }
local PLACES = {} :: { string }
for i, d in Dungeons.list do
	PLACES[i] = d.id
end
local CHARM_WAKES = Rarity.index("Legendary")

local CASTER = { "Mage", "Support", "Summoner", "Controller", "Specialist" }
local FIGHTER = { "Tank", "Warrior", "Berserker", "Assassin", "Specialist", "Marksman" }
local HEAVY = { "Tank", "Warrior", "Berserker", "Specialist" }
local LIGHT = { "Assassin", "Marksman", "Specialist", "Controller", "Berserker", "Warrior" }

-- key = { name, slot, icon, stats at tier 1 Common, allowed roles or nil }. What they look like is in ItemText.
Items.bases = {
	sword = { "Blade", "Weapon", "sword", { atk = 9, crit = 2 }, FIGHTER, "An honest edge." },
	dagger = { "Dagger", "Weapon", "dagger", { atk = 6, spd = 4, crit = 3 }, LIGHT, "Short, quick and rude." },
	hammer = { "Maul", "Weapon", "hammer", { atk = 12, hp = 24, spd = -4 }, HEAVY, "Solves most doors." },
	spear = { "Pike", "Weapon", "spear", { atk = 8, def = 4, range = 0.3 }, FIGHTER, "Keeps trouble at a distance." },
	bow = { "Longbow", "Weapon", "bow", { atk = 8, acc = 3, range = 0.6 }, { "Marksman", "Assassin", "Specialist" }, "Strung with something that hums." },
	staff = { "Staff", "Weapon", "staff", { sp = 11, regen = 0.2 }, CASTER, "Warm to the touch." },
	wand = { "Wand", "Weapon", "wand", { sp = 7, regen = 0.3, spd = 3 }, CASTER, "Flick, do not swish." },
	tome = { "Tome", "Weapon", "book", { sp = 8, res = 5, hp = 14 }, CASTER, "The margins argue with the text." },
	axe = { "Cleaver", "Weapon", "axe", { atk = 10, cdmg = 7 }, HEAVY, "Heavier at the end that matters." },
	helm = { "Helm", "Helmet", "helm", { hp = 34, def = 4 }, nil, "Dented in the right places." },
	hood = { "Hood", "Helmet", "hood", { eva = 2, spd = 2, hp = 16 }, nil, "Nobody sees you frown." },
	circlet = { "Circlet", "Helmet", "circlet", { sp = 6, regen = 0.2 }, nil, "Thinks slightly ahead of you." },
	visage = { "Visage", "Helmet", "mask", { atk = 5, crit = 2 }, nil, "It was smiling yesterday." },
	crown = { "Crown", "Helmet", "crown", { hp = 20, res = 5, regen = 0.1 }, nil, "Fits better than it should." },
	plate = { "Plate", "Armor", "plate", { def = 9, hp = 30, spd = -2 }, nil, "Loud, but convincing." },
	mail = { "Mail", "Armor", "mail", { def = 6, hp = 26 }, nil, "Ten thousand small promises." },
	vestment = { "Vestment", "Armor", "robe", { res = 8, sp = 4, hp = 14 }, nil, "Stitched with quiet words." },
	leathers = { "Leathers", "Armor", "vest", { eva = 2, def = 4, atk = 3 }, nil, "Broken in by someone faster." },
	carapace = { "Carapace", "Armor", "shell", { hp = 56, res = 4 }, nil, "Still a little damp." },
	boots = { "Boots", "Boots", "boots", { spd = 5, hp = 12 }, nil, "Resoled twice." },
	greaves = { "Greaves", "Boots", "greaves", { def = 5, hp = 20, spd = 1 }, nil, "For standing your ground." },
	treads = { "Treads", "Boots", "treads", { spd = 3, eva = 2 }, nil, "They leave no prints." },
	sandals = { "Sandals", "Boots", "sandals", { spd = 3, regen = 0.2, sp = 3 }, nil, "Blessed, and airy." },
	stompers = { "Stompers", "Boots", "stompers", { atk = 5, hp = 16 }, nil, "The floor remembers." },
	ring = { "Ring", "Charm", "ring", { crit = 3, atk = 3 }, nil, "Turns by itself at night." },
	amulet = { "Amulet", "Charm", "amulet", { sp = 5, res = 3 }, nil, "Ticks like a heart." },
	bracer = { "Bracer", "Charm", "bracer", { atk = 5, acc = 2 }, nil, "Holds steady." },
	charm = { "Charm", "Charm", "charm", { regen = 0.4, hp = 10 }, nil, "Smells faintly of luck." },
	belt = { "Belt", "Charm", "belt", { hp = 32, def = 2 }, nil, "One notch past sensible." },
	earring = { "Earring", "Charm", "earring", { cdmg = 8, spd = 2 }, nil, "Hears things first." },
	idol = { "Idol", "Charm", "idol", { atk = 4, sp = 4 }, nil, "It prefers to face the wall." },
	lantern = { "Lantern", "Charm", "lantern", { regen = 0.3, res = 3 }, nil, "Burns without fuel." },
	prism = { "Prism", "Charm", "prism", { sp = 6, crit = 2 }, nil, "Every colour, and one more." },
	banner = { "Banner", "Charm", "banner", { hp = 26, atk = 3 }, nil, "Plant it and mean it." },
	hourglass = { "Hourglass", "Charm", "hourglass", { spd = 4, regen = 0.2 }, nil, "The sand falls upward." },
	aegis = { "Aegis", "Charm", "shield", { def = 5, res = 5 }, nil, "Has already forgiven you." },
} :: { [string]: any }

-- key = { adjective, dungeon id, tier, secondary stats, colour }
Items.origins = {
	mossbound = { "Mossbound", "forest", 1, { hp = 12 }, "green" }, thornwood = { "Thornwood", "forest", 1, { atk = 2 }, "brown" }, dewglass = { "Dewglass", "forest", 1, { sp = 2 }, "mint" },
	rivetsteel = { "Rivetsteel", "castle", 2, { def = 2 }, "silver" }, royal = { "Royal", "castle", 2, { regen = 0.1 }, "gold" }, gargoyle = { "Gargoyle", "castle", 2, { res = 2 }, "slate" },
	gravebound = { "Gravebound", "crypt", 3, { cdmg = 3 }, "olive" }, bonecarved = { "Bonecarved", "crypt", 3, { crit = 1 }, "cream" }, soulwoven = { "Soulwoven", "crypt", 3, { sp = 2, res = 1 }, "sky" },
	sunbaked = { "Sunbaked", "desert", 4, { atk = 2, acc = 1 }, "amber" }, scarab = { "Scarab", "desert", 4, { def = 2 }, "teal" }, mirage = { "Mirage", "desert", 4, { eva = 1 }, "tan" },
	frostiron = { "Frostiron", "frozen", 5, { def = 1, res = 2 }, "cyan" }, glacial = { "Glacial", "frozen", 5, { hp = 14 }, "white" }, aurora = { "Aurora", "frozen", 5, { regen = 0.1, sp = 1 }, "mint" },
	cinderforged = { "Cinderforged", "lava", 6, { atk = 3 }, "orange" }, obsidian = { "Obsidian", "lava", 6, { crit = 1, atk = 1 }, "black" }, magmacore = { "Magmacore", "lava", 6, { hp = 10, sp = 1 }, "red" },
	chrome = { "Chrome", "cyber", 7, { spd = 1, def = 1 }, "silver" }, neonlit = { "Neonlit", "cyber", 7, { spd = 2 }, "magenta" }, quantum = { "Quantum", "cyber", 7, { acc = 1, cdmg = 2 }, "blue" },
	cloudspun = { "Cloudspun", "sky", 8, { eva = 1, spd = 1 }, "white" }, stormcalled = { "Stormcalled", "sky", 8, { sp = 2, crit = 1 }, "yellow" }, halcyon = { "Halcyon", "sky", 8, { hp = 8, regen = 0.1 }, "sky" },
	umbral = { "Umbral", "shadow", 9, { eva = 1, atk = 1 }, "purple" }, nightglass = { "Nightglass", "shadow", 9, { cdmg = 4 }, "navy" }, hollow = { "Hollow", "shadow", 9, { sp = 3 }, "slate" },
	starforged = { "Starforged", "cosmic", 10, { atk = 2, sp = 2 }, "violet" }, nebula = { "Nebula", "cosmic", 10, { regen = 0.2 }, "pink" }, singularity = { "Singularity", "cosmic", 10, { crit = 1, cdmg = 2 }, "black" },
	drowned = { "Drowned", "sunken", 11, { hp = 12, res = 1 }, "teal" }, coral = { "Coral", "sunken", 11, { def = 2 }, "pink" }, abyssal = { "Abyssal", "sunken", 11, { sp = 2, crit = 1 }, "navy" },
	clockwork = { "Clockwork", "clockwork", 12, { spd = 2 }, "gold" }, brass = { "Brass", "clockwork", 12, { def = 2 }, "amber" }, windup = { "Wind-Up", "clockwork", 12, { spd = 1, atk = 1 }, "brown" },
	painted = { "Painted", "toybox", 13, { atk = 2 }, "red" }, plastic = { "Plastic", "toybox", 13, { eva = 1 }, "yellow" }, stuffed = { "Stuffed", "toybox", 13, { hp = 14 }, "tan" },
	striped = { "Striped", "circus", 14, { crit = 1, atk = 1 }, "crimson" }, velvet = { "Velvet", "circus", 14, { res = 2 }, "purple" }, glittering = { "Glittering", "circus", 14, { cdmg = 4 }, "silver" },
	sugared = { "Sugared", "sweets", 15, { spd = 1, regen = 0.1 }, "pink" }, caramel = { "Caramel", "sweets", 15, { def = 2 }, "amber" }, sour = { "Sour", "sweets", 15, { atk = 3 }, "lime" },
	fossil = { "Fossil", "dino", 16, { def = 1, res = 2 }, "cream" }, raptor = { "Raptor", "dino", 16, { spd = 2 }, "olive" }, amber = { "Amber", "dino", 16, { regen = 0.2 }, "amber" },
	buccaneer = { "Buccaneer", "pirates", 17, { atk = 2, acc = 1 }, "red" }, tarred = { "Tarred", "pirates", 17, { hp = 14 }, "black" }, plundered = { "Plundered", "pirates", 17, { crit = 1, cdmg = 2 }, "gold" },
	gnomemade = { "Gnome-Made", "giant", 18, { sp = 3 }, "red" }, petal = { "Petal", "giant", 18, { eva = 1, spd = 1 }, "pink" }, beetle = { "Beetle", "giant", 18, { def = 2 }, "green" },
	rusted = { "Rusted", "scrap", 19, { atk = 3 }, "rust" }, welded = { "Welded", "scrap", 19, { def = 1, hp = 10 }, "slate" }, radioactive = { "Radioactive", "scrap", 19, { sp = 2, crit = 1 }, "lime" },
	dragonscale = { "Dragonscale", "peaks", 20, { def = 2, res = 1 }, "crimson" }, ashen = { "Ashen", "peaks", 20, { atk = 2, cdmg = 2 }, "slate" }, dragonbone = { "Dragonbone", "peaks", 20, { hp = 16 }, "cream" },
	marble = { "Marble", "oldgods", 21, { res = 3 }, "white" }, bronze = { "Bronze", "oldgods", 21, { atk = 2, def = 1 }, "amber" }, blessed = { "Blessed", "oldgods", 21, { sp = 2, regen = 0.1 }, "yellow" },
	deepstone = { "Deepstone", "bottom", 22, { def = 3 }, "slate" }, torchlit = { "Torchlit", "bottom", 22, { atk = 2, sp = 2 }, "orange" }, nameless = { "Nameless", "bottom", 22, { crit = 1, cdmg = 3 }, "black" },
} :: { [string]: any }

-- key = { suffix, slot, template }. {n} scales with rarity k: a + b*k. Written as [a+b]
Items.powers = {
	thirst = { "of Thirst", "Weapon", "onhit [6+2]% > self:heal 0.5" }, embers = { "of Embers", "Weapon", "onhit [10+2]% > enemy:burn 0.16/4" },
	shattering = { "of Shattering", "Weapon", "onhit [10+2]% > enemy:sunder 16/4" }, slaying = { "of Slaying", "Weapon", "vsboss: dmg [6+2]" },
	echoes = { "of Echoes", "Weapon", "oncast [20+4]% cd3 > rand:mag 0.7,dmg 0.7" }, precision = { "of Precision", "Weapon", "vshigh: dmg [5+2]" },
	resolve = { "of Resolve", "Helmet", "lowhp: taken -[8+2]" }, insight = { "of Insight", "Helmet", "onstart > self:energy [10+3]" }, focus = { "of Focus", "Helmet", "highhp: atk [4+1], sp [4+1]" },
	command = { "of Command", "Helmet", "team: atk [1+0.5], sp [1+0.5]" }, clarity = { "of Clarity", "Helmet", "onult > self:energy [8+2]" }, malice = { "of Malice", "Helmet", "vsdebuff: dmg [5+1.5]" },
	the_wall = { "of the Wall", "Armor", "always: taken -[2+1]" }, brambles = { "of Brambles", "Armor", "onstart > self:thorns [10+3]/20" }, renewal = { "of Renewal", "Armor", "every 6 > self:heal 0.6" },
	defiance = { "of Defiance", "Armor", "onlow > self:shield 1.8,atkup [12+3]/6" }, warding = { "of Warding", "Armor", "onhurt [8+2]% cd3 > self:shield 0.9" }, giants = { "of Giants", "Armor", "always: hp [3+1]" },
	haste = { "of Haste", "Boots", "early: spd [8+3]" }, pursuit = { "of Pursuit", "Boots", "onkill > self:spdup [12+3]/5" }, shadows = { "of Shadows", "Boots", "ondodge > self:critup [8+3]/4" },
	endurance = { "of Endurance", "Boots", "late: def [8+3], res [8+3]" }, tides = { "of Tides", "Boots", "oncast > self:spdup [6+2]/4" }, footing = { "of Footing", "Boots", "shielded: taken -[4+1.5]" },
	fortune = { "of Fortune", "Charm", "always: loot [3+1]" }, greed = { "of Greed", "Charm", "always: coins [5+2]" }, learning = { "of Learning", "Charm", "always: xp [5+2]" },
	frenzy = { "of Frenzy", "Charm", "oncrit cd1 > self:sspd 2/[4+1]" }, mercy = { "of Mercy", "Charm", "always: heal [5+2]" }, spite = { "of Spite", "Charm", "onhurt [10+2]% cd2 > rand:dmg 0.8,mag 0.8" },
	dawn = { "of Dawn", "Charm", "onstart > allies:shield 0.4" }, dusk = { "of Dusk", "Charm", "onallydeath > allies:heal 0.6" }, unity = { "of Unity", "Charm", "team: def [2+1], res [2+1]" },
	storms = { "of Storms", "Charm", "every 7 > rand*2:mag 0.4,dmg 0.4" }, vigor = { "of Vigor", "Charm", "every 8 > allies:energy [2+0.5]" }, ruin = { "of Ruin", "Charm", "onult > all:sunder [8+2]/5" },
} :: { [string]: any }

-- Boss relics: fixed, one per boss, never found elsewhere.
Items.relics = {
	heart_of_oldroot = { "Heart of Oldroot", "forest", 1, { hp = 60, regen = 0.4 }, "every 5 > self:heal 0.8 & onlow > allies:heal 1", "heart", "green", "Still beating. Slowly." },
	kings_last_oath = { "The King's Last Oath", "castle", 2, { def = 10, atk = 8 }, "onstart > all:taunt 3; self:guard 30/6 & perdead: def 20", "crown", "gold", "He swore it to an empty hall." },
	bell_of_the_drowned = { "Bell of the Unburied", "crypt", 3, { sp = 12, res = 6 }, "onkill > self:summon skeleton 1 & onult > all:weaken 15/5", "bell", "slate", "Rings once for each mistake." },
	eye_of_the_sphinx = { "Eye of the Sphinx", "desert", 4, { crit = 6, acc = 6 }, "vsstrong: dmg 14 & oncrit cd2 > enemy:mark 15/4", "prism", "amber", "It already knows your answer." },
	winters_quill = { "Winter's Quill", "frozen", 5, { sp = 14, spd = 4 }, "onhit 14% cd2 > enemy:freeze 1 & oncast > self:ssp 3/6", "feather", "cyan", "Writes only endings." },
	embermaw_fang = { "Embermaw Fang", "lava", 6, { atk = 16, cdmg = 12 }, "onhit > enemy:burn 0.08/3 & vsdebuff: dmg 10", "fang", "orange", "Warm enough to cook on." },
	zero_day_core = { "Zero-Day Core", "cyber", 7, { spd = 8, regen = 0.5 }, "onstart > self:energy 60 & oncast 20% cd4 > strong:stun 1.2", "chip", "magenta", "Unpatched since launch." },
	tempest_crown = { "Tempest Regalia", "sky", 8, { atk = 10, sp = 10 }, "every 6 > rand*3:mag 0.5,dmg 0.5 & onult > allies:spdup 20/6", "circlet", "yellow", "Weather, but personal." },
	mirror_of_nobody = { "Mirror of the Faceless", "shadow", 9, { eva = 6, crit = 6 }, "onstart > self:summon clone 1 & onlow > self:summon clone 2,evaup 30/6", "mirror", "purple", "It waves back a little late." },
	last_star = { "The Last Star", "cosmic", 10, { atk = 12, sp = 12, hp = 60 }, "always: dmg 12 & onallydeath > self:atkup 30/10,spup 30/10 & onult > all:mag 0.8,dmg 0.8", "star", "white", "Someone has to stay up." },
	mayors_chain = { "The Mayor's Chain", "sunken", 11, { hp = 70, res = 10 }, "every 8 > allies:shield 0.5 & onlow > all:slow 30/5", "amulet", "teal", "The office is still open." },
	masters_watch = { "The Watchmaker's Own Watch", "clockwork", 12, { spd = 9, crit = 5 }, "every 10 > self:energy 25 & oncast > self:spdup 12/4", "hourglass", "gold", "Two minutes fast, on purpose." },
	dolls_button = { "The Doll's Left Eye", "toybox", 13, { eva = 6, cdmg = 14 }, "onhit 16% cd2 > enemy:bleed 0.2/4 & onkill > self:heal 1.5", "button", "pink", "She would like it back." },
	ringmasters_whip = { "The Ringmaster's Whip", "circus", 14, { atk = 13, sp = 13 }, "onstart > allies:atkup 20/10,spup 20/10 & onkill > allies:energy 6", "whip", "crimson", "It has never touched a lion. The lions remember." },
	last_scoop = { "The King's Last Scoop", "sweets", 15, { hp = 70, regen = 0.8 }, "every 4 > self:heal 0.7 & onult > allies:heal 1", "icecream", "pink", "It has not melted since he died." },
	tyrants_tooth = { "The Tyrant's Tooth", "dino", 16, { atk = 18, crit = 5 }, "vslow: dmg 25 & onkill > self:atkup 25/8", "fang", "cream", "He had sixty. This is the big one." },
	captains_eye = { "The Captain's Other Eye", "pirates", 17, { crit = 7, acc = 8 }, "vsstrong: dmg 16 & oncrit cd2 > self:energy 6", "eye", "crimson", "It always looks north." },
	cats_bell = { "The Cat's Bell", "giant", 18, { eva = 7, spd = 7 }, "ondodge > self:critup 25/4 & ondodge cd2 > rand:dmg 1,mag 1", "bell", "orange", "Somebody was brave enough to put it on." },
	good_battery = { "The Last Good Battery", "scrap", 19, { sp = 16, regen = 0.8 }, "onstart > self:energy 60 & onult > rand*4:mag 0.7,dmg 0.7", "battery", "lime", "It was at the bottom of the drawer." },
	eldest_egg = { "The Eldest Egg", "peaks", 20, { hp = 80, atk = 10, sp = 10 }, "onhit 20% > enemy:burn 0.25/4 & onallydeath > allies:heal 1.2", "egg", "crimson", "It has been about to hatch for an age." },
	first_halo = { "The First Halo", "oldgods", 21, { res = 12, sp = 14 }, "every 7 > allies:heal 0.6,cleanse 1 & onlow > self:guard 45/8", "circlet", "gold", "Slightly bent on one side." },
	heart_of_the_dungeon = { "Heart of the Dungeon", "bottom", 22, { atk = 16, sp = 16, hp = 80 }, "always: dmg 18, taken -10 & onkill > self:heal 1 & onult > all:dmg 1,mag 1", "heart", "red", "Every wall you ever walked past was breathing." },
} :: { [string]: any }

-- What a smith can quench in: extra stats at tier 1, Common. They grow with the item.
-- { key, name, icon, colour, stats, line }
Items.baths = {
	{ key = "oil", name = "Oil", icon = "bottle", color = 0xE0A03A, stats = { atk = 2.5 }, desc = "Slow cooling keeps an edge keen." },
	{ key = "herbs", name = "Herb Water", icon = "flask", color = 0x74DB74, stats = { sp = 2.5 }, desc = "Boiled with sage and patience." },
	{ key = "brine", name = "Brine", icon = "flask", color = 0x9FD8FF, stats = { def = 2.5, res = 2.5 }, desc = "Salt water, for a hard skin." },
	{ key = "honey", name = "Honey", icon = "bottle", color = 0xF2BE2E, stats = { hp = 16 }, desc = "An old trick. The bees were paid." },
	{ key = "quicksilver", name = "Quicksilver", icon = "flask", color = 0xCBD7E6, stats = { spd = 1.5 }, desc = "Leaves the metal light in the hand." },
} :: { any }
Items.bath = {} :: { [string]: any }
for _, bath in Items.baths do
	Items.bath[bath.key] = bath
end

Items.rarityMult = { Common = 0.94, Uncommon = 1.16, Rare = 1.45, Epic = 1.8, Legendary = 2.2, Mythic = 2.6, Divine = 3, Celestial = 3.4, Transcendent = 3.8, Secret = 4.3 }
local FLAT = { crit = true, cdmg = true, eva = true, acc = true, spd = true, regen = true, range = true }

local defs: { [string]: any } = {}
local powerIndex: { [string]: number } = {}

-- Crafting quality: how much stronger the smith's work makes a piece than a found one. The owner wants
-- crafted gear to beat most loot: a quick craft (40) already beats what is found one rarity higher.
function Items.quality(q: number?): number
	return q and 1.12 + 0.38 * math.clamp(q, 0, 100) / 100 or 1
end
-- The same as a number from 0 to 100; no smith has touched found gear, so it counts as 0.
function Items.qualityOf(item: any): number
	return item.q or 0
end
Items.grades = { { 0, "Rough", 0xA79BC4 }, { 25, "Plain", 0xFFFFFF }, { 50, "Fine", 0x74DB74 }, { 72, "Superb", 0x4FA4F7 }, { 90, "Masterwork", 0xF2BE2E } }
function Items.grade(q: number): (string, number)
	local name, color = "Rough", 0xA79BC4
	for _, g in Items.grades do
		if q >= g[1] then
			name, color = g[2] :: any, g[3] :: any
		end
	end
	return name, color
end

function Items.get(id: string): any
	local def = defs[id]
	if def then
		return def
	end
	local relic, single = Items.relics[id], Specials.single[id] or Specials.unique[id]
	local thing, version = Specials.split(id)
	if thing or single then
		-- fixed: it keeps its own effect, and never merges
		local from, stats = single or thing, {}
		for stat, v in from.stats do
			stats[stat] = v * STRENGTH[from.slot]
		end
		def = { id = id, name = single and single.name or version.name .. " " .. thing.name, slot = from.slot, dungeon = PLACES[from.place], tier = from.place, stats = stats,
			template = single and single.effect or thing.effect .. " & " .. version.effect, icon = from.icon, color = version and version.color or from.color, flavor = from.line, version = version and version.key, single = single, unique = single and single.unique, fixed = true, special = true }
	elseif relic then
		def = { fixed = true, id = id, name = relic[1], slot = "Charm", dungeon = relic[2], tier = relic[3], stats = relic[4], template = relic[5], icon = relic[6], color = relic[7], flavor = relic[8], relic = true }
	else
		local b, o, p = id:match("^([%a_]+)%.([%a_]+)%.([%a_]+)$")
		local base, origin, power = Items.bases[b or ""], Items.origins[o or ""], Items.powers[p or ""]
		if not (base and origin and power) or power[2] ~= base[2] then
			return nil
		end
		local stats = table.clone(base[4])
		for stat, v in origin[4] do
			stats[stat] = (stats[stat] or 0) + v * EXTRA
		end
		local one: { [string]: number }? = nil
		if base[2] == "Charm" then
			local names = {}
			for stat in stats do
				table.insert(names, stat)
			end
			table.sort(names)
			local stat = names[(powerIndex[p] - 1) % #names + 1]
			one = { [stat] = ONE[stat] }
			-- awake it keeps that stat and gets the others on top, so it is never worse than before
			for other, v in stats do
				stats[other] = v * 0.7
			end
			stats[stat] = ONE[stat] / STRENGTH.Charm + stats[stat] * 0.4
		end
		for stat, v in stats do
			stats[stat] = v * STRENGTH[base[2] ]
		end
		def = { one = one, id = id, name = origin[1] .. " " .. base[1] .. " " .. power[1], slot = base[2], dungeon = origin[2], tier = origin[3], stats = stats, template = power[3], icon = base[3], color = origin[5], flavor = base[6], roles = base[5], base = b, origin = o, power = p }
	end
	defs[id] = def
	return def
end

-- False for a charm that still only buffs its one stat.
function Items.awake(item: any): boolean
	return Items.get(item.id).one == nil or Rarity.index(item.r) >= CHARM_WAKES
end

--[=[ How strong a piece is = how far its hero has come (`growth`) x its land (`LAND`) x its rarity (`rarityMult`).
	Gear grows with whoever wears it, so two pieces on the same hero differ by land and rarity only. All 22 lands
	together are worth less than the step from Common to Epic: an Epic beats a Common of its kind from anywhere, a
	Legendary an Uncommon. Tests.gear checks that. The owner asked for it. ]=]
local LAND = 1.025 -- each land's gear is this much better than the one before
local AHEAD = 0.3 -- teams fight in lands above their own level, and their gear has to keep up with that
local HOME = Dungeons.list[10].level
local CAUGHT_UP = Dungeons.list[15].level
local function curve(level: number): number
	local first = 1 + 0.36 * 9
	if level >= HOME then
		-- from here on every level adds a little on top, because the enemies do too
		return first * 1.09 / LAND ^ 9 * (1 + 0.055 * (level - 1)) / (1 + 0.055 * (HOME - 1)) * 1.007 ^ (level - HOME)
	end
	return 1 + (first * 1.09 / LAND ^ 9 - 1) * ((level - 1) / (HOME - 1)) ^ 0.9
end
local function growth(lv: number): number
	return curve(math.max(lv + AHEAD * lv * (1 - lv / 100), 1))
end

-- The level the numbers on screen are for when no hero wears the piece. The client sets it to the best hero's.
Items.viewLevel = nil :: number?

function Items.tierMult(def: any, lv: number?): number
	local tier = def.tier
	local at = lv or Items.viewLevel or Dungeons.list[tier].level
	if tier < 10 and (def.version or def.unique) then
		-- special pieces of the first lands turn up again far down, and one of a kind pieces are too rare to be outgrown
		local from = def.unique and Dungeons.list[tier].level or HOME
		local to = def.unique and HOME or CAUGHT_UP
		tier += (10 - tier) * (def.unique and 1 or 0.8) * math.clamp((at - from) / math.max(to - from, 1), 0, 1)
	end
	return growth(at) * LAND ^ (tier - 1)
end

-- How much stronger the gear of a land is than that of the land before it, on the same hero: 0.03 = 3%.
function Items.step(place: number): number
	return place > 1 and LAND - 1 or 0
end

-- Final flat stats of an owned item. lv: the level of the hero who wears it. Without one: for the level on screen.
function Items.stats(item: any, lv: number?): { [string]: number }
	local def = Items.get(item.id)
	local mult = (Items.rarityMult[item.r] or 1) * Items.quality(item.q)
	local level = 1 + Config.ITEM_LEVEL_BONUS * (item.lv or 0)
	local tier = Items.tierMult(def, lv)
	local out = {}
	local from = Items.awake(item) and def.stats or def.one
	local bath = item.b and Items.bath[item.b]
	if bath then
		from = table.clone(from)
		for stat, v in bath.stats do
			from[stat] = (from[stat] or 0) + v
		end
	end
	for stat, v in from do
		if FLAT[stat] then
			out[stat] = math.floor(v * math.sqrt(mult) * (1 + (level - 1) * 0.4) * (def.relic and 1 or 1.1 + 0.015 * def.tier) * 10 + 0.5) / 10
		else
			out[stat] = math.floor(v * mult * level * tier + 0.5)
		end
	end
	return out
end

local function fill(template: string, rarity: string): string
	local k = Rarity.index(rarity)
	return (template:gsub("%[([%d%.]+)%+([%d%.]+)%]", function(a, b)
		local v = (tonumber(a) :: number) + (tonumber(b) :: number) * k
		return (string.format("%.1f", v):gsub("%.0$", ""))
	end))
end

function Items.hooks(item: any): any
	if not Items.awake(item) then
		return {}
	end
	return Ability.parseHooks(fill(Items.get(item.id).template, item.r))
end

function Items.describe(item: any): string
	if not Items.awake(item) then
		return "Buffs one stat. Legendary and better charms buff several and carry a power."
	end
	return Describe.hooks(Items.hooks(item))
end

-- What the effect does in full words, one sentence for each part of it.
function Items.effects(item: any): { string }
	if not Items.awake(item) then
		local out = Describe.plain(Ability.parseHooks(fill(Items.get(item.id).template, "Legendary")))
		out[1] = "From Legendary on this charm raises more stats and wakes up. " .. out[1]
		return out
	end
	return Describe.plain(Items.hooks(item))
end

-- What it looks like, what it is made of and what it is good for.
local abouts: { [string]: string } = {}
function Items.about(id: string): string
	if abouts[id] then
		return abouts[id]
	end
	local def = Items.get(id)
	local land = Dungeons.get(def.dungeon)
	local text = def.flavor or ""
	if def.relic then
		text ..= " Dropped by " .. (Enemies.get(land.boss).name:match("^[^,]+") :: string):gsub("^The ", "the ") .. " in " .. land.name .. "."
	elseif def.version then
		text ..= " " .. ItemText.version[def.version]
	elseif def.single then
		text ..= def.unique and " Nobody can make it. Only 1 run in 40,000 brings one." or def.single.id:sub(1, 6) == "wonder" and " One of the " .. #Specials.wonders .. " wonders, the strongest gear there is." or ""
	else
		text = ItemText.base[def.base] .. " " .. ItemText.origin[def.origin] .. " " .. ItemText.power[def.power]
	end
	abouts[id] = text
	return text
end

function Items.canEquip(id: string, role: string): boolean
	local def = Items.get(id)
	return def ~= nil and (def.roles == nil or table.find(def.roles, role) ~= nil)
end

-- Where an item goes in a loadout. want picks one of the two gear spots.
-- Returns nil and a reason when it cannot go there.
function Items.slotFor(eq: { [string]: string }, owned: { [string]: any }, id: string, want: string?): (string?, string?)
	local kind = Items.get(id).slot
	if not Items.isGear[kind] then
		return kind
	end
	local worst, worstValue = "Gear1", math.huge
	for _, slot in { "Gear1", "Gear2" } do
		local item = eq[slot] and owned[eq[slot] ]
		if item and Items.get(item.id).slot == kind then
			if want and want ~= slot then
				return nil, "The other gear spot already has a " .. kind:lower() .. "."
			end
			return slot
		end
		local value = item and Items.sellValue(item) or -1
		if value < worstValue then
			worst, worstValue = slot, value
		end
	end
	return (want == "Gear1" or want == "Gear2") and want or worst
end

function Items.sellValue(item: any): number
	local def = Items.get(item.id)
	return math.floor((8 + 6 * def.tier) * Items.rarityMult[item.r] ^ 1.8 * (1 + 0.25 * (item.lv or 0)) * (def.relic and 3 or 1))
end

-- Sum of equipped stats and hooks for a character. owned: { [uid]: item }
function Items.gear(inst: any, owned: { [string]: any }): ({ [string]: number }, { any })
	local stats, hooks = {}, {}
	for _, slot in Items.loadout do
		local uid = inst.eq and inst.eq[slot]
		local item = uid and owned[uid]
		if item then
			for stat, v in Items.stats(item, inst.lv or 1) do
				stats[stat] = (stats[stat] or 0) + v
			end
			for _, h in Items.hooks(item) do
				table.insert(hooks, h)
			end
		end
	end
	return stats, hooks
end

-- Lookup lists for drop rolls.
Items.originsByDungeon = {} :: { [string]: { string } }
Items.basesBySlot = {} :: { [string]: { string } }
Items.powersBySlot = {} :: { [string]: { string } }
Items.relicByDungeon = {} :: { [string]: string }
local function push(map: any, key: string, value: string)
	map[key] = map[key] or {}
	table.insert(map[key], value)
end
for key, o in Items.origins do
	push(Items.originsByDungeon, o[2], key)
end
for key, b in Items.bases do
	push(Items.basesBySlot, b[2], key)
end
for key, p in Items.powers do
	push(Items.powersBySlot, p[2], key)
end
for _, list in Items.powersBySlot do
	table.sort(list)
	for i, key in list do
		powerIndex[key] = i
	end
end
for key, r in Items.relics do
	Items.relicByDungeon[r[2]] = key
end
for _, map in { Items.originsByDungeon, Items.basesBySlot, Items.powersBySlot } do
	for _, list in map do
		table.sort(list)
	end
end

function Items.count(): number
	local n = 0
	local origins = 0
	for _ in Items.origins do
		origins += 1
	end
	for slot, bases in Items.basesBySlot do
		n += #bases * origins * #Items.powersBySlot[slot]
	end
	for _ in Items.relics do
		n += 1
	end
	return n + Specials.count()
end

return Items
