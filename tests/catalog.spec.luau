-- The item book (stage 3 plan, part 4, commit G): rows by sections, the
-- start marks, "NEW" set by a mark and cleared by Catalog_Seen, mutations
-- marked at a claim, the percents in numbers.
local Testkit = require("./testkit")
local Catalog = require("../src/shared/logic/Catalog")
local Items = require("../src/shared/logic/Items")
local Onboarding = require("../src/shared/logic/Onboarding")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Ships = require("../src/shared/logic/Ships")
local Shipyard = require("../src/shared/logic/Shipyard")
local Tavern = require("../src/shared/logic/Tavern")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")

local t = Testkit.new("Catalog")

local T0 = 1_800_000_000

t:test(
	"the counted rows (commit I): 21 / 30 / 35 / 40 / 45 / 45 / 50 -- a normal row of each item common .. legendary",
	function()
		local expected = { 21, 30, 35, 40, 45, 45, 50 }
		local all = 0
		for seaId = 1, config.launchLastSea do
			local counted = 0
			for _, def in items do
				if
					def.seaId == seaId
					and not def.future
					and table.find(config.catalog.countedRarities, def.rarity) ~= nil
				then
					counted += 1
				end
			end
			local _, total = Catalog.progress(ProfileSchema.template(), seaId, items, config)
			Testkit.expectEqual(total, counted, `sea {seaId} by the formula`)
			Testkit.expectEqual(total, expected[seaId], `sea {seaId}`)
			all += total
		end
		Testkit.expectEqual(all, 266)
		-- Outside the percent: a mythic item, gold and rainbow rows.
		Testkit.expectEqual(Catalog.counted(items.mast_spruce_myth, "normal", config), false)
		Testkit.expectEqual(Catalog.counted(items.plank_pine, "gold", config), false)
		Testkit.expectEqual(Catalog.counted(items.mast_spruce, "rainbow", config), false)
		Testkit.expectEqual(Catalog.counted(items.mast_spruce, "normal", config), true)
	end
)

