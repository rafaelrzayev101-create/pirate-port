# Stage 1 balance report

Generated 2026-11-05 21:25:55 by `lune run tools/sim/RunAll.luau`.

Verifies the SPEC_SYSTEMS §11 invariants: egg rarity shares and the pity
guarantee hit rate (OpenEggs), merge combinatorics (MergeChains), gate
time doubling (GateTiming), the chest pity guarantee (ChestPity), a
reference player's time to each gate (ReferencePlayer), market
crowding and resource-switching (MarketCrowding), and K/decay
sensitivity (Sensitivity). ReferencePlayer's model is a temporary
stand-in pending stage 3 ship/item content -- see its own section for
what is and isn't expected to pass.

Overall: **FAIL**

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
Three runs: (a) no purchases at all; (b) the stage-1 ship-class stand-in
(cost scales x10 per sea, levels reset each sea) -- this is the run
SPEC_SYSTEMS §11's +/-20% criterion is checked against; (c) comparison
only, never tuned -- the published flat cost curve with levels carried
across seas. R0 and C0 are calibrated against seas 1-2 only; seas 3-9
are the held-out check, not a tuning target.

Holdout note: at R0=333/C0=100 (both already the spec's own published
numbers, untouched), seas 1-6 and 8 land within +/-20% and the headline
cumulative-to-sea-7 criterion passes, but seas 7 and 9 (the longest
voyages, so only a handful of large, lumpy sales happen before the
gate) overshoot it. In every sea the greedy rule's average cargo/speed
level is 0: the smoothed milestone's per-level gain is small enough
that no single upgrade recoups its coin cost before that sea's gate,
so (a) and (b) end up numerically close. Both are flagged here as
known limitations of this temporary stand-in, not of SPEC_SYSTEMS
itself -- real ship/plank/power data (stage 3) should replace it.

### (a) No purchases

| Sea -> gate | Target T(n), min | Measured, min | Delta | Cargo L | Speed L | units/min | Chest share | OK |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 2.8 | -8.1% | 0.0 | 0.0 | 333 | 12.2% | info |
| 2 -> 3 | 6 | 5.7 | -4.6% | 0.0 | 0.0 | 332 | 9.1% | info |
| 3 -> 4 | 12 | 12.0 | -0.2% | 0.0 | 0.0 | 333 | 11.5% | info |
| 4 -> 5 | 24 | 24.4 | +1.6% | 0.0 | 0.0 | 333 | 15.1% | info |
| 5 -> 6 | 48 | 53.2 | +10.9% | 0.0 | 0.0 | 333 | 13.4% | info |
| 6 -> 7 | 96 | 110.7 | +15.3% | 0.0 | 0.0 | 333 | 7.9% | info |
| 7 -> 8 | 192 | 251.1 | +30.8% | 0.0 | 0.0 | 333 | 7.9% | info |
| 8 -> 9 | 384 | 434.2 | +13.1% | 0.0 | 0.0 | 333 | 4.5% | info |
| 9 -> 10 | 768 | 1074.4 | +39.9% | 0.0 | 0.0 | 333 | 5.5% | info |
Cumulative time to sea 7: 208.8 min (target ~189 min) (info)

### (b) Ship-class stand-in (checked)

| Sea -> gate | Target T(n), min | Measured, min | Delta | Cargo L | Speed L | units/min | Chest share | OK |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 2.8 | -6.6% | 0.0 | 0.0 | 333 | 11.2% | PASS |
| 2 -> 3 | 6 | 5.7 | -4.6% | 0.0 | 0.0 | 332 | 9.3% | PASS |
| 3 -> 4 | 12 | 12.2 | +1.7% | 0.0 | 0.0 | 333 | 11.3% | PASS |
| 4 -> 5 | 24 | 25.7 | +7.0% | 0.0 | 0.0 | 333 | 12.8% | PASS |
| 5 -> 6 | 48 | 51.2 | +6.8% | 0.0 | 0.0 | 333 | 14.5% | PASS |
| 6 -> 7 | 96 | 111.0 | +15.6% | 0.0 | 0.0 | 333 | 6.4% | PASS |
| 7 -> 8 | 192 | 253.3 | +32.0% | 0.0 | 0.0 | 333 | 6.7% | FAIL |
| 8 -> 9 | 384 | 436.5 | +13.7% | 0.0 | 0.0 | 333 | 4.6% | PASS |
| 9 -> 10 | 768 | 1068.8 | +39.2% | 0.0 | 0.0 | 333 | 5.3% | FAIL |
Cumulative time to sea 7: 208.6 min (target ~189 min) -- PASS

### (c) Flat published cost, persistent levels (comparison only)

| Sea -> gate | Target T(n), min | Measured, min | Delta | Cargo L | Speed L | units/min | Chest share | OK |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 -> 2 | 3 | 2.8 | -8.2% | 0.0 | 0.0 | 333 | 11.9% | info |
| 2 -> 3 | 6 | 3.6 | -40.4% | 7.3 | 10.7 | 690 | 10.0% | info |
| 3 -> 4 | 12 | 3.2 | -73.2% | 22.6 | 22.8 | 1641 | 7.9% | info |
| 4 -> 5 | 24 | 3.5 | -85.5% | 39.0 | 37.1 | 3542 | 5.6% | info |
| 5 -> 6 | 48 | 4.5 | -90.5% | 50.8 | 47.8 | 6093 | 7.3% | info |
| 6 -> 7 | 96 | 9.2 | -90.4% | 52.7 | 48.8 | 8169 | 15.2% | info |
| 7 -> 8 | 192 | 15.3 | -92.0% | 52.7 | 48.8 | 8508 | 2.0% | info |
| 8 -> 9 | 384 | 59.5 | -84.5% | 74.9 | 69.3 | 14185 | 14.3% | info |
| 9 -> 10 | 768 | 82.8 | -89.2% | 83.6 | 77.3 | 25776 | 5.3% | info |
Cumulative time to sea 7: 26.8 min (target ~189 min) (info)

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
| 1 | 3.3 | 3.3 | 1.00x |
| 4 | 30.0 | 45.0 | 1.50x |
| 7 | 270.0 | 810.0 | 3.00x |

Sharing the market never speeds the gate up (>=1x) in every sampled sea -- PASS

## Sensitivity: +/-20% to K and to decay rate (SPEC_SYSTEMS §11 sim 5)

### Baseline (K=50000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 3.33 | (baseline) |
| 4 | 45.00 | (baseline) |
| 7 | 810.00 | (baseline) |

### K +20% (deeper market) (K=60000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 3.33 | +0.0% |
| 4 | 40.00 | -11.1% |
| 7 | 720.00 | -11.1% |

### K -20% (shallower market) (K=40000, decayPerMinute=0.95)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 3.67 | +10.0% |
| 4 | 50.00 | +11.1% |
| 7 | 900.00 | +11.1% |

### Decay rate +20% (faster decay) (K=50000, decayPerMinute=0.94)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 3.33 | +0.0% |
| 4 | 40.00 | -11.1% |
| 7 | 810.00 | +0.0% |

### Decay rate -20% (slower decay) (K=50000, decayPerMinute=0.96)

| Sea | Time, min | vs baseline |
| --- | --- | --- |
| 1 | 3.33 | +0.0% |
| 4 | 45.00 | +0.0% |
| 7 | 810.00 | +0.0% |

Direction check -- bigger K / faster decay never slower, smaller K / slower decay never faster: PASS
