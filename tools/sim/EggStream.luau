-- The owner's egg check with the forge and the slot limit (stage 3 plan,
-- section «5.5 по ответу 19»; owner's answer 19): the budget of answers 3-4
-- -- an egg no better a coin than the best first level -- for a player
-- with the free kind change and the slot limit both. No Roblox API.
--
-- A pair: an egg of sea s bought with sea f the furthest (answer 2: the
-- furthest sea's price of its tier). A stream of eggs of the pair into an
-- empty fleet and hold: budget.checkShips ships of sea f's class, every
-- slot of the class, the pet slots of sea f (an upper bound on the slots:
-- what is worn already only lowers a gain). A find by the tier's shares at
-- luck 1, an item of its rarity's pool, the golden drop a gold copy (the
-- secret roll and the pity left out, as in the owner's check). After each
-- find the player makes the step's best move (greedy: an estimate, not a
-- bound):
--   * merges 3 normal -> gold and 5 gold -> rainbow, items with a share of
--     income only (copies without one are the forge's);
--   * with f at forge.opensAtSea or past it, the kind change: three copies
--     of the find's rarity and one variant, the cheapest to the fleet, into
--     the Forge.kindTargets item that raises the fleet's value the most;
--     while none raises it, a free one still goes -- inputs worth nothing
--     to the fleet now, a target worth more than each and not among them
--     -- so copies gather towards a merge once the kind's slots are full;
--   * wears the best: each kind's slots take its copies of the most share
--     (crew roles share the crew slots; rearranged freely at the dock).
-- The fleet's value is the sum of Budget.contribution over what is worn x
-- the variant's multiplier (1 / 3 / 20), the owner's check's measure at
-- sea f (Budget.eggGain with `at`: sails over sea f's mythic sail in every
-- sail slot of f's class, a captain in sea f, a coin pet x checkShips).
-- The check's number: the expected gain of the next `window` eggs after N
-- eggs of the stream, a coin of theirs, over Budget.levelGainPerCoin(f),
-- the most over N = 0 .. maxEggs - window. N = 0 with a window of 1 is the
-- owner's check exactly. The control variate: the finds' own shares, whose
-- expectation is N x Budget.eggGain(egg, .., at).

local Budget = require("../../src/shared/logic/Budget")
local Forge = require("../../src/shared/logic/Forge")
local Pets = require("../../src/shared/logic/Pets")
local Ships = require("../../src/shared/logic/Ships")

local EggStream = {}

EggStream.MAX_EGGS = 100
EggStream.WINDOW = 10
EggStream.TRIALS = 1000
EggStream.SEED = 444
EggStream.TIERS = { "basic", "silver", "gold" }

local VARIANTS = { "normal", "gold", "rainbow" }
local EPSILON = 1e-12

export type Options = {
	trials: number?,
	maxEggs: number?,
	window: number?,
	seed: number?,
	-- false: no kind change (the owner's check's stream).
	forge: boolean?,
	-- Slots by kind in place of sea f's class and pets (tests).
	slots: { [string]: number }?,
}

export type Result = {
	-- The most over N of the next window's gain a coin over the bound.
	ratio: number,
	-- The N of the most.
	eggs: number,
	-- The estimate's standard error at that N.
	standardError: number,
	-- The same ratio a trial (no control variate) at that N.
	p10: number,
	p90: number,
	-- curve[N] = the ratio after N eggs (N = 0 .. maxEggs - window).
	curve: { [number]: number },
	-- value[N] = the fleet's mean value after N eggs (N = 0 .. maxEggs).
	value: { [number]: number },
}

local function quantile(sorted: { number }, q: number): number
	if #sorted == 0 then
		return 0
	end
	local position = q * (#sorted - 1) + 1
	local low = math.floor(position)
	local high = math.min(low + 1, #sorted)
	return sorted[low] + (sorted[high] - sorted[low]) * (position - low)
end

-- The stream of `egg` with `at` (the furthest sea's egg of the same tier)
-- setting the price, the bound, the fleet and the sails.
function EggStream.measure(egg, at, itemDefs, cfg, options: Options?): Result
	local opts: Options = options or {}
	local trials = opts.trials or EggStream.TRIALS
	local maxEggs = opts.maxEggs or EggStream.MAX_EGGS
	local window = opts.window or EggStream.WINDOW
	assert(egg.tier == at.tier and egg.seaId <= at.seaId, "a pair: the same tier, the egg's sea <= the furthest")
	local seaId = at.seaId
	local useForge = opts.forge ~= false and seaId >= cfg.forge.opensAtSea
	local sailUpper = Budget.sailUpper(at, itemDefs, cfg)
	local class = cfg.shipClasses[Ships.classForSea(seaId, cfg)]
	local multiplier = {
		normal = cfg.merge.powerMultiplier[1],
		gold = cfg.merge.powerMultiplier[2],
		rainbow = cfg.merge.powerMultiplier[3],
	}
	local toGold, toRainbow = cfg.merge.requirements[1], cfg.merge.requirements[2]

	-- The items: the pool's and every kind change target of theirs, by index.
	local ids: { string } = {}
	local indexOf: { [string]: number } = {}
	local function index(itemId: string): number
		local found = indexOf[itemId]
		if found == nil then
			table.insert(ids, itemId)
			found = #ids
			indexOf[itemId] = found
		end
		return found
	end
	-- Rarities in the ladder's order: the cumulative chance, the pool.
	local edges: { number } = {}
	local pools: { { number } } = {}
	local rarityOfRoll: { string } = {}
	local cumulative = 0
	for _, rarity in cfg.eggs.rarityOrder do
		local chance = cfg.eggs.chances[egg.tier][rarity] or 0
		if chance > 0 then
			cumulative += chance
			local list = {}
			for _, itemId in egg.pool[rarity] or {} do
				table.insert(list, index(itemId))
			end
			table.insert(edges, cumulative)
			table.insert(pools, list)
			table.insert(rarityOfRoll, rarity)
		end
	end
	-- The kind change's group of each rarity: Forge.kindTargets of a pool
	-- item (the same for every item of the egg's sea and rarity).
	local groups: { [string]: { number } } = {}
	if useForge then
		for roll, list in pools do
			for _, item in list do
				local targets = Forge.kindTargets(ids[item], cfg, itemDefs)
				if #targets > 0 then
					local group = {}
					for _, targetId in targets do
						table.insert(group, index(targetId))
					end
					groups[rarityOfRoll[roll]] = group
					break
				end
			end
		end
	end
	local share: { number } = {}
	local kindOf: { string } = {}
	local byKind: { [string]: { number } } = {}
	local slots: { [string]: number } = {}
	for item, itemId in ids do
		local def = itemDefs[itemId]
		share[item] = Budget.contribution(def, sailUpper, cfg, seaId)
		kindOf[item] = def.kind
		if share[item] > 0 then
			byKind[def.kind] = byKind[def.kind] or {}
			table.insert(byKind[def.kind], item)
		end
		if slots[def.kind] == nil then
			slots[def.kind] = if opts.slots ~= nil
				then opts.slots[def.kind] or 0
				elseif def.kind == Pets.KIND then Pets.slotCount(seaId, cfg)
				else cfg.budget.checkShips * (class.slots[def.kind] or 0)
		end
	end

	-- Copies held, by variant and item index.
	local held: { [string]: { number } } = { normal = {}, gold = {}, rainbow = {} }
	-- A kind's value: the sum of its slots' most valuable copies.
	local function kindValue(kind: string): number
		local count = slots[kind] or 0
		local list = byKind[kind]
		if count <= 0 or list == nil then
			return 0
		end
		local top: { number } = {}
		for _, item in list do
			for _, variant in VARIANTS do
				local copies = held[variant][item]
				if copies > 0 then
					local value = share[item] * multiplier[variant]
					for _ = 1, copies do
						if #top < count then
							table.insert(top, value)
							table.sort(top)
						elseif value > top[1] then
							top[1] = value
							table.sort(top)
						else
							break
						end
					end
				end
			end
		end
		local total = 0
		for _, value in top do
			total += value
		end
		return total
	end
	local function merge(item: number)
		if share[item] <= 0 then
			return
		end
		while held.normal[item] >= toGold do
			held.normal[item] -= toGold
			held.gold[item] += 1
		end
		while held.gold[item] >= toRainbow do
			held.gold[item] -= toRainbow
			held.rainbow[item] += 1
		end
	end
	-- Each kind's value now.
	local kindNow: { [string]: number } = {}

	-- One kind change in `rarity`'s group, the step's best; false if none.
	local function kindChange(rarity: string): boolean
		local group = groups[rarity]
		if group == nil then
			return false
		end
		local best, bestGain = nil, EPSILON
		local free, freeShare = nil, -math.huge
		for _, variant in { "normal", "gold" } do
			local counts = held[variant]
			local total = 0
			for _, item in group do
				total += counts[item]
			end
			if total >= cfg.forge.kindInputs then
				-- The cheapest inputs one at a time.
				local inputs: { number } = {}
				local after: { [string]: number } = {}
				local loss, inputShare = 0, 0
				for _ = 1, cfg.forge.kindInputs do
					local cheapest, cheapestLoss = nil, math.huge
					for _, item in group do
						if counts[item] > 0 then
							local kind = kindOf[item]
							local before = after[kind] or kindNow[kind]
							counts[item] -= 1
							local each = before - kindValue(kind)
							counts[item] += 1
							if each < cheapestLoss - EPSILON then
								cheapest, cheapestLoss = item, each
							end
						end
					end
					local chosen = cheapest :: number
					counts[chosen] -= 1
					table.insert(inputs, chosen)
					after[kindOf[chosen]] = kindValue(kindOf[chosen])
					loss += cheapestLoss
					inputShare = math.max(inputShare, share[chosen])
				end
				for _, target in group do
					local kind = kindOf[target]
					local saved = { held.normal[target], held.gold[target], held.rainbow[target] }
					counts[target] += 1
					merge(target)
					local gain = kindValue(kind) - kindNow[kind]
					for touched, value in after do
						if touched ~= kind then
							gain += value - kindNow[touched]
						end
					end
					held.normal[target], held.gold[target], held.rainbow[target] = saved[1], saved[2], saved[3]
					if gain > bestGain then
						best, bestGain = { variant = variant, inputs = inputs, target = target }, gain
					elseif
						gain > -EPSILON
						and loss <= EPSILON
						and share[target] > inputShare
						and share[target] > freeShare
						and table.find(inputs, target) == nil
					then
						free, freeShare = { variant = variant, inputs = inputs, target = target }, share[target]
					end
				end
				for _, item in inputs do
					counts[item] += 1
				end
			end
		end
		local move = best or free
		if move == nil then
			return false
		end
		local counts = held[move.variant]
		for _, item in move.inputs do
			counts[item] -= 1
		end
		counts[move.target] += 1
		merge(move.target)
		for _, item in move.inputs do
			kindNow[kindOf[item]] = kindValue(kindOf[item])
		end
		kindNow[kindOf[move.target]] = kindValue(kindOf[move.target])
		return true
	end

	local price = Budget.eggPrice(at, cfg)
	local bound = Budget.levelGainPerCoin(seaId, cfg)
	local eggGain = Budget.eggGain(egg, itemDefs, cfg, at)
	local golden = cfg.eggs.goldenItemChance
	-- Per trial and N: the fleet's value and its excess over the finds' own
	-- shares (the control variate), flat by (trial - 1) x (maxEggs + 1) + N.
	local values: { number } = {}
	local excess: { number } = {}
	local stride = maxEggs + 1
	math.randomseed(opts.seed or EggStream.SEED)
	for trial = 1, trials do
		for _, variant in VARIANTS do
			for item = 1, #ids do
				held[variant][item] = 0
			end
		end
		for kind in slots do
			kindNow[kind] = 0
		end
		local base = (trial - 1) * stride
		values[base + 1], excess[base + 1] = 0, 0
		local own = 0
		for eggs = 1, maxEggs do
			local roll = math.random()
			for rolled, edge in edges do
				if roll < edge then
					local list = pools[rolled]
					if #list > 0 then
						local item = list[math.random(1, #list)]
						if math.random() < golden then
							held.gold[item] += 1
							own += share[item] * multiplier.gold
						else
							held.normal[item] += 1
							own += share[item]
						end
						merge(item)
						kindNow[kindOf[item]] = kindValue(kindOf[item])
						for _ = 1, 100 do
							if not kindChange(rarityOfRoll[rolled]) then
								break
							end
						end
					end
					break
				end
			end
			local value = 0
			for _, each in kindNow do
				value += each
			end
			values[base + eggs + 1] = value
			excess[base + eggs + 1] = value - own
		end
	end

	local result: Result = { ratio = 0, eggs = 0, standardError = 0, p10 = 0, p90 = 0, curve = {}, value = {} }
	for eggs = 0, maxEggs do
		local sum = 0
		for trial = 1, trials do
			sum += values[(trial - 1) * stride + eggs + 1]
		end
		result.value[eggs] = sum / trials
	end
	local scale = window * price * bound
	for eggs = 0, maxEggs - window do
		local sum = 0
		for trial = 1, trials do
			local base = (trial - 1) * stride
			sum += excess[base + eggs + window + 1] - excess[base + eggs + 1]
		end
		local ratio = (window * eggGain + sum / trials) / scale
		result.curve[eggs] = ratio
		if ratio > result.ratio then
			result.ratio, result.eggs = ratio, eggs
		end
	end
	local mean = (result.ratio * scale - window * eggGain)
	local squares = 0
	local each: { number } = {}
	for trial = 1, trials do
		local base = (trial - 1) * stride
		local step = excess[base + result.eggs + window + 1] - excess[base + result.eggs + 1]
		squares += (step - mean) ^ 2
		table.insert(each, (values[base + result.eggs + window + 1] - values[base + result.eggs + 1]) / scale)
	end
	result.standardError = if trials > 1 then math.sqrt(squares / (trials - 1) / trials) / scale else 0
	table.sort(each)
	result.p10, result.p90 = quantile(each, 0.1), quantile(each, 0.9)
	return result
end

export type SectionOptions = {
	cfg: any?,
	itemDefs: any?,
	eggDefs: any?,
	trials: number?,
	-- The eggs' seas (default 2 .. launchLastSea) and tiers (all three).
	seas: { number }?,
	tiers: { string }?,
	-- Results by job key from tools/sim/Parallel (the game's data only).
	results: { [string]: Result }?,
}

-- Commit K: every pair of the section is a job of tools/sim/Parallel on
-- the game's data ("<tier>:<sea>"; its own seed, as measure reseeds).
function EggStream.jobs(): { { module: string, key: string, cost: number } }
	local cfg = require("../../src/shared/data/config")
	local list = {}
	for _, tier in EggStream.TIERS do
		for seaId = 2, math.min(cfg.launchLastSea, #cfg.seas) do
			table.insert(list, { module = "EggStream", key = `{tier}:{seaId}`, cost = 3 })
		end
	end
	return list
end

function EggStream.job(key: string): Result
	local tier, sea = string.match(key, "^(%a+):(%d+)$")
	assert(tier ~= nil, `EggStream: no job {key}`)
	local cfg = require("../../src/shared/data/config")
	local eggDefs = require("../../src/shared/data/eggs")
	local furthest = math.min(cfg.launchLastSea, #cfg.seas)
	return EggStream.measure(
		eggDefs[`egg_s{sea}_{tier}`],
		eggDefs[`egg_s{furthest}_{tier}`],
		require("../../src/shared/data/items"),
		cfg
	)
end

-- RunAll's section: every pair (s, f = launchLastSea) of the launch's
-- seas and tiers -- the bound on a pool's gain halves a sea (the egg's
-- price x5, the first level's x10) while f's slots and sails only grow, so
-- f = launchLastSea is every pool's hardest pair.
function EggStream.run(options: SectionOptions?)
	local opts: SectionOptions = options or {}
	local cfg = opts.cfg or require("../../src/shared/data/config")
	local itemDefs = opts.itemDefs or require("../../src/shared/data/items")
	local eggDefs = opts.eggDefs or require("../../src/shared/data/eggs")
	local furthest = math.min(cfg.launchLastSea, #cfg.seas)
	local seas = opts.seas
	if seas == nil then
		seas = {}
		for seaId = 2, furthest do
			table.insert(seas, seaId)
		end
	end
	local lines = {
		"## The owner's egg check with the forge and the slot limit (stage 3 commit 5.5, owner's answer 19)",
		"",
		string.format(
			"A pair: an egg of sea s at the furthest sea f = %d's price (answer 2); the hardest pair of every pool (the bound halves a sea). A stream of the pair's eggs into an empty fleet and hold: %d ships of sea f's class, all its slots and sea f's pet slots; after each find the step's best move -- merges, the kind change (from gate %d) into the target that raises the fleet's value most (or, for free, towards a merge), the best copies worn. The number: the expected gain of the next %d eggs after N eggs, a coin, over the best first level's gain a coin in sea f -- the most over N = 0..%d (N = 0 with one egg is the owner's check); %d trials a pair, seed %d, the finds' own shares as the control variate; p10 .. p90 -- the same a trial, without it. Luck 1, as the owner's check.",
			furthest,
			cfg.budget.checkShips,
			cfg.forge.opensAtSea,
			EggStream.WINDOW,
			EggStream.MAX_EGGS - EggStream.WINDOW,
			opts.trials or EggStream.TRIALS,
			EggStream.SEED
		),
		"",
		"| Egg of sea | Furthest sea | Tier | Check | At N | Standard error | p10 .. p90 |",
		"| --- | --- | --- | --- | --- | --- | --- |",
	}
	local passed = true
	local worst = { ratio = 0, label = "" }
	for _, tier in opts.tiers or EggStream.TIERS do
		local at = eggDefs[`egg_s{furthest}_{tier}`]
		for _, seaId in seas do
			local egg = eggDefs[`egg_s{seaId}_{tier}`]
			if egg ~= nil and at ~= nil then
				local given = if opts.results ~= nil then opts.results[`{tier}:{seaId}`] else nil
				local result = given or EggStream.measure(egg, at, itemDefs, cfg, { trials = opts.trials })
				passed = passed and result.ratio <= 1
				if result.ratio > worst.ratio then
					worst = { ratio = result.ratio, label = `{tier} egg of sea {seaId}` }
				end
				table.insert(
					lines,
					string.format(
						"| %d | %d | %s | %.3f | %d | %.3f | %.2f .. %.2f |",
						seaId,
						furthest,
						tier,
						result.ratio,
						result.eggs,
						result.standardError,
						result.p10,
						result.p90
					)
				)
			end
		end
	end
	table.insert(lines, "")
	table.insert(
		lines,
		string.format(
			"The hardest: the %s, %.3f -- every pair at most 1: %s.",
			worst.label,
			worst.ratio,
			if passed then "PASS" else "FAIL"
		)
	)
	table.insert(lines, "")
	return { passed = passed, markdown = table.concat(lines, "\n"), worst = worst }
end

return EggStream
