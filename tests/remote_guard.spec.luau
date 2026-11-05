local Testkit = require("./testkit")
local RemoteGuard = require("../src/shared/logic/RemoteGuard")
local config = require("../src/shared/data/config")

local t = Testkit.new("RemoteGuard")

local params = config.remotes
local G = RemoteGuard

local GARBAGE: { any } = { 0, -1, 1.5, 0 / 0, math.huge, -math.huge, "1", true, {}, nil :: any }

local function call(schema, ...)
	return G.validate(schema, table.pack(...))
end

t:test("id accepts snake_case strings and rejects everything else", function()
	Testkit.expectTrue(G.id("ship_1"))
	Testkit.expectTrue(G.id("plank_pine"))
	for _, bad in { "", "ship 1", "ship-1", "../x", string.rep("a", 65), 1, true, {} } :: { any } do
		Testkit.expectTrue(not G.id(bad), `accepted {tostring(bad)}`)
	end
end)

t:test("positiveInteger rejects 0, negatives, fractions, NaN, infinities and non-numbers", function()
	Testkit.expectTrue(G.positiveInteger(1))
	Testkit.expectTrue(G.positiveInteger(200))
	for _, bad in GARBAGE do
		Testkit.expectTrue(not G.positiveInteger(bad), `accepted {tostring(bad)}`)
	end
end)

t:test("validate requires exactly one valid value per schema slot", function()
	local schema = { G.id, G.oneOf(G.positiveInteger, G.literal("all")) }
	Testkit.expectTrue(call(schema, "fish", 5))
	Testkit.expectTrue(call(schema, "fish", "all"))
	Testkit.expectTrue(not call(schema, "fish"), "missing argument")
	Testkit.expectTrue(not call(schema, "fish", 5, "extra"), "extra argument")
	Testkit.expectTrue(not call(schema, "fish", nil), "nil argument")
	for _, bad in GARBAGE do
		Testkit.expectTrue(not call(schema, "fish", bad), `amount {tostring(bad)}`)
	end
	Testkit.expectTrue(not call(schema, "fish", "ALL"))
end)

t:test("enum and variant accept only the listed strings", function()
	local track = G.enum({ "cargo", "speed" })
	Testkit.expectTrue(track("cargo") and track("speed"))
	Testkit.expectTrue(not track("Cargo") and not track(1) and not track(nil))
	Testkit.expectTrue(G.variant("normal") and G.variant("gold") and G.variant("rainbow"))
	Testkit.expectTrue(not G.variant("golden"))
end)

t:test("the bucket allows a burst of `bucketCapacity` calls, then throttles", function()
	local state = G.newState()
	for i = 1, params.bucketCapacity do
		Testkit.expectTrue(G.takeToken(state, "Voyage_Send", 100, params), `call {i}`)
	end
	Testkit.expectTrue(not G.takeToken(state, "Voyage_Send", 100, params))
end)

t:test("the bucket refills at refillPerSecond and per Remote", function()
	local state = G.newState()
	for _ = 1, params.bucketCapacity do
		G.takeToken(state, "Voyage_Send", 100, params)
	end
	Testkit.expectTrue(G.takeToken(state, "Voyage_Claim", 100, params), "other Remote has its own bucket")
	Testkit.expectTrue(not G.takeToken(state, "Voyage_Send", 100.1, params))
	Testkit.expectTrue(G.takeToken(state, "Voyage_Send", 100 + 1 / params.refillPerSecond, params))
	-- A long pause refills to capacity, never above it.
	local granted = 0
	for _ = 1, params.bucketCapacity * 3 do
		if G.takeToken(state, "Voyage_Send", 1000, params) then
			granted += 1
		end
	end
	Testkit.expectEqual(granted, params.bucketCapacity)
end)

t:test("throttled calls never strike, so legit spam never blocks", function()
	local state = G.newState()
	local schema = { G.id }
	local blocked = false
	for i = 1, 500 do
		local verdict = G.check(state, "Voyage_Send", 100 + i * 0.01, schema, table.pack("ship_1"), params)
		blocked = blocked or verdict == "blocked"
	end
	Testkit.expectTrue(not blocked)
	Testkit.expectEqual(#(state.strikes.Voyage_Send or {}), 0)
end)

t:test("strikesToBlock invalid calls within the window block the Remote for blockSeconds", function()
	local state = G.newState()
	local schema = { G.id }
	local now = 100
	for _ = 1, params.strikesToBlock do
		now += 0.3 -- slower than the bucket refills, so every call is checked
		Testkit.expectEqual(G.check(state, "Voyage_Send", now, schema, table.pack(0 / 0), params), "invalid")
	end
	Testkit.expectEqual(G.check(state, "Voyage_Send", now + 1, schema, table.pack("ship_1"), params), "blocked")
	Testkit.expectEqual(
		G.check(state, "Voyage_Claim", now + 1, schema, table.pack("ship_1"), params),
		"ok",
		"other Remotes stay open"
	)
	Testkit.expectEqual(
		G.check(state, "Voyage_Send", now + params.blockSeconds + 1, schema, table.pack("ship_1"), params),
		"ok",
		"block expires"
	)
end)

t:test("strikes spread wider than the window never block", function()
	local state = G.newState()
	local gap = params.strikeWindowSeconds / (params.strikesToBlock - 1) + 0.01
	local blocked = false
	for i = 1, params.strikesToBlock * 3 do
		blocked = G.strike(state, "Ship_Equip", i * gap, params) or blocked
	end
	Testkit.expectTrue(not blocked)
end)

return t
