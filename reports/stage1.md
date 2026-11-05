# Stage 1 balance report

Generated 2026-11-05 22:45:03 by `lune run tools/sim/RunAll.luau`.

Verifies the SPEC_SYSTEMS §11 invariants: egg rarity shares and the pity
guarantee hit rate (OpenEggs), merge combinatorics (MergeChains), gate
time doubling (GateTiming), the chest pity guarantee (ChestPity), a
reference player's time to each gate (ReferencePlayer), market
crowding and resource-switching (MarketCrowding), and K/decay
sensitivity (Sensitivity). ReferencePlayer's model (reference fleet,
cargo/speed level curves) is a temporary stand-in pending stage 3
ship/item content -- see its own section for what it approximates.

Overall: **PASS**

## Eggs: rarity shares and pity guarantee

### basic egg (N = 1000000)

| Rarity | Expected | Measured | Delta (4sigma bound) | OK |
| --- | --- | --- | --- | --- |
| common | 65.000% | 65.012% | +0.012 pp (4sigma=0.191pp) | PASS |
| uncommon | 24.000% | 23.998% | -0.002 pp (4sigma=0.171pp) | PASS |
| rare | 8.000% | 8.010% | +0.010 pp (4sigma=0.109pp) | PASS |
| epic | 2.500% | 2.494% | -0.006 pp (4sigma=0.062pp) | PASS |
| legendary | 0.400% | 0.386% | -0.015 pp (4sigma=0.025pp) | PASS |
| mythic | 0.100% | 0.100% | -0.000 pp (4sigma=0.013pp) | PASS |
| secret | 0.00200% | 0.00100% | n/a (too rare for a tight bound at this N) | info |
| golden bonus | 2.000% | 1.979% | PASS |

### silver egg (N = 1000000)

| Rarity | Expected | Measured | Delta (4sigma bound) | OK |
| --- | --- | --- | --- | --- |
| common | 40.000% | 39.971% | -0.029 pp (4sigma=0.196pp) | PASS |
| uncommon | 32.000% | 32.013% | +0.013 pp (4sigma=0.187pp) | PASS |
| rare | 18.000% | 18.026% | +0.026 pp (4sigma=0.154pp) | PASS |
| epic | 8.000% | 7.986% | -0.014 pp (4sigma=0.109pp) | PASS |
| legendary | 1.600% | 1.596% | -0.004 pp (4sigma=0.050pp) | PASS |
| mythic | 0.400% | 0.406% | +0.006 pp (4sigma=0.025pp) | PASS |
| secret | 0.00200% | 0.00220% | n/a (too rare for a tight bound at this N) | info |
| golden bonus | 2.000% | 1.982% | PASS |

### gold egg (N = 1000000)

| Rarity | Expected | Measured | Delta (4sigma bound) | OK |
| --- | --- | --- | --- | --- |
| common | 15.000% | 14.938% | -0.062 pp (4sigma=0.143pp) | PASS |
| uncommon | 30.000% | 30.023% | +0.023 pp (4sigma=0.183pp) | PASS |
| rare | 30.000% | 29.998% | -0.002 pp (4sigma=0.183pp) | PASS |
| epic | 18.000% | 18.050% | +0.050 pp (4sigma=0.154pp) | PASS |
| legendary | 5.500% | 5.498% | -0.002 pp (4sigma=0.091pp) | PASS |
| mythic | 1.500% | 1.491% | -0.009 pp (4sigma=0.049pp) | PASS |
| secret | 0.00200% | 0.00230% | n/a (too rare for a tight bound at this N) | info |
| golden bonus | 2.000% | 2.035% | PASS |

### Pity guarantee hit rate (target ~10% of players, N = 100000)

| Tier | guaranteeAfter | Measured hit rate | OK |
| --- | --- | --- | --- |
| basic | 459 | 9.96% | PASS |
| silver | 115 | 9.99% | PASS |
| gold | 33 | 9.93% | PASS |

## Merge: combinatorics and determinism

### Items required for N upgraded items

