-- The interface's look in one place: every colour, font, size, margin and
-- layer the code-built UI uses (a test keeps colours and fonts out of the
-- other UI modules). Icon ids come from src/shared/data/icons.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local icons = require(ReplicatedStorage:WaitForChild("Shared").data.icons)

local Theme = {}

Theme.font = Enum.Font.FredokaOne
Theme.fontBody = Enum.Font.GothamMedium
Theme.fontBold = Enum.Font.GothamBold

Theme.panel = Color3.fromRGB(22, 32, 50)
Theme.panelTransparency = 0.15
Theme.panelLight = Color3.fromRGB(40, 56, 84)
Theme.text = Color3.fromRGB(255, 255, 255)
Theme.textDim = Color3.fromRGB(190, 200, 215)
-- Gold and the golden variant's gradient (docs/STYLE.md, the owner's
-- style sheet; stage 4 plan, L1): gold to dark gold with a shine.
Theme.gold = Color3.fromHex("#FFC83D")
Theme.goldDark = Color3.fromHex("#C98A1B")
Theme.goldShine = Color3.fromHex("#FFF2B0")
-- Top to bottom on an item's name (UIGradient, Rotation 90): the shine's
-- places are mine (docs/STYLE.md).
Theme.goldGradient = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.gold),
	ColorSequenceKeypoint.new(0.3, Theme.goldShine),
	ColorSequenceKeypoint.new(0.45, Theme.gold),
	ColorSequenceKeypoint.new(1, Theme.goldDark),
})
Theme.green = Color3.fromRGB(76, 196, 104)
Theme.blue = Color3.fromRGB(58, 138, 228)
Theme.red = Color3.fromRGB(214, 72, 60)
-- The warehouse's price arrows (stage 4 plan, M1): up is good for the
-- seller, down -- a crowded market.
Theme.priceUp = Theme.green
Theme.priceDown = Theme.red
Theme.disabled = Color3.fromRGB(90, 96, 110)
Theme.white = Color3.fromRGB(255, 255, 255)
Theme.black = Color3.fromRGB(0, 0, 0)
-- Dark text on gold buttons.
Theme.textOnGold = Color3.fromRGB(40, 30, 0)
-- Progress-bar tracks.
Theme.track = Color3.fromRGB(10, 14, 24)
-- Crates on the conveyor (gold and rainbow batches use gold / epic).
Theme.crate = Color3.fromRGB(150, 104, 62)
-- Eggs in the shop and the opening ceremony (gold eggs use Theme.gold).
Theme.egg = {
	basic = Color3.fromRGB(246, 238, 220),
	silver = Color3.fromRGB(200, 205, 215),
	stroke = Color3.fromRGB(120, 100, 80),
}
-- Chest cards.
Theme.chests = {
	wooden_chest = Color3.fromRGB(150, 104, 62),
	silver_chest = Color3.fromRGB(200, 205, 215),
	gold_chest = Theme.gold,
	cursed_chest = Color3.fromRGB(120, 60, 160),
	old_crab_chest = Color3.fromRGB(220, 90, 60),
	-- First-entry events of the seas.
	monkey_find = Color3.fromRGB(240, 200, 60),
	giant_oyster = Color3.fromRGB(235, 225, 245),
	caravan = Color3.fromRGB(230, 150, 60),
	cave_chest = Color3.fromRGB(170, 150, 130),
	golden_galleon = Color3.fromRGB(245, 195, 70),
	northern_lights = Color3.fromRGB(120, 225, 200),
}
-- Shipyard card swatches: board, cargo level, speed level.
Theme.shipyard = {
	board = Color3.fromRGB(176, 128, 82),
	cargo = Color3.fromRGB(150, 105, 62),
	speed = Color3.fromRGB(240, 234, 214),
}
-- The Studio-only dev panel.
Theme.dev = {
	bar = Color3.fromRGB(30, 30, 30),
	reset = Color3.fromRGB(170, 50, 50),
	force = Color3.fromRGB(110, 80, 40),
	test = Color3.fromRGB(60, 110, 60),
}
-- Colours of 3D things the client builds (the Old Crab, cannon blasts).
Theme.world = {
	crabShell = Color3.fromRGB(214, 92, 52),
	-- The bosses of seas 2-7 (BossView): body colour and size in studs.
	bosses = {
		monkey_king = { color = Color3.fromRGB(150, 100, 55), size = 9 },
		giant_moray = { color = Color3.fromRGB(70, 120, 90), size = 10 },
		trading_flagship = { color = Color3.fromRGB(120, 90, 160), size = 11 },
		coastal_fortress = { color = Color3.fromRGB(130, 130, 125), size = 12 },
		galleon_admiral = { color = Color3.fromRGB(220, 180, 60), size = 13 },
		ice_leviathan = { color = Color3.fromRGB(150, 210, 235), size = 14 },
	},
	eye = Color3.fromRGB(255, 255, 255),
	pupil = Color3.fromRGB(0, 0, 0),
	blast = Color3.fromRGB(255, 200, 90),
}

-- Icon image ids ("" = none yet).
Theme.icons = icons
Theme.iconSize = 28

