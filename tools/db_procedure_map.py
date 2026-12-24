#!/usr/bin/env python3
"""DATABASE procedure map: CFG-walk dbswu.com, align to DBS.PAS names.

Entries: main prologue at 0x1F01 (LD SP,0100h) + frame sites (CD 47 05 =
CALL 00547h preceded by LD BC/LD HL) + every resolved CALL target found by
the walk. Reachability is computed by basic-block disassembly: each block
starts at a KNOWN boundary (entry or decoded branch target), so inline
string literals cannot desync it the way one linear sweep does.

Trampolines (CALL -> JP entry) are followed only when the JP sits inside
the code area [0x1F01, code_end); the data tail can contain 0xC3 bytes by
chance and must not be mistaken for a trampoline.

Statement coverage per procedure = reachable 0xFF (RST 38h) bytes, checked
against the source semicolon count (independent oracle).
"""
import re
import subprocess
import sys
import json
import collections
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
COM = sys.argv[1] if len(sys.argv) > 1 else str(ROOT / "work/dbswu.com")
SRC = sys.argv[2] if len(sys.argv) > 2 else str(ROOT / "samples/source/DBS.PAS")
MARKERS = sys.argv[3] if len(sys.argv) > 3 else None
OUT = ROOT / "analysis/database-procedures.json"
FILE2ADDR = 0x100
USER_START = 0x1F01
MAIN = 0x1300
data = open(COM, "rb").read()


def off(addr):
    return addr - FILE2ADDR


def disasm(addr, n):
    o = off(addr)
    tmp = "/tmp/dbpm.bin"
    open(tmp, "wb").write(data[o:o + n])
    r = subprocess.run(["z80dasm", "-a", "-g", hex(addr), tmp],
                       capture_output=True, text=True)
    out = []
    for line in r.stdout.splitlines():
        m = re.match(r"\t(.+?)\t+;([0-9A-Fa-f]+)\s*$", line)
        if m:
            out.append((int(m.group(2), 16), m.group(1).strip().lower()))
    # attach instruction lengths via consecutive addresses
    res = []
    for i, (a, op) in enumerate(out):
        ln = (out[i + 1][0] - a) if i + 1 < len(out) else 1
        if ln > 0:
            res.append((a, op, ln))
    return res


def parse_imm(op, a=None):
    m = re.search(r"([0-9a-f]+)[hH]$", op)
    if m:
        return int(m.group(1), 16)
    m = re.search(r"\$([+-])(\d+)$", op)
    if m and a is not None:
        return a + int(m.group(2)) * (1 if m.group(1) == "+" else -1)
    return None


# ---- code_end: byte after the LAST JP 01EEBh in the code area ----
jp_hits = [m.start() for m in re.finditer(b"\xc3\xeb\x1e", data)
           if m.start() >= off(USER_START)]
CODE_END = jp_hits[-1] + 3 + FILE2ADDR  # exclusive; main tail JP

entries = {USER_START}
# entry signature: procedure entries begin with `pop iy` (FD E1) directly
# after the previous routine's RET, or with a RST 38h statement marker after
# a RET for frameless entries. This is the layout truth; the CFG walk below
# only harvests CALL targets (runtime stats) and confirms reachability.
for a in range(off(USER_START) + 1, off(CODE_END)):
    prev = data[a - 1]
    if prev != 0xC9:
        continue
    ad = a + FILE2ADDR
    if data[a] == 0xFD and data[a + 1] == 0xE1:
        entries.add(ad)
    elif data[a] == 0xFF:
        entries.add(ad)

def resolve(t):
    """Follow one bare JP trampoline if inside code area."""
    if t is None or not (USER_START <= t < CODE_END):
        return None
    o = off(t)
    if data[o] == 0xC3:
        t2 = data[o + 1] | (data[o + 2] << 8)
        if USER_START <= t2 < CODE_END:
            return t2
        return None
    return t


reachable = set()
harvest = set()
cache = {}


def inst_at(a):
    if a not in cache:
        for (ia, op, ln) in disasm(a, 64):
            cache[ia] = (op, ln)
    return cache.get(a)


new = set(entries)
while new:
    todo = sorted(new)
    new = set()
    for e in todo:
        stack = [e]
        while stack:
            b = stack.pop()
            while USER_START <= b < CODE_END and b not in reachable:
                reachable.add(b)
                it = inst_at(b)
                if it is None:
                    break
                op, ln = it
                toks = op.split()
                head = toks[0] if toks else op
                if head.startswith("call"):
                    t = resolve(parse_imm(op, b))
                    if t:
                        harvest.add(t)
                    if t and t not in entries:
                        entries.add(t)
                        new.add(t)
                    b += ln
                elif re.fullmatch(r"jp [a-z]+?,\S+", op):
                    t = parse_imm(op, b)
                    if t and USER_START <= t < CODE_END:
                        stack.append(t)
                    b += ln
                elif head in ("jp", "jr"):
                    t = parse_imm(op, b)
                    if t is not None and USER_START <= t < CODE_END:
                        stack.append(t)
                    break
                elif op in ("ret", "halt", "reti", "retn"):
                    break
                else:
                    b += ln

