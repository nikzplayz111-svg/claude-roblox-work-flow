--!strict
--[[
	The generator that grows the roster past 10,000. The same inputs always give the same hero.
		Forge.row(category, index)   Echoes for the core categories
		Forge.person(job, index)     working people for the jobs in Professions
	Each Echo gets its own role, stat bias, look, five abilities assembled from about 90
	parameterised mechanics, and category wording. Echoes are labelled in game; they are not
	passed off as hand-authored. To promote one, copy its row into a Roster module and edit.
]]
local RS = game:GetService("ReplicatedStorage")
local Rng = require(RS.Shared.Rng)
local LookSpec = require(RS.UIAssets.LookSpec)
local Rarity = require(RS.Shared.Rarity)
local Factory = require(script.Parent.Factory)
local Categories = require(script.Parent.Categories)
local People = require(script.Parent.People)

local Forge = {}

-- nouns | skill objects | looks (one is picked, colours and body vary) | basic styles
local BANK: { [string]: { string } } = {
	Basketball = { "Guard,Rebounder,Sharpshooter,Playmaker,Rim Runner,Dunker,Streetballer,Shot Blocker", "Dunk,Crossover,Rebound,Fadeaway,Fast Break,Alley-Oop", "top=jersey legs=shorts held=basketball;hat=headband top=jersey legs=shorts held=basketball;top=hoodie held=basketball", "ball,smash" },
	Soccer = { "Striker,Winger,Sweeper,Midfielder,Goalkeeper,Forward,Libero,Dribbler", "Volley,Cross,Slide Tackle,Header,Through Ball,Penalty", "top=jersey legs=shorts held=soccer;hat=headband top=jersey legs=shorts held=soccer;top=tee legs=shorts held=gloves", "ball,kick" },
	Football = { "Linebacker,Quarterback,Receiver,Kicker,Lineman,Safety,Running Back,Blitzer", "Blitz,Spiral,Tackle,Screen Pass,Goal Line,Hail Throw", "hat=knight top=jersey held=football;top=jersey face=paint held=football;hat=cap top=hoodie held=football", "ball,smash" },
	Baseball = { "Pitcher,Slugger,Catcher,Shortstop,Outfielder,Base Stealer,Closer,Umpire", "Fastball,Home Run,Bunt,Curveball,Double Play,Line Drive", "hat=cap top=jersey held=bat;hat=cap top=jersey held=gloves;hat=hardhat top=jersey held=bat", "ball,smash" },
	Hockey = { "Goalie,Enforcer,Center,Defender,Skater,Sniper,Blueliner,Blocker", "Slapshot,Body Check,Power Play,Breakaway,Face-Off,Deke", "hat=knight top=jersey held=stick;top=jersey held=stick;hat=visor top=jersey held=stick", "puck,smash" },
	Tennis = { "Server,Baseliner,Volleyer,Contender,Ace,Smasher,Challenger,Returner", "Serve,Backhand,Smash,Drop Shot,Rally,Match Point", "hat=visor top=tee legs=shorts held=racket;hat=headband top=tee legs=shorts held=racket;hair=ponytail top=tee legs=shorts held=tennis", "ball,smash" },
	["Video Makers"] = { "Vlogger,Reviewer,Prankster,Editor,Director,Collector,Animator,Critic", "Thumbnail,Jump Cut,Cliffhanger,Intro,Montage,End Card", "top=hoodie held=camera;hat=cap top=tee held=camera;face=glasses top=vest held=phone", "star,bolt" },
	Streamers = { "Raider,Moderator,Broadcaster,Commentator,Host,Headliner,Showrunner,Clipper", "Raid,Emote,Overlay,Marathon,Clip,Hype Train", "hat=headphones top=hoodie held=controller;hat=headphones top=tee held=mic;face=shades top=hoodie held=phone", "spark,note" },
	Musicians = { "Drummer,Guitarist,Bassist,Vocalist,Cellist,DJ,Composer,Busker", "Riff,Crescendo,Encore,Bass Drop,Chorus,Solo", "top=vest held=guitar;hat=beret top=coat held=mic;hat=headphones top=tee held=mic", "note,smash" },
	Gamers = { "Speedrunner,Tactician,Comboist,Sharpshot,Grandmaster,Healer,Modder,Pro", "Combo,Respawn,Power-Up,Quick Save,Boss Rush,Glitch", "hat=headphones top=hoodie held=controller;hat=cap top=tee held=controller;face=glasses top=hoodie held=cards", "spark,card" },
	Construction = { "Welder,Crane Operator,Foreman,Roofer,Mason,Surveyor,Demolisher,Electrician", "Girder,Foundation,Wrecking Ball,Scaffold,Rivet,Cement", "hat=hardhat top=vest held=hammer;hat=hardhat top=overalls held=drill;hat=hardhat top=vest held=wrench", "smash,wrench" },
	Chefs = { "Baker,Butcher,Saucier,Sushi Master,Pastry Chef,Grill Master,Head Chef,Spice Trader", "Flambe,Souffle,Broth,Cleaver Cut,Spice Rub,Reduction", "hat=chef top=apron held=pan;hat=chef top=coat held=dagger;hat=bandana top=apron held=pan", "flame,slash" },
	Scientists = { "Chemist,Physicist,Botanist,Geologist,Virologist,Inventor,Biologist,Astronomer", "Reaction,Hypothesis,Isotope,Catalyst,Formula,Specimen", "top=coat held=flask;face=glasses top=coat held=flask;face=glasses hair=spiky:white top=coat held=book", "bolt,spark" },
	Police = { "Detective,Patroller,Negotiator,Marshal,Inspector,K9 Handler,Sheriff,Cadet", "Siren,Roadblock,Stakeout,Warrant,Pursuit,Backup", "hat=police top=uniform held=baton;hat=police top=uniform held=shield;hat=beret top=coat held=torch", "smash,bolt" },
	Firefighters = { "Hose Captain,Ladder Climber,Medic,Smokejumper,Engine Driver,Rescuer,Fire Marshal,Rookie", "Backdraft,Ladder,Hydrant,Firebreak,Rescue,Alarm", "hat=firehat top=coat held=axe;hat=firehat top=coat held=hose back=tank;hat=firehat face=mask top=coat held=axe", "water,slash" },
	Doctors = { "Surgeon,Nurse,Paramedic,Pharmacist,Field Doctor,Healer,Chief Surgeon,Radiologist", "Diagnosis,Bandage,Injection,Checkup,Transfusion,Prescription", "face=mask top=coat held=syringe;hat=headband top=coat held=clipboard;face=glasses top=coat held=flask", "bolt,orb" },
	Leaders = { "Mayor,Governor,Senator,Ambassador,President,Chancellor,Orator,Strategist", "Decree,Veto,Speech,Treaty,Ballot,Motion", "top=suit held=gavel;hat=tophat top=suit held=briefcase;top=suit held=flag", "smash,book" },
	Knights = { "Squire,Paladin,Lancer,Castellan,Errant,Gatekeeper,Champion,Bannerman", "Charge,Bulwark,Oath,Joust,Vigil,Sunder", "hat=knight top=armor held=sword;hat=knight top=armor held=spear back=cape;top=armor held=greatsword", "slash,stab" },
	Wizards = { "Pyromancer,Diviner,Alchemist,Rune Scribe,Enchanter,Cryomancer,Conjurer,Hexer", "Rune,Incantation,Familiar,Ward,Comet,Sigil", "hat=wizard top=robe legs=robe held=staff;hat=hood top=robe legs=robe held=wand;hat=wizard top=robe legs=robe face=bigbeard held=orb", "orb,flame" },
	Pirates = { "Corsair,Navigator,Cannoneer,Quartermaster,Boatswain,Smuggler,Lookout,Captain", "Broadside,Plunder,Boarding Party,Riptide,Cannonade,Mutiny", "hat=pirate top=coat held=cutlass;hat=bandana face=eyepatch top=vest held=cutlass;hat=pirate face=beard top=coat held=blaster", "slash,bolt" },
	Ninjas = { "Shinobi,Shadow Runner,Poisoner,Kite Rider,Scout,Blade Dancer,Smoke Master,Roof Walker", "Smoke Bomb,Shuriken,Vanish,Ambush,Shadow Step,Silent Cut", "hat=ninja top=gi held=katana;hat=ninja top=gi held=dagger;hat=hood face=mask top=gi held=whip", "star,slash" },
	Mythology = { "Oracle,Demigod,Nymph,Harpy,Minotaur,Rune Seer,Gorgon,Hearth Spirit", "Prophecy,Thunder,Labyrinth,Golden Fleece,Underworld,Omen", "hat=laurel top=tunic held=trident;hat=laurel top=tunic held=bow;hat=horns top=tunic held=axe", "spark,stab" },
	Historical = { "Scribe,Centurion,Cartographer,Blacksmith,Court Jester,Duelist,Merchant,Falconer", "Chronicle,Phalanx,Expedition,Decree,Siege,Invention", "hat=beret top=tunic held=book;hat=knight top=tunic held=spear;hat=feather top=coat held=scythe", "book,stab" },
	Animals = { "Hunter,Prowler,Burrower,Alpha,Stalker,Nightstalker,Guardian,Wanderer", "Pounce,Howl,Maul,Nest,Stampede,Territory", "beast=wolf;beast=cat;beast=bear;beast=bird;beast=frog;beast=turtle;beast=snake;beast=shark", "bite,claw" },
	Monsters = { "Lurker,Devourer,Shambler,Spawn,Gazer,Creeper,Broodling,Dweller", "Gnash,Curse,Ooze,Feast,Terror,Spore", "beast=slime;beast=ghost;beast=eye;beast=spider;beast=bat;beast=mimic;beast=treant;beast=dragon", "bite,orb" },
	Explorers = { "Spelunker,Trailblazer,Archaeologist,Diver,Mountaineer,Ranger,Mapmaker,Treasure Seeker", "Expedition,Grapple,Discovery,Avalanche,Campfire,Compass", "hat=miner top=vest held=torch back=pack;hat=visor top=coat held=whip;hat=feather top=vest held=bow back=quiver", "arrow,smash" },
	Robots = { "Sentinel,Battle Unit,Drone Pilot,Android,Cyborg,Prototype,Destroyer,Guardian Unit", "Overclock,Firewall,Subroutine,Laser,Reboot,Protocol", "beast=robot;beast=mech;beast=robot", "laser,smash" },
	Astronauts = { "Pilot,Moonwalker,Engineer,Commander,Starfighter,Deep Diver,Xenologist,Star Captain", "Orbit,Airlock,Gravity,Launch,Re-Entry,Meteor", "hat=space top=space held=blaster back=tank;hat=space top=space held=flag back=tank;hat=space top=space held=wrench", "laser,wrench" },
	Superheroes = { "Vigilante,Hero,Speedster,Guardian,Protector,Crusader,Avatar,Savior", "Uppercut,Rescue,Heroics,Shockwave,Justice,Flight", "hat=cowl top=tunic back=cape held=none;face=mask top=tunic back=cape held=gloves;hair=swept top=tunic back=cape held=shield", "punch,laser" },
	Villains = { "Mastermind,Henchman,Saboteur,Warlord,Trickster,Overlord,Thief,Schemer", "Doom Ray,Betrayal,Scheme,Trap,Domination,Ransom", "face=mask top=suit held=blaster;hat=horns top=robe back=cape held=scythe;hat=tophat face=mustache top=suit held=cards", "laser,slash" },
}

