--!strict
-- Clearing out weak gear in one go. The bag shows what this picks, and the server picks it
-- again by the same rules, so what you see is what goes.
local RS = game:GetService("ReplicatedStorage")
local Items = require(RS.ItemData.Items)
local Rarity = require(script.Parent.Rarity)

local Bulk = {}

Bulk.KEEP = 5 -- the best spares of each type that stay
Bulk.MAX_RARITY = 5 -- nothing above Legendary is ever cleared out
Bulk.MASTERWORK = 90 -- pieces you forged this well stay

-- Essence from melting one piece. Fractions add up over a pile.
function Bulk.melt(item: any): number
	return Rarity.get(item.r).essence * (0.3 + 0.05 * Items.get(item.id).tier)
end

--[[ p: a profile. limit: highest rarity index to clear. keepBest: spare the best few.
	Returns { uids, coins, essence, byRarity, kept }. Worn, locked, upgraded, relic and
	masterwork pieces are never picked. ]]
function Bulk.pick(p: any, limit: number, keepBest: boolean?): any
	local worn: { [string]: boolean } = {}
	for _, c in p.chars do
		for _, uid in c.eq or {} do
			worn[uid] = true
		end
	end
	local spare: { [string]: { any } } = {}
	for uid, item in p.items do
		if not worn[uid] then
			local def = Items.get(item.id)
			local list = spare[def.slot]
			if not list then
				list = {}
				spare[def.slot] = list
			end
			table.insert(list, { uid = uid, item = item, def = def, score = Items.sellValue(item) * (item.q and 0.7 + item.q / 165 or 1) })
		end
	end
	local out = { uids = {} :: { string }, coins = 0, essence = 0, byRarity = {} :: { [string]: number }, kept = 0 }
	local essence = 0
	for _, list in spare do
		table.sort(list, function(a, b)
			if a.score ~= b.score then
				return a.score > b.score
			end
			return a.uid < b.uid
		end)
		for i, e in list do
			local item = e.item
			if Rarity.index(item.r) > math.min(limit, Bulk.MAX_RARITY) then
				continue
			elseif item.lk or item.lv > 0 or e.def.relic or (item.q or 0) >= Bulk.MASTERWORK or keepBest and i <= Bulk.KEEP then
				out.kept += 1
				continue
			end
			table.insert(out.uids, e.uid)
			out.coins += Items.sellValue(item)
			essence += Bulk.melt(item)
			out.byRarity[item.r] = (out.byRarity[item.r] or 0) + 1
		end
	end
	out.essence = #out.uids > 0 and math.max(math.floor(essence), 1) or 0
	return out
end

return Bulk
