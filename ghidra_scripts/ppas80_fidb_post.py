# postScript: report what the stock "Function ID" analyzer learned
# from the PolyPascal-80 fidb (registered by ppas80_fidb_pre.py) after
# standard analysis created the functions.
#
# How a match LOOKS in 12.2 (verified in ApplyFidEntriesCommand.java):
# the function gets a plate comment "...\n<names>\nLibrary: <lib>",
# a bookmark, and a SourceType.ANALYSIS label. There is no
# getExternalFunction()/getLibrary() on Function in 12.2 -> scan
# fn.getComment().
#
# postScript usage:
#   ppas80_fidb_post.py <report_json> [lib_display_name]
import json
import sys

args = list(getScriptArgs())
report_json = args[0] if len(args) > 0 else None
lib_name = args[1] if len(args) > 1 else "PolyPascal-80"

# Fallback: the analyzer also runs as part of stock analysis; if for
# some reason it found nothing (e.g. fidb registered after its pass),
# invoke it directly over the whole image (it only relabels existing
# functions - harmless to call twice).
from ghidra.app.util.importer import MessageLog
from ghidra.feature.fid.analyzer import FidAnalyzer
from ghidra.program.model.address import AddressSet
from ghidra.util.task import ConsoleTaskMonitor

fm = currentProgram.getFunctionManager()
total = fm.getFunctionCount()


def count_hits():
    hits = []
    for fn in fm.getFunctions(True):
        c = fn.getComment()
        if c and lib_name in c:
            lines = [l for l in c.splitlines() if l.strip()]
            hits.append({"addr": str(fn.getEntryPoint()),
                         "name": fn.getName(),
                         "fid_comment": " | ".join(lines[1:3])})
    return hits


lib_hits = count_hits()
if not lib_hits:
    fid_an = FidAnalyzer()
    ok = fid_an.added(currentProgram,
                      AddressSet(toAddr(0),
                                 currentProgram.getMemory().getMaxAddress()),
                      ConsoleTaskMonitor(), MessageLog())
    print("ppas80_fidb_post: fallback FidAnalyzer.added -> %s" % ok)
    lib_hits = count_hits()

print("ppas80_fidb_post: %d/%d functions FID-matched to %s"
      % (len(lib_hits), total, lib_name))
for h in lib_hits[:10]:
    print("  %s %-24s %s" % (h["addr"], h["name"], h["fid_comment"]))

if report_json:
    with open(report_json, "w") as fh:
        json.dump({"program": currentProgram.getName(),
                   "functions_total": total,
                   "fid_matched": len(lib_hits),
                   "matches": lib_hits[:200]}, fh, indent=2)
