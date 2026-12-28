--!strict
--[[
	Ironman profiles: a harder way to play, chosen when the profile is made and never changed.
	Nothing is bought, crafted or traded, prizes are half, and game passes do not count.
	Opening cases with earned coins stays, because heroes come from nowhere else. Selling loot
	pays in full: that is the ironman's own work.
]]
local Ironman = { SHARE = 0.5 }

Ironman.rules = {
	{ "coin", 0xF2BE2E, "No buying: the shop is closed, and game passes do not count" },
	{ "anvil", 0x8E99B0, "No crafting and no trading" },
	{ "gem", 0x5FD0F5, "Half the coins, gems and tokens from fights and quests" },
	{ "chest", 0xC9603A, "Cases open with the coins you earn" },
	{ "iron", 0xB4BDCC, "An ironman helmet next to your name" },
} :: { { any } }

-- Quests nobody can finish without crafting.
Ironman.noQuest = { crafts = true, recipes = true, masterworks = true, smithlevel = true } :: { [string]: boolean }

local BLOCKED = {
	{ "^shop%.", "An ironman cannot buy anything." },
	{ "^pass%.", "An ironman cannot buy anything." },
	{ "^robux%.", "An ironman cannot buy anything." },
	{ "^craft", "An ironman cannot craft." },
	{ "^forge%.", "An ironman cannot craft." },
	{ "^trade%.", "An ironman cannot trade." },
}

-- Why an ironman may not do this, or nil.
function Ironman.blocks(action: string): string?
	for _, b in BLOCKED do
		if action:match(b[1]) then
			return b[2]
		end
	end
	return nil
end

local CUT = { coins = true, gems = true, tokens = true } :: { [string]: boolean }

-- A prize as an ironman gets it. Materials and Essence stay whole: without crafting they
-- are only good for raising heroes.
function Ironman.cut(reward: { [string]: number }): { [string]: number }
	local less = {}
	for key, n in reward do
		less[key] = CUT[key] and n > 0 and math.max(math.floor(n * Ironman.SHARE), 1) or n
	end
	return less
end

return Ironman
