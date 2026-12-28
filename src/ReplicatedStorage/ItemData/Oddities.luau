--!strict
--[[
	The silly side of the forge. Nothing here drops anywhere: a smith has to want it.
		things    100 everyday objects, ten from every place, each with an effect of its own
		versions  50 ways they can come out. The version decides the rarity and adds a second effect.
		          Every thing in every version is an item: "odd.duck.haunted", 5,000 in all.
		wonders   one-of-a-kind pieces. Some are only jokes, some are the strongest gear in the game:
		          "wonder.plot_armor"
	Stats are for tier 1, Common, like in Items. [a+b] in an effect grows with the rarity.
	Items turns all of this into items, Recipes into recipes.
]]
local Oddities = {}

-- { key, name, slot, icon, colour, stats, effect, line }. Ten for each place, in order.
local THINGS = {
	-- Forgotten Forest
	{ "stick", "Really Good Stick", "Weapon", "wood", "brown", { atk = 9, spd = 2 }, "always: dmg [2+1]", "The best one on the whole path." },
	{ "wet_fish", "Wet Fish", "Weapon", "fish", "sky", { atk = 10, acc = 2 }, "onhit [6+1]% cd2 > enemy:knock 2", "Slaps harder than you would think." },
	{ "slingshot", "Acorn Slingshot", "Weapon", "bow", "olive", { atk = 7, range = 0.8, crit = 2 }, "vshigh: dmg [4+1.5]", "The squirrels want it back." },
	{ "flower_pot", "Flower Pot", "Helmet", "pot", "rust", { hp = 30, def = 5 }, "onlow > self:shield [1+0.1]", "The daisy comes with it." },
	{ "bird_nest", "Bird Nest", "Helmet", "bowl", "tan", { eva = 2, hp = 20 }, "every 9 > self:energy [4+1]", "Two eggs. Do not nod." },
	{ "picnic_blanket", "Picnic Blanket", "Armor", "robe", "red", { hp = 34, res = 5 }, "every 7 > self:heal [0.3+0.05]", "Ants included." },
	{ "cardboard_box", "Cardboard Box", "Armor", "box", "tan", { def = 6, eva = 2 }, "early: eva [3+0.7]", "Nobody ever checks the box." },
	{ "rain_boots", "Muddy Rain Boots", "Boots", "boots", "yellow", { hp = 18, spd = 3 }, "onhurt [6+1]% cd3 > rand:slow 20/3", "Puddles fear them." },
	{ "pet_rock", "Pet Rock", "Charm", "rock", "slate", { def = 7, hp = 20 }, "always: taken -[1+0.6]", "Its name is Steve. It is a good listener." },
	{ "clover", "Four-Leaf Clover", "Charm", "charm", "green", { crit = 3, regen = 0.2 }, "always: loot [4+1.5]", "One leaf is glued on." },
	-- Ancient Castle
	{ "frying_pan", "Frying Pan", "Weapon", "pan", "slate", { atk = 11, def = 3 }, "onhit [4+0.8]% cd4 > enemy:stun 0.6", "Bong." },
	{ "rolling_pin", "Rolling Pin", "Weapon", "brush", "tan", { atk = 10, cdmg = 5 }, "onhit [8+2]% > enemy:sunder 14/4", "Flattens dough and knights." },
	{ "feather_duster", "Feather Duster", "Weapon", "feather", "pink", { sp = 9, spd = 3 }, "onhit [8+1.5]% > enemy:weaken 10/3", "Hard to fight while sneezing." },
	{ "soup_pot", "Soup Pot", "Helmet", "pot", "silver", { def = 6, hp = 26 }, "always: taken -[1+0.6]", "Lunch was tomato." },
	{ "tin_bucket", "Tin Bucket", "Helmet", "bucket", "silver", { def = 8, acc = -2 }, "always: def [4+1.5]", "You cannot see. It cannot hurt." },
	{ "kitchen_apron", "Kitchen Apron", "Armor", "vest", "white", { hp = 30, atk = 3 }, "onkill > self:heal [0.6+0.1]", "Says KISS THE KNIGHT." },
	{ "shower_curtain", "Shower Curtain", "Armor", "robe", "cyan", { res = 9, eva = 1 }, "always: res [4+1.5]", "A cape, if you say so with confidence." },
	{ "roller_skates", "Rusty Roller Skates", "Boots", "skates", "red", { spd = 7, def = -2 }, "early: spd [7+2]", "Brakes were extra." },
	{ "spare_key", "Spare Key", "Charm", "key", "gold", { crit = 4, spd = 2 }, "onstart > self:energy [8+2]", "It was under the mat. It is always under the mat." },
	{ "rubber_duck", "Rubber Duck", "Charm", "duck", "yellow", { hp = 26, regen = 0.3 }, "every 8 > allies:heal [0.15+0.03]", "Explain your battle plan to it. It helps." },
	-- Haunted Crypt
	{ "plunger", "Plunger", "Weapon", "plunger", "red", { atk = 9, acc = 3 }, "onhit [5+1]% cd4 > enemy:root 1.2", "It sticks to vampires." },
	{ "toilet_brush", "Toilet Brush", "Weapon", "brush", "white", { atk = 8, crit = 3 }, "onhit [8+1.5]% > enemy:poison 0.12/4", "Used." },
	{ "umbrella", "Old Umbrella", "Weapon", "umbrella", "navy", { sp = 9, res = 4 }, "onstart > self:shield [0.6+0.1]", "Opening it indoors is the whole point." },
	{ "pumpkin", "Pumpkin Head", "Helmet", "pumpkin", "orange", { hp = 36, crit = 1 }, "onstart > all:weaken [5+1]/6", "Smells like October." },
	{ "paper_bag", "Paper Bag", "Helmet", "bag", "tan", { eva = 3, spd = 2 }, "ondodge > self:critup [6+2]/4", "Two holes. One is for the mouth, sadly." },
	{ "bed_sheet", "Bed Sheet", "Armor", "robe", "white", { eva = 3, res = 5 }, "onlow > self:evaup [12+2]/6", "Boo." },
	{ "bone_pajamas", "Bone Pajamas", "Armor", "vest", "black", { hp = 32, atk = 4 }, "onkill [30+4]% > self:summon skeleton 1", "They glow in the dark. So does he." },
	{ "fuzzy_slippers", "Fuzzy Slippers", "Boots", "slipper", "pink", { hp = 22, regen = 0.3 }, "every 6 > self:heal [0.25+0.04]", "No ghost has ever heard you coming." },
	{ "music_box", "Broken Music Box", "Charm", "box", "purple", { sp = 7, res = 3 }, "every 10 > rand:silence [0.8+0.1]", "Plays one note. The wrong one." },
	{ "chicken_bone", "Lucky Chicken Bone", "Charm", "fang", "cream", { atk = 5, crit = 2 }, "always: crit [2+0.7]", "Not lucky for the chicken." },
	-- Desert Ruins
	{ "baguette", "Stale Baguette", "Weapon", "baguette", "tan", { atk = 12, def = 2 }, "vsstrong: dmg [4+1.5]", "Three weeks old. Harder than iron." },
	{ "cactus", "Cactus on a Handle", "Weapon", "cactus", "green", { atk = 9, hp = 18 }, "onhit [10+2]% > enemy:bleed 0.14/4", "The handle is also cactus." },
	{ "water_gun", "Water Gun", "Weapon", "wand", "lime", { sp = 8, range = 0.6 }, "onhit [10+2]% > enemy:slow 16/3", "In a desert, this is a threat." },
	{ "traffic_cone", "Traffic Cone", "Helmet", "cone", "orange", { hp = 30, res = 5 }, "onstart > all:taunt 1.5; self:guard [10+2]/5", "Everybody goes around you." },
	{ "straw_hat", "Straw Hat", "Helmet", "hood", "yellow", { spd = 3, regen = 0.2 }, "highhp: dmg [3+1]", "The horse ate the back half." },
	{ "beach_towel", "Beach Towel", "Armor", "robe", "magenta", { hp = 28, res = 6 }, "always: heal [6+2]", "Sand in every fold, forever." },
	{ "life_jacket", "Life Jacket", "Armor", "vest", "orange", { hp = 44 }, "onlow > self:heal [1+0.15]", "The nearest sea is 900 miles away." },
	{ "flip_flops", "Flip-Flops", "Boots", "sandals", "cyan", { spd = 5, eva = 1 }, "oncast > self:spdup [5+2]/4", "Flip. Flop. Flip. Flop." },
	{ "sunglasses", "Cool Sunglasses", "Charm", "glasses", "black", { crit = 3, cdmg = 6 }, "always: cdmg [5+2]", "You do not take them off. Not even at night." },
	{ "sunscreen", "Sunscreen", "Charm", "bottle", "white", { res = 8, hp = 12 }, "onstart > allies:shield [0.2+0.04]", "Factor 5,000." },
	-- Frozen Kingdom
	{ "snow_shovel", "Snow Shovel", "Weapon", "shovel", "blue", { atk = 11, def = 2 }, "onhit [5+1]% cd3 > splash:dmg 0.6", "The driveway never ends." },
	{ "icicle", "Giant Icicle", "Weapon", "shard", "cyan", { atk = 9, cdmg = 7 }, "oncrit cd3 > enemy:freeze [0.4+0.05]", "Best before spring." },
	{ "ice_cream", "Ice Cream Cone", "Weapon", "icecream", "pink", { sp = 10, regen = 0.2 }, "oncast [20+3]% cd3 > weak:mag 0.8,slow 20/3", "One scoop for you, one for their face." },
	{ "bobble_hat", "Bobble Hat", "Helmet", "beanie", "red", { hp = 28, res = 4 }, "always: hp [3+1]", "The bobble does the thinking." },
	{ "fishbowl", "Fishbowl", "Helmet", "orb", "sky", { sp = 6, hp = 18 }, "every 8 > self:energy [4+1]", "Gary lives here. You are the guest." },
	{ "ugly_sweater", "Ugly Sweater", "Armor", "sweater", "green", { hp = 36, def = 4 }, "onhurt [8+1.5]% cd3 > rand:blind 18/3", "It hurts to look at. That is the defense." },
	{ "penguin_suit", "Penguin Suit", "Armor", "plate", "black", { def = 7, spd = 2 }, "always: def [3+1], res [3+1]", "The other penguins know." },
	{ "ice_skates", "Ice Skates", "Boots", "skates", "white", { spd = 5, atk = 3 }, "onkill > self:spdup [10+3]/5", "Terrible on stairs." },
	{ "snow_globe", "Snow Globe", "Charm", "orb", "white", { sp = 6, res = 4 }, "every 9 > all:slow [8+2]/3", "Shake it and somewhere a village screams." },
	{ "hot_chocolate", "Hot Chocolate", "Charm", "cup", "brown", { hp = 24, regen = 0.4 }, "every 8 > ally:heal [0.4+0.06]", "With tiny marshmallows." },
	-- Lava Caverns
	{ "hot_dog", "Hot Dog", "Weapon", "hotdog", "red", { atk = 10, hp = 20 }, "onhit [10+2]% > enemy:burn 0.15/4", "Very hot. Still a dog, legally." },
	{ "bbq_fork", "Barbecue Fork", "Weapon", "trident", "silver", { atk = 11, range = 0.4 }, "vsdebuff: dmg [5+1.5]", "Turn once, when golden." },
	{ "fire_extinguisher", "Fire Extinguisher", "Weapon", "bottle", "red", { sp = 11, def = 3 }, "oncast [20+3]% cd4 > all:blind 12/3", "Foam first, questions later." },
	{ "welding_mask", "Welding Mask", "Helmet", "mask", "slate", { def = 7, atk = 3 }, "always: atk [2+1]", "You look like you know what you are doing." },
	{ "chef_hat", "Chef Hat", "Helmet", "chef", "white", { sp = 6, regen = 0.2 }, "team: heal [3+1]", "Taller hat, better soup. It is science." },
	{ "tin_barrel", "Oil Barrel", "Armor", "shell", "rust", { def = 9, hp = 24, spd = -2 }, "onstart > self:thorns [10+2]/20", "Held up by two straps and hope." },
	{ "fire_blanket", "Fire Blanket", "Armor", "robe", "red", { res = 8, hp = 22 }, "onhurt [8+2]% cd3 > self:shield 0.7", "Warm, ironically." },
	{ "toast_shoes", "Burnt Toast Shoes", "Boots", "treads", "brown", { spd = 4, atk = 4 }, "onkill > self:atkup [8+3]/5", "Butter side down, every step." },
	{ "chili_pepper", "World's Hottest Chili", "Charm", "chili", "red", { atk = 5, sp = 5 }, "every 8 > self:atkup [8+2]/4,spup [8+2]/4", "You signed a form." },
	{ "smoke_alarm", "Smoke Alarm", "Charm", "bell", "white", { spd = 3, res = 4 }, "onstart > all:stun [0.5+0.05]", "Low battery. Beep." },
	-- Cyber City
	{ "controller", "Unplugged Controller", "Weapon", "controller", "slate", { sp = 9, crit = 2 }, "oncast [18+3]% cd3 > rand:mag 0.8,stun 0.4", "Your little brother has been playing for hours." },
	{ "keyboard", "Loud Keyboard", "Weapon", "keyboard", "black", { atk = 9, spd = 4 }, "onhit cd1 > self:satk [1+0.2]/6", "Clack clack clack clack clack." },
	{ "selfie_stick", "Selfie Stick", "Weapon", "spear", "pink", { atk = 8, range = 0.8 }, "oncrit cd2 > self:energy [4+1]", "One more. My eyes were closed." },
	{ "vr_headset", "VR Headset", "Helmet", "glasses", "white", { eva = 3, sp = 4 }, "early: dmg [5+2]", "You have walked into the same wall nine times." },
	{ "satellite_dish", "Satellite Dish", "Helmet", "bowl", "silver", { sp = 5, acc = 4 }, "every 10 > self:energy [6+1.5]", "Gets 200 channels. All of them shopping." },
	{ "bubble_wrap", "Bubble Wrap", "Armor", "mail", "cyan", { hp = 32, def = 4 }, "onhurt [10+2]% cd2 > self:shield 0.5", "Pop. Pop pop. Pop." },
	{ "gaming_chair", "Gaming Chair", "Armor", "plate", "red", { def = 6, crit = 2 }, "always: crit [2+0.6], acc 3", "It is not cheating. It is just comfortable." },
	{ "hover_shoes", "Hover Shoes", "Boots", "treads", "cyan", { spd = 5, eva = 2 }, "always: spd [3+1]", "They hover one millimetre. It counts." },
	{ "old_phone", "Phone From 2003", "Charm", "phone", "navy", { def = 6, acc = 3 }, "always: taken -[2+0.6]", "Battery: 6 days. Cannot be broken." },
	{ "dead_battery", "Dead Battery", "Charm", "battery", "lime", { regen = 0.4, sp = 4 }, "onlow > self:energy [15+3]", "Has one percent left when it matters." },
	-- Sky Temple
	{ "pillow", "Fighting Pillow", "Weapon", "pillow", "white", { atk = 10, hp = 24 }, "onhit [4+0.7]% cd5 > enemy:stun 0.8", "Good night." },
	{ "paper_plane", "Paper Plane", "Weapon", "plane", "white", { sp = 9, range = 0.7 }, "oncast [22+3]% cd2 > far:mag 0.9", "Folded from an important letter." },
	{ "broom", "Witch's Spare Broom", "Weapon", "broom", "yellow", { atk = 8, spd = 5 }, "onkill > self:spdup [12+3]/5", "Flies a bit. Mostly to the left." },
	{ "propeller_hat", "Propeller Hat", "Helmet", "circlet", "red", { spd = 4, eva = 2 }, "always: eva [1+0.5]", "Lifts your spirits and nothing else." },
	{ "balloon_hat", "Weather Balloon", "Helmet", "balloon", "sky", { hp = 24, res = 5 }, "late: dmg [5+2]", "Rain at three. Hail at you." },
	{ "parachute", "Used Parachute", "Armor", "robe", "lime", { hp = 30, eva = 2 }, "onlow > self:shield [1.2+0.12]", "Used once. It worked, probably." },
	{ "cloud_onesie", "Cloud Onesie", "Armor", "vest", "sky", { hp = 34, regen = 0.2 }, "highhp: taken -[3+1]", "The softest way to be hit by lightning." },
	{ "pogo_stick", "Pogo Stick", "Boots", "stompers", "orange", { atk = 5, spd = 3 }, "onhit [6+1]% cd3 > splash:dmg 0.5", "Boing." },
	{ "whistle", "Referee's Whistle", "Charm", "bell", "silver", { acc = 5, spd = 3 }, "every 11 > strong:silence [1+0.15]", "That was a foul and you know it." },
	{ "kite", "Runaway Kite", "Charm", "banner", "red", { spd = 4, eva = 2 }, "ondodge > self:spdup [8+2]/4", "It left somebody behind at the beach." },
	-- Shadow Realm
	{ "flashlight", "Flashlight", "Weapon", "torch", "yellow", { sp = 10, acc = 4 }, "onhit [12+2]% > enemy:blind 14/3", "The shadows hate this one." },
	{ "banana", "Banana", "Weapon", "banana", "yellow", { atk = 9, crit = 3 }, "onhit [5+1]% cd4 > enemy:root 1,sunder 12/4", "The peel is the dangerous part." },
	{ "sock_puppet", "Sock Puppet", "Weapon", "sock", "violet", { sp = 8, hp = 20 }, "oncast [14+2]% cd8 > self:summon clone 1", "It says things you would never say." },
	{ "fake_moustache", "Fake Moustache", "Helmet", "moustache", "brown", { eva = 3, crit = 2 }, "early: eva [3+0.6], crit [3+1]", "Who is this handsome stranger?" },
	{ "ski_mask", "Ski Mask", "Helmet", "hood", "black", { atk = 5, eva = 2 }, "always: coins [8+3]", "For skiing. Only for skiing." },
	{ "trench_coat", "Three Kids in a Coat", "Armor", "robe", "tan", { hp = 48 }, "onlow > self:summon fan 1; self:heal [0.6+0.1]", "One adult ticket, please." },
	{ "ninja_pajamas", "Ninja Pajamas", "Armor", "vest", "navy", { eva = 3, atk = 4 }, "ondodge cd1 > rand:dmg [0.5+0.06]", "Silent. Except for the snoring." },
	{ "clown_shoes", "Clown Shoes", "Boots", "boots", "red", { hp = 24, spd = 2, eva = 1 }, "onhurt [7+1]% cd4 > rand:stun 0.5", "Size 74. Honk." },
	{ "crystal_ball", "Crystal Ball", "Charm", "orb", "purple", { sp = 7, acc = 3 }, "always: eva [1+0.4], crit [1+0.6]", "It says: ask again after lunch." },
	{ "left_sock", "The Missing Sock", "Charm", "sock", "white", { spd = 3, hp = 20 }, "always: loot [4+1.5], coins [4+1.5]", "So this is where it went." },
	-- Cosmic Dimension
	{ "foam_sword", "Foam Sword", "Weapon", "sword", "lime", { atk = 10, spd = 3 }, "always: spd [3+1], dmg [1+0.7]", "Tested on brothers and sisters." },
	{ "pizza_slice", "Pizza Slice", "Weapon", "pizza", "gold", { atk = 9, hp = 24 }, "onhit [8+1.5]% cd1 > self:heal 0.5", "Pointy end first." },
	{ "tv_remote", "Universal Remote", "Weapon", "remote", "black", { sp = 11, spd = 2 }, "oncast [12+2]% cd6 > strong:stun 1", "It really is universal. Press pause." },
	{ "space_helmet", "Toy Space Helmet", "Helmet", "helm", "white", { def = 5, res = 5, hp = 16 }, "always: taken -[1+0.6]", "Ages 6 and up." },
	{ "foil_hat", "Tin Foil Hat", "Helmet", "cone", "silver", { res = 9, sp = 3 }, "always: res [5+2]", "They cannot read your mind. They tried and got bored." },
	{ "space_suit", "Rented Space Suit", "Armor", "plate", "white", { hp = 34, def = 5 }, "always: hp [3+1]", "Due back on Tuesday." },
	{ "alien_costume", "Alien Costume", "Armor", "shell", "lime", { hp = 28, sp = 4 }, "onhurt [8+1.5]% cd3 > rand:mag 0.8", "The zip is on the inside. Wait." },
	{ "moon_boots", "Moon Boots", "Boots", "stompers", "silver", { spd = 4, hp = 20 }, "always: eva [1+0.4], spd [2+0.8]", "One small step. Then a very slow fall." },
	{ "moon_cheese", "Moon Cheese", "Charm", "cheese", "yellow", { hp = 40 }, "every 6 > self:heal [0.3+0.05]", "They were right all along." },
	{ "black_hole", "Baby Black Hole", "Charm", "orb", "black", { atk = 5, sp = 5 }, "every 10 > all:mag [0.3+0.05]", "Feed twice a day. Keep away from planets." },
} :: { { any } }

