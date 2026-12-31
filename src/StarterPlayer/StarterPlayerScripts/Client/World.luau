--!strict
--[[
	A room of blocks behind the interface: purple sky, a checkered floor, and things that stand in it.
	The start screen, the cases and every big reveal use it. Nothing of it is made with low effects.
		local world = World.open(layer, color, o?)   nil with low effects; ends together with layer
		world.figure(label, key, grid, size, o?)     blocks that follow an empty label of the interface
		world.word(owner, text, color, x, y, high)   big block letters that drop in
		world.rays / world.pillar                    shapes of light behind something
		world.light(color)  world.wave(...)  world.burst(...)
	Places are given in pixels of the interface, like everywhere else. owner: they go when it goes.
]]
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UI = require(script.Parent.UI)
local Blocks = require(script.Parent.Blocks)

local World = {}
local PER = 20 -- pixels of the interface per stud
local FOV = 30
local HALF = math.tan(math.rad(FOV / 2))
local FRONT = 6 -- figures stand this far in front, so they can turn without touching the floor
local WHITE = Color3.new(1, 1, 1)

-- Several can be open for a moment (one case after the other); the newest has the camera.
local open: { any } = {}
local before: any = nil

local function layers()
	local covered = false
	for _, w in open do
		covered = covered or w.covers
	end
	UI.screenLayer.Visible, UI.topLayer.Visible = not covered, not covered
end

--[[ o.keep: the screens under it stay visible (the start screen is one itself). o.line: where the floor ends.
	o.camera(time): yaw, pitch, x, y and how near the camera is, instead of a slow sway. ]]
