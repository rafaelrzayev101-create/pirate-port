# Этап 4 — защита от подделки запросов

План этапа 4, часть 1. Отчёт пополняют P1 (этот), P4 и P5.

## P1. Каждый Remote под мусором (2026-11-17)

### Lune

`tests/remotes_coverage.spec.luau`: имена `Remotes.handle("…")` в `src/server` совпадают с ключами `RemoteSchemas` — 20 из 20. Каждый вызов называет Remote строкой, повторов нет. Studio-only Remote (`DevService`, папка `DevRemotes`) через `Remotes.handle` не идут и в оба множества не входят.

### Play через MCP

`python3 tools/play/run_remote_fuzz.py` (сценарий `tools/play/remote_fuzz.lua` на клиенте), свежий Play, профиль Studio моря 7. От моря зависит, что чужие `Gate_Unlock(8)` и `Catalog_Seen(8)` остаются отказами: море 8 закрыто до обновления.

Сравнивается копия профиля на клиенте: раздел `purchases` (`PlayerData`, `PRIVATE_SECTIONS`) на клиент не приходит и не сравнивается. Обработчиков покупок за робуксы ещё нет; с этапом 5 его надо добавить в проверку.

| Проверка | Итог | OK |
| --- | --- | --- |
| Remote C→S | 20 | PASS |
| 60 кругов мусора, по вызову в секунду на Remote: профиль тот же (хеш каждого ключа верхнего уровня; `stats.playSeconds` и `daily.playSeconds` обнулены, `market` не сравнивается — меняется со временем) | 1200 вызовов, изменилось: ничего | PASS |
| 20 страйков за 10 с — честный `Item_AutoSell` отброшен | `autoSell.common` не изменился | PASS |
| Через 31 с он проходит; значение возвращено | да | PASS |
| 500 честных `Warehouse_Sell(fur, 1)` за кадр — не больше ведра и пополнения | продано 10 | PASS |
| Лог Studio этого Play: ошибок нет | 0 | PASS |
| Строк `[Remotes] … failed` (обработчик упал) нет | 0 | PASS |
| Записано в лог | 1001 «invalid arguments» (из них 20 — страйки проверки блока), 219 отказов со страйком | — |

Мусор — набор плана:
- `nil`, `true`, 0, −1, 0,5, NaN, ±`math.huge`, 2^53;
- `""`, строка в 10 000 символов, `"../x"`;
- `{}`, `{1, 2}`, `Vector3`, `workspace`;
- лишний и недостающий аргумент;
- чужие id: `ship_9`, `pet_7`, `egg_s9_basic`, море 8.

Схему кортеж из этого набора проходит только через id и целые, а они чужие. Поэтому прошедший схему вызов — чужой запрос, а не честный. Каждый шестой круг Remote получает свой чужой вызов: верные типы, чужие id, верные `variant` и перечисления. Так мусор доходит до обработчиков и за аргументами `variant` и перечислений. У `Item_AutoSell` такого вызова нет: любой вызов, прошедший его схему, честный.

Каждый из 1200 вызовов кончился либо отказом схемы, либо отказом обработчика со страйком: 981 (1001 − 20 страйков проверки блока) + 219. Тихих отказов без страйка на мусор нет.

## P2. Лог мусора свёрнут (2026-11-17)

`RemoteLog` (`src/server/Services/RemoteLog.luau`, без Roblox API, `tests/remote_log.spec.luau`):
- первый отказ после тихого окна пишется сразу и открывает окно в 10 с;
- остальные считаются, на конце окна выходит одна строка «N more rejected in 10 s (причина xN, …)» с настоящей длиной окна, и открывается следующее;
- пустое окно закрывается;
- вышедший игрок получает строки своих открытых окон сразу;
- блок пишется сразу — по результату страйка, начавшего его.

Сумма строк лога равна числу отказов (тест на случайной смеси вспышек и пауз).

Повтор фузза P1 с этим кодом — все PASS, в том числе две новые проверки:

| Проверка | Итог | OK |
| --- | --- | --- |
| Профиль — на последнем море запуска (`config.launchLastSea`): там `Gate_Unlock(8)` и `Catalog_Seen(8)` — чужие | море 7 из 7 | PASS |
| Каждый вызов шагов 1–2 отклонён и учтён в логе — сразу или в свёрнутой строке | 1001 + 219 = 1220 = 1200 + 20 страйков | PASS |
| Лог свёрнут: не больше 3 + ⌊время / 10 с⌋ строк на Remote | больше всех — `Item_AutoSell`, 10 строк за 142 с; всего 143 строки (было 1220), блоков 1 | PASS |

В `tools/studio_log.py` к внешним добавлена ошибка встроенного плагина Studio Assistant при старте Play (`[Roblox][Assistant.…]`, сетевой запрос к окну Edit): она не из нашего кода.

## Аудит обработчиков

`PlayerData.update` вызывает функцию сразу и не уступает. Ни один обработчик Remote не уступает управление (`task.wait`, `task.delay`, вызовы `*Async`) между проверкой и выдачей.

