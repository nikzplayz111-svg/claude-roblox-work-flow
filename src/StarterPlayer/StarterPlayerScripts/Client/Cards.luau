--!strict
-- Cards, slots, reward chips and stat comparisons shared by the screens.
local RS = game:GetService("ReplicatedStorage")
local Characters = require(RS.CharacterData.Characters)
local Items = require(RS.ItemData.Items)
local Materials = require(RS.ItemData.Materials)
local Drops = require(RS.ItemData.Drops)
local Dungeons = require(RS.DungeonData.Dungeons)
local Rarity = require(RS.Shared.Rarity)
local Stats = require(RS.Shared.Stats)
local Progress = require(RS.Shared.Progress)
local Variation = require(RS.Shared.Variation)
local Theme = require(script.Parent.Theme)
local UI = require(script.Parent.UI)
local Sprite = require(script.Parent.Sprite)
local State = require(script.Parent.State)

local Cards = {}

Cards.roleIcon = {
	Tank = "shield", Warrior = "sword", Berserker = "axe", Assassin = "dagger", Marksman = "bow", Mage = "wand",
	Controller = "hourglass", Support = "heart", Summoner = "orb", Specialist = "gear",
} :: { [string]: string }
Cards.slotIcon = { Weapon = "sword", Armor = "plate", Helmet = "helm", Boots = "boots", Gear1 = "helm", Gear2 = "boots", Charm = "ring" } :: { [string]: string }

function Cards.role(parent: Instance, role: string, at: { any }, props: any?): ImageLabel
	return UI.icon(parent, Cards.roleIcon[role] or "sword", Stats.roles[role] and Stats.roles[role].color or Theme.muted, at, props)
end

-- Awakening stars drawn as pixel diamonds.
function Cards.stars(parent: Instance, x: number, y: number, n: number, size: number?): Frame
	local s = size or 7
	local f = UI.frame(parent, { x, y, 5 * (s + 3), s })
	for i = 1, 5 do
		local on = i <= n
		local d = UI.frame(f, { (i - 1) * (s + 3), 0, s, s }, on and Theme.gold or Theme.ink)
		d.Rotation = 45
		if on then
			UI.frame(d, { 1, 1, math.max(s - 5, 2), math.max(s - 5, 2) }, Theme.lighter(Theme.gold, 0.7))
		end
	end
	return f
end

-- character card ----------------------------------------------------------------
Cards.W, Cards.H = 94, 132

--[[ data: { uid } for an owned character, or { id, v, unknown }. opts per set():
	selected, note (corner text). ]]
