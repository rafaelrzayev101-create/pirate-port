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
