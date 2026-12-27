# Adding real jobs (heroes)

This is the brief the job lists in `src/ReplicatedStorage/CharacterData/Jobs` were written with. Use it again to add more.

The game has heroes generated from a list of real-world jobs. The first 252 jobs were written from memory, so they
cluster around the obvious ones. The owner wants "every profession available", drawn from **real, diverse occupation
datasets**, with nothing generic. Each Lua module holds about 280 jobs.

## Method (important)
1. **Get titles from real sources first.** Use WebSearch / WebFetch to read actual occupation lists, classifications, census
   occupation indexes, union/guild lists, museum and labour-history pages. Collect titles you would NOT have thought of.
   Do not start from your own memory; use memory only to check facts. Do not download files to disk.
2. Pick titles for spread: different places, centuries, materials, tools, risks and scales. If ten titles are the same job with a
   different noun ("X Machine Operator" ten times), keep the one or two with the best detail.
3. Write the rows, publish them to Studio in chunks, run the checker, fix every error it reports.

Skip: anything about alcohol, tobacco, drugs, gambling, sex work, slavery, torture or execution; clergy and sacred roles; jobs
defined by ethnicity or caste; brand names; anything unsuitable for a 9-year-old. Use the plain modern-English or best-known name
of the job (a local word is good when that IS the name, for example Dabbawala, Knocker-Up). No joke or invented names.

## Row format: 9 columns split by `|`, one job per line
`Name|count|hats|clothes|tools|colours|styles|six skill words|fact`

- **Name**: max 30 letters, Title Case, singular, plain letters and hyphens and apostrophes only. Not in the taken list.
- **count**: how many people of this job exist in the game. 3 = really niche, 5-6 = unusual, 8-12 = ordinary, 15-20 = everybody knows one. Average should be about 8.
- **hats**: comma list, `-` allowed, one is picked per person. Only: none cap hardhat wizard crown knight ninja pirate headband halo horns chef police firehat space headphones beret hood tophat antenna laurel grad visor bandana miner feather cowl mitre scrubcap nurse straw bowler captain cowboy aviator headwrap
- **clothes**: one top, plus optional extra look words shared by everyone in the job. Tops: tee jersey suit robe armor coat vest hoodie uniform gi space overalls tunic apron scrubs labcoat hivis sweater. Extras: `legs=shorts|robe`, `face=glasses|mask|shades|paint`, `back=pack|tank|cape`. Example: `coat face=mask`
- **tools**: comma list (1-3), `-` allowed for empty hands. Pick the closest in look. Only: basketball soccer football bat stick racket sword greatsword dagger katana axe hammer spear staff wand bow blaster book camera phone mic guitar pan wrench flask gavel shield torch flag briefcase clipboard drill hose sign orb scythe trident brush coin cutlass gloves baton controller whip syringe cards puck tennis scissors broom saw shovel rake pickaxe plate mug laptop microscope stetho letter box globe ruler scale magnifier bouquet basket fish rod megaphone yarn wheel paper telescope bucket lantern trumpet clapper bone pizza cake bread key vase quill
- **colours**: exactly three. Only: red crimson orange amber yellow lime green teal cyan sky blue navy purple violet pink magenta brown tan white silver slate black gold cream rust olive mint
- **styles**: two attack styles, ideally one close-up and one from range. Close: slash smash stab punch kick claw bite. Range: arrow laser bolt orb spark flame ice water leaf star note book coin ball puck card wrench
- **six skill words**: things only THIS job has: its tools, parts, materials, moves, hazards, slang. 3-20 letters each, Title Case, no commas inside, no repeats. They become attack names ("Crushing ___", "Searing ___"), so concrete nouns work best.
- **fact**: one sentence, 25-130 characters, ends with a full stop, contains no `|`. It says what the person physically does, with one specific true detail.

## Quality bar
GOOD
`Knocker-Up|4|bowler,cap|coat|stick,lantern|slate,brown,black|stab,star|Pea Shooter,Bamboo Pole,Bedroom Window,Dawn Round,Chalked Hours,Mill Shift|Tapped on bedroom windows with a long pole to wake mill workers before the shift.`
`Cooper|8|cap,-|apron|hammer,wheel|brown,tan,slate|smash,wrench|Oak Stave,Iron Hoop,Croze,Head Joint,Steam Bend,Bung Hole|Bends oak staves over a fire and locks them into a barrel with iron hoops, no glue.`
BAD (would be rejected)
- skill words such as `Teamwork,Precision,Dedication,Excellence,Focus,Safety` or `Tool,Work,Job,Skill`
- facts such as `A skilled professional who takes pride in every detail.` or `Keeps the world running, one gear at a time.`
No puns, no praise, no "passionate", "dedicated", "unsung", "ensures", "vital", "expertly", "meticulously", no em dashes. Vary the sentence openings:
do not start every fact with the same verb pattern. If a fact could be pasted onto another job, rewrite it. Facts must be true; when you
are not sure of a detail, choose one you are sure of.

