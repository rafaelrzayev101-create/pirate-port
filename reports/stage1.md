# Stage 1 balance report

Generated 2026-11-08 20:34:30 by `lune run tools/sim/RunAll.luau`.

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
Every run gets the seas' first-entry events (stage 3 plan, part 3,
decision 2): the gate marks one, it waits until 10:00 of play and
comes with a gate or a return, one per trigger (SeaEvents).

r = 84 units/min per ship at level 0, c0 = 10 (owner). k of each
class (seeds 444, tools/sim/CalibrateReference.luau): boat 1.00, sloop 1.09, brig 1.25, frigate 1.46, galleon 2.37, ship_of_the_line 1.99, flagship 1.55, future_9 1.37, future_10 1.37; the
class of sea 10 takes sea 9's k. The verdict is on seeds 222.
Owner's invariant: income in coins a minute right after each gate over right before, least over every gate and trajectory: x1.00 (>= 1) -- PASS. Counted without the first-entry events' boosts (the caravan would hide a broken route at gate 4); with them: x1.00 (info).
Sea 1 of the model (no levels until gate 2, no ftueBoost): median 9.3 min; the time to sea 7 with the scenario's sea 1 (3.02 min) instead: 181.2 min (info).
Run (b) at r = 86 (the stage 1 closest fit), same k and seeds: sea 2 -> 3 -8.8% mean / -3.3% median, sea 3 -> 4 -3.6% mean / +0.8% median (info).
First-entry events (info): the caravan's coins over the coins boost, median 3.1% (p10 .. p90 1.5 .. 3.2%) of G(5). Run (b) without the events at the same k: sea 3 14.2, sea 4 26.6, sea 5 53.5 min (with them 12.5, 24.3, 45.7); to sea 7 200.5 min (with them 187.5).
Northern lights of sea 7 (owner's question 6; not in the game yet): mutation chances x2 from gate 7, the expected extra value of the departures it covers -- 30 min: 3.1% (p10 .. p90 3.1 .. 5.0%) of G(8), sea 7 median 191.1 min; 60 min: 4.2% (p10 .. p90 3.8 .. 8.4%) of G(8), sea 7 median 192.1 min; without it sea 7's median is 193.4 min (info).
Level purchases cut time by 23.3%-37.6% vs run (a) over seas 2-9.
p10 .. p90 width in points of the target, (b) vs stage 1: 2: 43.4 (stage 1 38.3), 3: 51.4 (stage 1 51.7), 4: 52.8 (stage 1 49.6), 5: 44.8 (stage 1 59.0), 6: 39.2 (stage 1 65.8), 7: 50.9 (stage 1 52.1), 8: 45.8 (stage 1 59.7), 9: 35.7 (stage 1 38.5).
Wider than stage 1: seas 2, 4 -- the criterion is the median, p10 .. p90 is for information (SPEC_SYSTEMS §11 sim 3, stage 2 edit 10); see run (d) for the events' share.
Eggs from chests count as coins at the egg's price; the reference buys no eggs or items before stage 3 part 2.

### (a) No level purchases (rebuilds still bought)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 8.4 | +179.3% | 9.3 | +211.1% | 5.3 .. 10.3 | 0.0 | 0.0 | 84 | 28.0% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 8.7 | +44.7% | 9.0 | +50.0% | 5.2 .. 10.5 | 0.0 | 0.0 | 164 | 19.9% | 3.1% | 0% | -- | info |
| 3 -> 4 | 12 | 17.3 | +43.9% | 18.0 | +50.0% | 12.0 .. 22.0 | 0.0 | 0.0 | 174 | 14.0% | 4.5% | 100% | 0.0 | info |
| 4 -> 5 | 24 | 38.4 | +60.0% | 39.2 | +63.5% | 27.8 .. 48.0 | 0.0 | 0.0 | 167 | 13.1% | 0.7% | 100% | 2.0 | info |
| 5 -> 6 | 48 | 65.8 | +37.1% | 74.0 | +54.2% | 44.2 .. 78.8 | 0.0 | 0.0 | 204 | 11.6% | 4.7% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 118.6 | +23.6% | 124.8 | +29.9% | 80.8 .. 139.0 | 0.0 | 0.0 | 247 | 10.9% | 0.0% | 100% | 19.0 | info |
| 7 -> 8 | 192 | 245.4 | +27.8% | 269.0 | +40.1% | 156.0 .. 295.0 | 0.0 | 0.0 | 216 | 16.5% | 0.0% | 100% | 29.0 | info |
| 8 -> 9 | 384 | 535.2 | +39.4% | 549.8 | +43.2% | 378.0 .. 656.2 | 0.0 | 0.0 | 200 | 11.8% | 0.0% | 100% | 53.0 | info |
| 9 -> 10 | 768 | 1110.2 | +44.6% | 1150.2 | +49.8% | 841.0 .. 1328.2 | 0.0 | 0.0 | 192 | 14.7% | 0.0% | 100% | 114.0 | info |
Cumulative time to sea 7: mean 257.2 min, median 262.6 (p10 .. p90 215.0 .. 290.2) (target ~189 min) (info)

### (b) The game: levels per class, rebuilds, routes (checked)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 8.4 | +181.6% | 9.3 | +211.1% | 5.0 .. 10.7 | 0.0 | 0.0 | 84 | 26.7% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 5.6 | -6.9% | 5.8 | -2.6% | 4.0 .. 6.6 | 6.7 | 10.8 | 354 | 17.4% | 2.2% | 0% | -- | PASS |
| 3 -> 4 | 12 | 11.9 | -1.2% | 12.5 | +4.2% | 8.4 .. 14.6 | 6.8 | 10.7 | 340 | 13.6% | 3.5% | 99% | 0.0 | PASS |
| 4 -> 5 | 24 | 24.0 | -0.2% | 24.3 | +1.3% | 16.4 .. 29.1 | 7.2 | 10.8 | 374 | 12.0% | 2.0% | 100% | 1.0 | PASS |
| 5 -> 6 | 48 | 44.6 | -7.1% | 45.7 | -4.7% | 33.6 .. 55.1 | 7.6 | 10.8 | 396 | 14.7% | 3.4% | 100% | 0.0 | PASS |
| 6 -> 7 | 96 | 91.0 | -5.2% | 94.5 | -1.6% | 68.7 .. 106.4 | 7.8 | 10.8 | 447 | 14.8% | 0.0% | 100% | 6.5 | PASS |
| 7 -> 8 | 192 | 182.8 | -4.8% | 193.4 | +0.7% | 124.0 .. 221.8 | 7.7 | 10.7 | 411 | 15.6% | 0.0% | 98% | 12.3 | PASS |
| 8 -> 9 | 384 | 369.6 | -3.7% | 382.8 | -0.3% | 275.7 .. 451.6 | 7.8 | 10.8 | 393 | 16.0% | 0.0% | 100% | 25.7 | PASS |
| 9 -> 10 | 768 | 766.6 | -0.2% | 788.1 | +2.6% | 622.4 .. 896.8 | 7.9 | 10.9 | 394 | 15.7% | 0.0% | 98% | 53.1 | PASS |
Cumulative time to sea 7: mean 185.4 min, median 187.5 (p10 .. p90 160.1 .. 208.8) (target ~189 min) -- by the median: PASS

### (c) Disproven flat cost, one level table (comparison only)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 8.5 | +183.7% | 9.3 | +211.1% | 5.0 .. 10.7 | 0.0 | 0.0 | 84 | 23.8% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 5.5 | -8.5% | 5.8 | -2.5% | 3.8 .. 6.6 | 6.8 | 10.8 | 351 | 18.3% | 2.2% | 0% | -- | info |
| 3 -> 4 | 12 | 5.0 | -58.4% | 5.2 | -56.8% | 3.3 .. 6.2 | 23.7 | 23.8 | 833 | 12.8% | 3.4% | 99% | 0.0 | info |
| 4 -> 5 | 24 | 3.5 | -85.6% | 3.6 | -84.8% | 2.3 .. 4.1 | 38.9 | 37.0 | 1765 | 6.7% | 36.0% | 100% | 0.3 | info |
| 5 -> 6 | 48 | 4.8 | -89.9% | 5.3 | -89.1% | 3.2 .. 5.9 | 54.9 | 50.8 | 4411 | 11.7% | 3.4% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 6.8 | -92.9% | 7.4 | -92.3% | 5.3 .. 7.6 | 70.2 | 64.7 | 8024 | 7.7% | 0.0% | 100% | 0.5 | info |
| 7 -> 8 | 192 | 11.6 | -94.0% | 12.4 | -93.5% | 8.8 .. 13.5 | 88.2 | 81.1 | 10861 | 10.5% | 0.0% | 98% | 1.9 | info |
| 8 -> 9 | 384 | 27.6 | -92.8% | 26.5 | -93.1% | 11.7 .. 43.4 | 104.7 | 98.0 | 13015 | 25.3% | 0.0% | 86% | 16.3 | info |
| 9 -> 10 | 768 | 42.6 | -94.5% | 38.1 | -95.0% | 14.8 .. 77.2 | 121.0 | 113.1 | 34183 | 45.8% | 0.0% | 93% | 10.7 | info |
Cumulative time to sea 7: mean 34.1 min, median 34.6 (p10 .. p90 29.1 .. 37.9) (target ~189 min) (info)

### (d) Run (b) without voyage events (the events' share of the spread)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 12.3 | +311.1% | 12.3 | +311.1% | 12.3 .. 12.3 | 0.0 | 0.0 | 84 | 0.0% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 7.3 | +22.4% | 7.3 | +22.4% | 7.3 .. 7.3 | 7.0 | 11.0 | 370 | 0.0% | 2.5% | 0% | -- | info |
| 3 -> 4 | 12 | 15.7 | +31.2% | 15.7 | +31.2% | 15.7 .. 15.7 | 7.0 | 11.0 | 344 | 0.0% | 3.6% | 100% | 0.0 | info |
| 4 -> 5 | 24 | 30.9 | +28.9% | 30.9 | +28.9% | 30.9 .. 30.9 | 8.0 | 11.0 | 386 | 0.0% | 2.1% | 100% | 1.0 | info |
| 5 -> 6 | 48 | 55.1 | +14.7% | 55.1 | +14.7% | 55.1 .. 55.1 | 8.0 | 11.0 | 434 | 0.0% | 3.5% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 109.2 | +13.8% | 109.2 | +13.8% | 109.2 .. 109.2 | 8.0 | 11.0 | 470 | 0.0% | 0.0% | 100% | 9.4 | info |
| 7 -> 8 | 192 | 230.3 | +19.9% | 230.3 | +19.9% | 230.3 .. 230.3 | 8.0 | 11.0 | 419 | 0.0% | 0.0% | 100% | 24.6 | info |
| 8 -> 9 | 384 | 478.5 | +24.6% | 478.5 | +24.6% | 478.5 .. 478.5 | 8.0 | 11.0 | 407 | 0.0% | 0.0% | 100% | 28.6 | info |
| 9 -> 10 | 768 | 1010.9 | +31.6% | 1010.9 | +31.6% | 1010.9 .. 1010.9 | 8.0 | 11.0 | 401 | 0.0% | 0.0% | 100% | 73.6 | info |
Cumulative time to sea 7: mean 230.6 min, median 230.6 (p10 .. p90 230.6 .. 230.6) (target ~189 min) (info)

### §11 sim 8: the class of every sea is needed

| Variant | Sea | Median, min (variant) | Median, min (reference) | Not faster | OK |
| --- | --- | --- | --- | --- | --- |
| never rebuilds (stopped at 3000 min of play; "never": most trajectories did not get there) | 3-9 | 3: 33.1 vs 12.5; 4: 334.6 vs 24.3; 5: never vs 45.7; 6: never vs 94.5; 7: never vs 193.4; 8: never vs 382.8; 9: never vs 788.1 | (after "vs") | yes | PASS |
| skips the sloop (sea 3) | 3 | 33.1 | 12.5 | yes | PASS |
| skips the brig (sea 4) | 4 | 68.6 | 24.3 | yes | PASS |
| skips the frigate (sea 5) | 5 | 121.4 | 45.7 | yes | PASS |
| skips the galleon (sea 6) | 6 | 232.3 | 94.5 | yes | PASS |
| skips the ship_of_the_line (sea 7) | 7 | 321.7 | 193.4 | yes | PASS |
| skips the flagship (sea 8) | 8 | 736.9 | 382.8 | yes | PASS |
| skips the future_9 (sea 9) | 9 | 1782.9 | 788.1 | yes | PASS |

### §11 sim 7: the reference with gifts for play time (info)

SPEC_ENGAGEMENT §3.1, one day: 12 gifts in the first 120 minutes of play, each at its minute; M of the furthest sea at the moment; eggs count as coins at their price (an upper bound: selling the finds returns 19-31%), luck x2 has no effect (the reference buys no eggs), the gold chest rolls with V = 10 M on its own generator. A player who crosses 00:00 UTC without a break gets a second set within the first 240 minutes: not modelled, so the gain is understated for them. Gifts stop at minute 120; later seas only carry the shift.

| Sea -> gate | Median without gifts (p10 .. p90), min | With gifts | Gifts from 10:00 |
| --- | --- | --- | --- |
| 1 -> 2 (info) | 9.3 (5.0 .. 10.7) | 2.0 (2.0 .. 2.0) | 9.3 (5.0 .. 10.7) |
| 2 -> 3 | 5.8 (4.0 .. 6.6) | 5.7 (3.3 .. 6.4) | 5.8 (4.0 .. 6.6) |
| 3 -> 4 | 12.5 (8.4 .. 14.6) | 8.1 (5.8 .. 9.7) | 9.6 (6.7 .. 10.9) |
| 4 -> 5 | 24.3 (16.4 .. 29.1) | 17.6 (13.3 .. 19.6) | 18.0 (13.1 .. 19.9) |
| 5 -> 6 | 45.7 (33.6 .. 55.1) | 44.5 (30.4 .. 48.3) | 38.4 (23.8 .. 49.3) |
| 6 -> 7 | 94.5 (68.7 .. 106.4) | 53.3 (40.0 .. 79.2) | 59.5 (42.9 .. 72.7) |

Seas 2-6 (gate 2 to gate 7), paired on seeds 222: with gifts 56.1 min faster (p10 .. p90 12.9 .. 81.6), 200 pairs; gifts from 10:00 51.0 min faster (p10 .. p90 23.6 .. 73.4), 200 pairs. Sea 1 is info: the reference lasts 9.3 min there without ftueBoost against the scenario's 3:01, and gift 1 (3 M(1) = 999.9) almost pays gate 2.
Time to sea 7 (info): 187.5 min without gifts, 123.0 with them, 137.0 with gifts from 10:00 (medians).
Gifts' share of a sea's income, median: 1: 87.7% (196 trajectories); 2: 4.1% (189 trajectories); 3: 36.7% (200 trajectories); 4: 38.3% (200 trajectories); 5: 6.4% (200 trajectories); 6: 30.6% (200 trajectories); 7: 3.6% (49 trajectories).
The gold chest of gift 12 (its coins x2 boost counted as the sales' extra coins; came in sea 6: 173, sea 7: 27): median 65.9 M of its sea (p10 .. p90 3.3 .. 152.5 M); in sea 6, median 69% of G(7) (p10 .. p90 3 .. 159%; a boost's coins after gate 7 included); 69% of all gifts' value (median of trajectories).
The paired difference also carries voyage-event noise (gifts change the timing, so the draws diverge); the gifts' own spread, without voyage events (against run (d)): 68.1 min faster (p10 .. p90 44.5 .. 100.3), 200 pairs.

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
| 4 | shared | 40.0 | 57.5 | 1.44x |
| 7 | shared | 240.0 | 480.0 | 2.00x |

Sharing the market never speeds the gate up (>=1x) in every sampled sea, and an own market is exactly 1.00x -- PASS

## Sensitivity: +/-20% to K and to decay rate (SPEC_SYSTEMS §11 sim 5)

### Baseline (K=50000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | (baseline) |
| 4 | 57.50 | (baseline) |
| 7 | 480.00 | (baseline) |

### K +20% (deeper market) (K=60000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 12.67 | -2.6% |
| 4 | 52.50 | -8.7% |
| 7 | 450.00 | -6.2% |

### K -20% (shallower market) (K=40000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 62.50 | +8.7% |
| 7 | 570.00 | +18.8% |

### Decay rate +20% (faster decay) (K=50000, decayPerMinute=0.94)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 55.00 | -4.3% |
| 7 | 480.00 | +0.0% |

### Decay rate -20% (slower decay) (K=50000, decayPerMinute=0.96)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 60.00 | +4.3% |
| 7 | 540.00 | +12.5% |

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
