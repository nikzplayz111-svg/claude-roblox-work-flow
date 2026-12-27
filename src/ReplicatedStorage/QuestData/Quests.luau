--!strict
--[[
	Quests and achievements both count "stat" events raised by the server:
		kills, bosses, runs, clears, cases, discover, levels, crafts, upgrades, evolves, coins,
		rarity:<Rarity>, clear:<dungeon>, variation, fullset, stars, masterworks, duels, duelwins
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
} :: { any }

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
	{ id = "j9", name = "Becoming", desc = "Evolve a character", stat = "evolves", goal = 1, reward = { gems = 30, tome_large = 2 }, go = "Characters" },
	{ id = "j10", name = "Night Shift", desc = "Clear the Haunted Crypt", stat = "clear:crypt", goal = 1, reward = { gems = 30, rift_key = 1 }, go = "Dungeons" },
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
	tiers("a_craft", "Artisan", "Craft %d things", "crafts", { 10, 60, 300 }, { 8, 25, 80 }),
	tiers("a_master", "Master Smith", "Forge %d Masterworks", "masterworks", { 1, 10, 50 }, { 15, 40, 120 }),
	tiers("a_duel", "Duelist", "Win %d duels", "duelwins", { 3, 25, 150 }, { 10, 40, 120 }),
	tiers("a_evo", "Shapeshifter", "Evolve %d times", "evolves", { 3, 15, 60 }, { 15, 40, 120 }),
	tiers("a_week", "Team Player", "Hit the boss of the week %d times", "weekhits", { 3, 30, 150 }, { 10, 40, 120 }),
	tiers("a_pres", "Back to the Start", "Prestige %d times", "prestiges", { 1, 5, 25 }, { 30, 100, 300 }),
	tiers("a_var", "Finishing Touch", "Find %d rare variations", "variation", { 3, 25, 120 }, { 10, 40, 120 }),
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

-- Login streak, repeats after day 7.
Quests.login = {
	{ coins = 100 }, { tome_small = 3 }, { gems = 10 }, { coins = 250, tokens = 3 }, { tome_large = 1 }, { gems = 15 }, { gems = 30, rift_key = 1, coins = 400 },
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
