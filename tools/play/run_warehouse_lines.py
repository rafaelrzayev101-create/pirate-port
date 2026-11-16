#!/usr/bin/env python3
"""Play check through Studio's MCP: the warehouse panel's lines with every
sea's warehouse full (tools/play/warehouse_lines.lua). Starts Play if Studio
is in Edit, runs the check on the client, prints the table, stops Play
again if it started it. Only DECISIONS' allowed tools (mcp_session.ALLOWED).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session, script  # noqa: E402


def main():
    with Session(on_exit="stop_if_started") as session:
        session.wait_studio()
        session.ensure_play()
        print(session.client(script("warehouse_lines.lua")))


if __name__ == "__main__":
    main()
