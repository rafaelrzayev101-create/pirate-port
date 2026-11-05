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

strings.hud = {
	gateGoal = "Ворота: %s",
	testReward = "Тест награды",
}

return strings
