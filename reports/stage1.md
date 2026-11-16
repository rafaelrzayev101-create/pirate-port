# Stage 1 balance report

Generated 2026-11-16 19:29:52 by `lune run tools/sim/RunAll.luau`.

Verifies the SPEC_SYSTEMS §11 invariants: egg rarity shares and the pity
guarantee hit rate (OpenEggs), merge combinatorics (MergeChains), gate
time doubling (GateTiming), the chest pity guarantee (ChestPity), a
reference player's time to each gate (ReferencePlayer), market
crowding and resource-switching (MarketCrowding), and K/decay
sensitivity (Sensitivity), and an early estimate of the stage 2
first-minutes window (FtueEstimate). ReferencePlayer sails ship classes
(stage 3 part 1, with §11 sim 8: the class of every sea is needed);
it wears items and buys eggs (stage 3, commit D) -- see its own section.
EggStream: the owner's egg check with the forge's free kind change and
the slot limit (stage 3 commit 5.5, owner's answer 19).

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
class (seeds 444, tools/sim/CalibrateReference.luau): boat 1.00, sloop 1.13, brig 1.26, frigate 1.36, galleon 1.26, ship_of_the_line 1.00, flagship 0.71, future_9 0.60, future_10 0.60; the
class of sea 10 takes sea 9's k. k is fitted without the bosses of seas 2-7: a sea's
boss opens T(n) after its gate and pays 10 M(n), so a trajectory slower than T(n) gets
it before its gate -- a cap near T(n) a bisection with the bosses would sink k under
(commit E). The verdict is on seeds 222, with the bosses.
Owner's invariant: income in coins a minute right after each gate over right before, least over every gate and trajectory: x1.00 (>= 1) -- PASS. Counted without the first-entry events' boosts (the caravan would hide a broken route at gate 4); with them: x1.00 (info).
Sea 1 of the model (no levels until gate 2, no ftueBoost): median 10.3 min; the time to sea 7 with the scenario's sea 1 (3.02 min) instead: 162.0 min (info).
Run (b) at r = 86 (the stage 1 closest fit), same k and seeds: sea 2 -> 3 -0.5% mean / +1.8% median, sea 3 -> 4 -20.7% mean / -16.6% median (info).
First-entry events (info): the caravan's coins over the coins boost, median 3.1% (p10 .. p90 1.3 .. 3.7%) of G(5); the northern lights' expected extra value on the fleet's next 3 departures, median 2.1% (p10 .. p90 0.7 .. 3.2%) of G(8) -- those departures bring a mutation with it in 13.2% of cases, without it 6.7% (+6.4 pp). Run (b) without the events at the same k: seas 3-7 11.5 / 22.0 / 45.5 / 101.0 / 198.1 min (with them 10.0 / 20.2 / 42.2 / 82.5 / 187.4); to sea 7 195.2 min (with them 169.3).
Level purchases cut time by 32.6%-63.2% vs run (a) over seas 2-9.
p10 .. p90 width in points of the target, (b) vs stage 1: 2: 42.3 (stage 1 38.3), 3: 42.8 (stage 1 51.7), 4: 47.1 (stage 1 49.6), 5: 44.4 (stage 1 59.0), 6: 47.5 (stage 1 65.8), 7: 66.1 (stage 1 52.1), 8: 62.9 (stage 1 59.7), 9: 48.5 (stage 1 38.5).
Wider than stage 1: seas 2, 7, 8, 9 -- the criterion is the median, p10 .. p90 is for information (SPEC_SYSTEMS §11 sim 3, stage 2 edit 10); see run (d) for the events' share; what is left in (d) is the finds' luck (the eggs' section).
The reference wears items and buys the furthest sea's basic egg (commit D): chest, gift and bought eggs open, their finds are merged and worn, never sold; the chest share counts the chests' coins only.

### (a) No level purchases (rebuilds still bought)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.7 | +223.3% | 10.0 | +233.3% | 6.3 .. 11.7 | 0.0 | 0.0 | 84 | 12.1% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 9.0 | +50.7% | 9.0 | +50.0% | 6.8 .. 11.2 | 0.0 | 0.0 | 170 | 10.6% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 15.3 | +27.4% | 16.0 | +33.3% | 9.6 .. 20.0 | 0.0 | 0.0 | 192 | 12.5% | 4.6% | 100% | 0.0 | info |
| 4 -> 5 | 24 | 36.0 | +50.2% | 37.0 | +54.2% | 25.9 .. 45.1 | 0.0 | 0.0 | 186 | 9.7% | 0.9% | 100% | 2.0 | info |
| 5 -> 6 | 48 | 64.9 | +35.2% | 67.8 | +41.1% | 46.4 .. 79.2 | 0.0 | 0.0 | 209 | 13.0% | 4.6% | 100% | 0.2 | info |
| 6 -> 7 | 96 | 135.5 | +41.2% | 144.3 | +50.3% | 91.5 .. 167.0 | 0.0 | 0.0 | 184 | 11.5% | 9.8% | 100% | 4.0 | info |
| 7 -> 8 | 192 | 378.4 | +97.1% | 392.0 | +104.2% | 279.0 .. 470.2 | 0.0 | 0.0 | 141 | 13.3% | 0.0% | 100% | 38.0 | info |
| 8 -> 9 | 384 | 887.9 | +131.2% | 936.0 | +143.8% | 616.8 .. 1093.6 | 0.0 | 0.0 | 116 | 13.4% | 0.0% | 100% | 86.4 | info |
| 9 -> 10 | 768 | 1910.4 | +148.7% | 1935.1 | +152.0% | 1441.4 .. 2334.3 | 0.0 | 0.0 | 109 | 13.7% | 0.0% | 100% | 176.0 | info |
Cumulative time to sea 7: mean 270.5 min, median 278.6 (p10 .. p90 220.3 .. 317.2) (target ~189 min) (info)

### (b) The game: levels per class, rebuilds, routes (checked)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.6 | +221.4% | 10.3 | +244.4% | 5.7 .. 11.7 | 0.0 | 0.0 | 84 | 12.2% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 6.1 | +1.6% | 6.2 | +3.5% | 4.7 .. 7.2 | 7.0 | 10.9 | 364 | 11.6% | 0.0% | 0% | -- | PASS |
| 3 -> 4 | 12 | 9.7 | -19.4% | 10.0 | -16.9% | 7.0 .. 12.1 | 6.9 | 10.8 | 402 | 9.4% | 3.3% | 99% | 0.0 | PASS |
| 4 -> 5 | 24 | 19.5 | -18.9% | 20.2 | -15.9% | 13.4 .. 24.7 | 7.1 | 10.9 | 445 | 11.4% | 1.9% | 100% | 0.6 | PASS |
| 5 -> 6 | 48 | 40.3 | -16.0% | 42.2 | -12.0% | 28.6 .. 49.9 | 7.6 | 10.8 | 466 | 12.0% | 3.3% | 100% | 0.0 | PASS |
| 6 -> 7 | 96 | 81.2 | -15.4% | 82.5 | -14.1% | 56.7 .. 102.3 | 7.8 | 10.9 | 511 | 15.5% | 6.2% | 100% | 0.5 | PASS |
| 7 -> 8 | 192 | 185.5 | -3.4% | 187.4 | -2.4% | 119.4 .. 246.2 | 7.7 | 10.7 | 451 | 15.8% | 0.0% | 99% | 12.2 | PASS |
| 8 -> 9 | 384 | 343.0 | -10.7% | 349.6 | -8.9% | 215.7 .. 457.2 | 7.8 | 10.9 | 471 | 15.8% | 0.0% | 98% | 22.2 | PASS |
| 9 -> 10 | 768 | 702.1 | -8.6% | 706.4 | -8.0% | 504.4 .. 876.7 | 7.9 | 11.0 | 455 | 14.7% | 0.0% | 100% | 47.4 | PASS |
Cumulative time to sea 7: mean 166.4 min, median 169.3 (p10 .. p90 135.8 .. 191.7) (target ~189 min) -- by the median: PASS

### (c) Disproven flat cost, one level table (comparison only)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.6 | +218.9% | 10.0 | +233.3% | 6.3 .. 11.7 | 0.0 | 0.0 | 84 | 12.2% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 5.9 | -2.1% | 6.1 | +2.5% | 4.1 .. 7.1 | 6.9 | 10.9 | 360 | 12.6% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 4.2 | -65.4% | 4.4 | -63.4% | 3.0 .. 5.1 | 23.1 | 23.5 | 892 | 11.0% | 3.4% | 96% | 0.0 | info |
| 4 -> 5 | 24 | 3.0 | -87.5% | 3.0 | -87.6% | 1.9 .. 3.9 | 38.3 | 36.4 | 1860 | 6.9% | 40.5% | 100% | 0.2 | info |
| 5 -> 6 | 48 | 4.6 | -90.4% | 4.9 | -89.9% | 2.5 .. 6.0 | 54.8 | 50.5 | 4536 | 11.8% | 3.4% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 6.9 | -92.8% | 7.3 | -92.4% | 4.9 .. 8.5 | 72.3 | 66.4 | 8475 | 9.6% | 6.4% | 100% | 0.0 | info |
| 7 -> 8 | 192 | 12.7 | -93.4% | 12.6 | -93.4% | 7.3 .. 18.3 | 88.5 | 81.6 | 10392 | 14.2% | 0.0% | 96% | 0.9 | info |
| 8 -> 9 | 384 | 23.3 | -93.9% | 21.4 | -94.4% | 9.6 .. 40.1 | 104.9 | 97.8 | 16613 | 24.6% | 0.0% | 90% | 8.2 | info |
| 9 -> 10 | 768 | 45.0 | -94.1% | 40.5 | -94.7% | 13.8 .. 79.9 | 121.8 | 113.4 | 33409 | 43.0% | 0.0% | 94% | 13.1 | info |
Cumulative time to sea 7: mean 34.1 min, median 34.8 (p10 .. p90 28.8 .. 38.1) (target ~189 min) (info)

### (d) Run (b) without voyage events (the events' share of the spread)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 12.3 | +311.1% | 12.3 | +311.1% | 12.3 .. 12.3 | 0.0 | 0.0 | 84 | 0.0% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 7.5 | +24.3% | 7.6 | +27.3% | 7.2 .. 7.6 | 7.1 | 11.0 | 378 | 0.0% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 12.1 | +0.8% | 12.3 | +2.4% | 11.2 .. 12.8 | 7.2 | 11.0 | 412 | 0.0% | 2.9% | 100% | 0.0 | info |
| 4 -> 5 | 24 | 23.9 | -0.3% | 24.2 | +1.0% | 21.3 .. 25.8 | 7.4 | 11.0 | 485 | 0.0% | 1.6% | 100% | 0.2 | info |
| 5 -> 6 | 48 | 48.5 | +1.1% | 49.0 | +2.0% | 45.3 .. 52.4 | 7.9 | 11.0 | 494 | 0.0% | 3.3% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 101.2 | +5.4% | 100.5 | +4.7% | 88.6 .. 115.1 | 8.0 | 11.0 | 517 | 0.0% | 6.4% | 100% | 1.0 | info |
| 7 -> 8 | 192 | 240.9 | +25.5% | 239.8 | +24.9% | 192.2 .. 284.5 | 8.0 | 11.0 | 464 | 0.0% | 0.0% | 100% | 18.8 | info |
| 8 -> 9 | 384 | 442.5 | +15.2% | 450.2 | +17.2% | 345.7 .. 520.1 | 8.0 | 11.0 | 495 | 0.0% | 0.0% | 100% | 29.5 | info |
| 9 -> 10 | 768 | 927.7 | +20.8% | 938.8 | +22.2% | 749.9 .. 1126.1 | 8.0 | 11.0 | 467 | 0.0% | 0.0% | 100% | 54.8 | info |
Cumulative time to sea 7: mean 205.6 min, median 205.8 (p10 .. p90 192.1 .. 221.3) (target ~189 min) (info)

### The reference buys eggs (commit D, info)

SPEC_SYSTEMS §1: an egg is bought when it brings the gate nearer, by its expected gain (the pool by the rarity shares at the player's luck, each find where «Надеть» would put it). Finds are merged and worn, never sold; chest and gift eggs open too.

| Sea | Eggs bought, median | Eggs opened (bought, chests, gifts), median (p10 .. p90) | Coins on eggs / (levels + classes + eggs), median | Eggs the main purchase | Worn items' share of income at the gate, median |
| --- | --- | --- | --- | --- | --- |
| 2 | 0 | 1 (0 .. 2) | 0% | 0 of 200 | 3% |
| 3 | 1 | 2 (0 .. 4) | 7% | 0 of 200 | 9% |
| 4 | 2 | 2 (1 .. 7) | 6% | 0 of 200 | 13% |
| 5 | 4 | 4 (2 .. 17) | 6% | 0 of 200 | 17% |
| 6 | 49 | 50 (28 .. 74) | 29% | 0 of 200 | 40% |
| 7 | 55 | 56 (15 .. 134) | 19% | 1 of 200 | 53% |
| 8 | 0 | 1 (0 .. 2) | 0% | 0 of 200 | 57% |
| 9 | 0 | 2 (0 .. 4) | 0% | 0 of 200 | 59% |

Over the launch's seas 2-7, eggs take a median 20% of the coins spent on purchases.
Most shop eggs at one instant, per trajectory: median 13 (p10 .. p90 5 .. 30); the most 120 (seed 310, sea 7, minute 319). No shop egg while a find that raises the income waits for a ship at sea (the expectation counts what is worn), so the coins saved meanwhile go at once when the ship docks.
Model check: hold copies «Надеть» or a merge would still take at a gate, over all 200 trajectories: 0 -- PASS.
p10 .. p90 width by sea, min, run (b) / run (d) without voyage events -- the rest of (d) is the finds' luck: 2: 3 / 0; 3: 5 / 2; 4: 11 / 4; 5: 21 / 7; 6: 46 / 27; 7: 127 / 92; 8: 241 / 174; 9: 372 / 376.

### The bosses of seas 2-7 (commit E, info)

A sea's boss opens 1 x T(n) of play after its gate (sea 2: not before 11:00 of the scenario's clock); the requirement is its class in the sea's weakest commons; the first win pays 10 M of its sea and a rare find. The reference fights as soon as its fleet is strong enough; an egg for a boss is the purchase of the eggs that reach the requirement, paid back by the boss's coins, not while a find that raises the power waits for a ship at sea. One day: no repeats.

| Sea | Requirement | Bosses' share of the sea's income, median (p10 .. p90) | First win, min after the sea's gate, median (p10 .. p90) | Opened before the next gate | Eggs bought for it, median (p10 .. p90, max) | Won |
| --- | --- | --- | --- | --- | --- | --- |
| 2 | 80 | 0% (0 .. 0%) | 8.5 (8.0 .. 9.8) | 0 of 200 | 0 (0 .. 0, 0) | 200 of 200 |
| 3 | 450 | 12% (10 .. 13%) | 14.3 (12.2 .. 16.7) | 23 of 200 | 1 (0 .. 4, 11) | 200 of 200 |
| 4 | 4K | 6% (3 .. 7%) | 26.2 (24.2 .. 32.4) | 31 of 200 | 2 (0 .. 6, 21) | 200 of 200 |
| 5 | 22.5K | 3% (2 .. 15%) | 48.8 (48.1 .. 51.2) | 39 of 200 | 3 (0 .. 7, 23) | 200 of 200 |
| 6 | 163K | 1% (0 .. 7%) | 96.7 (96.1 .. 101.1) | 48 of 200 | 0 (0 .. 0, 6) | 200 of 200 |
| 7 | 1.04M | 1% (0 .. 4%) | 192.7 (192.1 .. 200.7) | 89 of 200 | 0 (0 .. 0, 4) | 198 of 200 |

Boarders (seas 5+, commit 5.2): the effective power is the fleet power x (1 + their boss damage). Decided by them: at the first win the bare fleet power fell short. And the same seeds, as far, with the bare fleet power in the check:

| Sea | Decided by the boarders | First win with them, median (p10 .. p90) | Without, median (p10 .. p90) | Earlier / later / same |
| --- | --- | --- | --- | --- |
| 5 | 6 of 200 | 48.8 (48.1 .. 51.2) | 48.8 (48.1 .. 51.4) | 2 / 0 / 198 |
| 6 | 0 of 200 | 96.7 (96.1 .. 101.1) | 96.7 (96.1 .. 101.1) | 4 / 3 / 193 |
| 7 | 4 of 198 | 192.7 (192.1 .. 200.7) | 192.7 (192.1 .. 201.8) | 6 / 4 / 187 |

With the bosses opening at T(n)/2 (question 12's variant (а)), same k: 3: -44%; 4: -27%; 5: -23%; 6: -18%; 7: -2% by the median.

### The first rainbow merge (stage 3 part 5, reading 2)

The furthest open sea at the reference's first gold -> rainbow merge: median never (p10 .. p90 never .. never, earliest 6); minute of play, of those with one: 273 (170 .. 320); with one by sea 7: 8 of 200. Reading 2 (rainbow merging stays open from sea 1: the median sea is 5 or later): PASS -- a check of the reading, not in the overall verdict.

### The shipyard's engine (stage 3 commit 5.6b)

Two engines worn on the fleet, minutes after gate 7: median 86.8 (p10 .. p90 29.8 .. 139.1); never: 0 of 200 trajectories in sea 7. Engines bought at the shipyard: median 1 (p10 .. p90 0 .. 2) (info).

### Pets (stage 3 commit 5.3)

| Gate | Coins bonus, median (p10 .. p90) | Share of the fleet's income | Luck bonus, median (p10 .. p90) | At the coins cap | At the luck cap |
| --- | --- | --- | --- | --- | --- |
| 4 | +0.0% (0.0 .. 0.0) | 0.0% | +0.0% (0.0 .. 1.7) | 0 of 200 | 0 of 200 |
| 5 | +0.0% (0.0 .. 0.3) | 0.0% | +0.0% (0.0 .. 4.8) | 0 of 200 | 0 of 200 |
| 6 | +0.0% (0.0 .. 0.9) | 0.0% | +0.0% (0.0 .. 4.8) | 0 of 200 | 0 of 200 |
| 7 | +2.4% (0.0 .. 7.6) | 2.3% | +0.0% (0.0 .. 4.8) | 1 of 200 | 0 of 200 |
| 8 | +2.4% (0.0 .. 7.6) | 2.3% | +0.0% (0.0 .. 13.2) | 1 of 200 | 2 of 200 |
| 9 | +2.4% (0.0 .. 7.6) | 2.3% | +0.0% (0.0 .. 13.2) | 1 of 200 | 2 of 200 |
| 10 | +3.4% (0.0 .. 9.2) | 3.2% | +1.7% (0.0 .. 18.0) | 1 of 200 | 3 of 200 |

### Captains and the tavern (stage 3 commit 5.4)

| Gate | Captains' share of the fleet's income, median (p10 .. p90) |
| --- | --- |
| 5 | 0.0% (0.0 .. 0.6) |
| 6 | 0.9% (0.3 .. 3.4) |
| 7 | 2.4% (1.5 .. 6.2) |
| 8 | 4.5% (2.3 .. 6.5) |
| 9 | 6.2% (2.4 .. 6.5) |
| 10 | 6.2% (6.1 .. 6.5) |

The tavern takes a median 0.3% (p10 .. p90 0.0 .. 1.4) of the coins spent in seas 4-7; captains bought there: median 4 (p10 .. p90 2 .. 6) (info).

First boss wins the captains' skills decided: sea 5: 0 of 200; sea 6: 0 of 200; sea 7: 0 of 198 (info).

### The forge (stage 3 commit 5.5; info)

Kind changes a trajectory: median 14 (p10 .. p90 5 .. 33), 16% of them of copies of a sea past the furthest; rarity ups: median 2 (p10 .. p90 0 .. 5).

The forge takes a median 0.0% (p10 .. p90 0.0 .. 14.5) of the coins spent in seas 5-7.

validate: the best rarity up a coin is 0.29 of the best first level (plank_s2_common (rainbow) in sea 7); 0 problem(s).

### The item book's thresholds (stage 3 commit G; info)

(a) The measure of question 11: basic eggs of sea n to bring sea n's section to each threshold -- eggs only, luck 1, the golden drop, merging whenever it can (3 normal -> gold, 5 gold -> rainbow); the rows no basic egg holds (the pine) and sea 1's start marks found from the start (the shipyard's engine of sea 7 is in the basic egg's pool and counted by eggs); no pity. 200 runs a sea: eggs, median (p10 .. p90), and the same in hours of the sea's reference income (eggs x the basic egg's price / the income a minute / 60).

| Section | Rows | 25% | 50% | 75% | 100% |
| --- | --- | --- | --- | --- | --- |
| 1 | 74 | 39 (31 .. 50) eggs; 0.2 h (0.2 .. 0.3) | 244 (196 .. 290) eggs; 1.4 h (1.1 .. 1.6) | 2371 (1915 .. 2886) eggs; 13 h (11 .. 16) | 73363 (59483 .. 95077) eggs; 408 h (330 .. 528) |
| 2 | 108 | 67 (53 .. 87) eggs; 0.4 h (0.3 .. 0.5) | 399 (343 .. 478) eggs; 2.2 h (1.9 .. 2.7) | 3600 (2939 .. 4324) eggs; 20 h (16 .. 24) | 116188 (98019 .. 143344) eggs; 645 h (545 .. 796) |
| 3 | 126 | 82 (68 .. 98) eggs; 0.5 h (0.4 .. 0.5) | 475 (390 .. 551) eggs; 2.6 h (2.2 .. 3.1) | 4363 (3655 .. 5225) eggs; 24 h (20 .. 29) | 139632 (118440 .. 168080) eggs; 776 h (658 .. 934) |
| 4 | 144 | 91 (72 .. 111) eggs; 0.5 h (0.4 .. 0.6) | 535 (456 .. 615) eggs; 3.0 h (2.5 .. 3.4) | 4813 (4208 .. 5934) eggs; 27 h (23 .. 33) | 163664 (132615 .. 189322) eggs; 909 h (737 .. 1052) |
| 5 | 162 | 108 (88 .. 127) eggs; 0.6 h (0.5 .. 0.7) | 605 (527 .. 695) eggs; 3.4 h (2.9 .. 3.9) | 5511 (4780 .. 6433) eggs; 31 h (27 .. 36) | 183201 (155310 .. 221882) eggs; 1018 h (863 .. 1233) |
| 6 | 162 | 105 (90 .. 129) eggs; 0.6 h (0.5 .. 0.7) | 598 (529 .. 703) eggs; 3.3 h (2.9 .. 3.9) | 5486 (4795 .. 6517) eggs; 30 h (27 .. 36) | 183543 (155596 .. 227723) eggs; 1020 h (864 .. 1265) |
| 7 | 180 | 115 (98 .. 138) eggs; 0.6 h (0.5 .. 0.8) | 667 (587 .. 775) eggs; 3.7 h (3.3 .. 4.3) | 6117 (5115 .. 7135) eggs; 34 h (28 .. 40) | 209620 (181364 .. 253520) eggs; 1165 h (1008 .. 1408) |

(a') The same with the forge's kind change (commit 5.5), free, after every egg: three spare copies of a rarity and variant -- of items whose three rows are all found, no captains -- into a row of that rarity and variant not found yet. While gold and rainbow rows count, spare copies are rare (a rainbow row takes 15 copies), so the change barely moves the book.

| Section | Rows | 25% | 50% | 75% | 100% |
| --- | --- | --- | --- | --- | --- |
| 1 | 74 | 39 (31 .. 50) eggs; 0.2 h (0.2 .. 0.3) | 244 (196 .. 290) eggs; 1.4 h (1.1 .. 1.6) | 2371 (1915 .. 2886) eggs; 13 h (11 .. 16) | 73363 (59483 .. 95077) eggs; 408 h (330 .. 528) |
| 2 | 108 | 67 (53 .. 87) eggs; 0.4 h (0.3 .. 0.5) | 399 (343 .. 478) eggs; 2.2 h (1.9 .. 2.7) | 3600 (2939 .. 4324) eggs; 20 h (16 .. 24) | 116188 (98019 .. 143344) eggs; 645 h (545 .. 796) |
| 3 | 126 | 82 (68 .. 98) eggs; 0.5 h (0.4 .. 0.5) | 475 (390 .. 551) eggs; 2.6 h (2.2 .. 3.1) | 4363 (3655 .. 5225) eggs; 24 h (20 .. 29) | 139632 (118440 .. 168080) eggs; 776 h (658 .. 934) |
| 4 | 144 | 91 (72 .. 111) eggs; 0.5 h (0.4 .. 0.6) | 535 (456 .. 615) eggs; 3.0 h (2.5 .. 3.4) | 4813 (4208 .. 5934) eggs; 27 h (23 .. 33) | 163664 (132615 .. 189322) eggs; 909 h (737 .. 1052) |
| 5 | 162 | 108 (88 .. 127) eggs; 0.6 h (0.5 .. 0.7) | 605 (527 .. 695) eggs; 3.4 h (2.9 .. 3.9) | 5511 (4780 .. 6433) eggs; 31 h (27 .. 36) | 183201 (155310 .. 221882) eggs; 1018 h (863 .. 1233) |
| 6 | 162 | 105 (90 .. 129) eggs; 0.6 h (0.5 .. 0.7) | 598 (529 .. 703) eggs; 3.3 h (2.9 .. 3.9) | 5486 (4795 .. 6517) eggs; 30 h (27 .. 36) | 183543 (155596 .. 227723) eggs; 1020 h (864 .. 1265) |
| 7 | 180 | 115 (99 .. 138) eggs; 0.6 h (0.5 .. 0.8) | 671 (590 .. 776) eggs; 3.7 h (3.3 .. 4.3) | 6087 (5115 .. 7135) eggs; 34 h (28 .. 40) | 209718 (181364 .. 253165) eggs; 1165 h (1008 .. 1406) |

The book's rewards (commit H) in the income of the sea they arrive in: the trajectories with one, and the share, median (p10 .. p90) over those.

| Sea | With a reward | Share of the sea's income, median (p10 .. p90) |
| --- | --- | --- |
| 1 | 0 of 200 | -- |
| 2 | 0 of 200 | -- |
| 3 | 0 of 200 | -- |
| 4 | 0 of 200 | -- |
| 5 | 0 of 200 | -- |
| 6 | 0 of 200 | -- |
| 7 | 18 of 200 | 2.7% (2.5 .. 3.0) |
| 8 | 0 of 200 | -- |
| 9 | 1 of 200 | 0.0% (0.0 .. 0.0) |

(b) At the reference: the trajectories that reach each threshold, the minute and the eggs of that sea opened by then.

| Section | Threshold | Reached | Minute of play, median (p10 .. p90) | Eggs of the sea opened by then, median (p10 .. p90) |
| --- | --- | --- | --- | --- |
| 1 | 25% | 0 of 200 | -- | -- |
| 1 | 50% | 0 of 200 | -- | -- |
| 1 | 75% | 0 of 200 | -- | -- |
| 1 | 100% | 0 of 200 | -- | -- |
| 2 | 25% | 0 of 200 | -- | -- |
| 2 | 50% | 0 of 200 | -- | -- |
| 2 | 75% | 0 of 200 | -- | -- |
| 2 | 100% | 0 of 200 | -- | -- |
| 3 | 25% | 0 of 200 | -- | -- |
| 3 | 50% | 0 of 200 | -- | -- |
| 3 | 75% | 0 of 200 | -- | -- |
| 3 | 100% | 0 of 200 | -- | -- |
| 4 | 25% | 0 of 200 | -- | -- |
| 4 | 50% | 0 of 200 | -- | -- |
| 4 | 75% | 0 of 200 | -- | -- |
| 4 | 100% | 0 of 200 | -- | -- |
| 5 | 25% | 0 of 200 | -- | -- |
| 5 | 50% | 0 of 200 | -- | -- |
| 5 | 75% | 0 of 200 | -- | -- |
| 5 | 100% | 0 of 200 | -- | -- |
| 6 | 25% | 0 of 200 | -- | -- |
| 6 | 50% | 0 of 200 | -- | -- |
| 6 | 75% | 0 of 200 | -- | -- |
| 6 | 100% | 0 of 200 | -- | -- |
| 7 | 25% | 19 of 200 | 323.5 (263.2 .. 405.8) | 147 (115 .. 162) |
| 7 | 50% | 0 of 200 | -- | -- |
| 7 | 75% | 0 of 200 | -- | -- |
| 7 | 100% | 0 of 200 | -- | -- |

### The warehouse by the furthest sea (commit F, checked)

A fleet return: the cargo of every ship sailing for one resource, one voyage each, at each departure; a trajectory's largest over the sea. One «Продать всё» a return is enough when it fits the capacity (the owner's check, on every trajectory). The table is two of the largest over 200 trajectories on seeds 444 (tools/sim/WarehouseCapacity.luau); the largest of 200 is a tail value -- the luckiest finds -- and moves with the seed set, while p90 holds (sea 5: p90 4 534 on seeds 444), so on these seeds a sea can hold fewer than two of its largest.

| Sea | Largest return: p10 .. p90 (median) | p99 | Max | Capacity | Max returns it holds | One fits | Two fit | OK |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 28 .. 28 (28) | 28 | 28 | 200 | 7.14 | 200 of 200 | 200 of 200 | PASS |
| 2 | 152 .. 171 (152) | 196 | 265 | 540 | 2.04 | 200 of 200 | 200 of 200 | PASS |
| 3 | 460 .. 560 (480) | 674 | 822 | 2800 | 3.41 | 200 of 200 | 200 of 200 | PASS |
| 4 | 1287 .. 1609 (1418) | 2306 | 2403 | 7900 | 3.29 | 200 of 200 | 200 of 200 | PASS |
| 5 | 3510 .. 4399 (3877) | 6162 | 6680 | 22000 | 3.29 | 200 of 200 | 200 of 200 | PASS |
| 6 | 9738 .. 14000 (11027) | 17537 | 21978 | 55000 | 2.50 | 200 of 200 | 200 of 200 | PASS |
| 7 | 16463 .. 25697 (19393) | 32041 | 35212 | 90000 | 2.56 | 200 of 200 | 200 of 200 | PASS |
| 8 | 14709 .. 24847 (18488) | 32041 | 33179 | 90000 | 2.71 | 200 of 200 | 200 of 200 | PASS |
| 9 | 12527 .. 19054 (15100) | 23367 | 25078 | 90000 | 3.59 | 200 of 200 | 200 of 200 | PASS |

Two of the largest fit in every sea on these seeds.
The config holds the table re-derived on seeds 444 (200 / 540 / 2800 / 7900 / 22000 / 55000 / 90000 / 90000 / 90000 / 90000): PASS.

### §11 sim 8: the class of every sea is needed

| Variant | Sea | Median, min (variant) | Median, min (reference) | Not faster | OK |
| --- | --- | --- | --- | --- | --- |
| never rebuilds (50 trajectories, stopped at 3000 min of play; "never": most did not get there) | 3-9 | 3: 12.1 vs 10.0; 4: 197.4 vs 20.2; 5: 1209.2 vs 42.2; 6: never vs 82.5; 7: never vs 187.4; 8: never vs 349.6; 9: never vs 706.4 | (after "vs") | yes | PASS |
| skips the sloop (sea 3) | 3 | 12.2 | 10.0 | yes | PASS |
| skips the brig (sea 4) | 4 | 39.4 | 20.2 | yes | PASS |
| skips the frigate (sea 5) | 5 | 86.8 | 42.2 | yes | PASS |
| skips the galleon (sea 6) | 6 | 155.0 | 82.5 | yes | PASS |
| skips the ship_of_the_line (sea 7) | 7 | 312.3 | 187.4 | yes | PASS |
| skips the flagship (sea 8) | 8 | 677.5 | 349.6 | yes | PASS |
| skips the future_9 (sea 9) | 9 | 1631.6 | 706.4 | yes | PASS |

### §11 sim 7: the reference with gifts for play time (info)

SPEC_ENGAGEMENT §3.1, one day: 12 gifts in the first 120 minutes of play, each at its minute; M of the furthest sea at the moment; eggs open and their finds are worn (commit D), luck x2 acts on the rolls, the gold chest rolls with V = 10 M on its own generator. A player who crosses 00:00 UTC without a break gets a second set within the first 240 minutes: not modelled, so the gain is understated for them. Gifts stop at minute 120; later seas only carry the shift.

| Sea -> gate | Median without gifts (p10 .. p90), min | With gifts | Gifts from 10:00 |
| --- | --- | --- | --- |
| 1 -> 2 (info) | 10.3 (5.7 .. 11.7) | 2.0 (2.0 .. 2.0) | 10.3 (5.7 .. 11.7) |
| 2 -> 3 | 6.2 (4.7 .. 7.2) | 6.1 (3.8 .. 7.0) | 6.2 (4.7 .. 7.2) |
| 3 -> 4 | 10.0 (7.0 .. 12.1) | 6.6 (4.7 .. 9.3) | 8.3 (5.3 .. 9.7) |
| 4 -> 5 | 20.2 (13.4 .. 24.7) | 15.3 (11.7 .. 18.0) | 16.6 (11.5 .. 19.5) |
| 5 -> 6 | 42.2 (28.6 .. 49.9) | 40.5 (23.9 .. 48.6) | 32.1 (20.2 .. 40.4) |
| 6 -> 7 | 82.5 (56.7 .. 102.3) | 56.2 (40.0 .. 69.2) | 61.4 (45.5 .. 75.8) |

Seas 2-6 (gate 2 to gate 7), paired on seeds 222: with gifts 41.0 min faster (p10 .. p90 2.5 .. 65.4), 200 pairs; gifts from 10:00 36.2 min faster (p10 .. p90 5.0 .. 61.0), 200 pairs. Sea 1 is info: the reference lasts 10.3 min there without ftueBoost against the scenario's 3:01, and gift 1 (3 M(1) = 999.9) almost pays gate 2.
Time to sea 7 (info): 169.3 min without gifts, 120.0 with them, 134.7 with gifts from 10:00 (medians).
Gifts' coins as a share of a sea's income, median (their eggs, items and luck bring no coins: their finds are worn): 1: 87.7% (200 trajectories); 2: 0.0% (190 trajectories); 3: 35.3% (198 trajectories); 4: 34.2% (200 trajectories); 5: 0.0% (200 trajectories); 6: 21.4% (200 trajectories); 7: 3.3% (76 trajectories).
The gold chest of gift 12 (its coins x2 boost counted as the sales' extra coins; came in sea 6: 141, sea 7: 59): median 63.7 M of its sea (p10 .. p90 0.0 .. 152.5 M); in sea 6, median 71% of G(7) (p10 .. p90 0 .. 164%; a boost's coins after gate 7 included); 69% of all gifts' coins (median of trajectories).
The paired difference also carries voyage-event noise (gifts change the timing, so the draws diverge); the gifts' own spread, without voyage events (against run (d)): 55.5 min faster (p10 .. p90 16.3 .. 85.0), 200 pairs.

## The owner's egg check with the forge and the slot limit (stage 3 commit 5.5, owner's answer 19)

A pair: an egg of sea s at the furthest sea f = 7's price (answer 2); the hardest pair of every pool (the bound halves a sea). A stream of the pair's eggs into an empty fleet and hold: 2 ships of sea f's class, all its slots and sea f's pet slots; after each find the step's best move -- merges, the kind change (from gate 5) into the target that raises the fleet's value most (or, for free, towards a merge), the best copies worn. The number: the expected gain of the next 10 eggs after N eggs, a coin, over the best first level's gain a coin in sea f -- the most over N = 0..90 (N = 0 with one egg is the owner's check); 1000 trials a pair, seed 444, the finds' own shares as the control variate; p10 .. p90 -- the same a trial, without it. Luck 1, as the owner's check.

| Egg of sea | Furthest sea | Tier | Check | At N | Standard error | p10 .. p90 |
| --- | --- | --- | --- | --- | --- | --- |
| 2 | 7 | basic | 0.887 | 2 | 0.003 | 0.36 .. 1.70 |
| 3 | 7 | basic | 0.793 | 4 | 0.004 | 0.31 .. 1.62 |
| 4 | 7 | basic | 0.774 | 2 | 0.002 | 0.32 .. 1.58 |
| 5 | 7 | basic | 0.684 | 4 | 0.004 | 0.26 .. 1.40 |
| 6 | 7 | basic | 0.769 | 3 | 0.003 | 0.32 .. 1.55 |
| 7 | 7 | basic | 0.644 | 4 | 0.004 | 0.24 .. 1.18 |
| 2 | 7 | silver | 0.610 | 6 | 0.003 | 0.20 .. 1.21 |
| 3 | 7 | silver | 0.547 | 8 | 0.003 | 0.16 .. 1.04 |
| 4 | 7 | silver | 0.532 | 4 | 0.002 | 0.17 .. 1.06 |
| 5 | 7 | silver | 0.470 | 6 | 0.003 | 0.14 .. 0.87 |
| 6 | 7 | silver | 0.529 | 4 | 0.002 | 0.18 .. 0.97 |
| 7 | 7 | silver | 0.446 | 13 | 0.004 | 0.13 .. 0.75 |
| 2 | 7 | gold | 0.392 | 4 | 0.002 | 0.13 .. 0.79 |
| 3 | 7 | gold | 0.354 | 8 | 0.002 | 0.11 .. 0.66 |
| 4 | 7 | gold | 0.341 | 3 | 0.001 | 0.11 .. 0.65 |
| 5 | 7 | gold | 0.305 | 28 | 0.004 | 0.09 .. 0.57 |
| 6 | 7 | gold | 0.340 | 3 | 0.001 | 0.12 .. 0.61 |
| 7 | 7 | gold | 0.290 | 28 | 0.004 | 0.08 .. 0.53 |

The hardest: the basic egg of sea 2, 0.887 -- every pair at most 1: PASS.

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
| 7 | shared | 420.0 | 720.0 | 1.71x |

Sharing the market never speeds the gate up (>=1x) in every sampled sea, and an own market is exactly 1.00x -- PASS

## Sensitivity: +/-20% to K and to decay rate (SPEC_SYSTEMS §11 sim 5)

### Baseline (K=50000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | (baseline) |
| 4 | 57.50 | (baseline) |
| 7 | 720.00 | (baseline) |

### K +20% (deeper market) (K=60000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 12.67 | -2.6% |
| 4 | 52.50 | -8.7% |
| 7 | 660.00 | -8.3% |

### K -20% (shallower market) (K=40000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 60.00 | +4.3% |
| 7 | 780.00 | +8.3% |

### Decay rate +20% (faster decay) (K=50000, decayPerMinute=0.94)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 55.00 | -4.3% |
| 7 | 690.00 | -4.2% |

### Decay rate -20% (slower decay) (K=50000, decayPerMinute=0.96)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 57.50 | +0.0% |
| 7 | 750.00 | +4.2% |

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
