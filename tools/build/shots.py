"""The builder's three fixed cameras in Play (stage 4 plan, part 12, B1):
play-shots/build-<label>-<camera>.jpg, the interface and the character
hidden while they are taken. Cameras and the way the camera is held are in
tools/build/cameras.json.

usage: python3 tools/build/shots.py <label> [--cameras harbour,plot,water] [--method capture|follow] [--shots DIR]

Exit 2 on a white frame: Studio's window is minimised and draws no 3D."""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "play"))
from mcp_session import Session, WhiteFrame, arg, positional, shots_dir  # noqa: E402


def cameras(kind="cameras"):
    """cameras.json: (method, {name: (position, look_at)}) of the set `kind`
    ("cameras": the owner's three shots; "palette": what palette.py
    measures on), --cameras and --method narrowing or overriding it."""
    with open(os.path.join(HERE, "cameras.json"), encoding="utf-8") as f:
        data = json.load(f)
    views = data[kind]
    chosen = arg("--cameras")
    names = chosen.split(",") if chosen else list(views)
    return arg("--method", data["method"]), {name: (views[name]["position"], views[name]["look_at"]) for name in names}


def take(s, label, kind="cameras"):
    """Captures every camera of the set `kind`; returns {name: (path, camera)}."""
    method, views = cameras(kind)
    s.ensure_play(settle=8)
    s.world_view()
    taken = {}
    for name, (position, look_at) in views.items():
        taken[name] = s.capture_at(shots_dir(), f"build-{label}-{name}", position, look_at, method)
    s.restore_view()
    return taken


def main():
    label = positional(1)
    assert label and not label.startswith("--"), __doc__
    with Session(on_exit="leave") as s:
        s.wait_studio(30)
        try:
            for name, (path, _camera) in take(s, label).items():
                print(name, path)
        except WhiteFrame as error:
            print(error)
            sys.exit(2)


if __name__ == "__main__":
    main()
