--!strict
--[[
	The recipe tree: a recipe on top, below it everything it takes, below that what those take, and so
	on down to what has to be found. Next to it the list of what is still missing.
	It counts like the smith does: what lies in the bag is used up once, from top to bottom.
]]
local RS = game:GetService("ReplicatedStorage")
local UI = require(script.Parent.UI)
local Theme = require(script.Parent.Theme)
local State = require(script.Parent.State)
local Cards = require(script.Parent.Cards)
local Sprite = require(script.Parent.Sprite)
local Dungeons = require(RS.DungeonData.Dungeons)
local Items = require(RS.ItemData.Items)
local Materials = require(RS.ItemData.Materials)
local Recipes = require(RS.ItemData.Recipes)
local Crafting = require(RS.Shared.Crafting)
local Rarity = require(RS.Shared.Rarity)

local Tree = {}
local DEEPEST = 12

-- Whether a recipe has steps of its own, so a tree says more than the list of what goes in.
function Tree.has(r: any): boolean
	if r.pieces then
		return true
	end
	for key in r.mats do
		if Recipes.maker(key) then
			return true
		end
	end
	return false
end

--[[ Builds the tree. full: as if the bag was empty. Returns the top, what still has to be found
	{ [material] = n }, and the coins and essence of all steps together. ]]
function Tree.grow(p: any, r: any, level: number, full: boolean): (any, { [string]: number }, { [string]: number })
	local stock: { [string]: number } = {}
	local spares = full and {} or Crafting.spares(p)
	local spent: { [string]: number } = {}
	local missing: { [string]: number } = {}
	local price: { [string]: number } = {}
	local kidsOf: (any, number, number) -> { any }

	local function finish(node: any)
		node.can = node.short == 0 or node.maker ~= nil and node.why == nil
		for _, kid in node.kids do
			node.can = node.can and kid.can
		end
	end
	local function material(key: string, n: number, depth: number): any
		if stock[key] == nil then
			stock[key] = full and 0 or State.has(key)
		end
		local have = math.min(stock[key], n)
		stock[key] -= have
		local icon, color, name = Cards.info(key)
		local node: any = { key = key, icon = icon, color = color, name = name, rarity = Materials.get(key).rarity, need = n, have = have, short = n - have, maker = Recipes.maker(key), kids = {}, depth = depth }
		if node.short > 0 then
			if node.maker and depth < DEEPEST then
				local times = math.ceil(node.short / node.maker.out.n)
				stock[key] += times * node.maker.out.n - node.short
				node.why = Crafting.why(p, node.maker, level)
				node.kids = kidsOf(node.maker, times, depth + 1)
			else
				missing[key] = (missing[key] or 0) + node.short
			end
		end
		finish(node)
		return node
	end
	local function piece(want: any, times: number, depth: number): any
		local n = want.n * times
		local free = math.max(Crafting.countPiece(spares, want) - (spent[want.id] or 0), 0)
		local have = math.min(free, n)
		spent[want.id] = (spent[want.id] or 0) + have
		local def, maker = Items.get(want.id), Recipes.get(want.rid)
		local node: any = { item = want.id, key = not maker and want.id or nil, icon = def.icon, color = def.color, name = def.name, rarity = want.r, need = n, have = have, short = n - have, maker = maker, kids = {}, depth = depth }
		if node.short > 0 and not maker then
			missing[want.id] = (missing[want.id] or 0) + node.short
		elseif node.short > 0 and depth < DEEPEST then
			node.why = Crafting.why(p, maker, level)
			node.kids = kidsOf(maker, node.short, depth + 1)
		end
		finish(node)
		return node
	end
	function kidsOf(of: any, times: number, depth: number): { any }
		local kids = {}
		for _, want in of.pieces or {} do
			table.insert(kids, piece(want, times, depth))
		end
		local cost = Crafting.cost(of, level, times)
		for _, key in Cards.sortedKeys(cost) do
			if Theme.currency[key] then
				price[key] = (price[key] or 0) + cost[key]
			else
				table.insert(kids, material(key, cost[key], depth))
			end
		end
		return kids
	end
	local top: any = { top = true, icon = r.icon, color = r.color, name = r.name, rarity = r.rarity, need = 1, have = 0, short = 1, maker = r, why = Crafting.why(p, r, level), depth = 0, open = true }
	top.kids = kidsOf(r, 1, 1)
	finish(top)
	return top, missing, price
end

local function state(node: any, full: boolean): (string, Color3)
	if full and not node.top then
		return node.maker and "You make this" or "Found in dungeons", node.maker and Theme.gold or Theme.muted
	elseif node.short == 0 then
		return "You have it", Theme.good
	elseif node.can then
		return "You can make it now", Theme.gold
	elseif node.why then
		return node.why:gsub("%.$", ""), Theme.bad
	elseif node.maker then
		return "Something below is missing", Theme.muted
	end
	return "Find " .. UI.short(node.short) .. " more", Theme.bad
