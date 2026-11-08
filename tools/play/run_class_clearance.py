#!/usr/bin/env python3
"""Play check through Studio's MCP: the placeholder ship of every class at
both docks against the plots (tools/play/class_clearance.lua, on the
Server). Starts Play if Studio is in Edit and stops it again if it started
it. Only DECISIONS' allowed tools (mcp_session.ALLOWED).
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)


def main():
    session = Session()
    started = False
    try:
        session.wait_studio()
        if not session.playing():
            session.start_play()
            started = True
        time.sleep(4)
        with open(os.path.join(HERE, "class_clearance.lua"), encoding="utf-8") as f:
            print(session.call("execute_luau", {"datamodel_type": "Server", "code": f.read()}))
    finally:
        try:
            if started:
                session.stop_play()
        finally:
            session.close()


if __name__ == "__main__":
    main()
