# Stage 1 balance report

Generated 2026-11-08 14:59:17 by `lune run tools/sim/RunAll.luau`.

Verifies the SPEC_SYSTEMS §11 invariants: egg rarity shares and the pity
guarantee hit rate (OpenEggs), merge combinatorics (MergeChains), gate
time doubling (GateTiming), the chest pity guarantee (ChestPity), a
reference player's time to each gate (ReferencePlayer), market
crowding and resource-switching (MarketCrowding), and K/decay
sensitivity (Sensitivity), and an early estimate of the stage 2
first-minutes window (FtueEstimate). ReferencePlayer sails ship classes
(stage 3 part 1, with §11 sim 8: the class of every sea is needed);
items and eggs join it with stage 3 part 2 -- see its own section.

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

Each row is over 200 independent trajectories: the mean, the median and
p10 .. p90; the +/-20% check uses the median. Median and percentiles:
the round(p * (n - 1)) + 1-th of the n sorted trajectories.

Ship classes (stage 3 plan, part 1): ships are simulated one by one,
each on its class's route (Ships.routeSea), cargo and voyage length by
the game's Ships functions, levels per class from the next departure,
the rebuild into the sea's class only at a ship's return (claim, sell,
rebuild, send). One boat in sea 1, the second boat from sea 2 at once.
Runs: (a) no level purchases (rebuilds still bought); (b) the game --
the run SPEC_SYSTEMS §11's +/-20% criterion is checked against, seas
2-9, sea 1 being the first-minutes scenario's (§11 sim 9); (c)
comparison only -- the disproven flat cost (100 * 1.15^L) with one
level table for every class; (d) run (b) without voyage events.

r = 84 units/min per ship at level 0, c0 = 10 (owner). k of each
class (seeds 444, tools/sim/CalibrateReference.luau): boat 1.00, sloop 1.26, brig 1.40, frigate 1.66, galleon 2.19, ship_of_the_line 2.05, flagship 1.47, future_9 1.41, future_10 1.41; the
class of sea 10 takes sea 9's k. The verdict is on seeds 222.
Owner's invariant: income in coins a minute right after each gate over right before, least over every gate and trajectory: x1.00 (>= 1) -- PASS.
Sea 1 of the model (no levels until gate 2, no ftueBoost): median 9.3 min; the time to sea 7 with the scenario's sea 1 (3.02 min) instead: 183.7 min (info).
Run (b) at r = 86 (the stage 1 closest fit), same k and seeds: sea 2 -> 3 -5.7% mean / -1.4% median, sea 3 -> 4 -1.1% mean / +2.9% median (info).
Level purchases cut time by 24.5%-35.7% vs run (a) over seas 2-9.
p10 .. p90 width in points of the target, (b) vs stage 1: 2: 45.1 (stage 1 38.3), 3: 43.5 (stage 1 51.7), 4: 55.7 (stage 1 49.6), 5: 49.6 (stage 1 59.0), 6: 44.5 (stage 1 65.8), 7: 52.2 (stage 1 52.1), 8: 51.6 (stage 1 59.7), 9: 35.8 (stage 1 38.5).
Wider than stage 1: seas 2, 4, 7 -- the criterion is the median, p10 .. p90 is for information (SPEC_SYSTEMS §11 sim 3, stage 2 edit 10); see run (d) for the events' share.
Eggs from chests count as coins at the egg's price; the reference buys no eggs or items before stage 3 part 2.

### (a) No level purchases (rebuilds still bought)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 8.4 | +179.3% | 9.3 | +211.1% | 5.3 .. 10.3 | 0.0 | 0.0 | 84 | 28.0% | 0% | -- | info |
| 2 -> 3 | 6 | 9.0 | +49.5% | 9.8 | +62.5% | 5.2 .. 11.2 | 0.0 | 0.0 | 164 | 20.6% | 0% | -- | info |
| 3 -> 4 | 12 | 18.0 | +50.1% | 18.5 | +54.2% | 12.5 .. 22.5 | 0.0 | 0.0 | 172 | 15.7% | 100% | 1.5 | info |
| 4 -> 5 | 24 | 36.4 | +51.7% | 39.0 | +62.5% | 26.0 .. 45.0 | 0.0 | 0.0 | 182 | 12.8% | 100% | 2.5 | info |
| 5 -> 6 | 48 | 68.4 | +42.5% | 71.0 | +47.9% | 46.2 .. 83.0 | 0.0 | 0.0 | 198 | 13.8% | 100% | 8.0 | info |
| 6 -> 7 | 96 | 123.4 | +28.5% | 133.0 | +38.5% | 81.8 .. 145.0 | 0.0 | 0.0 | 232 | 12.5% | 100% | 16.2 | info |
| 7 -> 8 | 192 | 248.3 | +29.3% | 273.0 | +42.2% | 162.0 .. 290.5 | 0.0 | 0.0 | 227 | 10.8% | 100% | 25.0 | info |
| 8 -> 9 | 384 | 554.4 | +44.4% | 575.8 | +49.9% | 404.0 .. 673.0 | 0.0 | 0.0 | 189 | 14.4% | 100% | 55.0 | info |
| 9 -> 10 | 768 | 1076.7 | +40.2% | 1134.0 | +47.7% | 791.2 .. 1282.2 | 0.0 | 0.0 | 194 | 15.3% | 100% | 119.8 | info |
Cumulative time to sea 7: mean 263.5 min, median 268.8 (p10 .. p90 221.3 .. 295.8) (target ~189 min) (info)

