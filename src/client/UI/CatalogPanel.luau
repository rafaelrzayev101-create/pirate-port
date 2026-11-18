-- The item book window (stage 3 plan, part 4, commit G; owner's answers
-- 9-11): a tab per launch sea, the section's percent and the whole book's,
-- then the kinds in the book's order, each item in its three rows -- found
-- (the name and variant), not found («???» on a dark block) or found and
-- not shown yet («NEW») -- and the «Добыча» block of the sea's resource's
-- mutations, found ones only. Opened by «Каталог» in the menu and by the
-- goal bar after sea 7; the first time on sea 1, then on the last tab.
-- Showing a tab sends Catalog_Seen once for its NEW rows; the window keeps
-- their «NEW» until the tab changes or it closes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.logic.Catalog)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)
local Panel = require(script.Parent.Panel)
local ItemView = require(script.Parent.ItemView)

local make = Build.make

local CatalogPanel = {}

local panel: Panel.PanelHandle
local current = 1
-- The tab's NEW rows as it was shown (Catalog_Seen clears them at once).
local shownNew: { [string]: boolean } = {}
local shownSea: number? = nil
local order = 0

local ROW_HEIGHT = 30

local function nextOrder(): number
	order += 1
	return order
end

local function text(props: { [string]: any }): TextLabel
	local base = {
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.text,
	}
	for key, value in props do
		base[key] = value
	end
	return make("TextLabel", base)
end

local function tabs()
	local row = make("Frame", {
		Name = "Tabs",
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 48),
		BackgroundTransparency = 1,
		Parent = panel.content,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}),
	})
	for _, seaId in Catalog.sections(config) do
		local tab = Hud.button({
			Name = `Tab_{seaId}`,
			LayoutOrder = seaId,
			Size = UDim2.fromOffset(52, 48),
			BackgroundColor3 = if seaId == current then Theme.gold else Theme.panelLight,
			TextColor3 = if seaId == current then Theme.textOnGold else Theme.text,
			Text = tostring(seaId),
		})
		tab.Parent = row
		tab.Activated:Connect(function()
			if seaId ~= current then
				Juice.play("click")
				CatalogPanel.show(seaId)
			end
		end)
	end
end

local function itemRow(itemId: string, variant: string, found: boolean, isNew: boolean)
	local rowKey = Catalog.key(itemId, variant)
	local row = make("Frame", {
		Name = `Row_{rowKey}`,
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, ROW_HEIGHT),
		BackgroundColor3 = Theme.panelLight,
		Parent = panel.content,
	}, {
		Build.corner(6),
		make("Frame", {
			Name = "Mark",
			Position = UDim2.fromOffset(6, 5),
			Size = UDim2.fromOffset(20, ROW_HEIGHT - 10),
			BackgroundColor3 = if found then ItemView.color(itemId) else Theme.black,
		}, { Build.corner(4) }),
		text({
			Name = "Name",
			Position = UDim2.fromOffset(34, 3),
			Size = UDim2.new(1, -110, 0, ROW_HEIGHT - 6),
			TextColor3 = if found then Theme.text else Theme.textDim,
			Text = if found then ItemView.title(itemId, variant) else Strings.catalog.unknown,
		}),
	})
	if found then
		ItemView.paintVariant(row:FindFirstChild("Name") :: TextLabel, itemId, variant, Theme.text)
	end
	if isNew then
		text({
			Name = "New",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -8, 0, 3),
			Size = UDim2.fromOffset(64, ROW_HEIGHT - 6),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Theme.gold,
			Text = Strings.catalog.new,
			Parent = row,
		})
	end
end

local function line(name: string, value: string, dim: boolean?)
	text({
		Name = name,
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 28),
		TextColor3 = if dim then Theme.textDim else Theme.text,
		Text = value,
		Parent = panel.content,
	})
end