# ---- boundary fixpoint: each routine's final terminator is followed by
# the next routine's entry (contiguous layout). Seed those boundaries.
TERM = ("ret", "halt", "reti", "retn")
for _round in range(12):
    added = set()
    for a in reachable:
        it = inst_at(a)
        if it is None:
            continue
        op, ln = it
        toks = op.split()
        head = toks[0] if toks else op
        term = (op in TERM) or head in ("jp", "jr")
        if not term:
            continue
        b = a + ln
        if USER_START <= b < CODE_END and b not in entries:
            if data[off(b)] == 0xFD and data[off(b) + 1] == 0xE1:
                added.add(b)
    if not added:
        break
    entries |= added
    todo = sorted(added)
    stack = list(todo)
    while stack:
        b = stack.pop()
        while USER_START <= b < CODE_END and b not in reachable:
            reachable.add(b)
            it = inst_at(b)
            if it is None:
                break
            op, ln = it
            toks = op.split()
            head = toks[0] if toks else op
            if head.startswith("call"):
                t = resolve(parse_imm(op, b))
                if t:
                    harvest.add(t)
                if t and t not in entries:
                    entries.add(t)
                b += ln
            elif re.fullmatch(r"jp [a-z]+?,\S+", op):
                t = parse_imm(op, b)
                if t and USER_START <= t < CODE_END:
                    stack.append(t)
                b += ln
            elif head in ("jp", "jr"):
                t = parse_imm(op, b)
                if t is not None and USER_START <= t < CODE_END:
                    stack.append(t)
                break
            elif op in TERM:
                break
            else:
                b += ln

# authoritative procedure entries = harvested CALL targets (layout boundary
# rules split mid-procedure cleanup paths); plus startup and main body.
entries = {USER_START} | set(harvest) | {0x61DD}
reachable = set()
todo = sorted(entries)
stack = list(todo)
while stack:
    b = stack.pop()
    while USER_START <= b < CODE_END and b not in reachable:
        reachable.add(b)
        it = inst_at(b)
        if it is None:
            break
        op, ln = it
        toks = op.split()
        head = toks[0] if toks else op
        if head.startswith("call"):
            b += ln
        elif re.fullmatch(r"jp [a-z]+?,\S+", op):
            t = parse_imm(op, b)
            if t and USER_START <= t < CODE_END:
                stack.append(t)
            b += ln
        elif head in ("jp", "jr"):
            t = parse_imm(op, b)
            if t is not None and USER_START <= t < CODE_END:
                stack.append(t)
            break
        elif op in TERM:
            break
        else:
            b += ln

entries = sorted(e for e in entries if USER_START <= e < CODE_END)
print(f"entries: {len(entries)} | CODE_END={hex(CODE_END)} | reachable: {len(reachable)}")

# ---- contiguous regions + per-region stats from reachable addresses ----
regions = []
for i, e in enumerate(entries):
    top = entries[i + 1] if i + 1 < len(entries) else CODE_END
    addrs = [a for a in reachable if e <= a < top]
    body = [a for a in addrs if data[off(a)] == 0xFF]
    ep = [a for a in addrs if data[off(a)] == 0xC3
          and (data[off(a) + 1] | (data[off(a) + 2] << 8)) == 0x561]
    main_exit = any(data[off(a)] == 0xC3
                    and (data[off(a) + 1] | (data[off(a) + 2] << 8)) == 0x1EEB
                    for a in addrs)
    tops = collections.OrderedDict()
    for a in sorted(set(addrs) - set(body) - set(ep)):
        for i2, (ia, op, ln) in enumerate(disasm(a, 4)):
            if ia != a:
                continue
            if op.split() and op.split()[0].startswith("call"):
                t = parse_imm(op)
                if t is not None and t < MAIN:
                    key = hex(t)
                    tops[key] = tops.get(key, 0) + 1
            break
    regions.append(dict(addr=e, top=top, size=top - e, ins=len(addrs),
                        rst=len(body), ep561=len(ep), main_exit=main_exit,
                        top_ops=list(tops)[:8]))

# ---- source names + semicolons ----
src = [l for l in open(SRC, encoding="latin-1").read().splitlines()
       if not l.strip().startswith("{")]
decls = [(i + 1, m.group(2)) for i, l in enumerate(src)
         for m in [re.match(r"\s*(PROCEDURE|FUNCTION)\s+([A-Za-z_]\w*)", l, re.I)]
         if m and not re.match(r"\s*(PROCEDURE|FUNCTION)\s+\w+\s*[:(]", l, re.I)]
semi = []
for k in range(len(decls)):
    s = decls[k][0]
    e = decls[k + 1][0] - 1 if k + 1 < len(decls) else len(src)
    semi.append(sum(l.count(";") for l in src[s:e]
                    if not re.match(r"\s*(\*|\{)", l)))

