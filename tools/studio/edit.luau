-- Edit mode. Changes several scripts at once, all or nothing: a wrong or doubled search text, or
-- code that does not compile, stops everything before a single script is touched.
-- Copy this, fill in the middle part. Use [==[ ]==] for texts, since the code contains ]].
local E = game:GetService("ScriptEditorService")
local C = game.StarterPlayer.StarterPlayerScripts.Client
local jobs = {}
local x = ""
local function rep(a, b)
	local p, q = x:find(a, 1, true)
	assert(p, "missing " .. a:sub(1, 90))
	assert(not x:find(a, q + 1, true), "twice " .. a:sub(1, 90))
	x = x:sub(1, p - 1) .. b .. x:sub(q + 1)
end

-- One block like this per script:
x = C.Theme.Source
rep([==[old text]==], [==[new text]==])
jobs[C.Theme] = x

for s, src in jobs do
	local f, err = loadstring(src)
	assert(f, s.Name .. ": " .. tostring(err))
end
for s, src in jobs do
	E:UpdateSourceAsync(s, function()
		return src
	end)
end
return "saved"
