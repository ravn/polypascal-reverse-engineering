# Ghidra postScript: identify a CP/M .COM as PolyPascal-80 (PPAS) output
# and seed the program with our accumulated knowledge.
#
# Headless usage (see tools/ghidra_demo.sh):
#   analyzeHeadless <projdir> PPAS80_<NAME> -import samples/generated/<NAME>.COM \
#     -processor z80:LE:16:default -loader BinaryLoader -loader-baseAddr 0x100 \
#     -scriptPath /proj/ghidra_scripts \
#     -postScript ppas80_identify.py /proj/analysis/runtime-routines.json \
#         /proj/org/PPAS.COM /proj/work/ghidra/<name>_identify.json \
#     -postScript ppas80_export_decompile.py /proj/work/ghidra/<name>_decompiled.txt
#
# Evidence hierarchy (analysis/fingerprinting.md):
#   1. entry stub: 0x100 = C3 lo hi (JP) into the runtime zone [0x1E00,0x2000)
#   2. the runtime prefix [0x100,0x1E01) is byte-identical to org/PPAS.COM
#      for our pins -> deterministic vendor/compiler identification
#   3. structural oracle: every 0xCD (CALL imm16) target inside the program
#      body [0x1E01,end) is a PPAS procedure entry (PPAS calls procedures
#      directly), so we can seed ALL procedure functions without guessing
#      prologue idioms.
#
# Jython 2.7 (Ghidra Jython extension). Plain GhidraScript globals are used.

import json

_a = list(getScriptArgs())
ROUTINES_JSON = _a[0] if len(_a) > 0 else "analysis/runtime-routines.json"
PPAS_REF = _a[1] if len(_a) > 1 else "org/PPAS.COM"
REPORT = _a[2] if len(_a) > 2 else "work/ghidra/identify_report.json"

def gb(a):
    return currentProgram.getMemory().getByte(a)

EOFR = 0x1F01          # VERIFIED-BINARY: runtime ends / program origin
MAX_OFF = currentProgram.getMemory().getMaxAddress().getOffset()
END = MAX_OFF + 1
verdict_notes = []

# ---------------------------------------------------------------- entry stub
entry_bytes = [gb(toAddr(a)) & 0xFF for a in range(0x100, 0x108)]
entry_target = entry_bytes[1] | (entry_bytes[2] << 8)
entry_ok = (entry_bytes[0] == 0xC3 and 0x1E00 <= entry_target < 0x2000)

# ------------------------------------------- runtime prefix vs org/PPAS.COM
ref = open(PPAS_REF, "rb").read()
same = 0
diffs = []
# loaded program addr X maps to file offset X-0x100 (BinaryLoader base).
for off in range(0x100, EOFR):
    a = gb(toAddr(off)) & 0xFF
    r = ord(ref[off - 0x100])
    if a == r:
        same += 1
    else:
        diffs.append(off)
# 0x103-0x104 hold the pstwd magic word patched per program; everything
# else in the runtime window must match for an exact identification.
KNOWN_PATCH = {0x103, 0x104}


def set_func_comment(target, text):
    """Jython hides 1-arg setComment(String); find it by reflection."""
    methods = target.getClass().getMethods()
    for i in range(len(methods)):
        m = methods[i]
        if str(m.getName()) == "setComment" and len(m.getParameterTypes()) == 1:
            argv = Array.newInstance(Object, 1)
            argv[0] = text
            try:
                m.invoke(target, argv)
            except Exception:
                pass
            return
identical_prefix = all(d in KNOWN_PATCH for d in diffs)

verdict = ("PPAS-compiled: runtime prefix byte-identical to org/PPAS.COM "
           "and entry stub JP into runtime zone (prefix identical except "
           "known pstwd patch bytes)"
           if identical_prefix and entry_ok else
           "PPAS-like (entry stub JP into runtime zone); runtime prefix "
           "differs from org/PPAS.COM at %d offsets %s (different PPAS "
           "build?)" % (len(diffs), map(hex, diffs[:10])))

# -------------------------------------------------- disassemble everything
# Per-address disassembly: the bulk DisassembleCommand silently stopped
# after the first instruction in the body region.
# Disassemble only where no instruction already COVERS the byte: decoding
# inside an existing instruction creates overlaps which break the decompiler
# ("Bad instruction count exceeded" in MAIN).
for a in range(0x100, END):
    addr = toAddr(a)
    if getInstructionContaining(addr) is None:
        try:
            disassemble(addr)
        except Exception:
            pass

