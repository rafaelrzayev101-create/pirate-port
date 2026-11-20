-- Player-facing text (Russian). Kept in one table so the UI never
-- hard-codes copy and a later localization pass has one place to look.

local strings = {}

strings.kick = {
	loadFailed = "Не удалось загрузить сохранение. Зайдите ещё раз через минуту.",
	newerVersion = "Сохранение создано более новой версией игры. Зайдите ещё раз через пару минут.",
	sessionEnded = "Сохранение открыто на другом сервере. Зайдите ещё раз.",
	serverFull = "Все причалы этого сервера заняты. Зайдите на другой сервер.",
}

strings.dev = {
	title = "Studio",
	reset = "Сброс профиля",
}

-- GAME_DESIGN §6, seas 1-10.
strings.seaNames = {
	"Тихая бухта",
	"Банановые острова",
	"Коралловый риф",
	"Острова пряностей",
	"Железные скалы",
	"Изумрудный берег",
	"Ледяное море",
	"Вулканический архипелаг",
	"Призрачные воды",
	"Логово кракена",
}

-- Ship classes (config.shipClasses; GAME_DESIGN §4). `future` classes of
-- seas 9-10 have no name until their update.
strings.shipClasses = {
	boat = "Лодка",
	sloop = "Шлюп",
	brig = "Бриг",
	frigate = "Фрегат",
	galleon = "Галеон",
	ship_of_the_line = "Линкор",
	flagship = "Флагман",
}

-- The same names in lower case, inside a sentence ("Копи на шлюп", "его
-- возит шлюп"): for these masculine names the nominative and the
-- accusative are the same word.
strings.shipClassesLower = {
	sloop = "шлюп",
	brig = "бриг",
	frigate = "фрегат",
	galleon = "галеон",
	ship_of_the_line = "линкор",
	flagship = "флагман",
}

-- "Into" a class, with the right preposition: "во" before "фр-" / "фл-"
-- ("Перестрой во флагман").
strings.shipClassesInto = {
	sloop = "в шлюп",
	brig = "в бриг",
	frigate = "во фрегат",
	galleon = "в галеон",
	ship_of_the_line = "в линкор",
	flagship = "во флагман",
}

-- One resource per sea for now (config.seas[n].resourceId).
strings.resources = {
	fish = "рыба",
	banana = "бананы",
	pearl = "жемчуг",
	pepper = "перец",
	iron = "железо",
	emerald = "изумруды",
	fur = "меха",
	obsidian = "обсидиан",
	ectoplasm = "эктоплазма",
	black_pearl = "чёрный жемчуг",
}

strings.voyage = {
	send = "Отправить",
	claim = "Забрать груз",
	atSea = "В море · %d с",
	ready = "Груз!",
	-- A ship with an engine (stage 3 plan, commit 5.6): it leaves again by
	-- itself after the claim.
	atSeaAuto = "Авто · в море %d с",
	readyAuto = "Груз! · авто",
	cargoPopup = "+%d %s",
	warehouse = "Склад",
	-- Units and capacity as short numbers ("5.3K / 110K"): the line shares
	-- its row with the price (stage 4 plan, M1).
	warehouseLine = "%s: %s / %s",
	sellAll = "Продать всё",
	-- The hint as a boat leaves with a rolled event (never which one).
	hints = {
		chest = "Над лодкой кружат чайки…",
		mutation = "Вода за кормой блестит…",
	},
}

-- SPEC_ENGAGEMENT §3.4: back after 10 minutes or more.
strings.away = {
	title = "Корабли вернулись",
	line = "%s · %d %s",
	onBoard = " (%d ждут на борту)",
	events = { chest = " · сундук!", mutation = " · особый груз!" },
	total = "Всего груза: %d",
	claimAll = "Забрать всё",
	later = "Позже",
}

strings.refused = {
	warehouse_full = "Склад полон — продай груз",
	not_ready = "Лодка ещё в море",
	nothing_to_sell = "Склад пуст",
	not_enough_coins = "Не хватает монет",
	board_limit = "Все корпуса уже с досками",
	no_empty_hull = "Нет пустого корпуса",
	engine_limit = "Двигатели на все корабли уже куплены",
	offer_expired = "Предложения таверны уже сменились",
	offer_bought = "Этот капитан уже куплен",
	no_empty_engine = "Нет пустого места для двигателя",
	already_claimed = "Уже получено",
	not_enough_power = "Мало силы флота — надень находки",
	already_defeated = "Этот босс уже побеждён",
	-- A sea's boss, beaten today already (one win a UTC day).
	boss_rested = "Босс отдыхает — снова завтра",
	not_enough_copies = "Для слияния не хватает копий",
	-- Item_Sell: the copies left the hold (a quick second press).
	not_in_hold = "Этих копий в трюме уже нет",
	-- Unequip and replace (stage 3 plan, part 4, decision 3) and the rebuild
	-- happen only at the dock: one text for all three.
	slot_empty = "Слот уже пуст",
	unequip_locked = "Снимать предметы можно с 10:00",
	sell_locked = "Продажа предметов откроется с 10:00",
	not_enough_stock = "Столько на складе нет",
	ship_at_sea = "Корабль в рейсе — это можно только у причала",
	already_class = "Все корабли уже этого класса",
	class_outdated = "Верфь обновилась — выбери снова",
}

-- The closed gate past the launch's last sea (owner's answer 5): the
-- next sea's name (strings.seaNames) and this line, no price.
strings.closedGate = {
	label = "в обновлении",
}

