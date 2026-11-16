-- The exact arguments of every client -> server Remote (SPEC_SYSTEMS §9),
-- shared by the server's Remotes service and the property test, so both
-- reject the same garbage.

local RemoteGuard = require("./RemoteGuard")

local G = RemoteGuard

return {
	Voyage_Send = { G.id }, -- shipId
	Voyage_Claim = { G.id }, -- shipId
	Warehouse_Sell = { G.id, G.oneOf(G.positiveInteger, G.literal("all")) }, -- resourceId, amount | "all"
	Egg_Open = { G.id, G.positiveInteger }, -- eggId, count
	Item_Merge = { G.id, G.variant }, -- itemId, variant
	Item_Sell = { G.id, G.variant, G.positiveInteger }, -- itemId, variant, count
	Item_AutoSell = { G.enum({ "common", "uncommon" }), G.boolean }, -- rarity, enabled
	Ship_Equip = { G.id, G.id, G.id, G.variant }, -- shipId, slot, itemId, variant
	Ship_Unequip = { G.id, G.id }, -- shipId, slot
	Gate_Unlock = { G.positiveInteger }, -- seaId
	Shipyard_Buy = { G.id }, -- buildingId | classId | goodsId
	Ship_Upgrade = { G.id, G.enum({ "cargo", "speed" }) }, -- shipId, track
	Boss_Fight = { G.id }, -- bossId
	Reward_Claim = { G.id, G.id }, -- kind, id
	Pet_Equip = { G.id, G.id, G.variant }, -- slot, itemId, variant (commit 5.3)
	Pet_Unequip = { G.id }, -- slot
	Tavern_Buy = { G.positiveInteger, G.positiveInteger }, -- window, slot (commit 5.4)
	Catalog_Seen = { G.positiveInteger }, -- seaId (commit G)
	Forge_Rarity = { G.id, G.variant }, -- itemId, variant (commit 5.5)
	Forge_Kind = { G.id, G.id, G.id, G.variant, G.id }, -- itemA, itemB, itemC, variant, targetId (commit 5.5)
} :: { [string]: { RemoteGuard.Validator } }