end

-- o: openRecipe(id), where(material)
function Tree.open(r: any, level: number, o: any)
	local full, find = false, ""
	local closed: { [string]: boolean } = {}
	UI.modal({ title = "RECIPE TREE", w = 860, h = 620, edge = Rarity.get(r.rarity).color }, function(body, close)
		local bw, bh = math.min(860, UI.W - 20) - 28, math.min(620, UI.H - 20) - 54
		local side = bw >= 640 and 226 or 176
		local tw = bw - side - 10
		local slim = tw < 420
		local searchBox = UI.panel(body, { 0, 0, tw - 158, 32 }, { color = Theme.slot, notch = 2, flat = true })
		UI.icon(searchBox, "search", 0x8E99B0, { 7, "c", 18, 18 })
		local input = UI.new("TextBox", searchBox, { Name = "FindInTree", At = { 30, 0, -6, 0 }, BackgroundTransparency = 1, Text = "", PlaceholderText = "Find in this tree", PlaceholderColor3 = Theme.muted, TextColor3 = Theme.text, FontFace = Theme.body, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 3 })
		local mode = UI.frame(body, { tw - 150, 0, 150, 32 })
		local scroll = UI.scroll(body, { 0, 38, tw, 0 }, { auto = false })
		scroll.Name = "Tree"
		local list = UI.panel(body, { tw + 10, 0, 0, 0 }, { color = Theme.slot, notch = 3 })
		local draw: (boolean?) -> ()
		local INDENT = slim and 15 or 22

		local set = UI.vgrid(scroll, { w = tw - 14, h = 40, gap = 2, make = function(parent: Instance): any
			local gui = UI.frame(parent, { 0, 0, tw - 14, 40 })
			local lines = {}
			for i = 1, DEEPEST do
				lines[i] = UI.frame(gui, { 0, 0, 2, 42 }, Theme.trim, { Visible = false })
			end
			local elbow = UI.frame(gui, { 0, 19, 10, 2 }, Theme.trim)
			local box, paint = UI.panel(gui, { 0, 1, 0, -1 }, { color = Theme.panel, notch = 2 })
			local strip = UI.frame(box, { 2, 2, 4, -2 }, Theme.muted)
			local tile = UI.frame(box, { 10, 4, 30, 30 }, Theme.slot)
			local art = UI.icon(tile, "sword", 0xFFFFFF, { "c", "c", 26, 26 })
			local name = UI.text(box, "", { 47, 2, -88, 18 }, { size = 15, font = "bold", trunc = true })
			local note = UI.text(box, "", { 47, 19, -88, 16 }, { size = 13, trunc = true })
			local count = UI.text(box, "", { -34, 0, 54, 0 }, { size = 14.5, font = "bold", align = "r" })
			local self: any = { gui = gui }
			UI.hit(box, function()
				local node = self.node
				if node.top then
					return
				elseif node.maker then
					close()
					o.openRecipe(node.maker.id)
				else
					o.where(node.key)
				end
			end)
			local fold = UI.button(box, { -4, 6, 26, 26 }, { text = "-", name = "Fold", font = "bold", size = 17, kind = "quiet", z = 25, onClick = function()
				closed[self.node.path] = not closed[self.node.path]
				draw(true)
			end })
			function self.set(node: any)
				self.node = node
				local rar = Rarity.get(node.rarity)
				local x = node.depth * INDENT
				for i, line in lines do
					-- the line of this row ends at its middle when nothing follows below
					line.Visible = i <= node.depth and (node.rails[i] or i == node.depth)
					line.Position = UDim2.fromOffset((i - 1) * INDENT + 8, -2)
					line.Size = UDim2.fromOffset(2, (i == node.depth and not node.rails[i]) and 23 or 44)
				end
				elbow.Visible = node.depth > 0
				elbow.Position = UDim2.fromOffset((node.depth - 1) * INDENT + 8, 19)
				elbow.Size = UDim2.fromOffset(INDENT - 8, 2)
				box.Position, box.Size = UDim2.fromOffset(x, 1), UDim2.new(1, -x, 1, -2)
				paint(node.top and rar.dark:Lerp(Theme.ink, 0.45) or node.hit and Theme.raised or Theme.panel, node.top and rar.color or node.hit and Theme.gold or Theme.ink)
				strip.BackgroundColor3 = rar.color
				tile.BackgroundColor3 = rar.dark:Lerp(Theme.ink, 0.45)
				Sprite.icon(art, node.icon, node.color)
				art.ImageTransparency = (full or node.short == 0 or node.can) and 0 or 0.35
				name.Text, name.TextColor3 = (node.need > 1 and full and UI.short(node.need) .. " x " or "") .. node.name, rar.color
				local text, color = state(node, full)
				note.Text, note.TextColor3 = text, color
				count.Text = (node.top or full) and "" or UI.short(node.have) .. "/" .. UI.short(node.need)
				count.TextColor3 = node.short == 0 and Theme.good or Theme.bad
				fold.gui.Visible = #node.kids > 0 and not node.top
				fold.set({ text = closed[node.path] and "+" or "-" })
			end
			return self
		end })

		local shut = false -- the deep parts start folded, once
		function draw(keep: boolean?)
			local top, missing, price = Tree.grow(State.p, r, level, full)
			local total = 0
			local function count(node: any, path: string)
				node.path = path
				total += 1
				for _, kid in node.kids do
					count(kid, path .. "/" .. (kid.key or kid.item))
				end
			end
			count(top, r.id)
			if not shut then
				shut = true
				local function fold(node: any)
					if node.depth >= 2 and #node.kids > 0 and total > 24 then
						closed[node.path] = true
					end
					for _, kid in node.kids do
						fold(kid)
					end
				end
				fold(top)
			end
			local text = find:lower()
			local function mark(node: any): boolean
				node.hit = #text >= 2 and (node.name:lower() .. " " .. node.rarity:lower()):find(text, 1, true) ~= nil
				node.show = node.hit
				for _, kid in node.kids do
					node.show = mark(kid) or node.show
				end
				return node.show
			end
			mark(top)
			local rows = {}
			local function walk(node: any, rails: { boolean })
				node.rails = rails
				table.insert(rows, node)
				if closed[node.path] and #text < 2 then
					return
				end
				local kids = {}
				for _, kid in node.kids do
					if #text < 2 or kid.show then
						table.insert(kids, kid)
					end
				end
				for i, kid in kids do
					local below = table.clone(rails)
					below[kid.depth] = i < #kids
					walk(kid, below)
				end
			end
			walk(top, {})
			set(rows, keep)

			-- what has to be found, over the whole tree
			UI.clear(mode)
			UI.button(mode, { 0, 0, 0, 0 }, { text = full and "Whole recipe" or "Minus my bag", name = "TreeMode", font = "bold", size = 14, kind = "quiet", tip = "Minus my bag: what you still need. Whole recipe: everything, as if your bag was empty.", onClick = function()
				full = not full
				draw()
			end })
			for _, c in list:GetChildren() do
				if c:IsA("GuiObject") and c.Name ~= "_" then
					c:Destroy()
				end
			end
			UI.text(list, full and "TO FIND" or "STILL TO FIND", { 12, 10, 0, 14 }, { font = "title", size = 9, color = Theme.gold })
			local inside = UI.scroll(list, { 10, 32, -6, -8 }, { auto = false })
			local y = 0
			local function row(key: string, n: number, color: Color3)
				local icon, tint, name = Cards.info(key)
				local f = UI.frame(inside, { 0, y, -10, 30 }, Theme.panel)
				UI.icon(f, icon, tint, { 3, "c", 24, 24 })
				UI.text(f, name, { 32, 0, -52, 0 }, { size = 14, trunc = true })
				UI.text(f, UI.short(n), { -5, 0, 50, 0 }, { size = 14.5, font = "bold", align = "r", color = color })
				if not Theme.currency[key] then
					UI.hit(f, function()
						o.where(key)
					end)
				end
				y += 33
			end
			local keys = Cards.sortedKeys(missing)
			-- easy finds first
			table.sort(keys, function(a, b)
				local m, o = Materials.get(a), Materials.get(b) -- not a material: a relic, last
				local x, z = m and Rarity.index(m.rarity) or 99, o and Rarity.index(o.rarity) or 99
				return if x ~= z then x < z else a < b
			end)
			for _, key in keys do
				row(key, missing[key], full and Theme.text or Theme.bad)
			end
			if #keys == 0 then
				UI.text(inside, "Nothing. You have all the finds.", { 2, 0, -10, 36 }, { size = 15, wrap = true, valign = "t", color = Theme.good })
				y = 42
			end
			UI.text(inside, "WORK OF ALL STEPS", { 2, y + 8, 0, 12 }, { font = "title", size = 8, color = Theme.gold })
			y += 26
			for _, key in Cards.sortedKeys(price) do
				row(key, price[key], State.has(key) >= price[key] and Theme.good or Theme.bad)
			end
			inside.CanvasSize = UDim2.fromOffset(0, y + 4)
		end
		local token = 0
		input:GetPropertyChangedSignal("Text"):Connect(function()
			find = input.Text:sub(1, 40)
			token += 1
			local mine = token
			task.delay(0.2, function()
				if token == mine and input.Parent then
					draw()
				end
			end)
		end)
		draw()
		return bh
	end)
end

return Tree
