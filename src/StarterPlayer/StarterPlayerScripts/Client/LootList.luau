--!strict
-- The LOOT window of a dungeon or a raid: everything it can drop, how rare it is, how often.
local RS = game:GetService("ReplicatedStorage")
local UI = require(script.Parent.UI)
local Theme = require(script.Parent.Theme)
local State = require(script.Parent.State)
local Cards = require(script.Parent.Cards)
local Dungeons = require(RS.DungeonData.Dungeons)
local Raids = require(RS.DungeonData.Raids)
local Drops = require(RS.ItemData.Drops)
local Items = require(RS.ItemData.Items)
local Materials = require(RS.ItemData.Materials)
local Specials = require(RS.ItemData.Specials)
local Rarity = require(RS.Shared.Rarity)

local LootList = {}
local PLURAL = { Weapon = "Weapons", Helmet = "Helmets", Armor = "Armor", Boots = "Boots", Charm = "Charms" }
local ROW = 46

local function odds(p: number): string
	if p >= 0.9995 then
		return "always"
	elseif p >= 0.1 then
		return math.floor(p * 100 + 0.5) .. "%"
	elseif p >= 0.01 then
		return math.floor(p * 1000 + 0.5) / 10 .. "%"
	end
	return "1 in " .. UI.short(math.floor(1 / p + 0.5))
end

