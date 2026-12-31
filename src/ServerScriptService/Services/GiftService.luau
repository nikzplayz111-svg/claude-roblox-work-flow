--!strict
--[[
	Presents the owner gives to one player or to everybody. Each one arrives by itself the next time
	the player joins, once. The profile remembers it in `gifts`: 1 = arrived, 2 = the player has seen
	the message.
	- For one player (with `user`): in their first normal profile, never in an ironman one.
	- For everybody (without `user`): in every profile, new ones too. An ironman gets half, as always.
	Add new ones to LIST. Never change or reuse an id: whoever has it would miss it or get it twice.
]]
local Data = require(script.Parent.DataService)
local RS = game:GetService("ReplicatedStorage")
local Cases = require(RS.CaseData.Cases)
local Ironman = require(RS.Shared.Ironman)

type Gift = { id: string, user: number?, cases: { [string]: number } }
-- user = the player's Roblox id, or nothing for everybody. cases = { [case id] = how many free openings }
local LIST: { Gift } = {
	{ id = "history100", user = 2274515257, cases = { history = 100 } },
	{ id = "everybody25", cases = { everyone = 25 } },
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

local function isFor(player: Player, p: any, gift: Gift): boolean
	return gift.user == nil or gift.user == player.UserId and rightProfile(player, p)
end

local function share(p: any, n: number): number
	return p.iron and math.max(math.floor(n * Ironman.SHARE), 1) or n
end

function GiftService.deliver(player: Player)
	local p = Data.get(player)
	for _, gift in LIST do
		if not p.gifts[gift.id] and isFor(player, p, gift) then
			p.gifts[gift.id] = 1
			for id, n in gift.cases do
				p.free[id] = (p.free[id] or 0) + share(p, n)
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
			for id, whole in gift.cases do
				local n = share(p, whole)
				table.insert(lines, n .. " free " .. Cases.byId[id].name .. (n == 1 and "" or "s"))
				case = case or id
			end
		end
	end
	Data.mark(player, "gifts")
	return true, { lines = lines, case = case }
end

return GiftService
