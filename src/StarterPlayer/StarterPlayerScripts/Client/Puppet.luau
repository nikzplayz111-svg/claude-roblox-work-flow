--!strict
--[[
	A character in pieces that move by themselves: legs that step, a torso that bends at the hip,
	an arm with its weapon, and tails, wings and capes.
		local p = Puppet.new(frame, look, variation, evo, left, size)
		p.run, p.kick ... = 1, 0        what it is doing, see REST_STATE
		p.pose(time, dt)                each frame
	Outside a fight p.live(time, dt, x, y) does all of it: standing, walking (p.run) and p.act(keys).
	At rest it looks exactly like the plain picture. Offsets are in pixels of the art (24 across),
	angles in degrees, + is forward; everything is written for someone facing right.
	With low effects a puppet stays one picture and an arm.
	solid(label, mode, layer): somebody else draws the pieces, as blocks (Battle). The labels are then empty
	and only say where each piece is. layer: "back", "leg", "torso" or "arm".
]]
local RS = game:GetService("ReplicatedStorage")
local SpriteArt = require(RS.UIAssets.SpriteArt)
local Sprite = require(script.Parent.Sprite)
local Moves = require(script.Parent.Moves)
local UI = require(script.Parent.UI)

local Puppet = {}

local ARM = SpriteArt.ARM / SpriteArt.SIZE
local FULL = UDim2.fromScale(1, 1)

-- How those without legs get about. Everybody else walks.
local GAITS = {
	frog = "hop", slime = "hop", mimic = "hop", bell = "hop", clock = "hop", page = "hop", crystal = "hop", vault = "stomp", shroom = "stomp",
	golem = "stomp", mech = "stomp", mecha = "stomp", treant = "stomp", ogre = "stomp", elephant = "stomp", bear = "stomp",
	ghost = "float", eye = "float", bat = "float", bee = "float", glider = "float", flame = "float", shark = "float",
	snake = "crawl", worm = "crawl", octopus = "crawl", spider = "scuttle", crab = "scuttle", scorpion = "scuttle", train = "roll",
} :: { [string]: string }
function Puppet.gaitOf(look: string): string
	local beast = look:match("beast=(%a+)")
	return beast and GAITS[beast] or "walk"
end

-- Where something must go so that it turns around x, y (from its middle) instead of its middle.
local function around(turn: number, x: number, y: number): (number, number)
	local a = math.rad(turn)
	local s, c = math.sin(a), math.cos(a)
	return x - (c * x - s * y), y - (s * x + c * y)
end
Puppet.around = around

