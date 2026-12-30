--!strict
--[[
	Quests and achievements both count "stat" events raised by the server:
		kills, bosses, runs, clears, cases, discover, levels, crafts, upgrades, evolves, coins,
		rarity:<Rarity>, clear:<dungeon>, variation, fullset, stars, masterworks, duels, duelwins,
		smithlevel, chstars (dungeon stars), dares (harder fights won), floors, weekhits,
		hidden (different hidden dungeons cleared), hiddenruns (all clears of hidden dungeons),
		toplevel (the highest level any hero ever had)
	Reward keys: coins, gems, tokens, essence, or any Materials id.
]]
local Quests = {}

-- Three dailies are drawn from this list each UTC day.
Quests.daily = {
	{ id = "d_kills", name = "Pest Control", desc = "Defeat 40 enemies", stat = "kills", goal = 40, reward = { coins = 220 } },
	{ id = "d_boss", name = "Big Game", desc = "Defeat 2 bosses", stat = "bosses", goal = 2, reward = { gems = 8, coins = 80 } },
	{ id = "d_clears", name = "Regular Customer", desc = "Clear 3 dungeon runs", stat = "clears", goal = 3, reward = { coins = 180, tokens = 3 } },
	{ id = "d_cases", name = "Unboxing", desc = "Open 5 cases", stat = "cases", goal = 5, reward = { gems = 6, essence = 10 } },
	{ id = "d_craft", name = "Handmade", desc = "Craft 2 things", stat = "crafts", goal = 2, reward = { coins = 150, boss_sigil = 1 } },
	{ id = "d_upgrade", name = "Sharpen Up", desc = "Upgrade equipment 4 times", stat = "upgrades", goal = 4, reward = { coins = 160, tokens = 2 } },
	{ id = "d_levels", name = "Study Group", desc = "Gain 8 character levels", stat = "levels", goal = 8, reward = { tome_large = 1, coins = 80 } },
	{ id = "d_dare", name = "Ask for Trouble", desc = "Win 2 harder fights", stat = "dares", goal = 2, reward = { gems = 8, coins = 100 } },
	{ id = "d_hidden", name = "Take a Detour", desc = "Clear a hidden dungeon", stat = "hiddenruns", goal = 1, reward = { gems = 6, essence = 12 } },
} :: { any }
-- For claiming all three of a day.
Quests.dailyAll = { id = "d_all", name = "All Three", desc = "Claim all of today's quests", goal = 3, reward = { gems = 10, coins = 200, tokens = 3 } } :: any

