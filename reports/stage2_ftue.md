# Stage 2 first-minutes scenario

Generated 2026-11-07 15:25:57 by `lune run tools/sim/Ftue.luau` (SPEC_SYSTEMS §11 sim 9).

The scripted player of `tools/sim/FtuePolicy.luau` plays the first minutes
on the game's own logic modules (Ships, Warehouse, Shipyard, EggShop,
Items, Gates, Boss, Rewards, FtueEvents); 300 seeds per row, medians and
p10-p90 (every player counted on crowded servers). Percentiles: the
ceil(p * n)-th of n sorted values (the median is the lower middle one).

## Purchase policy (shared with the early estimate)

Sea 1: first sale automatic; board for boat 1 when affordable (after the
hint delay); free egg at 1:30, equip its find; no levels (hidden), no coin
eggs; gate 2 when affordable. Sea 2: the free dock finishes at 4:00; from
gate 2 the frozen list below, each item when affordable, gate 3 first;
crab when it opens (5:00 after the dock); merge 2 crab boards + boat 1's
board into gold on boat 1.

Frozen sea-2 list: speed -> board_boat2 -> speed -> speed -> speed -> speed -> speed -> speed -> speed -> speed -> cargo -> cargo -> speed -> cargo -> cargo -> cargo -> cargo -> speed

