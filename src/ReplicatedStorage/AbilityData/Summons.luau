--!strict
-- Helpers that skills can call. Stats are fractions of the summoner's own stats
-- (atk uses whichever of ATK and SP is higher). They fade after `life` seconds.
return {
	drone = { name = "Drone", look = "beast=robot c=silver/cyan", hp = 0.25, atk = 0.45, def = 0.6, spd = 120, range = 8, style = "laser", life = 14 },
	wolf_pup = { name = "Wolf Pup", look = "beast=wolf c=slate/white", hp = 0.35, atk = 0.55, def = 0.6, spd = 125, range = 1.6, style = "bite", life = 14 },
	skeleton = { name = "Skeleton", look = "beast=skeleton c=cream/slate", hp = 0.4, atk = 0.5, def = 0.6, spd = 95, range = 1.6, style = "slash", life = 15 },
	turret = { name = "Turret", look = "beast=robot c=amber/slate", hp = 0.45, atk = 0.5, def = 1.0, spd = 105, range = 11, style = "bolt", life = 14, rooted = true },
	spirit = { name = "Spirit", look = "beast=ghost c=sky/white", hp = 0.25, atk = 0.5, def = 0.4, spd = 110, range = 7, style = "orb", life = 13 },
	fan = { name = "Superfan", look = "s2 hair=curly:brown top=tee held=sign c=pink/yellow", hp = 0.35, atk = 0.4, def = 0.6, spd = 115, range = 1.6, style = "smash", life = 14 },
	imp = { name = "Imp", look = "beast=bat c=crimson/orange", hp = 0.22, atk = 0.6, def = 0.4, spd = 125, range = 6, style = "flame", life = 12 },
	golem_shard = { name = "Golem Shard", look = "beast=golem c=slate/lime", hp = 0.7, atk = 0.35, def = 1.2, spd = 80, range = 1.6, style = "smash", life = 16, threat = 2.4 },
	clone = { name = "Clone", look = "beast=ghost c=purple/violet", hp = 0.3, atk = 0.6, def = 0.5, spd = 130, range = 1.6, style = "slash", life = 10 },
	wisp = { name = "Wisp", look = "beast=flame c=cyan/white", hp = 0.18, atk = 0.5, def = 0.3, spd = 120, range = 8, style = "spark", life = 12 },
	sprout = { name = "Sprout", look = "beast=treant c=green/brown", hp = 0.55, atk = 0.35, def = 0.9, spd = 85, range = 1.6, style = "smash", life = 16, threat = 2 },
	rat = { name = "Rat", look = "beast=rat c=slate/tan", hp = 0.25, atk = 0.5, def = 0.5, spd = 130, range = 1.6, style = "bite", life = 13 },
	bee = { name = "Bee", look = "beast=bee c=yellow/white", hp = 0.18, atk = 0.55, def = 0.4, spd = 132, range = 1.6, style = "stab", life = 12 },
	spider = { name = "Spider", look = "beast=spider c=lime/violet", hp = 0.3, atk = 0.55, def = 0.6, spd = 122, range = 1.6, style = "bite", life = 13 },
	puppet = { name = "Puppet", look = "s2 hair=short:red hat=cap face=paint top=vest held=scissors c=red/yellow", hp = 0.35, atk = 0.55, def = 0.6, spd = 116, range = 1.6, style = "stab", life = 14 },
	-- people and animals from history
	tortoise = { name = "Tortoise", look = "beast=turtle c=olive/tan", hp = 0.75, atk = 0.3, def = 1.3, spd = 70, range = 1.6, style = "bite", life = 18, threat = 2.4 },
	sly_fox = { name = "Sly Fox", look = "beast=wolf c=orange/cream", hp = 0.28, atk = 0.6, def = 0.5, spd = 130, range = 1.6, style = "bite", life = 13 },
	hoplite = { name = "Spartan", look = "s3 hat=corinthian top=armor legs=shorts held=spear c=amber/crimson", hp = 0.5, atk = 0.45, def = 1, spd = 95, range = 1.6, style = "stab", life = 15, threat = 1.6 },
	war_elephant = { name = "War Elephant", look = "beast=elephant c=slate/crimson", hp = 0.85, atk = 0.6, def = 1.1, spd = 80, range = 1.6, style = "smash", life = 16, threat = 2.4 },
	flying_machine = { name = "Flying Machine", look = "beast=glider c=brown/cream", hp = 0.3, atk = 0.55, def = 0.5, spd = 125, range = 8, style = "bolt", life = 14 },
	terracotta = { name = "Clay Soldier", look = "s3 hair=bun:rust top=armor legs=robe held=spear c=tan/rust", hp = 0.45, atk = 0.42, def = 1, spd = 90, range = 1.6, style = "stab", life = 16, threat = 1.4 },
	legionary = { name = "Legionary", look = "s2 hat=knight top=armor legs=shorts held=shield c=crimson/amber", hp = 0.5, atk = 0.5, def = 1, spd = 100, range = 1.6, style = "slash", life = 15, threat = 1.5 },
	old_guard = { name = "Old Guard", look = "s1 hair=short:black hat=tophat face=mustache top=uniform held=blaster c=navy/white", hp = 0.4, atk = 0.55, def = 0.8, spd = 105, range = 9, style = "bolt", life = 15 },
	companion = { name = "Companion", look = "s2 hair=short:brown hat=corinthian top=armor back=cape held=spear c=gold/purple", hp = 0.45, atk = 0.6, def = 0.8, spd = 125, range = 1.6, style = "stab", life = 14 },
	crew = { name = "Deckhand", look = "s3 hair=short:black hat=bandana top=vest held=cutlass c=navy/red", hp = 0.4, atk = 0.5, def = 0.7, spd = 105, range = 1.6, style = "slash", life = 14 },
} :: { [string]: any }
