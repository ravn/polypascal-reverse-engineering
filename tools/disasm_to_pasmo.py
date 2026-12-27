#!/usr/bin/env python3
"""Convert analysis/runtime-disasm.asm (z80dasm -a output) into an
annotated pasmo source that re-assembles to the byte-identical
runtime prefix.

Ground truth: work/program.com, file offsets 0..0x1E0D (addresses
0x0100..0x1E0D), verified byte-identical to work/arith.com over the
same range (first difference at 0x1E0E, the per-program patch
region). The disasm file must be regenerated from that ground truth
first:  python3 tools/disasm_prefix.py work/program.com

What the conversion does:
  - org 0100h; every instruction line becomes a pasmo line.
  - Addresses 0x0103..0x0263 (the INSTALL config head: edofs/pstwd,
    f2, termname, geometry, escape sequences) are emitted as db
    bytes from the ground truth, not as instructions -- z80dasm
    decoded them as code, but they are data copied verbatim into
    every generated .COM.
  - Relative jumps (jr/djnz $+N / $-N / $) become label references
    L_XXXX; a label is emitted at every jump target. Target =
    jump address + offset (z80dasm's $ is the jump instruction's
    own address, verified at 0272h: $+22 -> 0288h `ld l,a`).
    Asserted to land on an instruction start; a violation means
    the disassembler walked wrong.
  - Routine addresses from analysis/runtime-routines.json get a
    comment + label: the vendor name from symbols/PPAS.SYM where
    one exists (e.g. WRITE_INTEGER), else r_XXXX. Vendor-named
    addresses outside the catalogue keep their name too.
  - Absolute call/jp targets are rewritten to labels (byte-identical:
    pasmo resolves a label to the same 16-bit address): vendor
    names, neutral r_XXXX labels for unnamed internal helpers
    (call-site count in the comment, no semantics invented), and
    BDOS (equ 0, CP/M entry). Targets outside the prefix keep the
    number plus a comment; so do SYM symbols that are not at a
    z80dasm walk boundary (e.g. 167Eh READ_INTEGER).
  - Relative jump targets become labels: vendor name when the
    target is a named entry, else L_XXXX.
  - Everything else (immediates, register forms) passes through
    unchanged; z80dasm and pasmo share the encoding for every
    mnemonic in this file (verified by byte-compare).

Usage: python3 tools/disasm_to_pasmo.py
Output: samples/source/RUNTIME.ASM
Verify: docker run --rm -v "$PWD":/work pasmo pasmo \
            /work/samples/source/RUNTIME.ASM /work/work/runtime.bin
        then cmp work/runtime.bin <(head -c $((16#1E0E)) work/program.com)
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DISASM = ROOT / "analysis" / "runtime-disasm.asm"
TRUTH = ROOT / "work" / "program.com"
CATALOGUE = ROOT / "analysis" / "runtime-routines.json"
SYM = ROOT / "symbols" / "PPAS.SYM"
OUT = ROOT / "samples" / "source" / "RUNTIME.ASM"

# Exclusive address bound for the disasm range (addresses
# 0100h..1F0Ch, i.e. through the startup stub). In file offsets
# the same range is 0..0x1E0C -- do not confuse the two:
# address = file offset + 0x0100. The byte at 1F0Dh is the
# shared opcode of the per-program patched entry; it is
# appended as a raw db after the instruction loop.
PREFIX_END = 0x1F0D
PREFIX_END_FILE = 0x1E0D
# Inclusive data spans (emitted as db, not instructions). The first
# is the INSTALL config head. The second is real_ln's lookup table:
# z80dasm decoded it as code after the `ret` at 0DCD, producing
# nonsense (e.g. `jr c,$-112` at 0DDDh). Span end is 0DF3h, not
# 0DF2h: the last misdecoded instruction starts at 0DF1h and
# consumes 0DF1h..0DF3h, so the span must cover the whole
# instruction or 2 bytes go unemitted.
# Add spans only where a failed relative-jump assertion proved the
# walk wrong, and only with a catalogue routine at the resume point.
# Third span: table referenced by `ld ix,00f46h` at 0F6Ah (random
# seed material, HYPOTHESIS); previous routine ends `ret` at 0F1Bh.
# Fourth span: pwrten's table, referenced by `ld ix,012b8h` at
# 1299h; code resumes at 12F4h (`call 012f4h` from 12A8h).
# Tail spans: see inline comments. The ASCII run at 1E9Bh..1EA2h
# (" ERROR \0"?) is deliberately left decoded as code: its first
# byte is the displacement of the `jr nz` at 1E9Bh, so whether it
# is a string or a jump is not decidable from the bytes alone.
# Math48 FP core: this half-open address span is emitted as a single
# INCLUDE of samples/source/ppmath48.asm (canonical vendor-byte source
# for the region; batch 37). The generator emits NOTHING else inside
# it -- label names stay in DESCRIPTIVE purely so target_label() can
# name cross-boundary jumps; plate text for the region now lives in
# the include. pasmo must run with cwd = samples/source for the
# include to resolve (docker -w /work/samples/source).
FP_SPANS = [
    (0x0A49, 0x0C39, "ppmath48.asm",
     ['; --- Math48 FP core 0A49h..0C38h (496 B): canonical',
      '; source samples/source/ppmath48.asm -- must stay',
      '; byte-1-1 with work/program.com (pasmo gate); map',
      '; in analysis/math48-mapping.md ---']),
    # Second Math48 region (batch 40): series evaluators. The constant
    # loaders at 0FC2h (AC1), 0FCAh (ACPI), 0FD4h (PolyPascal-own
    # constant), 0FDEh (ACLN2), 0FE8h (EQUAL) stay generated: they sit
    # between/after the routines and match the listing only at value
    # level or carry PolyPascal-own constants.
    (0x0F70, 0x0FC2, "ppmath48b.asm",
     ['; --- Math48 series evaluators 0F70h..0FC1h (82 B): canonical',
      '; source samples/source/ppmath48b.asm (COMSER/CALCS/CALC1/',
      '; GTNCIX/GETCIX) -- byte-1-1 gate; map in',
      '; analysis/math48-mapping.md ---']),
]
DATA_SPANS = [(0x0103, 0x0263), (0x0DCE, 0x0DF3), (0x0F1C, 0x0F69),
              (0x12B8, 0x12F3),
              # Error-handler tail: NUL-terminated strings printed
              # by `call 003afh`. Span starts are instruction
              # boundaries; code resumes right after each NUL.
              (0x1E6E, 0x1E7C),  # "USER INTERRUPT\0"
              (0x1E85, 0x1E88),  # "I/O\0"
              (0x1E8E, 0x1E97),  # "EXECUTION\0"
              (0x1EAC, 0x1EB1),  # "T PC=\0" (leading "A" via 0048Bh)
              (0x1EBD, 0x1ED0),  # "INSUFFICIENT MEMORY\0"
              (0x1ED6, 0x1EEA)]  # "Program terminated\r\n\0"

# Config head field map (address, label, comment). Field names and
# roles are DOCUMENTED by vendor INSTALL.DOC (analysis/installer-doc.md
# s"System data area"); "zero => BIOS fallback" is DOCUMENTED; values
# VERIFIED-BINARY in work/program.com. Unreferenced by prefix code
# (grep-verified 2026-12-26): the vectors are used by PPAS.COM's own
# (non-prefix) code; the .COM inherits the block verbatim.
CFG_FIELDS = [
    (0x0103, "CFG_PSTWD", "magic; must be 9090h in PPAS.COM per "
     "INSTALL.DOC; 0000h here (load header jp occupies 0100h..0102h)"),
    (0x01D6, "VEC_GOTOXY", "GOTOXY driver addr; 0000h here (zero => "
     "GOTOXY strings/BIOS); driver contract: (X,Y) in (E,D)"),
    (0x01D8, "VEC_CONSTAT", "console status driver; 0000h => BIOS "
     "fallback; returns A=FF ready / A=00 not"),
    (0x01DA, "VEC_CONIN", "console input driver; 0000h => BIOS "
     "fallback; returns char in A"),
    (0x01DC, "VEC_CONOUT", "console output driver; 0000h => BIOS "
     "fallback; char in C"),
    (0x01DE, "VEC_LISTOUT", "list (printer) output driver; 0000h "
     "here; char in C"),
    (0x01E0, "VEC_AUXOUT", "auxiliary output driver; 0000h here; "
     "char in C"),
    (0x01E2, "VEC_AUXIN", "auxiliary input driver; 0000h here; "
     "returns char in A"),
    (0x01E4, "VEC_PP_ENTRY", "PolyPascal entry routine; 01ECH here "
     "(inside the patch area)"),
    (0x01E6, "VEC_PP_EXIT", "PolyPascal exit routine; 020Dh here "
     "(inside the patch area)"),
    (0x01E8, "VEC_ED_ENTRY", "editor entry routine; 0000h here"),
    (0x01EA, "VEC_ED_EXIT", "editor exit routine; 0000h here"),
    (0x01EC, "CFG_PATCH", "user patch area, 128 B (INSTALL.DOC end "
     "026Bh; span ends 0263h where code resumes); here holds the "
     "RC-702 console driver, verbatim from INSTALL.DAT slot 3 "
     "(VERIFIED-BINARY, installer-doc.md)"),
]


def in_data(addr):
    return any(lo <= addr <= hi for lo, hi in DATA_SPANS)

LINE_RE = re.compile(r"^\s*(\S+)(?:\s+(.*?))?\s*;([0-9A-Fa-f]+)\s*$")
REL_RE = re.compile(r"^(?:(.+),\s*)?(\$[+-]\d+|\$)$")


def load_instructions():
    instrs = []  # (addr, mnemonic, operands)
    for line in DISASM.read_text().splitlines():
        m = LINE_RE.match(line)
        if not m:
            continue  # header comments, blank lines, symbol labels
        instrs.append((int(m.group(3), 16), m.group(1), (m.group(2) or "").strip()))
    for (a, mn, _), (nxt, _, _) in zip(instrs, instrs[1:]):
        if nxt - a < 1 or nxt - a > 4:
            sys.exit(f"bad instruction length {nxt - a} at {a:04X}h ({mn})")
    last = instrs[-1][0]
    if PREFIX_END - last < 1 or PREFIX_END - last > 4:
        sys.exit(f"bad tail length {PREFIX_END - last} at {last:04X}h")
    if instrs[0][0] != 0x0100 or instrs[-1][0] >= PREFIX_END:
        sys.exit("disasm range does not cover 0100h..1E0Dh")
    return instrs


def convert():
    truth = TRUTH.read_bytes()[:PREFIX_END_FILE]
    instrs = load_instructions()
    starts = {a for a, _, _ in instrs}

    routines = {}
    for r in json.loads(CATALOGUE.read_text())["routines"]:
        a = int(r["address"].rstrip("hH"), 16)
        if 0x0100 <= a < PREFIX_END and not in_data(a):
            routines[a] = r

    # Vendor names from PPAS.SYM (same parser as disasm_prefix.py).
    # All 136 names are [A-Za-z_][A-Za-z0-9_]* and unique (checked
    # 2026-12-26 by assembling them all as labels in a probe file);
    # SHL and SHR are pasmo expression operators and cannot be
    # labels, so they get a trailing underscore (documented in the
    # emitted header).
    PASMO_RESERVED = {"SHL", "SHR"}
    syms = {}
    for line in SYM.read_text().splitlines():
        m = re.match(r"([0-9A-Fa-f]{4})\s+(\S+)", line)
        if m:
            name = m.group(2)
            syms[int(m.group(1), 16)] = (
                name + "_" if name in PASMO_RESERVED else name)

    out = []
    out.append("; PolyPascal-80 V3.10 runtime prefix -- annotated assembler source")
    out.append("; VERIFIED-BINARY: assembles with pasmo to the byte-identical")
    out.append("; 7,694-byte prefix at addresses 0100h..1F0Dh (file offsets")
    out.append("; 0..0x1E0D) of every generated .COM with default flags;")
    out.append("; ground truth work/program.com, confirmed identical to")
    out.append("; work/arith.com over this range (first diff at 0x1E0E,")
    out.append("; the per-program patch region). Startup-stub immediates")
    out.append("; at 1F01h..1F0Dh vary with {$C+}/{$U+} flags (dbl10.com")
    out.append("; differs at file 0x1E09); this file pins the default.")
    out.append(";")
    out.append("; Generated by tools/disasm_to_pasmo.py from")
    out.append("; analysis/runtime-disasm.asm (regenerate from")
    out.append("; work/program.com with tools/disasm_prefix.py).")
    out.append("; Data span 0103h..0263h is the INSTALL config head")
    out.append("; (pstwd magic at 0103h, driver vectors 01D6h..01EBh,")
    out.append("; 128-B user patch area at 01ECh) copied verbatim from")
    out.append("; the compiler; emitted as db, not instructions. Field")
    out.append("; names label their db lines: INSTALL.DOC layout, see")
    out.append("; analysis/installer-doc.md.")
    out.append("; Known facts: 000EFh flag byte (0FFh = {$C+}); 00EDh")
    out.append("; pending-key flag (comm area $80-$FF, owner); 0325h")
    out.append("; entry_init; 1E04h RST 38h handler ({$U+}).")
    out.append("; Partially characterised: 0264h..0324h = comm-area")
    out.append("; device driver table targets (DRIVER_* above; BDOS fn")
    out.append("; numbers for fallbacks still HYPOTHESIS).")
    out.append("; Labels: vendor names from symbols/PPAS.SYM (e.g.")
    out.append("; WRITE_INTEGER, EXIT_STUB) where known -- SHL_/SHR_ are")
    out.append("; the PPAS.SYM names SHL/SHR with a trailing underscore")
    out.append("; because pasmo parses those two as expression operators.")
    out.append("; r_XXXX marks unnamed catalogue routines and internal")
    out.append("; helpers (neutral label + call-site count; no semantics")
    out.append("; invented); L_XXXX marks relative-jump targets (named")
    out.append("; by the vendor when the target is itself a named entry;")
    out.append("; Intra-block jump targets carry simple --alocal local")
    out.append("; names (_loop/_skip/_exit, numbered per block; override")
    out.append("; via LOCAL_NAMES in tools/disasm_to_pasmo.py; address")
    out.append("; kept in the label comment): ASSEMBLE WITH")
    out.append("; `pasmo --alocal` (cross-scope refs to _-labels are")
    out.append("; hard errors, so a stale scope can never mis-assemble")
    out.append("; silently; cmp against the oracle is the final gate).")
    out.append("; jp/call targets outside the shared prefix keep their")
    out.append("; numeric address with a comment; BDOS = CP/M entry.")
    out.append("")
    out.append("BDOS\tequ\t00000h\t; CP/M BDOS entry point")
    out.append("")
    out.append("\torg\t0100h")
    out.append("")
    # Owner naming 2026-12-27: the LCG seed is a 32-bit cell at
    # 00D8h..00DBh in the CP/M comm area (below org); pasmo has no
    # 32-bit operand, so name the two words (operands rewritten below).
    out.append("\trnd_seed_lo\tequ\t000d8h\t; LCG seed LoWord")
    out.append("\trnd_seed_hi\tequ\t000dah\t; LCG seed HiWord")
    out.append("")

    pending_labels = set()  # relative-jump targets, precomputed below
    rel_fixups = {}  # addr -> (mnemonic, cond, target)
    raw_jumps = set()
    for addr, mn, ops in instrs:
        # Instructions inside the data span are decoded data, not
        # code; their relative-jump forms target nonsense addresses.
        if in_data(addr):
            continue
        if mn in ("jr", "djnz"):
            m = REL_RE.match(ops)
            if not m:
                sys.exit(f"unhandled relative form at {addr:04X}h: {ops!r}")
            cond, off = m.group(1), m.group(2)
            delta = 0 if off == "$" else int(off[1:])
            target = addr + delta
            if target not in starts or in_data(target):
                # Deliberate mid-instruction entry: the jump lands
                # inside another instruction's immediate bytes (e.g.
                # 19ADh `jr nz` -> 19C4h, the `3Eh` inside
                # `ld bc,0D3Eh` at 19C3h, re-decoding as `ld a,0Dh`).
                # Or the target is inside a data span (1E9Bh's jump
                # "targets" 1EE2h, inside the "Program terminated"
                # string -- the jump itself is a misdecoded space).
                # No label can sit there, so emit the raw bytes.
                print(f"note: {addr:04X}h {mn} {ops} -> {target:04X}h "
                      "(mid-instruction entry, raw db)", file=sys.stderr)
                raw_jumps.add(addr)
                continue
            rel_fixups[addr] = (mn, cond, target)
            pending_labels.add(target)

    # Internal helpers: unnamed call/jp targets inside the prefix.
    # These are real subroutines the vendor did not put in PPAS.SYM
    # (e.g. 0A49h x13 inside the REAL package). Every such target
    # gets a neutral r_XXXX label + call-site count; NO semantic
    # name is invented (their contracts are not yet characterised).
    # Labelability requires an emitted instruction start: targets
    # that are mid-instruction entries or inside data spans stay
    # numeric.
    sites = {}
    for addr, mn, ops in instrs:
        if in_data(addr) or mn not in ("call", "jp"):
            continue
        _, _, tgt = ops.rpartition(",")
        mt = re.fullmatch(r"0?([0-9A-Fa-f]{4})h", tgt)
        if not mt:
            continue
        t = int(mt.group(1), 16)
        if 0x0100 <= t < PREFIX_END:
            sites.setdefault(t, []).append(addr)
    helpers = {
        t: len(n) for t, n in sites.items()
        if t not in syms and t not in routines
        and t in starts and t not in raw_jumps and not in_data(t)}

    # For helper comments: the containing named routine of a call
    # site (greatest named start <= site). Facts from the call
    # graph -- no semantics invented.
    named_starts = sorted(set(syms) | set(routines))

    def caller_owner(a):
        best = None
        for n in named_starts:
            if n <= a:
                best = n
            else:
                break
        if best is not None and a - best < 0x400:
            return syms.get(best, f"r_{best:04X}")
        return "unattributed code"

    def helper_callers(t):
        counts = {}
        for a in sites[t]:
            k = caller_owner(a)
            counts[k] = counts.get(k, 0) + 1
        return ", ".join(f"{k} x{v}"
                         for k, v in sorted(counts.items(),
                                            key=lambda kv: -kv[1]))

    # Descriptive names for behaviour decoded from ground-truth
    # bytes (VERIFIED-BINARY) -- these are NOT vendor names and are
    # labelled as behaviour in the emitted comment. LD_REAL boolean
    # normaliser tails (reached only by jr after predicate calls):
    # ld hl,1 / ret {z,nz,nc} / dec hl / ret.
    DESCRIPTIVE = {
        0x06C1: ("TRUE_IF_Z",
                 "; HL := 1 if Z set, else 0 (boolean tail in LD_REAL,"
                 " VERIFIED-BINARY)"),
        0x06D4: ("TRUE_IF_NZ",
                 "; HL := 1 if Z clear, else 0 (boolean tail in LD_REAL,"
                 " VERIFIED-BINARY)"),
        0x06E7: ("TRUE_IF_NC",
                 "; HL := 1 if C clear, else 0 (boolean tail in LD_REAL,"
                 " VERIFIED-BINARY)"),
        # Owner batch 2026-12-26: comm-area device driver table family.
        # r_0343 copies the 8-trampoline table (template 036Eh bytes
        # VERIFIED-BINARY) into 00B0h..00BFh -- CP/M's comm area
        # (owner: $80-$FF values have meaning); code calls fixed
        # addresses 00B0h/00B6h/00B9h/00BCh/00BFh/00C2h/00C5h.
        0x026C: ("DRIVER_CONSTAT",
                 "; device table entry 00B0h: poll keyboard -- if 00EDh"
                 " pending-key flag set return HL=1; else VEC_CONSTAT"
                 " driver (01D8h) or BDOS path DE=3; HL<>0 = key ready"
                 " (VERIFIED-BINARY bytes)"),
        0x028C: ("DRIVER_CONIN",
                 "; device table entry 00B3h/00C5h: read key -- fetch+"
                 " clear 00EDh flag; else VEC_CONIN (01DAh) or BDOS"
                 " path DE=6; HL=char (VERIFIED-BINARY bytes; body"
                 " decode partial)"),
        0x02B6: ("DRIVER_CONOUT",
                 "; device table entry 00B6h/00C2h: write char A --"
                 " VEC_CONOUT (01DCh) or BDOS path DE=9 (HYPOTHESIS:"
                 " console write); then 00EEh column counter / 00EFh"
                 " flag re-sync every 4 via DRIVER_CONSTAT (VERIFIED-"
                 "BINARY); CALL-shaped (stack shuffles at entry)"),
        0x02EA: ("DRIVER_LISTOUT",
                 "; device table entry 00B9h: LIST (printer) device:"
                 " VEC_LISTOUT (01DEh) tail-jump via r_0324 when"
                 " installed, else BDOS direct entry DE=0Ch via"
                 " BDOS_ENTRY r_0320 (VERIFIED-BINARY bytes 2026-12-26;"
                 " supersedes a stale 'FCB copy + fn 0Fh OPEN' note --"
                 " bytes at 02EAh are e1 c1 e5 2a de01 7c b5 c2 2403"
                 " 11 0c00, no FCB code)"),
        0x02FA: ("DRIVER_AUXOUT",
                 "; device table entry 00BCh: auxiliary output --"
                 " VEC_AUXOUT (01E0h) or BDOS direct entry DE=0Fh;"
                 " char in A (VERIFIED-BINARY bytes; the printer path"
                 " is DRIVER_LISTOUT @02EA; fn = DE/3 mapping"
                 " HYPOTHESIS)"),
        0x030A: ("DRIVER_AUXIN",
                 "; device table entry 00BFh: aux in -- VEC_AUXIN"
                 " (01E2h) or BDOS path DE=12h (VERIFIED-BINARY bytes;"
                 " BDOS fn number unverified); HL=char"),
        0x0343: ("INSTALL_LOW_STUBS",
                 "; installs low-memory stubs (VERIFIED-BINARY): 24 B"
                 " template 036Eh -> 00B0h..00BFh = 8 jp trampolines"
                 " (6C/8C/B6/EA/FA/0A/B6/8C = the device table above);"
                 " 12 B template 0386h -> 00C8h = words C1/82/43/C4/C5/"
                 "C1h (VERIFIED-BINARY bytes; role unverified); clears"
                 " 00EDh/00E0h/(00E4h,00E6h), (00E1h)=7Eh. Called by"
                 " both EXEC_ERROR tails. [1 caller site:"
                 " IORES_CHECK x1]"),
        0x0392: ("CONOUT",
                 "; call device table entry 00B6h (DRIVER_CONOUT)"
                 " preserving BC/DE/HL/IX (owner-confirmed shape: call"
                 " to 00B6h with saved registers)"),
        0x03AF: ("WRITE_STRINGZ",
                 "; write STRINGZ (NUL-terminated string) to console."
                 " ex (sp),hl trick (owner): the caller's return slot"
                 " points at the STRINGZ literal INLINE right after"
                 " the call (code = data); loop bytes through"
                 " CONOUT until NUL -- HL then lands on the"
                 " first byte after the NUL and ex (sp),hl makes it"
                 " the return address. Distinct from vendor"
                 " WRITE_STRING (Pascal string descriptors)."),
        # Batch 2 (2026-12-26): ground-truth decodes + manual App. G
        # "Korselsfejl" (docs/manuals/manual_ocr.txt: EXECUTION ERROR
        # nn AT PC=aaaa). Name=None keeps the r_XXXX label and only
        # upgrades the comment.
        0x06FA: ("TRUE_IF_Z_OR_C",
                 "; compare tail: HL := 1 if Z or C else 0 (predicate"
                 " CMP, VERIFIED-BINARY)"),
        0x070E: ("TRUE_IF_NZ_AND_NC",
                 "; compare tail: HL := 1 if NZ and NC else 0 (predicate"
                 " CMP, VERIFIED-BINARY)"),
        0x079D: ("SHIFT_CLAMP16",
                 "; SHL/SHR shift-count check (VERIFIED-BINARY): DE in"
                 " 0..15 -> count in B; DE >= 16 -> HL=0."),
        0x07AE: ("INT_CMP",
                 "; signed 16-bit compare DE vs HL (VERIFIED-BINARY):"
                 " opposite signs -> negate via 07C2h; same signs ->"
                 " cp H then L -> Z/C."),
        0x0833: ("READ_INT",
                 "; text->integer parser at (IX) (owner-confirmed): '$'"
                 " prefix -> hex else decimal; radix flag kept in C"
                 " (C=0 hex: A-F accepted via sub 7 mapping, C!=0:"
                 " only '0'..'9'); value accumulated with add hl,hl"
                 " chain and carry = overflow. Caller READ_INTEGER."),
        0x081E: ("DIVMOD_BYTE",
                 "; HL / DE by repeated subtraction (VERIFIED-BINARY):"
                 " A=quotient (<=FFh), HL=remainder; callers ODD x4."),
        0x07CE: ("RND_STEP",
                 "; PRNG step (VERIFIED-VALUE-ORACLE 2026-12-26, 5"
                 " seeds): seed(4 B @00D8h) := seed*129 + 361962E9h"
                 " (mod 2^32); BC = HiWord(new seed). The 5-register"
                 " rr chain computes seed*128, the two adds fold in"
                 " +seed (=> *129 = 2^7+1, classic LCG) and the"
                 " constant. Callers RANDOM_INT/RANDOM_REAL."),
        0x0775: (None,
                 "; Random(range in HL): RND_STEP; HL := HiWord(seed)"
                 " div 2 (15-bit); ex de,hl leaves the value in DE and"
                 " the range in HL (pairing with INT_MOD@077Fh"
                 " suggested, HYPOTHESIS); srl h carry-in is the"
                 " caller's flag = result bit 14 (HYPOTHESIS)."),
        0x0FF0: (None,
                 "; Random real: RND_STEP; normalise 4-byte mantissa"
                 " (B,C,D,E) left until B.7 set (<=32 shifts, loop"
                 " 0FF8h), exponent L := shift count, clear sign"
                 " (res 7,b) (VERIFIED-BINARY shape; [0,1) interval"
                 " HYPOTHESIS)."),
        0x044E: ("FILL_QUEST",
                 "; A := '?' (3Fh) then jump to FILL (fill B bytes at"
                 " HL with '?'; owner hypothesis, byte-verified:"
                 " 3Fh = '?')"),
        0x0452: ("FILL_SPACE",
                 "; A := ' ' then fall through into FILL (fill B bytes"
                 " at HL with spaces; owner-identified)"),
        0x0454: ("FILL",
                 "; FillChar-style: fill B bytes at (HL) with char A"
                 " (djnz loop: B=0 fills 256; owner-identified)"),
        0x16F6: ("OUT_CHAR",
                 "; output char A to the current output file: bail"
                 " when iores mode (00E0h) set; desc ptr (00F0h), type"
                 " = (hl) and 0Fh: 0 => append A to the text record"
                 " buffer at desc+2Eh and inc record count (+2);"
                 " otherwise dispatch by type via the 00B0h jp"
                 " trampolines (1 -> 00B6 CONOUT, 3 -> 00B9, 4 ->"
                 " 00BC, default 00C2, 6 -> (00F6h) path; roles of"
                 " 00B9/00BC/00C2 HYPOTHESIS). Callers WRITE_CHAR"
                 " (ld a,l; jp here), WRITE_INTEGER, WRITE_SUFFIX,"
                 " PRINT_LITERAL, CLOSE_FILE (VERIFIED-BINARY)."),
        0x173C: ("FLUSH_TEXT_BUF",
                 "; flush pending text record: desc ptr (00F0h), if"
                 " the count byte (desc+4) is nonzero clear it and"
                 " call r_19EA with C=15h; on failure set the iores"
                 " cell (00E0h) := 08h (VERIFIED-BINARY shape; role"
                 " name HYPOTHESIS)"),
        0x0BAE: ("ZERO",
                 "; Math48 ZERO (VERIFIED-BINARY seq-match vs pasta80"
                 " rtl/math48.asm): real := 0, zero the 6 real bytes"
                 " (L,B,C,D,E,H) via xor a. Earlier name CLEAR_REAL."),
        0x0AB7: ("ADD10",
                 "; pop 6-byte real off the stack into the shadow"
                 " bank: exx / pop hl,de,bc / exx (VERIFIED-BINARY;"
                 " = Math48 ADD10 pop tail; label from ppmath48.asm;"
                 " earlier name POP_REAL_SHADOW)"),
        0x0BB6: ("SRIGHT",
                 "; Math48 SRIGHT (VERIFIED-BINARY seq-match): mantissa"
                 " >> 1 shifting in 0: or a (clears carry) then fall"
                 " through into RIGHT. Earlier name SHR_REAL_0."),
        0x0BB7: ("RIGHT",
                 "; Math48 RIGHT (VERIFIED-BINARY seq-match): mantissa"
                 " >> 1 (rr b,c,d,e,h) with carry-in from caller flags"
                 " -- top bit of B gets the incoming carry"
                 " (REAL_DIV shifts in quotient bits). Earlier name"
                 " SHR_REAL."),
        0x0BC2: ("SLEFT",
                 "; Math48 SLEFT (VERIFIED-BINARY seq-match): mantissa"
                 " << 1 shifting in 0: or a then fall through into"
                 " LEFT. Earlier name SHL_REAL_0."),
        0x0BC3: ("LEFT",
                 "; Math48 LEFT (VERIFIED-BINARY seq-match): mantissa"
                 " << 1 (rl h,e,d,c,b) with carry-in from caller flags;"
                 " final carry = bit lost above B. Earlier name"
                 " SHL_REAL."),
        # Promoted from analysis/runtime-helpers.md (VERIFIED-BINARY
        # bodies; owner asked for the survey 2026-12-26).
        0x0320: ("BDOS_ENTRY",
                 "; jump into the BDOS function-jump table: hl = base"
                 " from (0001h) + DE byte offset (entries 3 B apart,"
                 " fn = DE/3 HYPOTHESIS); VERIFIED-BINARY"),
        0x0324: ("JP_HL",
                 "; tail-call trampoline for VEC_* driver addresses"
                 " (VERIFIED-BINARY)"),
        0x05F9: ("SET_BYTE_ADDR",
                 "; stack-frame set bitmap: byte addr = ((B and 0F8h)"
                 " >> 3) + 2 + SP, bit index = (B and 7) + 1"
                 " (VERIFIED-BINARY; set op helpers)"),
        0x06B0: ("RET_IF_NEG",
                 "; ret m -- FOR_TO_SETUP negative-step guard"
                 " (VERIFIED-BINARY)"),
        0x07BA: ("RETURN_C_IS_BIT7",
                 "; rla / ret: CF := bit 7 of A (owner name"
                 " return_C_is_bit7, 2026-12-27); reached only from"
                 " the signed-compare opPOSITE-SIGNS branch at 07B2h"
                 " where A = H (VERIFIED-BINARY)"),
        0x0802: ("INT_TO_DECIMALS",
                 "; extract decimal digits via DIVMOD_BYTE chain"
                 " 10000/1000/100/10, emit from L_082B (WRITE_INTEGER"
                 " core; decimal constants VERIFIED-BINARY)"),
        0x0A19: ("STRPOS_HL_TO_A",
                 "; string position in HL -> A (owner name): A := L,"
                 " but HL == 0 OR H != 0 (pos > 255) -> error 02"
                 " (Streng-position; used by copy/delete/insert;"
                 " VERIFIED-BINARY: raw jr disp +3 -> 0A20h)"),
        0x0A28: ("RETURN_OR_OVERFLOW_ERR",
                 "; shared REAL epilogue (owner name): no CF -> RET"
                 " to the ORIGINAL caller (tail-jr'd from REAL_ABS/"
                 " MUL/DIV after their core call); CF -> error 03"
                 " FP overflow (REAL_ADD falls through after FPADD)"),
        0x08A2: ("RAISE_STR_OVERFLOW",
                 "; ld a,01h; jp EXEC_ERROR (appendix G 01,"
                 " Streng-overloeb; VERIFIED-BINARY)"),
        0x1CF7: ("RAISE_HEAP_STACK",
                 "; ld a,0Ah; jp EXEC_ERROR_PC (appendix G 0A, heap/"
                 "stack collision; VERIFIED-BINARY)"),
        0x0ACB: ("FPNEG",
                 "; Math48 FPNEG (VERIFIED-BINARY seq-match; vendor"
                 " omits the EX AF,AF' pairs): negate AC unless zero"
                 " -- inc l/dec l tests L==0 (zero stays unsigned)."
                 " Earlier name REAL_SET_SIGN_IF_EXP0."),
        0x0B89: ("EXPSGN",
                 "; Math48 EXPSGN+EXPS1..3 (VERIFIED-BINARY seq-match):"
                 " exponent bias adjust + overflow handling + push of"
                 " AC' workspace frame. Earlier name REAL_ADJ_EXP."),
        0x0BCE: ("ADDAC",
                 "; Math48 ADDAC (VERIFIED-BINARY seq-match): AC += AC'"
                 " mantissa via byte-wise adc chain, exx-interleaved."
                 " Earlier name REAL_ADD_SHADOW."),
        0x0BE8: ("SUBAC",
                 "; Math48 SUBAC (VERIFIED-BINARY seq-match): AC -= AC'"
                 " byte-wise sbc chain. Earlier name REAL_SUB_SHADOW."),
        0x0C02: ("CMPAC",
                 "; Math48 CMPAC (VERIFIED-BINARY seq-match): byte-wise"
                 " cp chain B,C,D,E,H vs shadow; first differing byte"
                 " sets flags. Earlier name REAL_CMP_MANT."),
        0x0FAF: ("GETCIX",
                 "; Math48 GETCIX (VERIFIED-BINARY seq-match, byte"
                 " order ADAPTED: vendor reads exponent at (IX+0) ->"
                 " L, mantissa up to (IX+5) -> B; Math48 lists"
                 " C,(IX+0)..H,(IX+5)). Loads AC from (IX). Earlier"
                 " name LOAD_REAL_IX."),
        0x0FCA: ("REAL_CONST_PI",
                 "; pi constant: mantissa (B|80h)CDE = 0C90FDAA2h"
                 " /2^32 = 0.78539817 = pi/4, L=82h scales to pi"
                 " (bias HYPOTHESIS); VERIFIED-VALUE; SIN/COS/ARCTAN"),
        0x0FD4: ("REAL_CONST_SQRT2",
                 "; sqrt(2): mantissa 0B504F33h/2^32 = 0.707085 ="
                 " sqrt(2)/2, L=81h doubles it (VERIFIED-VALUE;"
                 " LN/EXP argument reduction, role HYPOTHESIS)"),
        0x0FDE: ("REAL_CONST_LN2",
                 "; ln(2): mantissa 0B17217F7h/2^32 = 0.69314718,"
                 " exact to 2^-32 (VERIFIED-VALUE; REAL_LN)"),
        0x1115: ("FETCH_WORK_CHAR",
                 "; fetch byte from (iy) work buffer, inc iy; stop on"
                 " 0 (VERIFIED-BINARY)"),
        0x111F: ("EMIT_ZERO",
                 "; emit '0' via EMIT_CHAR (VERIFIED-BINARY)"),
        0x1121: ("EMIT_CHAR",
                 "; string-builder put: (ix) := A, inc ix"
                 " (VERIFIED-BINARY)"),
        0x11B9: ("FORMAT_END",
                 "; pop iy / ret: end of STR_REAL formatter frame"
                 " (VERIFIED-BINARY)"),
        0x11D8: ("EMIT_ONE_E",
                 "; store '1' + terminator, inc c: default exponent"
                 " text (VERIFIED-BINARY bytes)"),
        0x18E0: ("IORES_SET_0F",
                 "; (00E0h) := 0Fh: arm iores code before BLOCKREAD"
                 " BDOS op (VERIFIED-BINARY; appendix F numbering"
                 " HYPOTHESIS)"),
        0x1A56: ("IORES_SET_0E",
                 "; (00E0h) := 0Eh before SEEK_UNTYPED BDOS op"
                 " (VERIFIED-BINARY)"),
        0x04FE: ("WRITE_STRING_LEN",
                 "; write a Pascal string (length byte at (HL), then"
                 " that many bytes) to console via CONOUT (owner:"
                 " laengde+bytes; distinct from WRITE_STRINGZ which"
                 " is NUL-terminated and from vendor WRITE_STRING"
                 " descriptors)"),
        0x0509: ("HL_TO_A",
                 "; A := 0 if HL < 0, L if 0 <= HL <= 0FFh, FFh if"
                 " HL > 0FFh (byte clamp; carry set in the negative"
                 " case; owner-identified, VERIFIED-BINARY)"),
        0x056B: (None,
                 "; load 6-byte real: (HL) -> (HL,DE,BC) as three"
                 " little-endian words (owner-confirmed; catalogue"
                 " 'alternate bank' note superseded). Format:"
                 " manual ch. 23.1.2 = patterns.md P4 (exp bias"
                 " $80, 40-bit mantissa LSB-first, sign @+5 bit7)"),
        0x047D: ("UPPERCASE",
                 "; UPPERCASE(A): A := A - 20h if 61h <= A <= 7Ah"
                 " (a-z -> A-Z, ASCII bounds VERIFIED-BINARY; owner"
                 " identified)"),
        0x0494: ("WRITE_HEX_DIGIT",
                 "; write low nibble of A as hex digit: classic DAA"
                 " converter (and 0Fh; add 90h; daa; adc 40h; daa =>"
                 " 0-9 -> '0'-'9', A-F -> 'A'-'F') then tail-jump to"
                 " CONOUT (idiom VERIFIED-BINARY; owner"
                 " identified)"),
        0x09EC: ("STR_CMP_ORDER",
                 "; short-string compare core (VERIFIED-BINARY): reads"
                 " both descriptors from the caller stack frame, length"
                 " tiebreak + char loop at 0A0Eh. Callers: the six STR"
                 " relational builtins."),
        0x0C1B: ("CMP",
                 "; Math48 CMP (VERIFIED-BINARY seq-match, tail of"
                 " CMPAC): equal mantissas -> compare exponents/signs"
                 " (xor of B with shadow B', jp p to CMP1). Callers:"
                 " six REAL relational builtins. Earlier name"
                 " REAL_CMP_EXP."),
        0x0C25: ("CMP1",
                 "; Math48 CMP1 (VERIFIED-BINARY seq-match): opposite"
                 " signs -> negative operand comparison via CMP2."
                 " Earlier name r_0C25."),
        0x0C2F: ("CMP2",
                 "; Math48 CMP2 (VERIFIED-BINARY seq-match): equal"
                 " signs -> compare exponents, then mantissas"
                 " (jp CMPAC). Earlier name r_0C2F."),
        0x1E36: ("EXEC_ERROR_PC",
                 "; runtime error raise WITH PC report (VERIFIED-BINARY,"
                 " manual App. G): A=nn (observed 03 FP overflow,"
                 " 07 bad trunc/round, 08 index, 09 scalar subrange,"
                 " 0A heap/stak); pop ix = caller PC -> (00DEh) ="
                 " IX-(00DCh)+15h = the AT PC= value."),
        0x1E38: ("EXEC_ERROR",
                 "; runtime error raise, no-PC variant (VERIFIED-BINARY,"
                 " manual App. G): A=nn (observed 01 streng-overflow,"
                 " 02 ulovlig strengposition, 0B overlay ikke fundet)."),
        0x1C46: (None,
                 "; RENAME/ERASE shared gate (VERIFIED-BINARY): (00F0h)="
                 " HL; return if (HL)&0Fh==0 else (00E0h)=10h. Ends at"
                 " OVERLAY_LOAD@1C53. FCB-drive-byte role: HYPOTHESIS."),
        # Batch 3 (2026-12-26): REAL package shared helpers. REAL layout
        # (VERIFIED-BINARY, from these bodies + constants): mantissa in
        # B'..E' (+ guard byte H, sign = bit 7 of B), exponent byte L;
        # operands passed in the shadow register set (exx).
        0x0A49: ("FPADD",
                 "; Math48 FPADD head (VERIFIED-BINARY seq-match):"
                 " exx/bit 7,b/exx/jp nz,SUB1 -- negative operand goes"
                 " the negate path, else falls through into ADD1."
                 " Callers ARCTAN x5/LN x3/SIN/ADD/SQRT/ROUND. Earlier"
                 " name REAL_ADD_WORK (owner b35)."),
        0x0A50: ("ADD1",
                 "; Math48 ADD1 core, ADD1..ADD10 (VERIFIED-BINARY"
                 " seq-match): shadow-zero tests, sign save + force,"
                 " exponent-diff alignment loop (call SRIGHT), add or"
                 " subtract branch via ADDAC/SUBAC with CMPAC,"
                 " renormalise loop (SLEFT), zero underflow, sign from"
                 " saved flags; falls through to ADD10. Earlier"
                 " name r_0A50."),
        0x0ABD: ("FPSUB",
                 "; Math48 FPSUB head (VERIFIED-BINARY seq-match):"
                 " exx/bit 7,b/exx/jp nz,ADD1 -- in the vendor build"
                 " both sign cases reach ADD1 (negative directly,"
                 " positive via SUB1 negate). Callers SIN x3/ABS/"
                 "FRAC/SQRT/COS/LN/EXP/ARCTAN. Earlier name REAL_ABS_WORK"
                 " (owner b35)."),
        0x0AC4: ("SUB1",
                 "; Math48 SUB1 (VERIFIED-BINARY seq-match, FPDIV"
                 " variant): call FPNEG then ADD1, ret c = borrow"
                 "(main < shadow). Only caller FPDIV. Earlier name"
                 " r_0AC4."),
        0x0AD3: ("FPMUL",
                 "; Math48 FPMUL (VERIFIED-BINARY seq-match): 8-iter"
                 " inner loop (MUL1..MUL3) driving RIGHT/LEFT-style"
                 " shifts; IX work pointer via add ix,sp. Callers"
                 " SIN x4/ARCTAN x4/MUL/LN/EXP/PWRTEN. Earlier name"
                 " REAL_MUL_WORK (owner b35)."),
        0x0B31: ("FPDIV",
                 "; Math48 FPDIV (VERIFIED-BINARY seq-match): exponent"
                 " difference + DIVI1..DIVI6 restoring division loop"
                 " (rl l quotient, SUBAC/CMPAC, IX window via 3x push"
                 " hl + add ix,sp). Callers LN/EXP/ARCTAN x2/DIV/SQRT/"
                 "SIN/PWRTEN. Earlier name REAL_DIV_WORK (owner b35)."),
        0x0FC2: ("AC1",
                 "; Math48 AC1 in PolyPascal's compressed encoding"
                 " (VERIFIED-BINARY): ld hl,0081h + ld b/c/d/e,h ->"
                 " register bytes identical to listing AC1 (BC=DE=0,"
                 " HL=0081h) = 1.0 under the shared hidden-bit model"
                 " (patterns.md P4: L=exp, mantissa (B|80h).CDE.H);"
                 " NOT zero -- zero is exponent 00h (P4 corollary),"
                 " so the earlier name REAL_LOAD_ZERO was wrong."
                 " CALCS tail calls it; callers"
                 " 0D81/0E46/0E88/0EEB/100F/127D. Constant loaders"
                 " follow: 0FCAh = ACPI (2pi, VERIFIED-BINARY = listing"
                 " ACPI 0490F/DAA2/2182), 0FD4h = PolyPascal-own"
                 " constant (03504/F333/FA81, not in listing),"
                 " 0FDEh = ACLN2 (VERIFIED-BINARY = listing ln2"
                 " 03172/017F7/D280). Earlier name REAL_LOAD_ZERO."),
        0x0FE8: ("EQUAL",
                 "; Math48 EQUAL (VERIFIED-BINARY = listing instruction-"
                 "for-instruction): push bc/de/hl / exx / pop hl/de/bc"
                 " / ret -- copy AC into shadow AC'. Callers COMSER"
                 "(via include) + 0A33/0C75/0C8C/0D1E/0D2B. Earlier"
                 " name REAL_SWAP_SHADOW (b40: NOT a replacement of"
                 " EQUAL -- it IS EQUAL)."),
        # Batch 4 (2026-12-26): series-evaluation cluster. REAL work
        # records are 6 bytes: (IX+0)=exponent L, (IX+1)=guard H,
        # (IX+2..3)=DE, (IX+4..5)=BC (VERIFIED-BINARY via fetch body).
        0x0F70: ("COMSER",
                 "; Math48 COMSER (VERIFIED-BINARY = listing verbatim,"
                 " b40): series frame push bc/de/hl/af; CALL EQUAL;"
                 " call FPMUL; call CALCS; restore; tail jp FPMUL."
                 " Body lives in ppmath48b.asm. Earlier name r_0F70."),
        0x0FAA: ("GTNCIX",
                 "; Math48 GTNCIX (VERIFIED-BINARY seq-match): advance"
                 " IX work window 6 bytes (ld de,6/add ix,de) then fall"
                 " through into GETCIX. Earlier name REAL_FETCH_NEXT."),
        0x0F85: ("CALCS",
                 "; Math48 CALCS/CALC1 (VERIFIED-BINARY seq-match,"
                 " loop rotated, b40): A-count series accumulation --"
                 " prologue CALL GTNCIX + JR into loop; body fetch next"
                 " coefficient (GTNCIX), add via FPADD/ADD1; FPMUL"
                 " moved to loop tail (CALC2); exit EXX; CALL AC1"
                 " (0FC2h); jp FPADD. Callers REAL_EXP, REAL_ARCTAN,"
                 " COMSER. Body lives in ppmath48b.asm. Earlier name"
                 " REAL_SERIES_LOOP."),
        0x0F6A: ("REAL_POLY5_0F46",
                 "; evaluate 5-term polynomial (VERIFIED-BINARY): IX="
                 "0F46h coefficient table (6-byte REAL records, small"
                 " rationals e.g. 2EBA2EBAh ~ 0.1825; identities"
                 " HYPOTHESIS), A=5, swap+CALCS then final"
                 " GTNCIX+FPMUL. Caller REAL_ARCTAN x2."),
        0x159B: (None,
                 "; text-file buffer refill / EOF check (VERIFIED-"
                 "BINARY): descriptor ptr = (00F0h) (same cell the"
                 " RENAME/ERASE gate stores); flag byte +0 bit 5 test,"
                 " (00E0h) mode gate (cell set by that gate / cleared"
                 " by the EXEC_ERROR stub installer), record count"
                 " word +2 (sign tested, dec on reread), record buffer"
                 " at +2Eh with 1Ah EOF sentinel (written+checked"
                 " inline), r_19EA called with C=14h. Callers"
                 " INPUT_SELECT/READLN_SKIP/READ_CHAR/READ_STRING/"
                 "TEXT_EOF; exact role (refill vs eof test) not yet"
                 " pinned."),
        # Batch 6 (2026-12-26): typed-file helpers against the
        # DOCUMENTED descriptor layout (+12..47 FCB, +48..175 buffer;
        # analysis/manual-findings.md, patterns.md).
        0x1471: (None,
                 "; reset prelude (VERIFIED-BINARY): r_149B, then DE ="
                 " (00F0h)+0Ch (descriptor FCB, DOCUMENTED offset),"
                 " BDOS 13h / 16h selected by (00F6h); on BDOS error"
                 " sets (00E0h)=B error class. Callers: all three"
                 " RESET entry points."),
        0x149B: ("FILE_FCB_ZERO",
                 "; zero-fill 24 bytes at (00F0h)+18h (inside the"
                 " DOCUMENTED FCB span +12..47: extent/reserved fields)"
                 " via djnz loop (VERIFIED-BINARY); tail at +0Ah does"
                 " the drive gate (and 0Fh / ret nz -- same idiom as"
                 " the RENAME/ERASE gate) + console bit 6 handling."),
        0x14C2: ("FILE_CLOSE",
                 "; close file (VERIFIED-BINARY): BDOS 16h with DE ="
                 " (00F0h)+0Ch (FCB, DOCUMENTED offset); success"
                 " clears descriptor flag byte and (00E0h)=4; failure"
                 " installs default descriptor (00F0h)=00D2h and"
                 " (00F2h)=old ptr. Callers TYPED_CLOSE, UNTYPED_CLOSE."),
        0x1A8A: ("UNPACK_DESC",
                 "; unpack descriptor words: HL=(desc+4), BC=(desc+6),"
                 " DE=(desc+8) (incl. DOCUMENTED record-no field"
                 " +8/+9) (VERIFIED-BINARY). Tail +16 sets (00F6h)="
                 "0AFh, r_1AE0, then r_1471 reset + flag (desc)=0C0h"
                 " (open). Callers TYPED_READ/WRITE_INT, SEEK_TYPED/"
                 "UNTYPED."),
        # Batch 7 (2026-12-26): READ numeric parsers. KEY FINDING:
        # cell (00E0h) is the iores class -- 1666 sets it to 09h =
        # "Fejl i numerisk værdi" (manual App. F I/O-fejl, matches
        # read/readln numeric format errors).
        0x1620: ("READ_TOKEN_005D",
                 "; read next token from the text stream into the"
                 " 30-byte work buffer at 005Dh, NUL-terminated"
                 " (VERIFIED-BINARY): skips chars < 21h and the 1Ah"
                 " EOF marker via r_159B, stops at whitespace."
                 " Callers READ_INTEGER, READ_REAL."),
        0x1654: ("TOKEN_CHECK_SIGN",
                 "; peek token buffer at 005Dh (VERIFIED-BINARY): Z if"
                 " empty; B=1 + IX past the byte if the first char is"
                 " '-' (2Dh), else B=0. Callers READ_INTEGER, READ_"
                 "REAL."),
        0x1666: (None,
                 "; post-parse token check (VERIFIED-BINARY): if the"
                 " buffer at 005Dh is empty -> iores (00E0h)=09h"
                 " ('Fejl i numerisk værdi', manual App. F) + scf;"
                 " +10 fetches the next token via r_159B. Callers"
                 " READ_INTEGER, READ_REAL."),
        0x1939: (None,
                 "; typed-write buffer state (VERIFIED-BINARY, partial"
                 " decode): (00F7h)=A mode byte (bit0/bit1 tested),"
                 " descriptor bit 4 = pending buffered record (res"
                 " on entry), record word at desc+2 checked nonzero,"
                 " B/C zero tests gate a tail path. Callers TYPED_"
                 "RESET x2/CLOSE/READ_INT/WRITE_INT."),
        0x19CA: (None,
                 "; (00F7h) bit0 set -> return with DE as passed;"
                 " else install (00F0h)=HL and retry r_19DE until"
                 " Z (VERIFIED-BINARY). Callers TYPED_WRITE_INT x2."),
        0x19DE: ("TYPED_WRITE_RECORD",
                 "; flush pending typed record (VERIFIED-BINARY): set"
                 " descriptor bit 4, return if bit 5 clear, BDOS 1Ah"
                 " (random write) with desc+30h then FCB at desc+0Ch"
                 " (DOCUMENTED offset). Callers TYPED_CLOSE x2,"
                 " TYPED_WRITE_INT, FLUSH, SEEK_TYPED."),
        # Batch 8 (2026-12-26): predicate-tail pattern sweep over the
        # whole walk (ld hl,1 + cond ret family). Completes the
        # six-operator compare set; siblings TRUE_IF_Z (06C1),
        # TRUE_IF_NZ (06D4), TRUE_IF_NC (06E7), TRUE_IF_Z_OR_C (06FA),
        # TRUE_IF_NZ_AND_NC (070E) came with the vendor catalogue.
        0x0722: ("TRUE_IF_C",
                 "; compare tail: HL := 1 if C else 0"
                 " (VERIFIED-BINARY). Callers: INT_LT, REAL_LT,"
                 " STRING_LT tails -- completes the six relational"
                 " operator tails."),
        0x0734: (None,
         "; pseudo-Pascal (VERIFIED-BINARY; value-confirmed on real\n"
         "; bytes in the py3 z80 emulator 2026-12-26, incl. wrap\n"
         "; cases 32767*2=-2, 255*255=-511). DE = Left, HL = Right,\n"
         "; result HL; per-instruction comments map the statements:\n"
         "; function Mul16(Left {DE}, Right {HL}: Integer): Integer;\n"
         "; var Acc, Mult, Mcand: Integer; Bits: Byte;\n"
         "; begin\n"
         ";   Mcand := Left; Mult := Right; Acc := 0;\n"
         ";   if Mult div 256 <> 0 then Bits := 16\n"
         ";   else begin Mult := Mult mod 256; Bits := 8 end;\n"
         ";   repeat  { shift-and-add }\n"
         ";     Acc := Acc * 2;\n"
         ";     if Mult >= 32768 then Acc := Acc + Mcand;\n"
         ";     Mult := Mult * 2; Bits := Bits - 1\n"
         ";   until Bits = 0;\n"
         ";   Mul16 := Acc  { 16-bit wrap, no overflow check }\n"
         "; end;\n"
         "; INT_SQR falls through with DE := HL (square = x * x)."),
        0x074E: (None,
         "; pseudo-Pascal (VERIFIED-BINARY; value-confirmed on real\n"
         "; bytes in the py3 z80 emulator 2026-12-26: trunc toward\n"
         "; zero, all four sign combos -- owner's model confirmed).\n"
         "; DE = Dividend (left), HL = Divisor (right); quotient in\n"
         "; HL, signless remainder survives in DE (INT_MOD gives it\n"
         "; the dividend's sign). Restoring division:\n"
         "; procedure Div16(Dividend, Divisor: Integer;\n"
         ";   var Quot {HL}, Rem {DE}: Integer);\n"
         "; var Neg: Boolean; N, D, R, Q: Word; I: Byte;\n"
         "; begin\n"
         ";   Neg := (Dividend < 0) <> (Divisor < 0); { in A, pushed }\n"
         ";   N := Abs(Dividend); D := Abs(Divisor);  { 2x INT_ABS }\n"
         ";   R := 0; Q := 0;   { Q shifts in via DE, N shifted out }\n"
         ";   for I := 1 to 17 do { 1 warm-up + 16 real rounds }\n"
         ";     begin\n"
         ";       R := 2*R + (N div 32768);  { N MSB via carry }\n"
         ";       if R >= D then begin R := R - D; Q := 2*Q + 1\n"
         ";       end else begin R := R + D; Q := 2*Q end; {restore}\n"
         ";     end;\n"
         ";   if Neg then Q := -Q;  { tail via NEGATE_HL }\n"
         ";   Quot := Q; Rem := R\n"
         "; end;"),
        0x07BF: ("NEGATE_HL",
                 "; HL := -HL two's complement (VERIFIED-BINARY: cpl,"
                 " cpl, inc hl). Callers: INT_ABS negative branch,"
                 " INT_DIV sign tail (jr), WRITE_INTEGER x2,"
                 " READ_INTEGER, REAL_TRUNC."),
    }

    # Per-instruction trailing comments (owner request 2026-12-26):
    # pseudo-Pascal statement aligned with the machine instruction it
    # corresponds to. Keyed by address; comments are inert to pasmo,
    # byte identity unaffected.
    INLINE_COM = {
        # RND_STEP LCG body (value-oracle confirmed 2026-12-26).
        0x07CE: "BC := HiWord(seed); (4 B at 00D8h)",
        0x07D2: "DE := LoWord(seed);",
        0x07D6: "(* push BC, DE: save seed for the +seed fold *)",
        0x07D8: "(* (A,B,C,D,E) := (B,C,D,E,0): 40-bit >>1 via the",
        0x07D9: "rra/rr-chain below = (BC,DE) := seed * 128 mod 2^32 *)",
        0x07E7: "HL := LoWord(seed); (from stack)",
        0x07E8: "DE := (seed*128)Lo + LoWord(seed)  { => *129 }",
        0x07EA: "HL := HiWord(seed); (from stack)",
        0x07EB: "HL := (seed*128)Hi + HiWord(seed) + carry",
        0x07EF: "HL := 62E9h",
        0x07F2: "HL := low half + 62E9h",
        0x07F3: "LoWord(seed) := HL; (carry feeds the high add)",
        0x07F7: "HL := 3619h",
        0x07FA: "HL := high half + 3619h + carry",
        0x07FC: "HiWord(seed) := HL",
        0x07FF: "(* BC := HiWord(new seed) for callers *)",
        # --- Pseudo-code blocks for understood helpers (owner request
        # 2026-12-26); bodies read off analysis/runtime-disasm.asm. ---
        # CONOUT: saved-register console out (owner: "kald til b6 med
        # gemte registre").
        0x0392: "(* procedure CONOUT(ch: byte); -- pushes all:",
        0x0397: "  push(word(ch)); call(000B6h);  { trampoline }",
        0x039A: "  { arg pushed as word, popped back to IX }",
        0x039E: "(* pops restore every caller register *)",
        # WRITE_HEX_DIGIT: DAA nibble -> ASCII, tail-jump to CONOUT.
        0x0494: "(* CONOUT(nibble as hex digit): 0..9 -> '0'..'9',",
        0x0496: "   A..F -> 'A'..'F' via the DAA ASCII adjust trick *)",
        # UPPERCASE (owner hint): ASCII lower range folded.
        0x047D: "(* if ch in ['a'..'z'] then ch := ch - 20h; *)",
        # HL_TO_A (owner naming; earlier called CLAMP_BYTE): saturating
        # HL -> A conversion, verified against bytes.
        0x0509: "(* HL_TO_A: if HL < 0 then A := 0 (CF set)",
        0x050A: "   else if Hi(HL) = 0 then A := Lo(HL) (CF clear)",
        0x0511: "   else A := 0FFh (CF clear); *)",
        # REAL_LOAD (vendor name; owner: "laeser 6 bytes ind i HL,DE,BC").
        0x056B: "(* REAL_LOAD: (L,H) := (P^, P[1]); P := P+2 { b0,b1 }",
        0x056F: "   push(word of (E,D));  { keep b0,b1 for HL }",
        0x0570: "   (E,D) := (P^, P[1]); P := P+2;  { b2,b3 }",
        0x0574: "   (C,B) := (P^, P[1]);  { b4,b5 }",
        0x0577: "   (L,H) := popped;  { => HL=b0b1, mantissa = (B|80h)",
        0x0578: "      CDE.H fixed-point, B.7 = sign } *)",
        # SET_BYTE_ADDR: stack-frame set bitmap cell + bit mask.
        0x05F9: "(* set-op helper: addr := SP + ((B and 0F8h) shr 3) + 2;",
        0x0605: "   bit := (B and 7) + 1;  { consumed by caller }",
        0x060A: "   A := 1 shl ((B and 7) - 1) via rla; { bit mask } *)",
        # ADD10 (earlier POP_REAL_SHADOW): load shadow bank from stack.
        0x0AB7: "(* pop HL, DE, BC into the SHADOW bank (2nd operand)",
        0x0ABA: "   of a real value; exx brackets the bank switch *)",
        # SRIGHT/RIGHT + SLEFT/LEFT (Math48): 40-bit mantissa shifts
        # through cleared carry (see DESCRIPTIVE for bias/rounding).
        0x0BB6: "(* SRIGHT->RIGHT: (B,C,D,E,H) := (B,C,D,E,H) shr 1, carry",
        0x0BB7: "   in = 0 (or a clears it); rr-chain = mantissa div 2",
        0x0BB9: "   (quotient bit lands in B.7) *)",
        0x0BC2: "(* SLEFT->LEFT: (B,C,D,E,H) := (B,C,D,E,H) shl 1,",
        0x0BC3: "   carry in = 0; rl-chain = times 2 *)",
        # ADDAC / SUBAC / CMPAC (Math48): byte-wise
        # chains against the exx shadow bank, LSB (H) first.
        0x0BCE: "(* ADDAC: REAL += SHADOW (mantissa bytes, LSB first):",
        0x0BCF: "   exx selects shadow bank for the addend *)",
        0x0BD2: "   H := H + Sh(H); ... same E,D,C,B with adc ... *)",
        0x0BE8: "(* SUBAC: REAL -= SHADOW: H := H - Sh(H), then sbc chain *)",
        0x0C02: "(* CMPAC: compare mantissas byte-wise MSB..LSB (B first):",
        0x0C06: "   first differing byte sets flags (ret nz); Z",
        0x0C0B: "   on entry to the H test => all 5 bytes equal *)",
        # GETCIX (Math48, byte order adapted): unpack 6-byte real.
        0x0FAF: "(* L,H,E,D,C,B := (IX+0..5): unpack 6-byte real",
        0x0FB2: "   record (exponent at IX+0) *)",
        # BDOS_ENTRY: BDOS jump-table entry.
        0x0320: "(* BDOS jumptable base from (0001h); entry = base+DE",
        0x0323: "   (3-byte entries => fn = DE div 3, HYPOTHESIS) *)",
        # FETCH_WORK_CHAR / EMIT_ZERO / EMIT_CHAR: STR_REAL builder.
        0x1115: "(* ch := Work[IY]; IY := IY+1; if ch = 0 then",
        0x111B: "   IY := IY-1;  { back up at end of work buffer }",
        0x111F: "   ch := '0';  { default digit }",
        0x1121: "   Out^ := ch; Out := Out+1;  { append to result } *)",
        # --- File / typed-IO cluster (bodies re-read from disasm
        # 2026-12-27; descriptor = cell (00F0h), iores cell (00E0h),
        # typed mode byte (00F7h)). ---
        0x159B: "(* text input refill: desc := (00F0h); if (00E0h) <> 0",
        0x15A4: "   then error-mode exit; if (desc) bit 5 (eof) then",
        0x15A9: "   exit; file-type nibble <> 0 -> typed path;",
        0x15AF: "   count := (desc+2): count >= 0 -> record already",
        0x15B4: "   buffered (NEXT_RECORD); else C := 14h, BDOS_REC_IO *)",
        0x15C7: "(* NEXT_RECORD: inc (desc+2); P := desc + 2Eh + count;",
        0x15CE: "   if P^ = 1Ah (EOF sentinel) then dec (desc+2)",
        0x15DB: "   (retract); else continue per-record advance *)",
        0x1471: "(* reset prelude: r_149B; DE := desc+0Ch (CP/M FCB);",
        0x147C: "   BDOS SELECT DISK (C=0Fh); if (00F6h) <> 0 then",
        0x1486: "   BDOS DELETE (C=13h, DE=FCB); then BDOS MAKE",
        0x148C: "   (C=16h) -- fn numbers per CP/M convention *)",
        0x18E0: "(* arm iores: (00E0h) := 0Fh before block-read op *)",
        0x1A56: "(* arm iores: (00E0h) := 0Eh before seek op *)",
        0x1A5C: "(* save DE into shadow HL (push/exx/pop/exx);",
        0x1A65: "   HL := DE := 0; A := 10h; then hl/adc-hl doubling",
        0x1A67: "   chain (block*128 scale, HYPOTHESIS) *)",
        0x1939: "(* SET_DESC_MODE: (00F7h) := A (typed mode byte) *)",
        0x193D: "(* desc := (00F0h); if desc bit 4 (flush pending)",
        0x1944: "   then clear it; if mode bit 0 and count (desc+2)",
        0x194F: "   = 0 then first-record special path *)",
        0x1973: "(* if mode bit 0 then set desc bit 5 (eof pending);",
        0x197E: "   P := desc + 2Eh + count; PAD_IF_MODE; then copy *)",
        0x198C: "(* LDI record-copy: continue while LDI pair counter",
        0x1991: "   <> 0; cross 80h pages via A page counter *)",
        0x1996: "(* RECORD_COUNT_BUMP: (desc+2) := (A+1) and 7Fh;",
        0x199F: "   on wrap to 0 -> flush via local 19DEh (sets",
        0x19E3: "   desc bit 4 + BDOS fn 22h = WRITE RANDOM) *)",
        0x19CA: "(* PAD_IF_MODE: save A; if (00F7h) bit 0 then",
        0x19D2: "   swap DE/HL (pad pointer adjust) *)",
        0x19EA: "(* BDOS_REC_IO: desc := (00F0h); DE := desc+30h;",
        0x19F4: "   BDOS call with C := 1Ah; then DE := desc+0Ch",
        0x19FB: "   (FCB) and a 2nd BDOS call with the caller's C *)",
        0x1A8A: "(* desc := (00F0h); unpack words: DE := (desc+4..5)",
        0x1A95: "   (pushed), BC := (desc+6..7), DE := (desc+8..9) *)",
        0x1C46: "(* (00F0h) := HL (descriptor); if file-type nibble",
        0x1C4D: "   <> 0 then arm iores: (00E0h) := 10h *)",
        0x1EBA: "(* startup banner: WRITE_STRINGZ with the string",
        0x1EBD: "   literal inline after the call; the following",
        0x1EBE: "   'instructions' are the string bytes (HYPOTHESIS) *)",
        # --- Real-arithmetic helpers (bodies re-read 2026-12-27;
        # shadow bank (exx) = second operand everywhere). ---
        0x0A49: "(* if SHADOW sign (B.7) set then negate via",
        0x0A4D: "   normalise path (0AC4h); else test shadow exponent *)",
        0x0A50: "(* SHADOW exponent zero-test: ret z when the second",
        0x0A56: "   operand is zero; else push-compare block *)",
        0x0ABD: "(* SHADOW sign test: bit 7 of shadow B; negative ->",
        0x0AC1: "   0A50h path; else normalise + compare *)",
        0x0AC4: "(* normalise (0ACBh) then compare exponents (0A50h);",
        0x0ACA: "   ret c when less *)",
        0x0ACB: "(* if exponent L = 0 then set sign bit B.7 (mark",
        0x0ACE: "   zero as negative); inc/dec L only sets flags *)",
        0x0AD3: "(* series alignment: if SHADOW exp = 0 -> ZERO;",
        0x0ADA: "   if own exp = 0 then ret; own := own + shadow",
        0x0ADE: "   exponent (bias-adjust via 0B89h) *)",
        0x0B31: "(* exponent difference: if own exp = 0 then ret;",
        0x0B35: "   A := shadow L - own L; ccf; bias-adjust (0B89h);",
        0x0B3B: "   push HL three times (result frame) *)",
        0x0B89: "(* exponent bias adjust: add/sub 080h selected by",
        0x0B8B: "   carry (overflow-guarded); fallthrough stores L *)",
        0x0F70: "(* series frame: save BC/DE/HL/AF; EQUAL (0FE8h);",
        0x0F74: "   FPMUL (0AD3h); CALCS (0F85h); restore",
        0x0F7E: "   shadow bank + registers *)",
        0x12F4: "(* scale down: if exp = 0 then ret; set B.7; mantissa",
        0x12FC: "   := mantissa shr 2 via two SRIGHT calls +",
        0x1302: "   carry fold (add a,h) *)",
        # Hex output pair.
        0x0486: "(* WRITE_HEX_HL: write H then L as 4 hex chars *)",
        0x048B: "(* WRITE_HEX_BYTE: high nibble (rra x4) then low",
        0x0493: "   nibble, each via WRITE_HEX_DIGIT *)",
        # --- Integer <-> text cluster (bodies re-read 2026-12-27). ---
        0x0802: "(* INT_TO_DECIMALS (WRITE_INTEGER core): IX points at",
        0x0804: "   the output buffer; each digit is stored there as a",
        0x0807: "   char (digit + '0'), extracted via DIVMOD_BYTE (081Eh) *)",
        0x0833: "(* READ_INT: (IX)^ = '$' -> C=0 (hex mode), else C!=0",
        0x083C: "   (decimal); skip '$'; UPPERCASE + sub '0', valid up",
        0x083E: "   to '9', or 'A'..'F' too when C=0 *)",
        0x0879: "(* STR_CONCAT (STRBUILT '+' concat): frame = [ret][arg",
        0x087B: "   word][string bytes...]; IX := ret addr (returned via",
        0x0881: "   jp (ix) at 08A0h); strings SP-relative via offset *)",
        0x0883: "(* total len = arg + (len byte); >255 -> error 01 (App.",
        0x0886: "   G); strings never exceed 255 (owner) *)",
        0x088F: "(* allocate below SP: result lands right after the two",
        0x0892: "   strings; ldir copies len+1 (length byte + body) *)",
        0x089B: "(* lddr copies the 2nd string body back-to-back *)",
        0x08A0: "(* return via jp (ix) -- IX holds saved return addr *)",
        0x08DF: "(* STR_LEN (STRBUILT len): IX := return address (returned",
        0x08E1: "   via jp (ix) at 08ECh); arg word low byte = string",
        0x08E3: "   length, passed by value (length byte NOT read) *)"
        ,
        0x08E7: "(* target = SP + len + 1 (the string's length-byte slot) *)",
        0x08E8: "(* pop string: SP := target (body discarded); the",
        0x08E9: "   result A := HL := len (owner reading, verified) *)",
        # STR_POS: PUSH/POP work as a register bank (owner asked for a
        # thorough explanation; value oracle samples/source/POSN.PAS).
        0x08EE: "(* STR_POS (STRBUILT pos(sub,str)): strings live on",
        0x08F0: "   the stack as [len][body] frames, first = str, 2nd",
        0x08F4: "   = sub (SP-relative); IX := ret addr (jp (ix) exit",
        0x08F6: "   at 092Dh); C := len(str), B := len(sub); IY :=",
        0x08F8: "   end-of-frames (= SP to restore before return) *)",
        0x0904: "(* len(sub) > len(str) -> not found (HL := 0) *)",
        0x0908: "(* C := len(str) - len(sub) + 1: candidate windows *)",
        0x090A: "(* window start: PUSH BC/DE/HL parks the outer state",
        0x090C: "   (counters B,C + both string pointers) so the",
        0x090D: "   inner scan is free to clobber them; scan compares",
        0x090F: "   (DE) = sub[i] against (HL) = str[k+i] *)",
        0x0911: "(* mismatch: POP restores B/C/pointers (B reloads",
        0x0914: "   per window), INC HL advances the str window,",
        0x0916: "   DEC C; C = 0 -> HL := 0, jp (ix) (not found) *)",
        0x091D: "(* match: INC both pointers, djnz B; B = 0 means",
        0x091F: "   the whole sub matched -> fall through to found *)",
        0x0924: "(* found: position := pointer difference via SBC",
        0x0927: "   HL,DE (stack addresses = offsets), then",
        0x092B: "   SP := IY pops both frames. pos = 1-based, 0 = not",
        0x092D: "   found (value oracle: samples/source/POSN.PAS) *)",
        # STR_INSERT (vendor name PPAS.SYM 095C). Frame: caller pushes
        # src [len][body] inline, then &dest word, then pos word (top).
        # $F6 scratch cell holds the popped &dest (both ldir blocks
        # re-read it at 0992h/09B9h after DE is juggled).
        0x095C: "(* STR_INSERT (PPAS.SYM; STRBUILT INSERT(src,dest,",
        0x095E: "   pos) e.g. insert('X', s, 1)): STRPOS_HL_TO_A gives",
        0x0961: "   A := pos (-> C; 0 or >255 -> error 02). dest is",
        0x0962: "   passed BY REFERENCE: its [len][body] frame pointer",
        0x0963: "   is popped here and stashed in scratch cell $F6h;",
        0x0967: "   src is the inline frame left at (SP); B := string",
        0x096E: "   capacity (set by caller; HYPOTHESIS: string[N] N)",
        0x0974: "   (* new dest len := min(len src + len dest, B) ->",
        0x0975: "      dest len byte (de); old len kept D, src len E *)",
        0x0979: "   (* pos past dest end -> _skip5: append at end",
        0x097F: "      (C := D+1) or no-op; counts clamped vs B *)",
        0x0990: "   (* shift dest tail right by src bytes (lddr),",
        0x09AF: "      room first; then bytes to copy := min(B-pos+1,",
        0x09B6: "      len src); LDIR src body (SP+1) -> dest at pos *)",
        0x09C7: "(* _skip8: SP := past src frame (both args popped)",
        0x09CA: "   via len byte; jp (ix) returns; $F6 free again *)",
        # REAL_DIV prologue (owner reading 2026-12-28): real value
        # lives in (L,B,C) = exponent, sign+mantissa-hi, mantissa-lo;
        # the shadow real is the ALT-bank copy (L',B',C' -- same idiom
        # as r_0A49 sign test / r_0A50 shadow exponent test).
        0x0A3B: "(* REAL_DIV: exx -> test the SHADOW real's exponent",
        0x0A3C: "   byte L (owner: shadow bank holds the divisor);",
        0x0A3D: "   exponent 0 => divisor = 0.0. exx restores the",
        0x0A3E: "   bank but Z flag survives (exx leaves flags) *)",
        0x0A3F: "(* error code preloaded; jp z raises 04 (div by 0)",
        0x1666: "(* numeric-read EOF gate: at end of input (IX)^ = 0",
        0x166D: "   arm iores := 09h (appendix F: numeric read error)",
        0x1672: "   and set carry (error return) *)",
        0x10A7: "(* EXP_DIGIT_CAP: cap exponent digit count at 11;",
        0x10AE: "   rounding via DIGIT_BUMP (11BCh); '-' emitted when",
        0x10B6: "   exponent negative *)",
        0x10CB: "(* DIGIT_LOOP: fetch work char (1115h) C times;",
        0x10D2: "   if D <> 0 then emit '.' (fraction follows) *)",
        0x10ED: "(* EXP_SIGN_EMIT: if E.7 then emit 'E'; default '+';",
        0x10FB: "   if H.7 then H := -H (abs exponent value) *)",
        0x1127: "(* FORMAT_SETUP: save IY; if L = 0 (zero value) fill",
        0x112D: "   work buffer with 12 '0', terminate, FORMAT_END *)",
        0x11BC: "(* DIGIT_BUMP: slot := IY + A; old := slot^; slot",
        0x11C6: "   cleared; if old >= '5' carry into next digit up *)",
        0x11DF: "(* REAL_ZERO_INIT: shadow BC := 0; ZERO (0BAEh);",
        0x11E7: "   (IX)^ uppercased, '.' tested -> fraction parse *)",
        0x125A: "(* EXP_RANGE_CHECK: shadow C + 80h must lie inside",
        0x1261: "   [5Ah, 0A5h] window (bytes VERIFIED, numbers",
        0x1263: "   HYPOTHESIS); carry = out of range *)",
        0x1272: "(* FETCH_DIGIT: A := (IX)^ - '0'; carry set unless",
        0x1279: "   0 <= A < 10 *)",
        0x1281: "(* DEC_EXPAND (PWRTEN): n := abs(L); index := ",
        0x128D: "   (n shr 2) + 1; table walk bound 0FFFCh/6 *)",
        # Small-count validator (owner reading 2026-12-27, confirmed
        # against bytes AND the vendor name SHIFT_CLAMP16 in PPAS.SYM):
        # extracts a shift count 0..15 from (D,E).
        0x079D: "(* SHIFT_CLAMP16 (vendor name): (L,H) := (E,D); if",
        0x07A0: "   D <> 0 or E >= 16 then reject (see _skip below);",
        0x07A7: "   else B := value (callers use B as shift-loop",
        0x07A8: "   counter) and Z := (value = 0) *)",
        0x07AA: "(* reject: A := 0 so Z is SET, HL := 0 -- the value",
        0x07AB: "   was not an integer in 0..15 (owner-verified) *)",
        0x0792: "(* get shift count (079Dh); reject -> ret z;",
        0x0796: "   HL := HL shr B (srl/rr loop, B validated calls) *)",
        0x07C7: "(* ODD (vendor name): HL := HL and 1 -- 1 when odd,",
        0x07CB: "   0 when even; Z flags the even case (owner) *)",
        # --- Console / INSTALL misc cluster (bodies re-read 2026-12-27) ---
        0x03A4: "(* CONSTAT with all caller registers saved: call the",
        0x03A9: "   00B3h CONSTAT trampoline; result byte -> A via",
        0x03AC: "   the shared epilogue at 039Eh *)",
        0x03BC: "(* WRITE_STRINGZ (inline literal follows the call);",
        0x03C0: "   then C := C-1, A := (BC) for the caller *)",
        0x03C7: "(* INSTALL answer scan: DE := (00E2h)+1; skip blanks;",
        0x03D4: "   clear 3-byte answer buffer at 0065h via FILL_SPACE *)",
        0x0435: "(* wildcard gate: if C <> 0 and (DE)^ not in {'?',",
        0x0442: "   '*'} then fall through to keyword match *)",
        0x0459: "(* MATCH_KEYWORD: uppercase A; blanks pass; cpir over",
        0x0462: "   the 14-byte keyword table at 046Fh (Z = found) *)",
        0x04DA: "(* menu print: count := (0157h); count = 0 -> CONOUT",
        0x04E3: "   tail; else index the 04FBh text table by count *)",
        0x1E21: "(* KEYPRESS helper: IX := (00F2h) key-buffer pointer;",
        0x1E25: "   DE := 1 *)",
        0x1F01: "(* REINIT_PROGRAM: SP := 0100h; HL/BC := memory bounds",
        0x1F04: "   (0FC80h/0FF00h here; vary per program); then",
        0x1F0A: "   ENTRY_INIT1 -- full relaunch (HYPOTHESIS name) *)",
        0x1380: "(* frame-rebase tail: pop IY/IX; DE := SP; B := 0;",
        0x138D: "   HL := SP + 20h; tail-jump (IY) *)",
        0x13F7: "(* INSTALL retry message: B := 6, HL := 1427h text;",
        0x1400: "   inner loop reads (00E2h)+1 skipping blanks *)",
        0x07AE: "(* INT_CMP (signed <): swap operands; test signs via",
        0x07AF: "   H xor D; opposite signs -> CF := sign of HL-side",
        0x07B2: "   (jp m -> RETURN_C_IS_BIT7 below); same signs:",
        0x07B5: "   cp high then low (Z = equal, CF = less) *)",
        # INT_MUL shift-and-add body.
        0x0734: "Mcand := Left;",
        0x0736: "Mult := Right;",
        0x0737: "Acc := 0;",
        0x073A: "if Mult div 256 <> 0 then Bits := 16",
        0x073E: "else begin",
        0x0740: "Mult := Mult mod 256; Bits := 8; end;",
        0x0743: "repeat Acc := Acc * 2;",
        0x0744: "Mult := Mult * 2; (carry := old bit 15)",
        0x0747: "if carry then",
        0x0749: "Acc := Acc + Mcand;",
        0x074A: "Bits := Bits - 1",
        0x074B: "until Bits = 0;",
        0x074D: "Mul16 := Acc;",
        # INT_DIV restoring-division body.
        0x074E: "Neg := (Dividend < 0) <> (Divisor < 0);",
        0x0750: "{ sign saved over the calls }",
        0x0751: "D := Abs(Divisor);",
        0x0755: "N := Abs(Dividend);",
        0x0759: "BC := D; (subtrahend)",
        0x075B: "R := 0; Q := 0;",
        0x075E: "for I := 1 to 17 do",
        0x0760: "R := 2*R + (N div 32768);",
        0x0762: "if R >= D then (try R := R - D)",
        0x0764: "else (restore):",
        0x0766: "R := R + D;",
        0x0768: "Q := 2*Q + (R >= D);",
        0x0769: "(shift: N MSB out, Q bit in)",
        0x076D: "I := I - 1",
        0x076E: "until I = 0;",
        0x0770: "Quot := Q; Rem := R;",
        0x0772: "if not Neg then exit;",
        0x0773: "else Quot := -Quot",
    }

    def align_tabs(text, col=32):
        # Tab-pad to a fixed trailing-comment column (owner request
        # 2026-12-26): leading tab counts as 8 columns, each pad tab
        # advances to the next 8-column stop until >= col.
        w, pad = 8 + len(text[1:]), ""
        while w < col:
            w += 8 - w % 8
            pad += "\t"
        return pad or "\t"

    # --alocal blocks (owner request 2026-12-26, hybrid scheme): a
    # pure L_XXXX jump target becomes _LXXXX, a pasmo --alocal label
    # whose scope runs from the preceding GLOBAL label to the next
    # (official manual, --alocal). Targets referenced from outside
    # their own block (shared epilogues, cross-routine jumps) are
    # promoted to global, to fixpoint. A mis-scope could never
    # silently corrupt bytes: a cross-scope ref to a _-label is a
    # hard pasmo error (verified probe 2026-12-26), and the cmp
    # against work/program.com remains the byte-identity gate.
    def _named(t):
        return (t in syms or (t in DESCRIPTIVE and DESCRIPTIVE[t][0])
                or t in helpers)

    # Boundaries must be addresses where a GLOBAL label is actually
    # EMITTED: catalogue entries that are not instruction starts
    # (mid-instruction entries like 0E82h inside REAL_ARCTAN) emit no
    # label, so intersecting with `starts` is required -- pasmo sees
    # one block across them and a phantom boundary would let two
    # same-named locals into one scope (duplicate-label error).
    boundaries = (set(routines) & starts) | set(helpers) | {
        a for a in pending_labels if _named(a)}

    def _block(x):
        return max([b for b in boundaries if b <= x], default=0x0100)

    refs = {}  # jump-target address -> addresses of jumps referencing it
    for a, (_mn, _c, t) in rel_fixups.items():
        refs.setdefault(t, []).append(a)
    while True:
        promote = [t for t, srcs in refs.items() if t not in boundaries
                   and any(_block(s) != _block(t) for s in srcs)]
        if not promote:
            break
        boundaries.update(promote)
    LOCAL_LABELS = {t for t in refs if t not in boundaries}

    # Owner-requested simple names for the --alocal locals
    # (2026-12-26). Default role names from the jump shape: _loop
    # (entered by a backward jump), _skip (forward conditional),
    # _exit (forward unconditional); duplicates inside one block get
    # a numeric suffix. LOCAL_NAMES entries (address -> name)
    # override the default; a leading '_' is added if missing.
    # Promoted (cross-block, global) targets ignore overrides:
    # global labels must not start with '_' (pasmo would localise
    # them under --alocal).
    LOCAL_NAMES = {
        # 0x0760: "loop",   # example override
    }

    def _local_name(t):
        n = LOCAL_NAMES.get(t)
        if n:
            n = n if n.startswith("_") else "_" + n
            if re.fullmatch(r"_[A-Za-z][A-Za-z0-9_]*", n):
                return n
        back = any(s > t for s in refs[t])
        cond = any(rel_fixups[s][1] or rel_fixups[s][0] == "djnz"
                   for s in refs[t])
        return "_loop" if back else ("_skip" if cond else "_exit")

    LOCAL_NAME = {}
    by_block = {}
    for t in sorted(LOCAL_LABELS):
        by_block.setdefault(_block(t), []).append(t)
    for ts in by_block.values():  # number only real collisions
        freq, used = {}, {}
        for t in ts:
            freq[_local_name(t)] = freq.get(_local_name(t), 0) + 1
        for t in ts:
            base = _local_name(t)
            if freq[base] > 1:
                used[base] = used.get(base, 0) + 1
                LOCAL_NAME[t] = f"{base}{used[base]}"
            else:
                LOCAL_NAME[t] = base

    def loc_com(text):
        # Keep L_XXXX mentions inside descriptive/inline comments in
        # step with the renamed labels (L_0760 -> its local name).
        return re.sub(
            r"\bL_([0-9A-F]{4})\b",
            lambda m: LOCAL_NAME.get(int(m.group(1), 16), m.group(0)),
            text)

    def target_label(t):
        if t in syms:
            return syms[t]
        if t in DESCRIPTIVE and DESCRIPTIVE[t][0]:
            return DESCRIPTIVE[t][0]
        if t in helpers:
            return f"r_{t:04X}"
        if t in LOCAL_LABELS:
            return LOCAL_NAME[t]
        return f"L_{t:04X}"

    span_idx = 0
    for addr, mn, ops in instrs:
        # Emit each data span once, as db chunks, and skip the
        # (misdecoded) instruction lines inside it.
        if span_idx < len(DATA_SPANS) and addr == DATA_SPANS[span_idx][0]:
            lo, hi = DATA_SPANS[span_idx]
            out.append(f"; --- data span {lo:04X}h..{hi:04X}h: data, not code ---")
            if lo == 0x0103:
                out.append("; Config head (INSTALL.DOC layout,")
                out.append("; analysis/installer-doc.md; values from")
                out.append("; work/program.com), labelled on their db")
                out.append("; lines. Unreferenced by prefix code --")
                out.append("; inherited from the PPAS.COM image.")
            fields = {fa: (fn, fc) for fa, fn, fc in CFG_FIELDS
                      if lo <= fa <= hi}
            pos = lo
            while pos <= hi:
                if pos in fields:
                    # db chunks break at field starts so the label
                    # sits directly above the field's first byte.
                    fn, fc = fields[pos]
                    out.append(f"; {fc}")
                    out.append(f"{fn}:")
                nxt = [fa for fa in sorted(fields) if fa > pos]
                limit = min(hi + 1, nxt[0] if nxt else hi + 1, pos + 16)
                chunk = truth[pos - 0x0100: limit - 0x0100]
                # Leading 0: pasmo treats letter-leading `A7h` as a symbol.
                out.append("\tdb\t" + ",".join(f"0{b:02X}h" for b in chunk))
                pos += len(chunk)
            out.append("; --- end of data span ---")
            out.append("")
            span_idx += 1
            continue
        if in_data(addr):
            continue
        # Math48 regions: one INCLUDE line replaces all emission inside
        # each span; see FP_SPANS note above.
        span_hit = False
        for lo, hi, fname, banner in FP_SPANS:
            if lo <= addr < hi:
                span_hit = True
                if addr == lo:
                    out.extend(banner)
                    out.append('\tINCLUDE "%s"' % fname)
                break
        if span_hit:
            continue
        emitted_labels = set()
        if addr in routines:
            r = routines[addr]
            note = r["name_or_note"].replace("`", "").replace("\n", " ")
            out.append(f"; {r['address']}: {note} ({r['evidence']})")
            # Vendor name when PPAS.SYM has one, descriptive name from
            # a decode, r_XXXX otherwise.
            label = (syms.get(addr)
                     or (DESCRIPTIVE[addr][0] if addr in DESCRIPTIVE else None)
                     or f"r_{addr:04X}")
            out.append(f"{label}:")
            if addr in DESCRIPTIVE:
                out.append(loc_com(DESCRIPTIVE[addr][1]))
            emitted_labels.add(label)
        elif addr in syms:
            # Vendor symbol not in the routine catalogue (e.g. the
            # 0264h..0324h BDOS helpers); keep the name as a label.
            out.append(f"{syms[addr]}:  ; name from PPAS.SYM")
            if addr in DESCRIPTIVE:
                out.append(loc_com(DESCRIPTIVE[addr][1]))
            emitted_labels.add(syms[addr])
        elif addr in helpers:
            name, cmt = DESCRIPTIVE.get(addr, (None, None))
            label = name or f"r_{addr:04X}"
            if cmt is None:
                cmt = ("; helper: contract not yet characterised")
            out.append(f"{loc_com(cmt)} [{helpers[addr]} caller site(s):"
                       f" {helper_callers(addr)}]")
            out.append(f"{label}:")
            emitted_labels.add(label)
        if addr in pending_labels:
            # Relative-jump target: vendor name, descriptive name,
            # helper label, or L_XXXX. Skip if the same name was
            # just emitted by an earlier branch.
            label = target_label(addr)
            if label not in emitted_labels:
                if addr in DESCRIPTIVE:
                    out.append(loc_com(DESCRIPTIVE[addr][1]))
                lline = f"{label}:"
                if label.startswith("_"):
                    # Simple names hide the address; keep it as a
                    # trailing comment for raw-dump cross-reference
                    # (owner reads hex offsets in the binary).
                    lline += align_tabs("\t" + lline) + f"; {addr:04X}h"
                out.append(lline)
        if addr in raw_jumps:
            raw = truth[addr - 0x0100: addr - 0x0100 + 2]
            out.append(f"; mid-instruction entry (raw bytes, see converter note)")
            out.append("\tdb\t" + ",".join(f"0{b:02X}h" for b in raw))
        elif addr in rel_fixups:
            mn, cond, target = rel_fixups[addr]
            line = (f"\t{mn}" + (f" {cond}," if cond else "")
                    + f" {target_label(target)}")
            if addr in INLINE_COM:
                line += align_tabs(line) + "; " + loc_com(INLINE_COM[addr])
            out.append(line)
        else:
            # Rewrite absolute call/jp targets to vendor labels where
            # the target carries a label in this file (pasmo resolves
            # it to the same 16-bit value; byte-identical). Named
            # addresses that are not emitted as instructions (mid-
            # instruction entries like 13B1h ASSIGN_CURSTR) or that
            # are emitted as raw db keep their numeric operand.
            ops_out = ops
            comment = ""
            if mn in ("call", "jp"):
                cond, sep, tgt = ops.rpartition(",")
                # z80dasm pads 16-bit immediates with a leading 0
                # when the first digit is numeric (`call 00325h`).
                m = re.fullmatch(r"0?([0-9A-Fa-f]{4})h", tgt)
                if m:
                    t = int(m.group(1), 16)
                    pre = cond + sep if sep else ""
                    if t == 0x0000:
                        ops_out = pre + "BDOS"  # CP/M BDOS entry
                    elif t in helpers:
                        hname = DESCRIPTIVE.get(t, (None, None))[0]
                        ops_out = pre + (hname or f"r_{t:04X}")
                    elif t in syms and t in starts and t not in raw_jumps \
                            and not in_data(t):
                        ops_out = pre + syms[t]
                    elif t in syms:
                        # SYM symbol the z80dasm walk does not break
                        # at (e.g. 167Eh READ_INTEGER sits inside a
                        # preceding instruction); keep the number
                        # and name it in a comment.
                        comment = (f"SYM: {syms[t]}"
                                   " (not on a walk boundary)")
                    elif not 0x0100 <= t < PREFIX_END:
                        # e.g. jp z,0288fh: lands in the per-program
                        # part of the .COM, not the shared prefix.
                        comment = f"target {t:04X}h outside shared prefix"
            if addr in INLINE_COM:
                comment = ((comment + "; ") if comment else "") \
                          + loc_com(INLINE_COM[addr])
            line = f"\t{mn}" + (f" {ops_out}" if ops_out else "")
            if comment:
                line += align_tabs(line) + "; " + comment
            out.append(line)

    # Byte at 1F0Dh: opcode of the per-program patched entry
    # (`ld hl,<code end>`; operands differ per program, opcode
    # 21h is shared). Verified identical in program.com and
    # arith.com; the next byte (1F0Eh) is the first difference.
    out.append("; 1F0Dh: shared opcode byte of the patched entry "
               "(operands patched per program)")
    out.append("\tdb\t021h")

    # EXECUTION ERROR annotations (owner hint 2026-12-26): the A value
    # loaded right before a jump to EXEC_ERROR(_PC) is the error number
    # of manual appendix G "Kørselsfejl" (EXECUTION ERROR nn AT PC=aaaa;
    # docs/manuals/manual_ocr.txt ~11381). Pattern-matched post-pass so
    # call sites stay correct if code moves. Comments inert to pasmo.
    exec_err_names = {
        "01": "string overflow (Streng-overloeb)",
        "02": "illegal string position (copy/delete/insert)",
        "03": "floating-point overflow",
        "04": "division by zero",
        "05": "bad sqrt argument (negative)",
        "06": "bad ln argument (<= 0)",
        "07": "bad trunc/round argument (out of int range)",
        "08": "index over/underflow (range check)",
        "09": "scalar/subrange over/underflow",
        "0A": "heap/stack collision (new/recursion, {$K+})",
        "0B": "overlay file not found",
    }
    for i in range(len(out) - 1):
        m_a = re.match(r"^\tld a,0([0-9A-Fa-f]{2})h$", out[i])
        if not (m_a and "EXEC_ERROR" in out[i + 1]
                and out[i + 1].startswith("\tjp")):
            continue
        nn = m_a.group(1).upper()
        name = exec_err_names.get(nn)
        if name and "EXECUTION ERROR" not in out[i]:
            out[i] += (align_tabs(out[i])
                       + f"; EXECUTION ERROR {nn}: {name}"
                         " (manual appendix G)")

    # Owner request 2026-12-27 (two cosmetic rewrites, bytes unchanged):
    # (a) the INT_TO_DECIMALS divisor chain reads as decimal constants;
    # (b) seed-cell operands use the rnd_seed_lo/rnd_seed_hi equates.
    dec_fix = {",02710h": ",10000", ",003e8h": ",1000",
               ",00064h": ",100", ",00ah": ",10"}
    try:
        i0 = next(i for i, l in enumerate(out)
                  if l.startswith("INT_TO_DECIMALS:"))
        for j in range(i0 + 1, i0 + 10):
            if not out[j].startswith("\tld "):
                continue
            for k, v in dec_fix.items():
                out[j] = re.sub(re.escape(k) + r"(?=\t|;|$)", v, out[j])
    except StopIteration:
        pass
    out = [l.replace("(000d8h)", "(rnd_seed_lo)")
            .replace("(000dah)", "(rnd_seed_hi)") for l in out]

    # Routine-block separation (owner requests 2026-12-26/28): blank
    # line after every unconditional `ret` AND after `jp (ix)` (the
    # popped-IX return also ends a block, like RET). An unconditional
    # `jr`/`jp` counts as a clean block end only when the next line
    # starts a new block (a label). Blank lines are inert to pasmo;
    # byte identity unaffected.
    def _is_end(line):
        s = line.strip()
        return s == "ret" or s == "jp (ix)" or (
            s.startswith(("jp ", "jr ")) and "," not in s.split(";")[0])
    def _is_label(line):
        return bool(re.match(r"[A-Za-z_][A-Za-z0-9_]*:", line))
    spaced = []
    for i, line in enumerate(out):
        spaced.append(line)
        if i + 1 >= len(out) or out[i + 1] == "" or not _is_end(line):
            continue
        # ret / jp (ix) always end a block; jr/jp only before a label.
        s = line.strip()
        if s in ("ret", "jp (ix)") or _is_label(out[i + 1]):
            spaced.append("")
    OUT.write_text("\n".join(spaced) + "\n")
    print(f"wrote {OUT} ({len(out)} lines, {len(instrs)} instructions)")


if __name__ == "__main__":
    convert()
