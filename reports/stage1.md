# Stage 1 balance report

Generated 2026-11-03 21:59:43 by `lune run tools/sim/RunAll.luau`.

Verifies the stage 1 acceptance criteria from `CLAUDE.md`: egg rarity
shares match `src/shared/data/config.luau`, the pity guarantee triggers
for approximately 10% of players, and voyage time-to-gate doubles from
sea to sea.

Overall: **PASS**

## Eggs: rarity shares and pity guarantee

### basic egg (N = 200000)

| Rarity | Expected | Measured | Delta | OK |
| --- | --- | --- | --- | --- |
| common | 65.000% | 65.082% | +0.082 pp | PASS |
| uncommon | 24.000% | 23.952% | -0.048 pp | PASS |
| rare | 8.000% | 7.957% | -0.044 pp | PASS |
| epic | 2.500% | 2.498% | -0.002 pp | PASS |
| legendary | 0.400% | 0.403% | +0.003 pp | PASS |
| mythic | 0.100% | 0.105% | +0.005 pp | PASS |
| secret | 0.00200% | 0.00250% | n/a (too rare for a tight bound at this N) | info |
| golden bonus | 2.000% | 1.980% | PASS |

### silver egg (N = 200000)

| Rarity | Expected | Measured | Delta | OK |
| --- | --- | --- | --- | --- |
| common | 40.000% | 40.025% | +0.024 pp | PASS |
| uncommon | 32.000% | 31.904% | -0.096 pp | PASS |
| rare | 18.000% | 18.080% | +0.080 pp | PASS |
| epic | 8.000% | 8.027% | +0.027 pp | PASS |
| legendary | 1.600% | 1.577% | -0.023 pp | PASS |
| mythic | 0.400% | 0.385% | -0.015 pp | PASS |
| secret | 0.00200% | 0.00200% | n/a (too rare for a tight bound at this N) | info |
| golden bonus | 2.000% | 2.008% | PASS |

### gold egg (N = 200000)

| Rarity | Expected | Measured | Delta | OK |
| --- | --- | --- | --- | --- |
| common | 15.000% | 15.003% | +0.003 pp | PASS |
| uncommon | 30.000% | 29.856% | -0.144 pp | PASS |
| rare | 30.000% | 30.230% | +0.231 pp | PASS |
| epic | 18.000% | 18.008% | +0.009 pp | PASS |
| legendary | 5.500% | 5.450% | -0.050 pp | PASS |
| mythic | 1.500% | 1.452% | -0.048 pp | PASS |
| secret | 0.00200% | 0.00100% | n/a (too rare for a tight bound at this N) | info |
| golden bonus | 2.000% | 2.048% | PASS |

### Pity guarantee hit rate (target ~10% of players, N = 20000)

| Tier | guaranteeAfter | Measured hit rate | OK |
| --- | --- | --- | --- |
| basic | 458 | 10.17% | PASS |
| silver | 115 | 9.78% | PASS |
| gold | 32 | 10.09% | PASS |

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
