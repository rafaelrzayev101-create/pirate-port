--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- commit H, by steps (the runner run_catalog_rewards_check.py does the
-- rest):
--   "start"   keeps the synced profile and the events in shared.ppRewards,
--             and a timeline of what the screen shows (the chest card's
--             title, the egg window, a boss fight) every 0.05 s;
--   "rows"    the rows found of section %SEA%, and the next normal / gold /
--             rainbow rows not found yet, as "found|total|id.variant,...";
--   "state"   coins, the catalog keys paid, the cosmetics, the events;
--   "timeline" the timeline since %SINCE% (os.clock), as text;
--   "world"   the flag, the figurehead on the player's ships, the title.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.logic.Catalog)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local STEP = "%STEP%"
local SEA = tonumber("%SEA%") or 1
local SINCE = tonumber("%SINCE%") or 0
local COUNT = tonumber("%COUNT%") or 0
local VARIANTS = "%VARIANTS%"

if STEP == "start" then
	if shared.ppRewards and shared.ppRewards.connection then
		shared.ppRewards.connection:Disconnect()
		shared.ppRewards.running = false
	end
	local pp = { data = nil, events = {}, timeline = {}, running = true }
	shared.ppRewards = pp
	pp.connection = ReplicatedStorage.Remotes.State_Sync.OnClientEvent:Connect(function(payload)
		if payload.full or pp.data == nil then
			pp.data = {}
		end
		for key, value in payload.changed do
			pp.data[key] = value
		end
		for _, event in payload.events do
			table.insert(pp.events, { at = os.clock(), event = event })
		end
	end)
	task.spawn(function()
		local last = ""
		while pp.running do
			local overlay = gui:FindFirstChild("Overlay")
			local chest = overlay and overlay:FindFirstChild("ChestReveal", true) :: GuiObject?
			local title = chest and chest:FindFirstChildWhichIsA("TextLabel")
			local egg = overlay and overlay:FindFirstChild("EggWindow", true) :: GuiObject?
			local now = string.format(
				"card=%s egg=%s",
				if chest and chest.Visible and title then title.Text else "-",
				tostring(egg ~= nil and egg.Visible)
			)
			if now ~= last then
				table.insert(pp.timeline, { at = os.clock(), what = now })
				last = now
			end
			task.wait(0.05)
		end
	end)
	ReplicatedStorage.DevRemotes.Dev_Resync:FireServer()
	return tostring(os.clock())
end

local pp = shared.ppRewards
local data = pp and pp.data
if data == nil then
	return "FAIL: no synced profile"
end

if STEP == "rows" then
	local found, total = Catalog.progress(data, SEA, items, config)
	local wanted = {}
	for variant in string.gmatch(VARIANTS, "%a+") do
		wanted[variant] = true
	end
	local list = {}
	for _, row in Catalog.rows(SEA, items, config) do
		if #list >= COUNT then
			break
		end
		if
			wanted[row.variant]
			and Catalog.counted(items[row.itemId], row.variant, config)
			and not Catalog.has(data, row.itemId, row.variant)
		then
			table.insert(list, `{row.itemId}.{row.variant}`)
		end
	end
	return string.format("%d|%d|%s", found, total, table.concat(list, ","))
end

if STEP == "state" then
	local keys, rewards = {}, {}
	for key in data.rewards or {} do
		if string.sub(key, 1, 8) == "catalog_" then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	for _, entry in pp.events do
		if entry.event.kind == "catalog_reward" then
			table.insert(
				rewards,
				string.format(
					"s%d %d%% %d%s",
					entry.event.seaId,
					entry.event.pct,
					entry.event.coins,
					if entry.event.cosmetic then " " .. entry.event.cosmetic else ""
				)
			)
		end
	end
	local cosmetics = {}
	for kind, list in data.cosmetics or {} do
		for seaKey in list do
			table.insert(cosmetics, `{kind}:{seaKey}`)
		end
	end
	table.sort(cosmetics)
	return string.format(
		"%d|%s|%s|%s",
		data.coins,
		table.concat(keys, ","),
		table.concat(rewards, ";"),
		table.concat(cosmetics, ",")
	)
end