-- SPEC_ENGAGEMENT §6.1 names them, docs/STYLE.md gives the numbers. The
-- secret rarity is rainbow (§6.1): its names turn round the hues
-- (ItemView.paintVariant); this white is the fallback where nothing turns.
Theme.rarity = {
	common = Color3.fromHex("#9AA3AD"),
	uncommon = Color3.fromHex("#3ED36A"),
	rare = Color3.fromHex("#3D8BFF"),
	epic = Color3.fromHex("#A45CFF"),
	legendary = Color3.fromHex("#FF8A1F"),
	mythic = Color3.fromHex("#FF4046"),
	secret = Color3.fromHex("#FFFFFF"),
}

-- Smallest tap target on phones, in pixels (SPEC_ENGAGEMENT §6.6).
Theme.minTouch = 44

-- Layout. Every ScreenGui uses the core-UI safe area, so these offsets are
-- measured from its edges (SPEC_ENGAGEMENT §6.6).
Theme.edgeMargin = 12
Theme.gap = 8
Theme.menuTextSize = 20
Theme.menuButtonHeight = 64
Theme.menuButtonHeightTouch = 48 -- still above the 44 px minimum
Theme.menuButtonPadding = 10
Theme.menuGap = 10
-- The smallest gap, when the column would not fit above a phone's jump
-- button (Layout.menuGap).
Theme.menuGapMin = 4
Theme.coinPanelHeight = 56
-- The left column (coins, warehouse) is this wide.
Theme.coinPanelWidth = 210
Theme.goalBarHeight = 58
-- Windows sit between the top HUD row (coins) and the goal bar, so the
-- goal bar stays visible while a window is open.
Theme.windowTop = Theme.edgeMargin + Theme.coinPanelHeight + Theme.gap
Theme.windowBottom = Theme.edgeMargin + Theme.goalBarHeight + Theme.gap
-- Toasts (Juice.toast) have their own zone: the top row right of the coin
-- panel, above windowTop, where windows and ceremony cards start -- so a
-- toast never covers a window or a card (Layout.toastZone). The left
-- column holds the warehouse and the boosts; coin numbers fall there.
Theme.toastZone =
	{ top = Theme.edgeMargin, height = Theme.coinPanelHeight, maxWidth = 560, minTextSize = 14, maxTextSize = 26 }
-- Roblox's player list (CoreGui, top right on PC, about 165 px wide in
-- Studio) is drawn over every ScreenGui; the toast zone stops before it.
Theme.playerListReserve = 180
-- The Studio test panel: a column at the bottom left, above the goal bar,
-- folded into a 44 px "Dev" button when it does not fit (phones).
Theme.devPanel = { buttonHeight = 40, statusHeight = 48 }
-- Roblox's touch jump button (PlayerModule TouchJump): on screens whose
-- short side is at most 500 px it starts 90 px above the bottom, else
-- 210 px. The menu column sits above it on touch devices.
Theme.touchJump = { smallScreenMax = 500, smallTop = 90, bigTop = 210 }

-- ScreenGui stacking: the Studio panel under everything, then HUD,
-- windows, overlay. Ceremonies, flashes, floating numbers and toasts draw
-- above windows; the test panel never covers the game's own UI.
Theme.displayOrder = { dev = 5, hud = 10, windows = 20, overlay = 30 }
-- Order inside the overlay: chest card, egg ceremony, flash, toasts. Coin
-- numbers ("popups") use the same order value on the HUD layer, under
-- windows.
Theme.zIndex = { chest = 30, egg = 40, flash = 50, popups = 60, toast = 70 }
-- Inner padding of HUD buttons (left/right and top/bottom).
Theme.buttonPadding = { x = 8, y = 4 }

-- Pets that follow their player (stage 3 plan, commit 5.3): a species'
-- body colour by its sea (parrot, monkey, crab, turtle, seahorse), the
-- nameless seas' grey, the gold finish and the eyes.
Theme.pet = {
	bySea = {
		[3] = Color3.fromRGB(46, 176, 84),
		[4] = Color3.fromRGB(150, 98, 56),
		[5] = Color3.fromRGB(222, 86, 52),
		[6] = Color3.fromRGB(70, 140, 90),
		[7] = Color3.fromRGB(240, 196, 70),
	},
	other = Color3.fromRGB(150, 150, 160),
	-- The species' second colour: beak, face and ears, claws, head, snout.
	accentBySea = {
		[3] = Color3.fromRGB(250, 160, 40),
		[4] = Color3.fromRGB(226, 190, 150),
		[5] = Color3.fromRGB(170, 50, 36),
		[6] = Color3.fromRGB(140, 190, 120),
		[7] = Color3.fromRGB(250, 140, 50),
	},
	-- One gold (docs/STYLE.md): the gold variant's base.
	gold = Theme.gold,
	eye = Color3.fromRGB(20, 20, 26),
}

-- The rainbow variant (docs/STYLE.md): one round of the hues in
-- rainbowPeriod seconds (the sheet: 3-4) at rainbowSaturation. Rainbow
-- pets, the book's rainbow cosmetics and rainbow or secret names turn so.
Theme.rainbowPeriod = 3.5
Theme.rainbowSaturation = 0.75

-- The rainbow colour at `phase` (0..1 goes round the hues once).
function Theme.rainbowAt(phase: number): Color3
	return Color3.fromHSV(phase % 1, Theme.rainbowSaturation, 1)
end

return Theme
