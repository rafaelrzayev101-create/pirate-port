# Stage 2 Play checks through Studio's MCP

Run on 2026-11-07 in Roblox Studio 0.746 under Vinegar, through the built-in
MCP server (`tools/studio_mcp.sh`), by the scripts in `tools/play/`:

- `run_ftue.py` + `ftue_driver.lua` — a scripted newcomer plays from the Studio
  profile reset to gate 3 and a voyage after 10:00, by the policy of
  `tools/sim/FtuePolicy.luau` (claim 1 s after return, hand sale 5 s after an
  unload, hints acted on after 15 s, gates after 3 s, the frozen sea-2 list),
  sending the intents the buttons send; at 10:00 the next voyage is set to a
  silver chest with the Studio panel ("След. рейс"), so the hint and a chest
  are seen; screen captures of egg and chest cards and every 90 s.
- `run_rejoin.py` — Stop while a boat is at sea and another is idle at its
  dock, stay away longer than the voyage, Play; compares the profile before
  and after (a full sync asked for with the Studio-only `Dev_Resync`).
- `ui_layout.lua` — the toast zone against windows, cards, menus and panels.
- `dock_clearance.lua` — boats at their docks against the dock's own parts.

Screen captures show the interface only (Studio draws no 3D world in them).

## First minutes: from the reset to gate 3 and a voyage after 10:00

| Step | Play (server log) | Scenario sim (`reports/stage2_ftue.md`) |
| --- | --- | --- |
| first voyage sent | 0:02 | 0:05 (the driver sends at once; the sim waits 5 s) |
| first sale (the server's) | 0:28 | -- |
| board for boat 1 | 0:43 | 0:46 |
| free egg opened, find equipped | 1:46 / 1:47 | -- |
| gate 2 | 2:57 | 3:01 |
| second dock | 4:00 | 4:00 |
| crab beaten | 5:16 | 5:15 |
| first merge (gold board) | 5:32 | 5:34 |
| scripted silver chest | 7:38 | 7:42 |
| gate 3 | 8:55 | 8:59 |

- Gate 2 inside 3:00 +/- 20 s, gate 3 inside 9:00 +/- 30 s. Funnel steps 1-10
  in order, no stalls; 0 refusals from the server in the whole pass.
- After 10:00: the forced silver chest showed its hint at departure (10:14,
  "chest"); on return (11:13) the chest card came, then the egg from it — the
  egg ceremony was on screen with the chest card already gone.
- Output: `[RequireCheck server] all 53 modules load`, `[RequireCheck client]
  all 60 modules load`, no warning or error from our code; the only other line
  is the Rojo plugin's notification sound (`rbxassetid://203785492`, Rojo ->
  Settings -> Play Sounds).

## Rejoin in the middle of a voyage

| Check | Result |
| --- | --- |
| ship_1 at sea on leave is back, same voyage, cargo 347 -> 347 | PASS |
| ship_2 idle at its dock sailed on leave (departed at leave time) | PASS |
| coins 39700 -> 39700 | PASS |
| equipped items unchanged | PASS |
| inventory unchanged | PASS |
| no "Корабли вернулись" window after 65 s away | PASS |

Before leaving, the script sold the stock, unloaded the boats that were
back and sent boat 1 only (the intents a player sends), so boat 2 stood idle
at its dock. Chest pity moved 3 -> 4: the boat sent on leave rolled its
departure event (after 10:00, as any departure does).

### Not run yet (plan, «Проверки в Play», Б)

- Stop right after the first claim, before the automatic first sale: coins
  arrive once.
- Away for 11 minutes: the "Корабли вернулись" window with its list, never
  over another window; two chests -- both cards seen.
- Rejoin between gate 2 and 4:00: the dock build goes on, boat 2 appears once.
- Rejoin after the crab and the scripted chest: the crab does not come back,
  the chest and the free egg are not given again.

## Layout: the toast zone

| Studio window (safe area) | Checks | Failed |
| --- | --- | --- |
| 1437x561 | 26 | 0 |
| 1272x383 | 25 | 0 |

Windows ("Верфь", "Яйца", "Инвентарь", "Корабли вернулись"), the find card
with its NEW badge and buttons, the egg, "Пропустить", the chest card, the
coins, the left column (warehouse, boosts), the menu, the Studio panel and a
coin number are all clear of the toast; the card's buttons are 56 px and on
screen; the egg row's pity line fits and is clear of "Шансы" and the price.

## Boats at their docks

0 overlaps between any boat part and any visible dock part on all plots; the
hull ends at y = -0.80, the nearest dock parts start above y = 0.40.

## Left for the owner

- The phone emulator 667x375 (Test -> Device): MCP has no device emulation.
- The 3D world by eye (captures have no 3D): from the owner's captures of
  21:55-21:56 — the dock sign reads in full, no grass on the boardwalk, "Продать
  всё" and "Забрать груз" once each, bottom right.