## Already taken names (do not repeat, nor trivial variants)
Bricklayer, Carpenter, Plumber, Electrician's Mate, House Painter, Glazier, Tiler, Plasterer, Scaffolder, Crane Driver, Road Worker, Locksmith, Fence Builder, Insulator, Pipefitter, Handyman, Building Inspector, Architect, Barista, Bread Baker, Cake Decorator, Pizza Maker, Waiter, Dishwasher, Butcher Shop Owner, Cheesemaker, Chocolatier, Sommelier, Soda Maker, Ice Cream Seller, Street Vendor, Sushi Chef, Fishmonger, Tea Master, Food Critic, Smoothie Maker, Math Teacher, History Teacher, Art Teacher, Gym Teacher, Kindergarten Teacher, Principal, Librarian, School Bus Driver, Crossing Guard, Professor, Tutor, Social Worker, Childminder, Sign Language Interpreter, Museum Curator, Charity Organizer, Funeral Director, Caretaker, Wheat Farmer, Dairy Farmer, Beekeeper, Shepherd, Fisherman, Gardener, Forester, Park Ranger, Zookeeper, Dog Trainer, Horse Trainer, Florist, Juice Maker, Fruit Picker, Lumberjack, Game Warden, Tree Surgeon, Mushroom Forager, Airline Pilot, Stunt Pilot, Flight Attendant, Train Driver, Train Conductor, Truck Driver, Taxi Driver, Race Car Driver, Bike Courier, Mail Carrier, Ship Captain, Dock Worker, Tour Guide, Travel Agent, Hotel Porter, Air Traffic Controller, Helicopter Pilot, Driving Instructor, Heart Surgeon, Emergency Nurse, Dentist, Vet, Family Doctor, Eye Doctor, Midwife, Physical Therapist, Psychologist, X-Ray Technician, Pharmacy Clerk, Ambulance Driver, Lab Technician, Anesthetist, Massage Therapist, Dietitian, Chiropractor, Prosthetist, Lifeguard, Coast Guard Officer, Mountain Rescuer, Bomb Disposal Expert, Bodyguard, Security Guard, Prison Guard, Crime Scene Investigator, Private Detective, Fire Investigator, Army Medic, Drill Sergeant, Navy Sailor, Fighter Pilot, Customs Officer, Traffic Warden, Emergency Dispatcher, Storm Chaser, Boxer, Wrestler, Fencer, Archery Champion, Gymnast, Swimmer, Marathon Runner, Weightlifter, Yoga Instructor, Personal Trainer, Figure Skater, Snowboarder, Surfer, Skateboarder, Golfer, Rock Climber, Referee, Horse Jockey, Film Director, Stunt Performer, Stage Actor, Stand-Up Comedian, Stage Magician, Ballet Dancer, Breakdancer, Circus Clown, Acrobat, Fashion Designer, Fashion Model, Tailor, Hairdresser, Makeup Artist, Radio Host, News Anchor, Photographer, Tattoo Artist, Portrait Painter, Sculptor, Potter, Glassblower, Blacksmith's Heir, Jeweler, Watchmaker, Shoemaker, Weaver, Bookbinder, Candle Maker, Violin Maker, Stonemason, Novelist, Poet, Comic Book Artist, Orchestra Conductor, Trumpet Player, Defense Lawyer, Prosecutor, Judge, Accountant, Banker, Stockbroker, Estate Agent, Auctioneer, Insurance Agent, Chief Executive, Office Secretary, Marketing Manager, Car Salesperson, Shopkeeper, Diplomat, Tax Inspector, Notary, Recruiter, Marine Biologist, Paleontologist, Volcanologist, Meteorologist, Nuclear Physicist, Geneticist, Neuroscientist, Zoologist, Entomologist, Mathematician, Anthropologist, Ecologist, Forensic Chemist, Seismologist, Astrophysicist, Ocean Diver, Vaccine Researcher, Polar Scientist, Mechanic, Civil Engineer, Aerospace Engineer, Coal Miner, Gold Prospector, Oil Rig Worker, Factory Worker, Forklift Operator, Steelworker, Welder's Apprentice, Wind Turbine Technician, Power Plant Operator, Railway Engineer, Shipbuilder, Clock Tower Keeper, Recycling Collector, Furniture Maker, Elevator Technician, Programmer, Game Designer, Data Scientist, Security Hacker, Network Technician, Robot Designer, Web Designer, Tech Support Agent, App Developer, Drone Operator, Sound Engineer, 3D Artist, Special Effects Artist, Satellite Engineer, Chip Designer, Database Keeper, Phone Repairer, Virtual Reality Tester

## Module format
Group your jobs into 6-8 fields of 30-45 jobs by theme. Field ids must start with your module's name in lower case.

```lua
--!strict
-- Real jobs drawn from: <the datasets and pages you actually used>.
-- name | how many people | hats | clothes | tools | colours | attack styles | six skill words | fact
return {
	{ id = "<module>_mill", name = "Mill and Loom", family = "Civic", color = 0xE8A03B, jobs = [[
Row one...
Row two...
]] },
} :: { any }
```
`name` is a short plain field name (max 22 letters). `family` is one of: Civic, Wilds, Athletics, Media, Legends, Future (pick by feel). `color` is a bright hex.

## Checking

After changing a module in Studio, run this and fix rows until it says `Errors: 0`:

```lua
local c = game.ServerScriptService.Tools.JobCheck:Clone() c.Parent = game.ServerScriptService.Tools
local r = require(c).report("Makers") c:Destroy() return r
```

`Validate.report()` then checks every single hero for a unique name, look, picture, bio and kit.

Hero ids are `job_<name>_<number>` and live in players' saves. Never rename a job or lower its count
after release; adding jobs is safe.