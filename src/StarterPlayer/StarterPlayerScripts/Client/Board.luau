--!strict
--[[
	The battlefield as a flat board in the 3D world, filmed by the real camera.
	Moving, zooming, shaking and tilting then only moves the camera. On the screen itself
	every zoom step would lay out thousands of pixel boxes again, which halved the frame rate.
	The buttons stay on the screen, in front of it.
	With solid = true the board is see-through and stands in a world of blocks (Blocks): the ground, the
	scenery and the fighters are real, just behind the board, and bars, numbers and effects are drawn on it.
		board.place(dungeon)          builds the land
		board.solid(top, label, ...)  blocks that follow a label, wherever it is moved or turned
		board.words(text, color, t)   big block letters that drop in and burst
		board.calm(on)                low effects in the middle of a fight: no shadows, glow, debris or jumping ground
]]
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local UI = require(script.Parent.UI)
local Theme = require(script.Parent.Theme)
local Blocks = require(script.Parent.Blocks)

local Board = {}

local PER_STUD = 20 -- board pixels per stud
local EDGE = 400 -- dark rim, seen when the window is wider or taller than the fight
local PLACE = Vector3.new(0, 3000, 0)
local FOV = 30

-- The game is flat, so the sky, haze and film look of the 3D world only spoil the colours.
local function plain()
	if Lighting:FindFirstChild("Plain") then
		return
	end
	for _, o in Lighting:GetChildren() do
		if o:IsA("PostEffect") then
			o.Enabled = false
		elseif o:IsA("Atmosphere") then
			o:Destroy()
		end
	end
	local grade = Instance.new("ColorGradingEffect")
	grade.Name = "Plain"
	grade.TonemapperPreset = Enum.TonemapperPreset.Retro
	grade.Parent = Lighting
end

