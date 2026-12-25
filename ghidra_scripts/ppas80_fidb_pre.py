# preScript: the ONLY things a vanilla Ghidra import cannot know about
# a raw CP/M .COM: (1) which FID library to consult, (2) where code
# starts. Everything else (function creation, FID matching) is left to
# stock Ghidra analysis + the stock "Function ID" analyzer, which
# FidAnalyzer.added() only applies to EXISTING functions (verified in
# source: it never creates functions), so registration must happen
# BEFORE analysis.
#
# preScript usage:
#   ppas80_fidb_pre.py <fidb_path> <eofr_hex>
import sys

from java.io import File

from ghidra.app.cmd.disassemble import DisassembleCommand
from ghidra.feature.fid.db import FidFileManager

args = list(getScriptArgs())
if len(args) < 2:
    print("usage: ppas80_fidb_pre.py <fidb_path> <eofr_hex>")
    sys.exit(1)
fidb_path, eofr = args[0], args[1]

if not File(fidb_path).isFile():
    print("ppas80_fidb_pre: FATAL fidb missing: %s (build stage "
          "failed?)" % fidb_path)
    raise RuntimeError("fidb missing")
fid_file = FidFileManager.getInstance().addUserFidFile(File(fidb_path))
print("ppas80_fidb_pre: registered %s" % fid_file.getPath())

# Program origin: CP/M .COM has no header/entry hint for Ghidra.
# EOFR (0x1F01 for our pins) is the single seed; disassembling from
# it lets the stock analyzers (Call-Fixup, Create Function, Subroutine
# References) grow the rest, then Function ID matches by hash.
entry = toAddr(int(eofr, 16))
currentProgram.getSymbolTable().addExternalEntryPoint(entry)
DisassembleCommand(entry, None, True).applyTo(currentProgram)
print("ppas80_fidb_pre: entry %s disassembled, %d instructions"
      % (eofr, currentProgram.getListing().getNumInstructions()))
