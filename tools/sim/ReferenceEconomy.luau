-- Shared fleet shape for the reference-player simulations (ReferenceModel,
-- MarketCrowding, Sensitivity). The per-ship rate r lives in
-- config.economy.shipUnitsPerMinute; the fleet is the sum of its ships.
local ReferenceEconomy = {}

-- SPEC_SYSTEMS §1: one ship in sea 1; from sea 2 onward, two ships, the
-- second offset by half a voyage from the first.
function ReferenceEconomy.shipsForSea(seaIndex: number): number
	return if seaIndex <= 1 then 1 else 2
end

return ReferenceEconomy