-- stage: the frame on the screen that the board should fill at zoom 1. W, H: its size.
function Board.new(stage: Frame, W: number, H: number, solid: boolean?): any
	plain()
	local dark = solid and Blocks.light() or nil
	local cw, ch = W + EDGE * 2, H + EDGE * 2
	local part = Instance.new("Part")
	part.Name = "Board"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(cw / PER_STUD, ch / PER_STUD, 0.05)
	part.CFrame = CFrame.new(PLACE)
	part.Parent = workspace
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Board"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(cw, ch)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.LightInfluence = 0
	gui.MaxDistance = 2000 -- AlwaysOnTop would hide the whole board
	gui.ClipsDescendants = true
	gui.Active = false
	gui.ResetOnSpawn = false
	gui.Adornee = part
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	if not solid then
		UI.frame(gui, { 0, 0, 0, 0 }, Theme.night)
	end
	local world = UI.frame(gui, { EDGE, EDGE, W, H }, nil, { Name = "World" })

	local camera = workspace.CurrentCamera
	local before = { camera.CameraType, camera.FieldOfView, camera.CFrame }
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FOV
	UI.window(true)

	local self = { world = world }
	local half = math.tan(math.rad(FOV / 2))
	-- blocks ---------------------------------------------------------------------
	local BASE = Blocks.BASE
	local set: any = nil
	local followers: { any } = {}
	local letters: { any } = {}
	local figures = Instance.new("Folder")
	figures.Name = "Figures"
	figures.Parent = workspace
	self.px = 1 / PER_STUD
	local calm = false
	function self.calm(on: boolean)
		if not solid then
			return
		end
		calm = on
		Lighting.GlobalShadows = not on
		local glow = Lighting:FindFirstChild("BlockGlow")
		if glow then
			(glow :: BloomEffect).Enabled = not on
		end
	end
	-- from pixels of the picture to studs from its middle
	local function studs(x: number, y: number): (number, number)
		return (x - W / 2) / PER_STUD, (H / 2 - y) / PER_STUD
	end
	-- Builds a land around the board. Returns where its ground ends, in pixels from the top.
	function self.place(dungeon: any, line: number, plainly: boolean?): number
		if set then
			set.destroy()
		end
		set = Blocks.stage({ w = W / PER_STUD, h = H / PER_STUD, far = H / PER_STUD / 2 / half, dungeon = dungeon, line = line, plain = plainly })
		return math.floor(H * line)
	end
	--[[ root: a figure of Blocks. It follows label for as long as that exists and shows when top does.
		depth: studs behind the board. Fighters lower on the picture (ZIndex of top) stand in front. ]]
	function self.solid(top: GuiObject, label: GuiObject, root: Part, depth: number)
		root.Parent = figures
		table.insert(followers, { top = top, label = label, root = root, depth = depth })
	end
	function self.wave(x: number, y: number, color: Color3, reach: number, high: number)
		if set and not calm then
			local a, b = studs(x, y)
			set.wave(a, b, color, reach / PER_STUD, high)
		end
	end
	function self.burst(x: number, y: number, colors: { Color3 }, n: number, power: number, size: number?, glow: boolean?)
		if set and not calm then
			local a, b = studs(x, y)
			set.burst(a, b, colors, n, power, size, glow)
		end
	end
	-- Letters hang in front of the camera, above the fighters, and burst at the end.
	-- A long name takes two lines.
	function self.words(text: string, color: Color3, time: number)
		for _, w in letters do
			w.time = math.min(w.time, w.t + 0.05)
		end
		local lines = { text }
		if #text > 14 then
			local best: number? = nil
			for i = 1, #text do
				if text:sub(i, i) == " " and (not best or math.abs(i - #text / 2) < math.abs(best - #text / 2)) then
					best = i
				end
			end
			if best then
				lines = { text:sub(1, best - 1), text:sub(best + 1) }
			end
		end
		local longest = 7
		for _, line in lines do
			longest = math.max(longest, #line)
		end
		local px = math.min(W * 0.62 / PER_STUD / (longest * 20), 0.15)
		for i, line in lines do
			local w = Blocks.words(line, px, color, false, figures)
			table.insert(letters, { w = w, t = (1 - i) * 0.25, time = time, color = color, down = (i - (#lines + 1) / 2) * w.h * 1.02 })
		end
	end
	local middle = Vector3.zero
	local near = 1
	function self.step(dt: number)
		if set then
			set.step(dt)
		end
		for i = #followers, 1, -1 do
			local f = followers[i]
			local label = f.label
			if not f.top.Parent then
				f.root:Destroy()
				table.remove(followers, i)
			elseif not (f.top.Visible and label.Visible and label.Parent) then
				if f.on then
					f.on = false
					f.root.CFrame = Blocks.AWAY
				end
			else
				local at, size, turn = label.AbsolutePosition, label.AbsoluteSize, label.AbsoluteRotation
				local x, y = at.X + size.X / 2 - EDGE, at.Y + size.Y / 2 - EDGE
				local z = f.depth + (110 - math.min(f.top.ZIndex, 110)) * 0.011
				if not f.on or f.x ~= x or f.y ~= y or f.turn ~= turn or f.z ~= z then
					f.on, f.x, f.y, f.turn, f.z = true, x, y, turn, z
					local a, b = studs(x, y)
					f.root.CFrame = BASE * CFrame.new(a, b, -z) * CFrame.Angles(0, 0, -math.rad(turn))
				end
			end
		end
		for i = #letters, 1, -1 do
			local l = letters[i]
			l.t += dt
			local w = l.w
			local high = middle + Vector3.new(0, H / PER_STUD * 0.21 / near - l.down, 0.8)
			if l.t > l.time then
				for n, off in w.offsets do
					if n % 2 == 0 or #w.offsets < 9 then
						set.burst(high.X + off, high.Y, { l.color, l.color:Lerp(Color3.new(1, 1, 1), 0.5) }, 7, 11, 0.32)
					end
				end
				w.destroy()
				table.remove(letters, i)
			else
				Blocks.pose(w, l.t, BASE * CFrame.new(high))
			end
		end
	end

	--[[ Shows the board so that its point (x, y) is at the point (px, py) + (x, y) * zoom of
		the stage. roll is a tilt in degrees around the middle of the picture, yaw and pitch go around it. ]]
	function self.show(px: number, py: number, zoom: number, roll: number?, yaw: number?, pitch: number?)
		local size = stage.AbsoluteSize.X
		if size <= 0 then
			return
		end
		local k = size / W -- screen pixels per board pixel at zoom 1
		local view = camera.ViewportSize
		local corner = stage.AbsolutePosition + GuiService:GetGuiInset()
		local mx, my = ((view.X / 2 - corner.X) / k - px) / zoom, ((view.Y / 2 - corner.Y) / k - py) / zoom
		local far = view.Y / 2 / (half * k * zoom * PER_STUD)
		local a, b = studs(mx, my)
		middle, near = Vector3.new(a, b, 0), zoom
		camera.CFrame = BASE * CFrame.new(a, b, 0) * CFrame.Angles(0, math.rad(yaw or 0), 0) * CFrame.Angles(-math.rad(pitch or 0), 0, 0) * CFrame.new(0, 0, far + 0.025) * CFrame.Angles(0, 0, math.rad(roll or 0))
	end
	function self.close()
		gui:Destroy()
		part:Destroy()
		figures:Destroy()
		if set then
			set.destroy()
		end
		if dark then
			dark()
		end
		camera.CameraType, camera.FieldOfView, camera.CFrame = before[1], before[2], before[3]
		UI.window(false)
	end
	return self
end

return Board
