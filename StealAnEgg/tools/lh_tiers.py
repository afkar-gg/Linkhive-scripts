"""Obfuscator tier tooling for LinkHive.lua.

  python tools/lh_tiers.py check       verify the plaintext set is closed under calls (exit 1 on violations)
  python tools/lh_tiers.py centurion   regenerate LinkHive_Centurion.lua from LinkHive.lua
"""
import collections
import json
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
SRC = HERE / "LinkHive.lua"
CENTURION = HERE / "LinkHive_Centurion.lua"
LUAU_AST = HERE.parent.parent / "random" / "luau-ast.exe"

FRAME_EVENTS = {"Heartbeat", "RenderStepped", "PreSimulation", "PostSimulation", "PreRender", "Stepped", "PreAnimation", "BindToRenderStep"}
SKID, OMIT = b"--!mv:vm skid", b"--!mv:omit"


def parse(path):
    out = subprocess.run([str(LUAU_AST), str(path)], capture_output=True, check=True).stdout
    return json.loads(out)["root"]


def pos(loc):
    a, b = loc.split(" - ")
    return (*map(int, a.split(",")), *map(int, b.split(",")))


def local_id(node):
    return node["name"], node["location"]


def unwrap_omit(expr):
    f = expr.get("func", {})
    if expr.get("type") == "AstExprCall" and f.get("type") == "AstExprGlobal" and f.get("global") == "MV_OMIT" and len(expr["args"]) == 1:
        return expr["args"][0]
    return expr


class Fn:
    def __init__(self, node, parent):
        self.node, self.parent = node, parent
        self.l0, self.c0, self.l1, self.c1 = pos(node["location"])
        self.bind = None
        self.stat = None
        self.refs = set()


def collect(root):
    fns, frame_callbacks = [], []

    def add_refs(ctx, ident):
        while ctx:
            ctx.refs.add(ident)
            ctx = ctx.parent

    def bind_walk(expr, ctx, ident, stat=None):
        start = len(fns)
        walk(expr, ctx)
        if unwrap_omit(expr).get("type") == "AstExprFunction":
            fns[start].bind = ident
            if stat:
                fns[start].stat = stat
        return start

    def walk(node, ctx):
        if isinstance(node, list):
            for x in node:
                walk(x, ctx)
            return
        if not isinstance(node, dict):
            return
        t = node.get("type")
        if t == "AstExprFunction":
            fn = Fn(node, ctx)
            fns.append(fn)
            walk(node["body"], fn)
            return
        if t == "AstStatLocalFunction":
            i = bind_walk(node["func"], ctx, local_id(node["name"]), ("local", node["location"]))
            return
        if t == "AstStatLocal":
            for k, v in enumerate(node["values"]):
                if k < len(node["vars"]):
                    bind_walk(v, ctx, local_id(node["vars"][k]))
                else:
                    walk(v, ctx)
            return
        if t == "AstStatAssign":
            for k, v in enumerate(node["values"]):
                target = node["vars"][k] if k < len(node["vars"]) else None
                if target and target.get("type") == "AstExprLocal":
                    bind_walk(v, ctx, local_id(target["local"]))
                else:
                    walk(v, ctx)
            walk(node["vars"], ctx)
            return
        if t == "AstStatFunction":
            name = node["name"]
            start = len(fns)
            walk(node["func"], ctx)
            walk(name, ctx)
            if name.get("type") == "AstExprLocal":
                fns[start].bind = local_id(name["local"])
                fns[start].stat = ("func", node["location"])
                add_refs(ctx, fns[start].bind)
            elif name.get("type") == "AstExprIndexName":
                fns[start].stat = ("method", node["location"])
            return
        if t == "AstExprCall":
            callee = node["func"]
            if callee.get("type") == "AstExprIndexName" and callee.get("index") in ("Connect", "Once", "BindToRenderStep"):
                recv = callee["expr"]
                event = callee["index"] if callee["index"] == "BindToRenderStep" else (
                    recv.get("index") if recv.get("type") == "AstExprIndexName" else
                    recv.get("local", {}).get("name") if recv.get("type") == "AstExprLocal" else None)
                args = node["args"][2:3] if callee["index"] == "BindToRenderStep" else node["args"][:1]
                if event in FRAME_EVENTS | {"signal", "heartbeatSignal"} and args:
                    a = args[0]
                    if a.get("type") == "AstExprLocal":
                        frame_callbacks.append(("local", local_id(a["local"])))
                    elif a.get("type") == "AstExprFunction":
                        frame_callbacks.append(("func", pos(a["location"])[0]))
        if t == "AstExprLocal":
            add_refs(ctx, local_id(node["local"]))
        for v in node.values():
            if isinstance(v, (dict, list)):
                walk(v, ctx)

    walk(root, None)
    return fns, frame_callbacks


