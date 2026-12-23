#!/usr/bin/env python3
"""Count executed statements in a {$U+} program via the RST 38h handler.

$U+ inserts RST 38h before every statement; init installs a jump at
0038h to the handler at 01E04h (see analysis/flags.md). This script
patches the handler in a compiled .COM to increment a counter at
F000h and RET, runs the patched copy under cpmemu with
--save-memory, and reports the count from the memory dump.

The handler is byte-identical across generated programs, so the
patch is safe as long as the first 8 bytes at file offset 0x1D04
(address 01E04h) are CD 6C 02 7C B5 C8 3A EF. The script verifies
this signature before patching.

Usage: tools/trace_u.py work/PROGRAM.com
"""
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SIG = bytes.fromhex("cd6c027cb5c83aef00f5af32ef00cd8c02f1")
PATCH = bytes([
    0x2A, 0x00, 0xF0,          # LD HL,(F000h)
    0x23,                      # INC HL (flags unaffected)
    0x22, 0x00, 0xF0,          # LD (F000h),HL
    0x7C, 0xB5,                # LD A,H; OR L  (test low half == 0)
    0x20, 0x07,                # JR NZ,+7 (skip high-half increment)
    0x2A, 0x02, 0xF0,          # LD HL,(F002h)
    0x23,                      # INC HL
    0x22, 0x02, 0xF0,          # LD (F002h),HL
    0xC9,                      # RET
])  # 32-bit counter at F000h-F003h


def main():
    if len(sys.argv) != 2:
        sys.exit("usage: tools/trace_u.py work/PROGRAM.com")
    com = Path(sys.argv[1])
    data = bytearray(com.read_bytes())
    if data[0x1D04:0x1D04 + len(SIG)] != SIG:
        sys.exit(f"handler signature mismatch at 01E04h in {com}; "
                 "refusing to patch")
    patched = com.with_name(com.stem + "_trace.com")
    data[0x1D04:0x1D04 + len(PATCH)] = PATCH
    patched.write_bytes(bytes(data))
    mem = patched.with_suffix(".mem.bin")
    out = subprocess.run(
        ["docker", "run", "-i", "--rm",
         "--mount", f"type=bind,source={ROOT / 'work'},target=/work",
         "-w", "/work", "polypascal-cpmemu:latest",
         f"--save-memory=/work/{mem.name}", patched.name],
        stdin=open(ROOT / "work" / "empty.txt", "rb"),
        capture_output=True, text=True, check=True,
    ).stdout
    print(out.strip().splitlines()[-1] if out.strip() else "")
    raw = mem.read_bytes()[0xF000:0xF004]
    count = raw[0] | (raw[1] << 8) | (raw[2] << 16) | (raw[3] << 24)
    print(f"statements executed: {count}")


if __name__ == "__main__":
    main()
