--!strict
-- Dungeons, difficulties and blessings. Each land needs the previous one cleared. Behind every
-- land are one or two hidden dungeons (see Hidden). 22 + 28 = 50 dungeons.
local Ability = require(game:GetService("ReplicatedStorage").AbilityData.Ability)
local Hidden = require(script.Parent.Hidden)

local DeepLands = require(script.Parent.DeepLands)

local Dungeons = { TOP = 106 }

Dungeons.difficulties = {
	Normal = { i = 1, levels = 0, reward = 1, rarityShift = 0, rooms = { "battle", "battle", "treasure", "elite", "boss" }, color = 0x6BD66B },
	Advanced = { i = 2, levels = 9, reward = 1.9, rarityShift = 0.9, rooms = { "battle", "battle", "treasure", "elite", "battle", "boss" }, color = 0x4FA4F7 },
	Expert = { i = 3, levels = 19, reward = 3.2, rarityShift = 1.8, rooms = { "battle", "elite", "treasure", "battle", "elite", "boss" }, color = 0xB36BF2 },
	Nightmare = { i = 4, levels = 30, reward = 5.5, rarityShift = 3, rooms = { "elite", "battle", "treasure", "elite", "elite", "boss" }, color = 0xFF5C5C, key = "rift_key" },
} :: { [string]: any }
Dungeons.difficultyOrder = { "Normal", "Advanced", "Expert", "Nightmare" }

-- What each kind of room pays in coins and XP, next to an elite room.
Dungeons.SHARE = { battle = 0.6, elite = 1, treasure = 0.8, boss = 2 }

-- palette: sky, back, mid, floor, accent (hex). weather is a client particle style.
Dungeons.list = {
	{ id = "forest", name = "Forgotten Forest", level = 1, boss = "oldroot", elite = "bark_brute", foes = { "mossling", "thorn_wolf", "capspitter", "grove_shaman" }, mats = { "mossbark", "heartwood" }, evo = { "primal_fang" }, coins = 26,
		desc = "The trees moved in after everyone left.", palette = { 0x16302B, 0x1F4A3A, 0x2F6B45, 0x3E7A3F, 0xA5DB4B }, scenery = "trees", weather = "leaves" },
	{ id = "castle", name = "Ancient Castle", level = 5, boss = "hollow_king", elite = "portcullis", foes = { "rust_knight", "crossbow_guard", "stone_gargoyle", "court_hexer" }, mats = { "old_rivet", "royal_seal" }, evo = { "iron_badge" }, coins = 34,
		desc = "The guards were never told the war ended.", palette = { 0x1B1B33, 0x2E2E52, 0x46466E, 0x5A5570, 0xE8B923 }, scenery = "pillars", weather = "dust" },
	{ id = "crypt", name = "Haunted Crypt", level = 10, boss = "gravemother", elite = "tomb_warden", foes = { "bone_soldier", "weeping_shade", "crypt_spider", "candle_monk" }, mats = { "grave_dust", "soul_lantern" }, evo = { "myth_ember" }, coins = 44,
		desc = "Visiting hours are over, permanently.", palette = { 0x10151F, 0x1C2A33, 0x2C4148, 0x37464A, 0x6DB9F2 }, scenery = "graves", weather = "fog" },
	{ id = "desert", name = "Desert Ruins", level = 15, boss = "the_sphinx", elite = "obelisk", foes = { "dune_raider", "scarab_guard", "sand_viper", "sun_priest" }, mats = { "sun_shard", "scarab_eye" }, evo = { "trophy_shard" }, coins = 56,
		desc = "The sand is only borrowing the city.", palette = { 0xE0874A, 0xC96F3F, 0xD99A56, 0xE3B76E, 0x2F9E8F }, scenery = "ruins", weather = "dust" },
	{ id = "frozen", name = "Frozen Kingdom", level = 20, boss = "ice_queen", elite = "yeti", foes = { "ice_imp", "frost_wolf", "snow_witch", "glacier_knight" }, mats = { "frost_sliver", "frozen_core" }, evo = { "viral_spark" }, coins = 70,
		desc = "A palace that forgot how to be warm.", palette = { 0x24406E, 0x3B6AA0, 0x7FB4D9, 0xD5EAF5, 0x4FD6E0 }, scenery = "spikes", weather = "snow" },
	{ id = "lava", name = "Lava Caverns", level = 26, boss = "embermaw", elite = "magma_golem", foes = { "ember_slime", "ash_bat", "lava_mage", "forge_tender" }, mats = { "cinder", "magma_heart" }, evo = { "quantum_chip" }, coins = 86,
		desc = "Bring water. It will not help.", palette = { 0x1E0E14, 0x3B1519, 0x6B221C, 0x3A2428, 0xF0833A }, scenery = "spikes", weather = "embers" },
	{ id = "cyber", name = "Cyber City", level = 32, boss = "zero_day", elite = "mech_walker", foes = { "patrol_drone", "street_ronin", "riot_bot", "netrunner" }, mats = { "circuit", "data_cell" }, evo = { "trophy_shard", "viral_spark" }, coins = 104,
		desc = "The lights are on because nobody can find the switch.", palette = { 0x120B28, 0x26164D, 0x3D2272, 0x2B2B45, 0xFF4FD8 }, scenery = "towers", weather = "rain" },
	{ id = "sky", name = "Sky Temple", level = 38, boss = "tempest", elite = "thunder_statue", foes = { "gale_harpy", "temple_monk", "storm_caller", "cloud_keeper" }, mats = { "cloud_thread", "storm_feather" }, evo = { "iron_badge", "primal_fang" }, coins = 124,
		desc = "Mind the edge. There is a lot of it.", palette = { 0x5AA7E8, 0x8CC8F2, 0xD8EEFA, 0xF5E3BC, 0xF7D94C }, scenery = "pillars", weather = "clouds" },
	{ id = "shadow", name = "Shadow Realm", level = 45, boss = "nobody", elite = "dread_knight", foes = { "nightmare", "void_acolyte", "mimic", "gloom_eye" }, mats = { "shade_silk", "night_pearl" }, evo = { "myth_ember", "viral_spark" }, coins = 146,
		desc = "Everything here is the back of something else.", palette = { 0x0B0714, 0x1A1030, 0x2E1A4D, 0x231733, 0xA878F0 }, scenery = "graves", weather = "fog" },
	{ id = "cosmic", name = "Cosmic Dimension", level = 52, boss = "the_end", elite = "planet_eater", foes = { "star_jelly", "comet_hound", "null_sentinel", "astral_choir" }, mats = { "star_grit", "cosmic_crystal" }, evo = { "quantum_chip", "trophy_shard" }, coins = 170,
		desc = "It looked like the last place. Then somebody found the stairs.", palette = { 0x07071C, 0x14143D, 0x2C2470, 0x1D1D45, 0xF28CB8 }, scenery = "crystals", weather = "stars" },
} :: { any }

