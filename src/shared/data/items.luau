-- Item definitions (SPEC_SYSTEMS §2), checked by tools/validate.
-- Every item has an explicit effect: "cargo" (boards: +power x100 % cargo,
-- SPEC_SYSTEMS §6.2) or "fleetPower" (masts, sails, cannons, crew: +power
-- to fleet power, used by bosses). Filled in by the shipyard and egg
-- commits of stage 2; stage 3 replaces the stage 2 pool.

local items = {}

return items