strings.shipyard = {
	title = "Верфь",
	open = "Открыть",
	close = "Закрыть",
	boardEffect = "+%d%% груза · +%d за рейс",
	boardLimit = "Все корпуса с досками",
	-- The engine of sea 7 (stage 3 plan, commit 5.6b): the autosend, and
	-- how many of the fleet's engine slots the shipyard has filled.
	engineEffect = "сам уходит в рейс · куплено %d из %d",
	levelsTitle = "Лодки: уровни (на все лодки)",
	levelsTitleClass = "%s: уровни (на все корабли класса)",
	rebuildTitle = "Перестроить корабль %d %s",
	rebuildEffect = "доход %s → %s монет/мин",
	rebuildAtSea = "в рейсе",
	rebuilt = "Корабль перестроен %s",
	cargo = "Груз · ур. %d",
	speed = "Скорость · ур. %d",
	cargoEffect = "%d → %d за рейс",
	speedEffect = "рейс %s → %s с",
	milestone = "Веха: груз ×2!",
	milestoneIn = "до вехи ×2: %d ур.",
	boughtBoard = "Доска на лодке — следующий рейс привезёт больше",
	boughtGoods = "%s на корабле",
	upgraded = "Уровень повышен",
}

strings.rarity = {
	common = "Обычный",
	uncommon = "Необычный",
	rare = "Редкий",
	epic = "Эпический",
	legendary = "Легендарный",
	mythic = "Мифический",
	secret = "Секретный",
}

-- Shown after the item name, so no adjective has to agree with it.
strings.variant = {
	normal = "",
	gold = "золотая версия",
	rainbow = "радужная версия",
}

strings.items = {
	-- Fleet power reaches millions (x5 a sea): shown short (SPEC_SYSTEMS §0).
	fleetPower = "+%s к силе флота",
	-- Effects (config of each item: effect + value), the percent as
	-- NumberFormat.percent writes it ("25", "6,8", "0,32").
	cargo = "+%s%% груза",
	sailSpeed = "+%s%% к скорости паруса",
	sailBoost = "+%s%% к скорости парусов корабля",
	speed = "+%s%% к скорости",
	luck = "+%s%% к удаче в яйцах",
	-- A boarder (stage 3 plan, part 5, commit 5.2): a share of the effective
	-- power against bosses.
	bossDamage = "+%s%% к урону по боссам",
	-- Pets (stage 3 plan, commit 5.3): every ship's cargo, the eggs' luck,
	-- the opening's speed; the owner's cap on all pets together.
	petCoins = "+%s%% монет со всего флота",
	openSpeed = "+%s%% к скорости открытия яиц",
	petCap = "предел всех питомцев %s%%",
	-- Captains (commit 5.4): their own ship's cargo, and the legendaries'
	-- skills (GAME_DESIGN §4).
	captainMult = "+%s%% груза своего корабля",
	skills = {
		fleetPowerMult = "Умение: сила флота в бою ×1,05",
		bossDamageMult = "Умение: урон по боссам ×2",
		emeraldCargo = "Умение: +30% груза в море изумрудов",
		pastSeaSpeed = "Умение: рейсы в прошлые моря ×1,5 быстрее",
	},
	-- Under a mast on a ship whose sails give no speed (stage 3 plan, part
	-- 2, decision 2): its boost acts only on sails with speed.
	mastIdle = "без паруса со скоростью не действует",
}

