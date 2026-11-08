# Stage 3 Play checks through Studio's MCP

Run in Roblox Studio 0.746 under Vinegar, through the built-in MCP server
(`tools/studio_mcp.sh`), by the scripts in `tools/play/`.

## Part 1, commit 1: warehouse lines with full warehouses

`tools/play/run_warehouse_lines.py` + `warehouse_lines.lua` (2026-11-08). From
commit 1 a resource holds `Ships.capacity`: 200 in seas 1-2, then three
voyages of its sea's class (504 in sea 3 up to 15 120 from sea 7). The
panel's lines are TextScaled, so a long line shrinks instead of being cut.
The check clones the panel's own fish line, sets the text of a full
warehouse of every sea and reads the rendered text; the clones are removed.

Studio's Play window was 666x316 (safe area), the size of the 667x375 phone
emulator: the line is 190x24 px.

| Sea | Line | Line height, px | Fits | OK |
| --- | --- | --- | --- | --- |
| 1 | рыба: 200 / 200 | 24 | yes | PASS |
| 2 | бананы: 200 / 200 | 24 | yes | PASS |
| 3 | жемчуг: 504 / 504 | 24 | yes | PASS |
| 4 | перец: 1260 / 1260 | 24 | yes | PASS |
| 5 | железо: 3024 / 3024 | 23 | yes | PASS |
| 6 | изумруды: 7560 / 7560 | 21 | yes | PASS |
| 7 | меха: 15120 / 15120 | 24 | yes | PASS |
| 8 | обсидиан: 15120 / 15120 | 20 | yes | info |
| 9 | эктоплазма: 15120 / 15120 | 18 | yes | info |
| 10 | чёрный жемчуг: 15120 / 15120 | 16 | yes | info |

Seas 1-7: 0 failed; every line fits and its line height is at least 21 px
(the minimum is 14). Seas 8-10 are closed at launch (part 3), info only. Output of
that Play: `[RequireCheck …]` lines, no warning or error from our code, the
Rojo plugin's sound line once.

The panel is the same 210 px wide at any window size (`Theme.coinPanelWidth`,
no UIScale on the HUD), so the larger Studio windows (1437x561, 1272x383) give
the same lines; that is by the code, not measured there. The owner's phone
check of these lines on a device (plan, «Проверки в Play (часть 1)») stays.

## Part 2, commit 1: item cards with fleet power and the effect apart

`tools/play/run_card_lines.py` + `card_lines.lua` (2026-11-08), on the client
with "Инвентарь" opened by its menu button.

| Check | Detail | OK |
| --- | --- | --- |
| card lines match the item's numbers (an effect line if it has an effect, a power line if its power is above 0) | 78 cards: every item x normal, gold, rainbow | PASS |
| today's cards are one line | gold pine board «+75% груза»; rare bronze cannon «+5 к силе флота» | PASS |
| "Инвентарь": no text over two lines | 27 labels on this profile | PASS |

With the windows open (`run_phone_layout.py`, 666x316): 0 failures, the
Studio log has no warning or error from our code.

## Part 2, commit 2b: a bought egg goes through the luck with cooks

Through MCP (2026-11-08), on the Studio profile: "Яйца" opened by its menu
button, "111" on the basic egg clicked. Coins 3.13K -> 3.02K (one price), the
find card came up («Обычный · Бронзовая пушка · +1 к силе флота · NEW»), and
the Studio log has no warning or error from our code. No item in the data
has the luck effect yet, so the roll's luck is the boost alone (1 here).

## Part 1, commit 1b: a ship sails to its class's sea

Through MCP (2026-11-08): `python3 tools/play/run_ftue.py --restart --minutes 14`,
the first-minutes driver from the Studio profile reset to new. Gate 2 at play
2:56, the second dock at 4:00, gate 3 at play 8:54; the driver logs the sea of
every voyage it sees after gate 3 opened.

| Check | Detail | OK |
| --- | --- | --- |
| both boats keep sailing to sea 2 after gate 3 | 9 voyages logged from 8:54 to 10:18 of play, every one "boat sails to sea 2"; 7 of them left after the gate (the first two were sent at 8:54 just before it and were at sea when it opened; the driver now logs only voyages that left after the gate) | PASS |
| the warehouse gets bananas, not pearls | the driver sold "banana all" after each return; no pearl line | PASS |
| first minutes unchanged | gates 2:56 / 8:54 in Play, against 2:57 / 8:55 in the stage 2 pass (`reports/stage2_play.md`; the sim gives 3:01 / 8:59), funnel steps 1-10 in order | PASS |

The Studio log of that Play: `[RequireCheck …]` lines, no warning or error from
our code (`tools/studio_log.py`: warnings 0, errors 0, plus 1 external).

