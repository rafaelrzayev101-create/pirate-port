local Testkit = require("./testkit")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")

local t = Testkit.new("ProfileSchema")

local function deepEqual(a: any, b: any): boolean
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

-- A version-1 profile that has been played: every section holds non-default data.
local function playedProfile()
	local data = ProfileSchema.template()
	data.coins = 12345
	data.coinRemainder = 0.75
	data.totalEarned = 99999
	data.seaUnlocked = 2
	data.docks = 2
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "gold" }
	data.ships.ship_1.voyage =
		{ seaId = 2, departedAt = 1_800_000_000, duration = 45, cargo = 63, event = "golden_mutation" }
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	data.upgrades.boat = { cargo = 3, speed = 7 }
	data.inventory.mast_spruce = { normal = 2, gold = 1, rainbow = 0 }
	data.catalog.mast_spruce = { normal = true, gold = true, rainbow = false }
	data.warehouse.fish = { units = 40, goldUnits = 3, rainbowUnits = 0 }
	data.pity.egg_s1_basic = 17
	data.chestPity = 9
	data.shipyard.boardsBought = 2
	data.bosses.old_crab = "defeated"
	data.flags.onboardingStep = 9
	data.flags.ftueBoostEnded = true
	data.stats.playSeconds = 412
	data.stats.seaEnteredAt.s2 = 181
	data.bossDays.monkey_king = 20_800
	data.settings.autoSell.common = true
	return data
end

t:test("template is version VERSION with one boat and the stage 2 fields", function()
	local data = ProfileSchema.template()
	Testkit.expectEqual(data.version, ProfileSchema.VERSION)
	Testkit.expectEqual(data.coins, 0)
	Testkit.expectEqual(data.ships.ship_1.class, "boat")
	Testkit.expectEqual(data.upgrades.boat.cargo, 0)
	Testkit.expectEqual(data.upgrades.boat.speed, 0)
	Testkit.expectEqual(data.shipyard.boardsBought, 0)
	Testkit.expectEqual(data.flags.ftueBoostEnded, false)
	Testkit.expectEqual(data.stats.playSeconds, 0)
	Testkit.expectTrue(next(data.bosses) == nil, "no bosses defeated")
end)

t:test("template returns independent tables", function()
	local a = ProfileSchema.template()
	local b = ProfileSchema.template()
	a.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	a.boosts.luck.mult = 2
	Testkit.expectTrue(b.ships.ship_1.equipped.plank_1 == nil)
	Testkit.expectEqual(b.boosts.luck.mult, 1)
end)

t:test("migrating a played current-version profile loses nothing", function()
	local data = playedProfile()
	local before = ProfileSchema.deepCopy(data)
	local ok, result = ProfileSchema.migrate(data)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectTrue(deepEqual(result, before), "profile changed during migration")
end)

