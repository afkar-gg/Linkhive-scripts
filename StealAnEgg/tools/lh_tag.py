"""Tag every lifted function of a MoonVeil build so runtime errors name the function that threw.

  python tools/lh_tag.py <obfuscated.lua> <tagged.lua>   writes the tagged copy; errors read "[LIFT 559] ..."
  python tools/lh_tag.py <obfuscated.lua> --show 559      prints that function's body

Run the tagged copy instead of the original, read the LIFT id from the console, then use --show to see its code.
"""
import json
import subprocess
import sys
from pathlib import Path

LUAU_AST = Path(__file__).resolve().parent.parent.parent.parent / "random" / "luau-ast.exe"

PRELUDE = (
    b'local __pack,__unpack=table.pack,table.unpack '
    b'local function __W(id,f)return function(...)local r=__pack(pcall(f,...))if r[1]then return __unpack(r,2,r.n)end '
    b'local m=r[2]if type(m)=="string"then if m:find("^%[LIFT")then m=m.." <"..id else m="[LIFT "..id.."] "..m end end error(m,0)end end '
    b'local function __T(id,f)return function(...)local r=__pack(f(...))if type(r[1])=="function"then r[1]=__W(id,r[1])end return __unpack(r,1,r.n)end end '
)


def lifted_spans(raw, path):
    tree = json.loads(subprocess.run([str(LUAU_AST), str(path)], capture_output=True, check=True).stdout)
    starts = [0]
    for line in raw.split(b"\n"):
        starts.append(starts[-1] + len(line) + 1)

    def offset(loc):
        a, b = loc.split(" - ")
        (l0, c0), (l1, c1) = (map(int, p.split(",")) for p in (a, b))
        return starts[l0] + c0, starts[l1] + c1

    table = tree["root"]["body"][0]["list"][0]["func"]["expr"]["expr"]
    return [offset(it["value"]["location"]) for it in table["items"] if it["value"]["type"] == "AstExprFunction"]


def main():
    src = Path(sys.argv[1])
    raw = src.read_bytes()
    spans = lifted_spans(raw, src)
    if sys.argv[2] == "--show":
        start, end = spans[int(sys.argv[3])]
        print(raw[start:end].decode("utf8", "replace"))
        return
    out = bytearray(raw)
    for i in range(len(spans) - 1, -1, -1):
        start, end = spans[i]
        out[end:end] = b")"
        out[start:start] = f"__T({i},".encode()
    at = out.index(b"\nreturn(") + 1
    out[at:at] = PRELUDE
    Path(sys.argv[2]).write_bytes(out)
    print(f"tagged {len(spans)} functions -> {sys.argv[2]}")


main()
