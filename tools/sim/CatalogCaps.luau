-- RunAll's section for the book's section rewards (stage 3 plan, commit I,
-- reading 8; the owner's cap of 2026-11-16): every threshold's coins --
-- the share of the gate into sea n + 1, at most the cap -- against the
-- expected cost of sea n's basic eggs to it; the cap table in config
-- against the one re-derived (CatalogCapTable, as the warehouse's); and
-- the expectation against 2 000 runs of the measure (CatalogEggs, the lazy
-- kind change from forge.opensAtSea) at 30 and 50%, within 3 standard
-- errors. Jobs of tools/sim/Parallel: the table, and a sea's runs.

local Budget = require("../../src/shared/logic/Budget")
local CatalogRewards = require("../../src/shared/logic/CatalogRewards")
local CatalogCapTable = require("./CatalogCapTable")
local CatalogEggs = require("./CatalogEggs")

local CatalogCaps = {}

CatalogCaps.TRIALS = 2000
CatalogCaps.SEED = 9100
-- The thresholds the runs check: 30% and 50% (the ones the cap holds).
CatalogCaps.CHECKED = 2

local function data()
	return require("../../src/shared/data/config"),
		require("../../src/shared/data/items"),
		require("../../src/shared/data/eggs")
end

function CatalogCaps.jobs(): { { module: string, key: string, cost: number } }
	local cfg = data()
	local list = { { module = "CatalogCaps", key = "table", cost = 6 } }
	for seaId = 1, cfg.launchLastSea do
		table.insert(list, { module = "CatalogCaps", key = `runs:{seaId}`, cost = 4 })
	end
	return list
end

function CatalogCaps.job(key: string): any
	local cfg, itemDefs, eggDefs = data()
	if key == "table" then
		local caps, expectations = CatalogCapTable.derive(cfg, itemDefs, eggDefs)
		return { caps = caps, expectations = expectations }
	end
	local seaId = tonumber(string.match(key, "^runs:(%d+)$"))
	assert(seaId ~= nil, `CatalogCaps: no job {key}`)
	local forge = seaId >= cfg.forge.opensAtSea
	local measured = CatalogEggs.run(
		seaId,
		CatalogCaps.TRIALS,
		CatalogCaps.SEED + seaId,
		5_000_000,
		cfg,
		itemDefs,
		eggDefs,
		forge,
		CatalogCaps.CHECKED
	)
	return measured
end

-- The section; `results` (by job key) from Parallel.run, or computed here.
function CatalogCaps.run(results: { [string]: any }?)
	local function got(key: string): any
		local value = if results ~= nil then results[key] else nil
		if value == nil then
			value = CatalogCaps.job(key)
		end
		return value
	end
	local cfg, _itemDefs, eggDefs = data()
	local rewards = cfg.catalog.rewards
	local derived = got("table")
	local passed = true
	local lines = {
		"## The book's section rewards and their cap (stage 3 commit I)",
		"",
		string.format(
			"A threshold's coins: the share of the gate into sea n + 1 (owner's answer 10), at most %.0f%% of the expected cost of sea n's basic eggs to it (the owner's cap of 2026-11-16; E Poissonized, from the empty section, luck 1, no pity, the lazy kind change from gate %d). Each threshold against the eggs to it, and the sum of the rewards to it against the same eggs (the other reading of the cap).",
			rewards.eggCostShare * 100,
			cfg.forge.opensAtSea
		),
		"",
		"| Sea | Threshold | By the gate | Cap | Paid | E, eggs | Paid / eggs' cost | Sum to here / eggs' cost |",
		"| --- | --- | --- | --- | --- | --- | --- | --- |",
	}
	local tableOk = true
	for seaId = 1, cfg.launchLastSea do
		local price = Budget.eggPrice(eggDefs[`egg_s{seaId}_basic`], cfg)
		local gate = cfg.seas[seaId + 1] and cfg.seas[seaId + 1].gateCostToEnter or 0
		local sum = 0
		for index, pct in rewards.thresholds do
			local byGate = math.floor(rewards.gateShare[index] * gate + 0.5)
			local cap = rewards.eggCapCoins[seaId] and rewards.eggCapCoins[seaId][index]
			tableOk = tableOk and cap == derived.caps[seaId][index]
			local paid = CatalogRewards.coins(seaId, index, cfg)
			local expected = derived.expectations[seaId][index]
			local cost = expected * price
			sum += paid
			table.insert(
				lines,
				string.format(
					"| %d | %d%% | %d | %s | %d | %.2f | %.2f | %.2f |",
					seaId,
					pct,
					byGate,
					tostring(cap),
					paid,
					expected,
					if cost > 0 then paid / cost else 0,
					if cost > 0 then sum / cost else 0
				)
			)
		end
	end
	passed = passed and tableOk
	local derivedText = {}
	for _, row in derived.caps do
		local cells = {}
		for _, coins in row do
			table.insert(cells, tostring(coins))
		end
		table.insert(derivedText, table.concat(cells, " / "))
	end
	table.insert(lines, "")
	table.insert(
		lines,
		string.format(
			"The config holds the cap table re-derived (tools/sim/CatalogCapTable.luau: %s): %s.",
			table.concat(derivedText, "; "),
			if tableOk then "PASS" else "FAIL"
		)
	)
	table.insert(lines, "")
	table.insert(
		lines,
		string.format(
			"E against %d runs of the measure (CatalogEggs, seeds %d + n; the lazy kind change from gate %d), within 3 standard errors:",
			CatalogCaps.TRIALS,
			CatalogCaps.SEED,
			cfg.forge.opensAtSea
		)
	)
	table.insert(lines, "")
	table.insert(lines, "| Sea | Threshold | E | Mean of the runs (standard error) | OK |")
	table.insert(lines, "| --- | --- | --- | --- | --- |")
	for seaId = 1, cfg.launchLastSea do
		local measured = got(`runs:{seaId}`)
		for index = 1, CatalogCaps.CHECKED do
			local share = rewards.thresholds[index] / 100
			local list = measured.eggs[share] or {}
			local mean, squares = 0, 0
			for _, eggs in list do
				mean += eggs
			end
			mean /= math.max(1, #list)
			for _, eggs in list do
				squares += (eggs - mean) ^ 2
			end
			local se = if #list > 1 then math.sqrt(squares / (#list - 1) / #list) else math.huge
			local expected = derived.expectations[seaId][index]
			local ok = #list == CatalogCaps.TRIALS and math.abs(mean - expected) <= 3 * se
			passed = passed and ok
			table.insert(
				lines,
				string.format(
					"| %d | %d%% | %.3f | %.3f (%.3f) | %s |",
					seaId,
					rewards.thresholds[index],
					expected,
					mean,
					se,
					if ok then "PASS" else "FAIL"
				)
			)
		end
	end
	table.insert(lines, "")
	return { passed = passed, markdown = table.concat(lines, "\n") }
end

return CatalogCaps