def directive_above(lines, l0):
    i = l0 - 1
    while i >= 0 and lines[i].strip() == b"":
        i -= 1
    return i if i >= 0 and lines[i].strip().startswith(b"--!mv:") else None


def tier_of(fn, lines):
    if fn.stat and fn.stat[0] in ("local", "func"):
        d = directive_above(lines, pos(fn.stat[1])[0])
        text = lines[d].strip() if d is not None else b""
        return {OMIT: "omit", SKID: "skid"}.get(text, "default")
    return "omit" if lines[fn.l0][:fn.c0].endswith(b"MV_OMIT(") else "default"


def method_statement_upvalues(root_fn):
    """MoonVeil leaves upvalues unpatched inside nested `function X.Y()` statements of a plaintext function."""
    rng = (root_fn.l0, root_fn.c0, root_fn.l1, root_fn.c1)
    found = []

    def walk(node):
        if isinstance(node, list):
            for x in node:
                walk(x)
            return
        if not isinstance(node, dict):
            return
        if node.get("type") == "AstStatFunction" and node["name"].get("type") in ("AstExprIndexName", "AstExprIndexExpr"):
            for name, loc in locals_used(node["func"]):
                a, b = pos(loc)[:2]
                if not rng[:2] <= (a, b) <= rng[2:]:
                    found.append(f"nested `function X.Y` at {pos(node['location'])[0] + 1} reads upvalue '{name}' of plaintext function {root_fn.l0 + 1}; assign `X.Y = function` instead")
            return
        for v in node.values():
            if isinstance(v, (dict, list)):
                walk(v)

    walk(root_fn.node["body"])
    return sorted(set(found))


def locals_used(node):
    out, stack = set(), [node]
    while stack:
        n = stack.pop()
        if isinstance(n, list):
            stack.extend(n)
        elif isinstance(n, dict):
            if n.get("type") == "AstExprLocal":
                out.add(local_id(n["local"]))
            stack.extend(v for v in n.values() if isinstance(v, (dict, list)))
    return out


def check():
    lines = SRC.read_bytes().split(b"\n")
    fns, callbacks = collect(parse(SRC))
    by_bind = collections.defaultdict(list)
    for i, f in enumerate(fns):
        if f.bind:
            by_bind[f.bind].append(i)
    tier = [tier_of(f, lines) for f in fns]
    index = {id(f): i for i, f in enumerate(fns)}

    def ancestors(i):
        p = fns[i].parent
        while p:
            yield index[id(p)]
            p = p.parent

    plain = [t == "omit" or any(tier[a] == "omit" for a in ancestors(i)) for i, t in enumerate(tier)]
    problems = []
    for i, f in enumerate(fns):
        if plain[i]:
            for ref in f.refs:
                for j in by_bind[ref]:
                    if j != i and not plain[j]:
                        problems.append(f"plaintext {fns[i].l0 + 1} calls virtualized {fns[j].l0 + 1} ({tier[j]})")
    for i, f in enumerate(fns):
        outer = [tier[a] for a in ancestors(i)]
        if tier[i] == "skid" and "omit" in outer:
            problems.append(f"skid function {f.l0 + 1} nested in a plaintext function")
        elif tier[i] == "omit" and "omit" in outer:
            problems.append(f"plaintext function {f.l0 + 1} carries its own directive inside a plaintext function")
    for i, f in enumerate(fns):
        if tier[i] == "omit" and not any(tier[a] == "omit" for a in ancestors(i)):
            problems += method_statement_upvalues(f)
    by_line = collections.defaultdict(list)
    for i, f in enumerate(fns):
        by_line[f.l0 + 1].append(i)
    for kind, key in callbacks:
        ids = by_bind[key] if kind == "local" else by_line[key]
        problems += [f"frame callback {fns[i].l0 + 1} is not plaintext" for i in ids if not plain[i]]
    print(f"{len(fns)} functions: {sum(plain)} plaintext, {tier.count('skid')} skid, {len(callbacks)} frame callbacks")
    print("\n".join(problems) or "OK: plaintext set is closed under calls")
    return 1 if problems else 0


