--!strict
-- The shop: fixed trades, a daily gear shelf, settings, and optional game passes.
local MarketplaceService = game:GetService("MarketplaceService")
local RS = game:GetService("ReplicatedStorage")
local Data = require(script.Parent.DataService)
local Economy = require(script.Parent.EconomyService)
local Shop = require(RS.ItemData.Shop)
local Config = require(RS.Shared.Config)

local ShopService = { handlers = {} :: { [string]: any } }
local H = ShopService.handlers
local Push = RS.Remotes.Push :: RemoteEvent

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
	duels = function(v) return type(v) == "boolean" end,
	trades = function(v) return type(v) == "boolean" end,
}
H["settings.set"] = function(player: Player, a: any)
	local check = type(a.key) == "string" and SETTINGS[a.key]
	if not check or not check(a.value) then
		return false, "Unknown setting."
	end
	Data.get(player).settings[a.key] = a.value
	Data.mark(player, "settings", a.key)
	return true, {}
end

-- game passes ---------------------------------------------------------------------
local function check(player: Player)
	local owned = {}
	for _, pass in Config.PASSES do
		if pass.id > 0 then
			local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
			owned[pass.key] = ok and has or nil
		end
	end
	Economy.passes[player] = owned
	Push:FireClient(player, "passes", owned)
end
ShopService.checkPasses = check

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: any, id: number, bought: boolean)
	if not bought then
		return
	end
	for _, pass in Config.PASSES do
		if pass.id == id and pass.id > 0 then
			Economy.passes[player] = Economy.passes[player] or {}
			Economy.passes[player][pass.key] = true
			Push:FireClient(player, "passes", Economy.passes[player])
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

return ShopService
