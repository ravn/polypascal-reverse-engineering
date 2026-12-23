#!/usr/bin/env python3
"""Compare compiler and generated COM images for an identical leading region.

Usage:
  python tools/compare_prefix.py PPAS.COM sample1.COM sample2.COM

This reports byte facts only. It does NOT claim that the common prefix is
necessarily the runtime boundary; validate the result with multiple samples.
"""
from pathlib import Path
import argparse
import hashlib
import json
import sys

def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()

def common_prefix(a: bytes, b: bytes) -> int:
    n = min(len(a), len(b))
    i = 0
    while i < n and a[i] == b[i]:
        i += 1
    return i

def mismatch_ranges(a: bytes, b: bytes, limit=100):
    ranges = []
    i = 0
    n = min(len(a), len(b))
    while i < n and len(ranges) < limit:
        if a[i] == b[i]:
            i += 1
            continue
        start = i
        while i < n and a[i] != b[i]:
            i += 1
        ranges.append({"start": start, "end_exclusive": i, "length": i-start})
    return ranges

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("compiler", type=Path)
    ap.add_argument("programs", nargs="+", type=Path)
    ap.add_argument("--json", dest="json_path", type=Path,
                    help="write machine-readable report")
    args = ap.parse_args()

    compiler = args.compiler.read_bytes()
    report = {
        "compiler": {
            "path": str(args.compiler),
            "size": len(compiler),
            "sha256": sha256(compiler),
        },
        "programs": [],
        "warning": "Common prefix is not proof of runtime boundary."
    }

    print(f"Compiler: {args.compiler} ({len(compiler)} bytes)")
    print(f"SHA256:   {sha256(compiler)}")
    for p in args.programs:
        data = p.read_bytes()
        cp = common_prefix(compiler, data)
        row = {
            "path": str(p),
            "size": len(data),
            "sha256": sha256(data),
            "common_prefix_bytes": cp,
            "first_mismatch_offset": cp if cp < min(len(compiler), len(data)) else None,
            "compiler_longer_than_program": len(compiler) > len(data),
            "mismatch_ranges_first_100": mismatch_ranges(compiler, data),
        }
        report["programs"].append(row)
        print(f"\nProgram:  {p} ({len(data)} bytes)")
        print(f"SHA256:   {sha256(data)}")
        print(f"Prefix:   {cp} bytes (0x{cp:X})")
        if cp < min(len(compiler), len(data)):
            print(f"Mismatch: file offset 0x{cp:X}")
        else:
            print("No mismatch within shorter file.")
    if args.json_path:
        args.json_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
        print(f"\nWrote {args.json_path}")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
