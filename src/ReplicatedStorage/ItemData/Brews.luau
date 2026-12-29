--!strict
--[[
	Potions and meals. Both are used up by one dungeon run: one potion and one meal at a time.
		potion  24 kinds in 5 strengths, and every pair of kinds mixed in one bottle
		meal    4 dishes from each place
	Materials turns these lists into things you can own, Recipes into things you can make.
]]
local Brews = {}

Brews.STRENGTHS = { "", "Strong ", "Great ", "Grand ", "Perfect " }

-- { key, name, colour, place it comes from, effect, values per strength, second values }
-- {1} and {2} in the effect are filled in from the values.
Brews.kinds = {} :: { any }
Brews.byKey = {} :: { [string]: any }
for i, k in {
	{ "might", "Might", "red", 1, "always: dmg {1}", { 12, 16, 20, 25, 32 } },
	{ "health", "Health", "pink", 1, "always: hp {1}", { 12, 17, 22, 28, 36 } },
	{ "speed", "Speed", "sky", 1, "always: spd {1}", { 10, 14, 18, 23, 30 } },
	{ "stone", "Stone", "slate", 2, "always: taken -{1}", { 12, 15, 18, 22, 27 } },
	{ "shield", "Shield", "silver", 2, "onstart > self:shield {1}", { 0.6, 0.8, 1.1, 1.4, 1.8 } },
	{ "thorn", "Thorn", "olive", 2, "onstart > self:thorns {1}/60", { 12, 16, 20, 26, 34 } },
	{ "luck", "Luck", "lime", 3, "always: loot {1}", { 25, 35, 45, 60, 80 } },
	{ "blood", "Blood", "magenta", 3, "onhit {1}% > self:heal 0.4", { 10, 13, 16, 20, 25 } },
	{ "courage", "Courage", "amber", 3, "lowhp: dmg {1}, taken -{2}", { 20, 27, 35, 44, 56 }, { 10, 13, 17, 21, 26 } },
	{ "eye", "Sharp Eye", "teal", 4, "always: crit {1}", { 7, 10, 13, 17, 22 } },
	{ "heavy", "Heavy Hit", "brown", 4, "always: cdmg {1}", { 18, 25, 33, 42, 55 } },
	{ "strength", "Strength", "tan", 4, "always: atk {1}", { 14, 19, 24, 30, 38 } },
	{ "frost", "Frost", "cyan", 5, "onhit {1}% > enemy:slow 30/3", { 12, 16, 20, 25, 32 } },
	{ "mind", "Mind", "blue", 5, "always: sp {1}", { 14, 19, 24, 30, 38 } },
	{ "healing", "Healing", "mint", 5, "always: heal {1}", { 20, 27, 35, 44, 56 } },
	{ "fire", "Fire", "orange", 6, "onhit {1}% > enemy:burn 0.15/4", { 14, 19, 24, 30, 38 } },
	{ "rush", "Rush", "gold", 6, "early: dmg {1}, spd {2}", { 16, 22, 28, 35, 45 }, { 10, 13, 16, 20, 25 } },
	{ "steel", "Steel", "navy", 7, "always: def {1}", { 18, 25, 32, 40, 52 } },
	{ "energy", "Energy", "violet", 7, "onstart > self:energy {1}", { 15, 20, 26, 33, 42 } },
	{ "storm", "Storm", "yellow", 8, "every 6 > rand:mag {1},dmg {1}", { 0.3, 0.4, 0.5, 0.65, 0.85 } },
	{ "dodge", "Dodge", "white", 8, "always: eva {1}", { 4, 6, 8, 10, 13 } },
	{ "ward", "Ward", "purple", 9, "always: res {1}", { 18, 25, 32, 40, 52 } },
	{ "giant", "Slayer", "black", 9, "vsboss: dmg {1}", { 16, 22, 28, 35, 45 } },
	{ "regrowth", "Regrowth", "green", 10, "every 5 > self:heal {1}", { 0.3, 0.4, 0.5, 0.65, 0.85 } },
} :: { { any } } do
	local kind = { key = k[1], name = k[2], color = k[3], place = k[4], effect = k[5], a = k[6], b = k[7], i = i }
	Brews.kinds[i] = kind
	Brews.byKey[kind.key] = kind
end

local function text(v: number): string
	return (string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", ""))
end

-- What a kind does at a strength from 1 to 5, in the ability language.
function Brews.effect(kind: any, strength: number): string
	return (kind.effect:gsub("{1}", text(kind.a[strength])):gsub("{2}", kind.b and text(kind.b[strength]) or ""))
end

-- potion_might, potion_might_3, potion_might_stone_3
function Brews.id(a: string, b: string?, strength: number): string
	return "potion_" .. a .. (b and "_" .. b or "") .. (strength > 1 and "_" .. strength or "")
end

-- What the food is called in each place.
Brews.foods = { "Mushroom", "Royal", "Pumpkin", "Cactus", "Snowberry", "Chili", "Instant", "Honey", "Blackberry", "Star Fruit",
	"Seaweed", "Tin Can", "Alphabet", "Popcorn", "Caramel", "Fern", "Coconut", "Giant Pea", "Leftover", "Dragon Pepper", "Olive", "Mystery" }
-- { key, name, icon, colour, effect, value in the first place, more per place }
Brews.dishes = {
	{ key = "soup", name = "Soup", icon = "bowl", color = "orange", effect = "always: hp {1}", from = 6, more = 1.5 },
	{ key = "roast", name = "Roast", icon = "meat", color = "gold", effect = "always: coins {1}", from = 14, more = 4 },
	{ key = "pie", name = "Pie", icon = "pie", color = "sky", effect = "always: xp {1}", from = 14, more = 4 },
	{ key = "tea", name = "Tea", icon = "cup", color = "mint", effect = "always: heal {1}", from = 10, more = 3 },
} :: { any }
function Brews.dish(d: any, place: number): string
	place = math.min(place, 10) + 0.4 * math.max(place - 10, 0) -- past the tenth place they grow slower
	return (d.effect:gsub("{1}", tostring(math.floor(d.from + d.more * (place - 1)))))
end

return Brews
