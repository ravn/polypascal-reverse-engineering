#!/usr/bin/env python3
"""Identify a PPAS-family CP/M binary: which compiler build installed it,
which terminal config it carries, and whether it is the compiler itself or
a program compiled by it.

Why this works (all VERIFIED-BINARY, see analysis/installer.md):
  * Every .COM produced by a given PPAS build starts with the same
    0x1E01-byte prefix (addresses 0x100..0x1F00: entry jump, runtime,
    config head). The only per-file byte difference inside the prefix is
    the pstwd magic at file 3-4 ($9090 in installer-configured PPAS,
    $0000 in compiled programs). sha256 of the prefix with bytes 3-4
    zeroed = compiler BUILD ID.
  * The config head (file 32..363) is the INSTALL record copied in at
    install time: termname+geometry+escape sequences. Matching it against
    INSTALL.DAT records identifies the exact database slot used.
  * Bytes 3-4 also classify the file: $9090 -> installer-configured
    (the compiler itself), $0000 -> compiled program (or not PPAS).

Usage:
    python3 tools/fingerprint.py file.COM [...]        # table + details
    python3 tools/fingerprint.py --update-db file.COM ...  # write DB
    python3 tools/fingerprint.py --json file.COM ...

Exit code 0 on success, 2 if a file is clearly not PPAS-family.
"""
import hashlib
import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DB_PATH = ROOT / "analysis" / "fingerprints.json"
DAT_PATH = ROOT / "org" / "INSTALL.DAT"

PREFIX_LEN = 0x1E01  # file bytes [0,0x1E01) == addresses 0x100..0x1F00
PSTWD_OFF = 3

# (name, offset in file, total field width incl length byte).
# gxyss/gxyts are str4 (5 B); all other strings are str8 (9 B).
STR8_FIELDS = [
    ("gxyls", 66, 9), ("gxyss", 75, 5), ("gxyts", 80, 5),
    ("clhs", 88, 9), ("cess", 97, 9), ("cels", 106, 9), ("ilns", 115, 9),
    ("dlns", 124, 9), ("rons", 133, 9), ("rofs", 142, 9), ("ions", 151, 9),
    ("iofs", 160, 9), ("uons", 169, 9), ("uofs", 178, 9), ("bons", 187, 9),
    ("bofs", 196, 9), ("aofs", 205, 9),
]


def short(data, off):
    n = data[off]
    if n > 31:
        n = 0  # tolerate a corrupt length rather than crash on junk
    return data[off + 1:off + 1 + n].decode("latin-1")


def fingerprint(path):
    data = Path(path).read_bytes()
    if len(data) < PREFIX_LEN:
        return {"file": str(path), "ppas_family": False,
                "reason": f"smaller than prefix ({len(data)} B)"}
    f1, edofs = struct.unpack_from("<BH", data, 0)
    pstwd = struct.unpack_from("<H", data, PSTWD_OFF)[0]
    termname = short(data, 32)
    norm = bytearray(data[:PREFIX_LEN])
    norm[PSTWD_OFF] = norm[PSTWD_OFF + 1] = 0
    # the config head (file 32..363) is per-install data, not per-build code:
    # zero it so INSTALL-patched copies of ONE build share a build id.
    norm[32:364] = bytes(332)
    build_id = hashlib.sha256(bytes(norm)).hexdigest()[:9]
    # body hash: compiler code above the runtime prefix, with the per-tail
    # config window (rdelay..exts, 312 B) zeroed. Meaningful for PPAS
    # copies only - a compiled program's body is its own code.
    body = bytearray(data[PREFIX_LEN:])
    t = (edofs + 3 - 256) - PREFIX_LEN
    if 0 <= t < len(body):
        body[t:t + 312] = bytes(min(312, len(body) - t))
    body_id = hashlib.sha256(bytes(body)).hexdigest()[:9]
    blob = data[:0x2100]
    ver = re.findall(rb"PolyPascal.{0,12}?(\d+\.\d+)", blob, re.S)
    # entry must be a jump into plausible code space; termname length byte sane
    fam = f1 == 0xC3 and 0x100 <= edofs <= 0x3000 and data[32] <= 31
    return {
        "file": str(path),
        "size": len(data),
        "ppas_family": bool(fam),
        "kind": "configured-PPAS" if pstwd == 0x9090 else (
            "compiled-program" if pstwd == 0 else "unknown"),
        "entry_jump": f"{f1:02X} {edofs & 0xFF:02X} {edofs >> 8:02X}",
        "edofs": f"0x{edofs:04X}",
        "pstwd": f"0x{pstwd:04X}",
        "build_id": build_id,
        "body_id": body_id,
        "termname": termname,
        "width": data[64], "height": data[65],
        "sequences": {n: short(data, o) for n, o, _w in STR8_FIELDS
                      if short(data, o) != ""},
        "version_strings": sorted({v.decode() for v in ver}),
        "unconfigured_marker": b"unconfigured copy" in data,
    }


