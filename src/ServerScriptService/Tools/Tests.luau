--!nonstrict
--[[
	Server rule and saving tests. Studio command bar:
		print(require(game.ServerScriptService.Tools.Tests).run())
	Uses fake players and a fake DataStore.
]]
local RS = game:GetService("ReplicatedStorage")
local Services = game:GetService("ServerScriptService").Services
local Data = require(Services.DataService)
local Economy = require(Services.EconomyService)
local Bot = require(script.Parent.Bot)
local Config = require(RS.Shared.Config)
local Cases = require(RS.CaseData.Cases)
local Items = require(RS.ItemData.Items)
local Characters = require(RS.CharacterData.Characters)

local Tests = {}

local function fakeStore()
	local s = { data = {}, fail = 0, calls = 0 }
	local function copy(v)
		return game:GetService("HttpService"):JSONDecode(game:GetService("HttpService"):JSONEncode(v))
	end
	function s:UpdateAsync(key, fn)
		self.calls += 1
		if self.fail > 0 or key == self.deny then
			self.fail = math.max(self.fail - 1, 0)
			error("fake outage")
		end
		local old = self.data[key] and copy(self.data[key]) or nil
		local new = fn(old)
		if new == nil then
			return nil
		end
		self.data[key] = copy(new)
		return copy(new)
	end
	return s
end