for _, d in DeepLands.lands do
	table.insert(Dungeons.list, d)
end

Dungeons.byId = {} :: { [string]: any }
for i, d in Dungeons.list do
	d.i = i
	Dungeons.byId[d.id] = d
end
-- hidden dungeons: d.land is the land they belong to, d.nr the how manieth it is there, d.needs what
-- opens it. d.spot is its old place among the four of its land, which its look and finds come from.
-- A closed one is only in byId (raids and old saves use it); nobody can enter it.
Dungeons.hidden = {} :: { any }
for i, land in Dungeons.list do
	land.hidden = {}
	for spot, d in Hidden.list[land.id] do
		d.land, d.spot, d.i, d.level = land.id, spot, i, land.level + d.up
		d.mats, d.evo, d.coins = land.mats, land.evo, math.floor(land.coins * (1 + 0.05 * spot))
		d.seed = i * 10 + spot
		Dungeons.byId[d.id] = d
		if Hidden.open[d.id] then
			d.nr = #land.hidden + 1
			d.needs = d.nr == 1 and land.id or land.hidden[d.nr - 1].id
			table.insert(land.hidden, d)
			table.insert(Dungeons.hidden, d)
		else
			d.closed = true
		end
	end
end

-- The level of the enemies. From level 52 on the harder difficulties come closer together, so
-- nothing goes past TOP.
function Dungeons.levelOf(d: any, difficulty: any): number
	if difficulty.levels == 0 then
		return d.level
	end
	return d.level + math.floor(difficulty.levels * math.clamp((Dungeons.TOP - d.level) / 54, 0, 1) + 0.5)
end

-- The rooms of a run.
function Dungeons.rooms(d: any, difficulty: any): { string }
	return d.rooms or difficulty.rooms
end

-- What a hidden dungeon is best for, in words.
function Dungeons.bestFor(d: any): string?
	local pay, out = d.pay, {}
	if not pay then
		return nil
	end
	for _, w in { { "coins", "coins" }, { "xp", "XP" }, { "mats", "materials" }, { "essence", "essence" }, { "marks", "boss marks" } } do
		if (pay[w[1]] or 1) > 1 then
			table.insert(out, w[2] .. " x" .. pay[w[1]])
		end
	end
	if pay.brews then
		table.insert(out, "potions and food")
	end
	if pay.books then
		table.insert(out, "XP books")
	end
	if pay.slot then
		table.insert(out, "rarer " .. ({ Weapon = "weapons", Helmet = "helmets", Armor = "armor", Boots = "boots", Charm = "charms" })[pay.slot])
	elseif pay.shift then
		table.insert(out, "rarer gear")
	end
	return table.concat(out, ", ")
