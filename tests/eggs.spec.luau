local Testkit = require("./testkit")
local Eggs = require("../src/shared/logic/Eggs")
local config = require("../src/shared/data/config")

local t = Testkit.new("Eggs")

local function queueRng(values: { number })
	local queue = table.clone(values)
	local index = 0
	return {
		NextNumber = function(_self)
			index += 1
			local value = queue[index]
			assert(value ~= nil, "rng queue exhausted")
			return value
		end,
	}
end

local basicChances = config.eggs.chances.basic
local order = config.eggs.rarityOrder

t:test("rollRarity picks the first rarity at roll=0", function()
	Testkit.expectEqual(Eggs.rollRarity(order, basicChances, 0), "common")
end)

t:test("rollRarity respects cumulative boundaries", function()
	-- common cumulative = 0.65 exactly; roll just below goes to common,
	-- roll at/after the boundary moves to uncommon.
	Testkit.expectEqual(Eggs.rollRarity(order, basicChances, 0.64), "common")
	Testkit.expectEqual(Eggs.rollRarity(order, basicChances, 0.65), "uncommon")
end)

t:test("rollRarity reaches the last rarity near roll=1", function()
	Testkit.expectEqual(Eggs.rollRarity(order, basicChances, 0.9999), "mythic")
end)

t:test("open consumes exactly 3 rng calls and returns a plain roll", function()
	local rng = queueRng({ 0.5, 0.0, 0.5 }) -- not secret, common, not golden
	local result = Eggs.open("basic", rng, 0, config)
	Testkit.expectEqual(result.rarity, "common")
	Testkit.expectEqual(result.isSecret, false)
	Testkit.expectEqual(result.isGolden, false)
	Testkit.expectEqual(result.pityTriggered, false)
	Testkit.expectEqual(result.pityCountNext, 1)
end)

t:test("open increments pity count on every non-legendary+ result", function()
	local rng = queueRng({ 0.5, 0.0, 0.5 })
	local result = Eggs.open("basic", rng, 42, config)
	Testkit.expectEqual(result.pityCountNext, 43)
end)

t:test("open resets pity count when legendary drops normally", function()
	-- basic cumulative up to epic = 0.995; a roll in [0.995, 0.999) is legendary.
	local rng = queueRng({ 0.5, 0.996, 0.5 })
	local result = Eggs.open("basic", rng, 300, config)
	Testkit.expectEqual(result.rarity, "legendary")
	Testkit.expectEqual(result.pityCountNext, 0)
end)

t:test("secret roll overrides the rarity roll entirely", function()
	local rng = queueRng({ 0.0, 0.0, 0.5 }) -- secret roll well below 1/50000
	local result = Eggs.open("basic", rng, 10, config)
	Testkit.expectEqual(result.rarity, "secret")
	Testkit.expectEqual(result.isSecret, true)
	Testkit.expectEqual(result.pityCountNext, 0)
end)

t:test("golden bonus is independent of rarity", function()
	local rng = queueRng({ 0.5, 0.0, 0.01 }) -- common, golden bonus hits
	local result = Eggs.open("basic", rng, 0, config)
	Testkit.expectEqual(result.rarity, "common")
	Testkit.expectEqual(result.isGolden, true)
end)

t:test("pity triggers at guaranteeAfter - 1 and forces legendary on a sub-legendary roll", function()
	local pityConfig = config.eggs.pity.basic
	local rng = queueRng({ 0.5, 0.0, 0.5 }) -- rarityRoll=0.0 -> natural "common", below legendary
	local result = Eggs.open("basic", rng, pityConfig.guaranteeAfter - 1, config)
	Testkit.expectEqual(result.pityTriggered, true)
	Testkit.expectEqual(result.rarity, "legendary")
	Testkit.expectEqual(result.pityCountNext, 0)
end)

t:test("pity does not trigger one count below guaranteeAfter - 1", function()
	local pityConfig = config.eggs.pity.basic
	local rng = queueRng({ 0.5, 0.0, 0.5 })
	local result = Eggs.open("basic", rng, pityConfig.guaranteeAfter - 2, config)
	Testkit.expectEqual(result.pityTriggered, false)
end)

t:test("pity never downgrades a natural mythic or secret roll", function()
	local pityConfig = config.eggs.pity.basic
	-- rarityRoll=0.9999 -> natural "mythic" (rank above legendary); pity is
	-- eligible but must not force it down to legendary.
	local rng = queueRng({ 0.5, 0.9999, 0.5 })
	local result = Eggs.open("basic", rng, pityConfig.guaranteeAfter - 1, config)
	Testkit.expectEqual(result.pityTriggered, true)
	Testkit.expectEqual(result.rarity, "mythic")
	Testkit.expectEqual(result.pityCountNext, 0)
end)

t:test("a generator that never rolls legendary+ hits the guarantee exactly on the pityN-th open", function()
	local pityConfig = config.eggs.pity.basic
	local pityCount = 0
	for openIndex = 1, pityConfig.guaranteeAfter do
		local rng = queueRng({ 0.5, 0.0, 0.5 }) -- always rolls "common" naturally
		local result = Eggs.open("basic", rng, pityCount, config)
		if openIndex < pityConfig.guaranteeAfter then
			Testkit.expectEqual(result.rarity, "common", `open {openIndex} should not be forced yet`)
		else
			Testkit.expectEqual(result.rarity, "legendary", `open {openIndex} (pityN) should be forced to legendary`)
			Testkit.expectEqual(result.pityCountNext, 0)
		end
		pityCount = result.pityCountNext
	end
end)

return t
