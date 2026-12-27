#!/usr/bin/env python3
"""Match unnamed r_XXXX routines in samples/source/RUNTIME.ASM against
Herbert Oppmann's TP-RTL listings (tp3-decompiler/tp versionen/tp-rtl_*.lst)
using an address-masked Z80 opcode normalizer.
"""
from __future__ import annotations

import difflib
import json
import re
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RUNTIME_ASM = ROOT / "samples" / "source" / "RUNTIME.ASM"
PROGRAM_COM = ROOT / "work" / "program.com"
CATALOGUE = ROOT / "analysis" / "runtime-routines.json"
SYM_FILE = ROOT / "symbols" / "PPAS.SYM"
TP_DIR = ROOT / "tp3-decompiler" / "tp versionen"

TP_VERSIONS = [
    ("300", TP_DIR / "tp-rtl_300.lst", TP_DIR / "tp300" / "turbo.com"),
    ("200", TP_DIR / "tp-rtl_200.lst", TP_DIR / "tp200" / "turbo.com"),
    ("100", TP_DIR / "tp-rtl_100.lst", TP_DIR / "tp100" / "TURBO.COM"),
]

MAX_INSNS = 32


def z80_insn_token(mem: bytes, off: int) -> tuple[str, int]:
    """Decode one Z80 instruction at mem[off] into (normalized_token, length).

    Masks 16-bit absolute addresses/immediates as 'nn' and 8-bit relative
    jump displacements as 'r8' so relocated code matches across builds.
    Keeps opcodes, 8-bit constants, RST targets, ports, and IX/IY+d exact.
    """
    if off >= len(mem):
        return ("EOF", 1)
    op = mem[off]

    def b1(i: int) -> int:
        return mem[off + i] if off + i < len(mem) else 0

    # CB prefix: always 2 bytes, no addresses
    if op == 0xCB:
        return (f"CB:{b1(1):02X}", 2)

    # ED prefix
    if op == 0xED:
        op2 = b1(1)
        if op2 in (0x43, 0x4B, 0x53, 0x5B, 0x63, 0x6B, 0x73, 0x7B):
            return (f"ED:{op2:02X},nn", 4)  # ld (nn),dd / ld dd,(nn)
        return (f"ED:{op2:02X}", 2)

    # DD / FD (IX / IY) prefixes
    if op in (0xDD, 0xFD):
        op2 = b1(1)
        if op2 == 0xCB:
            # DDCB d op3 / FDCB d op3 (4 bytes: disp at +2, op at +3)
            return (f"{op:02X}CB:{b1(2):02X}:{b1(3):02X}", 4)
        if op2 == 0x21:  # ld ix/iy, nn
            return (f"{op:02X}:21,nn", 4)
        if op2 in (0x22, 0x2A):  # ld (nn),ix / ld ix,(nn)
            return (f"{op:02X}:{op2:02X},nn", 4)
        if op2 == 0x36:  # ld (ix+d), n
            return (f"{op:02X}:36,{b1(2):02X},{b1(3):02X}", 4)
        if op2 in (
            0x34, 0x35,
            0x46, 0x4E, 0x56, 0x5E, 0x66, 0x6E, 0x7E,
            0x70, 0x71, 0x72, 0x73, 0x74, 0x75, 0x77,
            0x86, 0x8E, 0x96, 0x9E, 0xA6, 0xAE, 0xB6, 0xBE,
        ):
            return (f"{op:02X}:{op2:02X},{b1(2):02X}", 3)
        # Note: DD/FD + another DD/FD/ED falls through cleanly as prefix + 1
        return (f"{op:02X}:{op2:02X}", 2)

    # Unprefixed 3-byte instructions with 16-bit immediate / address (nn)
    if op in (
        0x01, 0x11, 0x21, 0x31,  # ld dd, nn
        0x22, 0x2A, 0x32, 0x3A,  # ld (nn),hl/a / ld hl/a,(nn)
        0xC2, 0xC3, 0xC4,        # jp nz, jp, call nz
        0xCA, 0xCC, 0xCD,        # jp z, call z, call
        0xD2, 0xD4, 0xDA, 0xDC,  # jp nc, call nc, jp c, call c
        0xE2, 0xE4, 0xEA, 0xEC,  # jp po, call po, jp pe, call pe
        0xF2, 0xF4, 0xFA, 0xFC,  # jp p, call p, jp m, call m
    ):
        return (f"{op:02X},nn", 3)

    # Unprefixed 2-byte relative jumps (mask displacement as r8)
    if op in (0x10, 0x18, 0x20, 0x28, 0x30, 0x38):
        return (f"{op:02X},r8", 2)

    # Unprefixed 2-byte instructions with 8-bit immediate / port
    if op in (
        0x06, 0x0E, 0x16, 0x1E, 0x26, 0x2E, 0x36, 0x3E,  # ld r, n
        0xC6, 0xCE, 0xD3, 0xD6, 0xDB, 0xDE,              # alu n, out/in (n)
        0xE6, 0xEE, 0xF6, 0xFE,                          # and/xor/or/cp n
    ):
        return (f"{op:02X},{b1(1):02X}", 2)

    # All other unprefixed instructions are 1 byte
    return (f"{op:02X}", 1)