### (b) The game: levels per class, rebuilds, routes (checked)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 8.4 | +181.6% | 9.3 | +211.1% | 5.0 .. 10.7 | 0.0 | 0.0 | 84 | 26.7% | 0% | -- | info |
| 2 -> 3 | 6 | 5.8 | -3.7% | 6.1 | +1.2% | 4.1 .. 6.8 | 6.7 | 10.8 | 348 | 17.9% | 0% | -- | PASS |
| 3 -> 4 | 12 | 12.1 | +0.9% | 12.6 | +5.4% | 9.5 .. 14.7 | 6.6 | 10.7 | 345 | 14.3% | 99% | 0.7 | PASS |
| 4 -> 5 | 24 | 23.4 | -2.5% | 24.4 | +1.6% | 15.9 .. 29.3 | 7.3 | 10.8 | 369 | 14.4% | 100% | 1.2 | PASS |
| 5 -> 6 | 48 | 45.4 | -5.4% | 46.4 | -3.4% | 33.5 .. 57.3 | 7.5 | 10.7 | 388 | 17.7% | 100% | 2.4 | PASS |
| 6 -> 7 | 96 | 89.6 | -6.7% | 92.6 | -3.6% | 65.4 .. 108.2 | 7.7 | 10.8 | 428 | 13.7% | 98% | 5.7 | PASS |
| 7 -> 8 | 192 | 187.5 | -2.3% | 198.5 | +3.4% | 126.0 .. 226.3 | 7.7 | 10.7 | 414 | 16.0% | 98% | 11.6 | PASS |
| 8 -> 9 | 384 | 378.5 | -1.4% | 393.8 | +2.5% | 266.6 .. 464.6 | 7.9 | 10.8 | 377 | 16.0% | 100% | 25.6 | PASS |
| 9 -> 10 | 768 | 756.4 | -1.5% | 784.3 | +2.1% | 614.8 .. 889.7 | 7.8 | 10.9 | 402 | 15.5% | 100% | 53.1 | PASS |
Cumulative time to sea 7: mean 184.8 min, median 190.0 (p10 .. p90 152.9 .. 207.1) (target ~189 min) -- by the median: PASS

### (c) Disproven flat cost, one level table (comparison only)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 8.5 | +183.7% | 9.3 | +211.1% | 5.0 .. 10.7 | 0.0 | 0.0 | 84 | 23.8% | 0% | -- | info |
| 2 -> 3 | 6 | 5.7 | -5.6% | 6.0 | +0.4% | 3.9 .. 6.8 | 6.7 | 10.8 | 345 | 18.9% | 0% | -- | info |
| 3 -> 4 | 12 | 6.5 | -45.7% | 6.5 | -46.0% | 4.4 .. 8.7 | 23.3 | 23.7 | 680 | 12.2% | 99% | 2.0 | info |
| 4 -> 5 | 24 | 5.6 | -76.8% | 5.7 | -76.3% | 3.5 .. 7.2 | 39.8 | 37.7 | 1667 | 9.5% | 100% | 1.6 | info |
| 5 -> 6 | 48 | 5.2 | -89.2% | 5.4 | -88.7% | 3.3 .. 6.4 | 55.0 | 50.9 | 4475 | 9.0% | 100% | 1.0 | info |
| 6 -> 7 | 96 | 7.0 | -92.7% | 7.4 | -92.3% | 5.3 .. 8.7 | 70.7 | 65.2 | 7669 | 5.8% | 100% | 0.0 | info |
| 7 -> 8 | 192 | 11.5 | -94.0% | 12.2 | -93.7% | 8.7 .. 13.5 | 88.5 | 81.5 | 11179 | 9.5% | 100% | 1.2 | info |
| 8 -> 9 | 384 | 25.6 | -93.3% | 23.9 | -93.8% | 9.5 .. 43.0 | 104.4 | 97.6 | 11998 | 29.2% | 85% | 15.5 | info |
| 9 -> 10 | 768 | 42.8 | -94.4% | 40.0 | -94.8% | 15.1 .. 76.9 | 121.3 | 113.3 | 35803 | 42.0% | 96% | 10.8 | info |
Cumulative time to sea 7: mean 38.4 min, median 39.1 (p10 .. p90 31.9 .. 43.6) (target ~189 min) (info)

