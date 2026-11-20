"""Saves a model from Studio's edit place as assets/<Slot>.rbxm, then runs
validate (stage 4 plan, part 12, B1): the builder's way past "Save to
File". The model is serialised in Studio (SerializationService, rbxm) and
sent back in base64 pieces, its length and Adler-32 checked against the
file; nothing in the place changes.

usage: python3 tools/build/save_asset.py <path in Studio> <Slot>
example: python3 tools/build/save_asset.py ServerStorage.BuilderBench.Dock Dock

Refuses a model with any script inside (CLAUDE.md: no Creator Store models
with scripts) or not named <Slot>. Stops Play first: the edit place is only
there in Edit. Exit 1 on a refusal or a failed validate."""
import base64
import os
import subprocess
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "play"))
from mcp_session import Session, positional  # noqa: E402

PIECE = 200000

SERIALIZE = r"""
local path, slot = "%PATH%", "%SLOT%"
local node = game
for name in string.gmatch(path, "[^%.]+") do
	node = if node == game then game:GetService(name) else node:FindFirstChild(name)
	if node == nil then return "error: no " .. path end
end
if not node:IsA("Model") then return "error: " .. path .. " is a " .. node.ClassName .. ", not a Model" end
if node.Name ~= slot then return "error: the model is named " .. node.Name .. ", not " .. slot end
for _, d in node:GetDescendants() do
	if d:IsA("LuaSourceContainer") then return "error: a script inside (" .. d:GetFullName() .. ") -- discard this candidate" end
end
local done, result = false, nil
task.spawn(function()
	local ok, value = pcall(function()
		return game:GetService("SerializationService"):SerializeInstancesAsync({ node })
	end)
	result = if ok then value else tostring(value)
	done = true
end)
local started = os.clock()
while not done and os.clock() - started < 20 do task.wait(0.1) end
if not done then return "error: serialising took over 20 s" end
if type(result) == "string" then return "error: " .. result end
local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local bytes = buffer.len(result)
local sumA, sumB = 1, 0
for i = 0, bytes - 1 do
	sumA = (sumA + buffer.readu8(result, i)) % 65521
	sumB = (sumB + sumA) % 65521
end
local out = table.create(math.ceil(bytes / 3))
for i = 0, bytes - 1, 3 do
	local a = buffer.readu8(result, i)
	local b = if i + 1 < bytes then buffer.readu8(result, i + 1) else 0
	local c = if i + 2 < bytes then buffer.readu8(result, i + 2) else 0
	local n = a * 65536 + b * 256 + c
	local s1, s2 = n // 262144 % 64, n // 4096 % 64
	local s3, s4 = n // 64 % 64, n % 64
	table.insert(out, alphabet:sub(s1 + 1, s1 + 1) .. alphabet:sub(s2 + 1, s2 + 1)
		.. (if i + 1 < bytes then alphabet:sub(s3 + 1, s3 + 1) else "=")
		.. (if i + 2 < bytes then alphabet:sub(s4 + 1, s4 + 1) else "="))
end
_G.__savedAsset = table.concat(out)
return "ok " .. #_G.__savedAsset .. " " .. bytes .. " " .. (sumB * 65536 + sumA)
"""

PIECE_CODE = "return string.sub(_G.__savedAsset, %FROM%, %TO%)"
FORGET = "_G.__savedAsset = nil return 'ok'"


def edit(s, code):
    return s.call("execute_luau", {"datamodel_type": "Edit", "code": code})


def main():
    path, slot = positional(1), positional(2)
    assert path and slot, __doc__
    with Session(on_exit="leave") as s:
        s.wait_studio(30)
        if s.playing():
            s.stop_play()
        answer = edit(s, SERIALIZE.replace("%PATH%", path).replace("%SLOT%", slot))
        if not answer.startswith("ok "):
            print(answer)
            sys.exit(1)
        length, size, checksum = (int(v) for v in answer.split()[1:4])
        text = "".join(edit(s, PIECE_CODE.replace("%FROM%", str(start + 1)).replace("%TO%", str(min(start + PIECE, length)))) for start in range(0, length, PIECE))
        edit(s, FORGET)
    data = base64.b64decode(text)
    if len(data) != size or zlib.adler32(data) != checksum:
        print(f"error: the file came back damaged ({len(data)} bytes, Adler-32 {zlib.adler32(data)}; Studio: {size} bytes, {checksum})")
        sys.exit(1)
    assert data.startswith(b"<roblox!"), "not a binary rbxm"
    target = os.path.join(ROOT, "assets", f"{slot}.rbxm")
    os.makedirs(os.path.dirname(target), exist_ok=True)
    with open(target, "wb") as f:
        f.write(data)
    print(f"wrote {target} ({len(data)} bytes)")
    validate = subprocess.run(["lune", "run", "tools/validate/run.luau"], cwd=ROOT)
    sys.exit(validate.returncode)


if __name__ == "__main__":
    main()
