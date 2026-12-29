-- Edit mode. Loads every client module once and lists the ones that fail. Expect "49 modules, bad: "
-- (more when you add some). It finds syntax and loading mistakes, not mistakes inside functions.
local copy = game.StarterPlayer.StarterPlayerScripts.Client:Clone()
copy.Name = "CompileCheck"
copy.Main:Destroy()
copy.Parent = game.ReplicatedStorage
local n, bad = 0, {}
for _, m in copy:GetDescendants() do
	if m:IsA("ModuleScript") then
		n += 1
		local ok, err = pcall(require, m)
		if not ok then
			table.insert(bad, m.Name .. ": " .. tostring(err))
		end
	end
end
copy:Destroy()
return n .. " modules, bad: " .. table.concat(bad, " / ")