-- The item book (stage 3 plan, part 4, commit G).
strings.catalog = {
	title = "Каталог",
	close = "Закрыть",
	section = "%s · %d%% (%d из %d)",
	book = "Вся книга: %d%%",
	-- What a section's percent counts (commit I).
	counted = "В процент входят обычные строки от обычной до легендарной",
	unknown = "???",
	new = "NEW",
	loot = "Добыча",
	lootNone = "Мутаций ресурса пока не было",
	mutation = { gold = "%s · золотые", rainbow = "%s · радужные" },
	-- The section rewards (commit H; commit I: the flag at 50%, the title at
	-- 75%, the figurehead at 100%).
	reward = "Каталог: %s · %d%%",
	rewardFlag = "Флаг моря на кораблях",
	rewardFigurehead = "Носовая фигура моря на кораблях",
	rewardTitle = "Титул «%s»",
	-- «Мастер коллекции» (commit J): the book's lines, the cards.
	master = "Мастер коллекции: %d%% (%d из %d)",
	masterCounted = "Мифические, золотые и радужные строки; секретные — вне процентов",
	masterReward = "Мастер коллекции: %s · %d%%",
	masterFlag = "Золотой флаг моря на кораблях",
	masterFigurehead = "Радужная носовая фигура на кораблях",
	secretReward = "Тайна: %s",
	-- The seas' names in the genitive (the titles, the chat's announcement).
	seaGenitive = {
		"Тихой бухты",
		"Банановых островов",
		"Кораллового рифа",
		"Островов пряностей",
		"Железных скал",
		"Изумрудного берега",
		"Ледяного моря",
	},
	-- «Знаток <моря>» (75% of a section).
	titles = {
		"Знаток Тихой бухты",
		"Знаток Банановых островов",
		"Знаток Кораллового рифа",
		"Знаток Островов пряностей",
		"Знаток Железных скал",
		"Знаток Изумрудного берега",
		"Знаток Ледяного моря",
	},
	-- «Мастер <моря>» (75% of the track).
	masterTitles = {
		"Мастер Тихой бухты",
		"Мастер Банановых островов",
		"Мастер Кораллового рифа",
		"Мастер Островов пряностей",
		"Мастер Железных скал",
		"Мастер Изумрудного берега",
		"Мастер Ледяного моря",
	},
	-- «Хранитель тайны <моря>» (the sea's secret item found).
	secretTitles = {
		"Хранитель тайны Тихой бухты",
		"Хранитель тайны Банановых островов",
		"Хранитель тайны Кораллового рифа",
		"Хранитель тайны Островов пряностей",
		"Хранитель тайны Железных скал",
		"Хранитель тайны Изумрудного берега",
		"Хранитель тайны Ледяного моря",
	},
	kinds = {
		plank = "Доски",
		mast = "Мачты",
		sail = "Паруса",
		engine = "Двигатели",
		cannon = "Пушки",
		crew = "Экипаж",
		captain = "Капитаны",
		pet = "Питомцы",
	},
}

