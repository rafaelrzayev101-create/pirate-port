-- CollectionService tags the server sets and the client reads (Roblox API
-- users only; the names live here once).

local Tags = {}

-- A part or text the client turns round the hues (stage 3 plan, commit J:
-- the master's rainbow figurehead, the secret title).
Tags.RAINBOW = "RainbowCosmetic"
-- The shore's foam parts (docs/STYLE.md, water): the client sways their
-- transparency between their FoamMin and FoamMax attributes over FoamPeriod
-- seconds (stage 4 plan, L1).
Tags.FOAM = "ShoreFoam"

return Tags