main_idx = next((i for i, r in enumerate(regions) if r["main_exit"]), None)
if MARKERS:
    mk = {k: int(v, 16) for k, v in json.load(open(MARKERS)).items()}
    # a marker literal lives inside its procedure's code region
    mreg = {}
    for nm, a in mk.items():
        for i, r in enumerate(regions):
            if r["addr"] <= a < r["top"]:
                mreg.setdefault(i, []).append(nm)
    aligned = []
    for i, r in enumerate(regions):
        if i == 0:
            name, conf = "startup", "layout"
        elif i in mreg:
            name, conf = ",".join(mreg[i]), "MARKER"
        elif i == main_idx:
            name, conf = "MAIN", "layout"
        else:
            name, conf = "block", "?"
        aligned.append((name, None, None, r, conf))
    for nm, a in sorted(mk.items(), key=lambda kv: kv[1]):
        pass
    print(f"{'#':>3} {'addr':>7} {'name':<20} {'byt':>5} {'ins':>5} {'rst':>4}"
          f"  runtime targets")
    CAT = {}
    try:
        for r_ in json.load(open(ROOT / "analysis/runtime-routines.json"))["routines"]:
            CAT[hex(int(r_["addr"].rstrip("h"), 16))] = r_["name"]
    except Exception:
        pass
    for i, (name, sline, sc, r, conf) in enumerate(aligned):
        tg = ", ".join(f"{k[2:]}h" + (f"({CAT[k][:14]})" if k in CAT else "")
                       for k in list(r["top_ops"])[:5])
        print(f"{i:>3} {r['addr']:>7x} {name:<20} {r['size']:>5} {r['ins']:>5}"
              f" {r['rst']:>4}  {tg}")
    ALIGNED = aligned
else:
    import math
    cands = [i for i in range(len(regions)) if i != 0 and i != main_idx]
    n, m = len(decls), len(cands)
    INF = 1e9
    def score(ri, pi):
        r = regions[ri]
        if r["ins"] < 2:
            return INF
        ratio = (r["rst"] + 1.0) / (semi[pi] + 1.0)
        return abs(math.log(ratio))
    dp = [[INF] * (m + 1) for _ in range(n + 1)]
    par = [[[-1, -1]] * (m + 1) for _ in range(n + 1)]
    dp[0][0] = 0.0
    for pi in range(1, n + 1):
        for ri in range(1, m + 1):
            if dp[pi][ri - 1] < dp[pi][ri]:
                dp[pi][ri] = dp[pi][ri - 1]
                par[pi][ri] = [-1, ri - 1]
            v = dp[pi - 1][ri - 1]
            if v < INF:
                v += score(cands[ri - 1], pi - 1) + 0.05
                if v < dp[pi][ri]:
                    dp[pi][ri] = v
                    par[pi][ri] = [pi - 1, ri - 1]
    assign = {}
    pi, ri = n, m
    while pi > 0:
        ppi, rri = par[pi][ri]
        if ppi == -1:
            ri -= 1
            continue
        assign[pi] = cands[rri]
        pi, ri = ppi, rri
    used = set(assign.values())
    pi_of = {v: k for k, v in assign.items()}
    aligned = []
    for i, r in enumerate(regions):
        if i == 0:
            name, sline, sc, conf = "startup", None, None, "layout"
        elif i == main_idx:
            name, sline, sc, conf = "MAIN", None, None, "layout"
        elif i in used:
            k = pi_of[i]
            name, sline, sc, conf = decls[k - 1][1], decls[k - 1][0], semi[k - 1], "DP"
        else:
            name, sline, sc, conf = "block", None, None, "?"
        aligned.append((name, sline, sc, r, conf))
    print(f"DP cost={dp[n][m]:.2f}")
    print(f"{'#':>3} {'addr':>7} {'name':<12} {'byt':>5} {'ins':>5} {'rst':>4}"
          f" {'src;':>5} ep  runtime targets")
    CAT = {}
    try:
        for r_ in json.load(open(ROOT / "analysis/runtime-routines.json"))["routines"]:
            CAT[hex(int(r_["addr"].rstrip("h"), 16))] = r_["name"]
    except Exception:
        pass
    for i, (name, sline, sc, r, conf) in enumerate(aligned):
        tg = ", ".join(f"{k[2:]}h" + (f"({CAT[k][:14]})" if k in CAT else "")
                       for k in list(r["top_ops"])[:5])
        print(f"{i:>3} {r['addr']:>7x} {name:<12} {r['size']:>5} {r['ins']:>5}"
              f" {r['rst']:>4} {str(sc):>5} {r['ep561']:>3} {tg}")
    ALIGNED = aligned

json.dump(dict(com=COM, user_start=hex(USER_START), code_end=hex(CODE_END),
               entries=len(entries), reachable=len(reachable),
               main_exit=hex(regions[main_idx]["addr"]) if main_idx is not None else None,
               regions=[dict(addr=hex(r["addr"]), **{k: v for k, v in r.items()
                        if k != "addr"}, name=n, src_line=sl, src_semicolons=sc,
                        confidence=c)
                        for (n, sl, sc, r, c) in aligned]),
          open(OUT, "w"), indent=1)
print(f"wrote {OUT}")
