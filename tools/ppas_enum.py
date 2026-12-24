#!/usr/bin/env python3
"""Per-proc decompiler health check: OK/FAIL table for a memcode image.

  tools/ppas_enum.py <name>      # work/<name>.memcode.bin (e.g. install2)

Each collected procedure is parsed in isolation (parse_block to its exit,
with the FUNCTION result-slot tail trimmed). FAIL lines carry the first
exception — the enumeration metric (N OK / M FAIL) is what the anti-loop
rule tracks between decompiler rounds. Complements ppas_trace.py (single
proc, full traceback) and ppas_dump.py (raw disasm listing).
"""
import importlib.util
import sys

spec = importlib.util.spec_from_file_location(
    "ppd", "tools/ppas_decompile.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

name = sys.argv[1].lower() if len(sys.argv) > 1 else "install2"
instrs, raw, base = m.load_instrs(name)
dec = m.Dec(instrs, raw, base)
procs = m.collect_procs(instrs, raw, base)
dec.procs = {p.entry: p for p in procs}
print(f"{len(procs)} procs")
nok = nfail = 0
for p in sorted(procs, key=lambda p: p.entry):
    if p.size is None or p.body_idx is None:
        continue
    pre = m.Dec(instrs, raw, base)
    pre.procs = dec.procs
    pre.i = next(k for k, ins in enumerate(pre.ins) if ins.addr == p.body_addr)
    pre.cur_proc = p
    end_addr = p.exit_addr
    if p.result_slot is not None:
        j = next(k for k, ins in enumerate(pre.ins) if ins.addr == p.exit_addr)
        if pre.ins[j - 3].op == "ld" \
                and pre.ins[j - 3].args == f"hl,{p.result_slot:05x}h" \
                and pre.ins[j - 2].op == "call" \
                and pre.ins[j - 2].args == "0056bh" \
                and pre.ins[j - 1].op == "exx":
            end_addr = pre.ins[j - 3].addr
    try:
        pre.parse_block({end_addr}, "  ")
        print(f"{p.entry:#06x} OK")
        nok += 1
    except Exception as e:
        print(f"{p.entry:#06x} FAIL {type(e).__name__}: {e}")
        nfail += 1
print(f"SUMMARY {name}: {nok} OK / {nfail} FAIL")