function Puppet.new(rig: GuiObject, look: string, variation: string?, evo: number?, left: boolean, size: number, solid: ((label: GuiObject, mode: string, layer: string) -> ())?): any
	local held = SpriteArt.heldBy(look)
	local dir = left and -1 or 1
	local pieces: { any } = {}
	local whole = UI.low
	local torso = Instance.new("Frame")
	torso.Name = "Torso"
	torso.Size = FULL
	torso.BackgroundTransparency = 1
	torso.ZIndex = 2

	local self: any = {
		rig = rig, torso = torso, held = held, gait = Puppet.gaitOf(look), dir = dir, size = size, snap = 1,
		stride = 0, -- where it is in its step, in radians; the battle moves it on with the ground covered
		run = 0, -- 0 to 1, how much it is walking
		spread = 0, -- a lunge: front leg out, back leg stretched
		tuck = 0, -- legs pulled up in the air
		kick = 0, -- the front leg flies up
		bend = 0, -- the torso leans at the hip
		dip = 0, -- the torso sinks, for breathing and crouching
		wind = 0, -- how far a cape blows back, in degrees
		busy = 0, -- wings and tails move faster
		arm = nil, art = nil,
	}
	local px = size / 24

	if not whole then
		local at: { [string]: number } = { back = 0, seam = 0, leg = 1 }
		local function add(mode: string, z: number): ImageLabel
			local l = Sprite.label(rig, { Size = FULL, ZIndex = z })
			if solid then
				solid(l, mode, z > 0 and "leg" or "back")
			else
				Sprite.character(l, look, variation, evo, mode, left)
			end
			return l
		end
		local list = SpriteArt.pieces(look)
		local stepping = false
		for i, p in list do
			local low = p.kind == "leg" or p.kind == "hem"
			stepping = stepping or low
			table.insert(pieces, { label = add("piece" .. i, low and at.leg or at.back), kind = p.kind, side = p.side or 1, x = p.x - 11.5, y = p.y - 12, lx = 0, ly = 0, lt = 0, lw = 1 })
		end
		if stepping then
			add("seam", at.seam)
		end
		self.stepping = stepping
	end
	torso.Parent = rig
	self.art = Sprite.label(torso, { Size = FULL, ZIndex = 2 })
	if solid then
		solid(self.art, not whole and "torso" or held and "body" or "", "torso")
	else
		Sprite.character(self.art, look, variation, evo, not whole and "torso" or held and "body" or nil, left)
	end
	if held then
		self.arm = Sprite.label(torso, { Size = UDim2.fromScale(ARM, ARM), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + 5 * dir / 24, 16 / 24), ZIndex = 5 })
		if solid then
			solid(self.arm, "arm", "arm")
		else
			Sprite.character(self.arm, look, variation, evo, "arm", left)
		end
	end

	-- the sleeve between shoulder and hand; at rest the picture has it already
	local limb: Frame? = nil
	local limbOn = false
	if held and not whole then
		local grid = SpriteArt.character(look, variation, evo, "torso")
		local sleeve, edge = grid.px[14 * grid.w + 17], SpriteArt.OUTLINE
		for _, c in grid.px do
			if c >= 0 then
				edge = c -- the first pixel from the top is outline
				break
			end
		end
		local function color(c: number): Color3
			return Color3.fromRGB(bit32.rshift(c, 16), bit32.band(bit32.rshift(c, 8), 255), bit32.band(c, 255))
		end
		if sleeve >= 0 then
			local f = Instance.new("Frame")
			f.Name = "Limb"
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.BorderSizePixel = 0
			f.BackgroundColor3 = color(edge)
			f.ZIndex = 4
			f.Visible = false
			local inner = Instance.new("Frame")
			inner.BorderSizePixel = 0
			inner.BackgroundColor3 = color(sleeve)
			inner.AnchorPoint = Vector2.new(0.5, 0.5)
			inner.Position = UDim2.fromScale(0.5, 0.5)
			inner.Size = UDim2.new(1, 0, 0.5, 0)
			inner.Parent = f
			f.Parent = torso
			limb = f
		end
	end
	-- Puts the hand x, y pixels from where it rests, the weapon turned by sway.
	function self.hand(x: number, y: number, sway: number)
		local arm = self.arm
		if not arm then
			return
		end
		arm.Position = UDim2.fromScale(0.5 + (5 + x) * dir / 24, (16 + y) / 24)
		arm.Rotation = math.floor(sway * dir + 0.5)
		if limb then
			local dx, dy = 1.5 + x, 1.5 + y -- from the shoulder
			local far = math.sqrt(dx * dx + dy * dy)
			local on = far > 3.6 and arm.Visible
			if on then
				limb.Size = UDim2.fromScale(far / 24, 4 / 24)
				limb.Position = UDim2.fromScale(0.5 + (3.5 + dx / 2) * dir / 24, (14.5 + dy / 2) / 24)
				limb.Rotation = math.deg(math.atan2(dy, dx * dir))
			end
			if on ~= limbOn then
				limbOn = on
				limb.Visible = on
			end
		end
	end

	local tx, ty, tt = 0, 0, 0
	local function snap(v: number): number
		return math.floor(v / self.snap + 0.5) * self.snap
	end
	-- moves a piece, but only when something about it changed
	local function put(q: any, x: number, y: number, turn: number, wide: number?)
		turn = math.floor(turn / 2 + 0.5) * 2 * dir
		local ox, oy = around(turn, q.x * dir * px, q.y * px)
		ox, oy = snap(ox + x * dir * px), snap(oy + y * px)
		if q.lx ~= ox or q.ly ~= oy then
			q.lx, q.ly = ox, oy
			q.label.Position = UDim2.new(wide and 0.5 or 0, ox, 0, oy)
		end
		if q.lt ~= turn then
			q.lt = turn
			q.label.Rotation = turn
		end
		if wide and q.lw ~= wide then
			q.lw = wide
			q.label.AnchorPoint = Vector2.new(0.5, 0)
			q.label.Position = UDim2.new(0.5, ox, 0, oy)
			q.label.Size = UDim2.fromScale(wide, 1)
		end
	end

	function self.pose(t: number, _dt: number)
		local run, stride = self.run, self.stride
		for _, q in pieces do
			local kind, side = q.kind, q.side
			if kind == "leg" then
				-- the foot on the ground goes back, the other one swings through the air
				local a = stride + (side > 0 and 0 or math.pi)
				local step = self.gait == "stomp" and 1.7 or 2.3
				local x = -math.cos(a) * step * run
				local y = -math.max(math.sin(a), 0) * 2.2 * run
				local turn = math.cos(a) * 24 * run
				local front = q.x > 0 -- the leg nearer to the enemy
				local s = self.spread
				x += (front and 2.4 or -2.6) * s
				turn += (front and -24 or 30) * s
				local k = self.tuck
				x += (front and 1.2 or -0.8) * k
				y += (front and -1.6 or -0.4) * k
				turn += (front and -38 or 34) * k
				if front then
					x += 3.4 * self.kick
					y -= 2.2 * self.kick
					turn -= 78 * self.kick
				end
				put(q, x, y, turn)
			elseif kind == "hem" then
				put(q, math.cos(stride) * 1.1 * run - 1.4 * self.spread - self.wind * 0.02, 0, 0)
			elseif kind == "cape" or kind == "scarf" then
				put(q, 0, 0, self.wind)
			elseif kind == "foxtails" then
				put(q, 0, 0, math.sin(t * (3 + self.busy * 5)) * (4 + self.busy * 5) + self.wind * 0.4)
			elseif kind == "wings" or kind == "darkwings" then
				local beat = math.sin(t * (2.6 + self.busy * 14))
				put(q, 0, 0, 0, math.floor((0.95 - (0.05 + self.busy * 0.2) * (beat + 1)) * 24 + 0.5) / 24)
			elseif kind == "petals" or kind == "rings" or kind == "aura" then
				put(q, 0, math.floor(math.sin(t * 2) * 1.5 + 0.5) * 0.7, 0)
			elseif kind == "tail" then
				put(q, 0, 0, math.sin(t * (3 + self.busy * 7)) * (7 + self.busy * 8))
			elseif kind == "wing" then
				local fast = self.gait == "float"
				put(q, 0, 0, side * math.sin(t * (fast and 13 or 2.5 + self.busy * 11)) * (fast and 17 or 5 + self.busy * 17))
			elseif kind == "claw" then
				local a = stride + (side > 0 and 0 or math.pi)
				put(q, 0, math.sin(a) * 1.3 * run + math.floor(math.sin(t * 2 + side) + 0.5) * 0.4 * (1 - run), 0)
			end
		end
		local turn = math.floor(self.bend + 0.5) * dir
		if UI.low then
			turn = 0
		end
		-- the hip stays where it is
		local x, y = around(turn, 0, 5.5 * px)
		x, y = snap(x), snap(y + self.dip * px)
		if tx ~= x or ty ~= y then
			tx, ty = x, y
			torso.Position = UDim2.fromOffset(x, y)
		end
		if tt ~= turn then
			tt = turn
			torso.Rotation = turn
		end
	end
	-- a short move of its own, from Moves; reach is how many pixels of the art it covers
	local act: any = nil
	local pose = table.create(8, 0)
	function self.act(keys: any, at: number, reach: number?)
		act = { keys = keys, at = at, reach = reach or 0 }
	end
	function self.live(t: number, dt: number, atX: number, atY: number, late: number?)
		local own = t + (late or 0)
		local lift, turn, squash, ox = 0, 0, 0, 0
		local sway, handX, handY = 0, 0, 0
		local run = self.run
		local wind = math.sin(own * 1.7) * 3
		self.bend, self.dip, self.spread, self.tuck, self.kick, self.busy = 0, 0, 0, 0, 0, run
		local moving = act ~= nil
		if act and t >= act.at + act.keys[1][1] then
			if Moves.sample(act.keys, t - act.at, pose) then
				sway, handX, handY = pose[2], pose[3], pose[4]
				local hip = 0.6 * math.clamp(1 - (math.abs(pose[5]) - 40) / 40, 0, 1)
				self.bend, turn = pose[5] * hip, pose[5] * (1 - hip)
				ox = pose[6] * act.reach
				lift, squash = pose[7] / 3, pose[8]
				if math.abs(pose[5]) < 60 then
					self.spread = math.clamp(math.abs(pose[6]) * 1.6 - 0.6, 0, 1)
				end
				self.kick = Moves.legUp(act.keys, t - act.at)
				self.tuck = math.clamp((lift - 2) / 6, 0, 1) * (1 - self.kick)
				wind = 14
			else
				act, moving = nil, false
			end
		else
			moving = false
		end
		if run > 0.02 then
			self.stride += dt * math.pi * 5.6
			local s = math.abs(math.sin(self.stride))
			if self.gait == "hop" then
				lift += s * 4 * run
			else
				lift += s * 1.4 * run
			end
			self.bend += 7 * run
			sway = sway + math.sin(self.stride) * 20 * run
			wind = 26 * run
		elseif not moving then
			self.dip = math.sin(own * 2.6) > 0.2 and 1 or 0
			local later = math.sin(own * 2.6 - 1) > 0.2 and 1 or 0
			sway, handY = later * 5 - 2, later * 0.4
		end
		if self.gait == "float" then
			lift += 2 + math.floor(math.sin(own * 2.4) * 1.4 + 0.5)
			self.dip = 0
		end
		self.wind += (wind - self.wind) * math.min(dt * 8, 1)
		if self.dip > 0 and not self.stepping then
			self.dip = 0
			squash += 0.035
		end
		local rx, ry = around(turn * dir, 0, math.abs(turn) < 60 and size * 0.46 or 0)
		local w, h = math.floor(size * (1 + squash) + 0.5), math.floor(size * (1 - squash) + 0.5)
		rig.Size = UDim2.fromOffset(w, h)
		rig.Position = UDim2.fromOffset(atX + snap((size - w) / 2 + rx + ox * dir * px), atY + size - h + snap(ry - lift * px))
		rig.Rotation = math.floor(turn * dir + 0.5)
		self.hand(handX, handY, sway)
		self.pose(own, dt)
	end
	return self
end

-- Draws every picture of a fighter ahead of time, so it can appear in mid-fight without a hitch.
function Puppet.warm(look: string, variation: string?, evo: number?, left: boolean)
	Sprite.warm(look, variation, evo, SpriteArt.heldBy(look) ~= nil, left)
	if not UI.low then
		local f = Instance.new("Frame")
		Puppet.new(f, look, variation, evo, left, 24)
		f:Destroy()
	end
end

return Puppet
