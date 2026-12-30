--!strict
--[[
	Content validator. Run from the Studio command bar:
		print(require(game.ServerScriptService.Tools.Validate:Clone()).report())
	Pass a number to also stress the Echo generator at that many per category:
		.report(345)   -- 30 categories x 345 = 10,350 Echoes
	Every hero is checked for a unique name, look, picture, bio and kit.
]]
local RS = game:GetService("ReplicatedStorage")
local Ability = require(RS.AbilityData.Ability)
local Describe = require(RS.AbilityData.Describe)
local Summons = require(RS.AbilityData.Summons)
local History = require(RS.Shared.History)
local Characters = require(RS.CharacterData.Characters)
local Categories = require(RS.CharacterData.Categories)
local Forge = require(RS.CharacterData.Forge)
local Items = require(RS.ItemData.Items)
local Materials = require(RS.ItemData.Materials)
local Recipes = require(RS.ItemData.Recipes)
local Specials = require(RS.ItemData.Specials)
local IconArt = require(RS.UIAssets.IconArt) :: any
local Shop = require(RS.ItemData.Shop)
local Dungeons = require(RS.DungeonData.Dungeons)
local Enemies = require(RS.DungeonData.Enemies)
local Raids = require(RS.DungeonData.Raids)
local Drops = require(RS.ItemData.Drops)
local Cases = require(RS.CaseData.Cases)
local Quests = require(RS.QuestData.Quests)
local LookSpec = require(RS.UIAssets.LookSpec)
local SpriteArt = require(RS.UIAssets.SpriteArt)
local SceneArt = require(RS.UIAssets.SceneArt) :: any
local Rarity = require(RS.Shared.Rarity)
local Stats = require(RS.Shared.Stats)
local Duos = require(RS.Shared.Duos)
local Collection = require(RS.Shared.Collection)

local Validate = {}

local REWARDS = { coins = true, gems = true, tokens = true, essence = true }
local RARITY_OK = Rarity.byName