-- first: a row above all others, { icon, color, name, tint, sub, text, tip }
-- place: the land, to say how much stronger its gear is
local function open(title: string, list: any, first: any?, place: number?)
	local w, h = math.min(720, UI.W - 20), math.min(560, UI.H - 20)
	UI.modal({ title = title, w = w, h = h }, function(body)
		local bw = w - 28
		local scroll = UI.scroll(body, { 0, 0, 0, 0 }, { auto = false })
		local inner = bw - 14
		local columns = inner >= 560 and 2 or 1
		local cw = math.floor((inner - (columns - 1) * 8) / columns)
		local y = 0
		local function head(text: string, note: string?)
			UI.text(scroll, text, { 2, y + 4, 300, 14 }, { font = "title", size = 10, color = Theme.gold })
			if note then
				UI.text(scroll, note, { 200, y + 1, inner - 200, 18 }, { size = 15, align = "r", color = Theme.muted })
			end
			y += 24
		end
		local function cell(at: { any }, r: any)
			local box = UI.panel(scroll, at, { color = Theme.raised, notch = 2, flat = true })
			local slot = UI.panel(box, { 4, "c", 36, 36 }, { color = Theme.slot, edge = r.tint, notch = 2, flat = true })
			UI.icon(slot, r.icon, r.color, { "c", "c", 28, 28 })
			UI.text(box, r.name, { 48, 4, r.text == "" and -8 or -78, 19 }, { size = 16, font = "bold", color = r.tint, trunc = true })
			UI.text(box, r.sub, { 48, 23, -78, 17 }, { size = 14, color = Theme.muted, trunc = true })
			UI.text(box, r.text, { -8, 0, 68, 0 }, { size = 16, font = "bold", align = "r" })
			if r.tip then
				UI.tip(box, r.tip)
			end
		end
		if first then
			head(first.title)
			cell({ 0, y, inner, ROW - 4 }, first)
			y += ROW + 4
		end

		-- how rare the gear is
		head("HOW RARE THE GEAR IS", "Chance per run")
		local rw = math.floor((inner - 4 * 6) / 5)
		for i, name in Rarity.order do
			local info = Rarity.get(name)
			local tile = UI.panel(scroll, { (i - 1) % 5 * (rw + 6), y + (i > 5 and 40 or 0), rw, 36 }, { color = Theme.slot, notch = 2, flat = true })
			UI.frame(tile, { 0, 0, 4, 0 }, info.color)
			UI.text(tile, name, { 10, 2, -4, 16 }, { size = rw < 100 and 12.5 or 14, font = "bold", color = info.color, trunc = true })
			UI.text(tile, odds(list.rarity[name] or 0), { 10, 18, -4, 16 }, { size = 14 })
		end
		y += 86

		for _, section in list.sections do
			if #section.rows == 0 then
				continue
			end
			head(section.title, section.title == "ONE OF A KIND" and "1 in " .. UI.short(1 / Drops.UNIQUE + 0.5) .. " each, found nowhere else" or section.title == "GEAR" and "About " .. math.floor(list.pieces * 10 + 0.5) / 10 .. " pieces per run" .. (place and place > 1 and ", " .. math.floor(Items.step(place) * 100 + 0.5) .. "% stronger than one land earlier" or list.last and ", the last one is " .. list.last .. " or better" or "") or #section.rows .. (#section.rows == 1 and " kind" or " kinds"))
			for i, row in section.rows do
				local r: any = { text = section.title == "ONE OF A KIND" and "" or odds(row.chance) }
				if row.slot then
					local kinds = 0
					for _, land in list.places do
						kinds += #Items.originsByDungeon[land]
					end
					kinds *= #Items.basesBySlot[row.slot] * #Items.powersBySlot[row.slot]
					r.icon, r.color, r.name, r.tint = Cards.slotIcon[row.slot], 0xB4BDCC, PLURAL[row.slot], Theme.text
					r.sub = kinds .. " kinds, any rarity"
				elseif row.thing then
					local t = row.thing
					r.icon, r.color, r.name, r.tint, r.sub = t.icon, t.color, t.name, Theme.text, "Any rarity, " .. t.slot:lower()
					r.tip = "<b>" .. t.name .. "</b>\n" .. t.line .. "\nIt comes in one of " .. #Specials.versions .. " versions, and the version decides the rarity. Grows with its hero.\n" .. (Drops.whereText("special." .. t.key) or "")
				elseif row.item then
					local def = Items.get(row.item)
					local rarity = Specials.rarityOf(row.item)
					local tint = Rarity.get(rarity or "Epic").color
					r.icon, r.color, r.name, r.tint = def.icon, def.color, def.name, tint
					r.sub = def.relic and "Epic or better, boss relic" or (rarity or "") .. ", " .. def.slot:lower()
					r.tip = "<b>" .. def.name .. "</b>\n" .. table.concat(Items.effects({ id = row.item, r = rarity or "Epic", lv = 0 }), "\n") .. "\n" .. Items.about(row.item) .. "\n" .. (Drops.whereText(row.item) or "")
				else
					local mat = Materials.get(row.key)
					local info = Rarity.get(mat.rarity)
					local have = State.has(row.key)
					r.icon, r.color, r.name, r.tint = mat.icon, mat.color, mat.name, info.color
					r.sub = mat.rarity .. (have > 0 and ", you have " .. UI.short(have) or "")
					r.tip = "<b>" .. mat.name .. "</b>\n" .. mat.desc .. "\n" .. (Drops.whereText(row.key) or "Drops in many dungeons.")
				end
				local col = (i - 1) % columns
				cell({ col * (cw + 8), y + math.floor((i - 1) / columns) * ROW, cw, ROW - 4 }, r)
			end
			y += math.ceil(#section.rows / columns) * ROW + 6
		end
		UI.text(scroll, "3 of 4 pieces of gear are picked to suit the heroes on your team. Loot bonuses from heroes, gear and blessings raise these chances. Every run also pays coins, XP, tokens and essence.", { 2, y, inner - 4, 52 }, { size = 14, wrap = true, valign = "t", color = Theme.muted })
		scroll.CanvasSize = UDim2.fromOffset(0, y + 58)
	end)
end

function LootList.dungeon(d: any, difficulty: string)
	local info = Dungeons.difficulties[difficulty]
	local steps = {}
	for _, kind in Dungeons.rooms(d, info) do
		table.insert(steps, { dungeon = d, difficulty = info, kind = kind })
	end
	open("LOOT: " .. d.name:upper() .. ", " .. difficulty:upper(), Drops.list(steps, false, d.id), nil, d.i)
end

-- What the prize of a raid looks like in a list.
function LootList.prize(raid: any): any
	local def, rarity = Items.get(raid.prize), Specials.rarityOf(raid.prize)
	return { title = "PRIZE OF THIS RAID", icon = def.icon, color = def.color, name = def.name, tint = Rarity.get(rarity).color, rarity = rarity, sub = rarity .. " " .. def.slot:lower() .. ". Your first win always brings it.", text = "1 in " .. math.floor(1 / Raids.PRIZE + 0.5),
		tip = "<b>" .. def.name .. "</b>\n" .. rarity .. " " .. def.slot:lower() .. "\n" .. table.concat(Items.effects({ id = raid.prize, r = rarity, lv = 0 }), "\n") .. "\nIt grows with its hero.\nYour first win always brings it, later wins 1 time in " .. math.floor(1 / Raids.PRIZE + 0.5) .. "." }
end

function LootList.raid(raid: any)
	local steps = {}
	for i, kind in raid.rooms do
		local dungeon, difficulty = Raids.room(raid, i)
		table.insert(steps, { dungeon = dungeon, difficulty = difficulty, kind = kind })
	end
	open("LOOT: " .. raid.name:upper(), Drops.list(steps, true, raid.id), raid.prize and LootList.prize(raid) or nil)
end

return LootList
