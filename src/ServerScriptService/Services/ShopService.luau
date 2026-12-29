--!strict
--[[
	The shop: fixed trades, a daily gear shelf, settings, and what is sold for Robux.
	Only passes are for sale: coins and gems are swapped for each other, never sold. Should
	Config.PRODUCTS ever get something, Roblox counts cases as paid random items. The rules for
	that are ready: exact odds on the case screen (DETAILS), no sale to players in places where that
	is not allowed, and no trading for players who may not trade paid things.
]]
local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local DungeonService = require(script.Parent.DungeonService)
local Shop = require(RS.ItemData.Shop)
local Config = require(RS.Shared.Config)

local ShopService = { handlers = {} :: { [string]: any } }
local H = ShopService.handlers

local Push = RS.Remotes.Push :: RemoteEvent

local function push(player: Player, kind: string, data: any)
	if player.Parent == game:GetService("Players") then
		Push:FireClient(player, kind, data)
	end
end

H["shop.buy"] = function(player: Player, a: any)
	local offer = type(a.id) == "string" and Shop.byId[a.id]
	if not offer then
		return false, "Unknown offer."
	end
	local ok, err = Economy.spend(player, offer.cost)
	if not ok then
		return false, err
	end
	Economy.grant(player, offer.give)
	return true, { reward = offer.give }
end

H["shop.shelf"] = function(player: Player, a: any)
	local p = Data.get(player)
	local day = Shop.today()
	if p.shop.day ~= day then
		p.shop = { day = day, bought = {} }
		Data.mark(player, "shop")
	end
	local shelf = Shop.shelf(player.UserId, day, p.cleared)
	local offer = type(a.i) == "number" and shelf[a.i]
	if not offer then
		return false, "Unknown offer."
	elseif p.shop.bought[tostring(a.i)] then
		return false, "Sold out until tomorrow."
	elseif Economy.count(p.items) >= Economy.itemCapacity(player) then
		return false, "Your bag is full. Sell some gear first."
	end
	local ok, err = Economy.spend(player, { coins = offer.price })
	if not ok then
		return false, err
	end
	p.shop.bought[tostring(a.i)] = true
	Data.mark(player, "shop")
	local uid = Economy.addItem(player, offer.item)
	return true, { item = { uid = uid, id = offer.item.id, r = offer.item.r } }
end

local SETTINGS: { [string]: (any) -> boolean } = {
	sfx = function(v) return type(v) == "number" and v >= 0 and v <= 10 and v == math.floor(v) end,
	music = function(v) return type(v) == "number" and v >= 0 and v <= 10 and v == math.floor(v) end,
	speed = function(v) return v == 1 or v == 2 or v == 3 end,
	sfxOn = function(v) return type(v) == "boolean" end,
	musicOn = function(v) return type(v) == "boolean" end,
	motion = function(v) return type(v) == "boolean" end,
	low = function(v) return type(v) == "boolean" end,
	skip = function(v) return type(v) == "boolean" end,
	autoBoon = function(v) return type(v) == "boolean" end,
	duels = function(v) return type(v) == "boolean" end,
	trades = function(v) return type(v) == "boolean" end,
}
H["settings.set"] = function(player: Player, a: any)
	local check = type(a.key) == "string" and SETTINGS[a.key]
	if not check or not check(a.value) then
		return false, "Unknown setting."
	elseif a.key == "speed" and a.value > Economy.topSpeed(player) then
		return false, Data.get(player).iron and "An ironman fights at 1x or 2x speed." or "3x speed is in the shop."
	end
	Data.get(player).settings[a.key] = a.value
	Data.mark(player, "settings", a.key)
	return true, {}
end

-- game passes ---------------------------------------------------------------------
local function owns(player: Player, pass: any): boolean?
	local ok, status = pcall(function()
		return (MarketplaceService :: any):GetPassOwnershipAsync(player, pass.id)
	end)
	if not ok then
		return nil -- no answer
	end
	return status.Active == true
end

local function give(player: Player, owned: { [string]: boolean })
	local before = Economy.topSpeed(player)
	Economy.passes[player] = owned
	local run = DungeonService._runs[player]
	if run and Economy.topSpeed(player) > before then
		run.minTime *= before / Economy.topSpeed(player) -- the fight that is on can already go faster
	end
	push(player, "passes", owned)
end
ShopService._give = give

