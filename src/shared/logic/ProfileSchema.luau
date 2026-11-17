-- Player profile schema (SPEC_SYSTEMS §3): the version 1 template, the
-- migration chain and reconciliation of missing fields. No Roblox API;
-- PlayerData calls migrate() on every loaded profile before use.
--
-- Changing the schema means bumping VERSION and adding MIGRATIONS[n], which
-- upgrades a version-n profile to n+1 in place. Fields that only gain a
-- default can rely on reconcile() instead of a migration.

local ProfileSchema = {}

ProfileSchema.VERSION = 14

export type Variant = "normal" | "gold" | "rainbow"
export type EquippedItem = { id: string, variant: Variant }
export type Voyage = {
	seaId: number,
	departedAt: number, -- os.time() at departure
	duration: number, -- seconds
	cargo: number, -- units still on board
	event: string, -- departure roll (SPEC_SYSTEMS §6.3)
	unloadStarted: boolean?,
}
export type Ship = {
	class: string,
	equipped: { [string]: EquippedItem },
	crew: { EquippedItem },
	voyage: Voyage?,
}
export type Profile = {
	version: number,
	coins: number,
	coinRemainder: number,
	totalEarned: number,
	rebirths: number,
	seaUnlocked: number,
	docks: number,
	ships: { [string]: Ship },
	upgrades: { [string]: { cargo: number, speed: number } },
	inventory: { [string]: { normal: number, gold: number, rainbow: number } },
	catalog: { [string]: { normal: boolean, gold: boolean, rainbow: boolean } },
	-- The book's rows not shown yet ("<itemId>.<variant>", a mutation's
	-- "mutation:<resourceId>.<variant>"), and the resources' mutations seen
	-- (v10, stage 3 plan, commit G).
	catalogNew: { [string]: boolean },
	mutationCatalog: { [string]: { gold: boolean, rainbow: boolean } },
	-- The book's cosmetics by sea ("<n>" -> true): flags, figureheads,
	-- titles (v11, commit H); the master's flags, titles, figureheads and
	-- the secret titles (v13, commit J); no power, cargo or speed.
	cosmetics: { [string]: { [string]: boolean } },
	-- A sea's secret find for the hall of fame (v13, commit J): the first
	-- row found, at the first check after it.
	catalogSecrets: { [string]: { itemId: string, variant: string, at: number } },
	-- The server's storms (v14, stage 4 plan, S2): os.time() of the start
	-- of the storm whose shared goal gave this player's last egg -- a
	-- storm on another server starting sooner than the storms' interval
	-- after it gives none (changing servers mid-storm).
	storms: { lastEggStormAt: number },
	warehouse: { [string]: { units: number, goldUnits: number, rainbowUnits: number } },
	market: { [string]: { S: number, at: number } },
	pity: { [string]: number },
	chestPity: number,
	-- Timed boosts carry expiresAt; the aurora counts departures instead.
	boosts: { [string]: { mult: number, expiresAt: number?, departuresLeft: number? } },
	shipyard: { boardsBought: number, enginesBought: number },
	pets: { equipped: { [string]: EquippedItem } },
	tavern: { window: number, offers: { { itemId: string, bought: boolean } } },
	bosses: { [string]: "available" | "defeated" },
	bossDays: { [string]: number },
	rewards: { [string]: "ready" | "claimed" },
	daily: { [string]: any },
	season: { [string]: any },
	offers: { [string]: any },
	purchases: { receipts: { string }, passes: { [string]: boolean } },
	flags: { onboardingStep: number, ftueBoostEnded: boolean, reachedMin15: boolean },
	settings: {
		reduceFlash: boolean,
		noChatAnnouncements: boolean,
		musicVolume: number,
		sfxVolume: number,
		autoSell: { common: boolean, uncommon: boolean },
	},
	stats: {
		eggsOpened: number,
		voyages: number,
		merges: number,
		sales: number,
		playSeconds: number,
		lastLeftAt: number, -- os.time() of the last leave; 0 = never left yet
		seaEnteredAt: { [string]: number }, -- play seconds at each gate, "s<n>"
	},
}