| Tier | Items for 1 | Items for 5 | Items for 10 | Items for 100 |
| --- | --- | --- | --- | --- |
| normal | 1 | 5 | 10 | 100 |
| gold | 3 | 15 | 30 | 300 |
| rainbow | 15 | 75 | 150 | 1500 |

Gold requires 3 normal items, rainbow requires 15 normal items -- PASS

### Determinism of applyToInventory

| Input counts | Result (1st call) | Result (2nd call) | OK |
| --- | --- | --- | --- |
| {15, 0, 0} | {0, 0, 1} | {0, 0, 1} | PASS |
| {100, 7, 2} | {1, 0, 10} | {1, 0, 10} | PASS |
| {0, 0, 0} | {0, 0, 0} | {0, 0, 0} | PASS |
| {1000000, 1000, 10} | {1, 3, 66876} | {1, 3, 66876} | PASS |

## Voyage: time-to-gate doubling across seas

### baseIncomePerSecond = 1

| Sea | Gate cost | Time to gate | Ratio to previous | OK |
| --- | --- | --- | --- | --- |
| 2. BananaIsles | 1000 | 16.7min | n/a (first gate) | PASS |
| 3. CoralReef | 10000 | 33.3min | 2.000000 | PASS |
| 4. SpiceIslands | 100000 | 1.1h | 2.000000 | PASS |
| 5. IronCliffs | 1000000 | 2.2h | 2.000000 | PASS |
| 6. EmeraldShore | 10000000 | 4.4h | 2.000000 | PASS |
| 7. FrozenSea | 100000000 | 8.9h | 2.000000 | PASS |
| 8. VolcanicArchipelago | 1000000000 | 17.8h | 2.000000 | PASS |
| 9. GhostWaters | 10000000000 | 35.6h | 2.000000 | PASS |
| 10. KrakensDen | 100000000000 | 71.1h | 2.000000 | PASS |

### baseIncomePerSecond = 10

| Sea | Gate cost | Time to gate | Ratio to previous | OK |
| --- | --- | --- | --- | --- |
| 2. BananaIsles | 1000 | 1.7min | n/a (first gate) | PASS |
| 3. CoralReef | 10000 | 3.3min | 2.000000 | PASS |
| 4. SpiceIslands | 100000 | 6.7min | 2.000000 | PASS |
| 5. IronCliffs | 1000000 | 13.3min | 2.000000 | PASS |
| 6. EmeraldShore | 10000000 | 26.7min | 2.000000 | PASS |
| 7. FrozenSea | 100000000 | 53.3min | 2.000000 | PASS |
| 8. VolcanicArchipelago | 1000000000 | 1.8h | 2.000000 | PASS |
| 9. GhostWaters | 10000000000 | 3.6h | 2.000000 | PASS |
| 10. KrakensDen | 100000000000 | 7.1h | 2.000000 | PASS |

### baseIncomePerSecond = 1234.5

| Sea | Gate cost | Time to gate | Ratio to previous | OK |
| --- | --- | --- | --- | --- |
| 2. BananaIsles | 1000 | 0.8s | n/a (first gate) | PASS |
| 3. CoralReef | 10000 | 1.6s | 2.000000 | PASS |
| 4. SpiceIslands | 100000 | 3.2s | 2.000000 | PASS |
| 5. IronCliffs | 1000000 | 6.5s | 2.000000 | PASS |
| 6. EmeraldShore | 10000000 | 13.0s | 2.000000 | PASS |
| 7. FrozenSea | 100000000 | 25.9s | 2.000000 | PASS |
| 8. VolcanicArchipelago | 1000000000 | 51.8s | 2.000000 | PASS |
| 9. GhostWaters | 10000000000 | 1.7min | 2.000000 | PASS |
| 10. KrakensDen | 100000000000 | 3.5min | 2.000000 | PASS |

## Voyage: chest pity guarantee

Sequences reaching voyage 30 without a natural silver-or-better chest (N = 100000):

| guaranteeAfter | Measured | Target | OK |
| --- | --- | --- | --- |
| 30 | 44.89% | 45% +/- 3pp | PASS |

