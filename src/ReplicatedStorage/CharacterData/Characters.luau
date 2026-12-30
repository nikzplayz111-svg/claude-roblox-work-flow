--!strict
--[[
	The character database: every Roster row, the Echoes and the working people.

	Loading lists all of them but only as { id, name, category, family, rarity, source }.
	The rest of a hero (stats, skills, look, bio) is compiled the first time any of it is
	read, so 10,000+ heroes cost milliseconds to load instead of many seconds.
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Rarity = require(RS.Shared.Rarity)
local Categories = require(script.Parent.Categories)
local Factory = require(script.Parent.Factory)
local Forge = require(script.Parent.Forge)

local Characters = {
	list = {} :: { any },
	byId = {} :: { [string]: any },
	byCategory = {} :: { [string]: { any } },
	errors = {} :: { string },
}

local rows: { [any]: any } = {} -- entry -> its row, or its number within a job

local lazy = {}
function lazy.__index(entry: any, key: any): any
	setmetatable(entry, nil)
	local row = rows[entry]
	rows[entry] = nil
	if type(row) == "number" then
		row = Forge.person(entry.category, row)
	end
	for k, v in Factory.compile(entry.category, row, entry.source, entry.id) do
		entry[k] = v
	end
	return rawget(entry, key)
end

local function add(id: string, name: string, category: string, rarity: string, source: string, row: any)
	if Characters.byId[id] then
		table.insert(Characters.errors, "duplicate character id " .. id)
		return
	end
	local entry = setmetatable({ id = id, name = name, category = category, family = Categories.familyOf[category], rarity = rarity, source = source }, lazy)
	rows[entry] = row
	Characters.byId[id] = entry
	table.insert(Characters.byCategory[category], entry)
end

for _, cat in Categories.all do
	Characters.byCategory[cat] = {}
end

for _, module in script.Parent.Roster:GetChildren() do
	if module:IsA("ModuleScript") then
		for category, list in (require :: any)(module) do
			for _, row in list do
				if Characters.byCategory[category] and row[1] and Rarity.byName[row[2]] then
					add(Factory.id(row[1]), row[1], category, row[2], Categories.familyOf[category] == "Anime" and "anime" or "authored", row)
				else
					table.insert(Characters.errors, module.Name .. "/" .. tostring(row[1]) .. ": bad category or rarity")
				end
			end
		end
	end
end

local function byRarity(cat: string)
	table.sort(Characters.byCategory[cat], function(a, b)
		local ra, rb = Rarity.index(a.rarity), Rarity.index(b.rarity)
		if ra ~= rb then
			return ra < rb
		end
		return a.id < b.id
	end)
end

for _, cat in Categories.order do
	for i = 1, Config.ECHOES_PER_CATEGORY do
		local row = Forge.row(cat, i)
		add("echo_" .. Factory.id(cat) .. "_" .. i, row[1], cat, row[2], "echo", row)
	end
	byRarity(cat)
end
for _, cat in Categories.anime do
	byRarity(cat)
end

for _, field in Categories.fields do
	for _, job in field.jobs do
		local prefix = Forge.personId(job, 0):sub(1, -2)
		for i = 1, Categories.jobs[job].count do
			local name, rarity = Forge.personHead(job, i)
			add(prefix .. i, name, job, rarity, "job", i)
		end
	end
end

for _, cat in Categories.all do
	table.move(Characters.byCategory[cat], 1, #Characters.byCategory[cat], #Characters.list + 1, Characters.list)
end

if #Characters.errors > 0 then
	warn("[Characters] " .. #Characters.errors .. " content errors:\n" .. table.concat(Characters.errors, "\n"))
end

function Characters.get(id: string): any
	return Characters.byId[id]
end

return Characters