function ShopService.checkPasses(player: Player)
	for attempt = 1, 4 do
		local owned, missing = table.clone(Economy.passes[player] or {}), false
		for _, pass in Config.PASSES do
			if pass.id > 0 then
				local has = owns(player, pass)
				if has == nil then
					missing = true
				else
					owned[pass.key] = has or nil
				end
			end
		end
		if player.Parent then
			give(player, owned)
		end
		if not missing or not player.Parent then
			return
		end
		task.wait(attempt * 4)
	end
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: any, id: number, bought: boolean)
	if not bought then
		return
	end
	for _, pass in Config.PASSES do
		if pass.id == id and pass.id > 0 then
			-- a cheater can fake this signal, so Roblox has the last word (Studio purchases are pretend)
			for attempt = 1, 5 do
				if RunService:IsStudio() or owns(player, pass) then
					local owned = table.clone(Economy.passes[player] or {})
					owned[pass.key] = true
					give(player, owned)
					push(player, "bought", { name = pass.name, icon = pass.icon, color = pass.color })
					return
				end
				task.wait(attempt)
			end
		end
	end
end)

H["pass.buy"] = function(player: Player, a: any)
	for _, pass in Config.PASSES do
		if pass.key == a.key and pass.id > 0 then
			MarketplaceService:PromptGamePassPurchase(player, pass.id)
			return true, {}
		end
	end
	return false, "Not available."
end

-- gems and coins ------------------------------------------------------------------
H["robux.buy"] = function(player: Player, a: any)
	for _, product in Config.PRODUCTS do
		if product.key == a.key and product.id > 0 then
			local policy = Economy.policy[player]
			if policy and not policy.sell then
				return false, "Gems and coins cannot be bought where you live. You can still earn them."
			end
			MarketplaceService:PromptProductPurchase(player, product.id)
			return true, {}
		end
	end
	return false, "Not available."
end

--[[ One purchase of gems or coins. True only when it is in the save for good; otherwise
	Roblox asks again later. The number of each purchase stays in the profile, and in the
	player's profile list when they change profiles, so nothing is handed over twice. ]]
function ShopService._receipt(player: Player, info: any): boolean
	local product: any = nil
	for _, one in Config.PRODUCTS do
		if one.id > 0 and one.id == info.ProductId then
			product = one
		end
	end
	if not product then
		warn("[Shop] unknown product " .. tostring(info.ProductId))
		return false
	end
	local deadline = os.clock() + 20
	while not Data.get(player) and player.Parent and os.clock() < deadline do
		task.wait(0.2)
	end
	local p = Data.get(player)
	if not p then
		return false
	end
	local account = Data.account(player)
	if not table.find(p.receipts, info.PurchaseId) and not (account and table.find(account.receipts, info.PurchaseId)) then
		if p.iron then
			push(player, "notice", { text = "Your purchase waits for you. Open a normal profile and rejoin to get it." })
			return false
		end
		Economy.grant(player, product.give)
		table.insert(p.receipts, info.PurchaseId)
		if #p.receipts > 100 then
			table.remove(p.receipts, 1)
		end
		push(player, "patch", Data.takePatch(player) or {})
		push(player, "bought", { give = product.give })
	end
	return Data.save(player)
end

-- What Roblox allows where this player lives. Until that is known nothing is sold or traded.
function ShopService.checkPolicy(player: Player)
	if not Config.sellsCurrency() then
		Economy.policy[player] = { sell = true, trade = true }
		return
	end
	Economy.policy[player] = { sell = false, trade = false }
	for attempt = 1, 6 do
		local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if not player.Parent then
			return
		elseif ok then
			Economy.policy[player] = { sell = info.ArePaidRandomItemsRestricted == false, trade = info.IsPaidItemTradingAllowed == true }
			push(player, "policy", Economy.policy[player])
			return
		end
		task.wait(attempt * 3)
	end
end

function ShopService.start()
	MarketplaceService.ProcessReceipt = function(info: any)
		local player = game:GetService("Players"):GetPlayerByUserId(info.PlayerId)
		local ok, done = pcall(function()
			return player ~= nil and ShopService._receipt(player, info)
		end)
		if not ok then
			warn("[Shop] purchase failed: " .. tostring(done))
		end
		return ok and done and Enum.ProductPurchaseDecision.PurchaseGranted or Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

return ShopService