-- Names. People get a first and last name; beasts, monsters and robots get their own style.
-- Every name is used once across the whole game.
local FIRST = ("Aiden,Alina,Amir,Anika,Ansel,Arlo,Asha,Aspen,Astra,Aya,Blaine,Briar,Caius,Callum,Cassia,Celeste,Cyrus,Dahlia,Damon,Darius,Delia,Dorian,Eira,Elias,Elio,Ember,Emrys,Enzo,Esme,Ezra,"
	.. "Farah,Felicia,Finnick,Gideon,Gwen,Hana,Harlan,Hugo,Idris,Ingrid,Iris,Isla,Jace,Jasper,Joss,Kaida,Kairo,Kaya,Keira,Kellan,Kira,Lana,Lars,Layla,Lennox,Liora,Logan,Lyra,Malik,Mara,"
	.. "Marek,Mika,Mira,Nadia,Naomi,Nico,Niko,Nola,Odin,Onyx,Orla,Osric,Phoenix,Quinn,Rafe,Remy,Rhea,Ronan,Rowena,Rune,Ryder,Saskia,Selah,Silas,Sienna,Sora,Stella,Talia,Tariq,Thea,"
	.. "Tobin,Uma,Valen,Vera,Viktor,Willa,Xander,Yara,Yuki,Zeke"):split(",")
