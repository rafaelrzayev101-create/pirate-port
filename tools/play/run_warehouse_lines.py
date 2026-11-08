#!/usr/bin/env python3
"""Play check through Studio's MCP: the warehouse panel's lines with every
sea's warehouse full (tools/play/warehouse_lines.lua). Starts Play if Studio
is in Edit, runs the check on the client, prints the table, stops Play
again if it started it. Only DECISIONS' allowed tools (mcp_session.ALLOWED).
"""
import os
import sys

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
        with open(os.path.join(HERE, "warehouse_lines.lua"), encoding="utf-8") as f:
            code = f.read()
        print(session.client(code))
    finally:
        try:
            if started:
                session.stop_play()
        finally:
            session.close()


if __name__ == "__main__":
    main()