def decode_seq(
    mem: bytes,
    start_off: int,
    end_off: int,
    max_insns: int = MAX_INSNS,
    stop_on_term: bool = True,
) -> list[str]:
    """Decode normalized instruction tokens from mem[start_off:end_off]."""
    tokens: list[str] = []
    off = start_off
    limit = min(end_off, len(mem))
    while off < limit and len(tokens) < max_insns:
        tok, length = z80_insn_token(mem, off)
        tokens.append(tok)
        off += length
        # Stop at unconditional ret (C9) or jp nn (C3) when inside a routine
        if stop_on_term and tok in ("C9", "C3,nn") and len(tokens) >= 2:
            break
    return tokens


@dataclass
class TPRoutine:
    version: str
    addr: int
    name: str
    comment: str
    tokens: list[str]


def parse_tp_lst(version: str, lst_path: Path, bin_path: Path) -> list[TPRoutine]:
    """Parse code labels and their opcode sequences from an SLR Z80ASM .lst."""
    tp_bin = bin_path.read_bytes()
    lines = lst_path.read_text(errors="replace").splitlines()
    lbl_re = re.compile(
        r"^\s*\d+\s+([0-9A-F]{4})\s+.{12}[A ]([A-Za-z_$.][A-Za-z0-9_$.]*):(.*)$"
    )
    data_re = re.compile(r"^\s*(?:DEFB|DEFW|DEFS|EQU|DEFC)\b", re.I)

    entries: list[tuple[int, str, str, bool]] = []
    recent_comments: list[str] = []

    for line in lines:
        # Track comment lines immediately preceding a label
        stripped = line.strip()
        if ";" in line and not lbl_re.match(line):
            # Extract trailing/standalone comment if it looks like prose
            cpart = line.split(";", 1)[1].strip()
            if cpart and not set(cpart) <= set("-=* "):
                recent_comments.append(cpart)
                recent_comments = recent_comments[-2:]
            continue

        m = lbl_re.match(line)
        if not m:
            if stripped and not stripped.startswith(";"):
                recent_comments.clear()
            continue

        addr = int(m.group(1), 16)
        name = m.group(2)
        rest = m.group(3).strip()
        is_data = bool(data_re.match(rest))

        inline_comment = ""
        if ";" in rest:
            inline_comment = rest.split(";", 1)[1].strip()
        comment = inline_comment or " | ".join(recent_comments)
        recent_comments.clear()

        if addr >= 0x0100:
            entries.append((addr, name, comment[:100], is_data))

    # Deduplicate by (addr, name), preserving order
    entries.sort(key=lambda e: e[0])
    routines: list[TPRoutine] = []
    for i, (addr, name, comment, is_data) in enumerate(entries):
        if is_data:
            continue
        start_off = addr - 0x0100
        if start_off < 0 or start_off >= len(tp_bin):
            continue
        next_addr = entries[i + 1][0] if i + 1 < len(entries) else addr + 128
        # If multiple aliases share the same addr, advance to next distinct addr
        j = i + 1
        while j < len(entries) and entries[j][0] == addr:
            j += 1
        next_addr = entries[j][0] if j < len(entries) else addr + 128
        end_off = min(len(tp_bin), max(start_off + 1, next_addr - 0x0100))
        tokens = decode_seq(tp_bin, start_off, end_off)
        if len(tokens) >= 2:
            routines.append(TPRoutine(version, addr, name, comment, tokens))
    return routines


