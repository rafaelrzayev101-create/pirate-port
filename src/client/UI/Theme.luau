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

return Theme
