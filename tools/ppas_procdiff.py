#!/usr/bin/env python3
# Per-procedure normalized instruction-stream diff between two PPAS builds.
# Usage: tools/ppas_procdiff.py <host> <dec> [com]
# Both names are work/<name>.memcode.bin images (see tools/ppas_mem); pass
# "com" when the DEC side was disk-compiled (work/<dec>.com + compile.log,
# e.g. INSTALL-family programs that cannot memory-compile). Procs matched
# by best similarity ratio (greedy, host order); clean = hunks==0.
# Canonical clean-metric tool (promoted from /tmp/proc_diff.py 2026-12-25
# after reference memcodes had to be regenerated; see analysis/gap-analysis.md).
import difflib, importlib.util, re, sys

spec = importlib.util.spec_from_file_location("ppd", "tools/ppas_decompile.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

def norm(ins):
    return ins.op + " " + re.sub(r"\b0*[0-9a-fA-F]+h\b", "X", ins.args)

def procs_of(name, from_com=False):
    if from_com:
        log = open(f"work/{name}.compile.log", errors="ignore").read()
        mm = re.search(r"Code:\s*(\d+) bytes \(([0-9A-Fa-f]+)-", log)
        n, base = int(mm.group(1)), int(mm.group(2), 16)
        raw = open(f"work/{name.lower()}.com", "rb").read()[base - 0x100: base - 0x100 + n]
        instrs = m.disasm_bytes(raw, base, name)
        # runtime calls are at 0100h-based addresses in the .COM;
        # collect_procs expects the PPAS-image (memcode) addresses
        for ins in instrs:
            ins.args = ins.args.replace("00647h", "00547h").replace("00661h", "00561h")
    else:
        instrs, raw, base = m.load_instrs(name)
    procs = m.collect_procs(instrs)
    out = {}
    for p in procs:
        if p.size is None or p.exit_addr is None:
            continue
        seg = [i for i in instrs if p.body_addr <= i.addr <= p.exit_addr]
        out[p.entry] = [norm(i) for i in seg]
    return out

h = procs_of(sys.argv[1])
d = procs_of(sys.argv[2], from_com=(len(sys.argv) > 3 and sys.argv[3] == "com"))
print(f"host procs: {len(h)}, dec procs: {len(d)}")
used = set()
for he, hseg in sorted(h.items()):
    best, best_r = None, -1.0
    for de, dseg in sorted(d.items()):
        if de in used:
            continue
        r = difflib.SequenceMatcher(None, hseg, dseg).ratio()
        if r > best_r:
            best, best_r = de, r
    if best is None:
        print(f"host {he:04X}: NO MATCH"); continue
    used.add(best)
    sm = difflib.SequenceMatcher(None, hseg, d[best])
    hunks = [op for op in sm.get_opcodes() if op[0] != "equal"]
    print(f"host {he:04X} -> dec {best:04X} ratio={best_r:.3f} hunks={len(hunks)}")
    for tag, i1, i2, j1, j2 in hunks[:4]:
        print(f"  {tag} h[{i1}:{i2}] d[{j1}:{j2}]")
        for k in range(max(0, i1-1), min(len(hseg), i2+1)):
            print(f"    H {k:3d} {hseg[k]}")
        for k in range(max(0, j1-1), min(len(d[best]), j2+1)):
            print(f"    D {k:3d} {d[best][k]}")
print("unmatched dec:", [f"{e:04X}" for e in d if e not in used])
