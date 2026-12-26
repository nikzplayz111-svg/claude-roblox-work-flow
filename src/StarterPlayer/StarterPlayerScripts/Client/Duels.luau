--!strict
-- Duel messages from other players: challenges, refusals, and the fight itself.
local RS = game:GetService("ReplicatedStorage")
local App = require(script.Parent.App)
local UI = require(script.Parent.UI)
local Theme = require(script.Parent.Theme)
local State = require(script.Parent.State)
local Sfx = require(script.Parent.Sfx)
local Arena = require(RS.Shared.Arena)

local Duels = {}

local function occupied(): boolean
	return App.current == "Battle" or App.current == "Forge" or App.current == "Trade"
end

local function asked(from: any)
	if occupied() then
		State.request("duel.answer", { id = from.id, yes = false }, true)
		return
	end
	Sfx.play("claim")
	local answered = false
	local function answer(yes: boolean, prize: string?)
		if answered then
			return
		end
		answered = true
		local ok, r = State.request("duel.answer", { id = from.id, yes = yes, prize = prize }, not yes)
		if ok and yes then
			App.go("Battle", { duel = r.duel })
		end
	end
	local close = UI.modal({ title = "DUEL CHALLENGE", w = 460, h = 250, edge = Theme.gold, onClose = function()
		task.spawn(answer, false)
	end }, function(body, close)
		UI.icon(body, "trophy", 0xF2BE2E, { 0, 2, 52, 52 })
		UI.text(body, from.name .. " wants to duel your team.", { 64, 2, 0, 22 }, { size = 18, font = "bold", trunc = true })
		UI.text(body, "Their team power is " .. UI.short(from.power) .. ". You risk nothing. Pick what you play for:", { 64, 26, 0, 36 }, { size = 15, wrap = true, valign = "t", color = Theme.muted })
		local w = (432 - 12) / 3
		for i, prize in Arena.prizes do
			UI.button(body, { (i - 1) * (w + 6), 76, w, 46 }, { text = prize.name:upper(), size = 9, icon = prize.icon, iconColor = prize.color, kind = "good", name = "Accept" .. prize.id, onClick = function()
				answer(true, prize.id)
				close()
			end })
		end
		UI.button(body, { "c", -0.01, 170, 36 }, { text = "NOT NOW", size = 9, kind = "quiet", sound = "back", onClick = close })
	end)
	task.delay(Arena.INVITE_SECONDS, function()
		if not answered then
			close()
		end
	end)
end

function Duels.start()
	(RS.Remotes.Push :: RemoteEvent).OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "duelAsk" then
			asked(data)
		elseif kind == "duelNo" then
			UI.toast(data.name .. " cannot duel right now.", "info")
		elseif kind == "duelStart" then
			if occupied() then
				UI.toast(data.foe .. " accepted. The duel starts when you are done here.", "good", "trophy", 0xF2BE2E)
				while occupied() do
					task.wait(0.3)
				end
				task.wait(0.8)
			end
			App.go("Battle", { duel = data })
		end
	end)
end

return Duels
