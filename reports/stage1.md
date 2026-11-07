# Stage 1 balance report

Generated 2026-11-07 19:54:18 by `lune run tools/sim/RunAll.luau`.

Verifies the SPEC_SYSTEMS §11 invariants: egg rarity shares and the pity
guarantee hit rate (OpenEggs), merge combinatorics (MergeChains), gate
time doubling (GateTiming), the chest pity guarantee (ChestPity), a
reference player's time to each gate (ReferencePlayer), market
crowding and resource-switching (MarketCrowding), and K/decay
sensitivity (Sensitivity), and an early estimate of the stage 2
first-minutes window (FtueEstimate). ReferencePlayer's model (fleet as
a sum of ships at r units/min, cargo/speed level curves) is a stand-in
pending stage 3 ship/item content -- see its own section.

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

Each row is over 200 independent trajectories: the mean (a single
seed is dominated by chest-luck noise, especially in cheap early seas),
the median and p10 .. p90. The +/-20% check uses the median. Median and
percentiles: the round(p * (n - 1)) + 1-th of the n sorted trajectories
(for n = 200 the median is the upper of the two middle values).
Three runs: (a) no purchases at all; (b) the GAME_DESIGN §13 ship-class
rule (CostCurve.upgradePrice: cost scales x10 per furthest sea, rounded
up to a whole coin, levels reset each sea) -- this is the run
SPEC_SYSTEMS §11's +/-20% criterion is checked against, seas 2-9 except
the expected deviation of seas 6-7 (owner, edit 10); sea 1
is checked by the first-minutes scenario with ftueBoost (§11 sim 9) and
is info only here; (c) comparison only, never tuned -- the disproven flat
variant (100 * 1.15^L) with levels carried across seas.

Fleet = sum of ships: r=84 units/min per ship at level 0, one ship
in sea 1, two staggered from sea 2 (SPEC_SYSTEMS §1). r and
c0=10 were calibrated on seas 2-3 (tools/sim/CalibrateReference.luau):
targets: run (b) lands on T(2) and T(3), and its upgrades cut time by
30-40% vs run (a). Seas 4-9 are the held-out check.
Run (b) at r=84: sea 2 -> 3 -7.0% mean / -3.7% median, sea 3 -> 4 -0.4% mean / +5.6% median; upgrades cut time by 39% / 37% on seas 2 / 3 (by the mean).
The closest fit on seas 2-3 by the median with c0=10, r=86 (same seeds): sea 2 -> 3 -8.9% mean / -5.5% median, sea 3 -> 4 -3.3% mean / +1.9% median (worst |median| 5.5% vs 5.6% at r=84), held-out sea 6 -> 7 +12.1% mean / +20.7% median, sea 7 -> 8 +14.3% mean / +16.6% median; the owner keeps r=84 (SPEC_SYSTEMS §1, edit 10).
The drift from sea 2 to sea 7 is an open question for stage 3 (SPEC_SYSTEMS §11).
Drift from sea 2 to sea 7 in run (b): 23.4 points by the mean, 28.5 by the median.
Upgrades cut time by 33.9%-39.0% vs run (a) over seas 2-9.
The cargo model (r, smoothed milestones) stays a stand-in until stage 3
ship/plank/power content replaces it with real data.

### (a) No purchases

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | units/min | Chest share | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 8.4 | +179.1% | 9.3 | +211.1% | 5.3 .. 10.3 | 0.0 | 0.0 | 84 | 27.9% | info |
| 2 -> 3 | 6 | 9.1 | +51.4% | 9.8 | +62.5% | 5.6 .. 11.2 | 0.0 | 0.0 | 168 | 21.3% | info |
| 3 -> 4 | 12 | 18.9 | +57.5% | 20.0 | +66.7% | 14.0 .. 23.0 | 0.0 | 0.0 | 168 | 15.7% | info |
| 4 -> 5 | 24 | 39.3 | +63.8% | 40.0 | +66.7% | 27.5 .. 50.0 | 0.0 | 0.0 | 168 | 14.2% | info |
| 5 -> 6 | 48 | 85.1 | +77.4% | 90.0 | +87.5% | 60.0 .. 102.0 | 0.0 | 0.0 | 168 | 10.5% | info |
| 6 -> 7 | 96 | 172.2 | +79.4% | 180.0 | +87.5% | 120.0 .. 210.0 | 0.0 | 0.0 | 168 | 12.4% | info |
| 7 -> 8 | 192 | 338.2 | +76.2% | 360.0 | +87.5% | 210.0 .. 420.0 | 0.0 | 0.0 | 168 | 13.9% | info |
| 8 -> 9 | 384 | 646.2 | +68.3% | 660.0 | +71.9% | 480.0 .. 780.0 | 0.0 | 0.0 | 168 | 13.9% | info |
| 9 -> 10 | 768 | 1271.8 | +65.6% | 1320.0 | +71.9% | 960.0 .. 1500.0 | 0.0 | 0.0 | 168 | 12.6% | info |
Cumulative time to sea 7: mean 333.0 min, median 340.0 (p10 .. p90 275.6 .. 384.8) (target ~189 min) (info)