end

-- The rule in words, one line for each side it touches.
function Dungeons.ruleText(d: any, describe: (any) -> string): { string }
	local out = {}
	for _, who in { { "all", "Everyone" }, { "team", "Your heroes" }, { "foes", "Enemies" } } do
		if d.rule and d.rule[who[1]] then
			table.insert(out, who[2] .. ": " .. describe(Ability.parseHooks(d.rule[who[1]])))
		end
	end
	return out
end

-- Hooks a rule puts on a side: "team" or "foes". "" when there is none.
function Dungeons.rule(d: any, side: string): string
	local rule = d.rule
	if not rule then
		return ""
	elseif rule.all and rule[side] then
		return rule.all .. " & " .. rule[side]
	end
	return rule.all or rule[side] or ""
end
function Dungeons.ruleHooks(d: any, side: string): { any }
	local text = Dungeons.rule(d, side)
	return text ~= "" and Ability.parseHooks(text) or {}
end

-- Stars: three things to do on every difficulty of every dungeon. Saved as bits (1, 2, 4).
Dungeons.STAR_SECONDS = 40
Dungeons.STAR_GEMS = 3
function Dungeons.starGems(d: any): number
	return d.land and 1 or Dungeons.STAR_GEMS
end
Dungeons.stars = {
	{ bit = 1, name = "Clear it", text = "Beat the boss." },
	{ bit = 2, name = "No hero down", text = "Everyone still stands at the end of every fight." },
	{ bit = 4, name = "Boss in " .. Dungeons.STAR_SECONDS .. "s", text = "Win the boss fight within " .. Dungeons.STAR_SECONDS .. " seconds of fight time." },
}
function Dungeons.starCount(mask: number?): number
	local n = 0
	for _, s in Dungeons.stars do
		n += bit32.band(mask or 0, s.bit) ~= 0 and 1 or 0
	end
	return n
end

-- A harder fight, chosen by the player for the next room: tougher enemies, twice the loot, and
-- at least one rare blessing afterwards. tough: 1.6 is 60% more HP and 30% more damage.
-- Bots win about three of four (bosses two of three); normal fights 19 of 20.
Dungeons.DARE = { tough = 1.6, text = "+60% HP, +30% damage. 2x loot" }

-- Blessings offered between rooms. They last for the run.
-- tier: 1 common, 2 rare, 3 epic. The weight is how often a tier comes up.
Dungeons.boonTiers = { { name = "Common", weight = 60 }, { name = "Rare", weight = 30 }, { name = "Epic", weight = 12 } }
Dungeons.boons = {
	{ id = "fury", name = "Fury", icon = "sword", color = "red", hooks = "always: dmg 14" },
	{ id = "stoneskin", name = "Stoneskin", icon = "shield", color = "slate", hooks = "always: taken -12" },
	{ id = "quickstep", name = "Quickstep", icon = "boots", color = "sky", hooks = "always: spd 14" },
	{ id = "keen_eye", name = "Keen Eye", icon = "gem", color = "yellow", hooks = "always: crit 12, cdmg 20" },
	{ id = "deep_well", name = "Deep Well", icon = "battery", color = "blue", hooks = "always: regen 30" },
	{ id = "vitality", name = "Vitality", icon = "heart", color = "pink", hooks = "always: hp 16" },
	{ id = "vampirism", name = "Vampirism", icon = "fang", color = "crimson", hooks = "onhit 20% > self:heal 0.4" },
	{ id = "kindling", name = "Kindling", icon = "flame", color = "orange", hooks = "onhit 15% > enemy:burn 0.18/4" },
	{ id = "overture", name = "Overture", icon = "spark", color = "violet", hooks = "onstart > self:energy 45" },
	{ id = "bulwark", name = "Bulwark", icon = "plate", color = "silver", hooks = "onstart > self:shield 1.2" },
	{ id = "prospector", name = "Prospector", icon = "coin", color = "gold", hooks = "always: coins 35" },
	{ id = "scavenger", name = "Scavenger", icon = "box", color = "lime", hooks = "always: loot 20" },
	{ id = "giantbane", name = "Giantbane", icon = "axe", color = "amber", hooks = "vsboss: dmg 24" },
	{ id = "toxin", name = "Toxin", icon = "flask", color = "green", tier = 2, hooks = "onhit 18% > enemy:poison 0.2/5" },
	{ id = "frostbite", name = "Frostbite", icon = "shard", color = "sky", tier = 2, hooks = "onhit 14% > enemy:slow 30/4" },
	{ id = "finisher", name = "Finisher", icon = "skull", color = "crimson", tier = 2, hooks = "vslow: dmg 32" },
	{ id = "first_strike", name = "First Strike", icon = "bolt", color = "yellow", tier = 2, hooks = "early: dmg 28" },
	{ id = "second_half", name = "Second Half", icon = "hourglass", color = "amber", tier = 2, hooks = "late: dmg 36" },
	{ id = "iron_front", name = "Iron Front", icon = "helm", color = "silver", tier = 2, hooks = "shielded: dmg 22, crit 10" },
	{ id = "opportunist", name = "Opportunist", icon = "dagger", color = "violet", tier = 2, hooks = "vsdebuff: dmg 24" },
	{ id = "all_in", name = "All In", icon = "hammer", color = "red", tier = 3, hooks = "always: dmg 40, taken 18" },
	{ id = "shockwave", name = "Shockwave", icon = "orb", color = "blue", tier = 3, hooks = "oncrit 35% cd1 > splash:mag 0.5" },
	{ id = "momentum", name = "Momentum", icon = "trophy", color = "gold", tier = 3, hooks = "onkill > self:energy 25,heal 0.8" },
	{ id = "encore", name = "Encore", icon = "bell", color = "pink", tier = 3, hooks = "onult > self:energy 25,spdup 20/5" },
	{ id = "last_stand", name = "Last Stand", icon = "banner", color = "orange", tier = 3, hooks = "perdead: dmg 25, taken -10" },
	{ id = "mercy", name = "Mercy", icon = "potion", color = "mint", heal = 0.45, text = "Heals everyone for 45% HP now. Fallen heroes get back up." },
} :: { any }
for _, b in Dungeons.boons do
	b.tier = b.tier or 1
