--!strict
-- Checks the job lists in CharacterData.Jobs. In the command bar:
--   print(require(game.ServerScriptService.Tools.JobCheck).report("ModuleName"))
-- Leave the name out to check everything.
local RS = game:GetService("ReplicatedStorage")
local LookSpec = require(RS.UIAssets.LookSpec)
local JobCheck = {}

local STYLES = {}
for w in ("slash smash stab punch kick claw bite arrow laser bolt orb spark flame ice water leaf star note book coin ball puck card wrench"):gmatch("%a+") do
	STYLES[w] = true
end

local function read(module: Instance): any
	local copy = module:Clone()
	copy.Parent = module.Parent
	local ok, data = pcall(require :: any, copy)
	copy:Destroy()
	return ok, data
end

local function key(name: string): string
	return (name:lower():gsub("[^%w]", ""))
end

function JobCheck.report(only: string?): string
	local seen: { [string]: string } = {}
	local ok0, old = read(RS.CharacterData.Professions)
	for _, field in ok0 and old or {} do
		for line in field.jobs:gmatch("[^\n]+") do
			seen[key(line:match("^[^|]+") :: string)] = "Professions"
		end
	end
	local errors, summary = {}, {}
	local function bad(where: string, text: string)
		table.insert(errors, where .. ": " .. text)
	end
	local list = RS.CharacterData.Jobs:GetChildren()
	table.sort(list, function(a, b)
		return (a.Name == only) ~= (b.Name == only) and b.Name == only or (a.Name == only) == (b.Name == only) and a.Name < b.Name
	end)
	for _, module in list do
		local ok, data = read(module)
		local mine = not only or module.Name == only
		if not ok then
			if mine then
				bad(module.Name, "does not load: " .. tostring(data))
			end
			continue
		end
		local jobs, people = 0, 0
		for _, field in data do
			for line in field.jobs:gmatch("[^\n]+") do
				local p = line:split("|")
				local name = p[1]
				local k = key(name)
				if mine and seen[k] then
					bad(name, "already in " .. seen[k])
				end
				seen[k] = seen[k] or module.Name
				jobs += 1
				people += tonumber(p[2]) or 0
				if not mine then
					continue
				end
				if #p ~= 9 then
					bad(name, "has " .. #p .. " columns, needs 9")
					continue
				end
				local n = tonumber(p[2])
				if not n or n < 3 or n > 24 then
					bad(name, "count must be 3 to 24")
				end
				if #name > 30 then
					bad(name, "name is longer than 30 letters")
				end
				for _, hat in p[3]:split(",") do
					if hat ~= "-" and not LookSpec.hat[hat] then
						bad(name, "unknown hat " .. hat)
					end
				end
				local problem = LookSpec.check("s1 top=" .. p[4] .. " c=red/white")
				if problem then
					bad(name, problem)
				end
				for _, tool in p[5]:split(",") do
					if tool ~= "-" and not LookSpec.held[tool] then
						bad(name, "unknown tool " .. tool)
					end
				end
				local colors = p[6]:split(",")
				if #colors < 3 then
					bad(name, "needs three colours")
				end
				for _, c in colors do
					if not LookSpec.colors[c] then
						bad(name, "unknown colour " .. c)
					end
				end
				for _, s in p[7]:split(",") do
					if not STYLES[s] then
						bad(name, "unknown style " .. s)
					end
				end
				local words, had = p[8]:split(","), {}
				if #words ~= 6 then
					bad(name, "needs six skill words, has " .. #words)
				end
				for _, w in words do
					if #w < 3 or #w > 20 then
						bad(name, "skill word length: " .. w)
					end
					if had[w] then
						bad(name, "repeats " .. w)
					end
					had[w] = true
				end
				if #p[9] < 25 or #p[9] > 130 then
					bad(name, "fact is " .. #p[9] .. " letters, wants 25 to 130")
				end
			end
		end
		table.insert(summary, module.Name .. ": " .. jobs .. " jobs, " .. people .. " people")
	end
	local more = #errors > 60 and "\n..." .. (#errors - 60) .. " more" or ""
	return table.concat(summary, "\n") .. "\nErrors: " .. #errors .. "\n" .. table.concat(errors, "\n", 1, math.min(#errors, 60)) .. more
end

return JobCheck
