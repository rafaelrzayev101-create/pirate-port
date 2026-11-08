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
  is the Rojo plugin's sound `rbxassetid://203785492`. With Rojo's "Play
  Sounds" off (owner) it comes once per Play instead of three times: Rojo's
  `preloadAssets` loads it at every start (`ContentProvider:PreloadAsync`),
  which the setting does not turn off.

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

## Rejoin variants (`run_rejoin_variants.py`, one new player)

| Variant | Check | Result |
| --- | --- | --- |
| Stop right after the first claim, before the automatic sale | the owed sale happens once on join: sales 0 -> 1, fish 28 -> 0 | PASS |
| | coins = one sale (116 = the game's own sale function on the profile before) | PASS |
| Rejoin between gate 2 and 4:00 | the second dock is built (docks 2) | PASS |
| | the second boat appears once (ship_1, ship_2; boats in the world ship_1, ship_2) | PASS |
| Rejoin after the crab and the scripted chest | the crab stays beaten | PASS |
| | the free egg and the scripted chest stay claimed | PASS |
| | nothing is given again: coins 6381 -> 6381, inventory the same, no boss, chest or egg events in 20 s | PASS |
| Away for 11 minutes, a silver chest on each boat | the "Корабли вернулись" window opens | PASS |
| | "Забрать всё": both chest cards, one after the other | PASS |
| | a chest card is never on screen with an egg ceremony (the first chest's egg played between the two cards) | PASS |

Caveats: "nothing is given again" rests on the profile (coins, inventory, the
crab and reward flags) and on the absence of `boss_available`, `chest` and
`egg` events; the expected first sale (116) was worked out on the client's
profile copy just before Stop, at that moment's own fish price.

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

## Phone: the 667x375 device emulator

Run on 2026-11-08 by `tools/play/run_phone_layout.py` (`ui_layout.lua` and
`phone_layout.lua`), with Studio's device emulator left on at 667x375 by the
owner: the client reports touch input and a 666x316 safe area (the script
fails if it is not on). The checks ran with no window open, then with
"Яйца", "Верфь" and "Инвентарь" opened by their menu buttons (clicks, as a
player does).

PASS for what is measured:

| Check | Numbers | Result |
| --- | --- | --- |
| toast zone clear of windows, cards, menu, left column, Studio panel, popup numbers (`ui_layout.lua`) | zone 230,12 316x56 | PASS in all four states |
| find card buttons "Надеть" / "Отлично" at least 44 px and on screen | 48.4 px, bottom 290 of 316 | PASS |
| every button of the game's UI at least 44x44 | 15-22 buttons by state | PASS |
| text at least 14 px (TextSize; for TextScaled the rendered line, on shown objects only) | 22-37 labels by state | PASS |
| find card and chest card fit the screen | 186,76 293x228; 171,76 324x162 | PASS |
| Hud and Roblox's TouchGui in one coordinate space | both 0,0 666x316, CoreUISafeInsets | PASS |
| menu column clear of the jump button and above it | menu 554,54 100x164; jump 571,226 70x70 (bottom 218 < top 226) | PASS |
| "Верфь" window clear of the goal bar | window 33,76 599x162; goal 179,246 306x58 | PASS |
| egg row's "Открыть" and pity line inside the list, or the list scrolls | Открыть 164..220, pity 206..238, list 140..226, scrolls | PASS (by scrolling) |
| Studio panel folded into "Dev", clear of the coins | column hidden, toggle shown | PASS |
| popup numbers on the HUD layer, under the windows | HUD 10 < windows 20 | PASS |

In the no-window state the egg row check FAILs ("missing"): EggPanel builds
its rows when "Яйца" first opens; with the window opened it passes.

Not covered: buttons are measured, not pressed (only the menu buttons and
"Закрыть" were clicked) -- the egg ceremony and the boss fight were not
replayed on this profile (free egg and crab already used), their cards are
measured in place; menu icons and labels (no icon ids yet); a real phone.

## Left for the owner

- The phone emulator 667x375: measured through MCP (above). Pressing the
  egg ceremony and boss buttons on a phone, menu icons (when they exist) and
  a real device move to stage 6 (polish, phone).
- The 3D world by eye (captures have no 3D): from the owner's captures of
  21:55-21:56 — the dock sign reads in full, no grass on the boardwalk, "Продать
  всё" and "Забрать груз" once each, bottom right.