function Cards.character(parent: Instance, onClick: (data: any) -> ()): any
	local gui, paint = UI.panel(parent, { 0, 0, Cards.W, Cards.H }, { notch = 3 })
	local window = UI.frame(gui, { 6, 6, -6, 80 }, Theme.slot, { ClipsDescendants = true })
	local glow = UI.frame(window, { 0, 40, 0, 0 }, Theme.panel, { BackgroundTransparency = 0.4 })
	local art = Sprite.label(window, { ZIndex = 2 })
	UI.at(art, { "c", 6, 72, 72 })
	local level = UI.text(window, "", { 3, 1, 50, 16 }, { size = 14, font = "bold", stroke = 1.5, z = 4 })
	local name = UI.text(gui, "", { 3, 87, -3, 14 }, { size = 14, font = "bold", align = "c", trunc = true })
	local sub = UI.text(gui, "", { 5, 100, -5, 12 }, { size = 13, align = "c", color = Theme.muted, trunc = true })
	local basePower = UI.text(gui, "", { 5, 113, -5, 13 }, { size = 13, font = "bold", align = "c", color = Theme.info })
	local role = Sprite.label(window, { ZIndex = 4 })
	UI.at(role, { -1, 1, 20, 20 })
	name.TextTruncate, sub.TextTruncate = Enum.TextTruncate.SplitWord, Enum.TextTruncate.SplitWord
	local prestige = UI.icon(window, "star", 0xFF5C72, { -1, 21, 22, 22 }, { ZIndex = 4, Visible = false })
	local prestigeText = UI.text(prestige, "", { 0, 1, 0, 0 }, { size = 13, font = "bold", align = "c", stroke = 1.5, z = 5 })
	local heart = UI.icon(window, "heart", 0xFF6B8A, { 1, 58, 18, 18 }, { ZIndex = 4, Visible = false })
	local lock = UI.icon(window, "lock", 0xF2BE2E, { -1, 58, 18, 18 }, { ZIndex = 4, Visible = false })
	local badge = UI.text(window, "", { 0, 62, 0, 14 }, { size = 13, font = "bold", align = "c", stroke = 1.5, z = 5, color = Theme.gold })
	local starHolder = UI.frame(gui, { 6, 80, -6, 8 }, nil, { ZIndex = 5 })
	-- the ribbon that says who is on a team
	local ribbon = UI.frame(gui, { 3, 68, -3, 17 }, Theme.onTeam, { ZIndex = 6, Visible = false })
	UI.icon(ribbon, "check", 0xFFFFFF, { 2, 0, 17, 17 })
	local ribbonText = UI.text(ribbon, "", { 18, 0, -3, 0 }, { size = 14, font = "bold", align = "c", stroke = 1.5 })
	local self: any = { gui = gui, data = nil }
	local base = Theme.panel
	local edge = Theme.ink

	function self.set(data: any)
		self.data = data
		local c = data.uid and State.p.chars[data.uid]
		gui:SetAttribute("uid", data.uid)
		local def = Characters.get(c and c.id or data.id)
		if not def then
			return
		end
		local r = Rarity.get(def.rarity)
		local v = c and c.v or data.v or "Normal"
		local team = nil
		if data.uid and not data.noTeam and not data.note then
			team = State.place(data.uid)
		end
		ribbon.Visible = team ~= nil
		local pr = not data.unknown and (c and c.pr or data.pr) or 0
		prestige.Visible = pr > 0
		if pr > 0 then
			Sprite.icon(prestige, "star", Progress.ranks[pr].color)
			prestigeText.Text = tostring(pr)
		end
		if team then
			local active = team == State.p.team
			ribbon.BackgroundColor3 = active and Theme.onTeam or Theme.otherTeam
			ribbonText.Text = active and "ON TEAM" or "TEAM " .. team
		end
		heart.Position = UDim2.fromOffset(1, team and 42 or 58)
		lock.Position = UDim2.new(1, -19, 0, team and 42 or 58)
		badge.Position = UDim2.fromOffset(0, team and 46 or 62)
		UI.clear(starHolder)
		basePower.Text = "Base " .. UI.short(Stats.basePower(def, v))
		basePower.TextColor3 = data.unknown and Theme.muted or Theme.info
		if data.unknown then
			base, edge = Theme.panel, Theme.ink
			Sprite.character(art, def.look, "Normal", 0, "silhouette")
			name.Text, name.TextColor3 = "???", Theme.muted
			sub.Text = def.rarity
			sub.TextColor3 = r.color
			level.Text, badge.Text = "", ""
			role.Visible, heart.Visible, lock.Visible = false, false, false
			glow.BackgroundColor3 = Theme.panel
		else
			base, edge = r.dark:Lerp(Theme.panel, 0.25), data.selected and Theme.text or team == State.p.team and Theme.good or r.color
			Sprite.character(art, def.look, v, c and State.look(c) or data.stage or 0)
			name.Text, name.TextColor3 = def.name, Theme.text
			name.TextSize = #def.name <= 12 and 14 or #def.name <= 14 and 12.5 or 11.5
			level.Text = c and "Lv" .. c.lv or ""
			if data.uid then
				sub.Text = data.sub or "PWR " .. UI.short(State.powerOf(data.uid))
			else
				sub.Text = data.sub or def.rarity
			end
			sub.TextColor3 = data.uid and Theme.muted or r.color
			badge.Text = data.note or (v ~= "Normal" and v or "")
			badge.TextColor3 = data.noteColor or Variation.get(v).color
			role.Visible = true
			Sprite.icon(role, Cards.roleIcon[def.role], Stats.roles[def.role].color)
			heart.Visible, lock.Visible = c ~= nil and c.fv == true, c ~= nil and c.lk == true
			glow.BackgroundColor3 = r.color
			if c and c.st > 0 then
				Cards.stars(starHolder, 16, 0, c.st)
			end
		end
		paint(base, edge)
	end
	UI.hit(gui, function()
		onClick(self.data)
	end, function(on)
		paint(on and Theme.lighter(base, 0.15) or base, on and Theme.text or edge)
	end)
	return self
end

