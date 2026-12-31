--!strict
--[[
	Player data: loading, saving, session locks, versioning, and change tracking.
	- One key per profile, written with UpdateAsync only: "User_<id>" is the player's first
	  profile, "User_<id>_2" the second and so on. "Slots_<id>" remembers which one is open
	  and a line about each. Only one profile per player is loaded at a time.
	- A session lock stops two servers writing the same player. A lock older than LOCK_STALE
	  belongs to a crashed server and may be taken over.
	- If data cannot be loaded the player is kicked instead of starting blank, so a store
	  outage can never overwrite progress.
	- In an unpublished or API-disabled Studio place, data lives in memory for the session
	  and the client is told so.
]]
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Characters = require(RS.CharacterData.Characters)
local Items = require(RS.ItemData.Items)
local Materials = require(RS.ItemData.Materials)
local Recipes = require(RS.ItemData.Recipes)
local SaveCodec = require(RS.Shared.SaveCodec)
local PlayerLevel = require(RS.Shared.PlayerLevel)

local Data = {}

local LOCK_STALE = Config.AUTOSAVE_SECONDS * 2 + 30
local SESSION = game.JobId ~= "" and game.JobId or HttpService:GenerateGUID(false)

local profiles: { [Player]: any } = {}
local marks: { [Player]: { [string]: any } } = {}
local store: any = nil
local memoryOnly = false
local slots: { [Player]: number } = {} -- which profile is open
local accounts: { [Player]: any } = {} -- { active, info = { ["2"] = summary }, receipts }
local memory: { [string]: any } = {} -- the profiles of a Studio session without data stores
local moving = 0 -- players between two profiles right now

local function newProfile(): any
	return {
		version = Config.DATA_VERSION, created = os.time(),
		coins = Config.START_COINS, gems = Config.START_GEMS, tokens = 0, essence = 0,
		chars = {}, items = {}, mats = {}, book = {}, nextUid = 1,
		teams = {}, team = 1, cleared = {}, free = {}, pity = 0,
		stats = {}, daily = { day = 0, list = {}, base = {}, claimed = {} }, claimed = {}, login = { day = 0, streak = 0, claimed = true },
		shop = { day = 0, bought = {} }, settings = { sfx = 7, music = 4, sfxOn = true, musicOn = true, motion = true, low = false, skip = false, speed = 1, duels = true, trades = true, autoBoon = false }, tutorial = 0,
		arena = { pts = 0, wins = 0, losses = 0, day = 0, used = 0, met = {} },
		pxp = 0, grit = {}, stars = {}, infinity = { best = 0 }, raids = {},
		weekly = { week = 0, dealt = 0, best = 0, hits = 0, got = 0, day = 0, used = 0 },
		guild = { id = "", week = 0, mine = 0, got = 0 },
		smith = 0, made = {}, pins = {}, -- smithing XP; how often each recipe was made; recipes pinned as a goal
		gifts = {}, -- presents from the owner: see GiftService
		funnel = 0, -- how far a new player has got: see FunnelService
		iron = false, receipts = {}, -- an ironman profile; Robux purchases already handed over
		base = { room = "cabin", left = "plant", right = "lamp", own = {}, heroes = {}, trophies = {}, likes = 0, liked = { day = 0, who = {} } }, -- own level, losses in a row per dungeon, deepest floor, raids cleared
	}
end

-- Each entry upgrades a profile from that version to the next.
local migrations: { [number]: (any) -> () } = {}

