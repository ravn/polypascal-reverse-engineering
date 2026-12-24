#!/usr/bin/env python3
"""Trace one procedure's decompilation: emitted lines + full traceback.

  tools/ppas_trace.py <name> <entry-hex>    # e.g. install2 7378

Parses the procedure at the given entry address in isolation and prints
the generated source lines emitted before the failure, followed by the
complete Python traceback if parsing raised. This is the bisect tool for
root-causing a DECOMPILE FAIL family (see analysis/reconstruction-plan.md
for the INSTALL families A-K).
"""
import importlib.util
import sys

spec = importlib.util.spec_from_file_location(
    "ppd", "tools/ppas_decompile.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

if len(sys.argv) != 3:
    sys.exit("usage: tools/ppas_trace.py <name> <entry-hex>")
name, target = sys.argv[1].lower(), int(sys.argv[2], 16)
instrs, raw, base = m.load_instrs(name)
procs = m.collect_procs(instrs, raw, base)
pm = {p.entry: p for p in procs}
if target not in pm:
    sys.exit(f"no proc at {target:#06x}; entries: "
             + " ".join(f"{e:#06x}" for e in sorted(pm)))
p = pm[target]
pre = m.Dec(instrs, raw, base)
pre.procs = pm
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
import traceback
try:
    for line in pre.parse_block({end_addr}, "  "):
        print(line)
except Exception:
    traceback.print_exc()
