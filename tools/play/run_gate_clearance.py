#!/usr/bin/env python3
"""Play check through Studio's MCP: the closed gate past the launch's last
sea against every class's ship at every dock's SeaExit and on its lane
(tools/play/gate_clearance.lua, on the Server). The port is built once
per Play, so this always restarts Play (a Play left running would show the
old port) and stops it again. Only DECISIONS' allowed tools
(mcp_session.ALLOWED).
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)


def main():
    session = Session()
    try:
        session.wait_studio()
        if session.playing():
            session.stop_play()
            # A Play started too soon after a stop once left Studio stuck.
            time.sleep(10)
        session.start_play()
        time.sleep(6)
        with open(os.path.join(HERE, "gate_clearance.lua"), encoding="utf-8") as f:
            print(session.call("execute_luau", {"datamodel_type": "Server", "code": f.read()}))
    finally:
        try:
            if session.playing():
                session.stop_play()
        finally:
            session.close()


if __name__ == "__main__":
    main()