-- 1 > 2: six item slots became four (weapon, two gear, charm). Each hero keeps their best
-- pieces on; the others are simply unworn and wait in the bag.
migrations[1] = function(p: any)
	for _, c in p.chars or {} do
		local old = c.eq or {}
		local list = {}
		for _, uid in old do
			local item = p.items and p.items[uid]
			if item and Items.get(item.id) then
				table.insert(list, uid)
			end
		end
		table.sort(list, function(a, b)
			local x, y = Items.sellValue(p.items[a]), Items.sellValue(p.items[b])
			return if x ~= y then x > y else a < b
		end)
		c.eq = {}
		for _, uid in list do
			local id = p.items[uid].id
			local kind = Items.get(id).slot
			if not Items.isGear[kind] then
				c.eq[kind] = c.eq[kind] or uid
			elseif not c.eq.Gear1 then
				c.eq.Gear1 = uid
			elseif not c.eq.Gear2 and Items.get(p.items[c.eq.Gear1].id).slot ~= kind then
				c.eq.Gear2 = uid
			end
		end
	end
end

-- 2 > 3: level 100 became the highest level (it was 530).
migrations[2] = function(p: any)
	for _, c in p.chars or {} do
		if (c.lv or 1) > Config.LEVEL_CAPS[3] then
			c.lv, c.xp = Config.LEVEL_CAPS[3], 0
		end
	end
	if p.stats and (p.stats.toplevel or 0) > Config.LEVEL_CAPS[3] then
		p.stats.toplevel = Config.LEVEL_CAPS[3]
	end
end

-- Fill gaps left by older saves and drop references to content that no longer exists.
local function repair(p: any)
	SaveCodec.unpack(p)
	for v = p.version or 1, Config.DATA_VERSION - 1 do
		if migrations[v] then
			migrations[v](p)
		end
	end
	p.version = Config.DATA_VERSION
	for key, value in newProfile() do
		if p[key] == nil then
			p[key] = value
		elseif type(value) == "table" and type(p[key]) ~= "table" then
			p[key] = value
		end
	end
	for key, value in newProfile().settings do
		if p.settings[key] == nil then
			p.settings[key] = value
		end
	end
	for uid, c in p.chars do
		if not Characters.get(c.id) then
			p.chars[uid] = nil
		end
	end
	for uid, item in p.items do
		if not Items.get(item.id) then
			p.items[uid] = nil
		end
	end
	for id in p.mats do
		if not Materials.get(id) then
			p.mats[id] = nil
		end
	end
	-- a pinned recipe that is not made any more: take the pin out, or it would use up a place for good
	for id in p.pins do
		if not Recipes.get(id) then
			p.pins[id] = nil
		end
	end
	-- an item can be worn by one character only
	local worn = {}
	for _, c in p.chars do
		if c.eq then
			for slot, uid in c.eq do
				if not p.items[uid] or worn[uid] or not table.find(Items.loadout, slot) then
					c.eq[slot] = nil
				else
					worn[uid] = true
				end
			end
		end
	end
	for i = 1, Config.TEAM_PRESETS_PASS do
		local team = p.teams[i]
		if not team then
			team = { form = "Balanced", slots = {} }
			p.teams[i] = team
		end
		for s = 1, Config.TEAM_SIZE do
			if not team.slots[s] or not p.chars[team.slots[s]] then
				team.slots[s] = ""
			end
		end
	end
end

local function getStore(): any
	if store or memoryOnly then
		return store
	end
	local ok, result = pcall(function()
		local s = DataStoreService:GetDataStore(Config.STORE_NAME)
		if RunService:IsStudio() then
			s:GetAsync("_probe")
		end
		return s
	end)
	if ok then
		store = result
	elseif RunService:IsStudio() then
		memoryOnly = true
		warn("[Data] Saving is off in this Studio session: " .. tostring(result) .. "\nPublish the place and turn on Studio access to API services to test saving.")
	else
		error(result)
	end
	return store
end

local function keyOf(player: Player, slot: number): string
	return "User_" .. player.UserId .. (slot > 1 and "_" .. slot or "")
end

