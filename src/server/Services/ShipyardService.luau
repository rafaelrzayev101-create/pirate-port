-- Shipyard_Buy (goods, buildings and the rebuild into a ship class) and
-- Ship_Upgrade (SPEC_SYSTEMS §9) over the pure Shipyard module. The server
-- prices everything and picks the ship; the client only names what it
-- wants.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Shipyard = require(Shared.logic.Shipyard)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Strings = require(Shared.data.strings)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local PlotService = require(script.Parent.Parent.World.PlotService)

local ShipyardService = {}

type Handler = (player: Player, id: string) -> (boolean, string?, boolean?)

local buildingHandlers: { [string]: Handler } = {}

-- Later commits add buildings (the second dock) through this.
function ShipyardService.addBuilding(id: string, handler: Handler)
	buildingHandlers[id] = handler
end

local function refused(player: Player, reason: string)
	PlayerData.pushEvent(player, { kind = "refused", reason = reason })
end

local function buyGoods(player: Player, goodsId: string): (boolean, string?, boolean?)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Shipyard.buyGoods(data, goodsId, config, items)
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
		if not invalid then
			refused(player, result)
		end
		return false, result, invalid
	end
	PlotService.syncPlot(player)
	PlayerData.pushEvent(player, { kind = "purchase", what = "goods", itemId = result.itemId, shipId = result.shipId })
	return true
end

-- Rebuilds the first docked ship below the furthest sea's class into it
-- (stage 3 plan, part 1, decision 4): one update, then the dock's model is
-- built again for the new class.
local function rebuild(player: Player, classId: string): (boolean, string?, boolean?)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Shipyard.rebuild(data, classId, config, os.time())
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
		if not invalid then
			refused(player, result)
		end
		return false, result, invalid
	end
	PlotService.syncPlot(player)
	PlayerData.pushEvent(
		player,
		{ kind = "purchase", what = "class", classId = result.classId, shipId = result.shipId, from = result.from }
	)
	return true
end

local function upgrade(player: Player, shipId: string, track: string): (boolean, string?, boolean?)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Shipyard.upgrade(data, shipId, track, config)
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
		if not invalid then
			refused(player, result)
		end
		return false, result, invalid
	end
	PlayerData.pushEvent(player, { kind = "purchase", what = "upgrade", track = track, level = result.level })
	return true
end

-- A "Верфь" prompt on every plot's shop counter; the client opens the shop.
local function addPrompts()
	local plots = workspace:WaitForChild("Port"):WaitForChild("Plots")
	for _, plot in plots:GetChildren() do
		for _, descendant in plot:GetDescendants() do
			if descendant:IsA("BasePart") and descendant:GetAttribute("ShopCounter") then
				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = "ShopPrompt"
				prompt.ObjectText = Strings.shipyard.title
				prompt.ActionText = Strings.shipyard.open
				prompt.HoldDuration = 0
				prompt.MaxActivationDistance = 14
				prompt.RequiresLineOfSight = false
				prompt:SetAttribute("OpensShop", true)
				prompt.Parent = descendant
			end
		end
	end
end

function ShipyardService.init()
	Remotes.handle("Shipyard_Buy", function(player, id)
		if config.shipyard.goods[id] ~= nil then
			return buyGoods(player, id)
		end
		if config.shipClasses[id] ~= nil then
			return rebuild(player, id)
		end
		local building = buildingHandlers[id]
		if building ~= nil then
			return building(player, id)
		end
		return false, "unknown_purchase", true
	end)
	Remotes.handle("Ship_Upgrade", upgrade)
	addPrompts()
end

return ShipyardService
