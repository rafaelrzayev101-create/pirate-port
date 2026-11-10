-- Layout arithmetic for the overlay, with no Roblox API, so Lune tests can
-- check phone and PC sizes without an emulator (tests/layout.spec.luau).
-- Every size is in GUI pixels inside the core-UI safe area.

local Layout = {}

export type Sizes = {
	edgeMargin: number,
	gap: number,
	coinPanelWidth: number,
	playerListReserve: number,
}

-- The toast zone: the top row from the coin panel's right edge to the
-- right edge of the screen, leaving room for Roblox's player list on PC or
-- for the menu column on a touch screen (its top can reach the top row on
-- short phones).
function Layout.toastZone(screenWidth: number, touch: boolean, menuWidth: number, sizes: Sizes)
	local left = sizes.edgeMargin + sizes.coinPanelWidth + sizes.gap
	local right = sizes.edgeMargin + (if touch then menuWidth + sizes.gap else sizes.playerListReserve)
	return { left = left, width = math.max(0, screenWidth - left - right) }
end

-- The gap between the menu column's buttons (stage 3 commit 5.3's Play
-- check): `count` buttons of `height` in `room` pixels, the gap shrunk from
-- `gap` toward `minGap` when they don't fit with it. Nil when they don't
-- fit even at `minGap`.
function Layout.menuGap(count: number, height: number, room: number, gap: number, minGap: number): number?
	if count <= 1 then
		return if count * height <= room then gap else nil
	end
	local fit = math.floor((room - count * height) / (count - 1))
	if fit < minGap then
		return nil
	end
	return math.min(gap, fit)
end

export type CeremonySizes = {
	cardHeight: number,
	eggCrackHeight: number,
	skipHeight: number,
	gap: number,
	minScale: number,
}

-- The egg ceremony inside its area (below windowTop, down to the bottom
-- edge). One scale for the card, the egg and "Пропустить": the card fits
-- the area, but never below minScale, so 56 px buttons stay at least 44 px.
-- In the content's own (unscaled) units: the card centred when it fits,
-- else held at the top; the cracking egg above "Пропустить" (at the
-- bottom), never overlapping it.
function Layout.ceremony(areaHeight: number, sizes: CeremonySizes)
	local scale = math.clamp(areaHeight / sizes.cardHeight, sizes.minScale, 1)
	local height = areaHeight / scale
	local eggHalf = sizes.eggCrackHeight / 2
	local skipTop = height - sizes.gap - sizes.skipHeight
	local eggCenter = math.clamp(height * 0.45, eggHalf, math.max(eggHalf, skipTop - sizes.gap - eggHalf))
	return {
		scale = scale,
		height = height,
		cardCenter = math.max(sizes.cardHeight / 2, height / 2),
		eggCenter = eggCenter,
		skipTop = skipTop,
	}
end

-- The chest card's scale: full size if it fits the window area, else the
-- largest that does.
function Layout.chestScale(areaWidth: number, areaHeight: number, cardWidth: number, cardHeight: number): number
	return math.min(1, areaHeight / cardHeight, areaWidth / cardWidth)
end

return Layout