-- Which profile was open last. nil when the store cannot be reached: then nothing is
-- loaded, because the wrong profile would look like lost progress.
local function readAccount(player: Player): any
	local key = "Slots_" .. player.UserId
	if memoryOnly then
		memory[key] = memory[key] or { active = 1, info = {}, receipts = {} }
		return memory[key]
	end
	for attempt = 1, 4 do
		local found: any = nil
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(old: any)
				found = old
				return nil
			end)
		end)
		if ok then
			found = found or {}
			return { active = found.active or 1, info = found.info or {}, receipts = found.receipts or {} }
		end
		warn("[Data] profile list failed for " .. player.UserId .. ": " .. tostring(err))
		task.wait(attempt)
	end
	return nil
end

local function writeAccount(player: Player, account: any)
	if memoryOnly then
		return
	end
	for attempt = 1, 3 do
		if pcall(function()
			store:UpdateAsync("Slots_" .. player.UserId, function()
				return account, { player.UserId }
			end)
		end) then
			return
		end
		task.wait(attempt)
	end
end

-- What the profile screen shows about a profile that is not loaded.
function Data.summary(p: any): any
	local heroes = 0
	for _ in p.chars do
		heroes += 1
	end
	return { level = (PlayerLevel.of(p.pxp)), heroes = heroes, floor = p.infinity.best, iron = p.iron == true, t = os.time() }
end

--[[ Trades. What both sides gave is first taken out of their profiles into `pend` and saved.
	Then one record decides whether the trade happened, and each side gets either the other
	half or its own things back. Whatever crashes in between, the record settles it the same
	way for both, so nothing is ever doubled or lost. ]]
-- Returns the decision (the first one written wins), or nil when the store cannot be reached.
function Data.decide(id: string, want: boolean): boolean?
	if memoryOnly then
		return want
	end
	for attempt = 1, 4 do
		local ok, value = pcall(function()
			return store:UpdateAsync("Trade_" .. id, function(old: any)
				return old or { done = want, t = os.time() }
			end)
		end)
		if ok and value then
			return value.done
		end
		task.wait(attempt)
	end
	return nil
end

-- Pays out profile.pend. Returns the uids that came in.
function Data.settle(profile: any, done: boolean): { chars: { string }, items: { string }, coins: number }
	local bundle = done and profile.pend.get or profile.pend.give
	profile.pend = nil
	local got = { chars = {}, items = {}, coins = bundle.coins or 0 }
	profile.coins = math.clamp(profile.coins + got.coins, 0, 1e12)
	for _, c in bundle.chars do
		if Characters.get(c.id) then
			local uid = "c" .. profile.nextUid
			profile.nextUid += 1
			c.eq = {}
			profile.chars[uid] = c
			table.insert(got.chars, uid)
			local entry = profile.book[c.id] or { n = 0, v = {} }
			profile.book[c.id] = entry
			entry.n += done and 1 or 0
			entry.v[c.v] = true
		end
	end
	for _, item in bundle.items do
		if Items.get(item.id) then
			local uid = "i" .. profile.nextUid
			profile.nextUid += 1
			profile.items[uid] = item
			table.insert(got.items, uid)
		end
	end
	return got
end

local write: (player: Player, profile: any, slot: number, release: boolean?) -> boolean

