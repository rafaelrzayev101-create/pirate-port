-- Shared look for the code-built UI.

local Theme = {}

Theme.font = Enum.Font.FredokaOne
Theme.fontBody = Enum.Font.GothamMedium

Theme.panel = Color3.fromRGB(22, 32, 50)
Theme.panelTransparency = 0.15
Theme.panelLight = Color3.fromRGB(40, 56, 84)
Theme.text = Color3.fromRGB(255, 255, 255)
Theme.textDim = Color3.fromRGB(190, 200, 215)
Theme.gold = Color3.fromRGB(255, 204, 64)
Theme.goldDark = Color3.fromRGB(196, 140, 30)
Theme.green = Color3.fromRGB(76, 196, 104)
Theme.blue = Color3.fromRGB(58, 138, 228)
Theme.red = Color3.fromRGB(214, 72, 60)
Theme.disabled = Color3.fromRGB(90, 96, 110)

-- SPEC_ENGAGEMENT §6.1.
Theme.rarity = {
	common = Color3.fromRGB(170, 174, 180),
	uncommon = Color3.fromRGB(86, 200, 96),
	rare = Color3.fromRGB(64, 140, 240),
	epic = Color3.fromRGB(168, 84, 230),
	legendary = Color3.fromRGB(255, 150, 40),
	mythic = Color3.fromRGB(230, 50, 60),
	secret = Color3.fromRGB(255, 255, 255),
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
Theme.coinPanelHeight = 56
Theme.goalBarHeight = 58
-- Windows sit between the top HUD row (coins) and the goal bar, so the
-- goal bar stays visible while a window is open.
Theme.windowTop = Theme.edgeMargin + Theme.coinPanelHeight + Theme.gap
Theme.windowBottom = Theme.edgeMargin + Theme.goalBarHeight + Theme.gap
-- Roblox's touch jump button (PlayerModule TouchJump): on screens whose
-- short side is at most 500 px it starts 90 px above the bottom, else
-- 210 px. The menu column sits above it on touch devices.
Theme.touchJump = { smallScreenMax = 500, smallTop = 90, bigTop = 210 }

-- ScreenGui stacking: HUD, windows, overlay, then the Studio panel.
-- Ceremonies, flashes and floating numbers draw above windows.
Theme.displayOrder = { hud = 10, windows = 20, overlay = 30, dev = 100 }

return Theme