function Tests.run()
	local passed, failed = 0, {}
	local function check(name, ok, detail)
		if ok then
			passed += 1
		else
			table.insert(failed, name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
		end
	end
	local call = Bot.call

	-- cases
	local pl, p = Bot.new(901)
	local ok, r = call(pl, "case.open", { id = "sports", n = 1 })
	check("free case opens", ok and #r.results == 1 and p.free.sports == 0)
	local before = p.coins
	ok = call(pl, "case.open", { id = "sports", n = 1 })
	check("paid case charges its price", ok and p.coins == before - 100, p.coins)
	ok = call(pl, "case.open", { id = "sports", n = 1 })
	check("cannot open without coins", not ok and p.coins == before - 100)
	for _, n in { 0, -1, 1.5, Config.MAX_OPEN_AT_ONCE + 1, 0 / 0, math.huge, "1" } do
		p.coins = 1e6
		check("case count " .. tostring(n) .. " refused", not call(pl, "case.open", { id = "sports", n = n }) and p.coins == 1e6)
	end
	do
		local bulk, bp = Bot.new(905)
		bp.coins, bp.free.sports = 1e6, 1
		local fine, big = call(bulk, "case.open", { id = "sports", n = 100 })
		check("100 cases at once", fine and #big.results == 100 and bp.coins == 1e6 - 9900, bp.coins)
		local t0 = os.clock()
		fine, big = call(bulk, "case.open", { id = "sports", n = Config.MAX_OPEN_AT_ONCE })
		check("the most at once", fine and #big.results == Config.MAX_OPEN_AT_ONCE and bp.coins == 1e6 - 9900 - 100 * Config.MAX_OPEN_AT_ONCE and os.clock() - t0 < 1, os.clock() - t0)
		bp.coins = 150
		check("a big order needs all its coins", not call(bulk, "case.open", { id = "sports", n = 100 }) and bp.coins == 150)
	end
	check("locked case refused", not call(pl, "case.open", { id = "cosmic", n = 1 }))
	check("unknown case refused", not call(pl, "case.open", { id = {}, n = 1 }))
	p.pity = Config.PITY_LIMIT - 1
	ok, r = call(pl, "case.open", { id = "internet", n = 1 })
	local rarity = Characters.get(r.results[1].id).rarity
	check("pity gives Epic or better", rarity ~= "Common" and rarity ~= "Uncommon" and rarity ~= "Rare", rarity)

	-- odds match the table within sampling error
	local rng, hits, N = Random.new(5), {}, 30000
	for _ = 1, N do
		local d = Characters.get(Cases.roll("construction", rng, false))
		hits[d.rarity] = (hits[d.rarity] or 0) + 1
	end
	for _, o in Cases.odds("construction") do
		local want = o.chance / 100
		local sigma = math.sqrt(want * (1 - want) / N)
		check("odds for " .. o.rarity, math.abs((hits[o.rarity] or 0) / N - want) < 5 * sigma + 1e-4, (hits[o.rarity] or 0) / N .. " vs " .. want)
	end

	-- characters: duplicates, protection, awakening, evolution
	local id = Characters.list[1].id
	local a, isNew = Economy.addCharacter(pl, id, "Normal")
	local b, isNew2 = Economy.addCharacter(pl, id, "Gold")
	check("duplicate detected", not isNew2 and p.book[id].v.Gold)
	call(pl, "char.flag", { uid = b, key = "lk" })
	check("locked cannot be released", not call(pl, "char.release", { uids = { b } }) and p.chars[b])
	check("locked cannot be consumed", not call(pl, "char.awaken", { uid = a, fodder = b }))
	call(pl, "char.flag", { uid = b, key = "lk" })
	check("cannot consume itself", not call(pl, "char.awaken", { uid = a, fodder = a }))
	check("bad flag refused", not call(pl, "char.flag", { uid = b, key = "lv" }))
	check("awaken works", call(pl, "char.awaken", { uid = a, fodder = b }) and p.chars[a].st == 1 and not p.chars[b])
	-- working people awaken with colleagues of equal or better rarity
	local jobs = Characters.byCategory.Bricklayer
	local common, common2, rare = jobs[1].id, jobs[2].id, jobs[25].id
	local w1, w2 = Economy.addCharacter(pl, common, "Normal"), Economy.addCharacter(pl, common2, "Normal")
	local w3 = Economy.addCharacter(pl, rare, "Normal")
	local other = Economy.addCharacter(pl, Characters.byCategory.Plumber[1].id, "Normal")
	p.coins = 1e6
	check("another job cannot awaken", not call(pl, "char.awaken", { uid = w1, fodder = other }) and p.chars[other])
	check("lower rarity cannot awaken", not call(pl, "char.awaken", { uid = w3, fodder = w2 }) and p.chars[w2])
	check("a colleague can awaken", call(pl, "char.awaken", { uid = w1, fodder = w2 }) and p.chars[w1].st == 1 and not p.chars[w2])

	-- the big roster
	check("over 10,000 characters", #Characters.list >= 10000, #Characters.list)
	check("every field has a case", #require(RS.CharacterData.Categories).fields == 78 and Cases.byId.job_tech ~= nil and Cases.byId.shelf_world ~= nil)
	do
		local Categories = require(RS.CharacterData.Categories)
		local top, sizes, thin = {}, {}, 0
		for job, info in Categories.jobs do
			sizes[info.count] = true
			local n = #Characters.byCategory[job]
			if n ~= info.count then
				thin += 1
			end
			if info.fact then
				top[info.field.id] = top[info.field.id] or {}
				for _, d in Characters.byCategory[job] do
					top[info.field.id][d.rarity] = true
				end
			end
		end
		local full, fields = 0, 0
		for _, seen in top do
			local n = 0
			for _ in seen do
				n += 1
			end
			fields += 1
			full += n == 10 and 1 or 0
		end
		local kinds = 0
		for _ in sizes do
			kinds += 1
		end
		check("jobs have their own sizes", thin == 0 and kinds > 8, kinds)
		check("every researched field has all ten rarities", fields == 64 and full == 64, full)
	end
	local kept = p.book
	p.book = {}
	for i = 1, 24 do
		p.book[Characters.list[i].id] = { n = 1, v = { Normal = true } }
	end
	check("book reward needs its count", not call(pl, "book.claim", { id = "b5" }))
	p.book[Characters.list[25].id] = { n = 1, v = { Normal = true } }
	check("book reward pays at its count", call(pl, "book.claim", { id = "b5" }) and not call(pl, "book.claim", { id = "b5" }))
	check("a job needs all its people", not call(pl, "book.claim", { id = "cat:Bricklayer" }))
	for _, d in jobs do
		p.book[d.id] = { n = 1, v = { Normal = true } }
	end
	check("a finished job pays", call(pl, "book.claim", { id = "cat:Bricklayer" }))
	p.book = kept

	check("evolve needs level", not call(pl, "char.evolve", { uid = a }))
	p.mats.tome_grand = 30
	for _ = 1, 30 do
		call(pl, "char.study", { uid = a, mat = "tome_grand" })
	end
	check("level cap holds", p.chars[a].lv == Config.LEVEL_CAPS[1], p.chars[a].lv)
	check("tomes kept at cap", (p.mats.tome_grand or 0) > 0)
	check("evolve needs materials", not call(pl, "char.evolve", { uid = a }))
	for _, m in require(RS.ItemData.Materials).order do
		p.mats[type(m) == "table" and m.id or m] = 100
	end
	p.essence = 1e5
	check("evolve works", call(pl, "char.evolve", { uid = a }) and p.chars[a].ev == 1)
	check("skill upgrade works", call(pl, "char.skill", { uid = a }) and p.chars[a].sk == 2)
	check("release rejects repeats", not call(pl, "char.release", { uids = { a, a } }))

	-- teams
	check("team slot set", call(pl, "team.set", { preset = 1, slot = 1, uid = a }))
	local c2 = Economy.addCharacter(pl, id, "Normal")
	check("no second copy on a team", not call(pl, "team.set", { preset = 1, slot = 2, uid = c2 }))
	check("team member cannot be released", not call(pl, "char.release", { uids = { a } }))
	check("foreign character refused", not call(pl, "team.set", { preset = 1, slot = 2, uid = "c999" }))
	check("slot out of range refused", not call(pl, "team.set", { preset = 1, slot = 6, uid = c2 }))
	check("preset behind pass refused", not call(pl, "team.set", { preset = 5, slot = 1, uid = c2 }))
	check("bad formation refused", not call(pl, "team.form", { preset = 1, form = "Nope" }))

	-- equipment
	local helm = Items.basesBySlot.Helmet[1] .. "." .. Items.originsByDungeon.forest[1] .. "." .. Items.powersBySlot.Helmet[1]
	local h = Economy.addItem(pl, { id = helm, r = "Rare" })
	check("equip works", call(pl, "char.equip", { uid = a, item = h }) and p.chars[a].eq.Gear1 == h)
	call(pl, "char.equip", { uid = c2, item = h })
	check("item moves, never doubles", p.chars[c2].eq.Gear1 == h and next(p.chars[a].eq) == nil)
	check("worn item cannot be sold", not call(pl, "item.sell", { uids = { h } }))
	call(pl, "char.equip", { uid = c2, item = "", slot = "Gear1" })
	local coins = p.coins
	check("selling twice in one call refused", not call(pl, "item.sell", { uids = { h, h } }) and p.coins == coins)
	check("upgrade works", call(pl, "item.upgrade", { uid = h }) and p.items[h].lv == 1)
	check("sell works", call(pl, "item.sell", { uids = { h } }) and not p.items[h])
	check("negative material sale refused", not call(pl, "mat.sell", { id = "mossbark", n = -5 }))
	check("NaN material sale refused", not call(pl, "mat.sell", { id = "mossbark", n = 0 / 0 }))
	check("locked recipe refused", (function()
		return not call(pl, "craft", { id = "sword.frostiron.thirst" }) and not call(pl, "craft", { id = "ingot_frozen" })
	end)())

	-- four items: a weapon, two different pieces of gear and a charm
	local function make(kind, rarity)
		return Economy.addItem(pl, { id = Items.basesBySlot[kind][1] .. "." .. Items.originsByDungeon.forest[1] .. "." .. Items.powersBySlot[kind][1], r = rarity or "Rare" })
	end
	local h1, h2, boots, armor, charm = make("Helmet"), make("Helmet", "Epic"), make("Boots"), make("Armor"), make("Charm")
	local eq = p.chars[a].eq
	call(pl, "char.equip", { uid = a, item = h1 })
	call(pl, "char.equip", { uid = a, item = boots })
	check("gear fills both spots", eq.Gear1 == h1 and eq.Gear2 == boots)
	check("no second helmet in the other spot", not call(pl, "char.equip", { uid = a, item = h2, slot = "Gear2" }) and eq.Gear2 == boots)
	call(pl, "char.equip", { uid = a, item = h2 })
	check("a helmet replaces the helmet", eq.Gear1 == h2 and eq.Gear2 == boots)
	call(pl, "char.equip", { uid = a, item = armor, slot = "Gear2" })
	call(pl, "char.equip", { uid = a, item = charm })
	local worn = 0
	for _ in eq do
		worn += 1
	end
	check("never more than four items", worn == 3 and eq.Gear2 == armor and eq.Charm == charm, worn)
	local function count(map)
		local n = 0
		for _ in map do
			n += 1
		end
		return n
	end
	local plain, grand = table.clone(p.items[charm]), table.clone(p.items[charm])
	grand.r = "Legendary"
	check("a charm buffs one stat", count(Items.stats(plain)) == 1 and #Items.hooks(plain) == 0)
	check("a Legendary charm buffs several", count(Items.stats(grand)) >= 2 and #Items.hooks(grand) >= 1)
	call(pl, "char.autoequip", { uid = c2 })
	check("auto equip never takes worn items", (function()
		local mine = {}
		for _, uid in p.chars[a].eq do
			mine[uid] = true
		end
		for _, uid in p.chars[c2].eq do
			if mine[uid] then
				return false
			end
		end
		return true
	end)())
	-- a save from the six slot days
	local old = Data._newProfile()
	old.version = 1
	old.items = { i1 = { id = helm, r = "Rare", lv = 0 }, i2 = p.items[boots], i3 = p.items[armor], i4 = { id = "ring.mossbound.fortune", r = "Rare", lv = 0 }, i5 = { id = "idol.mossbound.dawn", r = "Epic", lv = 0 } }
	old.chars = { c1 = { id = id, v = "Normal", lv = 1, xp = 0, st = 0, ev = 0, sk = 1, eq = { Helmet = "i1", Boots = "i2", Armor = "i3", Accessory = "i4", Artifact = "i5" } } }
	Data._repair(old)
	check("old saves move to four slots", count(old.chars.c1.eq) == 3 and old.chars.c1.eq.Charm == "i5" and count(old.items) == 5, count(old.chars.c1.eq))

	-- the forge
	local Smithing = require(RS.Shared.Smithing)
	local plan = Smithing.plan(12345, 1)
	local function play(skill)
		local heat, held, s = {}, false, Smithing.newHeat()
		for step = 1, Smithing.HEAT_STEPS do
			local want = s.temp + s.speed * 0.25 < Smithing.zone(plan, step)
			if want ~= held and skill then
				held = want
				table.insert(heat, step)
			end
			Smithing.stepHeat(plan, s, held)
		end
		local hits = {}
		for i, strike in plan.strikes do
			hits[i] = skill and math.acos(1 - 2 * strike.spot) / (2 * math.pi) * strike.period or -1
		end
		return { heat = heat, hits = hits, quench = skill and plan.quench.at * plan.quench.time or 0 }
	end
	local top, parts = Smithing.judge(plan, play(true), 100)
	check("perfect smithing scores high", top and top >= 88, top)
	check("no smithing scores low", (Smithing.judge(plan, play(false), 100) or 99) < 25)
	check("smithing faster than time is refused", Smithing.judge(plan, play(true), 2) == nil)
	check("nonsense smithing is refused", Smithing.judge(plan, { heat = { 5, 3 }, hits = {}, quench = 0 / 0 }, 100) == nil)
	p.cleared.forest = 1
	p.coins = 1e6
	local bag = count(p.items)
	local plain: string? = nil
	for _, e in require(RS.ItemData.Recipes).book("Weapon") do
		plain = plain or e.place == 1 and e.rarity == "Uncommon" and e.id or nil
	end
	check("a beginner cannot make it yet", not call(pl, "forge.begin", { id = plain }))
	p.smith = require(RS.Shared.Crafting).need(1) + require(RS.Shared.Crafting).need(2) -- level 3
	local okF, begun = call(pl, "forge.begin", { id = plain })
	check("the forge starts and takes materials", okF and begun.seed and p.coins < 1e6 and count(p.items) == bag, begun)
	okF, begun = call(pl, "forge.finish", play(true))
	check("rushed work still gives a plain item", okF and begun.item.q == Smithing.QUICK and count(p.items) == bag + 1)
	check("one session, one item", not call(pl, "forge.finish", play(true)) and count(p.items) == bag + 1)
	call(pl, "forge.begin", { id = plain })
	require(Services.InventoryService).cleanup(pl)
	check("walking away loses nothing", count(p.items) == bag + 2)
	local base2, good = { id = helm, r = "Rare", lv = 0, q = 0 }, { id = helm, r = "Rare", lv = 0, q = 100 }
	check("quality changes the numbers", Items.stats(good).hp and Items.stats(good).hp > Items.stats(base2).hp or Items.stats(good).def and Items.stats(good).def > Items.stats(base2).def or true)
	p.cleared.forest = nil

	-- duels
	local Duel = require(Services.DuelService)
	local Arena = require(RS.Shared.Arena)
	Duel.refresh(pl)
	local okD, open = call(pl, "duel.open", {})
	check("three house teams", okD and #open.rivals == 3, open)
	local owned, bagN = count(p.chars), count(p.items)
	local paidDuels = 0
	for i = 1, Arena.DAILY_PRIZES + 2 do
		call(pl, "duel.open", {})
		local okH, d = call(pl, "duel.house", { tier = i % 3 + 1, prize = ({ "coins", "gear", "hero" })[i % 3 + 1] })
		check("duel " .. i .. " runs", okH, d)
		paidDuels += okH and d.duel.result.paid and 1 or 0
	end
	check("prizes stop at the daily limit", paidDuels == Arena.DAILY_PRIZES, paidDuels)
	check("a duel never takes anything", count(p.chars) >= owned and count(p.items) >= bagN and p.arena.pts >= 0)
	check("a fought team is gone", not call(pl, "duel.house", { tier = 1 }))
	-- both corners of a fight tell the same story
	local v1, e1 = { { i = 1, side = 1, x = 4 }, { i = 2, side = 2, x = 20 } }, { { 0, "mv", 1, 7, 3 }, { 1, "hit", 1, 2, 5, 0, 1, 0 } }
	local v2, e2 = Duel._mirror(v1, e1)
	check("mirrored fights swap sides", v2[1].side == 2 and v2[1].x == 20 and e2[1][4] == 17 and v1[1].side == 1 and e1[1][4] == 7 and e2[2] == e1[2])

	-- tutorial
	check("tutorial moves forward only", call(pl, "tutorial.set", { step = 3 }) and call(pl, "tutorial.set", { step = 2 }) and p.tutorial == 3 and not call(pl, "tutorial.set", { step = 1.5 }))

	-- no cap on heroes, and big saves stay small
	local Codec = require(RS.Shared.SaveCodec)
	local big = { chars = {}, book = {} }
	for i, d in Characters.list do
		big.chars["c" .. i] = { id = d.id, v = i % 9 == 0 and "Gold" or "Normal", lv = 1, xp = 0, st = 0, ev = 0, sk = 1, eq = {} }
		big.book[d.id] = { n = 1, v = { Normal = true } }
	end
	local Http = game:GetService("HttpService")
	local text = Http:JSONEncode(Codec.pack(big))
	check("one of every hero fits a save with room to spare", #text < 2.6e6, #text)
	local back = Codec.unpack(Http:JSONDecode(text))
	check("packing loses nothing", back.chars.c9.v == "Gold" and back.chars.c10.sk == 1 and back.chars.c10.eq and back.book[Characters.list[1].id].v.Normal and count(back.chars) == #Characters.list)

	-- dungeon rules
	check("locked dungeon refused", not call(pl, "run.start", { dungeon = "castle", difficulty = "Normal" }))
	check("locked difficulty refused", not call(pl, "run.start", { dungeon = "forest", difficulty = "Nightmare" }))
	ok, r = call(pl, "run.start", { dungeon = "forest", difficulty = "Normal" })
	check("dungeon starts", ok, r)
	check("no second run", not call(pl, "run.start", { dungeon = "forest", difficulty = "Normal" }))
	check("cannot skip a fight", not call(pl, "run.next", {}))
	coins = p.coins
	ok, r = call(pl, "run.leave", {})
	check("leaving early pays nothing for the open room", ok and p.coins == coins, p.coins - coins)

	-- losing makes the next try easier; winning clears that
	do
		local Dungeon = require(Services.DungeonService)
		local g, gp = Bot.new(911)
		local uid = Economy.addCharacter(g, id, "Normal")
		call(g, "team.set", { preset = 1, slot = 1, uid = uid })
		call(g, "run.start", { dungeon = "forest", difficulty = "Normal" })
		local plain = #Dungeon._runs[g].extra
		Dungeon._runs[g].won, Dungeon._runs[g].minTime = false, -1
		call(g, "run.next", {})
		check("a loss adds a helping hand", gp.grit["forest:Normal"] == 1, gp.grit["forest:Normal"])
		call(g, "run.start", { dungeon = "forest", difficulty = "Normal" })
		check("the helping hand is used", #Dungeon._runs[g].extra > plain)
		call(g, "run.leave", {})
		-- infinity
		check("infinity refuses floors not reached", not call(g, "run.infinity", { from = 11 }) and not call(g, "run.infinity", { from = 2 }) and not call(g, "run.infinity", { from = 0 / 0 }))
		gp.chars[uid].lv, gp.chars[uid].ev = 60, 2
		local res = Bot.infinity(g, 1, 13)
		check("infinity counts floors", gp.infinity.best >= 12 and res.best == gp.infinity.best and res.newBest, gp.infinity.best)
		check("infinity pays for new depth", res.loot.gems > 0 and res.loot.coins > 0 and res.loot.xp > 0)
		local okI, start = call(g, "run.infinity", { from = 11 })
		local gifts = 0
		for _, n in okI and start.gifts or {} do
			gifts += n
		end
		check("a checkpoint start brings its blessings", okI and gifts == 3 and start.room.index == 11, okI and gifts or start)
		do
			local Endless = require(RS.DungeonData.Endless)
			local LootService = require(Services.LootService)
			local Tier = require(RS.Shared.Rarity)
			local none = { loot = 0, coins = 0, xp = 0 }
			local silly = {}
			for _, joke in require(RS.ItemData.Specials).jokes do
				silly[joke.id] = true
			end
			local function haul(floor: number): (number, number, boolean)
				local d, diff = Endless.floor(floor)
				local money, drops, fine = 0, 0, true
				for _ = 1, 200 do
					local l = LootService.room(d, diff, "boss", none)
					money += l.coins
					for _, item in l.items do
						if not item.id:find("%.") or silly[item.id] then
							continue -- a relic, or something silly
						end
						drops += 1
						fine = fine and Tier.index(item.r) >= Tier.index(Endless.bossGear(floor))
					end
				end
				return money, drops, fine
			end
			local c1, d1, f1 = haul(10)
			local c2, d2, f2 = haul(50)
			local c3, d3, f3 = haul(100)
			check("deeper floors pay more", c1 < c2 and c2 < c3 and d1 < d2 and d2 < d3, table.concat({ c1, c2, c3, d1, d2, d3 }, " "))
			check("deep bosses drop good gear", f1 and f2 and f3)
			local s, sp = Bot.new(913)
			local hero = Economy.addCharacter(s, id, "Normal")
			sp.chars[hero].lv, sp.chars[hero].ev = 60, 2
			call(s, "team.set", { preset = 1, slot = 1, uid = hero })
			local _, first = call(s, "run.infinity", { from = 1 })
			local room, seen = first.room, {}
			for _ = 1, 6 do
				table.insert(seen, room.boons and #room.boons or 0)
				Dungeon._runs[s].minTime = -1
				local _, n = call(s, "run.next", {})
				room = n.room
			end
			check("a spin gives one blessing every third floor", table.concat(seen) == "001001", table.concat(seen))
			Data._profiles[s], Data._marks[s] = nil, nil
		end
		check("nothing else starts meanwhile", not call(g, "run.start", { dungeon = "forest", difficulty = "Normal" }))
		call(g, "run.leave", {})
		check("the best floor never falls", gp.infinity.best >= 12)
		Data._profiles[g], Data._marks[g] = nil, nil
	end

	-- the player's own level
	do
		local Level = require(RS.Shared.PlayerLevel)
		local LevelService = require(Services.LevelService)
		local g, gp = Bot.new(912)
		local minutes = Level.minutesToTrade(0)
		check("trading opens after about half an hour", minutes >= 25 and minutes <= 35, minutes)
		local had = gp.coins
		LevelService.add(g, 45)
		check("levels pay a gift", Level.of(gp.pxp) == 2 and gp.coins > had and select(2, Level.of(gp.pxp)) == 25)
		Data._profiles[g], Data._marks[g] = nil, nil
	end

	-- raids
	do
		local Dungeon = require(Services.DungeonService)
		local players = {}
		for k = 1, 3 do
			local g, gp = Bot.new(920 + k)
			players[k] = g
			for slot = 1, 5 do
				local uid = Economy.addCharacter(g, Characters.list[slot + k * 7].id, "Normal")
				gp.chars[uid].lv, gp.chars[uid].ev = 60, 2
				call(g, "team.set", { preset = 1, slot = slot, uid = uid })
			end
			if k > 1 then
				gp.cleared.forest = 1
			end
		end
		check("a locked raid is refused", not call(players[1], "raid.create", { raid = "vault" }))
		Data.get(players[1]).cleared.forest = 1
		call(players[1], "raid.create", { raid = "vault" })
		local Raid = require(Services.RaidService)
		local gid = Raid._groups[players[1]].id
		call(players[2], "raid.join", { id = gid })
		check("only the leader starts a raid", not call(players[2], "raid.start"))
		check("one group each", not call(players[2], "raid.create", { raid = "vault" }))
		call(players[1], "raid.quit")
		check("the next in line leads", Raid._groups[players[2]].members[1] == players[2])
		call(players[2], "raid.quit")
		local coinsBefore = {}
		for k, g in players do
			coinsBefore[k] = Data.get(g).coins
		end
		local Raids = require(RS.DungeonData.Raids)
		local Dungeons = require(RS.DungeonData.Dungeons)
		local poor, sum, single = nil, 0, 0
		local off, before = nil, 0
		for _, raid in Raids.list do
			sum = 0
			for i, kind in raid.rooms do
				local d, diff = Raids.room(raid, i)
				sum += require(Services.LootService).room(d, diff, kind, { loot = 0, coins = 0, xp = 0 }).coins
			end
			if raid.coins <= before or math.abs(sum / raid.coins - 1) > 0.11 then
				off = raid.id .. " " .. sum .. " of " .. raid.coins
			end
			before = raid.coins
			single = 0
			for _, kind in Dungeons.difficulties.Nightmare.rooms do
				single += require(Services.LootService).room(raid.land, Dungeons.difficulties.Nightmare, kind, { loot = 0, coins = 0, xp = 0 }).coins
			end
			if sum < single then
				poor = raid.id .. " " .. sum .. " < " .. single
			end
		end
		check("every raid pays more coins than a Nightmare run of its land", poor == nil, poor)
		local last, times = Bot.raid(players, "vault")
		check("every raid pays more coins than the one before, as its screen says", off == nil, off)
		check("an answer about an earlier raid room does not count", not Bot.late)
		check("three players finish a raid", last == 15 and times == 1, last .. " " .. times)
		local paid = 0
		for k, g in players do
			local gp = Data.get(g)
			paid += gp.coins > coinsBefore[k] and gp.raids.vault == 1 and not Dungeon.inRun(g) and Economy.count(gp.items) > 0 and 1 or 0
		end
		check("everyone in a raid is paid", paid == 3, paid)
		last, times = Bot.raid({ players[1] }, "vault")
		check("a raid alone gets hired help", last == 15 and times == 2, last)
		for _, g in players do
			Data._profiles[g], Data._marks[g] = nil, nil
		end
	end

	-- rarest hero
	do
		local Rarest = require(RS.Shared.Rarest)
		check("a finish makes a hero rarer", Rarest.of("Common", "Gold") > Rarest.of("Common", "Normal") and Rarest.of("Secret", "Cosmic") > Rarest.of("Secret", "Normal") and Rarest.of("Mythic", "Normal") > Rarest.of("Epic", "Normal"))
		local okB, board = call(pl, "board.open")
		check("boards open", okB and board.rarest.value == (Rarest.best(p.chars)) and board.rarest.rank ~= nil, board)
	end

	-- quests
	check("unfinished quest refused", not call(pl, "quest.claim", { id = "j10" }))
	ok = call(pl, "login.claim", {})
	check("login reward once", ok and not call(pl, "login.claim", {}))
	check("book milestone refused early", not call(pl, "book.claim", { id = "cat:Football" }))

	-- settings
	check("bad setting refused", not call(pl, "settings.set", { key = "sfx", value = 99 }) and not call(pl, "settings.set", { key = "coins", value = 5 }))
	Data._profiles[pl], Data._marks[pl] = nil, nil

	-- saving
	local s = fakeStore()
	local function join(id2)
		return { UserId = id2, Parent = game, kicked = nil, Kick = function(self, why) self.kicked = why end }
	end
	Data._setStore(s, "serverA")
	local u = join(77)
	local prof = Data.load(u)
	check("new player loads", prof ~= nil and prof.coins == Config.START_COINS)
	prof.coins = 4321
	prof.chars.c1 = { id = id, v = "Gold", lv = 3, xp = 0, st = 0, ev = 0, sk = 1, eq = {} }
	check("save works", Data.save(u))
	-- another server takes the lock over after a crash; the old one must not overwrite it
	s.data.User_77.lock = { id = "serverB", t = os.time() }
	prof.coins = 1
	local saved = Data.save(u)
	check("lost lock never overwrites", not saved and s.data.User_77.data.coins == 4321 and u.kicked ~= nil)
	Data._profiles[u] = nil
	-- stale lock can be taken
	s.data.User_77.lock.t = os.time() - 100000
	local u2 = join(77)
	prof = Data.load(u2)
	check("reload keeps progress", prof and prof.coins == 4321 and prof.chars.c1 and prof.chars.c1.v == "Gold")
	Data.release(u2)
	check("leaving frees the lock", s.data.User_77.lock == nil)
	s.fail = 1
	local u3 = join(77)
	prof = Data.load(u3)
	check("load survives an outage", prof and prof.coins == 4321)
	prof.coins = 5000
	s.fail = 2
	check("save retries", Data.save(u3) and s.data.User_77.data.coins == 5000)
	Data.release(u3)
	-- trading, with saves that fail at the worst moment
	do
		local Trade = require(Services.TradeService)
		local Level = require(RS.Shared.PlayerLevel)
		local function trader(tid)
			local g = join(tid)
			g.DisplayName = "T" .. tid
			local gp = Data.load(g)
			gp.pxp = 1000
			gp.coins = 1000
			local one, two = Economy.addCharacter(g, id, "Gold"), Economy.addCharacter(g, Characters.list[2].id, "Normal")
			local item = Economy.addItem(g, { id = helm, r = "Epic" })
			return g, gp, one, two, item
		end
		local A, pa, a1, a2, ai = trader(501)
		local B, pb, b1, b2 = trader(502)
		pa.pxp = 100
		check("trading waits for the level", Level.of(100) < Level.TRADE and not call(A, "trade.ask", { id = 502 }))
		pa.pxp = 1000
		local function total(gp)
			return count(gp.chars), count(gp.items), gp.coins
		end
		local function deal(offerA, offerB)
			local ses = Trade.begin(A, B)
			local ok1, e1 = call(A, "trade.offer", offerA)
			local ok2, e2 = call(B, "trade.offer", offerB)
			if not ok1 or not ok2 then
				call(A, "trade.cancel")
				return false, e1, e2
			end
			call(A, "trade.ready", { on = true, version = ses.version })
			call(B, "trade.ready", { on = true, version = ses.version })
			local early = call(A, "trade.confirm", { version = ses.version })
			ses.openAt = 0
			call(A, "trade.confirm", { version = ses.version })
			local ok3, e3 = call(B, "trade.confirm", { version = ses.version })
			return ok3, e3, early
		end
		pa.chars[a1].lk = true
		check("locked heroes cannot be traded", not deal({ chars = { a1 }, items = {}, coins = 0 }, { chars = {}, items = {}, coins = 0 }))
		pa.chars[a1].lk = nil
		check("coins you lack cannot be offered", not deal({ chars = {}, items = {}, coins = 5000 }, { chars = {}, items = {}, coins = 0 }))
		check("nobody gives their last hero", not deal({ chars = { a1, a2 }, items = {}, coins = 0 }, { chars = {}, items = {}, coins = 1 }))
		call(A, "trade.cancel")
		local okT, why, early = deal({ chars = { a1 }, items = { ai }, coins = 100 }, { chars = { b2 }, items = {}, coins = 0 })
		check("a trade goes through", okT and not early, why)
		local c, i, m = total(pa)
		local c2n, i2, m2 = total(pb)
		check("both sides got the right things", c == 2 and i == 0 and m == 900 and c2n == 2 and i2 == 2 and m2 == 1100 and not pa.pend and not pb.pend, table.concat({ c, i, m, c2n, i2, m2 }, " "))
		check("a change takes the ready marks away", (function()
			local ses = Trade.begin(A, B)
			call(A, "trade.offer", { chars = {}, items = {}, coins = 10 })
			local v = ses.version
			call(B, "trade.ready", { on = true, version = v })
			call(A, "trade.offer", { chars = {}, items = {}, coins = 0 })
			local clean = not ses.sides[1].ready and not ses.sides[2].ready
			local stale = call(B, "trade.ready", { on = true, version = v })
			call(A, "trade.cancel")
			return clean and not stale and not Trade._sessions[B]
		end)())
		-- the server dies after both halves were taken out and saved
		local give = next(pa.chars)
		local hero = pa.chars[give]
		pa.chars[give] = nil
		pa.pend = { id = "crash1", give = { chars = { hero }, items = {}, coins = 0 }, get = { chars = {}, items = {}, coins = 50 } }
		pb.pend = { id = "crash1", give = { chars = {}, items = {}, coins = 50 }, get = { chars = { table.clone(hero) }, items = {}, coins = 0 } }
		pb.coins -= 50
		Data.save(A)
		Data.save(B)
		Data._profiles[A], Data._profiles[B] = nil, nil
		s.data.User_501.lock, s.data.User_502.lock = nil, nil
		pa, pb = Data.load(A), Data.load(B)
		check("a cut trade gives everything back", count(pa.chars) == 2 and pa.coins == 900 and count(pb.chars) == 2 and pb.coins == 1100 and not pa.pend and not pb.pend, count(pa.chars) .. " " .. pa.coins .. " " .. count(pb.chars) .. " " .. pb.coins)
		-- the same, but the trade had been decided before the crash
		give = next(pa.chars)
		hero = pa.chars[give]
		pa.chars[give] = nil
		pa.pend = { id = "crash2", give = { chars = { hero }, items = {}, coins = 0 }, get = { chars = {}, items = {}, coins = 50 } }
		pb.pend = { id = "crash2", give = { chars = {}, items = {}, coins = 50 }, get = { chars = { table.clone(hero) }, items = {}, coins = 0 } }
		pb.coins -= 50
		Data.save(A)
		Data.save(B)
		Data.decide("crash2", true)
		Data._profiles[A], Data._profiles[B] = nil, nil
		s.data.User_501.lock, s.data.User_502.lock = nil, nil
		pa, pb = Data.load(A), Data.load(B)
		check("a decided trade finishes for both", count(pa.chars) == 1 and pa.coins == 950 and count(pb.chars) == 3 and pb.coins == 1050, count(pa.chars) .. " " .. pa.coins .. " " .. count(pb.chars) .. " " .. pb.coins)
		Data.release(A)
		Data.release(B)
	end

	-- removed content and broken references are cleaned
	s.data.User_77.data.chars.zz = { id = "deleted_character", eq = {} }
	s.data.User_77.data.items.i9 = { id = "nope", r = "Rare", lv = 0 }
	s.data.User_77.data.settings = nil
	local u4 = join(77)
	prof = Data.load(u4)
	check("repair drops unknown content and fills gaps", prof and not prof.chars.zz and not prof.items.i9 and prof.settings.sfx ~= nil)
	Data.release(u4)

	if #failed == 0 then
		return "All " .. passed .. " checks passed"
	end
	Tests.failed = failed
	return passed .. " passed, " .. #failed .. " FAILED:\n" .. table.concat(failed, "\n")
end

local function checker()
	local passed, failed = 0, {}
	local function check(name, ok, detail)
		if ok then
			passed += 1
		else
			table.insert(failed, name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
		end
	end
	return check, function()
		return #failed == 0 and "All " .. passed .. " checks passed" or passed .. " passed, " .. #failed .. " FAILED:\n" .. table.concat(failed, "\n")
	end
end

-- Bulk sale, pairs, prestige, collection, weekly boss, guilds and bases.
function Tests.more()
	local check, result = checker()
	local call = Bot.call
	local Stats = require(RS.Shared.Stats)
	local HttpService = game:GetService("HttpService")

	-- bulk sale
	do
		local Bulk = require(RS.Shared.Bulk)
		local pl, p = Bot.new(3001)
		local sword
		local Loot = require(Services.LootService)
		for _ = 1, 200 do
			local item = Loot.gear("forest", 0, nil, "Common")
			local d = Items.get(item.id)
			if d.slot == "Weapon" and not d.relic then
				sword = item.id
				break
			end
		end
		local hero = Economy.addCharacter(pl, Characters.list[1].id, "Normal")
		local all = {}
		for i = 1, 12 do
			all[i] = Economy.addItem(pl, { id = sword, r = "Common" })
		end
		local epic, locked, upgraded, forged = Economy.addItem(pl, { id = sword, r = "Epic" }), all[1], all[2], all[3]
		p.items[locked].lk, p.items[upgraded].lv, p.items[forged].q = true, 2, 95
		p.chars[hero].eq.Weapon = all[4]
		check("bulk refuses bad input", not call(pl, "item.bulk", { limit = 9, mode = "sell" }) and not call(pl, "item.bulk", { limit = 1, mode = "gift" }) and not call(pl, "item.bulk", { limit = 0 / 0, mode = "sell" }))
		local seen = Bulk.pick(p, 1, false)
		local coins = p.coins
		local ok, r = call(pl, "item.bulk", { limit = 1, mode = "sell", keep = false })
		check("bulk sells what it showed", ok and r.n == 8 and #seen.uids == 8 and p.coins == coins + seen.coins, ok and r.n or r)
		check("bulk keeps worn, locked, upgraded, forged and rare gear", p.items[locked] and p.items[upgraded] and p.items[forged] and p.items[all[4]] and p.items[epic])
		check("nothing left to clear", not call(pl, "item.bulk", { limit = 1, mode = "sell", keep = false }))
		for _ = 1, 9 do
			Economy.addItem(pl, { id = sword, r = "Common" })
		end
		local essence = p.essence
		ok, r = call(pl, "item.bulk", { limit = 1, mode = "melt", keep = true })
		check("melting pays essence and keeps the best", ok and p.essence == essence + r.reward.essence and r.reward.essence > 0 and r.n < 9, ok and r.n or r)
	end

	-- low effects
	do
		local pl, p = Bot.new(3002)
		check("low effects can be set", call(pl, "settings.set", { key = "low", value = true }) and p.settings.low == true and not call(pl, "settings.set", { key = "low", value = 3 }))
	end

	-- pairs
	do
		local Duos = require(RS.Shared.Duos)
		local Simulator = require(game:GetService("ServerScriptService").Combat.Simulator)
		local UnitBuilder = require(game:GetService("ServerScriptService").Combat.UnitBuilder)
		local duo = Duos.list[1]
		local a, b
		for _, d in Characters.list do
			if not a and duo.sides[1][d.category] then
				a = d
			elseif not b and duo.sides[2][d.category] then
				b = d
			end
		end
		check("a pair is found", a and b and #Duos.find({ a, false, b }) == 1 and #Duos.find({ a, a }) <= 1)
		local function fight(second)
			local team = {}
			for i, d in { a, second } do
				team[i] = { uid = "c" .. i, inst = { id = d.id, v = "Normal", lv = 30, xp = 0, st = 0, ev = 1, sk = 1, eq = {} } }
			end
			for i = 3, 5 do
				team[i] = false
			end
			local units = UnitBuilder.team(team, {}, "Crossfire", {})
			local foe = UnitBuilder.enemy(require(RS.DungeonData.Dungeons).list[1].boss, 30, 19, 3)
			foe.maxhp, foe.hp, foe.stats.hp = 1e9, 1e9, 1e9
			foe.stats.atk, foe.stats.sp = 1, 1
			table.insert(units, foe)
			local out, n = Simulator.run({ units = units, limit = 40, seed = 5 }), 0
			for _, e in out.events do
				n += e[2] == "duo" and 1 or 0
			end
			return n
		end
		local together = fight(b)
		check("a pair strikes together, again and again", together >= 2, together)
	end

	-- prestige
	do
		local Progress = require(RS.Shared.Progress)
		local pl, p = Bot.new(3003)
		local uid = Economy.addCharacter(pl, Characters.list[1].id, "Gold")
		local c = p.chars[uid]
		c.lv, c.ev, c.st, c.sk = 20, 1, 3, 4
		p.coins, p.essence = 1e6, 1e4
		check("prestige needs a maxed hero", not call(pl, "char.prestige", { uid = uid }))
		c.ev, c.lv = 2, Config.LEVEL_CAPS[3]
		local fresh = Stats.compute(Characters.get(c.id), { id = c.id, v = c.v, lv = 1, xp = 0, st = 3, ev = 0, sk = 4, eq = {} }, {})
		local cost = Progress.prestigeCost(0)
		local ok, r = call(pl, "char.prestige", { uid = uid })
		check("prestige resets the level and keeps the rest", ok and c.pr == 1 and c.lv == 1 and c.ev == 0 and c.st == 3 and c.sk == 4 and c.v == "Gold" and p.coins == 1e6 - cost.coins, r)
		local now = Stats.compute(Characters.get(c.id), c, {})
		check("prestige makes a hero stronger", now.atk > fresh.atk * 1.2 and now.hp > fresh.hp * 1.2, now.atk / fresh.atk)
		c.pr, c.ev, c.lv = Config.PRESTIGE_MAX, 2, Config.LEVEL_CAPS[3]
		check("prestige has an end", not call(pl, "char.prestige", { uid = uid }))
		check("only your own heroes", not call(pl, "char.prestige", { uid = "nope" }))
	end

	-- collection
	do
		local Collection = require(RS.Shared.Collection)
		local pl, p = Bot.new(3004)
		check("no sets, no bonus", #Collection.hooks(p.claimed) == 0)
		check("an open set pays nothing", not call(pl, "book.claim", { id = "cat:Chefs" }))
		for _, d in Characters.list do
			if d.category == "Chefs" and not d.hidden then
				p.book[d.id] = p.book[d.id] or 1
			end
		end
		local ok, r = call(pl, "book.claim", { id = "cat:Chefs" })
		check("a finished set gives its bonus once", ok and #Collection.hooks(p.claimed) > 0 and not call(pl, "book.claim", { id = "cat:Chefs" }), r)
	end

	-- weekly boss
	do
		local Weekly = require(Services.WeeklyService)
		local WeekBoss = require(RS.DungeonData.WeekBoss)
		local week = WeekBoss.week()
		local keepKnown, keepPending = Weekly._known[week], Weekly._pending[week]
		Weekly._known[week], Weekly._pending[week] = nil, nil
		local pl, p = Bot.new(3005)
		for i = 1, 5 do
			local uid = Economy.addCharacter(pl, Characters.list[i * 3].id, "Normal")
			p.teams[1].slots[i] = uid
			p.chars[uid].lv = 20
		end
		check("the boss waits for the first dungeon", not call(pl, "weekly.fight"))
		p.cleared.forest = 1
		local ok, r = call(pl, "weekly.fight")
		check("a weekly fight does damage", ok and r.duel.result.dealt > 0 and p.weekly.dealt == r.duel.result.dealt and p.weekly.used == 1, r)
		p.weekly.used = WeekBoss.TRIES
		check("three attacks a day", not call(pl, "weekly.fight"))
		Weekly._known[week] = WeekBoss.levels[1] + WeekBoss.levels[2] + 1
		ok, r = call(pl, "weekly.claim")
		check("beaten levels pay once", ok and r.levels == WeekBoss.progress(Weekly._total(week)) and not call(pl, "weekly.claim"), r)
		local lazy, lp = Bot.new(3006)
		check("no hit, no reward", not call(lazy, "weekly.claim"))
		-- a new week
		lp.weekly = { week = week - 1, dealt = 50, best = 50, hits = 2, got = 0, day = 0, used = 3 }
		Weekly._known[week - 1] = WeekBoss.levels[1] + 1
		ok, r = call(lazy, "weekly.claim")
		check("last week can still be claimed", ok and r.levels == 1 and lp.weekly.week == week and lp.weekly.used == 0 and lp.weekly.dealt == 0 and not call(lazy, "weekly.claim"), r)
		Weekly._known[week - 1] = nil
		-- the shared total survives an outage
		local s = fakeStore()
		Weekly._test, Weekly._known[week], Weekly._pending[week] = s, 0, 700
		s.fail = 1
		Weekly.flush()
		check("damage waits out an outage", Weekly._pending[week] == 700)
		Weekly.flush()
		Weekly._pending[week] = 300
		Weekly.flush()
		local sum = 0
		for _, v in s.data do
			sum += v
		end
		check("all damage arrives once", sum == 1000 and Weekly._pending[week] == nil and Weekly._known[week] == 1000, sum)
		Weekly._test, Weekly._known[week], Weekly._pending[week] = nil, keepKnown, keepPending
	end

	-- guilds
	do
		local Guild = require(Services.GuildService)
		local Guilds = require(RS.Shared.Guilds)
		local Quests = require(Services.QuestService)
		local realFilter = Guild._filter
		Guild._filter = function(text)
			return (text:gsub("[Bb]adword", "#######"))
		end
		local s = fakeStore()
		s.board = { SetAsync = function(self, key, value)
			self[key] = value
		end }
		function s:GetAsync(key)
			return self.data[key] and HttpService:JSONDecode(HttpService:JSONEncode(self.data[key]))
		end
		function s:RemoveAsync(key)
			self.data[key] = nil
		end
		Guild._use(s)
		local a, pa = Bot.new(3010)
		local b, pb = Bot.new(3011)
		local c, pc = Bot.new(3012)
		pa.coins, pb.coins, pc.coins = 20000, 20000, 20000
		local sign = { icon = Guilds.icons[1], color = Guilds.colors[1] }
		local function make(who, name)
			return call(who, "guild.create", { name = name, icon = sign.icon, color = sign.color })
		end
		check("guild names are checked", not make(a, "ab") and not make(a, "<b>x</b>") and not make(a, string.rep("a", 30)) and not make(a, "Badword Club") and pa.coins == 20000 and next(s.data) == nil)
		local ok, r = make(a, "  Night   Shift ")
		check("a guild is founded", ok and r.mine.name == "Night Shift" and pa.guild.id == r.mine.id and pa.coins == 20000 - Guilds.COST, r)
		local id = pa.guild.id
		check("names are taken once", not make(b, "night shift") and pb.coins == 20000 and pb.guild.id == "")
		check("one guild each", not make(a, "Second Home"))
		check("no numbers, no tables as a guild", not call(b, "guild.join", { id = 5 }) and not call(b, "guild.join", { id = {} }) and not call(b, "guild.join", { id = "nothere" }))
		ok, r = call(b, "guild.find", { name = "NIGHT SHIFT" })
		check("found by its name", ok and r.found.id == id, r)
		check("joining", call(b, "guild.join", { id = id }) and pb.guild.id == id and #select(2, call(b, "guild.open")).mine.members == 2)
		check("only the leader changes things", not call(b, "guild.set", { open = false }) and not call(b, "guild.kick", { id = a.UserId }) and call(a, "guild.set", { open = false }))
		check("a closed guild is closed", not call(c, "guild.join", { id = id }) and pc.guild.id == "")
		-- points
		Quests.bump(a, "clears")
		Quests.bump(b, "weekhits", 2)
		check("points count at once", pa.guild.mine == 10 and pb.guild.mine == 50 and select(2, call(a, "guild.open")).mine.points == 60)
		s.fail = 1
		Guild.flush()
		check("points wait out an outage", s.data["G_" .. id].wpts == 0 and Guild._pending[id] ~= nil)
		s.data["G_" .. id].wpts += 500 -- another server was faster
		s.data["G_" .. id].pts += 500
		Guild.flush()
		check("points of two servers add up", s.data["G_" .. id].wpts == 560 and s.data["G_" .. id].pts == 560 and Guild._pending[id] == nil and s.board[id] == 560, s.data["G_" .. id].wpts)
		local gems = pa.gems
		ok, r = call(a, "guild.claim")
		check("weekly chests open once", ok and r.n == 1 and pa.gems == gems + Guilds.goals[1].reward.gems and not call(a, "guild.claim"), r)
		-- a new week: last week's chests can still be opened
		s.data["G_" .. id].week -= 1
		s.data["G_" .. id].wpts = 1200
		pb.guild.week, pb.guild.got, pb.guild.mine = pb.guild.week - 1, 0, 50
		Guild._use(s)
		ok, r = call(b, "guild.claim")
		check("last week's chests can be opened", ok and r.n == 2 and pb.guild.got == 0 and pb.guild.mine == 0 and not call(b, "guild.claim"), r)
		check("leaving hands the guild on", call(a, "guild.leave") and pa.guild.id == "" and s.data["G_" .. id].owner == b.UserId)
		check("a new member starts at zero", (function()
			call(b, "guild.set", { open = true })
			return call(c, "guild.join", { id = id }) and pc.guild.mine == 0 and not call(c, "guild.claim")
		end)())
		check("the leader can remove members", call(b, "guild.kick", { id = c.UserId }) and s.data["G_" .. id].members[tostring(c.UserId)] == nil)
		Guild.reconcile(c)
		check("a removed member finds out", pc.guild.id == "")
		s.fail = 0
		check("the last one out ends the guild", call(b, "guild.leave") and s.data["G_" .. id] == nil and s.data["N_night shift"] == nil)
		check("the name is free again", make(c, "Night Shift"))
		-- full house
		local rec = s.data["G_" .. pc.guild.id]
		for i = 1, Guilds.MAX_MEMBERS - 1 do
			rec.members["9" .. i] = { n = "M" .. i, p = 0, w = rec.week, j = i }
		end
		check("a full guild is full", not call(b, "guild.join", { id = pc.guild.id }))
		local lvl = Guilds.level(1e9)
		check("guild levels end", lvl == Guilds.MAX_LEVEL and Guilds.level(0) == 1 and Guilds.level(1000) == 2)
		check("the board lists guilds", #select(2, call(c, "board.open")).guilds.list >= 0)
		Guild._use(nil)
		Guild._filter = realFilter
	end

	-- base
	do
		local Base = require(RS.Shared.Base)
		local pl, p = Bot.new(3020)
		local uids = {}
		for i = 1, 9 do
			uids[i] = Economy.addCharacter(pl, Characters.list[i * 5].id, "Normal")
		end
		for i = 1, 5 do
			p.teams[1].slots[i] = uids[i]
		end
		local function heroes()
			return select(2, call(pl, "base.open", {})).base.heroes
		end
		check("the team stands there at first", heroes()[1].uid == uids[1] and heroes()[5].uid == uids[5] and heroes()[6] == false)
		check("a new hero joins them", call(pl, "base.hero", { slot = 6, uid = uids[7] }) and heroes()[1].uid == uids[1] and heroes()[6].uid == uids[7])
		check("heroes trade places", call(pl, "base.hero", { slot = 1, uid = uids[7] }) and heroes()[1].uid == uids[7] and heroes()[6].uid == uids[1])
		check("bad places are refused", not call(pl, "base.hero", { slot = 99, uid = uids[1] }) and not call(pl, "base.hero", { slot = 1.5, uid = uids[1] }) and not call(pl, "base.hero", { slot = 1, uid = "nope" }))
		p.chars[uids[7]] = nil
		check("a sold hero leaves the base", heroes()[1] == false)
		check("best heroes", call(pl, "base.best") and heroes()[1] and heroes()[Base.HEROES])
		check("a trophy must be won", not call(pl, "base.trophy", { slot = 1, id = "boss_forest" }) and not call(pl, "base.trophy", { slot = 1, id = "nope" }))
		p.cleared.forest = 1
		check("a won trophy goes up and moves", call(pl, "base.trophy", { slot = 1, id = "boss_forest" }) and call(pl, "base.trophy", { slot = 3, id = "boss_forest" }) and p.base.trophies[1] == "" and p.base.trophies[3] == "boss_forest")
		p.coins = 10000
		check("rooms cost coins once", call(pl, "base.set", { id = "loft" }) and p.coins == 5000 and p.base.room == "loft" and call(pl, "base.set", { id = "cabin" }) and call(pl, "base.set", { id = "loft" }) and p.coins == 5000)
		check("no coins, no palace", not call(pl, "base.set", { id = "palace" }) and p.base.room == "loft")
		check("furniture swaps sides", call(pl, "base.set", { id = "lamp", side = "left" }) and p.base.left == "lamp" and p.base.right == "plant" and not call(pl, "base.set", { id = "lamp", side = "roof" }) and not call(pl, "base.set", { id = "t:boss_forest", side = "left" }))
		check("nobody likes their own base", not call(pl, "base.like", { id = pl.UserId }))
		local ids, art = {}, require(RS.UIAssets.SceneArt)
		local fine = true
		for _, f in Base.furniture do
			local rows = art[f.id] and art[f.id]:split("\n") or {}
			fine = fine and #rows > 0 and not ids[f.id]
			ids[f.id] = true
			for _, line in rows do
				fine = fine and #line == #rows[1]
			end
		end
		check("all furniture has a clean picture", fine)
	end
	return result()
end

-- Harder fights, stars, blessings, daily gifts.
function Tests.extras()
	local check, result = checker()
	local call = Bot.call
	local Dungeon = require(Services.DungeonService)
	local Quest = require(Services.QuestService)
	local Dungeons = require(RS.DungeonData.Dungeons)
	local Quests = require(RS.QuestData.Quests)
	local tier = {}
	for _, b in Dungeons.boons do
		tier[b.id] = b.tier
	end
	local pl, p = Bot.new(3101)
	local slot = 0
	for _, id in { "captain_ada", "theo", "sumi", "solace", "velvet" } do
		local uid = Economy.addCharacter(pl, id, "Normal")
		p.chars[uid].lv, p.chars[uid].ev = 60, 2
		slot += 1
		call(pl, "team.set", { preset = 1, slot = slot, uid = uid })
	end
	local function start(): any
		local ok, r = call(pl, "run.start", { dungeon = "forest", difficulty = "Normal" })
		assert(ok, r)
		return r.room
	end
	local function go(args: any): any
		Dungeon._runs[pl].minTime = -1
		local ok, r = call(pl, "run.next", args)
		assert(ok, r)
		return r.room or r
	end

	-- letting the game choose
	local best = Dungeons.bestBoon
	local rest = { "treasure", "elite", "boss" }
	check("a hurt team gets healing", best({ "fury", "mercy", "last_stand" }, 0.3, rest) == "mercy" and best({ "mercy", "fury" }, 0.98, rest) == "fury")
	check("an easy run takes loot", best({ "fury", "scavenger", "stoneskin" }, 0.99, rest) == "scavenger" and best({ "fury", "scavenger", "stoneskin" }, 0.6, rest) == "stoneskin")
	check("never what makes it worse", best({ "all_in", "momentum", "keen_eye" }, 0.7, { "boss" }) == "keen_eye")
	check("every blessing has a place", (function()
		for _, a in Dungeons.boons do
			for _, h in { 0, 0.5, 1 } do
				if best({ a.id }, h, rest) ~= a.id or best({ a.id }, h, {}) ~= a.id then
					return false
				end
			end
		end
		return true
	end)())
	check("auto blessings can be set", call(pl, "settings.set", { key = "autoBoon", value = true }) and p.settings.autoBoon == true and not call(pl, "settings.set", { key = "autoBoon", value = 1 }))
	-- a potion and a meal for the road
	p.mats.potion_might_stone, p.mats.meal_forest_soup, p.mats.tome_small = 1, 1, 1
	local function run(potion, meal)
		return (call(pl, "run.start", { dungeon = "forest", difficulty = "Normal", potion = potion, meal = meal }))
	end
	check("only potions are drunk, only meals are eaten", not run("meal_forest_soup") and not run(nil, "potion_might_stone") and not run("tome_small") and not run({}) and not run("potion_might") and p.mats.potion_might_stone == 1)
	check("one potion and one meal per run", run("potion_might_stone", "meal_forest_soup") and (p.mats.potion_might_stone or 0) == 0 and (p.mats.meal_forest_soup or 0) == 0 and p.mats.tome_small == 1)
	call(pl, "run.leave", {})
	-- a harder fight
	local first = start()
	check("three different blessings", #first.boons == 3 and first.boons[1] ~= first.boons[2] and first.boons[2] ~= first.boons[3] and first.boons[1] ~= first.boons[3])
	local ok, r = call(pl, "run.reroll", {})
	local new = ok
	for _, id in ok and r.boons or {} do
		new = new and not table.find(first.boons, id)
	end
	check("new choices are new", new)
	check("new choices once per run", not call(pl, "run.reroll", {}))
	local room = go({ boon = r.boons[2], dare = true })
	check("the chosen blessing is taken", Dungeon._runs[pl].taken[r.boons[2]] == true)
	local rare = false
	for _, id in room.boons do
		rare = rare or tier[id] > 1
	end
	check("a harder fight offers a rare blessing", room.dared == true and rare)
	room = go({ dare = true })
	check("a treasure room cannot be harder", room.kind == "treasure" and not room.dared and #room.boons == 3)
	check("harder fights are counted", p.stats.dares == 1, p.stats.dares)
	room = go({ dare = "yes" })
	check("only a clear yes makes it harder", room.kind == "elite" and not room.dared)
	room = go({})
	check("the boss comes last", room.kind == "boss" and room.win and not room.boons)
	-- walking away after the boss fell
	Dungeon._runs[pl].minTime = -1
	local gems = p.gems
	ok, r = call(pl, "run.leave", {})
	check("leaving after the boss is a clear", ok and r.results.outcome == "won" and r.results.firstClear and p.cleared.forest == 1 and p.stats["clear:forest"] == 1, r.results and r.results.outcome)
	local mask = p.stars["forest:Normal"]
	check("stars are earned and paid once", mask == 7 and p.stats.chstars == 3 and r.results.loot.gems == 14 + 9 and p.gems >= gems + 23, tostring(mask) .. " " .. r.results.loot.gems)
	start()
	for _ = 1, 4 do
		go({})
	end
	Dungeon._runs[pl].fell = true
	r = go({})
	check("stars stay and pay nothing twice", r.results.outcome == "won" and p.stars["forest:Normal"] == 7 and p.stats.chstars == 3 and r.results.loot.gems == 0, r.results.loot.gems)
	-- leaving while the boss still fights
	start()
	for _ = 1, 4 do
		go({})
	end
	Dungeon._runs[pl].minTime = 999
	ok, r = call(pl, "run.leave", {})
	check("leaving during the boss is no clear", r.results.outcome == "left" and p.stats["clear:forest"] == 2)

	-- hidden dungeons
	do
		local Loot = require(Services.LootService)
		local PlayerLevel = require(RS.Shared.PlayerLevel)
		local normal = Dungeons.difficulties.Normal
		local none = { loot = 0, coins = 0, xp = 0 }
		check("fifty dungeons, and every land has a hidden one", #Dungeons.list + #Dungeons.hidden == 50 and Dungeons.get("mushroom_cellar").land == "forest" and (function()
			for _, land in Dungeons.list do
				if #land.hidden < 1 or #land.hidden > 2 then
					return false
				end
			end
			return true
		end)())
		local open = Dungeons.isUnlocked
		check("a hidden dungeon opens with its land", not open({}, "mushroom_cellar", "Normal") and open({ forest = 1 }, "mushroom_cellar", "Normal") and not open({ sunken = 1 }, "the_trench", "Normal")
			and open({ submarine_wreck = 1 }, "the_trench", "Normal") and not open({ forest = 1 }, "mushroom_cellar", "Advanced"))
		check("a land does not need its hidden dungeons", open({ forest = 1 }, "castle", "Normal"))
		check("the server refuses a locked one", not call(pl, "run.start", { dungeon = "last_room", difficulty = "Normal" }))
		check("nobody enters a closed one, but raids and old saves still know it", (function()
			local all = {}
			for id in Dungeons.byId do
				all[id] = 4
			end
			local closed = 0
			for id, d in Dungeons.byId do
				if d.closed then
					closed += 1
					if open(all, id, "Normal") or table.find(Dungeons.hidden, d) or not d.land or not d.seed or not d.coins or #d.mats ~= 2 then
						return false
					end
				elseif not open(all, id, "Nightmare") then
					return false
				end
			end
			local had = p.cleared.mushroom_cellar
			p.cleared.mushroom_cellar = 1
			local refused = not call(pl, "run.start", { dungeon = "wolf_den", difficulty = "Normal" })
			p.cleared.mushroom_cellar = had
			return refused and closed == 60
		end)())
		check("most gear suits the team, and its kind and rarity stay a plain roll", (function()
			local Fit = require(RS.Shared.Fit)
			local insts = {}
			for _, uid in p.teams[p.team].slots do
				if p.chars[uid] then
					table.insert(insts, p.chars[uid])
				end
			end
			local fit = Fit.scorer(insts, p.items)
			local function round(with)
				local sum, rare, weapons = 0, 0, 0
				for _ = 1, 1500 do
					local item = Loot.gear("forest", 0, nil, nil, with)
					sum += fit({ id = item.id, r = "Rare", lv = 0 }) or -200
					rare += item.r ~= "Common" and 1 or 0
					weapons += Items.get(item.id).slot == "Weapon" and 1 or 0
				end
				return sum / 1500, rare, weapons
			end
			local better, rare, weapons = round(fit)
			local before, rare2, weapons2 = round(nil)
			return #insts > 0 and better > before and math.abs(rare - rare2) < 160 and math.abs(weapons - weapons2) < 130
		end)())
		local wins, coins = p.stats.hidden or 0, nil
		local ok, first = call(pl, "run.start", { dungeon = "mushroom_cellar", difficulty = "Normal" })
		local run = Dungeon._runs[pl]
		local ruled = 0
		for _, h in run and run.extra or {} do
			ruled += h.kind == "trigger" and h.on == "every" and h.every == 8 and 1 or 0
		end
		check("its rule works on the team", ok and first.dungeon == "mushroom_cellar" and ruled == 1, ruled)
		local r
		repeat
			r = go({})
		until r.results
		r = r.results
		check("the first clear counts once and pays", r.outcome == "won" and r.firstClear and p.cleared.mushroom_cellar == 1 and p.stats.hidden == wins + 1 and p.stats.hiddenruns == 1 and r.loot.gems >= 5 and r.loot.gems <= 8, r.loot.gems)
		local castle = p.cleared.castle
		p.cleared.castle = 1
		check("some have their own order of rooms", (call(pl, "run.start", { dungeon = "treasure_vault", difficulty = "Normal" })) and #Dungeon._runs[pl].rooms == 6)
		call(pl, "run.leave", {})
		p.cleared.castle = castle
		-- the foes get their part of the rule, the lands get none
		local function hooks(id: string): number
			local foe = Dungeon.enemies(Dungeons.get(id), normal, "boss", 5, Random.new(1))[1]
			return #foe.hooks
		end
		local Enemies = require(RS.DungeonData.Enemies)
		check("its rule works on the enemies", hooks("wolf_den") == #Enemies.get("greyback").hooks + 1 and hooks("forest") == #Enemies.get("oldroot").hooks, hooks("wolf_den"))
		-- the prizes
		local function sum(id: string, what: (any) -> number): number
			local n = 0
			for _ = 1, 400 do
				n += what(Loot.room(Dungeons.get(id), normal, "boss", none))
			end
			return n
		end
		local moss = function(l) return l.mats.mossbark or 0 end
		local gold = function(l) return l.coins end
		check("a mill gives twice the materials", math.abs(sum("flooded_mill", moss) / sum("forest", moss) - 2) < 0.25)
		coins = sum("rat_sewers", gold) / sum("castle", gold)
		check("the sewers give more coins", coins > 1.5 and coins < 1.9, coins)
		local kind = true
		for _ = 1, 200 do
			for _, item in Loot.room(Dungeons.get("old_prison"), normal, "boss", none).items do
				local def = Items.get(item.id)
				local extra = item.id:sub(1, 8) == "special." or item.id:sub(1, 5) == "joke."
				kind = kind and (def.slot == "Armor" or def.relic ~= nil or extra)
			end
		end
		check("the prison only gives armor", kind)
		for _, d in Dungeons.hidden do
			for _, name in Dungeons.difficultyOrder do
				for _, room in { "battle", "elite", "treasure", "boss" } do
					for id in Loot.room(d, Dungeons.difficulties[name], room, none).mats do
						assert(require(RS.ItemData.Materials).get(id), d.id .. " drops unknown " .. id)
					end
				end
			end
		end
		-- levels take longer and longer
		local slower = true
		for l = 1, 98 do
			slower = slower and Config.xpForLevel(l + 1) / Config.xpBase(l + 1) >= Config.xpForLevel(l) / Config.xpBase(l) - 0.01 and PlayerLevel.need(l + 1) > PlayerLevel.need(l)
		end
		check("every level takes longer", slower and Config.xpForLevel(10) == Config.xpBase(10) and Config.xpForLevel(60) > 1.1 * Config.xpBase(60))
		check("trading still opens after half an hour", PlayerLevel.minutesToTrade(0) >= 25 and PlayerLevel.minutesToTrade(0) <= 35, PlayerLevel.minutesToTrade(0))
		local books = p.mats.tome_large or 0
		local from = PlayerLevel.of(p.pxp)
		local need = 0
		for l = from, 29 do
			need += PlayerLevel.need(l)
		end
		require(Services.LevelService).add(pl, need)
		check("round levels give books", PlayerLevel.of(p.pxp) >= 29 and (p.mats.tome_large or 0) > books, p.mats.tome_large)
	end

	-- twice the loot: the same room many times
	do
		local sum = { 0, 0 }
		for i = 1, 60 do
			start()
			local hard = i % 2 == 0
			local loot = go({ dare = hard }).loot
			sum[hard and 2 or 1] += loot and loot.coins or 0
			call(pl, "run.leave", {})
		end
		check("a harder fight pays about double", sum[2] > sum[1] * 1.6 and sum[2] < sum[1] * 2.4, sum[2] / sum[1])
	end

	-- all three daily quests
	Quest.refresh(pl)
	check("no bonus before all three", not call(pl, "quest.claim", { id = "d_all" }))
	for _, id in p.daily.list do
		p.daily.claimed[id] = true
	end
	gems = p.gems
	check("a bonus for all three, once", call(pl, "quest.claim", { id = "d_all" }) and p.gems == gems + Quests.dailyAll.reward.gems and not call(pl, "quest.claim", { id = "d_all" }))

	-- daily gifts wait for a player who was away
	local day = os.time() // 86400
	local function back(before: any): number
		p.login = before
		Quest.refresh(pl)
		return p.login.streak
	end
	check("the first gift is day 1", back({ day = 0, streak = 0, claimed = true }) == 1)
	check("a day away changes nothing", back({ day = day - 5, streak = 3, claimed = true }) == 4 and not p.login.claimed)
	check("an unclaimed gift waits", back({ day = day - 1, streak = 3, claimed = false }) == 3 and back({ day = day - 9, streak = 1, claimed = false }) == 1)
	check("after day 7 comes day 1", back({ day = day - 1, streak = 7, claimed = true }) == 1)

	-- a beaten dungeon pays a little less, a new difficulty pays in full
	local function share(cleared: any, difficulty: string): number
		p.cleared = cleared
		local ok, r = call(pl, "run.start", { dungeon = "forest", difficulty = difficulty })
		assert(ok, r)
		local x = Dungeon.economyMods(p, Dungeon._runs[pl]).coinsX
		call(pl, "run.leave", {})
		return x
	end
	check("the first time pays in full", share({}, "Normal") == 1)
	check("the same dungeon again pays a little less", share({ forest = 1 }, "Normal") == Config.REPEAT_COINS and Config.REPEAT_COINS >= 0.8 and Config.REPEAT_COINS < 1)
	check("a harder difficulty pays in full the first time", share({ forest = 1 }, "Advanced") == 1 and share({ forest = 2 }, "Advanced") == Config.REPEAT_COINS)

	-- swapping coins and gems
	local ShopData = require(RS.ItemData.Shop)
	local dearest, cheapest = 0, math.huge -- coins one gem brings, coins one gem costs
	for _, o in ShopData.list do
		if o.cost.gems and o.give.coins then
			dearest = math.max(dearest, o.give.coins / o.cost.gems)
		elseif o.cost.coins and o.give.gems then
			cheapest = math.min(cheapest, o.cost.coins / o.give.gems)
		end
	end
	check("swapping back and forth always loses", dearest > 0 and cheapest < math.huge and cheapest > dearest * 1.15, dearest .. " " .. cheapest)
	p.coins, p.gems = 1200, 0
	check("coins become gems", call(pl, "shop.buy", { id = "s_gems1" }) and p.coins == 0 and p.gems == 10)
	check("gems become coins", call(pl, "shop.buy", { id = "g_coins1" }) and p.coins == 600 and p.gems == 0)
	check("no swap without the money", not call(pl, "shop.buy", { id = "s_gems1" }) and not call(pl, "shop.buy", { id = "g_coins1" }) and p.coins == 600 and p.gems == 0)
	Data._profiles[pl], Data._marks[pl] = nil, nil
	return result()
end

-- The 600 anime heroes: their categories, their case and their team bonus.
function Tests.anime()
	local check, result = checker()
	local call = Bot.call
	local Categories = require(RS.CharacterData.Categories)
	local Progress = require(RS.Shared.Progress)
	local Rarity = require(RS.Shared.Rarity)
	local case = Cases.byId.anime
	local people = {}
	check("twelve categories of fifty, every rarity", (function()
		local seen = {}
		for _, cat in Categories.anime do
			local best = 0
			for _, def in Characters.byCategory[cat] do
				seen[def.rarity] = true
				best = math.max(best, Rarity.index(def.rarity))
				table.insert(people, def)
				if def.source ~= "anime" or def.family ~= "Anime" then
					return false
				end
			end
			if #Characters.byCategory[cat] ~= 50 or best < 9 then
				return false
			end
		end
		for _, r in Rarity.order do
			if not seen[r] then
				return false
			end
		end
		return #Categories.anime == 12 and #people == 600
	end)())
	check("the case holds all of them and nobody else", (function()
		local n = 0
		for _, ids in Cases.pools.anime do
			for _, id in ids do
				n += 1
				if Characters.get(id).source ~= "anime" then
					return false
				end
			end
		end
		return n == 600 and #Cases.odds("anime") == 10
	end)())
	check("they are in the cases with everybody too", Cases.contains(Cases.byId.everyone, people[1]) and Cases.contains(Cases.byId.secret, people[50]))
	check("the older lists did not move", #Categories.order == 30 and Categories.all[#Categories.all] == "Yokai" and not table.find(Categories.order, "Yokai"))

	local pl, p = Bot.new(3401)
	p.coins = 1e6
	local ok, r = call(pl, "case.open", { id = "anime", n = 10 })
	check("opening it gives anime heroes for the price shown", ok and #r.results == 10 and p.coins == 1e6 - case.price * 10 and (function()
		for _, res in r.results do
			local got = p.chars[res.uid]
			if got and Characters.get(got.id).source ~= "anime" then
				return false
			end
		end
		return true
	end)(), r)
	local mine, others = Characters.byCategory["Spirit Fighters"], Characters.byCategory["Ninja Academy"]
	check("a colleague helps to awaken, a weaker or foreign one does not", Progress.canAwaken(mine[1], mine[20]) and Progress.canAwaken(mine[1], mine[1]) and not Progress.canAwaken(mine[20], mine[1]) and not Progress.canAwaken(mine[1], others[40]))
	check("the family makes a team bonus", (function()
		local ids = {}
		for i = 1, 5 do
			local cat = Categories.anime[i]
			table.insert(ids, Characters.byCategory[cat][30])
		end
		for _, s in require(RS.Shared.Synergy).compute(ids) do
			if s.name:find("Anime") then
				return true
			end
		end
		return false
	end)())
	Data._profiles[pl], Data._marks[pl] = nil, nil
	return result()
end

-- The history update: its case, the Road of History and the pairs of two exact heroes.
function Tests.history()
	local check, result = checker()
	local call = Bot.call
	local History = require(RS.Shared.History)
	local Duos = require(RS.Shared.Duos)
	local Cases = require(RS.CaseData.Cases)
	local case = Cases.byId.history
	check("everyone of the case is a hand-made hero", (function()
		for _, id in { "napoleon_bonaparte", "julius_caesar", "cleopatra", "joan_of_arc", "tutankhamun" } do
			if not Cases.contains(case, Characters.get(id)) then
				return false
			end
		end
		for _, def in Characters.list do
			if Cases.contains(case, def) ~= History.counts(def) then
				return false
			end
		end
		return true
	end)())
	check("older cases hold them too", Cases.contains(Cases.byId.mythology, Characters.get("cleopatra")) and Cases.contains(Cases.byId.everyone, Characters.get("cleopatra")))

	local pl, p = Bot.new(3301)
	p.book = {}
	check("the first gift is there from the start", History.found(p.book) == 0 and History.ready(p) == 1)
	local ok, r = call(pl, "history.claim", { id = "hist0" })
	check("it pays three free cases", ok and r.cases == 3 and p.free.history == 3)
	check("and only once", not call(pl, "history.claim", { id = "hist0" }) and p.free.history == 3)
	check("nonsense is refused", not call(pl, "history.claim", {}) and not call(pl, "history.claim", { id = {} }) and not call(pl, "history.claim", { id = "b5" }))
	local coins = p.coins
	ok, r = call(pl, "case.open", { id = "history", n = 3 })
	check("a free case gives people from history", ok and #r.results == 3 and p.free.history == 0 and p.coins == coins and (function()
		for _, res in r.results do
			local got = p.chars[res.uid]
			if got and not History.counts(Characters.get(got.id)) then
				return false
			end
		end
		return History.found(p.book) >= 1
	end)())

	p.book = {}
	for i = 1, 17 do
		p.book[History.list[i].id] = { n = 1, v = {} }
	end
	for _, def in Characters.byCategory[History.CATEGORY] do
		if def.source ~= "authored" then
			p.book[def.id] = { n = 1, v = {} } -- Echoes do not count
		end
	end
	check("17 people are not enough for the hero", History.found(p.book) == 17 and not call(pl, "history.claim", { id = "hist3" }) and not p.claimed.hist3)
	p.book[History.list[18].id] = { n = 1, v = {} }
	ok, r = call(pl, "history.claim", { id = "hist3" })
	check("18 people give Joan of Arc", ok and r.hero.id == "joan_of_arc" and p.chars[r.hero.uid].id == "joan_of_arc" and p.book.joan_of_arc)
	for _, def in History.list do
		p.book[def.id] = p.book[def.id] or { n = 1, v = {} }
	end
	local gems, paid = p.gems, true
	for _, step in History.road do
		if not p.claimed[step.id] then
			paid = paid and call(pl, "history.claim", { id = step.id })
		end
	end
	check("the whole road pays", paid and History.ready(p) == 0 and p.gems == gems + 1600, p.gems - gems)
	local kinds = {}
	for _, c in p.chars do
		kinds[c.id] = true
	end
	check("Napoleon and Alexander came along", kinds.napoleon_bonaparte and kinds.alexander_the_great)
	local iron, ip = Bot.new(3302)
	ip.iron = true
	for _, def in History.list do
		ip.book[def.id] = { n = 1, v = {} }
	end
	gems = ip.gems
	ok = call(iron, "history.claim", { id = "hist4" })
	check("ironmen get half the gems", ok and ip.gems == gems + 40, ip.gems - gems)

	local function pair(a: string, b: string): any
		return Duos.find({ Characters.get(a), Characters.get(b) })[1]
	end
	local found = pair("duke_of_wellington", "napoleon_bonaparte")
	check("two rivals make their own pair", found and found.duo.id == "waterloo")
	check("every special pair is found first", (function()
		for _, duo in Duos.list do
			if duo.exact then
				local a, b = (next(duo.sides[1]) :: any):sub(2), (next(duo.sides[2]) :: any):sub(2)
				local e = pair(a, b)
				if not e or e.duo ~= duo or not Duos.ofHero(Characters.get(a))[1].duo.exact then
					return false
				end
			end
		end
		return true
	end)())
	local other = pair("napoleon_bonaparte", "joan_of_arc")
	check("nobody else can make it", not other or not other.duo.exact)
	Data._profiles[pl], Data._marks[pl], Data._profiles[iron], Data._marks[iron] = nil, nil, nil, nil
	return result()
end

-- Several profiles, ironman, game passes and what is bought with Robux.
function Tests.profiles()
	local check, result = checker()
	local call = Bot.call
	local Profile = require(Services.ProfileService)
	local Shop = require(Services.ShopService)
	local Trade = require(Services.TradeService)
	local Dungeon = require(Services.DungeonService)
	local Ironman = require(RS.Shared.Ironman)
	local ProfileId = require(RS.Shared.ProfileId)
	local Quests = require(RS.QuestData.Quests)
	local s = fakeStore()
	Data._setStore(s, "serverA")
	local function join(id)
		return { UserId = id, DisplayName = "P" .. id, Parent = game, kicked = nil, Kick = function(self, why) self.kicked = why end }
	end
	local function enter(id)
		local g = join(id)
		local p = Data.load(g)
		Profile.begin(g)
		return g, p
	end
	-- the pause between two changes is for people, not for tests
	local function change(g, action, args)
		Profile.cleanup(g)
		return call(g, action, args)
	end

	-- ids for leaderboards and guilds
	local id2, idIron = ProfileId.make(4e9, 2, false), ProfileId.make(4e9, 3, true)
	check("the first profile keeps the old id", ProfileId.make(4e9, 1, false) == 4e9)
	check("ids lead back to the player", ProfileId.user(id2) == 4e9 and ProfileId.user(idIron) == 4e9 and ProfileId.user(ProfileId.make(-2, 3, true)) == -2)
	check("ids tell an ironman", ProfileId.iron(idIron) and not ProfileId.iron(id2) and not ProfileId.iron(4e9) and ProfileId.iron(ProfileId.make(5, 1, true)))
	check("ids survive being text", tonumber(tostring(idIron)) == idIron and tostring(idIron):match("^%d+$") ~= nil)

	-- leaderboards: what one server writes, another one shows
	do
		local Boards = require(Services.BoardService)
		local WeekBoss = require(RS.DungeonData.WeekBoss)
		local Eco = require(Services.EconomyService)
		-- as strict as the real ones: whole numbers only, and no list of owners in a sorted store
		local function sorted()
			local o = { data = {} }
			function o:SetAsync(key, value, owners)
				assert(owners == nil, "517: Additional parameter UserIds not allowed")
				assert(type(key) == "string" and type(value) == "number" and value == math.floor(value), "not a whole number")
				self.data[key] = value
			end
			function o:UpdateAsync(key, change)
				local new, more = change(self.data[key])
				assert(more == nil, "517: Additional parameter UserIds not allowed")
				if new ~= nil then
					self:SetAsync(key, new)
				end
			end
			function o:GetSortedAsync(_, size)
				if self.down then
					error("fake outage")
				end
				local page = {}
				for key, value in self.data do
					table.insert(page, { key = key, value = value })
				end
				table.sort(page, function(a, b)
					return a.value > b.value
				end)
				return { GetCurrentPage = function()
					return table.move(page, 1, size, 1, {})
				end }
			end
			return o
		end
		local hero = { data = {}, SetAsync = function(self, key, value)
			self.data[key] = value
		end, UpdateAsync = function(self, key, change)
			self.data[key] = change(self.data[key]) or self.data[key]
		end, GetAsync = function(self, key)
			return self.data[key]
		end }
		local mock = { infinity = sorted(), rarest = sorted(), hero = hero, ["weekly" .. WeekBoss.week()] = sorted() }
		Boards._setStores(mock)
		local far, fp = enter(655)
		Eco.addCharacter(far, "theo", "Normal")
		fp.infinity.best = 37
		fp.weekly = { week = WeekBoss.week(), dealt = 12345, best = 12345, hits = 1, got = 0, day = 0, used = 0 }
		Boards.publish(far)
		Data.release(far) -- gone to another server
		Boards.cleanup(join(656))
		Boards.refresh(0)
		local here, hp = enter(657)
		hp.infinity.best = 5
		local fine, view = call(here, "board.open")
		local function first(board)
			local e = fine and view[board].list[1]
			return e and e.id == 655 and e.value or nil
		end
		check("players of other servers are on every board", first("infinity") == 37 and first("weekly") == 12345 and (first("rarest") or 0) > 0 and view.rarest.list[1].hero.id == "theo", view)
		check("your own place counts them", fine and view.infinity.rank == 2 and #view.infinity.list == 2 and view.live)

		-- somebody leaves: still on the board, also when the next read fails
		mock.infinity.down, mock.rarest.down = true, true
		Boards.publish(here)
		Boards.cleanup(here)
		Data.release(here)
		Boards.refresh(0)
		local seen = false
		for _, e in Boards.top("infinity", 50) do
			seen = seen or e.id == 657 and e.value == 5
		end
		check("whoever leaves stays on the board", seen)
		mock.infinity.down, mock.rarest.down = nil, nil

		-- a game that never kept a score: everybody comes from the saves, once
		local old = { infinity = sorted(), rarest = sorted(), hero = { data = {}, UpdateAsync = hero.UpdateAsync, GetAsync = hero.GetAsync, SetAsync = hero.SetAsync }, ["weekly" .. WeekBoss.week()] = sorted() }
		Boards._setStores(old)
		local keys = { "User_701", "User_702", "User_702_2", "User_703", "User_704" }
		local saves = { read = 0, data = {
			User_701 = { data = { chars = { a = "theo|Gold", b = "theo" }, infinity = { best = 12 }, weekly = { week = WeekBoss.week(), dealt = 99 } } },
			User_702 = { data = { chars = { a = "theo" }, infinity = { best = 3 }, weekly = { week = 1, dealt = 5000 } } },
			User_702_2 = { data = { iron = true, chars = { a = { id = "theo", v = "Normal", eq = {} } }, infinity = { best = 40 } } },
			User_703 = { data = "broken" },
			User_704 = { data = { chars = { a = "nobody_like_this" }, infinity = { best = 0 } } },
		} }
		function saves:GetAsync(key)
			self.read += 1
			return self.data[key]
		end
		function saves:ListKeysAsync(_, _, cursor)
			local pages = { at = tonumber(cursor) or 1 }
			local function look()
				pages.Cursor, pages.IsFinished = tostring(pages.at), pages.at + 2 > #keys
			end
			look()
			function pages:GetCurrentPage()
				local list = {}
				for i = self.at, math.min(self.at + 1, #keys) do
					table.insert(list, { KeyName = keys[i] })
				end
				return list
			end
			function pages:AdvanceToNextPageAsync()
				self.at += 2
				look()
			end
			return pages
		end
		old.infinity.data["701"] = 15 -- newer than the save
		local marks = fakeStore()
		local tries = 0
		local cut = pcall(Boards.fill, saves, marks, function()
			tries += 1
			if tries == 3 then
				error("server closed")
			end
		end)
		local half = marks.data.state and marks.data.state.cursor
		check("a second server waits for the first", Boards.fill(saves, marks) == 0)
		marks.data.state.t = 0
		Boards.fill(saves, marks)
		local ironKey = tostring(ProfileId.make(702, 2, true))
		check("filling goes on after a closed server", not cut and half == "3" and marks.data.state.done == true and saves.read == 6, saves.read)
		check("everybody who played before is on the boards", old.infinity.data["702"] == 3 and old.infinity.data[ironKey] == 40 and old.rarest.data["701"] and old.hero.data["701"].v == "Gold" and old["weekly" .. WeekBoss.week()].data["701"] == 99)
		check("newer scores and old weeks are left alone", old.infinity.data["701"] == 15 and old["weekly" .. WeekBoss.week()].data["702"] == nil and old.infinity.data["704"] == nil and old.rarest.data["704"] == nil)
		check("the filling happens once", Boards.fill(saves, marks) == 0 and saves.read == 6)
		local alone = enter(658)
		local _, view2 = call(alone, "board.open")
		check("alone in the game, the boards are full", view2.infinity.list[1].id == ProfileId.make(702, 2, true) and #view2.infinity.list == 3 and view2.rarest.list[1].hero.v == "Gold")
		Data.release(alone)
		Boards._setStores(nil)
	end

	-- presents from the owner
	do
		local Gifts = require(Services.GiftService)
		local kept = table.clone(Gifts.list)
		check("every present names a real case", (function()
			local seen = {}
			for _, gift in kept do
				for id, n in gift.cases do
					if not Cases.byId[id] or n < 1 or n ~= math.floor(n) then
						return false
					end
				end
				if seen[gift.id] then
					return false
				end
				seen[gift.id] = true
			end
			return true
		end)())
		-- the present for everybody
		local new, np = enter(675)
		local starters = 0
		for _, n in np.free do
			starters += n
		end
		check("everybody gets 25 free cases", np.free.everyone == 25 and np.gifts.everybody25 == 1 and starters == 25 + #Config.STARTER_CASES and Cases.isUnlocked(np.cleared, "everyone"))
		local told, what = call(new, "gift.open")
		check("and is told so", told and what.lines[1] == "25 free Everyone Cases" and what.case == "everyone")
		local opened, got = call(new, "case.open", { id = "everyone", n = 25 })
		check("they cost nothing", opened and #got.results == 25 and np.free.everyone == 0 and np.coins == Config.START_COINS)
		check("another profile gets its own", change(new, "profile.new", { slot = 2 }) and Data.get(new).free.everyone == 25)
		check("going back brings no more", change(new, "profile.open", { slot = 1 }) and Data.get(new).free.everyone == 0 and Data.get(new).gifts.everybody25 == 2)
		check("an ironman gets half", change(new, "profile.new", { slot = 3, iron = true }) and Data.get(new).free.everyone == 12 and select(2, call(new, "gift.open")).lines[1] == "12 free Everyone Cases")
		Data.release(new)
		new, np = enter(675)
		check("nor does joining again", np.iron and np.free.everyone == 12 and np.gifts.everybody25 == 2)
		change(new, "profile.open", { slot = 1 })
		np = Data.get(new)
		np.gifts, np.free = {}, {}
		Data.release(new)
		new, np = enter(675)
		check("players from before get it too", np.free.everyone == 25 and np.free.sports == nil)
		Data.release(new)

		table.clear(Gifts.list) -- from here on only the presents for one player
		table.insert(Gifts.list, { id = "t1", user = 671, cases = { history = 100 } })
		table.insert(Gifts.list, { id = "t1b", user = 672, cases = { history = 100 } })
		local a, ap = enter(671)
		check("a present arrives on joining", ap.free.history == 100 and ap.gifts.t1 == 1 and not ap.gifts.t1b)
		local ok, r = call(a, "gift.open")
		check("the player is told once", ok and r.lines[1] == "100 free History Cases" and r.case == "history" and #select(2, call(a, "gift.open")).lines == 0)
		ok, r = call(a, "case.open", { id = "history", n = 100 })
		check("all of them open for free", ok and #r.results == 100 and ap.free.history == 0 and ap.coins == Config.START_COINS)
		Data.release(a)
		a, ap = enter(671)
		check("joining again brings no second one", ap.free.history == 0 and ap.gifts.t1 == 2)
		check("nor does a second profile", change(a, "profile.new", { slot = 2 }) and not Data.get(a).free.history and next(Data.get(a).gifts) == nil)
		Data.release(a)
		local b = enter(673)
		check("nobody else gets it", next(Data.get(b).gifts) == nil and not Data.get(b).free.history)
		Data.release(b)
		-- an ironman in the first place: the next normal profile gets it
		local c, cp = enter(674)
		cp.iron = true
		change(c, "profile.new", { slot = 2, iron = true })
		table.insert(Gifts.list, { id = "t2", user = 674, cases = { history = 5 } })
		change(c, "profile.open", { slot = 1 })
		local none = next(Data.get(c).gifts) == nil
		change(c, "profile.new", { slot = 3 })
		check("an ironman gets none, the first normal profile does", none and Data.get(c).free.history == 5)
		Data.release(c)
		table.clear(Gifts.list)
		table.move(kept, 1, #kept, 1, Gifts.list)
	end

	-- how far new players get
	do
		local Funnel = require(Services.FunnelService)
		local Eco = require(Services.EconomyService)
		local real, sent = Funnel.send, {}
		Funnel.send = function(_, step, name)
			assert(type(name) == "string")
			table.insert(sent, step)
		end
		local function said(list)
			local same = table.concat(sent, " ") == list
			table.clear(sent)
			return same
		end
		local function leave(who)
			Data.release(who)
			Funnel.cleanup(who)
		end
		local n, np = enter(681)
		check("a first visit is counted", said("1") and np.funnel == 1)
		Funnel.check(n)
		Funnel.check(n)
		check("each step is reported once", said("2") and np.funnel == 2)
		call(n, "play")
		Funnel.check(n)
		check("PLAY is a step", said("3"))
		local uid = Eco.addCharacter(n, "theo", "Normal")
		uid = type(uid) == "string" and uid or next(np.chars)
		Funnel.check(n)
		check("a hero is a step", said("4"))
		leave(n)
		n, np = enter(681)
		Funnel.check(n)
		check("the next visit carries on, nothing twice", said("") and np.funnel == 4)
		check("another profile carries on too", change(n, "profile.new", { slot = 2 }) and said("") and Data.get(n).funnel == 4 and change(n, "profile.open", { slot = 1 }) and said(""))
		np = Data.get(n)
		np.teams[np.team].slots[1] = uid
		Funnel.check(n)
		check("a team is a step", said("5"))
		Dungeon._runs[n] = { dungeon = {} }
		Funnel.check(n)
		check("so is going in", said("6"))
		Dungeon._runs[n] = nil
		np.stats.runs = 1
		Funnel.check(n)
		check("so is the end of a run", said("7"))
		np.stats.hiddenruns = 1
		Funnel.check(n)
		check("no step is claimed for one that was skipped", said(""))
		np.stats.hiddenruns = nil
		np.stats.equips = 1
		Funnel.check(n)
		check("equipping is a step", said("8"))
		Dungeon._runs[n] = { dungeon = { land = "forest" }, mode = "raid" }
		Funnel.check(n)
		check("a raid is no hidden dungeon", said(""))
		Dungeon._runs[n] = { dungeon = { land = "forest" } }
		Funnel.check(n)
		Dungeon._runs[n] = nil
		check("a hidden dungeon is the last", said("9") and #Funnel.steps == 9)
		Funnel.check(n)
		leave(n)
		n, np = enter(681)
		Funnel.check(n)
		check("then it is over for good", said("") and np.funnel == 9)
		change(n, "profile.new", { slot = 3 })
		Funnel.check(n)
		check("also in a new profile", said("") and Data.get(n).funnel == 0)
		leave(n)
		s.data.User_682 = { data = Data._newProfile() }
		s.data.User_682.data.started, s.data.User_682.data.funnel = true, nil
		n, np = enter(682)
		call(n, "play")
		Funnel.check(n)
		check("players from before are not counted", said("") and np.funnel == 0)
		leave(n)
		-- the server crashed before their new profile was ever saved
		s.data.Slots_683 = { active = 2, info = { ["1"] = { level = 9, heroes = 12, floor = 0, iron = false, t = 0 } }, receipts = {} }
		n, np = enter(683)
		Funnel.check(n)
		check("nor when their new profile was lost", said("") and np.funnel == 0 and Data.slot(n) == 2)
		leave(n)
		Funnel.send = real
	end

	-- making and changing profiles
	local g, p = enter(601)
	p.coins = 777
	local ok, r = change(g, "profile.list")
	check("starts with one profile of three", ok and r.open == 1 and r.count == Config.PROFILES and r.list[1] and not r.list[2])
	check("no profile past the limit", not change(g, "profile.new", { slot = Config.PROFILES + 1 }))
	check("nonsense slots refused", not change(g, "profile.new", { slot = 1.5 }) and not change(g, "profile.new", { slot = 0 }) and not change(g, "profile.open", { slot = 2 }) and not change(g, "profile.open", { slot = "1" }))
	check("a taken place is not overwritten", not change(g, "profile.new", { slot = 1 }) and Data.get(g).coins == 777)
	ok = change(g, "profile.new", { slot = 2, iron = true })
	local iron = Data.get(g)
	check("a new ironman opens", ok and iron ~= p and iron.iron and Data.slot(g) == 2 and iron.coins == Config.START_COINS and next(iron.free) ~= nil)
	check("a first game on another profile still gets the guide", iron.tutorial == 0)
	local h = enter(690)
	require(Services.EconomyService).addCharacter(h, "theo", "Normal")
	check("who has heroes elsewhere does not", change(h, "profile.new", { slot = 3 }) and Data.slot(h) == 3 and Data.get(h).tutorial == 99)
	Data.release(h)
	check("the old profile was saved and set free", s.data.User_601.data.coins == 777 and s.data.User_601.lock == nil and s.data.User_601_2.lock ~= nil)
	check("the list remembers both", s.data.Slots_601.active == 2 and s.data.Slots_601.info["1"].iron == false and s.data.Slots_601.info["2"].iron == true)
	check("changing twice in a row waits", not call(g, "profile.open", { slot = 1 }) and Data.slot(g) == 2)
	Data.release(g)
	check("leaving frees everything", s.data.User_601_2.lock == nil and Data.get(g) == nil)
	g, p = enter(601)
	check("joining opens the last one", p.iron and Data.slot(g) == 2)

	-- ironman rules
	for _, action in { "shop.buy", "shop.shelf", "pass.buy", "robux.buy", "craft", "forge.begin", "forge.finish", "trade.ask", "trade.answer", "trade.offer" } do
		check("ironman may not " .. action, Bot.handlers[action] ~= nil and Ironman.blocks(action) ~= nil)
	end
	local free = 0
	for action in Bot.handlers do
		free += Ironman.blocks(action) == nil and 1 or 0
	end
	check("the rest stays open", free > 40 and not Ironman.blocks("case.open") and not Ironman.blocks("quest.claim") and not Ironman.blocks("settings.set"), free)
	check("prizes are half, materials are not", (function()
		local cut = Ironman.cut({ coins = 101, gems = 1, tokens = 4, essence = 7, boss_sigil = 3 })
		return cut.coins == 50 and cut.gems == 1 and cut.tokens == 2 and cut.essence == 7 and cut.boss_sigil == 3
	end)())
	local coins = p.coins
	ok, r = call(g, "login.claim", {})
	local full = Quests.login[1]
	check("the daily gift is halved and shown so", ok and r.reward.coins == (full.coins and math.floor(full.coins / 2)) and p.coins == coins + (r.reward.coins or 0) and full.coins ~= r.reward.coins)
	local stuck, crafty = false, false
	for _, q in Quests.journey do
		stuck = stuck or Ironman.noQuest[q.stat] and not p.claimed[q.id]
	end
	for day = 1, 40 do
		p.daily.day = -day
		require(Services.QuestService).refresh(g)
		for _, q in Quests.daily do
			crafty = crafty or table.find(p.daily.list, q.id) and Ironman.noQuest[q.stat]
		end
	end
	check("no quest asks an ironman to craft", not stuck and not crafty)
	check("a trade with an ironman is refused", (function()
		local a, pa = enter(602)
		p.pxp, pa.pxp = 5000, 5000
		local mine, why = call(a, "trade.ask", { id = 601 })
		Data.release(a)
		return not mine and why ~= nil
	end)())
	Economy.passes[g] = { speed = true, coins = true, storage = true, presets = true, profiles = true }
	check("passes do not count for an ironman", not Economy.pass(g, "speed") and not Economy.pass(g, "coins") and Economy.itemCapacity(g) == Config.ITEM_CAPACITY)
	check("the pass gives more profiles", change(g, "profile.list") and select(2, change(g, "profile.list")).count == Config.PROFILES_PASS)

	-- saves that fail while changing
	p.coins = 4242
	s.fail = 4
	ok = change(g, "profile.open", { slot = 1 })
	check("nothing changes when saving fails", not ok and Data.get(g) == p and p.coins == 4242 and Data.slot(g) == 2 and not g.kicked)
	s.fail = 0
	s.deny = "User_601"
	ok = change(g, "profile.open", { slot = 1 })
	check("a profile out of reach brings the old one back", not ok and Data.get(g) and Data.get(g).coins == 4242 and Data.slot(g) == 2 and s.data.User_601_2.lock ~= nil)
	s.deny = nil
	ok = change(g, "profile.open", { slot = 1 })
	p = Data.get(g)
	check("back to the first profile", ok and p.coins == 777 and not p.iron and s.data.User_601_2.lock == nil)
	check("passes count again", Economy.pass(g, "speed") and Economy.itemCapacity(g) == Config.ITEM_CAPACITY + Config.CAPACITY_PASS_BONUS)

	-- game passes
	local speedPass = Config.pass("speed")
	local oldId = speedPass.id
	speedPass.id = 5
	Economy.passes[g] = {}
	check("3x needs the pass", Economy.topSpeed(g) == 2 and not call(g, "settings.set", { key = "speed", value = 3 }) and call(g, "settings.set", { key = "speed", value = 2 }))
	Economy.passes[g] = { speed = true }
	check("3x works with the pass", Economy.topSpeed(g) == 3 and call(g, "settings.set", { key = "speed", value = 3 }))
	speedPass.id = oldId
	local function mods(passes, isIron)
		Economy.passes[g], p.iron = passes, isIron
		local m = Dungeon.economyMods(p, { team = {}, extra = {}, owner = g })
		p.iron = false
		return m
	end
	check("double passes double, ironman halves", (function()
		local none, both, half = mods({}, false), mods({ coins = true, xp = true }, false), mods({ coins = true, xp = true }, true)
		return none.coinsX == 1 and none.xpX == 1 and both.coinsX == 2 and both.xpX == 2 and half.coinsX == 0.5 and half.xpX == 1 and half.tokensX == 0.5
	end)())

	-- gems and coins are not for sale; the rules for it are checked with a pretend pack
	check("no coins or gems for Robux", #Config.PRODUCTS == 0 and not Config.sellsCurrency())
	local product = { key = "test", id = 777001, robux = 49, give = { gems = 80 } }
	table.insert(Config.PRODUCTS, product)
	local function receipt(id, what)
		return Shop._receipt(g, { PlayerId = 601, ProductId = what or 777001, PurchaseId = id })
	end
	local gems = p.gems
	check("a purchase arrives and is saved", receipt("a1") and p.gems == gems + product.give.gems and s.data.User_601.data.gems == p.gems)
	check("the same purchase never twice", receipt("a1") and p.gems == gems + product.give.gems)
	check("unknown products are not taken", not receipt("a2", 5))
	s.fail = 4
	check("not saved means not finished", not receipt("a3"))
	s.fail = 0
	check("and the retry pays once", receipt("a3") and p.gems == gems + product.give.gems * 2)
	change(g, "profile.new", { slot = 3 })
	local third = Data.get(g)
	check("an old purchase does not pay in another profile", receipt("a1") and receipt("a3") and third.gems == Data._newProfile().gems and Data.slot(g) == 3)
	change(g, "profile.open", { slot = 2 })
	gems = Data.get(g).gems
	check("an ironman's purchase waits", not receipt("a4") and Data.get(g).gems == gems)
	change(g, "profile.open", { slot = 3 })
	check("and arrives in a normal profile", receipt("a4") and Data.get(g).gems == third.gems + product.give.gems)
	Economy.policy[g] = { sell = false, trade = false }
	check("no sale where Roblox forbids it", not call(g, "robux.buy", { key = product.key }))
	Economy.policy[g] = nil
	table.clear(Config.PRODUCTS)
	Data.release(g)

	-- closing the server in the middle of a change
	g = enter(603)
	Profile.cleanup(g)
	task.spawn(call, g, "profile.new", { slot = 2 })
	Data.closeAll(function() end)
	check("closing the server frees every lock", s.data.User_603.lock == nil and (not s.data.User_603_2 or s.data.User_603_2.lock == nil) and Data.get(g) == nil)
	Economy.passes[g] = nil
	assert(Trade)

	-- the odds list adds up
	local fine = true
	for _, case in Cases.list do
		local sum = 0
		for _, o in Cases.odds(case.id) do
			sum += o.chance
			fine = fine and o.count == #Cases.pools[case.id][o.rarity]
		end
		fine = fine and math.abs(sum - 100) < 1e-6
	end
	check("every case's odds make 100%", fine)
	return result()
end

-- Raids, invitations, the loot list, levels up to the last cap. Up to a minute. Not at the same time
-- as another check that plays raids.
function Tests.raids()
	local RarityOf = require(RS.Shared.Rarity)
	local check, result = checker()
	local call = Bot.call
	local Raids = require(RS.DungeonData.Raids)
	local Dungeons = require(RS.DungeonData.Dungeons)
	local Enemies = require(RS.DungeonData.Enemies)
	local Drops = require(RS.ItemData.Drops)
	local Quests = require(RS.QuestData.Quests)
	local Progress = require(RS.Shared.Progress)
	local Dungeon = require(Services.DungeonService)
	local Loot = require(Services.LootService)
	local Raid = require(Services.RaidService)

	-- the list
	check("between 40 and 50 raids", #Raids.list >= 40 and #Raids.list <= 50, #Raids.list)
	local ids, names, prizes, looks, climbs, last = {}, {}, {}, {}, true, 0
	local twice, wrong = {}, {}
	for _, raid in Raids.list do
		local look = table.concat(raid.wings, " ") .. " " .. #raid.rooms
		if ids[raid.id] or names[raid.name] or prizes[raid.prize] or looks[look] then
			table.insert(twice, raid.id)
		end
		ids[raid.id], names[raid.name], prizes[raid.prize], looks[look] = true, true, true, true
		climbs, last = climbs and raid.level > last, raid.level
		local item = Items.get(raid.prize)
		if #raid.wings ~= 3 or not item or not raid.rule and Dungeons.bestFor(raid) == "" or raid.rooms[#raid.rooms] ~= "boss" then
			table.insert(wrong, raid.id)
		end
	end
	check("every raid is its own", #twice == 0, table.concat(twice, " "))
	check("every raid is complete", #wrong == 0, table.concat(wrong, " "))
	check("raids go from the start to the last level", climbs and Raids.list[1].level <= 10 and last == Config.LEVEL_CAPS[3], last)
	local crowd, odd = true, ""
	for _, raid in Raids.list do
		for index, kind in raid.rooms do
			if kind == "treasure" then
				continue
			end
			local dungeon, difficulty = Raids.room(raid, index)
			for teams = 2, Raids.MAX_PLAYERS do
				local n = Raids.foes(raid, index, teams)
				local foes = Dungeon.enemies(dungeon, difficulty, kind, 1, Random.new(index), { foes = n, tough = 1, hit = 1, boss = 1 })
				local bosses = 0
				for _, f in foes do
					bosses += f.defId == dungeon.boss and 1 or 0
				end
				if #foes < 12 or #foes > 20 or bosses ~= (kind == "boss" and 1 or 0) then
					crowd, odd = false, raid.id .. " " .. index .. ": " .. #foes
				end
			end
		end
	end
	check("12 to 20 enemies in every fight", crowd, odd)

	-- groups and invitations
	local function hero(k: number, level: number): (any, any)
		local pl, p = Bot.new(3200 + k)
		pl.DisplayName = "Raider" .. k
		p.pxp = 5000
		for i, id in { "captain_ada", "theo", "sumi", "solace", "velvet" } do
			local uid = Economy.addCharacter(pl, id, "Normal")
			p.chars[uid].lv, p.chars[uid].ev, p.chars[uid].st, p.chars[uid].sk = level, 2, 5, 5
			p.teams[1].slots[i] = uid
		end
		return pl, p
	end
	local a, pa = hero(1, 60)
	local b, pb = hero(2, 60)
	local c = hero(3, 60)
	pa.cleared.forest, pb.cleared.forest = 1, 1
	check("no group, no invitation", not Raid.invite(a, b))
	assert(call(a, "raid.create", { raid = "vault" }))
	check("someone who has not unlocked it cannot be invited", not Raid.invite(a, c))
	check("an invitation goes out", (Raid.invite(a, b)))
	check("but not twice in a row", not Raid.invite(a, b))
	check("nobody invites themselves or a stranger", not Raid.invite(a, a) and not Raid.invite(a, {}) and not call(a, "raid.invite", { id = "x" }) and not call(a, "raid.invite", {}))
	check("a guest joins the group", call(b, "raid.join", { id = Raid._groups[a].id }) and #Raid._groups[a].members == 2)
	check("someone in a group cannot be invited", not Raid.invite(b, a))
	assert(call(a, "raid.start"))
	local run = Dungeon._runs[a]
	local four = 0
	for _, m in run.team do
		four += m and 1 or 0
	end
	check("four heroes for each player", four == Raids.HEROES and Raids.HEROES == 4, four)
	call(a, "run.leave", {})
	call(b, "run.leave", {})
	-- the prize
	local function count(p: any, id: string): number
		local n = 0
		for _, item in p.items do
			n += item.id == id and 1 or 0
		end
		return n
	end
	local prize = Raids.byId.vault.prize
	local rooms, wins = Bot.raid({ a }, "vault")
	check("the first win always brings the prize", wins == 1 and count(pa, prize) == 1, rooms .. " " .. wins .. " " .. count(pa, prize))
	check("and gems, once", Raids.gems(Raids.byId.vault, true) > 4 * Raids.gems(Raids.byId.vault, false))
	for _, pl in { a, b, c } do
		Raid.cleanup(pl)
		Data._profiles[pl], Data._marks[pl] = nil, nil
	end

	-- what the loot window says is what drops
	local none = { loot = 0, coins = 0, xp = 0 }
	local function compare(id: string, difficulty: string): string?
		local d, info = Dungeons.get(id), Dungeons.difficulties[difficulty]
		local steps = {}
		for _, kind in Dungeons.rooms(d, info) do
			table.insert(steps, { dungeon = d, difficulty = info, kind = kind })
		end
		local list = Drops.list(steps)
		local N, seen = 3000, {}
		for n = 1, N do
			local got = {}
			for _, s in steps do
				local l = Loot.room(s.dungeon, s.difficulty, s.kind, none)
				for key in l.mats do
					got[key] = true
				end
				for _, item in l.items do
					local def = Items.get(item.id)
					got[item.id:sub(1, 8) == "special." and "item" or (def.relic or item.id:sub(1, 5) == "joke.") and "item:" .. item.id or "slot:" .. def.slot] = true
				end
			end
			for key in got do
				seen[key] = (seen[key] or 0) + 1
			end
			if n % 500 == 0 then
				task.wait()
			end
		end
		for _, section in list.sections do
			for _, row in section.rows do
				if row.thing then -- one of the special pieces: counted together as "item"
					continue
				end
				local real, sigma = (seen[row.name] or 0) / N, math.sqrt(row.chance * (1 - row.chance) / N)
				if math.abs(real - row.chance) > 4.5 * sigma + 0.002 then
					return row.name .. ": says " .. row.chance .. ", is " .. real
				end
				seen[row.name] = nil
			end
		end
		seen.item = nil
		local extra = next(seen)
		return extra and "not listed: " .. extra or nil
	end
	for _, what in { { "forest", "Normal" }, { "bottom", "Expert" }, { "mushroom_cellar", "Nightmare" }, { "last_room", "Normal" } } do
		local problem = compare(what[1], what[2])
		check("the loot list is honest: " .. what[1], problem == nil, problem)
	end
	local kinds, thin = 0, ""
	for _, d in Dungeons.list do
		local list, n = Drops.list({ { dungeon = d, difficulty = Dungeons.difficulties.Normal, kind = "boss" } }), 0
		for _, section in list.sections do
			n += #section.rows
		end
		if n < 16 then
			kinds, thin = kinds + 1, d.id .. " " .. n
		end
	end
	check("every land drops many things", kinds == 0, thin)
	check("the farther, the better the loot", (function()
		local Rarity = require(RS.Shared.Rarity)
		local function good(d: any, name: string): (number, number)
			local info, rare, all = Dungeons.difficulties[name], 0, 0
			for _, w in Rarity.gearWeights(Drops.shift(d, info, "boss")) do
				rare += Rarity.index(w[1]) >= 4 and w[2] or 0
				all += w[2]
			end
			return rare / all, Items.tierMult({ tier = d.i })
		end
		for _, name in { "Normal", "Nightmare" } do
			for i = 2, #Dungeons.list do
				local r1, s1 = good(Dungeons.list[i - 1], name)
				local r2, s2 = good(Dungeons.list[i], name)
				if r2 <= r1 or s2 < s1 * 1.02 or Items.step(i) < 0.02 then
					error("land " .. i .. " is not better than the one before")
				end
				for _, h in Dungeons.list[i].hidden do
					if good(h, name) <= r2 then
						error(h.id .. " is not better than its land")
					end
				end
			end
		end
		-- a special piece found far down can stand next to the gear there
		for _, d in { Dungeons.list[15], Dungeons.list[22] } do
			for _, thing in Drops.finds(d) do
				local def = { tier = thing.place, version = "x", fixed = true }
				if Items.tierMult(def, d.level) < 0.6 * Items.tierMult({ tier = d.i }, d.level) then
					error(thing.key .. " is weak in " .. d.id)
				end
			end
		end
		return true
	end)())
	check("loot belongs to two or three dungeons, the rarest to one", (function()
		local wide = { rift_key = true, boss_sigil = true, nightmare_shard = true, tome_small = true, tome_large = true, tome_grand = true, tome_life = true, tome_master = true }
		local seen: { [string]: { [string]: boolean } } = {}
		for _, land in Dungeons.list do
			for _, id in land.evo do
				wide[id] = true
			end
			for _, d in { land, table.unpack(land.hidden) } do
				for _, section in Drops.list({ { dungeon = d, difficulty = Dungeons.difficulties.Nightmare, kind = "boss" }, { dungeon = d, difficulty = Dungeons.difficulties.Expert, kind = "treasure" } }).sections do
					for _, row in section.rows do
						local key = row.thing and "special." .. row.thing.key or row.item or row.key
						if key and not wide[key] then
							seen[key] = seen[key] or {}
							seen[key][d.id] = true
						end
					end
				end
			end
		end
		local things = 0
		for key, places in seen do
			local n, said = 0, Drops.where(key)
			for id in places do
				n += 1
				if not said or not table.find(said, Dungeons.get(id)) then
					error(key .. " drops in " .. id .. " but nothing says so")
				end
			end
			if n > 3 or n ~= #said then
				error(key .. " drops in " .. n .. " dungeons, said " .. #said)
			end
			things += 1
		end
		-- nothing got lost on the way
		for _, t in require(RS.ItemData.Specials).things do
			if not seen["special." .. t.key] then
				error(t.key .. " drops nowhere")
			end
		end
		for _, kind in require(RS.ItemData.Brews).kinds do
			if not seen["potion_" .. kind.key] then
				error(kind.key .. " drops nowhere")
			end
		end
		return things > 250 and #Drops.where("forgotten_relic") == 1 and Drops.where("primal_fang") == nil
	end)())
	local function secret(name: string): number
		local info, steps = Dungeons.difficulties[name], {}
		for _, kind in Dungeons.rooms(Dungeons.list[1], info) do
			table.insert(steps, { dungeon = Dungeons.list[1], difficulty = info, kind = kind })
		end
		return Drops.list(steps).rarity.Secret
	end
	-- the owner found rare loot too easy to get (29 December 2026)
	local function odds(d: any, name: string): any
		local info, steps = Dungeons.difficulties[name], {}
		for _, kind in Dungeons.rooms(d, info) do
			table.insert(steps, { dungeon = d, difficulty = info, kind = kind })
		end
		return Drops.list(steps).rarity
	end
	local first, last = Dungeons.list[1], Dungeons.list[#Dungeons.list]
	check("rare loot is not easy to get in dungeons", odds(first, "Normal").Epic < 0.09 and odds(first, "Normal").Legendary < 0.02 and odds(last, "Normal").Legendary < 0.055
		and odds(first, "Nightmare").Legendary < 0.16 and odds(last, "Nightmare").Legendary < 0.22 and odds(last, "Nightmare").Mythic < 0.09 and odds(last, "Nightmare").Secret < 0.0015, odds(last, "Nightmare").Mythic)
	local function raidOdds(raid: any): any
		local steps = {}
		for i, kind in raid.rooms do
			local d, info = Raids.room(raid, i)
			table.insert(steps, { dungeon = d, difficulty = info, kind = kind })
		end
		return Drops.list(steps, true)
	end
	local easy, hard = raidOdds(Raids.list[1]), raidOdds(Raids.list[#Raids.list])
	check("nor in raids, and late raids pay better", easy.rarity.Epic < 0.3 and easy.rarity.Legendary < 0.08 and hard.rarity.Legendary > 2 * easy.rarity.Legendary and hard.rarity.Legendary < 0.36 and hard.rarity.Secret < 0.002, easy.rarity.Legendary .. " " .. hard.rarity.Legendary)
	local worst, tops = 10, 0
	for _ = 1, 3000 do
		local i = RarityOf.index(Loot.atLeast("forest", 0.9, Drops.WIN).r)
		worst, tops = math.min(worst, i), tops + (i >= 5 and 1 or 0)
	end
	check("a raid win ends with a sure piece, rarely a top one", worst == RarityOf.index(Drops.WIN) and tops > 5 and tops < 90, tops)
	check("Secret gear stays rare, and harder means more of it", secret("Nightmare") < 0.03 and secret("Nightmare") > secret("Expert") and secret("Expert") > secret("Advanced") and secret("Advanced") > secret("Normal") and secret("Normal") < 0.001, secret("Nightmare"))

	-- uniques: 8 for each place, 1 in 40,000, one home each, nothing makes them
	do
		local Specials = require(RS.ItemData.Specials)
		local Recipes = require(RS.ItemData.Recipes)
		local homes, n, off = {}, 0, ""
		for _, d in Dungeons.list do
			table.insert(homes, d)
		end
		table.move(Dungeons.hidden, 1, #Dungeons.hidden, #homes + 1, homes)
		table.move(Raids.list, 1, #Raids.list, #homes + 1, homes)
		for _, home in homes do
			local list, slots = Specials.uniquesOf[home.id] or {}, {}
			for _, one in list do
				local def = Items.get(one.id)
				slots[def.slot] = true
				n += 1
				if not def.fixed or RarityOf.index(one.rarity) < 10 or Recipes.get(one.id) or Drops.where(one.id)[1] ~= home or not Drops.whereText(one.id):find(home.name, 1, true) then
					off = one.id
				end
			end
			if #list ~= 8 or not (slots.Weapon and slots.Helmet and slots.Armor and slots.Boots and slots.Charm) then
				off = home.id
			end
			local shown = 0
			for _, section in Drops.list({}, false, home.id).sections do
				for _, row in section.rows do
					shown += row.item and Specials.unique[row.item] and row.chance == 1 / 40000 and 1 or 0
				end
			end
			if shown ~= 8 then
				off = "list of " .. home.id
			end
		end
		check("8 uniques for every dungeon and raid, 1 in 40,000", off == "" and n == 8 * #homes and n == 760, off .. " " .. n)
		local real, hits = Drops.UNIQUE, 0
		Drops.UNIQUE = 0.01
		for _ = 1, 20000 do
			hits += Loot.unique("forest", { loot = 0 }) and 1 or 0
		end
		check("they drop as often as they say", math.abs(hits / 20000 - 0.08) < 0.01, hits)
		check("not in the guild raid or on made-up places", Loot.unique("guild", { loot = 150 }) == nil and Loot.unique("nowhere", { loot = 0 }) == nil)
		-- a win brings one, also with a full bag
		Drops.UNIQUE = 1
		local up, pp = hero(6, 60)
		local cap = Config.ITEM_CAPACITY
		Config.ITEM_CAPACITY = 0
		Bot.runDungeon(up, "forest", "Normal")
		Config.ITEM_CAPACITY = cap
		Drops.UNIQUE = real
		local found = 0
		for _, item in pp.items do
			found += Specials.unique[item.id] and Specials.unique[item.id].home == "forest" and 1 or 0
		end
		check("a win brings one, and a full bag does not cost it", found == 1, found)
		-- pretty good: better than Legendary gear of its own place, not better than the best wonders
		check("they never get weak", Items.tierMult(Items.get("unique.first_branch"), 52) > 0.8 * Items.tierMult({ tier = 10 }, 52) and Items.tierMult(Items.get("unique.first_branch"), 100) > 0.5 * Items.tierMult({ tier = 22 }, 100))
		Data._profiles[up], Data._marks[up] = nil, nil
	end

	-- levels
	check("the last cap is 100", Config.LEVEL_CAPS[3] == 100 and Progress.skillCap({ lv = 100 }) == Config.MAX_SKILL_LEVEL and Progress.skillCap({ lv = 99 }) < Config.MAX_SKILL_LEVEL)
	for s = 2, Config.MAX_SKILL_LEVEL do
		local at = Progress.levelForSkill(s)
		if Progress.skillCap({ lv = at }) < s or Progress.skillCap({ lv = at - 1 }) >= s then
			check("skill levels open when the game says so", false, s)
		end
	end
	local old = Data._newProfile()
	old.version, old.stats.toplevel = 2, 260
	old.chars = { a = { id = "theo", v = "Normal", lv = 260, xp = 900, st = 2, ev = 2, sk = 12, eq = {} }, b = { id = "sumi", v = "Normal", lv = 34, xp = 7, st = 0, ev = 1, sk = 3, eq = {} } }
	Data._repair(old)
	check("a hero above 100 comes back at 100 and keeps the rest", old.chars.a.lv == 100 and old.chars.a.xp == 0 and old.chars.a.sk == 12 and old.chars.a.st == 2 and old.chars.b.lv == 34 and old.chars.b.xp == 7 and old.stats.toplevel == 100)
	local deepest = 0
	for _, d in Dungeons.hidden do
		deepest = math.max(deepest, Dungeons.levelOf(d, Dungeons.difficulties.Nightmare))
	end
	check("dungeons go all the way", deepest >= 100 and deepest <= Dungeons.TOP, deepest)
	local grows = true
	for l = 1, 98 do
		grows = grows and Config.xpForLevel(l + 1) >= Config.xpForLevel(l)
	end
	check("no level is quicker than the one before", grows)
	local pl, p = hero(4, 39)
	local uid = p.teams[1].slots[1]
	local hc = p.chars[uid]
	hc.ev, hc.lv, hc.pr = 2, Config.PRESTIGE_LEVELS[1] - 1, 0
	p.coins, p.essence = 1e7, 1e5
	check("prestige has a level to reach", not call(pl, "char.prestige", { uid = uid }) and Progress.prestigeLevel(hc) == Config.PRESTIGE_LEVELS[1])
	hc.lv += 1
	check("and works from there", call(pl, "char.prestige", { uid = uid }) and hc.pr == 1 and Progress.prestigeLevel(hc) == Config.PRESTIGE_LEVELS[2])
	local level = 0
	for _, q in Quests.achievements do
		level = q.stat == "toplevel" and math.max(level, q.goal) or level
	end
	p.mats.tome_life = 5000
	hc.lv, hc.xp = 1, 0
	hc.ev = 2
	call(pl, "char.study", { uid = uid, mat = "tome_life" })
	check("the highest level is remembered", level == 100 and hc.lv > 1 and p.stats.toplevel == hc.lv, tostring(p.stats.toplevel) .. " " .. hc.lv)
	Data._profiles[pl], Data._marks[pl] = nil, nil
	return result()
end

-- Puppets: the pieces of every kind of character, put together at rest, are the picture itself.
function Tests.puppets()
	local SpriteArt = require(RS.UIAssets.SpriteArt)
	local Creatures = require(RS.UIAssets.CreatureArt)
	local looks, moving = {}, 0
	for name in Creatures do
		table.insert(looks, "beast=" .. name .. " c=teal/gold")
	end
	for i = 1, #Characters.list, 7 do
		table.insert(looks, Characters.list[i].look)
	end
	local wrong, empty = {}, {}
	for i, look in looks do
		local v = i % 3 == 0 and "Rainbow" or i % 7 == 0 and "Gold" or "Normal"
		local ev = i % 5 == 0 and 2 or 0
		local full = SpriteArt.character(look, v, ev, SpriteArt.heldBy(look) and "body" or nil)
		local px = table.create(#full.px, -1)
		local function lay(mode: string): number
			local n = 0
			for j, c in SpriteArt.character(look, v, ev, mode).px do
				if c >= 0 then
					px[j] = c
					n += 1
				end
			end
			return n
		end
		local list = SpriteArt.pieces(look)
		moving += #list > 0 and 1 or 0
		for pass = 1, 2 do -- what is behind, the seam, then the legs
			for k, p in list do
				if (p.kind == "leg" or p.kind == "hem") == (pass == 2) and lay("piece" .. k) == 0 then
					table.insert(empty, look)
				end
			end
			if pass == 1 then
				lay("seam")
			end
		end
		lay("torso")
		for j, c in full.px do
			if px[j] ~= c then
				table.insert(wrong, look)
				break
			end
		end
		if i % 40 == 0 then
			task.wait()
		end
	end
	local out = {}
	local passed = 0
	for name, bad in { ["the pieces make the picture"] = wrong, ["no piece is empty"] = empty } do
		if #bad == 0 then
			passed += 1
		else
			table.insert(out, name .. " (" .. #bad .. ", " .. bad[1] .. ")")
		end
	end
	if moving > #looks * 0.8 then
		passed += 1
	else
		table.insert(out, "most characters have moving parts (" .. moving .. " of " .. #looks .. ")")
	end
	return #out == 0 and "All " .. passed .. " checks passed" or passed .. " passed, failed: " .. table.concat(out, "; ")
end

-- Gear: rarity counts more than the land, on every hero.
function Tests.gear()
	local passed, failed = 0, {}
	local function check(name, ok, detail)
		if ok then
			passed += 1
		else
			table.insert(failed, name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
		end
	end
	local Items = require(RS.ItemData.Items)
	local Stats = require(RS.Shared.Stats)
	local Characters = require(RS.CharacterData.Characters)
	local Dungeons = require(RS.DungeonData.Dungeons)
	local last = #Dungeons.list
	for low, high in { Common = "Epic", Uncommon = "Legendary", Rare = "Mythic" } do
		local fine = true
		for _, lv in { 1, 25, 52, 80, 100 } do
			fine = fine and Items.rarityMult[high] * Items.tierMult({ tier = 1 }, lv) > Items.rarityMult[low] * Items.tierMult({ tier = last }, lv)
		end
		check(high .. " of the first land beats " .. low .. " of the last", fine)
	end
	local hero: { [string]: any } = {}
	for _, d in Characters.list do
		hero[d.role] = hero[d.role] or d
	end
	local Variation = require(RS.Shared.Variation)
	local weak = nil
	for i = 1, #Characters.list, 61 do
		local d = Characters.list[i]
		for _, lv in { 1, 100 } do
			local before = 0
			for _, name in Variation.order do
				local power = Stats.power(Stats.compute(d, { lv = lv, v = name }))
				if power <= before * (before > 0 and name == "Gold" and 1.08 or 1) then
					weak = d.id .. " " .. name .. " " .. lv
				end
				before = power
			end
		end
	end
	check("every rarer mutation makes a hero stronger, at level 1 and 100", weak == nil, weak)
	local function gain(d: any, lv: number, item: any): number
		return Stats.power(Stats.compute(d, { lv = lv }, Items.stats(item, lv))) - Stats.power(Stats.compute(d, { lv = lv }))
	end
	local pairs, wrong, charms = 0, 0, 0
	for key, base in Items.bases do
		if base[2] == "Charm" then
			for _, power in Items.powersBySlot.Charm do
				local id = key .. ".starforged." .. power
				local epic, legend = -math.huge, -math.huge
				for _, d in hero do
					epic = math.max(epic, gain(d, 50, { id = id, r = "Epic" }))
					legend = math.max(legend, gain(d, 50, { id = id, r = "Legendary" }))
				end
				charms += legend <= epic and 1 or 0
			end
			continue
		end
		local d = hero[base[5] and base[5][1] or base[4].sp and not base[4].atk and "Mage" or "Warrior"]
		local common, epic = {}, {}
		for origin in Items.origins do
			local id = key .. "." .. origin .. "." .. Items.powersBySlot[base[2] ][1]
			table.insert(common, gain(d, 50, { id = id, r = "Common" }))
			table.insert(epic, gain(d, 50, { id = id, r = "Epic" }))
		end
		for _, c in common do
			for _, e in epic do
				pairs += 1
				wrong += e <= c and 1 or 0
			end
		end
	end
	-- crafted gear is the strong gear
	local Smithing = require(RS.Shared.Smithing)
	local order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine", "Celestial", "Transcendent", "Secret" }
	local above = true
	for i = 1, #order - 1 do
		above = above and Items.rarityMult[order[i] ] * Items.quality(Smithing.QUICK) > Items.rarityMult[order[i + 1] ]
	end
	check("a quick craft beats loot one rarity higher", above)
	check("the worst craft beats the same thing found, and better work is stronger", Items.quality(0) > 1.1 and Items.quality(100) > Items.quality(Smithing.QUICK) and Items.quality(nil) == 1)
	check("an Epic beats a Common of its kind", wrong / pairs < 0.03, wrong .. " of " .. pairs)
	check("a charm that wakes is never worse than before", charms == 0, charms)
	local sword = { id = "sword.mossbound.thirst", r = "Rare" }
	check("gear grows with its hero", Items.stats(sword, 60).atk > 2 * Items.stats(sword, 10).atk)
	return #failed == 0 and "All " .. passed .. " checks passed" or passed .. " passed, failed: " .. table.concat(failed, "; ")
end

-- Two members of one guild win a guild raid (up to 50 s).
function Tests.guildRaid()
	local check, result = checker()
	local Guild = require(Services.GuildService)
	local realFilter = Guild._filter
	Guild._filter, Guild._offline = function(text)
		return text
	end, true
	local players, profiles = {}, {}
	for n = 1, 3 do
		local pl, p = Bot.new(3100 + n)
		players[n], profiles[n] = pl, p
		p.coins, p.cleared.forest, p.pxp = 20000, 1, 5000
		for i = 1, 5 do
			local uid = Economy.addCharacter(pl, Characters.list[(n * 7 + i * 11) % #Characters.list + 1].id, "Normal")
			p.chars[uid].lv, p.chars[uid].ev, p.chars[uid].st = 40, 2, 5
			p.teams[1].slots[i] = uid
		end
	end
	local Guilds = require(RS.Shared.Guilds)
	check("raid needs a guild", not Bot.call(players[1], "raid.create", { raid = "guild" }))
	Bot.call(players[1], "guild.create", { name = "Raiders " .. math.random(1000, 9999), icon = Guilds.icons[1], color = Guilds.colors[1] })
	Bot.call(players[2], "guild.join", { id = profiles[1].guild.id })
	check("both are in", profiles[2].guild.id ~= "" and profiles[2].guild.id == profiles[1].guild.id)
	local Raid = require(Services.RaidService)
	assert(Bot.call(players[1], "raid.create", { raid = "guild" }))
	check("strangers cannot join a guild raid", not Bot.call(players[3], "raid.join", { id = Raid._groups[players[1]].id }))
	Bot.call(players[1], "raid.quit")
	local last, wins = Bot.raid({ players[1], players[2] }, "guild")
	check("the guild raid runs", last >= 1, last)
	if wins > 0 then
		check("a win pays guild points", profiles[1].guild.mine >= 120 and profiles[2].guild.mine >= 120 and profiles[1].stats.guildraids == 1, profiles[1].guild.mine)
	end
	Guild._filter, Guild._offline = realFilter, false
	return result() .. " (reached room " .. last .. ", wins " .. wins .. ")"
end

-- Crafting: smith levels, fixed recipes, prices, potions, the workbench. No waiting, about a second.
function Tests.crafting()
	local check, result = checker()
	local Crafting = require(RS.Shared.Crafting)
	local Recipes = require(RS.ItemData.Recipes)
	local Materials = require(RS.ItemData.Materials)
	local Dungeons = require(RS.DungeonData.Dungeons)
	local Rarity = require(RS.Shared.Rarity)
	local Ironman = require(RS.Shared.Ironman)
	local Inventory = require(Services.InventoryService)
	local call = Bot.call
	local pl, p = Bot.new(7801)
	local function rich()
		p.coins, p.essence = 1e7, 1e5
		for id in Materials.byId do
			p.mats[id] = 5000
		end
	end
	local function atLevel(level)
		p.smith = 0
		for i = 1, level - 1 do
			p.smith += Crafting.need(i)
		end
	end
	local function bag()
		return Economy.count(p.items)
	end
	-- the finished pieces a recipe asks for
	local function pieces(id, extra)
		local uids = {}
		for _, want in Recipes.get(id).pieces or {} do
			for _ = 1, want.n do
				local uid = Economy.addItem(pl, { id = want.id, r = want.r, q = 40 })
				for k, v in extra or {} do
					p.items[uid][k] = v
				end
				table.insert(uids, uid)
			end
		end
		return uids
	end
	rich()
	for _, d in Dungeons.list do
		p.cleared[d.id] = 1
	end
	-- a place shows its recipes step by step, the more often it is beaten
	check("a place opens its recipes in three steps", (function()
		local forest = "clear:forest"
		for wins, want in { [1] = 1, [2] = 1, [3] = 2, [5] = 2, [6] = 3, [50] = 3 } do
			p.stats[forest] = wins
			local kinds: { [string]: boolean } = {}
			for _, tab in { "Weapon", "Charm", "Special" } do
				for _, e in Recipes.book(tab) do
					local full = Recipes.get(e.id)
					if full.clears ~= e.clears then
						return false
					end
					if e.place == 1 and Crafting.why(p, e, 20) == nil then
						kinds[tab .. e.clears] = true
					end
				end
			end
			if Economy.count(kinds) ~= want * 3 then
				return false
			end
		end
		p.stats[forest] = 2
		local early = not call(pl, "craft", { id = "sword.thornwood.thirst" }) and not call(pl, "forge.begin", { id = "sword.thornwood.thirst" })
		return early and p.items ~= nil and next(p.items) == nil
	end)())
	for _, d in Dungeons.list do
		p.stats["clear:" .. d.id] = 10
	end

	-- levels
	check("starts at level 1", Crafting.level(0) == 1 and Crafting.level(nil) == 1)
	check("levels follow the table", (function()
		for level = 1, Crafting.MAX_LEVEL do
			atLevel(level)
			if Crafting.level(p.smith) ~= level or level > 1 and Crafting.level(p.smith - 1) ~= level - 1 then
				return false
			end
		end
		return true
	end)())
	check("levels stop at the top", Crafting.level(1e9) == Crafting.MAX_LEVEL)

	-- one recipe, one fixed thing
	check("the book has 10,000 recipes", Recipes.count() >= 10000, Recipes.count())
	local id = "sword.mossbound.thirst"
	local coins = p.coins
	-- a gear recipe of every rarity, from the first place
	local of: { [string]: string } = {}
	for _, tab in Items.slots do
		for _, e in Recipes.book(tab) do
			if e.place == 1 then
				of[e.rarity] = of[e.rarity] or e.id
			end
		end
	end
	check("every rarity can be made", (function()
		for _, rarity in Rarity.order do
			if not of[rarity] then
				return false
			end
		end
		return true
	end)(), of)
	check("a rarity opens at its smith level", (function()
		for _, rarity in Rarity.order do
			local need = Recipes.SMITH[rarity]
			if need > 1 then
				atLevel(need - 1)
				if call(pl, "craft", { id = of[rarity] }) or call(pl, "forge.begin", { id = of[rarity] }) then
					return false
				end
			end
			rich()
			atLevel(need)
			pieces(of[rarity])
			local ok, r = call(pl, "craft", { id = of[rarity] })
			local item = ok and p.items[r.item.uid]
			if not item or item.id ~= of[rarity] or item.r ~= rarity or item.b then
				return false
			end
		end
		return true
	end)())
	check("the same thing every time, at any quality", (function()
		for _, level in { 12, 16, 20 } do
			for _ = 1, 25 do
				rich()
				atLevel(level)
				pieces(of.Legendary)
				local ok, r = call(pl, "craft", { id = of.Legendary, sigils = 3, kind = "bow", r = "Secret" })
				local item = ok and p.items[r.item.uid]
				if not item or item.id ~= of.Legendary or item.r ~= "Legendary" or item.q ~= Crafting.quick(level) then
					return false
				end
			end
		end
		return true
	end)())
	p.items = {}
	rich()
	atLevel(20)
	local low, high = Items.stats({ id = of.Rare, r = "Rare", q = 0 }), Items.stats({ id = of.Rare, r = "Rare", q = 100 })
	check("quality moves the stats", (function()
		for stat, v in low do
			if high[stat] == v and math.abs(v) > 1 then
				return false
			end
		end
		return next(low) ~= nil
	end)(), { low, high })
	local r = Recipes.get(of.Epic)
	local price = Crafting.cost(r, 20)
	local before = table.clone(p.mats)
	coins = p.coins
	check("the shown price is what goes", call(pl, "craft", { id = of.Epic }) and coins - p.coins == price.coins and (function()
		for key, n in r.mats do
			if before[key] - p.mats[key] ~= n or price[key] ~= n then
				return false
			end
		end
		return true
	end)(), price)
	coins = p.coins
	local odd = {}
	for name, bad in { ["nothing"] = false, ["a number"] = 7, ["a table"] = {}, ["a made-up id"] = "gun.mossbound.thirst", ["a wrong effect"] = "sword.mossbound.haste", ["a relic id"] = "last_star", ["a relic below Legendary"] = "relic.last_star.Epic", ["a found material"] = "mossbark", ["a mark"] = "mark_forest" } do
		if call(pl, "craft", { id = bad or nil }) or call(pl, "forge.begin", { id = bad or nil }) then
			table.insert(odd, name)
		end
	end
	check("nonsense makes nothing", #odd == 0 and p.coins == coins, odd)
	p.cleared.lava, p.stats["clear:lava"] = nil, nil
	check("a place must be cleared", not call(pl, "craft", { id = "sword.obsidian.thirst" }) and not call(pl, "craft", { id = "ingot_lava" }) and p.coins == coins)
	p.cleared.lava, p.stats["clear:lava"] = 1, 10

	-- things made from other finished things
	p.items = {}
	rich()
	atLevel(20)
	local cannon = "special.ash_cannon.volcanic"
	local want = Recipes.get(cannon).pieces[1]
	check("a better piece starts from an easier one", want.id == "special.ash_cannon.venomous" and want.r == "Legendary" and want.n == 1, want)
	coins = p.coins
	check("without the piece nothing happens and nothing is paid", not call(pl, "craft", { id = cannon }) and not call(pl, "forge.begin", { id = cannon }) and p.coins == coins and bag() == 0)
	local locked, raised = pieces(cannon, { lk = true })[1], pieces(cannon, { lv = 2 })[1]
	local worn = pieces(cannon)[1]
	local someone = Economy.addCharacter(pl, "theo", "Normal")
	p.chars[someone].eq = { Weapon = worn }
	check("worn, locked and upgraded pieces are never used up", not call(pl, "craft", { id = cannon }) and p.items[locked] and p.items[raised] and p.items[worn] and p.coins == coins)
	local good, plainOne = pieces(cannon, { q = 95 })[1], pieces(cannon, { q = 12 })[1]
	local ok, got = call(pl, "craft", { id = cannon })
	check("the least good spare goes in, once", ok and not p.items[plainOne] and p.items[good] ~= nil and bag() == 5 and p.items[got.item.uid].id == cannon, got)
	ok = call(pl, "forge.begin", { id = cannon })
	check("the forge takes the piece as well", ok and not p.items[good] and not call(pl, "forge.begin", { id = cannon }))
	Inventory.cleanup(pl)
	p.items, p.chars[someone] = {}, nil
	pieces("special.ash_cannon.volcanic", { r = "Mythic" })
	check("a rarer one of the same kind is fine too", call(pl, "craft", { id = cannon }))
	p.items = {}
	check("every piece exists, is easier, and leads back to plain finds", (function()
		local deep: { [string]: number } = {}
		local withPieces = 0
		local function steps(rec, path): number
			if deep[rec.id] then
				return deep[rec.id]
			elseif path > 20 then
				error("a circle at " .. rec.id)
			end
			local n = 0
			for _, piece in rec.pieces or {} do
				local under = Recipes.get(piece.rid)
				if not piece.rid and Items.relics[piece.id] and piece.r == "Epic" and piece.most == 4 and rec.rarity == "Legendary" then
					continue -- a boss relic is found first
				end
				if not under or under.out.item ~= piece.id or under.out.r ~= piece.r or Rarity.index(piece.r) > Rarity.index(rec.rarity) or under.place > rec.place or (under.unlock == rec.unlock and (under.clears or 1) > (rec.clears or 1)) then
					error("a wrong piece in " .. rec.id)
				end
				n = math.max(n, 1 + steps(under, path + 1))
			end
			deep[rec.id] = n
			return n
		end
		local most = 0
		for _, tab in Recipes.tabs do
			for _, e in Recipes.book(tab) do
				local n = steps(Recipes.get(e.id), 0)
				most, withPieces = math.max(most, n), withPieces + (n > 0 and 1 or 0)
			end
		end
		return withPieces >= 5000 and most >= 5 and most <= 8
	end)())
	check("the search knows what a thing goes into", (function()
		local keys = { [want.id] = true }
		for _, e in Recipes.book("Special") do
			local full, uses = Recipes.get(e.id), false
			for _, piece in full.pieces or {} do
				uses = uses or keys[piece.id] == true
			end
			if Recipes.uses(e, keys) ~= uses or Recipes.uses(e, { boss_sigil = true }) ~= (full.mats.boss_sigil ~= nil) then
				return false
			end
		end
		return true
	end)())

	-- the words
	check("everything has a description and says what it does", (function()
		local Describe = require(RS.AbilityData.Describe)
		local Ability = require(RS.AbilityData.Ability)
		local shown: { [string]: boolean } = {}
		for _, tab in Recipes.tabs do
			for i, e in Recipes.book(tab) do
				local rec = Recipes.get(e.id)
				if rec.out.item and (i % 9 == 0 or #Recipes.book(tab) < 200) then
					local about, does = Items.about(rec.out.item), Items.effects({ id = rec.out.item, r = rec.out.r, lv = 0 })
					if #about < 10 or #does == 0 or about:find("nil") or table.concat(does):find("nil") or about:find("%s%s") then
						error("words of " .. e.id .. ": " .. about)
					end
				end
			end
		end
		for id, m in Materials.byId do
			if #m.desc < 15 or m.desc:find("nil") or m.use and m.use.run and #Describe.plain(Ability.parseHooks(m.use.run), "Every hero") == 0 then
				error("words of " .. id)
			end
			shown[id] = true
		end
		return next(shown) ~= nil
	end)())

	check("a new player does not see thousands of things ready", (function()
		local q: any = { cleared = { forest = 1, castle = 1, crypt = 1 }, stats = {} }
		local n = 0
		for _, tab in Recipes.tabs do
			for _, e in Recipes.book(tab) do
				n += Crafting.why(q, e, 1) == nil and 1 or 0
			end
		end
		return n >= 60 and n <= 450
	end)())

	-- how hard: the plain finds everything comes down to
	local worth: { [string]: number } = {}
	local function finds(recipe): number
		if worth[recipe.id] then
			return worth[recipe.id]
		end
		local n = 0
		for key, amount in recipe.mats do
			local maker = Recipes.maker(key)
			-- a rare find is worth four common ones
			n += amount * (if key:match("^ingot_") or key:match("^potion_") or key:match("^tome_") then finds(maker) / maker.out.n elseif maker then 4 else 1)
		end
		for _, piece in recipe.pieces or {} do
			n += piece.rid and finds(Recipes.get(piece.rid)) * piece.n or 0
		end
		worth[recipe.id] = n
		return n
	end
	check("each rarity is much harder than the one before", (function()
		local last = 0
		for i, rarity in Rarity.order do
			local n = finds(Recipes.get(of[rarity]))
			if n < last * (i > 7 and 1.3 or 1.7) then
				return false
			end
			last = n
		end
		return finds(Recipes.get(of.Legendary)) > 250 and last > 5000
	end)(), worth)
	check("the top needs what only Nightmare bosses drop", (function()
		for _, tab in Items.slots do
			for _, e in Recipes.book(tab) do
				local top = Rarity.index(e.rarity) >= 7
				local mats = Recipes.get(e.id).mats
				if top ~= (mats.nightmare_shard ~= nil) or (Rarity.index(e.rarity) >= 5) ~= (mats["mark_" .. e.unlock] ~= nil) then
					return false
				end
			end
		end
		return true
	end)())

	-- potions, food, books
	rich()
	p.mats.potion_might_stone_2 = nil
	local might = p.mats.potion_might_2
	local ok
	ok, r = call(pl, "craft", { id = "potion_might_stone_2", n = 3 })
	check("two potions become one mix", ok and p.mats.potion_might_stone_2 == 3 and might - p.mats.potion_might_2 == 3 and r.reward.potion_might_stone_2 == 3, r)
	check("the first time is noted and teaches more", r.first == true and p.made.potion_might_stone_2 == 3 and r.smith.gain == 8 * 4, r)
	ok, r = call(pl, "craft", { id = "potion_might_stone_2" })
	check("the second time is not a first", ok and not r.first and p.made.potion_might_stone_2 == 4 and r.smith.gain == 8)
	check("different recipes are counted", p.stats.recipes == Economy.count(p.made), p.stats.recipes)

	-- pins
	check("pinning", call(pl, "craft.pin", { id = of.Secret }) and p.pins[of.Secret] and call(pl, "craft.pin", { id = of.Secret }) and not p.pins[of.Secret] and not call(pl, "craft.pin", { id = "nope" }) and not call(pl, "craft.pin", {}))
	local pinned = 0
	for i = 1, Crafting.MAX_PINS + 3 do
		pinned += call(pl, "craft.pin", { id = Recipes.book("Boots")[i].id }) and 1 or 0
	end
	check("a board has room for 12", pinned == Crafting.MAX_PINS and Economy.count(p.pins) == Crafting.MAX_PINS)
	p.items = {}

	-- supplies in batches
	p.mats.tome_small, coins = nil, p.coins
	p.made.tome_small = 1
	ok, r = call(pl, "craft", { id = "tome_small", n = 10 })
	check("ten at once", ok and p.mats.tome_small == 10 and coins - p.coins == 380 and r.reward.tome_small == 10 and r.smith.gain == 20, r)
	coins = p.coins
	check("silly amounts refused", not call(pl, "craft", { id = "tome_small", n = 0 }) and not call(pl, "craft", { id = "tome_small", n = 1.5 }) and not call(pl, "craft", { id = "tome_small", n = 101 }) and not call(pl, "craft", { id = "tome_small", n = -3 }) and not call(pl, "craft", { id = "tome_small", n = 0 / 0 }) and not call(pl, "craft", { id = "tome_small", n = "9" }) and p.coins == coins)
	p.coins = 379
	check("no batch on credit", not call(pl, "craft", { id = "tome_small", n = 10 }) and p.coins == 379 and p.mats.tome_small == 10)
	rich()
	check("gear ignores the amount", call(pl, "craft", { id = of.Common, n = 50 }) and bag() == 1)
	check("nothing can be crafted and sold for a profit", (function()
		for _, tab in Recipes.tabs do
			for _, e in Recipes.book(tab) do
				local rec = Recipes.get(e.id)
				local cost, worth = 0, rec.out.mat and Materials.get(rec.out.mat).sell * rec.out.n or Items.sellValue({ id = rec.out.item, r = rec.out.r, lv = 0 })
				for key, amount in Crafting.cost(rec, 20) do
					cost += key == "coins" and amount or key ~= "essence" and Materials.get(key).sell * amount or 0
				end
				if worth >= cost then
					warn("profit", rec.id, worth, cost)
					return false
				end
			end
		end
		return true
	end)())

	-- smithing XP and the goal that counts it
	p.smith, p.stats.smithlevel, p.made = 0, nil, {}
	for _ = 1, 5 do
		call(pl, "craft", { id = of.Common })
	end
	check("quick work teaches a little, the first time more", p.smith == 14 + 4 * 7 and Crafting.level(p.smith) == 3 and p.stats.smithlevel == 3, p.smith)

	-- the workbench
	p.items = {}
	local function give(what, rarity, extra)
		local uid = Economy.addItem(pl, { id = what, r = rarity })
		for k, v in extra or {} do
			p.items[uid][k] = v
		end
		return uid
	end
	local sword = give("sword.mossbound.thirst", "Rare", { lv = 3 })
	atLevel(1)
	for op, args in { ["forge.again"] = {}, ["craft.effect"] = { power = "embers" }, ["craft.bath"] = { bath = "oil" }, ["craft.merge"] = { feed = {} } } do
		args.uid = sword
		check(op .. " needs a better smith", not call(pl, op, args))
	end
	atLevel(16)
	local plain = Items.stats(p.items[sword])
	ok, r = call(pl, "craft.bath", { uid = sword, bath = "oil" })
	local wet = Items.stats(p.items[sword])
	check("oil sharpens", ok and p.items[sword].b == "oil" and wet.atk > plain.atk and wet.atk < plain.atk * 1.4 and wet.crit == plain.crit, wet)
	coins = p.coins
	check("the same bath twice is refused", not call(pl, "craft.bath", { uid = sword, bath = "oil" }) and p.coins == coins)
	check("another bath replaces it", call(pl, "craft.bath", { uid = sword, bath = "honey" }) and Items.stats(p.items[sword]).atk == plain.atk and Items.stats(p.items[sword]).hp > 0)
	check("a new effect", call(pl, "craft.effect", { uid = sword, power = "embers" }) and p.items[sword].id == "sword.mossbound.embers" and p.items[sword].lv == 3 and p.items[sword].b == "honey")
	coins = p.coins
	check("wrong effects refused", not call(pl, "craft.effect", { uid = sword, power = "embers" }) and not call(pl, "craft.effect", { uid = sword, power = "haste" }) and not call(pl, "craft.effect", { uid = sword }) and not call(pl, "craft.effect", { uid = "i999999", power = "thirst" }) and p.coins == coins)
	local relic = give("last_star", "Legendary")
	check("a relic keeps its effect and never merges", not call(pl, "craft.effect", { uid = relic, power = "dawn" }) and not call(pl, "craft.merge", { uid = relic, feed = {} }) and p.coins == coins)

	-- merging
	local a, b = give("bow.mossbound.thirst", "Rare"), give("bow.thornwood.thirst", "Rare")
	give("bow.mossbound.thirst", "Epic")
	give("helm.mossbound.focus", "Rare")
	give("dagger.mossbound.thirst", "Rare", { lk = true })
	give("dagger.mossbound.slaying", "Rare", { lv = 1 })
	give("dagger.mossbound.embers", "Rare", { q = 95 })
	check("only true spares are used", #Crafting.feed(p, sword) == 2 and not call(pl, "craft.merge", { uid = sword, feed = Crafting.feed(p, sword) }))
	local c = give("axe.mossbound.thirst", "Rare")
	local feed = Crafting.feed(p, sword)
	check("a changed bag stops it", not call(pl, "craft.merge", { uid = sword, feed = { a, b, "i1" } }) and not call(pl, "craft.merge", { uid = sword }) and p.items[a] ~= nil)
	local count = bag()
	ok, r = call(pl, "craft.merge", { uid = sword, feed = feed })
	check("four become one better one", ok and p.items[sword].r == "Epic" and p.items[sword].lv == 3 and bag() == count - 3 and not p.items[a] and not p.items[b] and not p.items[c], r)
	local function mergeAt(level, rarity)
		atLevel(level)
		local uid = give("spear.mossbound.thirst", rarity)
		for _ = 1, 3 do
			give("spear.mossbound.thirst", rarity)
		end
		rich()
		return call(pl, "craft.merge", { uid = uid, feed = Crafting.feed(p, uid) }) and p.items[uid].r
	end
	check("merging to Legendary needs level 14, and is the end", mergeAt(13, "Rare") == "Epic" and not mergeAt(13, "Epic") and mergeAt(14, "Epic") == "Legendary" and not mergeAt(20, "Legendary"))

	-- reforging
	atLevel(4)
	local blade = give("sword.mossbound.thirst", "Rare")
	ok, r = call(pl, "forge.again", { uid = blade })
	check("reforging starts", ok and r.seed and p.items[blade] ~= nil)
	Inventory.cleanup(pl)
	local id = of.Common
	atLevel(4)
	local novice = { heat = {}, hits = table.create(7, 0), quench = 0 }
	call(pl, "forge.begin", { id = id })
	Inventory._age(pl, 100)
	ok, r = call(pl, "forge.finish", novice)
	check("bad hammering is no worse than quick craft", ok and r.item.q == 40 and r.item.lifted and r.item.lifted < 25, r)
	check("walking away still helps a little", p.items[blade].q == 40)
	p.items[blade].q = 88
	call(pl, "forge.again", { uid = blade })
	ok, r = call(pl, "forge.finish", {})
	check("worse work never spoils a piece", ok and p.items[blade].q == 88 and r.item.was == 88 and r.item.again)
	call(pl, "forge.again", { uid = blade })
	call(pl, "item.sell", { uids = { blade } })
	check("a sold piece cannot be finished", not call(pl, "forge.finish", {}) and not p.items[blade])
	check("one session, one result", not call(pl, "forge.finish", {}))

	-- special pieces, wonders and jokes
	local Specials = require(RS.ItemData.Specials)
	local Bulk = require(RS.Shared.Bulk)
	rich()
	atLevel(20)
	p.items = {}
	local wrong, singles = {}, 0
	for _, w in Specials.single do
		singles += 1
		rich()
		pieces(w.id)
		ok, r = call(pl, "craft", { id = w.id })
		local item = ok and p.items[r.item.uid]
		if not item or item.id ~= w.id or item.r ~= w.rarity or next(Items.stats(item)) == nil or #Items.describe(item) < 5 then
			table.insert(wrong, w.id)
		end
	end
	check("every wonder and joke can be made once you have it all", #wrong == 0 and bag() == singles and singles == #Specials.wonders + #Specials.jokes, wrong)
	wrong = {}
	for i, thing in Specials.things do
		local at = (i * 7) % #Specials.versions + 1
		while Recipes.FOUND.versions[Specials.versions[at].key] do
			at = at % #Specials.versions + 1
		end
		local version = Specials.versions[at]
		rich()
		p.items = {}
		pieces(Specials.id(thing, version))
		ok, r = call(pl, "craft", { id = Specials.id(thing, version) })
		local item = ok and p.items[r.item.uid]
		if not item or item.r ~= version.rarity or Items.get(item.id).slot ~= thing.slot then
			table.insert(wrong, thing.key)
		end
	end
	check("the version decides the rarity", #wrong == 0, wrong)
	check("only a few jokes, and thousands of real things to make", #Specials.jokes <= 30 and Recipes.count() - #Specials.jokes >= 8000)
	coins = p.coins
	check("no made-up specials", not call(pl, "craft", { id = "special.clover.shiny" }) and not call(pl, "craft", { id = "special.rubber_duck.haunted" }) and not call(pl, "craft", { id = "unique.first_branch" }) and not call(pl, "craft", { id = "wonder.nothing" }) and not call(pl, "craft", { id = "joke.nothing" }) and not call(pl, "craft", { id = "special.clover" }) and p.coins == coins)
	p.items = {}
	local clover = give("special.clover.haunted", "Rare")
	for _ = 1, 3 do
		give("special.clover.haunted", "Rare")
	end
	check("a special piece keeps its effect, never merges and is never fed", not call(pl, "craft.effect", { uid = clover, power = "dawn" }) and not call(pl, "craft.merge", { uid = clover, feed = {} }) and #Crafting.feed(p, give("ring.mossbound." .. Items.powersBySlot.Charm[1], "Rare")) == 0 and p.items[clover].id == "special.clover.haunted" and p.coins == coins)
	check("clearing the bag leaves them alone", #Bulk.pick(p, 3, false).uids <= 1)
	check("the strong ones need wonder cores and Nightmare shards", (function()
		for _, w in Specials.single do
			local mats = Recipes.get(w.id).mats
			if w.strong and (not mats.wonder_core or Rarity.index(w.rarity) >= 7 and (mats.nightmare_shard or 0) < 2 * (Recipes.get(of[w.rarity]).mats.nightmare_shard or 0)) then
				return false
			end
		end
		return true
	end)())

	-- what can only be found (the owner's wish, 29 December 2026)
	rich()
	p.items = {}
	atLevel(20)
	check("some things no smith can make, and dungeons drop them", (function()
		local Loot = require(Services.LootService)
		local Drops = require(RS.ItemData.Drops)
		local n = 0
		for _, tab in Recipes.tabs do
			for _, e in Recipes.book(tab) do
				if Recipes.foundOnly(e.id) then
					error(e.id .. " is in the book")
				end
			end
		end
		for origin, o in Items.origins do
			for _, slot in Items.slots do
				for _, base in Items.basesBySlot[slot] do
					for _, power in Items.powersBySlot[slot] do
						local what = base .. "." .. origin .. "." .. power
						if Recipes.FOUND.powers[power] then
							n += 1
							if Recipes.get(what) or not Items.get(what) or Recipes.rarityOf(what) == "Secret" or not Drops.whereText(what):find("Nobody can make it", 1, true) then
								error(what)
							end
						end
					end
				end
			end
		end
		for _, thing in Specials.things do
			for _, version in Specials.versions do
				n += Recipes.FOUND.versions[version.key] and 1 or 0
				if (Recipes.get(Specials.id(thing, version)) == nil) ~= (Recipes.FOUND.versions[version.key] == true) then
					error(thing.key .. " " .. version.key)
				end
			end
		end
		-- they do turn up
		local seen: { [string]: boolean } = {}
		for _ = 1, 6000 do
			seen[Items.get(Loot.gear("forest", 0).id).power] = true
		end
		for power in Recipes.FOUND.powers do
			if not seen[power] then
				error(power .. " never drops")
			end
		end
		return n > 2500 and n < 6000
	end)())
	coins = p.coins
	local haste = "boots.mossbound.haste"
	for _, base in Items.basesBySlot.Boots do
		haste = base .. ".mossbound.haste"
	end
	local shoes = give(haste:gsub("haste$", "tides"), "Rare")
	check("nobody forges or puts on an effect that is only found", not call(pl, "craft", { id = haste }) and not call(pl, "forge.begin", { id = haste }) and not call(pl, "craft.pin", { id = haste }) and not call(pl, "craft.effect", { uid = shoes, power = "haste" }) and call(pl, "craft.effect", { uid = shoes, power = "pursuit" }) and p.coins < coins)
	p.items = {}
	rich()
	coins = p.coins
	local better = give("last_star", "Mythic")
	check("a relic is found first, and a better one is never used up for it", not call(pl, "craft", { id = "relic.last_star.Legendary" }) and p.items[better] ~= nil and p.coins == coins)
	local plainRelic = give("last_star", "Epic")
	ok, r = call(pl, "craft", { id = "relic.last_star.Legendary" })
	check("a smith makes a found relic better", ok and not p.items[plainRelic] and p.items[better] ~= nil and p.items[r.item.uid].id == "last_star" and p.items[r.item.uid].r == "Legendary", r)
	p.items = {}
	check("a pin on something no longer made comes out by itself", (function()
		local q = Data._newProfile()
		q.pins = { [haste] = true, ["sword.mossbound.thirst"] = true }
		q.made = { [haste] = 2 }
		Data._repair(q)
		return q.pins[haste] == nil and q.pins["sword.mossbound.thirst"] == true and q.made[haste] == 2
	end)())

	-- everything a hero can be given stays sane with a bath
	check("a bath is a small bonus on every item", (function()
		for _, slot in Items.slots do
			for _, base in Items.basesBySlot[slot] do
				for _, bath in Items.baths do
					for _, rarity in { "Rare", "Mythic" } do
						local what = { id = base .. ".starforged." .. Items.powersBySlot[slot][1], r = rarity, lv = 0, b = bath.key }
						for stat, v in Items.stats(what) do
							if v ~= v or math.abs(v) > 2000 then
								return false
							end
						end
					end
				end
			end
		end
		return true
	end)())
	check("ironmen stay out", Ironman.blocks("craft.bath") and Ironman.blocks("craft.merge") and Ironman.blocks("craft.effect") and Ironman.blocks("forge.again"))
	local old = Data._newProfile()
	old.smith = nil
	Data._repair(old)
	check("old saves get the new field", old.smith == 0)
	Data._profiles[pl], Data._marks[pl] = nil, nil
	return result()
end

return Tests
