--!strict
--[[
	Real-world jobs, grouped into fields. Every job gets Config.PEOPLE_PER_JOB heroes, built by
	Forge.person(job, n).

	JOB: name | hats | clothes | tools | main colours | attack styles | six skill words
		hats and tools: comma list, one is picked per person; "-" means none.
		clothes: a LookSpec top, plus any extra look words that everyone in the job shares.
	Add a job at the END of its field (32 places each) and a field at the END of the list:
	a job's place decides its people's names.
]]
return {
	{ id = "trades", name = "Building Trades", family = "Civic", color = 0xE8A03B, jobs = [[
Bricklayer|hardhat,cap|overalls|hammer,shovel|rust,orange,slate|smash,wrench|Brick,Mortar,Chimney,Archway,Trowel,Cornerstone
Carpenter|hardhat,cap,-|overalls|saw,hammer|brown,tan,olive|smash,wrench|Plank,Dovetail,Sawdust,Workbench,Mallet,Timber
Plumber|cap,-|overalls|wrench,bucket|blue,teal,red|water,wrench|Pipe,Leak,Pressure Valve,Floodgate,Pipe Wrench,Drain
Electrician's Mate|hardhat,cap|vest|drill,wrench|yellow,navy,black|bolt,wrench|Circuit,Fuse,Live Wire,Breaker,Surge,Grounding
House Painter|cap,bandana|overalls|brush,bucket|white,sky,cream|water,smash|Primer,Roller,Fresh Coat,Splatter,Drop Cloth,Masking Tape
Glazier|hardhat,cap|vest|box,ruler|cyan,sky,slate|star,slash|Windowpane,Shard,Skylight,Glass Cut,Reflection,Putty
Tiler|bandana,-|overalls|hammer,bucket|teal,white,rust|smash,star|Mosaic,Grout,Tile Stack,Pattern,Spacer,Backsplash
Plasterer|cap,-|overalls|bucket,brush|cream,white,silver|smash,water|Plaster,Skim Coat,Cornice,Smooth Finish,Render,Float
Scaffolder|hardhat|hivis|hammer,wrench|orange,slate,yellow|smash,wrench|Scaffold Pole,High Step,Clamp,Platform,Safety Rail,Long Drop
Crane Driver|hardhat|hivis|wheel,controller|yellow,orange,red|smash,wrench|Crane Hook,Counterweight,Heavy Load,Boom Swing,Cable,Skyline
Road Worker|hardhat|hivis|shovel,sign|orange,black,slate|smash,wrench|Asphalt,Detour,Steamroller,Traffic Cone,Pothole,White Line
Locksmith|cap,-|vest|key,wrench|gold,slate,brown|star,stab|Deadbolt,Lockpick,Master Key,Tumbler,Padlock,Safe Crack
Fence Builder|straw,cap|overalls|hammer,saw|brown,olive,rust|smash,wrench|Fence Post,Picket,Gate,Boundary,Nail Line,Barrier
Insulator|cap,hardhat|coat face=mask|box,scissors|pink,cream,slate|star,smash|Warm Layer,Draft Stop,Foam,Cold Snap,Sealant,Lining
Pipefitter|hardhat|overalls|wrench,torch|slate,blue,rust|wrench,flame|Flange,Steam Line,Pipe Joint,Elbow,Blowoff,Gauge
Handyman|cap,-|overalls|wrench,hammer,drill|blue,green,rust|wrench,smash|Quick Fix,Duct Tape,Toolbox,Odd Job,Spare Part,Patch
Building Inspector|hardhat|suit|clipboard,torch|navy,slate,brown|book,smash|Inspection,Red Tag,Building Code,Load Test,Violation,Sign-Off
Architect|-,beret|suit face=glasses|ruler,paper|black,slate,navy|book,star|Blueprint,Floor Plan,Pillar,Elevation,Keystone,Draft
]] },
	{ id = "food", name = "Food and Drink", family = "Civic", color = 0xE8643B, jobs = [[
Barista|cap,-|apron|mug|brown,green,black|flame,orb|Espresso,Steam,Latte Art,Double Shot,Cold Brew,Roast
Bread Baker|chef,bandana|apron|bread,basket|cream,white,tan|flame,smash|Dough,Hot Oven,Sourdough,Rolling Pin,Crust,Flour Cloud
Cake Decorator|chef,-|apron|cake|pink,mint,violet|star,orb|Icing,Sugar Rose,Layer Cake,Sprinkle,Fondant,Candle
Pizza Maker|chef,bandana|apron|pizza|red,white,green|flame,ball|Dough Spin,Hot Slice,Mozzarella,Brick Oven,Pepperoni,Stretch
Waiter|-|vest|plate|black,crimson,navy|star,card|Tray,Daily Special,Balancing Act,Table Nine,Second Helping,Swift Service
Dishwasher|cap,bandana|apron|bucket,plate|sky,slate,white|water,star|Suds,Plate Stack,Rinse Cycle,Hot Water,Grease,Scrub
Butcher Shop Owner|cap,-|apron|dagger,axe|red,white,crimson|slash,smash|Cleaver,Prime Cut,Chop,Rib,Tenderizer,Bone Saw
Cheesemaker|chef,headwrap|apron|bucket,plate|yellow,cream,white|smash,orb|Cheddar,Aged Wheel,Blue Mold,Curd,Rind,Sharp Slice
Chocolatier|chef,-|apron|box,cake|brown,crimson,cream|orb,star|Truffle,Cocoa,Tempering,Praline,Dark Bar,Ganache
Sommelier|-|suit|flask,mug|crimson,black,purple|orb,star|Vintage,Cork,Decanter,Cellar,Bouquet,Toast
Soda Maker|cap,-|apron|mug,bucket|amber,brown,olive|flame,smash|Fizz,Cream Float,Syrup,Foam,Bottle Cap,Shaken Can
Ice Cream Seller|cap,visor|apron|cake,box|mint,pink,sky|orb,ball|Brain Freeze,Triple Scoop,Waffle Cone,Sundae,Frostbite,Sorbet
Street Vendor|cap,straw|apron|plate,basket|red,orange,yellow|flame,ball|Hot Skewer,Street Corner,Secret Sauce,Sizzle,Lunch Rush,Wrap
Sushi Chef|bandana,headwrap|gi|dagger,fish|white,navy,black|slash,stab|Knife Work,Wasabi,Nigiri,Fresh Catch,Rice,Seaweed
Fishmonger|cap,-|apron|fish,bucket|sky,teal,white|water,slash|Fresh Fish,Ice Bed,Scale,Fillet,Tide,Haggle
Tea Master|-,headwrap|robe legs=robe|mug,vase|green,mint,cream|orb,water|Tea Leaf,Slow Pour,Quiet Moment,Ceremony,Jasmine,Steep
Food Critic|bowler,beret,-|suit|quill,plate|purple,black,crimson|book,star|Harsh Review,One Star,Palate,Tasting Menu,Raised Eyebrow,Five Stars
Smoothie Maker|-|vest|flask,mug|black,teal,crimson|flame,star|Blender,Mango Mix,Berry Blast,House Special,Ice Cube,Straw
]] },
	{ id = "schools", name = "Schools and Community", family = "Civic", color = 0x6DB9F2, jobs = [[
Math Teacher|-|sweater face=glasses|ruler,book|blue,green,slate|book,star|Equation,Pop Quiz,Long Division,Angle,Prime Number,Proof
History Teacher|-|suit|book,globe|brown,olive,crimson|book,smash|Timeline,Lecture,Old Map,Revolution,Primary Source,Exam
Art Teacher|beret,-|apron|brush|violet,pink,yellow|water,star|Color Wheel,Canvas,Clay,Sketch,Palette,Exhibition
Gym Teacher|cap,visor|tee legs=shorts|megaphone,basketball|red,blue,black|ball,kick|Whistle,Laps,Dodgeball,Push-Up,Rope Climb,Relay
Kindergarten Teacher|-,headband|sweater|book,box|yellow,pink,mint|star,orb|Story Time,Finger Paint,Nap Time,Building Blocks,Gold Star,Sing-Along
Principal|-|suit|megaphone,clipboard|navy,black,crimson|book,smash|Detention,Assembly,Hall Pass,Report Card,School Bell,Last Warning
Librarian|-|sweater face=glasses|book,box|purple,brown,teal|book,orb|Overdue Notice,Silence,Bookshelf,Card Catalog,Bookmark,Closed Stacks
School Bus Driver|cap,-|vest|wheel|yellow,black,navy|smash,bolt|Bus Horn,Sharp Turn,Stop Sign,Seat Check,Morning Route,Back Row
Crossing Guard|cap,police|hivis|sign|orange,yellow,navy|smash,star|Stop Sign,Safe Crossing,Hand Signal,Red Light,Crosswalk,Look Both Ways
Professor|grad,-|coat face=glasses|book,paper|brown,crimson,navy|book,spark|Thesis,Footnote,Office Hours,Lecture Hall,Theory,Citation
Tutor|-|sweater|book,laptop|green,sky,orange|book,spark|Study Guide,Practice Test,Flash Card,Aha Moment,Homework,Extra Credit
Social Worker|-|coat|clipboard,phone|teal,violet,tan|orb,book|Open Door,Safe Place,Follow-Up,Second Chance,Case File,Kind Word
Childminder|-,headband|sweater|box,bucket|pink,yellow,sky|star,orb|Time-Out,Lullaby,Snack Break,Playpen,Peekaboo,Toy Box
Sign Language Interpreter|-|sweater|-|black,navy,purple|spark,star|Clear Sign,Quick Hands,Gesture,Translation,Expression,Silent Word
Museum Curator|-,beret|suit|vase,magnifier|slate,gold,crimson|book,orb|Artifact,Exhibit,Velvet Rope,Restoration,Archive,Masterpiece
Charity Organizer|cap,-|tee|box,megaphone|red,green,sky|star,orb|Donation,Food Drive,Raffle,Helping Hand,Volunteer,Bake Sale
Funeral Director|tophat,-|suit|bouquet,lantern|black,slate,purple|orb,book|Procession,Eulogy,Black Veil,Moment of Silence,Wreath,Final Rest
Caretaker|cap,-|overalls|broom,key,bucket|slate,blue,olive|water,smash|Wet Floor,Mop,Boiler Room,Key Ring,Sweep,After Hours
]] },
	{ id = "farms", name = "Farms and Nature", family = "Wilds", color = 0x7DB84A, jobs = [[
Wheat Farmer|straw,cap|overalls|rake,scythe|blue,red,tan|slash,smash|Harvest,Pitchfork,Scarecrow,Tractor,Golden Field,Threshing
Dairy Farmer|straw,cap|overalls|bucket|white,black,green|smash,water|Milk Pail,Cowbell,Early Start,Pasture,Stubborn Cow,Butter Churn
Beekeeper|straw|coat face=mask|vase,box|cream,yellow,white|star,orb|Swarm,Honeycomb,Honey Jar,Queen Bee,Sting,Hive
Shepherd|hood,straw|coat|staff,lantern|cream,brown,olive|smash,orb|Flock,Crook,Wool,Sheepdog,Stray Lamb,Hillside
Fisherman|cap,straw|coat|rod,fish|yellow,navy,olive|water,stab|Cast Line,Big Catch,Net,Bait,Reel,High Tide
Gardener|straw,bandana|overalls|shovel,bouquet|green,lime,pink|leaf,smash|Hedge,Pruning,Flower Bed,Watering Can,Weeds,Compost
Forester|cap,-|vest|axe|green,rust,brown|slash,smash|Falling Tree,Timber,Sapling,Undergrowth,Tree Ring,Clearing
Park Ranger|cowboy,captain|uniform|torch,lantern|olive,tan,green|arrow,smash|Trail Marker,Bear Warning,Lookout Tower,Campfire,Wild Path,Patrol
Zookeeper|cap,straw|uniform|bucket,key|tan,olive,green|smash,water|Feeding Time,Enclosure,Lion's Roar,Cage Door,Tranquilizer,Stampede
Dog Trainer|cap,-|vest|bone|red,orange,blue|star,smash|Sit,Fetch,Good Boy,Whistle,Leash,Agility Course
Horse Trainer|cowboy,-|vest|whip|brown,tan,crimson|smash,kick|Gallop,Lasso,Saddle,Bridle,Bucking,Reins
Florist|headband,-|apron|bouquet|pink,magenta,mint|star,orb|Rose,Petal Storm,Thorns,Bouquet,Perfume,Fresh Bloom
Juice Maker|straw,-|vest|basket,flask|purple,crimson,olive|orb,smash|Grape,Orchard,Stomp,Apple Press,Late Harvest,Pulp
Fruit Picker|straw,bandana|tee|basket|orange,red,green|ball,smash|Apple,Orchard,Low Branch,Full Basket,Ripe Peach,Ladder
Lumberjack|cap,-|vest|axe,saw|red,black,rust|slash,smash|Two-Man Saw,Log Roll,Splinter,Big Swing,Woodpile,Stump
Game Warden|cowboy,cap|uniform|torch,telescope|olive,green,brown|arrow,bolt|Poacher Trap,Night Watch,Tracks,Reserve,Warning Shot,Tagging
Tree Surgeon|hardhat|vest|saw,axe|green,orange,lime|slash,stab|Chainsaw,Rope Swing,Dead Branch,Canopy,Graft,Bark
Mushroom Forager|hood,straw|coat|basket|rust,brown,olive|orb,star|Spore,Toadstool,Forest Floor,Truffle,Fairy Ring,Moss
]] },
	{ id = "transport", name = "Transport and Travel", family = "Wilds", color = 0x4FC0C8, jobs = [[
Airline Pilot|captain|uniform|wheel|navy,black,white|bolt,star|Takeoff,Turbulence,Final Approach,Jet Stream,Autopilot,Altitude
Stunt Pilot|aviator|coat|wheel|brown,red,tan|bolt,smash|Barrel Roll,Nose Dive,Loop,Vapor Trail,Tailspin,Low Pass
Flight Attendant|beret,-|uniform|plate,megaphone|crimson,navy,teal|star,orb|Safety Card,Seatbelt,Exit Row,Drink Cart,Smooth Landing,Call Button
Train Driver|captain,cap|overalls|lantern,wheel|blue,slate,black|smash,bolt|Locomotive,Whistle,Express Line,Iron Rail,Steam,Emergency Brake
Train Conductor|captain|uniform|paper,lantern|navy,crimson,green|card,smash|Ticket Check,All Aboard,Platform,Last Stop,Timetable,Mind the Gap
Truck Driver|cap,cowboy|vest|wheel|red,blue,black|smash,bolt|Air Horn,Long Haul,Eighteen Wheels,Night Drive,Jackknife,Cargo
Taxi Driver|cap,-|coat|wheel,phone|yellow,black,tan|bolt,smash|Meter,Shortcut,Rush Hour,U-Turn,Fare,Sudden Stop
Race Car Driver|visor,headphones|space|wheel,flag|red,cyan,yellow|bolt,smash|Pole Position,Drift,Pit Stop,Checkered Flag,Slipstream,Redline
Bike Courier|visor,cap|tee legs=shorts back=pack|letter,box|lime,cyan,orange|star,kick|Sprint,Tight Gap,Express Delivery,Chain,Wheelie,Shortcut
Mail Carrier|cap|uniform legs=shorts|letter,box|blue,sky,slate|card,star|Special Delivery,Postage,Mailbag,Rain or Shine,Guard Dog,Return to Sender
Ship Captain|captain|coat|wheel,telescope|navy,white,black|water,smash|Anchor,Full Steam,Starboard,Storm Front,Helm,Foghorn
Dock Worker|hardhat,cap|hivis|box|orange,slate,rust|smash,wrench|Shipping Crate,Forklift,Heavy Lift,Pier,Rope,Container
Tour Guide|straw,visor|tee|flag,megaphone|orange,teal,yellow|star,arrow|This Way,Landmark,Group Photo,Fun Fact,Hidden Gem,Detour
Travel Agent|-|suit|globe,paper|teal,orange,navy|card,star|Upgrade,Window Seat,Itinerary,Layover,Passport Stamp,Dream Trip
Hotel Porter|cap|uniform|briefcase,key|crimson,purple,gold|smash,star|Luggage Cart,Room Key,Lobby,Elevator,Room Service,Check-Out
Air Traffic Controller|headphones|suit|mic,paper|slate,green,navy|bolt,laser|Radar,Holding Pattern,Runway,Clearance,Blip,Mayday
Helicopter Pilot|aviator,headphones|space|wheel,controller|olive,orange,slate|bolt,slash|Rotor,Hover,Downdraft,Searchlight,Rope Drop,Airlift
Driving Instructor|-,cap|sweater|clipboard,wheel|green,red,sky|book,bolt|Second Brake,Mirror Check,Parallel Park,Three-Point Turn,Blind Spot,Pass or Fail
]] },
	{ id = "health", name = "Healthcare", family = "Civic", color = 0xE0506A, jobs = [[
Heart Surgeon|scrubcap|scrubs face=mask|syringe,stetho|teal,crimson,blue|bolt,stab|Heartbeat,Bypass,Clamp,Steady Hand,Pulse,Open Heart
Emergency Nurse|nurse,scrubcap,-|scrubs|clipboard,syringe|sky,pink,teal|orb,bolt|Triage,Night Shift,IV Drip,Vital Signs,Quick Stitch,Crash Cart
Dentist|scrubcap,-|labcoat face=mask|clipboard,wrench|mint,sky,white|bolt,stab|Root Canal,Drill,Cavity,Floss,Numbing Shot,Bright Smile
Vet|-,cap|labcoat|stetho,bone|green,tan,blue|orb,claw|Cone of Shame,Flea Bath,Checkup,Paw,Worming Pill,Calm Voice
Family Doctor|-|labcoat|stetho,clipboard|blue,crimson,olive|bolt,orb|House Call,Checkup,Cold Hands,Flu Shot,Bed Rest,Second Opinion
Eye Doctor|-|labcoat face=glasses|magnifier,torch|navy,teal,purple|laser,orb|Eye Chart,Focus,Blur,Bright Light,Lens,Blind Spot
Midwife|headwrap,-|scrubs|clipboard,bucket|violet,pink,mint|orb,star|First Breath,Deep Breath,Warm Blanket,New Life,Long Night,Swaddle
Physical Therapist|headband,-|tee|clipboard,baton|teal,navy,lime|punch,orb|Stretch,Pressure Point,Range of Motion,Resistance Band,Realignment,Recovery
Psychologist|-|sweater face=glasses|clipboard,book|purple,olive,tan|orb,book|Breakthrough,Open Question,Dream,Mind Game,Coping Skill,Long Couch
X-Ray Technician|-,cap|scrubs|camera,paper|slate,cyan,black|laser,bolt|X-Ray,Lead Apron,Hold Still,Exposure,Bone Scan,Negative
Pharmacy Clerk|-|labcoat|flask,box|green,white,sky|orb,star|Pill Bottle,Dosage,Side Effect,Refill,Fine Print,Antidote
Ambulance Driver|cap|hivis|wheel,box|yellow,red,navy|bolt,smash|Siren,Stretcher,Red Light,Fast Lane,Oxygen,Golden Hour
Lab Technician|scrubcap,-|labcoat|microscope,flask|violet,teal,orange|orb,spark|Blood Sample,Centrifuge,Slide,Test Tube,Culture,Result
Anesthetist|scrubcap|scrubs face=mask back=tank|syringe|blue,mint,slate|orb,bolt|Countdown,Deep Sleep,Gas Mask,Numbness,Drift,Wake-Up Call
Massage Therapist|headband,-|gi|vase,-|cream,mint,violet|punch,orb|Deep Tissue,Hot Stone,Knot,Pressure,Essential Oil,Unwind
Dietitian|-|labcoat|basket,clipboard|lime,orange,green|ball,orb|Balanced Diet,Leafy Green,Calorie,Meal Plan,Sugar Crash,Vitamin
Chiropractor|-|labcoat|bone,clipboard|navy,gold,teal|punch,smash|Spine Crack,Alignment,Neck Twist,Adjustment,Posture,Backbone
Prosthetist|-|apron|wrench,drill|slate,cyan,brown|wrench,punch|New Limb,Socket,Carbon Fiber,Perfect Fit,Grip,Calibration
]] },
	{ id = "safety", name = "Public Safety", family = "Civic", color = 0x3F6FE0, jobs = [[
Lifeguard|visor,cap|tee legs=shorts|megaphone,flag|red,yellow,orange|water,kick|Rescue Swim,Whistle,Rip Current,Red Flag,Life Ring,Watchtower
Coast Guard Officer|captain,cap|uniform|telescope,torch|navy,white,orange|water,bolt|Patrol Boat,Flare,Search Grid,Rough Sea,Signal Lamp,Winch
Mountain Rescuer|miner,hardhat|coat back=pack|pickaxe,lantern|red,orange,yellow|smash,star|Avalanche,Ice Climb,Rope Line,Thermal Blanket,Summit,Whiteout
Bomb Disposal Expert|knight,visor|armor|scissors,wrench|olive,slate,tan|bolt,stab|Red Wire,Countdown,Controlled Blast,Blast Shield,Fuse,Cool Head
Bodyguard|-|suit face=shades|-,briefcase|black,navy,slate|punch,smash|Human Shield,Earpiece,Takedown,Perimeter,Dark Glasses,Stand Down
Security Guard|police,cap|uniform|torch,key|navy,black,slate|smash,bolt|Night Watch,Badge Check,Flashlight,Lockdown,Camera Three,Halt
Prison Guard|police|uniform|key,baton|slate,olive,black|smash,wrench|Cell Door,Lights Out,Roll Call,Iron Bars,Head Count,Solitary
Crime Scene Investigator|cap,scrubcap|coat face=mask|magnifier,camera|white,navy,slate|spark,book|Fingerprint,Chalk Outline,Evidence Bag,Blood Spatter,DNA Match,Cold Case
Private Detective|bowler,-|coat|magnifier,camera|tan,brown,slate|book,bolt|Hunch,Stakeout,Clue,Tail,Cold Trail,Big Reveal
Fire Investigator|firehat,hardhat|coat|magnifier,torch|black,rust,yellow|flame,book|Burn Pattern,Ember,Accelerant,Ash,Flashpoint,Ignition
Army Medic|hardhat,cap|uniform back=pack|syringe,box|olive,green,tan|bolt,orb|Field Dressing,Tourniquet,Under Fire,Evacuation,Morale,Splint
Drill Sergeant|cowboy,captain|uniform|megaphone,baton|olive,tan,black|smash,kick|Drop and Give Twenty,Shout,Forced March,Attention,Obstacle Course,Inspection
Navy Sailor|cap,beret|uniform|rod,telescope|white,navy,sky|water,smash|Knot,Deck Swab,Broadside,Porthole,Battle Stations,Shore Leave
Fighter Pilot|aviator|space|controller,wheel|olive,slate,navy|laser,bolt|Missile Lock,Dogfight,Afterburner,G-Force,Sonic Boom,Wingman
Customs Officer|police,captain|uniform|briefcase,paper|green,navy,black|smash,card|Random Search,Passport Check,Contraband,Sniffer Dog,Declaration,Border Line
Traffic Warden|captain,cap|hivis|paper,clipboard|yellow,black,navy|card,smash|Parking Ticket,Tow Truck,Wheel Clamp,No Parking,Double Fine,Expired Meter
Emergency Dispatcher|headphones|sweater|phone,mic|blue,red,slate|bolt,spark|Hotline,Stay Calm,All Units,Location Trace,Backup,Second Alarm
Storm Chaser|cap,visor|coat|camera,telescope|yellow,slate,cyan|bolt,spark|Funnel Cloud,Hail,Pressure Drop,Lightning Strike,Eye of the Storm,Shelter
]] },
	{ id = "fitness", name = "Sports and Fitness", family = "Athletics", color = 0xE8743B, jobs = [[
Boxer|headband,-|tee legs=shorts|gloves|red,blue,gold|punch,smash|Uppercut,Jab,Knockout,Rope-a-Dope,Bell,Footwork
Wrestler|-,headband|tee legs=shorts|-|magenta,gold,green|smash,punch|Suplex,Headlock,Body Slam,Pin,Tag Team,Turnbuckle
Fencer|visor|coat|sword|white,silver,crimson|stab,slash|Parry,Riposte,Lunge,En Garde,Feint,Touch
Archery Champion|visor,cap|tee back=quiver|bow|green,red,navy|arrow,star|Bullseye,Split Arrow,Steady Aim,Long Shot,Crosswind,Quiver
Gymnast|-,headband|tee|-,baton|violet,cyan,red|kick,star|Backflip,Balance Beam,Vault,Perfect Ten,Tumble,Dismount
Swimmer|visor,scrubcap|tee legs=shorts|-|blue,cyan,black|water,kick|Butterfly Stroke,Flip Turn,Deep Dive,Freestyle,Splash,Last Lap
Marathon Runner|headband,visor|jersey legs=shorts|flask,-|orange,lime,red|kick,star|Mile Marker,Second Wind,Finish Line,Pace,The Wall,Long Stride
Weightlifter|headband,-|tee legs=shorts|hammer,-|black,red,navy|smash,punch|Deadlift,Clean and Jerk,Heavy Plate,Spotter,Chalk,Personal Best
Yoga Instructor|headband,-|gi|-,vase|mint,violet,cream|orb,kick|Warrior Pose,Deep Breath,Tree Pose,Downward Dog,Inner Calm,Sun Salute
Personal Trainer|cap,headband|tee legs=shorts|clipboard,megaphone|lime,black,red|punch,kick|One More Rep,Burpee,Warm-Up,Cardio,Leg Day,Cool-Down
Figure Skater|-,headband|tunic|-,bouquet|sky,violet,white|star,slash|Triple Axel,Ice Spin,Glide,Blade Edge,Death Spiral,Landing
Snowboarder|visor,headphones|coat|shield,-|cyan,orange,magenta|smash,star|Half-Pipe,Fresh Powder,Big Air,Grab,Black Run,Carve
Surfer|-,bandana|tee legs=shorts|shield|teal,yellow,orange|water,kick|Barrel Wave,Wipeout,Hang Ten,Undertow,Longboard,Swell
Skateboarder|cap,bandana|hoodie|shield,-|black,lime,purple|kick,smash|Kickflip,Grind,Ollie,Handrail,Heelflip,Drop In
Golfer|visor,cap|sweater|coin,stick|green,pink,sky|ball,smash|Hole in One,Long Drive,Bunker,Putt,Bogey,Backswing
Rock Climber|hardhat,bandana|vest|-,pickaxe|orange,teal,rust|punch,smash|Handhold,Overhang,Free Solo,Carabiner,Crimp Grip,Rockfall
Referee|cap,-|jersey|cards,megaphone|black,yellow,white|card,kick|Yellow Card,Foul,Penalty Whistle,Red Card,Offside,Extra Time
Horse Jockey|visor,cap|jersey|whip|magenta,yellow,green|kick,smash|Photo Finish,Home Stretch,Starting Gate,Gallop,Long Odds,Hoofbeat
]] },
	{ id = "stage", name = "Stage, Screen and Style", family = "Media", color = 0xE84A8A, jobs = [[
Film Director|cap,beret|coat face=shades|megaphone,clapper|black,brown,navy|star,spark|Action,Final Cut,Close-Up,Plot Twist,Retake,Wide Shot
Stunt Performer|visor,headband|coat|-,torch|red,black,orange|kick,punch|High Fall,Breakaway Glass,Car Flip,Fire Stunt,Crash Mat,Double Take
Stage Actor|feather,crown|tunic back=cape|paper,quill|purple,crimson,navy|stab,star|Monologue,Curtain Call,Dramatic Pause,Stage Left,Tragedy,Understudy
Stand-Up Comedian|-|suit|mic|crimson,black,sky|note,ball|Punchline,Heckler,Callback,Tough Crowd,Timing,Encore
Stage Magician|tophat|suit back=cape|wand,cards|black,purple,crimson|card,star|Vanishing Act,Card Trick,Rabbit,Sleight of Hand,Smoke and Mirrors,Big Finish
Ballet Dancer|-,halo|tunic|-,bouquet|pink,white,violet|kick,star|Pirouette,Grand Jete,En Pointe,Arabesque,Swan,Curtsy
Breakdancer|cap,bandana|hoodie|-|lime,red,cyan|kick,note|Headspin,Windmill,Freeze,Backspin,Battle,Six-Step
Circus Clown|bowler,-|suit face=paint hair=afro:red|basketball,bouquet|yellow,cyan,magenta|ball,smash|Pie in the Face,Balloon Animal,Honking Horn,Tiny Car,Pratfall,Juggling
Acrobat|headband,-|tunic|baton,-|red,gold,cyan|kick,star|Trapeze,Tightrope,Human Pyramid,Somersault,Safety Net,Catch
Fashion Designer|beret,-|coat|scissors,paper|black,magenta,gold|slash,star|Runway,Hemline,Collection,Cut on the Bias,Mood Board,Silk
Fashion Model|-,feather|coat face=shades|-,camera|white,black,magenta|star,spark|Strike a Pose,Catwalk,Cold Stare,Cover Shot,Spotlight,Turn
Tailor|bowler,-|vest|scissors,yarn|navy,brown,crimson|stab,slash|Needle,Hem,Perfect Fit,Measuring Tape,Pinstripe,Stitch
Hairdresser|headband,-|apron|scissors,brush|magenta,teal,black|slash,flame|Quick Trim,Hairspray,Blow-Dry,Layer Cut,Curling Iron,Fresh Look
Makeup Artist|-|apron|brush,box|pink,black,violet|star,water|Smoky Eye,Contour,Powder Puff,Lipstick,Glitter,Foundation
Radio Host|headphones|sweater|mic|orange,teal,navy|note,bolt|Airwave,Dead Air,Morning Show,Caller Nine,Static,Top Hit
News Anchor|-|suit|paper,mic|navy,crimson,slate|book,bolt|Breaking News,Headline,Teleprompter,Live Report,Late Edition,Sign-Off
Photographer|cap,beret,-|vest|camera|black,olive,tan|spark,star|Flash,Shutter,Long Exposure,Portrait,Darkroom,Zoom Lens
Tattoo Artist|bandana,-|vest|syringe,quill|black,crimson,teal|stab,star|Ink,Needle,Sleeve,Flash Sheet,Outline,Permanent Mark
]] },
	{ id = "arts", name = "Arts and Old Crafts", family = "Legends", color = 0x8D5BE8, jobs = [[
Portrait Painter|beret|apron|brush|red,blue,purple|water,star|Brushstroke,Oil Paint,Canvas,Self-Portrait,Varnish,Still Life
Sculptor|bandana,-|apron|hammer|white,slate,tan|smash,star|Marble,Chisel,Bust,Rough Cut,Pedestal,Raw Stone
Potter|headwrap,bandana|apron|vase|rust,brown,teal|smash,orb|Clay,Kiln,Spinning Wheel,Glaze,Urn,Cracked Pot
Glassblower|bandana,-|apron|flask,torch|cyan,orange,navy|flame,orb|Molten Glass,Furnace,Bubble,Blowpipe,Hot Breath,Crystal
Blacksmith's Heir|bandana,-|apron|hammer,axe|black,rust,brown|smash,flame|Anvil,Hot Iron,Forge Fire,Horseshoe,Quench,Tempered Steel
Jeweler|-|vest face=glasses|coin,magnifier|gold,purple,teal|spark,star|Diamond Cut,Gemstone,Gold Leaf,Setting,Facet,Hidden Vault
Watchmaker|bowler,-|vest face=glasses|wrench,magnifier|brown,gold,slate|spark,wrench|Mainspring,Second Hand,Gear Train,Tick,Pendulum,Midnight
Shoemaker|cap,-|apron|hammer,scissors|brown,crimson,tan|smash,kick|Boot Heel,Leather Sole,Shoelace,Steel Toe,Last,Polish
Weaver|headwrap,-|robe legs=robe|yarn|magenta,teal,amber|star,slash|Loom,Thread,Tapestry,Tangle,Shuttle,Pattern
Bookbinder|-|apron face=glasses|book,scissors|crimson,green,brown|book,stab|Hardcover,Spine,Loose Page,Binding,Gilded Edge,First Edition
Candle Maker|hood,headwrap|apron|lantern,torch|cream,amber,violet|flame,orb|Wick,Hot Wax,Candlelight,Snuff,Long Burn,Beeswax
Violin Maker|-|vest|guitar,saw|rust,brown,amber|note,slash|Bow,Tight String,Spruce,Resonance,High Note,Varnish
Stonemason|cap,hardhat|apron|hammer,pickaxe|slate,tan,silver|smash,star|Gargoyle,Cathedral,Keystone,Granite,Mason's Mark,Foundation
Novelist|-,beret|sweater|quill,book|navy,olive,crimson|book,star|Opening Line,Plot Twist,Chapter,Cliffhanger,Villain,Last Page
Poet|beret,feather|coat|quill,paper|purple,black,rust|book,orb|Verse,Rhyme,Metaphor,Haiku,Stanza,Broken Heart
Comic Book Artist|cap,-|hoodie|quill,paper|red,yellow,blue|star,punch|Splash Page,Speech Bubble,Ink Line,Panel,Sound Effect,Origin Story
Orchestra Conductor|-|suit hair=spiky:white|wand,paper,flag|black,navy,crimson|note,star|Baton,Crescendo,Downbeat,Overture,Symphony,Grand Pause
Trumpet Player|bowler,-|suit|trumpet|navy,gold,crimson|note,spark|High Note,Fanfare,Brass Section,Mute,Jazz Solo,Reveille
]] },
	{ id = "business", name = "Law and Business", family = "Civic", color = 0xB48A3C, jobs = [[
Defense Lawyer|-|suit|briefcase,paper|navy,black,brown|book,card|Objection,Closing Argument,Loophole,Reasonable Doubt,Surprise Witness,Appeal
Prosecutor|-|suit|paper,book|black,crimson,slate|book,stab|Cross-Examination,Evidence,Guilty Verdict,Charge Sheet,Plea Deal,Final Word
Judge|-|robe legs=robe hair=curly:white|gavel|black,crimson,purple|smash,book|Gavel,Order in Court,Sentence,Overruled,Contempt,Verdict
Accountant|visor,-|suit face=glasses|book,paper|green,slate,brown|book,coin|Balance Sheet,Tax Return,Audit,Decimal Point,Write-Off,Year End
Banker|bowler,tophat|suit|coin,briefcase|navy,green,black|coin,smash|Vault,Interest,Gold Bar,Late Fee,Deposit,Overdraft
Stockbroker|-|suit|phone,megaphone|blue,crimson,green|coin,spark|Bull Market,Crash,Sell Order,Opening Bell,Dividend,Margin Call
Estate Agent|-|suit|key,sign|crimson,teal,gold|card,star|Open House,Curb Appeal,Location,Closing Price,Bidding War,Handshake
Auctioneer|tophat,-|suit|gavel,megaphone|purple,brown,gold|smash,coin|Going Once,Going Twice,Sold,Paddle,Opening Bid,Fast Talk
Insurance Agent|-|suit|clipboard,shield|blue,slate,tan|book,smash|Fine Print,Full Coverage,Claim,Premium,Act of Nature,Policy
Chief Executive|-|suit|briefcase,phone|black,navy,gold|coin,book|Merger,Board Meeting,Corner Office,Hostile Takeover,Bonus,Bottom Line
Office Secretary|-|sweater|phone,letter|violet,teal,pink|card,book|Paperclip,Memo,Hold Music,Filing Cabinet,Calendar,Rubber Stamp
Marketing Manager|-|coat|megaphone,laptop|orange,magenta,cyan|star,spark|Slogan,Brand,Hard Sell,Billboard,Focus Group,Viral Ad
Car Salesperson|-|suit|key,cards|red,sky,tan|coin,card|Test Drive,Zero Down,Trade-In,Final Offer,Extended Warranty,Showroom
Shopkeeper|cap,-|apron|box,coin|green,brown,red|coin,smash|Clearance Sale,Receipt,Stockroom,Bargain,Cash Register,Closed Sign
Diplomat|-|suit|paper,globe|slate,navy,gold|book,orb|Treaty,Embassy,Ceasefire,Quiet Word,Protocol,Red Line
Tax Inspector|bowler,-|coat face=glasses|briefcase,clipboard|slate,black,olive|book,coin|Surprise Audit,Penalty,Missing Receipt,Hidden Account,Deadline,Withholding
Notary|-|vest|quill,paper|brown,navy,crimson|book,card|Wax Seal,Signature,Witness,Stamp,Contract,Dotted Line
Recruiter|-|suit|phone,clipboard|teal,violet,blue|card,star|First Interview,Dream Team,Headhunt,Reference Check,Offer Letter,Trial Period
]] },
	{ id = "science", name = "Science", family = "Future", color = 0x4CC97B, jobs = [[
Marine Biologist|visor,-|vest|fish,flask|blue,teal,cyan|water,orb|Coral Reef,Deep Trench,Jellyfish,Tide Pool,Bioluminescence,Undertow
Paleontologist|straw,cowboy|vest|bone,pickaxe|tan,brown,olive|bite,smash|Fossil,Extinction,Raptor Claw,Amber,Dig Site,Skeleton
Volcanologist|visor,hardhat|coat|flask,torch|silver,orange,black|flame,smash|Lava Flow,Eruption,Magma,Ash Cloud,Sulfur,Pressure
Meteorologist|-,visor|suit|telescope,paper|sky,slate,navy|bolt,water|Cold Front,Heat Wave,Forecast,Thunderhead,Barometer,Wind Chill
Nuclear Physicist|visor,-|labcoat|flask,orb|lime,yellow,slate|laser,spark|Chain Reaction,Half-Life,Fission,Meltdown,Particle,Critical Mass
Geneticist|-,scrubcap|labcoat|microscope,flask|violet,mint,pink|orb,spark|Double Helix,Mutation,Clone,Gene Splice,Dominant Trait,Sequence
Neuroscientist|-|labcoat face=glasses|orb,clipboard|purple,cyan,navy|spark,bolt|Brainwave,Synapse,Reflex,Memory Lapse,Neuron,Gray Matter
Zoologist|straw,cap|vest|telescope,book|olive,tan,orange|claw,arrow|Field Notes,Migration,Camouflage,Predator,Habitat,Mating Call
Entomologist|straw,-|vest face=glasses|magnifier,box|green,yellow,brown|star,bite|Locust,Beetle,Swarm,Cocoon,Venom,Antenna
Mathematician|-|sweater face=glasses|ruler,paper|navy,slate,crimson|book,star|Infinity,Theorem,Fractal,Variable,Square Root,Proof
Anthropologist|straw,-|vest|vase,book|rust,tan,teal|book,stab|Lost Tribe,Ritual,Ancient Mask,Oral History,Customs,First Contact
Ecologist|cap,-|vest|bucket,bouquet|green,lime,sky|orb,water|Food Chain,Wetland,Rewilding,Balance,Invasive Species,Biome
Forensic Chemist|scrubcap,-|labcoat face=mask|flask,magnifier|white,slate,magenta|orb,spark|Trace Element,Acid Test,Toxin,Residue,Litmus,Solvent
Seismologist|hardhat,-|vest|paper,drill|brown,orange,slate|smash,bolt|Fault Line,Aftershock,Epicenter,Tremor,Richter,Plate Shift
Astrophysicist|-,beret|sweater|telescope,orb|navy,purple,black|laser,star|Black Hole,Supernova,Redshift,Event Horizon,Dark Matter,Light Year
Ocean Diver|space|space back=tank|torch,trident|teal,navy,yellow|water,stab|Pressure Suit,Deep Current,Shipwreck,Air Supply,Sonar,Abyss
Vaccine Researcher|scrubcap,-|labcoat|syringe,microscope|sky,mint,crimson|orb,stab|Booster Shot,Antibody,Immunity,Cold Storage,Clinical Trial,Outbreak
Polar Scientist|headphones,hood|coat|flag,flask|orange,red,cyan|star,water|Ice Core,Blizzard,Polar Night,Glacier,Snow Blind,Aurora
]] },
	{ id = "industry", name = "Engineering and Industry", family = "Future", color = 0x8E99B0, jobs = [[
Mechanic|cap,bandana|overalls|wrench|blue,red,slate|wrench,smash|Oil Change,Engine Block,Torque,Spark Plug,Tune-Up,Lug Nut
Civil Engineer|hardhat|vest|paper,ruler|orange,navy,tan|smash,book|Suspension Bridge,Dam,Load Bearing,Concrete Pour,Tunnel,Survey
Aerospace Engineer|-,cap|coat|laptop,wrench|white,navy,orange|laser,bolt|Rocket Booster,Heat Shield,Wind Tunnel,Lift Off,Payload,Thrust
Coal Miner|miner|overalls|pickaxe,lantern|black,slate,brown|smash,flame|Coal Seam,Cave-In,Dynamite,Canary,Mine Cart,Deep Shaft
Gold Prospector|cowboy,straw|vest|pickaxe,coin|tan,gold,rust|smash,coin|Gold Rush,Nugget,Sluice,Claim,Fool's Gold,Motherlode
Oil Rig Worker|hardhat|overalls|wrench,bucket|orange,black,red|flame,wrench|Gusher,Drill Bit,Blowout,Derrick,Black Gold,Offshore
Factory Worker|cap,hardhat|overalls|box,wrench|blue,slate,green|smash,wrench|Assembly Line,Conveyor Belt,Punch Clock,Overtime,Stamping Press,Shift Change
Forklift Operator|hardhat,cap|hivis|wheel,box|yellow,orange,slate|smash,wrench|Pallet,Heavy Lift,Reverse Beep,Tight Corner,Top Shelf,Load Limit
Steelworker|hardhat,visor|coat|hammer,torch|slate,orange,black|flame,smash|Molten Steel,Girder,Blast Furnace,Rivet,Ladle,Red Heat
Welder's Apprentice|visor|apron|torch|brown,slate,rust|flame,spark|Arc,Bead,Slag,Blue Flame,Hot Seam,Fusion
Wind Turbine Technician|hardhat|hivis back=pack|wrench,drill|white,sky,lime|wrench,slash|Rotor Blade,High Wind,Nacelle,Harness,Spin,Gust
Power Plant Operator|hardhat|vest|controller,wrench|yellow,slate,red|bolt,laser|Turbine,Blackout,Overload,Generator,Grid,Control Rod
Railway Engineer|captain,hardhat|coat|hammer,lantern|navy,rust,green|smash,wrench|Rail Spike,Switch Track,Signal Box,Sleeper,Iron Horse,Junction
Shipbuilder|cap,bandana|overalls|hammer,saw|navy,rust,teal|smash,water|Hull,Keel,Dry Dock,Launch Day,Rivet Line,Bulkhead
Clock Tower Keeper|bowler,hood|coat|lantern,wrench|slate,brown,gold|smash,bolt|Clock Strike,Big Bell,Counterweight,Midnight Chime,Winding Key,Rusty Cog
Recycling Collector|cap|hivis|bucket,box|green,orange,lime|smash,ball|Scrap Heap,Compactor,Bin Lid,Early Round,Sorting Line,Second Life
Furniture Maker|bandana,-|apron|saw,hammer|brown,olive,rust|smash,wrench|Rocking Chair,Table Leg,Sandpaper,Wood Glue,Flat Pack,Oak Finish
Elevator Technician|cap,hardhat|vest|wrench,box|slate,red,gold|wrench,bolt|Counterweight,Top Floor,Free Fall,Emergency Stop,Cable,Between Floors
]] },
	{ id = "tech", name = "Technology", family = "Future", color = 0x3BC7E8, jobs = [[
Programmer|headphones,-|hoodie|laptop|black,green,blue|laser,spark|Bug Fix,Infinite Loop,Compile,Stack Overflow,Pull Request,Late Night
Game Designer|cap,-|hoodie|controller,paper|purple,red,cyan|spark,star|Level Up,Boss Fight,Game Balance,Tutorial,Secret Room,Playtest
Data Scientist|-|sweater|laptop,paper|teal,navy,orange|spark,book|Outlier,Data Mine,Regression,Scatter Plot,Big Data,Prediction
Security Hacker|hood|hoodie|laptop,key|black,lime,slate|laser,stab|Brute Force,Back Door,Phishing,Zero-Day,Firewall,Root Access
Network Technician|cap,-|hoodie|wrench,box|blue,yellow,slate|bolt,wrench|Router,Lost Packet,Cable Run,Ping,Bandwidth,Reboot
Robot Designer|-|labcoat|controller,wrench|cyan,orange,silver|laser,wrench|Servo Arm,Assembly,Prototype,Motor,Sensor,Command
Web Designer|beret,-|tee|laptop,brush|magenta,cyan,yellow|star,spark|Landing Page,Pixel Grid,Pop-Up,Drag and Drop,Wireframe,Responsive
Tech Support Agent|headphones|tee|phone,laptop|sky,orange,slate|bolt,spark|Off and On Again,Hold Line,Ticket,Screen Share,Escalation,Warranty
App Developer|-|tee|phone,laptop|green,violet,black|spark,laser|Push Notification,Update,Swipe,Beta Test,Crash Report,Download
Drone Operator|visor,headphones|vest|controller|slate,orange,olive|laser,bolt|Aerial View,Propeller,Return Home,Low Battery,Lock-On,Swoop
Sound Engineer|headphones|tee|mic,controller|black,purple,teal|note,bolt|Feedback,Bass Boost,Equalizer,Echo,Noise Gate,Volume
3D Artist|-,headphones|sweater|laptop,box|orange,blue,slate|star,laser|Wireframe,Render,Polygon,Texture,Ray Trace,Extrude
Special Effects Artist|cap,visor|vest|torch,camera|red,lime,black|flame,spark|Explosion,Green Screen,Fake Blood,Fog Machine,Pyrotechnic,Composite
Satellite Engineer|-,cap|coat|telescope,wrench|white,navy,gold|laser,star|Uplink,Orbit Decay,Solar Panel,Signal,Relay,Ground Station
Chip Designer|scrubcap,-|labcoat|magnifier,laptop|green,gold,cyan|bolt,spark|Microchip,Transistor,Silicon,Overclock,Nanometer,Heat Sink
Database Keeper|-|sweater face=glasses|box,laptop|slate,brown,green|book,spark|Backup,Query,Corrupt File,Index,Lockout,Restore
Phone Repairer|cap,-|apron|phone,wrench|teal,red,black|wrench,bolt|Cracked Screen,Battery Swap,Tiny Screw,Water Damage,Charge Port,Hard Reset
Virtual Reality Tester|visor|hoodie|controller,gloves|cyan,magenta,lime|laser,punch|Headset,Motion Sickness,Immersion,Glitch,Room Scale,Simulation
]] },
} :: { any }
