# Stage 2 first-minutes scenario

Generated 2026-11-06 02:47:57 by `lune run tools/sim/Ftue.luau` (SPEC_SYSTEMS §11 sim 9).

The scripted player of `tools/sim/FtuePolicy.luau` plays the first minutes
on the game's own logic modules (Ships, Warehouse, Shipyard, EggShop,
Items, Gates, Boss, Rewards). 300 seeds per variant; medians and
p10-p90. Current config: ftueBoost 4.2, board price 106 (both provisional).

## Purchase policy (shared with the early estimate)

Sea 1: first sale automatic; board for boat 1 when affordable (after the
hint delay); free egg at 1:30, equip its find; no levels (hidden), no coin
eggs; gate 2 when affordable. Sea 2: the free dock finishes at 4:00; from
gate 2 the frozen list below, each item when affordable, gate 3 first;
crab when it opens (5:00 after the dock), merge 2 crab boards + boat 1's
board into gold on boat 1.

Frozen sea-2 list: speed -> board_boat2 -> speed -> speed -> speed -> speed -> speed -> speed -> speed -> cargo -> cargo -> speed -> speed -> cargo -> cargo -> cargo -> cargo -> speed

Timing: first send 5s, claim 1s after return, sale 5s after claim, hint -> action 15s, gate 3s, fight 4s.

## Gates with the current config (variant A, the game now)

| Check | Value | Target | OK |
| --- | --- | --- | --- |
| ftueBoost | 4.2 | < 5 | PASS |
| Gate 2, median | 3:01.0 | 3:00 +/- 20s | PASS |
| Gate 3, median | 8:33.0 | 9:00 +/- 30s | PASS |
| Players inside the windows | gate 2: 86%, gate 3: 54% | -- | info |

## Where the spread comes from

| Variant | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |
| --- | --- | --- | --- | --- |
| A: everything random (the game now) | 3:01.0 | 1:58.0 .. 3:01.0 | 8:33.0 | 7:18.2 .. 9:16.8 |
| B: no departure events, egg finds random | 3:01.0 | 3:01.0 .. 3:01.0 | 9:39.2 | 9:39.2 .. 9:39.2 |
| C: departure events random, every egg its worst find | 3:01.0 | 1:58.0 .. 3:01.0 | 8:33.0 | 7:18.2 .. 9:16.8 |
| D (proposal): no random events before 10:00, scripted wooden_chest on voyage 4 (1.0 V coins) | 3:01.0 | 3:01.0 .. 3:01.0 | 9:39.2 | 9:39.2 .. 9:39.2 |

p10-p90 width -- gate 2: A 63 s, B 0 s, C 63 s, D 0 s; gate 3: A 118 s, B 0 s, C 118 s, D 0 s.

## The crab and egg luck

Requirement 3; least fleet power at the fight with every egg's worst find: 5 (the free egg is a forced rare, every rare gives 5). Fight time p10..p90 (A): 5:15.0 .. 5:15.0.
The requirement is below the worst case, so egg luck never delays the fight or, through its chest, gate 3; egg finds change no income in stage 2 (fleet power only).

## Three newcomers on one server (shared fish and banana markets)

| Variant | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |
| --- | --- | --- | --- | --- |
| A, one player | 3:01.0 | 1:58.0 .. 3:01.0 | 8:33.0 | 7:18.2 .. 9:16.8 |
| A, three players, every player counted | 3:01.0 | 1:58.0 .. 3:01.0 | 8:38.0 | 7:18.2 .. 9:23.0 |
| D, one player | 3:01.0 | 3:01.0 .. 3:01.0 | 9:39.2 | 9:39.2 .. 9:39.2 |
| D, three players | 3:01.0 | 3:01.0 .. 3:01.0 | 9:39.2 | 9:39.2 .. 9:45.5 |

Median shift from crowding (A): gate 2 +0.0 s, gate 3 +5.0 s.

## Bringing D's gate 3 back to 9:00 (for the owner's decision)

| Lever | Gate 2 | Gate 3 |
| --- | --- | --- |
| Scripted silver chest on voyage 11 with 4.0 V coins (instead of the wooden one) | 3:01.0 | 8:55.5 |
| Scripted silver chest on voyage 12 with 3.0 V coins (instead of the wooden one) | 3:01.0 | 8:55.5 |
| Scripted silver chest on voyage 13 with 3.0 V coins (instead of the wooden one) | 3:01.0 | 8:59.5 |
| Scripted silver chest on voyage 13 with 4.0 V coins (instead of the wooden one) | 3:01.0 | 8:53.2 |
| Crab chest 0.8 M of sea 2 (1333 coins) instead of 0.5 M | 3:01.0 | 9:16.8 |
| Crab chest 1.2 M of sea 2 (2000 coins) instead of 0.5 M | 3:01.0 | 8:59.5 |
| Crab chest 1.6 M of sea 2 (2666 coins) instead of 0.5 M | 3:01.0 | 8:53.2 |

Overall (current config): **PASS**
