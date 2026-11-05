-- Item definitions (SPEC_SYSTEMS §2), checked by tools/validate.
-- Every item has an explicit effect, so a number never means two things:
--   "cargo"      -- boards only: +power x100 % cargo (SPEC_SYSTEMS §6.2);
--   "fleetPower" -- masts, sails, cannons, crew: +power to fleet power
--                   (bosses), whole numbers at every merge tier.
-- Merge tiers multiply power (normal x1, gold x3, rainbow x20). Stage 3
-- replaces this stage 2 set with the real content.

local items = {}

-- Sold at the shipyard (config.shipyard.goods) and in the crab's chest;
-- never in eggs, or cheap boards would merge into a rainbow x20 board.
-- power 0.25: the board pays for itself in about a minute of voyages
-- (owner decision, stage 2 plan).
items.plank_pine = {
	id = "plank_pine",
	kind = "plank",
	name = "Сосновая доска",
	rarity = "common",
	seaId = 1,
	effect = "cargo",
	power = 0.25,
}

return items
