# Stage 2 first-minutes scenario

Generated 2026-11-19 22:42:51 by `lune run tools/sim/Ftue.luau` (SPEC_SYSTEMS §11 sim 9).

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
board into gold on boat 1. From gate 3 to 10:00 (stage 3): the second
frozen list, the rebuild done at a boat's return; the early estimate
(FtueEstimate) stops at gate 3 and shares only the sea-2 list. From
10:00 to 15:00 (commit G): the third frozen list by the same rule, the
sea-2 boss fought once it opens and the power is enough.

Frozen sea-2 list: speed -> board_boat2 -> speed -> speed -> speed -> speed -> speed -> speed -> speed -> speed -> cargo -> cargo -> speed -> cargo -> cargo -> cargo -> cargo -> speed
Gate 3 to 10:00, frozen list: rebuild (at a boat's return)
10:00 to 15:00, frozen list: rebuild -> speed -> speed -> speed -> speed -> cargo -> cargo -> cargo

Timing: first send 5s, claim 1s after return, first sale 5s after claim (the server's, config.ftue), later sales 5s after claim, hint -> action 15s, gate 3s, fight 4s.

## The game now: deterministic first ten minutes

No departure events before 10:00 of play; the scripted silver_chest (2.50 V coins) comes with the first voyage returning after 7:30.0 (the middle of the longest pause of the SPEC_ENGAGEMENT §2 timeline, 6:00 merge -> 9:00 gate 3). Scripted chest arrives: 7:42.0.

| Check | Value | Target | OK |
| --- | --- | --- | --- |
| ftueBoost | 4.17 | < 5 | PASS |
| Frozen lists = re-derived on game modules (sea 2; gate 3 to 10:00) | identical; 8:59-10:00: rebuild | identical | PASS |
| The first sloop (rebuild at a boat's return), median (p10 .. p90) | 10:00.0 (10:00.0 .. 10:00.0) | -- | info |
| No egg bought before gate 3 (egg_s2_basic a candidate) or before 10:00 (egg_s3_basic) | none | none | PASS |
| First-entry events of seas 2-3: given before 10:00 / gates 2 and 3 marked both (players) | 0 / 300 of 300 | 0 / all | PASS |
| Bosses of seas 2-7 open before 10:00 (players) | 0 of 300 | 0 | PASS |
| Frozen list 10:00 to 15:00 = re-derived (commit G) | rebuild -> speed -> speed -> speed -> speed -> cargo -> cargo -> cargo | identical | PASS |
| The book at 15:00 (funnel step 12): sea 1's section, rows found, median (p10 .. p90) | 6 of 21, 28.6% (6 .. 6) | 6 of 21 (SPEC_ENGAGEMENT §2) | info |
| No catalog reward by 15:00 in any run of the scenario (commit I: the gates' windows hold, the owner's rule; sea 1's rows at 10:00, median, of 21; its first threshold, 30%, at 7 rows) | 0 in every simulate of the scenario's design in this run, the tuning's candidates and the pool's jobs included (24 in the comparison designs -- in random every departure rolls its event, and the chests' eggs bring sea 1's section to 30% before 10:00; info); 0 before 10:00 and 0 by 15:00 in the 300 players; 6 rows | 0 (else: rerun without the rewards, plan, commit I) | PASS |
| The whole book at 15:00, median (p10 .. p90) | 2.63% (2.63 .. 3.01), 300 players | -- | info |
| The sea-2 boss by 15:00: opened at 11:00.0 / beaten (players), the win's minute; effective power at 15:00 vs its requirement, median (p10 .. p90) | 300 / 0 of 300, none; 5 (5 .. 10) vs 80 | -- | info |
| Whatever the luck: an egg's share of a ship's income (every find in an empty slot) vs the §1 threshold | sea 2 2.31% vs 5.6%; sea 3 1.98% vs 3.4% (on the sloop, 83% of the fleet's coins) | below | PASS |
| Crab requirement vs the least fleet power at the first try | 3 vs 5 (300 of 300 players got there) | requirement <= least power, every player | PASS |
| Gate 2, median (p10 .. p90) | 3:01.0 (3:01.0 .. 3:01.0) | 3:00 +/- 20s | PASS |
| Gate 3, median (p10 .. p90) | 8:59.0 (8:59.0 .. 8:59.0) | 9:00 +/- 30s | PASS |
| Players inside the windows | gate 2 100%, gate 3 100% | -- | info |
| 3 newcomers on one server, medians | gate 2 3:01.0 (+0.0 s) inside 3:00.0 +/- 20 s; gate 3 8:59.0 (+0.0 s) inside 9:00.0 +/- 30 s | both windows | PASS |
| Income does not drop (least after / before over every player): one player | gate 2 x1.19, boost end x1.00, gate 3 x1.00; fish left at the boost end 0 | >= x1.00 | PASS |
| Income does not drop: 3 newcomers on one server | gate 2 x1.19, boost end x1.00, gate 3 x1.00; fish left at the boost end 0 | >= x1.00 | PASS |
| Config holds the tuned values | boost 4.17, board 105, chest 2.50 V | boost 4.17, board 105, chest 2.50 V | PASS |

Owner's income invariant (stage 3 plan, part 1, decision 2): coins per minute on the fleet's routes right before and right after each event, on the same market. Gate 2 carries the boost condition (boosted fish before, bananas without the boost after); the boost-end row is equal by definition (no route leads to sea 1 by then) and shows the fish left to sell without the boost; gate 3 guards the route rule.

## Before and after the owner's decision

| Design | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |
| --- | --- | --- | --- | --- |
| Before: every departure rolls its event | 3:01.0 | 1:58.0 .. 3:01.0 | 8:36.0 | 7:17.0 .. 9:22.0 |
| After: the game now | 3:01.0 | 3:01.0 .. 3:01.0 | 8:59.0 | 8:59.0 .. 8:59.0 |
| Players inside the gate 3 window | -- | -- | before 56% | after 100% |

## Where a spread could still come from

| Variant | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |
| --- | --- | --- | --- | --- |
| The game now (egg finds random) | 3:01.0 | 3:01.0 .. 3:01.0 | 8:59.0 | 8:59.0 .. 8:59.0 |
| Every egg gives its worst find | 3:01.0 | 3:01.0 .. 3:01.0 | 8:59.0 | 8:59.0 .. 8:59.0 |
| No departure events and no scripted chest | 3:01.0 | 3:01.0 .. 3:01.0 | 9:45.0 | 9:45.0 .. 9:45.0 |

The crab: requirement 3; least fleet power at the first try with every egg's worst find 5 (the free egg is a forced rare). Crab beaten at 5:15.0 .. 5:15.0 (p10 .. p90).
Egg luck never delays the fight or, through its chest, gate 3; in stage 2 egg finds give fleet power only, no income.

## Newcomers on one server: before and after edit 10

Before: one fish market per server. After (the game now): each player's own fish market (sea 1 marketScope "player", owner 2026-11-07); banana (sea 2) is shared in both. One player and three newcomers are in the verdict; 4-8 newcomers are for information.

| Players | Fish market | Gate 2 median (p10 .. p90) | Gate 2 window | Gate 3 median (p10 .. p90) | Gate 3 window |
| --- | --- | --- | --- | --- | --- |
| 1 | one per server | 3:01.0 (3:01.0 .. 3:01.0) | inside | 8:59.0 (8:59.0 .. 8:59.0) | inside |
| 1 | own (the game now) | 3:01.0 (3:01.0 .. 3:01.0) | inside | 8:59.0 (8:59.0 .. 8:59.0) | inside |
| 3 | one per server | 3:22.0 (3:22.0 .. 3:22.0) | outside | 9:20.0 (9:20.0 .. 9:20.0) | inside |
| 3 | own (the game now) | 3:01.0 (3:01.0 .. 3:01.0) | inside | 8:59.0 (8:59.0 .. 9:22.0) | inside |
| 4 | one per server | 3:22.0 (3:22.0 .. 3:22.0) | outside | 9:30.0 (9:30.0 .. 9:30.0) | inside |
| 4 | own (the game now) | 3:01.0 (3:01.0 .. 3:01.0) | inside | 9:22.0 (9:22.0 .. 9:22.0) | inside |
| 6 | one per server | 3:22.0 (3:22.0 .. 3:22.0) | outside | 9:30.0 (9:30.0 .. 9:43.0) | inside |
| 6 | own (the game now) | 3:01.0 (3:01.0 .. 3:01.0) | inside | 9:22.0 (9:22.0 .. 9:22.0) | inside |
| 8 | one per server | 3:22.0 (3:22.0 .. 3:22.0) | outside | 9:53.0 (9:43.0 .. 9:53.0) | outside |
| 8 | own (the game now) | 3:01.0 (3:01.0 .. 3:01.0) | inside | 9:45.0 (9:22.0 .. 9:47.0) | outside |

The game now, outside a window: 8 newcomers (gate 2 3:01.0, gate 3 9:45.0). Sea 2's banana market is shared (owner); open question for stage 4 in docs/plans/stage2.md.
Spread on a full server (8 newcomers, the game now): each player's gate 3 is the same on every seed; the p10 .. p90 spread comes from the players' order within a tick (who sells first), not from luck.

## The gate 2 plateau (information)

The gate 2 plateau: boosts 4.00 .. 5.00 in 0.01 steps, 5 seeds each (gate 2 does not depend on the scripted chest).

| Player | Gate 2 on the plateau | Plateau | Just below | Just above |
| --- | --- | --- | --- | --- |
| one player | 3:01.0 | 4.17 .. 4.87 | 4.16: 3:22.0 | 4.88: 2:40.0 |
| three newcomers | 3:01.0 | 4.17 .. 4.87 | 4.16: 3:22.0 | 4.88: 2:40.0 |
| one player, +1 s per action | 3:18.0 | 4.17 .. 4.87 | 4.16: 3:41.0 | 4.88: 2:55.0 |

## A slower player (nothing is tuned for this)

Seconds the player adds to every claim, send and sale (not the server's first sale), on top of the policy's timing.

| Extra delay | Gate 2 | Gate 3 |
| --- | --- | --- |
| 0 s | 3:01.0 | 8:59.0 |
| 1 s | 3:18.0 | 9:33.0 |
| 3 s | 3:52.0 | 10:14.0 |

## Tuning

ftueBoost: the smallest value with gate 2 closest to 3:00 is 4.17 (gate 2 at 3:01.0); the board price at it is round(0.9 x 116.7) = 105.

Scripted chest coins (x V of its voyage) -> gate 3:

| vMultiple | Gate 3 |
| --- | --- |
| 0.00 | 9:45.0 |
| 1.00 | 9:22.0 |
| 2.00 | 8:59.0 |
| 2.25 | 8:59.0 |
| 2.50 (chosen) | 8:59.0 |
| 2.75 | 8:59.0 |
| 3.00 | 8:59.0 |
| 4.00 | 8:36.0 |
| 5.00 | 8:36.0 |
| 6.00 | 8:13.0 |
| 7.00 | 7:50.0 |
| 8.00 | 7:50.0 |
| 9.00 | 7:45.0 |
| 10.00 | 7:45.0 |

Chosen: 2.50 V, gate 3 at 8:59.0 (the config's sum stays while its gate 3 is among the closest to 9:00; else the smallest of them -- stage 2 plan, R2).

Overall: **PASS**