Then on that profile (furthest sea 3, both ships boats), after Stop and a new
Play so the client runs the latest code: `python3 tools/play/run_route_check.py`
(opens "Верфь" by its menu button; tools/play/route_check.lua).

| Check | Detail | OK |
| --- | --- | --- |
| boat 1 routes to sea 2 | route sea 2 | PASS |
| cargo hint counts the sea-2 voyage | card «130 → 133 за рейс · до вехи ×2: 19 ур.»; sea 2 now 130, sea 3 would be 69 | PASS |
| speed hint counts the sea-2 voyage | card «рейс 21.4 → 20.5 с»; sea 2 now 21.4 s, sea 3 would be 57.1 s | PASS |
| warehouse keeps the bananas line (boats' route) and the pearls line (furthest sea) | бананы: 0 / 200; жемчуг: 0 / 504 | PASS |
| with the bananas sold the line stays, at 0 | бананы: 0 / 200; жемчуг: 0 / 504 | PASS |

The first try of this check ran in the Play the first-minutes pass had left
open, with the client from before the warehouse change: the bananas line went
away at 0 there. After Stop and Play it stays. Studio log: no warning or error
from our code.

## Part 1, commit 3: the rebuild into the sea's class

Through MCP (2026-11-08): `python3 tools/play/run_rebuild_check.py`
(tools/play/rebuild_check.lua) on the Studio profile past gate 3 with two
boats (after the commit 1b pass), Play restarted for the latest code and
"Верфь" opened by its menu button. The check plays through the same
RemoteEvents the buttons send.

| Check | Detail | OK |
| --- | --- | --- |
| boat 1 at sea, boat 2 docked, coins there: the goal is «Перестрой корабль в шлюп» | Перестрой корабль в шлюп | PASS |
| the Верфь row offers boat 2 (the first ship at its dock) for 2K with coins a minute was -> will be | «Перестроить корабль 2 в шлюп · доход 1.3K → 2.62K монет/мин», button «2K» | PASS |
| boat 2 became the sloop, boat 1 (at sea) is still a boat | ship_1 boat, ship_2 sloop | PASS |
| the rebuilt ship keeps its items in their slots | same ids and variants | PASS |
| the window has the sloop's level cards (first) and still the boat's | sloop «Груз · ур. 0 · 210 → 215 за рейс»; boat «Груз · ур. 6 · 130 → 133 за рейс» | PASS |
| a sloop cargo level bought through boat 2 | level 0 -> 1, price 1 000 | PASS |
| the sloop sails to sea 3 with floor(168 x k x its multipliers) | sea 3, cargo 215 (expected 215, k 1) | PASS |
| boat 1 at sea: the row says «в рейсе» and is off | «Перестроить корабль 1 в шлюп · доход 1.82K → 3.77K монет/мин · в рейсе» | PASS |
| a second Shipyard_Buy now: the server answers ship_at_sea, nothing changes | refused ship_at_sea, ship_1 boat | PASS |
| after a rejoin (Stop, Play) the class and the dock model come back | server: ship_2 Class sloop, hull 11 long, 1 mast, 2 cannons; ship_1 Class boat, hull 9, 1 mast, 0 cannons | PASS |

Two rows of that run failed on the check itself, not the game: it started
with 6 518 coins, so there was no saving phase to see (the goal bar showed
«Копи на шлюп · ждёт возврата [6.51K / 2K]» while both boats were away), and
a banana sale between its snapshot and its count made the price look like
1 886. The script now pauses sales while a purchase is checked and, on a
profile with one sloop, spends below 2 000 first (pending, see below).

Waiting for Play (Studio is stuck on «Start play hasn't finished yet» after
a long Play; the Studio log shows its local Play server refusing connections,
so it needs a restart):
- the second scenario of `rebuild_check.lua` (coins spent below 2 000: the
  goal «Копи на шлюп» with its progress, then «Перестрой корабль», exactly
  −2 000 with sales paused, both ships sloops and the row gone);
- two presses of the rebuild button in a row (`user_mouse_input` on
  `Rebuild.Buy`): the second one sends nothing until the answer;
- `tools/play/goal_lines.lua`: the longest rebuild goals on the goal bar at
  1437x561, 1272x383 and the phone;
- `tools/play/class_clearance.lua`: every class's placeholder at both docks
  against the plots.

## Part 2, commit 3a: eggs of past seas at the furthest sea's price

Waiting for Play: `python3 tools/play/run_egg_window.py`
(tools/play/egg_window.lua) on the Studio profile (sea 3 open): the sea-1
egg row shows 2.77K (NumberFormat.short truncates 2 778) and «Для коллекции»,
every text of the row is at least 14 px, and pressing the row's «Открыть»
takes exactly 2 778.