local IDLE = { mult = 1, expiresAt = 0 }
-- v6: the aurora counts departures (owner's answer 6).
local IDLE_AURORA = { mult = 1, departuresLeft = 0 }

t:test(
	"a played version-1 profile gets lastLeftAt = 0, an empty market and idle event boosts, nothing else changed",
	function()
		local data = playedProfile()
		data.version = 1
		data.stats.seaEnteredAt = nil
		data.bossDays = nil
		data.stats.lastLeftAt = nil
		data.market = nil
		data.boosts.caravan = nil
		data.boosts.aurora = nil
		local expected = ProfileSchema.deepCopy(data)
		expected.stats.seaEnteredAt = { s2 = 412 }
		expected.bossDays = {}
		expected.version = ProfileSchema.VERSION
		expected.stats.lastLeftAt = 0
		expected.market = {}
		expected.boosts.caravan = table.clone(IDLE)
		expected.boosts.aurora = table.clone(IDLE_AURORA)
		local ok, result = ProfileSchema.migrate(data)
		Testkit.expectTrue(ok, tostring(result))
		Testkit.expectEqual(ProfileSchema.VERSION, 14)
		Testkit.expectTrue(
			deepEqual(result, expected),
			"v1 -> v12 changed more than lastLeftAt, market, boosts and autoSell"
		)
	end
)

t:test(
	"a played version-2 profile becomes version 12 with an empty market, idle event boosts and auto-sell off",
	function()
		local data = playedProfile()
		data.version = 2
		data.stats.seaEnteredAt = nil
		data.bossDays = nil
		data.market = nil
		data.boosts.caravan = nil
		data.boosts.aurora = nil
		data.settings.autoSell = nil
		local expected = ProfileSchema.deepCopy(data)
		expected.stats.seaEnteredAt = { s2 = 412 }
		expected.bossDays = {}
		expected.settings.autoSell = { common = false, uncommon = false }
		expected.version = ProfileSchema.VERSION
		expected.market = {}
		expected.boosts.caravan = table.clone(IDLE)
		expected.boosts.aurora = table.clone(IDLE_AURORA)
		local ok, result = ProfileSchema.migrate(data)
		Testkit.expectTrue(ok, tostring(result))
		Testkit.expectTrue(deepEqual(result, expected), "v2 -> v12 changed more than market, boosts and autoSell")
	end
)

t:test("a played version-3 profile gets idle caravan and aurora boosts, auto-sell off and nothing else", function()
	local data = playedProfile()
	data.version = 3
	data.stats.seaEnteredAt = nil
	data.bossDays = nil
	data.boosts.coins = { mult = 2, expiresAt = 1_800_000_900 }
	data.rewards.ftue_scripted_chest = "claimed"
	data.boosts.caravan = nil
	data.boosts.aurora = nil
	data.settings.autoSell = nil
	local expected = ProfileSchema.deepCopy(data)
	expected.stats.seaEnteredAt = { s2 = 412 }
	expected.bossDays = {}
	expected.settings.autoSell = { common = false, uncommon = false }
	expected.version = ProfileSchema.VERSION
	expected.boosts.caravan = table.clone(IDLE)
	expected.boosts.aurora = table.clone(IDLE_AURORA)
	-- The migration alone, without the template's reconcile, sets them.
	local migrated = ProfileSchema.deepCopy(data)
	ProfileSchema.MIGRATIONS[3](migrated)
	Testkit.expectTrue(deepEqual(migrated.boosts.caravan, IDLE), "the migration sets caravan")
	Testkit.expectTrue(deepEqual(migrated.boosts.aurora, IDLE), "the migration sets aurora")
	local ok, result = ProfileSchema.migrate(data)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectTrue(deepEqual(result, expected), "v3 -> v11 changed more than the event boosts and autoSell")
	Testkit.expectEqual(result.rewards.first_entry_s2, nil, "no first-entry event for a profile past its gate")
end)

t:test("a played version-4 profile gets auto-sell off and nothing else (the aurora as v6 has it)", function()
	local data = playedProfile()
	data.version = 4
	data.stats.seaEnteredAt = nil
	data.bossDays = nil
	data.settings.musicVolume = 0.2
	data.settings.autoSell = nil
	local expected = ProfileSchema.deepCopy(data)
	expected.stats.seaEnteredAt = { s2 = 412 }
	expected.bossDays = {}
	expected.version = ProfileSchema.VERSION
	expected.settings.autoSell = { common = false, uncommon = false }
	local migrated = ProfileSchema.deepCopy(data)
	ProfileSchema.MIGRATIONS[4](migrated)
	Testkit.expectTrue(
		deepEqual(migrated.settings.autoSell, { common = false, uncommon = false }),
		"the migration sets autoSell"
	)
	local ok, result = ProfileSchema.migrate(data)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectTrue(deepEqual(result, expected), "v4 -> v11 changed more than autoSell")
	Testkit.expectEqual(result.settings.musicVolume, 0.2)
end)

t:test("a played version-5 profile: the aurora counts departures, idle; nothing else changes", function()
	local data = playedProfile()
	data.version = 5
	data.stats.seaEnteredAt = nil
	data.bossDays = nil
	data.boosts.aurora = { mult = 2, expiresAt = 1_800_000_900 }
	data.boosts.coins = { mult = 2, expiresAt = 1_800_000_900 }
	local expected = ProfileSchema.deepCopy(data)
	expected.stats.seaEnteredAt = { s2 = 412 }
	expected.bossDays = {}
	expected.version = ProfileSchema.VERSION
	expected.boosts.aurora = table.clone(IDLE_AURORA)
	local migrated = ProfileSchema.deepCopy(data)
	ProfileSchema.MIGRATIONS[5](migrated)
	Testkit.expectTrue(deepEqual(migrated.boosts.aurora, IDLE_AURORA), "the migration sets the aurora")
	local ok, result = ProfileSchema.migrate(data)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectTrue(deepEqual(result, expected), "v5 -> v11 changed more than the aurora")
	Testkit.expectEqual(result.boosts.aurora.expiresAt, nil, "no minutes left on the aurora")
end)

t:test("a played version-6 profile: each open sea entered now, no win days; nothing else changes", function()
	local data = playedProfile()
	data.version = 6
	data.seaUnlocked = 4
	data.stats.seaEnteredAt = nil
	data.bossDays = nil
	local expected = ProfileSchema.deepCopy(data)
	expected.version = ProfileSchema.VERSION
	expected.stats.seaEnteredAt = { s2 = 412, s3 = 412, s4 = 412 }
	expected.bossDays = {}
	local ok, result = ProfileSchema.migrate(data)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectTrue(deepEqual(result, expected), "v6 -> v11 changed more than seaEnteredAt and bossDays")
end)

t:test("a played version-7 profile: no pets worn yet; nothing else changes (commit 5.3)", function()
	local data = playedProfile()
	data.version = 7
	data.pets = nil
	local expected = ProfileSchema.deepCopy(data)
	expected.version = ProfileSchema.VERSION
	expected.pets = { equipped = {} }
	local ok, result = ProfileSchema.migrate(data)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectTrue(deepEqual(result, expected), "v7 -> v11 changed more than the pets")
	-- The migration alone sets them, without the template's reconcile.
	local bare = playedProfile()
	bare.pets = nil
	ProfileSchema.MIGRATIONS[7](bare)
	Testkit.expectTrue(deepEqual(bare.pets, { equipped = {} }), "v7 -> v8 by the migration itself")
end)

t:test("a played version-8 profile: an empty tavern; nothing else changes (commit 5.4)", function()
	local data = playedProfile()
	data.version = 8
	data.tavern = nil
	local expected = ProfileSchema.deepCopy(data)
	expected.version = ProfileSchema.VERSION
	expected.tavern = { window = 0, offers = {} }
	local ok, result = ProfileSchema.migrate(data)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectTrue(deepEqual(result, expected), "v8 -> v11 changed more than the tavern")
	local bare = playedProfile()
	bare.tavern = nil
	ProfileSchema.MIGRATIONS[8](bare)
	Testkit.expectTrue(deepEqual(bare.tavern, { window = 0, offers = {} }), "v8 -> v9 by the migration itself")
end)

t:test("a played version-9 profile: no NEW rows, no mutations seen; nothing else changes (commit G)", function()
	local data = playedProfile()
	data.version = 9
	data.catalogNew = nil
	data.mutationCatalog = nil
	local expected = ProfileSchema.deepCopy(data)
	expected.version = ProfileSchema.VERSION
	expected.catalogNew = {}
	expected.mutationCatalog = {}
	local ok, result = ProfileSchema.migrate(data)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectTrue(deepEqual(result, expected), "v9 -> v11 changed more than the book's fields")
	local bare = playedProfile()
	bare.catalogNew = nil
	bare.mutationCatalog = nil
	ProfileSchema.MIGRATIONS[9](bare)
	Testkit.expectTrue(
		deepEqual(bare.catalogNew, {}) and deepEqual(bare.mutationCatalog, {}),
		"by the migration itself"
	)
end)

t:test("a played version-10 profile: no cosmetics yet; nothing else changes (commit H)", function()
	local data = playedProfile()
	data.version = 10
	data.cosmetics = nil
	local expected = ProfileSchema.deepCopy(data)
	expected.version = ProfileSchema.VERSION
	-- Through v13 (commit J): the master's lists and the secret titles too.
	expected.cosmetics = {
		flags = {},
		figureheads = {},
		titles = {},
		masterFlags = {},
		masterTitles = {},
		masterFigureheads = {},
		secretTitles = {},
	}
	local ok, result = ProfileSchema.migrate(data)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectTrue(deepEqual(result, expected), "v10 -> v13 changed more than the cosmetics")
	local bare = playedProfile()
	bare.cosmetics = nil
	ProfileSchema.MIGRATIONS[10](bare)
	Testkit.expectTrue(
		deepEqual(bare.cosmetics, { flags = {}, figureheads = {}, titles = {} }),
		"by the migration itself"
	)
end)

t:test(
	"a played version-12 profile: the master's cosmetics, the secret records, the chat's setting (commit J)",
	function()
		local data = playedProfile()
		data.version = 12
		data.cosmetics = { flags = { ["1"] = true }, figureheads = {}, titles = { ["1"] = true } }
		data.catalogSecrets = nil
		data.settings.noChatAnnouncements = nil
		data.rewards.catalog_s1_50 = "claimed"
		local expected = ProfileSchema.deepCopy(data)
		expected.version = ProfileSchema.VERSION
		expected.cosmetics.masterFlags = {}
		expected.cosmetics.masterTitles = {}
		expected.cosmetics.masterFigureheads = {}
		expected.cosmetics.secretTitles = {}
		expected.catalogSecrets = {}
		expected.settings.noChatAnnouncements = false
		local ok, result = ProfileSchema.migrate(data)
		Testkit.expectTrue(ok, tostring(result))
		Testkit.expectTrue(deepEqual(result, expected), "v12 -> v13 changed more than its new fields")
		local bare = { cosmetics = { flags = {} }, settings = { noChatAnnouncements = true } }
		ProfileSchema.MIGRATIONS[12](bare)
		Testkit.expectTrue(deepEqual(bare.catalogSecrets, {}), "by the migration itself: the records")
		Testkit.expectEqual(bare.settings.noChatAnnouncements, true, "a setting the player chose stays")
		Testkit.expectTrue(deepEqual(bare.cosmetics.secretTitles, {}), "by the migration itself: the lists")
	end
)

t:test("v13 -> v14: the storms' record (S2), nothing else changes", function()
	local data = playedProfile()
	data.version = 13
	data.storms = nil
	local expected = ProfileSchema.deepCopy(data)
	expected.version = ProfileSchema.VERSION
	expected.storms = { lastEggStormAt = 0 }
	local ok, result = ProfileSchema.migrate(data)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectTrue(deepEqual(result, expected), "v13 -> v14 changed more than storms")
	local bare = {}
	ProfileSchema.MIGRATIONS[13](bare)
	Testkit.expectTrue(deepEqual(bare.storms, { lastEggStormAt = 0 }), "by the migration itself")
	local kept = { storms = { lastEggStormAt = 1_800_000_000 } }
	ProfileSchema.MIGRATIONS[13](kept)
	Testkit.expectEqual(kept.storms.lastEggStormAt, 1_800_000_000, "an existing record stays")
end)

t:test("missing fields are filled from the template without overwriting existing ones", function()
	local data = playedProfile()
	data.stats.playSeconds = nil
	data.shipyard = nil
	data.flags.ftueBoostEnded = nil
	local ok = ProfileSchema.migrate(data)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(data.stats.playSeconds, 0)
	Testkit.expectEqual(data.shipyard.boardsBought, 0)
	Testkit.expectEqual(data.flags.ftueBoostEnded, false)
	Testkit.expectEqual(data.coins, 12345)
	Testkit.expectEqual(data.flags.onboardingStep, 9)
	Testkit.expectEqual(data.stats.voyages, 0)
end)

t:test("migrate is idempotent", function()
	local data = playedProfile()
	ProfileSchema.migrate(data)
	local once = ProfileSchema.deepCopy(data)
	ProfileSchema.migrate(data)
	Testkit.expectTrue(deepEqual(data, once))
end)

t:test("a profile from a newer game version is refused and left untouched", function()
	local data = playedProfile()
	data.version = ProfileSchema.VERSION + 1
	local before = ProfileSchema.deepCopy(data)
	local ok = ProfileSchema.migrate(data)
	Testkit.expectEqual(ok, false)
	Testkit.expectTrue(deepEqual(data, before))
end)

t:test("a profile without a valid version is refused", function()
	local missing = playedProfile()
	missing.version = nil
	Testkit.expectEqual(ProfileSchema.migrate(missing), false, "version nil")
	for _, version in { 0, -1, 1.5, "1", 0 / 0, false } :: { any } do
		local data = playedProfile()
		data.version = version
		local ok = ProfileSchema.migrate(data)
		Testkit.expectEqual(ok, false, `version {version}`)
	end
end)

t:test("a version-N profile goes through the whole chain to the target without losses", function()
	local migrations = {
		[1] = function(data)
			data.renamedField = data.oldField
			data.oldField = nil
		end,
		[2] = function(data)
			data.coins *= 2
		end,
	}
	local data = playedProfile()
	data.version = 1
	data.oldField = "kept"
	local ok, result = ProfileSchema.migrate(data, migrations, 3)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.version, 3)
	Testkit.expectEqual(result.renamedField, "kept")
	Testkit.expectEqual(result.oldField, nil)
	Testkit.expectEqual(result.coins, 24690)
	Testkit.expectEqual(result.inventory.mast_spruce.gold, 1)
	Testkit.expectEqual(result.ships.ship_1.voyage.departedAt, 1_800_000_000)
end)

t:test("a missing step in the chain is refused", function()
	local data = playedProfile()
	data.version = 1
	local ok = ProfileSchema.migrate(data, {}, 2)
	Testkit.expectEqual(ok, false)
end)

t:test("an older profile gets shipyard.enginesBought = 0 by reconcile, no new version (commit 5.6b)", function()
	local old = ProfileSchema.template()
	old.shipyard = { boardsBought = 2 }
	local ok, data = ProfileSchema.migrate(old)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(data.shipyard.enginesBought, 0)
	Testkit.expectEqual(data.shipyard.boardsBought, 2)
	Testkit.expectEqual(data.version, ProfileSchema.VERSION)
end)

return t
