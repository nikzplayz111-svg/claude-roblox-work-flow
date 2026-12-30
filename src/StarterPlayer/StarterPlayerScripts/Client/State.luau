--!strict
-- The client's copy of the profile. Only the server changes it: every request returns a
-- patch, which is applied here before listeners run.
local RS = game:GetService("ReplicatedStorage")
local Remotes = RS:WaitForChild("Remotes")
local Request = Remotes:WaitForChild("Request") :: RemoteFunction
local Push = Remotes:WaitForChild("Push") :: RemoteEvent
local Characters = require(RS.CharacterData.Characters)
local Items = require(RS.ItemData.Items)
local Stats = require(RS.Shared.Stats)
local Quests = require(RS.QuestData.Quests)
local Config = require(RS.Shared.Config)
local SaveCodec = require(RS.Shared.SaveCodec)

local Ironman = require(RS.Shared.Ironman)

local State = { p = nil :: any, passes = {} :: { [string]: boolean }, memoryOnly = false, slot = 1, id = 0, policy = nil :: any, onError = nil :: ((string) -> ())? }

local told: { [string]: any } = {} -- the newest passes and policy the server pushed
local listeners: { [any]: (changed: { [string]: boolean }) -> () } = {}

local function notify(changed: { [string]: boolean })
	for _, fn in table.clone(listeners) do
		task.spawn(fn, changed)
	end
end

-- Returns a function that disconnects.
function State.listen(fn: (changed: { [string]: boolean }) -> ()): () -> ()
	local key = {}
	listeners[key] = fn
	return function()
		listeners[key] = nil
	end
end

-- Who wears what, and how strong each hero is: worked out once and kept until it changes.
local wornBy: { [string]: { any } }? = nil
local powers: { [string]: number } = {}

-- Numbers of gear that nobody wears are shown for the best hero (Items.viewLevel).
local function look()
	local top = 1
	for _, c in State.p.chars do
		top = math.max(top, c.lv)
	end
	Items.viewLevel = top
end

local function apply(patch: { any })
	local changed = {}
	for _, e in patch do
		if e.k == "chars" then
			wornBy = nil
			if e.s then
				powers[e.s] = nil
			else
				powers = {}
			end
		elseif e.k == "items" then
			local who = e.s and State.wearer(e.s)
			if who then
				powers[who] = nil
			elseif not e.s then
				powers = {}
			end
		end
		if e.s ~= nil then
			State.p[e.k][e.s] = e.v
		else
			State.p[e.k] = e.v
		end
		changed[e.k] = true
	end
	if changed.chars then
		look()
	end
	notify(changed)
end

-- Yields. Shows the server's reason on failure unless quiet.
function State.request(action: string, args: any?, quiet: boolean?): (boolean, any)
	local called, ok, result, patch = pcall(function()
		return Request:InvokeServer(action, args)
	end)
	if not called then
		ok, result, patch = false, "No answer from the server.", nil
	end
	if patch and State.p then
		apply(patch)
	end
	if not ok and not quiet and State.onError then
		State.onError(tostring(result))
	end
	return ok, result
end

Push.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "passes" then
		State.passes, told.passes = data, data
		notify({ passes = true })
	elseif kind == "policy" then
		State.policy, told.policy = data, data
		notify({ passes = true })
	elseif kind == "patch" and State.p then
		apply(data)
	end
end)

local complete: { string } = {}
local countedAt = -1

-- A whole profile from the server: when joining, and when changing profiles.
function State.take(r: any)
	wornBy, powers, complete, countedAt = nil, {}, {}, -1
	State.p, State.memoryOnly = SaveCodec.unpack(r.profile), r.memoryOnly
	State.slot, State.id = r.slot, r.id
	look()
	-- messages about these two may already be here, and are newer than what comes along
	State.policy = told.policy or r.policy
	State.passes = told.passes or r.passes
	for _, key in { "duels", "trades" } do
		if State.p.settings[key] == nil then
			State.p.settings[key] = true
		end
	end
	notify({ settings = true, passes = true })
end

-- A pass that works right now: never for an ironman.
function State.pass(key: string): boolean
	return State.passes[key] == true and not State.p.iron
end

-- 3x is free for everyone until the pass is set up. The server checks the same.
function State.topSpeed(): number
	return (Config.pass("speed").id == 0 or State.pass("speed")) and Config.MAX_PLAYBACK_SPEED or Config.FREE_PLAYBACK_SPEED
end

-- A prize as this profile gets it.
function State.prize(reward: any): any
	return State.p.iron and Ironman.cut(reward) or reward
end

function State.load(): boolean
	for _ = 1, 3 do
		local ok, r = State.request("sync", nil, true)
		if ok then
			State.take(r)
			return true
		end
		task.wait(2)
	end
	return false
end

-- read helpers ------------------------------------------------------------------
function State.def(uid: string): any
	local c = State.p.chars[uid]
	return c and Characters.get(c.id)