def load_known_ppas_addrs() -> set[int]:
    """Collect known routine/label boundaries in RUNTIME.ASM."""
    addrs: set[int] = set()
    if CATALOGUE.exists():
        data = json.loads(CATALOGUE.read_text())
        for r in data.get("routines", []):
            a = r.get("address")
            if isinstance(a, str):
                addrs.add(int(a.rstrip("hH"), 16))
            elif isinstance(a, int):
                addrs.add(a)
    if SYM_FILE.exists():
        for line in SYM_FILE.read_text(errors="replace").splitlines():
            m = re.match(r"^\s*([0-9A-Fa-f]{4})\s+", line)
            if m:
                addrs.add(int(m.group(1), 16))
    for m in re.finditer(r"^r_([0-9A-Fa-f]{4}):", RUNTIME_ASM.read_text(), re.M):
        addrs.add(int(m.group(1), 16))
    addrs.add(0x1F0E)
    return addrs


def score_pair(q: list[str], t: list[str]) -> tuple[float, float, int]:
    """Return (prefix_ratio, seq_ratio, prefix_len) for query vs target."""
    lim = min(len(q), len(t))
    pref = 0
    while pref < lim and q[pref] == t[pref]:
        pref += 1
    pref_ratio = pref / max(1, len(q))
    seq_ratio = difflib.SequenceMatcher(None, q, t, autojunk=False).ratio()
    return (pref_ratio, seq_ratio, pref)


def classify(q_len: int, pref_ratio: float, seq_ratio: float, pref_len: int) -> str:
    if seq_ratio >= 0.999 and q_len >= 4:
        return "EXACT-OPCODES"
    if (pref_ratio >= 0.85 and pref_len >= 4) or seq_ratio >= 0.85 or pref_len >= 8:
        return "STRONG"
    if seq_ratio >= 0.60 or pref_len >= 4:
        return "PARTIAL"
    return "NO-MATCH"


def main() -> None:
    ppas_bin = PROGRAM_COM.read_bytes()[:0x1E0E]
    known_addrs = sorted(load_known_ppas_addrs())

    r_labels = sorted(
        {int(m.group(1), 16) for m in re.finditer(r"^r_([0-9A-Fa-f]{4}):", RUNTIME_ASM.read_text(), re.M)}
    )

    tp_by_ver: dict[str, list[TPRoutine]] = {}
    for ver, lst_p, bin_p in TP_VERSIONS:
        tp_by_ver[ver] = parse_tp_lst(ver, lst_p, bin_p)
        print(f"Loaded TP {ver}: {len(tp_by_ver[ver])} code routines from {lst_p.name}")

    all_tp = tp_by_ver["300"] + tp_by_ver["200"] + tp_by_ver["100"]

    counts = {"EXACT-OPCODES": 0, "STRONG": 0, "PARTIAL": 0, "NO-MATCH": 0}
    rows: list[str] = []

    for addr in r_labels:
        start_off = addr - 0x0100
        # Next boundary strictly above addr
        nxt = next((a for a in known_addrs if a > addr), 0x1F0E)
        end_off = min(len(ppas_bin), max(start_off + 1, nxt - 0x0100))
        q_tokens = decode_seq(ppas_bin, start_off, end_off)

        # Prefer TP 300 on ties by searching 300 -> 200 -> 100
        best = None
        best_key = (-1.0, -1.0, -1)
        for tr in all_tp:
            pr, sr, pl = score_pair(q_tokens, tr.tokens)
            ver_bonus = 0.001 if tr.version == "300" else 0.0
            key = (pr + ver_bonus, sr + ver_bonus, pl)
            if key > best_key:
                best_key = key
                best = (tr, pr, sr, pl)

        assert best is not None
        tr, pr, sr, pl = best
        tier = classify(len(q_tokens), pr, sr, pl)
        counts[tier] += 1
        comment = tr.comment.replace("|", "/").strip()
        if len(comment) > 55:
            comment = comment[:52] + "..."
        rows.append(
            f"| `r_{addr:04X}` | {len(q_tokens)} | {tier} | "
            f"`{tr.name}` (TP{tr.version} `{tr.addr:04X}h`) | "
            f"{pl}/{len(q_tokens)} pref, {sr:.0%} seq | {comment} |"
        )

    print("\nSummary:", ", ".join(f"{k}={v}" for k, v in counts.items()), f"(total={len(r_labels)})")
    print()
    print("| PPAS | Insns | Tier | Best TP-RTL Match | Score | Oppmann Note |")
    print("|---|---:|---|---|---|---|")
    for row in rows:
        print(row)


if __name__ == "__main__":
    main()