function CatalogPanel.refresh()
	if not panel.isOpen() then
		return
	end
	for _, child in panel.content:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	order = 0
	local data = State.data
	if data == nil then
		return
	end
	tabs()
	local found, total = Catalog.progress(data, current, items, config)
	line(
		"Section",
		string.format(
			Strings.catalog.section,
			Strings.seaNames[current] or "",
			if total > 0 then math.floor(found / total * 100) else 0,
			found,
			total
		)
	)
	-- What the percent counts (commit I): 16 px, wrapped, as tall as its
	-- lines -- never under 14 px on a phone, never cut.
	text({
		Name = "Counted",
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextScaled = false,
		TextSize = 16,
		TextWrapped = true,
		TextColor3 = Theme.textDim,
		Text = Strings.catalog.counted,
		Parent = panel.content,
	})
	-- «Мастер коллекции» (commit J): the track's percent, down in whole
	-- numbers (as its thresholds), and what it counts.
	local masterFound, masterTotal = Catalog.masterProgress(data, current, items, config)
	for _, spec in
		{
			{
				"Master",
				string.format(
					Strings.catalog.master,
					if masterTotal > 0 then masterFound * 100 // masterTotal else 0,
					masterFound,
					masterTotal
				),
			},
			{ "MasterCounted", Strings.catalog.masterCounted },
		}
	do
		text({
			Name = spec[1],
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -8, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextScaled = false,
			TextSize = 16,
			TextWrapped = true,
			TextColor3 = Theme.textDim,
			Text = spec[2],
			Parent = panel.content,
		})
	end
	line("Book", string.format(Strings.catalog.book, math.floor(Catalog.bookPercent(data, items, config) * 100)), true)
	local kind = nil
	for _, row in Catalog.rows(current, items, config) do
		local def = items[row.itemId]
		if def.kind ~= kind then
			kind = def.kind
			line(`Kind_{kind}`, Strings.catalog.kinds[kind] or kind, true)
		end
		local rowKey = Catalog.key(row.itemId, row.variant)
		itemRow(row.itemId, row.variant, Catalog.has(data, row.itemId, row.variant), shownNew[rowKey] == true)
	end
	-- «Добыча»: the sea's resource's mutations, found ones only.
	line("Loot", Strings.catalog.loot, true)
	local resourceId = config.seas[current].resourceId
	local entry = data.mutationCatalog and data.mutationCatalog[resourceId]
	local any = false
	for _, variant in { "gold", "rainbow" } do
		if entry ~= nil and entry[variant] then
			any = true
			local rowKey = Catalog.key(`mutation:{resourceId}`, variant)
			line(
				`Mutation_{variant}`,
				string.format(Strings.catalog.mutation[variant], Strings.resources[resourceId] or resourceId)
					.. (if shownNew[rowKey] then `  {Strings.catalog.new}` else "")
			)
		end
	end
	if not any then
		line("LootNone", Strings.catalog.lootNone, true)
	end
end

-- Shows a tab: its NEW rows as they are now stay marked while it shows,
-- and the server clears them (one Catalog_Seen).
function CatalogPanel.show(seaId: number)
	current = seaId
	local data = State.data
	shownNew = {}
	shownSea = seaId
	if data ~= nil then
		local fresh = Catalog.newRows(data, seaId, items, config)
		for _, rowKey in fresh do
			shownNew[rowKey] = true
		end
		if #fresh > 0 then
			State.send("Catalog_Seen", seaId)
		end
	end
	CatalogPanel.refresh()
end

function CatalogPanel.open(seaId: number?)
	panel.open()
	CatalogPanel.show(seaId or current)
	Juice.play("whoosh")
end

function CatalogPanel.init()
	panel = Panel.create("Catalog", Strings.catalog.title, Strings.catalog.close, function()
		shownNew = {}
		shownSea = nil
	end)
	Hud.addButton("Catalog", Strings.catalog.title, 4, function()
		if panel.isOpen() then
			panel.close()
		else
			CatalogPanel.open()
		end
	end, Theme.icons.catalog)
	State.onChanged(function(_, keys, full)
		if full or keys.catalog or keys.mutationCatalog then
			-- New marks while the tab shows: they show NEW too, and are seen.
			if panel.isOpen() and shownSea ~= nil and State.data ~= nil then
				local fresh = Catalog.newRows(State.data, shownSea, items, config)
				for _, rowKey in fresh do
					shownNew[rowKey] = true
				end
				if #fresh > 0 then
					State.send("Catalog_Seen", shownSea)
				end
			end
			CatalogPanel.refresh()
		end
	end)
end

return CatalogPanel