-- Reads and locks one profile. iron only matters when the profile does not exist yet.
local function fetch(player: Player, slot: number, iron: boolean?): (any, string?)
	local s = store
	local profile
	local function fresh(): any
		local new = newProfile()
		new.iron = iron == true
		return new
	end
	if memoryOnly then
		profile = memory[keyOf(player, slot)] or fresh()
		memory[keyOf(player, slot)] = profile
	else
		local lockedTries, errorTries = 0, 0
		while player.Parent do
			local locked = false
			local ok, value = pcall(function()
				return s:UpdateAsync(keyOf(player, slot), function(old: any)
					locked = false
					old = old or { data = nil }
					local lock = old.lock
					if lock and lock.id ~= SESSION and os.time() - lock.t < LOCK_STALE then
						locked = true
						return nil
					end
					old.lock = { id = SESSION, t = os.time() }
					return old, { player.UserId }
				end)
			end)
			if ok and not locked and value then
				profile = value.data or fresh()
				break
			elseif ok then
				lockedTries += 1
				if lockedTries > 10 then
					return nil, "Your data is still open on another server. Please rejoin in a few minutes."
				end
			else
				errorTries += 1
				warn("[Data] load failed for " .. player.UserId .. ": " .. tostring(value))
				if errorTries > 4 then
					return nil, "Your save could not be loaded, so nothing was changed. Please rejoin."
				end
			end
			-- A quick rejoin only has to wait for the old server to finish saving, so look again soon.
			task.wait(({ 1, 1, 2, 3 })[lockedTries + errorTries] or 6)
		end
		if not profile then
			return nil, "Left while loading."
		end
	end
	repair(profile)
	if profile.pend then
		-- a trade was cut short: the record says how it ended, and closes it if it never did
		local done = Data.decide(profile.pend.id, false)
		if done ~= nil then
			Data.settle(profile, done)
		end
	end
	if not player.Parent then
		write(player, profile, slot, true)
		return nil, "Left while loading."
	end
	return profile
end

-- Returns the profile that was open last, or nil and a message for the player.
function Data.load(player: Player): (any, string?)
	if profiles[player] then
		return profiles[player]
	end
	if not pcall(getStore) then
		return nil, "Your save could not be reached. Please rejoin in a minute."
	end
	local account = readAccount(player)
	if not account then
		return nil, "Your save could not be loaded, so nothing was changed. Please rejoin."
	end
	local profile, why = fetch(player, account.active)
	if not profile then
		return nil, why
	end
	profiles[player], marks[player], slots[player], accounts[player] = profile, {}, account.active, account
	return profile
end

local saving: { [Player]: boolean } = {}

function write(player: Player, profile: any, slot: number, release: boolean?): boolean
	if memoryOnly then
		return true
	end
	while saving[player] do
		task.wait(0.1)
	end
	if not release and profiles[player] ~= profile then
		return false -- closed while this waited; writing now would lock it again
	end
	saving[player] = true
	local lost, saved = false, false
	for attempt = 1, 4 do
		local packed = SaveCodec.pack(profile)
		local ok, err = pcall(function()
			store:UpdateAsync(keyOf(player, slot), function(old: any)
				lost = false
				if old and old.lock and old.lock.id ~= SESSION then
					lost = true
					return nil
				end
				local lock = nil
				if not release then
					lock = { id = SESSION, t = os.time() }
				end
				return { data = packed, lock = lock }, { player.UserId }
			end)
		end)
		if lost then
			break
		elseif ok then
			saved = true
			break
		end
		warn("[Data] save attempt " .. attempt .. " failed for " .. player.UserId .. ": " .. tostring(err))
		task.wait(attempt * 1.5)
	end
	saving[player] = nil
	if lost and player.Parent then
		profiles[player] = nil
		player:Kick("Your data was opened on another server. Please rejoin.")
	end
	return saved
end

function Data.save(player: Player, release: boolean?): boolean
	local profile = profiles[player]
	if not profile then
		return true
	end
	return write(player, profile, slots[player] or 1, release)
end

