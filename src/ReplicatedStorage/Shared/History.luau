--!strict
--[[
	The history update: famous people from the past, and the Road of History, a row of gifts for
	meeting them. Every step pays once per profile. Steps may give free History Cases, a hero, or a
	normal reward. `claimed` in the profile remembers the ids, so they never change.
]]
local RS = game:GetService("ReplicatedStorage")
local Characters = require(RS.CharacterData.Characters)

local History = { CATEGORY = "Historical", CASE = "history" }

-- Everyone who counts: the hand-made heroes of the category, not its Echoes.
History.list = {} :: { any }
for _, def in Characters.byCategory[History.CATEGORY] do
	if def.source == "authored" then
		table.insert(History.list, def)
	end
end

function History.counts(def: any): boolean
	return def ~= nil and def.category == History.CATEGORY and def.source == "authored"
end

-- How many of them a book knows.
function History.found(book: { [string]: any }): number
	local n = 0
	for _, def in History.list do
		n += book[def.id] and 1 or 0
	end
	return n
end

History.road = {
	{ id = "hist0", count = 0, cases = 3 },
	{ id = "hist1", count = 6, cases = 2, reward = { gems = 20 } },
	{ id = "hist2", count = 12, cases = 4, reward = { essence = 60 } },
	{ id = "hist3", count = 18, hero = "joan_of_arc" },
	{ id = "hist4", count = 25, cases = 8, reward = { gems = 80 } },
	{ id = "hist5", count = 32, hero = "napoleon_bonaparte" },
	{ id = "hist6", count = 40, hero = "alexander_the_great" },
	{ id = "hist7", count = #History.list - 1, reward = { gems = 1500, rift_key = 15, tome_master = 3 } },
} :: { any } -- the last one leaves out one person, because the secret one may never turn up

function History.step(id: any): any
	for _, step in History.road do
		if step.id == id then
			return step
		end
	end
	return nil
end

-- Steps that can be claimed right now.
function History.ready(p: any): number
	local found, n = History.found(p.book), 0
	for _, step in History.road do
		n += found >= step.count and not p.claimed[step.id] and 1 or 0
	end
	return n
end

return History
