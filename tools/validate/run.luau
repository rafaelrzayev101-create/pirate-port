-- lune run tools/validate/run.luau -- prints content problems, exits 1 if any.

local process = require("@lune/process")
local Validate = require("./Validate")

local problems = Validate.run()
for _, message in problems do
	print(`INVALID {message}`)
end
print(if #problems == 0 then "validate: OK" else `validate: {#problems} problem(s)`)
if #problems > 0 then
	process.exit(1)
end
