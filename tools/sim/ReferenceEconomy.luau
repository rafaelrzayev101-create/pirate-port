-- Shared constant for the stage-1 reference-player stand-in simulations
-- (ReferencePlayer, MarketCrowding, Sensitivity): R0 is the flat units/min
-- cargo baseline at upgrade level 0, matching SPEC_SYSTEMS §1's "эталонный
-- сбыт... около 333 единиц в минуту" and config.economy's
-- referenceIncomePerMinuteAtSea1 (333.3, rounded here to a clean integer
-- cargo rate). Kept in one place instead of copied into each sim file so
-- they can't drift out of sync if it's ever retuned.

return {
	R0 = 333,
}