-- item slot ----------------------------------------------------------------------
-- set{ uid } | { item } | { slot } (empty). owner = the hero being dressed, if any.
function Cards.item(parent: Instance, onClick: ((data: any) -> ())?): any
	local gui, paint = UI.panel(parent, { 0, 0, 62, 62 }, { notch = 3 })
	local art = Sprite.label(gui, { ZIndex = 2 })
	UI.at(art, { "c", "c", 44, 44 })
	local level = UI.text(gui, "", { 6, -5, -7, 14 }, { size = 14, font = "bold", stroke = 1.5, align = "r", z = 4 })
	local worn = Sprite.label(gui, { ZIndex = 4 })
	UI.at(worn, { 3, 2, 26, 26 })
	local strip = UI.frame(gui, { 3, -3, -3, 15 }, Theme.onTeam, { ZIndex = 3, Visible = false })
	local stripText = UI.text(strip, "", { 0, 0, 0, 0 }, { size = 12, font = "bold", align = "c", stroke = 1.5 })
	local lock = UI.icon(gui, "lock", 0xF2BE2E, { -4, 4, 16, 16 }, { ZIndex = 4, Visible = false })
	local self: any = { gui = gui, data = nil }
	local base, edge = Theme.slot, Theme.ink
	function self.set(data: any)
		self.data = data
		local item = data.item or data.uid and State.p.items[data.uid]
		worn.Visible, lock.Visible, strip.Visible, level.Text = false, false, false, ""
		art.ImageTransparency = 0
		if item then
			local def, r = Items.get(item.id), Rarity.get(item.r)
			Sprite.icon(art, def.icon, def.color)
			base, edge = r.dark:Lerp(Theme.slot, 0.35), data.selected and Theme.text or r.color
			level.Text = (item.lv or 0) > 0 and "+" .. item.lv or ""
			level.Position = UDim2.new(0, 6, 1, -19)
			lock.Visible = item.lk == true
			local who = data.uid and not data.hideWorn and State.wearer(data.uid)
			if who then
				local c = State.p.chars[who]
				worn.Visible = true
				Sprite.character(worn, Characters.get(c.id).look, c.v, State.look(c))
				local mine = data.owner == nil or data.owner == who
				strip.Visible = true
				strip.BackgroundColor3 = mine and Theme.onTeam or Theme.otherTeam
				stripText.Text = mine and "EQUIPPED" or "IN USE"
				level.Position = UDim2.new(0, 6, 1, -33)
				if not data.selected then
					edge = mine and Theme.good or edge
				end
			elseif data.better then
				strip.Visible = true
				strip.BackgroundColor3 = Theme.onTeam
				stripText.Text = "UPGRADE"
				level.Position = UDim2.new(0, 6, 1, -33)
			end
		else
			base, edge = Theme.slot, Theme.ink
			art.ImageTransparency = 0.45
			Sprite.icon(art, Cards.slotIcon[data.slot] or "question", 0x6A6472)
		end
		paint(base, edge)
	end
	if onClick then
		UI.hit(gui, function()
			onClick(self.data)
		end, function(on)
			paint(on and Theme.lighter(base, 0.15) or base, on and Theme.text or edge)
		end)
	end
	return self
end

-- rewards and costs ---------------------------------------------------------------
-- Where a material comes from, in words.
local sources: { [string]: string } = {}
local found: { [string]: number } = {}
for _, d in Dungeons.list do
	for _, list in { d.mats, d.evo } do
		for _, id in list do
			found[id] = (found[id] or 0) + 1
			-- three names are enough
			sources[id] = found[id] == 1 and "Found in " .. d.name or found[id] <= 3 and sources[id] .. ", " .. d.name or found[id] == 4 and sources[id] .. " and later lands" or sources[id]
		end
	end
end
sources.boss_sigil = "Dropped by bosses"

-- Icon, colour, name and description for a currency or material.
function Cards.info(key: string): (string, any, string, string)
	local cur = Theme.currency[key]
	if cur then
		return cur.icon, cur.color, cur.name, cur.tip
	end
	local m = Materials.get(key)
	if not m then -- a boss relic a recipe starts from
		local def = Items.get(key)
		return def.icon, def.color, def.name, Items.about(key) .. "\n" .. (Drops.whereText(key) or "")
	end
	local from = Drops.whereText(key) or sources[key] and sources[key] .. "."
	return m.icon, m.color, m.name, m.desc .. (from and "\n" .. from or "")
end

local function sortedKeys(bundle: { [string]: number }): { string }
	local keys = {}
	for k, n in bundle do
		if n > 0 then
			table.insert(keys, k)
		end
	end
	local rank = { coins = 1, xp = 2, gems = 3, tokens = 4, essence = 5 } :: { [string]: number }
	table.sort(keys, function(a, b)
		local x, y = rank[a] or 9, rank[b] or 9
		if x ~= y then
			return x < y
		end
		return a < b
	end)
	return keys
end
Cards.sortedKeys = sortedKeys