ProfileSchema.FIRST_SHIP_ID = "ship_1"
ProfileSchema.FIRST_SHIP_CLASS = "boat"

-- A fresh new-player profile. Every call returns new tables.
function ProfileSchema.template(): Profile
	return {
		version = ProfileSchema.VERSION,
		coins = 0,
		coinRemainder = 0,
		totalEarned = 0,
		rebirths = 0,
		seaUnlocked = 1,
		docks = 1,
		ships = {
			[ProfileSchema.FIRST_SHIP_ID] = {
				class = ProfileSchema.FIRST_SHIP_CLASS,
				equipped = {},
				crew = {},
			},
		},
		-- Cargo/speed levels belong to the ship class and apply to all of
		-- its ships (GAME_DESIGN §13).
		upgrades = { [ProfileSchema.FIRST_SHIP_CLASS] = { cargo = 0, speed = 0 } },
		inventory = {},
		catalog = {},
		warehouse = {},
		-- The player's own market supply for resources whose sea has
		-- marketScope "player" (SPEC_SYSTEMS §7): S and the os.time() it
		-- was last decayed to. Saved, so a rejoin or another server keeps it.
		market = {},
		pity = {},
		chestPity = 0,
		-- Timed boosts by os.time(). caravan (sea 4's first-entry event)
		-- multiplies sales. aurora (sea 7's) multiplies the voyage mutation
		-- chances of the fleet's next departuresLeft departures
		-- (SPEC_SYSTEMS §6.3; owner's answer 6). Each is its own kind, so one
		-- never stretches another (stage 3 plan, part 3, decision 2).
		boosts = {
			luck = { mult = 1, expiresAt = 0 },
			coins = { mult = 1, expiresAt = 0 },
			caravan = { mult = 1, expiresAt = 0 },
			aurora = { mult = 1, departuresLeft = 0 },
		},
		-- Boards and engines bought at the shipyard; capped by the fleet's
		-- hull and engine slots regardless of slot state (SPEC_SYSTEMS §9).
		-- enginesBought (commit 5.6b) reaches older profiles by reconcile.
		shipyard = { boardsBought = 0, enginesBought = 0 },
		-- Pets worn by the player (commit 5.3): "pet_<n>" -> { id, variant };
		-- slots open with gates 3, 6, 9 (config.pets.slotsFromSea).
		pets = { equipped = {} },
		-- The tavern (commit 5.4): the window its offers belong to
		-- (floor(os.time() / config.tavern.refreshSeconds)) and the offers.
		tavern = { window = 0, offers = {} },
		catalogNew = {},
		mutationCatalog = {},
		cosmetics = {
			flags = {},
			figureheads = {},
			titles = {},
			masterFlags = {},
			masterTitles = {},
			masterFigureheads = {},
			secretTitles = {},
		},
		catalogSecrets = {},
		storms = { lastEggStormAt = 0 },
		bosses = {},
		-- The UTC day of each sea boss's last win (Boss.dayOf): one repeat a
		-- day (owner's answer 7).
		bossDays = {},
		-- Scripted one-off rewards: absent -> "ready" -> "claimed".
		rewards = {},
		daily = { dayKey = 0, playSeconds = 0, claimedGifts = {}, loginStreak = 0, lastLoginDay = 0, quests = {} },
		season = { id = 0, xp = 0, claimedFree = {}, claimedPremium = {} },
		offers = { firstJoinAt = 0, starterShown = false, lastModalAt = 0, shown = {} },
		purchases = { receipts = {}, passes = {} },
		-- reachedMin15: funnel step 12 logged (commit G).
		flags = { onboardingStep = 0, ftueBoostEnded = false, reachedMin15 = false },
		-- autoSell: the "sell commons / uncommons" checkboxes (stage 3
		-- plan, part 4, decision 2).
		-- noChatAnnouncements: «Без объявлений в чате» (SPEC_ENGAGEMENT
		-- §6.6; v13, commit J; its window comes with stage 6).
		settings = {
			reduceFlash = false,
			noChatAnnouncements = false,
			musicVolume = 0.5,
			sfxVolume = 0.8,
			autoSell = { common = false, uncommon = false },
		},
		-- seaEnteredAt: play seconds at each gate ("s<n>"), when its sea's
		-- boss opens from (Boss.openAt).
		stats = {
			eggsOpened = 0,
			voyages = 0,
			merges = 0,
			sales = 0,
			playSeconds = 0,
			lastLeftAt = 0,
			seaEnteredAt = {},
		},
	}
end

-- Fills every key the template has and `data` lacks, recursing into
-- nested tables. Never overwrites or removes an existing value, so
-- reconciling twice is the same as once.
function ProfileSchema.reconcile(data: { [any]: any }, template: { [any]: any })
	for key, defaultValue in template do
		local current = data[key]
		if current == nil then
			data[key] = if type(defaultValue) == "table" then ProfileSchema.deepCopy(defaultValue) else defaultValue
		elseif type(current) == "table" and type(defaultValue) == "table" then
			ProfileSchema.reconcile(current, defaultValue)
		end
	end
end

function ProfileSchema.deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, inner in value :: any do
		copy[key] = ProfileSchema.deepCopy(inner)
	end
	return copy :: any
end

-- MIGRATIONS[n] upgrades a version-n profile to version n+1 in place.
ProfileSchema.MIGRATIONS = {
	-- v2 (stage 2½): stats.lastLeftAt, the time of the last leave, for the
	-- "while you were away" screen. Unknown for older profiles: 0, which
	-- means "show no away screen".
	[1] = function(data: { [string]: any })
		data.stats = data.stats or {}
		data.stats.lastLeftAt = data.stats.lastLeftAt or 0
	end,
	-- v3 (stage 2, edit 10): market, the player's own supply of fish (sea 1
	-- has marketScope "player"). Older profiles start on an empty market.
	[2] = function(data: { [string]: any })
		data.market = data.market or {}
	end,
	-- v4 (stage 3, part 3): the caravan and aurora boosts of the seas'
	-- first-entry events, idle. Profiles already past gates get no
	-- first-entry events (development profiles only, before launch).
	[3] = function(data: { [string]: any })
		data.boosts = data.boosts or {}
		data.boosts.caravan = data.boosts.caravan or { mult = 1, expiresAt = 0 }
		data.boosts.aurora = data.boosts.aurora or { mult = 1, expiresAt = 0 }
	end,
	-- v5 (stage 3, part 4): settings.autoSell, both checkboxes off.
	[4] = function(data: { [string]: any })
		data.settings = data.settings or {}
		data.settings.autoSell = data.settings.autoSell or { common = false, uncommon = false }
	end,
	-- v6 (stage 3, commit B): the aurora counts the fleet's next departures
	-- instead of minutes (owner's answer 6). No game sea granted a timed
	-- aurora before, so it starts idle.
	[5] = function(data: { [string]: any })
		data.boosts = data.boosts or {}
		data.boosts.aurora = { mult = 1, departuresLeft = 0 }
	end,
	-- v7 (stage 3, commit E): the bosses of seas 2-7. Each open sea past
	-- the first counts as entered now, so its boss opens T(n) of play from
	-- here; no win days yet.
	[6] = function(data: { [string]: any })
		data.stats = data.stats or {}
		data.stats.seaEnteredAt = data.stats.seaEnteredAt or {}
		for seaId = 2, data.seaUnlocked or 1 do
			local key = `s{seaId}`
			data.stats.seaEnteredAt[key] = data.stats.seaEnteredAt[key] or (data.stats.playSeconds or 0)
		end
		data.bossDays = data.bossDays or {}
	end,
	-- v8 (stage 3 plan, commit 5.3): the pets the player wears, by slot
	-- ("pet_<n>" -> { id, variant }); none yet.
	[7] = function(data: { [string]: any })
		data.pets = data.pets or { equipped = {} }
	end,
	-- v9 (stage 3 plan, commit 5.4): the tavern's window and its offers
	-- ({ itemId, bought }); none until the first window it sees.
	[8] = function(data: { [string]: any })
		data.tavern = data.tavern or { window = 0, offers = {} }
	end,
	-- v10 (stage 3 plan, commit G): the book's "NEW" rows and the mutations
	-- seen; nothing new yet (the start marks come with every load,
	-- Catalog.startMarks).
	[9] = function(data: { [string]: any })
		data.catalogNew = data.catalogNew or {}
		data.mutationCatalog = data.mutationCatalog or {}
	end,
	-- v11 (stage 3 plan, commit H): the book's cosmetics, none yet (the
	-- thresholds reached before are paid at the first check after load).
	[10] = function(data: { [string]: any })
		data.cosmetics = data.cosmetics or { flags = {}, figureheads = {}, titles = {} }
	end,
	-- v12 (stage 3 plan, commit I, reading 3): the first threshold went
	-- from 25% to 30% and the cosmetics to 50 / 75 / 100% (flag, title,
	-- figurehead). A claimed catalog_s<n>_25 stays paid as catalog_s<n>_30;
	-- every claimed key gets its threshold's cosmetic, nothing is taken
	-- away. The layout is written here: a migration doesn't read config.
	[11] = function(data: { [string]: any })
		data.rewards = data.rewards or {}
		data.cosmetics = data.cosmetics or { flags = {}, figureheads = {}, titles = {} }
		for key, state in table.clone(data.rewards) do
			local seaText = string.match(key, "^catalog_s(%d+)_25$")
			if seaText ~= nil and state == "claimed" then
				data.rewards[key] = nil
				data.rewards[`catalog_s{seaText}_30`] = "claimed"
			end
		end
		local layout = { ["50"] = "flags", ["75"] = "titles", ["100"] = "figureheads" }
		for key, state in data.rewards do
			local seaText, pctText = string.match(key, "^catalog_s(%d+)_(%d+)$")
			local list = if pctText ~= nil then layout[pctText] else nil
			if list ~= nil and state == "claimed" then
				data.cosmetics[list] = data.cosmetics[list] or {}
				data.cosmetics[list][seaText] = true
			end
		end
	end,
	-- v13 (stage 3 plan, commit J): the «Мастер коллекции» cosmetics and
	-- the secret titles, none yet; the secret finds' records; the chat's
	-- announcements on. The track's thresholds reached before are granted
	-- at the first check after load.
	[12] = function(data: { [string]: any })
		data.cosmetics = data.cosmetics or {}
		for _, list in { "masterFlags", "masterTitles", "masterFigureheads", "secretTitles" } do
			data.cosmetics[list] = data.cosmetics[list] or {}
		end
		data.catalogSecrets = data.catalogSecrets or {}
		data.settings = data.settings or {}
		if data.settings.noChatAnnouncements == nil then
			data.settings.noChatAnnouncements = false
		end
	end,
	-- v14 (stage 4 plan, S2): no storm egg yet.
	[13] = function(data: { [string]: any })
		data.storms = data.storms or { lastEggStormAt = 0 }
	end,
} :: { [number]: (data: { [string]: any }) -> () }

-- Upgrades `data` to `targetVersion` through `migrations`, then reconciles
-- it against the template. Returns (true, data) or (false, reason) for a
-- profile written by a newer game version: such a profile must not be
-- loaded, or this server would save it back with fields it doesn't know.
-- `migrations`/`targetVersion` default to the live ones; tests pass their
-- own to exercise a real chain.
function ProfileSchema.migrate(
	data: { [string]: any },
	migrations: { [number]: (data: { [string]: any }) -> () }?,
	targetVersion: number?
): (boolean, any)
	local chain = migrations or ProfileSchema.MIGRATIONS
	local target = targetVersion or ProfileSchema.VERSION
	local version = data.version
	if type(version) ~= "number" or version % 1 ~= 0 or version < 1 then
		return false, "profile has no valid version"
	end
	if version > target then
		return false, `profile version {version} is newer than this server ({target})`
	end
	while version < target do
		local step = chain[version]
		if step == nil then
			return false, `no migration from version {version}`
		end
		step(data)
		version += 1
		data.version = version
	end
	ProfileSchema.reconcile(data, ProfileSchema.template())
	data.version = target
	return true, data
end

return ProfileSchema