def centurion():
    lines = SRC.read_bytes().split(b"\n")
    edits, dropped = [], set()

    def refs_self(func, ident):
        stack = [func]
        while stack:
            n = stack.pop()
            if isinstance(n, list):
                stack.extend(n)
            elif isinstance(n, dict):
                if n.get("type") == "AstExprLocal" and local_id(n["local"]) == ident:
                    return True
                stack.extend(v for v in n.values() if isinstance(v, (dict, list)))
        return False

    def walk(node, wrapped):
        if isinstance(node, list):
            for x in node:
                walk(x, wrapped)
            return
        if not isinstance(node, dict):
            return
        t = node.get("type")
        if t in ("AstStatLocalFunction", "AstStatFunction"):
            l0, c0, l1, c1 = pos(node["location"])
            d = directive_above(lines, l0)
            if d is not None:
                kind = lines[d].strip()
                dropped.add(d)
                if not wrapped:
                    macro = b"CTN_JIT" if kind == SKID else b"CTN_NO_VIRTUALIZE"
                    head, rest = lines[l0][:c0], lines[l0][c0:]
                    if t == "AstStatLocalFunction":
                        name = node["name"]["name"].encode()
                        m = re.match(rb"local function " + name + rb"(.*)$", rest)
                        decl = b"local " + name + (b"; " + name if refs_self(node["func"], local_id(node["name"])) else b"")
                        new = head + decl + b" = " + macro + b"(function" + m.group(1)
                    else:
                        m = re.match(rb"function ([A-Za-z_]\w*)(.*)$", rest)
                        new = head + m.group(1) + b" = " + macro + b"(function" + m.group(2)
                    if l0 == l1:
                        new = new.rstrip(b"\r") + b")" + (b"\r" if lines[l0].endswith(b"\r") else b"")
                        edits.append((l0, 0, l0, len(lines[l0]), new))
                    else:
                        edits.append((l0, 0, l0, len(lines[l0]), new))
                        edits.append((l1, c1, l1, c1, b")"))
                    walk(node["func"], True)
                    return
        if t == "AstExprCall" and node["func"].get("type") == "AstExprGlobal" and node["func"].get("global") == "MV_OMIT":
            l0, c0, l1, c1 = pos(node["location"])
            al0, ac0, al1, ac1 = pos(node["args"][0]["location"])
            if wrapped:
                edits.append((l0, c0, al0, ac0, b""))
                edits.append((al1, ac1, l1, c1, b""))
            else:
                edits.append((l0, c0, al0, ac0, b"CTN_NO_VIRTUALIZE("))
            walk(node["args"][0], True)
            return
        for v in node.values():
            if isinstance(v, (dict, list)):
                walk(v, wrapped)

    walk(parse(SRC), False)
    for l0, c0, l1, c1, new in sorted(edits, key=lambda e: e[:2], reverse=True):
        if l0 == l1:
            lines[l0] = lines[l0][:c0] + new + lines[l0][c1:]
        else:
            lines[l0] = lines[l0][:c0] + new + lines[l1][c1:]
            for k in range(l0 + 1, l1 + 1):
                lines[k] = None
    out = [l for i, l in enumerate(lines) if l is not None and i not in dropped]
    nl = b"\r\n" if out and out[0].endswith(b"\r") else b"\n"
    assert out[0].rstrip(b"\r") == b"if not MV_OBFUSCATED then"
    end = next(i for i, l in enumerate(out) if l.rstrip(b"\r") == b"end")
    shim = [b"if not CTN_OBFUSCATED then",
            b'\tlocal shimEnv = typeof(getgenv) == "function" and getgenv() or _G',
            b"\tshimEnv.CTN_NO_VIRTUALIZE = function(fn) return fn end",
            b"\tshimEnv.CTN_JIT = function(fn) return fn end",
            b"end"]
    if nl == b"\r\n":
        shim = [s + b"\r" for s in shim]
    CENTURION.write_bytes(b"\n".join(shim + out[end + 1:]))
    print(f"wrote {CENTURION.name}: {len(edits)} edits")
    return 0


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd not in ("check", "centurion"):
        sys.exit(__doc__)
    sys.exit({"check": check, "centurion": centurion}[cmd]())
