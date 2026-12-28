--!strict
-- Messages about other players: raids, trades, and your own level going up.
local RS = game:GetService("ReplicatedStorage")
local App = require(script.Parent.App)
local UI = require(script.Parent.UI)
local Theme = require(script.Parent.Theme)
local State = require(script.Parent.State)
local Sfx = require(script.Parent.Sfx)
local Cards = require(script.Parent.Cards)
local Raids = require(RS.DungeonData.Raids)
local Level = require(RS.Shared.PlayerLevel)

local Social = { group = nil :: any, trade = nil :: any, result = nil :: any }

-- Screens redraw when something here changes. Returns a function that stops listening.
local listeners: { [any]: () -> () } = {}
function Social.listen(fn: () -> ()): () -> ()
	local key = {}
	listeners[key] = fn
	return function()
		listeners[key] = nil
	end
end
local function changed()
	for _, fn in table.clone(listeners) do
		task.spawn(fn)
	end
end

-- Raid rooms wait here until the battle screen asks. Only the newest counts: a player who
-- fell behind skips ahead to where the others are.
local waiting: any = nil
function Social.hasRoom(): boolean
	return waiting ~= nil
end
function Social.takeRoom(): any
	local room = waiting
	waiting = nil
	return room
end

local function occupied(): boolean
	return App.current == "Battle" or App.current == "Forge"
end

-- Keeps trying: a screen change that is already under way swallows the first call.
local function goTo(name: string, params: any?, wanted: () -> boolean)
	local from = os.clock()
	while wanted() and os.clock() - from < 30 do
		if not occupied() then
			App.go(name, params)
			task.wait(0.8)
			if App.current == name then
				return
			end
		end
		task.wait(0.1)
	end
end

function Social.setGroup(group: any)
	Social.group = group
	changed()
end

local function asked(from: any)
	if occupied() or Social.trade then
		State.request("trade.answer", { id = from.id, yes = false }, true)
		return
	end
	Sfx.play("claim")
	local answered = false
	local function answer(yes: boolean)
		if not answered then
			answered = true
			State.request("trade.answer", { id = from.id, yes = yes }, not yes)
		end
	end
	local close = UI.modal({ title = "TRADE REQUEST", w = 420, h = 180, edge = Theme.gold, onClose = function()
		task.spawn(answer, false)
	end }, function(body, close)
		UI.text(body, from.name .. " (level " .. from.level .. ") wants to trade with you.", { 0, 4, 0, 44 }, { size = 18, font = "bold", wrap = true, valign = "t" })
		UI.button(body, { 0, -0.01, 150, 40 }, { text = "NOT NOW", kind = "quiet", sound = "back", onClick = close })
		UI.button(body, { -0.01, -0.01, 180, 40 }, { text = "TRADE", name = "AcceptTrade", kind = "good", onClick = function()
			answer(true)
			close()
		end })
	end)
	task.delay(from.seconds, function()
		if not answered then
			close()
		end
	end)
end

local handle: { [string]: (any) -> () } = {
	level = function(data)
		Sfx.play("claim")
		UI.toast("You are now level " .. data.level .. "!", "gold", "star", 0xF2BE2E)
		Cards.toastReward(data.reward)
		if data.before < Level.TRADE and data.level >= Level.TRADE and not State.p.iron then
			UI.toast("Trading is open! Find it on the main menu.", "good", "bag", 0xC98F55)
		end
	end,
	raidCall = function(data)
		if not occupied() then
			UI.toast(data.name .. " is forming a group for " .. Raids.byId[data.raid].name .. ". Open RAIDS to join.", "gold", "banner", 0xE0803A)
		end
	end,
	raidGroup = function(data)
		Social.setGroup(data)
	end,
	raidStart = function(data)
		waiting = nil
		Social.setGroup(nil)
		local current = true
		task.delay(30, function()
			current = false
		end)
		goTo("Battle", { run = data }, function()
			return current
		end)
	end,
	raidRoom = function(data)
		waiting = data
	end,
	raidEnd = function(data)
		waiting = { results = data }
	end,
	tradeAsk = asked,
	baseLike = function(data)
		UI.toast(data.name .. " likes your base!", "good", "heart", 0xE0506A)
	end,
	-- a purchase arrived: { give } for coins and gems, { name, icon, color } for a pass
	bought = function(data)
		Sfx.fanfare(5)
		if data.give then
			UI.toast("Thank you! Here you go:", "gold", "gift", 0xE0506A)
			Cards.toastReward(data.give)
		else
			UI.toast(data.name .. " is yours. Thank you!", "gold", data.icon, data.color)
		end
	end,
	notice = function(data)
		UI.toast(data.text, "info")
	end,
	guildNote = function(data)
		UI.toast(data.text, "info", "banner", 0x4FA4F7)
	end,
	guildAsk = function(data)
		if occupied() or Social.trade then
			UI.toast(data.name .. " invites you to " .. data.guild .. ". Find it under GUILD.", "gold", data.icon, data.color)
			return
		end
		Sfx.play("claim")
		local close = UI.modal({ title = "GUILD INVITATION", w = 420, h = 200, edge = Theme.hex(data.color) }, function(body, close)
			Cards.sign(body, { 0, 4, 56, 56 }, data.icon, data.color)
			UI.text(body, data.name .. " invites you to " .. data.guild .. ".", { 68, 4, -30, 56 }, { size = 18, font = "bold", wrap = true })
			UI.button(body, { 0, -0.01, 150, 40 }, { text = "NOT NOW", kind = "quiet", sound = "back", onClick = close })
			UI.button(body, { -0.01, -0.01, 180, 40 }, { text = "JOIN", name = "AcceptGuild", kind = "good", onClick = function()
				close()
				if State.request("guild.join", { id = data.id }) then
					UI.toast("Welcome to " .. data.guild .. "!", "gold", data.icon, data.color)
				end
			end })
		end)
		task.delay(data.seconds, close)
	end,
	tradeNo = function(data)
		UI.toast(data.name .. " does not want to trade right now.", "info")
	end,
	tradeNote = function(data)
		UI.toast(data.text, "bad")
	end,
	trade = function(data)
		local new = Social.trade == nil
		data.openAt = os.clock() + data.wait
		Social.trade, Social.result = data, nil
		changed()
		if new then
			if App.current ~= "Trade" then
				goTo("Trade", nil, function()
					return Social.trade ~= nil
				end)
			end
			-- walking away from the table ends the trade
			while Social.trade do
				task.wait(0.5)
				if App.current ~= "Trade" and Social.trade and not Social.trade.busy then
					State.request("trade.cancel", nil, true)
					task.wait(1)
				end
			end
		end
	end,
	tradeEnd = function(data)
		Social.trade = nil
		if data.done then
			Social.result = data.got
			Sfx.fanfare(4)
			UI.toast("Trade complete!", "good", "check", 0x74DB74)
		elseif data.text then
			UI.toast(data.text, "info")
		end
		changed()
	end,
}

function Social.start()
	(RS.Remotes.Push :: RemoteEvent).OnClientEvent:Connect(function(kind: string, data: any)
		if handle[kind] then
			handle[kind](data)
		end
	end)
end

return Social
