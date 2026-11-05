local Testkit = require("./testkit")
local Voyage = require("../src/shared/logic/Voyage")
local config = require("../src/shared/data/config")

local t = Testkit.new("Voyage")

t:test("gateCost reads the configured value", function()
	Testkit.expectEqual(Voyage.gateCost(2, config), 1e3)
	Testkit.expectEqual(Voyage.gateCost(10, config), 1e11)
end)

t:test("config.seas[n].baseValue matches resourceValueMultiplier (5^(n-1))", function()
	for seaIndex = 1, #config.seas do
		Testkit.expectEqual(config.seas[seaIndex].baseValue, Voyage.resourceValueMultiplier(seaIndex, config))
	end
end)

-- SPEC_SYSTEMS §1: 20s/45s/2min/5min/12min/30min for seas 1-6, capped at
-- 60 minutes for seas 7-10 (uncapped x2.5/sea growth made a single voyage
-- 50-75% of the gate's time budget by sea 9).
t:test("voyageSeconds matches the SPEC_SYSTEMS §1 reference table", function()
	local expectedSeconds = { 20, 45, 120, 300, 720, 1800 }
	for seaIndex, expected in expectedSeconds do
		Testkit.expectClose(config.seas[seaIndex].voyageSeconds, expected, 1e-9, `sea {seaIndex}`)
	end
	for seaIndex = 7, 10 do
		Testkit.expectClose(config.seas[seaIndex].voyageSeconds, 60 * 60, 1e-9, `sea {seaIndex}`)
	end
end)

t:test("sea 1 has no entry gate", function()
	local ok = pcall(Voyage.gateCost, 1, config)
	Testkit.expectEqual(ok, false)
end)

t:test("resourceValueMultiplier is 1 at sea 1 and grows x5 per sea", function()
	Testkit.expectEqual(Voyage.resourceValueMultiplier(1, config), 1)
	Testkit.expectEqual(Voyage.resourceValueMultiplier(2, config), 5)
	Testkit.expectEqual(Voyage.resourceValueMultiplier(3, config), 25)
end)

t:test("time to gate doubles from sea to sea, for any base income", function()
	for _, baseIncome in { 1, 10, 1234.5 } do
		local previous = nil
		for seaIndex = 2, 10 do
			local time = Voyage.timeToGateSeconds(seaIndex, baseIncome, config)
			if previous then
				Testkit.expectClose(time / previous, 2, 1e-9)
			end
			previous = time
		end
	end
end)

t:test("progress is 0 right at departure and 1 once duration has elapsed", function()
	Testkit.expectEqual(Voyage.progress(1000, 1000, 60), 0)
	Testkit.expectEqual(Voyage.progress(1000, 1060, 60), 1)
	Testkit.expectEqual(Voyage.progress(1000, 1200, 60), 1) -- clamps past completion
end)

t:test("isComplete flips exactly at the duration boundary", function()
	Testkit.expectEqual(Voyage.isComplete(1000, 1059, 60), false)
	Testkit.expectEqual(Voyage.isComplete(1000, 1060, 60), true)
end)

t:test("remainingSeconds never goes negative", function()
	Testkit.expectEqual(Voyage.remainingSeconds(1000, 1030, 60), 30)
	Testkit.expectEqual(Voyage.remainingSeconds(1000, 2000, 60), 0)
end)

t:test("resolve yields cargo only once the voyage has arrived", function()
	local pending = Voyage.resolve(1000, 1030, 60, 500)
	Testkit.expectEqual(pending.complete, false)
	Testkit.expectEqual(pending.cargo, 0)

	local arrived = Voyage.resolve(1000, 1060, 60, 500)
	Testkit.expectEqual(arrived.complete, true)
	Testkit.expectEqual(arrived.cargo, 500)
end)

t:test("resolve works even if the player logs in long after arrival", function()
	local lateArrival = Voyage.resolve(1000, 100000, 60, 500)
	Testkit.expectEqual(lateArrival.complete, true)
	Testkit.expectEqual(lateArrival.cargo, 500)
	Testkit.expectEqual(lateArrival.remainingSeconds, 0)
end)

t:test("duration speeds up with engine level like CostCurve.time", function()
	Testkit.expectClose(Voyage.duration(100, 10, 0.1), 50)
	Testkit.expectClose(Voyage.duration(100, 0, 0.1), 100)
end)

return t