-- Announcements to the server (commit J; SPEC_SYSTEMS §8): the chat's
-- full line (the player's DisplayName, the sea in the genitive) and the
-- banner's short one (the sea's name as it is).
strings.announce = {
	masterChat = "%s получает радужную носовую фигуру: мастер коллекции %s на 100%%!",
	masterBanner = "%s — мастер коллекции: %s!",
	-- A server storm (stage 4 plan, S1): the multiplier and the time left.
	stormBanner = "Шторм! Сундуки и мутации в рейсах ×%d — ещё %s",
	-- The market event (stage 4 plan, M2): the resource, x and time left;
	-- in the warehouse after its price, only the x.
	marketBanner = "Ярмарка: %s ×%d к цене — ещё %s",
	marketTag = "×%d",
}

-- The tavern (stage 3 plan, commit 5.4).
strings.tavern = {
	title = "Таверна",
	open = "Войти",
	close = "Закрыть",
	timer = "Новые капитаны через %s",
	buy = "Купить",
	bought = "Куплено",
	closed = "Таверна откроется с ворот %d",
	done = "%s теперь в трюме",
}

-- The forge (stage 3 plan, commit 5.5).
strings.forge = {
	title = "Кузница",
	open = "Войти",
	close = "Закрыть",
	closed = "Кузница откроется с ворот %d",
	tabRarity = "Редкость",
	tabKind = "Вид",
	rarityHint = "Поднять на ступень: копия из трюма, до эпической",
	kindHint = "Три копии одного моря, редкости и варианта — в одну выбранную",
	arrow = "→ %s",
	noneRarity = "В трюме нечего поднять",
	noneKind = "Нет трёх таких копий (капитаны не перековываются)",
	-- A kind group: sea, rarity, " · <variant>" (empty for normal), copies.
	group = "Море %d · %s%s: %d",
	give = "Отдать: %s",
	reforge = "Взять",
	done = "%s теперь в трюме",
}

-- The pets window (stage 3 plan, commit 5.3).
strings.pets = {
	title = "Питомцы",
	close = "Закрыть",
	coins = "Монеты флота +%s%% (предел %s%%)",
	luck = "Удача в яйцах +%s%% (предел %s%%)",
	openSpeed = "Открытие яиц быстрее на %s%%",
	slot = "Место %d",
	empty = "Место %d · пусто",
	locked = "Место %d · с ворот %d",
	inHold = "В трюме",
	none = "Питомцев в трюме нет",
	equip = "Надеть",
	unequip = "Снять",
	equipped = "%s теперь с тобой",
	unequipped = "%s в трюме",
}