def match_dat(fp, dat_recs):
    """Byte-identical match against INSTALL.DAT records; returns
    (slot, differing field names) or None.

    A DAT record (590 B) = head-part termname..f3 (332 B at file 32)
    SPLICED TO tail-part rdelay+altkey (258 B at file 0x1E04), because
    INSTALL.DAT stores the record contiguously while the COM keeps the
    two blocks apart (VERIFIED: org/PPAS.COM == DAT record 3, 590/590)."""
    data = Path(fp["file"]).read_bytes()
    edofs = int(fp["edofs"], 16)
    tail = edofs + 3 - 256  # file offset of rdelay (see installer.md)
    want = data[32:32 + 332] + data[tail:tail + 258]
    for idx, rec in dat_recs.items():
        if rec[:590] == want:
            return idx, []
    # fall back to termname-only match so the user still learns the DB slot
    for idx, rec in dat_recs.items():
        n = rec[0]
        if n <= 31 and rec[:32] == want[:32]:
            diffs = [n for n, o, w in STR8_FIELDS
                     if want[o - 32:o - 32 + w] != rec[o - 32:o - 32 + w]]
            return idx, diffs
    return None


def main(argv):
    update = "--update-db" in argv
    json_mode = "--json" in argv
    files = [a for a in argv if not a.startswith("--")]
    if not files:
        print(__doc__)
        return 2
    dat_recs = {}
    if DAT_PATH.exists():
        raw = DAT_PATH.read_bytes()[4:]
        for i in range(40):
            rec = raw[i * 590:(i + 1) * 590]
            if rec[0] and rec[1:1 + rec[0]].strip(b"\x00") != b"":
                dat_recs[i] = rec
    fps = []
    bad = False
    for f in files:
        fp = fingerprint(f)
        if not fp["ppas_family"]:
            print(f"{f}: NOT PPAS-family ({fp.get('reason', 'no entry jump / termname')})",
                  file=sys.stderr)
            bad = True
            continue
        m = match_dat(fp, dat_recs)
        fp["dat_slot"] = m[0] if m else None
        fp["dat_diffs"] = m[1] if m else None
        fps.append(fp)
    if update:
        existing = json.loads(DB_PATH.read_text()) if DB_PATH.exists() else {"builds": {}}
        for fp in fps:
            b = existing["builds"].setdefault(fp["build_id"], {})
            seen = set(b.get("seen_in", [])); seen.add(fp["file"])
            b["seen_in"] = sorted(seen)
            b["body_ids"] = sorted(set(b.get("body_ids", []) + [fp["body_id"]]))
            b["version_strings"] = fp["version_strings"]
            b["termnames"] = sorted(set(b.get("termnames", []) + [fp["termname"]]))
        DB_PATH.write_text(json.dumps(existing, indent=2, sort_keys=True) + "\n")
        print(f"wrote {DB_PATH}", file=sys.stderr)
    if json_mode:
        print(json.dumps(fps, indent=2))
    else:
        for fp in fps:
            print(f"\n=== {fp['file']} ({fp['size']} B) — {fp['kind']}")
            print(f"  build id  : {fp['build_id']}  body id: {fp['body_id']}"
                  f"   entry {fp['entry_jump']} -> {fp['edofs']}"
                  f"   pstwd {fp['pstwd']}")
            print(f"  version(s): {', '.join(fp['version_strings']) or '-'}"
                  f"   unconfigured-marker: {fp['unconfigured_marker']}")
            print(f"  terminal  : {fp['termname']!r} {fp['width']}x{fp['height']}"
                  f"   INSTALL.DAT slot: {fp['dat_slot']}"
                  + (f" (differs in {fp['dat_diffs']})" if fp['dat_diffs'] else ""))
            seqs = ", ".join(f"{k}={v!r}" for k, v in list(fp["sequences"].items())[:6])
            print(f"  sequences : {seqs} ... ({len(fp['sequences'])} set)")
    return 2 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