-- Closes the open profile and opens another one, or makes it when it does not exist. While
-- this runs the player has no profile, exactly as during joining. If the old one cannot be
-- saved nothing happens; if the new one cannot be opened the old one comes back.
function Data.move(player: Player, slot: number, iron: boolean?): (boolean, string?)
	local old, from, account = profiles[player], slots[player] or 1, accounts[player]
	if not old or not account then
		return false, "Still loading."
	end
	moving += 1
	profiles[player] = nil
	if not write(player, old, from, true) then
		if player.Parent then
			profiles[player] = old
		else
			write(player, old, from, true)
		end
		moving -= 1
		return false, "Your progress could not be saved, so nothing was changed. Try again in a minute."
	end
	account.info[tostring(from)] = Data.summary(old)
	for _, id in old.receipts do
		if not table.find(account.receipts, id) then
			table.insert(account.receipts, id)
		end
	end
	while #account.receipts > 200 do
		table.remove(account.receipts, 1)
	end
	local profile, why = fetch(player, slot, iron)
	local open = slot
	if not profile and player.Parent then
		profile, open = fetch(player, from), from
	end
	if profile then
		profiles[player], marks[player], slots[player] = profile, {}, open
		account.active = open
		account.info[tostring(open)] = Data.summary(profile)
		writeAccount(player, account)
	elseif player.Parent then
		player:Kick("Your save could not be opened. Please rejoin.")
	end
	if not profiles[player] then
		slots[player], accounts[player] = nil, nil -- gone, or kicked
	end
	moving -= 1
	if open ~= slot or not profile then
		return false, why or "That profile could not be opened."
	end
	return true
end

function Data.slot(player: Player): number
	return slots[player] or 1
end

function Data.account(player: Player): any
	return accounts[player]
end

function Data.get(player: Player): any
	return profiles[player]
end

function Data.isMemoryOnly(): boolean
	return memoryOnly
end

-- change tracking ---------------------------------------------------------------
-- Services change the profile directly, then mark what changed. takePatch() returns what
-- the client needs to catch up: { { key, sub?, value? }, ... }. A missing value means removed.
function Data.mark(player: Player, key: string, sub: any?)
	local m = marks[player]
	if not m then
		return
	end
	if sub == nil then
		m[key] = true
	elseif m[key] ~= true then
		m[key] = m[key] or {}
		m[key][sub] = true
	end
end

function Data.takePatch(player: Player): { any }?
	local m, p = marks[player], profiles[player]
	if not m or not p or next(m) == nil then
		return nil
	end
	marks[player] = {}
	local patch = {}
	for key, subs in m do
		if subs == true then
			table.insert(patch, { k = key, v = p[key] })
		else
			for sub in subs do
				table.insert(patch, { k = key, s = sub, v = p[key][sub] })
			end
		end
	end
	return patch
end

function Data.newUid(player: Player, prefix: string): string
	local p = profiles[player]
	local uid = prefix .. p.nextUid
	p.nextUid += 1
	return uid
end

function Data.release(player: Player)
	local profile, account = profiles[player], accounts[player]
	if profile then
		Data.save(player, true)
		if account and next(account.info) then -- only players with more than one profile need this
			account.info[tostring(slots[player])] = Data.summary(profile)
			writeAccount(player, account)
		end
	end
	profiles[player], marks[player], slots[player], accounts[player] = nil, nil, nil, nil
end

function Data.start()
	task.spawn(function()
		while true do
			task.wait(Config.AUTOSAVE_SECONDS)
			for _, player in Players:GetPlayers() do
				if profiles[player] then
					task.spawn(Data.save, player)
					task.wait(0.5)
				end
			end
		end
	end)
end

-- Saves everyone in parallel, inside the 30 seconds BindToClose allows.
function Data.closeAll(before: (Player) -> ())
	local left = 0
	local deadline = os.clock() + 25
	local begun: { [Player]: boolean } = {}
	repeat
		-- again and again: someone may just be changing profiles
		for player in profiles do
			if not begun[player] then
				begun[player] = true
				left += 1
				task.spawn(function()
					pcall(before, player)
					pcall(Data.release, player)
					left -= 1
				end)
			end
		end
		task.wait()
	until left == 0 and moving == 0 and next(profiles) == nil or os.clock() > deadline
end

-- used by tests
function Data._setStore(mock: any, session: string?)
	store, memoryOnly, SESSION = mock, false, session or SESSION
end
Data._newProfile, Data._repair, Data._profiles, Data._marks = newProfile, repair, profiles, marks

return Data
