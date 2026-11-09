# Stage 1 balance report

Generated 2026-11-09 04:35:22 by `lune run tools/sim/RunAll.luau`.

Verifies the SPEC_SYSTEMS §11 invariants: egg rarity shares and the pity
guarantee hit rate (OpenEggs), merge combinatorics (MergeChains), gate
time doubling (GateTiming), the chest pity guarantee (ChestPity), a
reference player's time to each gate (ReferencePlayer), market
crowding and resource-switching (MarketCrowding), and K/decay
sensitivity (Sensitivity), and an early estimate of the stage 2
first-minutes window (FtueEstimate). ReferencePlayer sails ship classes
(stage 3 part 1, with §11 sim 8: the class of every sea is needed);
it wears items and buys eggs (stage 3, commit D) -- see its own section.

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
Every run gets the seas' first-entry events (stage 3 plan, part 3,
decision 2): the gate marks one, it waits until 10:00 of play and
comes with a gate or a return, one per trigger (SeaEvents).

r = 84 units/min per ship at level 0, c0 = 10 (owner). k of each
class (seeds 444, tools/sim/CalibrateReference.luau): boat 1.00, sloop 1.08, brig 1.17, frigate 1.34, galleon 1.00, ship_of_the_line 0.74, flagship 0.50, future_9 0.50, future_10 0.50; the
class of sea 10 takes sea 9's k. The verdict is on seeds 222.
Owner's invariant: income in coins a minute right after each gate over right before, least over every gate and trajectory: x1.00 (>= 1) -- PASS. Counted without the first-entry events' boosts (the caravan would hide a broken route at gate 4); with them: x1.00 (info).
Sea 1 of the model (no levels until gate 2, no ftueBoost): median 10.3 min; the time to sea 7 with the scenario's sea 1 (3.02 min) instead: 187.9 min (info).
Run (b) at r = 86 (the stage 1 closest fit), same k and seeds: sea 2 -> 3 -0.5% mean / +1.8% median, sea 3 -> 4 -2.6% mean / +2.3% median (info).
First-entry events (info): the caravan's coins over the coins boost, median 3.1% (p10 .. p90 1.8 .. 3.6%) of G(5); the northern lights' expected extra value on the fleet's next 3 departures, median 1.6% (p10 .. p90 0.6 .. 2.6%) of G(8) -- those departures bring a mutation with it in 13.2% of cases, without it 6.7% (+6.4 pp). Run (b) without the events at the same k: seas 3-7 14.2 / 27.8 / 55.1 / 114.0 / 194.3 min (with them 12.4 / 23.9 / 48.7 / 97.8 / 185.3); to sea 7 228.5 min (with them 195.3).
Level purchases cut time by 30.0%-71.7% vs run (a) over seas 2-9.
p10 .. p90 width in points of the target, (b) vs stage 1: 2: 42.3 (stage 1 38.3), 3: 57.6 (stage 1 51.7), 4: 55.6 (stage 1 49.6), 5: 55.3 (stage 1 59.0), 6: 67.4 (stage 1 65.8), 7: 74.0 (stage 1 52.1), 8: 67.8 (stage 1 59.7), 9: 63.0 (stage 1 38.5).
Wider than stage 1: seas 2, 3, 4, 6, 7, 8, 9 -- the criterion is the median, p10 .. p90 is for information (SPEC_SYSTEMS §11 sim 3, stage 2 edit 10); see run (d) for the events' share; what is left in (d) is the finds' luck (the eggs' section).
The reference wears items and buys the furthest sea's basic egg (commit D): chest, gift and bought eggs open, their finds are merged and worn, never sold; the chest share counts the chests' coins only.

### (a) No level purchases (rebuilds still bought)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.7 | +223.3% | 10.0 | +233.3% | 6.3 .. 11.7 | 0.0 | 0.0 | 84 | 12.1% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 9.5 | +58.5% | 9.8 | +62.5% | 6.8 .. 11.4 | 0.0 | 0.0 | 171 | 12.2% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 17.0 | +42.0% | 18.0 | +50.0% | 10.8 .. 22.0 | 0.0 | 0.0 | 183 | 13.1% | 4.5% | 100% | 0.0 | info |
| 4 -> 5 | 24 | 39.6 | +64.9% | 40.7 | +69.8% | 29.1 .. 49.0 | 0.0 | 0.0 | 173 | 9.9% | 0.9% | 100% | 2.0 | info |
| 5 -> 6 | 48 | 66.8 | +39.2% | 70.8 | +47.5% | 51.0 .. 82.9 | 0.0 | 0.0 | 203 | 13.1% | 4.6% | 100% | 0.2 | info |
| 6 -> 7 | 96 | 167.8 | +74.8% | 183.0 | +90.6% | 113.0 .. 211.0 | 0.0 | 0.0 | 152 | 9.8% | 9.9% | 100% | 4.2 | info |
| 7 -> 8 | 192 | 482.8 | +151.5% | 494.0 | +157.3% | 333.4 .. 611.0 | 0.0 | 0.0 | 106 | 13.2% | 0.0% | 100% | 46.9 | info |
| 8 -> 9 | 384 | 1260.9 | +228.4% | 1300.1 | +238.6% | 944.4 .. 1523.0 | 0.0 | 0.0 | 82 | 12.9% | 0.0% | 100% | 108.2 | info |
| 9 -> 10 | 768 | 2416.8 | +214.7% | 2484.6 | +223.5% | 1803.7 .. 2940.7 | 0.0 | 0.0 | 85 | 13.7% | 0.0% | 100% | 254.9 | info |
Cumulative time to sea 7: mean 310.4 min, median 316.5 (p10 .. p90 255.6 .. 364.0) (target ~189 min) (info)

### (b) The game: levels per class, rebuilds, routes (checked)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.6 | +221.4% | 10.3 | +244.4% | 5.7 .. 11.7 | 0.0 | 0.0 | 84 | 12.2% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 6.1 | +1.6% | 6.2 | +3.5% | 4.7 .. 7.2 | 7.0 | 10.9 | 364 | 11.6% | 0.0% | 0% | -- | PASS |
| 3 -> 4 | 12 | 11.9 | -0.9% | 12.4 | +3.2% | 7.8 .. 14.8 | 7.0 | 10.8 | 364 | 10.2% | 3.4% | 100% | 0.0 | PASS |
| 4 -> 5 | 24 | 23.5 | -2.0% | 23.9 | -0.3% | 16.2 .. 29.6 | 7.2 | 10.9 | 389 | 12.7% | 2.1% | 100% | 0.9 | PASS |
| 5 -> 6 | 48 | 46.8 | -2.5% | 48.7 | +1.4% | 32.2 .. 58.8 | 7.6 | 10.8 | 432 | 11.8% | 3.2% | 100% | 0.0 | PASS |
| 6 -> 7 | 96 | 97.0 | +1.0% | 97.8 | +1.9% | 64.4 .. 129.1 | 7.7 | 10.8 | 458 | 15.3% | 5.9% | 98% | 3.9 | PASS |
| 7 -> 8 | 192 | 187.3 | -2.4% | 185.3 | -3.5% | 113.1 .. 255.1 | 7.7 | 10.7 | 453 | 15.5% | 0.0% | 100% | 15.5 | PASS |
| 8 -> 9 | 384 | 364.3 | -5.1% | 363.8 | -5.3% | 224.2 .. 484.5 | 7.8 | 10.9 | 458 | 14.4% | 0.0% | 100% | 22.1 | PASS |
| 9 -> 10 | 768 | 683.3 | -11.0% | 678.4 | -11.7% | 451.1 .. 934.7 | 8.0 | 11.0 | 483 | 15.6% | 0.0% | 100% | 43.6 | PASS |
Cumulative time to sea 7: mean 194.9 min, median 195.3 (p10 .. p90 161.4 .. 227.1) (target ~189 min) -- by the median: PASS

### (c) Disproven flat cost, one level table (comparison only)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.6 | +218.9% | 10.0 | +233.3% | 6.3 .. 11.7 | 0.0 | 0.0 | 84 | 12.2% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 5.9 | -2.1% | 6.1 | +2.5% | 4.1 .. 7.1 | 6.9 | 10.9 | 360 | 12.6% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 4.7 | -60.6% | 5.0 | -58.3% | 3.1 .. 6.2 | 23.0 | 23.6 | 841 | 14.2% | 3.4% | 96% | 0.0 | info |
| 4 -> 5 | 24 | 3.4 | -85.7% | 3.5 | -85.3% | 2.2 .. 4.1 | 38.7 | 36.9 | 1806 | 7.6% | 35.5% | 100% | 0.2 | info |
| 5 -> 6 | 48 | 5.1 | -89.4% | 5.4 | -88.8% | 3.4 .. 6.2 | 55.7 | 51.4 | 5035 | 8.2% | 3.1% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 6.7 | -93.0% | 6.9 | -92.8% | 4.3 .. 8.7 | 72.5 | 66.6 | 9656 | 10.5% | 6.0% | 100% | 0.0 | info |
| 7 -> 8 | 192 | 10.8 | -94.4% | 10.5 | -94.5% | 5.5 .. 16.4 | 88.0 | 80.9 | 13605 | 12.3% | 0.0% | 94% | 1.2 | info |
| 8 -> 9 | 384 | 20.6 | -94.6% | 19.6 | -94.9% | 6.2 .. 38.2 | 104.5 | 97.4 | 21291 | 24.7% | 0.0% | 92% | 5.2 | info |
| 9 -> 10 | 768 | 34.4 | -95.5% | 30.1 | -96.1% | 9.6 .. 66.0 | 121.5 | 113.0 | 43023 | 45.4% | 0.0% | 94% | 7.9 | info |
Cumulative time to sea 7: mean 35.4 min, median 36.0 (p10 .. p90 29.9 .. 39.9) (target ~189 min) (info)

### (d) Run (b) without voyage events (the events' share of the spread)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 12.3 | +311.1% | 12.3 | +311.1% | 12.3 .. 12.3 | 0.0 | 0.0 | 84 | 0.0% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 7.5 | +24.3% | 7.6 | +27.3% | 7.2 .. 7.6 | 7.1 | 11.0 | 378 | 0.0% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 15.6 | +29.9% | 16.0 | +33.3% | 14.9 .. 16.0 | 7.1 | 11.0 | 352 | 0.0% | 3.5% | 100% | 0.0 | info |
| 4 -> 5 | 24 | 32.0 | +33.3% | 31.7 | +32.0% | 28.5 .. 36.4 | 7.6 | 11.0 | 376 | 0.0% | 2.2% | 100% | 1.0 | info |
| 5 -> 6 | 48 | 61.3 | +27.8% | 62.0 | +29.1% | 54.6 .. 67.6 | 7.9 | 11.0 | 432 | 0.0% | 3.2% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 127.7 | +33.1% | 129.5 | +34.9% | 95.1 .. 156.7 | 8.0 | 11.0 | 451 | 0.0% | 6.0% | 100% | 16.6 | info |
| 7 -> 8 | 192 | 251.6 | +31.1% | 251.1 | +30.8% | 185.7 .. 329.2 | 8.0 | 11.0 | 453 | 0.0% | 0.0% | 100% | 30.1 | info |
| 8 -> 9 | 384 | 474.6 | +23.6% | 480.2 | +25.1% | 336.8 .. 598.1 | 8.0 | 11.0 | 456 | 0.0% | 0.0% | 100% | 26.3 | info |
| 9 -> 10 | 768 | 955.3 | +24.4% | 971.0 | +26.4% | 682.0 .. 1215.2 | 8.0 | 11.0 | 473 | 0.0% | 0.0% | 100% | 57.7 | info |
Cumulative time to sea 7: mean 256.4 min, median 258.7 (p10 .. p90 219.4 .. 289.8) (target ~189 min) (info)

### The reference buys eggs (commit D, info)

SPEC_SYSTEMS §1: an egg is bought when it brings the gate nearer, by its expected gain (the pool by the rarity shares at the player's luck, each find where «Надеть» would put it). Finds are merged and worn, never sold; chest and gift eggs open too.

| Sea | Eggs bought, median | Eggs opened (bought, chests, gifts), median (p10 .. p90) | Coins on eggs / (levels + classes + eggs), median | Eggs the main purchase | Worn items' share of income at the gate, median |
| --- | --- | --- | --- | --- | --- |
| 2 | 0 | 1 (0 .. 2) | 0% | 0 of 200 | 3% |
| 3 | 0 | 1 (0 .. 2) | 0% | 0 of 200 | 3% |
| 4 | 0 | 0 (0 .. 3) | 0% | 0 of 200 | 4% |
| 5 | 14 | 15 (2 .. 32) | 19% | 1 of 200 | 17% |
| 6 | 87 | 87 (55 .. 122) | 42% | 29 of 200 | 55% |
| 7 | 34 | 35 (0 .. 201) | 13% | 12 of 200 | 63% |
| 8 | 0 | 1 (0 .. 3) | 0% | 0 of 200 | 65% |
| 9 | 0 | 2 (0 .. 3) | 0% | 0 of 200 | 65% |

Over the launch's seas 2-7, eggs take a median 17% of the coins spent on purchases.
Model check: hold copies «Надеть» or a merge would still take at a gate, over all 200 trajectories: 0 -- PASS.
p10 .. p90 width by sea, min, run (b) / run (d) without voyage events -- the rest of (d) is the finds' luck: 2: 3 / 0; 3: 7 / 1; 4: 13 / 8; 5: 27 / 13; 6: 65 / 62; 7: 142 / 144; 8: 260 / 261; 9: 484 / 533.

### §11 sim 8: the class of every sea is needed

| Variant | Sea | Median, min (variant) | Median, min (reference) | Not faster | OK |
| --- | --- | --- | --- | --- | --- |
| never rebuilds (50 trajectories, stopped at 3000 min of play; "never": most did not get there) | 3-9 | 3: 33.9 vs 12.4; 4: 233.0 vs 23.9; 5: 1023.8 vs 48.7; 6: never vs 97.8; 7: never vs 185.3; 8: never vs 363.8; 9: never vs 678.4 | (after "vs") | yes | PASS |
| skips the sloop (sea 3) | 3 | 32.6 | 12.4 | yes | PASS |
| skips the brig (sea 4) | 4 | 63.8 | 23.9 | yes | PASS |
| skips the frigate (sea 5) | 5 | 120.1 | 48.7 | yes | PASS |
| skips the galleon (sea 6) | 6 | 169.1 | 97.8 | yes | PASS |
| skips the ship_of_the_line (sea 7) | 7 | 314.5 | 185.3 | yes | PASS |
| skips the flagship (sea 8) | 8 | 705.1 | 363.8 | yes | PASS |
| skips the future_9 (sea 9) | 9 | 1806.9 | 678.4 | yes | PASS |

### §11 sim 7: the reference with gifts for play time (info)

SPEC_ENGAGEMENT §3.1, one day: 12 gifts in the first 120 minutes of play, each at its minute; M of the furthest sea at the moment; eggs open and their finds are worn (commit D), luck x2 acts on the rolls, the gold chest rolls with V = 10 M on its own generator. A player who crosses 00:00 UTC without a break gets a second set within the first 240 minutes: not modelled, so the gain is understated for them. Gifts stop at minute 120; later seas only carry the shift.

| Sea -> gate | Median without gifts (p10 .. p90), min | With gifts | Gifts from 10:00 |
| --- | --- | --- | --- |
| 1 -> 2 (info) | 10.3 (5.7 .. 11.7) | 2.0 (2.0 .. 2.0) | 10.3 (5.7 .. 11.7) |
| 2 -> 3 | 6.2 (4.7 .. 7.2) | 6.1 (3.8 .. 7.0) | 6.2 (4.7 .. 7.2) |
| 3 -> 4 | 12.4 (7.8 .. 14.8) | 8.1 (5.7 .. 10.9) | 9.1 (6.5 .. 10.2) |
| 4 -> 5 | 23.9 (16.2 .. 29.6) | 18.3 (13.0 .. 21.1) | 18.0 (12.7 .. 20.3) |
| 5 -> 6 | 48.7 (32.2 .. 58.8) | 43.5 (30.7 .. 48.6) | 41.8 (26.0 .. 53.0) |
| 6 -> 7 | 97.8 (64.4 .. 129.1) | 55.2 (40.0 .. 102.0) | 57.7 (40.0 .. 82.8) |

Seas 2-6 (gate 2 to gate 7), paired on seeds 222: with gifts 56.3 min faster (p10 .. p90 -4.4 .. 93.4), 200 pairs; gifts from 10:00 55.8 min faster (p10 .. p90 6.6 .. 92.9), 200 pairs. Sea 1 is info: the reference lasts 10.3 min there without ftueBoost against the scenario's 3:01, and gift 1 (3 M(1) = 999.9) almost pays gate 2.
Time to sea 7 (info): 195.3 min without gifts, 126.0 with them, 137.6 with gifts from 10:00 (medians).
Gifts' coins as a share of a sea's income, median (their eggs, items and luck bring no coins: their finds are worn): 1: 87.7% (200 trajectories); 2: 0.0% (190 trajectories); 3: 35.6% (199 trajectories); 4: 35.8% (199 trajectories); 5: 28.3% (200 trajectories); 6: 23.1% (200 trajectories); 7: 2.4% (40 trajectories).
The gold chest of gift 12 (its coins x2 boost counted as the sales' extra coins; came in sea 6: 174, sea 7: 26): median 61.8 M of its sea (p10 .. p90 0.0 .. 152.5 M); in sea 6, median 68% of G(7) (p10 .. p90 0 .. 162%; a boost's coins after gate 7 included); 78% of all gifts' coins (median of trajectories).
The paired difference also carries voyage-event noise (gifts change the timing, so the draws diverge); the gifts' own spread, without voyage events (against run (d)): 75.9 min faster (p10 .. p90 30.7 .. 138.2), 200 pairs.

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
| 4 | shared | 45.0 | 60.0 | 1.33x |
| 7 | shared | 570.0 | 840.0 | 1.47x |

Sharing the market never speeds the gate up (>=1x) in every sampled sea, and an own market is exactly 1.00x -- PASS

## Sensitivity: +/-20% to K and to decay rate (SPEC_SYSTEMS §11 sim 5)

### Baseline (K=50000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | (baseline) |
| 4 | 60.00 | (baseline) |
| 7 | 840.00 | (baseline) |

### K +20% (deeper market) (K=60000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 12.67 | -2.6% |
| 4 | 57.50 | -4.2% |
| 7 | 810.00 | -3.6% |

### K -20% (shallower market) (K=40000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 65.00 | +8.3% |
| 7 | 900.00 | +7.1% |

### Decay rate +20% (faster decay) (K=50000, decayPerMinute=0.94)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 57.50 | -4.2% |
| 7 | 840.00 | +0.0% |

### Decay rate -20% (slower decay) (K=50000, decayPerMinute=0.96)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 62.50 | +4.2% |
| 7 | 900.00 | +7.1% |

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
