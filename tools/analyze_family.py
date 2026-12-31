#!/usr/bin/env python3
"""Analyze Z80 COMPAS / PolyPascal / Turbo Pascal compiler binaries.

Inspects size, SHA-256, entry jump (edofs), pstwd magic, banner strings,
terminal config name, pairwise runtime-prefix similarity, org/INSTALL.COM
runtime matching, and the PolyPascal-80 V3.10 body_id split (0x3400+).
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
if str(Path(__file__).resolve().parent) not in sys.path:
    sys.path.insert(0, str(Path(__file__).resolve().parent))

from match_tp_rtl import z80_insn_token  # noqa: E402

PPAS_MODULES = [
    ("01_RUNTIME",   0x0225, 0x1E01),  # 0325H..1F00H
    ("03_MONITOR",   0x1FD0, 0x2B3A),  # 20D0H..2C39H
    ("04_EDITOR",    0x2B3A, 0x3B30),  # 2C3AH..3C2FH
    ("05_COMP_DECL", 0x3B30, 0x4960),  # 3C30H..4A5FH
    ("06_COMP_STMT", 0x4960, 0x5428),  # 4A60H..5527H
    ("07_COMP_EXPR", 0x5428, 0x60C6),  # 5528H..61C5H
    ("08_COMP_GEN",  0x60C6, 0x685D),  # 61C6H..695CH
]

TARGETS = [
    ("COMPAS 2.21 (CR7, 30005253)", ROOT / "archive_cache/compas_family/COMPAS_221_30005253_893ff3fc5.COM"),
    ("COMPAS 3.02 (30004602)", ROOT / "archive_cache/compas_family/COMPAS_302_30004602_86dc56e95.COM"),
    ("COMPAS 3.02 (CR7, 30005254)", ROOT / "archive_cache/compas_family/COMPAS_302_30005254_ba4326ffa.COM"),
    ("COMPAS 3.03 (JET80, 30002857)", ROOT / "archive_cache/Bits30002857_COMPAS-80_V3.03_JET80_AMPEX210/COMPAS.COM"),
    ("COMPAS 3.03 (Butler, 30004605)", ROOT / "archive_cache/Bits30004605_COMPAS_v3.03/COMPAS.COM"),
    ("PolyPascal 3.10 (org/PPAS.COM)", ROOT / "org/PPAS.COM"),
    ("PolyPascal 3.10 (RC700, 30005922)", ROOT / "archive_cache/ppas_variants/PPAS_30005922_7d4890f57.COM"),
    ("PolyPascal 3.10 (Piccolo, 30003066)", ROOT / "archive_cache/ppas_variants/PPAS_30003066_e72cf7502.COM"),
    ("PolyPascal 3.10 (Butler, 30004325)", ROOT / "archive_cache/ppas_variants/PPAS_30004325_662d86116.COM"),
    ("PolyPascal 3.10 (JET80, 30002863)", ROOT / "archive_cache/ppas_variants/PPAS_30002863_29b528571.COM"),
    ("org/INSTALL.COM (shipped)", ROOT / "org/INSTALL.COM"),
    ("Turbo Pascal 1.00", ROOT / "tp3-decompiler/tp versionen/tp100/TURBO.COM"),
    ("Turbo Pascal 2.00", ROOT / "tp3-decompiler/tp versionen/tp200/turbo.com"),
    ("Turbo Pascal 2.00A", ROOT / "tp3-decompiler/tp versionen/tp200/turbo20a.com"),
    ("Turbo Pascal 3.00", ROOT / "tp3-decompiler/tp versionen/tp300/turbo.com"),
    ("Turbo Pascal 3.01", ROOT / "tp3-decompiler/tp versionen/tp301/TURBO.COM"),
]

BANNER_RE = re.compile(
    rb"(?:COMPAS|PolyPascal|TURBO|Turbo Pascal|Copyright)[^\x00\r\n]{4,90}",
    re.I,
)


BLS_NAS = ROOT / "archive_cache/bls_pascal/Blspas.nas"
BLS13_NAS = ROOT / "archive_cache/bls_pascal/blspascal13.nas"
BLS_COM = ROOT / "archive_cache/bls_pascal/BLSPAS.COM"
NAS_LINE_RE = re.compile(r"^\s*([0-9A-Fa-f]{4})\s+((?:[0-9A-Fa-f]{2}(?:\s+|$)){8})")


def decode_nas(path: Path) -> bytes:
    """Decode Nascom .nas / T-dump hex lines into raw bytes."""
    mem: dict[int, int] = {}
    for line in path.read_text(encoding="ascii", errors="ignore").splitlines():
        m = NAS_LINE_RE.match(line)
        if m:
            addr = int(m.group(1), 16)
            for k, tok in enumerate(m.group(2).split()):
                mem[addr + k] = int(tok, 16)
    lo, hi = min(mem), max(mem)
    return bytes(mem.get(a, 0) for a in range(lo, hi + 1))


def mask_runtime(data: bytes, prefix_len: int) -> bytearray:
    """Return runtime prefix [0..prefix_len) with pstwd and config head zeroed."""
    buf = bytearray(data[:prefix_len])
    if len(buf) >= 5:
        buf[3:5] = b"\x00\x00"
    if len(buf) >= 364:
        buf[32:364] = b"\x00" * (364 - 32)
    return buf


def extract_termname(data: bytes) -> str:
    """Read Pascal shortstring at file offset 0x20 (mem 0120h) if plausible."""
    if len(data) < 64:
        return "-"
    n = data[32]
    if n == 0:
        return "<unconfigured>"
    if n > 31:
        return f"<len={n}>"
    raw = data[33 : 33 + n]
    if all(0x20 <= b < 0x7F for b in raw):
        return raw.decode("ascii")
    return f"<non-ascii len={n}>"


def extract_banners(data: bytes) -> list[str]:
    """Find readable compiler/copyright banner strings in the binary."""
    out: list[str] = []
    seen: set[str] = set()
    for m in BANNER_RE.finditer(data):
        s = m.group(0).decode("ascii", errors="replace").strip()
        if any(k in s.lower() for k in ("compas", "polypascal", "turbo", "copyright")):
            if s not in seen:
                seen.add(s)
                out.append(s)
    return out[:4]


def inspect_binary(label: str, path: Path) -> dict:
    data = path.read_bytes()
    sha9 = hashlib.sha256(data).hexdigest()[:9]
    entry_jp = struct.unpack_from("<H", data, 1)[0] if data[0] == 0xC3 else None
    pstwd = struct.unpack_from("<H", data, 3)[0]
    prefix_len = (entry_jp - 0x0100) if entry_jp and 0x0200 <= entry_jp <= 0x4000 else 0
    build_id = (
        hashlib.sha256(mask_runtime(data, prefix_len)).hexdigest()[:9]
        if prefix_len and len(data) >= prefix_len
        else "-"
    )
    return {
        "label": label,
        "path": str(path.relative_to(ROOT)),
        "size": len(data),
        "sha9": sha9,
        "edofs": entry_jp,
        "pstwd": pstwd,
        "build_id": build_id,
        "termname": extract_termname(data),
        "banners": extract_banners(data),
        "data": data,
    }


def diff_summary(a: dict, b: dict) -> dict:
    """Compare masked runtime prefixes of two binaries."""
    pa = (a["edofs"] - 0x0100) if a["edofs"] else 0
    pb = (b["edofs"] - 0x0100) if b["edofs"] else 0
    n = min(pa, pb, len(a["data"]), len(b["data"]))
    ma = mask_runtime(a["data"], n)
    mb = mask_runtime(b["data"], n)
    eq = sum(1 for x, y in zip(ma, mb) if x == y)
    return {
        "a": a["label"],
        "b": b["label"],
        "compared": n,
        "equal": eq,
        "pct": (100.0 * eq / n) if n else 0.0,
    }


def analyze_v310_body_split(ours: dict, piccolo: dict) -> dict:
    """Inspect where V3.10 body_id f95b292b7 vs ba33aae40 actually differ."""
    da, db = ours["data"], piccolo["data"]
    assert len(da) == len(db) == 28416
    # Mask tail config window [edofs+3-256 .. edofs+3+2+54] = [0x1E04..0x1F3B]
    # Use the exact 312-B tail window from tools/fingerprint.py: edofs+3-256 .. edofs+3+56
    start = 0x1E01
    diff_offsets = [i for i in range(start, len(da)) if da[i] != db[i]]
    # Group into contiguous or <=8-byte-gap runs
    runs: list[tuple[int, int]] = []
    for off in diff_offsets:
        if not runs or off > runs[-1][1] + 8:
            runs.append((off, off + 1))
        else:
            runs[-1] = (runs[-1][0], off + 1)

    buckets = {
        "0x1E01..0x2C39 (tail+monitor)": sum(1 for i in diff_offsets if 0x1E01 <= i < 0x2B3A),
        "0x2B3A..0x3B2F (editor)": sum(1 for i in diff_offsets if 0x2B3A <= i < 0x3B30),
        "0x3B30..0x685C (compiler)": sum(1 for i in diff_offsets if 0x3B30 <= i < 0x685D),
        "0x685D..0x6EFF (tables)": sum(1 for i in diff_offsets if i >= 0x685D),
    }

    # Find largest runs
    top_runs = sorted(runs, key=lambda r: r[1] - r[0], reverse=True)[:10]
    return {
        "total_diff_bytes": len(diff_offsets),
        "num_runs": len(runs),
        "buckets": buckets,
        "top_runs": [
            {
                "file_range": f"0x{s:04X}..0x{e:04X}",
                "mem_range": f"{s+0x100:04X}H..{e+0x100:04X}H",
                "len": e - s,
                "diff_count": sum(1 for i in diff_offsets if s <= i < e),
            }
            for s, e in top_runs
        ],
    }


def kgram_at(data: bytes, off: int, k: int = 6) -> tuple[str, ...] | None:
    """Decode k consecutive address-masked Z80 instructions starting at off."""
    toks: list[str] = []
    cur = off
    n = len(data)
    for _ in range(k):
        if cur >= n:
            return None
        tok, ln = z80_insn_token(data, cur)
        toks.append(tok)
        cur += ln
    return tuple(toks)


def all_kgram_tokens(data: bytes, start: int = 0x200, k: int = 6) -> set[tuple[str, ...]]:
    """Collect k-instruction address-masked sequences from every byte offset in data[start:]."""
    out: set[tuple[str, ...]] = set()
    limit = len(data) - k
    for off in range(start, limit):
        kg = kgram_at(data, off, k)
        if kg is not None:
            out.add(kg)
    return out


def seq_kgram_tokens(data: bytes, lo: int, hi: int, k: int = 6) -> set[tuple[str, ...]]:
    """Decode linear Z80 instructions in [lo, hi) and return unique k-instruction tuples."""
    toks: list[str] = []
    cur = lo
    while cur < hi:
        tok, ln = z80_insn_token(data, cur)
        toks.append(tok)
        cur += ln
    if len(toks) < k:
        return set()
    return {tuple(toks[i : i + k]) for i in range(len(toks) - k + 1)}


def analyze_masked_modules(by_label: dict[str, dict], k: int = 6) -> dict:
    """Compare each disasm/ module of org/PPAS.COM against family binaries (address-masked)."""
    ours = by_label["PolyPascal 3.10 (org/PPAS.COM)"]["data"]
    compare_cols = [
        ("COMPAS 3.02", "COMPAS 3.02 (CR7, 30005254)"),
        ("COMPAS 3.03", "COMPAS 3.03 (JET80, 30002857)"),
        ("PPAS Piccolo", "PolyPascal 3.10 (Piccolo, 30003066)"),
        ("TP 1.00", "Turbo Pascal 1.00"),
        ("TP 2.00", "Turbo Pascal 2.00"),
        ("TP 3.00", "Turbo Pascal 3.00"),
        ("TP 3.01", "Turbo Pascal 3.01"),
    ]
    target_sets = {
        short: all_kgram_tokens(by_label[full]["data"], 0x200, k)
        for short, full in compare_cols
        if full in by_label
    }
    extra_cols: list[str] = []
    if BLS_COM.exists():
        target_sets["BLS 1.0"] = all_kgram_tokens(BLS_COM.read_bytes(), 0x0, k)
        extra_cols.append("BLS 1.0")
    if BLS_NAS.exists():
        target_sets["BLS 1.2"] = all_kgram_tokens(decode_nas(BLS_NAS), 0x0, k)
        extra_cols.append("BLS 1.2")
    if BLS13_NAS.exists():
        target_sets["BLS 1.3"] = all_kgram_tokens(decode_nas(BLS13_NAS), 0x0, k)
        extra_cols.append("BLS 1.3")
    all_cols = extra_cols + [s for s, _ in compare_cols]
    rows: list[dict] = []
    all_mod_grams: set[tuple[str, ...]] = set()
    for mod_name, lo, hi in PPAS_MODULES:
        grams = seq_kgram_tokens(ours, lo, hi, k)
        all_mod_grams |= grams
        scores = {
            short: round(100.0 * len(grams & tset) / len(grams), 1) if grams else 0.0
            for short, tset in target_sets.items()
        }
        rows.append({"module": mod_name, "kgrams": len(grams), "scores": scores})
    total_scores = {
        short: round(100.0 * len(all_mod_grams & tset) / len(all_mod_grams), 1)
        for short, tset in target_sets.items()
    }
    return {"k": k, "cols": all_cols, "rows": rows, "total": total_scores}


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--json", action="store_true", help="Emit JSON summary")
    args = ap.parse_args()

    items = [inspect_binary(lbl, p) for lbl, p in TARGETS if p.exists()]

    pairs = [
        ("COMPAS 2.21 (CR7, 30005253)", "COMPAS 3.02 (30004602)"),
        ("COMPAS 3.02 (30004602)", "COMPAS 3.02 (CR7, 30005254)"),
        ("COMPAS 3.02 (30004602)", "COMPAS 3.03 (JET80, 30002857)"),
        ("COMPAS 3.03 (JET80, 30002857)", "COMPAS 3.03 (Butler, 30004605)"),
        ("COMPAS 3.03 (JET80, 30002857)", "PolyPascal 3.10 (org/PPAS.COM)"),
        ("COMPAS 3.02 (30004602)", "Turbo Pascal 1.00"),
        ("COMPAS 3.02 (30004602)", "Turbo Pascal 2.00"),
        ("COMPAS 3.02 (30004602)", "Turbo Pascal 3.00"),
        ("PolyPascal 3.10 (org/PPAS.COM)", "Turbo Pascal 3.00"),
        ("org/INSTALL.COM (shipped)", "COMPAS 2.21 (CR7, 30005253)"),
        ("org/INSTALL.COM (shipped)", "COMPAS 3.02 (30004602)"),
        ("org/INSTALL.COM (shipped)", "COMPAS 3.03 (JET80, 30002857)"),
        ("org/INSTALL.COM (shipped)", "PolyPascal 3.10 (org/PPAS.COM)"),
    ]
    by_label = {x["label"]: x for x in items}
    pair_results = [
        diff_summary(by_label[a], by_label[b])
        for a, b in pairs
        if a in by_label and b in by_label
    ]

    v310_split = analyze_v310_body_split(
        by_label["PolyPascal 3.10 (org/PPAS.COM)"],
        by_label["PolyPascal 3.10 (Piccolo, 30003066)"],
    )
    masked_mods = analyze_masked_modules(by_label, k=6)

    if args.json:
        clean = [{k: v for k, v in x.items() if k != "data"} for x in items]
        print(
            json.dumps(
                {
                    "binaries": clean,
                    "runtime_pairs": pair_results,
                    "v310_body_split": v310_split,
                    "masked_modules": masked_mods,
                },
                indent=2,
            )
        )
        return

    print("=== Z80 COMPAS / PolyPascal / Turbo Pascal Binaries ===")
    print(f"{'Label':36} {'Size':>6} {'SHA9':>9} {'edofs':>6} {'pstwd':>6} {'build_id':>9} {'Terminal'}")
    print("-" * 105)
    for x in items:
        ed = f"0x{x['edofs']:04X}" if x["edofs"] else "  -   "
        print(
            f"{x['label']:36} {x['size']:6d} {x['sha9']:>9} {ed:>6} "
            f"0x{x['pstwd']:04X} {x['build_id']:>9} {x['termname']}"
        )

    print("\n=== Banners ===")
    for x in items:
        print(f"  {x['label']}: {x['banners']}")

    print("\n=== Runtime Prefix Similarity (masked pstwd + config head) ===")
    for pr in pair_results:
        print(f"  {pr['a']:34} vs {pr['b']:34} -> {pr['equal']:4d}/{pr['compared']:4d} ({pr['pct']:5.1f}%)")

    print("\n=== PolyPascal 3.10 body_id split (org/PPAS.COM vs Piccolo 30003066) ===")
    print(f"  Total differing bytes >= 0x1E01: {v310_split['total_diff_bytes']} across {v310_split['num_runs']} runs")
    for k, v in v310_split["buckets"].items():
        print(f"    {k}: {v} bytes")
    print("  Top differing runs:")
    for r in v310_split["top_runs"]:
        print(f"    {r['file_range']} ({r['mem_range']}): span {r['len']} B, {r['diff_count']} diffs")

    print(f"\n=== Address-masked Z80 {masked_mods['k']}-insn similarity per disasm/ module ===")
    cols = masked_mods["cols"]
    print(f"  {'Module':13} {'Seqs':>5} " + " ".join(f"{c:>12}" for c in cols))
    print("  " + "-" * (20 + 13 * len(cols)))
    for row in masked_mods["rows"]:
        vals = " ".join(f"{row['scores'][c]:11.1f}%" for c in cols)
        print(f"  {row['module']:13} {row['kgrams']:5d} {vals}")
    tot_vals = " ".join(f"{masked_mods['total'][c]:11.1f}%" for c in cols)
    print("  " + "-" * (20 + 13 * len(cols)))
    print(f"  {'ALL MODULES':13} {'':5} {tot_vals}")


if __name__ == "__main__":
    main()