end

function State.statsOf(uid: string, eq: any?): any
	local c = State.p.chars[uid]
	local inst = c
	if eq then
		inst = table.clone(c)
		inst.eq = eq
	end
	return Stats.compute(Characters.get(c.id), inst, (Items.gear(inst, State.p.items)))
end

function State.powerOf(uid: string): number
	local power = powers[uid]
	if not power then
		power = Stats.power(State.statsOf(uid))
		powers[uid] = power
	end
	return power
end

State.look = Stats.look -- pass this to Sprite.character as the stage

-- Finished categories whose reward is still waiting. Counted again only when the book grows.
function State.readySets(): { string }
	local n = State.count(State.p.book)
	if n ~= countedAt then
		countedAt = n
		complete = {}
		local found: { [string]: number } = {}
		for id in State.p.book do
			local def = Characters.get(id)
			if def then
				local cat = def.category
				found[cat] = (found[cat] or 0) + 1
				if found[cat] == #Characters.byCategory[cat] then
					table.insert(complete, cat)
				end
			end
		end
		table.sort(complete)
	end
	local out = {}
	for _, cat in complete do
		if not State.p.claimed["cat:" .. cat] then
			table.insert(out, cat)
		end
	end
	return out
end

function State.has(key: string): number
	local v = State.p[key]
	return if type(v) == "number" then v else State.p.mats[key] or 0
end

function State.canPay(cost: { [string]: number }): boolean
	for key, n in cost do
		if State.has(key) < n then
			return false
		end
	end
	return true
end

function State.count(map: any): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

function State.wearer(itemUid: string): (string?, string?)
	local map = wornBy
	if not map then
		map = {}
		for uid, c in State.p.chars do
			for slot, worn in c.eq or {} do
				(map :: any)[worn] = { uid, slot }
			end
		end
		wornBy = map
	end
	local found = (map :: any)[itemUid]
	if found then
		return found[1], found[2]
	end
	return nil, nil
end

-- Which team a hero is on and in which place. The active team comes first.
function State.place(uid: string): (number?, number?)
	local active = State.p.team
	local spot = table.find(State.p.teams[active].slots, uid)
	if spot then
		return active, spot
	end
	for i, team in State.p.teams do
		spot = table.find(team.slots, uid)
		if spot then
			return i, spot
		end
	end
	return nil, nil
end

function State.onTeam(uid: string): boolean
	return State.place(uid) ~= nil
end

-- Why a hero cannot be released or used up, or nil when it can.
function State.protected(uid: string): string?
	local c = State.p.chars[uid]
	if c.lk then
		return "Locked"
	elseif c.fv then
		return "Favorite"
	elseif State.onTeam(uid) then
		return "On a team"
	end
	return nil
end

function State.itemCapacity(): number
	return Config.ITEM_CAPACITY + (State.pass("storage") and Config.CAPACITY_PASS_BONUS or 0)
end

-- Progress towards a quest, and whether it can be claimed or has been.
function State.quest(q: any, daily: boolean?): (number, boolean, boolean)
	local p = State.p
	local n = p.stats[q.stat] or 0
	if daily then
		n -= p.daily.base[q.stat] or 0
		return math.min(n, q.goal), n >= q.goal and not p.daily.claimed[q.id], p.daily.claimed[q.id] == true
	end
	return math.min(n, q.goal), n >= q.goal and not p.claimed[q.id], p.claimed[q.id] == true
end

-- The extra reward for claiming all three daily quests: how many are claimed, ready, claimed.
function State.dailyAll(): (number, boolean, boolean)
	local daily = State.p.daily
	local n = 0
	for _, id in daily.list do
		n += daily.claimed[id] and 1 or 0
	end
	local claimed = daily.claimed[Quests.dailyAll.id] == true
	return n, n >= Quests.dailyAll.goal and not claimed, claimed
end

function State.journeyStep(): any
	for _, q in Quests.journey do
		if not State.p.claimed[q.id] then
			return q
		end
	end
	return nil
end

-- Number of rewards waiting, for menu badges.
function State.claimable(): (number, number, number)
	local p = State.p
	local quests, book = 0, 0
	for _, q in Quests.daily do
		if table.find(p.daily.list, q.id) then
			local _, ready = State.quest(q, true)
			quests += ready and 1 or 0
		end
	end
	local _, allReady = State.dailyAll()
	quests += allReady and 1 or 0
	local step = State.journeyStep()
	if step then
		local _, ready = State.quest(step)
		quests += ready and 1 or 0
	end
	local achievements = 0
	for _, q in Quests.achievements do
		local _, ready = State.quest(q)
		achievements += ready and 1 or 0
	end
	if not p.login.claimed then
		quests += 1
	end
	local found = State.count(p.book)
	for _, m in Quests.bookMilestones do
		if found >= m.count and not p.claimed[m.id] then
			book += 1
		end
	end
	return quests, book + #State.readySets(), achievements
end

return State
