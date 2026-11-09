local Testkit = require("./testkit")
local Boss = require("../src/shared/logic/Boss")
local Rewards = require("../src/shared/logic/Rewards")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")
local eggs = require("../src/shared/data/eggs")

local t = Testkit.new("Boss")

local CRAB = config.bosses.old_crab

local function atFiveMinutes()
	local data = ProfileSchema.template()
	data.seaUnlocked = 2
	data.docks = 2
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	data.stats.playSeconds = CRAB.availableAtSeconds
	return data
end

local function withRareFind(data)
	-- The free egg's rare find, equipped (the scripted path by 5:00).
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_bronze_carved", variant = "normal" }
	return data
end

t:test("the crab opens at 5:00 of play, only after the second dock", function()
	local data = atFiveMinutes()
	Testkit.expectTrue(Boss.shouldOpen(data, CRAB, config))
	data.stats.playSeconds = CRAB.availableAtSeconds - 1
	Testkit.expectTrue(not Boss.shouldOpen(data, CRAB, config))
	local noDock = atFiveMinutes()
	noDock.docks = 1
	Testkit.expectTrue(not Boss.shouldOpen(noDock, CRAB, config))
end)

t:test("the free egg's rare find of sea 1 beats the crab: 5, a cannon 10 (owner's answer 4)", function()
	for _, id in { "mast_spruce_carved", "sail_burlap_carved", "crew_sailor_carved" } do
		Testkit.expectEqual(items[id].power, 5, id)
	end
	Testkit.expectEqual(items.cannon_bronze_carved.power, 10)
	-- The weakest rare find (a mast, 5) alone wins the fight.
	local data = atFiveMinutes()
	data.ships.ship_1.equipped.mast_1 = { id = "mast_spruce_carved", variant = "normal" }
	data.bosses.old_crab = "available"
	local ok, result = Boss.fight(data, "old_crab", config, items, 1_800_000_000)
	Testkit.expectTrue(ok, tostring(result))
end)

t:test("the requirement is below any rare find, the minimum fleet power by 5:00", function()
	for id, def in items do
		if def.rarity == "rare" and def.power > 0 then
			Testkit.expectTrue(def.power >= CRAB.requiredPower, id)
		end
	end
end)

t:test("fighting a locked boss is invalid; too little power is a refusal that changes nothing", function()
	local locked = withRareFind(atFiveMinutes())
	local ok, reason, invalid = Boss.fight(locked, "old_crab", config, items, 1_800_000_000)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "boss_not_available")
	Testkit.expectTrue(invalid == true)

	local weak = atFiveMinutes()
	weak.bosses.old_crab = "available"
	local ok2, reason2, invalid2 = Boss.fight(weak, "old_crab", config, items, 1_800_000_000)
	Testkit.expectEqual(ok2, false)
	Testkit.expectEqual(reason2, "not_enough_power")
	Testkit.expectTrue(not invalid2)
	Testkit.expectEqual(weak.bosses.old_crab, "available")
end)

t:test("a won fight: defeated once, volleys add up to hp, the chest is 2 boards and 833 coins", function()
	local data = withRareFind(atFiveMinutes())
	data.bosses.old_crab = "available"
	local ok, result = Boss.fight(data, "old_crab", config, items, 1_800_000_000)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(data.bosses.old_crab, "defeated")
	local total = 0
	for _, hit in result.battle.volleys do
		total += hit
	end
	Testkit.expectEqual(total, CRAB.hp)
	Testkit.expectEqual(#result.battle.volleys, CRAB.volleys)

	local zeroRng = {
		NextNumber = function(_self)
			return 0
		end,
	}
	local ctx = { rng = zeroRng, cfg = config, eggs = eggs, items = items, now = 0 }
	Rewards.grant(data, result.reward, ctx)
	Testkit.expectEqual(data.coins, 833)
	Testkit.expectEqual(data.inventory.plank_pine.normal, 2)
	Testkit.expectEqual(data.shipyard.boardsBought, 0, "chest boards are not purchases")
	local again = Boss.fight(data, "old_crab", config, items, 1_800_000_000)
	Testkit.expectEqual(again, false)
	Testkit.expectEqual(Rewards.grant(data, result.reward, ctx), false, "the chest is keyed")
end)

t:test("unknown bosses are invalid", function()
	local data = atFiveMinutes()
	local ok, _, invalid = Boss.fight(data, "kraken", config, items, 1_800_000_000)
	Testkit.expectEqual(ok, false)
	Testkit.expectTrue(invalid == true)
end)

return t
