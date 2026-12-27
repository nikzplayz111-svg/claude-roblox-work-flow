--!strict
--[[
	The battlefield as a flat board in the 3D world, filmed by the real camera.
	Moving, zooming, shaking and tilting then only moves the camera. On the screen itself
	every zoom step would lay out thousands of pixel boxes again, which halved the frame rate.
	The buttons stay on the screen, in front of it.
]]
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local UI = require(script.Parent.UI)
local Theme = require(script.Parent.Theme)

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
function Board.new(stage: Frame, W: number, H: number): any
	plain()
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
	UI.frame(gui, { 0, 0, 0, 0 }, Theme.night)
	local world = UI.frame(gui, { EDGE, EDGE, W, H }, nil, { Name = "World" })

	local camera = workspace.CurrentCamera
	local before = { camera.CameraType, camera.FieldOfView, camera.CFrame }
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FOV
	UI.window(true)

	local self = { world = world }
	local half = math.tan(math.rad(FOV / 2))
	--[[ Shows the board so that its point (x, y) is at the point (px, py) + (x, y) * zoom of
		the stage. roll is a tilt in degrees around the middle of the picture. ]]
	function self.show(px: number, py: number, zoom: number, roll: number?)
		local size = stage.AbsoluteSize.X
		if size <= 0 then
			return
		end
		local k = size / W -- screen pixels per board pixel at zoom 1
		local view = camera.ViewportSize
		local corner = stage.AbsolutePosition + GuiService:GetGuiInset()
		local mx, my = ((view.X / 2 - corner.X) / k - px) / zoom, ((view.Y / 2 - corner.Y) / k - py) / zoom
		local far = view.Y / 2 / (half * k * zoom * PER_STUD)
		local eye = PLACE + Vector3.new(-(mx - W / 2) / PER_STUD, -(my - H / 2) / PER_STUD, -far - 0.025)
		camera.CFrame = CFrame.lookAt(eye, eye + Vector3.zAxis) * CFrame.Angles(0, 0, math.rad(roll or 0))
	end
	function self.close()
		gui:Destroy()
		part:Destroy()
		camera.CameraType, camera.FieldOfView, camera.CFrame = before[1], before[2], before[3]
		UI.window(false)
	end
	return self
end

return Board
