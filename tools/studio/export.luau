-- Edit mode. Packs every script that differs from the files in src, so they can be saved to disk.
-- 1. Run tools/checksums.ps1 and paste its comma list into HAVE.
-- 2. Run this. It says how many bins there are, and the total of the whole game.
-- 3. Run `return _G.X(1)`, `return _G.X(2)`, ... each in its own call, all in one message.
--    Each answer is too long for the chat, so Claude Code saves it to a tool-results file.
-- 4. Run tools/unpack.ps1 -In <that tool-results folder>, then tools/checksums.ps1 again.
--    Its count and total must equal the ones printed here.
local HAVE = ""

local have = {}
for k in HAVE:gmatch("%d+") do
	have[tonumber(k)] = true
end
local function sum(s)
	local a, c = 1, 0
	for i = 1, #s do
		a = (a + s:byte(i)) % 65521
		c = (c + a) % 65521
	end
	return c * 65536 + a
end

local list, total, count = {}, 0, 0
for _, root in { game.ServerScriptService, game.ReplicatedStorage, game.StarterPlayer, game.StarterGui, game.ServerStorage, game.ReplicatedFirst } do
	for _, m in root:GetDescendants() do
		if m:IsA("LuaSourceContainer") then
			local s = m.Source
			local k = sum(s)
			total = (total + k) % 4294967296
			count += 1
			if not have[k] then
				table.insert(list, "@@@FILE " .. m:GetFullName() .. "|" .. m.ClassName .. "|" .. #s .. "|" .. k .. "\n" .. s .. "\n")
			end
		end
	end
end
table.sort(list, function(a, b)
	return #a > #b
end)

local bins = {}
for _, text in list do
	local placed = false
	for i, bin in bins do
		if #bin + #text <= 93500 then
			bins[i] = bin .. text
			placed = true
			break
		end
	end
	if not placed then
		table.insert(bins, text)
	end
end
-- Padded, so that even a small bin is long enough to be saved to a file.
_G.X = function(k)
	return bins[k] .. string.rep("~", 93800 - #bins[k])
end
return ("%d scripts, total %d. %d changed, in %d bins."):format(count, total, #list, #bins)
