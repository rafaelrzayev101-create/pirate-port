local Testkit = require("./testkit")
local Layout = require("../src/client/UI/Layout")

local t = Testkit.new("Layout")

-- The numbers the UI passes in (src/client/UI/Theme.luau, EggWindow).
local SIZES = { edgeMargin = 12, gap = 8, coinPanelWidth = 210, playerListReserve = 180 }
local CEREMONY = { cardHeight = 264, eggCrackHeight = 200, skipHeight = 56, gap = 8, minScale = 0.8 }
local WINDOW_TOP = 12 + 56 + 8

-- Safe-area heights: a 667x375 phone under Roblox's 58 px top bar, and
-- Studio's 1437x619 viewport.
local PHONE_H, PC_H = 317, 561

local function ceremonyArea(screenHeight: number): number
	return screenHeight - WINDOW_TOP - 12
end

t:test("the toast zone starts right of the coins and leaves the player list on PC", function()
	local zone = Layout.toastZone(1437, false, 100, SIZES)
	Testkit.expectEqual(zone.left, 230)
	Testkit.expectEqual(zone.width, 1437 - 230 - 192)
	local narrow = Layout.toastZone(1000, false, 100, SIZES)
	Testkit.expectEqual(narrow.width, 578)
end)

t:test("on a touch phone the toast zone stops before the menu column", function()
	local zone = Layout.toastZone(667, true, 100, SIZES)
	Testkit.expectEqual(zone.left, 230)
	Testkit.expectEqual(zone.left + zone.width, 667 - 12 - 100 - 8)
	Testkit.expectEqual(Layout.toastZone(200, true, 100, SIZES).width, 0)
end)

-- The menu column on a touch phone: from the top margin down to the jump
-- button (its top 90 px above the bottom, then a gap): 317 - 98 - 12.
t:test("phone: four 48 px menu buttons fit above the jump button with a smaller gap; at 10 px they don't", function()
	local room = PHONE_H - (90 + 8) - 12
	Testkit.expectTrue(4 * 48 + 3 * 10 > room, "four at the full gap would fit")
	local gap = Layout.menuGap(4, 48, room, 10, 4) :: number
	Testkit.expectEqual(gap, 5)
	Testkit.expectTrue(4 * 48 + 3 * gap <= room)
	-- Studio's 667x375 emulator measured 316 px of safe area: 4 px.
	Testkit.expectEqual(Layout.menuGap(4, 48, 316 - 98 - 12, 10, 4), 4)
	-- Three keep the full gap; five don't fit even at 4 px (commit G).
	Testkit.expectEqual(Layout.menuGap(3, 48, room, 10, 4), 10)
	Testkit.expectEqual(Layout.menuGap(5, 48, room, 10, 4), nil)
	-- PC: four 64 px buttons at the full gap.
	Testkit.expectEqual(Layout.menuGap(4, 64, PC_H - 24, 10, 4), 10)
	Testkit.expectEqual(Layout.menuGap(1, 48, 40, 10, 4), nil)
end)

t:test("phone: the find card fits the area, its buttons stay at least 44 px", function()
	local area = ceremonyArea(PHONE_H)
	local layout = Layout.ceremony(area, CEREMONY)
	Testkit.expectClose(layout.scale, 229 / 264, 1e-9)
	Testkit.expectTrue(56 * layout.scale >= 44, "buttons below 44 px")
	-- The card's top and bottom, on screen, inside the area.
	local top = (layout.cardCenter - CEREMONY.cardHeight / 2) * layout.scale
	local bottom = (layout.cardCenter + CEREMONY.cardHeight / 2) * layout.scale
	Testkit.expectTrue(top >= -1e-9, "card above the area")
	Testkit.expectTrue(bottom <= area + 1e-9, "card below the area")
end)

t:test("phone: the cracking egg and 'Пропустить' fit and do not overlap", function()
	local layout = Layout.ceremony(ceremonyArea(PHONE_H), CEREMONY)
	local eggTop = layout.eggCenter - CEREMONY.eggCrackHeight / 2
	local eggBottom = layout.eggCenter + CEREMONY.eggCrackHeight / 2
	Testkit.expectTrue(eggTop >= 0, "egg above the area")
	Testkit.expectTrue(eggBottom <= layout.skipTop, "egg over the skip button")
	Testkit.expectTrue(layout.skipTop + CEREMONY.skipHeight <= layout.height, "skip below the area")
end)

t:test("PC: full scale, the card centred in the area", function()
	local area = ceremonyArea(PC_H)
	local layout = Layout.ceremony(area, CEREMONY)
	Testkit.expectEqual(layout.scale, 1)
	Testkit.expectEqual(layout.cardCenter, area / 2)
	Testkit.expectClose(layout.eggCenter, area * 0.45, 1e-9)
end)

t:test("a screen too short even at minScale holds the card at the area's top", function()
	local layout = Layout.ceremony(150, CEREMONY)
	Testkit.expectEqual(layout.scale, 0.8)
	Testkit.expectEqual(layout.cardCenter, CEREMONY.cardHeight / 2)
end)

t:test("the chest card shrinks only when the window area is too small", function()
	Testkit.expectClose(Layout.chestScale(600, 163, 360, 180), 163 / 180, 1e-9)
	Testkit.expectEqual(Layout.chestScale(600, 185, 360, 180), 1)
	Testkit.expectEqual(Layout.chestScale(1437, PC_H - 76 - 78, 360, 180), 1)
	Testkit.expectClose(Layout.chestScale(300, 400, 360, 180), 300 / 360, 1e-9)
end)

return t
