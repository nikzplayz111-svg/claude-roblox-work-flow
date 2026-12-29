--!strict
--[[
	How much an item would help a hero. The server picks dungeon drops with it, the screens mark
	upgrades with it. It counts the stats only, not the effect of the item.
]]
local RS = game:GetService("ReplicatedStorage")
local Characters = require(RS.CharacterData.Characters)
local Items = require(RS.ItemData.Items)
local Stats = require(script.Parent.Stats)

local Fit = {}

local function power(inst: any, owned: any): number
	return Stats.power(Stats.compute(Characters.get(inst.id), inst, (Items.gear(inst, owned))))
end

-- insts: heroes, owned: the items of the player. Returns a function that says for an item how much
-- power it gives the hero it helps most (below zero when all wear better), and which hero that is.
-- Nil when nobody can wear it.
function Fit.scorer(insts: { any }, owned: { [string]: any }): (item: any) -> (number?, number?)
	local now = {}
	for i, inst in insts do
		now[i] = power(inst, owned)
	end
	return function(item: any): (number?, number?)
		local best: number?, who: number? = nil, nil
		local with = setmetatable({ _new = item }, { __index = owned }) :: any
		for i, inst in insts do
			if Items.canEquip(item.id, Characters.get(inst.id).role) then
				local slot = Items.slotFor(inst.eq or {}, owned, item.id)
				if slot then
					local other = table.clone(inst)
					other.eq = table.clone(inst.eq or {})
					other.eq[slot] = "_new"
					local gain = power(other, with) - now[i]
					if not best or gain > best then
						best, who = gain, i
					end
				end
			end
		end
		return best, who
	end
end

return Fit
