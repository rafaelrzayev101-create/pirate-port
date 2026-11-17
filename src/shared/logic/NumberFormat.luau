-- Short number display (SPEC_SYSTEMS §0): 999, 1.5K, 12.3M, 4B, 1T, 2.5Qa.
-- No Roblox API.

local NumberFormat = {}

local SUFFIXES = { "K", "M", "B", "T", "Qa" }

-- Below 1000 the number is shown whole (rounded down). Above it, the value
-- is shown with up to three significant digits, rounded DOWN so a player
-- never sees more than they have ("999.9K" stays "999K", not "1M").
local function shortRounded(value: number, up: boolean): string
	if value ~= value then
		return "0"
	end
	local sign = if value < 0 then "-" else ""
	local magnitude = math.abs(value)
	if magnitude < 1000 then
		return sign .. tostring(if up then math.ceil(magnitude - 1e-9) else math.floor(magnitude))
	end
	local tier = 0
	while magnitude >= 1000 and tier < #SUFFIXES do
		magnitude /= 1000
		tier += 1
	end
	local decimals = if magnitude >= 100 then 0 elseif magnitude >= 10 then 1 else 2
	local scale = 10 ^ decimals
	local truncated = if up
		then math.ceil(magnitude * scale - 1e-9) / scale
		else math.floor(magnitude * scale + 1e-9) / scale
	local text = string.format(`%.{decimals}f`, truncated)
	if string.find(text, "%.") then
		text = string.gsub(text, "0+$", "")
		text = string.gsub(text, "%.$", "")
	end
	return sign .. text .. SUFFIXES[tier]
end

function NumberFormat.short(value: number): string
	return shortRounded(value, false)
end

-- The same, rounded UP: for a requirement or a price the player must
-- reach, so "162K / 163K" shows a shortfall that "162K / 162K" would hide.
function NumberFormat.shortUp(value: number): string
	return shortRounded(value, true)
end

-- A market price per unit (stage 4 plan, M1): two decimals below 10 (the
-- bananas' 4.81), one below 100, whole below 1000, then short(). Money,
-- so a decimal point as short()'s "1.5K" (percent() on item cards keeps
-- its comma); rounded down like short(), trailing zeros dropped.
function NumberFormat.price(value: number): string
	if value ~= value or value < 0 then
		return "0"
	end
	if value >= 1000 then
		return NumberFormat.short(value)
	end
	local decimals = if value >= 100 then 0 elseif value >= 10 then 1 else 2
	local scale = 10 ^ decimals
	local text = string.format(`%.{decimals}f`, math.floor(value * scale + 1e-9) / scale)
	if string.find(text, ".", 1, true) then
		text = string.gsub(string.gsub(text, "0+$", ""), "%.$", "")
	end
	return text
end

-- Whole seconds as "M:SS" (play time in Studio output, timers).
function NumberFormat.clock(seconds: number): string
	local whole = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- A fraction as a percent for an item card: whole from 10, one decimal from
-- 1, two below (the items of seas 2+ start at +0,32%), with a decimal comma
-- and no trailing zeros: 0.25 -> "25", 0.068 -> "6,8", 0.00324 -> "0,32".
function NumberFormat.percent(value: number): string
	local percent = value * 100
	local text
	if percent >= 10 - 1e-9 then
		text = string.format("%d", math.floor(percent + 0.5))
	elseif percent >= 1 - 1e-9 then
		text = string.format("%.1f", percent)
	else
		text = string.format("%.2f", percent)
	end
	if string.find(text, ".", 1, true) then
		text = string.gsub(string.gsub(text, "0+$", ""), "%.$", "")
	end
	return (string.gsub(text, "%.", ","))
end

return NumberFormat
