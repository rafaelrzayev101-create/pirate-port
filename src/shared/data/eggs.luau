-- Egg definitions (SPEC_SYSTEMS §2), checked by tools/validate. Rarity
-- weights and pity come from config.eggs by tier; the shop price is the
-- same tier's egg of the player's furthest open sea (EggShop.price:
-- 111 for the sea-1 basic egg in sea 1, 556 from gate 2).
-- Each sea's three tiers share the sea's pool.

local items = require("./items")
local config = require("./config")

local eggs = {}

-- Items sold only at the shipyard (the pine board: goods with no
-- `inEggs`) never come from eggs; the shipyard's engine does (commit 5.6b).
local shopItems = {}
for _, goods in config.shipyard.goods do
	if not goods.inEggs then
		shopItems[goods.itemId] = true
	end
end

-- Every pool item of a rarity, in id order, so picks are stable. Boards of
-- seas 2+ are in their sea's pool (owner's answer 3); sea 1's eggs have
-- none (owner, stage 2).
local function poolFor(seaId: number): { [string]: { string } }
	local pool = {}
	for id, def in items do
		if def.seaId == seaId and not shopItems[id] then
			pool[def.rarity] = pool[def.rarity] or {}
			table.insert(pool[def.rarity], id)
		end
	end
	for _, list in pool do
		table.sort(list)
	end
	return pool
end

-- Three tiers a sea. The shop sells the basic egg of every open sea at the
-- furthest sea's price (EggShop.price); silver and gold come from voyage
-- chests. Seas 8-10 are `future` (stage 3 plan, part 2, decision 7): not
-- in the shop, no names, there for the simulations.
for seaId = 1, #config.seas do
	local pool = poolFor(seaId)
	local future = seaId >= 8
	for _, tier in { "basic", "silver", "gold" } do
		local id = `egg_s{seaId}_{tier}`
		eggs[id] = {
			id = id,
			seaId = seaId,
			tier = tier,
			pool = pool,
			inShop = tier == "basic" and not future,
			future = if future then true else nil,
		}
	end
end

return eggs