end

-- How many of 100 hard fights a team wins with this blessing: { boss fights, other rooms }.
-- Without any it is 42 and 53. Measured with 260 different teams and fights; measure again
-- after changing a blessing.
local PLAIN = { 42, 53 }
local WINS: { [string]: { number } } = {
	last_stand = { 73, 90 }, encore = { 73, 63 }, stoneskin = { 56, 73 }, deep_well = { 53, 67 }, vitality = { 51, 70 }, overture = { 43, 75 },
	frostbite = { 51, 65 }, second_half = { 56, 57 }, quickstep = { 46, 67 }, fury = { 51, 61 }, vampirism = { 49, 61 }, opportunist = { 49, 60 },
	bulwark = { 42, 66 }, keen_eye = { 45, 61 }, finisher = { 46, 58 }, first_strike = { 40, 63 }, toxin = { 41, 62 }, iron_front = { 46, 56 },
	giantbane = { 48, 53 }, shockwave = { 40, 60 }, kindling = { 40, 60 }, momentum = { 42, 57 }, all_in = { 36, 55 },
}

--[[ The blessing to take when the player lets the game choose. ids: what is offered.
	health: how healthy the team is, 0 to 1, fallen heroes count as 0.
	ahead: the kinds of the rooms still to come. ]]
function Dungeons.bestBoon(ids: { string }, health: number, ahead: { string }): string
	local best, most = ids[1], -math.huge
	for _, id in ids do
		local worth = 0
		local wins = WINS[id]
		if id == "mercy" then
			worth = (1 - health) * 70
		elseif not wins then
			-- coins and loot: only when the team does not need the help
			worth = health > 0.9 and (id == "scavenger" and 41 or 40) or 1
		else
			for _, kind in ahead do
				local i = kind == "boss" and 1 or 2
				worth += kind == "treasure" and 0 or (wins[i] - PLAIN[i]) / #ahead
			end
		end
		if worth > most then
			best, most = id, worth
		end
	end
	return best
end

function Dungeons.get(id: string): any
	return Dungeons.byId[id]
end

-- cleared: { [dungeonId]: highest cleared difficulty index }
function Dungeons.isUnlocked(cleared: { [string]: number }, id: string, difficulty: string): boolean
	local d = Dungeons.byId[id]
	local diff = Dungeons.difficulties[difficulty]
	if not d or not diff or d.closed then
		return false
	end
	if d.land then
		if (cleared[d.needs] or 0) < 1 then
			return false
		end
	elseif d.i > 1 and (cleared[Dungeons.list[d.i - 1].id] or 0) < 1 then
		return false
	end
	return (cleared[id] or 0) >= diff.i - 1
end

return Dungeons
