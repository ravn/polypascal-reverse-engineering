# Build a PolyPascal-80 Function ID database (.fidb) from analyzed
# PPAS-compiled programs in the current Ghidra project folder.
#
# postScript usage: run via analyzeHeadless -process over the SAVED
# PPASFIDB project, i.e. a second invocation after the -import pass
# that ran ppas80_identify.py (identify's functions are in the saved
# files; a postScript CANNOT save imported-unsaved files itself -
# DomainFileProxy.save raises ReadOnlyException).
#   ppas80_make_fidb.py <fidb_path> <report_json>
# The script runs once per imported program and REBUILDS the fidb each
# time; import order is filesystem-dependent, so only the final run
# (when every program is imported+saved) defines the shipped fidb.
# Re-opening the current program's DomainFile is safe: consumers share
# the object within the same repository session.
#
# VERIFIED API path (12.2, FunctionID-src.zip): FidFileManager
# .createNewFidDatabase -> addUserFidFile -> FidFile.getFidDB(True) ->
# new FidService().createNewLibraryFromPrograms(...) which opens each
# DomainFile itself; fidDb.saveDatabase persists.
import json
import sys

from java.io import File
from java.lang import System
from java.nio.file import Files, StandardCopyOption
from java.util import ArrayList

from ghidra.feature.fid.db import FidFilter, FidFileManager
from ghidra.feature.fid.service import FidService

args = list(getScriptArgs())
if len(args) < 1:
    print("usage: ppas80_make_fidb.py <fidb_path> [report_json]")
    sys.exit(1)
fidb_path = args[0]
report_json = args[1] if len(args) > 1 else None

# Unique temp db per build pass: FidFileManager has no removal API,
# so re-registering (or deleting) a path it still lists in-process
# breaks later createNewFidDatabase calls; a fresh path per pass does
# not. The final pass copies over the shipped name at the end.
tmp_path = fidb_path + ".tmp" + str(System.nanoTime())
tmp_file = File(tmp_path)

mgr = FidFileManager.getInstance()
mgr.createNewFidDatabase(tmp_file)
fid_file = mgr.addUserFidFile(tmp_file)
fid_db = fid_file.getFidDB(True)

# All analyzed .COM siblings in the project folder become sources.
# NB: currentProgram.getDomainFile().getParent() is null while the
# program is checked out during a headless postScript, so navigate
# the project data root instead (import placed files under
# <import-dir-name>/).
root = getProjectRootFolder()
folder = root.getFolder("fidb_src") or root
sources = ArrayList()
names = []
for df in folder.getFiles():
    if df.getName().lower().endswith(".com"):
        sources.add(df)
        names.append(df.getName())
# Safety net: if the current program's (saved) file is somehow not in
# the folder listing, add it. Do NOT save an imported-but-unsaved
# DomainFile from a postScript: DomainFileProxy.save throws
# ReadOnlyException "Location does not exist for a save operation",
# and getFileID() is null for it (NPE in Location.hashCode during
# ingest) -- which is why the driver runs this script in a SECOND
# -process pass over the SAVED project (identify's pass saves the
# files with all functions; headless saves after postScripts).
me = currentProgram.getDomainFile()
if me is not None and me.getName().lower().endswith(".com") \
        and me.getName() not in names:
    sources.add(me)
    names.append(me.getName())
print("ppas80_make_fidb: library sources = %s" % ", ".join(names))
if sources.isEmpty():
    # No saved files yet and no current file: nothing to do; the
    # per-program later runs ship the complete library. (No sys.exit:
    # SystemExit from a postScript marks the whole headless run as
    # failed.)
    print("ppas80_make_fidb: no sources yet, skipping this pass")
    fid_db.close()
else:
    # Filter must pin the exact language + compiler spec the library
    # was compiled for (buildCompilerSpecIDSet has no wildcard).
    filt = FidFilter("z80:LE:16:default", "default", None)
    svc = FidService()
    result = svc.createNewLibraryFromPrograms(
        fid_db,                # FidDB (write mode)
        "PolyPascal-80",       # library family name
        "V3.10",               # version
        "PPAS-80",             # variant
        sources,               # List<DomainFile>
        None,                  # per-function predicate: take all
        filt,                  # program filter
        None,                  # link libraries
        None,                  # common symbols (no pruning)
        monitor)
    try:
        fid_db.saveDatabase("ppas80 ingest", monitor)
    finally:
        fid_db.close()

    # Publish: last (complete) build overwrites the shipped fidb.
    Files.copy(File(tmp_path).toPath(), File(fidb_path).toPath(),
               StandardCopyOption.REPLACE_EXISTING)

    lib_rec = result.getLibraryRecord()
    n_added = result.getTotalAdded()
    print("ppas80_make_fidb: created %s (library=%s functions_added=%d)"
          % (fidb_path, lib_rec, n_added))
    if report_json:
        with open(report_json, "w") as fh:
            json.dump({"fidb": fidb_path, "sources": names,
                       "library": str(lib_rec),
                       "functions_added": n_added,
                       "functions_excluded": result.getTotalExcluded()},
                      fh, indent=2)
