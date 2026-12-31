--!strict
-- The Road of History: a gallery with one picture for every gift you get for meeting people from
-- the past. What it pays is in Shared.History; the server checks every claim.
local RS = game:GetService("ReplicatedStorage")
local Client = script.Parent
local App = require(Client.App)
local UI = require(Client.UI)
local Theme = require(Client.Theme)
local State = require(Client.State)
local Sprite = require(Client.Sprite)
local Cards = require(Client.Cards)
local Reveal = require(Client.Reveal)
local SpriteArt = require(RS.UIAssets.SpriteArt)
local Characters = require(RS.CharacterData.Characters)
local Rarity = require(RS.Shared.Rarity)
local Rarest = require(RS.Shared.Rarest)
local History = require(RS.Shared.History)

local Road = {}

local PICTURE, GAP = 148, 14

-- A hero from the road gets the same big moment as one from a case.
local function meet(hero: any)
	local def = Characters.get(hero.id)
	local rarity = Rarity.get(def.rarity)
	local layer = UI.frame(UI.overlayLayer, { 0, 0, 0, 0 }, Theme.night, { Name = "Opening" })
	local _, world = Reveal.backdrop(layer, rarity.color)
	local shield = UI.new("TextButton", layer, { At = { 0, 0, 0, 0 }, BackgroundTransparency = 1, Text = "", Selectable = false, ZIndex = 50 })
	local stage = UI.frame(layer, { 0, 0, 0, 0 })
	local ctx: any = { skip = false, dead = false, world = world }
	layer.Destroying:Connect(function()
		ctx.dead = true
	end)
	shield.Activated:Connect(function()
		ctx.skip = true
	end)
	Reveal.play(ctx, stage, {
		tier = rarity.i, color = rarity.color, dark = rarity.dark, rarity = def.rarity, name = def.name,
		line = "Road of History", odds = Rarest.score(def.id, "Normal"),
		tag = hero.new and "NEW" or "DUPLICATE", tagColor = hero.new and Theme.hex(0x4BB35A) or Theme.raised,
		grid = function()
			return def.look, SpriteArt.character(def.look, "Normal", 0)
		end,
		draw = function(label: ImageLabel, dark: boolean)
			Sprite.character(label, def.look, "Normal", 0, dark and "silhouette" or nil)
		end,
	})
	-- a gift you get once stays until you tap
	local shown = os.clock()
	while not ctx.skip and not ctx.dead and os.clock() - shown < 60 do
		task.wait()
	end
	layer:Destroy()
end

