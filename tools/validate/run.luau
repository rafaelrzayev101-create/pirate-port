-- lune run tools/validate/run.luau [--check]
-- Prints content problems and exits 1 if there are any (tools/validate/Main).

local process = require("@lune/process")
local Main = require("./Main")

process.exit(Main.run(process.args, "assets"))