### (d) Run (b) without voyage events (the events' share of the spread)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 12.3 | +311.1% | 12.3 | +311.1% | 12.3 .. 12.3 | 0.0 | 0.0 | 84 | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 7.6 | +27.3% | 7.6 | +27.3% | 7.6 .. 7.6 | 7.0 | 11.0 | 365 | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 15.6 | +29.7% | 15.6 | +29.7% | 15.6 .. 15.6 | 7.0 | 11.0 | 355 | 0.0% | 100% | 1.1 | info |
| 4 -> 5 | 24 | 32.0 | +33.3% | 32.0 | +33.3% | 32.0 .. 32.0 | 7.0 | 11.0 | 369 | 0.0% | 100% | 1.9 | info |
| 5 -> 6 | 48 | 58.6 | +22.2% | 58.6 | +22.2% | 58.6 .. 58.6 | 8.0 | 11.0 | 420 | 0.0% | 100% | 2.4 | info |
| 6 -> 7 | 96 | 106.5 | +10.9% | 106.5 | +10.9% | 106.5 .. 106.5 | 8.0 | 11.0 | 478 | 0.0% | 100% | 5.7 | info |
| 7 -> 8 | 192 | 217.4 | +13.2% | 217.4 | +13.2% | 217.4 .. 217.4 | 8.0 | 11.0 | 480 | 0.0% | 100% | 9.3 | info |
| 8 -> 9 | 384 | 489.4 | +27.4% | 489.4 | +27.4% | 489.4 .. 489.4 | 8.0 | 11.0 | 398 | 0.0% | 100% | 42.4 | info |
| 9 -> 10 | 768 | 1004.0 | +30.7% | 1004.0 | +30.7% | 1004.0 .. 1004.0 | 8.0 | 11.0 | 408 | 0.0% | 100% | 72.7 | info |
Cumulative time to sea 7: mean 232.7 min, median 232.7 (p10 .. p90 232.7 .. 232.7) (target ~189 min) (info)

### §11 sim 8: the class of every sea is needed

| Variant | Sea | Median, min (variant) | Median, min (reference) | Not faster | OK |
| --- | --- | --- | --- | --- | --- |
| never rebuilds (stopped at 3000 min of play; "never": most trajectories did not get there) | 3-9 | 3: 35.0 vs 12.6; 4: 337.1 vs 24.4; 5: never vs 46.4; 6: never vs 92.6; 7: never vs 198.5; 8: never vs 393.8; 9: never vs 784.3 | (after "vs") | yes | PASS |
| skips the sloop (sea 3) | 3 | 35.0 | 12.6 | yes | PASS |
| skips the brig (sea 4) | 4 | 61.9 | 24.4 | yes | PASS |
| skips the frigate (sea 5) | 5 | 116.7 | 46.4 | yes | PASS |
| skips the galleon (sea 6) | 6 | 211.4 | 92.6 | yes | PASS |
| skips the ship_of_the_line (sea 7) | 7 | 343.3 | 198.5 | yes | PASS |
| skips the flagship (sea 8) | 8 | 722.8 | 393.8 | yes | PASS |
| skips the future_9 (sea 9) | 9 | 1875.8 | 784.3 | yes | PASS |

## Market: crowding and resource switching (SPEC_SYSTEMS §11 sim 4)

### Selling the same resource repeatedly drives its price down

Sea 2 (banana), the first shared market (marketScope "server").

| Sale # | S after sale | price(S) |
| --- | --- | --- |
| 1 | 2000 | 4.8077 |
| 2 | 4000 | 4.6296 |
| 3 | 6000 | 4.4643 |
| 4 | 8000 | 4.3103 |
| 5 | 10000 | 4.1667 |
| 6 | 12000 | 4.0323 |
| 7 | 14000 | 3.9062 |
| 8 | 16000 | 3.7879 |
| 9 | 18000 | 3.6765 |
| 10 | 20000 | 3.5714 |

Price strictly fell on every sale -- PASS

### Switching resource beats continuing to sell the crowded one

After 10 sales, the crowded resource's price is 3.5714; a fresh resource's price is 5.0000 -- PASS (switching wins)