Timing: first send 5s, claim 1s after return, first sale 5s after claim (the server's, config.ftue), later sales 5s after claim, hint -> action 15s, gate 3s, fight 4s.

## The game now: deterministic first ten minutes

No departure events before 10:00 of play; the scripted silver_chest (2.50 V coins) comes with the first voyage returning after 7:30.0 (the middle of the longest pause of the SPEC_ENGAGEMENT §2 timeline, 6:00 merge -> 9:00 gate 3). Scripted chest arrives: 7:42.0.

| Check | Value | Target | OK |
| --- | --- | --- | --- |
| ftueBoost | 4.17 | < 5 | PASS |
| Frozen list = re-derived on game modules | identical | identical | PASS |
| Crab requirement vs the least fleet power at the first try | 3 vs 5 (300 of 300 players got there) | requirement <= least power, every player | PASS |
| Gate 2, median (p10 .. p90) | 3:01.0 (3:01.0 .. 3:01.0) | 3:00 +/- 20s | PASS |
| Gate 3, median (p10 .. p90) | 8:59.0 (8:59.0 .. 8:59.0) | 9:00 +/- 30s | PASS |
| Players inside the windows | gate 2 100%, gate 3 100% | -- | info |
| Config holds the tuned values | boost 4.17, board 105, chest 2.50 V | boost 4.17, board 105, chest 2.50 V | PASS |

## Before and after the owner's decision

| Design | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |
| --- | --- | --- | --- | --- |
| Before: every departure rolls its event | 3:01.0 | 1:58.0 .. 3:01.0 | 8:37.0 | 7:17.0 .. 9:22.0 |
| After: the game now | 3:01.0 | 3:01.0 .. 3:01.0 | 8:59.0 | 8:59.0 .. 8:59.0 |
| Players inside the gate 3 window | -- | -- | before 58% | after 100% |

## Where a spread could still come from

| Variant | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |
| --- | --- | --- | --- | --- |
| The game now (egg finds random) | 3:01.0 | 3:01.0 .. 3:01.0 | 8:59.0 | 8:59.0 .. 8:59.0 |
| Every egg gives its worst find | 3:01.0 | 3:01.0 .. 3:01.0 | 8:59.0 | 8:59.0 .. 8:59.0 |
| No departure events and no scripted chest | 3:01.0 | 3:01.0 .. 3:01.0 | 9:45.0 | 9:45.0 .. 9:45.0 |

The crab: requirement 3; least fleet power at the first try with every egg's worst find 5 (the free egg is a forced rare). Crab beaten at 5:15.0 .. 5:15.0 (p10 .. p90).
Egg luck never delays the fight or, through its chest, gate 3; in stage 2 egg finds give fleet power only, no income.

## Three newcomers on one server (shared fish and banana markets)

| Variant | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |
| --- | --- | --- | --- | --- |
| The game now, one player | 3:01.0 | 3:01.0 .. 3:01.0 | 8:59.0 | 8:59.0 .. 8:59.0 |
| The game now, three players | 3:22.0 | 3:22.0 .. 3:22.0 | 9:20.0 | 9:20.0 .. 9:20.0 |
| Before the decision, three players | 3:22.0 | 1:58.0 .. 3:22.0 | 8:42.0 | 7:14.0 .. 9:29.0 |

Three players, the game now (median, shift from one player): gate 2 3:22.0 (+21.0 s) outside 3:00.0 +/- 20 s; gate 3 9:20.0 (+21.0 s) inside 9:00.0 +/- 30 s. Crowding moves a gate out of its window: owner question 1 in docs/plans/stage2.md.

## Owner question 1, option (d): a higher ftueBoost (reference only, not in the verdict)

The board price follows the boost (Ftue.boardPriceFor); the scripted chest is tuned by the scenario's own rule (Ftue.tuneChest) for each boost, and the game's 2.50 V is shown for reference. 300 seeds per row.

| ftueBoost | Board | Chest | Players | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 4.3 | 108 | 2.50 V (rule) | 1 | 3:01.0 | 3:01.0 .. 3:01.0 | 8:59.0 | 8:59.0 .. 8:59.0 |
| 4.3 | 108 | 2.50 V (rule) | 3 | 3:01.0 | 3:01.0 .. 3:01.0 | 9:05.0 | 9:05.0 .. 9:05.0 |
| 4.5 | 113 | 1.75 V (rule) | 1 | 3:01.0 | 3:01.0 .. 3:01.0 | 9:03.0 | 9:03.0 .. 9:03.0 |
| 4.5 | 113 | 1.75 V (rule) | 3 | 3:01.0 | 3:01.0 .. 3:01.0 | 9:20.0 | 9:20.0 .. 9:20.0 |
| 4.5 | 113 | 2.50 V (the game's) | 1 | 3:01.0 | 3:01.0 .. 3:01.0 | 8:57.0 | 8:57.0 .. 8:57.0 |
| 4.5 | 113 | 2.50 V (the game's) | 3 | 3:01.0 | 3:01.0 .. 3:01.0 | 9:03.0 | 9:03.0 .. 9:03.0 |


The gate 2 plateau: boosts 4.00 .. 5.00 in 0.01 steps, 5 seeds each (gate 2 does not depend on the scripted chest).

| Player | Gate 2 on the plateau | Plateau | Just below | Just above |
| --- | --- | --- | --- | --- |
| one player | 3:01.0 | 4.17 .. 4.87 | 4.16: 3:22.0 | 4.88: 2:40.0 |
| three newcomers | 3:01.0 | 4.19 .. 4.89 | 4.18: 3:22.0 | 4.90: 2:40.0 |
| one player, +1 s per action | 3:18.0 | 4.17 .. 4.87 | 4.16: 3:41.0 | 4.88: 2:55.0 |

## A slower player (nothing is tuned for this)

Seconds the player adds to every claim, send and sale (not the server's first sale), on top of the policy's timing.

| Extra delay | Gate 2 | Gate 3 |
| --- | --- | --- |
| 0 s | 3:01.0 | 8:59.0 |
| 1 s | 3:18.0 | 9:33.0 |
| 3 s | 3:52.0 | 10:25.0 |

## Tuning

ftueBoost: the smallest value with gate 2 closest to 3:00 is 4.17 (gate 2 at 3:01.0); the board price at it is round(0.9 x 116.7) = 105.

Scripted chest coins (x V of its voyage) -> gate 3:

| vMultiple | Gate 3 |
| --- | --- |
| 0.00 | 9:45.0 |
| 1.00 | 9:22.0 |
| 2.00 | 9:05.0 |
| 2.50 (chosen) | 8:59.0 |
| 3.00 | 8:59.0 |
| 4.00 | 8:42.0 |
| 5.00 | 8:36.0 |
| 6.00 | 8:13.0 |
| 7.00 | 7:56.0 |
| 8.00 | 7:50.0 |
| 9.00 | 7:45.0 |
| 10.00 | 7:45.0 |

Chosen: 2.50 V, gate 3 at 8:59.0.

Overall: **PASS**
