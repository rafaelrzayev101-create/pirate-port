-- The scripted first-minutes player's policy, shared by the early estimate
-- (FtueEstimate.luau, stage 2 commit 2) and the scenario simulation (stage 2
-- commit 19), so both answer the same question. See the "Политика покупок
-- сценария" section of the stage 2 plan and SPEC_SYSTEMS §11 sim 9.
--
-- Sea 1: the first sale is automatic; the board for boat 1 is bought as
-- soon as it is affordable (after the hint delay); level buttons are
-- hidden, so no levels; no coin eggs; gate 2 as soon as affordable.
-- Sea 2: the free second dock is built from gate 2 and ready at 4:00 of
-- play. Level buttons unlock with gate 2, so `sea2Purchases` start right
-- at the gate, strictly in order, each bought as soon as it is affordable;
-- "board_boat2" waits until the dock (and boat 2) is ready. Gate 3 has
-- priority over any purchase. Scripted: the crab not before bossAtSeconds,
-- then the merge of 3 boards (2 from inventory + boat 1's equipped one) onto boat 1.

local config = require("../../src/shared/data/config")
local items = require("../../src/shared/data/items")

local FtuePolicy = {}

-- Player reaction times. Taken from the SPEC_ENGAGEMENT §2 timeline where it
-- gives them (first action within 5 s; return at 0:25 -> sale at 0:30;
-- sale at 0:30 -> boards at 0:45); the rest are scenario assumptions.
FtuePolicy.timing = {
	firstSendSeconds = 5,
	claimDelaySeconds = 1, -- boat returns -> claim and resend
	-- The automatic first sale: the server sells after the conveyor ride.
	firstSaleDelaySeconds = config.ftue.autoSellDelaySeconds,
	sellDelaySeconds = 5, -- later sales by hand: claim -> crates in -> "Продать всё"
	hintActionSeconds = 15, -- a hint appears -> the player acts on it
	gateActionSeconds = 3, -- gate affordable -> gate opened
	crabFightSeconds = config.bosses.old_crab.battleSeconds, -- "В бой" -> chest
}

-- Scenario inputs. Game values point at src/shared/data; the rest become
-- game config in later stage 2 commits (FTUE script, bosses) and are
-- pointed there when they do.
FtuePolicy.inputs = {
	plankCargoBonus = items.plank_pine.value, -- owner: boards pay back in about a minute (+25% cargo)
	plankPriceShareOfFirstVoyage = 0.9, -- owner: first boards cost ~90% of the first voyage
	hullSlotsPerBoat = config.shipClasses.boat.slots.plank,
	-- SPEC_SYSTEMS §6.1: the capacity of every resource by the furthest
	-- open sea (Ships.capacity), 200 in sea 1 and more from gate 2.
	warehouseCapacityBySea = config.warehouse.capacityBySea,
	bossAtSeconds = config.bosses.old_crab.availableAtSeconds, -- the crab at 5:00
	dockNotBeforeSeconds = config.ftue.dock2.notBeforeSeconds, -- second dock at 4:00 (built from gate 2)
	crabChestSeaMinutes = config.bosses.old_crab.chest.coinsSeaMinutes, -- owner: 0.5 M of sea 2
	crabChestSea = config.bosses.old_crab.chest.coinsSea,
	crabChestBoards = config.bosses.old_crab.chest.items.plank_pine,
	ftueBoostCeiling = 5, -- owner: must stay below 5 (sea 2 resource is x5)
}

-- Frozen sea 2 purchase list. Derived by the SPEC_SYSTEMS §1 reference
-- rule (buy only if the gate comes sooner; pick the biggest time gain) on
-- the early estimate of the game as it is now (deterministic first ten
-- minutes, scripted chest), then written here verbatim. Re-derived after
-- the owner's decision on departure events (stage 2, commit 19).
-- FtueEstimate (on its own model) and Ftue (on the game's modules)
-- re-derive it on every run and report a mismatch as policy drift: if the
-- mechanics change, regenerate it here and rerun both reports.
-- Entries: "board_boat2", "cargo", "speed".
FtuePolicy.sea2Purchases = {
	"speed",
	"board_boat2",
	"speed",
	"speed",
	"speed",
	"speed",
	"speed",
	"speed",
	"speed",
	"speed",
	"cargo",
	"cargo",
	"speed",
	"cargo",
	"cargo",
	"cargo",
	"cargo",
	"speed",
}

-- From gate 3 to 10:00 (stage 3 plan, part 2, decision 4), by the same
-- rule with the boat's levels, the rebuild into a sloop and the sea-3 egg
-- as candidates. Entries: "cargo", "speed", "rebuild", an egg id. The
-- sloop pays before 10:00; no egg does.
FtuePolicy.sea3Purchases = { "rebuild" }

-- From 10:00 to 15:00 (stage 3 plan, commit G), by the same rule and
-- candidates: the scenario goes on to funnel step 12 and the book's sea-1
-- section at 15:00. Re-derived on every run as the lists above.
FtuePolicy.to15Purchases = { "rebuild", "speed", "speed", "speed", "speed", "cargo", "cargo", "cargo" }

return FtuePolicy
