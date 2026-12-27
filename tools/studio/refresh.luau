-- Edit mode. Run before the tests: Studio remembers modules it already loaded, so without this the
-- tests would run the code from before your change. Swaps the folders for fresh copies.
local S = game.ServerScriptService
local R = game.ReplicatedStorage
for _, path in { S.Combat, S.Services, S.Tools, R.Shared, R.CharacterData, R.AbilityData, R.ItemData, R.DungeonData, R.CaseData, R.QuestData, R.UIAssets } do
	local copy = path:Clone()
	local name, parent = path.Name, path.Parent
	path:Destroy()
	copy.Name = name
	copy.Parent = parent
end
return "fresh"
