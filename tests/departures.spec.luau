local Testkit = require("./testkit")
local Departures = require("../src/shared/logic/Departures")
local Ships = require("../src/shared/logic/Ships")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")

local t = Testkit.new("Departures")

local T0 = 1_800_000_000
local QUIET = config.ftue.quietEvents.untilSeconds
-- Would roll a rainbow mutation (the last 0.4% of the event table).
local luckyRng = {
	NextNumber = function(_self)
		return 0.999
	end,
}

-- A player past the first voyage, with boat 1 at its dock (Idle).
local function afterFirstVoyage(playSeconds: number)
	local data = ProfileSchema.template()
	data.stats.voyages = 1
	data.stats.playSeconds = playSeconds
	return data
end

t:test("on leave an Idle boat goes out, departing now", function()
	local data = afterFirstVoyage(QUIET + 60)
	local sent = Departures.beforeRelease(data, T0, luckyRng, config, items)
	Testkit.expectEqual(#sent, 1)
	Testkit.expectEqual(sent[1], "ship_1")
	Testkit.expectEqual(data.ships.ship_1.voyage.departedAt, T0)
	Testkit.expectEqual(Ships.state(data.ships.ship_1, T0), "AtSea")
	Testkit.expectEqual(data.stats.lastLeftAt, T0)
end)

t:test("boats at sea or with unclaimed cargo stay as they are", function()
	local data = afterFirstVoyage(QUIET + 60)
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	data.docks = 2
	Ships.send(data, "ship_1", T0 - 10, luckyRng, config, items, "nothing") -- at sea
	Ships.send(data, "ship_2", T0 - 600, luckyRng, config, items, "nothing") -- back, not claimed
	local atSea = ProfileSchema.deepCopy(data.ships.ship_1.voyage)
	local ready = ProfileSchema.deepCopy(data.ships.ship_2.voyage)
	Testkit.expectEqual(Ships.state(data.ships.ship_2, T0), "Ready")
	local sent = Departures.beforeRelease(data, T0, luckyRng, config, items)
	Testkit.expectEqual(#sent, 0)
	Testkit.expectEqual(data.ships.ship_1.voyage.departedAt, atSea.departedAt)
	Testkit.expectEqual(data.ships.ship_2.voyage.departedAt, ready.departedAt)
end)

t:test("nothing goes out before the player's first own voyage", function()
	local data = ProfileSchema.template()
	local sent = Departures.beforeRelease(data, T0, luckyRng, config, items)
	Testkit.expectEqual(#sent, 0)
	Testkit.expectEqual(data.ships.ship_1.voyage, nil)
	Testkit.expectEqual(data.stats.voyages, 0, "the first voyage stays the player's (funnel step 2)")
	Testkit.expectEqual(data.stats.lastLeftAt, T0, "the leave time is still recorded")
end)

t:test("in the quiet first minutes the send on leave rolls nothing and leaves chest pity alone", function()
	local data = afterFirstVoyage(QUIET - 1)
	data.chestPity = 7
	Departures.beforeRelease(data, T0, luckyRng, config, items)
	Testkit.expectEqual(data.ships.ship_1.voyage.event, "nothing")
	Testkit.expectEqual(data.chestPity, 7)
end)

t:test("a test event set in Studio wins over the quiet minutes", function()
	local data = afterFirstVoyage(0)
	Departures.sendWithRules(data, "ship_1", T0, luckyRng, config, items, "silver_chest")
	Testkit.expectEqual(data.ships.ship_1.voyage.event, "silver_chest")
end)

t:test("a second beforeRelease with the same time changes nothing", function()
	local data = afterFirstVoyage(QUIET + 60)
	Departures.beforeRelease(data, T0, luckyRng, config, items)
	local once = ProfileSchema.deepCopy(data)
	local sent = Departures.beforeRelease(data, T0, luckyRng, config, items)
	Testkit.expectEqual(#sent, 0)
	Testkit.expectEqual(data.ships.ship_1.voyage.departedAt, once.ships.ship_1.voyage.departedAt)
	Testkit.expectEqual(data.stats.voyages, once.stats.voyages)
	Testkit.expectEqual(data.stats.lastLeftAt, once.stats.lastLeftAt)
end)

t:test("back after the voyage's length, the cargo of the send on leave can be claimed", function()
	local data = afterFirstVoyage(QUIET + 60)
	Departures.beforeRelease(data, T0, luckyRng, config, items)
	local _, joined = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
	local back = Ships.readyAt(joined.ships.ship_1.voyage) + 3600
	local ok, result = Ships.claim(joined, "ship_1", back, config)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectTrue(result.moved > 0)
end)

t:test("two boats at their docks both go out, in dock order", function()
	local data = afterFirstVoyage(QUIET + 60)
	data.docks = 2
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	local sent = Departures.beforeRelease(data, T0, luckyRng, config, items)
	Testkit.expectEqual(#sent, 2)
	Testkit.expectEqual(sent[1], "ship_1")
	Testkit.expectEqual(sent[2], "ship_2")
	Testkit.expectEqual(data.stats.voyages, 3, "one voyage each")
end)

return t
