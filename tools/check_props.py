"""Checks every property set through the code-built UI/world helpers --
make("Class", { Prop = ... }), part({ ... }), button({ ... }), text({ ... })
-- against the Roblox class definitions luau-lsp uses. luau-lsp can't see
these (the helpers set properties from a table), and a typo would only
show up in Play as "X is not a valid member of Class".

Usage: python3 tools/check_props.py <globalTypes.d.luau>  (tools/typecheck.sh)
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
defs = open(sys.argv[1]).read()
classes = {}
for m in re.finditer(r"^declare extern type (\w+)(?: extends (\w+))? with\n(.*?)^end$", defs, re.S | re.M):
    name, parent, body = m.group(1), m.group(2), m.group(3)
    props = set(re.findall(r'^\s+(\w+)\s*:', body, re.M))
    classes[name] = (parent, props)
def has(cls, prop):
    while cls:
        parent, props = classes.get(cls, (None, set()))
        if prop in props: return True
        cls = parent
    return False

def matching_brace(s, i):
    depth = 0; j = i; instr = None
    while j < len(s):
        c = s[j]
        if instr:
            if c == '\\': j += 2; continue
            if c == instr: instr = None
        elif c in '"\'`': instr = c
        elif c == '-' and s[j:j+2] == '--':
            j = s.find('\n', j); continue
        elif c == '{': depth += 1
        elif c == '}':
            depth -= 1
            if depth == 0: return j
        j += 1
    return -1

def top_keys(body):
    keys = []; depth = 0; instr = None
    # simple scan: track depth, capture `Key =` at depth 1
    i = 0
    while i < len(body):
        c = body[i]
        if instr:
            if c == '\\': i += 2; continue
            if c == instr: instr = None
            i += 1; continue
        if c in '"\'`': instr = c; i += 1; continue
        if body[i:i+2] == '--': i = body.find('\n', i); i = len(body) if i < 0 else i; continue
        if c == '{': depth += 1
        elif c == '}': depth -= 1
        elif depth == 1:
            m = re.match(r'([A-Za-z_]\w*)\s*=(?!=)', body[i:])
            if m and (i == 0 or not (body[i-1].isalnum() or body[i-1] in '_.')):
                keys.append(m.group(1)); i += len(m.group(0)); continue
        i += 1
    return keys

problems = []
for path in glob.glob(os.path.join(ROOT, 'src/**/*.luau'), recursive=True):
    s = open(path).read()
    patterns = [
        (r'make\(\s*"(\w+)"\s*,\s*\{', None),
        (r'Instance\.new\("(\w+)"\)', 'skip'),
        (r'\bpart\(\s*\{', 'Part'),
        (r'(?:Hud\.)?button\(\s*\{', 'TextButton'),
        (r'\btext\(\s*\{', 'TextLabel'),
        (r'\bball\(model, "\w+", [^,]+, [^,]+, [^)]+\)', 'skip'),
    ]
    for pat, fixed in patterns:
        if fixed == 'skip': continue
        for m in re.finditer(pat, s):
            cls = m.group(1) if fixed is None else fixed
            brace = s.index('{', m.start())
            end = matching_brace(s, brace)
            body = s[brace:end+1]
            keys = top_keys(body)
            if 'ClassName' in keys:
                cm = re.search(r'ClassName\s*=\s*"(\w+)"', body)
                if cm: cls = cm.group(1)
            for k in keys:
                if k in ('ClassName', 'Parent') : continue
                if cls not in classes:
                    problems.append(f'{path}: unknown class {cls}'); break
                if not has(cls, k):
                    line = s[:m.start()].count('\n') + 1
                    problems.append(f'{os.path.relpath(path, ROOT)}:{line}: {cls} has no property {k}')
if not classes:
    sys.exit('check_props: no classes parsed from the definitions file')
for problem in sorted(set(problems)):
    print(problem)
print(f'check_props: {len(set(problems))} problem(s)' if problems else 'check_props: OK')
sys.exit(1 if problems else 0)
