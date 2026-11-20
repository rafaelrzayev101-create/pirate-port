# Slow check: never rebuilds (SPEC_SYSTEMS §11 sim 8)

Generated 2026-11-20 07:32:08 by `lune run tools/sim/RunSlow.luau`.

A player who never rebuilds (the boats of sea 2 only, levels and eggs as the reference) against run (b), seas 3-9: 50 trajectories on the report's seeds (222 + i), each stopped at 3000 minutes of play; one that did not open a gate by then counts as "never" there (the padded median). Run when k or the rebuild rules change (owner, 2026-11-19); RunAll checks the fingerprint below against the config and runs a smoke version.

| Sea | Median, min (never rebuilds) | Reached | Median, min (reference) | Not faster | OK |
| --- | --- | --- | --- | --- | --- |
| 3 | 12.2 | 50 of 50 | 9.9 | yes | PASS |
| 4 | 132.8 | 50 of 50 | 20.3 | yes | PASS |
| 5 | 818.7 | 50 of 50 | 41.2 | yes | PASS |
| 6 | never | 19 of 50 | 85.6 | yes | PASS |
| 7 | never | 1 of 50 | 192.9 | yes | PASS |
| 8 | never | 0 of 50 | 378.0 | yes | PASS |
| 9 | never | 0 of 50 | 761.7 | yes | PASS |

Fingerprint: `boat@2 k=1 price=0 slots=cannon2,crew2,mast1,plank1,sail1; sloop@3 k=0.96 price=2000 slots=cannon2,crew3,mast1,plank1,sail1; brig@4 k=1.03 price=20000 slots=cannon4,captain1,crew4,mast2,plank1,sail2; frigate@5 k=1.07 price=200000 slots=cannon4,captain1,crew6,mast2,plank1,sail2; galleon@6 k=0.96 price=2000000 slots=cannon6,captain1,crew8,mast3,plank1,sail3; ship_of_the_line@7 k=0.74 price=20000000 slots=cannon8,captain1,crew10,engine1,mast3,plank1,sail3; flagship@8 k=0.49 price=200000000 slots=cannon8,captain1,crew12,engine1,mast4,plank1,sail4; future_9@9 k=0.42 price=2000000000 slots=cannon8,captain1,crew12,engine1,mast4,plank1,sail4; future_10@10 k=0.42 price=20000000000 slots=cannon8,captain1,crew12,engine1,mast4,plank1,sail4; olderClassFactor=0.2`

Overall: **PASS**
