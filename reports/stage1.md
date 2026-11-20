# Stage 1 balance report

Generated 2026-11-20 13:46:57 by `lune run tools/sim/RunAll.luau`.

Verifies the SPEC_SYSTEMS §11 invariants: egg rarity shares and the pity
guarantee hit rate (OpenEggs), merge combinatorics (MergeChains), gate
time doubling (GateTiming), the chest pity guarantee (ChestPity), a
reference player's time to each gate (ReferencePlayer), market
prices and resource-switching (MarketCrowding), crowds of reference
players with items on the shared markets and one player with the
server's events for information (ServerEvents), and K/decay
sensitivity (Sensitivity), and an early estimate of the stage 2
first-minutes window (FtueEstimate). ReferencePlayer sails ship classes
(stage 3 part 1, with §11 sim 8: the class of every sea is needed);
it wears items and buys eggs (stage 3, commit D) -- see its own section.
EggStream: the owner's egg check with the forge's free kind change and
the slot limit (stage 3 commit 5.5, owner's answer 19). CatalogCaps:
the book's section rewards against the cap of the owner's catalog rule
(stage 3 commit I).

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
level table for every class; (d) run (b) without voyage events and the server's.
Every run gets the seas' first-entry events (stage 3 plan, part 3,
decision 2): the gate marks one, it waits until 10:00 of play and
comes with a gate or a return, one per trigger (SeaEvents).
Every run but (d) gets the server's storms (owner's answer 24, stage 4
plan, S2b): config.storms' interval, length and multiplier, from 10:00
of play on the scenario's clock (10:00 plus the sea-1 lag behind the
scenario's gate 2), and a lone player's storm goal with its silver egg;
and the market event (owner's answer 29, M2): config.market.event, once
an hour x2 to the base of a shared resource of a sea open to it, from
10:00 of play on the same clock.
The storm share: of a departure in a storm with an event, the storm's
(mult - 1) / mult of its chest's coins and of its mutation's extra
revenue, over the sea's income (the chest share counts coins the same
way, and holds the storm's chests too: their storm part is in both).

r = 84 units/min per ship at level 0, c0 = 10 (owner). k of each
class (seeds 444, tools/sim/CalibrateReference.luau): boat 1.00, sloop 0.91, brig 0.99, frigate 1.00, galleon 0.88, ship_of_the_line 0.85, flagship 0.49, future_9 0.43, future_10 0.43; the
class of sea 10 takes sea 9's k. k is fitted without the bosses of seas 2-7: a sea's
boss opens T(n) after its gate and pays 10 M(n), so a trajectory slower than T(n) gets
it before its gate -- a cap near T(n) a bisection with the bosses would sink k under
(commit E). The verdict is on seeds 222, with the bosses.
Owner's invariant: income in coins a minute right after each gate over right before, least over every gate and trajectory: x1.00 (>= 1) -- PASS. Counted without the first-entry events' boosts (the caravan would hide a broken route at gate 4); with them: x1.00 (info).
The storms' share of income (owner's answer 24: within 10-15%, as the chests'), mean over seas 3-9: 11.6% -- PASS; a trajectory's mean over seas 3-9 (info): median 11.7%, p10-p90 5.4-18.6%; by sea, the mean (info; over trajectories): 3: 11.9% (median 5.2, p10-p90 0.0-34.3), 4: 11.4% (median 6.8, p10-p90 0.0-26.4), 5: 11.9% (median 5.7, p10-p90 0.0-30.3), 6: 8.5% (median 3.1, p10-p90 0.0-23.1), 7: 11.8% (median 5.3, p10-p90 0.0-31.2), 8: 13.2% (median 10.6, p10-p90 1.4-30.9), 9: 12.7% (median 10.7, p10-p90 2.6-22.7).
Sea 1 of the model (no levels until gate 2, no ftueBoost): median 10.3 min; the time to sea 7 with the scenario's sea 1 (3.02 min) instead: 169.5 min (info).
Run (b) at r = 86 (the stage 1 closest fit), same k and seeds: sea 2 -> 3 -0.5% mean / +1.8% median, sea 3 -> 4 -18.8% mean / -12.1% median (info).
First-entry events (info): the caravan's coins over the coins boost, median 2.6% (p10 .. p90 1.1 .. 5.6%) of G(5); the northern lights' expected extra value on the fleet's next 3 departures, median 1.7% (p10 .. p90 0.5 .. 2.5%) of G(8) -- those departures bring a mutation with it in 13.2% of cases, without it 6.7% (+6.4 pp). Run (b) without the events at the same k: seas 3-7 12.0 / 22.8 / 49.0 / 106.5 / 191.7 min (with them 10.5 / 21.1 / 44.0 / 90.8 / 185.1); to sea 7 203.6 min (with them 176.9).
Level purchases cut time by 31.5%-63.7% vs run (a) over seas 2-9.
p10 .. p90 width in points of the target, (b) vs stage 1: 2: 42.3 (stage 1 38.3), 3: 52.5 (stage 1 51.7), 4: 55.9 (stage 1 49.6), 5: 53.9 (stage 1 59.0), 6: 57.2 (stage 1 65.8), 7: 52.9 (stage 1 52.1), 8: 67.7 (stage 1 59.7), 9: 62.8 (stage 1 38.5).
Wider than stage 1: seas 2, 3, 4, 7, 8, 9 -- the criterion is the median, p10 .. p90 is for information (SPEC_SYSTEMS §11 sim 3, stage 2 edit 10); see run (d) for the events' share; what is left in (d) is the finds' luck (the eggs' section).
The reference wears items and buys the furthest sea's basic egg (commit D): chest, gift and bought eggs open, their finds are merged and worn, never sold; the chest share counts the chests' coins only.

### (a) No level purchases (rebuilds still bought)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | Storm share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.7 | +223.3% | 10.0 | +233.3% | 6.3 .. 11.7 | 0.0 | 0.0 | 84 | 12.0% | 0.0% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 8.9 | +48.3% | 9.0 | +50.0% | 6.8 .. 11.2 | 0.0 | 0.0 | 171 | 10.3% | 1.9% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 15.3 | +27.2% | 16.0 | +33.3% | 8.0 .. 21.6 | 0.0 | 0.0 | 155 | 16.1% | 11.5% | 4.6% | 100% | 0.0 | info |
| 4 -> 5 | 24 | 36.7 | +53.1% | 38.2 | +59.4% | 23.4 .. 48.2 | 0.0 | 0.0 | 148 | 13.3% | 9.8% | 0.9% | 100% | 1.9 | info |
| 5 -> 6 | 48 | 71.4 | +48.7% | 74.0 | +54.2% | 43.0 .. 98.9 | 0.0 | 0.0 | 160 | 12.0% | 9.6% | 4.7% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 155.6 | +62.1% | 164.0 | +70.8% | 90.3 .. 210.0 | 0.0 | 0.0 | 134 | 15.0% | 8.9% | 9.7% | 100% | 4.4 | info |
| 7 -> 8 | 192 | 373.0 | +94.3% | 384.2 | +100.1% | 238.0 .. 492.0 | 0.0 | 0.0 | 122 | 15.9% | 10.8% | 0.0% | 100% | 43.5 | info |
| 8 -> 9 | 384 | 960.2 | +150.1% | 1012.2 | +163.6% | 587.0 .. 1235.0 | 0.0 | 0.0 | 86 | 17.8% | 13.5% | 0.0% | 100% | 79.7 | info |
| 9 -> 10 | 768 | 2085.7 | +171.6% | 2087.7 | +171.8% | 1419.7 .. 2624.3 | 0.0 | 0.0 | 84 | 16.0% | 13.1% | 0.0% | 100% | 209.5 | info |
Cumulative time to sea 7: mean 297.6 min, median 299.2 (p10 .. p90 222.0 .. 361.9) (target ~189 min) (info)

### (b) The game: levels per class, rebuilds, routes (checked)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | Storm share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.6 | +221.4% | 10.3 | +244.4% | 5.7 .. 11.7 | 0.0 | 0.0 | 84 | 12.2% | 0.0% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 6.1 | +1.6% | 6.2 | +3.5% | 4.7 .. 7.2 | 7.0 | 10.9 | 364 | 11.6% | 0.0% | 0.0% | 0% | -- | PASS |
| 3 -> 4 | 12 | 9.8 | -18.7% | 10.5 | -12.8% | 6.3 .. 12.6 | 6.9 | 10.7 | 320 | 12.9% | 11.9% | 3.2% | 99% | 0.0 | PASS |
| 4 -> 5 | 24 | 20.1 | -16.2% | 21.1 | -12.1% | 12.5 .. 26.0 | 7.2 | 10.8 | 352 | 13.0% | 11.4% | 1.9% | 100% | 0.6 | PASS |
| 5 -> 6 | 48 | 41.7 | -13.1% | 44.0 | -8.3% | 27.6 .. 53.4 | 7.5 | 10.8 | 353 | 16.2% | 11.9% | 3.3% | 100% | 0.0 | PASS |
| 6 -> 7 | 96 | 87.8 | -8.5% | 90.8 | -5.4% | 61.0 .. 115.9 | 7.7 | 10.8 | 369 | 15.0% | 8.5% | 6.4% | 100% | 0.6 | PASS |
| 7 -> 8 | 192 | 182.8 | -4.8% | 185.1 | -3.6% | 130.4 .. 231.9 | 7.8 | 10.8 | 376 | 19.1% | 11.8% | 0.0% | 99% | 12.9 | PASS |
| 8 -> 9 | 384 | 368.4 | -4.1% | 367.2 | -4.4% | 249.2 .. 509.3 | 7.8 | 10.9 | 348 | 19.4% | 13.2% | 0.0% | 100% | 19.4 | PASS |
| 9 -> 10 | 768 | 758.0 | -1.3% | 757.8 | -1.3% | 520.3 .. 1002.3 | 7.9 | 10.9 | 362 | 18.8% | 12.7% | 0.0% | 100% | 43.7 | PASS |
Cumulative time to sea 7: mean 175.1 min, median 176.9 (p10 .. p90 142.3 .. 211.2) (target ~189 min) -- by the median: PASS

### (c) Disproven flat cost, one level table (comparison only)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | Storm share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 9.6 | +218.9% | 10.0 | +233.3% | 6.3 .. 11.7 | 0.0 | 0.0 | 84 | 12.2% | 0.0% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 5.9 | -2.1% | 6.1 | +2.5% | 4.1 .. 7.1 | 6.9 | 10.9 | 360 | 12.6% | 0.0% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 4.6 | -61.8% | 4.8 | -60.2% | 3.1 .. 6.1 | 23.2 | 23.6 | 734 | 14.1% | 6.7% | 3.3% | 98% | 0.0 | info |
| 4 -> 5 | 24 | 3.5 | -85.6% | 3.6 | -85.0% | 1.9 .. 4.8 | 39.1 | 37.0 | 1644 | 10.0% | 10.4% | 29.9% | 100% | 0.2 | info |
| 5 -> 6 | 48 | 5.0 | -89.5% | 5.5 | -88.6% | 2.5 .. 6.7 | 55.5 | 51.1 | 3581 | 14.1% | 11.0% | 3.4% | 98% | 0.0 | info |
| 6 -> 7 | 96 | 7.1 | -92.6% | 7.5 | -92.2% | 4.4 .. 9.2 | 72.4 | 66.4 | 6404 | 11.8% | 8.9% | 6.4% | 100% | 0.0 | info |
| 7 -> 8 | 192 | 13.0 | -93.2% | 12.2 | -93.6% | 7.5 .. 19.7 | 88.5 | 81.6 | 8473 | 14.8% | 10.8% | 0.0% | 96% | 2.3 | info |
| 8 -> 9 | 384 | 21.6 | -94.4% | 20.9 | -94.6% | 6.5 .. 38.1 | 104.8 | 97.7 | 11987 | 28.1% | 14.8% | 0.0% | 88% | 4.6 | info |
| 9 -> 10 | 768 | 32.6 | -95.8% | 30.5 | -96.0% | 12.3 .. 51.8 | 121.4 | 113.0 | 26184 | 48.2% | 21.5% | 0.0% | 92% | 5.4 | info |
Cumulative time to sea 7: mean 35.6 min, median 36.2 (p10 .. p90 30.1 .. 40.2) (target ~189 min) (info)

### (d) Run (b) without voyage events, storms and the market event (the events' share of the spread)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | Storm share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 12.3 | +311.1% | 12.3 | +311.1% | 12.3 .. 12.3 | 0.0 | 0.0 | 84 | 0.0% | 0.0% | 0.0% | 0% | -- | info |
| 2 -> 3 | 6 | 7.5 | +24.3% | 7.6 | +27.3% | 7.2 .. 7.6 | 7.1 | 11.0 | 378 | 0.0% | 0.0% | 0.0% | 0% | -- | info |
| 3 -> 4 | 12 | 12.6 | +5.0% | 12.6 | +5.3% | 12.3 .. 12.9 | 7.2 | 11.0 | 324 | 0.0% | 0.0% | 2.4% | 100% | 0.0 | info |
| 4 -> 5 | 24 | 27.0 | +12.5% | 26.9 | +12.0% | 25.0 .. 29.6 | 7.6 | 11.0 | 369 | 0.0% | 0.0% | 1.1% | 100% | 0.0 | info |
| 5 -> 6 | 48 | 58.2 | +21.3% | 58.5 | +21.8% | 51.8 .. 64.3 | 8.0 | 11.0 | 375 | 0.0% | 0.0% | 3.3% | 100% | 0.0 | info |
| 6 -> 7 | 96 | 117.7 | +22.6% | 116.8 | +21.6% | 100.6 .. 135.8 | 8.0 | 11.0 | 407 | 0.0% | 0.0% | 6.5% | 100% | 1.7 | info |
| 7 -> 8 | 192 | 266.7 | +38.9% | 265.8 | +38.4% | 215.0 .. 320.3 | 8.0 | 11.0 | 416 | 0.0% | 0.0% | 0.0% | 100% | 23.3 | info |
| 8 -> 9 | 384 | 541.6 | +41.0% | 549.2 | +43.0% | 431.2 .. 654.7 | 8.0 | 11.0 | 390 | 0.0% | 0.0% | 0.0% | 100% | 30.1 | info |
| 9 -> 10 | 768 | 1149.3 | +49.6% | 1162.9 | +51.4% | 903.6 .. 1385.8 | 8.0 | 11.0 | 367 | 0.0% | 0.0% | 0.0% | 100% | 69.0 | info |
Cumulative time to sea 7: mean 235.4 min, median 235.4 (p10 .. p90 210.7 .. 259.8) (target ~189 min) (info)

### The reference buys eggs (commit D, info)

SPEC_SYSTEMS §1: an egg is bought when it brings the gate nearer, by its expected gain (the pool by the rarity shares at the player's luck, each find where «Надеть» would put it). Finds are merged and worn, never sold; chest and gift eggs open too.

| Sea | Eggs bought, median | Eggs opened (bought, chests, gifts), median (p10 .. p90) | Coins on eggs / (levels + classes + eggs), median | Eggs the main purchase | Worn items' share of income at the gate, median |
| --- | --- | --- | --- | --- | --- |
| 2 | 0 | 1 (0 .. 2) | 0% | 0 of 200 | 3% |
| 3 | 1 | 2 (1 .. 7) | 7% | 0 of 200 | 9% |
| 4 | 2 | 3 (1 .. 15) | 6% | 0 of 200 | 15% |
| 5 | 5 | 5 (1 .. 20) | 8% | 0 of 200 | 20% |
| 6 | 45 | 47 (26 .. 71) | 27% | 0 of 200 | 41% |
| 7 | 59 | 60 (19 .. 136) | 20% | 2 of 200 | 52% |
| 8 | 0 | 3 (1 .. 6) | 0% | 0 of 200 | 58% |
| 9 | 0 | 6 (2 .. 12) | 0% | 0 of 200 | 61% |

Over the launch's seas 2-7, eggs take a median 21% of the coins spent on purchases.
Most shop eggs at one instant, per trajectory: median 14 (p10 .. p90 6 .. 30); the most 107 (seed 242, sea 7, minute 350). No shop egg while a find that raises the income waits for a ship at sea (the expectation counts what is worn), so the coins saved meanwhile go at once when the ship docks.
Model check: hold copies «Надеть» or a merge would still take at a gate, over all 200 trajectories: 0 -- PASS.
p10 .. p90 width by sea, min, run (b) / run (d) without voyage events -- the rest of (d) is the finds' luck: 2: 3 / 0; 3: 6 / 1; 4: 13 / 5; 5: 26 / 13; 6: 55 / 35; 7: 102 / 105; 8: 260 / 223; 9: 482 / 482.

### The bosses of seas 2-7 (commit E, info)

A sea's boss opens 1 x T(n) of play after its gate (sea 2: not before 11:00 of the scenario's clock); the requirement is its class in the sea's weakest commons; the first win pays 10 M of its sea and a rare find. The reference fights as soon as its fleet is strong enough; an egg for a boss is the purchase of the eggs that reach the requirement, paid back by the boss's coins, not while a find that raises the power waits for a ship at sea. One day: no repeats.

| Sea | Requirement | Bosses' share of the sea's income, median (p10 .. p90) | First win, min after the sea's gate, median (p10 .. p90) | Opened before the next gate | Eggs bought for it, median (p10 .. p90, max) | Won |
| --- | --- | --- | --- | --- | --- | --- |
| 2 | 80 | 0% (0 .. 0%) | 8.6 (8.0 .. 9.9) | 0 of 200 | 0 (0 .. 0, 0) | 200 of 200 |
| 3 | 450 | 11% (9 .. 43%) | 13.5 (12.2 .. 16.9) | 38 of 200 | 1 (0 .. 4, 14) | 200 of 200 |
| 4 | 4K | 6% (0 .. 28%) | 26.2 (24.2 .. 31.6) | 63 of 200 | 2 (0 .. 13, 21) | 200 of 200 |
| 5 | 22.5K | 3% (0 .. 16%) | 48.8 (48.1 .. 51.4) | 78 of 200 | 3 (0 .. 17, 25) | 200 of 200 |
| 6 | 163K | 1% (0 .. 8%) | 96.7 (96.1 .. 99.9) | 77 of 200 | 0 (0 .. 0, 6) | 200 of 200 |
| 7 | 1.04M | 1% (0 .. 4%) | 192.8 (192.1 .. 203.7) | 84 of 200 | 0 (0 .. 0, 21) | 200 of 200 |

Boarders (seas 5+, commit 5.2): the effective power is the fleet power x (1 + their boss damage). Decided by them: at the first win the bare fleet power fell short. And the same seeds, as far, with the bare fleet power in the check:

| Sea | Decided by the boarders | First win with them, median (p10 .. p90) | Without, median (p10 .. p90) | Earlier / later / same |
| --- | --- | --- | --- | --- |
| 5 | 13 of 200 | 48.8 (48.1 .. 51.4) | 48.8 (48.1 .. 51.4) | 0 / 1 / 199 |
| 6 | 2 of 200 | 96.7 (96.1 .. 99.9) | 96.6 (96.1 .. 100.0) | 7 / 8 / 185 |
| 7 | 8 of 200 | 192.8 (192.1 .. 203.7) | 192.8 (192.2 .. 216.5) | 14 / 7 / 179 |

With the bosses opening at T(n)/2 (question 12's variant (а)), same k: 3: -43%; 4: -26%; 5: -21%; 6: -17%; 7: -6% by the median.

### The first rainbow merge (stage 3 part 5, reading 2)

The furthest open sea at the reference's first gold -> rainbow merge: median never (p10 .. p90 never .. never, earliest 6); minute of play, of those with one: 332 (291 .. 352); with one by sea 7: 12 of 200. Reading 2 (rainbow merging stays open from sea 1: the median sea is 5 or later): PASS -- a check of the reading, not in the overall verdict.

### The shipyard's engine (stage 3 commit 5.6b)

Two engines worn on the fleet, minutes after gate 7: median 86.6 (p10 .. p90 33.9 .. 134.6); never: 0 of 200 trajectories in sea 7. Engines bought at the shipyard: median 1 (p10 .. p90 0 .. 2) (info).

### Pets (stage 3 commit 5.3)

| Gate | Coins bonus, median (p10 .. p90) | Share of the fleet's income | Luck bonus, median (p10 .. p90) | At the coins cap | At the luck cap |
| --- | --- | --- | --- | --- | --- |
| 4 | +0.0% (0.0 .. 0.0) | 0.0% | +0.0% (0.0 .. 1.7) | 0 of 200 | 0 of 200 |
| 5 | +0.0% (0.0 .. 0.9) | 0.0% | +0.0% (0.0 .. 4.8) | 0 of 200 | 0 of 200 |
| 6 | +0.0% (0.0 .. 2.4) | 0.0% | +0.0% (0.0 .. 4.8) | 0 of 200 | 0 of 200 |
| 7 | +1.9% (0.0 .. 7.6) | 1.9% | +0.0% (0.0 .. 4.8) | 1 of 200 | 0 of 200 |
| 8 | +2.4% (0.0 .. 7.6) | 2.3% | +0.0% (0.0 .. 13.2) | 1 of 200 | 0 of 200 |
| 9 | +2.4% (0.0 .. 9.0) | 2.3% | +0.0% (0.0 .. 13.2) | 1 of 200 | 0 of 200 |
| 10 | +2.6% (0.0 .. 9.3) | 2.6% | +2.4% (0.0 .. 15.1) | 1 of 200 | 0 of 200 |

### Captains and the tavern (stage 3 commit 5.4)

| Gate | Captains' share of the fleet's income, median (p10 .. p90) |
| --- | --- |
| 5 | 0.2% (0.0 .. 1.4) |
| 6 | 0.9% (0.3 .. 3.6) |
| 7 | 2.5% (1.5 .. 6.2) |
| 8 | 4.6% (2.3 .. 10.4) |
| 9 | 6.2% (2.6 .. 11.0) |
| 10 | 6.2% (6.2 .. 11.4) |

The tavern takes a median 0.2% (p10 .. p90 0.0 .. 1.3) of the coins spent in seas 4-7; captains bought there: median 4 (p10 .. p90 2 .. 6) (info).

First boss wins the captains' skills decided: sea 5: 3 of 200; sea 6: 0 of 200; sea 7: 0 of 200 (info).

### The forge (stage 3 commit 5.5; info)

Kind changes a trajectory: median 16 (p10 .. p90 5 .. 34), 19% of them of copies of a sea past the furthest; rarity ups: median 2 (p10 .. p90 1 .. 6).

The forge takes a median 0.0% (p10 .. p90 0.0 .. 12.5) of the coins spent in seas 5-7.

validate: the best rarity up a coin is 0.29 of the best first level (plank_s2_common (rainbow) in sea 7); 0 problem(s).

### The item book's thresholds (stage 3 commit G; info)

(a) The measure of question 11: basic eggs of sea n to bring sea n's section to each threshold -- a section counts its normal rows of rarities common .. legendary (commit I), found by a row's first normal copy; eggs only, luck 1, the golden drop a gold copy; the rows no basic egg holds (the pine) and sea 1's start marks found from the start (the shipyard's engine of sea 7 is in the basic egg's pool and counted by eggs); no pity. 200 runs a sea: eggs, median (p10 .. p90), and the same in hours of the sea's reference income (eggs x the basic egg's price / the income a minute / 60).

| Section | Rows | 30% | 50% | 75% | 100% |
| --- | --- | --- | --- | --- | --- |
| 1 | 21 | 6 (3 .. 12) eggs; 0.0 h (0.0 .. 0.1) | 27 (15 .. 45) eggs; 0.1 h (0.1 .. 0.2) | 150 (74 .. 258) eggs; 0.8 h (0.4 .. 1.4) | 1870 (878 .. 3504) eggs; 10 h (4.9 .. 19) |
| 2 | 30 | 14 (10 .. 19) eggs; 0.1 h (0.1 .. 0.1) | 43 (28 .. 65) eggs; 0.2 h (0.2 .. 0.4) | 255 (161 .. 417) eggs; 1.4 h (0.9 .. 2.3) | 3544 (1851 .. 6274) eggs; 20 h (10 .. 35) |
| 3 | 35 | 18 (14 .. 24) eggs; 0.1 h (0.1 .. 0.1) | 58 (40 .. 79) eggs; 0.3 h (0.2 .. 0.4) | 308 (200 .. 489) eggs; 1.7 h (1.1 .. 2.7) | 4238 (2206 .. 7612) eggs; 24 h (12 .. 42) |
| 4 | 40 | 19 (14 .. 25) eggs; 0.1 h (0.1 .. 0.1) | 57 (41 .. 83) eggs; 0.3 h (0.2 .. 0.5) | 301 (206 .. 466) eggs; 1.7 h (1.1 .. 2.6) | 5270 (2920 .. 8960) eggs; 29 h (16 .. 50) |
| 5 | 45 | 23 (18 .. 30) eggs; 0.1 h (0.1 .. 0.2) | 71 (48 .. 102) eggs; 0.4 h (0.3 .. 0.6) | 372 (249 .. 561) eggs; 2.1 h (1.4 .. 3.1) | 6066 (3471 .. 10430) eggs; 34 h (19 .. 58) |
| 6 | 45 | 24 (18 .. 31) eggs; 0.1 h (0.1 .. 0.2) | 68 (51 .. 101) eggs; 0.4 h (0.3 .. 0.6) | 360 (235 .. 536) eggs; 2.0 h (1.3 .. 3.0) | 6154 (3774 .. 10728) eggs; 34 h (21 .. 60) |
| 7 | 50 | 24 (19 .. 32) eggs; 0.1 h (0.1 .. 0.2) | 77 (54 .. 107) eggs; 0.4 h (0.3 .. 0.6) | 421 (270 .. 610) eggs; 2.3 h (1.5 .. 3.4) | 6902 (4308 .. 10798) eggs; 38 h (24 .. 60) |

(a') The same with the forge's kind change (commit 5.5), free and lazy (commit I, reading 8): normal copies aren't merged, a row's mark stays when its copy is spent, so a rarity's copies of its non-captain items reach min(N, d + max(0, floor((m - 1) / 2))) rows (three copies make one new row, the result the next change's spare), and a threshold counts once that many rows are reachable. Captains come by drops only.

| Section | Rows | 30% | 50% | 75% | 100% |
| --- | --- | --- | --- | --- | --- |
| 1 | 21 | 6 (2 .. 11) eggs; 0.0 h (0.0 .. 0.1) | 22 (11 .. 38) eggs; 0.1 h (0.1 .. 0.2) | 98 (51 .. 189) eggs; 0.5 h (0.3 .. 1.0) | 921 (393 .. 1640) eggs; 5.1 h (2.2 .. 9.1) |
| 2 | 30 | 10 (8 .. 16) eggs; 0.1 h (0.0 .. 0.1) | 30 (19 .. 49) eggs; 0.2 h (0.1 .. 0.3) | 156 (85 .. 300) eggs; 0.9 h (0.5 .. 1.7) | 1433 (740 .. 2357) eggs; 8.0 h (4.1 .. 13) |
| 3 | 35 | 11 (9 .. 17) eggs; 0.1 h (0.0 .. 0.1) | 33 (23 .. 57) eggs; 0.2 h (0.1 .. 0.3) | 192 (109 .. 326) eggs; 1.1 h (0.6 .. 1.8) | 1699 (932 .. 2784) eggs; 9.4 h (5.2 .. 15) |
| 4 | 40 | 13 (11 .. 19) eggs; 0.1 h (0.1 .. 0.1) | 38 (25 .. 59) eggs; 0.2 h (0.1 .. 0.3) | 195 (117 .. 338) eggs; 1.1 h (0.6 .. 1.9) | 2319 (1263 .. 4611) eggs; 13 h (7.0 .. 26) |
| 5 | 45 | 16 (13 .. 22) eggs; 0.1 h (0.1 .. 0.1) | 48 (33 .. 73) eggs; 0.3 h (0.2 .. 0.4) | 230 (143 .. 359) eggs; 1.3 h (0.8 .. 2.0) | 2521 (1499 .. 5135) eggs; 14 h (8.3 .. 29) |
| 6 | 45 | 15 (12 .. 22) eggs; 0.1 h (0.1 .. 0.1) | 47 (33 .. 74) eggs; 0.3 h (0.2 .. 0.4) | 220 (137 .. 356) eggs; 1.2 h (0.8 .. 2.0) | 2616 (1589 .. 6383) eggs; 15 h (8.8 .. 35) |
| 7 | 50 | 15 (13 .. 22) eggs; 0.1 h (0.1 .. 0.1) | 47 (33 .. 68) eggs; 0.3 h (0.2 .. 0.4) | 247 (152 .. 371) eggs; 1.4 h (0.8 .. 2.1) | 2945 (1639 .. 6675) eggs; 16 h (9.1 .. 37) |

The book's rewards (commit H) in the income of the sea they arrive in: the trajectories with one, and the share, median (p10 .. p90) over those.

| Sea | With a reward | Share of the sea's income, median (p10 .. p90) |
| --- | --- | --- |
| 1 | 0 of 200 | -- |
| 2 | 0 of 200 | -- |
| 3 | 1 of 200 | 2.1% (2.1 .. 2.1) |
| 4 | 12 of 200 | 2.8% (2.6 .. 2.9) |
| 5 | 27 of 200 | 3.1% (0.4 .. 3.2) |
| 6 | 193 of 200 | 1.8% (1.6 .. 7.1) |
| 7 | 175 of 200 | 3.3% (0.9 .. 3.9) |
| 8 | 24 of 200 | 0.1% (0.0 .. 0.3) |
| 9 | 5 of 200 | 0.0% (0.0 .. 0.1) |

(b) At the reference: the trajectories that reach each threshold, those that reach it in its own sea (before the gate into sea n + 1), the minute and the eggs of that sea opened by then.

| Section | Threshold | Reached | In its own sea | Minute of play, median (p10 .. p90) | Eggs of the sea opened by then, median (p10 .. p90) |
| --- | --- | --- | --- | --- | --- |
| 1 | 30% | 0 of 200 | 0 | -- | -- |
| 1 | 50% | 0 of 200 | 0 | -- | -- |
| 1 | 75% | 0 of 200 | 0 | -- | -- |
| 1 | 100% | 0 of 200 | 0 | -- | -- |
| 2 | 30% | 0 of 200 | 0 | -- | -- |
| 2 | 50% | 0 of 200 | 0 | -- | -- |
| 2 | 75% | 0 of 200 | 0 | -- | -- |
| 2 | 100% | 0 of 200 | 0 | -- | -- |
| 3 | 30% | 2 of 200 | 1 | 420.8 (29.9 .. 420.8) | 15 (10 .. 15) |
| 3 | 50% | 0 of 200 | 0 | -- | -- |
| 3 | 75% | 0 of 200 | 0 | -- | -- |
| 3 | 100% | 0 of 200 | 0 | -- | -- |
| 4 | 30% | 23 of 200 | 13 | 53.8 (48.6 .. 187.7) | 16 (13 .. 19) |
| 4 | 50% | 0 of 200 | 0 | -- | -- |
| 4 | 75% | 0 of 200 | 0 | -- | -- |
| 4 | 100% | 0 of 200 | 0 | -- | -- |
| 5 | 30% | 39 of 200 | 24 | 98.9 (88.1 .. 204.5) | 19 (14 .. 22) |
| 5 | 50% | 1 of 200 | 0 | 370.1 (370.1 .. 370.1) | 45 (45 .. 45) |
| 5 | 75% | 0 of 200 | 0 | -- | -- |
| 5 | 100% | 0 of 200 | 0 | -- | -- |
| 6 | 30% | 194 of 200 | 191 | 113.8 (84.2 .. 136.7) | 22 (18 .. 28) |
| 6 | 50% | 73 of 200 | 56 | 157.7 (119.1 .. 328.1) | 54 (43 .. 74) |
| 6 | 75% | 0 of 200 | 0 | -- | -- |
| 6 | 100% | 0 of 200 | 0 | -- | -- |
| 7 | 30% | 181 of 200 | 174 | 222.7 (176.2 .. 294.6) | 22 (16 .. 28) |
| 7 | 50% | 118 of 200 | 109 | 274.7 (229.0 .. 347.8) | 60 (45 .. 84) |
| 7 | 75% | 4 of 200 | 3 | 367.8 (317.2 .. 959.5) | 210 (178 .. 243) |
| 7 | 100% | 0 of 200 | 0 | -- | -- |

### The warehouse by the furthest sea (commit F, checked)

A fleet return: the cargo of every ship sailing for one resource, one voyage each, at each departure; a trajectory's largest over the sea. One «Продать всё» a return is enough when it fits the capacity (the owner's check, on every trajectory). The table, over 200 trajectories on seeds 444 (tools/sim/WarehouseCapacity.luau; the owner's rule of 2026-11-20, stage 4 plan M2b): the larger of two of the second largest and the largest -- the largest of 200 is a tail value, the luckiest finds, and one trajectory alone must not set the capacity; the largest still fits once. On these seeds a sea can hold fewer than two of its largest.

In a storm (owner, 2026-11-19; stage 4 plan, W1), for information: the same largest return over the departures in a storm only, and how many trajectories that met a storm in the sea fit it into the capacity. A storm multiplies the chances of the voyage events, not the units: a chest brings coins, an egg, an item or a boost, a mutation turns the same units golden or rainbow. The departures in a storm are a part of all departures, so the storm's largest is never above the largest, and the table -- never under the largest -- holds one of the storm's too (a table of the storm's alone would be lower in sea 2, which few trajectories reach after 10:00: the owner's storm rule comes on top of the rule for returns of any kind, stage 4 plan, W1); the PASS stays the column «One fits».

| Sea | Largest return: p10 .. p90 (median) | p99 | Max | In a storm: median, p99, max (trajectories) | Capacity | Max returns it holds | One fits | One fits in a storm | Two fit | Two fit in a storm | OK |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 28 .. 28 (28) | 28 | 28 | - | 200 | 7.14 | 200 of 200 | - | 200 of 200 | - | PASS |
| 2 | 152 .. 171 (152) | 196 | 265 | 157, 166, 166 (4) | 460 | 1.74 | 200 of 200 | 4 of 4 | 199 of 200 | 4 of 4 | PASS |
| 3 | 370 .. 450 (393) | 527 | 678 | 392, 527, 662 (157) | 1300 | 1.92 | 200 of 200 | 157 of 157 | 198 of 200 | 156 of 157 | PASS |
| 4 | 1038 .. 1301 (1136) | 1851 | 1977 | 1101, 1953, 1977 (198) | 3500 | 1.77 | 200 of 200 | 198 of 198 | 197 of 200 | 195 of 198 | PASS |
| 5 | 2624 .. 3394 (2907) | 4753 | 8170 | 2876, 4793, 8170 (198) | 10000 | 1.22 | 200 of 200 | 198 of 198 | 199 of 200 | 197 of 198 | PASS |
| 6 | 6759 .. 9197 (7649) | 16266 | 17675 | 7405, 16266, 17675 (194) | 37000 | 2.09 | 200 of 200 | 194 of 194 | 200 of 200 | 194 of 194 | PASS |
| 7 | 14032 .. 21301 (16156) | 35112 | 40475 | 15808, 33205, 40475 (199) | 82000 | 2.03 | 200 of 200 | 199 of 199 | 200 of 200 | 199 of 199 | PASS |
| 8 | 10162 .. 20649 (15374) | 35044 | 40475 | 11123, 25488, 31870 (199) | 82000 | 2.03 | 200 of 200 | 199 of 199 | 200 of 200 | 199 of 199 | PASS |
| 9 | 8859 .. 13773 (10649) | 21214 | 23639 | 10207, 20744, 21225 (200) | 82000 | 3.47 | 200 of 200 | 200 of 200 | 200 of 200 | 200 of 200 | PASS |

Fewer than two of a trajectory's largest fit: sea 2 (1 of 200), sea 3 (2 of 200), sea 4 (3 of 200), sea 5 (1 of 200) -- one always fits.
The config holds the table re-derived on seeds 444 (200 / 460 / 1300 / 3500 / 10000 / 37000 / 82000 / 82000 / 82000 / 82000): PASS.

### §11 sim 8: the class of every sea is needed

| Variant | Sea | Median, min (variant) | Median, min (reference) | Not faster | OK |
| --- | --- | --- | --- | --- | --- |
| never rebuilds, smoke (10 trajectories, stopped at 1000 min of play; "never": most did not get there; in full -- 50 and 3000 -- reports/slow.md) | 3-9 | 3: 12.1 vs 10.5; 4: 150.8 vs 21.1; 5: never vs 44.0; 6: never vs 90.8; 7: never vs 185.1; 8: never vs 367.2; 9: never vs 757.8 | (after "vs") | yes | PASS |
| never rebuilds in full (RunSlow, made with this config's k and classes) | 3-9 | reports/slow.md: PASS with this config's classes | | yes | PASS |
| skips the sloop (sea 3) | 3 | 12.2 | 10.5 | yes | PASS |
| skips the brig (sea 4) | 4 | 34.3 | 21.1 | yes | PASS |
| skips the frigate (sea 5) | 5 | 83.8 | 44.0 | yes | PASS |
| skips the galleon (sea 6) | 6 | 156.8 | 90.8 | yes | PASS |
| skips the ship_of_the_line (sea 7) | 7 | 342.4 | 185.1 | yes | PASS |
| skips the flagship (sea 8) | 8 | 649.1 | 367.2 | yes | PASS |
| skips the future_9 (sea 9) | 9 | 1765.1 | 757.8 | yes | PASS |

### §11 sim 7: the reference with gifts for play time (info)

SPEC_ENGAGEMENT §3.1, one day: 12 gifts in the first 120 minutes of play, each at its minute; M of the furthest sea at the moment; eggs open and their finds are worn (commit D), luck x2 acts on the rolls, the gold chest rolls with V = 10 M on its own generator. A player who crosses 00:00 UTC without a break gets a second set within the first 240 minutes: not modelled, so the gain is understated for them. Gifts stop at minute 120; later seas only carry the shift.

| Sea -> gate | Median without gifts (p10 .. p90), min | With gifts | Gifts from 10:00 |
| --- | --- | --- | --- |
| 1 -> 2 (info) | 10.3 (5.7 .. 11.7) | 2.0 (2.0 .. 2.0) | 10.3 (5.7 .. 11.7) |
| 2 -> 3 | 6.2 (4.7 .. 7.2) | 6.1 (3.8 .. 7.0) | 6.2 (4.7 .. 7.2) |
| 3 -> 4 | 10.5 (6.3 .. 12.6) | 7.2 (4.8 .. 10.2) | 8.5 (5.2 .. 10.0) |
| 4 -> 5 | 21.1 (12.5 .. 26.0) | 15.0 (11.2 .. 20.4) | 18.0 (11.3 .. 19.9) |
| 5 -> 6 | 44.0 (27.6 .. 53.4) | 42.6 (25.5 .. 48.8) | 35.1 (22.7 .. 47.5) |
| 6 -> 7 | 90.8 (61.0 .. 115.9) | 54.8 (39.8 .. 81.9) | 59.3 (38.9 .. 81.8) |

Seas 2-6 (gate 2 to gate 7), paired on seeds 222: with gifts 43.3 min faster (p10 .. p90 0.3 .. 76.5), 200 pairs; gifts from 10:00 43.3 min faster (p10 .. p90 4.3 .. 73.0), 200 pairs. Sea 1 is info: the reference lasts 10.3 min there without ftueBoost against the scenario's 3:01, and gift 1 (3 M(1) = 999.9) almost pays gate 2.
Time to sea 7 (info): 176.9 min without gifts, 120.0 with them, 137.0 with gifts from 10:00 (medians).
Gifts' coins as a share of a sea's income, median (their eggs, items and luck bring no coins: their finds are worn): 1: 87.7% (200 trajectories); 2: 0.0% (190 trajectories); 3: 34.8% (197 trajectories); 4: 34.0% (200 trajectories); 5: 0.0% (200 trajectories); 6: 21.4% (200 trajectories); 7: 2.6% (65 trajectories).
The gold chest of gift 12 (its coins x2 boost counted as the sales' extra coins; came in sea 6: 153, sea 7: 47): median 61.6 M of its sea (p10 .. p90 0.0 .. 155.4 M); in sea 6, median 64% of G(7) (p10 .. p90 0 .. 163%; a boost's coins after gate 7 included); 71% of all gifts' coins (median of trajectories).
The paired difference also carries voyage-event noise (gifts change the timing, so the draws diverge); the gifts' own spread, without voyage events (against run (d)): 69.9 min faster (p10 .. p90 21.9 .. 114.6), 200 pairs.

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

## The book's section rewards and their cap (stage 3 commit I)

A threshold's coins: the share of the gate into sea n + 1 (owner's answer 10), at most 50% of the expected cost of sea n's basic eggs to it (the owner's cap of 2026-11-16; E Poissonized, from the empty section, luck 1, no pity, the lazy kind change from gate 5). Each threshold against the eggs to it, and the sum of the rewards to it against the same eggs (the other reading of the cap).

| Sea | Threshold | By the gate | Cap | Paid | E, eggs | Paid / eggs' cost | Sum to here / eggs' cost |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 30% | 50 | 350 | 50 | 6.31 | 0.07 | 0.07 |
| 1 | 50% | 100 | 1619 | 100 | 29.16 | 0.03 | 0.05 |
| 1 | 75% | 150 | 8432 | 150 | 151.92 | 0.01 | 0.02 |
| 1 | 100% | 200 | 118127 | 200 | 2128.41 | 0.00 | 0.00 |
| 2 | 30% | 500 | 4066 | 500 | 14.63 | 0.06 | 0.06 |
| 2 | 50% | 1000 | 12620 | 1000 | 45.40 | 0.04 | 0.06 |
| 2 | 75% | 1500 | 74576 | 1500 | 268.26 | 0.01 | 0.02 |
| 2 | 100% | 2000 | 1042856 | 2000 | 3751.28 | 0.00 | 0.00 |
| 3 | 30% | 5000 | 25851 | 5000 | 18.61 | 0.10 | 0.10 |
| 3 | 50% | 10000 | 80485 | 10000 | 57.94 | 0.06 | 0.09 |
| 3 | 75% | 15000 | 456085 | 15000 | 328.35 | 0.02 | 0.03 |
| 3 | 100% | 20000 | 6432504 | 20000 | 4631.03 | 0.00 | 0.00 |
| 4 | 30% | 50000 | 136760 | 50000 | 19.69 | 0.18 | 0.18 |
| 4 | 50% | 100000 | 424328 | 100000 | 61.11 | 0.12 | 0.18 |
| 4 | 75% | 150000 | 2212257 | 150000 | 318.59 | 0.03 | 0.07 |
| 4 | 100% | 200000 | 38520696 | 200000 | 5547.34 | 0.00 | 0.01 |
| 5 | 30% | 500000 | 569232 | 500000 | 16.40 | 0.44 | 0.44 |
| 5 | 50% | 1000000 | 1754117 | 1000000 | 50.52 | 0.29 | 0.43 |
| 5 | 75% | 1500000 | 8341311 | 1500000 | 240.25 | 0.09 | 0.18 |
| 5 | 100% | 2000000 | 107680276 | 2000000 | 3101.48 | 0.01 | 0.02 |
| 6 | 30% | 5000000 | 2846145 | 2846145 | 16.40 | 0.50 | 0.50 |
| 6 | 50% | 10000000 | 8770534 | 8770534 | 50.52 | 0.50 | 0.66 |
| 6 | 75% | 15000000 | 41706314 | 15000000 | 240.25 | 0.18 | 0.32 |
| 6 | 100% | 20000000 | 538398280 | 20000000 | 3101.48 | 0.02 | 0.04 |
| 7 | 30% | 50000000 | 14500978 | 14500978 | 16.71 | 0.50 | 0.50 |
| 7 | 50% | 100000000 | 44424944 | 44424944 | 51.18 | 0.50 | 0.66 |
| 7 | 75% | 150000000 | 233515653 | 150000000 | 269.04 | 0.32 | 0.45 |
| 7 | 100% | 200000000 | 2972265664 | 200000000 | 3424.39 | 0.03 | 0.07 |

The config holds the cap table re-derived (tools/sim/CatalogCapTable.luau: 350 / 1619 / 8432 / 118127; 4066 / 12620 / 74576 / 1042856; 25851 / 80485 / 456085 / 6432504; 136760 / 424328 / 2212257 / 38520696; 569232 / 1754117 / 8341311 / 107680276; 2846145 / 8770534 / 41706314 / 538398280; 14500978 / 44424944 / 233515653 / 2972265664): PASS.

E against 2000 runs of the measure (CatalogEggs, seeds 9100 + n; the lazy kind change from gate 5), within 3 standard errors:

| Sea | Threshold | E | Mean of the runs (standard error) | OK |
| --- | --- | --- | --- | --- |
| 1 | 30% | 6.310 | 6.296 (0.082) | PASS |
| 1 | 50% | 29.164 | 28.715 (0.274) | PASS |
| 2 | 30% | 14.625 | 14.652 (0.085) | PASS |
| 2 | 50% | 45.397 | 45.741 (0.333) | PASS |
| 3 | 30% | 18.611 | 18.570 (0.099) | PASS |
| 3 | 50% | 57.945 | 58.917 (0.404) | PASS |
| 4 | 30% | 19.695 | 19.689 (0.101) | PASS |
| 4 | 50% | 61.107 | 61.023 (0.396) | PASS |
| 5 | 30% | 16.395 | 16.337 (0.095) | PASS |
| 5 | 50% | 50.523 | 50.368 (0.403) | PASS |
| 6 | 30% | 16.395 | 16.356 (0.096) | PASS |
| 6 | 50% | 50.523 | 50.006 (0.375) | PASS |
| 7 | 30% | 16.707 | 16.791 (0.095) | PASS |
| 7 | 50% | 51.183 | 51.355 (0.388) | PASS |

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

Crowds of players on one market: the next section (ServerEvents), reference players with items.

## Market: crowds of reference players with items (SPEC_SYSTEMS §11 sim 4)

N reference players in step on every shared market (seas 2-10; fish, sea 1's own market, is not shared): each sale puts N times the cargo into the shared S and pays the player 1/N of it. Run (b)'s options, seeds and trials (200 trajectories, seeds from 222): without the crowd, the same trajectories as run (b) up to gate 8. Median minutes (p10-p90); the check is on the median (SPEC_SYSTEMS §11 sim 4). Stage 4 plan, early estimate and M1.

| Sea | Run (b), min | 3 players, min | Slowdown | 8 players, min | Slowdown |
| --- | --- | --- | --- | --- | --- |
| 2 | 6.21 (4.7-7.2) | 6.37 (4.7-7.6) | 1.03x | 6.85 (5.1-8.0) | 1.10x |
| 3 | 10.46 (6.3-12.6) | 10.84 (6.6-12.7) | 1.04x | 11.24 (6.6-12.8) | 1.07x |
| 4 | 21.09 (12.5-26.0) | 22.78 (14.4-26.4) | 1.08x | 25.24 (14.4-30.8) | 1.20x |
| 5 | 44.01 (27.6-53.4) | 46.99 (29.2-59.1) | 1.07x | 53.28 (30.9-73.6) | 1.21x |
| 6 | 90.81 (61.0-115.9) | 98.36 (63.6-126.5) | 1.08x | 117.68 (70.0-168.5) | 1.30x |
| 7 | 185.05 (130.4-231.9) | 217.50 (137.7-287.5) | 1.18x | 288.18 (159.0-397.8) | 1.56x |

Time to each gate from the start, min: median (p10-p90).

| Gate | Run (b) | 3 players | 8 players |
| --- | --- | --- | --- |
| 3 | 16.5 (12.1-17.9) | 16.7 (12.1-18.3) | 17.1 (12.4-18.9) |
| 4 | 26.3 (21.3-29.5) | 26.9 (21.4-30.0) | 27.5 (22.1-30.7) |
| 5 | 46.7 (36.9-53.6) | 48.7 (38.7-55.4) | 51.7 (39.2-58.9) |
| 6 | 90.2 (70.6-101.8) | 94.1 (73.8-107.6) | 104.6 (78.7-126.4) |
| 7 | 176.9 (142.3-211.2) | 190.1 (146.9-227.8) | 220.6 (164.2-276.6) |
| 8 | 362.8 (287.6-427.0) | 406.1 (317.9-489.7) | 506.4 (353.3-646.5) |

A single sea's p10 can be shorter in a crowd: a slower sea opens more eggs, and their items speed up the next sea. Eggs opened over the 200 trajectories, run (b) -> crowd3 and crowd8: sea 3 535 -> 680 / 788; sea 4 970 -> 1196 / 1704; sea 5 1668 -> 1869 / 2358; sea 6 9444 -> 9798 / 9509; sea 7 14325 -> 14328 / 15335.

A crowd never speeds a sea up (median at least run (b)'s in every sea 2-7, crowd3 and crowd8) -- PASS
A crowd never reaches a gate sooner (median, p10 and p90 of the time to every gate 3-8 at least run (b)'s) -- PASS
Sea 1's own market: the same minutes as run (b) in every trajectory (1.00x) -- PASS

## Server events, one player (information; SPEC_SYSTEMS §8)

Run (b) gets the server's storms (owner's answer 24, stage 4 plan, S2b; config.storms: every 15-20 min start to start, 4 min, events x4) from 10:00 of play on the scenario's clock: 10:00 plus the reference's sea-1 lag behind the scenario's gate 2, as the sea-2 boss's floor. Against it on its seeds (200 trajectories from 222): "without storms" -- their pace; "the departure waits": a ship leaving outside a storm waits for the next if it starts within 0.67 of its voyage (the break-even of x4), knowing when -- a ceiling for this waiting rule; "goods held": from 10:00 every sale waits for the next storm (the warehouse's capacity not modelled -- a ceiling of the shared goal's share); "barrels" (S3; config.barrels: one every 20-30 s, coins 0.03-0.1 M of the furthest sea, a basic egg in 3%): this player takes every one -- a ceiling; they need clicks, so they stay out of the reference (owner's answer 29). Median minutes (p10-p90; against T(n) / against run (b)).

| Sea | T(n) | Run (b) | without storms | without the market event | storms, the departure waits | storms, goods held for them | storms, the market event and barrels |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2 | 6.0 | 6.21 (4.7-7.2; +3.5%) | 6.21 (4.7-7.2; +3.5% / +0.0%) | 6.21 (4.7-7.2; +3.5% / +0.0%) | 6.21 (4.7-7.2; +3.5% / +0.0%) | 6.21 (4.7-7.9; +3.5% / +0.0%) | 6.21 (4.7-7.2; +3.5% / +0.0%) |
| 3 | 12.0 | 10.46 (6.3-12.6; -12.8%) | 11.57 (7.4-12.8; -3.6% / +10.6%) | 10.72 (6.6-12.6; -10.7% / +2.5%) | 10.25 (5.9-12.6; -14.6% / -2.0%) | 12.57 (7.9-15.6; +4.7% / +20.1%) | 9.63 (6.4-11.9; -19.7% / -7.9%) |
| 4 | 24.0 | 21.09 (12.5-26.0; -12.1%) | 23.30 (15.1-26.2; -2.9% / +10.5%) | 21.36 (12.5-26.1; -11.0% / +1.2%) | 20.18 (11.8-25.7; -15.9% / -4.3%) | 25.85 (17.4-34.4; +7.7% / +22.5%) | 19.70 (12.1-24.4; -17.9% / -6.6%) |
| 5 | 48.0 | 44.01 (27.6-53.4; -8.3%) | 46.92 (29.6-57.7; -2.3% / +6.6%) | 45.69 (28.1-53.8; -4.8% / +3.8%) | 44.52 (25.6-54.0; -7.3% / +1.1%) | 49.17 (30.9-58.2; +2.4% / +11.7%) | 39.04 (25.4-48.9; -18.7% / -11.3%) |
| 6 | 96.0 | 90.81 (61.0-115.9; -5.4%) | 96.42 (68.0-116.7; +0.4% / +6.2%) | 95.04 (60.8-119.5; -1.0% / +4.7%) | 85.62 (45.3-113.2; -10.8% / -5.7%) | 92.66 (51.8-121.7; -3.5% / +2.0%) | 80.13 (56.3-98.7; -16.5% / -11.8%) |
| 7 | 192.0 | 185.05 (130.4-231.9; -3.6%) | 211.50 (141.7-250.8; +10.2% / +14.3%) | 198.61 (139.6-256.8; +3.4% / +7.3%) | 174.49 (105.3-240.7; -9.1% / -5.7%) | 192.61 (104.8-252.3; +0.3% / +4.1%) | 162.48 (113.6-202.9; -15.4% / -12.2%) |

Minutes to sea 7, median (p10-p90): run (b) 176.9 (142-211); 4194 departures in a storm; without storms 188.4 (160-215); 0 departures in a storm; without the market event 183.5 (143-216); 4361 departures in a storm; storms, the departure waits 174.0 (127-206); 7778 departures in a storm; 4574 waits, 268 s each on average; storms, goods held for them 191.2 (148-226); 5167 departures in a storm; storms, the market event and barrels 165.0 (134-186); 3945 departures in a storm.

Barrels' coins against the income of each sea (all trajectories): 2: 0.1%, 3: 6.6%, 4: 7.3%, 5: 7.8%, 6: 7.3%, 7: 7.8%; 4440 basic eggs from barrels in 200 trajectories.

Paired differences against run (b): each trajectory's minutes in a sea against the same trajectory's in run (b), median (p10..p90) of the change; trajectories that didn't reach the sea are left out.

| Sea | without storms | without the market event | storms, the departure waits | storms, goods held for them | storms, the market event and barrels |
| --- | --- | --- | --- | --- | --- |
| 2 | +0.0% (+0.0..+0.0) | +0.0% (+0.0..+0.0) | +0.0% (+0.0..+0.0) | +0.0% (+0.0..+5.0) | +0.0% (+0.0..+0.0) |
| 3 | +3.4% (+0.0..+43.0) | +0.0% (+0.0..+0.0) | +0.0% (-4.3..+4.5) | +17.9% (-4.5..+80.6) | -6.8% (-15.8..+5.8) |
| 4 | +4.9% (-17.2..+53.1) | +0.0% (+0.0..+8.9) | +0.0% (-28.5..+19.3) | +27.9% (-19.2..+101.2) | -5.9% (-32.1..+36.1) |
| 5 | +9.5% (-21.9..+73.2) | +0.0% (-1.3..+21.5) | +0.8% (-30.1..+47.1) | +4.0% (-31.9..+91.9) | -7.9% (-37.7..+37.9) |
| 6 | +8.6% (-26.8..+59.5) | +0.0% (-14.7..+40.0) | -2.4% (-47.2..+43.9) | +5.8% (-39.5..+61.4) | -8.9% (-39.3..+36.0) |
| 7 | +8.5% (-25.4..+62.1) | +1.8% (-19.5..+52.2) | -6.6% (-47.2..+46.7) | +5.9% (-42.7..+59.4) | -9.3% (-39.2..+29.3) |

The storm's shared goal (10 minutes of the present players' reference income; the plan's threshold for a question: under 5% or over 95% for a lone player):

- run (b): 3569 windows, reached by one player 14.9% (sales/goal median 0.47, p10-p90 0.08-1.19; by sea 2: 67%, 3: 17%, 4: 16%, 5: 5%, 6: 15%, 7: 17%); players at random points of their play: 1 / 3 / 8 -- 14.1 / 13.2 / 9.8%.
- storms, goods held for them: 4206 windows, reached by one player 72.4% (sales/goal median 1.87, p10-p90 0.43-4.17; by sea 2: 80%, 3: 56%, 4: 81%, 5: 82%, 6: 77%, 7: 68%); players at random points of their play: 1 / 3 / 8 -- 72.4 / 81.9 / 95.2%.

Before 10:00 of play on the scenario's clock nothing of the server reaches the player: no departure in a storm before it in run (b) or any variant, and sea 1 takes run (b)'s minutes in every trajectory of every variant -- PASS

## Sensitivity: +/-20% to K and to decay rate (SPEC_SYSTEMS §11 sim 5)

### Baseline (K=50000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | (baseline) |
| 4 | 67.50 | (baseline) |
| 7 | 780.00 | (baseline) |

### K +20% (deeper market) (K=60000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 12.67 | -2.6% |
| 4 | 65.00 | -3.7% |
| 7 | 720.00 | -7.7% |

### K -20% (shallower market) (K=40000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 72.50 | +7.4% |
| 7 | 840.00 | +7.7% |

### Decay rate +20% (faster decay) (K=50000, decayPerMinute=0.94)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 65.00 | -3.7% |
| 7 | 750.00 | -3.8% |

### Decay rate -20% (slower decay) (K=50000, decayPerMinute=0.96)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 70.00 | +3.7% |
| 7 | 810.00 | +3.8% |

Direction check -- bigger K / faster decay never slower, smaller K / slower decay never faster: PASS

## Early FTUE window estimate (stage 2)

Scripted first-minutes player on the calibrated r and c0, buying by
`tools/sim/FtuePolicy.luau`; a simplified model of the stage 2 rules
(cargo fixed at departure, warehouse 200 in sea 1 and 460 from gate 2,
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
Largest single voyage: 130 units (warehouse 200 in sea 1, 460 from gate 2); claims that overflowed: 0.

Sea-2 purchase list, frozen: speed -> board_boat2 -> speed -> speed -> speed -> speed -> speed -> speed -> speed -> speed -> cargo -> cargo -> speed -> cargo -> cargo -> cargo -> cargo -> speed

Re-derived (the game now): speed @3:19.0 -> board_boat2 @4:05.0 -> speed @4:05.2 -> speed @4:05.5 -> speed @4:47.0 -> speed @4:47.2 -> speed @4:47.5 -> speed @4:47.8 -> speed @5:19.0 -> speed @5:19.2 -> cargo @5:19.5 -> cargo @5:19.8 -> speed @5:22.8 -> cargo @5:23.0 -> cargo @5:23.2 -> cargo @5:23.5 -> cargo @5:50.2 -> speed @5:50.5

Early FTUE estimate: PASS