local LAST = ("Ashford,Blackwood,Brightwell,Briggs,Calder,Castell,Crane,Creed,Crowe,Dane,Darkwater,Drake,Draven,Dusk,Everhart,Falk,Falcone,Farrow,Fenwick,Flint,Frostborn,Gale,Garrick,Greyson,Griffin,Hale,Halloway,Hawke,Haze,Holt,"
	.. "Hunter,Ironside,Ives,Kestrel,Keyes,Kingsley,Knox,Lancaster,Lark,Locke,Lockhart,Lowell,Maddox,Marlowe,Marsh,Mercer,Mori,Nash,Nightingale,North,Oakes,Okoye,Onuma,Park,Pierce,Porter,Quill,Rayne,Redwood,Rhodes,"
	.. "Ridge,Rook,Rourke,Ryker,Sato,Sawyer,Shaw,Silver,Skye,Slade,Sparrow,Starling,Stormborn,Stryker,Sutter,Tanaka,Thorne,Torres,Tremaine,Tycho,Vance,Vaughn,Verne,Volt,Voronin,Ward,Wells,West,Whitlock,Wilde,"
	.. "Winterbourne,Wolfram,Wraith,Wycliffe,Yates,York,Zephyr,Zhao,Zimmer,Zorin,"
	.. "Archer,Arden,Atwood,Barlow,Beaumont,Bishop,Blackthorn,Bolt,Bramwell,Cade,Carver,Chandra,Cross,Devereaux,Dravik,Eastwick,Emberly,Fairfax,Forge,Frost,Galloway,Grimshaw,Hargrove,Hart,Hayes,"
	.. "Hollow,Irons,Jang,Kane,Kato,Langley,Lindqvist,Mendoza,Moon,Nakamura,Novak,Okafor,Petrov,Ravenhill,Reeves,Santos,Sinclair,Stark,Steele,Stone,Storm,Vale,Vega,Wolfe,Wren"):split(",")
local COMPOUND: { [string]: { { string } } } = {
	Animals = {
		("Ash,Black,Blaze,Cinder,Dawn,Dread,Dusk,Ember,Frost,Ghost,Gold,Iron,Night,Rust,Shadow,Silver,Snow,Steel,Stone,Storm,Swift,Thorn,Thunder,Wild"):split(","),
		("fang,claw,pelt,mane,howl,tail,stride,hide,maw,paw,runner,hunter,talon,heart,eye,strike,back,scar,prowl"):split(","),
	},
	Monsters = {
		("Az,Bal,Drak,Fen,Gor,Grim,Hex,Kar,Krag,Mal,Mor,Nar,Oz,Rath,Sar,Skal,Thul,Ul,Var,Vex,Vol,Xar,Yor,Zul"):split(","),
		("goth,rak,moth,dros,vok,thar,zul,neth,gash,mor,ghul,kesh,rax,vorn,dun,zeth,gor,lith,nok"):split(","),
	},
	Robots = {
		("Apex,Argus,Axiom,Bastion,Cipher,Cobalt,Delta,Echo,Epsilon,Helix,Ion,Kilo,Matrix,Nexus,Omega,Onyx,Orbit,Pulse,Raptor,Sigma,Tempest,Vector,Vertex,Zenith"):split(","),
		("-1,-2,-3,-4,-5,-6,-7,-8,-9,-10,-11,-12,-13,-X,-Z,-V,-R,-K,-S"):split(","),
	},
}
-- A category's place in Categories.order picks its share of the names, so add new ones at the end.
local SLOTS = 32

