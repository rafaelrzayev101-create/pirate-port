-- Studio start-up check: requires every one of our ModuleScripts under the
-- given roots (each in its own thread, with a timeout) and prints ONE
-- summary to Output -- all broken requires at once instead of the first one
-- Main trips over. Requires nothing itself, so it can't be broken by the
-- modules it checks. Run by RequireCheck.server.luau and
-- RequireCheck.client.luau, next to DevService.

local RequireCheck = {}

local TIMEOUT_SECONDS = 5

-- nil if `module` loads, otherwise why it doesn't.
local function tryRequire(module: ModuleScript): string?
	local done, ok, err = false, false, nil
	task.spawn(function()
		ok, err = pcall(require, module)
		done = true
	end)
	local deadline = os.clock() + TIMEOUT_SECONDS
	while not done and os.clock() < deadline do
		task.wait()
	end
	if not done then
		return `did not finish in {TIMEOUT_SECONDS} s (an infinite WaitForChild?)`
	end
	return if ok then nil else tostring(err)
end

function RequireCheck.run(label: string, roots: { Instance })
	local failures = {}
	local count = 0
	for _, root in roots do
		for _, item in root:GetDescendants() do
			if item:IsA("ModuleScript") then
				count += 1
				local problem = tryRequire(item)
				if problem ~= nil then
					table.insert(failures, `{item:GetFullName()}: {problem}`)
				end
			end
		end
	end
	if #failures == 0 then
		print(`[RequireCheck {label}] all {count} modules load`)
	else
		-- One red line with the whole list.
		task.spawn(
			error,
			`[RequireCheck {label}] {#failures} of {count} modules fail to load:\n  {table.concat(failures, "\n  ")}`,
			0
		)
	end
end

return RequireCheck
