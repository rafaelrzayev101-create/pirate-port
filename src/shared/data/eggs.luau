-- Egg definitions (SPEC_SYSTEMS §2), checked by tools/validate. Rarity
-- weights and pity come from config.eggs by tier; the shop price is the
-- same tier's egg of the player's furthest open sea (EggShop.price:
-- 111 for the sea-1 basic egg in sea 1, 556 from gate 2).
-- The shop sells the basic egg; silver and gold sea-1 eggs come from
-- voyage chests. All three share the stage 2 sea-1 pool.

local items = require("./items")

local eggs = {}

-- Every pool item of a rarity, in id order, so picks are stable.
local function poolFor(seaId: number): { [string]: { string } }
	local pool = {}
	for id, def in items do
		if def.seaId == seaId and def.kind ~= "plank" then
			pool[def.rarity] = pool[def.rarity] or {}
			table.insert(pool[def.rarity], id)
		end
	end
	for _, list in pool do
		table.sort(list)
	end
	return pool
end

local seaOnePool = poolFor(1)

for _, tier in { "basic", "silver", "gold" } do
	local id = `egg_s1_{tier}`
	eggs[id] = { id = id, seaId = 1, tier = tier, pool = seaOnePool, inShop = tier == "basic" }
end

return eggs
