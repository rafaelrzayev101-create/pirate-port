-- The tavern (stage 3 plan, answers 11-16, reading 10; owner's answer 14),
-- no Roblox API. From gate 4 it offers three captains of the furthest sea,
-- rarities common to epic by the basic egg's shares among them; the offers
-- change every cfg.tavern.refreshSeconds by the clock (window =
-- floor(now / refreshSeconds), the UTC half-hours) and the server rolls a
-- window's offers once, when it first sees it. A bought offer is gone until
-- the next window; nothing refreshes them sooner, for coins or Robux
-- (CLAUDE.md: no timers sold). The buyer names the window it saw, so a
-- window turning between showing and pressing never sells another captain.
-- The profile's window only moves forward: a server whose clock runs a few
-- seconds behind (DECISIONS: servers' clocks differ by seconds) neither
-- rolls an earlier window again nor refuses the profile's own one.
--
-- Actions return (true, result) or (false, reason, invalid); `invalid`
-- marks a foreign or impossible request (strike).

local Economy = require("./Economy")
local Items = require("./Items")

local Tavern = {}

function Tavern.window(now: number, cfg): number
	return math.floor(now / cfg.tavern.refreshSeconds)
end

-- Seconds until the next window.
function Tavern.secondsLeft(now: number, cfg): number
	local length = cfg.tavern.refreshSeconds
	return (Tavern.window(now, cfg) + 1) * length - now
end

function Tavern.isOpen(data, cfg): boolean
	return data.seaUnlocked >= cfg.tavern.opensAtSea
end

-- The rarity shares of an offer: the basic egg's, among the tavern's
-- rarities, summing to 1.
function Tavern.shares(cfg): { [string]: number }
	local chances = cfg.eggs.chances.basic
	local total = 0
	for _, rarity in cfg.tavern.rarities do
		total += chances[rarity]
	end
	local shares = {}
	for _, rarity in cfg.tavern.rarities do
		shares[rarity] = chances[rarity] / total
	end
	return shares
end

-- One offer's captain: a rarity by the shares, of sea `seaId`.
local function rollOffer(seaId: number, rng, cfg): string
	local roll = rng:NextNumber()
	local shares = Tavern.shares(cfg)
	local rarities = cfg.tavern.rarities
	local cumulative = 0
	for _, rarity in rarities do
		cumulative += shares[rarity]
		if roll < cumulative then
			return `captain_s{seaId}_{rarity}`
		end
	end
	return `captain_s{seaId}_{rarities[#rarities]}`
end

-- Whether the window `now` is in is past the profile's: its offers are
-- not rolled yet.
function Tavern.isNewWindow(data, now: number, cfg): boolean
	return data.tavern == nil or Tavern.window(now, cfg) > data.tavern.window
end

-- The offers of the window `now` is in, rolled once when the window is
-- past the profile's (the furthest sea's captains then); an earlier window
-- (a clock behind) changes nothing. Returns whether it rolled.
function Tavern.refresh(data, now: number, rng, cfg): boolean
	if not Tavern.isOpen(data, cfg) or not Tavern.isNewWindow(data, now, cfg) then
		return false
	end
	local window = Tavern.window(now, cfg)
	data.tavern = data.tavern or { window = 0, offers = {} }
	local offers = {}
	for _ = 1, cfg.tavern.offers do
		table.insert(offers, { itemId = rollOffer(data.seaUnlocked, rng, cfg), bought = false })
	end
	data.tavern.window = window
	data.tavern.offers = offers
	return true
end

-- An offer's price: priceMinutes of the reference income of the furthest
-- open sea (reading 10), rounded like an egg's price. A captain's bonus
-- doesn't depend on its sea, so an offer rolled before a gate costs the
-- new sea's price after it.
function Tavern.price(itemId: string, data, cfg, itemDefs): number
	local def = itemDefs[itemId]
	return math.floor(cfg.tavern.priceMinutes[def.rarity] * Economy.incomePerMinute(data.seaUnlocked, cfg) + 0.5)
end

-- Tavern_Buy(window, slot).
function Tavern.buy(data, window: number, slot: number, now: number, cfg, itemDefs): (boolean, any, boolean?)
	if not Tavern.isOpen(data, cfg) then
		return false, "tavern_closed", true
	end
	if slot % 1 ~= 0 or slot < 1 or slot > cfg.tavern.offers then
		return false, "no_offer", true
	end
	-- The latest window known: the clock's, or the profile's on a server
	-- behind. Past it the request is forged; before it, or a window turned
	-- and not rolled yet, the offer is gone.
	local tavern = data.tavern
	local latest = math.max(Tavern.window(now, cfg), if tavern ~= nil then tavern.window else 0)
	if window > latest then
		return false, "future_window", true
	end
	if tavern == nil or window ~= tavern.window or window < latest then
		return false, "offer_expired"
	end
	local offer = tavern.offers[slot]
	if offer == nil then
		return false, "offer_expired"
	end
	if offer.bought then
		return false, "offer_bought"
	end
	local price = Tavern.price(offer.itemId, data, cfg, itemDefs)
	if data.coins < price then
		return false, "not_enough_coins"
	end
	data.coins -= price
	offer.bought = true
	local isNew = Items.add(data, offer.itemId, "normal")
	return true, { slot = slot, itemId = offer.itemId, price = price, isNew = isNew }
end

return Tavern
