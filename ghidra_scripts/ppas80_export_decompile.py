# Export the Ghidra decompiler output of every function to a text file.
# postScript ppas80_export_decompile.py <out-file.txt>
#
# DecompileResults is an interface: Jython exposes only class members, so
# isSuccessful()/decompiledSuccessfully() are not reachable. We rely on the
# object graph being null/throwing on failure instead.
from ghidra.app.decompiler import DecompInterface
from ghidra.util.task import ConsoleTaskMonitor

_a = list(getScriptArgs())
out_path = _a[0] if _a else "work/ghidra/decompiled.txt"
monitor = ConsoleTaskMonitor()
decomp = DecompInterface()
decomp.openProgram(currentProgram)
fm = currentProgram.getFunctionManager()

ok = fail = 0
EOFR = 0x1F01

def repair_overlaps():
    """Drop spurious instructions nested inside earlier ones; a single
    overlap aborts the whole function with 'Bad instruction count exceeded'.
    Runs here (not in identify) because the renames below reflow and can
    re-create the overlap."""
    listing = currentProgram.getListing()
    removed = []
    for _ in range(5):
        bad = []
        prev = None
        for ins in listing.getInstructions(currentProgram.getMemory(), True):
            if prev is not None and ins.getMinAddress() <= prev.getMaxAddress():
                bad.append(ins.getMinAddress())
            else:
                prev = ins
        if not bad:
            break
        for a in bad:
            removeInstructionAt(a)
            removed.append(str(a))
    return removed

funcs = list(fm.getFunctions(True))  # snapshot: we mutate functions below
with open(out_path, "w") as fh:
    for f in funcs:
        fh.write("=== %s @ %s ===\n" % (f.getName(), f.getEntryPoint()))
        try:
            res = decomp.decompileFunction(f, 30, monitor)
            df = res.getDecompileOutput().getDecompiledFunction() \
                if hasattr(res, "getDecompileOutput") \
                else res.getDecompiledFunction()
            if df is None:
                # maybe an overlap formed: repair and retry once
                rem = repair_overlaps()
                if rem:
                    print("repaired overlaps:", rem)
                    res = decomp.decompileFunction(f, 30, monitor)
                    df = res.getDecompiledFunction()
            if df is None:
                fh.write("<<decompile failed>>\n")
                fail += 1
            else:
                fh.write(df.getC())
                ok += 1
        except Exception, exc:
            fh.write("<<exception: %s>>\n" % exc)
            fail += 1
        fh.write("\n")
print("ppas80_export_decompile: wrote", out_path,
      "ok=", ok, "fail=", fail)
