--!strict
-- Client entry point: loading screen, first data sync, then the app.
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

if not game:IsLoaded() then
	game.Loaded:Wait()
end
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

-- The game draws its own interface; the default panels would cover it.
for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Health, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.EmotesMenu } do
	pcall(function()
		StarterGui:SetCoreGuiEnabled(kind, false)
	end)
end
-- Roblox's own chat stays: it filters what people write and knows who may chat. It starts closed,
-- so it covers nothing; the chat button at the top left opens it and shows when somebody writes.
task.spawn(function()
	local window = game:GetService("TextChatService"):FindFirstChildOfClass("ChatWindowConfiguration")
	if window then
		window.BackgroundColor3 = Color3.fromHex("1A1826")
		window.BackgroundTransparency = 0.1
		window.TextSize = 16
	end
	for _ = 1, 20 do
		if pcall(StarterGui.SetCore, StarterGui, "ChatActive", false) then
			break
		end
		task.wait(0.5)
	end
end)

local UI = require(script.Parent.UI)
local Theme = require(script.Parent.Theme)
UI.start()
local splash = UI.frame(UI.screenLayer, { 0, 0, 0, 0 }, Theme.night)
UI.wall(splash)
UI.text(splash, "EVERYTHING PIXEL", { 0, UI.H / 2 - 40, 0, 34 }, { font = "title", size = 28, align = "c", color = Theme.gold, stroke = 3 })
local bar = UI.bar(splash, { "c", UI.H / 2 + 30, 260, 16 }, Theme.gold, 0.1)
local first = playerGui:FindFirstChild("Splash")
if first then
	first:Destroy()
end
task.wait()

local State = require(script.Parent.State)
bar(0.5)
task.wait()
local Sfx = require(script.Parent.Sfx)
local App = require(script.Parent.App)
bar(0.7)
if not State.load() then
	UI.text(splash, "Your save could not be loaded. Please rejoin.", { 0, UI.H / 2 + 60, 0, 24 }, { align = "c", color = Theme.bad })
	return
end
bar(1)

State.onError = function(message)
	UI.toast(message, "bad")
end

local function settings()
	local s = State.p.settings
	Sfx.sfx, Sfx.music, UI.motion = s.sfxOn == false and 0 or s.sfx / 10, s.musicOn == false and 0 or s.music / 10, s.motion
	Sfx.buzzing = s.motion
	UI.low = s.low == true -- fewer effects, for weak devices
	Sfx.refresh()
end
settings()
State.listen(function(changed)
	if changed.settings then
		settings()
	end
end)

App.start()
require(script.Parent.Duels).start()
require(script.Parent.Social).start()
require(script.Parent.Guide).start()
task.delay(2, require(script.Parent.Effects).prepare) -- battle pictures, ready before the first fight
UI.tween(splash, 0.25, { BackgroundTransparency = 1 })
splash:Destroy()
if State.memoryOnly then
	UI.toast("Studio test: progress is not saved in this place yet.", "info")
end

-- Escape-style back on keyboard and gamepad
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.ButtonB then
		if not UI.popModal() and App.current ~= "Battle" and App.current ~= "Forge" and App.current ~= "Home" and App.current ~= "Title" then
			App.back()
		end
	end
end)