### Sharing one sea's market: how much the gate slows down

| Sea | Market | Solo time, min | 8 players, min | Slowdown |
| --- | --- | --- | --- | --- |
| 1 | own per player | 12.3 | 12.3 | 1.00x |
| 2 | shared | 12.4 | 13.9 | 1.12x |
| 4 | shared | 37.5 | 52.5 | 1.40x |
| 7 | shared | 240.0 | 480.0 | 2.00x |

Sharing the market never speeds the gate up (>=1x) in every sampled sea, and an own market is exactly 1.00x -- PASS

## Sensitivity: +/-20% to K and to decay rate (SPEC_SYSTEMS §11 sim 5)

### Baseline (K=50000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | (baseline) |
| 4 | 52.50 | (baseline) |
| 7 | 480.00 | (baseline) |

### K +20% (deeper market) (K=60000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 12.67 | -2.6% |
| 4 | 50.00 | -4.8% |
| 7 | 450.00 | -6.2% |

### K -20% (shallower market) (K=40000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 57.50 | +9.5% |
| 7 | 540.00 | +12.5% |

### Decay rate +20% (faster decay) (K=50000, decayPerMinute=0.94)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 50.00 | -4.8% |
| 7 | 450.00 | -6.2% |

### Decay rate -20% (slower decay) (K=50000, decayPerMinute=0.96)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 55.00 | +4.8% |
| 7 | 510.00 | +6.2% |

Direction check -- bigger K / faster decay never slower, smaller K / slower decay never faster: PASS

## Early FTUE window estimate (stage 2)

Scripted first-minutes player on the calibrated r and c0, buying by
`tools/sim/FtuePolicy.luau`; a simplified model of the stage 2 rules
(cargo fixed at departure, warehouse 200, sale after the conveyor). The
scenario simulation (reports/stage2_ftue.md) repeats it on the game's own
modules. Checked column: the game now -- no departure events in the first
ten minutes and one scripted chest (config.ftue.quietEvents). The other
columns are the design before the owner's decision, when every departure
rolled its event: 300 seeds with real rolls (boost fitted on the median),
events at expected value (revenue x1.148, chest coins 0.177 V per voyage), and
no events at all.

Inputs: r = 84 units/min per ship, c0 = 10, board +25% cargo, board price = round(0.9 x first voyage revenue).
Timing: first send 5s, claim 1s after return, first sale 5s after claim (the server's), later sales 5s after claim, hint -> action 15s, gate 3s, crab fight 4s; dock 2 not before 4:00.0, crab not before 5:00.0.

| | The game now (checked) | Before: seeds median | Before: seeds p10 .. p90 | Before: expected value | No events | Target | OK |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ftueBoost | 4.17 | 4.20 | -- | 3.42 | 4.17 | < 5 | PASS |
| Board price | 105 | 106 | -- | 86 | 105 | ~0.9 x first voyage | info |
| Gate 2 | 3:01.0 | 3:01.0 | 1:58.0 .. 3:01.0 | 3:01.0 | 3:01.0 | 3:00 +/- 20s | PASS |
| Gate 3 | 8:54.2 | 8:33.2 | 7:07.8 .. 9:16.8 | 8:26.8 | 9:39.2 | 9:00 +/- 30s | PASS |
| Frozen list = re-derived (the game now) | identical | -- | -- | -- | -- | identical | PASS |

First voyage: 28 fish, 116.7 coins with the checked boost.
Timeline (the game now): board 0:46.0, gate 2 3:01.0, dock 2 4:00.0, crab chest 5:19.0, merge 5:34.0, boost ends 4:05.0, gate 3 8:54.2; levels at gate 3: cargo 6, speed 11.
Largest single voyage: 130 units (warehouse 200); claims that overflowed: 1.

Sea-2 purchase list, frozen: speed -> board_boat2 -> speed -> speed -> speed -> speed -> speed -> speed -> speed -> speed -> cargo -> cargo -> speed -> cargo -> cargo -> cargo -> cargo -> speed

Re-derived (the game now): speed @3:19.0 -> board_boat2 @4:05.0 -> speed @4:05.2 -> speed @4:05.5 -> speed @4:47.0 -> speed @4:47.2 -> speed @4:47.5 -> speed @4:47.8 -> speed @5:19.0 -> speed @5:19.2 -> cargo @5:19.5 -> cargo @5:19.8 -> speed @5:22.8 -> cargo @5:23.0 -> cargo @5:23.2 -> cargo @5:23.5 -> cargo @5:50.2 -> speed @5:50.5

Early FTUE estimate: PASS