### (b) Ship-class rule (checked)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | units/min | Chest share | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 5.2 | +73.4% | 5.5 | +82.0% | 3.5 .. 6.5 | 6.8 | 10.7 | 177 | 26.1% | info |
| 2 -> 3 | 6 | 5.6 | -7.0% | 5.8 | -3.7% | 4.2 .. 6.5 | 7.1 | 10.9 | 366 | 18.9% | PASS |
| 3 -> 4 | 12 | 11.9 | -0.4% | 12.7 | +5.6% | 8.2 .. 14.4 | 7.3 | 10.8 | 367 | 15.2% | PASS |
| 4 -> 5 | 24 | 24.8 | +3.3% | 25.3 | +5.3% | 18.1 .. 30.0 | 6.8 | 10.7 | 364 | 14.5% | PASS |
| 5 -> 6 | 48 | 51.9 | +8.1% | 54.3 | +13.0% | 37.4 .. 65.7 | 7.3 | 10.7 | 366 | 14.4% | PASS |
| 6 -> 7 | 96 | 109.7 | +14.3% | 116.1 | +20.9% | 70.8 .. 134.0 | 7.3 | 10.7 | 361 | 13.2% | expected |
| 7 -> 8 | 192 | 223.5 | +16.4% | 239.6 | +24.8% | 168.9 .. 268.9 | 7.4 | 10.8 | 363 | 13.0% | expected |
| 8 -> 9 | 384 | 411.8 | +7.2% | 433.2 | +12.8% | 268.1 .. 497.5 | 6.9 | 10.8 | 367 | 16.4% | PASS |
| 9 -> 10 | 768 | 802.6 | +4.5% | 831.3 | +8.2% | 635.3 .. 931.3 | 7.8 | 10.9 | 382 | 14.6% | PASS |
Cumulative time to sea 7: mean 209.1 min, median 213.2 (p10 .. p90 173.9 .. 242.7) (target ~189 min) -- by the median: PASS

Expected deviation, outside the verdict (owner question 2, docs/plans/stage2.md edit 10; stage 3): 6 -> 7 +20.9%, 7 -> 8 +24.8%. The time to sea 7 includes sea 6 -> 7 and is checked strictly.

### (c) Disproven flat cost, persistent levels (comparison only)

| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | units/min | Chest share | OK (median) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 8.5 | +183.7% | 9.3 | +211.1% | 5.0 .. 10.3 | 0.0 | 0.0 | 84 | 23.7% | info |
| 2 -> 3 | 6 | 5.6 | -7.5% | 5.8 | -3.5% | 4.0 .. 6.5 | 7.0 | 10.8 | 364 | 18.7% | info |
| 3 -> 4 | 12 | 4.7 | -60.7% | 4.9 | -59.3% | 3.3 .. 5.9 | 23.4 | 23.7 | 933 | 14.8% | info |
| 4 -> 5 | 24 | 4.6 | -80.8% | 5.0 | -79.2% | 3.0 .. 5.5 | 39.4 | 37.4 | 2080 | 12.0% | info |
| 5 -> 6 | 48 | 5.4 | -88.8% | 6.2 | -87.1% | 3.3 .. 6.2 | 54.6 | 50.6 | 4058 | 13.8% | info |
| 6 -> 7 | 96 | 7.5 | -92.2% | 8.2 | -91.4% | 4.6 .. 8.3 | 71.6 | 66.5 | 7894 | 12.1% | info |
| 7 -> 8 | 192 | 12.2 | -93.6% | 13.7 | -92.8% | 7.1 .. 13.8 | 86.7 | 79.9 | 14559 | 15.8% | info |
| 8 -> 9 | 384 | 17.9 | -95.3% | 22.7 | -94.1% | 8.8 .. 22.7 | 104.8 | 96.8 | 29743 | 24.6% | info |
| 9 -> 10 | 768 | 32.9 | -95.7% | 27.7 | -96.4% | 7.6 .. 68.1 | 121.2 | 113.1 | 56348 | 45.7% | info |
Cumulative time to sea 7: mean 36.3 min, median 37.0 (p10 .. p90 31.2 .. 40.3) (target ~189 min) (info)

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
| 4 | shared | 50.0 | 67.5 | 1.35x |
| 7 | shared | 420.0 | 720.0 | 1.71x |

Sharing the market never speeds the gate up (>=1x) in every sampled sea, and an own market is exactly 1.00x -- PASS

## Sensitivity: +/-20% to K and to decay rate (SPEC_SYSTEMS §11 sim 5)

### Baseline (K=50000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | (baseline) |
| 4 | 67.50 | (baseline) |
| 7 | 720.00 | (baseline) |

### K +20% (deeper market) (K=60000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 12.67 | -2.6% |
| 4 | 65.00 | -3.7% |
| 7 | 660.00 | -8.3% |

### K -20% (shallower market) (K=40000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 72.50 | +7.4% |
| 7 | 780.00 | +8.3% |

### Decay rate +20% (faster decay) (K=50000, decayPerMinute=0.94)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 65.00 | -3.7% |
| 7 | 690.00 | -4.2% |

### Decay rate -20% (slower decay) (K=50000, decayPerMinute=0.96)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 13.00 | +0.0% |
| 4 | 70.00 | +3.7% |
| 7 | 750.00 | +4.2% |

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