- Все `task.wait` в `src/server/Services` стоят в фоновых циклах: открытие боссов, бесплатное яйцо, шаги онбординга, таверна, причалы, сохранение. Ещё один — в Studio-only `Dev_MeasureFlush`.
- `task.delay` — автопродажа первого груза после сбора.
- `StartSessionAsync` — загрузка профиля.

`Warehouse_Sell` читает `S` сервера (`MarketService`), считает продажу и пишет `S` обратно без уступки. Две продажи одного ресурса в одном кадре идут друг за другом, `S` не теряется.

| Remote | Схема | Отказы обработчика (коды чистой логики) | Тесты |
| --- | --- | --- | --- |
| `Voyage_Send` | id | `no_ship`, `not_idle` (`Departures.sendWithRules` → `Ships.send`) | `departures`, `ships`, `property` |
| `Voyage_Claim` | id | `no_ship`, `not_ready`, `warehouse_full` (`Ships.claim`); награды рейса — `VoyageRewards.afterClaim` | `ships`, `voyage_rewards`, `property` |
| `Warehouse_Sell` | id, целое \| `"all"` | `unknown_resource`, `bad_amount`, `not_enough_stock`, `nothing_to_sell` (`Warehouse.sellOnMarket`) | `warehouse`, `market`, `property` |
| `Egg_Open` | id, целое | `unknown_egg`, `egg_locked`, `count_not_available`, `not_enough_coins` (`EggShop.buy`) | `egg_shop`, `eggs`, `property` |
| `Item_Merge` | id, variant | `unknown_item`, `bad_variant`, `not_enough_copies`, `top_tier` (`Items.merge`) | `item_merge`, `merge` |
| `Item_Sell` | id, variant, целое | `not_in_hold`, `not_sellable`, `sell_locked`, `bad_count` (`Items.sell`) | `item_sell` |
| `Item_AutoSell` | перечисление, boolean | `bad_setting` (`Items.setAutoSell`) | `auto_sell` |
| `Ship_Equip` | id × 3, variant | `no_ship`, `ship_at_sea`, `unknown_item`, `wrong_slot`, `not_owned` (`Items.equip`) | `items`, `slots` |
| `Ship_Unequip` | id × 2 | `no_ship`, `ship_at_sea`, `wrong_slot`, `slot_empty`, `unequip_locked` (`Items.unequip`) | `unequip` |
| `Gate_Unlock` | целое | `no_such_gate`, `not_next_sea`, `gate_closed`, `not_enough_coins` (`Gates.unlock`) | `gates` |
| `Shipyard_Buy` | id | `unknown_purchase` (сервис), `unknown_goods`, `already_class`, `class_outdated`, `no_class_for_sea`, `not_enough_coins` (`Shipyard`) | `shipyard`, `engines` |
| `Ship_Upgrade` | id, перечисление | `no_ship`, `bad_track`, `upgrades_locked`, `not_enough_coins` (`Shipyard.upgrade`) | `shipyard`, `cost_curve` |
| `Boss_Fight` | id | `unknown_boss`, `boss_not_available`, `already_defeated`, `boss_rested`, `not_enough_power` (`Boss.fight`); награда — `Rewards.grant` с ключом | `boss`, `bosses`, `rewards` |
| `Reward_Claim` | id × 2 | `unknown_reward` — страйк (сервис); выдача — `Rewards.grant` с ключом | `rewards` |
| `Pet_Equip` | id × 2, variant | `not_a_pet`, `not_owned`, `wrong_slot` (`Pets.equip`) | `pets` |
| `Pet_Unequip` | id | `wrong_slot`, `slot_empty` (`Pets.unequip`) | `pets` |
| `Tavern_Buy` | целое × 2 | `tavern_closed`, `future_window`, `offer_expired`, `no_offer`, `offer_bought`, `not_enough_coins` (`Tavern.buy`) | `tavern` |
| `Catalog_Seen` | целое | `no_section`, `nothing_new` (`Catalog.seen`) | `catalog` |
| `Forge_Rarity` | id, variant | `forge_closed`, `not_owned`, `no_rarity_step`, `not_enough_coins` (`Forge.upRarity`) | `forge` |
| `Forge_Kind` | id × 3, variant, id | `forge_closed`, `bad_inputs`, `not_owned`, `bad_target` (`Forge.reforge`) | `forge` |

Общие для всех обработчиков: `not_loaded` (профиль ещё не загружен) — без страйка; у `Reward_Claim` ещё `already_claimed` из `Rewards.grant` — без страйка.

Какие из отказов — страйк (`invalid = true`), решает чистая логика: чужое и невозможное — да, игровые отказы («мало монет», «корабль в море») — нет (`Remotes`, шапка). Фузз P1 подтверждает: ни один чужой вызов не прошёл без страйка.

Схемы и ведро проверяют `remote_guard.spec` и property-тест (SPEC_SYSTEMS §11 п. 6) на тех же `RemoteSchemas`.
