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
| boat 1 at sea, boat 2 docked, coins there: the goal (then «Перестрой корабль в шлюп», the text before the fix below) | Перестрой корабль в шлюп | PASS |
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

After the owner restarted Studio (2026-11-08), through MCP:

`python3 tools/play/run_rebuild_check.py` again, on the profile with one
sloop and one boat (the second scenario: coins spent below 2 000 on sea-1
eggs with the ships held, then earned; sales paused while the purchase is
checked):

| Check | Detail | OK |
| --- | --- | --- |
| the Верфь row offers boat 1 | «Перестроить корабль 1 в шлюп · доход 1.82K → 4.75K монет/мин» | PASS |
| coins down by exactly the sloop's price (sales paused) | 3 248 -> 1 248 | PASS |
| both ships are sloops now | ship_1 sloop, ship_2 sloop | PASS |
| no rebuild row any more | row gone | PASS |
| after a rejoin, the dock models | ship_1 and ship_2: Class sloop, hull 11, 1 mast, 2 cannons | PASS |

The goal bar showed «Слей 3 одинаковых в золотой» throughout: hundreds of
sea-1 eggs opened by the earlier runs left a merge ready, and a ready merge
comes before the rebuild goals (plan, decision 4). The rebuild goals are
seen on a fresh profile in the first-minutes pass below.

`python3 tools/play/run_class_clearance.py`: every class's placeholder at
both docks against 297 parts on the plots.

| Class | Hull (dock 1) | Overlaps | OK |
| --- | --- | --- | --- |
| boat | x -310.5..-306.5, z 21.5..30.5 | none | PASS |
| sloop | z 20.5..31.5 | none | PASS |
| brig | z 19.5..32.5 | none | PASS |
| frigate | z 18.5..33.5 | none | PASS |
| galleon | z 17.5..34.5 | none | PASS |
| ship_of_the_line | z 16.5..35.5 | none | PASS |
| flagship | z 15.5..36.5 | none | PASS |

`python3 tools/play/run_goal_lines.py`: the longest rebuild goals on the
goal bar's own labels, sized as the bar lays them out, with the text of
`fix(shipyard): "во флагман" and a short rebuild goal` (a new Play):

| Window | Text | Label width, px | Line height, px | OK |
| --- | --- | --- | --- | --- |
| 1437x561 | Копи на флагман · ждёт возврата | 694 | 24 | PASS |
| 1437x561 | Копи на флагман | 694 | 24 | PASS |
| 1437x561 | Перестрой во флагман (with the action button) | 566 | 24 | PASS |
| 1437x561 | 1.2M / 20M | 694 | 18 | PASS |
| 1272x383 | Копи на флагман · ждёт возврата | 612 | 24 | PASS |
| 1272x383 | Копи на флагман | 612 | 24 | PASS |
| 1272x383 | Перестрой во флагман (with the action button) | 484 | 24 | PASS |
| 1272x383 | 1.2M / 20M | 612 | 18 | PASS |
| phone 667x375 | Копи на флагман · ждёт возврата | 282 | 22 | info |
| phone 667x375 | Перестрой во флагман (with the action button) | 154 | 18 | info |
| phone 667x375 | 1.2M / 20M | 282 | 18 | info |

Before the fix: «Перестрой корабль в флагман» measured 24 px in both Studio
windows but 13 px on the phone width next to its button, and «в флагман» is
wrong Russian («во»). That is why the goal got shorter.

The first-minutes pass on a fresh profile (`run_ftue.py --restart`, driver
following FtuePolicy.sea3Purchases = { "rebuild" }), the goal bar after
gate 3 (play 8:55):

| Play | Goal bar | Then |
| --- | --- | --- |
| 8:55 | «Копи на шлюп» [34 / 2K] | boats sail to sea 2 |
| 9:37 | «Копи на шлюп · ждёт возврата» [2.17K / 2K] | coins there, both boats away |
| 9:39 | «Перестрой в шлюп» | boat 2 docked: rebuilt before it sails |
| 9:39 | «Копи на шлюп» [171 / 2K] | the sloop (ship_2) sails to sea 3, boat 1 to sea 2 |

That is the run after the text fix (gates 2:57 / 8:55); the run before it
showed the same steps with the old «Перестрой корабль в шлюп» at 9:40. The
sim puts the sloop at 9:43. Studio log: no warning or error from our code.

`python3 tools/play/run_rebuild_button.py` on that profile (one boat left):
the check keeps the boat at its dock with the coins there, closes the find
card left open by the last chest (modal), opens "Верфь", scrolls the rebuild
row into view (the list is 86 px tall in a 666x316 Studio window) and
presses its button twice in a row.

| Check | Detail | OK |
| --- | --- | --- |
| two presses of the rebuild button in a row: one rebuild, the second press sends nothing | 1 class purchase, no refusal | PASS |

The first tries pressed nothing: the row was below the list's visible part,
then the menu button toggled the window shut, then the find card was on top.
The runner now handles all three.

## Part 1, commit 2: warehouse lines at the new capacity

`python3 tools/play/run_warehouse_lines.py` (k now in Ships.capacity), screen
666x316:

| Sea | Line | Line height, px | OK |
| --- | --- | --- | --- |
| 1 | рыба: 200 / 200 | 24 | PASS |
| 2 | бананы: 200 / 200 | 24 | PASS |
| 3 | жемчуг: 635 / 635 | 24 | PASS |
| 4 | перец: 1764 / 1764 | 24 | PASS |
| 5 | железо: 5019 / 5019 | 24 | PASS |
| 6 | изумруды: 16556 / 16556 | 20 | PASS |
| 7 | меха: 30996 / 30996 | 23 | PASS |
| 8-10 | 22 226 / 21 319 / 21 319 | 16-18 | info |

## Part 2, commit 3a: eggs of past seas at the furthest sea's price

`python3 tools/play/run_egg_window.py` on the Studio profile (sea 3 open):

| Check | Detail | OK |
| --- | --- | --- |
| the sea-1 egg row: the furthest sea's price and «Для коллекции» | sea 3 open; button «2.77K», line «Для коллекции» | PASS |
| every text of the row is at least 14 px | title 32, line 22, pity 32, «Открыть» 28, «Шансы» 28 px | PASS |
| pressing «Открыть» takes exactly the price | 39 601 -> 36 823 (price 2 778) | PASS |

## Part 2, commit 3: items and eggs of seas 2-7

The "Яйца" window on that profile (rows in order): «Простое яйцо рифа ·
Доски, мачты, паруса, пушки и экипаж · 2.77K», «Простое яйцо островов · Для
коллекции · 2.77K», «Простое яйцо · Для коллекции · 2.77K» -- PASS.

`python3 tools/play/run_card_lines.py`, with the measure of the commit 3
review: a clone of each label at 14 px, wrapping, must fit its box
(TextFits), so a wrap by width is caught too:

| Check | Detail | OK |
| --- | --- | --- |
| card lines as the item's numbers | 1 077 cards: every item x normal, gold, rainbow | PASS |
| find card: every item's text at every tier fits at 14 px | 1 077 texts | PASS |
| "Инвентарь": every text fits at 14 px | 16 labels (a fresh profile; the earlier run with 115 labels used the per-line measure and passed too) | PASS |

Sample cards: gold pine «+75% груза»; plank_s2_common «+0,97% груза»;
sail_s7_mythic rainbow «+1019% к скорости паруса / +102400 к силе флота»
(temporary budget numbers, question 4).

## Part 3, commit 2: a sea's event on its first entry

`python3 tools/play/run_ftue.py --restart --minutes 16` (Studio profile
reset; the pass now goes on until both first-entry events of seas 2 and 3
came). Server timeline: gate 2 at 2:56, dock 4:01, crab 5:17, merge 5:32,
gate 3 at 8:55; the sloop at 9:41. Chest cards in the order the server sent
them (driver log):