-- A guided line that teaches the loop, claimed in order.
Quests.journey = {
	{ id = "j1", name = "First Faces", desc = "Open your 3 free cases", stat = "cases", goal = 3, reward = { coins = 100 }, go = "Cases" },
	{ id = "j2", name = "Into the Woods", desc = "Finish a dungeon run", stat = "runs", goal = 1, reward = { coins = 120, tome_small = 3 }, go = "Dungeons" },
	{ id = "j3", name = "Old Growth", desc = "Clear the Forgotten Forest", stat = "clear:forest", goal = 1, reward = { gems = 15, coins = 200 }, go = "Dungeons" },
	{ id = "j4", name = "Dressed for It", desc = "Equip an item", stat = "equips", goal = 1, reward = { coins = 120, mossbark = 10 }, go = "Characters" },
	{ id = "j5", name = "Made It Myself", desc = "Craft anything", stat = "crafts", goal = 1, reward = { gems = 10, essence = 15 }, go = "Craft" },
	{ id = "j6", name = "Practice", desc = "Upgrade a skill", stat = "skillups", goal = 1, reward = { coins = 250, essence = 10 }, go = "Characters" },
	{ id = "j7", name = "Full House", desc = "Discover 15 characters", stat = "discover", goal = 15, reward = { gems = 20, coins = 200 }, go = "Cases" },
	{ id = "j8", name = "Regicide", desc = "Clear the Ancient Castle", stat = "clear:castle", goal = 1, reward = { gems = 20, tokens = 6 }, go = "Dungeons" },
	{ id = "j27", name = "Off the Path", desc = "Clear a hidden dungeon", stat = "hidden", goal = 1, reward = { gems = 15, essence = 20 }, go = "Dungeons" },
	{ id = "j9", name = "Becoming", desc = "Evolve a character", stat = "evolves", goal = 1, reward = { gems = 30, tome_large = 2 }, go = "Characters" },
	{ id = "j10", name = "Night Shift", desc = "Clear the Haunted Crypt", stat = "clear:crypt", goal = 1, reward = { gems = 30, rift_key = 1 }, go = "Dungeons" },
	{ id = "j11", name = "Not Hard Enough", desc = "Win a harder fight in a dungeon", stat = "dares", goal = 1, reward = { gems = 15, coins = 300 }, go = "Dungeons" },
	{ id = "j12", name = "Sandals On", desc = "Clear the Desert Ruins", stat = "clear:desert", goal = 1, reward = { gems = 30, tokens = 6 }, go = "Dungeons" },
	{ id = "j13", name = "Going Down", desc = "Beat 10 floors in the Infinity Dungeon", stat = "floors", goal = 10, reward = { gems = 20, tome_large = 2 }, go = "Infinity" },
	{ id = "j14", name = "Many Hands", desc = "Hit the boss of the week", stat = "weekhits", goal = 1, reward = { gems = 15, coins = 400 }, go = "WeekBoss" },
	{ id = "j15", name = "Gold Stars", desc = "Earn 12 dungeon stars", stat = "chstars", goal = 12, reward = { gems = 25, essence = 40 }, go = "Dungeons" },
	{ id = "j16", name = "Sharp Edges", desc = "Upgrade equipment 20 times", stat = "upgrades", goal = 20, reward = { gems = 20, tokens = 8 }, go = "Bag" },
	{ id = "j17", name = "Bring a Coat", desc = "Clear the Frozen Kingdom", stat = "clear:frozen", goal = 1, reward = { gems = 40, tome_large = 3 }, go = "Dungeons" },
	{ id = "j28", name = "No Map Needed", desc = "Clear 4 different hidden dungeons", stat = "hidden", goal = 4, reward = { gems = 35, tome_large = 3 }, go = "Dungeons" },
	{ id = "j18", name = "Gloves Off", desc = "Win 3 duels", stat = "duelwins", goal = 3, reward = { gems = 20, coins = 500 }, go = "Arena" },
	{ id = "j19", name = "Bring Water", desc = "Clear the Lava Caverns", stat = "clear:lava", goal = 1, reward = { gems = 45, rift_key = 1 }, go = "Dungeons" },
	{ id = "j20", name = "Know Everyone", desc = "Discover 80 characters", stat = "discover", goal = 80, reward = { gems = 50, coins = 800 }, go = "Cases" },
	{ id = "j21", name = "City Lights", desc = "Clear Cyber City", stat = "clear:cyber", goal = 1, reward = { gems = 50, tome_grand = 1 }, go = "Dungeons" },
	{ id = "j22", name = "Head for Heights", desc = "Clear the Sky Temple", stat = "clear:sky", goal = 1, reward = { gems = 55, essence = 80 }, go = "Dungeons" },
	{ id = "j23", name = "Star Shelf", desc = "Earn 40 dungeon stars", stat = "chstars", goal = 40, reward = { gems = 70, rift_key = 2 }, go = "Dungeons" },
	{ id = "j24", name = "Leave a Light On", desc = "Clear the Shadow Realm", stat = "clear:shadow", goal = 1, reward = { gems = 60, tome_grand = 2 }, go = "Dungeons" },
	{ id = "j25", name = "The Last Place?", desc = "Clear the Cosmic Dimension", stat = "clear:cosmic", goal = 1, reward = { gems = 100, tome_grand = 3 }, go = "Dungeons" },
	{ id = "j26", name = "Start Over, Stronger", desc = "Prestige a character", stat = "prestiges", goal = 1, reward = { gems = 80, rift_key = 3 }, go = "Characters" },
	{ id = "j29", name = "Hold Your Breath", desc = "Clear the Sunken City", stat = "clear:sunken", goal = 1, reward = { gems = 100, tome_life = 1 }, go = "Dungeons" },
	{ id = "j30", name = "Getting Serious", desc = "Reach level 60 with a hero", stat = "toplevel", goal = 60, reward = { gems = 100, tome_life = 2 }, go = "Dungeons" },
	{ id = "j31", name = "Right on Time", desc = "Clear Clockwork Town", stat = "clear:clockwork", goal = 1, reward = { gems = 110, tome_life = 2 }, go = "Dungeons" },
	{ id = "j32", name = "Playtime Is Over", desc = "Clear the Lost Toy Box", stat = "clear:toybox", goal = 1, reward = { gems = 120, tome_life = 3 }, go = "Dungeons" },
	{ id = "j33", name = "Front Row Seat", desc = "Clear the Night Circus", stat = "clear:circus", goal = 1, reward = { gems = 130, rift_key = 4 }, go = "Dungeons" },
	{ id = "j34", name = "Brush Twice", desc = "Clear Sugar Mountain", stat = "clear:sweets", goal = 1, reward = { gems = 140, tome_life = 4 }, go = "Dungeons" },
	{ id = "j35", name = "Three Quarters", desc = "Reach level 75 with a hero", stat = "toplevel", goal = 75, reward = { gems = 250, tome_master = 1 }, go = "Dungeons" },
	{ id = "j36", name = "Big Footprints", desc = "Clear Dinosaur Valley", stat = "clear:dino", goal = 1, reward = { gems = 150, rift_key = 5 }, go = "Dungeons" },
	{ id = "j37", name = "Take the Ship", desc = "Clear the Pirate Sea", stat = "clear:pirates", goal = 1, reward = { gems = 160, tome_master = 1 }, go = "Dungeons" },
	{ id = "j38", name = "Do Not Wake the Cat", desc = "Clear the Giant's Garden", stat = "clear:giant", goal = 1, reward = { gems = 170, tome_master = 1 }, go = "Dungeons" },
	{ id = "j39", name = "Take Out the Trash", desc = "Clear the Scrap Planet", stat = "clear:scrap", goal = 1, reward = { gems = 180, rift_key = 6 }, go = "Dungeons" },
	{ id = "j40", name = "Older Than Stone", desc = "Clear the Dragon Peaks", stat = "clear:peaks", goal = 1, reward = { gems = 190, tome_master = 2 }, go = "Dungeons" },
	{ id = "j41", name = "No More Prayers", desc = "Clear the Hall of the Old Gods", stat = "clear:oldgods", goal = 1, reward = { gems = 200, tome_master = 2 }, go = "Dungeons" },
	{ id = "j42", name = "Rock Bottom", desc = "Clear the Bottom of the Dungeon", stat = "clear:bottom", goal = 1, reward = { gems = 400, tome_master = 4 }, go = "Dungeons" },
	{ id = "j43", name = "Meet the Builder", desc = "Clear the Last Room", stat = "clear:last_room", goal = 1, reward = { gems = 600, rift_key = 15 }, go = "Dungeons" },
	{ id = "j44", name = "Nothing Above You", desc = "Reach level 100 with a hero", stat = "toplevel", goal = 100, reward = { gems = 1000, tome_master = 8 }, go = "Dungeons" },
} :: { any }

