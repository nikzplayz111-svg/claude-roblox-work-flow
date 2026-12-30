--!strict
--[[
	Presents the owner gives to single players. Each one arrives by itself the next time that player
	joins, once, in their first normal profile (never in an ironman one). The profile remembers it
	in `gifts`: 1 = arrived, 2 = the player has seen the message.
	Add new ones to LIST. Never change or reuse an id: whoever has it would miss it or get it twice.
]]
local Data = require(script.Parent.DataService)
local Cases = require(game:GetService("ReplicatedStorage").CaseData.Cases)

-- user = the player's Roblox id, cases = { [case id] = how many free openings }
local LIST: { { id: string, user: number, cases: { [string]: number } } } = {
	{ id = "history100", user = 2274515257, cases = { history = 100 } },
}

local GiftService = { handlers = {} :: { [string]: any }, list = LIST }

-- The first profile gets it. If that one is an ironman, the next normal one does.
local function rightProfile(player: Player, p: any): boolean
	if p.iron then
		return false
	end
	local account = Data.account(player)
	for i = 1, Data.slot(player) - 1 do
		local info = account and account.info[tostring(i)]
		if info and not info.iron then
			return false
		end
	end
	return true
end

function GiftService.deliver(player: Player)
	local p = Data.get(player)
	for _, gift in LIST do
		if gift.user == player.UserId and not p.gifts[gift.id] and rightProfile(player, p) then
			p.gifts[gift.id] = 1
			for id, n in gift.cases do
				p.free[id] = (p.free[id] or 0) + n
			end
			Data.mark(player, "gifts")
			Data.mark(player, "free")
		end
	end
end

-- What to tell the player about, and from then on it counts as seen.
GiftService.handlers["gift.open"] = function(player: Player)
	local p = Data.get(player)
	local lines = {}
	local case: string? = nil
	for _, gift in LIST do
		if p.gifts[gift.id] == 1 then
			p.gifts[gift.id] = 2
			for id, n in gift.cases do
				table.insert(lines, n .. " free " .. Cases.byId[id].name .. (n == 1 and "" or "s"))
				case = case or id
			end
		end
	end
	Data.mark(player, "gifts")
	return true, { lines = lines, case = case }
end

return GiftService
