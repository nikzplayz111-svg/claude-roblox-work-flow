-- Edit mode. Really runs every attack, shot, skill and stamp in Effects, stepped to its end.
-- Run it after touching Effects, Films or Moves: a compile check does not find mistakes in there.
-- Expect about 9,450 calls and 0 bad.
local C = game.StarterPlayer.StarterPlayerScripts.Client
local copy = C:Clone()
copy.Name = "CompileCheck"
copy.Main:Destroy()
copy.Parent = game.ReplicatedStorage
local bad, n = {}, 0
local function try(what, f, ...)
	n += 1
	local ok, err = pcall(f, ...)
	if not ok and #bad < 8 then
		table.insert(bad, what .. ": " .. tostring(err))
	end
end
for _, m in copy:GetDescendants() do
	if m:IsA("ModuleScript") then
		try(m.Name, require, m)
	end
end
require(copy.Sfx).play = function() end
local Effects, Moves = require(copy.Effects), require(copy.Moves)
local holder = Instance.new("Folder")
local worst, worstName = 0, ""
local source = C.Effects.Source
for _, px in { 3, 2 } do
	local layer = Instance.new("Frame")
	layer.Parent = holder
	local fx = Effects.new(layer)
	fx.px = px
	local function run(what)
		for _ = 1, 40 do
			local t = os.clock()
			try(what .. " step", fx.step, 1 / 30)
			local took = os.clock() - t
			if took > worst then
				worst, worstName = took, what
			end
		end
		task.wait()
	end
	for style in Effects.styleColor do
		for _, melee in { true, false } do
			for _, held in { "none", "sword", "hammer", "bow", "ball", "camera", "guitar" } do
				local class = Moves.classOf(style, melee, held)
				for move = 1, 4 do
					for _, dir in { 1, -1 } do
						try(style .. " " .. class, fx.attack, style, class, 300, 200, dir, move)
					end
				end
			end
		end
		for _, dir in { 1, -1 } do
			try(style .. " shot", fx.shoot, style, 300, 200, 300 + 200 * dir, 220, nil, dir > 0)
		end
		run(style)
	end
	for kind in source:gmatch("function play%.(%w+)") do
		for _, big in { false, true } do
			try(kind, fx.play, kind, 300, 200, big, 100, 200)
			try(kind .. " omen", fx.omen, kind, 300, 200, 0.6, big)
		end
		run(kind)
	end
	for stamp in source:match("local STAMPS.-\n}\n"):gmatch("\n\t(%w+) = {") do
		for _, size in { 30, 70, 150 } do
			try("stamp " .. stamp, fx.stamp, stamp, 100, 100, size, Color3.new(1, 0, 0), {})
		end
	end
	run("stamps")
end
holder:Destroy()
copy:Destroy()
return ("%d calls, %d bad, slowest step %.0f ms (%s) %s"):format(n, #bad, worst * 1000, worstName, table.concat(bad, "\n"))