function Validate.run(echoes: number?): ({ string }, { [string]: any })
	local problems: { string } = {}
	local info: { [string]: any } = {}
	local function bad(where: string, what: string)
		table.insert(problems, where .. ": " .. what)
	end

	local function checkSegs(where: string, segs: any)
		for _, seg in segs do
			local friendly = (Ability.Friendly :: any)[seg.target]
			for _, op in seg.ops do
				local meta = Ability.Ops[op.op]
				if op.v > meta.max then
					bad(where, `{op.op} {op.v} is over the limit {meta.max}`)
				end
				if (meta.kind == "buff" or meta.kind == "debuff" or meta.kind == "dot" or meta.kind == "stack") and op.d <= 0 then
					bad(where, op.op .. " has no duration or stack limit")
				end
				if op.op == "summon" and not (Summons :: any)[op.s] then
					bad(where, "unknown summon " .. tostring(op.s))
				end
				if friendly and (meta.kind == "damage" or meta.kind == "debuff" or (meta.kind == "cc" and op.op ~= "taunt")) then
					bad(where, op.op .. " targets allies")
				elseif not friendly and (meta.kind == "heal" or meta.kind == "buff" or meta.kind == "stack") then
					bad(where, op.op .. " targets enemies")
				end
			end
		end
	end
	local function checkHooks(where: string, hooks: any)
		for _, h in hooks do
			if h.kind == "trigger" then
				checkSegs(where, h.segs)
			elseif h.mods.hp and h.when ~= "always" and h.when ~= "team" then
				bad(where, "hp modifiers only work with always or team")
			end
		end
	end

	local function checkCharacter(def: any, kits: any)
		local w = "character " .. def.id
		if not RARITY_OK[def.rarity] then
			bad(w, "bad rarity")
		end
		local look = LookSpec.check(def.look)
		if look then
			bad(w, look)
		end
		for _, stat in Stats.order do
			local v, lim = def.base[stat], Stats.limits[stat]
			if type(v) ~= "number" or v ~= v or v < lim[1] or v > lim[2] then
				bad(w, `{stat} {v} outside {lim[1]}..{lim[2]}`)
			end
		end
		checkSegs(w .. " basic", def.basic.segs)
		checkSegs(w .. " skill 1", def.skills[1].segs)
		checkSegs(w .. " skill 2", def.skills[2].segs)
		checkSegs(w .. " ultimate", def.ult.segs)
		checkHooks(w .. " passive", def.passive.hooks)
		checkHooks(w .. " trait", def.trait.hooks)
		checkHooks(w .. " evolution", def.evo[2].hooks)
		if #Describe.effects(def.ult.segs) < 8 then
			bad(w, "empty description")
		end
		local kit = table.concat({ def.role, def.skills[1].fx, def.skills[2].fx, def.ult.fx, def.passive.text, def.trait.text }, "|")
		if kits[kit] and def.source ~= "job" then
			bad(w, "same kit as " .. kits[kit])
		end
		kits[kit] = def.id
	end

	-- characters
	for _, e in Characters.errors do
		bad("roster", e)
	end
	local kits, names, authored = {}, {}, 0
	local looks, bios, grids, bySource = {}, {}, {}, { authored = 0, anime = 0, echo = 0, job = 0 }
	local roleCount = {}
	for i, def in Characters.list do
		if i % 250 == 0 then
			task.wait()
		end
		local ok, err = pcall(function()
			return def.look
		end)
		if not ok then
			bad("character " .. def.id, tostring(err))
			continue
		end
		checkCharacter(def, kits)
		bySource[def.source] += 1
		if looks[def.look] and Characters.get(looks[def.look]).category == def.category then
			bad("character " .. def.id, "same look as " .. looks[def.look])
		end
		looks[def.look] = def.id
		if bios[def.bio] then
			bad("character " .. def.id, "same bio as " .. bios[def.bio])
		end
		if def.source ~= "echo" then
			bios[def.bio] = def.id
		end
		-- compare the finished pictures too: two different looks could draw the same
		local picture = table.concat(SpriteArt.character(def.look).px, ",")
		if grids[picture] and def.source ~= "job" then
			bad("character " .. def.id, "draws the same picture as " .. grids[picture])
		end
		grids[picture] = def.id
		local source = false
		for _, case in Cases.list do
			source = source or Cases.contains(case, def)
		end
		if not source then
			bad("character " .. def.id, "is in no case")
		end
		if def.source == "authored" then
			authored += 1
			roleCount[def.role] = (roleCount[def.role] or 0) + 1
		end
		if names[def.name] then
			bad("character " .. def.id, "same name as " .. names[def.name])
		end
		names[def.name] = def.id
	end
	info.sources = bySource
	info.characters, info.authored, info.roles = #Characters.list, authored, roleCount
	for _, cat in Categories.all do
		if #Characters.byCategory[cat] < 3 then
			bad("category " .. cat, "fewer than 3 characters")
		end
	end
	if echoes then
		local n = 0
		local stressKits, ids = {}, {}
		for _, cat in Categories.order do
			for i = 1, echoes do
				local ok, def = pcall(Forge.make, cat, i)
				if not ok then
					bad("echo " .. cat .. " " .. i, tostring(def))
				else
					checkCharacter(def, stressKits)
					if ids[def.id] then
						bad("echo", "duplicate id " .. def.id)
					end
					ids[def.id] = true
					n += 1
				end
			end
			task.wait()
		end
		info.echoStress = n
	end

	-- items: every definition is built, checked and compared
	local seen, count = {}, 0
	for slot, bases in Items.basesBySlot do
		for _, b in bases do
			for o in Items.origins do
				for _, p in Items.powersBySlot[slot] do
					local id = b .. "." .. o .. "." .. p
					local def = Items.get(id)
					if not def then
						bad("item " .. id, "does not resolve")
					else
						count += 1
						if seen[def.name] then
							bad("item " .. id, "same name as " .. seen[def.name])
						end
						seen[def.name] = id
						if not Dungeons.get(def.dungeon) then
							bad("item " .. id, "unknown dungeon")
						end
					end
				end
			end
			task.wait()
		end
	end
	for key, power in Items.powers do
		for _, r in Rarity.order do
			local b, o = Items.basesBySlot[power[2]][1], next(Items.origins)
			local ok, e = pcall(Items.hooks, { id = b .. "." .. tostring(o) .. "." .. key, r = r })
			if not ok then
				bad("power " .. key .. " at " .. r, tostring(e))
			else
				checkHooks("power " .. key, e)
			end
		end
	end
	for _, thing in Specials.things do
		if not Items.basesBySlot[thing.slot] or not LookSpec.colors[thing.color] or not IconArt[thing.icon] then
			bad("special " .. thing.key, "bad slot, colour or icon")
		end
		for _, version in Specials.versions do
			local id = Specials.id(thing, version)
			local ok, e = pcall(Items.hooks, { id = id, r = version.rarity })
			local def = Items.get(id)
			if not ok then
				bad("item " .. id, tostring(e))
			elseif version.color and not LookSpec.colors[version.color] then
				bad("item " .. id, "bad colour")
			elseif seen[def.name] then
				bad("item " .. id, "same name as " .. seen[def.name])
			else
				seen[def.name] = id
				checkHooks("item " .. id, e)
			end
			count += 1
		end
		task.wait()
	end
	local ones = table.clone(Specials.single)
	for id, one in Specials.unique do
		ones[id] = one
	end
	for _, w in ones do
		local ok, e = pcall(Items.hooks, { id = w.id, r = w.rarity })
		if not ok then
			bad(w.id, tostring(e))
		else
			checkHooks(w.id, e)
		end
		if not Items.basesBySlot[w.slot] or not LookSpec.colors[w.color] or not IconArt[w.icon] or seen[w.name] then
			bad(w.id, "bad slot, colour, icon or name")
		end
		seen[w.name] = w.id
		count += 1
	end
	for key in Items.relics do
		local ok, e = pcall(Items.hooks, { id = key, r = "Legendary" })
		if ok then
			checkHooks("relic " .. key, e)
		else
			bad("relic " .. key, tostring(e))
		end
		count += 1
	end
	info.items = count

	local function checkBundle(where: string, bundle: any)
		for key, n in bundle do
			if not REWARDS[key] and not Materials.get(key) then
				bad(where, "unknown reward or cost " .. key)
			elseif type(n) ~= "number" or n < 0 then
				bad(where, "bad amount for " .. key)
			end
		end
	end
	for id, m in Materials.byId do
		if not RARITY_OK[m.rarity] or not LookSpec.colors[m.color] then
			bad("material " .. id, "bad rarity or colour")
		end
	end
	-- every recipe: real ingredients, a real result, and parts that can be made or found
	local recipes, seen = 0, {}
	for _, tab in Recipes.tabs do
		for i, e in Recipes.book(tab) do
			local r = Recipes.get(e.id)
			recipes += 1
			if seen[e.id] then
				bad("recipe " .. e.id, "listed twice")
			end
			seen[e.id] = true
			if not r or r.name ~= e.name or r.rarity ~= e.rarity or r.smith ~= e.smith or r.tab ~= tab then
				bad("recipe " .. e.id, "book and recipe differ")
				continue
			end
			checkBundle("recipe " .. r.id, r.mats)
			if r.out.mat and not Materials.get(r.out.mat) or r.out.item and not Items.get(r.out.item) or not (r.out.mat or r.out.item) then
				bad("recipe " .. r.id, "unknown output")
			elseif r.out.mat and r.mats[r.out.mat] then
				bad("recipe " .. r.id, "made from itself")
			end
			if i % 500 == 0 then
				task.wait()
			end
		end
	end
	if recipes ~= Recipes.count() then
		bad("recipes", "count() says " .. Recipes.count() .. ", the book has " .. recipes)
	end
	for id, m in Materials.byId do
		if m.use and m.use.run then
			checkHooks("material " .. id, Ability.parseHooks(m.use.run))
		end
	end
	for _, o in Shop.list do
		checkBundle("shop " .. o.id, o.cost)
		checkBundle("shop " .. o.id, o.give)
	end
	info.recipes = recipes

	-- dungeons and enemies
	for _, e in Enemies.errors do
		bad("enemy", e)
	end
	local enemies = 0
	for id, e in Enemies.byId do
		enemies += 1
		local look = LookSpec.check(e.look)
		if look then
			bad("enemy " .. id, look)
		end
		checkSegs("enemy " .. id, e.skill.segs)
		checkHooks("enemy " .. id, e.hooks)
		for _, p in e.phases or {} do
			checkSegs("boss " .. id .. " " .. p.name, p.segs)
		end
	end
	info.enemies = enemies
	local places = {}
	for _, d in Dungeons.byId do -- the closed ones too: raids use them
		table.insert(places, d)
	end
	info.dungeons = #Dungeons.list + #Dungeons.hidden
	local bossOf = {}
	for _, d in places do
		if bossOf[d.boss] then
			bad("dungeon " .. d.id, "shares its boss with " .. bossOf[d.boss])
		end
		bossOf[d.boss] = d.id
		if not SceneArt[d.scenery] or #d.palette ~= 5 then
			bad("dungeon " .. d.id, "bad scenery or palette")
		end
		if d.land then
			if not d.rule or Dungeons.bestFor(d) == "" then
				bad("dungeon " .. d.id, "has no rule or no prize")
			end
			for _, side in { "team", "foes" } do
				local text = Dungeons.rule(d, side)
				local ok, hooks = pcall(Ability.parseHooks, text)
				if text ~= "" and not ok then
					bad("dungeon " .. d.id, "bad rule: " .. tostring(hooks))
				elseif text ~= "" then
					checkHooks("dungeon " .. d.id, hooks)
				end
			end
			local rooms = d.rooms
			if rooms and rooms[#rooms] ~= "boss" then
				bad("dungeon " .. d.id, "does not end with a boss")
			end
		end
		for _, id in d.foes do
			if not Enemies.get(id) then
				bad("dungeon " .. d.id, "unknown enemy " .. id)
			end
		end
		local boss = Enemies.get(d.boss)
		if not Enemies.get(d.elite) or not boss or not boss.boss then
			bad("dungeon " .. d.id, "bad elite or boss")
		end
		for _, list in { d.mats, d.evo } do
			for _, id in list do
				if not Materials.get(id) then
					bad("dungeon " .. d.id, "unknown material " .. id)
				end
			end
		end
		if not d.land and not Items.relicByDungeon[d.id] or not d.land and #(Items.originsByDungeon[d.id] or {}) == 0 then
			bad("dungeon " .. d.id, "has no relic or gear origins")
		end
	end
	-- raids, and what everything drops
	for _, raid in Raids.list do
		local where = "raid " .. raid.id
		if not Items.get(raid.prize) then
			bad(where, "unknown prize " .. raid.prize)
		end
		if raid.icon and not IconArt[raid.icon] then
			bad(where, "unknown icon " .. raid.icon)
		end
		for _, side in { "team", "foes" } do
			local ok, hooks = pcall(Dungeons.ruleHooks, raid, side)
			if not ok then
				bad(where, "bad rule: " .. tostring(hooks))
			else
				checkHooks(where, hooks)
			end
		end
	end
	info.raids = #Raids.list
	for _, d in places do
		local steps = {}
		for _, kind in { "battle", "elite", "treasure", "boss" } do
			table.insert(steps, { dungeon = d, difficulty = Dungeons.difficulties.Expert, kind = kind })
		end
		for _, section in Drops.list(steps).sections do
			for _, row in section.rows do
				if row.key and not Materials.get(row.key) or row.item and not Items.get(row.item) then
					bad("dungeon " .. d.id, "drops unknown " .. row.name)
				end
			end
		end
	end
	local boonIds = {}
	for _, b in Dungeons.boons do
		if boonIds[b.id] or not Dungeons.boonTiers[b.tier] or not (b.hooks or b.heal) then
			bad("boon " .. b.id, "doubled, or has no tier or effect")
		end
		boonIds[b.id] = true
		if b.hooks then
			local ok, e = pcall(Ability.parseHooks, b.hooks)
			if not ok then
				bad("boon " .. b.id, tostring(e))
			end
		end
	end
	for name, s in Summons do
		local look = LookSpec.check(s.look)
		if look then
			bad("summon " .. name, look)
		end
	end

	-- collection bonuses
	for _, cat in Categories.all do
		if Categories.jobs[cat] then
			continue
		end
		if not Collection.perks[cat] then
			bad("category " .. cat, "has no set perk")
		else
			checkHooks("set " .. cat, Ability.parseHooks(Collection.perks[cat][2]))
		end
	end

	-- hero pairs
	for _, e in Duos.errors do
		bad("pair", e)
	end
	for _, duo in Duos.list do
		checkSegs("pair " .. duo.id, duo.segs.dmg)
		checkSegs("pair " .. duo.id, duo.segs.mag)
	end
	for _, duo in Duos.list do
		if duo.exact then -- the names on the card must be the two heroes it asks for
			for side = 1, 2 do
				local def = Characters.get(((next(duo.sides[side]) :: any) or "#"):sub(2))
				if not def or def.name ~= duo.who[side] then
					bad("pair " .. duo.id, "wrong hero for " .. duo.who[side])
				end
			end
		end
	end

	-- the Road of History
	local before = -1
	for _, step in History.road do
		if step.count <= before or step.count > #History.list then
			bad("history " .. step.id, "cannot be reached in order")
		end
		before = step.count
		if step.hero and not History.counts(Characters.get(step.hero)) then
			bad("history " .. step.id, "unknown hero")
		end
		if not (step.hero or step.cases or step.reward) then
			bad("history " .. step.id, "pays nothing")
		end
		if step.reward then
			checkBundle("history " .. step.id, step.reward)
		end
	end

	for _, cat in Categories.all do
		if #Duos.of(cat) == 0 then
			bad("category " .. cat, "has no hero pair")
		end
	end

	-- cases
	for _, c in Cases.list do
		local sum = 0
		for _, o in Cases.odds(c.id) do
			sum += o.chance
		end
		if math.abs(sum - 100) > 1e-6 then
			bad("case " .. c.id, "odds sum to " .. sum)
		end
		if c.unlock and not Dungeons.get(c.unlock) then
			bad("case " .. c.id, "unknown unlock")
		end
	end

	-- quests
	local ids = {}
	for _, list in { Quests.daily, Quests.journey, Quests.achievements, Quests.bookMilestones } do
		for _, q in list do
			if ids[q.id] then
				bad("quest " .. q.id, "duplicate id")
			end
			ids[q.id] = true
			checkBundle("quest " .. q.id, q.reward)
		end
	end
	checkBundle("quest d_all", Quests.dailyAll.reward)
	for i, r in Quests.login do
		checkBundle("login " .. i, r)
	end

	-- balance outliers: power at level 1 within one rarity should stay in a sane band
	local sums, ns, powers = {}, {}, {}
	for _, def in Characters.list do
		local power = Stats.power(Stats.compute(def, { lv = 1 }))
		powers[def.id] = power
		sums[def.rarity] = (sums[def.rarity] or 0) + power
		ns[def.rarity] = (ns[def.rarity] or 0) + 1
	end
	for _, def in Characters.list do
		local mean = sums[def.rarity] / ns[def.rarity]
		if powers[def.id] > mean * 1.45 or powers[def.id] < mean * 0.6 then
			bad("character " .. def.id, `power {powers[def.id]} is far from the {def.rarity} average {math.floor(mean)}`)
		end
	end
	return problems, info
end

function Validate.report(echoes: number?): string
	local problems, info = Validate.run(echoes)
	local head = `{info.characters} characters ({info.sources.authored} authored, {info.sources.anime} anime, {info.sources.job} working people, {info.sources.echo} Echoes), {info.items} items, {info.enemies} enemies, {info.dungeons} dungeons, {info.raids} raids, {info.recipes} recipes`
	if info.echoStress then
		head ..= `, {info.echoStress} generated in the stress test`
	end
	if #problems == 0 then
		return "Content OK. " .. head
	end
	return #problems .. " problems. " .. head .. "\n" .. table.concat(problems, "\n", 1, math.min(#problems, 60))
end

return Validate
