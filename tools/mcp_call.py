#!/usr/bin/env python3
"""Calls an MCP server over stdio from the shell: list its tools or call some.

Claude Code loads MCP servers added with `claude mcp add` only when a
session starts; this lets a session use a server right away (for example
tools/studio_mcp.sh, Studio's built-in MCP server) and lets scripts call it.

usage:
  python3 tools/mcp_call.py [--timeout S] -- <server command...> ::: list
  python3 tools/mcp_call.py [--timeout S] -- <server command...> ::: <tool> '<json args>' [<tool> '<json>' ...]

example:
  python3 tools/mcp_call.py -- tools/studio_mcp.sh --stdio ::: list_roblox_studios '{}'

Exits 1 if a call returns an RPC error or isError, 2 on a timeout.
"""
import json
import subprocess
import sys
import threading
import queue

args = sys.argv[1:]
timeout = 60.0
if args and args[0] == "--timeout":
    timeout = float(args[1])
    args = args[2:]
assert args and args[0] == "--", __doc__
sep = args.index(":::")
cmd, calls = args[1:sep], args[sep + 1 :]

proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
out = queue.Queue()


def pump(stream, tag):
    for line in stream:
        out.put((tag, line))


threading.Thread(target=pump, args=(proc.stdout, "out"), daemon=True).start()
threading.Thread(target=pump, args=(proc.stderr, "err"), daemon=True).start()
next_id = 0


def send(msg):
    proc.stdin.write(json.dumps(msg) + "\n")
    proc.stdin.flush()


def request(method, params=None):
    global next_id
    next_id += 1
    send({"jsonrpc": "2.0", "id": next_id, "method": method, "params": params or {}})
    while True:
        try:
            tag, line = out.get(timeout=timeout)
        except queue.Empty:
            sys.stderr.write(f"timeout after {timeout}s waiting for {method}\n")
            raise SystemExit(2)
        if tag == "err":
            sys.stderr.write("[server] " + line)
            continue
        try:
            msg = json.loads(line)
        except json.JSONDecodeError:
            sys.stderr.write("[stdout] " + line)
            continue
        # A response, not a request from the server that reuses the id.
        if msg.get("id") == next_id and "method" not in msg:
            return msg
        sys.stderr.write("[notice] " + line)


failed = False
try:
    init = request(
        "initialize",
        {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "pp-mcp-call", "version": "0.1"}},
    )
    print("server:", json.dumps(init.get("result", init).get("serverInfo", init), ensure_ascii=False))
    send({"jsonrpc": "2.0", "method": "notifications/initialized"})

    if calls == ["list"]:
        tools = request("tools/list")
        listed = tools.get("result", {}).get("tools", [])
        if not listed:
            print("(no tools)")
        for tool in listed:
            props = list(tool.get("inputSchema", {}).get("properties", {}).keys())
            print(f"- {tool['name']}({', '.join(props)}): {tool.get('description', '')[:160]}")
    else:
        for i in range(0, len(calls), 2):
            name, raw = calls[i], calls[i + 1] if i + 1 < len(calls) else "{}"
            res = request("tools/call", {"name": name, "arguments": json.loads(raw)})
            result = res.get("result")
            if result is None:
                print(f"## {name}: ERROR {json.dumps(res.get('error'), ensure_ascii=False)}")
                failed = True
                continue
            texts = [c.get("text", "") for c in result.get("content", []) if c.get("type") == "text"]
            flag = " (isError)" if result.get("isError") else ""
            failed = failed or bool(result.get("isError"))
            print(f"## {name}{flag}:\n" + "\n".join(texts))
finally:
    try:
        proc.stdin.close()
    except OSError:
        pass
    proc.terminate()
sys.exit(1 if failed else 0)