-- { key, word, rarity, colour or nil to keep the thing's own, effect }
local VERSIONS = {
	{ "soggy", "Soggy", "Common", nil, "always: res 3" },
	{ "dusty", "Dusty", "Common", nil, "always: taken -1" },
	{ "dented", "Dented", "Common", nil, "always: def 4" },
	{ "secondhand", "Secondhand", "Common", nil, "always: coins 5" },
	{ "sticky", "Sticky", "Common", nil, "onhit 6% > enemy:slow 10/2" },
	{ "tiny", "Tiny", "Common", nil, "always: eva 1" },
	{ "wobbly", "Wobbly", "Common", nil, "always: spd 4, acc -2" },
	{ "chilly", "Chilly", "Common", "cyan", "onhurt 6% cd3 > rand:slow 12/2" },
	{ "extra_large", "Extra Large", "Uncommon", nil, "always: hp 5, spd -1" },
	{ "homemade", "Homemade", "Uncommon", nil, "always: heal 6" },
	{ "squeaky", "Squeaky", "Uncommon", nil, "onstart > all:taunt 1.5; self:shield 0.6" },
	{ "spicy", "Spicy", "Uncommon", "red", "onhit 9% > enemy:burn 0.12/3" },
	{ "overdue", "Overdue", "Uncommon", nil, "late: dmg 7" },
	{ "discount", "Discount", "Uncommon", nil, "always: coins 12" },
	{ "greasy", "Greasy", "Uncommon", nil, "always: eva 2" },
	{ "smelly", "Smelly", "Uncommon", "olive", "onstart > all:weaken 7/6" },
	{ "microwaved", "Microwaved", "Rare", nil, "onhit 12% > enemy:burn 0.16/4" },
	{ "haunted", "Haunted", "Rare", "sky", "onkill 45% > self:summon spirit 1" },
	{ "caffeinated", "Caffeinated", "Rare", "brown", "always: spd 9" },
	{ "angry", "Angry", "Rare", "red", "lowhp: dmg 20" },
	{ "upside_down", "Upside-Down", "Rare", nil, "ondodge > self:critup 15/4" },
	{ "borrowed", "Borrowed", "Rare", nil, "always: loot 10, xp 10" },
	{ "inflatable", "Inflatable", "Rare", nil, "onlow > self:shield 1.5" },
	{ "glowing", "Glowing", "Rare", "lime", "every 8 > allies:heal 0.25" },
	{ "polite", "Polite", "Rare", nil, "onstart > allies:energy 8" },
	{ "electric", "Electric", "Epic", "yellow", "every 7 > rand*2:mag 0.5,stun 0.3" },
	{ "invisible", "Invisible", "Epic", "white", "early: eva 14" },
	{ "overclocked", "Overclocked", "Epic", "magenta", "oncast > self:spdup 16/4" },
	{ "vampire", "Vampire", "Epic", "crimson", "onhit 20% > self:heal 0.6" },
	{ "suspicious", "Suspicious", "Epic", nil, "onhit 14% cd2 > enemy:mark 14/4" },
	{ "frozen_solid", "Frozen Solid", "Epic", "cyan", "onhit 8% cd4 > enemy:freeze 0.9" },
	{ "exploding", "Exploding", "Epic", "orange", "onkill > all:mag 0.7" },
	{ "self_aware", "Self-Aware", "Epic", nil, "highhp: dmg 9, taken -6" },
	{ "golden", "Golden", "Legendary", "gold", "always: coins 45, loot 20" },
	{ "radioactive", "Radioactive", "Legendary", "lime", "every 5 > all:poison 0.2/4" },
	{ "magnetic", "Magnetic", "Legendary", "slate", "onstart > all:slow 25/6 & vsdebuff: dmg 12" },
	{ "cloned", "Cloned", "Legendary", nil, "onstart > self:summon clone 1" },
	{ "unbreakable", "Unbreakable", "Legendary", "silver", "always: taken -12" },
	{ "time_travelling", "Time-Travelling", "Legendary", "teal", "onlow > self:heal 3,cleanse 3" },
	{ "volcanic", "Volcanic", "Mythic", "orange", "onhit 25% > enemy:burn 0.28/4 & onkill > all:mag 1" },
	{ "possessed", "Possessed", "Mythic", "purple", "onstart > self:summon spirit 1 & onkill > self:summon spirit 1" },
	{ "championship", "Championship", "Mythic", "gold", "vsboss: dmg 24 & always: crit 6" },
	{ "bulletproof", "Bulletproof", "Mythic", "navy", "always: taken -15 & onhurt 14% cd2 > self:shield 1.2" },
	{ "holy", "Holy", "Divine", "cream", "every 6 > allies:heal 0.8 & always: taken -10" },
	{ "supersonic", "Supersonic", "Divine", "sky", "always: spd 20 & oncast > self:critup 20/5" },
	{ "dragon_powered", "Dragon-Powered", "Divine", "crimson", "every 5 > all:mag 0.8,burn 0.25/4" },
	{ "meteor", "Meteor", "Celestial", "orange", "every 6 > all:dmg 0.9,mag 0.9 & always: dmg 14" },
	{ "immortal", "Immortal", "Celestial", "mint", "onlow > self:heal 5,guard 45/6 & always: taken -14" },
	{ "forbidden", "Forbidden", "Transcendent", "black", "always: dmg 26, crit 12 & onhit 20% > self:heal 1" },
	{ "impossible", "Impossible", "Secret", "violet", "always: dmg 34, taken -18, spd 14 & onkill > allies:heal 1.2" },
} :: { { any } }

--[[ { key, name, slot, icon, colour, rarity, place, stats, effect, line, what else it takes }
	The strong ones cost far more than gear of the same rarity, see Recipes. ]]
local WONDERS = {
	-- only for laughs
	{ "just_a_rock", "Just a Rock", "Weapon", "rock", "slate", "Common", 1, { atk = 1 }, "always: acc 1", "It does nothing. It is very proud of that.", { mossbark = 1 } },
	{ "cardboard_sword", "Cardboard Sword +1", "Weapon", "sword", "tan", "Common", 1, { atk = 7, spd = 3 }, "always: dmg 1", "The +1 is drawn on.", { duct_tape = 1 } },
	{ "participation_trophy", "Participation Trophy", "Charm", "trophy", "gold", "Uncommon", 2, { hp = 10 }, "always: xp 14", "You were there!", { old_rivet = 5 } },
	{ "left_shoe", "Only the Left Shoe", "Boots", "boots", "brown", "Uncommon", 2, { spd = 9 }, "always: spd 6, eva -2", "Fast, but only in circles.", { old_rivet = 5 } },
	{ "homework", "Eaten Homework", "Weapon", "scroll", "white", "Rare", 3, { sp = 10 }, "onstart > all:weaken 12/6", "The dog did it. The dog is a skeleton.", { tome_small = 5 } },
	{ "long_spoon", "Ten-Foot Spoon", "Weapon", "spear", "silver", "Rare", 3, { atk = 8, range = 2 }, "always: heal 10", "Soup is for sharing. From over there.", { meal_crypt_soup = 5 } },
	{ "expired_coupon", "Expired Coupon", "Charm", "scroll", "yellow", "Rare", 4, { acc = 4 }, "always: coins 50", "Try it anyway. The cashier is tired.", { tome_small = 5 } },
	{ "loading_bar", "Stuck Loading Bar", "Weapon", "staff", "lime", "Rare", 7, { sp = 12, spd = -4 }, "late: sp 30, dmg 15", "99 percent since Tuesday.", { circuit = 50 } },
	{ "kings_new_armor", "The King's New Armor", "Armor", "robe", "white", "Epic", 2, { eva = 9 }, "early: eva 12 & always: res 10", "Everyone says it looks wonderful.", { royal_seal = 12 } },
	{ "wet_floor", "Wet Floor Sign", "Charm", "cone", "yellow", "Epic", 5, { def = 6, res = 6 }, "onhurt 16% cd3 > rand:stun 0.8", "They were warned.", { frost_sliver = 60 } },
	{ "intern", "Unpaid Intern", "Charm", "badge", "sky", "Epic", 7, { regen = 0.4, sp = 5 }, "every 14 > self:summon crew 1", "Gets college credit. Allegedly.", { meal_cyber_tea = 10 } },
	{ "folding_chair", "Folding Chair", "Weapon", "chair", "slate", "Epic", 4, { atk = 13, def = 4 }, "onhit 18% cd3 > enemy:stun 0.9", "Banned in eleven arenas.", { iron_badge = 10 } },
	{ "alarm_clock", "Alarm Clock for Monday", "Charm", "hourglass", "red", "Legendary", 6, { spd = 6, regen = 0.3 }, "every 9 > all:silence 1.2 & always: spd 10", "Nobody is happy now.", { meal_lava_tea = 15 } },
	{ "grandmas_slipper", "Grandma's Slipper", "Weapon", "slipper", "magenta", "Legendary", 5, { atk = 12, acc = 12, range = 1.2 }, "vshigh: dmg 35 & onhit 10% cd4 > enemy:stun 0.8", "She has never missed.", { meal_frozen_pie = 20 } },
	-- far too strong
	{ "ban_hammer", "The Ban Hammer", "Weapon", "hammer", "red", "Mythic", 7, { atk = 20, hp = 50 }, "always: dmg 35, taken -8 & vslow: dmg 60 & onkill > all:silence 2 & onhit 15% cd4 > enemy:stun 1.2", "Reason: yes.", { iron_badge = 40 } },
	{ "refund_vest", "No-Refund Vest", "Armor", "vest", "lime", "Mythic", 6, { hp = 100, def = 10 }, "always: taken -20 & onstart > self:thorns 80/60 & onhurt 30% cd1 > self:heal 1.6", "All damage is final. Yours is not.", { potion_thorn_4 = 5 } },
	{ "infinite_coffee", "Infinite Coffee", "Charm", "cup", "brown", "Divine", 8, { spd = 12, regen = 1 }, "always: spd 24, regen 60 & onult > self:energy 45", "You can hear colours.", { potion_speed_5 = 5, meal_sky_tea = 50 } },
	{ "every_crown", "Every Crown at Once", "Helmet", "crown", "gold", "Divine", 8, { hp = 70, def = 8, res = 8 }, "team: atk 14, sp 14, def 14", "Heavy is the neck.", { royal_seal = 150 } },
	{ "already_there", "Boots of Already Being There", "Boots", "treads", "cyan", "Divine", 8, { spd = 14, eva = 4 }, "early: spd 45, dmg 25 & always: eva 10 & onkill > self:spdup 30/5", "You put them on yesterday. Tomorrow.", { potion_rush_5 = 5 } },
	{ "chainsaw_spoon", "Spoon With a Chainsaw On It", "Weapon", "shovel", "silver", "Divine", 6, { atk = 22, crit = 6 }, "onhit > enemy:bleed 0.35/4 & vsdebuff: dmg 45 & always: atk 20, sp 20, crit 15", "For very tough soup.", { meal_lava_soup = 60, magma_heart = 150 } },
	{ "pocket_sun", "Pocket Sun", "Charm", "star", "amber", "Celestial", 10, { sp = 18, atk = 18 }, "every 4 > all:mag 1.8,burn 0.5/4 & always: atk 25, sp 25", "Wash separately.", { potion_fire_5 = 8, cosmic_crystal = 200 } },
	{ "armor_of_nope", "Armor of Nope", "Armor", "plate", "navy", "Celestial", 9, { hp = 90, def = 16, res = 16 }, "always: taken -30 & onhurt 20% cd2 > self:shield 2", "Nope.", { potion_stone_5 = 8, potion_shield_5 = 8 } },
	{ "last_word", "The Last Word", "Weapon", "book", "violet", "Celestial", 9, { sp = 24, res = 8 }, "onult > all:mag 3,silence 3 & always: sp 28, dmg 18", "And another thing.", { tome_life = 3 } },
	{ "group_chat", "Phone With the Group Chat", "Charm", "phone", "magenta", "Celestial", 7, { hp = 60, sp = 10, atk = 10 }, "onstart > self:summon crew 2,summon drone 1,summon fan 1 & every 9 > self:summon crew 1 & always: dmg 40, taken -15", "They all came. They brought snacks.", { viral_spark = 150 } },
	{ "sword_cutter", "Sword That Cuts Other Swords", "Weapon", "sword", "white", "Transcendent", 10, { atk = 26, crit = 8, cdmg = 20 }, "always: dmg 45, crit 18, cdmg 45 & onhit 30% > enemy:sunder 45/5", "Store it alone.", { potion_strength_5 = 10, potion_heavy_5 = 10 } },
	{ "second_chance", "Second Second Chance", "Charm", "heart", "pink", "Transcendent", 10, { hp = 140, regen = 0.8 }, "onallydeath > allies:heal 3,guard 40/6 & team: hp 20 & onlow > self:heal 6", "For when you used the first one on a door.", { potion_health_5 = 10, potion_healing_5 = 10 } },
	{ "know_better", "Hat of Knowing Better", "Helmet", "hood", "teal", "Transcendent", 9, { hp = 80, sp = 14, atk = 14 }, "always: taken -22, eva 10 & oncast > self:energy 14 & team: crit 8", "It told you so.", { potion_mind_5 = 10, tome_life = 3 } },
	{ "speedrun", "Speedrunner's Shoes", "Boots", "boots", "lime", "Transcendent", 10, { spd = 18, atk = 12, sp = 12 }, "always: spd 35, dmg 22 & onkill > self:energy 35", "They skipped the tutorial and the middle.", { potion_speed_5 = 10, potion_rush_5 = 10 } },
	{ "delete_key", "The Delete Key", "Weapon", "keyboard", "red", "Secret", 10, { sp = 30, crit = 8 }, "onhit 8% cd3 > enemy:mag 8 & always: sp 45, dmg 35 & vslow: dmg 60", "Are you sure? There is no undo.", { quantum_chip = 200, data_cell = 300, potion_mind_5 = 20 } },
	{ "golden_brush", "The Golden Toilet Brush", "Weapon", "brush", "gold", "Secret", 10, { atk = 32, crit = 10, cdmg = 20 }, "always: dmg 90, crit 25 & team: atk 10, sp 10 & onkill > allies:heal 2,energy 20", "The strongest weapon ever made. Yes, this one.", { first_coin = 5, soul_lantern = 300, potion_strength_5 = 20 } },
	{ "plot_armor", "Plot Armor", "Armor", "mail", "gold", "Secret", 10, { hp = 160, def = 18, res = 18 }, "always: taken -38, hp 40 & onlow > self:heal 6,guard 60/8,cleanse 9", "You cannot lose yet. There are more episodes.", { tome_life = 10, potion_stone_5 = 20, potion_health_5 = 20 } },
	{ "everything_sandwich", "Sandwich With Everything", "Charm", "sandwich", "tan", "Secret", 10, { hp = 120, atk = 14, sp = 14, def = 10, res = 10 }, "team: atk 11, sp 11, def 11, hp 11 & every 8 > allies:heal 0.7", "Yes, that too.", {} },
	{ "red_button", "The Big Red Button", "Charm", "button", "red", "Secret", 10, { atk = 20, sp = 20, spd = 10 }, "onstart > all:stun 3,sunder 60/12; self:energy 60 & always: dmg 60, taken -15", "The sign says do not press it. The sign is very small.", { bad_idea = 30, circuit = 1000 } },
	{ "final_boss_crown", "Crown of the Final Boss", "Helmet", "crown", "crimson", "Secret", 10, { hp = 150, atk = 16, sp = 16, def = 12 }, "always: dmg 30, taken -25 & onstart > all:weaken 35/12", "The music changes when you put it on.", { boss_sigil = 400 } },
	{ "uncatchable", "Shoes Nobody Can Catch", "Boots", "slipper", "yellow", "Secret", 10, { spd = 24, eva = 8, hp = 60 }, "always: spd 45, eva 18 & ondodge cd1 > rand:dmg 1.5,mag 1.5", "Last seen everywhere.", { potion_dodge_5 = 20, potion_speed_5 = 20 } },
	{ "homework_done", "Homework, Finished Early", "Weapon", "scroll", "gold", "Secret", 10, { sp = 28, regen = 1.2 }, "team: sp 10, regen 30 & every 6 > all:mag 2,weaken 20/4 & always: sp 30", "Nobody has ever seen one before.", { tome_life = 15, meal_cosmic_tea = 100 } },
} :: { { any } }

Oddities.things, Oddities.versions, Oddities.wonders = {} :: { any }, {} :: { any }, {} :: { any }
Oddities.thing, Oddities.version, Oddities.wonder = {} :: { [string]: any }, {} :: { [string]: any }, {} :: { [string]: any }
for i, t in THINGS do
	local thing = { key = t[1], name = t[2], slot = t[3], icon = t[4], color = t[5], stats = t[6], effect = t[7], line = t[8], place = math.ceil(i / 10) }
	Oddities.things[i] = thing
	Oddities.thing[thing.key] = thing
end
for i, v in VERSIONS do
	local version = { key = v[1], name = v[2], rarity = v[3], color = v[4], effect = v[5] }
	Oddities.versions[i] = version
	Oddities.version[version.key] = version
end
for i, w in WONDERS do
	local wonder = { id = "wonder." .. w[1], key = w[1], name = w[2], slot = w[3], icon = w[4], color = w[5], rarity = w[6], place = w[7], stats = w[8], effect = w[9], line = w[10], extra = w[11], strong = i > 14 }
	Oddities.wonders[i] = wonder
	Oddities.wonder[wonder.id] = wonder
end

function Oddities.id(thing: any, version: any): string
	return "odd." .. thing.key .. "." .. version.key
end

-- The thing and the version behind an id, or nil.
function Oddities.split(id: string): (any, any)
	local a, b = id:match("^odd%.([%a_]+)%.([%a_]+)$")
	local thing, version = Oddities.thing[a or ""], Oddities.version[b or ""]
	if thing and version then
		return thing, version
	end
	return nil, nil
end

-- The one rarity a piece from this list has, or nil when it is something else.
function Oddities.rarityOf(id: string): string?
	local wonder = Oddities.wonder[id]
	if wonder then
		return wonder.rarity
	end
	local _, version = Oddities.split(id)
	return version and version.rarity
end

function Oddities.count(): number
	return #Oddities.things * #Oddities.versions + #Oddities.wonders
end

return Oddities
