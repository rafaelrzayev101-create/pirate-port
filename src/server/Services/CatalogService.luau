-- The item book (stage 3 plan, part 4, commits G and H): Catalog_Seen(seaId)
-- clears a section's "NEW" when the book shows it; the section rewards
-- (CatalogRewards.grantDue) are checked by a before-sync hook on every
-- sync of the profile, the first full one on load too, so a threshold
-- reached any way -- a find, a merge, the tavern, the shipyard, before
-- commit H -- is paid in the same State_Sync (a `catalog_reward` event per
-- threshold). The cosmetics show on the player's ships (PlotService) and
-- as a title over the character's head. «Мастер коллекции» (commit J):
-- CatalogRewards.grantMasterDue in the same check, after the main track;
-- its rainbow figurehead (100%) is announced to the server (Announce).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.logic.Catalog)
local CatalogRewards = require(Shared.logic.CatalogRewards)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local eggs = require(Shared.data.eggs)
local Strings = require(Shared.data.strings)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local PlotService = require(script.Parent.Parent.World.PlotService)
local BoatBuilder = require(script.Parent.Parent.World.BoatBuilder)

local CatalogService = {}

local rng = Random.new()
local TITLE = "CatalogTitle"
-- The title's colour by its tier (world colours live with the world): the
-- main track's gold, the master's orange (the legendary rarity's), the
-- secret's turned round the hues on the clients (RainbowCosmetics).
local TITLE_COLORS = {
	normal = Color3.fromRGB(255, 214, 90),
	master = Color3.fromRGB(255, 150, 40),
	secret = Color3.fromRGB(150, 90, 220),
}
local TITLE_LISTS = { normal = "titles", master = "masterTitles", secret = "secretTitles" }

local function seen(player: Player, seaId: number)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Catalog.seen(data, seaId, items, config)
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
		return false, result, invalid
	end
	return true
end

-- The worn title over the character's head, above the name, seen by all.
local function setTitle(player: Player)
	local data = PlayerData.get(player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if data == nil or head == nil then
		return
	end
	local worn = CatalogRewards.worn(data, "titles")
	local board = head:FindFirstChild(TITLE) :: BillboardGui?
	if worn == nil then
		if board ~= nil then
			board:Destroy()
		end
		return
	end
	if board == nil then
		local created = Instance.new("BillboardGui")
		created.Name = TITLE
		-- Wide enough for the longest title (34 characters at 18 px:
		-- validate keeps them to that).
		created.Size = UDim2.fromOffset(460, 26)
		created.StudsOffset = Vector3.new(0, 3.2, 0)
		created.MaxDistance = 80
		created.AlwaysOnTop = false
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = 18
		label.TextStrokeTransparency = 0.4
		label.Parent = created
		created.Parent = head
		board = created
	end
	local label = (board :: BillboardGui):FindFirstChild("Text") :: TextLabel
	label.Text = Strings.catalog[TITLE_LISTS[worn.tier]][worn.seaId] or ""
	label.TextColor3 = TITLE_COLORS[worn.tier]
	if worn.tier == "secret" then
		CollectionService:AddTag(label, BoatBuilder.RAINBOW_TAG)
	else
		CollectionService:RemoveTag(label, BoatBuilder.RAINBOW_TAG)
	end
	(board :: BillboardGui):SetAttribute("SeaId", worn.seaId);
	(board :: BillboardGui):SetAttribute("Tier", worn.tier)
end

function CatalogService.init()
	Remotes.handle("Catalog_Seen", seen)
	PlayerData.beforeSync(function(player, data)
		local ctx = {
			rng = rng,
			cfg = config,
			eggs = eggs,
			items = items,
			now = os.time(),
		}
		local cosmetic = false
		local announced = {}
		for _, entry in CatalogRewards.grantDue(data, config, items, ctx) do
			PlayerData.pushEvent(player, {
				kind = "catalog_reward",
				track = "main",
				seaId = entry.seaId,
				pct = entry.pct,
				coins = entry.coins,
				cosmetic = entry.cosmetic,
			})
			cosmetic = cosmetic or entry.cosmetic ~= nil
		end
		-- No coins on the master's track: its card shows the cosmetic only.
		for _, entry in CatalogRewards.grantMasterDue(data, config, items, ctx) do
			PlayerData.pushEvent(player, {
				kind = "catalog_reward",
				track = entry.track,
				seaId = entry.seaId,
				pct = entry.pct,
				coins = 0,
				cosmetic = entry.cosmetic,
			})
			cosmetic = true
			if entry.cosmetic == "masterFigureheads" and config.catalog.master.announce then
				table.insert(announced, entry.seaId)
			end
		end
		if cosmetic then
			-- The hook doesn't yield: the world and the announcement after
			-- the sync.
			task.defer(function()
				PlotService.syncPlot(player)
				setTitle(player)
				for _, seaId in announced do
					Remotes.fireAll("Announce", "catalog_master", player.DisplayName, { seaId = seaId })
				end
			end)
		end
	end)
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Head", 10)
			setTitle(player)
		end)
		if player.Character ~= nil then
			setTitle(player)
		end
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	PlayerData.onLoaded(setTitle)
	PlayerData.onReset(setTitle)
end

return CatalogService
