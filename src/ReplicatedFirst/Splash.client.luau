--!strict
-- Shows the title the moment the game appears, instead of Roblox's grey loading screen.
-- Client.Main removes it as soon as its own screen is ready.
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "Splash"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = -2
local back = Instance.new("Frame")
back.Size = UDim2.fromScale(1, 1)
back.BorderSizePixel = 0
back.BackgroundColor3 = Color3.fromHex("1B1530")
back.Parent = gui
local label = Instance.new("TextLabel")
label.BackgroundTransparency = 1
label.Size = UDim2.fromScale(1, 0.12)
label.Position = UDim2.fromScale(0, 0.4)
label.FontFace = Font.fromEnum(Enum.Font.Arcade)
label.Text = "EVERYTHING PIXEL"
label.TextScaled = true
label.TextColor3 = Color3.fromHex("F2BE2E")
label.Parent = back
gui.Parent = playerGui
ReplicatedFirst:RemoveDefaultLoadingScreen()