if STEP == "timeline" then
	local parts = {}
	for _, entry in pp.timeline do
		if entry.at >= SINCE then
			table.insert(parts, string.format("%.1f %s", entry.at - SINCE, entry.what))
		end
	end
	for _, entry in pp.events do
		local kind = entry.event.kind
		if
			entry.at >= SINCE and (kind == "boss_fight" or kind == "chest" or kind == "egg" or kind == "catalog_reward")
		then
			table.insert(parts, string.format("%.1f event %s", entry.at - SINCE, kind))
		end
	end
	table.sort(parts, function(a, b)
		return (tonumber(string.match(a, "^[%d%.]+")) or 0) < (tonumber(string.match(b, "^[%d%.]+")) or 0)
	end)
	return table.concat(parts, "\n")
end

if STEP == "world" then
	local plot = nil
	for _, candidate in workspace.Port.Plots:GetChildren() do
		if candidate:GetAttribute("OwnerUserId") == player.UserId then
			plot = candidate
		end
	end
	local parts = {}
	for _, model in (plot and plot:FindFirstChild("Boats") or Instance.new("Folder")):GetChildren() do
		local flag = model:FindFirstChild("Flag", true) :: BasePart?
		local figure = model:FindFirstChild("Figurehead", true) :: BasePart?
		table.insert(
			parts,
			string.format(
				"%s flag sea %s colour %s; figurehead %s",
				model.Name,
				tostring(flag and flag:GetAttribute("CatalogSea")),
				if flag then tostring(flag.Color) else "-",
				if figure
					then `sea {tostring(figure:GetAttribute("CatalogSea"))}, visible {tostring(figure.Transparency < 1)}`
					else "none"
			)
		)
	end
	local head = player.Character and player.Character:FindFirstChild("Head")
	local board = head and head:FindFirstChild("CatalogTitle") :: BillboardGui?
	local label = board and board:FindFirstChild("Text") :: TextLabel?
	table.insert(
		parts,
		if label
			then string.format("title «%s» %d px, %s", label.Text, label.TextSize, tostring(board.Enabled))
			else "title none"
	)
	return table.concat(parts, "\n")
end
if STEP == "geometry" then
	-- Each ship's Figurehead: built with the model; clear of its Bow and
	-- Hull; at the bow's tip on its flat top; its offset from the Hull (on
	-- this client, at sea or at the dock) the build's.
	local plot = nil
	for _, candidate in workspace.Port.Plots:GetChildren() do
		if candidate:GetAttribute("OwnerUserId") == player.UserId then
			plot = candidate
		end
	end
	local parts = {}
	for _, model in (plot and plot:FindFirstChild("Boats") or Instance.new("Folder")):GetChildren() do
		local hull = model.PrimaryPart
		local bow = model:FindFirstChild("Bow", true) :: BasePart?
		local figure = model:FindFirstChild("Figurehead", true) :: BasePart?
		if hull == nil or figure == nil then
			table.insert(parts, `{model.Name}: no Figurehead`)
		else
			local params = OverlapParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { hull, bow }
			local touching = workspace:GetPartsInPart(figure, params)
			local offset = hull.CFrame:ToObjectSpace(figure.CFrame)
			local tipZ = hull.Size.Z / 2 + (if bow then bow.Size.Z else 0)
			table.insert(
				parts,
				string.format(
					"%s state %s: touching %d; z %.2f (tip %.2f); y %.2f; rot %.3f; visible %s",
					model.Name,
					tostring(model:GetAttribute("DepartedAt") ~= nil),
					#touching,
					offset.Position.Z,
					tipZ,
					offset.Position.Y,
					math.acos(math.clamp(offset.LookVector.Z, -1, 1)),
					tostring(figure.Transparency < 1)
				)
			)
		end
	end
	local head = player.Character and player.Character:FindFirstChild("Head")
	local board = head and head:FindFirstChild("CatalogTitle") :: BillboardGui?
	local label = board and board:FindFirstChild("Text") :: TextLabel?
	table.insert(
		parts,
		if label then string.format("title «%s» fits %s", label.Text, tostring(label.TextFits)) else "title none"
	)
	return table.concat(parts, "\n")
end
return "unknown step"