local function tiers(id: string, name: string, desc: string, stat: string, goals: { number }, gems: { number }): { any }
	local out = {}
	for i, goal in goals do
		table.insert(out, { id = id .. i, name = name .. " " .. ({ "I", "II", "III", "IV", "V", "VI", "VII" })[i], desc = desc:format(goal), stat = stat, goal = goal, reward = { gems = gems[i], coins = 100 * i * i } })
	end
	return out
end

Quests.achievements = {} :: { any }
for _, group in {
	tiers("a_kill", "Slayer", "Defeat %d enemies", "kills", { 100, 1000, 10000 }, { 10, 30, 100 }),
	tiers("a_boss", "Boss Breaker", "Defeat %d bosses", "bosses", { 10, 75, 400 }, { 10, 35, 110 }),
	tiers("a_case", "Case Closed", "Open %d cases", "cases", { 25, 200, 1500 }, { 10, 40, 120 }),
	tiers("a_disc", "Collector", "Discover %d characters", "discover", { 30, 120, 350, 1000, 3000, 10000, 25000 }, { 15, 50, 200, 400, 1000, 2500, 6000 }),
	tiers("a_star", "Star Hunter", "Earn %d dungeon stars", "chstars", { 10, 30, 60, 120, 240, 400, 600 }, { 15, 40, 90, 200, 350, 600, 1200 }),
	tiers("a_dare", "Troublemaker", "Win %d harder fights", "dares", { 5, 50, 250 }, { 10, 40, 120 }),
	tiers("a_hidden", "Explorer", "Clear %d different hidden dungeons", "hidden", { 3, 8, 14, 20, 24, 28 }, { 15, 40, 100, 200, 300, 500 }),
	tiers("a_level", "Going Up", "Reach level %d with a hero", "toplevel", { 20, 40, 60, 70, 80, 90, 100 }, { 10, 30, 80, 120, 180, 250, 500 }),
	tiers("a_craft", "Artisan", "Craft %d things", "crafts", { 10, 60, 300 }, { 8, 25, 80 }),
	tiers("a_recipe", "By the Book", "Make %d different recipes", "recipes", { 10, 50, 250, 1000 }, { 10, 40, 120, 400 }),
	tiers("a_master", "Master Smith", "Forge %d Masterworks", "masterworks", { 1, 10, 50 }, { 15, 40, 120 }),
	tiers("a_smith", "Hammer and Tongs", "Reach smith level %d", "smithlevel", { 5, 10, 20 }, { 15, 40, 150 }),
	tiers("a_duel", "Duelist", "Win %d duels", "duelwins", { 3, 25, 150 }, { 10, 40, 120 }),
	tiers("a_evo", "Shapeshifter", "Evolve %d times", "evolves", { 3, 15, 60 }, { 15, 40, 120 }),
	tiers("a_week", "Team Player", "Hit the boss of the week %d times", "weekhits", { 3, 30, 150 }, { 10, 40, 120 }),
	tiers("a_pres", "Back to the Start", "Prestige %d times", "prestiges", { 1, 5, 25 }, { 30, 100, 300 }),
	tiers("a_var", "Finishing Touch", "Find %d heroes with a mutation", "variation", { 3, 25, 120 }, { 10, 40, 120 }),
	tiers("a_set", "Best Dressed", "Fill all 4 item slots on a hero %d times", "fullset", { 1, 5, 20 }, { 10, 25, 60 }),
} do
	for _, a in group do
		table.insert(Quests.achievements, a)
	end
