-- Gives each player one of the port's plots once their profile has loaded,
-- keeps the plot's boats and docks in step with the profile, and puts the
-- character at the plot on every spawn.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PortBuilder = require(script.Parent.PortBuilder)
local Gates = require(ReplicatedStorage:WaitForChild("Shared").logic.Gates)
local CatalogRewards = require(ReplicatedStorage:WaitForChild("Shared").logic.CatalogRewards)
local config = require(ReplicatedStorage:WaitForChild("Shared").data.config)
local BoatBuilder = require(script.Parent.BoatBuilder)
local PlayerData = require(script.Parent.Parent.Services.PlayerData)
local Strings = require(ReplicatedStorage:WaitForChild("Shared").data.strings)

local PlotService = {}

local plots: { PortBuilder.Plot } = {}
local owners: { [Player]: PortBuilder.Plot } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}
-- Who hears that our code put a character on its plot (BarrelService: the
-- record of its path starts again there; stage 4 plan, S3).
local placedListeners: { (player: Player, character: Model) -> () } = {}

function PlotService.onCharacterPlaced(listener: (player: Player, character: Model) -> ())
	table.insert(placedListeners, listener)
end

-- Ship ids in dock order: ship_1 -> dock 1, ship_2 -> dock 2, ...
function PlotService.shipOrder(ships: { [string]: any }): { string }
	local ids = {}
	for shipId in ships do
		table.insert(ids, shipId)
	end
	table.sort(ids, function(a, b)
		local na, nb = tonumber(string.match(a, "%d+$")), tonumber(string.match(b, "%d+$"))
		if na and nb and na ~= nb then
			return na < nb
		end
		return a < b
	end)
	return ids
end

function PlotService.getPlot(player: Player): PortBuilder.Plot?
	return owners[player]
end

function PlotService.boatModel(player: Player, shipId: string): Model?
	local plot = owners[player]
	if plot == nil then
		return nil
	end
	return plot.boats:FindFirstChild(shipId) :: Model?
end

-- Rebuilds what the plot shows from the profile: dock 2 arm, one boat per
-- ship at its dock, hull colour from the equipped board.
function PlotService.syncPlot(player: Player)
	local plot = owners[player]
	local data = PlayerData.get(player)
	if plot == nil or data == nil then
		return
	end
	PortBuilder.setDock2(plot, data.docks >= 2)
	-- The tavern from gate 4 (commit 5.4).
	PortBuilder.setTavern(plot, data.seaUnlocked >= config.tavern.opensAtSea)
	-- The forge from gate 5 (commit 5.5).
	PortBuilder.setForge(plot, data.seaUnlocked >= config.forge.opensAtSea)
	local dockStatus = Gates.dock2Status(data, config)
	PortBuilder.setDock2Construction(
		plot,
		if dockStatus == "building" or dockStatus == "ready"
			then os.time() + Gates.dock2SecondsLeft(data, config)
			else nil
	)

	local wanted = {}
	for index, shipId in PlotService.shipOrder(data.ships) do
		wanted[shipId] = true
		local dock = plot.anchors[`Dock{index}`]
		local model = plot.boats:FindFirstChild(shipId) :: Model?
		local ship = data.ships[shipId]
		-- A rebuilt ship (stage 3 plan, part 1, decision 4) gets the model
		-- of its new class; a rebuild only happens at the dock.
		if model ~= nil and model:GetAttribute("Class") ~= ship.class then
			model:Destroy()
			model = nil
		end
		if model == nil and dock ~= nil then
			local built = BoatBuilder.build(shipId, dock.CFrame, ship.class)
			built:SetAttribute("ShipId", shipId)
			built:SetAttribute("OwnerUserId", player.UserId)
			built:SetAttribute("DockCFrame", dock.CFrame)
			built.Parent = plot.boats
			model = built
		end
		if model ~= nil then
			local hull = ship.equipped.plank_1
			BoatBuilder.setHull(model, if hull then hull.variant else nil)
			-- The book's flag and figurehead (commit H; the master's, commit
			-- J), on every sync.
			local flag = CatalogRewards.worn(data, "flags")
			local figurehead = CatalogRewards.worn(data, "figureheads")
			BoatBuilder.setCosmetics(model, flag, figurehead)
			-- Clients animate boats from these (VoyageView).
			local voyage = ship.voyage
			model:SetAttribute("DepartedAt", if voyage then voyage.departedAt else nil)
			model:SetAttribute("Duration", if voyage then voyage.duration else nil)
			model:SetAttribute("SeaId", if voyage then voyage.seaId else nil)
		end
	end
	for _, child in plot.boats:GetChildren() do
		if not wanted[child.Name] then
			child:Destroy()
		end
	end
end

local function placeCharacter(player: Player, character: Model)
	local plot = owners[player]
	if plot == nil then
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root ~= nil and character.Parent ~= nil then
		task.defer(function()
			character:PivotTo(plot.anchors.Spawn.CFrame)
			for _, listener in placedListeners do
				task.spawn(listener, player, character)
			end
		end)
	end
end

local function assign(player: Player)
	if owners[player] ~= nil then
		return
	end
	local free = nil
	for _, plot in plots do
		if plot.folder:GetAttribute("OwnerUserId") == 0 then
			free = plot
			break
		end
	end
	if free == nil then
		player:Kick(Strings.kick.serverFull)
		return
	end
	owners[player] = free
	free.folder:SetAttribute("OwnerUserId", player.UserId)
	PortBuilder.setOwnerName(free, player.DisplayName)
	PlotService.syncPlot(player)

	characterConnections[player] = player.CharacterAdded:Connect(function(character)
		placeCharacter(player, character)
	end)
	if player.Character ~= nil then
		placeCharacter(player, player.Character)
	end
end

local function release(player: Player)
	local plot = owners[player]
	owners[player] = nil
	local connection = characterConnections[player]
	characterConnections[player] = nil
	if connection ~= nil then
		connection:Disconnect()
	end
	if plot == nil then
		return
	end
	plot.boats:ClearAllChildren()
	PortBuilder.setDock2(plot, false)
	PortBuilder.setDock2Construction(plot, nil)
	PortBuilder.setTavern(plot, false)
	PortBuilder.setForge(plot, false)
	PortBuilder.setOwnerName(plot, nil)
	plot.folder:SetAttribute("OwnerUserId", 0)
end

function PlotService.init()
	plots = PortBuilder.build()

	PlayerData.onLoaded(function(player)
		assign(player)
	end)
	PlayerData.onReset(function(player)
		local plot = owners[player]
		if plot == nil then
			return
		end
		plot.boats:ClearAllChildren()
		task.defer(function()
			PlotService.syncPlot(player)
			if player.Character ~= nil then
				placeCharacter(player, player.Character)
			end
		end)
	end)
	PlayerData.onUnloading(release)
	Players.PlayerRemoving:Connect(release)
end

return PlotService