## Reference player: time to each gate (SPEC_SYSTEMS §1)

Each row is the mean of 200 independent trajectories (a single seed
is dominated by chest-luck noise, especially in cheap early seas).
Three runs: (a) no purchases at all; (b) the GAME_DESIGN §13 ship-class
rule (CostCurve.upgradeCost: cost scales x10 per furthest sea, levels
reset each sea) -- this is the run SPEC_SYSTEMS §11's +/-20% criterion
is checked against; (c) comparison only, never tuned -- the disproven
flat variant (100 * 1.15^L) with levels carried across seas.

R0=170 (fleet's level-0 units/min, split across the reference fleet --
1 ship in sea 1, 2 staggered from sea 2, SPEC_SYSTEMS §1) and c0=10
were calibrated together against seas 1-2 ONLY, on two joint targets:
run (b) matches seas 1-2 of the T(n) table, AND run (b) cuts time by
~30-40% vs run (a)'s no-purchases baseline at every sea (a property of
the purchase model, checked everywhere, not just 1-2). Seas 3-9 are
the held-out check on the first target only.

Result: run (b) lands within +/-20% at all 9 gates and the cumulative-
to-sea-7 criterion (both the held-out seas 3-9 and the calibrated 1-2),
and cuts time by 33.1%-38.9% vs run (a) at every sea -- inside the
requested 30-40% band everywhere except sea 8 (33.1%, 0.9pp short).
The cargo model (R0, smoothed milestones) is still a temporary stand-in
pending stage 3 ship/plank/power content, which should replace R0 with
real data.

### (a) No purchases

| Sea -> gate | Target T(n), min | Measured, min | Delta | Cargo L | Speed L | units/min | Chest share | OK |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 4.8 | +59.6% | 0.0 | 0.0 | 168 | 15.1% | info |
| 2 -> 3 | 6 | 8.6 | +43.3% | 0.0 | 0.0 | 168 | 23.6% | info |
| 3 -> 4 | 12 | 19.3 | +60.5% | 0.0 | 0.0 | 170 | 16.0% | info |
| 4 -> 5 | 24 | 39.6 | +65.1% | 0.0 | 0.0 | 170 | 14.4% | info |
| 5 -> 6 | 48 | 82.2 | +71.2% | 0.0 | 0.0 | 170 | 12.7% | info |
| 6 -> 7 | 96 | 170.6 | +77.7% | 0.0 | 0.0 | 170 | 11.8% | info |
| 7 -> 8 | 192 | 353.6 | +84.1% | 0.0 | 0.0 | 170 | 10.9% | info |
| 8 -> 9 | 384 | 631.6 | +64.5% | 0.0 | 0.0 | 170 | 14.7% | info |
| 9 -> 10 | 768 | 1258.8 | +63.9% | 0.0 | 0.0 | 170 | 12.8% | info |
Cumulative time to sea 7: 325.1 min (target ~189 min) (info)

### (b) Ship-class rule (checked)

| Sea -> gate | Target T(n), min | Measured, min | Delta | Cargo L | Speed L | units/min | Chest share | OK |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 3.0 | +0.5% | 6.8 | 10.8 | 362 | 15.0% | PASS |
| 2 -> 3 | 6 | 5.4 | -9.6% | 6.9 | 10.7 | 366 | 20.5% | PASS |
| 3 -> 4 | 12 | 11.8 | -2.0% | 7.2 | 10.7 | 371 | 15.1% | PASS |
| 4 -> 5 | 24 | 24.8 | +3.3% | 7.2 | 10.7 | 371 | 14.6% | PASS |
| 5 -> 6 | 48 | 50.8 | +5.9% | 7.3 | 10.7 | 368 | 13.5% | PASS |
| 6 -> 7 | 96 | 108.6 | +13.1% | 7.4 | 10.7 | 366 | 15.0% | PASS |
| 7 -> 8 | 192 | 218.3 | +13.7% | 7.4 | 10.7 | 366 | 14.6% | PASS |
| 8 -> 9 | 384 | 422.5 | +10.0% | 7.5 | 10.9 | 379 | 13.3% | PASS |
| 9 -> 10 | 768 | 788.3 | +2.6% | 7.7 | 10.9 | 386 | 15.1% | PASS |
Cumulative time to sea 7: 204.4 min (target ~189 min) -- PASS