# Repair: a later-decoded spurious instruction can sit inside an earlier
# multi-byte one (e.g. 1fda inside CD-call at 1fd8); the decompiler then
# aborts the whole function with "Bad instruction count exceeded".
listing = currentProgram.getListing()
for _ in range(5):
    bad = []
    prev = None
    it = listing.getInstructions(currentProgram.getMemory(), True)
    for ins in it:
        if prev is not None and ins.getMinAddress() < prev.getMaxAddress():
            bad.append(ins.getMinAddress())
        else:
            prev = ins
    if not bad:
        break
    for a in bad:
        removeInstructionAt(a)
        verdict_notes.append("removed overlapping instr at %s" % a)

# Deterministic seeding: drop every auto-analysis function, then create
# our own (entry, MAIN, runtime routines, CALL targets) AFTER full
# disassembly, so bodies come from flow on a clean listing.
for f in list(currentProgram.getFunctionManager().getFunctions(True)):
    removeFunctionAt(f.getEntryPoint())

if getFunctionAt(toAddr(0x100)) is None:
    try:
        createFunction(toAddr(0x100), "PPAS_ENTRY")
    except Exception, exc:
        verdict_notes.append("entry createFunction: %s" % exc)
# MAIN must be created BEFORE the runtime routines: ppas_exit's flow at
# 0x1EEB otherwise flows into 0x1F01 and swallows the program body.
ex = getFunctionAt(toAddr(EOFR))
if ex is not None:
    removeFunctionAt(toAddr(EOFR))
try:
    createFunction(toAddr(EOFR), "MAIN")
except Exception, exc:
    verdict_notes.append("main createFunction: %s" % exc)

# ------------------------------------------- seed runtime routine functions
routines = json.load(open(ROUTINES_JSON))["routines"]
named = 0
skipped = []
for r in routines:
    a = r["address"].lower().rstrip("h")
    try:
        addr = toAddr(int(a, 16))
    except Exception:
        continue
    name = (r.get("name_or_note") or "").split(";")[0].strip()
    if not name or name.startswith("XXXX") or "unnamed" in name:
        continue
    name = "".join(c if (c.isalnum() or c == "_") else "_" for c in name)
    name = ("ppas_" + name.lower())[:60]
    if getFunctionAt(addr) is not None:
        continue
    try:
        createFunction(addr, name)
        named += 1
        listing = currentProgram.getListing()
        u = listing.getUndefinedDataAt(addr)
        # comment lands on the disassembled instruction at the entry
        ins = listing.getInstructionAt(addr)
        if ins is not None:
            set_func_comment(ins, "PPAS runtime: " + str(r.get("evidence", "")))
    except Exception, exc:
        skipped.append((a, str(exc)))

# -------------------------------------------------- CALL targets = procs
fm = currentProgram.getFunctionManager()
call_targets = {}
i = EOFR
while i + 2 < END:
    if gb(toAddr(i)) & 0xFF == 0xCD:
        t = (gb(toAddr(i + 1)) & 0xFF) | ((gb(toAddr(i + 2)) & 0xFF) << 8)
        if EOFR <= t < END:
            call_targets.setdefault(t, []).append(i)
    i += 1
made = 0
for t, sites in call_targets.items():
    if getFunctionAt(toAddr(t)) is not None:
        continue
    try:
        createFunction(toAddr(t), "proc_%X" % t)
        made += 1
    except Exception, exc:
        skipped.append((hex(t), str(exc)))

# ------------------------------------------------------------- report json
report = {
    "file": currentProgram.getName(),
    "size": int(MAX_OFF) - 0xFF,
    "identify": {
        "verdict": verdict,
        "entry_bytes": " ".join("%02X" % b for b in entry_bytes),
        "entry_jp": hex(entry_target),
        "prefix_vs_ppas": {"same": same, "diff_count": len(diffs),
                           "diff_offsets": [hex(d) for d in diffs[:20]]},
    },
    "runtime_named": named,
    "call_target_funcs": made,
    "call_targets_total": len(call_targets),
    "functions_total": fm.getFunctionCount(),
    "skipped": skipped[:20],
    "notes": verdict_notes,
}
out = open(REPORT, "w")
out.write(json.dumps(report, indent=1, sort_keys=True))
out.close()
print("ppas80_identify:", json.dumps(report, indent=1, sort_keys=True))
