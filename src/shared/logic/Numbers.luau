-- Shared validation rule for numbers coming from outside a trusted boundary
-- (Remote arguments, sale/purchase quantities). See docs/SPEC_SYSTEMS.md §0:
-- a number is accepted only if it is a finite positive integer. The naive
-- `x <= 0` check is not enough on its own: every comparison with NaN is
-- false, so NaN would pass a bare `not (x <= 0)` guard.

local Numbers = {}

function Numbers.isPositiveFiniteInteger(x: unknown): boolean
	return typeof(x) == "number" and x == x and x > 0 and x < math.huge and x % 1 == 0
end

return Numbers