t:test("the book's rows: secrets shown (not counted), no radiant pine, no future items, kinds in order", function()
	local rows = Catalog.rows(1, items, config)
	local seen, kinds = {}, {}
	for _, row in rows do
		seen[Catalog.key(row.itemId, row.variant)] = true
		local kind = items[row.itemId].kind
		if kinds[#kinds] ~= kind then
			table.insert(kinds, kind)
		end
	end
	Testkit.expectTrue(seen["crew_ghost_cabin_boy.normal"], "a secret is a row")
	Testkit.expectEqual(Catalog.counted(items.crew_ghost_cabin_boy, "normal", config), false)
	Testkit.expectTrue(seen["plank_pine.gold"])
	Testkit.expectEqual(seen["plank_pine.rainbow"], nil, "no radiant pine")
	Testkit.expectEqual(#rows, 74 + 3, "every item's three rows (the radiant pine none), the secret's three")
	Testkit.expectEqual(table.concat(kinds, ","), "plank,mast,sail,cannon,crew")
	for _, row in Catalog.rows(7, items, config) do
		Testkit.expectEqual(items[row.itemId].future, nil)
	end
	-- Inside a kind by rarity: the first sail is a common one.
	local firstSail = nil
	for _, row in rows do
		if items[row.itemId].kind == "sail" and firstSail == nil then
			firstSail = row.itemId
		end
	end
	Testkit.expectEqual(items[firstSail :: string].rarity, "common")
end)

t:test("the start marks: the boat's gear in the book, no copies, no NEW; a later find of one is not new", function()
	local data = ProfileSchema.template()
	Testkit.expectTrue(Catalog.startMarks(data, config))
	for _, itemId in config.catalog.startMarks do
		Testkit.expectTrue(Catalog.has(data, itemId, "normal"), itemId)
		Testkit.expectEqual(Items.count(data, itemId, "normal"), 0, itemId)
	end
	Testkit.expectEqual(next(data.catalogNew), nil, "no NEW")
	Testkit.expectEqual(Catalog.startMarks(data, config), false, "once")
	Testkit.expectEqual(Items.add(data, "mast_spruce", "normal"), false, "found later: not new")
	Testkit.expectEqual(data.catalogNew["mast_spruce.normal"], nil)
	-- An old profile (migrated from v9) gets them on its load the same way.
	local old = ProfileSchema.template()
	old.version = 9
	old.catalogNew = nil
	old.mutationCatalog = nil
	local ok, loaded = ProfileSchema.migrate(old)
	Testkit.expectTrue(ok)
	Catalog.startMarks(loaded, config)
	Testkit.expectTrue(Catalog.has(loaded, "crew_sailor", "normal"))
	Testkit.expectEqual(next(loaded.inventory), nil, "no items")
end)

t:test(
	"6 of 21 at 15:00 is sea 1's section: 4 marks + the pine + the free egg's find; gold rows don't count",
	function()
		local data = ProfileSchema.template()
		Catalog.startMarks(data, config)
		Testkit.expectClose(Catalog.bookPercent(data, items, config), 4 / 266, 1e-12)
		Items.add(data, "plank_pine", "normal")
		Items.add(data, "plank_pine", "gold")
		Items.add(data, "cannon_bronze_carved", "normal")
		local found, total = Catalog.progress(data, 1, items, config)
		Testkit.expectEqual(found, 6)
		Testkit.expectEqual(total, 21)
		Testkit.expectClose(Catalog.percent(data, 1, items, config), 6 / 21, 1e-12)
		Testkit.expectClose(Catalog.bookPercent(data, items, config), 6 / 266, 1e-12)
		-- A secret, a mythic or a gold copy adds a row to the book but not to
		-- the percent.
		Items.add(data, "crew_ghost_cabin_boy", "normal")
		Items.add(data, "mast_spruce_myth", "normal")
		Items.add(data, "cannon_bronze_carved", "gold")
		Testkit.expectEqual((Catalog.progress(data, 1, items, config)), 6)
	end
)

t:test("NEW: set by a find, cleared by Catalog_Seen of its section only; again nothing to clear, no strike", function()
	local data = ProfileSchema.template()
	Items.add(data, "plank_pine", "normal")
	Items.add(data, "plank_s2_common", "normal")
	Testkit.expectEqual(table.concat(Catalog.newRows(data, 1, items, config), ","), "plank_pine.normal")
	local ok, result = Catalog.seen(data, 1, items, config)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.cleared, 1)
	Testkit.expectEqual(#Catalog.newRows(data, 1, items, config), 0)
	Testkit.expectEqual(#Catalog.newRows(data, 2, items, config), 1, "sea 2's stays")
	local again, why, strike = Catalog.seen(data, 1, items, config)
	Testkit.expectEqual(again, false)
	Testkit.expectEqual(why, "nothing_new")
	Testkit.expectEqual(strike, nil)
	for _, bad in { 0, 8, 1.5, -1 } do
		local no, reason, invalid = Catalog.seen(data, bad, items, config)
		Testkit.expectEqual(no, false)
		Testkit.expectEqual(reason, "no_section", tostring(bad))
		Testkit.expectEqual(invalid, true)
	end
	-- The radiant pine is marked (a merge makes it) but not a book row.
	Items.add(data, "plank_pine", "rainbow", 0)
	Testkit.expectTrue(Catalog.has(data, "plank_pine", "rainbow"))
	Testkit.expectEqual(#Catalog.newRows(data, 1, items, config), 0, "no NEW shown for it")
	Testkit.expectTrue(Catalog.seen(data, 1, items, config), "its key is cleared with the section")
	Testkit.expectEqual(data.catalogNew["plank_pine.rainbow"], nil)
end)

t:test("the tavern marks its captain; a claim marks the mutation it brings, NEW in its sea's section", function()
	local data = ProfileSchema.template()
	data.seaUnlocked = 4
	data.coins = 1e7
	Tavern.refresh(data, T0, {
		NextNumber = function()
			return 0.1
		end,
	}, config)
	local ok, result = Tavern.buy(data, data.tavern.window, 1, T0, config, items)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectTrue(Catalog.has(data, result.itemId, "normal"))
	Testkit.expectTrue(data.catalogNew[`{result.itemId}.normal`])
	-- A golden mutation of fish on boat 1's voyage.
	local fishing = ProfileSchema.template()
	fishing.stats.playSeconds = config.ftue.quietEvents.untilSeconds
	fishing.stats.voyages = 1
	local ship = fishing.ships.ship_1
	ship.voyage = { seaId = 1, departedAt = T0, duration = 20, cargo = 10, event = "golden_mutation" }
	local claimed, claim = Ships.claim(fishing, "ship_1", T0 + 30, config)
	Testkit.expectTrue(claimed, tostring(claim))
	Testkit.expectEqual(claim.mutationNew, true)
	Testkit.expectTrue(fishing.mutationCatalog.fish.gold)
	Testkit.expectEqual(fishing.mutationCatalog.fish.rainbow, false)
	Testkit.expectEqual(table.concat(Catalog.newRows(fishing, 1, items, config), ","), "mutation:fish.gold")
	Testkit.expectTrue(Catalog.seen(fishing, 1, items, config))
	Testkit.expectEqual(#Catalog.newRows(fishing, 1, items, config), 0)
	-- The same mutation again: not new.
	ship.voyage = { seaId = 1, departedAt = T0, duration = 20, cargo = 10, event = "golden_mutation" }
	local _, second = Ships.claim(fishing, "ship_1", T0 + 30, config)
	Testkit.expectEqual(second.mutationNew, false)
end)

t:test("funnel step 12 reached_min_15: at 15:00 of play exactly once, apart from steps 1-10", function()
	local data = ProfileSchema.template()
	data.stats.playSeconds = 899
	Testkit.expectEqual(Onboarding.markMin15(data, config), false, "14:59")
	data.stats.playSeconds = 900
	Testkit.expectTrue(Onboarding.markMin15(data, config), "15:00")
	Testkit.expectEqual(Onboarding.markMin15(data, config), false, "once")
	data.stats.playSeconds = 5000
	Testkit.expectEqual(Onboarding.min15Due(data, config), false)
	Testkit.expectEqual(data.flags.onboardingStep, 0, "steps 1-10 untouched")
	Testkit.expectEqual(Onboarding.MIN15.step, 12)
	Testkit.expectEqual(Onboarding.MIN15.name, "reached_min_15")
end)

local function markedRows(data): number
	local count = 0
	for _, entry in data.catalog do
		for _, variant in Catalog.VARIANTS do
			count += if entry[variant] then 1 else 0
		end
	end
	return count
end

t:test(
	"start marks through a load: template and v9 profiles alike -- 4 rows, an empty hold, no NEW; twice the same",
	function()
		local fresh = ProfileSchema.template()
		local ok, loaded = ProfileSchema.migrate(fresh)
		Testkit.expectTrue(ok)
		local old = ProfileSchema.template()
		old.version = 9
		old.catalogNew = nil
		old.mutationCatalog = nil
		local okOld, loadedOld = ProfileSchema.migrate(old)
		Testkit.expectTrue(okOld)
		for _, data in { loaded, loadedOld } do
			Catalog.startMarks(data, config)
			Testkit.expectEqual(markedRows(data), 4)
			Testkit.expectEqual(next(data.inventory), nil)
			Testkit.expectEqual(next(data.catalogNew), nil)
			local copy = ProfileSchema.deepCopy(data)
			Testkit.expectEqual(Catalog.startMarks(data, config), false)
			Testkit.expectEqual(markedRows(data), markedRows(copy))
			Testkit.expectEqual(Items.add(data, "mast_spruce", "normal"), false)
			Testkit.expectEqual(next(data.catalogNew), nil, "a later spruce mast: no NEW")
		end
	end
)

t:test("step 12 across a rejoin: left at 14:59, back -- once at 15:00; logged, then a rejoin -- no second", function()
	local data = ProfileSchema.template()
	data.stats.playSeconds = 899
	Testkit.expectEqual(Onboarding.markMin15(data, config), false)
	local ok, back = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
	Testkit.expectTrue(ok)
	back.stats.playSeconds = 900
	Testkit.expectTrue(Onboarding.markMin15(back, config), "15:00 after the rejoin")
	local again, loaded = ProfileSchema.migrate(ProfileSchema.deepCopy(back))
	Testkit.expectTrue(again)
	Testkit.expectEqual(Onboarding.markMin15(loaded, config), false, "logged before the rejoin")
	-- An old profile past 15:00: reconcile gives the flag false, one log.
	local old = ProfileSchema.template()
	old.version = 9
	old.flags.reachedMin15 = nil
	old.stats.playSeconds = 5000
	local okOld, loadedOld = ProfileSchema.migrate(old)
	Testkit.expectTrue(okOld)
	Testkit.expectEqual(loadedOld.flags.reachedMin15, false)
	Testkit.expectTrue(Onboarding.markMin15(loadedOld, config))
	Testkit.expectEqual(Onboarding.markMin15(loadedOld, config), false)
end)

t:test("a purchase at the shipyard marks its row with NEW: the pine board, the engine of sea 7", function()
	local data = ProfileSchema.template()
	Catalog.startMarks(data, config)
	data.coins = 1000
	data.stats.voyages = 1
	data.stats.sales = 1
	local ok, why = Shipyard.buyGoods(data, "plank_pine", config, items)
	Testkit.expectTrue(ok, tostring(why))
	Testkit.expectEqual(data.catalogNew["plank_pine.normal"], true)
	Testkit.expectEqual(table.concat(Catalog.newRows(data, 1, items, config), ","), "plank_pine.normal")
	local seven = ProfileSchema.template()
	seven.seaUnlocked = 7
	seven.coins = 1e12
	seven.ships.ship_1.class = "ship_of_the_line"
	local bought, reason = Shipyard.buyGoods(seven, "engine_s7_common", config, items)
	Testkit.expectTrue(bought, tostring(reason))
	Testkit.expectTrue(table.find(Catalog.newRows(seven, 7, items, config), "engine_s7_common.normal") ~= nil)
end)

return t
