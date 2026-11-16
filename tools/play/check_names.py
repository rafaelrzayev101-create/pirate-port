#!/usr/bin/env python3
"""Undefined names in the Play runners (stage 3 plan, commit L): a call to a
helper that moved to mcp_session compiles (py_compile) and fails only in
Play. Standard library only (symtable): a name a function reads as a
global must be bound at the module's top or be a builtin.

usage: python3 tools/play/check_names.py tools/play/*.py
"""
import builtins
import symtable
import sys

KNOWN = set(dir(builtins)) | {"__file__", "__name__"}


def module_names(table):
    return {s.get_name() for s in table.get_symbols() if s.is_assigned() or s.is_imported()}


def unbound(table, top):
    found = []
    for symbol in table.get_symbols():
        name = symbol.get_name()
        if symbol.is_referenced() and (symbol.is_global() or table.get_type() == "module"):
            if name not in top and name not in KNOWN:
                found.append(name)
    for child in table.get_children():
        found += [f"{child.get_name()}: {name}" for name in unbound(child, top)]
    return found


def main(paths):
    problems = 0
    for path in paths:
        with open(path, encoding="utf-8") as f:
            source = f.read()
        table = symtable.symtable(source, path, "exec")
        for name in unbound(table, module_names(table)):
            print(f"{path}: undefined {name}")
            problems += 1
    print("check_names: OK" if problems == 0 else f"check_names: {problems} undefined")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
