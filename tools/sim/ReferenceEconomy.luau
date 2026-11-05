-- Shared constant for the stage-1 reference-player stand-in simulations
-- (ReferencePlayer, MarketCrowding, Sensitivity): R0 is the flat units/min
-- cargo baseline at upgrade level 0 (level-0 / no-purchases rate). Kept in
-- one place instead of copied into each sim file so they can't drift out
-- of sync if it's ever retuned.
--
-- NOT the same as SPEC_SYSTEMS §1's "эталонный флот давал около 333
-- единиц в минуту" (that's the fleet's rate WITH the greedy purchase
-- model's cargo/speed upgrades factored in -- ReferencePlayer.luau's run
-- (b)). R0=170 is calibrated so run (b) matches seas 1-2 of the T(n)
-- table AND run (b) cuts time by ~30-40% vs run (a)'s no-purchases
-- baseline at every sea (not just 1-2) -- see ReferencePlayer.luau's own
-- C0 (upgrade cost) calibration note for how the two were tuned together.
local ReferenceEconomy = {
	R0 = 170,
}

-- SPEC_SYSTEMS §1: one ship in sea 1; from sea 2 onward, two ships, the
-- second offset by half a voyage from the first.
function ReferenceEconomy.shipsForSea(seaIndex: number): number
	return if seaIndex <= 1 then 1 else 2
end

return ReferenceEconomy