strings.eggs = {
	title = "Яйца",
	close = "Закрыть",
	names = {
		egg_s1_basic = "Простое яйцо",
		egg_s1_silver = "Серебряное яйцо",
		egg_s1_gold = "Золотое яйцо",
		egg_s2_basic = "Простое яйцо островов",
		egg_s2_silver = "Серебряное яйцо островов",
		egg_s2_gold = "Золотое яйцо островов",
		egg_s3_basic = "Простое яйцо рифа",
		egg_s3_silver = "Серебряное яйцо рифа",
		egg_s3_gold = "Золотое яйцо рифа",
		egg_s4_basic = "Простое яйцо пряностей",
		egg_s4_silver = "Серебряное яйцо пряностей",
		egg_s4_gold = "Золотое яйцо пряностей",
		egg_s5_basic = "Простое яйцо скал",
		egg_s5_silver = "Серебряное яйцо скал",
		egg_s5_gold = "Золотое яйцо скал",
		egg_s6_basic = "Простое яйцо берега",
		egg_s6_silver = "Серебряное яйцо берега",
		egg_s6_gold = "Золотое яйцо берега",
		egg_s7_basic = "Простое яйцо льдов",
		egg_s7_silver = "Серебряное яйцо льдов",
		egg_s7_gold = "Золотое яйцо льдов",
	},
	shopLine = "Мачты, паруса, пушки и экипаж",
	-- Eggs of seas 2+: boards too (owner's answer 3), engines from sea 7
	-- (stage 3 plan, part 5, commit 5.1). The whole list -- 36 and 47
	-- characters -- wraps at 14 px in the row's 239 px on a 667 x 375
	-- screen, so one short line for every sea from 2 (tools/play/
	-- part5_texts.lua).
	shopLineSea = "Детали корабля и экипаж",
	-- And pets from sea 3 (commit 5.3): 176 of the row's 239 px at 14 px.
	shopLinePets = "Детали, экипаж и питомцы",
	-- An egg of a past sea: for the catalog, at the furthest sea's price.
	forCollection = "Для коллекции",
	pity = "Легендарный гарантирован через %d",
	odds = "Шансы",
	oddsSoon = "Окно шансов скоро появится",
	free = "Бесплатное яйцо!",
	freeLine = "Внутри точно редкая находка",
	open = "Открыть", -- the free egg's button, as on the goal bar
	skip = "Пропустить",
	equip = "Надеть",
	ok = "Отлично",
	new = "NEW",
	-- A find auto-sold at the opening.
	autoSold = "Продано +%s",
	equipped = "Надето · сила флота %s",
}

strings.inventory = {
	title = "Инвентарь",
	close = "Закрыть",
	fleetPower = "Сила флота: %s",
	onShips = "На кораблях",
	inHold = "В трюме",
	empty = "Пока пусто — открой яйцо",
	equip = "Надеть",
	-- Sell one copy (stage 3 plan, part 4, decision 1); a second press
	-- within 3 s for epic and up, gold and rainbow.
	sell = "Продать +%s",
	sellConfirm = "Точно? +%s",
	sold = "Продано: %s, +%s",
	unequip = "Снять",
	unequipped = "Снято в трюм: %s",
	-- The auto-sell checkboxes (stage 3 plan, part 4, decision 2): repeats
	-- beyond one merge that "Надеть" has no slot for go at once.
	autoSell = {
		common = "Продавать лишние обычные",
		uncommon = "Продавать лишние необычные",
	},
	autoSellOn = "%s: вкл",
	autoSellOff = "%s: выкл",
	count = "×%d",
	shipName = "Лодка %d",
}

strings.chests = {
	names = {
		wooden_chest = "Деревянный сундук!",
		silver_chest = "Серебряный сундук!",
		gold_chest = "Золотой сундук!",
		cursed_chest = "Проклятый сундук!",
		old_crab_chest = "Сундук Старого краба!",
		-- The first win over a sea's boss, and a repeat's small chest.
		monkey_king_chest = "Сундук Короля обезьян!",
		giant_moray_chest = "Сундук Мурены-великана!",
		trading_flagship_chest = "Сундук торгового флагмана!",
		coastal_fortress_chest = "Сундук Береговой крепости!",
		galleon_admiral_chest = "Сундук Адмирала галеонов!",
		ice_leviathan_chest = "Сундук Ледяного левиафана!",
		boss_repeat_chest = "Малый сундук босса",
		-- First-entry events of the seas (SPEC_SYSTEMS §6.4).
		monkey_find = "Подарок обезьяны!",
		giant_oyster = "Жемчужина устрицы!",
		caravan = "Караван!",
		cave_chest = "Сундук из пещеры!",
		golden_galleon = "Золотой галеон!",
		northern_lights = "Северное сияние!",
	},
	coins = "+%s монет",
	egg = "Яйцо: %s",
	item = "Предмет: %s",
	items = "%s ×%d",
	luck = "Удача ×%d на %d мин",
	coinsBoost = "Монеты ×%d на %d мин",
	caravan = "Продажа ×%d на %d мин",
	-- The aurora counts the fleet's next departures (owner's answer 6).
	aurora = "Мутации ×%d · рейсов: %d",
	golden = "Золотой улов! Ценность ×5",
	rainbow = "Радужный улов! Ценность ×20",
}

strings.boosts = {
	luck = "Удача ×%d · %s",
	coins = "Монеты ×%d · %s",
	caravan = "Караван ×%d · %s",
	aurora = "Сияние ×%d · рейсов: %d",
	-- A server storm and its shared goal, one line (stage 4 plan, S1-S2).
	storm = "Шторм ×%d · %s · цель %d%%",
	-- The market event (stage 4 plan, M2): resource, x, time left.
	market = "Ярмарка: %s ×%d · %s",
}

