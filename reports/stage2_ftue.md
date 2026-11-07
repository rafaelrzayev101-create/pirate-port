# Stage 2 first-minutes scenario

Generated 2026-11-07 13:41:19 by `lune run tools/sim/Ftue.luau` (SPEC_SYSTEMS §11 sim 9).

The scripted player of `tools/sim/FtuePolicy.luau` plays the first minutes
on the game's own logic modules (Ships, Warehouse, Shipyard, EggShop,
Items, Gates, Boss, Rewards, FtueEvents); 300 seeds per row, medians and
p10-p90 (every player counted on crowded servers).

## Purchase policy (shared with the early estimate)

Sea 1: first sale automatic; board for boat 1 when affordable (after the
hint delay); free egg at 1:30, equip its find; no levels (hidden), no coin
eggs; gate 2 when affordable. Sea 2: the free dock finishes at 4:00; from
gate 2 the frozen list below, each item when affordable, gate 3 first;
crab when it opens (5:00 after the dock); merge 2 crab boards + boat 1's
board into gold on boat 1.

Frozen sea-2 list: speed -> board_boat2 -> speed -> speed -> speed -> speed -> speed -> speed -> speed -> speed -> cargo -> cargo -> speed -> cargo -> cargo -> cargo -> cargo -> speed

Timing: first send 5s, claim 1s after return, sale 5s after claim, hint -> action 15s, gate 3s, fight 4s.

## The game now: deterministic first ten minutes

No departure events before 10:00 of play; the scripted silver_chest (2.50 V coins) comes with the first voyage returning after 7:30.0 (the middle of the longest pause of the SPEC_ENGAGEMENT §2 timeline, 6:00 merge -> 9:00 gate 3). Scripted chest arrives: 7:42.0.

| Check | Value | Target | OK |
| --- | --- | --- | --- |
| ftueBoost | 4.17 | < 5 | PASS |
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

The crab: requirement 3; least fleet power at the fight with every egg's worst find 5 (the free egg is a forced rare). Fight at 5:15.0 .. 5:15.0 (p10 .. p90).
Egg luck never delays the fight or, through its chest, gate 3; in stage 2 egg finds give fleet power only, no income.

## Three newcomers on one server (shared fish and banana markets)

| Variant | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |
| --- | --- | --- | --- | --- |
| The game now, one player | 3:01.0 | 3:01.0 .. 3:01.0 | 8:59.0 | 8:59.0 .. 8:59.0 |
| The game now, three players | 3:22.0 | 3:22.0 .. 3:22.0 | 9:20.0 | 9:20.0 .. 9:20.0 |
| Before the decision, three players | 3:22.0 | 1:58.0 .. 3:22.0 | 8:42.0 | 7:14.0 .. 9:29.0 |

Median shift from crowding (the game now): gate 2 +21.0 s, gate 3 +21.0 s -- too small to need per-player market supply.

## A slower player (nothing is tuned for this)

Seconds the player adds to every claim, send and sale, on top of the policy's timing.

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
