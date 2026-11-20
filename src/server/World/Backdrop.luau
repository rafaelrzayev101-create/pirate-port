-- The harbour's backdrop (stage 4 plan, part 12, K1; docs/STYLE.md,
-- «Композиция»): the harbour is a bay -- behind the town hills and
-- mountains in haze, on the water a cape and distant islands; the next
-- sea's gate on the horizon is PortBuilder's closed gate (z = 700, the
-- bay's mouth). Terrain
-- only, no models (owner, 2026-11-20: "задник из Terrain и деталей").
--
-- Kept clear (docs/WORLD_SLOTS.md):
--   - the boats' way from the docks to SeaExit (z = 260) and on: |x| <= 320,
--     z 8 .. 330;
--   - the regatta pier at x = 370, z 0 .. 50, and the water round it;
--   - the town's flat land to z = FLAT_UNTIL_Z and the lane behind the
--     plots (z = -55): every hill starts behind it.
-- The land's fill top is PortBuilder's (-2: smooth terrain's surface then
-- lies about y = 0).

local Style = require(script.Parent.Style)

local Backdrop = {}

Backdrop.FLAT_UNTIL_Z = -170
-- How far the open sea and the side land reach (the horizon is hazy well
-- before it).
Backdrop.SEA_HALF_WIDTH = 1400
Backdrop.SEA_FAR_Z = 1400

local MATERIAL = Enum.Material

-- A rounded hill: a ball of `material` sunk so its top stands `height`
-- over the ground, with a cap of `top` over most of it (grass on rock:
-- the rock shows on the flanks, as cliffs).
local function hill(terrain: Terrain, x: number, z: number, radius: number, height: number, material, top)
	local center = Vector3.new(x, height - radius, z)
	terrain:FillBall(center, radius, material)
	if top ~= nil then
		terrain:FillBall(center + Vector3.new(0, radius * 0.18, 0), radius * 0.86, top)
	end
end

-- The far mountains: a chain of overlapping rounded peaks (x, z, radius,
-- height), their own stone (Limestone, a muted blue-grey: the haze on
-- stone far off).
local MOUNTAINS = {
	{ -1150, -620, 110, 120 },
	{ -1020, -660, 140, 175 },
	{ -880, -700, 120, 150 },
	{ -720, -660, 130, 160 },
	{ -560, -720, 160, 225 },
	{ -400, -680, 120, 150 },
	{ -240, -740, 150, 205 },
	{ -80, -700, 120, 160 },
	{ 80, -760, 170, 245 },
	{ 250, -720, 130, 180 },
	{ 420, -680, 140, 195 },
	{ 590, -740, 160, 225 },
	{ 760, -700, 130, 170 },
	{ 920, -660, 120, 150 },
	{ 1080, -640, 110, 130 },
}

-- The sea to the horizon and its floor; then the land the town and the
-- hills stand on. Called before the shore's sand strip and the plots'
-- land, which it must not cover.
function Backdrop.sea(terrain: Terrain, waterLevel: number)
	local width, far = Backdrop.SEA_HALF_WIDTH * 2, Backdrop.SEA_FAR_Z
	terrain:FillBlock(CFrame.new(0, waterLevel - 14, far / 2), Vector3.new(width, 28, far), MATERIAL.Water)
	terrain:FillBlock(CFrame.new(0, waterLevel - 34, far / 2), Vector3.new(width, 12, far), MATERIAL.Sand)
end

-- The land behind the shore, the bay's arms and the cape, the hills, the
-- mountains and the islands.
function Backdrop.land(terrain: Terrain, landFillTop: number, portHalfWidth: number)
	local half = Backdrop.SEA_HALF_WIDTH
	-- The land behind the shore, the full width: the town's flat land to
	-- FLAT_UNTIL_Z and on under the hills.
	terrain:FillBlock(CFrame.new(0, landFillTop - 6, -400), Vector3.new(half * 2, 12, 800), MATERIAL.Grass)
	-- The beach on past the port's own strip, both sides.
	for _, side in { -1, 1 } do
		local width = half - portHalfWidth
		terrain:FillBlock(
			CFrame.new(side * (portHalfWidth + width / 2), landFillTop - 5, 3),
			Vector3.new(width, 10, 6),
			MATERIAL.Sand
		)
	end
	-- The bay's arms: low green land curving out to sea on both sides,
	-- rock showing at the water. The west arm ends in the cape.
	local arms = {
		-- x, z, radius, height
		{ -520, 40, 90, 10 },
		{ -560, 130, 80, 16 },
		{ -590, 220, 70, 24 },
		{ -610, 300, 60, 32 },
		{ -620, 370, 46, 38 },
		{ 540, 50, 90, 8 },
		{ 580, 140, 75, 12 },
		{ 610, 220, 55, 16 },
	}
	for _, spot in arms do
		hill(terrain, spot[1], spot[2], spot[3], spot[4], MATERIAL.Rock, MATERIAL.Grass)
	end
	-- The cape's head: bare rock at the tip.
	hill(terrain, -625, 425, 34, 30, MATERIAL.Rock, nil)
	-- The hills behind the town: a rolling line of uneven hills, green, some
	-- on rock that shows on their flanks; none comes nearer than
	-- FLAT_UNTIL_Z.
	local hills = {
		-- x, z, radius, height, on rock
		{ -900, -300, 150, 85, true },
		{ -700, -330, 120, 60, false },
		{ -520, -290, 110, 45, true },
		{ -330, -340, 150, 75, false },
		{ -150, -300, 105, 40, true },
		{ 30, -350, 160, 95, false },
		{ 220, -300, 110, 48, true },
		{ 400, -330, 140, 70, false },
		{ 600, -300, 115, 52, true },
		{ 820, -340, 155, 88, false },
		{ -1050, -120, 150, 70, true },
		{ 1050, -100, 150, 64, true },
	}
	for _, spot in hills do
		if spot[5] then
			hill(terrain, spot[1], spot[2], spot[3], spot[4], MATERIAL.Rock, MATERIAL.Grass)
		else
			hill(terrain, spot[1], spot[2], spot[3], spot[4], MATERIAL.Grass, nil)
		end
	end
	for _, spot in { { -330, -230, 34, 20 }, { 30, -250, 40, 24 }, { 400, -245, 32, 18 }, { -700, -250, 28, 16 } } do
		hill(terrain, spot[1], spot[2], spot[3], spot[4], MATERIAL.Rock, nil)
	end
	-- The mountains in haze behind the hills.
	for _, spot in MOUNTAINS do
		hill(terrain, spot[1], spot[2], spot[3], spot[4], MATERIAL.Limestone, nil)
	end
	-- The distant islands: rock with green tops, out on the open sea.
	for _, spot in { { -760, 980, 80, 34 }, { 340, 1180, 60, 26 }, { 980, 820, 90, 40 }, { -1150, 640, 50, 22 } } do
		hill(terrain, spot[1], spot[2], spot[3], spot[4], MATERIAL.Rock, MATERIAL.Grass)
	end
end

-- The backdrop's stone in the sheet's direction (docs/STYLE.md, «моё»):
-- the near rock warm, the far mountains pale.
function Backdrop.paint(terrain: Terrain)
	terrain:SetMaterialColor(MATERIAL.Rock, Style.color(Style.palette.rock))
	terrain:SetMaterialColor(MATERIAL.Limestone, Style.color(Style.palette.mountain))
end

return Backdrop
