# UNTESTED in this repository (Ghidra is pinned as a submodule but not
# built/run here). Run inside Ghidra 12.2 (Python scripting) after
# loading a PolyPascal-80 generated .COM at load address 0x0100.
# Prompts for analysis/codegen-patterns.json, then scans initialized
# memory for each byte template ('??' = any byte, '**' = any run) and
# creates a label + pre-comment for every match.
from ghidra.program.model.listing import CodeUnit
from ghidra.program.model.symbol import SourceType

currentProgram = getCurrentProgram()
listing = currentProgram.getListing()
memory = currentProgram.getMemory()
symbolTable = currentProgram.getSymbolTable()

chosen = askFile("Select analysis/codegen-patterns.json", True)
if chosen is None:
    print("No pattern file selected; aborting.")
    raise SystemExit(0)

import json

with open(chosen.getAbsolutePath(), "r") as fh:
    patterns = json.load(fh)["patterns"]


def match_at(data, template, start):
    """Return end index of a match at start, or None. '**' backtracks."""
    def rec(ti, p):
        if ti == len(template):
            return p
        tok = template[ti]
        if tok == "**":
            for end in range(p, len(data) + 1):
                r = rec(ti + 1, end)
                if r is not None:
                    return r
            return None
        if p >= len(data):
            return None
        if tok == "??" or data[p] == int(tok, 16):
            return rec(ti + 1, p + 1)
        return None

    return rec(0, start)


applied = set()
total = 0
for pat in patterns:
    name = "ppas_" + pat["id"]
    for block in memory.getBlocks():
        if not block.isInitialized():
            continue
        data = bytearray(block.getSize())
        block.getBytes(block.getStart(), data)
        for start in range(len(data) + 1):
            end = match_at(data, pat["template"], start)
            if end is None or (block.getStart(), start) in applied:
                continue
            addr = block.getStart().add(start)
            symbolTable.createLabel(addr, name, SourceType.USER_DEFINED)
            listing.setComment(addr, CodeUnit.PRE_COMMENT,
                               "PolyPascal-80 construct: " + pat["construct"]
                               + " -- " + pat.get("note", ""))
            applied.add((block.getStart(), start))
            total += 1
print("Applied %d pattern hit(s) from %d pattern(s)." % (total, len(patterns)))