local function nameOf(category: string, n: number): string
	local parts = COMPOUND[category]
	if parts then
		-- 37 and 5 share no factor with the list sizes, so all pairs come up before any repeats
		local a, b = parts[1], parts[2]
		return a[(n * 5) % #a + 1] .. b[(n * 37 + math.floor(n / (#a * #b))) % #b + 1]
	end
	local total = #FIRST * #LAST
	local p = ((n * SLOTS + (table.find(Categories.order, category) :: number) - 1) * 3137) % total
	return FIRST[p % #FIRST + 1] .. " " .. LAST[math.floor(p / #FIRST) + 1]
end

-- Each mechanic: { wording, vfx, maker }. r(a, b) rolls a value, w(a, b) a whole number.
type Roll = (number, number) -> any
local ATTACK: { { any } } = {
	{ "Crushing", "slam", function(r: Roll, w: Roll) return `enemy:dmg {r(1.7, 2.3)},stun {r(0.8, 1.3)}` end },
	{ "Rapid", "slash", function(r, w) return `enemy*{w(3, 5)}:dmg {r(0.5, 0.65)}` end },
	{ "Scattered", "star", function(r, w) return `rand*{w(4, 6)}:dmg {r(0.45, 0.6)}` end },
	{ "Searing", "fire", function(r, w) return `enemy:dmg {r(1.3, 1.8)},burn {r(0.2, 0.32)}/{w(3, 5)}` end },
	{ "Ragged", "slash", function(r, w) return `enemy:dmg {r(1.3, 1.7)},bleed {r(0.22, 0.34)}/{w(4, 6)}` end },
	{ "Sweeping", "slash", function(r, w) return `splash:dmg {r(1.2, 1.7)}` end },
	{ "Thunderous", "storm", function(r, w) return `all:dmg {r(0.7, 1)},slow {w(15, 28)}/{w(3, 4)}` end },
	{ "Finishing", "slash", function(r, w) return `weak:leap,dmg {r(1.7, 2.2)},exec {w(50, 90)}` end },
	{ "Piercing", "beam", function(r, w) return `far:dmg {r(1.8, 2.4)},pierce {w(35, 65)}` end },
	{ "Thirsting", "slash", function(r, w) return `enemy:dmg {r(1.6, 2.2)},leech {w(30, 55)}` end },
	{ "Armor-Breaking", "slam", function(r, w) return `strong:dmg {r(1.5, 2)},sunder {w(20, 35)}/{w(4, 6)}` end },
	{ "Reckless", "slam", function(r, w) return `self:selfhurt {w(6, 12)}; enemy:dmg {r(2.6, 3.3)}` end },
	{ "Flowing", "slash", function(r, w) return `enemy:dmg {r(1.4, 1.9)}; self:spdup {w(15, 28)}/{w(4, 6)}` end },
	{ "Shoving", "slam", function(r, w) return `splash:dmg {r(1, 1.4)},knock {w(2, 4)}` end },
}
local MAGIC: { { any } } = {
	{ "Blazing", "fire", function(r, w) return `splash:mag {r(1, 1.4)},burn {r(0.16, 0.26)}/{w(3, 5)}` end },
	{ "Frozen", "ice", function(r, w) return `enemy:mag {r(1.5, 2)},freeze {r(0.9, 1.4)}` end },
	{ "Cascading", "arcane", function(r, w) return `rand*{w(4, 6)}:mag {r(0.42, 0.58)}` end },
	{ "Venomous", "venom", function(r, w) return `all:mag {r(0.4, 0.6)},poison {r(0.14, 0.22)}/{w(4, 6)}` end },
	{ "Focused", "beam", function(r, w) return `strong:mag {r(2.1, 2.9)}` end },
	{ "Hexing", "hex", function(r, w) return `enemy:mag {r(1.3, 1.7)},mark {w(12, 22)}/{w(4, 6)}` end },
	{ "Chilling", "ice", function(r, w) return `all:mag {r(0.6, 0.85)},slow {w(18, 30)}/{w(3, 5)}` end },
	{ "Siphoning", "arcane", function(r, w) return `enemy:mag {r(1.4, 1.9)},drain {w(12, 25)}; self:energy {w(8, 14)}` end },
}
local MEND: { { any } } = {
	{ "Restoring", "heal", function(r, w) return `ally:heal {r(1.4, 1.9)}` end },
	{ "Shared", "heal", function(r, w) return `allies:heal {r(0.65, 0.95)}` end },
	{ "Lingering", "heal", function(r, w) return `allies:hot {r(0.16, 0.24)}/{w(4, 6)}` end },
	{ "Protective", "shield", function(r, w) return `allies:shield {r(0.65, 0.95)}` end },
	{ "Guarding", "shield", function(r, w) return `ally:shield {r(1.1, 1.5)},guard {w(15, 25)}/{w(3, 5)}` end },
	{ "Cleansing", "heal", function(r, w) return `ally:heal {r(1, 1.4)},cleanse; allies:resup {w(15, 25)}/5` end },
}
local BOOST: { { any } } = {
	{ "Rallying", "buff", function(r, w) return `allies:atkup {w(12, 20)}/{w(4, 6)},spup {w(12, 20)}/{w(4, 6)}` end },
	{ "Hastening", "buff", function(r, w) return `allies:spdup {w(12, 22)}/{w(4, 6)}` end },
	{ "Energizing", "buff", function(r, w) return `allies:energy {w(8, 14)}` end },
	{ "Sharpening", "buff", function(r, w) return `self:critup {w(18, 30)}/{w(5, 7)},atkup {w(12, 22)}/{w(5, 7)}` end },
	{ "Slippery", "smoke", function(r, w) return `self:evaup {w(18, 28)}/{w(4, 6)},energy {w(8, 14)}` end },
}
local WALL: { { any } } = {
	{ "Defiant", "shout", function(r, w) return `all:taunt {r(2.5, 4)}; self:guard {w(20, 32)}/{w(4, 5)}` end },
	{ "Steadfast", "shield", function(r, w) return `self:shield {r(2, 2.8)},thorns {w(15, 30)}/{w(5, 7)}` end },
	{ "Fortified", "shield", function(r, w) return `self:defup {w(30, 50)}/{w(5, 7)}; allies:shield {r(0.6, 0.9)}` end },
	{ "Rooted", "shield", function(r, w) return `self:hot {r(0.4, 0.6)}/{w(4, 6)},resup {w(20, 40)}/{w(5, 7)}` end },
}
local CONTROL: { { any } } = {
	{ "Blinding", "hex", function(r, w) return `all:blind {w(18, 30)}/{w(4, 5)},weaken {w(10, 18)}/{w(4, 5)}` end },
	{ "Snaring", "leaves", function(r, w) return `splash:mag {r(0.7, 1)},root {r(1.4, 2.2)}` end },
	{ "Silencing", "hex", function(r, w) return `strong:mag {r(1, 1.4)},silence {r(2.5, 4)}` end },
	{ "Weakening", "hex", function(r, w) return `strong:weaken {w(25, 38)}/{w(4, 6)},drain {w(18, 35)}` end },
	{ "Stunning", "storm", function(r, w) return `rand*2:mag {r(0.7, 1)},stun {r(0.7, 1.1)}` end },
	{ "Exposing", "hex", function(r, w) return `splash:mark {w(14, 24)}/{w(4, 6)},sunder {w(18, 30)}/{w(4, 6)}` end },
}
local SUMMON: { { any } } = {
	{ "Calling", "portal", function(r, w) return `self:summon {({ "spirit", "wolf_pup", "imp", "wisp" })[w(1, 4)]} {w(1, 2)}` end },
	{ "Assembling", "portal", function(r, w) return `self:summon {({ "drone", "turret", "golem_shard", "sprout" })[w(1, 4)]} 1; allies:spup {w(8, 14)}/5` end },
}
local ULT_ATTACK: { { any } } = {
	{ "Final", "slam", function(r, w) return `all:dmg {r(1.7, 2.3)},stun {r(0.8, 1.4)}` end },
	{ "Legendary", "slash", function(r, w) return `enemy*{w(6, 9)}:dmg {r(0.62, 0.78)}` end },
	{ "Merciless", "slash", function(r, w) return `weak:leap,dmg {r(3.8, 4.8)},exec {w(50, 90)}` end },
	{ "Unstoppable", "buff", function(r, w) return `self:atkup {w(35, 55)}/8,spdup {w(25, 40)}/8,hot {r(0.4, 0.7)}/8` end },
	{ "Raining", "star", function(r, w) return `rand*{w(9, 13)}:dmg {r(0.5, 0.62)}` end },
}
local ULT_MAGIC: { { any } } = {
	{ "Grand", "storm", function(r, w) return `all:mag {r(1.8, 2.5)}` end },
	{ "Endless", "fire", function(r, w) return `all:mag {r(0.9, 1.3)},burn {r(0.28, 0.4)}/{w(5, 7)}` end },
	{ "Absolute", "ice", function(r, w) return `all:mag {r(1, 1.4)},freeze {r(1.3, 2)}` end },
	{ "Collapsing", "arcane", function(r, w) return `all:mag {r(1, 1.4)},mark {w(18, 28)}/7,weaken {w(15, 25)}/7` end },
}
local ULT_MEND: { { any } } = {
	{ "Miraculous", "heal", function(r, w) return `allies:heal {r(1.5, 2.1)},cleanse,guard {w(15, 25)}/5` end },
	{ "Undying", "heal", function(r, w) return `self:revive {w(35, 55)}; allies:heal {r(0.9, 1.3)}` end },
	{ "Triumphant", "buff", function(r, w) return `allies:shield {r(1.1, 1.6)},atkup {w(18, 28)}/7,spup {w(18, 28)}/7` end },
}
local ULT_WALL: { { any } } = {
	{ "Immovable", "shield", function(r, w) return `all:taunt 4; self:shield {r(3, 4)},guard {w(30, 45)}/6; allies:shield {r(0.8, 1.2)}` end },
	{ "Towering", "slam", function(r, w) return `all:dmg {r(1.5, 2)},knock 3,slow 35/5; self:hot {r(0.6, 0.9)}/6` end },
}
local ULT_SUMMON: { { any } } = {
	{ "Summoned", "portal", function(r, w) return `self:summon {({ "spirit", "skeleton", "wolf_pup", "imp", "drone" })[w(1, 5)]} 3; allies:atkup {w(12, 22)}/8,spup {w(12, 22)}/8` end },
	{ "Colossal", "portal", function(r, w) return `self:summon golem_shard 2; all:mag {r(0.8, 1.2)}` end },
}

local PASSIVE: { { any } } = {
	{ "Momentum", function(r, w) return `onhit > self:satk {w(2, 4)}/{w(8, 12)}` end },
	{ "Study", function(r, w) return `oncast > self:ssp {w(4, 7)}/{w(5, 8)}` end },
	{ "Tempo", function(r, w) return `onhit > self:sspd {w(1, 3)}/{w(8, 12)}` end },
	{ "Aftershock", function(r, w) return `onhit {w(10, 18)}% > splash:dmg {r(0.4, 0.7)}` end },
	{ "Spark", function(r, w) return `oncrit cd1 > rand:mag {r(0.5, 0.8)}` end },
	{ "Bloodrush", function(r, w) return `onkill > self:heal {r(0.9, 1.5)},spdup {w(15, 25)}/5` end },
	{ "Thick Skin", function(r, w) return `onhurt cd1 > self:sdef {w(3, 6)}/{w(6, 10)}` end },
	{ "Second Wind", function(r, w) return `onlow > self:heal {r(1.6, 2.4)},guard {w(20, 35)}/5` end },
	{ "Sidestep", function(r, w) return `ondodge > self:energy {w(6, 11)},critup {w(10, 20)}/4` end },
	{ "Venom Edge", function(r, w) return `onhit {w(18, 30)}% > enemy:poison {r(0.14, 0.24)}/4` end },
	{ "Cold Touch", function(r, w) return `onhit {w(18, 30)}% > enemy:slow {w(15, 28)}/3` end },
	{ "Steady Pulse", function(r, w) return `every {w(5, 8)} > ally:heal {r(0.45, 0.75)}` end },
	{ "Battery", function(r, w) return `every {w(6, 9)} > allies:energy {w(3, 6)}` end },
	{ "Vengeance", function(r, w) return `onallydeath > self:atkup {w(25, 40)}/10,spup {w(25, 40)}/10` end },
	{ "Opening Act", function(r, w) return `onstart > self:energy {w(25, 45)}` end },
	{ "Vanguard", function(r, w) return `onstart > allies:shield {r(0.4, 0.7)}` end },
	{ "Curtain Call", function(r, w) return `onult > self:shield {r(1, 1.6)},regenup {w(30, 60)}/6` end },
	{ "Kindness", function(r, w) return `onheal cd2 > ally:defup {w(15, 28)}/4` end },
	{ "Exploit", function(r, w) return `onhit {w(15, 25)}% > enemy:sunder {w(12, 22)}/4` end },
	{ "Keen Rhythm", function(r, w) return `onhit > self:scrit {w(1, 3)}/{w(8, 12)}` end },
}
local TRAIT: { { any } } = {
	{ "Underdog", function(r, w) return `vsstrong: dmg {w(12, 22)}` end }, { "Unbreakable", function(r, w) return `lowhp: taken -{w(18, 30)}` end },
	{ "Opportunist", function(r, w) return `vslow: dmg {w(18, 32)}` end }, { "Treasure Hunter", function(r, w) return `always: loot {w(8, 16)}` end },
	{ "Captain", function(r, w) return `team: atk {w(3, 6)}, sp {w(3, 6)}` end }, { "Last Stand", function(r, w) return `perdead: dmg {w(8, 14)}, taken -{w(3, 6)}` end },
	{ "Giant Slayer", function(r, w) return `vsboss: dmg {w(14, 26)}` end }, { "Fast Starter", function(r, w) return `early: spd {w(18, 30)}` end },
	{ "Slow Burn", function(r, w) return `late: dmg {w(15, 28)}` end }, { "Penny Pincher", function(r, w) return `always: coins {w(10, 20)}` end },
	{ "Mentor", function(r, w) return `always: xp {w(10, 20)}` end }, { "Crowd Pleaser", function(r, w) return `crowd: dmg {w(10, 18)}, spd {w(4, 9)}` end },
	{ "Duelist", function(r, w) return `duel: dmg {w(14, 26)}, crit {w(5, 10)}` end }, { "Tactician", function(r, w) return `vsdebuff: dmg {w(12, 22)}` end },
	{ "Fresh Legs", function(r, w) return `highhp: spd {w(8, 16)}, atk {w(5, 10)}` end }, { "Loner", function(r, w) return `alone: dmg {w(35, 60)}, taken -{w(15, 25)}` end },
	{ "Team Spirit", function(r, w) return `perally: dmg {w(2, 4)}` end }, { "Safe Hands", function(r, w) return `shielded: dmg {w(10, 20)}` end },
	{ "Hardy", function(r, w) return `team: hp {w(3, 6)}` end }, { "Cornered", function(r, w) return `lowhp: spd {w(15, 28)}, crit {w(8, 15)}` end },
	{ "First Blow", function(r, w) return `vshigh: dmg {w(12, 20)}` end }, { "Outnumbered", function(r, w) return `perfoe: taken -{w(2, 4)}` end },
}

-- role -> { weight-ordered rarity-agnostic pools for skill 1, skill 2, ultimate }, passive bias, stat biases
local PLAN: { [string]: { any } } = {
	Tank = { { WALL }, { ATTACK, WALL }, { ULT_WALL }, { "def++ hp+ spd-", "hp++ res+ atk-", "res++ def+ eva-", "hp+ def+ regen+ spd-" } },
	Warrior = { { ATTACK }, { ATTACK, BOOST, WALL }, { ULT_ATTACK }, { "atk+ def+ spd-", "hp+ atk+ acc-", "spd+ atk+ def-", "def+ regen+ crit-" } },
	Assassin = { { ATTACK }, { ATTACK, BOOST }, { ULT_ATTACK }, { "crit++ hp-", "spd++ def-", "eva++ atk-", "cdmg++ acc-" } },
	Berserker = { { ATTACK }, { ATTACK, BOOST }, { ULT_ATTACK }, { "atk++ def-", "spd+ atk+ res-", "hp+ cdmg+ acc-", "crit+ atk+ eva-" } },
	Mage = { { MAGIC }, { MAGIC, CONTROL }, { ULT_MAGIC }, { "sp++ hp-", "regen++ sp-", "sp+ res+ spd-", "range+ sp+ def-" } },
	Support = { { MEND }, { MEND, BOOST }, { ULT_MEND }, { "sp++ atk-", "regen++ hp-", "hp+ res+ spd-", "spd+ sp+ def-" } },
	Summoner = { { SUMMON }, { MAGIC, MEND, BOOST }, { ULT_SUMMON }, { "sp++ spd-", "regen++ atk-", "hp+ sp+ eva-", "def+ sp+ acc-" } },
	Marksman = { { ATTACK }, { ATTACK, BOOST }, { ULT_ATTACK }, { "atk++ hp-", "crit+ range+ def-", "spd++ atk-", "acc+ cdmg+ eva-" } },
	Controller = { { CONTROL }, { CONTROL, MAGIC }, { ULT_MAGIC }, { "sp+ acc+ atk-", "regen+ spd+ hp-", "hp+ res+ sp-", "spd++ def-" } },
	Specialist = { { ATTACK, MAGIC }, { CONTROL, MEND, BOOST }, { ULT_ATTACK, ULT_MAGIC }, { "atk+ sp+ hp-", "regen+ crit+ def-", "spd+ eva+ atk-", "hp+ sp+ spd-" } },
}
local ROLES = { "Warrior", "Tank", "Mage", "Assassin", "Support", "Marksman", "Berserker", "Controller", "Summoner", "Specialist" }
local RARITIES: { { any } } = { { "Common", 34 }, { "Uncommon", 26 }, { "Rare", 18 }, { "Epic", 11 }, { "Legendary", 6 }, { "Mythic", 3 }, { "Divine", 1.2 }, { "Celestial", 0.6 }, { "Transcendent", 0.3 }, { "Secret", 0.1 } }
local HAIR = ("short spiky long bun afro mohawk ponytail curly bob swept braids"):split(" ")
local HAIR_COLORS = ("brown black amber rust white crimson violet teal pink slate"):split(" ")
local COLORS = {}
for name in LookSpec.colors do
	table.insert(COLORS, name)
end
table.sort(COLORS)

Forge.MAX_PER_CATEGORY = 448

local function dice(rng: Random): (Roll, Roll)
	return function(a, b)
		return math.floor(rng:NextNumber(a, b) * 100 + 0.5) / 100
	end, function(a, b)
		return rng:NextInteger(a, b)
	end
end

-- Returns a function that builds skills, never repeating a mechanic within one hero.
local function skillMaker(rng: Random, r: Roll, w: Roll): ({ any }, string, string) -> string
	local used = {}
	return function(pools, object, cost)
		local m
		for _ = 1, 12 do
			m = Rng.pick(rng, Rng.pick(rng, pools))
			if not used[m[1]] then
				break
			end
		end
		used[m[1]] = true
		return m[1] .. " " .. object .. "|" .. cost .. "|" .. m[3](r, w) .. "|" .. m[2]
	end
end

-- Back-line roles attack from range and front-line roles up close, whatever the job.
local function fitStyle(roleName: string, style: string, styles: { string }): string
	if (roleName == "Marksman" or roleName == "Mage" or roleName == "Support" or roleName == "Summoner") and Factory.MELEE[style] then
		for _, s in styles do
			if not Factory.MELEE[s] then
				style = s
			end
		end
	elseif (roleName == "Tank" or roleName == "Assassin") and not Factory.MELEE[style] then
		style = roleName == "Tank" and "smash" or "stab"
	end
	return style
end

function Forge.row(category: string, index: number): { string }
	local bank = BANK[category]
	assert(bank, "Forge has no word bank for " .. category)
	assert(index <= Forge.MAX_PER_CATEGORY, "Forge word bank exhausted; add names")
	local rng = Rng.from("echo/" .. category .. "/" .. index)
	local r, w = dice(rng)
	local nouns, objects, looks, styles = bank[1]:split(","), bank[2]:split(","), bank[3]:split(";"), bank[4]:split(",")
	local n = index - 1
	local nounIndex = n % #nouns
	local name = nameOf(category, n)
	local roleName = ROLES[(n * 3 + Rng.hash(category)) % #ROLES + 1]
	local plan = PLAN[roleName]
	Rng.shuffle(rng, objects)

	local skill = skillMaker(rng, r, w)
	local s1 = skill(plan[1], objects[1], tostring(w(6, 9)))
	local s2 = skill(plan[2], objects[2], tostring(w(9, 13)))
	local ult = skill(plan[3], objects[3], tostring(w(17, 24) * 5))
	local passive, trait = Rng.pick(rng, PASSIVE), Rng.pick(rng, TRAIT)

	local look = Rng.pick(rng, looks)
	local c1, c2 = Rng.pick(rng, COLORS), Rng.pick(rng, COLORS)
	if c1 == c2 then
		c2 = c1 == "white" and "black" or "white"
	end
	if not look:find("beast=") then
		look = `s{w(1, 6)} {look:find("hair=") and "" or `hair={Rng.pick(rng, HAIR)}:{Rng.pick(rng, HAIR_COLORS)} `}{look}`
	end
	local style = fitStyle(roleName, Rng.pick(rng, styles), styles)
	return {
		name, Rng.weighted(rng, RARITIES), roleName, Rng.pick(rng, plan[4]), look .. " c=" .. c1 .. "/" .. c2,
		objects[4] .. "|" .. style, s1, s2, ult,
		passive[1] .. "|" .. passive[2](r, w), trait[1] .. "|" .. trait[2](r, w),
		"An Echo from the Rift who fights as " .. (nouns[nounIndex + 1]:find("^[AEIOU]") and "an " or "a ") .. nouns[nounIndex + 1]:lower() .. ".",
	}
end

-- Working people ----------------------------------------------------------------------
-- Rarity by place, repeating every 40. The 40th is the job's star; every field has all four
-- of the rarest kinds among its stars.
local LADDER: { { any } } = { { 13, "Common" }, { 23, "Uncommon" }, { 30, "Rare" }, { 35, "Epic" }, { 38, "Legendary" }, { 39, "Mythic" } }
local STARS = ("Divine Celestial Divine Transcendent Divine Celestial Secret Divine Celestial Divine Transcendent Celestial Divine Divine Secret Celestial Transcendent Divine"):split(" ")
local ACCENTS = ("white silver cream slate black navy tan sky amber mint"):split(" ")
local PEOPLE_SLOTS = 64

-- The researched jobs have 3 to 24 people each, so rarity is shared out over a whole field:
-- everyone gets a place in line that jumps around the jobs, and the line is cut by these shares.
local SHARES: { { any } } = { { "Secret", 0.004 }, { "Transcendent", 0.007 }, { "Celestial", 0.01 }, { "Divine", 0.018 }, { "Mythic", 0.035 }, { "Legendary", 0.07 }, { "Epic", 0.12 }, { "Rare", 0.18 }, { "Uncommon", 0.25 } }
local lines: { [any]: { string } } = {}

local function fieldRarities(field: any): { string }
	local list = lines[field]
	if not list then
		local n = field.people
		local order = table.create(n)
		local offset = Rng.hash(field.id) % 997 / 997
		for i = 1, n do
			order[i] = { i, (i * 0.6180339887 + offset) % 1 }
		end
		table.sort(order, function(a, b)
			return a[2] < b[2]
		end)
		list = table.create(n, "Common")
		local at = 0
		for _, share in SHARES do
			for _ = 1, math.max(math.floor(n * share[2] + 0.5), 1) do
				at += 1
				if order[at] then
					list[order[at][1]] = share[1]
				end
			end
		end
		lines[field] = list
	end
	return list
end

-- Name and rarity only: cheap enough to list the whole roster when the game starts.
function Forge.personHead(job: string, index: number): (string, string)
	local info = Categories.jobs[job]
	if info.fact then
		local a, b = People.worldFirst, People.worldLast
		-- 7919 is prime and shares no factor with the list sizes, so nobody shares a name
		local p = ((info.first + index - 1) * 7919) % (#a * #b)
		return a[p % #a + 1] .. " " .. b[math.floor(p / #a) + 1], fieldRarities(info.field)[(info :: any).within + index]
	end
	local first, last = People.first, People.last
	-- 8017 shares no factor with 240 x 136, so nobody shares a name, and it jumps around the alphabet
	local p = ((info.slot * PEOPLE_SLOTS + index - 1) * 8017) % (#first * #last)
	local rarity = STARS[(info.place - 1) % #STARS + 1]
	local step = (index - 1) % 40 + 1
	for _, rung in LADDER do
		if step <= rung[1] then
			rarity = rung[2]
			break
		end
	end
	return first[p % #first + 1] .. " " .. last[math.floor(p / #first) + 1], rarity
end

function Forge.person(job: string, index: number): { string }
	assert(index <= PEOPLE_SLOTS, "at most 64 people per job")
	local info = Categories.jobs[job]
	local parts = info.parts
	local name, rarity = Forge.personHead(job, index)
	local rng = Rng.from("person/" .. job .. "/" .. index)
	local r, w = dice(rng)
	local k, seed = index - 1, Rng.hash(job)
	local roleName = ROLES[(k * 3 + seed) % #ROLES + 1]
	local plan = PLAN[roleName]
	local words, styles = parts[7]:split(","), parts[6]:split(",")
	Rng.shuffle(rng, words)
	local skill = skillMaker(rng, r, w)
	local s1 = skill(plan[1], words[1], tostring(w(6, 9)))
	local s2 = skill(plan[2], words[2], tostring(w(9, 13)))
	local ult = skill(plan[3], words[3], tostring(w(17, 24) * 5))
	local passive, trait = Rng.pick(rng, PASSIVE), Rng.pick(rng, TRAIT)

	-- Skin, hair and colours count through their lists at different speeds, so no two people
	-- in a job match; the job itself decides the clothes and tools.
	local clothes = parts[3]
	local tier = Rarity.index(rarity)
	local hats, tools, colors = parts[2]:split(","), parts[4]:split(","), parts[5]:split(",")
	local hat, tool = Rng.pick(rng, hats), Rng.pick(rng, tools)
	local c1 = colors[k % #colors + 1]
	local c2 = tier >= 5 and "gold" or ACCENTS[(math.floor(k / #colors) * 7 + math.floor(k / 30) + seed) % #ACCENTS + 1]
	if c1 == c2 then
		c2 = c1 == "white" and "slate" or "white"
	end
	local look = { "s" .. k % 6 + 1 }
	if not clothes:find("hair=") then
		table.insert(look, "hair=" .. HAIR[(k + seed) % #HAIR + 1] .. ":" .. HAIR_COLORS[(k * 3 + math.floor(k / 10) + seed) % #HAIR_COLORS + 1])
	end
	if hat ~= "-" then
		table.insert(look, "hat=" .. hat)
	end
	table.insert(look, "top=" .. clothes)
	if tool ~= "-" then
		table.insert(look, "held=" .. tool)
	end
	if not clothes:find("face=") then
		local face = rng:NextNumber()
		if People.beards[name:match("^%a+") :: string] and face < 0.5 then
			table.insert(look, "face=" .. (face < 0.3 and "beard" or "mustache"))
		elseif face > 0.8 then
			table.insert(look, "face=" .. (tier == #Rarity.order and "shades" or "glasses"))
		end
	end
	if tier >= 6 and not clothes:find("back=") then
		table.insert(look, "back=cape")
	end
	table.insert(look, "c=" .. c1 .. "/" .. c2)

	local title = People.rank[rarity]:format(info.fact and job or (job:lower():gsub("x%-ray", "X-ray"):gsub("^3d", "3D")))
	if info.fact then
		-- time served grows with skill, and no two people of one rank have the same
		local years = ({ 1, 4, 9, 14, 20, 25, 30, 34, 38, 41 })[tier]
		for other = 1, index - 1 do
			local _, theirs = Forge.personHead(job, other)
			years += theirs == rarity and 1 or 0
		end
		title ..= ", " .. years .. (years == 1 and " year in" or " years in")
	end
	return {
		name, rarity, roleName, Rng.pick(rng, plan[4]), table.concat(look, " "),
		words[4] .. "|" .. fitStyle(roleName, Rng.pick(rng, styles), styles), s1, s2, ult,
		passive[1] .. "|" .. passive[2](r, w), trait[1] .. "|" .. trait[2](r, w),
		title:gsub("^%l", string.upper) .. ". " .. (info.fact or People.habits[(k * 5 + seed) % #People.habits + 1]),
	}
end

function Forge.personId(job: string, index: number): string
	return "job_" .. Factory.id(job) .. "_" .. index
end

function Forge.make(category: string, index: number): any
	return Factory.compile(category, Forge.row(category, index), "echo", "echo_" .. Factory.id(category) .. "_" .. index)
end

return Forge