--[[ A row of icon + amount. cost = true shows what you hold and turns red when short.
	Returns the row's width. ]]
function Cards.bundle(parent: Instance, x: number, y: number, bundle: { [string]: number }, o: any?): number
	o = o or {}
	local size = o.size or 24
	local cx = x
	for _, key in sortedKeys(bundle) do
		local n = bundle[key]
		local icon, color, name, tip = Cards.info(key)
		local text = UI.short(n)
		local short = false
		if o.cost then
			local have = State.has(key)
			short = have < n
			if not Theme.currency[key] then
				text = UI.short(have) .. "/" .. text
			end
		end
		local w = size + 5 + #text * 8.2
		if o.width and cx > x and cx + w > x + o.width then
			cx, y = x, y + size + 4
		end
		local f = UI.frame(parent, { cx, y, w, size }, nil, { ZIndex = o.z or 2 })
		UI.icon(f, icon, color, { 0, 0, size, size })
		UI.text(f, text, { size + 3, 0, 0, 0 }, { size = 16, font = "bold", color = short and Theme.bad or Theme.text })
		UI.tip(f, "<b>" .. name .. "</b>\n" .. tip)
		cx += w + (o.gap or 8)
	end
	return cx - x
end

-- Shows a claimed reward as toasts.
function Cards.toastReward(reward: { [string]: number }?)
	for _, key in sortedKeys(reward or {}) do
		local icon, color, name = Cards.info(key)
		UI.toast("+" .. UI.short((reward :: any)[key]) .. " " .. name, "good", icon, color)
	end
end

-- A player's name, with the helmet in front for an ironman. at and o as in UI.text.
function Cards.name(parent: Instance, name: string, at: { any }, o: any, iron: boolean?): TextLabel
	if not iron then
		return UI.text(parent, name, at, o)
	end
	local s = (o.size or 16) + 6
	local helmet = UI.icon(parent, "iron", 0xB4BDCC, { at[1], at[4] <= 0 and "c" or at[2] + math.floor((at[4] - s) / 2), s, s }, { ZIndex = o.z or 2 })
	UI.tip(helmet, "<b>Ironman</b>\nNever buys, crafts or trades.")
	return UI.text(parent, name, { at[1] + s + 4, at[2], at[3] > 0 and at[3] - s - 4 or at[3], at[4] }, o)
end

-- A guild's sign: its icon on its colour.
function Cards.sign(parent: Instance, at: { any }, icon: string, color: number, z: number?): Frame
	local c = Theme.hex(color)
	local box = UI.panel(parent, at, { color = c:Lerp(Theme.ink, 0.35), edge = c, notch = 2, flat = true, z = z })
	local s = math.floor((at[3] - 10) / 16) * 16
	UI.icon(box, icon, 0xF2F2F7, { "c", "c", math.max(s, 16), math.max(s, 16) })
	return box
end

-- stat lines ----------------------------------------------------------------------
-- before may be nil. Shows value, and the change with colour and arrow sign.
function Cards.statLine(parent: Instance, at: { any }, stat: string, value: number, before: number?)
	local info = Stats.info[stat]
	local f = UI.frame(parent, at)
	UI.text(f, info.short, { 0, 0, 58, 0 }, { size = 15, color = Theme.muted })
	UI.text(f, Stats.format(stat, value), { 56, 0, 52, 0 }, { size = 16, font = "bold", align = "r" })
	if before then
		local d = value - before
		if math.abs(d) >= (info.pct and 0.5 or stat == "range" and 0.05 or stat == "regen" and 0.05 or 0.5) then
			UI.text(f, (d > 0 and "+" or "-") .. Stats.format(stat, math.abs(d)), { 114, 0, 60, 0 }, { size = 15, font = "bold", color = d > 0 and Theme.good or Theme.bad })
		end
	end
	UI.tip(f, "<b>" .. info.name .. "</b>\n" .. info.tip)
end

function Cards.compare(parent: Instance, x: number, y: number, after: any, before: any?, columns: number?, colWidth: number?)
	local cols = columns or 1
	local w = colWidth or 170
	local per = math.ceil(#Stats.order / cols)
	for i, stat in Stats.order do
		local col, row = math.floor((i - 1) / per), (i - 1) % per
		Cards.statLine(parent, { x + col * w, y + row * 19, w - 6, 18 }, stat, after[stat], before and before[stat])
	end
end

-- A wrapping row of small choice buttons. Returns the height used.
function Cards.chips(parent: Instance, x: number, y: number, width: number, names: { string }, isOn: (string) -> boolean, onPick: (string) -> (), colorOf: ((string) -> Color3?)?): number
	local cx, cy = x, y
	for _, name in names do
		local w = math.ceil(#name * 7.6) + 18
		if cx + w > x + width then
			cx, cy = x, cy + 32
		end
		local on = isOn(name)
		UI.button(parent, { cx, cy, w, 27 }, { text = name, font = "bold", size = 15, kind = on and "primary" or "quiet", textColor = not on and colorOf and colorOf(name) or nil, onClick = function()
			onPick(name)
		end })
		cx += w + 5
	end
	return cy - y + 32
end

-- How high a text gets in a width, for the body font. A letter is half as wide as it is high.
function Cards.textHeight(text: string, w: number, size: number): number
	local rows, room = 0, math.max(math.floor(w / (size * 0.5)), 4)
	for _, line in text:split("\n") do
		local at = 0
		rows += 1
		for word in line:gmatch("%S+") do
			if at > 0 and at + 1 + #word > room then
				rows += 1
				at = #word
			else
				at += (at > 0 and 1 or 0) + #word
			end
		end
	end
	return math.ceil(rows * size * 1.06) + 2
end

-- What an item does, one line for each effect. Returns the height.
function Cards.effectLines(parent: Instance, x: number, y: number, w: number, lines: { string }, size: number?): number
	local s, cy = size or 15, y
	for _, line in lines do
		local h = Cards.textHeight(line, w - 20, s)
		UI.icon(parent, "spark", 0x6DB9F2, { x, cy + 1, 14, 14 })
		UI.text(parent, line, { x + 20, cy, w - 20, h }, { size = s, wrap = true, valign = "t", color = Theme.info })
		cy += h + 3
	end
	return cy - y
end

-- Item name, rarity, stats (against another item if given), what it does and what it is. Returns height.
-- lv: the level of the hero it is for; the best hero's without one.
function Cards.itemText(parent: Instance, x: number, y: number, w: number, item: any, against: any?, lv: number?): number
	local def, r = Items.get(item.id), Rarity.get(item.r)
	UI.text(parent, def.name, { x, y, w, 34 }, { size = 17, font = "bold", color = r.color, wrap = true, valign = "t" })
	local cy = y + 36
	UI.text(parent, item.r .. " " .. def.slot .. ((item.lv or 0) > 0 and " +" .. item.lv or ""), { x, cy, w, 16 }, { size = 15, color = Theme.muted })
	cy += 20
	if item.q then
		local grade, color = Items.grade(item.q)
		local bar = UI.bar(parent, { x, cy, math.min(w, 200), 17 }, Theme.hex(color), item.q / 100, { text = grade .. " craft " .. item.q .. "/100", size = 13 })
		cy += 24
	end
	local bath = item.b and Items.bath[item.b]
	if bath then
		UI.icon(parent, bath.icon, bath.color, { x, cy - 1, 18, 18 })
		UI.text(parent, "Quenched in " .. bath.name:lower(), { x + 24, cy, w - 24, 16 }, { size = 14, color = Theme.muted })
		cy += 20
	end
	local stats = Items.stats(item, lv)
	local before = against and Items.stats(against, lv) or nil
	for _, stat in Stats.order do
		if stats[stat] or before and before[stat] then
			Cards.statLine(parent, { x, cy, w, 18 }, stat, stats[stat] or 0, before and (before[stat] or 0))
			cy += 19
		end
	end
	cy += 5
	cy += Cards.effectLines(parent, x, cy, w, Items.effects(item)) + 3
	local note = "Numbers for a level " .. (lv or Items.viewLevel or 1) .. " hero. Gear grows with whoever wears it."
	local nh = Cards.textHeight(note, w, 14.5)
	UI.text(parent, note, { x, cy, w, nh }, { size = 14.5, wrap = true, valign = "t", color = Theme.gold })
	cy += nh + 4
	local about = Items.about(item.id)
	local ah = Cards.textHeight(about, w, 15)
	UI.text(parent, about, { x, cy, w, ah }, { size = 15, wrap = true, valign = "t", color = Theme.text })
	cy += ah + 5
	if def.roles then
		local who = "For: " .. table.concat(def.roles, ", ")
		local rows = math.ceil(#who * 7.4 / (w - 20))
		UI.text(parent, who, { x, cy, w, rows * 15 + 2 }, { size = 14, wrap = true, valign = "t", color = Theme.muted })
		cy += rows * 15 + 6
	end
	local from = Drops.whereText(item.id)
	if from then
		local h = Cards.textHeight(from, w, 14)
		UI.text(parent, from, { x, cy, w, h }, { size = 14, wrap = true, valign = "t", color = Theme.muted })
		cy += h + 4
	end
	return cy + 4 - y
end

return Cards