| Play | Claim | Cards | OK |
| --- | --- | --- | --- |
| 7:37 | a boat back after 7:30 | silver_chest (the scripted chest) | -- |
| 10:19 | the first claim after 10:00 | monkey_find (sea 2's item: cannon_s2_rare) | PASS |
| 10:41 | the next claim (the forced silver chest voyage) | silver_chest, then giant_oyster | PASS |

No first-entry card before 10:00 although gates 2 and 3 were bought at 2:56
and 8:55; one per claim; the event card last in its claim. Capture at
10:24: «Подарок обезьяны!» / «Гравированная чугунная пушка» on the chest
card, readable.

`python3 tools/play/run_first_entry_check.py` (Stop and Play on that
profile, then three claims; the cards of seas 2-5 by substitution on
clones of the chest card's labels):

| Check | Detail | OK |
| --- | --- | --- |
| sea 2: «Подарок обезьяны!» / «Легендарный канонир островов» | title 42 px, line 72 px | PASS |
| sea 3: «Жемчужина устрицы!» / «+5K монет» | title 38 px, line 66 px | PASS |
| sea 4: «Караван!» / «Продажа ×3 на 2 мин» | title 43 px, line 90 px | PASS |
| sea 5: «Сундук из пещеры!» / «+500K монет» | title 43 px, line 52 px | PASS |
| after Stop/Play the keys stay claimed | first_entry_s2 claimed, first_entry_s3 claimed | PASS |
| no first-entry card in 3 claims after Stop/Play | chest cards: none | PASS |

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external, the
Rojo plugin's sound). RequireCheck: all 55 server and 62 client modules
load.

## Part 4, commit 1: sell an item

`python3 tools/play/run_sell_check.py` (a fresh Play on the Studio profile
past 10:00; the check picks a common and an epic of the open seas that
"Надеть" has no slot for and puts one copy of each into the hold with the
Studio-only `Dev_GrantItem`, then presses the rows' "Продать" through
`user_mouse_input`):

| Check | Detail | OK |
| --- | --- | --- |
| the common's button | «Продать +55», fits at 14 px: true (a clone at TextSize 14, wrapping, TextFits), button 108x48 | PASS |
| one press sells one plank_s2_common | copies 1 -> 0; coins +55.55 (sellValue 55.55); refusals: none | PASS |
| the first press on plank_s2_epic arms «Точно?» and sells nothing | «Точно? +1.11K», fits at 14 px: true, copies 1 -> 1 | PASS |
| the second press within 3 s sells one plank_s2_epic | copies 1 -> 0; coins +1111.00 (sellValue 1111.00); sales 2; refusals: none | PASS |

Rerun after the review (the sale's own refusal text, no «Продать» while a
merge is ready, the 14 px measure of the card_lines check for both
labels): all PASS. The button is 108x48 by offset and the window has no
UIScale, so it stays at least 44x44 at 667x375 too. `python3 tools/studio_log.py`: warnings 0,
errors 0 (plus 1 external).

## Part 4, commit 2: auto-sell commons and uncommons

`python3 tools/play/run_autosell_check.py` (a fresh Play on the Studio
profile past 10:00; the commons checkbox pressed through
`user_mouse_input`; the check gives itself coins and three copies of every
common of `egg_s3_basic` with the Studio-only `Dev_GrantCoins` /
`Dev_GrantItem`, opens 12 eggs through `Egg_Open` one at a time and, for
each find, predicts the sale with `Items.autoSellDue` on the synced
profile before the opening; the runner presses "Отлично" on the cards):

| Check | Detail | OK |
| --- | --- | --- |
| the commons checkbox (off) | «Продавать лишние обычные: выкл», fits at 14 px: true, button 567x44 | PASS |
| a press turns it on, the server saves it | «Продавать лишние обычные: вкл», settings.autoSell.common = true | PASS |
| closing the window leaves it on | settings.autoSell.common after closing | PASS |
| the server's auto-sell matches Items.autoSellDue on every find (12 eggs of egg_s3_basic) | 12 of 12 match | PASS |
| at least one find auto-sold | 2 sold | PASS |
| the card's «Продано +N» fits at 14 px | «Продано +278», fits: true | PASS |
| after Stop/Play the checkbox is still on | settings.autoSell.common = true | PASS |

Finds: plank_s3_common sold +278 (twice); the commons with a slot
(crew_navigator_s3_common, mast_s3_common, cannon_s3_common) kept; new
finds and the gold cannon_s3_common kept. The first run closed the window
by pressing "Инвентарь", which the window covers: the press landed on the
checkbox and turned it off (the runner now uses the window's "Закрыть").

After the review: both checkboxes measured (a TextSize-14 wrapping clone,
TextFits) — «Продавать лишние обычные: вкл» and «Продавать лишние
необычные: выкл» fit, 567x44 each. The height is 44 px by offset and the
window has no UIScale, so they stay at least 44 px at 667x375 too.
`python3 tools/studio_log.py` after the runs (the opening run and the final
Stop/Play): warnings 0, errors 0 (plus 1 external, the Rojo plugin's
sound); RequireCheck 55 server / 62 client modules.

## Part 4, commit 3: unequip, and replace only at the dock

`python3 tools/play/run_unequip_check.py` (a fresh Play on the Studio
profile past 10:00; the check claims returned ships, sells their cargo and
keeps them at their docks until ship 1 is at its dock with an item and
ship 2 is sent to sea; the runner presses the buttons through
`user_mouse_input`):

| Check | Detail | OK |
| --- | --- | --- |
| ship_2 at sea: no «Снять» on its rows | 1 rows, 0 with «Снять» | PASS |
| ship_1 at the dock: «Снять» on cannon_1 | «Снять», fits at 14 px: true, button 108x48 | PASS |
| «Снять» puts cannon_s2_rare back into the hold | slot cannon_s2_rare -> empty; hold 0 -> 1 | PASS |
| «Надеть» puts it back on ship_1 | slot empty -> cannon_s2_rare; hold 1 -> 0 | PASS |

«Снять» is 108x48 by offset and the window has no UIScale, so it stays at
least 44x44 at 667x375 too.
Rerun after the review (the board-limit fallback of «Надеть», «Продать»
hidden while bestSlot finds a slot on any ship, one `ship_at_sea` text):
all four checks PASS, no refusals.
The refusals seen in that run were `warehouse_full` from the claims while
the warehouse was full (the first run waited on them: a ship whose cargo
waits on board is still on its voyage; the check now sells the cargo).
`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external).

## Part 3, commit 1: seas 8-10 closed until their updates

2026-11-08, Studio through MCP. `python3 tools/play/run_gate_clearance.py`
(restarts Play so the port is built with the current code; on the Server,
every class's ship -- its asset or the placeholder -- at every dock's
SeaExit facing out and turned round, and its lane from the dock, against
the closed gate):

```
Gate: x -26.0..26.0, y -12.0..44.0, z 316.4..323.0; sea 8
Ships checked: 224 (classes x docks x 2 poses); the furthest hull at SeaExit reaches z 273.5, 42.9 studs short of the gate
Sign: Вулканический архипелаг / в обновлении
Overlaps: none
PASS
```

`python3 tools/play/run_goal_lines.py` -- the level goal after sea 7 with
the longest class name, with and without its button:

| Window | Text | Label width, px | Line height, px | OK |
| --- | --- | --- | --- | --- |
| 1437x561 | Улучши скорость · флагман | 566 | 24 | PASS |
| 1437x561 | Улучши скорость · флагман | 694 | 24 | PASS |
| 1272x383 | Улучши скорость · флагман | 484 | 24 | PASS |
| 1272x383 | Улучши скорость · флагман | 612 | 24 | PASS |
| phone 667x375 | Улучши скорость · флагман | 154 | 14 | PASS |
| phone 667x375 | Улучши скорость · флагман | 282 | 24 | PASS |

The phone rows are a width substitution (the bar's 0.46 of 667 px), not
the device emulator; after the review they count as checks too (every
row PASS, failures 0). On the phone with the button the line is 14 px,
the floor. Both checks were rerun after the review (the crossbars made
deeper than the bars): same numbers. The gate's look
in 3D and the ships waiting in front of it at SeaExit go to the owner's
batch. `python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external).

## Commit B: the first-entry events of seas 6-7

2026-11-08, Studio through MCP. `python3 tools/play/run_event_cards.py`
(on the Client, by substitution on clones of the chest card's labels and
of the boost bar; gates 4-7 can't be reached in Play without a long run):

| Check | Detail | OK |
| --- | --- | --- |
| sea 2: «Подарок обезьяны!» / «Легендарный канонир островов» | title 42 px, line 72 px | PASS |
| sea 3: «Жемчужина устрицы!» / «+5K монет» | title 38 px, line 66 px | PASS |
| sea 4: «Караван!» / «Продажа ×3 на 2 мин» | title 43 px, line 90 px | PASS |
| sea 5: «Сундук из пещеры!» / «+500K монет» | title 43 px, line 52 px | PASS |
| sea 6: «Золотой галеон!» / «+10.4M монет» | title 43 px, line 51 px | PASS |
| sea 7: «Северное сияние!» / «Мутации ×2 · рейсов: 3» | title 43 px, line 90 px | PASS |
| boost bar: the aurora alone | «Сияние ×2 · рейсов: 3», 26 px a line | PASS |
| boost bar: the aurora and a coins boost | «Монеты ×2 · 29:59 / Сияние ×2 · рейсов: 3», 24 px a line | PASS |
| boost bar: luck, coins and the aurora (the most at once) | «Удача ×2 · 14:59 / Монеты ×2 · 29:59 / Сияние ×2 · рейсов: 3», 16 px a line | PASS |

Rerun after the review: the Play window was 666x374 (the phone's size;
the card's 360x180 scales by `chestScale`, the bar's 210x48 doesn't
depend on the window). The caravan's 2 minutes at gate 4 never meet the
aurora of gate 7, so three boost lines are the most at once: 16 px.
`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external). No
3D look for the events.

## Commit C1: fleet power x5 a sea, a ladder within x10

2026-11-08, Studio through MCP. `python3 tools/play/run_card_lines.py`
(every item's card at every tier against its numbers, and the find card
and the inventory at 14 px):

| Check | Detail | OK |
| --- | --- | --- |
| card lines as the item's numbers (1077 cards) | all | PASS |
| info: sample cards | plank_pine gold «+75% груза»; cannon_bronze_carved «+10 к силе флота»; plank_s2_common «+0,97% груза»; sail_s7_mythic rainbow «+1019% к скорости паруса / +6.25M к силе флота» | -- |
| find card: every item's text at every tier fits at 14 px (1077 texts) | all | PASS |
| Инвентарь: every text fits at 14 px (56 labels) | all | PASS |

The first run showed «+6250000 к силе флота»: fleet power now reaches
millions, so every power text is short (`NumberFormat.short`) and the
rerun above shows «+6.25M». `python3 tools/studio_log.py`: warnings 0,
errors 0 (plus 1 external).

## Commit C2: the egg budget against the best first level

2026-11-09, Studio through MCP. `python3 tools/play/run_card_lines.py`
with the new percents (valueBase common 0.0081):

| Check | Detail | OK |
| --- | --- | --- |
| card lines as the item's numbers (1077 cards) | all | PASS |
| info: sample cards | plank_pine gold «+75% груза»; cannon_bronze_carved «+10 к силе флота»; plank_s2_common «+2,4% груза»; sail_s7_mythic rainbow «+2548% к скорости паруса / +6.25M к силе флота» | -- |
| find card: every item's text at every tier fits at 14 px (1077 texts) | all | PASS |
| Инвентарь: every text fits at 14 px (2 labels) | all | PASS |

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external).

## Commit E: the bosses of seas 2-7

2026-11-09, Studio through MCP.

`python3 tools/play/run_boss_check.py` on the Studio profile (sea 3 open,
migrated from v6 at 32 705 s of play):

| Check | Detail | OK |
| --- | --- | --- |
| the sea-2 boss opens | monkey_king available at 33 057 s of play (T(2) = 6 min after the migration) | PASS |
| the boss's bar and name | «Король обезьян», «Сила флота 715 / 80» | PASS |
| the fleet is strong enough | power 715 >= 80 | PASS |
| «В бой» (user_mouse_input) wins: the first chest, once | monkey_king_chest, coins 16 665 and cannon_s2_rare; boss defeated, chest key claimed | PASS |
| a second fight the same day rests (no strike) | refused: boss_rested | PASS |

The bar's text height can't be read off camera (TextBounds 1 px for a
billboard out of view); the script now reads the layout height (32 px
name, 26 px bar), and how it reads in the 3D world is in the owner's
batch. A beaten boss rests until the next UTC day, so the run can't be
repeated the same day.

`python3 tools/play/run_boss_texts.py` (window 666x374): the goal «Победи:
<босс>» beside «В бой» at three widths, every boss's chest title, the
toasts at this window's and the phone's toast zone. TextScaled wraps a
long line, so the check finds the font size as TextScaled does (the
first run read TextBounds.Y and passed «Победи: Флагман торговой
компании» at 24 px -- two lines of 12):

| Check | Font size, px | OK |
| --- | --- | --- |
| goal bar, phone 667 with «В бой» (154 px): «Победи: Флагман торговой компании» (first run) | 12, 2 lines | FAIL |
| goal bar, phone 667: «Победи: Торговый флагман» (short form `Strings.bosses.goalNames`) | 14 | PASS |
| goal bar, phone 667: Береговая крепость / Адмирал галеонов / Ледяной левиафан / Мурена-великан / Король обезьян | 14 / 15 / 14 / 16 / 16 | PASS |
| goal bar, 1437 and 1272 wide: every boss | 24 | PASS |
| chest titles: «Малый сундук босса» and the six bosses' chests | 27 .. 40, 1 line | PASS |
| chest line «+52M монет» (the largest, sea 7) | 57 | PASS |
| toasts (appeared, won, won again, shortfall «163K», rested), this window 316 px and phone 345 px | 24 or 26, at most 2 lines | PASS |

`python3 tools/play/run_goal_lines.py` again with the same font-size
measure: every goal line of commits 3 and A is one line, at 14 px or
more (the phone's «Улучши скорость · флагман» 14) -- the earlier results
hold. `python3 tools/studio_log.py`: warnings 0, errors 0 (plus 2
external).

## Commit F: warehouse capacity grows with the sea

2026-11-09, Studio through MCP (window 666x374).

The live warehouse panel on the Studio profile (sea 3 open): «бананы: 0 /
1600 | жемчуг: 0 / 1600» -- every resource at the capacity of the furthest
sea (`config.warehouse.capacityBySea[3]` = 1600).

`python3 tools/play/run_warehouse_lines.py`, now measuring the font size as
TextScaled finds it (a wrapped line would read tall in TextBounds.Y), each
sea's line full at its own sea's capacity, line 190x24 px:

| Sea | Line | Font size, px | Lines | OK |
| --- | --- | --- | --- | --- |
| 1 | рыба: 200 / 200 | 24 | 1 | PASS |
| 2 | бананы: 540 / 540 | 24 | 1 | PASS |
| 3 | жемчуг: 1600 / 1600 | 24 | 1 | PASS |
| 4 | перец: 5000 / 5000 | 24 | 1 | PASS |
| 5 | железо: 15000 / 15000 | 21 | 1 | PASS |
| 6 | изумруды: 56000 / 56000 | 19 | 1 | PASS |
| 7 | меха: 94000 / 94000 | 23 | 1 | PASS |
| 8 | обсидиан: 94000 / 94000 | 18 | 1 | info |
| 9 | эктоплазма: 94000 / 94000 | 17 | 1 | info |
| 10 | чёрный жемчуг: 94000 / 94000 | 15 | 1 | info |

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external).

## Part 5, commits 5.1-5.2: engines, boarders; the egg row line

2026-11-10, Studio through MCP (window 666x374), Studio's code synced by
Rojo (checked in Play: `Strings.eggs.shopLineSea` is the edited text).

`python3 tools/play/run_card_lines.py`: card lines as the item's numbers
(1257 cards, engines of seas 7-10 and boarders of seas 5-10 included) --
PASS; the find card's text at every tier fits at 14 px (1257 texts) --
PASS; «Инвентарь» labels -- PASS.

`python3 tools/play/run_part5_texts.py` (TextScaled's size as it finds
it; the egg row is the live furthest-sea row `BasicEgg` of the Studio
profile, sea 3 open, its Line label 239x22 px at this width):

| Check | Box, px | Font size, px | Lines | OK |
| --- | --- | --- | --- | --- |
| live egg row of sea 3: its line is the sea's text | «Детали корабля и экипаж» | -- | -- | PASS |
| live egg row «Детали корабля и экипаж» | 239x22 | 20 | 1 | PASS |
| egg row «Мачты, паруса, пушки и экипаж» | 239x22 | 16 | 1 | PASS |
| before the fix «Доски, мачты, паруса, двигатели, пушки и экипаж» | 239x22, 14 px, 2 lines | -- | -- | info |
| before the fix «Доски, мачты, паруса, пушки и экипаж» | 239x22, 14 px, 2 lines | -- | -- | info |
| candidate «Детали корабля и экипаж» | 169 of 239 px at 14 px, one line | -- | -- | info |
| candidate «Детали, экипаж и питомцы» | 176 of 239 px at 14 px, one line | -- | -- | info |
| candidate «Детали, экипаж, капитаны, питомцы» | 236 of 239 px at 14 px, one line | -- | -- | info |
| candidate «Детали, экипаж, капитаны и питомцы» | 245 of 239 px at 14 px, too wide | -- | -- | info |
| boss bar «Сила в бою 999.9K / 1.04M» | 220x25 | 21 | 1 | PASS |
| boss bar «Сила в бою 1.04M / 1.04M» | 220x25 | 22 | 1 | PASS |
| boss name «Флагман торговой компании» | 220x32 | 20 | 1 | PASS |

The whole list wrapped into two 14 px lines in a 22 px box at the phone's
width -- the seas 2-6 line too, which the earlier checks (sea 1's row
only, `egg_window.lua`) never measured; the first run of this check, on
the old strings, gave the two FAIL rows that are now the "before the
fix" info. One short line for every sea from 2 replaces both
(`fix(eggs): a short egg row line`). The «egg row» line is sea 1's text
substituted into the live row's box. The live row is sea 3's; seas 2-7
share its text, and the Line label's width doesn't depend on the sea
(`EggPanel.eggCard`: only the buttons set it). The Studio window is the phone's
size now (666x374); a wider window only makes the row wider, so the text
can only grow.

`python3 tools/play/run_warehouse_lines.py` with the capacities of commit
5.2 (20 000 / 45 000 / 94 000 in seas 5-7): seas 1-7 PASS at 18-24 px.

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external, the
Rojo plugin's sound).

## Part 5, commit 5.6a: a returned ship stands at its dock

2026-11-10, Studio through MCP (window 666x374), Studio profile (sea 3,
past 10:00, two boats). `python3 tools/play/run_dock_ready_check.py`: Play
restarts, «Корабли вернулись» is closed with «Забрать всё», «Инвентарь»
stays open the whole time; ship 1 is sent, comes back, and its cargo is
not claimed.

| Check | Detail | OK |
| --- | --- | --- |
| ship_1 at sea: no «Снять» on cannon_1 | state AtSea, «Снять»: false, window open: true | PASS |
| ship_1 back with its cargo: «Снять» on cannon_1 without a sync | state Ready, «Снять»: true, window open all along: true | PASS |
| «Снять» on ship_1 back with its cargo | slot cannon_s2_rare -> empty; hold 1 -> 2; state Ready; refusals: none | PASS |
| «Надеть» puts it back on ship_1 | slot empty -> cannon_s2_rare; hold 2 -> 1; state Ready; refusals: none | PASS |
| a replacement on ship_1 back with its cargo | slot cannon_s2_rare -> cannon_s2_epic; cannon_s2_rare in the hold 1 -> 2; state Ready; refusals: none | PASS |
| the rebuild card isn't blocked by «в рейсе» while a ship is back | Перестроить корабль 1 в шлюп / доход 1.83K → 3.99K монет/мин / 2K | PASS |

The «Снять» button appeared with no sync: the window redraws on the dock
change alone (`State.onDockChanged`, every 0.5 s). «Надеть» puts the
item back into an empty slot (allowed at sea too); the replacement of
the occupied slot is a stronger copy (Studio-only `Dev_GrantItem`) sent
by `Ship_Equip` as the client's «Надеть» sends it. The Play scripts that
call the changed functions -- `rebuild_button.lua`, `ftue_driver.lua`,
`run_boss_check.py` -- pass `now` now; they were not rerun in this
commit (they reset or replay the Studio profile).

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external).

## Part 5, commit 5.6: an engine sends its ship again

2026-11-10, Studio through MCP (window 666x374).
`python3 tools/play/run_autosend_check.py` brings the Studio profile to
sea 7 with the Studio-only Dev remotes (coins, gates 4-7, ship 1 rebuilt
into a ship of the line), puts three rainbow mythic sails of sea 7 on it
(a voyage of 68 s instead of an hour) and an engine. When ship 1 is back
from an earlier run, the engine comes off at the dock, the HUD's «Забрать
груз» claims it (it stays) and the engine goes on again: a ship with an
engine with no voyage. Then the HUD's «Отправить» sends it, and once it
is back the HUD's «Забрать груз» claims it. The profile stays at sea 7
for the checks of pets, the tavern and the forge. The billboard's box is
its layout's (150 x 46, the label 0.55 of it): a billboard off the
screen has no AbsoluteSize.

| Check | Detail | OK |
| --- | --- | --- |
| the profile at sea 7, ship 1 a ship of the line with an engine | ship_of_the_line, sea 7, engine 1, AtSea | PASS |
| a ship with an engine with no voyage: «Отправить» on the HUD | state Idle, engine 1, visible true, 132x52 | PASS |
| «Отправить» sends it; at sea: «Авто · в море N с» over the ship | state AtSea; «Авто · в море 66 с», 22 px, 1 line(s), 150x25 | PASS |
| back: «Груз! · авто» over the ship | «Груз! · авто», 25 px, 1 line(s), 150x25 | PASS |
| «Забрать груз» on the HUD: the ship with an engine is at sea again, by itself | button visible true (132x52); state AtSea, departed 1794310986 (claimed at about 1794310986), voyage 67.7 s | PASS |
| the cargo comes before the departure | events of ship 1: cargo,voyage_sent; refusals: none | PASS |

Earlier runs of the check sent and claimed by remotes, and the first one
measured the labels as 0x0 (the billboard was off the screen); the
check now presses the HUD's buttons and takes the box from the layout.

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external).
For the owner (3D): the ship with an engine starts leaving its dock at
the moment of the claim, while the crates are still rolling.

## Part 5, commit 5.6b: a common engine at the shipyard

2026-11-10, Studio through MCP (window 666x374), the Studio profile at
sea 7 (after `run_autosend_check.py`: ship 1 a ship of the line, ship 2
a boat -- one engine slot in the fleet). `python3
tools/play/run_shipyard_engine_check.py` waits until ship 1 is back,
takes its engine off at the dock, opens «Верфь» and presses the engine
row's «Купить».

| Check | Detail | OK |
| --- | --- | --- |
| the engine's row in «Верфь»: an empty engine slot, «куплено N из M» | ship 1 Ready, engine slot empty; TextLabel «Паровой котёл» 30 px; TextLabel «сам уходит в рейс · куплено 0 из 1» 22 px; Buy «1.73M» 28 px | PASS |
| its texts at 14 px or more, the button 44 x 44 or more | smallest 22 px, button 130x52 | PASS |
| «Купить»: the engine in ship 1's engine slot, counted, paid once | slot empty -> engine_s7_common; bought 0 -> 1 of 1; paid 1735938; refusals: none | PASS |
| the row after: «куплено N+1 из M», off at the limit | «сам уходит в рейс · куплено 1 из 1» 22 px; button active false | PASS |

After this check the commit's k of seas 7-9 and the warehouse table
(93 000 in seas 7-10) changed; Studio's Rojo sync had stopped by then
(Play read 94 000 and the ship of the line's k 1.12), so they did not
reach Studio. Neither touches these texts; `run_warehouse_lines.py`
measured «меха: 94000 / 94000» at 23 px, and 93000 has the same digits.

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external).

## Part 5, commit 5.3: pets (the checks Rojo held back)

2026-11-10, Studio through MCP (window 666x374, the 667x375 touch
emulator: safe area 666x316), the Studio profile at sea 7. Rojo synced
the working tree, so Studio ran 5.3 together with the uncommitted 5.4
(captains and the tavern); these checks touch only what 5.3 added.

`python3 tools/play/run_pets_check.py`: frees the open pet slots, brings
the hold to one or two copies of pet_s3_rare (Item_Merge, Studio's Dev
remote), presses «Питомцы» and «Надеть», merges the worn pet's tier and
times an egg's ceremony without and with a mythic crab.

The first run failed the menu column: on the touch phone the four
buttons (4 x 48 + 3 x 10 = 222 px above the jump button, its top at 226)
began at y = -4, past the safe area's top, and with «Питомцы» hidden the
other three slid down 58 px (the column filled from its bottom). Fixed by
`fix(hud): four menu buttons fit a phone`: the gap shrinks to fit
(`Layout.menuGap`, here 4 px), the column fills from the top and is sized
for every button, hidden ones too.

| Check | Detail | OK |
| --- | --- | --- |
| «Питомцы» shown with a pet in the hold | true | PASS |
| no two of 4 menu buttons overlap, none over the jump button | none (Shipyard 14, Eggs 66, Inventory 118, Pets 170; 100x48; jump at 226) | PASS |
| inside the safe area | 666x316 | PASS |
| every menu button 44 x 44 or more | all 100x48 | PASS |
| «Питомцы» hidden moves no other button | none moved | PASS |
| the «Питомцы» window: every text at 14 px | 15 labels | PASS |
| its buttons 44 x 44 or more | all | PASS |
| the hold's pet with «Надеть» | Hold_pet_s3_rare_normal | PASS |
| «Надеть»: the pet worn | pet_1 normal | PASS |
| its model follows the player | 1 model, 3.5 studs | PASS |
| the merge took the worn pet: still worn, gold | pet_1 gold, event to gold | PASS |
| its model rebuilt in gold | body (0.18, 0.69, 0.33) -> (1, 0.80, 0.25) | PASS |
| the toast «… — уже с тобой!» | «Смышлёный попугай · золотая версия — уже с тобой!» | PASS |

| Crab (open speed +100%) | Egg shown -> card shown, s |
| --- | --- |
| without | 1.27 |
| with | 0.65 |

`python3 tools/play/run_card_lines.py` (the check now counts a coin or
luck pet's cap line, and a captain's skill line): 1527 cards (with 5.4's
captains) have their lines, every text on the find card fits at 14 px,
«Инвентарь» 117 labels at 14 px -- PASS. `python3
tools/play/run_part5_texts.py`: the live egg row of sea 7 «Детали,
экипаж и питомцы» 239x22 at 19 px, one line -- PASS.

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external).
The session's earlier runs logged the check script's own error (fixed)
and `Pet_Unequip ... wrong_slot` from the script freeing the closed third
slot (now only the open ones). The warehouse lines wait for 5.4's table.

## Part 5, commit 5.4: captains and the tavern

2026-11-10, Studio through MCP (window 666x374, the 667x375 touch
emulator), the Studio profile at sea 7.

`python3 tools/play/run_tavern_check.py`: reads the tavern building on
the server, walks the character to its counter and triggers the prompt
(InputHoldBegin / InputHoldEnd, as a key does), reads the window, presses
the first unbought offer's «Купить» and reads it again. Coins through the
Studio-only Dev remote when short.

| Check | Detail | OK |
| --- | --- | --- |
| the tavern against 315 parts on the plots (but the floor) | x 17.0..31.0, z -20.5..-8.0 from the plot's origin; no overlaps | PASS |
| behind the docks, off the ships' way to sea | tavern z up to -8.0, dock 1 at z 26.0 | PASS |
| the «Таверна» prompt on the counter | Таверна / Войти on Counter | PASS |
| the prompt opens the window | true | PASS |
| the window's offers | this window's, 3 offers | PASS |
| the timer | «Новые капитаны через 27:27», 1646 s left | PASS |
| three offers: a captain of sea 7, common to epic, its name, price, «Купить» / «Куплено» | Старый морской волк льдов · Эпический 5.72M; Боцман льдов · Обычный 312K (x2) | PASS |
| the offers' buttons at least 44 x 44 | 130 x 52 | PASS |
| every text at 14 px | 12 labels | PASS |
| no other buttons (nothing for Robux) | Buy x3, Close | PASS |
| «Купить»: the offer bought, the captain in the hold, its price once | captain_s7_common at 312469 = the price | PASS |
| the button says «Куплено» | «Куплено» | PASS |
| bought again / a past window | offer_bought, offer_expired (no strikes) | PASS |

The window is 599x162 px on the phone: the timer and one offer at a
time, the rest by scrolling (as «Верфь»). Between two runs the window
turned (a new window and three new offers from the server's tick).

`python3 tools/play/run_card_lines.py`: 1527 cards, captains among them,
have their lines (a bonus line, a skill line on the legendaries), every
text on the find card fits at 14 px -- PASS. The first run found
Blackbeard's skill «Умение: рейсы в прошлые моря в 1,5 раза быстрее —
враги там сдаются без боя» too long for the find card's 266x34 label at
14 px (three lines); measured on that label: «Рейсы в прошлые моря в 1,5
раза быстрее: враги там сдаются без боя» (reading 8's text) and «Прошлые
моря ×1,5 быстрее: враги сдаются без боя» don't fit, «Умение: рейсы в
прошлые моря ×1,5 быстрее» does -- the card says that.

The captain's slot: the tavern's epic captain worn on ship 1 (a ship of
the line; Ship_Equip, as «Надеть» sends it) shows in «Инвентарь» as the
row Ship_ship_1_captain_1 -- «Старый морской волк льдов» 317x28, «+6,6%
груза своего корабля» 317x22, «Снять» 108x48, each fits at 14 px; with it
worn `run_card_lines.py` reads 141 labels of «Инвентарь» at 14 px -- PASS.

The plan asked for the tavern on a sea-4 profile; it ran on the Studio
profile at sea 7 (the same window, offers of the furthest sea's captains):
bringing the profile back to sea 4 would reset it for every other check.
The tavern's closed state before gate 4 is in `tests/tavern.spec.luau`
(the building itself only stands from gate 4).

`python3 tools/play/run_warehouse_lines.py` with 5.4's table (after the
review's fixes and k of seas 4-9 again): «перец: 4600 / 4600» 24 px,
«железо: 13000 / 13000» 21 px, «изумруды: 33000 / 33000» 18 px, «меха:
91000 / 91000» 24 px, one line each -- PASS (seas 8-10 info, 15-19 px).

After the review's fixes (the price by the furthest sea, the window only
forward) `run_tavern_check.py` ran again: 17 checks, all PASS.

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external).
For the owner (3D): the tavern building on the plot's right.

## Part 4, commit G: the item book

2026-11-11, Studio through MCP (window 666x374, the 667x375 touch
emulator, safe area 666x316).

`python3 tools/play/run_catalog_check.py`. The first run ended with
Dev_ResetProfile (the start marks below) and so left the Studio profile
a new player; `run_autosend_check.py` brought it back to sea 7 and
`run_catalog_check.py --no-reset` ran the rest, playing the first
minutes' goals first (the board, the free egg, «Надеть», the crab, the
first merge) by the goal bar's own button, as a rebuilt profile hasn't.

| Check | Detail | OK |
| --- | --- | --- |
| the menu: «Верфь», «Яйца», «Инвентарь», «Каталог» | Shipyard, Eggs, Inventory, Catalog; none hidden | PASS |
| none over another or the jump button; inside the safe area; each 44 x 44 or more | Shipyard 14, Eggs 66, Inventory 118, Catalog 170 (100x48); no `[Hud]` warning in Output | PASS |
| a sea-1 item new to the book (Dev_GrantItem), «Каталог» pressed: the book on tab 1 | «Тихая бухта · 8% (6 из 74)» | PASS |
| its row «NEW» | Row_mast_spruce_sturdy.normal with «NEW» | PASS |
| every text at 14 px; the tabs 44 x 44 or more | 96 labels; tabs 52x48 | PASS |
| Catalog_Seen cleared the row's NEW on the server | catalogNew[mast_spruce_sturdy.normal] = nil | PASS |
| reopened: no «NEW» on the row | Row_mast_spruce_sturdy.normal | PASS |
| after sea 7, coins under the cheapest level (ship 2 rebuilt, merges done) | «Каталог: Ледяное море · 1%», button «Каталог» | PASS |
| its button opens the book on tab 7 | «Ледяное море · 1% (2 из 180)» | PASS |
| coins for a level: the level again | «Улучши скорость · линкор», button «Верфь» | PASS |
| after Dev_ResetProfile: the 4 start marks, no NEW, an empty hold | cannon_bronze, crew_sailor, mast_spruce, sail_burlap (normal); NEW 0; held 0; sea 1 | PASS |

«Каталог» once didn't open the book on the first press: the runner
then printed the windows shown -- the away window («Пока тебя не было»),
come late with the claims of ships back meanwhile; one window at a time,
so the book waited under it. The runner now dismisses the away window
before pressing «Каталог» (and still reports the presses: 1 since). To get
coins under the cheapest level the runner bought the ship of the line's
levels down to it, and fought the open sea bosses first (their goal comes
before the level's).

After the review's fixes (a shipyard purchase marks its row with «NEW»,
through Catalog.mark) the check ran again, all PASS, and with one more:

| Check | Detail | OK |
| --- | --- | --- |
| the longest name of the book's rows at 14 px in a row's own label (55 chars) | «Капитанская доска из железного дерева · радужная версия» in 457x24 | PASS |

`python3 tools/play/run_pets_check.py` through «Инвентарь»'s header:

| Check | Detail | OK |
| --- | --- | --- |
| the menu holds no «Питомцы» | Shipyard, Eggs, Inventory, Catalog | PASS |
| «Питомцы» in «Инвентарь»'s header with a pet found, 44 x 44 or more | 130x48, visible | PASS |
| it covers neither the title nor «Закрыть» | none | PASS |
| the «Питомцы» window from it: texts at 14 px, buttons 44 x 44, «Надеть» | 12 labels; Hold_pet_s3_rare_normal | PASS |
| «Надеть», the model, the merge of the worn pet into gold, the toast | pet_1 gold; «… — уже с тобой!» | PASS |
| the ceremony without / with a mythic crab | 1.25 / 0.64 s | info |

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external).

## Part 4, commit H: section rewards

2026-11-11, Studio through MCP (window 666x374, the 667x375 touch
emulator), the Studio profile at sea 7. `python3
tools/play/run_catalog_rewards_check.py`: the rows come from the
Studio-only Dev_GrantItem; the timeline is what the screen showed
(the chest card's title, the egg window) every 0.05 s, with the events.

| Check | Detail | OK |
| --- | --- | --- |
| sea 1 at 18 of 74: nothing yet | 18 of 74; no catalog key | PASS |
| one more row: 25%, 50 coins, the key | catalog_s1_25; the event «s1 25% 50»; coins +50 | PASS |
| the card «Каталог: Тихая бухта · 25%» | 0.7 s after the event, on screen 3 s | PASS |
| sea 7 one row short, a forced gold chest until its egg's find is a new row (4 voyages): chest card -> ceremony -> the book's card | 4.9 s «Золотой сундук!», 8.0 s the next card, 11.0 s the egg's ceremony, 14.4 s «Каталог: Ледяное море · 25%» -- though the reward's event came first, with the chest's and the egg's in one sync | PASS |
| sea 4 one row short, the first win over its boss (it opened 480 s into the run): fight -> the boss's chest -> the book's card | the fight's event at 0.1 s, 5.5 s «Сундук торгового флагмана!», 8.5 s «Каталог: Острова пряностей · 25%» | PASS |
| seas 1-2 at 100%: every threshold paid, the cosmetics | flags:1, figureheads:2, titles:1, titles:2 | PASS |
| on both ships the flag of sea 1, the figurehead of sea 2; the title | Flag recoloured (sea 1's blue), Figurehead shown (sea 2); «Знаток Банановых островов» 18 px over the head | PASS |
| Play again: nothing paid twice; the flag and figurehead still on the rebuilt models | no catalog_reward this session | PASS |
| the goal bar after sea 7 (coins under the cheapest level): «Каталог: Ледяное море N%», the bar to the next threshold | «Каталог: Ледяное море · 25%», «45 / 90» (25% paid, 50% at 90 rows) | PASS |

The path «a threshold passed before commit H, paid at the load» can't
be played: Rojo gives Studio commit H's code at once, there is no profile
from before it. `tests/catalog_rewards.spec.luau` («not lost») and the
property test's «left before the sync» cover it.

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external).
For the owner (3D): the flag of a sea on the ships, the figurehead on the
bow, the title over the head.

After the review of commit H: the code's figurehead stood inside the
placeholder's bow wedge and was made on a live model at the 100% (clients
move ship models themselves, so it lagged behind a ship at sea). It is
now built hidden with the model, on the bow's flat top at its tip, and
`setCosmetics` only shows and colours it. `python3
tools/play/run_figurehead_check.py`:

| Check | Detail | OK |
| --- | --- | --- |
| each ship's Figurehead, built with its model, touches neither Bow nor Hull | touching 0 on ship 1 and ship 2 | PASS |
| at the bow's tip, on its top | z 11.95 from the Hull's centre (the tip at 12.50), y 1.52, the Hull's own turn | PASS |
| sea 4's section filled to 100% in the session (108 rows): the figurehead of sea 4 shows on the live models, the offset still the build's | figureheads 2 and 4, titles 1, 2, 4; same z, y, turn | PASS |
| the title fits its board (340 x 26) | «Знаток Островов пряностей» fits true | PASS |

A ship at sea at that moment couldn't be had: after the check's level
purchases ship 1's voyage takes a second or two and it was always back.
The figurehead comes with the model, so it moves with it on every
client.

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external).

## Part 5, commit 5.5: the forge

On the Studio profile at sea 7 (the forge opens at gate 5), the touch
emulator 667 x 375. `python3 tools/play/run_forge_check.py` -- the building
on the server (`forge_clearance.lua`), then on the client
(`forge_check.lua`): a board of sea 7 and three rare cannons of it into the
hold and coins through the Studio-only Dev remotes, the character at the
anvil and its prompt triggered, the buttons pressed through
`user_mouse_input` (the window scrolled to the row first).

Building (server):

| Check | Detail | OK |
| --- | --- | --- |
| the forge against 332 parts on the plots | x 17.0..31.0, z -42.5..-30.0 from the plot's origin; no overlaps | PASS |
| behind the docks, off the ships' way to sea | forge z up to -30.0, dock 1 at z 26.0 | PASS |
| the «Кузница» prompt on the anvil | Кузница / Войти on Anvil | PASS |

Window (client):

| Check | Detail | OK |
| --- | --- | --- |
| the prompt opens the window | true | PASS |
| the «Редкость» tab | Редкость | PASS |
| plank_s7_common: its row and price | «9.91M» for 9919643 | PASS |
| «Редкость»: every text at 14 px (757 labels) | all | PASS |
| «Редкость»: buttons 44 x 44 or more | all | PASS |
| one board one rarity up | plank_s7_common 2 -> 1, plank_s7_uncommon 0 -> 1 | PASS |
| coins down by the price | 9535338893 -> 9525419250, price 9919643 | PASS |
| the rare cannons' group of sea 7 | Море 7 · Редкий: 7 | PASS |
| «Вид»: every text at 14 px (203 labels) | all | PASS |
| «Вид»: buttons 44 x 44 or more | all | PASS |
| the group's targets, no captain | 9 of 9; captains 0 | PASS |
| «Вид», the group open: every text at 14 px (230 labels) | all | PASS |
| «Вид», the group open: buttons 44 x 44 or more | all | PASS |
| one target in, three copies gone | plank_s7_rare 0 -> 1; cannon_s7_rare 6 -> 3; events forge_rarity:plank_s7_uncommon, forge_kind:plank_s7_rare | PASS |

The first run found the «Отдать: …» line too long at 14 px (three names
with their variant in one line): it now names each item once with its
count («×3»), one a line, without the variant -- the group's title has it.

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external). The
forge building in 3D -- the owner's screenshots.

## Commit L: the runners are scenarios only (owner's audit task 2)

The shared blocks moved into `tools/play/mcp_session.py` (`Session(on_exit=...)`
as a context, `restart`, `ensure_play`, `dismiss_away`, `pass_egg_cards`,
`click`, `mouse`, `server`, `fire`, `client_retry`, `scenario` / `step`, `script`,
`arg`, `flag`, `shots_dir`, `parse`, `Checks`); every `run_*.py` is its scenario.
`python3 -m py_compile tools/play/*.py` and `python3 tools/play/check_names.py
tools/play/*.py` (undefined names through `symtable`): OK; the plan's grep for
helpers left in the runners: empty. Play through MCP, one runner of each
shape and each way out, on the Studio profile at sea 7:

| Runner | Shape | Result | Studio after |
| --- | --- | --- | --- |
| `run_autosend_check.py` | `restart`, `Checks`, `on_exit="leave"` | 6 of 6 PASS (the first run: 4 of 6 -- the profile's fur at the warehouse's 90 000 from earlier 8-second voyages, so the claim moved nothing and the ship stayed «Ready»; sold with `Warehouse_Sell("fur", "all")`, then PASS) | Play (left running) |
| `run_rejoin.py` (no `--restart`, after it) | `client_retry`, `flag`, `shots_dir`, `parse`, `Checks` | 4 of 5 PASS: «Корабли вернулись» did open -- the wait is the longest voyage + 8 s, ship 2's sea-7 voyage is 607 s, and the window opens from 10 minutes away (`AwayWindow`); the check was written for sea 1's boats (`reports/stage2_play.md`) | Play |
| `run_forge_check.py` | `scenario` steps, `server`, `restart`, `on_exit="stop"` | 17 of 17 PASS | Edit |
| `run_tavern_check.py` | `scenario`, `server`, `on_exit="stop"` | failures 0 in every step | Edit |
| `run_card_lines.py` (from Edit) | `ensure_play`, `on_exit="stop_if_started"` | PASS (1 527 cards, 1 153 labels at 14 px) | Edit (it started Play, it stopped it) |

After the review of the diff:

| Runner / probe | What | Result | Studio after |
| --- | --- | --- | --- |
| `run_phone_layout.py` (from Edit) | its old `click` put `LocalPlayer.PlayerGui.` before a path; the converted runner lost it -- now `{GUI}.Hud.Menu.…` | the menu opens each window (the egg row is built once «Яйца» opens); layout checks 0 failures in each window; the phone part fails as before without the device emulator (touch false, 1415x699 -- the owner's phone check) | Edit |
| the shared `EGG_CARD` probe | open only with `EggWindow` shown too (its `finish()` hides the window and leaves the card's Visible on), as `run_rejoin_variants` had it | `Egg_Open` of a basic egg: false before, true with the card, false after «Отлично» | Edit |

The table runners now exit 1 on a FAIL (before: 0); `run_rejoin*` print the
same table instead of their own lines, and print each check at once too
(`Checks(live=True)`) as before, so a long run keeps what it found.

## Part 4, commit I: a section counts its normal rows

2026-11-17, Studio through MCP. Rojo gave Studio commit I's code.

The first Play on the Studio profile (v11, sea 7): version 12; the claimed
`catalog_s<n>_25` of seas 1, 2, 4 and 7 became `catalog_s<n>_30`; the
cosmetics by the claimed keys (flags, titles and figureheads of seas 1, 2
and 4); no `catalog_reward` paid again.

Then `Dev_ResetProfile` and `run_autosend_check.py` (6 of 6 PASS) back to
sea 7, and `python3 tools/play/run_catalog_rewards_check.py`:

| Check | Detail | OK |
| --- | --- | --- |
| sea 1 at 6 of 21: nothing yet | 6 of 21; no key | PASS |
| one more row: 30%, 50 coins, the key | catalog_s1_30; «s1 30% 50»; coins +50 | PASS |
| the card «Каталог: Тихая бухта · 30%» | 0.6 s after the event | PASS |
| a gold chest's egg brings sea 7's 30% (2 voyages): chest card -> ceremony -> the book's card | 26.3 s «Золотой сундук!», 29.4 s the egg's ceremony, 33.0 s «Каталог: Ледяное море · 30%» -- in the sample the egg's window closed; the check wanted them apart and now takes the same sample | FAIL, fixed in the runner |
| sea 7's 30% pays the cap: 14 500 978 (not 5% of gate 8) | «s7 30% 14500978»; the find's and the reward's events in one sync | PASS |
| the first win over sea 4's boss brings its 30% | the boss not open after 900 s: the reset profile reached gate 4 minutes before, the boss opens 24 min of play after it | not reached (below) |
| seas 1-2 at 100%: every threshold paid, the cosmetics | flags, titles and figureheads of seas 1 and 2 | PASS |
| on the ships: the flag and figurehead of sea 2 (the furthest); the title | both ships' Flag in sea 2's colour, Figurehead shown; «Знаток Банановых островов» 18 px | PASS |
| Play again: nothing paid twice; the flag and figurehead still on | no catalog_reward this session | PASS |
| the goal bar after sea 7 | «Купи доски на верфи»: the reset profile hasn't played the first minutes' script, its goals come first | not reached (below) |

The two steps once more on the same profile (a probe with the runner's
own probes):
- the sea-4 boss opened; the first win: the fight's event at 0.1 s,
  5.4 s «Сундук торгового флагмана!», 8.5 s «Каталог: Острова пряностей
  · 30%» -- PASS;
- the goal bar: the profile's first minutes' script stops at step 8, «Победи
  Старого краба» -- the reset profile was moved to sea 7 by Dev remotes
  past the crab, which a player can't. The goal after sea 7 (to the next
  threshold, 15 then 25 rows of sea 7) is in `tests/onboarding.spec.luau`.

The runner now takes the egg window's close and the book's card in one
sample, and plays the script's goals before the goal bar (as
`run_catalog_check.py`).

After the review of the diff:
- `Dev_ResetProfile`, then `python3 tools/play/run_ftue.py --minutes 3
  --restart`: the free egg opened at 1:47 of play; at 3:13 sea 1's section
  is 6 of 21 and the profile holds no catalog key -- no reward, no card.
- The book's line «В процент входят обычные строки от обычной до
  легендарной»: Studio still built it from the first version (TextScaled
  in 40 px: 8 px, three lines) after two Plays -- the Rojo plugin in Studio
  stopped taking changes after the earlier runs (the server answers, the
  source is the 16 px wrapped one). The line goes to the owner with Rojo
  reconnected (plan, the Play checks of the answer-17 section).
- `python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external).
- 2026-11-17, Rojo in Studio taking changes again: the book's line is the
  16 px wrapped one -- 1 line in Studio's window (588 px); at the phone's
  width (667: the panel 0.9 x 667 = 600, the line 568 px) TextService
  gives 386 x 16 at 16 px, one line -- PASS.

## Part 4, commit J: «Мастер коллекции»

2026-11-17, Studio through MCP (Rojo taking changes). `python3
tools/play/run_catalog_master_check.py`: the Studio profile (sea 7) as it
was, then `Dev_ResetProfile` and sea 1; rows by `Dev_GrantItem`.

| Check | Detail | OK |
| --- | --- | --- |
| the Studio profile loads as version 13 | version 13 | PASS |
| its track's keys granted at the load's check | none | info |
| sea 1's main track at 16 of 21: its flag and «Знаток Тихой бухты» | ship_1 flag normal/1 colour 0.27451, 0.588235, 0.862745 Fabric, marks shown false/false, margin 0.020/0.020, mark 0.745098, 0.156863, 0.156863; figurehead nil/nil shown false, changes false; title «Знаток Тихой бухты» tier normal colour 1, 0.839216, 0.352941 changes false fits true 18 px | PASS |
| 26 of 53: no master's key yet | catalog_s1_30,catalog_s1_50,catalog_s1_75 | PASS |
| 27 of 53: 50%, the master's flag, no coins | rewards master s1 50% 0 masterFlags; coins +0 | PASS |
| the card «Мастер коллекции: Тихая бухта · 50%» | 3.2 card=Мастер коллекции: Тихая бухта · 50%; 6.2 card=- | PASS |
| the ships' flags gold metal with the sea's mark, 0.02 studs of margin or more | ship_1 flag master/1 colour 0.831373, 0.666667, 0.235294 Metal, marks shown true/true, margin 0.020/0.020, mark 0.27451, 0.588235, 0.862745; figurehead nil/nil shown false, changes false | PASS |
| 39 of 53: no 75% yet | catalog_master_s1_50,catalog_s1_30,catalog_s1_50,catalog_s1_75 | PASS |
| 40 of 53: «Мастер Тихой бухты», orange, instead of «Знаток» | title «Мастер Тихой бухты» tier master colour 1, 0.588235, 0.156863 changes false fits true 18 px | PASS |
| 53 of 53: 100%, the rainbow figurehead (its colour turns) | ship_1 flag master/1 colour 0.831373, 0.666667, 0.235294 Metal, marks shown true/true, margin 0.020/0.020, mark 0.27451, 0.588235, 0.862745; figurehead master/1 shown true, changes true | PASS |
| the announcement: a system line in the chat and the banner | chat [GustavMay9 получает радужную носовую фигуру: мастер коллекции Тихой бухты на 100%!] | LastChat «GustavMay9 получает радужную носовую фигуру: мастер коллекции Тихой бухты на 100%!» | toast «GustavMay9 — мастер коллекции: Тихая бухта!» shown false | PASS |
| the secret crew: «Хранитель тайны Тихой бухты», its colour turning, the record | title «Хранитель тайны Тихой бухты» tier secret colour 1, 0.839705, 0.3 changes true fits true 18 px; 1:crew_ghost_cabin_boy.normal@1794873699 | PASS |
| the card «Тайна: Тихая бухта» | 2.8 card=Тайна: Тихая бухта; 5.8 card=- | PASS |
| the texts at the phone's width: 14 px or more, fit (the banner in two lines) | failures 0 | PASS |
| Play again: nothing granted twice, no announcement | no rewards; chat [] | LastChat «nil» | toast «Label» shown false | PASS |

The texts at the phone's width (a width substitution, as
`run_boss_texts.py`; the chest card is not scaled on a phone):

| Text | Width, px | Font size, px | Lines | OK |
| --- | --- | --- | --- | --- |
| the banner «Абвгдеёжзийклмнопрст — мастер коллекции: Острова пряностей!» (a 20-character name) in the phone's toast zone | 345 | 24 | 2 | PASS |
| card titles «Мастер коллекции: <море> · 100%», seas 2, 4, 6 | 328 | 24 | 2 | PASS |
| card titles «Тайна: <море>», seas 2, 4, 6 | 328 | 33-35 | 1 | PASS |
| card lines (the gold flag, the rainbow figurehead, «Мастер …», «Хранитель тайны …»), seas 2, 4, 6 | 328 | 34-41 | 2-3 | PASS |
| the book's three lines (16 px, wrapped) | 568 | 16 | 1 | PASS |
| all 21 titles at 18 px GothamBold | 460 | 18 | 166-327 px wide | PASS |

`python3 tools/studio_log.py`: warnings 0, errors 0 (plus 1 external);
`[RequireCheck]` all 65 server and 75 client modules load.

Then `run_autosend_check.py` (6 of 6 PASS) took the profile back to sea 7:
it keeps sea 1's full track and its secret crew -- ship 1 wears the gold
flag with sea 1's mark and the rainbow figurehead, the title «Хранитель
тайны Тихой бухты» turns round the hues: the owner's 3D look.

After the review of the diff (one tag constant in `Shared.util.Tags`,
`LastChat` after the chat's setting, a listener on the server-to-client
events): Play on the sea-7 profile -- both ships wear the gold flag with
sea 1's mark (margin 0.020 / 0.020) and the rainbow figurehead (its colour
turns), the secret title turns round the hues; `[RequireCheck]` 66 server
and 76 client modules load; `tools/studio_log.py` warnings 0, errors 0.

## Commit M: the cost of a profile flush

2026-11-17, Studio through MCP (Wine, the development machine: 2.82 times
slower than the owner's by Lune). `python3 tools/play/run_flush_cost.py
--count 500` on the Studio profile at sea 7 with every shown row of the
book found (977 rows; the profile 3 803 keys at all levels):

| Check | Detail | OK |
| --- | --- | --- |
| the Studio profile is at sea 7 | sea 7 (run_autosend_check.py first) | PASS |
| every shown row of seas 1-7 found | 977 of 977 | PASS |
| garbage ("x", 0, 1.5, 1e9, NaN): no measure | 0 new [Dev] flush line(s) | PASS |
| the measure ran | [Dev] flush x500: full median 2.514 p90 3.771 max 12.590 ms; delta median 0.727 p90 1.036 max 4.688 ms; catalog median 1.327 p90 1.793 max 3.294 ms; profile keys 3803, catalog rows 977 | PASS |
| the book's delta: median and p90 at 1.0 ms or less | median 1.327, p90 1.793, max 3.294 ms | FAIL |
| full: median / p90 / max, ms | 2.514 / 3.771 / 12.590 | info |
| delta: median / p90 / max, ms | 0.727 / 1.036 / 4.688 | info |

FAIL by the plan's threshold (the book's delta 1 ms by median and p90): a
stage 6 task with options (the plan, «Открытые вопросы к следующим
этапам»). The parts in Lune on the same book: the before-sync checks 0.82
ms (grantDue 0.29, grantMasterDue 0.54), deepEqual of the whole profile
0.45 ms, deepCopy of the book twice 1.10 ms.

Then `Dev_ResetProfile` and `run_autosend_check.py` (6 of 6 PASS) back to
sea 7 (the whole book is gone, as the other runners need); sea 1's track
given again (53 of 53) and its secret crew: ship 1 wears the gold flag
with sea 1's mark and the rainbow figurehead, the title «Хранитель тайны
Тихой бухты» turns round the hues -- the owner's 3D look of commit J.

After the review (a second measure while one runs is ignored; a leave
during a yield stops it): two `Dev_MeasureFlush(300)` fired together give
one `[Dev] flush` line. On that profile -- sea 7 as a player has it, 60
rows of the book, 433 keys: full 0.567 / 0.720 ms, delta 0.409 / 0.577 ms,
the book's delta 0.507 / 0.689 ms (median / p90) -- within 1 ms; the whole
book is what crosses it.

