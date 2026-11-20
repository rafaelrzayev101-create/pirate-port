"""Sizes of the world's slot models in Play (stage 4 plan, part 12, B1):
each plot's models and boats and the town's houses, by GetBoundingBox --
the numbers behind the owner's "the class 1 boat about as long as the
warehouse" and "the plot sized for the flagship".

usage: python3 tools/build/sizes.py [--plot 4]"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "play"))
from mcp_session import Session, arg  # noqa: E402

SIZES = r"""
local port = workspace:FindFirstChild("Port")
if port == nil then return "no Port (is Play running?)" end
local lines = {}
local function size(model)
	local _, s = model:GetBoundingBox()
	local from = if model:GetAttribute("AssetSlot") then "asset" else "placeholder"
	table.insert(lines, string.format("%-28s %6.1f x %5.1f x %6.1f  (%s)", (model:GetFullName():gsub("^Workspace%.Port%.", "")), s.X, s.Y, s.Z, from))
end
local plot = port.Plots:FindFirstChild("Plot_%PLOT%")
if plot then
	for _, child in plot:GetChildren() do
		if child:IsA("Model") then size(child) end
	end
end
local boats = workspace:FindFirstChild("Boats", true)
if boats then
	for _, boat in boats:GetDescendants() do
		if boat:IsA("Model") and boat:FindFirstChild("Hull") then size(boat) end
	end
end
local town = port:FindFirstChild("Town")
if town then
	for _, house in town:GetChildren() do
		if house:IsA("Model") then size(house) end
	end
end
return table.concat(lines, "\n")
"""


def main():
    with Session(on_exit="leave") as s:
        s.wait_studio(30)
        s.ensure_play(settle=8)
        print(s.server(SIZES.replace("%PLOT%", arg("--plot", "4"))))


if __name__ == "__main__":
    main()