strings.gates = {
	open = "Открыть",
	opened = "Открыто море: %s!",
	resourceLine = "Новый товар: %s, ценнее в 5 раз",
	-- From gate 3 the old ships keep their sea: the new one's goods come
	-- with its class (stage 3 plan, part 1, decision 2).
	resourceLineClass = "Новый товар: %s, ценнее в 5 раз — его возит %s",
	upgradesUnlocked = "На верфи открылись уровни груза и скорости",
}

strings.dock = {
	building = "Причал строится · %s",
	almost = "Причал почти готов",
	built = "Второй причал готов — вторая лодка в деле!",
}

strings.bosses = {
	-- GAME_DESIGN §6: the crab of sea 1 and the bosses of seas 2-7.
	names = {
		old_crab = "Старый краб",
		monkey_king = "Король обезьян",
		giant_moray = "Мурена-великан",
		trading_flagship = "Флагман торговой компании",
		coastal_fortress = "Береговая крепость",
		galleon_admiral = "Адмирал галеонов",
		ice_leviathan = "Ледяной левиафан",
	},
	-- Shorter forms for the goal bar, where «Победи: Флагман торговой
	-- компании» wraps to 12 px beside «В бой» on a phone (commit E,
	-- tools/play/boss_texts.lua); the others fit as they are.
	goalNames = {
		trading_flagship = "Торговый флагман",
	},
	fight = "В бой",
	power = "Сила флота %s / %s",
	-- A sea's boss: the effective power, with the boarders' damage (stage 3
	-- plan, part 5, commit 5.2) -- not the hold's bare "Сила флота".
	powerSea = "Сила в бою %s / %s",
	shortfall = "Не хватает %s силы — надень находки",
	-- A sea's boss: the path to power is the sea's eggs and merges (no Robux).
	shortfallSea = "Не хватает %s силы — яйца моря и слияния",
	appeared = "В бухте всплыл Старый краб!",
	won = "Старый краб повержен!",
	-- The bosses of seas 2-7 (names above).
	appearedSea = "Появился босс: %s",
	wonSea = "Победа: %s!",
	-- A repeat win (once a UTC day).
	wonAgain = "Победа: %s! Снова — завтра",
}

strings.merge = {
	button = "Слить %d→1",
	done = "%s: %s!", -- title, the new tier's effect (ItemView.effect)
	doneOnShip = "%s — уже на лодке!",
	-- A worn pet's merge (stage 3 plan, commit 5.3): the new tier stays worn.
	doneOnPlayer = "%s — уже с тобой!",
}

-- Goal bar texts by Onboarding goal id, and their action buttons.
strings.goals = {
	send = "Отправь лодку в море",
	claim = "Лодка вернулась — забери груз",
	at_sea = "Лодка в море · %d с",
	unloading = "Груз едет на склад",
	buy_board = "Купи доски на верфи",
	save_for_board = "Копи на доски",
	-- Short: next to its action button on a phone the bar is narrow.
	rebuild = "Перестрой %s",
	save_for_rebuild = "Копи на %s",
	save_for_rebuild_waiting = "Копи на %s · ждёт возврата",
	free_egg = "Открой бесплатное яйцо",
	equip = "Надень находку",
	gate = "Ворота: %s",
	dock_building = "Строится второй причал · %s",
	boss = "Победи Старого краба",
	-- A sea's boss, open and not yet beaten (stage 3, commit E).
	boss_sea = "Победи: %s",
	merge = "Слей 3 одинаковых в золотой",
	pity = "Гарантия легендарного",
	-- After the launch's last sea (its gate is closed): the cheapest level.
	level_cargo = "Улучши груз · %s",
	level_speed = "Улучши скорость · %s",
	-- After the last sea, while the coins don't reach a level (commit G).
	catalog = "Каталог: %s · %d%%",
	actions = {
		send = "Отправить",
		claim = "Забрать",
		open_shop = "Верфь",
		free_egg = "Открыть",
		equip = "Надеть",
		gate = "Открыть",
		fight = "В бой",
		merge = "Слить",
		open_catalog = "Каталог",
	},
}

strings.hud = {
	gateGoal = "Ворота: %s",
	testReward = "Тест награды",
	forceEvent = "След. рейс: %s",
}

return strings
