# Stage 1 balance report

Generated 2026-11-09 22:18:23 by `lune run tools/sim/RunAll.luau`.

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
class (seeds 444, tools/sim/CalibrateReference.luau): boat 1.00, sloop 1.08, brig 1.17, frigate 1.31, galleon 0.98, ship_of_the_line 0.94, flagship 0.48, future_9 0.50, future_10 0.50; the
class of sea 10 takes sea 9's k. k is fitted without the bosses of seas 2-7: a sea's
boss opens T(n) after its gate and pays 10 M(n), so a trajectory slower than T(n) gets
it before its gate -- a cap near T(n) a bisection with the bosses would sink k under
(commit E). The verdict is on seeds 222, with the bosses.
Owner's invariant: income in coins a minute right after each gate over right before, least over every gate and trajectory: x1.00 (>= 1) -- PASS. Counted without the first-entry events' boosts (the caravan would hide a broken route at gate 4); with them: x1.00 (info).
Sea 1 of the model (no levels until gate 2, no ftueBoost): median 10.3 min; the time to sea 7 with the scenario's sea 1 (3.02 min) instead: 169.5 min (info).
Run (b) at r = 86 (the stage 1 closest fit), same k and seeds: sea 2 -> 3 -0.5% mean / +1.8% median, sea 3 -> 4 -18.9% mean / -14.3% median (info).
First-entry events (info): the caravan's coins over the coins boost, median 2.8% (p10 .. p90 1.2 .. 3.6%) of G(5); the northern lights' expected extra value on the fleet's next 3 departures, median 1.7% (p10 .. p90 0.5 .. 2.4%) of G(8) -- those departures bring a mutation with it in 13.2% of cases, without it 6.7% (+6.4 pp). Run (b) without the events at the same k: seas 3-7 12.1 / 22.8 / 48.0 / 109.2 / 178.7 min (with them 10.2 / 20.5 / 42.8 / 90.3 / 185.7); to sea 7 202.3 min (with them 176.8).
Level purchases cut time by 32.6%-67.8% vs run (a) over seas 2-9.
p10 .. p90 width in points of the target, (b) vs stage 1: 2: 42.3 (stage 1 38.3), 3: 47.3 (stage 1 51.7), 4: 45.4 (stage 1 49.6), 5: 41.9 (stage 1 59.0), 6: 50.6 (stage 1 65.8), 7: 57.6 (stage 1 52.1), 8: 60.5 (stage 1 59.7), 9: 57.0 (stage 1 38.5).
Wider than stage 1: seas 2, 7, 8, 9 -- the criterion is the median, p10 .. p90 is for information (SPEC_SYSTEMS §11 sim 3, stage 2 edit 10); see run (d) for the events' share; what is left in (d) is the finds' luck (the eggs' section).
The reference wears items and buys the furthest sea's basic egg (commit D): chest, gift and bought eggs open, their finds are merged and worn, never sold; the chest share counts the chests' coins only.

### (a) No level purchases (rebuilds still bought)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.7 | +223.3% | 10.0 | +233.3% | 6.3 .. 11.7 | 0.0 | 0.0 | 84 | 12.1% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 9.0 | +50.7% | 9.0 | +50.0% | 6.8 .. 11.2 | 0.0 | 0.0 | 170 | 10.6% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 15.8 | +31.5% | 16.8 | +39.6% | 10.0 .. 20.0 | 0.0 | 0.0 | 184 | 12.4% | 4.6% | 100% | 0.0 | info |
| 4 -> 5 | 24 | 37.8 | +57.6% | 39.0 | +62.5% | 27.0 .. 46.9 | 0.0 | 0.0 | 175 | 10.3% | 0.9% | 100% | 2.0 | info |
| 5 -> 6 | 48 | 66.3 | +38.2% | 70.2 | +46.3% | 49.0 .. 81.0 | 0.0 | 0.0 | 205 | 14.0% | 4.6% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 161.7 | +68.4% | 165.7 | +72.6% | 107.1 .. 207.2 | 0.0 | 0.0 | 151 | 10.8% | 9.9% | 100% | 4.0 | info |
| 7 -> 8 | 192 | 393.6 | +105.0% | 406.0 | +111.5% | 282.0 .. 495.3 | 0.0 | 0.0 | 133 | 13.9% | 0.0% | 100% | 45.3 | info |
| 8 -> 9 | 384 | 1188.8 | +209.6% | 1218.6 | +217.3% | 923.1 .. 1453.8 | 0.0 | 0.0 | 85 | 12.6% | 0.0% | 100% | 88.9 | info |
| 9 -> 10 | 768 | 2194.3 | +185.7% | 2199.9 | +186.4% | 1713.1 .. 2621.6 | 0.0 | 0.0 | 93 | 13.9% | 0.0% | 100% | 239.6 | info |
Cumulative time to sea 7: mean 300.3 min, median 305.2 (p10 .. p90 246.7 .. 355.5) (target ~189 min) (info)

### (b) The game: levels per class, rebuilds, routes (checked)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.6 | +221.4% | 10.3 | +244.4% | 5.7 .. 11.7 | 0.0 | 0.0 | 84 | 12.2% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 6.1 | +1.6% | 6.2 | +3.5% | 4.7 .. 7.2 | 7.0 | 10.9 | 364 | 11.6% | 0.0% | 0% | -- | PASS |
| 3 -> 4 | 12 | 10.0 | -17.0% | 10.2 | -14.8% | 6.7 .. 12.4 | 7.2 | 10.8 | 391 | 9.0% | 3.2% | 100% | 0.0 | PASS |
| 4 -> 5 | 24 | 20.0 | -16.8% | 20.5 | -14.7% | 14.5 .. 25.3 | 7.2 | 10.8 | 436 | 12.0% | 1.8% | 100% | 0.6 | PASS |
| 5 -> 6 | 48 | 40.9 | -14.7% | 42.8 | -10.9% | 29.8 .. 50.0 | 7.7 | 10.9 | 477 | 11.9% | 3.2% | 100% | 0.0 | PASS |
| 6 -> 7 | 96 | 86.8 | -9.6% | 90.3 | -6.0% | 60.1 .. 108.7 | 7.7 | 10.8 | 455 | 13.5% | 6.4% | 100% | 0.2 | PASS |
| 7 -> 8 | 192 | 185.3 | -3.5% | 185.7 | -3.3% | 129.3 .. 239.9 | 7.6 | 10.7 | 451 | 16.0% | 0.0% | 99% | 16.3 | PASS |
| 8 -> 9 | 384 | 382.8 | -0.3% | 381.7 | -0.6% | 270.2 .. 502.6 | 7.9 | 10.9 | 387 | 16.1% | 0.0% | 100% | 19.2 | PASS |
| 9 -> 10 | 768 | 767.8 | -0.0% | 766.4 | -0.2% | 555.3 .. 993.4 | 8.0 | 11.0 | 421 | 14.5% | 0.0% | 100% | 50.9 | PASS |
Cumulative time to sea 7: mean 173.4 min, median 176.8 (p10 .. p90 143.9 .. 198.7) (target ~189 min) -- by the median: PASS

### (c) Disproven flat cost, one level table (comparison only)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.6 | +218.9% | 10.0 | +233.3% | 6.3 .. 11.7 | 0.0 | 0.0 | 84 | 12.2% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 5.9 | -2.1% | 6.1 | +2.5% | 4.1 .. 7.1 | 6.9 | 10.9 | 360 | 12.6% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 4.3 | -64.4% | 4.4 | -63.0% | 3.1 .. 5.4 | 22.8 | 23.6 | 860 | 11.2% | 3.4% | 97% | 0.0 | info |
| 4 -> 5 | 24 | 3.3 | -86.3% | 3.4 | -85.9% | 2.0 .. 4.4 | 38.6 | 36.8 | 1804 | 7.0% | 36.5% | 100% | 0.3 | info |
| 5 -> 6 | 48 | 4.9 | -89.9% | 5.2 | -89.2% | 2.8 .. 6.2 | 55.4 | 51.0 | 4750 | 11.0% | 3.2% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 7.1 | -92.6% | 7.5 | -92.2% | 4.9 .. 8.8 | 72.4 | 66.7 | 7846 | 9.8% | 6.6% | 100% | 0.0 | info |
| 7 -> 8 | 192 | 12.5 | -93.5% | 12.4 | -93.6% | 6.8 .. 18.0 | 88.2 | 81.4 | 9877 | 15.4% | 0.0% | 92% | 2.3 | info |
| 8 -> 9 | 384 | 23.3 | -93.9% | 23.3 | -93.9% | 9.2 .. 38.2 | 104.7 | 97.7 | 12336 | 27.3% | 0.0% | 90% | 5.7 | info |
| 9 -> 10 | 768 | 44.9 | -94.2% | 42.7 | -94.4% | 12.2 .. 77.0 | 122.1 | 113.5 | 29492 | 41.5% | 0.0% | 94% | 11.8 | info |
Cumulative time to sea 7: mean 34.9 min, median 36.0 (p10 .. p90 29.7 .. 39.1) (target ~189 min) (info)

### (d) Run (b) without voyage events (the events' share of the spread)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 12.3 | +311.1% | 12.3 | +311.1% | 12.3 .. 12.3 | 0.0 | 0.0 | 84 | 0.0% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 7.5 | +24.3% | 7.6 | +27.3% | 7.2 .. 7.6 | 7.1 | 11.0 | 378 | 0.0% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 12.3 | +2.7% | 12.4 | +3.5% | 11.5 .. 12.8 | 7.4 | 11.0 | 399 | 0.0% | 2.6% | 100% | 0.0 | info |
| 4 -> 5 | 24 | 24.5 | +2.0% | 24.8 | +3.4% | 22.5 .. 26.2 | 7.5 | 11.0 | 464 | 0.0% | 1.3% | 100% | 0.0 | info |
| 5 -> 6 | 48 | 49.1 | +2.2% | 49.4 | +2.9% | 45.7 .. 53.5 | 7.9 | 11.0 | 482 | 0.0% | 3.3% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 106.2 | +10.7% | 108.0 | +12.5% | 90.7 .. 122.0 | 8.0 | 11.0 | 485 | 0.0% | 6.4% | 100% | 0.9 | info |
| 7 -> 8 | 192 | 241.1 | +25.6% | 237.7 | +23.8% | 184.6 .. 302.3 | 7.9 | 11.0 | 480 | 0.0% | 0.0% | 100% | 25.7 | info |
| 8 -> 9 | 384 | 477.0 | +24.2% | 479.2 | +24.8% | 368.4 .. 578.2 | 8.0 | 11.0 | 439 | 0.0% | 0.0% | 100% | 22.5 | info |
| 9 -> 10 | 768 | 971.7 | +26.5% | 988.1 | +28.7% | 765.1 .. 1183.4 | 8.0 | 11.0 | 452 | 0.0% | 0.0% | 100% | 60.1 | info |
Cumulative time to sea 7: mean 211.9 min, median 213.6 (p10 .. p90 189.0 .. 229.8) (target ~189 min) (info)

### The reference buys eggs (commit D, info)

SPEC_SYSTEMS §1: an egg is bought when it brings the gate nearer, by its expected gain (the pool by the rarity shares at the player's luck, each find where «Надеть» would put it). Finds are merged and worn, never sold; chest and gift eggs open too.

| Sea | Eggs bought, median | Eggs opened (bought, chests, gifts), median (p10 .. p90) | Coins on eggs / (levels + classes + eggs), median | Eggs the main purchase | Worn items' share of income at the gate, median |
| --- | --- | --- | --- | --- | --- |
| 2 | 0 | 1 (0 .. 2) | 0% | 0 of 200 | 3% |
| 3 | 1 | 2 (0 .. 4) | 7% | 0 of 200 | 9% |
| 4 | 1 | 2 (1 .. 6) | 3% | 0 of 200 | 14% |
| 5 | 7 | 8 (2 .. 22) | 11% | 0 of 200 | 21% |
| 6 | 51 | 51 (29 .. 71) | 30% | 0 of 200 | 44% |
| 7 | 80 | 80 (27 .. 160) | 26% | 9 of 200 | 59% |
| 8 | 0 | 1 (0 .. 3) | 0% | 0 of 200 | 61% |
| 9 | 0 | 2 (0 .. 4) | 0% | 0 of 200 | 62% |

Over the launch's seas 2-7, eggs take a median 26% of the coins spent on purchases.
Most shop eggs at one instant, per trajectory: median 14 (p10 .. p90 7 .. 32); the most 93 (seed 258, sea 7, minute 257). No shop egg while a find that raises the income waits for a ship at sea (the expectation counts what is worn), so the coins saved meanwhile go at once when the ship docks.
Model check: hold copies «Надеть» or a merge would still take at a gate, over all 200 trajectories: 0 -- PASS.
p10 .. p90 width by sea, min, run (b) / run (d) without voyage events -- the rest of (d) is the finds' luck: 2: 3 / 0; 3: 6 / 1; 4: 11 / 4; 5: 20 / 8; 6: 49 / 31; 7: 111 / 118; 8: 232 / 210; 9: 438 / 418.

### The bosses of seas 2-7 (commit E, info)

A sea's boss opens 1 x T(n) of play after its gate (sea 2: not before 11:00 of the scenario's clock); the requirement is its class in the sea's weakest commons; the first win pays 10 M of its sea and a rare find. The reference fights as soon as its fleet is strong enough; an egg for a boss is the purchase of the eggs that reach the requirement, paid back by the boss's coins, not while a find that raises the power waits for a ship at sea. One day: no repeats.

| Sea | Requirement | Bosses' share of the sea's income, median (p10 .. p90) | First win, min after the sea's gate, median (p10 .. p90) | Opened before the next gate | Eggs bought for it, median (p10 .. p90, max) | Won |
| --- | --- | --- | --- | --- | --- | --- |
| 2 | 80 | 0% (0 .. 0%) | 8.5 (8.0 .. 9.6) | 0 of 200 | 0 (0 .. 0, 0) | 200 of 200 |
| 3 | 450 | 11% (10 .. 40%) | 13.6 (12.2 .. 16.0) | 34 of 200 | 1 (0 .. 3, 11) | 200 of 200 |
| 4 | 4K | 6% (0 .. 23%) | 25.7 (24.2 .. 31.1) | 43 of 200 | 1 (0 .. 5, 14) | 200 of 200 |
| 5 | 22.5K | 3% (2 .. 15%) | 48.8 (48.1 .. 50.7) | 46 of 200 | 2 (0 .. 4, 21) | 200 of 200 |
| 6 | 163K | 1% (0 .. 8%) | 96.6 (96.1 .. 99.6) | 79 of 200 | 0 (0 .. 0, 5) | 200 of 200 |
| 7 | 1.04M | 1% (0 .. 4%) | 192.6 (192.1 .. 196.9) | 91 of 200 | 0 (0 .. 0, 0) | 200 of 200 |

With the bosses opening at T(n)/2 (question 12's variant (а)), same k: 3: -44%; 4: -26%; 5: -19%; 6: -10%; 7: -5% by the median.

### The first rainbow merge (stage 3 part 5, reading 2)

The furthest open sea at the reference's first gold -> rainbow merge: median never (p10 .. p90 7 .. never, earliest 6); minute of play, of those with one: 287 (242 .. 343); with one by sea 7: 63 of 200. Reading 2 (rainbow merging stays open from sea 1: the median sea is 5 or later): PASS -- a check of the reading, not in the overall verdict.

### The warehouse by the furthest sea (commit F, checked)

A fleet return: the cargo of every ship sailing for one resource, one voyage each, at each departure; a trajectory's largest over the sea. One «Продать всё» a return is enough when it fits the capacity (the owner's check, on every trajectory). The table is two of the largest over 200 trajectories on seeds 444 (tools/sim/WarehouseCapacity.luau); the largest of 200 is a tail value -- the luckiest finds -- and moves with the seed set, while p90 holds (sea 5: p90 4 534 on seeds 444), so on these seeds a sea can hold fewer than two of its largest.

| Sea | Largest return: p10 .. p90 (median) | p99 | Max | Capacity | Max returns it holds | One fits | Two fit | OK |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 28 .. 28 (28) | 28 | 28 | 200 | 7.14 | 200 of 200 | 200 of 200 | PASS |
| 2 | 152 .. 171 (152) | 196 | 265 | 540 | 2.04 | 200 of 200 | 200 of 200 | PASS |
| 3 | 440 .. 551 (471) | 746 | 809 | 1600 | 1.98 | 200 of 200 | 199 of 200 | PASS |
| 4 | 1226 .. 1520 (1326) | 1966 | 2182 | 5000 | 2.29 | 200 of 200 | 200 of 200 | PASS |
| 5 | 3526 .. 4416 (3823) | 5991 | 9972 | 14000 | 1.40 | 200 of 200 | 198 of 200 | PASS |
| 6 | 7481 .. 10089 (8311) | 18141 | 20786 | 28000 | 1.35 | 200 of 200 | 197 of 200 | PASS |
| 7 | 15523 .. 23812 (18618) | 38938 | 41214 | 170000 | 4.12 | 200 of 200 | 200 of 200 | PASS |
| 8 | 9461 .. 21818 (17962) | 37682 | 38938 | 170000 | 4.37 | 200 of 200 | 200 of 200 | PASS |
| 9 | 8501 .. 12689 (10010) | 20988 | 21922 | 170000 | 7.75 | 200 of 200 | 200 of 200 | PASS |

Fewer than two of a trajectory's largest fit: sea 3 (1 of 200), sea 5 (2 of 200), sea 6 (3 of 200) -- one always fits.
The config holds the table re-derived on seeds 444 (200 / 540 / 1600 / 5000 / 14000 / 28000 / 170000 / 170000 / 170000 / 170000): PASS.

### §11 sim 8: the class of every sea is needed

| Variant | Sea | Median, min (variant) | Median, min (reference) | Not faster | OK |
| --- | --- | --- | --- | --- | --- |
| never rebuilds (50 trajectories, stopped at 3000 min of play; "never": most did not get there) | 3-9 | 3: 12.2 vs 10.2; 4: 179.9 vs 20.5; 5: 1253.5 vs 42.8; 6: never vs 90.3; 7: never vs 185.7; 8: never vs 381.7; 9: never vs 766.4 | (after "vs") | yes | PASS |
| skips the sloop (sea 3) | 3 | 12.2 | 10.2 | yes | PASS |
| skips the brig (sea 4) | 4 | 36.7 | 20.5 | yes | PASS |
| skips the frigate (sea 5) | 5 | 88.5 | 42.8 | yes | PASS |
| skips the galleon (sea 6) | 6 | 151.2 | 90.3 | yes | PASS |
| skips the ship_of_the_line (sea 7) | 7 | 358.3 | 185.7 | yes | PASS |
| skips the flagship (sea 8) | 8 | 614.0 | 381.7 | yes | PASS |
| skips the future_9 (sea 9) | 9 | 2008.6 | 766.4 | yes | PASS |

### §11 sim 7: the reference with gifts for play time (info)

SPEC_ENGAGEMENT §3.1, one day: 12 gifts in the first 120 minutes of play, each at its minute; M of the furthest sea at the moment; eggs open and their finds are worn (commit D), luck x2 acts on the rolls, the gold chest rolls with V = 10 M on its own generator. A player who crosses 00:00 UTC without a break gets a second set within the first 240 minutes: not modelled, so the gain is understated for them. Gifts stop at minute 120; later seas only carry the shift.

| Sea -> gate | Median without gifts (p10 .. p90), min | With gifts | Gifts from 10:00 |
| --- | --- | --- | --- |
| 1 -> 2 (info) | 10.3 (5.7 .. 11.7) | 2.0 (2.0 .. 2.0) | 10.3 (5.7 .. 11.7) |
| 2 -> 3 | 6.2 (4.7 .. 7.2) | 6.1 (3.8 .. 7.0) | 6.2 (4.7 .. 7.2) |
| 3 -> 4 | 10.2 (6.7 .. 12.4) | 6.8 (5.0 .. 9.7) | 8.5 (5.5 .. 9.9) |
| 4 -> 5 | 20.5 (14.5 .. 25.3) | 15.3 (11.3 .. 18.9) | 17.4 (11.0 .. 19.5) |
| 5 -> 6 | 42.8 (29.8 .. 50.0) | 39.9 (27.7 .. 48.6) | 33.6 (22.7 .. 44.5) |
| 6 -> 7 | 90.3 (60.1 .. 108.7) | 51.7 (38.9 .. 73.6) | 61.4 (43.8 .. 78.3) |

Seas 2-6 (gate 2 to gate 7), paired on seeds 222: with gifts 49.1 min faster (p10 .. p90 10.5 .. 70.9), 200 pairs; gifts from 10:00 40.2 min faster (p10 .. p90 9.7 .. 65.3), 200 pairs. Sea 1 is info: the reference lasts 10.3 min there without ftueBoost against the scenario's 3:01, and gift 1 (3 M(1) = 999.9) almost pays gate 2.
Time to sea 7 (info): 176.8 min without gifts, 120.0 with them, 137.0 with gifts from 10:00 (medians).
Gifts' coins as a share of a sea's income, median (their eggs, items and luck bring no coins: their finds are worn): 1: 87.7% (200 trajectories); 2: 0.0% (190 trajectories); 3: 35.1% (198 trajectories); 4: 34.3% (200 trajectories); 5: 0.0% (200 trajectories); 6: 21.4% (200 trajectories); 7: 2.6% (91 trajectories).
The gold chest of gift 12 (its coins x2 boost counted as the sales' extra coins; came in sea 6: 127, sea 7: 73): median 62.1 M of its sea (p10 .. p90 0.0 .. 155.4 M); in sea 6, median 78% of G(7) (p10 .. p90 0 .. 162%; a boost's coins after gate 7 included); 69% of all gifts' coins (median of trajectories).
The paired difference also carries voyage-event noise (gifts change the timing, so the draws diverge); the gifts' own spread, without voyage events (against run (d)): 57.6 min faster (p10 .. p90 17.4 .. 90.5), 200 pairs.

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
| 7 | shared | 450.0 | 720.0 | 1.60x |

Sharing the market never speeds the gate up (>=1x) in every sampled sea, and an own market is exactly 1.00x -- PASS

## Sensitivity: +/-20% to K and to decay rate (SPEC_SYSTEMS §11 sim 5)

### Baseline (K=50000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | (baseline) |
| 4 | 60.00 | (baseline) |
| 7 | 720.00 | (baseline) |

### K +20% (deeper market) (K=60000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 12.67 | -2.6% |
| 4 | 57.50 | -4.2% |
| 7 | 690.00 | -4.2% |

### K -20% (shallower market) (K=40000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 65.00 | +8.3% |
| 7 | 810.00 | +12.5% |

### Decay rate +20% (faster decay) (K=50000, decayPerMinute=0.94)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 57.50 | -4.2% |
| 7 | 720.00 | +0.0% |

### Decay rate -20% (slower decay) (K=50000, decayPerMinute=0.96)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 62.50 | +4.2% |
| 7 | 780.00 | +8.3% |

Direction check -- bigger K / faster decay never slower, smaller K / slower decay never faster: PASS

## Early FTUE window estimate (stage 2)

Scripted first-minutes player on the calibrated r and c0, buying by
`tools/sim/FtuePolicy.luau`; a simplified model of the stage 2 rules
(cargo fixed at departure, warehouse 200 in sea 1 and 540 from gate 2,
sale after the conveyor). The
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
| Gate 3 | 8:54.2 | 8:31.8 | 7:03.5 .. 9:16.8 | 8:26.8 | 9:39.2 | 9:00 +/- 30s | PASS |
| Frozen list = re-derived (the game now) | identical | -- | -- | -- | -- | identical | PASS |

First voyage: 28 fish, 116.7 coins with the checked boost.
Timeline (the game now): board 0:46.0, gate 2 3:01.0, dock 2 4:00.0, crab chest 5:19.0, merge 5:34.0, boost ends 4:05.0, gate 3 8:54.2; levels at gate 3: cargo 6, speed 11.
Largest single voyage: 130 units (warehouse 200 in sea 1, 540 from gate 2); claims that overflowed: 0.

Sea-2 purchase list, frozen: speed -> board_boat2 -> speed -> speed -> speed -> speed -> speed -> speed -> speed -> speed -> cargo -> cargo -> speed -> cargo -> cargo -> cargo -> cargo -> speed

Re-derived (the game now): speed @3:19.0 -> board_boat2 @4:05.0 -> speed @4:05.2 -> speed @4:05.5 -> speed @4:47.0 -> speed @4:47.2 -> speed @4:47.5 -> speed @4:47.8 -> speed @5:19.0 -> speed @5:19.2 -> cargo @5:19.5 -> cargo @5:19.8 -> speed @5:22.8 -> cargo @5:23.0 -> cargo @5:23.2 -> cargo @5:23.5 -> cargo @5:50.2 -> speed @5:50.5

Early FTUE estimate: PASS