end
for _, r in { { "Legendary", 20 }, { "Mythic", 40 }, { "Divine", 60 }, { "Celestial", 90 }, { "Transcendent", 140 }, { "Secret", 250 } } do
	table.insert(Quests.achievements, { id = "a_r_" .. r[1], name = r[1] .. " Company", desc = "Find a " .. r[1] .. " character", stat = "rarity:" .. r[1], goal = 1, reward = { gems = r[2] } })
end

-- Collection book milestones: how many different characters were found, and full categories.
-- Ids stay as they are: saves remember them.
Quests.bookMilestones = {
	{ id = "b5", count = 25, reward = { gems = 15 } }, { id = "b10", count = 50, reward = { gems = 25, tome_large = 2 } }, { id = "b20", count = 100, reward = { gems = 40, rift_key = 1 } },
	{ id = "b35", count = 170, reward = { gems = 70, tome_grand = 2 } }, { id = "b50", count = 250, reward = { gems = 120, tome_grand = 4 } }, { id = "b75", count = 360, reward = { gems = 220 } }, { id = "b100", count = 480, reward = { gems = 500 } },
	{ id = "c1000", count = 1000, reward = { gems = 700, tome_grand = 6 } }, { id = "c2500", count = 2500, reward = { gems = 1200, rift_key = 5 } },
	{ id = "c5000", count = 5000, reward = { gems = 2500, rift_key = 10 } }, { id = "c10000", count = 10000, reward = { gems = 6000, rift_key = 25 } },
	{ id = "c18000", count = 18000, reward = { gems = 9000, rift_key = 40 } }, { id = "c25000", count = 25000, reward = { gems = 15000, rift_key = 60 } },
} :: { any }
-- Finishing a job or category pays by how many people are in it: this much for 40 or more.
Quests.categoryReward = { gems = 25, essence = 40 }
function Quests.categoryPay(people: number): { [string]: number }
	local k = math.min(people / 40, 1)
	return { gems = math.max(math.floor(Quests.categoryReward.gems * k + 0.5), 2), essence = math.max(math.floor(Quests.categoryReward.essence * k + 0.5), 4) }
end

-- Daily gifts, repeat after day 7. A missed day only waits; it never starts over.
Quests.login = {
	{ coins = 200 }, { tome_small = 3 }, { gems = 10 }, { coins = 250, tokens = 3 }, { tome_large = 1 }, { gems = 15 }, { gems = 30, rift_key = 1, coins = 400 },
} :: { any }

-- Limited-time events: active between two unix times. The server multiplies the listed
-- values and the client shows the banner. Empty until you schedule one.
Quests.events = {
	-- { id = "harvest", name = "Harvest Rush", from = 1790000000, to = 1790600000, coins = 1.5, xp = 1.5, loot = 10 },
} :: { any }

function Quests.activeEvent(now: number): any
	for _, e in Quests.events do
		if now >= e.from and now < e.to then
			return e
		end
	end
	return nil
end

return Quests
