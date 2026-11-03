-- Shared server market: price falls as recently-sold supply S rises, and
-- decays back down over time. No Roblox API; runs under Lune and Roblox
-- alike. See docs/GAME_DESIGN.md section 13.

local Market = {}

function Market.price(S: number, base: number, K: number): number
	assert(base > 0, "base must be positive")
	assert(K > 0, "K must be positive")
	assert(S >= 0, "S must be non-negative")
	return base / (1 + S / K)
end

function Market.decaySupply(S0: number, minutes: number, decayPerMinute: number?): number
	assert(S0 >= 0, "S0 must be non-negative")
	return S0 * (decayPerMinute or 0.95) ^ minutes
end

-- Revenue for selling a batch of size q is the integral of price over the
-- supply increase, not q * price(S): selling a large batch at a single
-- current price would let players dump stock without the price actually
-- moving.
function Market.revenueForSale(S: number, q: number, base: number, K: number): number
	assert(base > 0, "base must be positive")
	assert(K > 0, "K must be positive")
	assert(S >= 0, "S must be non-negative")
	assert(q >= 0, "q must be non-negative")
	return base * K * math.log((K + S + q) / (K + S))
end

function Market.sell(S: number, q: number, base: number, K: number): (number, number)
	local revenue = Market.revenueForSale(S, q, base, K)
	return revenue, S + q
end

return Market
