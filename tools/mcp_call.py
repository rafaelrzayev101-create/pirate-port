#!/usr/bin/env python3
"""Calls an MCP server over stdio from the shell: list its tools or call some.

Claude Code loads MCP servers added with `claude mcp add` only when a
session starts; this lets a session use a server right away (for example
tools/studio_mcp.sh, Studio's built-in MCP server) and lets scripts call it.

usage:
  python3 tools/mcp_call.py [--timeout S] [--wait-studio S] [--images DIR] -- <server command...> ::: list
  python3 tools/mcp_call.py [--timeout S] [--wait-studio S] [--images DIR] -- <server command...> ::: <tool> '<json args>' [<tool> '<json>' ...]

--images DIR: save image results (screen captures) as files in DIR and print
their paths.
--wait-studio S: before the calls, wait up to S seconds until Roblox Studio
has joined the server (list_roblox_studios is not empty). Studio retries
its connection every few seconds, so a freshly started server is empty at
first.

example:
  python3 tools/mcp_call.py -- tools/studio_mcp.sh --stdio ::: list_roblox_studios '{}'

Exits 1 if a call returns an RPC error or isError, or names a tool outside
ALLOWED; 2 on a timeout.
"""
import base64
import json
import os
import subprocess
import sys
import threading
import time
import queue

# Tools this project calls (docs/DECISIONS.md, MCP): Studio's built-in
# server and the fallback rust server. Everything else is refused here --
# Open Cloud, uploads, edits that bypass Rojo, content generation, outside
# HTTP, Creator Store inserts.
ALLOWED = {
    "list_roblox_studios", "get_studio_state", "start_stop_play", "get_console_output",
    "execute_luau", "screen_capture", "user_mouse_input", "user_keyboard_input",
    "character_navigation", "search_game_tree", "script_search", "script_read",
    "script_grep", "wait_job_finished",
    "get_studio_mode", "run_code", "run_script_in_play_mode",
}

args = sys.argv[1:]
timeout = 60.0
wait_studio = 0.0
images_dir = None
while args and args[0] in ("--timeout", "--wait-studio", "--images"):
    if args[0] == "--timeout":
        timeout = float(args[1])
    elif args[0] == "--wait-studio":
        wait_studio = float(args[1])
    else:
        images_dir = args[1]
    args = args[2:]
assert args and args[0] == "--", __doc__
sep = args.index(":::")
cmd, calls = args[1:sep], args[sep + 1 :]
if calls != ["list"]:
    refused = [calls[i] for i in range(0, len(calls), 2) if calls[i] not in ALLOWED]
    if refused:
        sys.stderr.write(f"refused (not in ALLOWED, docs/DECISIONS.md): {', '.join(refused)}\n")
        raise SystemExit(1)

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

    if wait_studio > 0:
        deadline = time.monotonic() + wait_studio
        while True:
            res = request("tools/call", {"name": "list_roblox_studios", "arguments": {}})
            texts = [c.get("text", "") for c in res.get("result", {}).get("content", [])]
            try:
                joined = json.loads("".join(texts)).get("studios")
            except (json.JSONDecodeError, AttributeError):
                joined = None
            if joined:
                print("studios:", json.dumps(joined, ensure_ascii=False))
                break
            if time.monotonic() >= deadline:
                sys.stderr.write(f"no Studio joined within {wait_studio}s\n")
                raise SystemExit(2)
            time.sleep(1)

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
            for n, c in enumerate(c for c in result.get("content", []) if c.get("type") == "image"):
                if images_dir is None:
                    texts.append("(image result; pass --images DIR to save it)")
                    continue
                os.makedirs(images_dir, exist_ok=True)
                ext = {"image/png": "png", "image/jpeg": "jpg"}.get(c.get("mimeType", ""), "bin")
                path = os.path.join(images_dir, f"{name}-{int(time.time())}-{i // 2}-{n}.{ext}")
                with open(path, "wb") as f:
                    f.write(base64.b64decode(c.get("data", "")))
                texts.append(f"image saved: {path}")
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