### (c) Disproven flat cost, persistent levels (comparison only)

| Sea -> gate | Target T(n), min | Measured, min | Delta | Cargo L | Speed L | units/min | Chest share | OK |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 4.8 | +60.7% | 0.0 | 0.0 | 168 | 14.8% | info |
| 2 -> 3 | 6 | 5.4 | -9.2% | 7.0 | 10.7 | 366 | 19.7% | info |
| 3 -> 4 | 12 | 4.7 | -61.2% | 23.5 | 23.8 | 942 | 13.7% | info |
| 4 -> 5 | 24 | 4.6 | -80.9% | 39.4 | 37.5 | 2108 | 11.8% | info |
| 5 -> 6 | 48 | 5.3 | -88.9% | 54.7 | 50.6 | 4106 | 14.3% | info |
| 6 -> 7 | 96 | 7.5 | -92.1% | 72.1 | 67.0 | 8088 | 11.4% | info |
| 7 -> 8 | 192 | 12.7 | -93.4% | 87.5 | 80.5 | 15079 | 8.7% | info |
| 8 -> 9 | 384 | 17.4 | -95.5% | 104.6 | 96.6 | 29978 | 26.0% | info |
| 9 -> 10 | 768 | 31.0 | -96.0% | 120.9 | 112.7 | 56429 | 49.3% | info |
Cumulative time to sea 7: 32.4 min (target ~189 min) (info)

## Market: crowding and resource switching (SPEC_SYSTEMS §11 sim 4)

### Selling the same resource repeatedly drives its price down

| Sale # | S after sale | price(S) |
| --- | --- | --- |
| 1 | 2000 | 0.9615 |
| 2 | 4000 | 0.9259 |
| 3 | 6000 | 0.8929 |
| 4 | 8000 | 0.8621 |
| 5 | 10000 | 0.8333 |
| 6 | 12000 | 0.8065 |
| 7 | 14000 | 0.7812 |
| 8 | 16000 | 0.7576 |
| 9 | 18000 | 0.7353 |
| 10 | 20000 | 0.7143 |

Price strictly fell on every sale -- PASS

### Switching resource beats continuing to sell the crowded one

After 10 sales, the crowded resource's price is 0.7143; a fresh resource's price is 1.0000 -- PASS (switching wins)

### Sharing one sea's market: how much the gate slows down

| Sea | Solo time, min | Shared time (8 players), min | Slowdown |
| --- | --- | --- | --- |
| 1 | 6.3 | 6.7 | 1.05x |
| 4 | 50.0 | 67.5 | 1.35x |
| 7 | 420.0 | 690.0 | 1.64x |

Sharing the market never speeds the gate up (>=1x) in every sampled sea -- PASS

## Sensitivity: +/-20% to K and to decay rate (SPEC_SYSTEMS §11 sim 5)

### Baseline (K=50000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 6.67 | (baseline) |
| 4 | 67.50 | (baseline) |
| 7 | 690.00 | (baseline) |

### K +20% (deeper market) (K=60000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 6.67 | +0.0% |
| 4 | 62.50 | -7.4% |
| 7 | 660.00 | -4.3% |

### K -20% (shallower market) (K=40000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 6.67 | +0.0% |
| 4 | 72.50 | +7.4% |
| 7 | 750.00 | +8.7% |

### Decay rate +20% (faster decay) (K=50000, decayPerMinute=0.94)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 6.67 | +0.0% |
| 4 | 65.00 | -3.7% |
| 7 | 690.00 | +0.0% |

### Decay rate -20% (slower decay) (K=50000, decayPerMinute=0.96)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 6.67 | +0.0% |
| 4 | 70.00 | +3.7% |
| 7 | 750.00 | +8.7% |

Direction check -- bigger K / faster decay never slower, smaller K / slower decay never faster: PASS
