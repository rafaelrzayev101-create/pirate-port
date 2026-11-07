-- validate's body: the data tables (Validate) and the models in assets/
-- (Assets). Returns the exit code -- 0 when everything is valid, else 1 --
-- so tests can run it on their own models; run.luau passes it to exit.
-- With "--check" in `args`, asset files with scripts are reported but not
-- rewritten (the reviewer's run).

local Validate = require("./Validate")
local AssetsCheck = require("./Assets")

local Main = {}

function Main.run(args: { string }, assetsDir: string, out: ((message: string) -> ())?): number
	local write = out or print
	local check = table.find(args, "--check") ~= nil
	local problems = Validate.run()
	for _, problem in AssetsCheck.run(assetsDir, not check) do
		table.insert(problems, problem)
	end
	for _, message in problems do
		write(`INVALID {message}`)
	end
	write(if #problems == 0 then "validate: OK" else `validate: {#problems} problem(s)`)
	return if #problems == 0 then 0 else 1
end

return Main
