#!/usr/bin/env python3
"""Hex-listing of decoded instructions in an address window.

  tools/ppas_dump.py <name> <lo-hex> <hi-hex>   # e.g. install2 7378 73f0

Uses the same z80dasm decode pass as the decompiler (so islands,
relative jumps and immediates read identically to ppas_trace.py
input). The "dig before probing" tool: re-read the exact bytes at a
hunk in the memcode before theorising about a codegen divergence.
"""
import importlib.util
import sys

spec = importlib.util.spec_from_file_location(
    "ppd", "tools/ppas_decompile.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

if len(sys.argv) != 4:
    sys.exit("usage: tools/ppas_dump.py <name> <lo-hex> <hi-hex>")
instrs, raw, base = m.load_instrs(sys.argv[1].lower())
lo, hi = int(sys.argv[2], 16), int(sys.argv[3], 16)
for i in instrs:
    if lo <= i.addr < hi:
        print(f"{i.addr:#06x}: {i.op} {i.args}".rstrip())