function Road.show()
	local w = math.min(UI.W - 20, 840)
	UI.modal({ title = "ROAD OF HISTORY", w = w, h = 430, edge = Theme.gold }, function(body, close)
		local total = #History.list
		UI.text(body, "Meet different people from the past in History Cases. Every picture is a gift.", { 0, 0, -36, 18 }, { size = 15, color = Theme.muted, trunc = true })
		local bar = UI.bar(body, { 0, 24, 0, 20 }, Theme.gold, 0, { text = "", size = 15 })
		local wall = UI.panel(body, { 0, 52, 0, -50 }, { color = Theme.slot, notch = 2, flat = true })
		local track = UI.new("ScrollingFrame", wall, { At = { 6, 4, -6, -4 }, BackgroundTransparency = 1, ScrollBarThickness = 7, ScrollBarImageColor3 = Theme.trim, ScrollingDirection = Enum.ScrollingDirection.X, CanvasSize = UDim2.fromOffset(#History.road * (PICTURE + GAP) + GAP, 0) })
		local claiming = false
		local first = true

		local function draw()
			UI.clear(track)
			local found = History.found(State.p.book)
			bar(found / total, found .. " of " .. total .. " met")
			-- the rail the pictures hang from, golden as far as you have come
			UI.frame(track, { 0, 9, #History.road * (PICTURE + GAP) + GAP, 5 }, Theme.trim)
			local next_: number? = nil
			for i, step in History.road do
				local x = GAP + (i - 1) * (PICTURE + GAP)
				local reached, claimed = found >= step.count, State.p.claimed[step.id] == true
				local ready = reached and not claimed
				if not claimed and not next_ then
					next_ = i
				end
				if reached then
					UI.frame(track, { x - GAP, 9, PICTURE + GAP, 5 }, Theme.gold, { ZIndex = 2 })
				end
				UI.chain(track, x + 18, 12, 18, 1)
				UI.chain(track, x + PICTURE - 28, 12, 18, 1)
				local def = step.hero and Characters.get(step.hero)
				local rarity = def and Rarity.get(def.rarity)
				local box = UI.panel(track, { x, 28, PICTURE, -14 }, { color = Theme.raised, edge = ready and Theme.gold or rarity and rarity.color or Theme.trim, notch = 3, z = 3, name = step.id })
				-- the painting
				local window = UI.panel(box, { "c", 8, PICTURE - 20, 88 }, { color = rarity and rarity.dark or Theme.panel, edge = Theme.hex(0xC98F55), notch = 2, flat = true })
				if def then
					UI.frame(window, { 4, 52, -4, -4 }, rarity.color, { BackgroundTransparency = 0.72 })
					local art = Sprite.label(window, { ZIndex = 3 })
					UI.at(art, { "c", 5, 80, 80 })
					Sprite.character(art, def.look, "Normal", 0)
				else
					UI.icon(window, step.cases and "chest" or "gem", step.cases and 0xC23B4E or 0x5FD0F5, { "c", 12, 64, 64 })
				end
				-- how many people it takes
				local tag = UI.panel(box, { 4, 4, #tostring(step.count) * 11 + 16, 22 }, { color = Theme.ink, edge = reached and Theme.gold or Theme.trim, notch = 2, flat = true, z = 5 })
				UI.text(tag, tostring(step.count), { 0, 0, 0, 0 }, { font = "title", size = 10, align = "c", color = reached and Theme.gold or Theme.text, z = 6 })
				-- what it is
				if def then
					UI.text(box, def.name, { 4, 100, -4, 32 }, { size = 15, font = "bold", align = "c", wrap = true })
					UI.text(box, def.rarity, { 4, 132, -4, 16 }, { size = 14, font = "bold", align = "c", color = rarity.color })
				else
					local y = 102
					if step.cases then
						UI.text(box, step.cases .. " free cases", { 4, y, -4, 18 }, { size = 15, font = "bold", align = "c" })
						y += 21
					end
					if step.reward then
						local prize = State.prize(step.reward)
						local keys = Cards.sortedKeys(prize)
						local wide = 0
						for _, key in keys do
							wide += 20 + 5 + #UI.short(prize[key]) * 8.2 + 6
						end
						Cards.bundle(box, math.max((PICTURE - wide + 6) / 2, 4), y, prize, { size = 20, gap = 6, width = PICTURE - 8 })
					end
				end
				if claimed then
					UI.icon(box, "check", 0x74DB74, { "c", -7, 32, 32 }, { ZIndex = 4 })
				else
					UI.button(box, { 8, -8, -8, 34 }, { text = ready and "CLAIM" or step.count - found .. " TO GO", name = "Claim" .. step.id, size = 9, kind = "primary", sound = "claim", disabled = not ready, why = "Meet " .. step.count - found .. " more people from history.", z = 4, onClick = function()
						if claiming then
							return
						end
						claiming = true
						local ok, r = State.request("history.claim", { id = step.id })
						claiming = false
						if not ok then
							return
						end
						if r.cases then
							UI.toast("+" .. r.cases .. " free History Cases", "good", "chest", 0xC23B4E)
						end
						Cards.toastReward(r.reward)
						if r.hero then
							close()
							meet(r.hero)
							Road.show()
						elseif track.Parent then
							draw()
						end
					end })
				end
			end
			if first then -- start at the next gift
				first = false
				track.CanvasPosition = Vector2.new(math.max(((next_ or #History.road) - 2) * (PICTURE + GAP), 0) * UI.scale, 0)
			end
		end
		draw()

		local half = (w - 28 - 10) / 2
		UI.button(body, { 0, -0.01, half, 42 }, { text = "OPEN HISTORY CASES", name = "RoadCases", size = 10, kind = "primary", icon = "chest", iconColor = 0xC23B4E, iconSize = 26, onClick = function()
			close()
			App.go("Cases", { id = History.CASE })
		end })
		UI.button(body, { half + 10, -0.01, half, 42 }, { text = "WHO IS MISSING", name = "RoadBook", size = 10, icon = "book", iconColor = 0xB36BF2, iconSize = 26, onClick = function()
			close()
			App.go("Book", { cat = History.CATEGORY })
		end })
	end)
end

return Road