function World.open(layer: Instance, color: Color3, o: any?): any
	if UI.low then
		return nil
	end
	local opt = o or {}
	local W, H = UI.W, UI.H
	local camera = workspace.CurrentCamera
	if #open == 0 then
		before = { camera.CameraType, camera.FieldOfView, camera.CFrame, Blocks.light() }
	end
	local self: any = { covers = not opt.keep, shake = 0, FRONT = FRONT, PER = PER, time = 0 }
	table.insert(open, self)
	camera.CameraType, camera.FieldOfView = Enum.CameraType.Scriptable, FOV
	UI.window(true)
	UI.rim(1)
	layers()

	local far = H / PER / 2 / HALF
	local folder = Instance.new("Folder")
	folder.Name = "World"
	folder.Parent = workspace
	self.folder = folder
	local set = Blocks.stage({
		parent = folder, w = W / PER, h = H / PER, far = far, line = opt.line or 0.5, gap = opt.gap or 8, check = true,
		dungeon = { palette = { 0x2B1C78, 0x8A45B8, 0x3A2A78, 0x4B3696, 0xB56CFF }, weather = "stars", seed = 7 },
	})

	local things: { any } = {}
	local function near(z: number): number
		return (far - z) / far
	end
	self.near = near
	-- from pixels of the interface to studs, for something that stands z studs in front
	local function spot(x: number, y: number, z: number): Vector3
		return Vector3.new((x - W / 2) / PER * near(z), (H / 2 - y) / PER * near(z), z)
	end
	self.spot = spot

	--[[ size: how wide the label is when it stands still. o: deep (pixels thick), pivot (another label it turns
		around), turn() (degrees), spin (whirls in, then sways). Returns { paint(color) }, which makes it a shape of light. ]]
	function self.figure(label: GuiObject, key: string, grid: any, size: number, how: any?): any
		local f = how or {}
		local root = Blocks.figure(key, grid, size / grid.w / PER * near(FRONT), f.deep or 5)
		root.Parent = folder
		local parts = {}
		for _, p in root:GetChildren() do
			local weld = p:FindFirstChildOfClass("Weld") :: Weld
			table.insert(parts, { p = p, weld = weld, size = (p :: BasePart).Size, at = weld.C0.Position })
		end
		local thing = { owner = label, t = 0 } :: any
		local scale = 1
		local function middle(g: GuiObject): Vector3
			local at = (g.AbsolutePosition + g.AbsoluteSize / 2 + GuiService:GetGuiInset()) / UI.scale
			return spot(at.X, at.Y, FRONT)
		end
		function thing.step()
			if not label.Visible then
				root.CFrame = Blocks.AWAY
				return
			end
			local s = math.max(label.AbsoluteSize.X / UI.scale / size, 0.02)
			if math.abs(s - scale) > 0.004 then
				scale = s
				for _, q in parts do
					q.p.Size = q.size * s
					q.weld.C0 = CFrame.new(q.at * s)
				end
			end
			local yaw = f.turn and f.turn() or 0
			if f.spin and UI.motion then
				local k = math.clamp(thing.t / 0.75, 0, 1)
				yaw = -420 * (1 - k) ^ 3 + math.sin(math.max(thing.t - 0.6, 0) * 1.5) * 30 * k
			end
			local at = middle(label)
			local mid = f.pivot and f.pivot.Parent and middle(f.pivot) or at
			root.CFrame = Blocks.BASE * CFrame.new(mid) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.new(at - mid) * CFrame.Angles(0, 0, -math.rad(label.AbsoluteRotation))
		end
		function thing.destroy()
			root:Destroy()
		end
		function thing.paint(c: Color3)
			Blocks.paint(root, c, true)
		end
		table.insert(things, thing)
		thing.step()
		return thing
	end

	-- high: how tall the letters are, in pixels
	function self.word(owner: Instance, text: string, ink: Color3, x: number, y: number, high: number)
		local z = FRONT + 3 -- out of the shadow of what stands above it
		local w = Blocks.words(text, high / PER / 24 * near(z), ink, false, folder)
		local at = Blocks.BASE * CFrame.new(spot(x, y, z))
		local thing = { owner = owner, t = UI.motion and 0 or 9, destroy = w.destroy } :: any
		function thing.step()
			Blocks.pose(w, thing.t, at)
		end
		table.insert(things, thing)
		thing.step()
	end

	local function light(size: Vector3, c: Color3, clear: number): Part
		local p = Blocks.part(size, c, folder)
		p.Material, p.CastShadow, p.Transparency = Enum.Material.Neon, false, clear
		return p
	end
	-- Beams that go around behind a point. The color of what it returns can be changed while they turn.
	function self.rays(owner: Instance, x: number, y: number, c: Color3, n: number, clear: number?): any
		local at = spot(x, y, -1.5)
		local beams = {}
		for i = 1, n do
			beams[i] = light(Vector3.new(W / PER * 1.5, i % 2 == 0 and 0.5 or 1.1, 0.05), c, clear or 0.8)
		end
		local thing = { owner = owner, t = 0, color = c } :: any
		local shown = c
		function thing.step()
			for i, b in beams do
				b.CFrame = Blocks.BASE * CFrame.new(at.X, at.Y, at.Z - i * 0.02) * CFrame.Angles(0, 0, math.rad(i / n * 180 + (UI.motion and thing.t * 13 or 0)))
				if thing.color ~= shown then
					b.Color = thing.color
				end
			end
			shown = thing.color
		end
		function thing.destroy()
			for _, b in beams do
				b:Destroy()
			end
		end
		table.insert(things, thing)
		thing.step()
		return thing
	end
	-- A pillar of light from the floor at (x, y) up into the sky.
	function self.pillar(owner: Instance, x: number, y: number, wide: number, c: Color3)
		local foot = spot(x, y, -0.8)
		local tall = H / PER * 1.6
		local bars = {}
		for i, k in { 1, 0.66, 0.36 } do
			local p = light(Vector3.new(0.1, tall, 0.1), c:Lerp(WHITE, (i - 1) * 0.12), 0.95 - i * 0.03)
			p.CFrame = Blocks.BASE * CFrame.new(foot.X, foot.Y + tall / 2, foot.Z + i * 0.05)
			bars[i] = { p = p, wide = wide / PER * k }
		end
		local thing = { owner = owner, t = 0 } :: any
		function thing.step()
			local k = math.min(thing.t / 0.22, 1)
			local pulse = 1 + (UI.motion and math.sin(thing.t * 9) * 0.05 or 0)
			for _, b in bars do
				b.p.Size = Vector3.new(b.wide * (1 - (1 - k) ^ 3) * pulse + 0.05, tall, 0.05)
			end
		end
		function thing.destroy()
			for _, b in bars do
				b.p:Destroy()
			end
		end
		table.insert(things, thing)
		thing.step()
	end

	-- high: about how far the blocks jump, 1 is a lot
	function self.wave(x: number, y: number, c: Color3, reach: number, high: number)
		local p = spot(x, y, 0)
		set.wave(p.X, p.Y, c, reach / PER, UI.motion and high or 0)
	end
	function self.burst(x: number, y: number, colors: { Color3 }, n: number, power: number, size: number?, glow: boolean?)
		if UI.motion then
			local p = spot(x, y, FRONT)
			set.burst(p.X, p.Y, colors, n, power, size, glow, FRONT)
		end
	end
	-- Another colour runs through the floor and into the sky.
	function self.light(c: Color3)
		set.tint(c)
		self.wave(W / 2, H * 0.72, c, W * 0.9, 0.55)
	end

	local function look(dt: number)
		self.time += dt
		local t = self.time
		self.shake = math.max(self.shake - dt * 26, 0)
		if open[#open] ~= self then
			return
		end
		local yaw, pitch, x, y, zoom = 0, 0, 0, 0, 1
		if opt.camera then
			yaw, pitch, x, y, zoom = opt.camera(t)
		elseif UI.motion then
			yaw, pitch = math.sin(t * 0.5) * 4, math.sin(t * 0.37) * 1.2
		end
		local s = UI.motion and self.shake * 0.02 or 0
		local away = camera.ViewportSize.Y / 2 / (HALF * UI.scale * PER)
		camera.CFrame = Blocks.BASE * CFrame.new(x + (math.random() - 0.5) * s, y + (math.random() - 0.5) * s, 0) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(-math.rad(pitch), 0, 0) * CFrame.new(0, 0, away / zoom)
	end
	local conn = RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.05)
		for i = #things, 1, -1 do
			local thing = things[i]
			if not thing.owner.Parent then
				thing.destroy()
				table.remove(things, i)
			else
				thing.t += dt
				thing.step()
			end
		end
		set.step(dt)
		look(dt)
	end)
	set.tint(color)
	look(0)

	local over = false
	function self.close()
		if over then
			return
		end
		over = true
		conn:Disconnect()
		set.destroy()
		folder:Destroy()
		table.remove(open, table.find(open, self))
		layers()
		if #open == 0 then
			camera.CameraType, camera.FieldOfView, camera.CFrame = before[1], before[2], before[3]
			before[4]()
			UI.window(false)
		end
	end
	layer.Destroying:Connect(self.close)
	return self
end

return World
