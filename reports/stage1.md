# Stage 1 balance report

Generated 2026-11-10 18:48:53 by `lune run tools/sim/RunAll.luau`.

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
class (seeds 444, tools/sim/CalibrateReference.luau): boat 1.00, sloop 1.08, brig 1.16, frigate 1.33, galleon 1.17, ship_of_the_line 1.17, flagship 0.66, future_9 0.62, future_10 0.62; the
class of sea 10 takes sea 9's k. k is fitted without the bosses of seas 2-7: a sea's
boss opens T(n) after its gate and pays 10 M(n), so a trajectory slower than T(n) gets
it before its gate -- a cap near T(n) a bisection with the bosses would sink k under
(commit E). The verdict is on seeds 222, with the bosses.
Owner's invariant: income in coins a minute right after each gate over right before, least over every gate and trajectory: x1.00 (>= 1) -- PASS. Counted without the first-entry events' boosts (the caravan would hide a broken route at gate 4); with them: x1.00 (info).
Sea 1 of the model (no levels until gate 2, no ftueBoost): median 10.3 min; the time to sea 7 with the scenario's sea 1 (3.02 min) instead: 166.8 min (info).
Run (b) at r = 86 (the stage 1 closest fit), same k and seeds: sea 2 -> 3 -0.5% mean / +1.8% median, sea 3 -> 4 -18.1% mean / -13.6% median (info).
First-entry events (info): the caravan's coins over the coins boost, median 2.8% (p10 .. p90 1.2 .. 3.5%) of G(5); the northern lights' expected extra value on the fleet's next 3 departures, median 2.3% (p10 .. p90 0.6 .. 2.9%) of G(8) -- those departures bring a mutation with it in 13.2% of cases, without it 6.7% (+6.4 pp). Run (b) without the events at the same k: seas 3-7 12.1 / 22.4 / 45.8 / 107.2 / 186.6 min (with them 10.3 / 20.7 / 40.6 / 89.3 / 178.1); to sea 7 202.1 min (with them 174.1).
Level purchases cut time by 32.6%-60.1% vs run (a) over seas 2-9.
p10 .. p90 width in points of the target, (b) vs stage 1: 2: 42.3 (stage 1 38.3), 3: 51.2 (stage 1 51.7), 4: 46.3 (stage 1 49.6), 5: 43.9 (stage 1 59.0), 6: 50.9 (stage 1 65.8), 7: 53.8 (stage 1 52.1), 8: 55.2 (stage 1 59.7), 9: 52.7 (stage 1 38.5).
Wider than stage 1: seas 2, 7, 9 -- the criterion is the median, p10 .. p90 is for information (SPEC_SYSTEMS §11 sim 3, stage 2 edit 10); see run (d) for the events' share; what is left in (d) is the finds' luck (the eggs' section).
The reference wears items and buys the furthest sea's basic egg (commit D): chest, gift and bought eggs open, their finds are merged and worn, never sold; the chest share counts the chests' coins only.

### (a) No level purchases (rebuilds still bought)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.7 | +223.3% | 10.0 | +233.3% | 6.3 .. 11.7 | 0.0 | 0.0 | 84 | 12.1% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 9.0 | +50.7% | 9.0 | +50.0% | 6.8 .. 11.2 | 0.0 | 0.0 | 170 | 10.6% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 15.8 | +32.0% | 17.0 | +41.3% | 10.0 .. 20.2 | 0.0 | 0.0 | 184 | 12.4% | 4.6% | 100% | 0.0 | info |
| 4 -> 5 | 24 | 38.5 | +60.2% | 39.6 | +64.9% | 28.0 .. 47.8 | 0.0 | 0.0 | 173 | 10.1% | 0.9% | 100% | 2.0 | info |
| 5 -> 6 | 48 | 65.8 | +37.0% | 67.0 | +39.6% | 50.0 .. 80.0 | 0.0 | 0.0 | 207 | 14.0% | 4.6% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 141.8 | +47.7% | 157.0 | +63.5% | 92.6 .. 183.2 | 0.0 | 0.0 | 171 | 12.1% | 9.8% | 100% | 2.3 | info |
| 7 -> 8 | 192 | 339.1 | +76.6% | 358.0 | +86.5% | 224.2 .. 424.2 | 0.0 | 0.0 | 159 | 13.8% | 0.0% | 100% | 39.8 | info |
| 8 -> 9 | 384 | 929.7 | +142.1% | 954.2 | +148.5% | 675.2 .. 1144.5 | 0.0 | 0.0 | 111 | 12.2% | 0.0% | 100% | 77.1 | info |
| 9 -> 10 | 768 | 1858.7 | +142.0% | 1892.8 | +146.5% | 1383.3 .. 2294.0 | 0.0 | 0.0 | 111 | 13.5% | 0.0% | 100% | 196.1 | info |
Cumulative time to sea 7: mean 280.5 min, median 290.5 (p10 .. p90 220.6 .. 331.1) (target ~189 min) (info)

### (b) The game: levels per class, rebuilds, routes (checked)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.6 | +221.4% | 10.3 | +244.4% | 5.7 .. 11.7 | 0.0 | 0.0 | 84 | 12.2% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 6.1 | +1.6% | 6.2 | +3.5% | 4.7 .. 7.2 | 7.0 | 10.9 | 364 | 11.6% | 0.0% | 0% | -- | PASS |
| 3 -> 4 | 12 | 10.0 | -16.9% | 10.3 | -14.3% | 6.3 .. 12.5 | 7.2 | 10.8 | 388 | 9.2% | 3.2% | 100% | 0.0 | PASS |
| 4 -> 5 | 24 | 20.3 | -15.3% | 20.7 | -13.8% | 14.4 .. 25.5 | 7.2 | 10.8 | 431 | 11.4% | 1.7% | 100% | 0.5 | PASS |
| 5 -> 6 | 48 | 39.8 | -17.1% | 40.6 | -15.4% | 28.7 .. 49.7 | 7.6 | 10.9 | 458 | 12.2% | 3.3% | 100% | 0.0 | PASS |
| 6 -> 7 | 96 | 85.3 | -11.1% | 89.3 | -7.0% | 58.3 .. 107.1 | 7.7 | 10.8 | 487 | 10.7% | 6.5% | 100% | 0.4 | PASS |
| 7 -> 8 | 192 | 178.8 | -6.9% | 178.1 | -7.2% | 129.9 .. 233.3 | 7.7 | 10.6 | 465 | 16.4% | 0.0% | 100% | 12.8 | PASS |
| 8 -> 9 | 384 | 371.2 | -3.3% | 377.0 | -1.8% | 256.2 .. 468.0 | 7.9 | 10.9 | 409 | 15.8% | 0.0% | 100% | 19.5 | PASS |
| 9 -> 10 | 768 | 767.8 | -0.0% | 796.6 | +3.7% | 542.6 .. 947.6 | 7.9 | 10.9 | 409 | 15.1% | 0.0% | 100% | 51.0 | PASS |
Cumulative time to sea 7: mean 171.1 min, median 174.1 (p10 .. p90 139.2 .. 199.8) (target ~189 min) -- by the median: PASS

### (c) Disproven flat cost, one level table (comparison only)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.6 | +218.9% | 10.0 | +233.3% | 6.3 .. 11.7 | 0.0 | 0.0 | 84 | 12.2% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 5.9 | -2.1% | 6.1 | +2.5% | 4.1 .. 7.1 | 6.9 | 10.9 | 360 | 12.6% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 4.3 | -64.5% | 4.4 | -63.1% | 3.1 .. 5.4 | 22.8 | 23.6 | 859 | 11.3% | 3.4% | 97% | 0.0 | info |
| 4 -> 5 | 24 | 3.3 | -86.2% | 3.4 | -85.7% | 2.0 .. 4.4 | 38.7 | 36.8 | 1797 | 7.5% | 36.4% | 100% | 0.3 | info |
| 5 -> 6 | 48 | 4.8 | -90.1% | 5.1 | -89.4% | 2.8 .. 6.0 | 55.0 | 50.7 | 4544 | 8.7% | 3.4% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 6.9 | -92.8% | 7.4 | -92.3% | 4.8 .. 8.5 | 72.3 | 66.4 | 7998 | 10.3% | 6.4% | 100% | 0.0 | info |
| 7 -> 8 | 192 | 12.1 | -93.7% | 12.3 | -93.6% | 6.6 .. 17.0 | 88.0 | 81.2 | 10282 | 13.9% | 0.0% | 94% | 1.4 | info |
| 8 -> 9 | 384 | 22.3 | -94.2% | 21.5 | -94.4% | 7.0 .. 39.4 | 104.3 | 97.3 | 13465 | 29.4% | 0.0% | 86% | 8.0 | info |
| 9 -> 10 | 768 | 41.2 | -94.6% | 36.9 | -95.2% | 14.2 .. 69.7 | 121.8 | 113.2 | 32777 | 39.7% | 0.0% | 96% | 9.7 | info |
Cumulative time to sea 7: mean 34.7 min, median 35.6 (p10 .. p90 29.1 .. 39.1) (target ~189 min) (info)

### (d) Run (b) without voyage events (the events' share of the spread)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 12.3 | +311.1% | 12.3 | +311.1% | 12.3 .. 12.3 | 0.0 | 0.0 | 84 | 0.0% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 7.5 | +24.3% | 7.6 | +27.3% | 7.2 .. 7.6 | 7.1 | 11.0 | 378 | 0.0% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 12.4 | +2.9% | 12.5 | +3.8% | 11.6 .. 12.8 | 7.4 | 11.0 | 394 | 0.0% | 2.5% | 100% | 0.0 | info |
| 4 -> 5 | 24 | 24.8 | +3.3% | 25.1 | +4.7% | 22.7 .. 26.3 | 7.5 | 11.0 | 458 | 0.0% | 1.2% | 100% | 0.0 | info |
| 5 -> 6 | 48 | 49.0 | +2.1% | 49.3 | +2.7% | 44.9 .. 53.3 | 7.9 | 11.0 | 483 | 0.0% | 3.3% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 100.7 | +4.9% | 99.7 | +3.9% | 90.2 .. 114.1 | 8.0 | 11.0 | 507 | 0.0% | 6.5% | 100% | 0.7 | info |
| 7 -> 8 | 192 | 227.6 | +18.5% | 229.5 | +19.5% | 180.7 .. 267.9 | 7.9 | 11.0 | 501 | 0.0% | 0.0% | 100% | 18.4 | info |
| 8 -> 9 | 384 | 452.1 | +17.7% | 459.6 | +19.7% | 352.7 .. 541.8 | 8.0 | 11.0 | 468 | 0.0% | 0.0% | 100% | 21.8 | info |
| 9 -> 10 | 768 | 971.4 | +26.5% | 978.8 | +27.5% | 753.4 .. 1169.4 | 8.0 | 11.0 | 448 | 0.0% | 0.0% | 100% | 58.1 | info |
Cumulative time to sea 7: mean 206.6 min, median 207.3 (p10 .. p90 192.2 .. 221.0) (target ~189 min) (info)

### The reference buys eggs (commit D, info)

SPEC_SYSTEMS §1: an egg is bought when it brings the gate nearer, by its expected gain (the pool by the rarity shares at the player's luck, each find where «Надеть» would put it). Finds are merged and worn, never sold; chest and gift eggs open too.

| Sea | Eggs bought, median | Eggs opened (bought, chests, gifts), median (p10 .. p90) | Coins on eggs / (levels + classes + eggs), median | Eggs the main purchase | Worn items' share of income at the gate, median |
| --- | --- | --- | --- | --- | --- |
| 2 | 0 | 1 (0 .. 2) | 0% | 0 of 200 | 3% |
| 3 | 1 | 2 (0 .. 7) | 7% | 0 of 200 | 9% |
| 4 | 1 | 2 (0 .. 11) | 3% | 0 of 200 | 13% |
| 5 | 4 | 4 (1 .. 14) | 6% | 0 of 200 | 18% |
| 6 | 47 | 48 (28 .. 69) | 28% | 0 of 200 | 39% |
| 7 | 56 | 56 (21 .. 141) | 19% | 2 of 200 | 50% |
| 8 | 0 | 1 (0 .. 2) | 0% | 0 of 200 | 52% |
| 9 | 0 | 2 (0 .. 4) | 0% | 0 of 200 | 53% |

Over the launch's seas 2-7, eggs take a median 20% of the coins spent on purchases.
Most shop eggs at one instant, per trajectory: median 12 (p10 .. p90 6 .. 30); the most 107 (seed 314, sea 7, minute 375). No shop egg while a find that raises the income waits for a ship at sea (the expectation counts what is worn), so the coins saved meanwhile go at once when the ship docks.
Model check: hold copies «Надеть» or a merge would still take at a gate, over all 200 trajectories: 0 -- PASS.
p10 .. p90 width by sea, min, run (b) / run (d) without voyage events -- the rest of (d) is the finds' luck: 2: 3 / 0; 3: 6 / 1; 4: 11 / 4; 5: 21 / 8; 6: 49 / 24; 7: 103 / 87; 8: 212 / 189; 9: 405 / 416.

### The bosses of seas 2-7 (commit E, info)

A sea's boss opens 1 x T(n) of play after its gate (sea 2: not before 11:00 of the scenario's clock); the requirement is its class in the sea's weakest commons; the first win pays 10 M of its sea and a rare find. The reference fights as soon as its fleet is strong enough; an egg for a boss is the purchase of the eggs that reach the requirement, paid back by the boss's coins, not while a find that raises the power waits for a ship at sea. One day: no repeats.

| Sea | Requirement | Bosses' share of the sea's income, median (p10 .. p90) | First win, min after the sea's gate, median (p10 .. p90) | Opened before the next gate | Eggs bought for it, median (p10 .. p90, max) | Won |
| --- | --- | --- | --- | --- | --- | --- |
| 2 | 80 | 0% (0 .. 0%) | 8.5 (8.0 .. 9.9) | 0 of 200 | 0 (0 .. 0, 0) | 200 of 200 |
| 3 | 450 | 11% (10 .. 44%) | 13.7 (12.2 .. 16.2) | 37 of 200 | 1 (0 .. 6, 14) | 200 of 200 |
| 4 | 4K | 6% (0 .. 26%) | 26.7 (24.4 .. 31.7) | 53 of 200 | 1 (0 .. 11, 21) | 200 of 200 |
| 5 | 22.5K | 3% (0 .. 15%) | 48.7 (48.1 .. 51.0) | 38 of 200 | 2 (0 .. 7, 19) | 200 of 200 |
| 6 | 163K | 1% (1 .. 8%) | 96.6 (96.1 .. 100.3) | 75 of 200 | 0 (0 .. 0, 4) | 200 of 200 |
| 7 | 1.04M | 1% (0 .. 4%) | 192.7 (192.2 .. 199.3) | 78 of 200 | 0 (0 .. 0, 2) | 199 of 200 |

Boarders (seas 5+, commit 5.2): the effective power is the fleet power x (1 + their boss damage). Decided by them: at the first win the bare fleet power fell short. And the same seeds, as far, with the bare fleet power in the check:

| Sea | Decided by the boarders | First win with them, median (p10 .. p90) | Without, median (p10 .. p90) | Earlier / later / same |
| --- | --- | --- | --- | --- |
| 5 | 9 of 200 | 48.7 (48.1 .. 51.0) | 48.7 (48.1 .. 51.0) | 0 / 0 / 200 |
| 6 | 0 of 200 | 96.6 (96.1 .. 100.3) | 96.6 (96.1 .. 100.3) | 3 / 6 / 191 |
| 7 | 6 of 199 | 192.7 (192.2 .. 199.3) | 192.7 (192.2 .. 201.8) | 10 / 3 / 185 |

With the bosses opening at T(n)/2 (question 12's variant (а)), same k: 3: -44%; 4: -25%; 5: -21%; 6: -14%; 7: -6% by the median.

### The first rainbow merge (stage 3 part 5, reading 2)

The furthest open sea at the reference's first gold -> rainbow merge: median never (p10 .. p90 7 .. never, earliest 6); minute of play, of those with one: 328 (224 .. 344); with one by sea 7: 21 of 200. Reading 2 (rainbow merging stays open from sea 1: the median sea is 5 or later): PASS -- a check of the reading, not in the overall verdict.

### The shipyard's engine (stage 3 commit 5.6b)

Two engines worn on the fleet, minutes after gate 7: median 82.1 (p10 .. p90 35.7 .. 147.5); never: 0 of 200 trajectories in sea 7. Engines bought at the shipyard: median 1 (p10 .. p90 0 .. 2) (info).

### Pets (stage 3 commit 5.3)

| Gate | Coins bonus, median (p10 .. p90) | Share of the fleet's income | Luck bonus, median (p10 .. p90) | At the coins cap | At the luck cap |
| --- | --- | --- | --- | --- | --- |
| 4 | +0.0% (0.0 .. 0.0) | 0.0% | +0.0% (0.0 .. 1.7) | 0 of 200 | 0 of 200 |
| 5 | +0.0% (0.0 .. 0.9) | 0.0% | +0.0% (0.0 .. 4.8) | 1 of 200 | 0 of 200 |
| 6 | +0.0% (0.0 .. 2.4) | 0.0% | +0.0% (0.0 .. 4.8) | 1 of 200 | 0 of 200 |
| 7 | +2.4% (0.0 .. 9.0) | 2.3% | +0.0% (0.0 .. 4.8) | 2 of 200 | 0 of 200 |
| 8 | +2.6% (0.0 .. 9.0) | 2.6% | +0.0% (0.0 .. 13.2) | 2 of 200 | 1 of 200 |
| 9 | +2.6% (0.0 .. 9.0) | 2.6% | +0.0% (0.0 .. 13.2) | 2 of 200 | 1 of 200 |
| 10 | +3.7% (0.0 .. 10.0) | 3.5% | +0.0% (0.0 .. 15.6) | 2 of 200 | 1 of 200 |

### The warehouse by the furthest sea (commit F, checked)

A fleet return: the cargo of every ship sailing for one resource, one voyage each, at each departure; a trajectory's largest over the sea. One «Продать всё» a return is enough when it fits the capacity (the owner's check, on every trajectory). The table is two of the largest over 200 trajectories on seeds 444 (tools/sim/WarehouseCapacity.luau); the largest of 200 is a tail value -- the luckiest finds -- and moves with the seed set, while p90 holds (sea 5: p90 4 534 on seeds 444), so on these seeds a sea can hold fewer than two of its largest.

| Sea | Largest return: p10 .. p90 (median) | p99 | Max | Capacity | Max returns it holds | One fits | Two fit | OK |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 28 .. 28 (28) | 28 | 28 | 200 | 7.14 | 200 of 200 | 200 of 200 | PASS |
| 2 | 152 .. 171 (152) | 196 | 265 | 540 | 2.04 | 200 of 200 | 200 of 200 | PASS |
| 3 | 440 .. 536 (468) | 626 | 809 | 1600 | 1.98 | 200 of 200 | 199 of 200 | PASS |
| 4 | 1216 .. 1557 (1309) | 2113 | 2163 | 5000 | 2.31 | 200 of 200 | 200 of 200 | PASS |
| 5 | 3486 .. 4482 (3779) | 5956 | 6118 | 15000 | 2.45 | 200 of 200 | 200 of 200 | PASS |
| 6 | 8754 .. 11895 (9814) | 15241 | 16939 | 44000 | 2.60 | 200 of 200 | 200 of 200 | PASS |
| 7 | 18323 .. 26874 (21110) | 35707 | 51651 | 94000 | 1.82 | 200 of 200 | 198 of 200 | PASS |
| 8 | 11892 .. 25042 (20229) | 34178 | 40404 | 94000 | 2.33 | 200 of 200 | 200 of 200 | PASS |
| 9 | 10568 .. 15622 (11978) | 19592 | 29136 | 94000 | 3.23 | 200 of 200 | 200 of 200 | PASS |

Fewer than two of a trajectory's largest fit: sea 3 (1 of 200), sea 7 (2 of 200) -- one always fits.
The config holds the table re-derived on seeds 444 (200 / 540 / 1600 / 5000 / 15000 / 44000 / 94000 / 94000 / 94000 / 94000): PASS.

### §11 sim 8: the class of every sea is needed

| Variant | Sea | Median, min (variant) | Median, min (reference) | Not faster | OK |
| --- | --- | --- | --- | --- | --- |
| never rebuilds (50 trajectories, stopped at 3000 min of play; "never": most did not get there) | 3-9 | 3: 12.1 vs 10.3; 4: 187.6 vs 20.7; 5: 1187.5 vs 40.6; 6: never vs 89.3; 7: never vs 178.1; 8: never vs 377.0; 9: never vs 796.6 | (after "vs") | yes | PASS |
| skips the sloop (sea 3) | 3 | 12.2 | 10.3 | yes | PASS |
| skips the brig (sea 4) | 4 | 37.7 | 20.7 | yes | PASS |
| skips the frigate (sea 5) | 5 | 91.1 | 40.6 | yes | PASS |
| skips the galleon (sea 6) | 6 | 161.3 | 89.3 | yes | PASS |
| skips the ship_of_the_line (sea 7) | 7 | 350.3 | 178.1 | yes | PASS |
| skips the flagship (sea 8) | 8 | 643.5 | 377.0 | yes | PASS |
| skips the future_9 (sea 9) | 9 | 1891.9 | 796.6 | yes | PASS |

### §11 sim 7: the reference with gifts for play time (info)

SPEC_ENGAGEMENT §3.1, one day: 12 gifts in the first 120 minutes of play, each at its minute; M of the furthest sea at the moment; eggs open and their finds are worn (commit D), luck x2 acts on the rolls, the gold chest rolls with V = 10 M on its own generator. A player who crosses 00:00 UTC without a break gets a second set within the first 240 minutes: not modelled, so the gain is understated for them. Gifts stop at minute 120; later seas only carry the shift.

| Sea -> gate | Median without gifts (p10 .. p90), min | With gifts | Gifts from 10:00 |
| --- | --- | --- | --- |
| 1 -> 2 (info) | 10.3 (5.7 .. 11.7) | 2.0 (2.0 .. 2.0) | 10.3 (5.7 .. 11.7) |
| 2 -> 3 | 6.2 (4.7 .. 7.2) | 6.1 (3.8 .. 7.0) | 6.2 (4.7 .. 7.2) |
| 3 -> 4 | 10.3 (6.3 .. 12.5) | 6.9 (5.0 .. 9.6) | 8.6 (5.4 .. 9.9) |
| 4 -> 5 | 20.7 (14.4 .. 25.5) | 15.3 (11.8 .. 19.0) | 17.4 (11.2 .. 19.4) |
| 5 -> 6 | 40.6 (28.7 .. 49.7) | 40.3 (27.5 .. 47.9) | 34.1 (21.9 .. 43.7) |
| 6 -> 7 | 89.3 (58.3 .. 107.1) | 52.8 (38.4 .. 71.6) | 59.9 (43.2 .. 74.7) |

Seas 2-6 (gate 2 to gate 7), paired on seeds 222: with gifts 44.9 min faster (p10 .. p90 3.4 .. 71.5), 200 pairs; gifts from 10:00 42.7 min faster (p10 .. p90 6.8 .. 67.2), 200 pairs. Sea 1 is info: the reference lasts 10.3 min there without ftueBoost against the scenario's 3:01, and gift 1 (3 M(1) = 999.9) almost pays gate 2.
Time to sea 7 (info): 174.1 min without gifts, 120.0 with them, 135.7 with gifts from 10:00 (medians).
Gifts' coins as a share of a sea's income, median (their eggs, items and luck bring no coins: their finds are worn): 1: 87.7% (200 trajectories); 2: 0.0% (190 trajectories); 3: 35.1% (198 trajectories); 4: 34.3% (200 trajectories); 5: 0.0% (199 trajectories); 6: 21.4% (200 trajectories); 7: 3.1% (80 trajectories).
The gold chest of gift 12 (its coins x2 boost counted as the sales' extra coins; came in sea 6: 138, sea 7: 62): median 58.3 M of its sea (p10 .. p90 0.0 .. 155.6 M); in sea 6, median 64% of G(7) (p10 .. p90 0 .. 162%; a boost's coins after gate 7 included); 68% of all gifts' coins (median of trajectories).
The paired difference also carries voyage-event noise (gifts change the timing, so the draws diverge); the gifts' own spread, without voyage events (against run (d)): 51.1 min faster (p10 .. p90 18.1 .. 84.2), 200 pairs.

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
| 7 | shared | 360.0 | 660.0 | 1.83x |

Sharing the market never speeds the gate up (>=1x) in every sampled sea, and an own market is exactly 1.00x -- PASS

## Sensitivity: +/-20% to K and to decay rate (SPEC_SYSTEMS §11 sim 5)

### Baseline (K=50000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | (baseline) |
| 4 | 60.00 | (baseline) |
| 7 | 660.00 | (baseline) |

### K +20% (deeper market) (K=60000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 12.67 | -2.6% |
| 4 | 57.50 | -4.2% |
| 7 | 600.00 | -9.1% |

### K -20% (shallower market) (K=40000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 65.00 | +8.3% |
| 7 | 720.00 | +9.1% |

### Decay rate +20% (faster decay) (K=50000, decayPerMinute=0.94)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 57.50 | -4.2% |
| 7 | 630.00 | -4.5% |

### Decay rate -20% (slower decay) (K=50000, decayPerMinute=0.96)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 62.50 | +4.2% |
| 7 | 690.00 | +4.5% |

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
