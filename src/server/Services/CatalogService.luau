-- The item book (stage 3 plan, part 4, commits G and H): Catalog_Seen(seaId)
-- clears a section's "NEW" when the book shows it; the section rewards
-- (CatalogRewards.grantDue) are checked by a before-sync hook on every
-- sync of the profile, the first full one on load too, so a threshold
-- reached any way -- a find, a merge, the tavern, the shipyard, before
-- commit H -- is paid in the same State_Sync (a `catalog_reward` event per
-- threshold). The 100% cosmetics show on the player's ships (PlotService)
-- and as a title over the character's head.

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

local CatalogService = {}

local rng = Random.new()
local TITLE = "CatalogTitle"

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
	local seaId = CatalogRewards.worn(data, "titles")
	local board = head:FindFirstChild(TITLE) :: BillboardGui?
	if seaId == nil then
		if board ~= nil then
			board:Destroy()
		end
		return
	end
	if board == nil then
		local created = Instance.new("BillboardGui")
		created.Name = TITLE
		-- Wide enough for the longest title (25 characters at 18 px).
		created.Size = UDim2.fromOffset(340, 26)
		created.StudsOffset = Vector3.new(0, 3.2, 0)
		created.MaxDistance = 80
		created.AlwaysOnTop = false
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = 18
		label.TextColor3 = Color3.fromRGB(255, 214, 90)
		label.TextStrokeTransparency = 0.4
		label.Parent = created
		created.Parent = head
		board = created
	end
	local label = (board :: BillboardGui):FindFirstChild("Text") :: TextLabel
	label.Text = Strings.catalog.titles[seaId] or ""
	(board :: BillboardGui):SetAttribute("SeaId", seaId)
end

function CatalogService.init()
	Remotes.handle("Catalog_Seen", seen)
	PlayerData.beforeSync(function(player, data)
		local granted = CatalogRewards.grantDue(data, config, items, {
			rng = rng,
			cfg = config,
			eggs = eggs,
			items = items,
			now = os.time(),
		})
		local cosmetic = false
		for _, entry in granted do
			PlayerData.pushEvent(player, {
				kind = "catalog_reward",
				seaId = entry.seaId,
				pct = entry.pct,
				coins = entry.coins,
				cosmetic = entry.cosmetic,
			})
			cosmetic = cosmetic or entry.cosmetic ~= nil
		end
		if cosmetic then
			-- The hook doesn't yield: the world after the sync.
			task.defer(function()
				PlotService.syncPlot(player)
				setTitle(player)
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
