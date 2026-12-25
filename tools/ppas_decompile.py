#!/usr/bin/env python3
"""Prototype PolyPascal-80 decompiler.

Disassembles a user-code slice with z80dasm, recognizes the
VERIFIED-BINARY codegen idioms (see analysis/*.md) and emits
structured Pascal-like source with slot-placeholder names.
Usage: tools/ppas_decompile.py NAME [-o OUT] [--sym FILE]
Reads work/<name>.memcode.bin and the Code range from
work/<name>.mem.log. --sym loads a ZSID-style SYM file
('XXXX name') mapping slot addresses to variable names.
Verify by recompiling the output and diffing normalized
instruction streams.
"""
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CMPS = {0x06BE: "=", 0x070B: ">", 0x071F: "<", 0x06D1: "<>",
        0x06F7: "<=", 0x006E4: ">=", 0x06A5: "<="}
ARITH = {0x0734: "*", 0x074E: "DIV", 0x077F: "MOD",
         0x078A: "SHL", 0x0792: "SHR"}
REAL_CMPS = {0x06C7: "=", 0x06DA: "<>", 0x06ED: ">=", 0x0701: "<=",
             0x0715: ">", 0x0728: "<"}
REAL_OPS = {0x0A25: "+", 0x0A2E: "-", 0x0A36: "*", 0x0A3B: "/"}
REAL_FNS = {0x0C82: "sqrt", 0x0CC3: "sin", 0x0CBB: "cos",
            0x0E82: "arctan", 0x0D67: "ln", 0x0DF2: "exp", 0x0C39: "int",
            0x0C70: "frac", 0x0100C: "round", 0x0101A: "trunc"}
STR_CMPS = {0x06CC: "=", 0x06DF: "<>", 0x072D: "<", 0x0706: "<=",
            0x071A: ">", 0x06F2: ">="}
# Real literal triples (HL, DE, BC) -> source text. The exponent/
# mantissa scaling is not decoded (see analysis/reals.md); these
# three are verified from CALC/CROSSREF binaries. Unknown triples
# raise rather than guess.
REAL_LITERALS = {(0x02182, 0x0DAA2, 0x0490F): "pi",
                 (0x0087, 0x0000, 0x4800): "100.0",
                 (0x0091, 0x0000, 0x0000): "65536.0"}


class Instr:
    __slots__ = ("addr", "op", "args")

    def __init__(self, addr, text):
        self.addr = addr
        parts = text.split(None, 1)
        self.op = parts[0]
        self.args = parts[1] if len(parts) > 1 else ""


def disasm_bytes(data, load_addr, tag):
    """z80dasm -a on raw bytes; addresses remapped from origin 0x100.
    String literals embedded in the code stream (length byte + chars
    right after CALL 017EAh / CALL 0058Ch) desync z80dasm's linear
    decode; blank them to NOPs in the decode copy only (the parse
    paths read literal text from the original raw bytes)."""
    data = bytearray(data)
    for pat in (b"\xcd\xea\x17", b"\xcd\x8c\x05"):
        i = 0
        while True:
            j = data.find(pat, i)
            if j < 0:
                break
            ln = data[j + 3] if j + 3 < len(data) else 0
            if 1 <= ln <= 100 and j + 3 + ln + 1 <= len(data) \
                    and all(0x20 <= b <= 0x7e for b in data[j + 4:j + 4 + ln]):
                for k in range(j + 3, j + 4 + ln):
                    data[k] = 0
            i = j + 1
    path = os.path.join(ROOT, f"work/.decomp_{tag}.bin")
    open(path, "wb").write(bytes(data))
    out = subprocess.run(["z80dasm", "-a", path],
                         capture_output=True, text=True).stdout
    instrs = []
    for line in out.splitlines():
        m = re.match(r"\t(.+?)\t+;([0-9A-Fa-f]+)\s*$", line)
        if m:
            instrs.append(Instr(int(m.group(2), 16) - 0x100 + load_addr,
                                m.group(1).strip()))
    return instrs


def load_instrs(name):
    log = open(os.path.join(ROOT, f"work/{name}.mem.log"), errors="ignore").read()
    base = int(re.search(r"Code:\s*\d+ bytes \(([0-9A-Fa-f]+)-", log).group(1), 16)
    raw = open(os.path.join(ROOT, f"work/{name}.memcode.bin"), "rb").read()
    return disasm_bytes(raw, base, name), raw, base


def h16(s):
    return int(s.rstrip("h"), 16)


def is_imm16(args):
    return re.fullmatch(r"0[0-9a-f]+h", args) is not None


def s16(v):
    return v - 0x10000 if v >= 0x8000 else v


def _enum_ok(dec, base):
    # Positive evidence the ORIGINAL indexed this CONST string array
    # with an enum-typed variable (the only sub-word ordinal type in
    # PolyPascal-80): the element address loaded the index as a byte
    # (LD H,000h after parsing the index), or the index expression is
    # the name of a CASE selector / byte FOR variable; and the entry
    # count fits the compiler's 25-member enum limit. Without evidence
    # the array was integer-indexed: emit ARRAY[1..N], plain int labels.
    if base in dec.enum_ok_cache:
        return dec.enum_ok_cache[base]
    stride = dec.const_str_arrays[base]
    n = len(decode_const_str_array(dec.raw, base - dec.base, stride))
    named_idx = (base in dec.byte_index_bases
                 or bool(dec.const_index_expr.get(base, set())
                         & dec.enum_var_names))
    ok = named_idx and 1 <= n <= 25
    dec.enum_ok_cache[base] = ok
    return ok


def _enum_reason(dec, base, n):
    # Evidence text for the emitted enum TYPE comment, e.g.
    # "8 entries, indexed byte-wide by CASE/FOR var sf".
    names = sorted(dec.const_index_expr.get(base, set())
                   & dec.enum_var_names)
    idx = f"indexed byte-wide by CASE/FOR var {names[0]}" if names \
        else "indexed byte-wide"
    return f"probably enum: {n} entries, {idx}"


def _enum_type_name(dec):
    # Enum type name for the CONST string array driving the CASE/FOR;
    # matches the TYPE emission below. None when no array has enum
    # evidence (labels then stay plain integers).
    for base in dec.const_str_arrays:
        if _enum_ok(dec, base):
            return f"enum_{base:04X}"
    return None


def _enum_member(value, name=None):
    # enum member names are unrecoverable from code (no address); the
    # ordinal is preserved so recompilation reproduces the same code.
    # Prefixed with the enum type name so members read x_0, x_1, ...
    # No evidence of an original enum: emit the plain integer label.
    return f"{name}_{value}" if name else str(value)


def decode_const_str_array(raw, base, stride):
    """Decode a CONST string array stored in the code stream: entries of
    length byte + chars, zero-padded to stride. Stop at the first entry
    whose length byte is implausible or whose chars are not printable."""
    out = []
    off = base
    while True:
        if off >= len(raw) or not (1 <= raw[off] <= stride - 1):
            break
        ln = raw[off]
        chars = raw[off + 1:off + 1 + ln]
        # control chars are data (stdkey: ^J, ^S, ...); zero padding
        #   terminates: entries are length-prefixed
        if not all(1 <= b <= 0x7F for b in chars):
            break
        out.append(chars.decode("ascii"))
        off += stride
    return out


def _in_elem(v):
    # set elements are char codes in CALC (0x20..0x7E); integers otherwise
    if 0x20 <= v <= 0x7E:
        return "''''" if v == 0x27 else f"'{chr(v)}'"
    return str(s16(v))


def _char_literal(code):
    """Char constant for a byte code: printable -> 'X', else chr(n)."""
    if 0x20 <= code <= 0x7E:
        return "''''" if code == 0x27 else f"'{chr(code)}'"
    return f"chr({code})"


def _ppas_str_literal(text):
    # PPAS string literal: control chars as ^X (1->^A .. 26->^Z,
    #   27->^[, 28->^\\, 29->^], 30->^^, 31->^_, 127->^?); '
    #   doubled. (stdkey CONST array: '^J', '^Q^S', ...)
    out = []
    for ch in text:
        c = ord(ch)
        if c == 0x27:
            out.append("''")
        elif 1 <= c <= 26:
            out.append("^" + chr(c + 64))
        elif 27 <= c <= 31:
            out.append("^" + chr(c + 64))
        elif c == 127:
            out.append("^?")
        else:
            out.append(ch)
    return "'" + "".join(out) + "'"


def _case_char_literal(code):
    # CASE labels need char constants, not chr() (Error 49); PPAS
    #   has @n for non-printables (verified: @128..@255, @8 compile)
    if 0x20 <= code <= 0x7E:
        return "''''" if code == 0x27 else f"'{chr(code)}'"
    return f"@{code}"


def unpar(expr):
    """Drop redundant outer parentheses: '((a + b) - 1)' -> '(a + b) - 1'."""
    while expr.startswith("("):
        depth = 0
        for k, ch in enumerate(expr):
            if ch == "(":
                depth += 1
            elif ch == ")":
                depth -= 1
                if depth == 0:
                    if k != len(expr) - 1:
                        return expr  # paren covers only a subexpression
                    expr = expr[1:-1].strip()
                    break
        else:
            return expr
    return expr


class Proc:
    def __init__(self, entry, base, size, params, body_idx, body_addr=None):
        self.entry = entry
        self.base = base
        self.size = size
        self.params = params      # slot addresses in source order
        self.body_idx = body_idx
        # address of the first body instruction; body_idx goes stale
        # once a literal resync drops desynced instructions from Dec.ins
        self.body_addr = body_addr
        self.exit_addr = None
        self.body = []
        self.result_slot = None   # functions only: real result slot
        self.param_bytes = set()  # param slots stored as a byte (LD A,L)
        self.str_param_lens = {}  # string param slot -> max length
        self.param_sets = set()   # param slots passed as a SET (CALL 00651h)


def _is_function_exit(instrs, exit_addr):
    """Function exit loads the real result slot before the exit:
    LD HL,<slot>; CALL 0056Bh; EXX; LD BC,size; LD DE,base; JP 00561h.
    Return the result slot address, or None for a procedure."""
    for k, ins in enumerate(instrs):
        if ins.addr == exit_addr:
            if k >= 3 and instrs[k - 3].op == "ld" \
                    and instrs[k - 3].args.startswith("hl,") \
                    and is_imm16(instrs[k - 3].args[3:]) \
                    and instrs[k - 2].op == "call" and instrs[k - 2].args == "0056bh" \
                    and instrs[k - 1].op == "exx":
                return h16(instrs[k - 3].args[3:])
            return None
    return None


def collect_procs(instrs, raw=None, base=None):
    """Find {$A-} procedure entries: LD BC,size; LD HL,base;
    CALL 00547h; then either POP IY; (POP HL; LD (slot),HL)*;
    PUSH IY (params) or directly the body (nested, no params)."""
    if raw is not None and base is not None:
        # A proc entry swallowed by a data-table decode (e.g. the
        #   stdkey table ends in JR $-1 whose displacement byte is
        #   the FD of POP IY at 0x4368): CALL/JP targets that are
        #   not instruction boundaries get a resync decode from the
        #   target and the missing prologue instructions spliced in.
        by_addr = {ins.addr: k for k, ins in enumerate(instrs)}
        for ins in list(instrs):
            if ins.op not in ("call", "jp") or not is_imm16(ins.args):
                continue
            tgt = h16(ins.args)
            if tgt < 0x2000 or tgt in by_addr or tgt - base >= len(raw):
                continue
            if raw[tgt - base] not in (0xfd, 0xcd, 0x21):
                continue  # only POP IY / bare-nested starts recoverable
            if raw[tgt - base] == 0xfd and raw[tgt - base + 1] != 0xe1:
                continue
            nxt = next((x for x in instrs if x.addr > tgt), None)
            if nxt is None:
                continue
            fresh_all = disasm_bytes(raw[tgt - base:], tgt, "resync")
            existing = {x.addr: x for x in instrs}
            # first address where the resync decode and the original
            #   decode agree again (same addr, op, args)
            match = next((x for x in fresh_all if x.addr >= nxt.addr
                          and x.addr in existing
                          and existing[x.addr].op == x.op
                          and existing[x.addr].args == x.args), None)
            if match is None:
                continue
            fresh = [x for x in fresh_all if x.addr < match.addr]
            if not fresh:
                continue
            at = next(k for k, x in enumerate(instrs) if x.addr >= tgt)
            end = next(k for k, x in enumerate(instrs) if x.addr >= match.addr)
            instrs[at:end] = fresh
            by_addr = {x.addr: k for k, x in enumerate(instrs)}
    procs = []
    # A bare `ld bc; ld hl; call 00547h` frame save also opens
    #   statement-level work-area saves inside a proc (e.g. a
    #   writeln of a string variable, tailing `ld bc; ld de; JP
    #   00561h`). Only a CALL/JP target is a real entry: nested
    #   procs are always reached through a call (or a jp stub).
    targets = {h16(x.args) for x in instrs
               if x.op in ("call", "jp") and is_imm16(x.args)}
    k = 0
    while k < len(instrs) - 3:
        if (instrs[k].op == "ld" and instrs[k].args.startswith("bc,") and is_imm16(instrs[k].args[3:])
                and instrs[k + 1].op == "ld" and instrs[k + 1].args.startswith("hl,") and is_imm16(instrs[k + 1].args[3:])
                and instrs[k + 2].op == "call" and instrs[k + 2].args == "00547h"):
            size = h16(instrs[k].args[3:])
            base = h16(instrs[k + 1].args[3:])
            if instrs[k + 3].op == "pop" and instrs[k + 3].args == "iy":
                params_rev, byte_params_rev, j = [], [], k + 4
                str_param_lens = {}
                while j + 1 < len(instrs):
                    if (instrs[j].op == "pop" and instrs[j].args == "hl"
                            and instrs[j + 1].op == "ld" and instrs[j + 1].args.startswith("(")
                            and instrs[j + 1].args.endswith(",hl")):
                        a = instrs[j + 1].args
                        params_rev.append(h16(a[1:a.index(")")]))
                        j += 2
                    elif (j + 2 < len(instrs) and instrs[j].op == "pop" and instrs[j].args == "hl"
                            and instrs[j + 1].op == "ld" and instrs[j + 1].args == "a,l"
                            and instrs[j + 2].op == "ld" and instrs[j + 2].args.startswith("(")
                            and instrs[j + 2].args.endswith(",a")):
                        # byte/char/boolean parameter: POP HL; LD A,L;
                        #   LD (slot),A
                        params_rev.append(h16(instrs[j + 2].args[1:instrs[j + 2].args.index(")")]))
                        byte_params_rev.append(h16(instrs[j + 2].args[1:instrs[j + 2].args.index(")")]))
                        j += 3
                    elif (j + 5 < len(instrs) and instrs[j].op == "pop" and instrs[j].args == "hl"
                            and instrs[j + 1].op == "pop" and instrs[j + 1].args == "de"
                            and instrs[j + 2].op == "pop" and instrs[j + 2].args == "bc"
                            and instrs[j + 3].op == "exx"
                            and instrs[j + 4].op == "ld" and instrs[j + 4].args.startswith("hl,")
                            and is_imm16(instrs[j + 4].args[3:])
                            and instrs[j + 5].op == "call" and instrs[j + 5].args == "00610h"):
                        # real parameter: POP HL/DE/BC, EXX, store to slot
                        params_rev.append(h16(instrs[j + 4].args[3:]))
                        j += 6
                    elif (j + 2 < len(instrs) and instrs[j].op == "ld" \
                            and instrs[j].args.startswith("b,") \
                            and instrs[j + 1].op == "ld" \
                            and instrs[j + 1].args.startswith("hl,") \
                            and is_imm16(instrs[j + 1].args[3:]) \
                            and instrs[j + 2].op == "call" \
                            and instrs[j + 2].args == "00621h"):
                        # string param: not popped; the prologue
                        #   copies the current string into the slot.
                        #   Interleaved with pops in reverse
                        #   declaration order, like the pops.
                        a = h16(instrs[j + 1].args[3:])
                        params_rev.append(a)
                        str_param_lens[a] = h16(instrs[j].args[2:])
                        j += 3
                    else:
                        break
                if j < len(instrs) and instrs[j].op == "push" and instrs[j].args == "iy":
                    p = Proc(instrs[k].addr, base, size,
                             params_rev[::-1],
                             j + 1, instrs[j + 1].addr)
                    p.param_bytes = set(byte_params_rev)
                    p.str_param_lens = str_param_lens
                    procs.append(p)
                    k = j + 1
                    continue
            else:
                if instrs[k].addr not in targets:
                    k += 1  # statement-level frame save, not an entry
                    continue
                procs.append(Proc(instrs[k].addr, base, size, [], k + 3,
                                  instrs[k + 3].addr))
                k += 3
                continue
        k += 1
    # {$A+} static procedures: POP IY; param pops; PUSH IY (no
    #   CALL 00547h frame). Params: word POP HL; LD (slot),HL,
    #   byte POP HL; LD A,L; LD (slot),A, string LD B,maxlen;
    #   LD HL,slot; CALL 00621h. Exit is either POP IY; [LD HL,
    #   slot; CALL 00579h] PUSH IY; RET (string result, {$S+}
    #   builds) or a bare RET (DATMAN-style {$A+,I-,R-}).
    k = 0
    while k < len(instrs) - 1:
        if instrs[k].op == "pop" and instrs[k].args == "iy" \
                and not (k > 0 and instrs[k - 1].op == "call"
                         and instrs[k - 1].args == "00547h"):
            params_rev, byte_params_rev, j = [], [], k + 1
            str_param_lens = {}
            set_params_rev = []
            while True:
                if j + 1 < len(instrs) and instrs[j].op == "ld" \
                        and instrs[j].args.startswith("hl,") \
                        and is_imm16(instrs[j].args[3:]) \
                        and instrs[j + 1].op == "call" \
                        and instrs[j + 1].args == "00579h":
                    # function-result prelude (0x444E: POP IY; LD HL,
                    #   slot; CALL 00579h; PUSH IY; RET): not a param,
                    #   skip it and keep looking for PUSH IY
                    j += 2; continue
                if j + 1 < len(instrs) and instrs[j].op == "pop" \
                        and instrs[j].args == "hl" and instrs[j + 1].op == "ld" \
                        and instrs[j + 1].args.startswith("(") \
                        and instrs[j + 1].args.endswith(",hl"):
                    params_rev.append(h16(instrs[j + 1].args[1:instrs[j + 1].args.index(")")]))
                    j += 2
                elif j + 2 < len(instrs) and instrs[j].op == "pop" \
                        and instrs[j].args == "hl" \
                        and instrs[j + 1].op == "ld" and instrs[j + 1].args == "a,l" \
                        and instrs[j + 2].op == "ld" \
                        and instrs[j + 2].args.startswith("(") \
                        and instrs[j + 2].args.endswith(",a"):
                    a = h16(instrs[j + 2].args[1:instrs[j + 2].args.index(")")])
                    params_rev.append(a); byte_params_rev.append(a); j += 3
                elif j + 3 < len(instrs) and instrs[j].op == "ld" \
                        and instrs[j].args.startswith("bc,") \
                        and is_imm16(instrs[j].args[3:]) \
                        and instrs[j + 1].op == "ld" \
                        and instrs[j + 1].args.startswith("hl,") \
                        and is_imm16(instrs[j + 1].args[3:]) \
                        and instrs[j + 2].op == "call" \
                        and instrs[j + 2].args == "00651h":
                    # set parameter: LD BC,size; LD HL,slot;
                    #   CALL 00651h (select's okch: charset)
                    set_params_rev.append(h16(instrs[j + 1].args[3:]))
                    params_rev.append(h16(instrs[j + 1].args[3:])); j += 3
                elif j + 2 < len(instrs) and instrs[j].op == "ld" \
                        and instrs[j].args.startswith("b,") \
                        and instrs[j + 1].op == "ld" \
                        and instrs[j + 1].args.startswith("hl,") \
                        and is_imm16(instrs[j + 1].args[3:]) \
                        and instrs[j + 2].op == "call" \
                        and instrs[j + 2].args == "00621h":
                    a = h16(instrs[j + 1].args[3:])
                    # prologue order is reverse declaration order
                    #   (first pop = last param); string copies
                    #   interleave with pops, so keep them in
                    #   the same params_rev sequence
                    params_rev.append(a)
                    str_param_lens[a] = h16(instrs[j].args[2:]); j += 3
                else:
                    break
            if j < len(instrs) and instrs[j].op == "push" \
                    and instrs[j].args == "iy":
                end, result_slot = None, None
                for m in range(j + 1, len(instrs)):
                    if instrs[m].op == "ret" and instrs[m].args == "":
                        # first RET ends the body (conditional exits
                        # jump to it); result slot only in POP IY form
                        if m > 0 and instrs[m - 1].op == "push" \
                                and instrs[m - 1].args == "iy":
                            # pop iy may be the proc's own prologue
                            #   (0x444E: POP IY; ...; PUSH IY; RET)
                            e = next((q for q in range(m - 1, k - 1, -1)
                                      if instrs[q].op == "pop" and instrs[q].args == "iy"),
                                     None)
                            if e is not None:
                                if e + 2 < m and instrs[e + 1].op == "ld" \
                                        and instrs[e + 1].args.startswith("hl,") \
                                        and is_imm16(instrs[e + 1].args[3:]) \
                                        and instrs[e + 2].op == "call" \
                                        and instrs[e + 2].args == "00579h":
                                    result_slot = h16(instrs[e + 1].args[3:])
                                end = (e, m)
                                break
                        else:
                            # bare-RET function: LD HL,(result); RET
                            if m > 0 and instrs[m - 1].op == "ld" \
                                    and instrs[m - 1].args.startswith("hl,(") \
                                    and instrs[m - 1].args.endswith(")"):
                                result_slot = h16(instrs[m - 1].args[4:-1])
                            # char result: LD HL,(result); LD H,0; RET
                            elif m > 1 and instrs[m - 1].op == "ld" \
                                    and instrs[m - 1].args == "h,000h" \
                                    and instrs[m - 2].op == "ld" \
                                    and instrs[m - 2].args.startswith("hl,(") \
                                    and instrs[m - 2].args.endswith(")"):
                                result_slot = h16(instrs[m - 2].args[4:-1])
                            end = (m, m)
                            break
                if end is not None:
                    e, m = end
                    # locals live below the param block; globals sit at
                    #   higher addresses (DMHOST iosts at 0xFCF6 vs
                    #   locals at 0xF16F), so cap touched at max param
                    cap = max(params_rev) if params_rev else 0x10000
                    touched = set(params_rev)
                    for ins in instrs[j + 1:m + 1]:
                        if ins.op == "ld":
                            a = ins.args[4:-1] if ins.args.startswith("hl,(") \
                                and ins.args.endswith(")") else None
                            if a and re.fullmatch(r"[0-9a-f]+h", a) \
                                    and h16(a) < cap:
                                touched.add(h16(a))
                            if ins.args.startswith("(") and ins.args.endswith(",hl"):
                                inner = ins.args[1:ins.args.index(")")]
                                if re.fullmatch(r"[0-9a-f]+h", inner) \
                                        and h16(inner) < cap:
                                    touched.add(h16(inner))
                            elif ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                                    and 0xf000 <= h16(ins.args[3:]) < cap:
                                touched.add(h16(ins.args[3:]))
                    p = Proc(instrs[k].addr, min(touched) if touched else 0,
                             (max(touched) - min(touched) + 2) if touched else 0,
                             params_rev[::-1], j + 1, instrs[j + 1].addr)
                    p.param_bytes = set(byte_params_rev)
                    p.str_param_lens = str_param_lens
                    p.param_sets = set(set_params_rev)
                    p.exit_addr = instrs[e].addr
                    p.result_slot = result_slot
                    procs.append(p)
                    k = m + 1
                    continue
        k += 1
    # bare nested procedures: no frame prologue at all, the body
    #   starts directly (LD HL,...) and exits with a bare RET
    #   (ADDKEY's insert at 91F5, called as CALL 091F5h). Found via
    #   CALL targets that are neither known entries nor runtime
    #   routines and whose first instruction loads HL.
    entries = {p.entry for p in procs}
    by_addr = {ins.addr: k for k, ins in enumerate(instrs)}

    def try_bare(tgt):
        if tgt in entries or tgt < 0x2000 or tgt not in by_addr:
            return False
        k = by_addr[tgt]
        # first instruction: LD HL,... or a runtime call (writeln
        #   first: nested help procs start with CALL 014DCh)
        if not ((instrs[k].op == "ld" and instrs[k].args.startswith("hl,"))
                or (instrs[k].op == "call" and is_imm16(instrs[k].args)
                    and h16(instrs[k].args) < 0x2000)):
            return False
        # body must end at a RET before the next known entry
        nxt = min((p.entry for p in procs if p.entry > tgt), default=None)
        touched = set()
        exit_addr = None
        for j in range(k, len(instrs)):
            if nxt is not None and instrs[j].addr >= nxt:
                break
            if instrs[j].op == "ret" and instrs[j].args == "":
                exit_addr = instrs[j].addr
                break
            if instrs[j].op == "ld" and instrs[j].args.startswith("hl,(") \
                    and instrs[j].args.endswith(")"):
                a = instrs[j].args[4:-1]
                if re.fullmatch(r"[0-9a-f]+h", a):
                    touched.add(h16(a))
        if exit_addr is None or (not touched and instrs[k].op != "call"):
            return False
        procs.append(Proc(tgt, min(touched) if touched else 0,
                          (max(touched) - min(touched) + 2) if touched else 0,
                          [], k, instrs[k].addr))
        procs[-1].exit_addr = exit_addr
        # bare-RET function: LD HL,(result_slot); RET before the
        #   first RET (readyn: 255/0 into F8AE) -- without this the
        #   proc is emitted as a parameterless PROCEDURE and every
        #   call site mis-parses its binary-op operand as an arg
        _ek = by_addr[exit_addr]
        if _ek > 0 and instrs[_ek - 1].op == "ld" \
                and instrs[_ek - 1].args.startswith("hl,(") \
                and instrs[_ek - 1].args.endswith(")"):
            procs[-1].result_slot = h16(instrs[_ek - 1].args[4:-1])
        entries.add(tgt)
        return True

    for ins in instrs:
        if ins.op != "call" or not is_imm16(ins.args):
            continue
        if try_bare(h16(ins.args)):
            continue
        # trampoline stub: CALL <stub>; stub is a bare JP <entry>
        #   (keyboard subtree procs are called this way)
        sk = by_addr.get(h16(ins.args))
        if sk is not None and instrs[sk].op == "jp" \
                and is_imm16(instrs[sk].args) \
                and not instrs[sk].args.startswith(("z,", "nz,", "c,", "nc,")):
            try_bare(h16(instrs[sk].args))
    # Remaining bare procs are reached only through JP stubs whose
    #   call sites sit in desynced decode (keyboard subtree). An
    #   unconditional JP target outside every known proc body is a
    #   stub target; internal JP exits land inside a body.
    def in_body(tgt):
        return any(p.body_addr is not None and p.exit_addr is not None
                   and p.body_addr <= tgt <= p.exit_addr for p in procs)
    for ins in instrs:
        if ins.op == "jp" and is_imm16(ins.args) \
                and not ins.args.startswith(("z,", "nz,", "c,", "nc,")):
            tgt = h16(ins.args)
            if tgt >= 0x2000 and not in_body(tgt):
                try_bare(tgt)
    # call sites use CALL <trampoline> where the trampoline is a bare
    # JP <entry> just past the stub (e.g. CALL 081BFh -> JP 0831Ch)
    entries = {p.entry for p in procs}
    for ins in instrs:
        if ins.op == "jp" and is_imm16(ins.args) and h16(ins.args) in entries:
            procs.append(Proc(ins.addr, None, None, None, None))
    for p in procs:
        if p.exit_addr is not None:
            continue  # {$A+} proc already resolved above
        if p.size is None:
            continue  # trampoline marker, resolved at call sites
        # exit: LD BC,size; LD DE,base; JP 00561h
        for j in range(p.body_idx, len(instrs) - 2):
            if (instrs[j].op == "ld" and instrs[j].args == f"bc,{p.size:05x}h"
                    and instrs[j + 1].op == "ld" and instrs[j + 1].args == f"de,{p.base:05x}h"
                    and instrs[j + 2].op == "jp" and instrs[j + 2].args == "00561h"):
                p.exit_addr = instrs[j].addr
                p.result_slot = _is_function_exit(instrs, p.exit_addr)
                break
    return procs


class Dec:
    def __init__(self, instrs, raw, base, sym=None):
        self.ins = instrs
        self.raw = raw
        self.base = base
        self.i = 0
        self.slots = {}
        self.arrays = {}       # base_key -> (lower, elem_type)
        self.array_field_evidence = {}  # (base, foff) -> ("word",)|("byte",)|("ptr",)
        self.elem_field_evidence = {}  # (stride, foff) -> element record field evidence
        self.array_stride = {}  # base addr -> element size (CALL 00734h)
        self.ptr_bases = set()  # param slots used as array pointer base
        self.call_arg_bases = set()  # global array bases passed as VAR args
        self.type_for = {}     # (lower, upper, typ) -> named TYPE name
        self.procs = {}        # entry addr -> Proc
        self.max_bound = None  # largest TO / <= literal seen (array upper)
        self.for_bounds = {}  # loop-var slot -> (lo, hi) ints (2D dim bounds)
        self.arrays2d = {}    # base addr -> (lower1, lower2, stride1)
        self.dim_slots = {}   # base addr -> (idx1 slot, idx2 slot)
        self.sym = sym or {}
        self.reals = set()     # slot addresses used as real variables
        self.rec_vars = {}     # slot addr -> record size (LDIR-copied
                               #   record variables, e.g. pe/te)
        self.alias_slots = {}  # pointer slot -> record-var addr while
                               #   the compiler aliases a WITH target
                               #   through the pointer slot
        self.addr_alias_map = {}  # pointer slot -> target addr bound by
                               #   ptr(addr(target)): the target is a
                               #   record variable, not a pointer
        self.addr_alias_targets = set()  # targets of addr_alias_map
        self.rec_var_fields = {}  # (record-var addr, off) -> evidence
                               #   for fields accessed via an alias
        self.str_ptrs = set()  # slots used as string pointers (00579h)
        self.str_value_fields = set()  # (slot, off) value STRING fields
        self.var_slots = set()  # slots dereferenced as VAR pointers
        self.char_slots = set()  # slots stored via LD A,L (char/byte)
        self.bool_slots = set()  # slots stored via LD A,L with 0/1
        self.const_str_arrays = {}  # base addr -> stride (string CONST arrays)
        self.const_char_arrays = {}  # code-stream char CONST array: base -> lower
        self.const_char_owner = {}  # base -> discovering proc entry
        self.const_char_max = {}    # base -> max index seen (incl.)
        self.const_sets = {}  # set addr -> (min, max, elems text)
        self.const_set_owner = {}  # set addr -> owning proc entry
        self.const_owner = {}       # base addr -> entry of discovering proc
        self.enum_vars = set()      # slots used as CASE/FOR enum variables
        self.enum_var_names = set() # names of those slots (index match)
        self.byte_index_bases = set()   # const arrays indexed byte-wide
        self.const_index_expr = {}      # base -> {index expr strings}
        self.enum_ok_cache = {}         # base -> bool (enum evidence)
        self.str_lens = {}          # string slot -> max length (from read B)
        self.file_slots = set()     # slots used as text file variables
        self.file_io_byte_slots = set()  # read/write dests of FILE OF byte
        self.byte_arith_fields = set()  # (slot, off) byte fields used in arithmetic
        self.byte_int_fields = set()  # (slot, off) byte fields used as integers:
                                      #   compared against a non-0/1 value, used
                                      #   as array index or FOR bound
        self.at_aliases = {}  # proc entry -> {base name} for AT byte aliases
        self.pp_needed = set()  # base names needing an ^r_Nptr type
        self.f0_push_slots = set()  # offset-0 byte access via pushed base
        self.arr_ptr_slots = {}  # slot -> array base addr for ptr(addr(arr[idx]))
        self.file_types = {}        # slot -> "text" | "FILE" (untyped)
        self.rec_ptrs = set()       # slots holding record pointers
        self.field_evidence = {}    # (slot, offset) -> ('byte'|'word'|'str', ...)
        self.new_sizes = {}         # ('slot', addr) / ('field', slot, off) -> size
        self.field_assign = {}      # (slot, offset) -> 'ptr'|'int'|'byte'
        self.field_assign_val = {}  # (slot, offset) -> assigned expr
        self.field_ptr_cmp = {}  # (slot, off) -> other slot in pointer comparisons
        self.deref_fields = set()  # (slot, off) dereferenced via a chain
        self.field_int_cmp = set()  # (slot, off) byte field vs integer operand
        self.store_vals = {}        # target slot -> assigned expr (HL stores)
        self.call_arg_vals = {}     # (entry, param slot) -> [arg exprs]
        self.slot_types = {}        # slot -> '^r_<size>' (record pointers)
        self.rec_fields = {}        # size -> [(offset, type), ...]
        self._deref_slot = None     # slot dereferenced by last parse_primary
        self.cur_proc = None   # proc whose body is being parsed
        self._real_lit = False  # last real primary was a literal (EXX done)

    def cur(self, k=0):
        j = self.i + k
        return self.ins[j] if j < len(self.ins) else None

    def name(self, addr):
        return self.slots.setdefault(addr, self.sym.get(addr, f"v_{addr:04X}"))

    def chr_of(self, addr):
        # a char variable concatenates directly; only byte/integer
        #   slots need chr() (chr(char) is Error 37)
        return self.name(addr) if addr in self.char_slots \
            else f"chr({self.name(addr)})"

    def arr_name(self, base_key):
        if isinstance(base_key, tuple):
            return self.name(base_key[1])
        if base_key in self.const_str_arrays:
            return f"c_{base_key:04X}"
        return self.sym.get(base_key, f"a_{base_key:04X}")

    def expect(self, op, args=None):
        ins = self.cur()
        if ins is None or ins.op != op or (args is not None and ins.args != args):
            raise ValueError(f"at {ins.addr if ins else 'EOF'}: expected {op} {args or ''}, "
                             f"got {ins.op} {ins.args}" if ins else "EOF")
        self.i += 1
        return ins

    # ---- expressions -------------------------------------------------
    def _is_array_address(self):
        """After 'LD HL,imm; PUSH HL' or 'LD HL,(slot); PUSH HL':
        array address iff the base push is balanced by a POP DE after a
        DEC HL (write-args push then LD HL,width instead). Inner binary
        ops in the index push/pop symmetrically, so track the depth of
        the initial base push; the address completes when it balances."""
        depth = 0
        seen_dec = seen_scale = False
        seq = self.ins[self.i:self.i + 40]  # self.i is at the base PUSH HL
        for k, ins in enumerate(seq):
            if ins.op == "push" and ins.args == "hl":
                depth += 1
            elif ins.op == "pop" and ins.args == "de":
                if depth == 0:
                    return False  # unbalanced POP: not our address
                depth -= 1
                if depth == 0:
                    nxt = seq[k + 1] if k + 1 < len(seq) else None
                    if nxt is None or nxt.op != "add" or nxt.args != "hl,de":
                        return False
                    after = seq[k + 2] if k + 2 < len(seq) else None
                    prev = seq[k - 1] if k > 0 else None
                    # the balancing POP must follow the scaling tail
                    #   (CALL 00734h / ADD HL,HL / DEC|INC HL): a binary
                    #   expression's final POP follows its own ADD HL,DE
                    scaled = prev is not None and (
                        (prev.op == "call" and prev.args == "00734h")
                        or (prev.op == "add" and prev.args == "hl,hl")
                        or (prev.op in ("dec", "inc") and prev.args == "hl"))
                    if scaled and (seen_dec or seen_scale):
                        return True
                    if not scaled:
                        # unscaled: only the string-element fallbacks below
                        pass
                    elif seen_dec or seen_scale:
                        return True
                    if after is not None and after.op == "ld" \
                            and after.args == "l,(hl)":
                        return True
                    # string element store: address saved with PUSH HL,
                    # value expression follows, then POP HL; LD (HL),E.
                    #   The value may span many instructions (HEXDUMP's
                    #   c_82BC[idx AND 15] load, 21 insns away) but not
                    #   cross a runtime CALL / jump: that ends the
                    #   expression, so a later unrelated store must not
                    #   match (the DMHOST false positive).
                    if after is not None and after.op == "push" \
                            and after.args == "hl":
                        for m in range(k + 3, len(seq) - 1):
                            s = seq[m]
                            if s.op in ("jp", "jr", "ret", "rst") \
                                    or (s.op == "call"
                                        and s.args != "00734h"):
                                break
                            if s.op == "pop" and s.args == "hl" \
                                    and seq[m + 1].op == "ld" \
                                    and seq[m + 1].args in ("(hl),e", "(hl),d"):
                                return True
                    return False
            elif ins.op == "dec" and ins.args == "hl":
                seen_dec = True
            elif ins.op == "add" and ins.args == "hl,hl":
                seen_scale = True
            elif ins.op == "call" and ins.args == "00734h":
                seen_scale = True
        return False

    def _is_array_write_preloaded(self):
        """After an array address (ending in ADD HL,DE), a preloaded write
        loads the element then CALL 014DCh; a store pushes HL instead."""
        j = self.i + 1
        while j < len(self.ins) and not (self.ins[j].op == "add"
                                         and self.ins[j].args == "hl,de"):
            j += 1
        nxt = self.ins[j + 1] if j + 1 < len(self.ins) else None
        if nxt is None or nxt.op != "ld" or nxt.args not in ("l,(hl)", "e,(hl)"):
            return False
        step = 2 if nxt.args == "l,(hl)" else 4  # load seq then CALL 014DCh
        call = self.ins[j + 1 + step] if j + 1 + step < len(self.ins) else None
        return call is not None and call.op == "call" and call.args == "014dch"

    def _scan_str_array_arg(self, j):
        """From a `LD HL,base; PUSH HL` at index j, scan up to 14
        instructions for `POP DE; ADD HL,DE; CALL 00579h` (string
        array element passed via the current string). Return the
        index of the CALL 00579h, or 0 if not found."""
        for k in range(j + 2, min(j + 14, len(self.ins) - 2)):
            if self.ins[k].op == "pop" and self.ins[k].args == "de" \
                    and self.ins[k + 1].op == "add" \
                    and self.ins[k + 1].args == "hl,de" \
                    and self.ins[k + 2].op == "call" \
                    and self.ins[k + 2].args == "00579h":
                return k + 2
        return 0

    def _is_proc_call(self):
        """Lookahead: (LD HL,x; PUSH HL)+ plus real args
        (LD HL,x; CALL 01044h/0056Bh; PUSH BC; PUSH DE; PUSH HL)
        followed by CALL <known entry>."""
        j = self.i
        while j < len(self.ins) and self.ins[j].op == "ld" \
                and self.ins[j].args.startswith("hl,"):
            if j + 1 < len(self.ins) and self.ins[j + 1].op == "push" \
                    and self.ins[j + 1].args == "hl" \
                    and self._scan_str_array_arg(j):
                # string array element as current string: base push,
                #   index, POP DE; ADD HL,DE; CALL 00579h
                j = self._scan_str_array_arg(j) + 1
            elif j + 1 < len(self.ins) and self.ins[j + 1].op == "call" \
                    and self.ins[j + 1].args == "00579h":
                # string variable as current string: LD HL,addr;
                #   CALL 00579h
                j += 2
            elif j + 1 < len(self.ins) and self.ins[j + 1].op == "push" \
                    and self.ins[j + 1].args == "hl":
                j += 2
            elif j + 5 < len(self.ins) and self.ins[j].args.startswith("hl,(") \
                    and self.ins[j + 1].op == "ld" \
                    and self.ins[j + 1].args == "e,(hl)" \
                    and self.ins[j + 2].op == "inc" \
                    and self.ins[j + 2].args == "hl" \
                    and self.ins[j + 3].op == "ld" \
                    and self.ins[j + 3].args == "d,(hl)" \
                    and self.ins[j + 4].op == "ex" \
                    and self.ins[j + 4].args == "de,hl" \
                    and self.ins[j + 5].op == "push" \
                    and self.ins[j + 5].args == "hl":
                # VAR-parameter argument: deref word load, PUSH HL
                j += 6
            elif j + 8 < len(self.ins) and self.ins[j].args.startswith("hl,(") \
                    and self.ins[j + 1].op == "ld" \
                    and self.ins[j + 1].args.startswith("de,") \
                    and is_imm16(self.ins[j + 1].args[3:]) \
                    and self.ins[j + 2].op == "add" \
                    and self.ins[j + 2].args == "hl,de" \
                    and self.ins[j + 3].op == "ld" \
                    and self.ins[j + 3].args == "e,(hl)" \
                    and self.ins[j + 4].op == "inc" \
                    and self.ins[j + 4].args == "hl" \
                    and self.ins[j + 5].op == "ld" \
                    and self.ins[j + 5].args == "d,(hl)" \
                    and self.ins[j + 6].op == "ex" \
                    and self.ins[j + 6].args == "de,hl" \
                    and self.ins[j + 7].op == "push" \
                    and self.ins[j + 7].args == "hl":
                # value-parameter record-field argument: pointer + offset,
                #   word load, PUSH HL (e.g. traverse(root^.left))
                j += 8
            elif j + 9 < len(self.ins) and self.ins[j].args.startswith("hl,(") \
                    and self.ins[j + 1].op == "ld" \
                    and self.ins[j + 1].args == "e,(hl)" \
                    and self.ins[j + 2].op == "inc" \
                    and self.ins[j + 2].args == "hl" \
                    and self.ins[j + 3].op == "ld" \
                    and self.ins[j + 3].args == "d,(hl)" \
                    and self.ins[j + 4].op == "ex" \
                    and self.ins[j + 4].args == "de,hl" \
                    and self.ins[j + 5].op == "ld" \
                    and self.ins[j + 5].args.startswith("de,") \
                    and self.ins[j + 6].op == "add" \
                    and self.ins[j + 6].args == "hl,de" \
                    and self.ins[j + 7].op == "push" \
                    and self.ins[j + 7].args == "hl":
                # record-field argument: deref + offset, PUSH HL
                j += 8
            elif j + 15 < len(self.ins) and self.ins[j].args.startswith("hl,(") \
                    and self.ins[j + 1].op == "ld" \
                    and self.ins[j + 1].args.startswith("de,") \
                    and is_imm16(self.ins[j + 1].args[3:]) \
                    and self.ins[j + 2].op == "add" \
                    and self.ins[j + 2].args == "hl,de" \
                    and self.ins[j + 3].op == "ld" \
                    and self.ins[j + 3].args == "e,(hl)" \
                    and self.ins[j + 4].op == "inc" \
                    and self.ins[j + 4].args == "hl" \
                    and self.ins[j + 5].op == "ld" \
                    and self.ins[j + 5].args == "d,(hl)" \
                    and self.ins[j + 6].op == "ex" \
                    and self.ins[j + 6].args == "de,hl" \
                    and self.ins[j + 7].op == "ld" \
                    and self.ins[j + 7].args.startswith("de,") \
                    and self.ins[j + 8].op == "add" \
                    and self.ins[j + 8].args == "hl,de" \
                    and self.ins[j + 9].op == "ld" \
                    and self.ins[j + 9].args == "e,(hl)" \
                    and self.ins[j + 10].op == "inc" \
                    and self.ins[j + 10].args == "hl" \
                    and self.ins[j + 11].op == "ld" \
                    and self.ins[j + 11].args == "d,(hl)" \
                    and self.ins[j + 12].op == "ex" \
                    and self.ins[j + 12].args == "de,hl" \
                    and self.ins[j + 13].op == "push" \
                    and self.ins[j + 13].args == "hl":
                # field-chain argument: pointer + off, word load, +extra,
                #   word load, PUSH HL (e.g. p_ckey(v, v^.f483^.f185))
                j += 14
            elif j + 4 < len(self.ins) and self.ins[j + 1].op == "call" \
                    and self.ins[j + 1].args in ("01044h", "0056bh") \
                    and self.ins[j + 2].op == "push" \
                    and self.ins[j + 2].args == "bc" \
                    and self.ins[j + 3].op == "push" \
                    and self.ins[j + 3].args == "de" \
                    and self.ins[j + 4].op == "push" \
                    and self.ins[j + 4].args == "hl":
                j += 5
            else:
                break
        return (j > self.i and j < len(self.ins) and self.ins[j].op == "call"
                and h16(self.ins[j].args) in self.procs)

    def parse_primary(self):
        """Return ('val', expr) or ('addr', base_key, index, lower, elem_size).
        base_key is an int (global array base) or ('ptr', slot)."""
        ins = self.cur()
        if ins.op == "call" and ins.args == "01dfah":
            self.i += 1
            return ("val", "iores")
        if ins.op == "call" and ins.args == "01d0ah":
            self.i += 1
            return ("val", "memavail")
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args == "h,l" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args == "l,001h" \
                and self.cur(3) and self.cur(3).op == "push" \
                and self.cur(3).args == "hl" \
                and self.cur(4) and self.cur(4).op == "ld" \
                and self.cur(4).args.startswith("hl,") \
                and is_imm16(self.cur(4).args[3:]) \
                and self.cur(5) and self.cur(5).op == "call" \
                and self.cur(5).args == "00579h" \
                and self.cur(6) and self.cur(6).op == "call" \
                and self.cur(6).args == "008eeh":
            # pos(char, str): char packed as (code<<8)|1, pushed; then
            #   LD HL,addr; CALL 00579h; CALL 008EEh
            code = h16(ins.args[3:]); sslot = h16(self.cur(4).args[3:])
            self.i += 7
            self.str_ptrs.add(sslot)
            return ("val", f"pos({_char_literal(code)}, {self.name(sslot)})")
        if ins.op == "ld" and ins.args.startswith("hl,(") and ins.args.endswith(")") \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args == "h,000h" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args == "h,l" \
                and self.cur(3) and self.cur(3).op == "ld" \
                and self.cur(3).args == "l,001h" \
                and self.cur(4) and self.cur(4).op == "push" \
                and self.cur(4).args == "hl":
            # char packed as (code<<8)|1 for a string function
            #   argument: LD HL,(slot); LD H,0; LD H,L; LD L,1; PUSH
            slot = h16(ins.args[4:-1]); self.i += 5
            return ("val", self.chr_of(slot))
        if ins.op == "ld" and ins.args.startswith("hl,(") and ins.args.endswith(")"):
            slot = h16(ins.args[4:-1])
            if self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args.startswith("de,") \
                    and is_imm16(self.cur(1).args[3:]) \
                    and self.cur(2) and self.cur(2).op == "add" \
                    and self.cur(2).args == "hl,de":
                # record field access: LD HL,(ptr); LD DE,off; ADD HL,DE
                off = h16(self.cur(1).args[3:])
                self.i += 3
                self.rec_ptrs.add(slot)
                return self._finish_field_access(slot, off)
            if self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args == "e,(hl)" \
                    and self.cur(2) and self.cur(2).op == "inc" \
                    and self.cur(2).args == "hl" \
                    and self.cur(3) and self.cur(3).op == "ld" \
                    and self.cur(3).args == "d,(hl)" \
                    and self.cur(4) and self.cur(4).op == "ex" \
                    and self.cur(4).args == "de,hl":
                # deref: LD HL,(ptr); LD E,(HL); INC HL; LD D,(HL); EX DE,HL
                self.i += 5
                self.rec_ptrs.add(slot)
                self._deref_slot = slot
                if self.cur() and self.cur().op == "ld" \
                        and self.cur().args.startswith("de,") \
                        and is_imm16(self.cur().args[3:]) \
                        and self.cur(1) and self.cur(1).op == "add" \
                        and self.cur(1).args == "hl,de":
                    # field of the dereferenced record: off from LD DE
                    off = h16(self.cur().args[3:]); self.i += 2
                    return self._finish_field_access(slot, off)
                if self.cur() and self.cur().op == "push" \
                        and self.cur().args == "hl" \
                        and self.cur(1) and self.cur(1).op == "ld" \
                        and self.cur(1).args.startswith("hl,") \
                        and is_imm16(self.cur(1).args[3:]) \
                        and self.cur(2) and self.cur(2).op == "call" \
                        and self.cur(2).args == "00579h" \
                        and self.cur(3) and self.cur(3).op == "ld" \
                        and self.cur(3).args.startswith("b,") \
                        and self.cur(4) and self.cur(4).op == "call" \
                        and self.cur(4).args == "00640h":
                    # string copy through field 0: id^ := newid
                    src = h16(self.cur(1).args[3:])
                    strlen = h16(self.cur(3).args[2:])
                    self.i += 5
                    self.field_evidence[(slot, 0)] = ("str", strlen)
                    return ("fieldstr", slot, 0, src)
                # a pointer-valued WITH-alias derefs through the
                #   alias target (v_EFE1 := v_EFDB), not the slot
                _al = self.alias_slots.get(slot)
                return ("val", f"{self.name(_al if _al is not None and _al not in self.rec_vars else slot)}^")
            if self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args == "l,(hl)" \
                    and self.cur(2) and self.cur(2).op == "ld" \
                    and self.cur(2).args == "h,000h":
                # byte field 0 of the dereferenced record:
                #   LD HL,(ptr); LD L,(HL); LD H,0  (n^.ne)
                self.i += 3
                self.rec_ptrs.add(slot)
                self.field_evidence.setdefault((slot, 0), ("byte",))
                return ("val", f"{self.name(slot)}^.f0")
            if self.cur(1) and self.cur(1).op == "push" \
                    and self.cur(1).args == "hl" \
                    and self.cur(2) and self.cur(2).op == "ld" \
                    and self.cur(2).args == "hl,00000h" \
                    and self.cur(3) and self.cur(3).op == "pop" \
                    and self.cur(3).args == "de" \
                    and self.cur(4) and self.cur(4).op == "add" \
                    and self.cur(4).args == "hl,de":
                # field 0 access with pointer pushed first, offset 0 in
                #   HL: LD HL,(ptr); PUSH HL; LD HL,0; POP DE; ADD HL,DE
                #   (byte load / store address; nonzero offsets use the
                #   LD DE,off form, and ptr+imm binary ops keep the
                #   generic push path)
                self.i += 5
                self.rec_ptrs.add(slot)
                self.f0_push_slots.add(slot)  # offset-0 via pushed base
                return self._finish_field_access(slot, 0)
            if self.cur(1) and self.cur(1).op == "push" and self.cur(1).args == "hl" \
                    and self._is_array_address():
                self.i += 2
                self.ptr_bases.add(slot)
                return self._finish_array_address(("ptr", slot))
            self.i += 1
            return ("val", self.name(slot))
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]):
            base = h16(ins.args[3:])
            self.i += 1
            if self.cur() and self.cur().op == "push" and self.cur().args == "hl" \
                    and self._is_array_address():
                self.i += 1
                return self._finish_array_address(base)
            if self.cur() and self.cur().op == "call" and self.cur().args == "00579h" \
                    and self.cur(1) and self.cur(1).op == "call" \
                    and self.cur(1).args == "008dfh":
                # len(s): LD HL,addr; CALL 00579h; CALL 008DFh
                self.i += 2
                self.str_ptrs.add(base)
                return ("val", f"len({self.name(base)})")
            if self.cur() and self.cur().op == "call" and self.cur().args == "00579h":
                # string variable as current string (comparison left
                #   operand): leave the CALL for the caller's 00579h
                #   handler; rendering s16(addr) here was the -2928 bug
                self.str_ptrs.add(base)
                return ("val", self.name(base))
            if self.cur() and self.cur().op == "call" and self.cur().args == "00775h":
                self.i += 1  # CALL 00775h; EX DE,HL follows (result in DE)
                self._pending_ex = True
                return ("val", f"random({unpar(str(s16(base)))})")
            if base in self.arrays:  # bare array base: a VAR-array argument
                self.call_arg_bases.add(base)
                return ("val", self.arr_name(base))
            if self.cur() and self.cur().op == "pop" \
                    and self.cur().args == "de" \
                    and self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args.startswith("bc,") \
                    and self.cur(2) and self.cur(2).op == "ldir":
                return ("addr", ("imm", base))  # LDIR copy source
            if base >= 0x8000 and self.cur() \
                    and ((self.cur().op == "call"
                          and h16(self.cur().args) in self.procs)
                         or (self.cur().op == "push"
                             and self.cur().args == "hl"
                             and self.cur(1) and self.cur(1).op == "call"
                             and h16(self.cur(1).args) in self.procs)):
                # call argument pushed as an address: LD HL,addr
                #   (VAR np: p_newn(idxf, rr, n) passes &n)
                return ("val", self.name(base))
            return ("val", str(s16(base)))
        if ins.op == "call" and is_imm16(ins.args) \
                and h16(ins.args) >= 0x1F01 \
                and h16(ins.args) in self.procs \
                and self.procs[h16(ins.args)].result_slot is not None \
                and not self.procs[h16(ins.args)].params:
            # parameterless value call: the result is already in HL
            #   after the CALL (IF readyn <> 0, field := readyn)
            self.i += 1
            return ("val", self.sym.get(h16(ins.args),
                                        f"proc_{h16(ins.args):04X}"))
        raise ValueError(f"at {ins.addr}: bad primary {ins.op} {ins.args}")

    def _fsel(self, slot):
        # field separator for a record-variable slot (LDIR-copied
        #   or bound by ptr(addr(v))): no deref ^
        return ".f" if slot in self.rec_vars \
            or slot in self.addr_alias_targets else "^.f"

    def _arr_base(self, slot):
        # an alias slot holding the owning record (WITH-alias:
        #   v_EFE1 := v_EFDB) renders array accesses through the
        #   owner slot; element accesses keep the element slot
        return self.alias_slots.get(slot, slot)

    def _finish_field_access(self, slot, off):
        """After `LD HL,(ptr); LD DE,off; ADD HL,DE`: field load or
        store address. Returns ('val', expr) for loads, or
        ('fieldaddr', slot, off) when a PUSH HL store follows."""
        if self.cur() and self.cur().op == "push" and self.cur().args == "hl" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("hl,(") \
                and self.cur(2) and self.cur(2).op == "push" \
                and self.cur(2).args == "hl" \
                and self.cur(3) and self.cur(3).op == "ld" \
                and self.cur(3).args.startswith("hl,") \
                and is_imm16(self.cur(3).args[3:]) \
                and self.cur(4) and self.cur(4).op == "pop" \
                and self.cur(4).args == "de" \
                and self.cur(5) and self.cur(5).op == "ex" \
                and self.cur(5).args == "de,hl" \
                and self.cur(6) and self.cur(6).op == "or" \
                and self.cur(6).args == "a" \
                and self.cur(7) and self.cur(7).op == "sbc" \
                and self.cur(7).args == "hl,de" \
                and self.cur(8) and self.cur(8).op in ("dec", "inc") \
                and self.cur(8).args == "hl" \
                and self.cur(9) and self.cur(9).op == "ld" \
                and self.cur(9).args.startswith("de,") \
                and is_imm16(self.cur(9).args[3:]) \
                and self.cur(10) and self.cur(10).op == "call" \
                and self.cur(10).args == "00734h" \
                and self.cur(11) and self.cur(11).op == "pop" \
                and self.cur(11).args == "de" \
                and self.cur(12) and self.cur(12).op == "add" \
                and self.cur(12).args == "hl,de":
            # array element with computed index idx - imm (e[i-1]):
            #   base PUSH; LD HL,(idx); PUSH; LD HL,imm; POP DE;
            #   EX; OR A; SBC (idx - imm); DEC (lower 1); LD DE,stride;
            #   CALL 00734h; POP DE; ADD
            self.i += 1  # push base
            idx = self.name(h16(self.cur().args[4:-1])); self.i += 2
            imm = s16(h16(self.cur().args[3:])); self.i += 5
            lower = 1 if self.cur().op == "dec" else 0
            self.i += 1
            stride = h16(self.cur().args[3:]); self.i += 2
            self.expect("pop", "de"); self.expect("add", "hl,de")
            self.field_evidence.setdefault((slot, off), ("arr", stride))
            foff = None
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("de,") \
                    and is_imm16(self.cur().args[3:]) \
                    and self.cur(1) and self.cur(1).op == "add" \
                    and self.cur(1).args == "hl,de":
                foff = h16(self.cur().args[3:]); self.i += 2
            return ("addr", (("field", self._arr_base(slot), off),
                             f"({idx} - {imm})", lower, stride, False, foff))
        if self.cur() and self.cur().op == "push" and self.cur().args == "hl" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("hl,") \
                and is_imm16(self.cur(1).args[3:]) \
                and self.cur(2) and self.cur(2).op == "push" \
                and self.cur(2).args == "hl" \
                and self.cur(3) and self.cur(3).op == "ld" \
                and self.cur(3).args.startswith("hl,") \
                and is_imm16(self.cur(3).args[3:]) \
                and self.cur(4) and self.cur(4).op == "pop" \
                and self.cur(4).args == "de" \
                and self.cur(5) and self.cur(5).op in ("add", "sub", "adc", "sbc") \
                and self.cur(6) and self.cur(6).op in ("dec", "inc") \
                and self.cur(6).args == "hl" \
                and self.cur(7) and self.cur(7).op == "ld" \
                and self.cur(7).args.startswith("de,") \
                and is_imm16(self.cur(7).args[3:]) \
                and self.cur(8) and self.cur(8).op == "call" \
                and self.cur(8).args == "00734h" \
                and self.cur(9) and self.cur(9).op == "pop" \
                and self.cur(9).args == "de" \
                and self.cur(10) and self.cur(10).op == "add" \
                and self.cur(10).args == "hl,de":
            # array element with immediate index plus constant tail
            #   (e[8]): base PUSH; LD HL,8; PUSH; LD HL,1; POP DE;
            #   ADD (8 + 1); DEC (lower 1); LD DE,stride; CALL 00734h;
            #   POP DE; ADD
            self.i += 1
            idx = str(s16(h16(self.cur().args[3:]))); self.i += 2
            res = self._binary_tail(idx)
            if res[0] != "val":
                raise ValueError(f"at {self.cur().addr}: bad array index")
            lower = 1 if self.cur().op == "dec" else 0
            self.i += 1
            stride = h16(self.cur().args[3:]); self.i += 2
            self.expect("pop", "de"); self.expect("add", "hl,de")
            self.field_evidence.setdefault((slot, off), ("arr", stride))
            return ("addr", (("field", self._arr_base(slot), off), res[1], lower, stride,
                             False, None))
        if self.cur() and self.cur().op == "push" and self.cur().args == "hl" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("hl,") \
                and is_imm16(self.cur(1).args[3:]) \
                and self.cur(2) and self.cur(2).op in ("dec", "inc") \
                and self.cur(2).args == "hl" \
                and self.cur(3) and self.cur(3).op == "ld" \
                and self.cur(3).args.startswith("de,") \
                and is_imm16(self.cur(3).args[3:]) \
                and self.cur(4) and self.cur(4).op == "call" \
                and self.cur(4).args == "00734h" \
                and self.cur(5) and self.cur(5).op == "pop" \
                and self.cur(5).args == "de" \
                and self.cur(6) and self.cur(6).op == "add" \
                and self.cur(6).args == "hl,de":
            # array element with immediate index (e[8]): base PUSH;
            #   LD HL,8; DEC (lower 1); LD DE,stride; CALL 00734h;
            #   POP DE; ADD
            self.i += 1
            idx = s16(h16(self.cur().args[3:])); self.i += 1
            lower = 1 if self.cur().op == "dec" else 0
            self.i += 1
            stride = h16(self.cur().args[3:]); self.i += 2
            self.expect("pop", "de"); self.expect("add", "hl,de")
            self.field_evidence.setdefault((slot, off), ("arr", stride))
            # trailing field offset inside the element: e[8].nr
            #   (LD DE,off; ADD HL,DE before the PUSH HL)
            foff = None
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("de,") \
                    and is_imm16(self.cur().args[3:]) \
                    and self.cur(1) and self.cur(1).op == "add" \
                    and self.cur(1).args == "hl,de":
                foff = h16(self.cur().args[3:]); self.i += 2
            return ("addr", (("field", self._arr_base(slot), off), str(idx), lower, stride,
                             False, foff))
        if self.cur() and self.cur().op == "push" and self.cur().args == "hl" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("hl,(") \
                and ((self.cur(2) and self.cur(2).op in ("dec", "inc") \
                      and self.cur(2).args == "hl" \
                      and self.cur(3) and self.cur(3).op == "ld" \
                      and self.cur(3).args.startswith("de,") \
                      and is_imm16(self.cur(3).args[3:]) \
                      and self.cur(4) and self.cur(4).op == "call" \
                      and self.cur(4).args == "00734h" \
                      and self.cur(5) and self.cur(5).op == "pop" \
                      and self.cur(5).args == "de" \
                      and self.cur(6) and self.cur(6).op == "add" \
                      and self.cur(6).args == "hl,de")
                     or (self.cur(2) and self.cur(2).op == "ld" \
                         and self.cur(2).args == "l,(hl)" \
                         and self.cur(3) and self.cur(3).op == "ld" \
                         and self.cur(3).args == "h,000h" \
                         and self.cur(4) and self.cur(4).op in ("dec", "inc") \
                         and self.cur(4).args == "hl" \
                         and self.cur(5) and self.cur(5).op == "ld" \
                         and self.cur(5).args.startswith("de,") \
                         and is_imm16(self.cur(5).args[3:]) \
                         and self.cur(6) and self.cur(6).op == "call" \
                         and self.cur(6).args == "00734h" \
                         and self.cur(7) and self.cur(7).op == "pop" \
                         and self.cur(7).args == "de" \
                         and self.cur(8) and self.cur(8).op == "add" \
                         and self.cur(8).args == "hl,de")):
            # array element, bare dec/inc after the index load: base
            #   PUSH; LD HL,(idx) [or byte field LD L,(HL); LD H,0];
            #   DEC; LD DE,stride; CALL 00734h; POP DE; ADD
            # A lone DEC here is the 1-based lower-bound adjustment
            # (e[i] on ARRAY[1..n]), NOT a source-level -1: genuine
            # e[i-1] is emitted as PUSH/SBC then DEC (computed-index
            # branch above). Rendering (idx - 1) here double-counts
            # the adjustment and recompiles to (idx - 2) * stride.
            self.i += 1  # push base
            idx = self.name(h16(self.cur().args[4:-1])); self.i += 1
            if self.cur().op == "ld" and self.cur().args == "l,(hl)":
                # index is a byte field of a record pointer; an
                #   arr_ptr alias slot renders through its owner
                _islot = h16(self.ins[self.i - 1].args[4:-1])
                _tgt = self.alias_slots.get(_islot, _islot)
                idx = f"{self.name(_tgt)}{self._fsel(_tgt)}0"
                self.i += 2
                _bslot = h16(self.ins[self.i - 3].args[4:-1])
                self.field_evidence.setdefault((_bslot, 0), ("byte",))
                self.byte_int_fields.add((_bslot, 0))  # byte field as index
            dec = self.cur().op == "dec"; self.i += 1
            stride = h16(self.cur().args[3:]); self.i += 2
            self.expect("pop", "de"); self.expect("add", "hl,de")
            self.field_evidence.setdefault((slot, off), ("arr", stride))
            foff = None
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("de,") \
                    and is_imm16(self.cur().args[3:]) \
                    and self.cur(1) and self.cur(1).op == "add" \
                    and self.cur(1).args == "hl,de":
                foff = h16(self.cur().args[3:]); self.i += 2
            # dec: lower-bound only, index is idx (verified);
            # inc: no host specimen exercises this arm; keep the
            #   pre-existing (idx + 1) rendering as a placeholder
            return ("addr", (("field", self._arr_base(slot), off),
                             idx if dec else f"({idx} + 1)",
                             1 if dec else 0, stride, False, foff))
        if self.cur() and self.cur().op == "push" and self.cur().args == "hl" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("hl,(") \
                and self.cur(2) and self.cur(2).op == "push" \
                and self.cur(2).args == "hl" \
                and self.cur(3) and self.cur(3).op == "ld" \
                and (self.cur(3).args.startswith("hl,(")
                     or (self.cur(3).args.startswith("hl,")
                         and is_imm16(self.cur(3).args[3:]))) \
                and self.cur(4) and self.cur(4).op == "pop" \
                and self.cur(4).args == "de" \
                and self.cur(5) and self.cur(5).op in ("add", "sub", "adc", "sbc"):
            # array element with computed index idx +/- imm or
            #   idx +/- var (e[r], e[i + x - 1]):
            #   base PUSH; LD HL,(idx); PUSH; LD HL,imm/slot; POP DE;
            #   ADD (idx + 1); DEC (lower 1); LD DE,stride; CALL
            #   00734h; POP DE; ADD
            self.i += 1  # push base
            idx = self.name(h16(self.cur().args[4:-1])); self.i += 2
            res = self._binary_tail(idx)
            if res[0] != "val":
                raise ValueError(f"at {self.cur().addr}: bad array index")
            while self.cur() and self.cur().op == "push" \
                    and self.cur().args == "hl":
                # second constant tail: PUSH; LD HL,imm; POP DE; ADD
                #   (index (i + 8) + 1)
                self.i += 1
                res = self._binary_tail(res[1])
                if res[0] != "val":
                    raise ValueError(f"at {self.cur().addr}: bad array index")
            if self.cur() and self.cur().op == "pop" \
                    and self.cur().args == "de" \
                    and self.cur(1) and self.cur(1).op == "add" \
                    and self.cur(1).args == "hl,de":
                # stride-1 byte array with computed index (altkey[i+1]):
                #   no scaling; the byte load or PUSH HL follows the
                #   balancing POP DE; ADD directly
                self.i += 2
                self.field_evidence.setdefault((slot, off), ("arr", 1))
                self.byte_int_fields.add((slot, off))
                if self.cur() and self.cur().op == "ld" \
                        and self.cur().args == "l,(hl)" \
                        and self.cur(1) and self.cur(1).op == "ld" \
                        and self.cur(1).args == "h,000h":
                    self.i += 2
                    return ("val",
                            f"{self.name(self._arr_base(slot))}{self._fsel(self._arr_base(slot))}{off}"
                            f"[{unpar(res[1])}]")
                return ("addr", (("field", self._arr_base(slot), off),
                                 res[1], 0, 1, False, None))
            lower = 1 if self.cur().op == "dec" else 0
            self.i += 1
            stride = h16(self.cur().args[3:]); self.i += 2
            self.expect("pop", "de"); self.expect("add", "hl,de")
            self.field_evidence.setdefault((slot, off), ("arr", stride))
            return ("addr", (("field", self._arr_base(slot), off), res[1], lower, stride,
                             False, None))
        if self.cur() and self.cur().op == "push" and self.cur().args == "hl" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("hl,(") \
                and self.cur(2) and self.cur(2).op in ("dec", "inc") \
                and self.cur(2).args == "hl" \
                and self.cur(3) and self.cur(3).op == "ld" \
                and self.cur(3).args.startswith("de,") \
                and is_imm16(self.cur(3).args[3:]) \
                and self.cur(4) and self.cur(4).op == "call" \
                and self.cur(4).args == "00734h" \
                and self.cur(5) and self.cur(5).op == "pop" \
                and self.cur(5).args == "de" \
                and self.cur(6) and self.cur(6).op == "add" \
                and self.cur(6).args == "hl,de":
            # array element inside a record field: rec^.f{off}[idx]
            #   (e.g. p_nodrec.e[j]: base pushed, (idx-1)*stride added)
            self.i += 1  # push base
            _, idx = self.parse_expr()  # idx var load; dec/inc is next
            lower = 1
            if self.cur() and self.cur().op in ("dec", "inc") \
                    and self.cur().args == "hl":
                lower = 1 if self.cur().op == "dec" else 0
                self.i += 1
            stride = h16(self.cur().args[3:]); self.i += 2  # ld de,stride; call
            self.expect("pop", "de"); self.expect("add", "hl,de")
            # element array inside a record field (p_nodrec.e[j]):
            #   record the field as an inline array of stride-sized
            #   elements so synthesis declares it
            self.field_evidence.setdefault((slot, off), ("arr", stride))
            # trailing field offset inside the element: e[k].key
            #   (LD DE,off; ADD HL,DE before the PUSH HL)
            foff = None
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("de,") \
                    and is_imm16(self.cur().args[3:]) \
                    and self.cur(1) and self.cur(1).op == "add" \
                    and self.cur(1).args == "hl,de":
                foff = h16(self.cur().args[3:]); self.i += 2
            # leave the final PUSH HL for parse_statement's store branch
            return ("addr", (("field", self._arr_base(slot), off), idx, lower, stride, False, foff))
        if self.cur() and self.cur().op == "call" \
                and self.cur().args == "00579h" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("b,") \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,(") \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "00621h":
            # string copy into a record field, destination in HL:
            #   LD HL,(slot); LD DE,off; ADD HL,DE; CALL 00579h;
            #   LD B,maxlen; LD HL,(src); CALL 00621h
            src = h16(self.cur(2).args[4:-1])
            strlen = h16(self.cur(1).args[2:])
            self.i += 4
            self.str_ptrs.add(src)
            self.str_lens[src] = strlen
            if slot in self.alias_slots:
                if self.alias_slots[slot] in self.rec_vars \
                        or self.alias_slots[slot] in self.addr_alias_targets:
                    self.rec_var_fields[(self.alias_slots[slot], off)] = \
                        ("str", strlen)
                else:  # pointer-valued alias: field of the target
                    self.field_evidence[(self.alias_slots[slot], off)] = \
                        ("str", strlen)
                return ("strfield", self.alias_slots[slot], off, src, True)
            # a slot holding an array-element address (ptr(addr(arr[i])))
            #   accesses the element's fields, not its own record:
            #   key the evidence by the element stride
            stride = self.new_sizes.get(("slot", slot))
            if slot in self.arr_ptr_slots and stride is not None:
                self.elem_field_evidence.setdefault((stride, off),
                                                    ("str", strlen))
            else:
                self.field_evidence[(slot, off)] = ("str", strlen)
            return ("strfield", slot, off, src)
        if self.cur() and self.cur().op == "push" and self.cur().args == "hl" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and (self.cur(1).args.startswith("hl,(")
                     or (self.cur(1).args.startswith("hl,")
                         and is_imm16(self.cur(1).args[3:]))) \
                and self.cur(2) and self.cur(2).op == "call" \
                and self.cur(2).args == "00579h" \
                and self.cur(3) and self.cur(3).op == "ld" \
                and self.cur(3).args.startswith("b,") \
                and self.cur(4) and self.cur(4).op == "call" \
                and self.cur(4).args == "00640h":
            # string copy into a record field: pe.key := pkey
            #   (LD HL,(slot); LD DE,off; ADD; PUSH HL; LD HL,(src);
            #    CALL 00579h; LD B,maxlen; CALL 00640h)
            src = h16(self.cur(1).args[4:-1]) if \
                self.cur(1).args.startswith("hl,(") else \
                h16(self.cur(1).args[3:])
            strlen = h16(self.cur(3).args[2:])
            self.i += 5
            self.str_ptrs.add(src)
            self.str_lens[src] = strlen  # pk: STRING[25] AT pk
            if slot in self.alias_slots:
                # WITH-alias: the string field belongs to the aliased
                #   record variable (pe.key := pkey) or target pointer
                if self.alias_slots[slot] in self.rec_vars \
                        or self.alias_slots[slot] in self.addr_alias_targets:
                    self.rec_var_fields[(self.alias_slots[slot], off)] = \
                        ("str", strlen)
                else:
                    self.field_evidence[(self.alias_slots[slot], off)] = \
                        ("str", strlen)
                return ("strfield", self.alias_slots[slot], off, src, True)
            stride = self.new_sizes.get(("slot", slot))
            if slot in self.arr_ptr_slots and stride is not None:
                self.elem_field_evidence.setdefault((stride, off),
                                                    ("str", strlen))
            else:
                self.field_evidence[(slot, off)] = ("str", strlen)
            return ("strfield", slot, off, src)
        if self.cur() and self.cur().op == "push" and self.cur().args == "hl":
            # array address through a record field: PUSH base;
            #   <index (slot or field load)>; [DEC/INC]; LD DE,stride;
            #   CALL 00734h; POP DE; ADD HL,DE (e.g. idxf^.f191[f189-1]
            #   * 4). Only a store has ex de,hl; pop hl after the RHS.
            #   Probe with save/restore: a failed probe falls through
            #   to the fieldaddr store form below.
            saved_i = self.i
            _probe_failed = False
            try:
                self.i += 1
                _, idx = self.parse_expr()
                lower = 0
                if self.cur() and self.cur().op in ("dec", "inc") \
                        and self.cur().args == "hl":
                    lower = 1 if self.cur().op == "dec" else 0
                    self.i += 1
                if self.cur() and self.cur().op == "ld" \
                        and self.cur().args.startswith("de,") \
                        and is_imm16(self.cur().args[3:]) \
                        and self.cur(1) and self.cur(1).op == "call" \
                        and self.cur(1).args == "00734h":
                    stride = h16(self.cur().args[3:]); self.i += 2
                    self.expect("pop", "de"); self.expect("add", "hl,de")
                    self.field_evidence.setdefault((slot, off), ("arr", stride))
                    foff = None
                    if self.cur() and self.cur().op == "ld" \
                            and self.cur().args.startswith("de,") \
                            and is_imm16(self.cur().args[3:]) \
                            and self.cur(1) and self.cur(1).op == "add" \
                            and self.cur(1).args == "hl,de":
                        foff = h16(self.cur().args[3:]); self.i += 2
                    return ("addr", (("field", self._arr_base(slot), off), idx, lower,
                                     stride, False, foff))
                if self.cur() and self.cur().op == "pop" \
                        and self.cur().args == "de" \
                        and self.cur(1) and self.cur(1).op == "add" \
                        and self.cur(1).args == "hl,de" \
                        and self.cur(2) and self.cur(2).op == "ld" \
                        and self.cur(2).args == "l,(hl)" \
                        and self.cur(3) and self.cur(3).op == "ld" \
                        and self.cur(3).args == "h,000h":
                    # byte array inside a record field (data.altkey[i]):
                    #   stride 1 needs no 00734h scaling; the byte
                    #   load follows the POP DE; ADD directly
                    self.i += 4
                    self.field_evidence.setdefault((slot, off), ("arr", 1))
                    self.byte_int_fields.add((slot, off))
                    return ("val",
                            f"{self.name(self._arr_base(slot))}{self._fsel(self._arr_base(slot))}{off}"
                            f"[{unpar(idx)}]")
                if self.cur() and self.cur().op == "pop" \
                        and self.cur().args == "de" \
                        and self.cur(1) and self.cur(1).op == "add" \
                        and self.cur(1).args == "hl,de" \
                        and self.cur(2) and self.cur(2).op == "push" \
                        and self.cur(2).args == "hl":
                    # stride-1 indexed field address, saved for a
                    #   move/call operand (move(altkey[i], akey[n], ...))
                    self.i += 2
                    self.field_evidence.setdefault((slot, off), ("arr", 1))
                    return ("addr", (("field", self._arr_base(slot), off),
                                     idx, 0, 1, False, None))
            except ValueError:
                _probe_failed = True
            # function-call result stored through the pushed field
            #   address: PUSH addr; <args...>; CALL fn; EX DE,HL;
            #   POP HL; LD (HL),E (e.g. width := readnum(40, 255))
            #   A parameterless callee takes no PUSHed arg: the PUSH
            #   is the binary op's left operand (255 - readyn), and
            #   the call itself is bare (no parens)
            if not _probe_failed and self.cur() \
                    and self.cur().op == "push" \
                    and self.cur().args == "hl" \
                    and self.cur(1) and self.cur(1).op == "call" \
                    and is_imm16(self.cur(1).args) \
                    and h16(self.cur(1).args) in self.procs \
                    and not self.procs[h16(self.cur(1).args)].params:
                _fn = self.sym.get(h16(self.cur(1).args),
                                   f"proc_{h16(self.cur(1).args):04X}")
                self.i += 2
                if self.cur() and self.cur().op == "pop" \
                        and self.cur().args == "de" \
                        and self.cur(1) and self.cur(1).op == "ex" \
                        and self.cur(1).args == "de,hl" \
                        and self.cur(2) and self.cur(2).op == "or" \
                        and self.cur(3) and self.cur(3).op == "sbc":
                    self.i += 4
                    self.expect("ex", "de,hl"); self.expect("pop", "hl")
                    self.expect("ld", "(hl),e")
                    return ("fieldcall", slot, off,
                            f"({idx} - {_fn})", False)
                if self.cur() and self.cur().op == "ex" \
                        and self.cur().args == "de,hl" \
                        and self.cur(1) and self.cur(1).op == "pop" \
                        and self.cur(1).args == "hl" \
                        and self.cur(2) and self.cur(2).op == "ld" \
                        and self.cur(2).args == "(hl),e":
                    # integer result stored through the pushed field
                    #   address: CALL fn; EX DE,HL; POP HL; LD (HL),E
                    #   (e.g. data.namelen := readyn)
                    self.i += 3
                    return ("fieldcall", slot, off, _fn, False)
                k = self.i
                while k < len(self.ins) and not (
                        self.ins[k].op == "call"
                        and is_imm16(self.ins[k].args)
                        and h16(self.ins[k].args) >= 0x1F01):
                    if self.ins[k].op in ("ret", "jp", "jr") \
                            or self.i - k > 20:
                        break
                    k -= 1
                if self.cur() and self.cur().op == "ld" \
                        and self.cur().args.startswith("b,") \
                        and self.cur(1) and self.cur(1).op == "call" \
                        and self.cur(1).args == "00640h" \
                        and k < self.i \
                        and self.ins[k].op == "call" \
                        and h16(self.ins[k].args) in self.procs:
                    # callee takes PUSHed args (its PARAMS list is
                    #   empty): rewind to the PUSH and collect them
                    #   (e.g. data.gxyls := proc_22AB(8))
                    save_i = self.i
                    try:
                        self.i -= 2
                        expr = self._collect_call(idx)
                        strlen = h16(self.cur().args[2:]); self.i += 2
                    except ValueError:
                        self.i = save_i
                    else:
                        self.field_evidence[(slot, off)] = ("str", strlen)
                        self.str_value_fields.add((slot, off))
                        return ("fieldcall", slot, off, expr, "str")
                raise ValueError(f"at {self.cur().addr}: bare call in "
                                 f"field store without binary-op tail")
            if not _probe_failed and self.cur() \
                    and self.cur().op == "push" \
                    and self.cur().args == "hl" \
                    and self.cur(1) and (self.cur(1).op == "call" \
                        or (self.cur(1).op == "ld"
                            and self.cur(1).args.startswith("hl,"))):
                expr = self._collect_call(idx)
                if self.cur() and self.cur().op == "pop" \
                        and self.cur().args == "de" \
                        and self.cur(1) and self.cur(1).op == "ex" \
                        and self.cur(1).args == "de,hl" \
                        and self.cur(2) and self.cur(2).op == "or" \
                        and self.cur(3) and self.cur(3).op == "sbc":
                    # binary op with the call as right operand, dest
                    #   address still on the stack (255 - readyn())
                    self.i += 4
                    self.expect("ex", "de,hl"); self.expect("pop", "hl")
                    self.expect("ld", "(hl),e")
                    return ("fieldcall", slot, off,
                            f"({idx} - {expr})", False)
                if self.cur() and self.cur().op == "ld" \
                        and self.cur().args.startswith("b,") \
                        and self.cur(1) and self.cur(1).op == "call" \
                        and self.cur(1).args == "00640h":
                    # string result into the field: LD B,maxlen;
                    #   CALL 00640h
                    strlen = h16(self.cur().args[2:]); self.i += 2
                    self.field_evidence[(slot, off)] = ("str", strlen)
                    # a string result copied into the field writes
                    #   contents, so the field is a value STRING,
                    #   not a pointer (datarec.gxyls := readseq(8))
                    self.str_value_fields.add((slot, off))
                    return ("fieldcall", slot, off, expr, "str")
                if not (self.cur() and self.cur().op == "ex"
                        and self.cur().args == "de,hl"):
                    # the call result went to a temp slot, not
                    #   through the pushed address: the field address
                    #   is a VAR parameter of the call, not a store
                    #   target -- rewind so the statement level parses
                    #   the call with the address as an argument
                    self.i = saved_i
                    self.i += 1
                    return ("fieldaddr", slot, off)
                self.expect("ex", "de,hl"); self.expect("pop", "hl")
                self.expect("ld", "(hl),e")
                word = bool(self.cur() and self.cur().op == "inc"
                            and self.cur().args == "hl")
                if word:
                    self.i += 1
                    self.expect("ld", "(hl),d")
                return ("fieldcall", slot, off, expr, word)
            self.i = saved_i
            self.i += 1
            return ("fieldaddr", slot, off)
        if self.cur() and self.cur().op == "ld" and self.cur().args == "l,(hl)" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args == "h,000h":
            self.i += 2
            self.field_evidence.setdefault((slot, off), ("byte",))
            return ("val", f"{self.name(slot)}^.f{off}")
        if self.cur() and self.cur().op == "ld" \
                and self.cur().args.startswith("b,") \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "00677h":
            # char-array field: LD B,len; CALL 00677h (to current
            #   string), then LD HL,width; CALL 017DAh in parse_write
            # inline array, not a pointer field: distinct evidence
            self.field_evidence.setdefault((slot, off), ("chararr", h16(self.cur().args[2:])))
            self.i += 2
            return ("val", f"{self.name(slot)}^.f{off}")
        if self.cur() and self.cur().op == "ld" and self.cur().args == "e,(hl)" \
                and self.cur(1) and self.cur(1).op == "inc" \
                and self.cur(1).args == "hl" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args == "d,(hl)" \
                and self.cur(3) and self.cur(3).op == "ex" \
                and self.cur(3).args == "de,hl":
            self.i += 4
            self.field_evidence.setdefault((slot, off), ("word",))
            chain = [off]
            # compound field: pointer field at off, then +k to reach
            # a field of the pointed-to record (firstline^.next: off 3 + 2);
            # a direct second word load means the nested field is at 0
            # (lastline^.number: off 5, then load at offset 0)
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("de,") \
                    and is_imm16(self.cur().args[3:]) \
                    and self.cur(1) and self.cur(1).op == "add" \
                    and self.cur(1).args == "hl,de":
                extra = h16(self.cur().args[3:]); self.i += 2
                chain.append(extra)
                self.field_evidence.setdefault((slot, off + extra), ("word",))
                # the nested field's own word load follows the +extra
                if self.cur() and self.cur().op == "ld" \
                        and self.cur().args == "e,(hl)" \
                        and self.cur(1) and self.cur(1).op == "inc" \
                        and self.cur(1).args == "hl" \
                        and self.cur(2) and self.cur(2).op == "ld" \
                        and self.cur(2).args == "d,(hl)" \
                        and self.cur(3) and self.cur(3).op == "ex" \
                        and self.cur(3).args == "de,hl":
                    self.i += 4
            elif self.cur() and self.cur().op == "ld" \
                    and self.cur().args == "e,(hl)" \
                    and self.cur(1) and self.cur(1).op == "inc" \
                    and self.cur(1).args == "hl" \
                    and self.cur(2) and self.cur(2).op == "ld" \
                    and self.cur(2).args == "d,(hl)" \
                    and self.cur(3) and self.cur(3).op == "ex" \
                    and self.cur(3).args == "de,hl":
                self.i += 4
                chain.append(0)
            # a multi-step chain dereferences the first field: it
            #   is a pointer (an integer stored with 0 is not)
            if len(chain) > 1:
                self.deref_fields.add((slot, off))
            if self.cur() and self.cur().op == "push" and self.cur().args == "hl" \
                    and self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args.startswith("hl,") \
                    and is_imm16(self.cur(1).args[3:]) \
                    and self.cur(2) and self.cur(2).op == "ex" \
                    and self.cur(2).args == "de,hl" \
                    and self.cur(3) and self.cur(3).op == "pop" \
                    and self.cur(3).args == "hl":
                # store through the loaded pointer value: PUSH HL,
                #   LD HL,value; EX DE,HL; POP HL; LD (HL),E -- the
                #   store lands at offset 0 of the pointee
                #   (firstline^.number) unless a compound offset
                #   already followed. Any other PUSH after a word
                #   load is a binary op on the value (ffre = -1,
                #   nfre - ffre), not a store.
                if len(chain) == 1:
                    chain.append(0)
                self.i += 1
                return ("fieldaddr", slot, off, chain)
            expr = self.name(slot)
            for o in chain:
                expr += f"^.f{o}"
            return ("val", expr)
        if self.cur() and self.cur().op == "call" \
                and self.cur().args == "00579h":
            # string field passed as current string to a function:
            #   LD HL,(ptr); LD DE,off; ADD HL,DE; CALL 00579h;
            #   CALL <fn> -- handled by parse_write's field-call
            #   pre-check; elsewhere this is a bad field access
            raise ValueError(f"at {self.cur().addr}: string field "
                             f"through current string, slot {slot:04X}+{off}")
        raise ValueError(f"at {self.cur().addr if self.cur() else 'EOF'}: "
                         f"bad field access {slot:04X}+{off}")

    def _finish_array_address(self, base_key):
        idx1_slot = h16(self.cur().args[4:-1]) if self.cur().op == "ld" \
            and self.cur().args.startswith("hl,(") and self.cur().args.endswith(")") \
            else None
        _, idx = self.parse_expr()
        if self.cur() and self.cur().op == "ld" and self.cur().args == "h,000h":
            self.i += 1  # byte index (enum) -> word
            if isinstance(base_key, int):
                self.byte_index_bases.add(base_key)
        lower = 0
        while self.cur() and self.cur().op == "dec" and self.cur().args == "hl":
            lower += 1
            self.i += 1
        size = 1; shift = 0
        while self.cur() and self.cur().op == "add" and self.cur().args == "hl,hl":
            shift += 1; self.i += 1
        if shift == 1:
            size = 2
        elif self.cur() and self.cur().op == "ld" and self.cur().args.startswith("de,") \
                and is_imm16(self.cur().args[3:]) and self.cur(1) \
                and self.cur(1).op == "call" and self.cur(1).args == "00734h":
            size = h16(self.cur().args[3:])
            self.i += 2
            if isinstance(base_key, int):
                self.array_stride[base_key] = size
        self.expect("pop", "de")
        self.expect("add", "hl,de")
        # element field offset: LD DE,off; ADD HL,DE (p_nbuf[i].ifp)
        foff = None
        if self.cur() and self.cur().op == "ld" and self.cur().args.startswith("de,") \
                and is_imm16(self.cur().args[3:]) \
                and self.cur(1) and self.cur(1).op == "add" \
                and self.cur(1).args == "hl,de":
            foff = h16(self.cur().args[3:]); self.i += 2
        elif self.cur() and self.cur().op == "push" \
                and self.cur().args == "hl" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("hl,") \
                and is_imm16(self.cur(1).args[3:]) \
                and self.cur(2) and self.cur(2).op == "pop" \
                and self.cur(2).args == "de" \
                and self.cur(3) and self.cur(3).op == "add" \
                and self.cur(3).args == "hl,de":
            # push form of the same offset (stdkey[n-1].f1 char)
            foff = h16(self.cur(1).args[3:]); self.i += 4
        # code-stream CONST char array (e.g. hexdigit): base inside the
        # loaded code image, byte load, no lower-bound DEC (the 00579h
        # string-array path has CALL 00579h here instead)
        if isinstance(base_key, int) and self.base <= base_key \
                < self.base + len(self.raw) and size == 1 \
                and lower == 0 and self.cur() and self.cur().op == "ld" \
                and self.cur().args == "l,(hl)":
            self.const_char_arrays.setdefault(base_key, 0)
            if self.cur_proc:
                self.const_char_owner.setdefault(base_key, self.cur_proc.entry)
            m = re.search(r"AND (\d+)", idx) if isinstance(idx, str) else None
            if m:
                self.const_char_max[base_key] = max(
                    self.const_char_max.get(base_key, -1), int(m.group(1)))
            elif isinstance(idx, str) and idx.lstrip("-").isdigit():
                self.const_char_max[base_key] = max(
                    self.const_char_max.get(base_key, -1), int(idx))
            return ("addr", (base_key, idx, 0, 1, False))
        # second dimension: PUSH HL; <idx2>; POP DE; ADD HL,DE
        #   (first-dim scaling by repeated ADD HL,HL gives the stride)
        if shift > 1 and self.cur() and self.cur().op == "push" \
                and self.cur().args == "hl" and self.cur(1) \
                and self.cur(1).op == "ld" and self.cur(1).args.startswith("hl,") \
                and self.cur(2) and self.cur(2).op == "pop" \
                and self.cur(2).args == "de" and self.cur(3) \
                and self.cur(3).op == "add" and self.cur(3).args == "hl,de":
            self.i += 1
            idx2_slot = h16(self.cur().args[4:-1]) if self.cur().args.startswith("hl,(") \
                else None
            _, idx2 = self.parse_primary()
            if self.cur() and self.cur().op == "ld" and self.cur().args == "h,000h":
                self.i += 1
            lower2 = 0
            while self.cur() and self.cur().op == "dec" and self.cur().args == "hl":
                lower2 += 1; self.i += 1
            self.expect("pop", "de")
            self.expect("add", "hl,de")
            if isinstance(base_key, int):
                self.arrays2d[base_key] = (lower, lower2, 1 << shift)
                self.dim_slots[base_key] = (idx1_slot, idx2_slot)
            return ("addr", (base_key, idx, idx2, lower, lower2, 1 << shift))
        if isinstance(base_key, tuple):
            self.var_slots.add(base_key[1])  # array/string base via VAR pointer
        # string element: byte size, no DEC/scale (offset 0 is the
        # length byte, so index 1 maps directly) - VAR pointer or
        # global base alike
        is_str = size == 1 and lower == 0
        if is_str:
            lower = 1
        return ("addr", (base_key, idx, lower, size, is_str, foff))

    def _array_load(self, *args):
        """Consume the load sequence after an array address; return expr."""
        if len(args) == 6 and isinstance(args[2], str):  # 2D
            base_key, idx1, idx2, lower1, lower2, stride = args
            self.expect("ld", "l,(hl)")
            self.expect("ld", "h,000h")
            self._char_left = True
            if isinstance(base_key, int):
                return f"{self.arr_name(base_key)}[{unpar(idx1)}, {unpar(idx2)}]"
            return f"{self.name(base_key[1])}[{unpar(idx1)}, {unpar(idx2)}]"
        base_key, idx, lower, size, is_str, foff = args + (None,) * (6 - len(args))
        if foff is None and size > 2 and not is_str and self.cur() \
                and self.cur().op == "ld" and self.cur().args == "l,(hl)":
            # record array element, byte load at offset 0 (no trailing
            #   LD DE,off; the load at the element base is field f0,
            #   not the whole element): akey[i].val / e[k].dr
            foff = 0
        if foff is not None:
            if isinstance(base_key, int) \
                    and base_key in self.const_str_arrays:
                # char of a CONST string-array element (stdkey[i][1]):
                #   byte load at element offset foff (length byte at 0)
                self.expect("ld", "l,(hl)"); self.expect("ld", "h,000h")
                return f"{self.arr_name(base_key)}[{unpar(idx)}][{foff}]"
            if self.cur() and self.cur().op == "call" \
                    and self.cur().args == "00579h" \
                    and self.cur(1) and self.cur(1).op == "call" \
                    and self.cur(1).args == "008dfh":
                # len() of a string element field: address; CALL
                #   00579h (current string = field); CALL 008DFh
                #   (keyboard: len(akey[n].str) in move(...,+2))
                self.i += 2
                if isinstance(base_key, int):
                    lhs = f"{self.arr_name(base_key)}[{unpar(idx)}].f{foff}"
                else:
                    lhs = f"{self.name(base_key[1])}{self._fsel(base_key[1])}{base_key[2]}" \
                        f"[{unpar(idx)}].f{foff}"
                self.elem_field_evidence.setdefault((size, foff), ("str", 0))
                if isinstance(base_key, int):
                    # global array-of-record: string field runs to
                    #   the stride end (length byte + chars)
                    self.array_field_evidence[(base_key, foff)] = \
                        ("str", size - foff - 1)
                return f"len({lhs})"
            if self.cur() and self.cur().op == "call" \
                    and self.cur().args == "00579h" \
                    and self.cur(1) and self.cur(1).op == "call" \
                    and is_imm16(self.cur(1).args) \
                    and self.procs.get(h16(self.cur(1).args)) \
                    and self.procs[h16(self.cur(1).args)].size is not None:
                # string element field as function argument via the
                #   current string: CALL 00579h; CALL <fn>
                #   (keyseq(akey[c+i].str))
                fn = self.sym.get(h16(self.cur(1).args),
                                  f"proc_{h16(self.cur(1).args):04X}")
                self.i += 2
                if isinstance(base_key, int):
                    lhs = f"{self.arr_name(base_key)}[{unpar(idx)}].f{foff}"
                else:
                    lhs = f"{self.name(base_key[1])}{self._fsel(base_key[1])}{base_key[2]}" \
                        f"[{unpar(idx)}].f{foff}"
                self.elem_field_evidence.setdefault((size, foff), ("str", 0))
                if isinstance(base_key, int):
                    self.array_field_evidence[(base_key, foff)] = \
                        ("str", size - foff - 1)
                return f"{fn}({lhs})"
            # element field load: word or byte at the computed address
            if isinstance(base_key, int):
                self.array_field_evidence.setdefault(
                    (base_key, foff), ("word",) if size == 2 else ("byte",))
                self.arrays[base_key] = (lower, f"arr_{base_key:04X}")
                lhs = f"{self.arr_name(base_key)}[{unpar(idx)}].f{foff}"
            else:
                # base_key is ("field", slot, off): the array is a
                #   field of a pointed-to record: n^.e[k].dr
                lhs = f"{self.name(base_key[1])}{self._fsel(base_key[1])}{base_key[2]}" \
                    f"[{unpar(idx)}].f{foff}"
            if self.cur() and self.cur().op == "ld" and self.cur().args == "e,(hl)":
                self.expect("ld", "e,(hl)"); self.expect("inc", "hl")
                self.expect("ld", "d,(hl)"); self.expect("ex", "de,hl")
                if isinstance(base_key, int):
                    self.array_field_evidence.setdefault(
                        (base_key, foff), ("word",))
                else:
                    # element record field (n^.e[k].dr): keyed by stride
                    self.elem_field_evidence.setdefault((size, foff), ("word",))
            else:
                self.expect("ld", "l,(hl)"); self.expect("ld", "h,000h")
                if isinstance(base_key, int):
                    self.array_field_evidence.setdefault(
                        (base_key, foff), ("byte",))
                else:
                    self.elem_field_evidence.setdefault((size, foff), ("byte",))
            return lhs
        if is_str:
            self.expect("ld", "l,(hl)")
            self.expect("ld", "h,000h")
            self._char_left = True  # byte/char element: format cmp operands
            if isinstance(base_key, tuple):
                self.str_ptrs.add(base_key[1])
                return f"{self.name(base_key[1])}[{unpar(idx)}]"
            self.str_ptrs.add(base_key)  # global string (e.g. line)
            return f"{self.name(base_key)}[{unpar(idx)}]"
        if size == 1:
            self.expect("ld", "l,(hl)")
            self.expect("ld", "h,000h")
            self._char_left = True
            if base_key in self.const_char_arrays:
                return f"c_{base_key:04X}[{unpar(idx)}]"
            typ = "boolean"
        else:
            self.expect("ld", "e,(hl)")
            self.expect("inc", "hl")
            self.expect("ld", "d,(hl)")
            self.expect("ex", "de,hl")
            typ = "integer"
        if isinstance(base_key, tuple) and size > 2:
            # record-array field, load at element offset 0 (no
            #   LD DE,off follows the address): field f0, not the
            #   whole element (idxf^.f3[k].f0)
            self.elem_field_evidence.setdefault((size, 0), ("word",))
            return f"{self.name(base_key[1])}{self._fsel(base_key[1])}{base_key[2]}" \
                f"[{unpar(idx)}].f0"
        self.arrays[base_key] = (lower, typ)
        return f"{self.arr_name(base_key)}[{unpar(idx)}]"

    def _array_store_tail(self, size):
        if self.cur() and self.cur().op == "ex" and self.cur().args == "de,hl":
            self.i += 1
        self.expect("pop", "hl")
        self.expect("ld", "(hl),e")
        # INC HL; LD (HL),D right after LD (HL),E is always the
        #   second half of a word store, whatever the element
        #   stride (e.g. a word array of stride 4)
        if self.cur() and self.cur().op == "inc" and self.cur().args == "hl":
            self.expect("inc", "hl")
            self.expect("ld", "(hl),d")
            return 2
        return 1

    def _binary_tail(self, left):
        """After a PUSH HL: parse right operand and operator tail.
        Returns ('val', expr) or ('cond', left, op, right)."""
        if self.cur() and self.cur().op == "ld" and self.cur().args.startswith("hl,(") \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "00579h" \
                and self.cur(2) and self.cur(2).op == "call" \
                and self.cur(2).args == "008dfh":
            # len(s): LD HL,(slot); CALL 00579h; CALL 008DFh
            slot = h16(self.cur().args[4:-1]); self.i += 3
            right = f"len({self.name(slot)})"
            self.str_ptrs.add(slot)
        else:
            # parse_expr: right operand may itself be a binary chain
            #   (param + 5) as in move's (idx-1) * (param+5)
            res = self.parse_expr()
            if res[0] == "addr":
                return ("push", res[1])  # address operand push (move)
            if res[0] == "cond":
                # boolean value AND/OR a comparison: the comparison
                #   result is combined low-byte: POP DE; LD A,L;
                #   AND/OR E; LD L,A
                if self.cur() and self.cur().op == "pop" \
                        and self.cur().args == "de" \
                        and self.cur(1) and self.cur(1).op == "ld" \
                        and self.cur(1).args == "a,l" \
                        and self.cur(2) and self.cur(2).op in ("and", "or") \
                        and self.cur(2).args == "e" \
                        and self.cur(3) and self.cur(3).op == "ld" \
                        and self.cur(3).args == "l,a":
                    op = self.cur(2).op.upper()
                    self.i += 4
                    return ("valcond", left, res, op)
                raise ValueError(f"at {self.cur().addr}: cond in binary tail")
            if res[0] != "val":
                raise ValueError(f"at {self.cur().addr}: cond in binary tail")
            right = res[1]
        # pointer-field vs pointer-variable comparison: the field's
        #   pointee type is the other side's record type
        name2addr = {v: k for k, v in self.slots.items()}
        for a, b in ((left, right), (right, left)):
            fm = re.fullmatch(r"(\w+)\^\.f(\d+)", a)
            if fm and re.fullmatch(r"\w+", b) and fm.group(1) in name2addr \
                    and b in name2addr:
                self.field_ptr_cmp[(name2addr[fm.group(1)],
                                     int(fm.group(2)))] = name2addr[b]
        # a byte field compared against a bare name or arithmetic
        #   (not a 0/1 or char literal, not another field) is a
        #   char/byte, not a boolean (p_xkey: ord(key[0]) > klen);
        #   AND/OR combines (pop de; ld a,l/h; and ...) are boolean
        #   operands, not integer comparisons (ok AND dupkey)
        _bool_tail = self.cur() and self.cur().op == "pop" \
            and self.cur().args == "de" and self.cur(1) \
            and self.cur(1).op == "ld" and self.cur(1).args in ("a,l", "a,h") \
            and self.cur(2) and self.cur(2).op in ("and", "or")
        for a, b in (() if _bool_tail else ((left, right), (right, left))):
            fm = re.fullmatch(r"(\w+)\^\.f(\d+)", a)
            if fm and fm.group(1) in name2addr \
                    and self.field_evidence.get(
                        (name2addr[fm.group(1)], int(fm.group(2)))) == ("byte",) \
                    and re.fullmatch(r"\w+|\w+ *[+\-*/].*", b) \
                    and not re.fullmatch(r"(\w+)\^\.f\d+", b):
                self.field_int_cmp.add((name2addr[fm.group(1)],
                                        int(fm.group(2))))
        # a byte field compared against anything but a 0/1 literal is
        #   an integer (subrange), not a boolean -- including a field
        #   on the other side (f2 = n^.ne). 0/1 comparisons stay
        #   ambiguous and keep the boolean default
        for a, b in (() if _bool_tail else ((left, right), (right, left))):
            fm = re.fullmatch(r"(\w+)\^\.f(\d+)", a)
            if fm and fm.group(1) in name2addr \
                    and self.field_evidence.get(
                        (name2addr[fm.group(1)], int(fm.group(2)))) == ("byte",) \
                    and not re.fullmatch(r"-?[01]", b.strip()):
                self.byte_int_fields.add((name2addr[fm.group(1)],
                                          int(fm.group(2))))
        if self.cur() and self.cur().op == "call" \
                and self.cur().args == "00579h" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("hl,") \
                and is_imm16(self.cur(1).args[3:]) \
                and self.cur(2) and self.cur(2).op == "call" \
                and self.cur(2).args == "00579h" \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "006cch":
            # string equality: LD HL,src1; CALL 00579h; LD HL,src2;
            #   CALL 00579h; CALL 006cch (result in L)
            src2 = h16(self.cur(1).args[3:])
            self.i += 4
            if self.cur() and self.cur().op == "pop" \
                    and self.cur().args == "de" \
                    and self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args == "a,l" \
                    and self.cur(2) and self.cur(2).op in ("and", "or") \
                    and self.cur(2).args == "e" \
                    and self.cur(3) and self.cur(3).op == "ld" \
                    and self.cur(3).args == "l,a":
                op = self.cur(2).op.upper()
                self.i += 4
                return ("val", f"({left} {op} ({right} = {self.name(src2)}))")
            return ("cond", right, "=", self.name(src2))
        if getattr(self, "_pending_ex", False):
            self._pending_ex = False
            self.expect("ex", "de,hl")
        if self.cur() and self.cur().op == "call" \
                and h16(self.cur().args) not in ARITH | CMPS:
            # no operator tail: the PUSH was a statement-level operand
            #   push (move's operand 2), not a binary op. Caller rewinds.
            return ("push", right)
        self.expect("pop", "de")
        nxt = self.cur()
        is_cmp = nxt.op == "call" and h16(nxt.args) in CMPS
        if getattr(self, "_char_left", False):
            self._char_left = False
            # only comparison operands are char literals: `s[i] - 32`
            # keeps the numeric constant; non-printable codes against
            # a known char slot need chr(n) (ch = 13 -> ch = chr(13))
            if is_cmp and right.lstrip("-").isdigit():
                n = int(right)
                if 0x20 <= n <= 0x7E:
                    right = _char_literal(n)
                elif n not in (0, 1):
                    # char-typed left operand (string element or char
                    # slot): non-printable codes need chr(n); 0/1 stay
                    # digits (boolean loads compare against 0/1)
                    right = f"chr({n})"
        if nxt.op == "ld" and nxt.args == "a,h" \
                and self.cur(1).op == "and" and self.cur(1).args == "d" \
                and self.cur(2).op == "ld" and self.cur(2).args == "h,a" \
                and self.cur(3).op == "ld" and self.cur(3).args == "a,l" \
                and self.cur(4).op == "and" and self.cur(4).args == "e" \
                and self.cur(5).op == "ld" and self.cur(5).args == "l,a":
            # inlined AND: LD A,H; AND D; LD H,A; LD A,L; AND E; LD L,A
            self.i += 6
            return ("val", f"({left} AND {right})")
        if nxt.op == "ld" and nxt.args == "a,l" \
                and self.cur(1) and self.cur(1).op in ("and", "or") \
                and self.cur(1).args == "e" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args == "l,a":
            # low-byte boolean combine: LD A,L; AND/OR E; LD L,A
            #   (both operands are bytes, H/D are 0)
            op = self.cur(1).op.upper()
            self.i += 3
            return ("val", f"({left} {op} {right})")
        def _ord_if_char(x):
            # arithmetic on a bare char variable needs ord()
            #   (keystr OTHERWISE: chr(ord(ch) + 64))
            if re.fullmatch(r"\w+", x) and name2addr.get(x) in self.char_slots:
                return f"ord({x})"
            return x
        if nxt.op == "add" and nxt.args == "hl,de":
            self.i += 1
            return ("val", f"({_ord_if_char(left)} + {_ord_if_char(right)})")
        if nxt.op == "ex" and nxt.args == "de,hl":
            self.i += 1
            self.expect("or", "a")
            self.expect("sbc", "hl,de")
            return ("val", f"({_ord_if_char(left)} - {_ord_if_char(right)})")
        if nxt.op == "call" and h16(nxt.args) in ARITH:
            self.i += 1
            return ("val", f"({_ord_if_char(left)} {ARITH[h16(nxt.args)]} {_ord_if_char(right)})")
        if is_cmp:
            self.i += 1
            self._z_tail = False
            if h16(nxt.args) == 0x06A5 and self.cur() \
                    and self.cur().op == "ld" and self.cur().args == "a,d" \
                    and self.cur(1) and self.cur(1).op == "or" \
                    and self.cur(1).args == "e":
                # word <= via DE: LD A,D; OR E; JP Z (no BIT 0,L)
                self.i += 2
                self._z_tail = True
            return ("cond", left, CMPS[h16(nxt.args)], right)
        raise ValueError(f"at {nxt.addr}: bad binary tail {nxt.op} {nxt.args}")

    def _cond_jp(self):
        # after a comparison: BIT 0,L; JP, except the 006a5h word
        #   <= tail (LD A,D; OR E already consumed) which goes JP directly
        if not getattr(self, "_z_tail", False):
            self.expect("bit", "0,l")
        self._z_tail = False
        return self.expect("jp")

    def _push_is_call_arg(self):
        """True if the PUSH HL at self.i pushes a call argument: the
        pushes of a call-arg sequence are never POPped (the callee
        pops them), so a scan that returns to depth 0 via POP DE/HL
        is a binary op, while a CALL to a function (result_slot set)
        reached at depth >= 1 ends an argument sequence
        (c := p_ckey(pkey, e[k].key, pdr, e[k].dr, idxf.dupkey))."""
        depth = 1
        for ins in self.ins[self.i + 1:]:
            if ins.op == "push" and ins.args == "hl":
                depth += 1
            elif ins.op == "pop" and ins.args in ("de", "hl"):
                depth -= 1
                if depth == 0:
                    return False
            elif ins.op == "call" and h16(ins.args) in self.procs:
                return True
            elif ins.op in ("jp", "jr", "ret"):
                return False
        return False

    def _render_addr(self, a):
        """Render an ('addr', tuple) payload as a source expression:
        a record-field array element (n^.e[k].f3) or a plain array
        element (arr_F123[i])."""
        if isinstance(a, tuple) and len(a) == 2 and a[0] == "imm":
            return self.name(a[1])
        if isinstance(a, tuple) and len(a) == 3 and a[0] == "field":
            return f"{self.name(a[1])}{self._fsel(a[1])}{a[2]}"
        base_key, idx, lower, size, is_str, foff = \
            a + (None,) * (6 - len(a))
        if isinstance(base_key, tuple) and base_key and base_key[0] == "field":
            expr = f"{self.name(base_key[1])}{self._fsel(base_key[1])}{base_key[2]}[{unpar(idx)}]"
        else:
            expr = f"{self.arr_name(base_key)}[{unpar(idx)}]"
        if foff is not None:
            expr += f".f{foff}"
        return expr

    def _collect_call(self, first):
        """Parse the remaining arguments of a call whose first
        argument (already parsed) is `first`: (PUSH HL; <arg>)+ then
        CALL <entry>. Returns the call as a source expression and
        records call_arg_vals for parameter typing."""
        args = [first]
        while self.cur() and self.cur().op == "push" \
                and self.cur().args == "hl":
            self.i += 1
            if self.cur().op == "call" and h16(self.cur().args) in self.procs:
                break  # last argument pushed; the CALL itself follows
            k, a = self.parse_expr()
            if k == "addr":
                a = self._render_addr(a)
            args.append(a)
        if self.cur() and self.cur().op == "ld" \
                and self.cur().args.startswith("hl,(") \
                and self.cur(1) and self.cur(1).args == "h,000h" \
                and self.cur(2) and self.cur(2).args == "h,l":
            # next argument is a char-pair load (consumes its own PUSH)
            args.append(self.parse_primary()[1])
        call_ins = self.expect("call")
        p = self.procs[h16(call_ins.args)]
        if p.params:
            for k, a in enumerate(args):
                if k < len(p.params):
                    # string index passed to a non-byte parameter
                    #   needs ord() (hexseq: hex(ord(s[i]), 2));
                    #   byte/char params take the char directly
                    if re.fullmatch(r"(\w+)\[[^\]]+\]", a) \
                            and p.params[k] not in p.param_bytes \
                            and p.params[k] not in self.str_ptrs:
                        base = next((s for s, n in self.slots.items()
                                     if n == re.match(r"(\w+)", a).group(1)),
                                    None)
                        if base is not None and (base in self.str_ptrs
                                                 or base in self.str_lens):
                            args[k] = f"ord({a})"
                    self.call_arg_vals.setdefault(
                        (p.entry, p.params[k]), []).append(a)
        return (f"{self.sym.get(p.entry, f'proc_{p.entry:04X}')}"
                f"({', '.join(args)})")

    def parse_expr(self):
        """Parse an HL expression. Returns ('val', expr) or
        ('cond', left, op, right). A comparison CALL ends the parse.
        ('calltail', expr) when the expression is a call argument and
        the next PUSH HL is another argument: the push is left
        unconsumed for parse_statement's call-arg collection."""
        res = self.parse_primary()
        kind = res[0]
        if kind == "fieldaddr":
            # bare field address as a call argument (idxf^.f187):
            #   LD HL,(slot); LD DE,off; ADD HL,DE; PUSH HL
            #   (_finish_field_access consumed the PUSH; rewind it so
            #   _collect_call sees the push/call boundary)
            if self.i > 0 and self.ins[self.i - 1].op == "push":
                self.i -= 1
            return ("addr", ("field", res[1], res[2]))
        left = res[1] if len(res) > 1 else None
        if kind == "addr":
            if self.cur() and self.cur().op == "push" \
                    and self.cur().args == "hl":
                return ("addr", left)  # address being PUSHed (move operand)
            if self.cur() and self.cur().op == "pop" \
                    and self.cur().args == "de" \
                    and self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args.startswith("bc,") \
                    and self.cur(2) and self.cur(2).op == "ldir":
                return ("addr", left)  # LDIR copy source address
            left = self._array_load(*left)
        if self.cur() and self.cur().op == "ld" and self.cur().args == "h,000h":
            self.i += 1  # byte/char load: LD HL,(slot); LD H,0
            self._char_left = True
        if getattr(self, "_pending_ex", False):
            self._pending_ex = False
            self.expect("ex", "de,hl")
        while self.cur() and self.cur().op == "push" and self.cur().args == "hl":
            if self._push_is_call_arg():
                return ("calltail", left)  # call argument: caller collects
            save = self.i
            self.i += 1
            res = self._binary_tail(left)
            if res[0] in ("cond", "valcond"):
                return res
            if res[0] == "push":
                # statement-level operand push: rewind to the PUSH itself
                #   so the caller consumes it; left is unchanged
                self.i = save
                return ("val", left)
            left = res[1]
        return ("val", left)

    # ---- real expressions -------------------------------------------
    # Real values live in the main bank (HL=exponent, DE:BC=mantissa).
    # Binary ops: left primary, PUSH BC/DE/HL, right primary, EXX,
    # POP HL/DE/BC, CALL op. Stores: EXX; LD HL,addr; CALL 00610h
    # (a real literal already ends with EXX, so its store has no EXX).
    def parse_real_primary(self):
        ins = self.cur()
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]):
            # real load: LD HL,addr; CALL 0056Bh
            if self.cur(1) and self.cur(1).op == "call" and self.cur(1).args == "0056bh":
                slot = h16(ins.args[3:])
                self.i += 2
                self.reals.add(slot)
                return self.name(slot)
            # real literal: LD HL,exp; LD DE,hi; LD BC,lo
            # (followed by EXX only when the literal is a whole store)
            if self.cur(1) and self.cur(1).op == "ld" and self.cur(1).args.startswith("de,") \
                    and self.cur(2) and self.cur(2).op == "ld" and self.cur(2).args.startswith("bc,"):
                triple = (h16(ins.args[3:]), h16(self.cur(1).args[3:]),
                          h16(self.cur(2).args[3:]))
                if triple in REAL_LITERALS:
                    # Do NOT consume a following EXX here: it belongs to the
                    # binary-op tail (right operand) or to parse_statement's
                    # standalone-store handling, not to the literal itself.
                    self.i += 3
                    return REAL_LITERALS[triple]
                raise ValueError(f"at {ins.addr}: unknown real literal {triple}")
            # integer literal converted to real: LD HL,imm; CALL 01044h
            if self.cur(1) and self.cur(1).op == "call" and self.cur(1).args == "01044h":
                self.i += 2
                return str(s16(h16(ins.args[3:])))
            raise ValueError(f"at {ins.addr}: bad real load {ins.args}")
        if ins.op == "call" and ins.args == "01d0ah":
            # memavail: integer result, converted to real by CALL 01044h
            self.i += 1
            self.expect("call", "01044h")
            return "memavail"
        if ins.op == "call" and h16(ins.args) in self.procs:
            # user function call: result in main bank after CALL
            p = self.procs[h16(ins.args)]
            self.i += 1
            if p.result_slot is None:
                raise ValueError(f"at {ins.addr}: procedure call in real context")
            expr = self.sym.get(p.entry, f"proc_{p.entry:04X}")
            if self.cur() and self.cur().op == "ld" and self.cur().args == "a,b" \
                    and self.cur(1) and self.cur(1).op == "xor" \
                    and self.cur(1).args == "080h" \
                    and self.cur(2) and self.cur(2).op == "ld" \
                    and self.cur(2).args == "b,a":
                self.i += 3
                expr = f"-{expr}"
            return expr
        raise ValueError(f"at {ins.addr}: bad real primary {ins.op} {ins.args}")

    def _is_write_tail(self):
        # PUSH BC; PUSH DE; PUSH HL; LD HL,width; PUSH HL;
        #   LD HL,precision; CALL 017A9h  (real write argument)
        seq = self.ins[self.i:self.i + 7]
        return len(seq) >= 7 and seq[0].op == "push" and seq[0].args == "bc" \
            and seq[1].op == "push" and seq[1].args == "de" \
            and seq[2].op == "push" and seq[2].args == "hl" \
            and seq[3].op == "ld" and seq[3].args.startswith("hl,") \
            and is_imm16(seq[3].args[3:]) \
            and seq[4].op == "push" and seq[4].args == "hl" \
            and seq[5].op == "ld" and seq[5].args.startswith("hl,") \
            and is_imm16(seq[5].args[3:]) \
            and seq[6].op == "call" and seq[6].args == "017a9h"

    def parse_real_expr(self, write_arg=False):
        """Real expression; returns ('val', expr) or ('cond', l, op, r)."""
        self._real_lit = False
        left = self.parse_real_primary()
        if self.cur() and self.cur().op == "res" and self.cur().args == "7,b":
            self.i += 1  # real abs: clear sign bit (RES 7,B)
            left = f"abs({unpar(left)})"
        while True:
            # real function calls wrap the preceding value: abs, sin, ...
            while self.cur() and self.cur().op == "call" \
                    and h16(self.cur().args) in REAL_FNS:
                fn = REAL_FNS[h16(self.cur().args)]; self.i += 1
                left = f"{fn}({unpar(left)})"
            if not (self.cur() and self.cur().op == "push"
                    and self.cur().args == "bc"):
                break
            if write_arg and self._is_write_tail():
                break  # PUSH BC belongs to the write-argument tail
            self.i += 1
            self.expect("push", "de"); self.expect("push", "hl")
            kind, right = self.parse_real_expr()
            if kind == "cond":
                raise ValueError("comparison nested in real expression")
            self.expect("exx")
            self.expect("pop", "hl"); self.expect("pop", "de"); self.expect("pop", "bc")
            call = self.expect("call")
            tgt = h16(call.args)
            if tgt in REAL_OPS:
                left = f"({left} {REAL_OPS[tgt]} {right})"
            elif tgt in REAL_CMPS:
                return ("cond", left, REAL_CMPS[tgt], right)
            else:
                raise ValueError(f"at {call.addr}: bad real binary tail {call.args}")
        return ("val", left)

    # ---- control -----------------------------------------------------
    def _is_for_setup(self):
        # LD HL,lo; PUSH HL; <hi: LD HL,imm | len(...) triple>;
        #   POP DE; CALL 006A5/006B5; LD A,D; OR E; JP Z
        seq = self.ins[self.i:self.i + 16]
        start = 1
        if len(seq) >= 4 and seq[1].op == "ld" and seq[1].args == "l,(hl)" \
                and seq[2].op == "ld" and seq[2].args == "h,000h" \
                and seq[3].op == "push" and seq[3].args == "hl":
            start = 3  # byte loop variable: LD HL,(slot); LD L,(HL); LD H,0
        elif len(seq) >= 3 and seq[1].op == "ld" and seq[1].args == "h,000h" \
                and seq[2].op == "push" and seq[2].args == "hl":
            start = 2  # byte slot widening: LD HL,(slot); LD H,0; PUSH
        if len(seq) < 8 or seq[start].op != "push" or seq[start].args != "hl":
            return False
        for j in range(start + 1, len(seq) - 4):
            if seq[j].op == "pop" and seq[j].args == "de" \
                    and seq[j + 1].op == "call" \
                    and h16(seq[j + 1].args) in (0x06A5, 0x06B5) \
                    and seq[j + 2].op == "ld" and seq[j + 2].args == "a,d" \
                    and seq[j + 3].op == "or" and seq[j + 3].args == "e" \
                    and seq[j + 4].op == "jp" and seq[j + 4].args.startswith("z,"):
                # a JP or other CALL before the pop-de means a separate
                #   IF guard precedes the FOR (e.g. param <> maxksize);
                #   the len() triple (CALL 00579h; CALL 008DFh) is hi
                if any(s.op == "jp" or (s.op == "call"
                         and h16(s.args) not in (0x0579, 0x08DF))
                        for s in seq[2:j]):
                    return False
                return True
        return False

    def _at_for_tail(self, slot, body_start):
        # word loop var: LD HL,(slot); INC HL; POP DE; DEC DE; JP guard
        seq = self.ins[self.i:self.i + 6]
        if len(seq) >= 5 and seq[0].op == "ld" and seq[0].args == f"hl,({slot:05x}h)" \
                and seq[1].op == "inc" and seq[1].args == "hl" \
                and seq[2].op == "pop" and seq[2].args == "de" \
                and seq[3].op == "dec" and seq[3].args == "de" \
                and seq[4].op == "jp" and seq[4].args == f"{body_start:05x}h":
            return 5
        # byte loop var (enum): LD HL,(slot); LD H,0; INC HL; POP DE; DEC DE; JP guard
        if len(seq) == 6 and seq[0].op == "ld" and seq[0].args == f"hl,({slot:05x}h)" \
                and seq[1].op == "ld" and seq[1].args == "h,000h" \
                and seq[2].op == "inc" and seq[2].args == "hl" \
                and seq[3].op == "pop" and seq[3].args == "de" \
                and seq[4].op == "dec" and seq[4].args == "de" \
                and seq[5].op == "jp" and seq[5].args == f"{body_start:05x}h":
            return 6
        # word loop var DOWNTO: LD HL,(slot); DEC HL; POP DE; DEC DE; JP guard
        if len(seq) >= 5 and seq[0].op == "ld" and seq[0].args == f"hl,({slot:05x}h)" \
                and seq[1].op == "dec" and seq[1].args == "hl" \
                and seq[2].op == "pop" and seq[2].args == "de" \
                and seq[3].op == "dec" and seq[3].args == "de" \
                and seq[4].op == "jp" and seq[4].args == f"{body_start:05x}h":
            return 5
        return 0

    def parse_block(self, ends, indent, stop_backjump=None, for_tail=None,
                    stop_uncond=False):
        # _char_left is per-expression state; clear it so a flag left
        #   by the previously emitted procedure cannot wrap the first
        #   comparison's constant in chr() (f176 = chr(-1))
        self._char_left = False
        # depth of stop_uncond parses: an IF whose JP Z lands on a skip
        # JP while nested inside one belongs to an enclosing handler
        if stop_uncond:
            self._uncond_depth = getattr(self, "_uncond_depth", 0) + 1
        lines = []
        starts = []  # (first-instr addr, line count before) per statement
        while self.cur() and self.cur().addr not in ends:
            if self.cur().op == "ret" or (self.cur().op == "pop"
                    and self.cur().args == "iy" and self.i > 0
                    and self.ins[self.i - 1].op == "ret"):
                # A+ bare-RET exit: trailing POP IY belongs to the
                #   epilogue, not a statement
                break
            if stop_uncond and self.cur().op == "jp" \
                    and not self.cur().args.startswith(("z,", "nz,", "c,", "nc,")):
                if stop_uncond:
                    self._uncond_depth -= 1
                return lines, True  # leave the JP for the IF/ELSE handler
            if for_tail and (n := self._at_for_tail(*for_tail)):
                self.i += n
                if stop_uncond:
                    self._uncond_depth -= 1
                return lines, True
            if stop_backjump is not None and self.cur().op == "jp" \
                    and self.cur().args == f"{stop_backjump:05x}h":
                self.i += 1
                if stop_uncond:
                    self._uncond_depth -= 1
                return lines, True
            starts.append((self.cur().addr, len(lines)))
            res = self.parse_statement(ends, indent, stop_backjump, for_tail)
            if isinstance(res, tuple) and res[0] == "__UNTIL__":
                # REPEAT body starts at the backward JP target; earlier
                # statements stay outside the loop, parsing continues.
                cut = next(n for a, n in starts if a == res[2])
                prefix, body = lines[:cut], lines[cut:]
                lines = prefix + [f"{indent}REPEAT"] \
                    + ["  " + ln for ln in body] \
                    + [f"{indent}UNTIL {res[1]};"]
                starts = [(a, n) for a, n in starts if n <= cut]
                continue
            lines.extend(res)
        if stop_uncond:
            self._uncond_depth -= 1
        return lines, False

    def _is_real_start(self):
        ins = self.cur()
        if ins.op == "call" and ins.args == "01d0ah" \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "01044h":
            return True  # memavail converted to real
        if ins.op == "call" and h16(ins.args) in self.procs \
                and self.procs[h16(ins.args)].result_slot is not None:
            return True
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]):
            nxt = self.cur(1)
            if nxt and nxt.op == "call" and nxt.args in ("0056bh", "01044h"):
                return True
            if nxt and nxt.op == "ld" and nxt.args.startswith("de,") \
                    and self.cur(2) and self.cur(2).op == "ld" \
                    and self.cur(2).args.startswith("bc,") \
                    and not (self.cur(3) and self.cur(3).op == "ldir"):
                return True  # real literal triple: HL, DE, BC
                # (LD HL,src; LD DE,dst; LD BC,size; LDIR is a copy)
        return False

    def _looks_like_move(self):
        j = self.i
        for _ in range(2):
            if j >= len(self.ins):
                return False
            ins = self.ins[j]
            if ins.op == "ld" and ins.args.startswith("hl,(") and ins.args.endswith(")"):
                if j + 3 >= len(self.ins):
                    return False
                if self.ins[j + 1].op != "ld" or not self.ins[j + 1].args.startswith("de,"):
                    return False
                if self.ins[j + 2].op != "add" or self.ins[j + 2].args != "hl,de":
                    return False
                if self.ins[j + 3].op != "push" or self.ins[j + 3].args != "hl":
                    return False
                j += 4
            elif ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]):
                if j + 1 >= len(self.ins) or self.ins[j + 1].op != "push" \
                        or self.ins[j + 1].args != "hl":
                    return False
                j += 2
            else:
                return False
        return j + 1 < len(self.ins) and self.ins[j].op == "ld" \
            and self.ins[j].args.startswith("hl,") and is_imm16(self.ins[j].args[3:]) \
            and self.ins[j + 1].op == "call" and self.ins[j + 1].args == "01dc8h"

    def _is_general_move(self):
        """Pure lookahead: operand 1 is an address whose PUSH is followed
        by a second operand (not a store tail), and a CALL 01DC8h
        appears before any jump/return/user-proc call."""
        i = self.i
        ins = self.ins
        if i + 3 >= len(ins):
            return False
        if ins[i].op == "ld" and ins[i].args.startswith("hl,(") \
                and ins[i + 1].op == "ld" and ins[i + 1].args.startswith("de,") \
                and ins[i + 2].op == "add" and ins[i + 2].args == "hl,de" \
                and ins[i + 3].op == "push":
            j = i + 4
        elif ins[i].op == "ld" and is_imm16(ins[i].args[3:]) \
                and ins[i + 1].op == "push" and ins[i + 1].args == "hl":
            j = i + 2
        elif ins[i].op == "ld" and ins[i].args.startswith("hl,(") \
                and ins[i + 1].op == "push" and ins[i + 1].args == "hl":
            j = i + 2  # bare value push, then the rest of the expression
        else:
            return False
        # operand 1 may be a stride-1 indexed field address:
        #   LD HL,(idx); POP DE; ADD HL,DE (no 00734h scaling)
        if j + 2 < len(ins) and ins[j].op == "ld" \
                and ins[j].args.startswith("hl,(") \
                and ins[j + 1].op == "pop" and ins[j + 1].args == "de" \
                and ins[j + 2].op == "add" and ins[j + 2].args == "hl,de":
            j += 3
            if j < len(ins) and ins[j].op == "push" and ins[j].args == "hl":
                j += 1  # dest address saved before operand 2
        # computed operand 1: LD HL,base; PUSH HL; LD HL,off; POP DE;
        #   [EX DE,HL; OR A;] ADD/SBC HL,DE; PUSH HL (re-push of the
        #   combined value; e.g. readfn's move(mem[addr(f)+12],fn,12))
        if j + 4 < len(ins) and ins[j].op == "ld" \
                and ins[j].args.startswith("hl,") \
                and ins[j + 1].op == "pop" and ins[j + 1].args == "de":
            k = j + 2
            if ins[k].op == "ex" and ins[k].args == "de,hl":
                k += 1
            if k < len(ins) and ins[k].op == "or" and ins[k].args == "a":
                k += 1
            if k + 1 < len(ins) and ins[k].op in ("add", "sub", "sbc", "adc") \
                    and ins[k].args == "hl,de" \
                    and ins[k + 1].op == "push" and ins[k + 1].args == "hl":
                j = k + 2
        if j + 1 >= len(ins) or ins[j].op != "ld" \
                or not ins[j].args.startswith("hl,") \
                or not ((ins[j + 1].op == "push" and ins[j + 1].args == "hl")
                        or (ins[j + 1].op in ("dec", "inc")
                            and ins[j + 1].args == "hl")):
            # store tail (EX DE,HL) or other: not a move. A nested
            #   array-of-record address has DEC/INC after the index load.
            return False
        for x in ins[j:j + 60]:
            if x.op == "call" and x.args == "01dc8h":
                return True
            if x.op in ("jp", "jr", "ret") or \
                    (x.op == "call" and h16(x.args) >= 0x2000):
                return False
        return False

    def _move_operand(self):
        """One move operand: address (field/array/fieldaddr) or a
        computed expression; consumes its PUSH HL (address forms that
        consumed it in _finish_field_access excepted)."""
        save = self.i
        res = self.parse_primary()
        if res[0] == "addr":
            base_key, idx, lower, size, is_str, foff = \
                res[1] + (None,) * (6 - len(res[1]))
            self.expect("push", "hl")
            if isinstance(base_key, tuple) and base_key and base_key[0] == "field":
                _, fslot, foff2 = base_key
                return f"{self.name(fslot)}{self._fsel(fslot)}{foff2}[{unpar(idx)}]"
            if foff is not None and isinstance(base_key, int):
                self.arrays[base_key] = (lower, f"arr_{base_key:04X}")
                return f"{self.arr_name(base_key)}[{unpar(idx)}].f{foff}"
            return f"{self.arr_name(base_key)}[{unpar(idx)}]"
        if res[0] == "fieldaddr":
            # _finish_field_access already consumed the PUSH HL
            return f"{self.name(res[1])}{self._fsel(res[1])}{res[2]}"
        self.i = save
        _, v = self.parse_expr()
        self.expect("push", "hl")
        uv = unpar(v)
        # computed address ptr + expr: PolyPascal has no pointer
        #   arithmetic (Error 42); the original used a byte ARRAY
        #   AT the pointer (p: ARRAY[0..maxint] OF byte AT n)
        m = re.match(r"(\w+) \+ (.+)$", uv)
        if m and self.cur_proc is not None:
            name2addr = {v: k for k, v in self.slots.items()}
            if m.group(1) in name2addr and name2addr[m.group(1)] in self.slot_types:
                self.at_aliases.setdefault(self.cur_proc.entry, set()).add(m.group(1))
                return f"at_{m.group(1)}[{m.group(2)}]"
        # a bare field value is an address operand: addr(slot^.f<off>)
        if re.fullmatch(r"\w+\^\.f\d+", uv):
            return f"addr({uv})"
        return uv

    def _parse_move_general(self, indent):
        """move(a, b, cnt): two PUSHed operands (addresses or computed
        expressions), a final expression in HL, then CALL 01DC8h."""
        save = self.i
        split = self._split_operands("01dc8h", 2)
        if split is not None:
            (s1, s2), tail_j, call_j = split
            try:
                ops = [self._render_operand_seg(s1[0], s1[1]),
                       self._render_operand_seg(s2[0], s2[1]),
                       unpar(self._render_hl_expr(tail_j, call_j - 1,
                                                  end_is_push=False))]
                self.i = call_j + 1
                if self.cur() and self.cur().op == "call" \
                        and self.cur().args == "01e2ah":
                    self.i += 1
                return [f"{indent}move({', '.join(ops)});"]
            except ValueError:
                self.i = save
        ops = [self._move_operand(), self._move_operand()]
        _, v = self.parse_expr()
        ops.append(unpar(v))
        self.expect("call", "01dc8h")
        if self.cur() and self.cur().op == "call" and self.cur().args == "01e2ah":
            self.i += 1
        return [f"{indent}move({', '.join(ops)});"]

    # ---- stack-segment operand parsing (fill / seek / computed move) ----
    # The compiler pushes an operand's final HL value before CALLing a
    # runtime helper; a POP DE/HL that returns an operand's own partial
    # value (e.g. LD HL,base; PUSH HL; LD HL,off; POP DE; ADD HL,DE)
    # pairs LIFO with its PUSH and stays INSIDE the operand segment.
    # Segments therefore end at the PUSH HL instructions that are still
    # unmatched when the CALL is reached.

    def _split_operands(self, call_target, want):
        """Split ins[self.i:CALL <call_target>] into (segs, tail_j, call_j):
        segs = want (start, end) pairs, each ending at its surviving
        PUSH HL; tail_j..call_j is the HL expression consumed in the
        register. Returns None on any shape mismatch (no CALL within 24
        instructions, jump/return/user-proc call in between, pop without
        matching push, or wrong number of surviving pushes)."""
        ins = self.ins
        call_j = None
        for j in range(self.i, min(self.i + 24, len(ins))):
            x = ins[j]
            if x.op == "call" and x.args == call_target:
                call_j = j
                break
            if x.op in ("jp", "jr", "ret") or (
                    x.op == "call" and h16(x.args) >= 0x1F01):
                return None
        if call_j is None:
            return None
        stack = []
        for j in range(self.i, call_j):
            x = ins[j]
            if x.op == "push" and x.args == "hl":
                stack.append(j)
            elif x.op == "pop" and x.args in ("de", "hl"):
                if not stack:
                    return None
                stack.pop()
        if len(stack) != want:
            return None
        segs, start = [], self.i
        for b in stack:
            segs.append((start, b))
            start = b + 1
        return segs, start, call_j

    def _hl_arg(self, x):
        if x.op != "ld" or not x.args.startswith("hl,"):
            raise ValueError(f"at {x.addr}: seg arg {x.op}")
        s = x.args[3:]
        if s.startswith("(") and s.endswith(")"):
            return self.name(h16(s[1:-1]))
        if is_imm16(s):
            v = h16(s)
            if v in self.sym:
                return self.name(v)  # record / static variable address
            if v in self.slots:
                return self.name(v)
            return str(s16(v))
        raise ValueError(f"at {x.addr}: seg arg value {s}")

    def _render_hl_expr(self, j0, j1, end_is_push=True):
        """Render ins[j0..j1] as an HL expression. Two shapes: a single
        LD HL,src, or an internal push/pop binary (LD HL,A; PUSH HL;
        LD HL,B; POP DE; [EX DE,HL; OR A;] <ADD|SBC> HL,DE) rendering
        (A + B) / (A - B); when end_is_push, j1 is the storing PUSH HL."""
        n = j1 - j0
        if n == (1 if end_is_push else 0):
            return self._hl_arg(self.ins[j0])
        a = self.ins[j0]
        if a.op != "ld" or not a.args.startswith("hl,") \
                or self.ins[j0 + 1].op != "push" \
                or self.ins[j0 + 1].args != "hl" \
                or (end_is_push and self.ins[j1].args != "hl") \
                or (end_is_push and self.ins[j1].op != "push"):
            raise ValueError(f"at {a.addr}: seg shape")
        btext = self._hl_arg(self.ins[j0 + 2])
        k = j0 + 3
        if self.ins[k].op != "pop" or self.ins[k].args != "de":
            raise ValueError(f"at {self.ins[k].addr}: seg pop")
        k += 1
        if self.ins[k].op == "ex" and self.ins[k].args == "de,hl":
            k += 1  # EX DE,HL + OR A: SBC HL,DE computes pushed-A - B
        if self.ins[k].op == "or" and self.ins[k].args == "a":
            k += 1
        if k != j1 or self.ins[k].op not in ("add", "sub", "sbc", "adc") \
                or self.ins[k].args != "hl,de":
            raise ValueError(f"at {self.ins[k].addr}: seg op tail")
        op = {"add": "+", "adc": "+", "sub": "-", "sbc": "-"}[self.ins[k].op]
        return f"({unpar(self._hl_arg(a))} {op} {unpar(btext)})"

    def _render_operand_seg(self, j0, j1):
        """One push-terminated operand as an address/value text; reuse
        the AT-alias / addr() post-processing of _move_operand."""
        uv = self._render_hl_expr(j0, j1)
        return self._finish_addr_expr(uv)

    def _finish_addr_expr(self, uv):
        # computed address ptr + expr: PolyPascal has no pointer
        #   arithmetic (Error 42); the original used a byte ARRAY
        #   AT the pointer (p: ARRAY[0..maxint] OF byte AT n)
        m = re.match(r"(\w+) \+ (.+)$", uv)
        if m and self.cur_proc is not None:
            name2addr = {v: k for k, v in self.slots.items()}
            if m.group(1) in name2addr and name2addr[m.group(1)] in self.slot_types:
                self.at_aliases.setdefault(self.cur_proc.entry, set()).add(m.group(1))
                return f"at_{m.group(1)}[{m.group(2)}]"
        # a bare field value is an address operand: addr(slot^.f<off>)
        if re.fullmatch(r"\w+\^\.f\d+", uv):
            return f"addr({uv})"
        return uv

    def _render_data_addr(self, base):
        """Immediate data address: render as a record field when base
        falls strictly inside a known record, else as the variable."""
        for slot in sorted(self.rec_vars):
            if slot < base < slot + self.rec_vars[slot]:
                return f"{self.name(slot)}{self._fsel(slot)}{base - slot}"
        return self.name(base)

    _RUNTIME_ARG_CALLS = {"01db2h", "01b69h", "01a05h"}

    def _looks_like_runtime_stmt(self, call_target, want):
        if self.ins[self.i].op != "ld" or not self.ins[self.i].args.startswith("hl,"):
            return False
        return self._split_operands(call_target, want) is not None

    def _parse_fill(self, indent):
        """fill(dest, count, ch): two pushed operands then the char in
        HL, then CALL 01DB2h (org INSTALL: fill(data.termname,332,0))."""
        split = self._split_operands("01db2h", 2)
        if split is None:
            raise ValueError("not a fill")
        (s1, s2), tail_j, call_j = split
        a = self.ins[s1[0]]
        if s1[1] == s1[0] + 1 and a.op == "ld" and is_imm16(a.args[3:]):
            dest = self._render_data_addr(h16(a.args[3:]))
        else:
            dest = self._render_operand_seg(s1[0], s1[1])
        count = self._render_hl_expr(s2[0], s2[1])
        ch_ins = self.ins[tail_j]
        if ch_ins.op != "ld" or not is_imm16(ch_ins.args[3:]):
            raise ValueError(f"at {ch_ins.addr}: fill char")
        n = s16(h16(ch_ins.args[3:]))
        ch = "0" if n == 0 else (_char_literal(n)
                                 if 32 <= n <= 126 and n != 39 else str(n))
        self.i = call_j + 1
        if self.cur() and self.cur().op == "call" and self.cur().args == "01e2ah":
            self.i += 1
        return [f"{indent}fill({dest}, {unpar(count)}, {ch});"]

    def _parse_seek(self, indent, call_target):
        """seek(f, idx): f address pushed (stack), index expression in
        HL, then CALL 01A05h/01B69h (org: seek(tf,c-1), seek(cf,0))."""
        split = self._split_operands(call_target, 1)
        if split is None:
            raise ValueError("not a seek")
        (s1,), tail_j, call_j = split
        a = self.ins[s1[0]]
        if a.op == "ld" and a.args.startswith("hl,(") \
                and a.args.endswith(")"):
            fslot = h16(a.args[4:-1])
        elif a.op == "ld" and is_imm16(a.args[3:]):
            fslot = h16(a.args[3:])
        else:
            raise ValueError(f"at {a.addr}: seek file operand")
        self.file_slots.add(fslot)
        idx = self._render_hl_expr(tail_j, call_j - 1, end_is_push=False)
        self.i = call_j + 1
        if self.cur() and self.cur().op == "call" and self.cur().args == "01e2ah":
            self.i += 1
        return [f"{indent}seek({self.name(fslot)}, {unpar(idx)});"]

    def parse_statement(self, ends, indent, stop_backjump, for_tail):
        ins = self.cur()
        if ins.op == "call" and is_imm16(ins.args) \
                and h16(ins.args) in self.procs \
                and self.procs[h16(ins.args)].size is not None \
                and not self.procs[h16(ins.args)].params:
            # bare call to a parameterless procedure (e.g. help3);
            #   PPAS takes no parens for parameterless procedures
            self.i += 1
            return [f"{indent}"
                    f"{self.sym.get(h16(ins.args), f'proc_{h16(ins.args):04X}')};"]
        if ins.op == "push" and ins.args == "de" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args == "a,l" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("(") \
                and self.cur(2).args.endswith("),a"):
            # CASE range guard: DE (the bound) is preserved and the
            #   test value is re-stored to its own slot -- a no-op
            self.i += 3
            return []
        if ins.op == "ld" and ins.args.startswith("hl,") \
                and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("de,") \
                and is_imm16(self.cur(1).args[3:]) \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("bc,") \
                and self.cur(3) and self.cur(3).op == "ldir":
            # plain record assignment compiled as LDIR: LD HL,src;
            #   LD DE,dst; LD BC,size; LDIR
            dst = h16(self.cur(1).args[3:]); src = h16(ins.args[3:])
            sz = h16(self.cur(2).args[3:])
            self.rec_vars[src] = sz; self.rec_vars[dst] = sz
            self.i += 4
            return [f"{indent}{self.name(dst)} := {self.name(src)};"]
        if self._is_real_start():
            start = ins.addr
            res = self.parse_real_expr()
            if res[0] == "cond":
                jp = self._cond_jp()
                return self._finish_condition(
                    jp, start, f"{unpar(res[1])} {res[2]} {unpar(res[3])}",
                    ends, indent, stop_backjump, for_tail)
            left = res[1]
            if self.cur() and self.cur().op == "call" \
                    and self.cur().args == "014dch":
                # preloaded real write argument (computed before the
                #   CALL 014DCh prologue, e.g. writeln(ifree-freemem:0:0,...))
                return self.parse_write(indent, preloaded_real=left)
            if self.cur() and self.cur().op == "exx":
                self.i += 1
            addr_ins = self.expect("ld")
            self.expect("call", "00610h")
            if addr_ins.args.startswith("hl,("):
                # store through a VAR pointer: LD HL,(slot); CALL 00610h
                slot = h16(addr_ins.args[4:-1])
                self.var_slots.add(slot)
                self.reals.add(slot)
                return [f"{indent}{self.name(slot)} := {unpar(left)};"]
            if not addr_ins.args.startswith("hl,") or not is_imm16(addr_ins.args[3:]):
                raise ValueError(f"at {addr_ins.addr}: expected real store addr, "
                                 f"got {addr_ins.args}")
            slot = h16(addr_ins.args[3:])
            self.reals.add(slot)
            if self.cur_proc is not None and self.cur_proc.result_slot == slot:
                return [f"{indent}{self.sym.get(self.cur_proc.entry, f'proc_{self.cur_proc.entry:04X}')} "
                        f":= {unpar(left)};"]
            return [f"{indent}{self.name(slot)} := {unpar(left)};"]
        if ins.op == "ld" and ins.args.startswith("hl,") and self.cur(1) \
                and self.cur(1).op == "push" \
                and self.cur(1).args == "hl" \
                and self._is_array_address() \
                and self.cur(7) and self.cur(7).op == "push" \
                and self.cur(7).args == "hl" \
                and self.cur(8) and self.cur(8).op == "call" \
                and self.cur(8).args == "005c0h":
            # IN literal set: <array char load>; PUSH HL; CALL 005C0h;
            #   LD HL,val; CALL 005D0h; ...; CALL 01390h; [NOT flip]
            base = h16(ins.args[3:])
            self.i += 2
            kind, addr = self._finish_array_address(base)
            if kind == "addr":
                test = self._array_load(*addr)
            else:
                test = addr
            self.i += 2  # PUSH HL; CALL 005C0h
            elems = []
            while self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("hl,") \
                    and is_imm16(self.cur().args[3:]) \
                    and self.cur(1) and self.cur(1).op == "call" \
                    and self.cur(1).args == "005d0h":
                elems.append(_in_elem(h16(self.cur().args[3:])))
                self.i += 2
            self.expect("call", "01390h")
            cond = f"{test} IN [{', '.join(elems)}]"
            if self.cur() and self.cur().args == "a,l" \
                    and self.cur(1) and self.cur(1).op == "xor" \
                    and self.cur(1).args == "001h" \
                    and self.cur(2) and self.cur(2).op == "ld" \
                    and self.cur(2).args == "l,a":
                self.i += 3
                cond = f"NOT {cond}"
            jp = self._cond_jp()
            return self._finish_condition(jp, ins.addr, cond, ends, indent,
                                          stop_backjump, for_tail)
        if ins.op == "ld" and ins.args.startswith("hl,(") and self.cur(1) \
                and self.cur(1).op == "ld" and self.cur(1).args == "h,000h" \
                and self.cur(2) and self.cur(2).op == "push" \
                and self.cur(3) and self.cur(3).op == "ld" \
                and self.cur(3).args.startswith("hl,") \
                and is_imm16(self.cur(3).args[3:]) \
                and self.cur(4) and self.cur(4).op == "ld" \
                and self.cur(4).args.startswith("bc,") \
                and self.cur(5) and self.cur(5).op == "call" \
                and self.cur(5).args == "0059ch" \
                and self.cur(6) and self.cur(6).op == "call" \
                and self.cur(6).args == "01390h":
            # IN test against a prebuilt CONST set stored in the code
            # stream: LD HL,(slot); LD H,0; PUSH HL; LD HL,setaddr;
            #   LD BC,(B=start byte, C=count); CALL 0059Ch;
            #   CALL 01390h; [NOT flip]; BIT 0,L; JP Z
            # Set bytes are the C bytes starting at conceptual bitmap
            # byte B: value = (B+i)*8+j for byte i, bit j.
            # (Verified: AE08 bytes ff 03 fe ff ff 87 with B=6, C=6
            #  decode to '0'..'9','A'..'Z','_'.)
            name = self.name(h16(ins.args[4:-1]))
            set_addr = h16(self.cur(3).args[3:])
            bc = h16(self.cur(4).args[3:])
            self.i += 7
            if set_addr >= self.base + len(self.raw):
                # SET parameter stored in the work area (select's okch):
                #   no bitmap to decode; the param name is the set
                cond = f"{name} IN {self.name(set_addr)}"
                if self.cur() and self.cur().args == "a,l" \
                        and self.cur(1) and self.cur(1).op == "xor" \
                        and self.cur(1).args == "001h" \
                        and self.cur(2) and self.cur(2).op == "ld" \
                        and self.cur(2).args == "l,a":
                    self.i += 3
                    cond = f"NOT {cond}"
                jp = self._cond_jp()
                return self._finish_condition(jp, ins.addr, cond, ends,
                                              indent, stop_backjump,
                                              for_tail)
            start_byte, count = bc >> 8, bc & 0xFF
            off = set_addr - self.base
            vals = []
            for k in range(count):
                b = self.raw[off + k]
                for bit in range(8):
                    if b >> bit & 1:
                        vals.append((start_byte + k) * 8 + bit)
            ranges = []
            for v in vals:
                if ranges and ranges[-1][1] == v - 1:
                    ranges[-1][1] = v
                else:
                    ranges.append([v, v])
            elems = [_in_elem(lo) if lo == hi else f"{_in_elem(lo)}..{_in_elem(hi)}"
                     for lo, hi in ranges]
            # the set is a named CONST in the source: emit it once
            # in the owning procedure and reference it by name
            sname = f"s_{set_addr:04X}"
            self.const_sets[set_addr] = (vals[0], vals[-1], ", ".join(elems))
            if self.cur_proc:
                self.const_set_owner.setdefault(set_addr, self.cur_proc.entry)
            cond = f"{name} IN {sname}"
            if self.cur() and self.cur().args == "a,l":
                self.i += 1
                self.expect("xor", "001h"); self.expect("ld", "l,a")
                cond = f"NOT({cond})"
            jp = self._cond_jp()
            return self._finish_condition(jp, ins.addr, cond, ends, indent,
                                          stop_backjump, for_tail)
        if ins.op == "ld" and ins.args.startswith("hl,(") and self.cur(1) \
                and self.cur(1).op == "ld" and self.cur(1).args == "h,000h" \
                and self.cur(2) and self.cur(2).op == "push" \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "005c0h":
            # IN test: LD HL,(slot); LD H,0; PUSH HL; CALL 005C0h;
            #   elements: LD HL,lo; PUSH HL; LD HL,hi; CALL 005DAh (range)
            #              LD HL,imm; CALL 005D0h (single)
            #   CALL 01390h; [NOT: LD A,L; XOR 001h; LD L,A];
            #   BIT 0,L; JP Z
            name = self.name(h16(ins.args[4:-1])); self.i += 4
            elems = []
            while True:
                ld = self.expect("ld")
                if not ld.args.startswith("hl,") or not is_imm16(ld.args[3:]):
                    raise ValueError(f"at {ld.addr}: bad IN element {ld.args}")
                if self.cur() and self.cur().op == "push":
                    self.i += 1
                    hi = self.expect("ld")
                    if hi.args.startswith("hl,(") \
                            and self.cur() and self.cur().op == "ld" \
                            and self.cur().args == "h,000h":
                        self.i += 1  # byte slot widening before 005DAh
                        hi_txt = self.chr_of(h16(hi.args[4:-1]))
                    else:
                        hi_txt = _in_elem(h16(hi.args[3:]))
                    self.expect("call", "005dah")
                    elems.append(f"{_in_elem(h16(ld.args[3:]))}..{hi_txt}")
                else:
                    self.expect("call", "005d0h")
                    elems.append(_in_elem(h16(ld.args[3:])))
                if self.cur() and self.cur().op == "call" and self.cur().args == "01390h":
                    self.i += 1
                    break
            cond = f"{name} IN [{', '.join(elems)}]"
            if self.cur() and self.cur().args == "a,l":
                self.i += 1
                self.expect("xor", "001h"); self.expect("ld", "l,a")
                cond = f"NOT({cond})"
            jp = self._cond_jp()
            return self._finish_condition(jp, start_addr := ins.addr, cond,
                                          ends, indent, stop_backjump, for_tail)
        if ins.op == "call" and h16(ins.args) in self.procs:
            p = self.procs[h16(ins.args)]
            if p.result_slot is None and not p.params:
                self.i += 1
                return [f"{indent}{self.sym.get(p.entry, f'proc_{p.entry:04X}')};"]
        if ins.op == "ld" and ins.args.startswith("hl,(") \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args == "h,000h" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args == "h,l" \
                and self.cur(3) and self.cur(3).op == "ld" \
                and self.cur(3).args == "l,001h" \
                and self.cur(4) and self.cur(4).op == "push" \
                and self.cur(5) and self.cur(5).op == "call" \
                and h16(self.cur(5).args) in self.procs \
                and self.procs[h16(self.cur(5).args)].result_slot is not None:
            # char-pair function argument: <char>; LD H,L; LD L,1;
            #   PUSH HL; CALL <fn>; then a width tail (writeln),
            #   CALL 008DFh (len), or a value-store tail
            slot = h16(ins.args[4:-1]); self.i += 5
            call = self.expect("call")
            fname = self.sym.get(self.procs[h16(call.args)].entry,
                                 f"proc_{self.procs[h16(call.args)].entry:04X}")
            call_expr = f"{fname}({self.chr_of(slot)})"
            if self.cur() and self.cur().op == "ld" \
                    and self.cur(1) and self.cur(1).op == "call" \
                    and self.cur(1).args == "017dah":
                width = s16(h16(self.cur().args[3:])); self.i += 2
                return [f"{indent}writeln({call_expr}:{width});"]
            if self.cur() and self.cur().op == "call" \
                    and self.cur().args == "008dfh":
                self.i += 1
                left = f"len({call_expr})"
                if self.cur() and self.cur().op == "push" \
                        and self.cur().args == "hl":
                    self.i += 1
                    _, left = self._binary_tail(left)
                dst = self.expect("ld")
                dslot = h16(dst.args[1:dst.args.index(")")])
                return [f"{indent}{self.name(dslot)} := {unpar(left)};"]
            raise ValueError(f"at {self.cur().addr}: char-pair fn tail "
                             f"{self.cur().op} {self.cur().args}")
        if ins.op == "ld" and ins.args.startswith("hl,(") \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args == "h,000h" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args == "h,l" \
                and self.cur(3) and self.cur(3).op == "ld" \
                and self.cur(3).args == "l,001h" \
                and self.cur(4) and self.cur(4).op == "push" \
                and self.cur(5) and self.cur(5).op == "ld" \
                and self.cur(5).args.startswith("b,"):
            # single-char string assignment: <char>; LD H,L; LD L,1;
            #   PUSH HL; LD B,maxlen; LD HL,dst; CALL 00621h
            slot = h16(ins.args[4:-1]); self.i += 5
            maxlen = h16(self.cur().args[2:])
            dst = h16(self.cur(1).args[3:]); self.i += 3
            self.str_ptrs.add(dst)
            self.str_lens.setdefault(dst, maxlen)
            return [f"{indent}{self.name(dst)} := {self.chr_of(slot)};"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "push" \
                and self.cur(1).args == "hl" \
                and not (self.cur(2) and self.cur(2).op == "ld"
                         and self.cur(3) and self.cur(3).op == "call"
                         and self.cur(3).args == "00579h") \
                and any(x.op == "call" and x.args == "009deh"
                        for x in self.ins[self.i:self.i + 20]):
            # string built from char pairs:
            #   LD HL,code; PUSH HL; then per term: <char>;
            #   LD H,L; LD L,1; PUSH HL; CALL 009DEh/00879h
            #   (first term is the bare PUSHed literal; the last
            #   term's CALL is 00879h, earlier ones 009DEh)
            terms = [_char_literal(h16(ins.args[3:]))]
            self.i += 2
            while True:
                pair_done = False
                if self.cur() and self.cur().op == "ld" \
                        and self.cur().args.startswith("hl,") \
                        and is_imm16(self.cur().args[3:]):
                    terms.append(_char_literal(h16(self.cur().args[3:])))
                    self.i += 1
                else:
                    kind, a = self.parse_primary()
                    if kind == "addr":
                        a = self._array_load(*a)
                    # parse_primary's char-pair branch already consumed
                    #   LD H,L; LD L,1; PUSH HL
                    if self.cur() and self.cur().op == "call" \
                            and self.cur().args in ("009deh", "00879h"):
                        pair_done = True
                    if self.cur() and self.cur().op == "ld" \
                            and self.cur().args == "h,000h":
                        self.i += 1
                    while self.cur() and self.cur().op == "push" \
                            and self.cur().args == "hl":
                        save = self.i
                        self.i += 1
                        try:
                            _, a = self._binary_tail(a)
                        except ValueError:
                            self.i = save
                            break
                    # char-pair term: chr_of already wrapped integer
                    #   slots, and a char variable concatenates bare
                    _a = unpar(a)
                    if _a.startswith("chr(") \
                            or _a in {self.name(x) for x in self.char_slots}:
                        terms.append(_a)
                    else:
                        terms.append(f"chr({_a})")
                if not pair_done:
                    self.expect("ld", "h,l")
                    self.expect("ld", "l,001h")
                    self.expect("push", "hl")
                call = self.expect("call")
                if call.args == "00879h":
                    break
                if call.args != "009deh":
                    raise ValueError(f"at {call.addr}: char-pair call {call.args}")
                # flush: CALL 00879h follows each 009DEh; the last
                #   pair's flush is the terminator, detected by the
                #   next instruction not starting another pair
                if self.cur() and self.cur().op == "call" \
                        and self.cur().args == "00879h":
                    self.i += 1
                    nxt = self.cur()
                    if not ((nxt and nxt.op == "ld"
                             and nxt.args.startswith("hl,")
                             and is_imm16(nxt.args[3:])
                             and self.cur(1) and self.cur(1).op == "ld"
                             and self.cur(1).args == "h,l")
                            or (nxt and nxt.op == "ld"
                                and nxt.args.startswith("hl,(")
                                and self.cur(1) and self.cur(1).op == "ld"
                                and self.cur(1).args == "h,000h"
                                and self.cur(2) and self.cur(2).op == "ld"
                                and self.cur(2).args == "h,l")):
                        break
            expr = " + ".join(terms)
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("b,"):
                maxlen = h16(self.cur().args[2:])
                dst = h16(self.cur(1).args[3:]); self.i += 3
                self.str_ptrs.add(dst)
                self.str_lens.setdefault(dst, maxlen)
                return [f"{indent}{self.name(dst)} := {expr};"]
            raise ValueError(f"at {self.cur().addr}: char-pair string tail")
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "push" \
                and self.cur(1).args == "hl" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,") \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "00579h" \
                and self.cur(4) and self.cur(4).op == "ld" \
                and self.cur(5) and self.cur(5).op == "push":
            # concat with a char-literal first term:
            #   LD HL,code; PUSH HL; LD HL,addr; CALL 00579h;
            #   <copy(...)>; CALL 009DEh (concat); CALL 00879h
            first = _char_literal(h16(ins.args[3:]))
            src = h16(self.cur(2).args[4:-1]) if self.cur(2).args.startswith("hl,(") \
                else h16(self.cur(2).args[3:])
            self.str_ptrs.add(src)
            self.i += 4
            st = self.expect("ld")
            self.expect("push", "hl")
            kind, count = self.parse_expr()
            self.expect("call", "008a7h")
            self.expect("call", "009deh")
            self.expect("call", "00879h")
            start = self.name(h16(st.args[4:-1])) if st.args.startswith("hl,(") \
                else str(s16(h16(st.args[3:])))
            expr = f"({first} + copy({self.name(src)}, {start}, {unpar(count)}))"
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("b,"):
                maxlen = h16(self.cur().args[2:])
                dst = h16(self.cur(1).args[3:]); self.i += 3
                self.str_ptrs.add(dst)
                self.str_lens.setdefault(dst, maxlen)
                return [f"{indent}{self.name(dst)} := {expr};"]
            d = self.expect("ld")
            self.expect("push", "hl")
            e = self.expect("ld")
            self.expect("call", "01d57h") if self.cur().args == "01d57h" \
                else self.expect("call", "01d58h")
            return [f"{indent}val({expr}, "
                    f"{self.name(h16(d.args[3:]))}, {self.name(h16(e.args[3:]))});"]
        if ins.op == "ld" and ins.args.startswith("hl,") and self.cur(1) \
                and self.cur(1).op == "call" and self.cur(1).args == "00579h" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(3) and self.cur(3).op == "push" \
                and self.cur(4) and self.cur(4).op == "ld":
            # copy(<str>, start, count) consumed by CALL 008A7h:
            #   val(...) tail or a function-result store
            #   (LD B,maxlen; LD HL,dst; CALL 00621h)
            ins_idx = self.i
            src = h16(ins.args[4:-1]) if ins.args.startswith("hl,(") \
                else h16(ins.args[3:]); self.i += 2
            self.str_ptrs.add(src)
            st = self.expect("ld")
            self.expect("push", "hl")
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("hl,(") \
                    and self.cur(1) and self.cur(1).op == "pop" \
                    and self.cur(1).args == "de":
                # array index load, not a copy count: string expression
                #   (s := s + hex(ord(seq[i]), 2) + ' ')
                self.i = ins_idx
                return self._parse_str_expr(indent)
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("hl,(") \
                    and self.cur(1) and self.cur(1).op in ("dec", "inc"):
                # array address operand (stdkey[i-1]): string
                #   comparison, left operand via current string
                self.i = ins_idx
                left = self.name(h16(ins.args[3:])); self.i += 2
                k2r, right = self.parse_primary()
                if k2r != "addr":
                    raise ValueError(f"at {self.cur().addr}: expected "
                                     f"array address, got {k2r}")
                right = self._render_addr(right)
                self.expect("call", "00579h")
                cmp_ins = self.expect("call")
                jp = self._cond_jp()
                return self._finish_condition(
                    jp, ins.addr, f"{left} {STR_CMPS[h16(cmp_ins.args)]} {right}",
                    ends, indent, stop_backjump, for_tail)
            kind, count = self.parse_expr()
            if self.cur() and self.cur().op == "call" \
                    and self.cur().args != "008a7h":
                # not a copy count: string-first-arg call (val(s,n,p))
                self.i = ins_idx
                return self._parse_str_expr(indent)
            self.expect("call", "008a7h")
            if st.args.startswith("hl,("):
                start = self.name(h16(st.args[4:-1]))
            else:
                start = str(s16(h16(st.args[3:])))
            copy_expr = f"copy({self.name(src)}, {start}, {count})"
            # comparison form: copy(...) <op> arr[idx] (second operand via
            # array address + CALL 00579h, then a string comparison call)
            if self.cur().op == "ld" and self.cur().args.startswith("hl,") \
                    and self.cur(1) and self.cur(1).op == "push" \
                    and self._is_array_address():
                base = h16(self.cur().args[3:])
                self.i += 2
                kind2, addr = self._finish_array_address(base)
                self.expect("call", "00579h")
                self.const_str_arrays[addr[0]] = addr[3]
                self.const_index_expr.setdefault(addr[0], set()).add(str(addr[1]).strip("()"))
                if self.cur_proc:
                    self.const_owner.setdefault(addr[0], self.cur_proc.entry)
                cmp_ins = self.expect("call")
                jp = self._cond_jp()
                return self._finish_condition(
                    jp, ins.addr,
                    f"{copy_expr} {STR_CMPS[h16(cmp_ins.args)]} "
                    f"{self.arr_name(addr[0])}[{unpar(addr[1])}]",
                    ends, indent, stop_backjump, for_tail)
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("b,"):
                maxlen = h16(self.cur().args[2:])
                dst = h16(self.cur(1).args[3:]); self.i += 3
                self.str_ptrs.add(dst)
                self.str_lens.setdefault(dst, maxlen)
                return [f"{indent}{self.name(dst)} := {copy_expr};"]
            d = self.expect("ld")
            self.expect("push", "hl")
            e = self.expect("ld")
            self.expect("call", "01d57h")
            return [f"{indent}val({copy_expr}, "
                    f"{self.name(h16(d.args[3:]))}, {self.name(h16(e.args[3:]))});"]
        _case_preloaded = ins.op == "ld" and ins.args.startswith("de,") \
                and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "or" \
                and self.cur(1).args == "a" \
                and self.cur(2) and self.cur(2).op == "sbc" \
                and self.cur(2).args == "hl,de" \
                and self.cur(3) and self.cur(3).op == "jp"
        # integer CASE: LD HL,(slot); LD DE,v; OR A; SBC HL,DE;
        #   JP NZ,<restore> -- same test shape as IF <> v, but a
        #   CASE chain restores HL (ADD HL,DE) at the JP target
        #   before the next test, an IF target does not
        _tgt = h16(self.cur(4).args[3:]) if self.cur(4) \
            and self.cur(4).op == "jp" and self.cur(4).args.startswith("nz,") \
            and len(self.cur(4).args) > 3 else None
        _tgt_ins = next((k for k in self.ins if k.addr == _tgt), None) \
            if _tgt is not None else None
        _case_int = ins.op == "ld" and ins.args.startswith("hl,(") \
            and self.cur(1) and self.cur(1).op == "ld" \
            and self.cur(1).args.startswith("de,") \
            and is_imm16(self.cur(1).args[3:]) \
            and self.cur(2) and self.cur(2).op == "or" \
            and self.cur(2).args == "a" \
            and self.cur(3) and self.cur(3).op == "sbc" \
            and self.cur(3).args == "hl,de" \
            and _tgt_ins is not None and _tgt_ins.op == "add" \
            and _tgt_ins.args == "hl,de"
        if _case_preloaded or _case_int or (ins.op == "ld" and ins.args.startswith("hl,(") and self.cur(1) \
                and self.cur(1).op == "ld" and self.cur(1).args == "h,000h" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("de,") and is_imm16(self.cur(2).args[3:]) \
                and ((self.cur(3) and self.cur(3).op == "or" \
                      and self.cur(4) and self.cur(4).op == "sbc" \
                      and self.cur(5) and self.cur(5).op == "jp" \
                      and self.cur(5).args.startswith("nz,")) \
                     or (self.cur(3) and self.cur(3).op == "ld" \
                         and self.cur(3).args.startswith("bc,") \
                         and is_imm16(self.cur(3).args[3:]) \
                         and self.cur(4) and self.cur(4).op == "or" \
                         and self.cur(5) and self.cur(5).op == "sbc" \
                         and self.cur(6) and self.cur(6).op == "or" \
                         and self.cur(7) and self.cur(7).op == "sbc" \
                         and self.cur(8) and self.cur(8).op == "jp" \
                         and (self.cur(8).args.startswith("c,")
                              or self.cur(8).args.startswith("nc,"))))):
            # CASE: subtractive chain. Single step: LD DE,v; OR A;
            #   SBC HL,DE; JP NZ,next; <body fall-through>; JP end;
            #   ADD HL,DE (restore). Range step: LD DE,lo; LD BC,hi-lo+1;
            #   OR A; SBC HL,DE; OR A; SBC HL,BC; JP C/nc,<body out-of-line>;
            #   ADD HL,DE; ADD HL,BC (restore). A single step may fall
            #   through into a range step's body (shared body, parsed once).
            #   Deltas are absolute label values (verified: simexpr
            #   42 then 47; getsymbol range 0x41 with BC=0x1A = 26).
            if _case_preloaded:
                # value load consumed by the IF guard; recover slot
                #   from the nearest preceding LD HL,(slot)
                slot = None
                for k in range(self.i - 1, max(0, self.i - 300), -1):
                    if self.ins[k].op == "ld" \
                            and self.ins[k].args.startswith("hl,(") \
                            and k + 4 < len(self.ins) \
                            and self.ins[k + 1].op == "ld" \
                            and self.ins[k + 1].args.startswith("de,") \
                            and self.ins[k + 2].op == "or" \
                            and self.ins[k + 3].op == "sbc" \
                            and self.ins[k + 4].op == "jp":
                        slot = h16(self.ins[k].args[4:-1])
                        break
                    # range form: LD DE,lo; LD BC,n; OR A; SBC HL,DE;
                    #   OR A; SBC HL,BC; JP
                    if self.ins[k].op == "ld" \
                            and self.ins[k].args.startswith("hl,(") \
                            and k + 7 < len(self.ins) \
                            and self.ins[k + 1].op == "ld" \
                            and self.ins[k + 1].args.startswith("de,") \
                            and self.ins[k + 2].op == "ld" \
                            and self.ins[k + 2].args.startswith("bc,") \
                            and self.ins[k + 3].op == "or" \
                            and self.ins[k + 4].op == "sbc" \
                            and self.ins[k + 5].op == "or" \
                            and self.ins[k + 6].op == "sbc" \
                            and self.ins[k + 7].op == "jp":
                        slot = h16(self.ins[k].args[4:-1])
                        break
                    # widened load: LD HL,(slot); LD H,0; LD DE,...;
                    #   (LD BC,...); OR A; SBC HL,DE; ...; JP
                    if self.ins[k].op == "ld" \
                            and self.ins[k].args.startswith("hl,(") \
                            and k + 5 < len(self.ins) \
                            and self.ins[k + 1].op == "ld" \
                            and self.ins[k + 1].args == "h,000h" \
                            and self.ins[k + 2].op == "ld" \
                            and self.ins[k + 2].args.startswith("de,"):
                        rest = self.ins[k + 3:]
                        if rest[0].op == "or" and rest[1].op == "sbc" \
                                and rest[2].op == "jp":
                            slot = h16(self.ins[k].args[4:-1])
                            break
                        if rest[0].op == "ld" and rest[0].args.startswith("bc,") \
                                and rest[1].op == "or" and rest[2].op == "sbc" \
                                and rest[3].op == "or" and rest[4].op == "sbc" \
                                and rest[5].op == "jp":
                            slot = h16(self.ins[k].args[4:-1])
                            break
                if slot is None:
                    raise ValueError(f"at {ins.addr}: CASE without value load")
                is_char_case = 0x20 <= h16(ins.args[3:]) <= 0x7E
            else:
                slot = h16(ins.args[4:-1])
                self.i += 1 if _case_int else 2  # load[, LD H,0]
                # char CASEs start with a printable constant; enum CASEs at 0
                is_char_case = 0x20 <= h16(self.cur().args[3:]) <= 0x7E
            if not is_char_case:
                self.enum_vars.add(slot)
                self.enum_var_names.add(self.name(slot))
            else:
                # LD H,0 widening: selector is a char/byte value
                #   (keystr's ch param, else typed boolean)
                self.char_slots.add(slot)
            steps = []  # (label, body) in test order
            pending = {}  # range body address -> [step indexes] sharing the body
            end_t = None
            last_nz_t = None

            def parse_test():
                nonlocal end_t, last_nz_t
                d = self.expect("ld")  # LD DE,<lo or value>
                v = h16(d.args[3:])
                if self.cur() and self.cur().op == "ld" \
                        and self.cur().args.startswith("bc,"):
                    # range: JP C jumps to the out-of-line body
                    n = h16(self.cur().args[3:])
                    self.i += 1
                    self.expect("or", "a"); self.expect("sbc", "hl,de")
                    self.expect("or", "a"); self.expect("sbc", "hl,bc")
                    jp = self.expect("jp")
                    if is_char_case:
                        label = f"{_case_char_literal(v)}..{_case_char_literal(v + n - 1)}"
                    else:
                        en = _enum_type_name(self)
                        label = f"{_enum_member(v, en)}..{_enum_member(v + n - 1, en)}"
                    _t = h16(jp.args.split(",", 1)[1])
                    pending.setdefault(_t, []).append(len(steps))
                    steps.append((label, None))
                    if jp.args.startswith("nc,") and self.cur() \
                            and self.cur().addr != _t \
                            and not (self.cur().op == "add"
                                     and self.cur().args == "hl,de"):
                        # out-of-range jump skips an inline body: the
                        #   body falls through at cur and is shared
                        #   with any JP C step targeting it (keystr
                        #   32..126 JP C + 128..255 JP NC, one body)
                        pending.setdefault(self.cur().addr, []).append(len(steps) - 1)
                    # restore only when the next test follows in-line;
                    #   a fall-through body (pending target) has none
                    if self.cur() and self.cur().op == "add" \
                            and self.cur().args == "hl,de":
                        self.expect("add", "hl,de")
                        self.expect("add", "hl,bc")
                    return
                self.expect("or", "a"); self.expect("sbc", "hl,de")
                jp = self.expect("jp")
                last_nz_t = h16(jp.args[3:])
                if is_char_case:
                    label = _case_char_literal(v)
                else:
                    label = _enum_member(v, _enum_type_name(self))
                # last case may fall through to the end target (no JP)
                be = ends | {end_t} if end_t is not None else ends
                if self.cur() and self.cur().addr in pending:
                    # fall-through into a range step's body: parse once.
                    #   The pending target is the HL restore
                    #   (ADD HL,DE; ADD HL,BC) preceding the body
                    idxs = pending.pop(self.cur().addr)
                    while self.cur() and self.cur().op == "add" \
                            and self.cur().args in ("hl,de", "hl,bc"):
                        self.i += 1
                    if self.cur() and self.cur().op == "ld" \
                            and self.cur().args.startswith("de,") \
                            and self.cur(1) and self.cur(1).op == "or" \
                            and self.cur(1).args == "a":
                        # restore precedes the next test, not a body
                        steps.append((label, None))
                    else:
                        body, stopped = self.parse_block(
                            be, indent + "  ", stop_uncond=True)
                        if stopped:
                            end_t = h16(self.cur().args)
                            self.i += 1
                        for j in idxs:
                            steps[j] = (steps[j][0], body)
                        steps.append((label, body))
                elif self.cur() and self.cur().op == "ld" \
                        and self.cur().args.startswith("de,") \
                        and self.cur(1) and self.cur(1).op == "or" \
                        and self.cur(1).args == "a":
                    # next CASE test follows in-line, no body here
                    steps.append((label, None))
                else:
                    body, stopped = self.parse_block(
                        be, indent + "  ", stop_uncond=True)
                    if stopped:
                        end_t = h16(self.cur().args)
                        self.i += 1
                    steps.append((label, body))

            parse_test()
            while True:
                if self.cur() and self.cur().addr in pending:
                    # reached a range body placed after later tests
                    #   (target is the HL restore, skipped first)
                    idxs = pending.pop(self.cur().addr)
                    while self.cur() and self.cur().op == "add" \
                            and self.cur().args in ("hl,de", "hl,bc"):
                        self.i += 1
                    if self.cur() and self.cur().op == "ld" \
                            and self.cur().args.startswith("de,") \
                            and self.cur(1) and self.cur(1).op == "or" \
                            and self.cur(1).args == "a":
                        # restore precedes the next test, not a body
                        parse_test()
                        continue
                    be = ends | {end_t} if end_t is not None else ends
                    body, stopped = self.parse_block(
                        be, indent + "  ", stop_uncond=True)
                    if stopped:
                        end_t = h16(self.cur().args)
                        self.i += 1
                    for j in idxs:
                        steps[j] = (steps[j][0], body)
                    continue
                if self.cur() and self.cur().op == "add" \
                        and self.cur().args == "hl,de":
                    # restore HL after a single-step body, next step
                    self.i += 1
                    parse_test()
                    continue
                if self.cur() and self.cur().op == "ld" \
                        and self.cur().args.startswith("de,"):
                    parse_test()
                    continue
                break
            lines = [f"{indent}CASE {self.name(slot)} OF"]
            # consecutive steps sharing one parsed body object are
            # one label line with several values ('A'..'Z','_')
            grouped = []
            for label, body in steps:
                if grouped and grouped[-1][1] is body and body is not None:
                    grouped[-1][0].append(label)
                else:
                    grouped.append(([label], body))
            for labels, body in grouped:
                lines.append(f"{indent + '  '}{','.join(labels)}:")
                # a label takes one statement; wrap multi-statement
                # bodies (e.g. '{': REPEAT...; nextch;)
                stmts = [l for l in body or []
                         if l.startswith(indent + "  ") and l.rstrip().endswith(";")
                         and not l.strip().startswith("END;")]
                if len(stmts) > 1:
                    lines.append(f"{indent + '  '}BEGIN")
                    lines.extend(body)
                    lines.append(f"{indent + '  '}END;")
                else:
                    lines.extend(body or [])
            if last_nz_t is not None and end_t is not None \
                    and last_nz_t != end_t:
                # OTHERWISE: at the last step's JP NZ target, past an
                # optional JP end_t trampoline (verified: getsymbol
                # AFC3 JP AFC9, otherwise body at AFC6)
                if self.cur() and self.cur().op == "jp" \
                        and not self.cur().args.startswith(
                            ("z,", "nz,", "c,", "nc,")) \
                        and h16(self.cur().args) == end_t:
                    self.i += 1
                if self.cur() and self.cur().addr == last_nz_t:
                    lines.append(f"{indent + '  '}OTHERWISE")
                    body, _ = self.parse_block(ends, indent + "  ")
                    lines.extend(body)
            lines.append(f"{indent}END;")
            return lines
        if ins.op == "call" and ins.args == "014dch":
            return self.parse_write(indent)
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "push" \
                and self.cur(1).args == "hl" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and (self.cur(2).args.startswith("hl,(")
                     or (self.cur(2).args.startswith("hl,")
                         and is_imm16(self.cur(2).args[3:]))) \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "01de1h":
            # gotoxy(x, y): y pushed first, x left in HL
            y = s16(h16(ins.args[3:]))
            if self.cur(2).args.startswith("hl,("):
                x = self.name(h16(self.cur(2).args[4:-1]))
            else:
                x = str(s16(h16(self.cur(2).args[3:])))
            self.i += 4
            return [f"{indent}gotoxy({x}, {y});"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "00579h" \
                and self.cur(2) and self.cur(2).op == "call" \
                and self.cur(2).args == "014dch":
            # string variable as first write arg (current string set
            #   before the write prologue); an address in the code
            #   area (< 0x8000) is an embedded literal, not a slot
            slot = h16(ins.args[3:]); self.i += 2
            if slot < 0x8000 and 0 <= slot - self.base < len(self.raw):
                off = slot - self.base
                n = self.raw[off]
                text = self.raw[off + 1:off + 1 + n].decode("latin-1")
                return self.parse_write(indent, pre_str_text="'" + text + "'")
            return self.parse_write(indent, pre_str_slot=slot)
        if ins.op == "ld" and ins.args.startswith("hl,") and self.cur(1) \
                and self.cur(1).op == "call" and self.cur(1).args == "014dch":
            return self.parse_write(indent, preloaded=True)
        if ins.op == "ld" and ins.args.startswith("hl,(") and self.cur(1) \
                and self.cur(1).op == "ld" and self.cur(1).args == "h,000h" \
                and self.cur(2) and self.cur(2).op == "call" \
                and self.cur(2).args == "014dch":
            # char variable as first write arg: LD HL,(slot); LD H,0;
            #   CALL 014DCh; CALL 01752h (writeln(ch))
            slot = h16(ins.args[4:-1]); self.i += 2
            self.char_slots.add(slot)
            self.expect("call", "014dch")
            self.expect("call", "01752h")
            args, writeln = [self.name(slot)], False
            if self.cur() and self.cur().op == "call" \
                    and self.cur().args == "017fdh":
                writeln = True; self.i += 1
                if self.cur() and self.cur().op == "call" \
                        and self.cur().args == "01e2ah":
                    self.i += 1
            if self.cur() and self.cur().op == "call" \
                    and self.cur().args == "01e2ah":
                self.i += 1
            return [f"{indent}writeln({args[0]});"] if writeln \
                else [f"{indent}write({args[0]});"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "push" and self.cur(1).args == "hl" \
                and self._is_array_address() and self._is_array_write_preloaded():
            # array-address, load, then CALL 014DC: preloaded array write
            return self.parse_write(indent, preloaded=True)
        if ins.op == "jp" and ins.args == "01eebh":
            self.i += 1
            if self.i >= len(self.ins):
                return []  # main-program exit, not a halt statement
            return [f"{indent}halt;"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "00579h" \
                and not (self.cur(2) and self.cur(2).op == "ld"
                         and self.cur(2).args.startswith("b,")) \
                and not (self.cur(2) and self.cur(2).op == "call"
                         and self.cur(2).args == "0058ch") \
                and not (self.cur(2) and self.cur(2).op == "call"
                         and self.cur(2).args == "008dfh" \
                         and self.cur(3) and self.cur(3).op == "push" \
                         and self.cur(5) and self.cur(5).op == "pop"):
            # string expression assignment / string-first-arg call:
            #   LD HL,addr; CALL 00579h; <term> (CALL 00879h)* ;
            #   LD B,maxlen; LD HL,dst; CALL 00621h
            #   (s := s + hex(...) + ' '; val(s,n,p); x := upcase(x))
            return self._parse_str_expr(indent)
        if ins.op == "ld" and ins.args.startswith("hl,") \
                and (is_imm16(ins.args[3:]) or ins.args.startswith("hl,(")) \
                and self._is_for_setup():
            return self.parse_for(ends, indent)
        if ins.op == "ld" and ins.args.startswith("hl,") and self._is_proc_call():
            # procedure call: (LD HL,arg; PUSH HL)* CALL <entry>
            args = []
            while self.cur() and self.cur().op == "ld" and self.cur().args.startswith("hl,"):
                if self.cur(1) and self.cur(1).op == "push" \
                        and self.cur(1).args == "hl" \
                        and self._scan_str_array_arg(self.i):
                    # string array element as current string
                    res = self.parse_primary()
                    if res[0] != "addr":
                        raise ValueError(f"at {self.cur().addr}: expected array address, got {res}")
                    base_key, idx, lower, size, is_str = res[1][:5]
                    self.expect("call", "00579h")
                    if isinstance(base_key, int):
                        self.const_str_arrays.setdefault(base_key, size)
                        self.const_index_expr.setdefault(base_key, set()).add(str(idx).strip("()"))
                        if self.cur_proc:
                            self.const_owner.setdefault(base_key, self.cur_proc.entry)
                    args.append(f"{self.arr_name(base_key)}[{unpar(idx)}]")
                elif self.cur(1) and self.cur(1).op == "call" \
                        and self.cur(1).args == "00579h" \
                        and is_imm16(self.cur().args[3:]):
                    # string variable as current string
                    slot = h16(self.cur().args[3:]); self.i += 2
                    self.str_ptrs.add(slot)
                    args.append(self.name(slot))
                elif self.cur().args.startswith("hl,(") and self.cur(1) \
                        and self.cur(1).op == "ld" and self.cur(1).args == "e,(hl)" \
                        and self.cur(5) and self.cur(5).op == "ld" \
                        and self.cur(5).args.startswith("de,") \
                        and self.cur(7) and self.cur(7).op == "push":
                    # record-field argument: deref + offset, PUSH HL
                    pslot = h16(self.cur().args[4:-1])
                    off = h16(self.cur(5).args[3:])
                    self.i += 8
                    self.rec_ptrs.add(pslot)
                    self.field_evidence.setdefault((pslot, off), ("word",))
                    args.append(f"{self.name(pslot)}^.f{off}")
                elif self.cur().args.startswith("hl,(") and self.cur(1) \
                        and self.cur(1).op == "ld" \
                        and self.cur(1).args.startswith("de,") \
                        and self.cur(2) and self.cur(2).op == "add" \
                        and self.cur(2).args == "hl,de" \
                        and self.cur(3) and self.cur(3).op == "ld" \
                        and self.cur(3).args == "e,(hl)" \
                        and self.cur(7) and self.cur(7).op == "ld" \
                        and self.cur(7).args.startswith("de,") \
                        and self.cur(8) and self.cur(8).op == "add" \
                        and self.cur(9) and self.cur(9).op == "ld" \
                        and self.cur(9).args == "e,(hl)" \
                        and self.cur(13) and self.cur(13).op == "push":
                    # field-chain argument: pointer + off, word load,
                    #   +extra, word load, PUSH HL
                    _, a = self.parse_primary()
                    self.expect("push", "hl")
                    args.append(a)
                elif self.cur().args.startswith("hl,(") and self.cur(1) \
                        and self.cur(1).op == "ld" \
                        and self.cur(1).args.startswith("de,") \
                        and self.cur(2) and self.cur(2).op == "add" \
                        and self.cur(2).args == "hl,de" \
                        and self.cur(3) and self.cur(3).op == "ld" \
                        and self.cur(3).args == "e,(hl)" \
                        and self.cur(7) and self.cur(7).op == "push":
                    # value-parameter record-field argument: pointer +
                    #   offset, word load, PUSH HL (traverse(root^.left))
                    pslot = h16(self.cur().args[4:-1])
                    off = h16(self.cur(1).args[3:])
                    self.i += 8
                    self.rec_ptrs.add(pslot)
                    self.field_evidence.setdefault((pslot, off), ("word",))
                    args.append(f"{self.name(pslot)}^.f{off}")
                elif self.cur().args.startswith("hl,(") and self.cur(1) \
                        and self.cur(1).op == "ld" and self.cur(1).args == "e,(hl)" \
                        and self.cur(4) and self.cur(4).op == "ex" \
                        and self.cur(5) and self.cur(5).op == "push":
                    # VAR-parameter argument: deref word load, PUSH HL.
                    #   Only a VAR scalar param of this proc renders
                    #   bare; a local pointer deref (path[pp].nr) keeps
                    #   the ^ (v_EFF3^, not v_EFF3)
                    _, a = self.parse_primary()
                    self.expect("push", "hl")
                    slot = h16(self.ins[self.i - 6].args[4:-1]) \
                        if self.ins[self.i - 6].args.startswith("hl,(") \
                        else None
                    if slot is not None and a.endswith("^") \
                            and not a.endswith("^^"):
                        if self.cur_proc \
                                and slot in self.cur_proc.params \
                                and _param_is_var(self, self.cur_proc, slot):
                            a = a[:-1]  # VAR scalar param: the variable itself
                        elif self.slot_types.get(slot, "").endswith("ptr"):
                            a = a + ".f0"  # record pointer: word load is field 0
                    args.append(a)
                elif self.cur(1) and self.cur(1).op == "push" \
                        and self.cur(1).args == "hl":
                    if is_imm16(self.cur().args[3:]) \
                            and h16(self.cur().args[3:]) >= 0xC000:
                        # pointer argument: slot address itself, not a number
                        slot = h16(self.cur().args[3:])
                        self.ptr_bases.add(slot)
                        self.call_arg_bases.add(slot)
                        self.i += 2
                        args.append(self.name(slot))
                    else:
                        _, a = self.parse_primary()
                        self.expect("push", "hl")
                        args.append(a)
                elif self.cur(1) and self.cur(1).op == "call" \
                        and self.cur(1).args in ("01044h", "0056bh"):
                    # real argument: value then PUSH BC; PUSH DE; PUSH HL
                    a = self.parse_real_primary()
                    self.expect("push", "bc")
                    self.expect("push", "de")
                    self.expect("push", "hl")
                    args.append(a)
                else:
                    break
            p = self.procs[h16(self.cur().args)]
            self.i += 1
            for k, a in enumerate(args):
                if k < len(p.params):
                    self.call_arg_vals.setdefault(
                        (p.entry, p.params[k]), []).append(a)
            # byte/char/boolean params: literal 0/1 -> FALSE/TRUE
            if p.params:
                for k, a in enumerate(args):
                    if k < len(p.params) and p.params[k] in p.param_bytes \
                            and a in ("0", "1"):
                        args[k] = "TRUE" if a == "1" else "FALSE"
            # VAR-record params (AT-alias bases): a pointer arg must
            #   be dereferenced at the call site (proc(v^, ...))
            if p.params and self.at_aliases.get(p.entry):
                name2slot = {v: k for k, v in self.slots.items()}
                for k, a in enumerate(args):
                    if k < len(p.params) \
                            and self.name(p.params[k]) in self.at_aliases[p.entry] \
                            and re.fullmatch(r"\w+", a) \
                            and self.slot_types.get(name2slot.get(a, -1), "").endswith("ptr"):
                        args[k] = a + "^"
            return [f"{indent}{self.sym.get(p.entry, f'proc_{p.entry:04X}')}"
                    f"({', '.join(args)});"]
        if ins.op == "ld" and ins.args.startswith("hl,(") \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "00579h" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,(") \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "00579h" \
                and self.cur(4) and self.cur(4).op == "call" \
                and h16(self.cur(4).args) in STR_CMPS:
            # string comparison of two VAR-param strings:
            #   LD HL,(a); CALL 00579h; LD HL,(b); CALL 00579h;
            #   CALL <str cmp>; BIT 0,L; JP Z
            a = h16(ins.args[4:-1]); b = h16(self.cur(2).args[4:-1])
            self.i += 4
            self.str_ptrs.add(a); self.str_ptrs.add(b)
            cmp_ins = self.cur(); self.i += 1
            cond = f"{self.name(a)} {STR_CMPS[h16(cmp_ins.args)]} {self.name(b)}"
            jp = self._cond_jp()
            return self._finish_condition(jp, ins.addr, cond, ends, indent,
                                          stop_backjump, for_tail)
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "00579h" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,("):
            # string comparison with dereferenced right operand:
            #   LD HL,addr; CALL 00579h; LD HL,(ptr); deref; <word
            #   load>; CALL 00579h; CALL <str cmp>
            # e.g. newid < root^.id^ (id is a pointer field at offset 0)
            # or string + char assignment:
            #   LD HL,addr; CALL 00579h; LD HL,(slot); LD H,0;
            #   LD H,L; LD L,1; PUSH HL; CALL 00879h; LD B,n;
            #   LD HL,addr; CALL 00621h   (newid := newid + ch)
            slot = h16(ins.args[3:]); self.i += 2
            self.str_ptrs.add(slot)
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("hl,(") \
                    and self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args == "h,000h" \
                    and self.cur(2) and self.cur(2).op == "ld" \
                    and self.cur(2).args == "h,l" \
                    and self.cur(3) and self.cur(3).op == "ld" \
                    and self.cur(3).args == "l,001h" \
                    and self.cur(4) and self.cur(4).op == "push" \
                    and self.cur(4).args == "hl" \
                    and self.cur(5) and self.cur(5).op == "call" \
                    and self.cur(5).args == "00879h":
                rhs = h16(self.cur().args[4:-1]); self.i += 6
                blen = self.expect("ld")
                addr_ins = self.expect("ld")
                self.expect("call", "00621h")
                dst = h16(addr_ins.args[3:])
                self.str_lens.setdefault(dst, h16(blen.args[2:]))
                self.str_ptrs.add(dst)
                return [f"{indent}{self.name(dst)} := {self.name(dst)} + {self.name(rhs)};"]
            pslot = h16(self.cur().args[4:-1]); self.i += 1
            self.expect("ld", "e,(hl)"); self.expect("inc", "hl")
            self.expect("ld", "d,(hl)"); self.expect("ex", "de,hl")
            self.rec_ptrs.add(pslot)
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("de,") \
                    and self.cur(1) and self.cur(1).op == "add":
                off = h16(self.cur().args[3:]); self.i += 2
                self.field_evidence.setdefault((pslot, off), ("word",))
                self.expect("ld", "e,(hl)"); self.expect("inc", "hl")
                self.expect("ld", "d,(hl)"); self.expect("ex", "de,hl")
                rhs = f"{self.name(pslot)}^.f{off}^"
            else:
                self.expect("ld", "e,(hl)"); self.expect("inc", "hl")
                self.expect("ld", "d,(hl)"); self.expect("ex", "de,hl")
                self.field_evidence.setdefault((pslot, 0), ("word",))
                rhs = f"{self.name(pslot)}^.f0^"
            self.expect("call", "00579h")
            cmp_ins = self.expect("call")
            if h16(cmp_ins.args) not in STR_CMPS:
                raise ValueError(f"at {cmp_ins.addr}: bad string cmp {cmp_ins.args}")
            cond = f"{self.name(slot)} {STR_CMPS[h16(cmp_ins.args)]} {rhs}"
            jp = self._cond_jp()
            return self._finish_condition(jp, ins.addr, cond, ends, indent,
                                          stop_backjump, for_tail)
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "00579h" \
                and self.cur(2) and self.cur(2).op == "call" \
                and self.cur(2).args == "0058ch":
            # string comparison: LD HL,addr; CALL 00579h; CALL 0058Ch;
            #   <literal>; CALL <str cmp>
            slot = h16(ins.args[3:]); self.i += 2
            self.str_ptrs.add(slot)
            lit = self._parse_cmp_literal()
            if self.cur() and self.cur().op == "call" \
                    and self.cur().args == "00879h":
                # string concatenation assignment: current string +
                #   literal, then LD B,maxlen; LD HL,addr; CALL 00621h
                #   (inname := inname + '.PAS')
                self.i += 1
                blen = self.expect("ld")
                self.expect("ld")
                self.expect("call", "00621h")
                self.str_lens.setdefault(slot, h16(blen.args[2:]))
                return [f"{indent}{self.name(slot)} := {self.name(slot)} + {lit};"]
            cmp_ins = self.expect("call")
            if h16(cmp_ins.args) not in STR_CMPS:
                raise ValueError(f"at {cmp_ins.addr}: bad string cmp {cmp_ins.args}")
            cond = f"{self.name(slot)} {STR_CMPS[h16(cmp_ins.args)]} {lit}"
            if self.cur() and self.cur().op == "push" and self.cur().args == "hl":
                # boolean AND/OR of two string comparisons
                self.i += 1
                addr2 = self.expect("ld")
                slot2 = h16(addr2.args[3:])
                self.expect("call", "00579h")
                lit2 = self._parse_cmp_literal()
                cmp2 = self.expect("call")
                self.str_ptrs.add(slot2)
                self.expect("pop", "de")
                self.expect("ld", "a,l")
                comb = self.cur()
                if comb.op not in ("and", "or"):
                    raise ValueError(f"at {comb.addr}: expected and/or, "
                                     f"got {comb.op} {comb.args}")
                self.i += 1
                self.expect("ld", "l,a")
                cond = (f"({cond}) {comb.op.upper()} "
                        f"({self.name(slot2)} {STR_CMPS[h16(cmp2.args)]} {lit2})")
            jp = self._cond_jp()
            return self._finish_condition(jp, ins.addr, cond, ends, indent,
                                          stop_backjump, for_tail)
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "00579h" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("b,") \
                and self.cur(3) and self.cur(3).op == "ld" \
                and self.cur(3).args.startswith("hl,") \
                and is_imm16(self.cur(3).args[3:]) \
                and self.cur(4) and self.cur(4).op == "call" \
                and self.cur(4).args == "00621h":
            # string assignment: LD HL,src; CALL 00579h; LD B,maxlen;
            #   LD HL,dst; CALL 00621h (current string -> dst)
            src = h16(ins.args[3:]); dst = h16(self.cur(3).args[3:])
            self.str_lens.setdefault(dst, h16(self.cur(2).args[2:]))
            self.str_lens.setdefault(src, h16(self.cur(2).args[2:]))
            self.str_ptrs.add(src); self.str_ptrs.add(dst)
            self.i += 5
            if self.cur_proc is not None and dst == self.cur_proc.result_slot:
                fn = self.sym.get(self.cur_proc.entry,
                                  f"proc_{self.cur_proc.entry:04X}")
                return [f"{indent}{fn} := {self.name(src)};"]
            return [f"{indent}{self.name(dst)} := {self.name(src)};"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "0150dh" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("b,") \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "016beh":
            # read(s): LD HL,addr; CALL 0150Dh; LD B,maxlen; CALL 016BEh;
            #   CALL 01E2Ah
            slot = h16(ins.args[3:])
            maxlen = h16(self.cur(2).args[2:])
            self.str_lens[slot] = maxlen
            self.str_ptrs.add(slot)
            self.i += 5
            return [f"{indent}read({self.name(slot)});"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "push" \
                and self.cur(1).args == "hl" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,") \
                and is_imm16(self.cur(2).args[3:]) \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "00579h" \
                and self.cur(4) and self.cur(4).op == "call" \
                and self.cur(4).args in ("013b0h", "013b1h"):
            # assign(f, s): LD HL,f; PUSH HL; LD HL,s; CALL 00579h;
            #   CALL 013B0h (text) / 013B1h (untyped); CALL 01E2Ah
            fil = h16(ins.args[3:]); sslot = h16(self.cur(2).args[3:])
            self.file_types.setdefault(fil, "FILE" if self.cur(4).args == "013b1h"
                                       else "text")
            self.file_slots.add(fil); self.str_ptrs.add(sslot)
            self.i += 5
            if self.cur() and self.cur().op == "call" and self.cur().args == "01e2ah":
                self.i += 1
            return [f"{indent}assign({self.name(fil)}, {self.name(sslot)});"]
        if ins.op == "ld" and ins.args.startswith("hl,(") and ins.args.endswith(")") \
                and self.cur(1) and self.cur(1).op == "push" \
                and self.cur(1).args == "hl" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,") \
                and is_imm16(self.cur(2).args[3:]) \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "00579h" \
                and self.cur(4) and self.cur(4).op == "call" \
                and self.cur(4).args in ("013b0h", "013b1h"):
            # assign on a record file field: LD HL,(rec); PUSH HL;
            #   LD HL,s; CALL 00579h; CALL 013B1h
            fslot = h16(ins.args[4:-1]); sslot = h16(self.cur(2).args[3:])
            self.rec_ptrs.add(fslot)
            self.field_evidence.setdefault((fslot, 0), ("file", "byte"))
            self.str_ptrs.add(sslot)
            self.i += 5
            if self.cur() and self.cur().op == "call" and self.cur().args == "01e2ah":
                self.i += 1
            return [f"{indent}assign({self.name(fslot)}^.f0, {self.name(sslot)});"]
        if ins.op == "ld" and ins.args.startswith("hl,(") and ins.args.endswith(")") \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("de,") \
                and is_imm16(self.cur(1).args[3:]) \
                and self.cur(2) and self.cur(2).op == "call" \
                and self.cur(2).args == "01841h":
            # typed reset: LD HL,(f); LD DE,1; CALL 01841h
            fslot = h16(ins.args[4:-1])
            self.rec_ptrs.add(fslot)
            self.field_evidence.setdefault((fslot, 0), ("file", "byte"))
            self.i += 3
            if self.cur() and self.cur().op == "call" and self.cur().args == "01e2ah":
                self.i += 1
            return [f"{indent}reset({self.name(fslot)}^.f0);"]
        if ins.op == "ld" and ins.args.startswith("hl,(") and ins.args.endswith(")") \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("de,") \
                and is_imm16(self.cur(1).args[3:]) \
                and self.cur(2) and self.cur(2).op == "call" \
                and self.cur(2).args == "01840h":
            # typed rewrite: LD HL,(f); LD DE,reclen; CALL 01840h
            fslot = h16(ins.args[4:-1])
            self.rec_ptrs.add(fslot)
            self.field_evidence.setdefault((fslot, 0), ("file", "byte"))
            self.i += 3
            if self.cur() and self.cur().op == "call" and self.cur().args == "01e2ah":
                self.i += 1
            return [f"{indent}rewrite({self.name(fslot)}^.f0);"]
        if ins.op == "ld" and ins.args.startswith("hl,") and \
                (is_imm16(ins.args[3:]) or (ins.args[3:] .startswith("(")
                 and ins.args.endswith(")"))) and \
                self._looks_like_move():
            # move(src, dst, count): each operand is either
            #   LD HL,addr; PUSH HL
            # or LD HL,(rec); LD DE,off; ADD HL,DE; PUSH HL
            # then LD HL,count; CALL 01DC8h
            ops = []
            while True:
                op = self.cur()
                if op.args.startswith("hl,("):
                    fslot = h16(op.args[4:-1])
                    self.expect("ld"); off_i = self.expect("ld")
                    self.expect("add", "hl,de"); self.expect("push", "hl")
                    self.rec_ptrs.add(fslot)
                    self.field_evidence.setdefault((fslot, h16(off_i.args[3:])),
                                                   ("word",))
                    ops.append(f"{self.name(fslot)}^.f{h16(off_i.args[3:])}")
                else:
                    ops.append(self.name(h16(op.args[3:])))
                    self.i += 1
                    self.expect("push", "hl")
                if len(ops) == 2 and self.cur().op == "ld" \
                        and is_imm16(self.cur().args[3:]) \
                        and self.cur(1) and self.cur(1).op == "call" \
                        and self.cur(1).args == "01dc8h":
                    break
            cnt = h16(self.expect("ld").args[3:])
            self.expect("call", "01dc8h")
            if self.cur() and self.cur().op == "call" and self.cur().args == "01e2ah":
                self.i += 1
            return [f"{indent}move({ops[0]}, {ops[1]}, {cnt});"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "push" and self.cur(1).args == "hl" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,") and is_imm16(self.cur(2).args[3:]) \
                and self.cur(3) and self.cur(3).op == "push" and self.cur(3).args == "hl" \
                and self.cur(4) and self.cur(4).op == "ld" \
                and self.cur(4).args.startswith("hl,") and is_imm16(self.cur(4).args[3:]) \
                and self.cur(5) and self.cur(5).op == "push" and self.cur(5).args == "hl" \
                and self.cur(6) and self.cur(6).op == "ld" \
                and self.cur(6).args.startswith("hl,") and is_imm16(self.cur(6).args[3:]) \
                and self.cur(7) and self.cur(7).op == "call" \
                and self.cur(7).args in ("01aeeh", "01aeah"):
            # blockread / blockwrite(f, buf, count, n): four LD HL,PUSH
            #   HL pushes, then CALL; n is a VAR result slot.
            fil = h16(ins.args[3:]); buf = h16(self.cur(2).args[3:])
            count = h16(self.cur(4).args[3:]); nslot = h16(self.cur(6).args[3:])
            kw = "blockread" if self.cur(7).args == "01aeeh" else "blockwrite"
            self.file_slots.add(fil)
            self.i += 8
            if self.cur() and self.cur().op == "call" and self.cur().args == "01e2ah":
                self.i += 1
            return [f"{indent}{kw}({self.name(fil)}, {self.arr_name(buf)}, "
                    f"{count}, {self.name(nslot)});"]
        if ins.op == "ld" and ins.args.startswith("hl,(") and ins.args.endswith(")") \
                and self.cur(1) and self.cur(1).op == "push" \
                and self.cur(1).args == "hl" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,(") and self.cur(2).args.endswith(")") \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "01a05h":
            # seek(f^, idx): LD HL,(f); PUSH HL; LD HL,(idx);
            #   CALL 01A05h (f on stack, index in HL)
            fslot = h16(ins.args[4:-1]); idx = h16(self.cur(2).args[4:-1])
            self.rec_ptrs.add(fslot)
            self.field_evidence.setdefault((fslot, 0), ("file", "byte"))
            self.i += 4
            return [f"{indent}seek({self.name(fslot)}^.f0, {self.name(idx)});"]
        if ins.op == "ld" and ins.args.startswith("hl,(") and ins.args.endswith(")") \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "018d4h" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,(") and self.cur(2).args.endswith(")") \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args in ("018e6h", "0190ch"):
            # typed read/write: LD HL,(f); CALL 018D4h (select);
            #   LD HL,(x); CALL 018E6h (read) / 0190Ch (write)
            fslot = h16(ins.args[4:-1]); xslot = h16(self.cur(2).args[4:-1])
            kw = "read" if self.cur(3).args == "018e6h" else "write"
            self.rec_ptrs.add(fslot)
            self.field_evidence.setdefault((fslot, 0), ("file", "byte"))
            # FILE OF byte: the destination is a byte (an AT-alias in
            # the original, e.g. b: byte AT buffer); typing the VAR
            # param byte makes read/write compile
            self.file_io_byte_slots.add(xslot)
            self.i += 4
            return [f"{indent}{kw}({self.name(fslot)}^.f0, {self.name(xslot)});"]
        if ins.op == "ld" and ins.args.startswith("hl,(") and ins.args.endswith(")") \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "018aah":
            # typed close: LD HL,(f); CALL 018AAh
            fslot = h16(ins.args[4:-1])
            self.rec_ptrs.add(fslot)
            self.field_evidence.setdefault((fslot, 0), ("file", "byte"))
            self.i += 2
            return [f"{indent}close({self.name(fslot)}^.f0);"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args in ("01440h", "0143fh", "014aah", "01aa0h",
                                        "01ae0h"):
            # reset / rewrite / close(f): LD HL,f; CALL <op>;
            #   CALL 01E2Ah (absent under {$I-})
            # 01AA0h/01AE0h are reset/close for an untyped FILE.
            fil = h16(ins.args[3:]); self.file_slots.add(fil)
            if self.cur(1).args in ("01aa0h", "01ae0h"):
                self.file_types[fil] = "FILE"
            kw = {"01440h": "reset", "0143fh": "rewrite", "014aah": "close",
                  "01aa0h": "reset", "01ae0h": "close"}[self.cur(1).args]
            self.i += 2
            if self.cur() and self.cur().op == "call" and self.cur().args == "01e2ah":
                self.i += 1
                return [f"{indent}{kw}({self.name(fil)});"]
            # no 01E2Ah (io-check) call: {$I-} was active around it
            return [f"{indent}{{$I-}} {kw}({self.name(fil)}); {{$I+}}"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "0150ch" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("b,") \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "016beh":
            # readln(s): LD HL,addr; CALL 0150Ch; LD B,maxlen;
            #   CALL 016BEh; CALL 01E2Ah
            slot = h16(ins.args[3:])
            maxlen = h16(self.cur(2).args[2:])
            self.str_lens[slot] = maxlen
            self.str_ptrs.add(slot)
            self.i += 4
            if self.cur() and self.cur().op == "call" and self.cur().args == "01e2ah":
                self.i += 1
            return [f"{indent}readln({self.name(slot)});"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "014eah" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,") \
                and self.cur(3) and self.cur(3).op == "ld" \
                and self.cur(3).args.startswith("b,") \
                and self.cur(4) and self.cur(4).op == "call" \
                and self.cur(4).args == "016beh":
            # readln(f, s): LD HL,f; CALL 014EAh; LD HL,s; LD B,maxlen;
            #   CALL 016BEh; CALL 016DBh; CALL 01E2Ah
            fil = h16(ins.args[3:]); slot = h16(self.cur(2).args[3:])
            maxlen = h16(self.cur(3).args[2:])
            self.file_slots.add(fil)
            self.str_lens[slot] = maxlen
            self.str_ptrs.add(slot)
            self.i += 5
            self.expect("call", "016dbh")
            if self.cur() and self.cur().op == "call" and self.cur().args == "01e2ah":
                self.i += 1
            return [f"{indent}readln({self.name(fil)}, {self.name(slot)});"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "014eah" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,") \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "01674h":
            # read(f, ch): LD HL,f; CALL 014EAh; LD HL,slot;
            #   CALL 01674h; CALL 01E2Ah
            fil = h16(ins.args[3:]); slot = h16(self.cur(2).args[3:])
            self.file_slots.add(fil)
            self.char_slots.add(slot)
            self.i += 4
            if self.cur() and self.cur().op == "call" and self.cur().args == "01e2ah":
                self.i += 1
            return [f"{indent}read({self.name(fil)}, {self.name(slot)});"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "014fbh":
            # write/writeln to a file: LD HL,f; CALL 014FBh; <args>
            fil = h16(ins.args[3:]); self.file_slots.add(fil)
            return self.parse_write(indent, file_slot=fil)
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "01816h":
            # eof(f): LD HL,f; CALL 01816h; BIT 0,L; JP Z
            fil = h16(ins.args[3:]); self.file_slots.add(fil)
            self.i += 2
            if self.cur() and self.cur().op == "ld" and self.cur().args == "a,l" \
                    and self.cur(1) and self.cur(1).op == "xor" \
                    and self.cur(1).args == "001h" \
                    and self.cur(2) and self.cur(2).op == "ld" \
                    and self.cur(2).args == "l,a":
                self.i += 3
                cond = f"NOT eof({self.name(fil)})"
            else:
                cond = f"eof({self.name(fil)})"
            jp = self._cond_jp()
            return self._finish_condition(jp, ins.addr, cond, ends, indent,
                                          stop_backjump, for_tail)
        if ins.op == "jp" and self.cur_proc is not None \
                and ins.args == f"{self.cur_proc.exit_addr:05x}h":
            self.i += 1
            return [f"{indent}exit;"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args == "a,l" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args == "(000e1h),a":
            # hidden buflen := strlen before read(s); compiler internal
            self.i += 3
            return []
        # new / allocate: CALL 01CDFh (heap_alloc). HL = address of
        # the pointer variable (slot, VAR-param deref, or record
        # field base+offset); DE = byte count.
        if ins.op == "ld" and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("de,") \
                and is_imm16(self.cur(1).args[3:]) \
                and self.cur(2) and self.cur(2).op == "call" \
                and self.cur(2).args == "01cdfh":
            if ins.args.startswith("hl,("):
                # LD HL,(slot) is the VAR-parameter deref form of
                # new(p): a value parameter would use LD HL,slot
                slot = h16(ins.args[4:-1]); lhs = self.name(slot)
                self.var_slots.add(slot)
                self.new_sizes[("slot", slot)] = h16(self.cur(1).args[3:])
            elif ins.args.startswith("hl,") and is_imm16(ins.args[3:]):
                slot = h16(ins.args[3:]); lhs = self.name(slot)
                self.new_sizes[("slot", slot)] = h16(self.cur(1).args[3:])
            else:
                raise ValueError(f"at {ins.addr}: bad new {ins.args}")
            self.i += 3
            return [f"{indent}new({lhs});"]
        if ins.op == "ld" and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("de,") \
                and is_imm16(self.cur(1).args[3:]) \
                and self.cur(2) and self.cur(2).op == "add" \
                and self.cur(2).args == "hl,de" \
                and self.cur(3) and self.cur(3).op == "ld" \
                and self.cur(3).args.startswith("de,") \
                and is_imm16(self.cur(3).args[3:]) \
                and self.cur(4) and self.cur(4).op == "call" \
                and self.cur(4).args == "01cdfh":
            if not ins.args.startswith("hl,("):
                raise ValueError(f"at {ins.addr}: bad new field {ins.args}")
            slot = h16(ins.args[4:-1]); off = h16(self.cur(1).args[3:])
            self.new_sizes[("field", slot, off)] = h16(self.cur(3).args[3:])
            self.field_evidence.setdefault((slot, off), ("word",))
            self.rec_ptrs.add(slot)
            self.i += 5
            return [f"{indent}new({self.name(slot)}^.f{off});"]
        if ins.op == "ld" and self.cur(1) and self.cur(1).op == "push" \
                and self.cur(1).args == "hl" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,") \
                and is_imm16(self.cur(2).args[3:]) \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "00579h":
            # allocate(p, len(s)+k): base PUSH HL, count via len();
            #   EX DE,HL; POP HL; CALL 01CDFh. (Array/string base
            #   pushes have LD HL,(idx) after PUSH HL, not len().)
            #   A record-pointer slot means field 0 (id, offset 0).
            if ins.args.startswith("hl,("):
                slot = h16(ins.args[4:-1])
                lhs = f"{self.name(slot)}^.f0" if slot in self.rec_ptrs \
                    else self.name(slot)
                self.i += 2
            elif ins.args.startswith("hl,") and is_imm16(ins.args[3:]):
                slot = h16(ins.args[3:]); lhs = self.name(slot)
                self.i += 2
            else:
                lhs = None
            if lhs is not None:
                _, count = self.parse_expr()
                self.expect("ex", "de,hl"); self.expect("pop", "hl")
                self.expect("call", "01cdfh")
                return [f"{indent}allocate({lhs}, {unpar(count)});"]
        if ins.op == "call" and ins.args == "0058ch":
            # string literal assignment: CALL 0058Ch; <literal>;
            #   LD B,maxlen; LD HL,addr; CALL 00621h
            lit = self._parse_cmp_literal()
            # literal + chr(x) terms (string built via char pairs)
            while self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("hl,(") \
                    and self.cur(1) and self.cur(1).args == "h,000h" \
                    and self.cur(2) and self.cur(2).args == "h,l" \
                    and self.cur(3) and self.cur(3).args == "l,001h" \
                    and self.cur(4) and self.cur(4).op == "push" \
                    and self.cur(5) and self.cur(5).op == "call" \
                    and self.cur(5).args == "00879h":
                lit = f"({lit} + {self.chr_of(h16(self.cur().args[4:-1]))})"
                self.i += 6
                if self.cur() and self.cur().op == "call" \
                        and self.cur().args == "0058ch":
                    lit = f"({lit} + {self._parse_cmp_literal()})"
                    if self.cur() and self.cur().op == "call" \
                            and self.cur().args == "00879h":
                        self.i += 1
            if self.cur() and self.cur().op == "call" \
                    and self.cur().args == "005c0h":
                # set-parameter function call with a literal first
                #   argument (select(prompt, [Z,X,Y], VAR ch)):
                #   CALL 0058Ch; <literal>; CALL 005C0h;
                #   LD HL,imm; CALL 005D0h (per element);
                #   CALL <fn>; LD A,L; LD (slot),A
                self.i += 1
                elems = []
                while True:
                    ld = self.expect("ld")
                    if self.cur() and self.cur().op == "push":
                        self.i += 1
                        hi = self.expect("ld")
                        if self.cur() and self.cur().args == "h,000h":
                            self.i += 1
                        self.expect("call", "005dah")
                        hi_v = self.chr_of(h16(hi.args[4:-1])) \
                            if hi.args.startswith("hl,(") \
                            else _char_literal(h16(hi.args[3:]))
                        elems.append(f"{_char_literal(h16(ld.args[3:]))}..{hi_v}")
                    else:
                        self.expect("call", "005d0h")
                        elems.append(_char_literal(h16(ld.args[3:])))
                    if self.cur() and self.cur().op == "call" \
                            and h16(self.cur().args) in self.procs:
                        break
                call = self.expect("call")
                fname = self.sym.get(self.procs[h16(call.args)].entry,
                                     f"proc_{self.procs[h16(call.args)].entry:04X}")
                if self.cur() and self.cur().op == "ld" \
                        and self.cur().args == "a,l" \
                        and self.cur(1) and self.cur(1).op == "ld" \
                        and self.cur(1).args.startswith("(") \
                        and self.cur(1).args.endswith(",a"):
                    slot = h16(self.cur(1).args[1:self.cur(1).args.index(")")])
                    self.i += 2
                    self.char_slots.add(slot)
                    if self.procs[h16(call.args)].result_slot is not None:
                        # function result stored by the caller
                        #   (select: LD A,L; LD (ch),A)
                        return [f"{indent}{self.name(slot)} := "
                                f"{fname}({lit}, [{', '.join(elems)}]);"]
                    return [f"{indent}{fname}({lit}, [{', '.join(elems)}], "
                            f"{self.name(slot)});"]
                return [f"{indent}{fname}({lit}, [{', '.join(elems)}]);"]
            blen = self.expect("ld")
            addr_ins = self.expect("ld")
            self.expect("call", "00621h")
            slot = h16(addr_ins.args[3:])
            self.str_lens.setdefault(slot, h16(blen.args[2:]))
            self.str_ptrs.add(slot)
            return [f"{indent}{self.name(slot)} := {lit};"]
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "00579h" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and is_imm16(self.cur(2).args[3:]) \
                and self.cur(3) and self.cur(3).op == "ld" \
                and self.cur(3).args == "h,l" \
                and self.cur(4) and self.cur(4).op == "ld" \
                and self.cur(4).args == "l,001h" \
                and self.cur(5) and self.cur(5).op == "push" \
                and self.cur(5).args == "hl" \
                and self.cur(6) and self.cur(6).op == "call" \
                and h16(self.cur(6).args) in STR_CMPS:
            # string vs single char: LD HL,addr; CALL 00579h;
            #   LD HL,code; LD H,L; LD L,1; PUSH HL; CALL <str cmp>
            # e.g. listing := (listyn='Y') OR (listyn='y')
            cond = self._parse_str_char_cmp()
            if self.cur() and self.cur().op == "push" \
                    and self.cur().args == "hl":
                self.i += 1
                cond2 = self._parse_str_char_cmp()
                self.expect("pop", "de")
                self.expect("ld", "a,l")
                comb = self.cur()
                if comb.op not in ("and", "or"):
                    raise ValueError(f"at {comb.addr}: expected and/or, "
                                     f"got {comb.op} {comb.args}")
                self.i += 1
                self.expect("ld", "l,a")
                cond = f"({cond}) {comb.op.upper()} ({cond2})"
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args == "a,l" \
                    and self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args.startswith("(") \
                    and self.cur(1).args.endswith(",a"):
                # boolean assignment: LD A,L; LD (slot),A
                slot = h16(self.cur(1).args[1:self.cur(1).args.index(")")])
                self.i += 2
                self.bool_slots.add(slot)
                return [f"{indent}{self.name(slot)} := {cond};"]
            jp = self._cond_jp()
            return self._finish_condition(jp, ins.addr, cond, ends, indent,
                                          stop_backjump, for_tail)
        start = self.cur().addr
        # runtime helper statements (prompt writes 0150Dh/016BEh, file
        #   write/read pairs 018D4h/018E6h): emit as comments for manual
        #   mapping against the original listing
        if ins.op == "ld" \
                and (ins.args.startswith("hl,") or ins.args.startswith("b,")) \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args in ("0150dh", "016beh",
                                         "018d4h", "018e6h"):
            tgt = self.cur(1).args
            self.i += 2
            return [f"{indent}(* runtime {tgt}({ins.args}) *)"]
        # general move: three pushed/computed operands then CALL 01DC8h
        #   (e.g. p_pack: move(rec^.f3[j], rec + (j-1)*(w+5) + 3, w + 5))
        if ins.op == "ld" and ins.args.startswith("hl,"):
            if self._is_general_move():
                return self._parse_move_general(indent)
            # fill(dest, count, char): two PUSHed operands, char in HL,
            #   CALL 01DB2h (org INSTALL clear1: fill(data.termname,332,0))
            save = self.i
            try:
                if self._looks_like_runtime_stmt("01db2h", 2):
                    return self._parse_fill(indent)
                # seek(f, idx): f address on the stack, index in HL
                #   (org INSTALL: seek(tf,c-1) via 01A05h,
                #    seek(cf,0) via 01B69h)
                if self._looks_like_runtime_stmt("01b69h", 1):
                    return self._parse_seek(indent, "01b69h")
                if self._looks_like_runtime_stmt("01a05h", 1):
                    return self._parse_seek(indent, "01a05h")
            except ValueError:
                self.i = save
        res = self.parse_primary()
        kind, left = res[0], res[1] if len(res) > 1 else None
        if kind == "fieldcall":
            _, slot, off, expr, word = res
            ev_slot = self.alias_slots.get(slot, slot)
            # alias target may be a record variable (WITH data):
            #   no ^ when the target is a record variable
            _caret = "" if ev_slot in self.rec_vars \
                    or ev_slot in self.addr_alias_targets else "^"
            if word == "str":
                return [f"{indent}{self.name(ev_slot)}{_caret}.f{off} := {expr};"]
            if word:
                if ev_slot is slot:
                    self.field_evidence.setdefault((slot, off), ("word",))
                else:
                    self.rec_var_fields.setdefault((ev_slot, off), ("word",))
            else:
                if ev_slot is slot:
                    self.field_evidence.setdefault((slot, off), ("byte",))
                else:
                    self.rec_var_fields.setdefault((ev_slot, off), ("byte",))
                # a function result stored as a byte is an integer
                #   value (width := readnum(...)), not a boolean
                self.byte_int_fields.add((ev_slot, off))
                self.byte_int_fields.add((slot, off))
            return [f"{indent}{self.name(ev_slot)}{_caret}.f{off} := {expr};"]
        if kind == "fieldaddr":
            _, slot, off = res[0], res[1], res[2]
            chain = res[3] if len(res) > 3 else [off]
            res_e = self.parse_expr()
            if res_e[0] == "cond":
                _, val = res_e[0], f"({res_e[1]} {res_e[2]} {res_e[3]})"
            elif res_e[0] == "calltail":
                # RHS is a binary op whose right operand is a call:
                #   255 PUSH; CALL fn; POP DE; EX DE,HL; OR A;
                #   SBC HL,DE (dest address still on the stack)
                call_res = self.parse_primary()
                call_expr = call_res[1] if call_res[0] == "val" else call_res[-1]
                self.expect("pop", "de"); self.expect("ex", "de,hl")
                self.expect("or", "a"); self.expect("sbc", "hl,de")
                val = f"({res_e[1]} - {call_expr})"
            else:
                _, val = res_e
            self.expect("ex", "de,hl"); self.expect("pop", "hl")
            self.expect("ld", "(hl),e")
            # WITH-alias: field accesses through a pointer slot that
            #   currently aliases a record variable belong to the
            #   record variable, not the pointed-to record
            ev_slot = self.alias_slots.get(slot, slot)
            if self.cur() and self.cur().op == "inc" and self.cur().args == "hl":
                self.i += 1
                self.expect("ld", "(hl),d")
                if ev_slot is slot:
                    self.field_evidence.setdefault((slot, off), ("word",))
                else:
                    self.rec_var_fields.setdefault((ev_slot, off), ("word",))
                if val == "0" and _nil_ptr_evidence(self, slot, off):
                    val, src_kind = "NIL", "ptr"  # word 0 store = NIL
                else:
                    # a pointer value is a bare name, a deref, or a
                    #   ptr() call; arithmetic on a field (f178 - 1)
                    #   contains ^ but is an integer
                    src_kind = "ptr" if re.fullmatch(
                        r"(\w+(\^\.f\d+)*\^?|ptr\(.*\))", val) else "int"
            else:
                if ev_slot is slot:
                    self.field_evidence.setdefault((slot, off), ("byte",))
                else:
                    self.rec_var_fields.setdefault((ev_slot, off), ("byte",))
                src_kind = "byte"
            if ev_slot is slot:
                self.field_assign[(slot, off)] = src_kind
                # only direct field stores: a chain (firstline^.next)
                # stores into the pointee, not into this record's field
                if len(chain) == 1:
                    self.field_assign_val[(slot, off)] = unpar(val)
                lhs = self.name(slot)
                for o in chain:
                    lhs += f"^.f{o}"
            else:
                _sep = ".f" if ev_slot in self.rec_vars \
                        or ev_slot in self.addr_alias_targets else "^.f"
                lhs = self.name(ev_slot) + f"{_sep}{off}"
            return [f"{indent}{lhs} := {unpar(val)};"]
        if kind == "fieldstr":
            _, slot, off, src = res
            return [f"{indent}{self.name(slot)}^.f{off}^ := {self.name(src)};"]
        if kind == "strfield":
            if len(res) > 4:  # WITH-alias: record variable, no ^
                _, slot, off, src, _ = res
                _sep = ".f" if slot in self.rec_vars \
                        or slot in self.addr_alias_targets else "^.f"
                return [f"{indent}{self.name(slot)}{_sep}{off} := {self.name(src)};"]
            _, slot, off, src = res
            return [f"{indent}{self.name(slot)}^.f{off} := {self.name(src)};"]
        if kind == "addr" and len(left) == 6 and isinstance(left[2], str):
            base_key, idx1, idx2, lower1, lower2, stride = left
            if self.cur() and self.cur().op == "push" and self.cur().args == "hl":
                self.i += 1
                _, val = self.parse_expr()
                self._array_store_tail(1)
                lhs = f"{self.arr_name(base_key)}[{unpar(idx1)}, {unpar(idx2)}]" \
                    if isinstance(base_key, int) else \
                    f"{self.name(base_key[1])}[{unpar(idx1)}, {unpar(idx2)}]"
                return [f"{indent}{lhs} := {unpar(val)};"]
            left = self._array_load(*left)
        elif kind == "addr":
            base_key, idx, lower, size, is_str, foff = \
                left + (None,) * (6 - len(left))
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("de,") \
                    and is_imm16(self.cur().args[3:]) \
                    and self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args.startswith("bc,") \
                    and self.cur(2) and self.cur(2).op == "ldir":
                # record-element assignment: dest addr in HL;
                #   LD DE,src; LD BC,size; LDIR
                src = h16(self.cur().args[3:])
                self.rec_vars[src] = h16(self.cur(1).args[3:])
                self.i += 3
                if isinstance(base_key, tuple) and base_key[0] == "field":
                    lhs = f"{self.name(base_key[1])}{self._fsel(base_key[1])}{base_key[2]}[{unpar(idx)}]"
                else:
                    lhs = f"{self.arr_name(base_key)}[{unpar(idx)}]"
                return [f"{indent}{lhs} := {self.name(src)};"]
            if self.cur() and self.cur().op == "push" and self.cur().args == "hl" \
                    and self._push_is_call_arg():
                # procedure call with an array-element first argument:
                #   search(e[r].nr) (address computed, PUSH, CALL)
                return [f"{indent}{self._collect_call(self._render_addr(left))};"]
            if self.cur() and self.cur().op == "push" and self.cur().args == "hl":
                self.i += 1
                k, val = self.parse_expr()
                if k == "addr" and self.cur() and self.cur().op == "pop" \
                        and self.cur().args == "de" \
                        and self.cur(1) and self.cur(1).op == "ld" \
                        and self.cur(1).args.startswith("bc,") \
                        and self.cur(2) and self.cur(2).op == "ldir":
                    # record-element assignment compiled as LDIR copy:
                    #   dest addr PUSH; src addr; POP DE; LD BC,size; LDIR
                    sz = h16(self.cur(1).args[3:])
                    if isinstance(val, tuple) and len(val) == 2 \
                            and val[0] == "imm":
                        self.rec_vars[val[1]] = sz
                    self.i += 3
                    rhs = self._render_addr(val)
                    if isinstance(base_key, tuple) and base_key[0] == "field":
                        lhs = f"{self.name(base_key[1])}{self._fsel(base_key[1])}{base_key[2]}[{unpar(idx)}]"
                    else:
                        lhs = f"{self.arr_name(base_key)}[{unpar(idx)}]"
                    return [f"{indent}{lhs} := {rhs};"]
                if k == "addr":
                    val = self._array_load(*val)  # RHS is an element load
                if k == "val" and self.cur() and self.cur().op == "push" \
                        and self.cur().args == "hl" \
                        and self.cur(1) and self.cur(1).op == "ld" \
                        and self.cur(1).args.startswith("hl,") \
                        and is_imm16(self.cur(1).args[3:]) \
                        and self.cur(2) and self.cur(2).op == "call" \
                        and self.cur(2).args == "01db2h":
                    # fill(dest, count, value): dest addr PUSH;
                    #   <count>; PUSH HL; LD HL,value; CALL 01DB2h
                    fillval = h16(self.cur(1).args[3:])
                    self.i += 3
                    if isinstance(base_key, tuple) and base_key[0] == "field":
                        lhs = f"{self.name(base_key[1])}{self._fsel(base_key[1])}{base_key[2]}" \
                            f"[{unpar(idx)}]"
                    else:
                        lhs = f"{self.arr_name(base_key)}[{unpar(idx)}]"
                    return [f"{indent}fill({lhs}, {unpar(val)}, "
                            f"{fillval});"]
                if self.cur() and self.cur().op == "call" \
                        and self.cur().args == "00579h" \
                        and self.cur(1) and self.cur(1).op == "ld" \
                        and self.cur(1).args.startswith("b,") \
                        and self.cur(2) and self.cur(2).op == "call" \
                        and self.cur(2).args == "00640h":
                    # string assignment from the current string: the
                    #   element address stays on the stack and is
                    #   consumed by CALL 00640h (akey[n].str := s)
                    self.str_ptrs.add(h16(self.ins[self.i - 1].args[3:]))
                    if foff is not None:
                        # LD B is the field's max length: real evidence
                        #   that beats the ("str", 0) recorded by the
                        #   current-string function-call shape
                        self.elem_field_evidence[(size, foff)] = \
                            ("str", h16(self.cur(1).args[2:]))
                    self.i += 3
                    fsize = 1
                else:
                    fsize = self._array_store_tail(
                        None if foff is not None else size)
                if isinstance(base_key, tuple) and base_key and base_key[0] == "field":
                    _, fslot, foff2 = base_key
                    lhs = f"{self.name(fslot)}{self._fsel(fslot)}{foff2}[{unpar(idx)}]"
                    if foff is None and size not in (1, 2):
                        # word/byte store at element offset 0 with no
                        #   trailing LD DE,off: the element's field 0
                        #   (path[pp].nr := r), not the whole record
                        lhs += ".f0"
                        self.elem_field_evidence.setdefault(
                            (size, 0),
                            ("word",) if fsize == 2 else ("byte",))
                    if foff is not None:
                        # element field store (e[k].nr := ...): keep the
                        #   element field offset, record its type
                        lhs += f".f{foff}"
                        self.elem_field_evidence.setdefault(
                            (size, foff),
                            ("word",) if fsize == 2 else ("byte",))
                    return [f"{indent}{lhs} := {unpar(val)};"]
                if foff is not None:
                    # array-of-record element field: p_nbuf[i].ifp := NIL
                    if isinstance(base_key, int):
                        self.arrays[base_key] = (lower, f"arr_{base_key:04X}")
                        lhs = f"{self.arr_name(base_key)}[{unpar(idx)}].f{foff}"
                        # byte field storing a non-boolean value is a
                        #   byte (akey[n].val := i), not boolean
                        ev = ("ptr",) if fsize == 2 and val == "0" else \
                            ("word",) if fsize == 2 else \
                            ("byteint",) if val not in ("1", "0") else ("byte",)
                        self.array_field_evidence[(base_key, foff)] = ev
                        if ev == ("ptr",):
                            val = "NIL"
                    else:
                        lhs = f"{self.name(base_key[1])}[{unpar(idx)}].f{foff}"
                    return [f"{indent}{lhs} := {unpar(val)};"]
                if is_str:
                    if isinstance(base_key, tuple):
                        self.str_ptrs.add(base_key[1])
                        lhs = f"{self.name(base_key[1])}[{unpar(idx)}]"
                    else:
                        lhs = f"{self.name(base_key)}[{unpar(idx)}]"
                    # char arithmetic is inlined as ord()/chr() in the
                    # source: s[i] - 32 -> chr(ord(s[i]) - 32)
                    val = unpar(val)
                    if unpar(idx) == "0":
                        val = f"chr({val})"  # length byte: s[0] := chr(n)
                    m = re.match(r"^(.+?) ([+\-*/]) (.+)$", val)
                    if m and "[" in m.group(1):
                        val = f"chr(ord({m.group(1)}) {m.group(2)} {m.group(3)})"
                else:
                    if size not in (1, 2):
                        # byte/word store at element offset 0 with no
                        #   trailing LD DE,off: the element's field 0
                        #   (akey[n].val := i), not the whole record
                        self.arrays[base_key] = (lower, f"arr_{base_key:04X}")
                        lhs = f"{self.arr_name(base_key)}[{unpar(idx)}].f0"
                        # store evidence beats load-site ("byte",)
                        self.array_field_evidence[(base_key, 0)] = \
                            ("word",) if fsize == 2 else \
                            ("byteint",) if val not in ("1", "0") else ("byte",)
                    else:
                        self.arrays[base_key] = (lower, "boolean" if size == 1 else "integer")
                        lhs = f"{self.arr_name(base_key)}[{unpar(idx)}]"
                        if size == 1 and val in ("1", "0"):
                            val = "TRUE" if val == "1" else "FALSE"
                return [f"{indent}{lhs} := {unpar(val)};"]
            if self.cur() and self.cur().op == "call" and self.cur().args == "00579h":
                # string array element as current string: len(arr[idx])
                #   or a string-parameter function call: keystr(arr[idx])
                self.i += 1
                self.const_str_arrays[base_key] = size
                self.const_index_expr.setdefault(base_key, set()).add(str(idx).strip("()"))
                if self.cur_proc:
                    self.const_owner.setdefault(base_key, self.cur_proc.entry)
                if self.cur() and self.cur().op == "call" and self.cur().args == "008dfh":
                    self.i += 1
                    left = f"len({self.arr_name(base_key)}[{unpar(idx)}])"
                elif self.cur() and self.cur().op == "call" \
                        and is_imm16(self.cur().args) \
                        and self.procs.get(h16(self.cur().args)) \
                        and self.procs[h16(self.cur().args)].size is not None:
                    fn = self.sym.get(h16(self.cur().args),
                                      f"proc_{h16(self.cur().args):04X}")
                    self.i += 1
                    concat = ""
                    if self.cur() and self.cur().op == "call" \
                            and self.cur().args == "0058ch":
                        # fn(x) + 'lit': CALL 0058Ch pushes the inline
                        #   len-prefixed literal; CALL 00879h concatenates
                        #   (org readext: s := upcase(s) + '   ')
                        la = self.cur().addr + 3
                        ln = self.raw[la - self.base]
                        concat = " + " + _ppas_str_literal(
                            self.raw[la - self.base + 1:
                                     la - self.base + 1 + ln].decode("latin-1"))
                        self.i += 1
                        while self.i < len(self.ins) \
                                and self.ins[self.i].addr < la + 1 + ln:
                            self.i += 1
                        if self.cur() and self.cur().op == "call" \
                                and self.cur().args == "00879h":
                            self.i += 1
                    if self.cur() and self.cur().op == "ld" \
                            and self.cur().args.startswith("b,") \
                            and self.cur(1) and self.cur(1).op == "ld" \
                            and self.cur(1).args.startswith("hl,") \
                            and is_imm16(self.cur(1).args[3:]) \
                            and self.cur(2) and self.cur(2).op == "call" \
                            and self.cur(2).args == "00621h":
                        maxlen = h16(self.cur().args[2:])
                        dst = h16(self.cur(1).args[3:]); self.i += 3
                        self.str_ptrs.add(dst)
                        self.str_lens.setdefault(dst, maxlen)
                        return [f"{indent}{self.name(dst)} := "
                                f"{fn}({self.arr_name(base_key)}"
                                f"[{unpar(idx)}]){concat};"]
                    raise ValueError(f"at {self.cur().addr}: "
                                     f"expected string store after {fn} call")
                elif self.cur() and self.cur().op == "call" \
                        and self.cur().args == "0058ch":
                    # arr[idx] OP 'literal': CALL 00579h set the element
                    #   as current string; CALL 0058Ch loads the inline
                    #   literal; CALL 006DFh/006CCh compares (org INSTALL
                    #   lsconfig: IF config[i] <> '' THEN)
                    la = self.cur().addr + 3
                    ln = self.raw[la - self.base]
                    lit = _ppas_str_literal(
                        self.raw[la - self.base + 1:
                                 la - self.base + 1 + ln].decode("latin-1"))
                    self.i += 1
                    while self.i < len(self.ins) \
                            and self.ins[self.i].addr < la + 1 + ln:
                        self.i += 1
                    cmp_ins = self.cur()
                    if cmp_ins is None or cmp_ins.op != "call" \
                            or h16(cmp_ins.args) not in STR_CMPS:
                        raise ValueError(f"at {self.cur().addr}: "
                                         f"expected str cmp after 0058Ch")
                    cop = STR_CMPS[h16(cmp_ins.args)]
                    self.i += 1
                    left = f"{self.arr_name(base_key)}[{unpar(idx)}]"
                    jp = self._cond_jp()
                    return self._finish_condition(
                        jp, start, f"{left} {cop} {lit}", ends, indent,
                        stop_backjump, for_tail)
                else:
                    raise ValueError(f"at {self.cur().addr}: expected len after 00579h")
            elif self.cur() and self.cur().op == "ex" \
                    and self.cur().args == "de,hl" \
                    and self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args.startswith("hl,(") \
                    and self.cur(2) and self.cur(2).op == "ld" \
                    and self.cur(2).args == "(hl),e" \
                    and self.cur(3) and self.cur(3).op == "inc" \
                    and self.cur(4) and self.cur(4).op == "ld" \
                    and self.cur(4).args == "(hl),d":
                # deref store of element address: a VAR pointer param
                #   (np := ptr(addr(arr[idx]))) is a plain assignment
                #   through the parameter pointer; other slots take
                #   the ^ form (store into the pointee's field 0)
                self.i += 1
                slot = h16(self.cur().args[4:-1]); self.i += 4
                self.rec_ptrs.add(slot)
                self.field_evidence.setdefault((slot, 0), ("ptr",))
                if isinstance(base_key, int):
                    # array-of-record base: declare the array global
                    #   (previously only registered via _array_load
                    #   with foff, e.g. the dead initindex loop)
                    self.arrays[base_key] = (lower, f"arr_{base_key:04X}")
                    elem = f"{self.arr_name(base_key)}[{unpar(idx)}]"
                elif base_key and base_key[0] == "field":
                    elem = f"{self.name(base_key[1])}{self._fsel(base_key[1])}{base_key[2]}[{unpar(idx)}]"
                else:
                    elem = f"{self.name(base_key[1])}[{unpar(idx)}]"
                if self.cur_proc and slot in self.cur_proc.params:
                    self.var_slots.add(slot)  # store through -> VAR param
                    return [f"{indent}{self.name(slot)} := ptr(addr({elem}));"]
                return [f"{indent}{self.name(slot)}^ := addr({elem});"]
            elif self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("(") \
                    and self.cur().args.endswith(",hl"):
                # address assignment: v := ptr(addr(arr[idx])) (p_getn)
                slot = h16(self.cur().args[1:-4])
                self.i += 1
                self.alias_slots.pop(slot, None)  # store ends alias
                self.rec_ptrs.add(slot)
                # the pointee is an array element: its size is the
                #   stride, else the fallback max-offset+2 sizing
                #   (6 for a lone f4 access) pollutes the record
                if size is not None:
                    self.new_sizes[("slot", slot)] = size
                if isinstance(base_key, int):
                    self.arrays[base_key] = (lower, f"arr_{base_key:04X}")
                    self.arr_ptr_slots[slot] = base_key
                elif base_key:
                    self.arr_ptr_slots[slot] = base_key[1]
                if isinstance(base_key, int):
                    return [f"{indent}{self.name(slot)} := "
                            f"ptr(addr({self.arr_name(base_key)}[{unpar(idx)}]));"]
                return [f"{indent}{self.name(slot)} := "
                        f"ptr(addr({self.name(base_key[1])}{self._fsel(base_key[1])}{base_key[2]}"
                        f"[{unpar(idx)}]));"]
            else:
                left = self._array_load(base_key, idx, lower, size, is_str, foff)
        if self.cur() and self.cur().op == "ld" and self.cur().args == "h,000h":
            self.i += 1  # byte -> word zero-extend (char/boolean operand)
            self._char_left = True
        not_flag = False
        if self.cur() and self.cur().args == "a,l" and self.cur(1) \
                and self.cur(1).op == "xor" and self.cur(1).args == "001h" \
                and self.cur(2) and self.cur(2).op == "ld" and self.cur(2).args == "l,a":
            self.i += 3  # NOT: LD A,L; XOR 001h; LD L,A
            # NOT binds to the first operand only: wrap it now,
            #   before any AND/OR combine in the push loop below
            left = f"NOT ({left})"
        while self.cur() and self.cur().op == "push" and self.cur().args == "hl":
            if self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args.startswith("hl,(") \
                    and self.cur(2) and self.cur(2).args == "h,000h" \
                    and self.cur(3) and self.cur(3).args == "h,l" \
                    and self.cur(4) and self.cur(4).args == "l,001h":
                # pushed operand is a binary operand, the next value
                #   is a char-pair call argument:
                #   pushed + len(fn(chr(x))) [+ tails]; store
                pushed = left; self.i += 1
                right = self.parse_primary()[1]
                call_expr = self._collect_call(right)
                if self.cur() and self.cur().op == "call" \
                        and self.cur().args == "008dfh":
                    self.i += 1
                    call_expr = f"len({call_expr})"
                    if self.cur() and self.cur().op == "pop" \
                            and self.cur().args == "de" \
                            and self.cur(1) and self.cur(1).op == "add" \
                            and self.cur(1).args == "hl,de":
                        self.i += 2
                        left = f"({pushed} + {call_expr})"
                    else:
                        left = call_expr
                else:
                    left = call_expr
                # fall through to further push tails / store
            if self._push_is_call_arg():
                # call as assignment RHS: (arg; PUSH HL)+ CALL <fn>;
                #   left is the first argument, already parsed
                left = self._collect_call(left)
                if not (self.cur() and (self.cur().op in ("ex", "ret")
                        or (self.cur().op == "ld"
                            and (self.cur().args.startswith("(")
                                 or self.cur().args == "a,l"))
                        or (self.cur().op == "bit"
                            and self.cur().args == "0,l"))):
                    return [f"{indent}{left};"]  # call as a statement
                break
            self.i += 1
            res = self._binary_tail(left)
            if res[0] == "valcond":
                # boolean value combined with a comparison
                _, lval, cres, cop = res
                if not_flag:
                    lval = f"NOT {lval}"
                cond = (f"({unpar(lval)}) {cop} "
                        f"({unpar(cres[1])} {cres[2]} {unpar(cres[3])})")
                jp = self._cond_jp()
                return self._finish_condition(jp, start, cond, ends, indent,
                                              stop_backjump, for_tail)
            if res[0] == "cond":
                if self.cur() and self.cur().op == "ld" \
                        and self.cur().args == "a,l" \
                        and self.cur(1) and self.cur(1).op == "ld" \
                        and self.cur(1).args.startswith("(") \
                        and self.cur(1).args.endswith("),a"):
                    # boolean assignment: LD A,L; LD (slot),A
                    #   (usize := n^.ne > 8)
                    slot = h16(self.cur(1).args[1:self.cur(1).args.index(")")])
                    self.i += 2
                    cond = f"{unpar(res[1])} {res[2]} {unpar(res[3])}"
                    if not_flag:
                        cond = f"NOT {cond}"
                    return [f"{indent}{self.name(slot)} := {cond};"]
                if self.cur() and self.cur().op == "push" and self.cur().args == "hl":
                    # boolean AND of two comparisons: first result pushed,
                    # second comparison, POP DE; LD A,L; AND E; LD L,A
                    self.i += 1
                    if self._is_real_start():
                        # second operand is a real comparison (e.g. freemem > 100.0):
                        # fn-call/triple + PUSH BC/DE/HL tail, handled by
                        # parse_real_expr, which returns ("cond", l, op, r)
                        res2 = self.parse_real_expr()
                        if res2[0] != "cond":
                            raise ValueError("real combine needs a comparison")
                    else:
                        k2, left2 = self.parse_primary()
                        if k2 == "addr":
                            left2 = self._array_load(*left2)
                        if self.cur() and self.cur().op == "ld" \
                                and self.cur().args == "h,000h":
                            self.i += 1
                            self._char_left = True
                        if self.cur() and self.cur().args == "a,l" \
                                and self.cur(1) and self.cur(1).op == "xor" \
                                and self.cur(1).args == "001h" \
                                and self.cur(2) and self.cur(2).op == "ld" \
                                and self.cur(2).args == "l,a":
                            self.i += 3
                            left2 = f"NOT {left2}"
                        if self.cur() and self.cur().op == "pop" \
                                and self.cur().args == "de":
                            # second operand is a boolean value, not a
                            #   comparison: POP DE; LD A,L; AND/OR E; LD L,A
                            self.i += 1
                            self.expect("ld", "a,l")
                            comb = self.cur()
                            if not comb or comb.op not in ("and", "or"):
                                raise ValueError(f"at {comb.addr if comb else 'EOF'}: "
                                                 f"expected and/or, got {comb.op if comb else None}")
                            self.i += 1
                            self.expect("ld", "l,a")
                            # NOT binds to the first operand only:
                            #   NOT ok AND dupkey, not NOT(ok AND dupkey)
                            _first = (f"({unpar(res[1])} {res[2]} "
                                      f"{unpar(res[3])})")
                            if not_flag:
                                _first = f"NOT {_first}"
                            cond = (f"{_first} {comb.op.upper()} "
                                    f"({unpar(left2)})")
                            jp = self._cond_jp()
                            return self._finish_condition(jp, start, cond, ends, indent,
                                                          stop_backjump, for_tail)
                        if self.cur() and self.cur().op == "call" \
                                and self.cur().args == "00579h":
                            # second operand is a string comparison:
                            #   LD HL,addr; CALL 00579h; <right addr>;
                            #   CALL 00579h; CALL <str cmp>
                            self.i += 1
                            k2r, right2 = self.parse_primary()
                            if k2r == "addr":
                                # element address used as a string: no
                                #   load follows, just CALL 00579h
                                right2 = self._render_addr(right2)
                            self.expect("call", "00579h")
                            cmp_ins = self.expect("call")
                            res2 = ("cond", left2,
                                    STR_CMPS[h16(cmp_ins.args)], right2)
                            self.expect("pop", "de")
                            self.expect("ld", "a,l")
                            comb = self.cur()
                            if not comb or comb.op not in ("and", "or"):
                                raise ValueError(f"at {comb.addr if comb else 'EOF'}: "
                                                 f"expected and/or, got {comb.op if comb else None}")
                            self.i += 1
                            self.expect("ld", "l,a")
                            cond = (f"({unpar(res[1])} {res[2]} {unpar(res[3])}) "
                                    f"{comb.op.upper()} "
                                    f"({unpar(res2[1])} {res2[2]} {unpar(res2[3])})")
                            jp = self._cond_jp()
                            return self._finish_condition(jp, start, cond, ends, indent,
                                                          stop_backjump, for_tail)
                        self.expect("push", "hl")
                        res2 = self._binary_tail(left2)
                        if res2[0] == "push":
                            # right operand is an array element load
                            #   (stdkey[n-1].f1): POP DE; CALL <cmps>
                            right2 = self._array_load(*res2[1])
                            self.expect("pop", "de")
                            cmp_ins = self.expect("call")
                            res2 = ("cond", left2,
                                    CMPS[h16(cmp_ins.args)], right2)
                        if res2[0] != "cond":
                            raise ValueError("AND needs two comparisons")
                    self.expect("pop", "de")
                    self.expect("ld", "a,l")
                    comb = self.cur()
                    if not comb or comb.op not in ("and", "or"):
                        raise ValueError(f"at {comb.addr if comb else 'EOF'}: "
                                         f"expected and/or, got {comb.op if comb else None}")
                    self.i += 1
                    self.expect("ld", "l,a")
                    cond = (f"({unpar(res[1])} {res[2]} {unpar(res[3])}) "
                            f"{comb.op.upper()} "
                            f"({unpar(res2[1])} {res2[2]} {unpar(res2[3])})")
                    # chained combines: (a) AND (b) AND (c) ...: each
                    #   further PUSH HL starts another comparison
                    while self.cur() and self.cur().op == "push" \
                            and self.cur().args == "hl":
                        self.i += 1
                        k3, left3 = self.parse_primary()
                        if k3 == "addr":
                            left3 = self._array_load(*left3)
                        self.expect("push", "hl")
                        res3 = self._binary_tail(left3)
                        if res3[0] != "cond":
                            raise ValueError("AND chain needs a comparison")
                        self.expect("pop", "de")
                        self.expect("ld", "a,l")
                        comb = self.cur()
                        if not comb or comb.op not in ("and", "or"):
                            raise ValueError(f"at {comb.addr if comb else 'EOF'}: "
                                             f"expected and/or, got {comb.op if comb else None}")
                        self.i += 1
                        self.expect("ld", "l,a")
                        cond = (f"({cond}) {comb.op.upper()} "
                                f"({unpar(res3[1])} {res3[2]} "
                                f"{unpar(res3[3])})")
                    if self.cur() and self.cur().op == "ld" \
                            and self.cur().args == "a,l" \
                            and self.cur(1) and self.cur(1).op == "ld" \
                            and self.cur(1).args.startswith("(") \
                            and self.cur(1).args.endswith("),a"):
                        slot = h16(self.cur(1).args[1:self.cur(1).args.index(")")])
                        self.i += 2
                        return [f"{indent}{self.name(slot)} := {cond};"]
                    jp = self._cond_jp()
                    return self._finish_condition(jp, start, cond, ends, indent,
                                                  stop_backjump, for_tail)
                jp = self._cond_jp()
                # deref compared with 0 is the compiler's `p = NIL` test
                # (for VAR params it dereferences through the pointer)
                if res[1].endswith("^") and res[3] == "0" and res[2] == "=":
                    cond = f"{res[1][:-1]} = NIL"
                else:
                    cond = f"{unpar(res[1])} {res[2]} {unpar(res[3])}"
                return self._finish_condition(jp, start, cond,
                                              ends, indent, stop_backjump, for_tail)
            left = res[1]
        if self.cur() and self.cur().op in ("inc", "dec") \
                and self.cur().args == "hl" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("(") \
                and self.cur(1).args.endswith("),hl"):
            # succ/pred: LD HL,(x); INC/DEC HL; LD (x),HL
            slot = h16(self.cur(1).args[1:self.cur(1).args.index(")")])
            fn = "succ" if self.cur().op == "inc" else "pred"
            self.i += 2
            return [f"{indent}{self.name(slot)} := {fn}({unpar(left)});"]
        if self.cur() and self.cur().op == "ex" and self.cur().args == "de,hl":
            # store through a VAR pointer: EX DE,HL; LD HL,(slot);
            #   LD (HL),E; INC HL; LD (HL),D
            self.i += 1
            ptr = self.expect("ld")
            slot = h16(ptr.args[4:-1])
            self.expect("ld", "(hl),e")
            if not (self.cur() and self.cur().op == "inc"):
                # byte store through the pointer: no INC/LD (HL),D
                #   (n^.ne := n^.ne + 1: value computed, EX DE,HL,
                #   LD HL,(n); LD (HL),E only)
                self.rec_ptrs.add(slot)
                self.field_evidence.setdefault((slot, 0), ("byte",))
                if re.search(r"\^\.f\d+\s*[+\-*/]", unpar(left)):
                    # field arithmetic: the field is a byte, not char
                    self.byte_arith_fields.add((slot, 0))
                return [f"{indent}{self.name(slot)}^.f0 := {unpar(left)};"]
            self.expect("inc", "hl")
            self.expect("ld", "(hl),d")
            if slot in self.alias_slots:
                # WITH-alias: word store at offset 0 of the aliased
                #   record variable (pe.dr := pdr^)
                self.rec_var_fields.setdefault(
                    (self.alias_slots[slot], 0), ("word",))
                return [f"{indent}{self.name(self.alias_slots[slot])}.f0 "
                        f":= {unpar(left)};"]
            if ("slot", slot) in self.new_sizes:
                # deref store at offset 0: x^.number := v (new(x) seen)
                self.rec_ptrs.add(slot)
                self.field_evidence.setdefault((slot, 0), ("word",))
                return [f"{indent}{self.name(slot)}^.f0 := {unpar(left)};"]
            self.var_slots.add(slot)
            # a bare deref stored into a scalar VAR param is the
            #   word load of field 0 (pdr := path[pp].dr)
            if re.fullmatch(r"(\w+)\^", unpar(left)) \
                    and slot not in self.slot_types:
                left = f"{unpar(left)}.f0"
            return [f"{indent}{self.name(slot)} := {unpar(left)};"]
        tgt = self.cur()
        if tgt.op == "ret" and ins.args.startswith("hl,(") \
                and ins.args.endswith(")"):
            # function result: LD HL,(result_slot); RET (A+ bare-RET
            #   exit; the value was computed into the slot above).
            #   Leave the cursor ON the RET so parse_block's ret
            #   check stops the body -- consuming it let a following
            #   dead block (the initindex buffer loop at 80A1, after
            #   usedrecs' ret) be parsed into the function.
            return []
        if tgt.op == "ld" and tgt.args.startswith("(") and tgt.args.endswith(",hl"):
            self.i += 1
            slot = h16(tgt.args[1:tgt.args.index(")")])
            self.store_vals.setdefault(slot, []).append(unpar(left))
            if left.endswith("^"):
                # deref assignment: WITH temp := root^
                self.rec_ptrs.add(slot)
            self.alias_slots.pop(slot, None)  # any store ends the
            #   WITH-alias window for this slot
            if re.fullmatch(r"\w+", left):
                # pointer alias: v_EFE1 := v_EFDB (WITH n^ DO) --
                #   later accesses through v_EFE1 belong to v_EFDB
                _tgt = {v: k for k, v in self.slots.items()}.get(left)
                if _tgt is not None and _tgt != slot:
                    self.alias_slots[slot] = _tgt
                    # the alias store itself is not source: later
                    #   accesses render through the target
                    return []
            if left.lstrip("-").isdigit() and (v := int(left) & 0xFFFF) >= 0x8000 \
                    and v in self.slots:
                # pointer assignment from a global address:
                #   LD HL,0EFC2h; LD (0EF9Ah),HL  (WITH pe DO: the
                #   compiler aliases the record variable through a
                #   pointer slot; field accesses that follow use
                #   the target record variable directly)
                self.rec_ptrs.add(slot)
                self.alias_slots[slot] = v
                self.addr_alias_map[slot] = v
                self.addr_alias_targets.add(v)
                if not self.slot_types.get(v, "").endswith("ptr"):
                    # global record target (crt: F835 := data) or
                    #   record variable: address-of, not a copy
                    return [f"{indent}{self.name(slot)} := "
                            f"ptr(addr({self.name(v)}));"]
                return [f"{indent}{self.name(slot)} := {self.name(v)};"]
            if left.lstrip("-").isdigit() and (v := int(left) & 0xFFFF) >= 0x8000 \
                    and v != 0xFFFF \
                    and slot not in self.slot_types \
                    and slot not in self.char_slots \
                    and slot not in self.bool_slots:
                # pointer assignment from a global address whose
                #   target slot was never named (crt: F835 := data)
                self.rec_ptrs.add(slot)
                self.alias_slots[slot] = v
                self.addr_alias_map[slot] = v
                self.addr_alias_targets.add(v)
                return [f"{indent}{self.name(slot)} := "
                        f"ptr(addr({self.name(v)}));"]
            # a bare deref stored into a scalar slot is the word load
            #   of field 0 (pdr := path[pp].dr); pointer slots keep
            #   the bare ^ (pointer copy, e.g. VAR record params)
            if re.fullmatch(r"(\w+)\^", unpar(left)) \
                    and slot not in self.slot_types:
                left = f"{unpar(left)}.f0"
            return [f"{indent}{self.name(slot)} := {unpar(left)};"]
        if tgt.op == "ld" and tgt.args == "a,l":
            # char/byte store: LD A,L; LD (slot),A
            self.i += 1
            store = self.expect("ld")
            slot = h16(store.args[1:store.args.index(")")])
            if slot == 0x00E1:
                # compiler builtin: buflen := <integer expr>
                #   (readseq: buflen := maxlen*3-1)
                return [f"{indent}buflen := {unpar(left)};"]
            val = left
            if left.lstrip("-").isdigit():
                v = int(left)
                if 0x20 <= v <= 0x7E:
                    val = _char_literal(v)
                    self.char_slots.add(slot)
                elif v in (0, 1):
                    val = "TRUE" if v == 1 else "FALSE"
                    self.bool_slots.add(slot)
                else:
                    val = f"chr({v})"
                    self.char_slots.add(slot)
            else:
                # byte/char copy from another char slot (e.g. op := ch)
                self.char_slots.add(slot)
                if ", " in left:
                    val = f"chr({unpar(left)})"  # ch := chr(buffer[l,p])
                elif re.fullmatch(r"\(.* [+\-*/] .*\)", left) \
                        and not left.startswith("chr("):
                    # integer arithmetic stored into a char slot
                    #   (select: ch := chr(ord(ch) - 32))
                    val = f"chr({unpar(left)})"
            return [f"{indent}{self.name(slot)} := {val};"]
        if tgt.op == "bit" and tgt.args == "0,l":
            self.i += 1
            jp = self.expect("jp")
            return self._finish_condition(jp, start,
                                          f"NOT({left})" if not_flag else left,
                                          ends, indent, stop_backjump, for_tail)
        if tgt.op == "ld" and tgt.args.startswith("de,") \
                and is_imm16(tgt.args[3:]) \
                and self.cur(1) and self.cur(1).op == "or" \
                and self.cur(1).args == "a" \
                and self.cur(2) and self.cur(2).op == "sbc" \
                and self.cur(2).args == "hl,de" \
                and self.cur(3) and self.cur(3).op == "jp" \
                and self.cur(3).args.split(",")[0] in ("z", "nz", "c", "nc"):
            # direct register comparison: LD HL,(slot); LD DE,imm;
            #   OR A; SBC HL,DE; JP <cond>  (addakey: i <> 1)
            imm = s16(h16(tgt.args[3:]))
            jp_arg = self.cur(3).args.split(",")[0]
            op = {"z": "=", "nz": "<>", "c": "<", "nc": ">="}[jp_arg]
            self.i += 3
            jp = self.expect("jp")
            return self._finish_condition(
                jp, start, f"{unpar(left)} {op} {imm}",
                ends, indent, stop_backjump, for_tail)
        if tgt.op == "call" and tgt.args == "00579h" \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args.startswith("b,") \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,") \
                and is_imm16(self.cur(2).args[3:]) \
                and self.cur(3) and self.cur(3).op == "call" \
                and self.cur(3).args == "00621h":
            # string copy into a global: LD HL,(src); CALL 00579h;
            #   LD B,maxlen; LD HL,dst; CALL 00621h
            dst = h16(self.cur(2).args[3:])
            strlen = h16(self.cur(1).args[2:])
            self.i += 4
            self.str_ptrs.add(dst)
            self.str_lens[dst] = strlen
            name2addr = {v: k for k, v in self.slots.items()}
            if left in name2addr:
                self.str_ptrs.add(name2addr[left])
                self.str_lens.setdefault(name2addr[left], strlen)
            return [f"{indent}{self.name(dst)} := {unpar(left)};"]
        raise ValueError(f"at {tgt.addr}: expected store/test, got {tgt.op} {tgt.args}")

    def _finish_condition(self, jp, start, cond, ends, indent, stop_backjump, for_tail):
        if not jp.args.split(",")[0] in ("z", "nz", "c", "nc"):
            raise ValueError(f"at {jp.addr}: expected conditional JP, got {jp.args}")
        else_t = h16(jp.args.split(",", 1)[1])
        if else_t < start:
            return ("__UNTIL__", cond, else_t)  # backward: REPEAT body start
        j = self.i
        is_while = False
        while j < len(self.ins):
            if self.ins[j].addr == else_t:
                break
            if self.ins[j].op == "jp" and self.ins[j].args == f"{start:05x}h":
                is_while = True
                break
            j += 1
        if is_while:
            body, _ = self.parse_block(ends, indent + "  ", stop_backjump=start)
            return [f"{indent}WHILE {cond} DO", f"{indent}BEGIN"] + body + [f"{indent}END;"]
        then_lines, _ = self.parse_block(ends | {else_t}, indent + "  ",
                                         stop_backjump=stop_backjump, for_tail=for_tail,
                                         stop_uncond=True)
        if self.cur() and self.cur().op == "jp" \
                and self.cur().args == "01eebh" and self.i + 1 < len(self.ins) \
                and else_t == self.cur().addr + 3:
            # halt belongs to the then-block: JP Z skips past it
            self.i += 1
            then_lines = then_lines + [f"{indent}  halt;"]
            if not then_lines[:-1]:
                return [f"{indent}IF {cond} THEN halt;"]
        lines = [f"{indent}IF {cond} THEN", f"{indent}BEGIN"] + then_lines
        # IF with ELSE: then-block ends with an unconditional JP over the
        # else block; without ELSE it falls through to the next statement.
        if self.cur() and self.cur().op == "jp" \
                and not self.cur().args.startswith(("z,", "nz,", "c,", "nc,")) \
                and h16(self.cur().args) < start:
            # backward JP: a WHILE back-jump belonging to an enclosing
            # loop, not an else-skip - leave it unconsumed
            lines.append(f"{indent}END;")
            return lines
        if self.cur() and self.cur().op == "jp" \
                and not self.cur().args.startswith(("z,", "nz,", "c,", "nc,")):
            if self.cur().addr == else_t \
                    and getattr(self, "_uncond_depth", 0) > 0:
                # JP Z targeted this skip JP directly: no ELSE. Inside a
                # stop_uncond parse the skip JP belongs to an enclosing
                # handler (outer IF/ELSE chain, CASE step end) - leave
                # it unconsumed for that handler
                lines.append(f"{indent}END;")
                return lines
            end_t = h16(self.cur().args)
            self.i += 1
            # ELSE target may be a CASE HL restore (ADD HL,DE/BC)
            #   for a CASE whose value load was the IF condition
            while self.cur() and self.cur().op == "add" \
                    and self.cur().args in ("hl,de", "hl,bc"):
                self.i += 1
            else_lines, _ = self.parse_block(ends | {end_t}, indent + "  ",
                                             stop_backjump=stop_backjump,
                                             for_tail=for_tail)
            lines += [f"{indent}END ELSE", f"{indent}BEGIN"] + else_lines
        lines.append(f"{indent}END;")
        return lines

    def parse_for(self, ends, indent):
        if self.cur().args.startswith("hl,("):
            # bound is a variable: LD HL,(slot); PUSH HL; LD HL,imm;
            #   POP DE -- first-loaded bound is the loop start
            lo = self.name(h16(self.cur().args[4:-1])); self.i += 1
            hi = None
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args == "h,000h":
                self.i += 1  # byte slot widening before PUSH
            if self.cur().op == "ld" and self.cur().args == "l,(hl)" \
                    and self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args == "h,000h":
                # byte loop variable: LD L,(HL); LD H,0 dereferences
                #   field 0 of the pointed-to record (FOR i := n^.ne)
                lo = f"{lo}^.f0"
                self.i += 2
        else:
            lo = s16(h16(self.cur().args[3:])); self.i += 1
            hi = None
        self.expect("push", "hl")
        if self.cur().op == "ld" and self.cur().args.startswith("hl,(") \
                and self.cur(1) and self.cur(1).op == "push" \
                and self.cur(1).args == "hl":
            # variable hi with a constant tail: LD HL,(r); PUSH HL;
            #   LD HL,2; POP DE; ADD (r + 2) -- FOR i := ne DOWNTO r+2
            hi_base = self.name(h16(self.cur().args[4:-1])); self.i += 2
            res = self._binary_tail(hi_base)
            if res[0] != "val":
                raise ValueError(f"at {self.cur().addr}: bad for hi")
            hi = res[1]
        elif self.cur().op == "ld" and self.cur().args.startswith("hl,(") \
                and self.cur(1) and self.cur(1).op == "pop" \
                and self.cur(1).args == "de":
            # plain variable hi: LD HL,(slot); POP DE -- FOR i := 1 TO n
            hi = self.name(h16(self.cur().args[4:-1])); self.i += 1
        elif self.cur().op == "ld" and self.cur().args.startswith("hl,(") \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args == "h,000h" \
                and self.cur(2) and self.cur(2).op == "pop" \
                and self.cur(2).args == "de":
            # byte variable hi: LD HL,(slot); LD H,0; POP DE
            hi = self.name(h16(self.cur().args[4:-1])); self.i += 2
        elif self.cur().op == "ld" and self.cur().args.startswith("hl,(") \
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args == "l,(hl)" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args == "h,000h":
            # byte field hi: LD HL,(ptr); LD L,(HL); LD H,0
            #   (FOR i := 1 TO n^.ne), optionally with a constant
            #   tail: PUSH; LD HL,1; POP DE; EX; SBC (n^.ne - 1)
            slot = h16(self.cur().args[4:-1])
            self.rec_ptrs.add(slot)
            self.i += 3
            hi = f"{self.name(slot)}^.f0"
            self.field_evidence.setdefault((slot, 0), ("byte",))
            self.byte_int_fields.add((slot, 0))  # byte field as FOR bound
            if self.cur() and self.cur().op == "push" \
                    and self.cur().args == "hl":
                self.i += 1
                res = self._binary_tail(hi)
                if res[0] != "val":
                    raise ValueError(f"at {self.cur().addr}: bad for hi")
                hi = res[1]
        elif self.cur().op == "ld" and self.cur().args.startswith("hl,") \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "00579h" \
                and self.cur(2) and self.cur(2).op == "call" \
                and self.cur(2).args == "008dfh":
            # len(s): LD HL,(slot) (VAR param) or LD HL,addr (global)
            a = self.cur().args[3:]
            slot = h16(a[1:-1]) if a.startswith("(") else h16(a)
            self.i += 3
            hi = f"len({self.name(slot)})"
            self.str_ptrs.add(slot)
        else:
            bound = s16(h16(self.cur().args[3:])); self.i += 1
            if self.cur() and self.cur().op == "pop" \
                    and self.cur().args == "de" \
                    and self.cur(1) and self.cur(1).op == "ex" \
                    and self.cur(1).args == "de,hl" \
                    and self.cur(2) and self.cur(2).op == "or" \
                    and self.cur(2).args == "a" \
                    and self.cur(3) and self.cur(3).op == "sbc" \
                    and self.cur(3).args == "hl,de":
                # lo with a subtraction tail (FOR i := nodehalf-1
                #   DOWNTO 1): LD HL,8; PUSH; LD HL,1; POP DE; EX;
                #   OR A; SBC; PUSH; LD HL,1; POP DE; CALL
                lo = f"({lo} - {bound})"; self.i += 4
                self.expect("push", "hl")
                if self.cur().op == "ld" and self.cur().args.startswith("hl,("):
                    # hi is a variable: FOR i := n-1 DOWNTO m
                    hi = self.name(h16(self.cur().args[4:-1])); self.i += 1
                else:
                    hi = s16(h16(self.cur().args[3:])); self.i += 1
                    self.max_bound = hi if self.max_bound is None \
                        else max(self.max_bound, hi)
            elif self.cur() and self.cur().op == "pop" \
                    and self.cur().args == "de" \
                    and self.cur(1) and self.cur(1).op == "add" \
                    and self.cur(1).args == "hl,de" \
                    and self.cur(2) and self.cur(2).op == "push" \
                    and self.cur(2).args == "hl":
                # lo with a constant tail (FOR i := r + 1 TO 8):
                #   LD HL,(r); PUSH; LD HL,1; POP DE; ADD; PUSH;
                #   LD HL,8; POP DE; CALL
                lo = f"({lo} + {bound})"; self.i += 3
                if self.cur().op == "ld" and self.cur().args.startswith("hl,("):
                    # hi is a variable (0x44F1: FOR i := n+1 TO m)
                    hi = self.name(h16(self.cur().args[4:-1])); self.i += 1
                else:
                    hi = s16(h16(self.cur().args[3:])); self.i += 1
                    self.max_bound = hi if self.max_bound is None \
                        else max(self.max_bound, hi)
            elif self.cur() and self.cur().op == "push" \
                    and self.cur().args == "hl":
                # computed hi: LD HL,5; PUSH; LD HL,1; POP DE; EX/SBC
                self.i += 1
                res = self._binary_tail(str(bound))
                if res[0] != "val":
                    raise ValueError(f"at {self.cur().addr}: bad for hi")
                hi = res[1]
            elif hi is None:
                hi = bound
            else:
                lo = bound  # slot-hi form: LD HL,(hi); PUSH; LD HL,lo
            self.max_bound = bound if self.max_bound is None \
                else max(self.max_bound, bound)
        self.expect("pop", "de")
        downto = h16(self.cur().args) == 0x06B5; self.i += 1
        guard = self.cur().addr
        self.expect("ld", "a,d"); self.expect("or", "e")
        exit_t = h16(self.expect("jp").args[2:])
        self.expect("push", "de")
        if self.cur().op == "ld" and self.cur().args == "a,l":
            # byte loop variable (enum): LD A,L; LD (slot),A
            self.i += 1
            a = self.expect("ld").args
            slot = h16(a[1:a.index(")")])
            self.enum_vars.add(slot)
            self.enum_var_names.add(self.name(slot))
        else:
            a = self.cur().args; slot = h16(a[1:a.index(")")]); self.i += 1  # LD (slot),HL
        if isinstance(lo, int) and isinstance(hi, int):
            self.for_bounds[slot] = (lo, hi)
        body, _ = self.parse_block(ends | {exit_t}, indent + "  ", for_tail=(slot, guard))
        if slot in self.enum_vars and isinstance(lo, int) and isinstance(hi, int):
            en = _enum_type_name(self)
            lo, hi = _enum_member(lo, en), _enum_member(hi, en)
        return [f"{indent}FOR {self.name(slot)} := {lo} {'DOWNTO' if downto else 'TO'} {hi} DO",
                f"{indent}BEGIN"] + body + [f"{indent}END;"]

    def _parse_string_literal(self):
        """At CALL 017EAh: consume it, read length byte + chars from raw
        bytes. The literal desyncs z80dasm, so re-disassemble the tail
        from the raw bytes after the literal + its CALL tail."""
        self.i += 1
        off = self.cur().addr - self.base
        ln = self.raw[off]
        text = self.raw[off + 1:off + 1 + ln].decode("ascii", errors="replace")
        end_addr = self.base + off + 1 + ln
        # tail: CALL 01E2Ah (write) or CALL 017FDh; CALL 01E2Ah (writeln)
        #   ({$I-} omits the CALL 01E2Ah suffix: only the CALL 017FDh
        #   itself, so the +6 must be conditional — else a following
        #   JP 01EEBh (halt) is swallowed)
        after = self.raw[off + 1 + ln:off + 1 + ln + 3]
        nxt = self.raw[off + 1 + ln + 3:off + 1 + ln + 6]
        if after == b"\xcd\xfd\x17":
            end_addr += 6 if nxt == b"\xcd\x2a\x1e" else 3
            self._lit_done, self._lit_writeln = True, True
        elif after == b"\xcd\x2a\x1e":
            end_addr += 3
            self._lit_done, self._lit_writeln = True, False
        else:  # literal is one of several write args: no tail yet
            self._lit_done, self._lit_writeln = False, False
        if not self.cur() or self.cur().addr != end_addr:
            self.ins = self._resync_from(end_addr)
        return f"'{text}'"

    def _parse_cmp_literal(self):
        """At CALL 0058Ch: read the embedded string literal from raw bytes
        and re-disassemble from the following instruction (z80dasm desyncs
        on the length byte). Returns the Pascal string literal."""
        call = self.cur()
        off = call.addr + 3 - self.base  # first byte after CALL 0058Ch
        ln = self.raw[off]
        text = self.raw[off + 1:off + 1 + ln].decode("ascii", errors="replace")
        end_addr = call.addr + 3 + 1 + ln
        self.i += 1  # consume the CALL 0058Ch
        if not self.cur() or self.cur().addr != end_addr:
            self.ins = self._resync_from(end_addr)
        return f"'{text}'"

    def _resync_from(self, end_addr):
        """Re-disassemble from end_addr, but keep the old tail from
        the first address where the new decode and the old decode
        agree again: the old tail may hold collect_procs-spliced
        prologues (0x2934) that a fresh resync decode desyncs past."""
        new = disasm_bytes(
            self.raw[end_addr - self.base:], end_addr, "resync")
        existing = {x.addr: x for x in self.ins if x.addr >= end_addr}
        match = next((x for x in new if x.addr in existing
                      and existing[x.addr].op == x.op
                      and existing[x.addr].args == x.args), None)
        if match is not None:
            return self.ins[:self.i] \
                + [x for x in new if x.addr < match.addr] \
                + [x for x in self.ins if x.addr >= match.addr]
        return self.ins[:self.i] + new

    def _parse_str_expr(self, indent):
        """String expression assignment: LD HL,addr; CALL 00579h
        (current string = LHS), then terms joined by CALL 00879h
        (concat), ending LD B,maxlen; LD HL,dst; CALL 00621h.
        Terms: function calls (first arg via parse_primary, rest via
        _collect_call), array char loads with a binary tail, char
        literals (LD HL,imm; LD H,L; LD L,1), and chr(...) wrappers
        (LD H,L; LD L,1; PUSH HL after a value)."""
        lhs_slot = h16(self.cur().args[3:]); self.i += 2
        self.str_ptrs.add(lhs_slot)
        expr = self.name(lhs_slot)
        if self.cur() and self.cur().op == "call" \
                and self.cur().args == "008dfh":
            # len(s) as a call argument: CALL 008DFh; PUSH HL; CALL <fn>
            self.i += 1
            if self.cur() and self.cur().op == "push" \
                    and self.cur().args == "hl":
                self.i += 1
                if self.cur() and self.cur().op == "ld" \
                        and self.cur().args.startswith("hl,(") \
                        and self.cur(1) and self.cur(1).args == "h,000h" \
                        and self.cur(2) and self.cur(2).args == "h,l":
                    # second argument is a char-pair load
                    second = self.parse_primary()[1]
                    entry = h16(self.expect("call").args)
                    fn = self.sym.get(entry, f"proc_{entry:04X}")
                    return [f"{indent}{fn}(len({expr}), {second});"]
                if self.cur() and self.cur().op == "call":
                    entry = h16(self.cur().args); self.i += 1
                    fn = self.sym.get(entry, f"proc_{entry:04X}")
                    return [f"{indent}{fn}(len({expr}));"]
                # len(s) + tail (len(prompt)+2), then PUSH; CALL
                res = self._binary_tail(f"len({expr})")
                if self.cur() and self.cur().op == "push" \
                        and self.cur().args == "hl":
                    self.i += 1
                    if self.cur() and self.cur().op == "ld" \
                            and self.cur().args.startswith("hl,(") \
                            and self.cur(1) and self.cur(1).args == "h,000h" \
                            and self.cur(2) and self.cur(2).args == "h,l":
                        second = self.parse_primary()[1]
                        entry = h16(self.expect("call").args)
                        fn = self.sym.get(entry, f"proc_{entry:04X}")
                        return [f"{indent}{fn}({unpar(res[1])}, {second});"]
                    entry = h16(self.cur().args); self.i += 1
                    fn = self.sym.get(entry, f"proc_{entry:04X}")
                    return [f"{indent}{fn}({unpar(res[1])});"]
            expr = f"len({expr})"
        # string-first-arg call: LD HL,addr; PUSH HL ...; LD HL,addr;
        #   CALL <fn> (val(s,n,p); the string is the current string)
        # or a bare call on the current string (upcase(x): CALL fn,
        #   result in the current string)
        if self.cur() and self.cur().op == "ld" \
                and self.cur().args.startswith("hl,") \
                and self.cur(1) and self.cur(1).op == "push" \
                and self.cur(1).args == "hl" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("hl,") \
                and self.cur(3) and self.cur(3).op in ("push", "call"):
            # (array addresses have POP DE after the second LD HL)
            args = [self.name(lhs_slot)]
            while self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("hl,") \
                    and self.cur(1) and self.cur(1).op == "push":
                args.append(self.name(h16(self.cur().args[4:-1]))
                            if self.cur().args.startswith("hl,(")
                            else self.name(h16(self.cur().args[3:])))
                self.i += 2
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("hl,"):
                args.append(self.name(h16(self.cur().args[4:-1]))
                            if self.cur().args.startswith("hl,(")
                            else self.name(h16(self.cur().args[3:])))
                self.i += 1
            if self.cur() and self.cur().op == "call":
                entry = h16(self.cur().args)
                fn = {0x1D58: "val"}.get(entry) or self.sym.get(
                    entry, f"proc_{entry:04X}")
                self.i += 1
                return [f"{indent}{fn}({', '.join(args)});"]
        if self.cur() and self.cur().op == "call" \
                and h16(self.cur().args) in self.procs:
            fn = self.sym.get(h16(self.cur().args),
                              f"proc_{h16(self.cur().args):04X}")
            self.i += 1
            expr = f"{fn}({expr})"
            # result stays in the current string; fall to the store
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("b,"):
                pass
            else:
                raise ValueError(f"at {self.cur().addr}: expected string "
                                 f"store after {fn}, got "
                                 f"{self.cur().op} {self.cur().args}")
            dst = h16(self.cur(1).args[3:]); maxlen = h16(self.cur().args[2:])
            self.i += 3
            self.str_ptrs.add(dst)
            # a function result into a temp (keyseq -> v_F7F8): the
            #   LD B,maxlen here is authoritative; a smaller earlier
            #   length for the slot (its str12 identity) would
            #   reject the str_48 assignment
            self.str_lens[dst] = max(self.str_lens.get(dst, 0), maxlen)
            return [f"{indent}{self.name(dst)} := {expr};"]
        while True:
            if self.cur() and self.cur().op == "ld" \
                    and self.cur().args.startswith("b,"):
                break  # store follows (no more concat terms)
            term = self._parse_str_term()
            expr = f"({expr} + {term})"
            if self.cur() and self.cur().op == "call" \
                    and self.cur().args == "00879h":
                self.i += 1
                continue
            break
        # store: LD B,maxlen; LD HL,dst; CALL 00621h
        if not (self.cur() and self.cur().op == "ld"
                and self.cur().args.startswith("b,")
                and self.cur(1) and self.cur(1).op == "ld"
                and self.cur(1).args.startswith("hl,")
                and self.cur(2) and self.cur(2).op == "call"
                and self.cur(2).args == "00621h"):
            raise ValueError(f"at {self.cur().addr}: expected string store, "
                             f"got {self.cur().op} {self.cur().args}")
        dst = h16(self.cur(1).args[3:]); maxlen = h16(self.cur().args[2:])
        self.i += 3
        self.str_ptrs.add(dst)
        self.str_lens.setdefault(dst, maxlen)
        return [f"{indent}{self.name(dst)} := {expr};"]

    def _parse_str_term(self):
        ins = self.cur()
        # char literal: LD HL,imm; LD H,L; LD L,1; PUSH HL
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).args == "h,l" \
                and self.cur(2) and self.cur(2).args == "l,001h" \
                and self.cur(3) and self.cur(3).op == "push":
            v = s16(h16(ins.args[3:]))
            self.i += 4
            return _char_literal(v) if 0x20 <= v <= 0x7E else f"chr({v})"
        res = self.parse_primary()
        if res[0] == "addr":
            term = self._array_load(*res[1])
        else:
            term = res[1]
        if self.cur() and self.cur().args == "h,000h":
            self.i += 1
        # chr(...) wrapper: LD H,L; LD L,1; PUSH HL
        if self.cur() and self.cur().args == "h,l" \
                and self.cur(1) and self.cur(1).args == "l,001h" \
                and self.cur(2) and self.cur(2).op == "push":
            self.i += 3
            return f"chr({unpar(term)})"
        # function call: first arg parsed, PUSH HL sequence follows
        if self.cur() and self.cur().op == "push" \
                and self.cur().args == "hl":
            if self._push_is_call_arg():
                return self._collect_call(term)
            # binary tail: PUSH HL; LD HL,imm; POP DE; EX/SBC/ADD
            self.i += 1
            r = self._binary_tail(term)
            if r[0] != "val":
                raise ValueError(f"at {self.cur().addr}: bad str term tail")
            term = r[1]
            if self.cur() and self.cur().args == "h,l" \
                    and self.cur(1) and self.cur(1).args == "l,001h" \
                    and self.cur(2) and self.cur(2).op == "push":
                self.i += 3
                return f"chr({unpar(term)})"
            return term
        return term

    def _parse_str_char_cmp(self):
        """At `LD HL,addr; CALL 00579h; LD HL,code; LD H,L; LD L,1;
        PUSH HL; CALL <str cmp>`: return `name(addr) <op> '<char>'`."""
        slot = h16(self.cur().args[3:])
        code = h16(self.cur(2).args[3:])
        cmp_ins = self.cur(6)
        self.i += 7
        self.str_ptrs.add(slot)
        return f"{self.name(slot)} {STR_CMPS[h16(cmp_ins.args)]} {_char_literal(code)}"

    def _real_write_arg(self, left):
        """Consume the real write-argument tail (PUSH BC; PUSH DE; PUSH HL;
        LD HL,width; PUSH HL; LD HL,precision; CALL 017A9h) and format
        'expr:w:p' - bare 'expr' for the no-width form (18 / 0FFFFh)."""
        self.expect("push", "bc")
        self.expect("push", "de")
        self.expect("push", "hl")
        width = s16(h16(self.expect("ld").args[3:]))
        self.expect("push", "hl")
        prec = s16(h16(self.expect("ld").args[3:]))
        self.expect("call", "017a9h")
        return f"{unpar(left)}:{width}:{prec}" if prec != -1 else unpar(left)

    def _parse_write_value(self):
        res = self.parse_primary()
        if res[0] == "fieldaddr":
            # fixed-record string field written via the 0x5DA5 copy
            #   helper island: ("fieldaddr", slot, off, count)
            kind, left = "val", f"{self.name(res[1])}^.f{res[2]}"
        else:
            kind, left = res[0], res[1]
        if kind == "addr":
            left = self._array_load(*left)
        return left

    def _is_call_write_arg(self):
        # lookahead: address/value setup (LD/PUSH/POP/ADD/DEC/INC only)
        #   ending in CALL <proc with result slot>; the first CALL met
        #   decides (width calls 01756h/017DAh are not procs)
        j = self.i
        while j < len(self.ins) and j - self.i < 40:
            ins = self.ins[j]
            if ins.op == "call":
                return h16(ins.args) in self.procs \
                    and self.procs[h16(ins.args)].result_slot is not None
            if ins.op not in ("ld", "push", "pop", "add", "dec", "inc",
                              "ex", "or", "sbc"):
                return False
            j += 1
        return False

    def parse_write(self, indent, preloaded=False, file_slot=None,
                    preloaded_real=None, pre_str_slot=None,
                    pre_str_text=None):
        if preloaded:
            left = self._parse_write_value()
            self.expect("call", "014dch")
            self.expect("push", "hl")
            width = s16(h16(self.cur().args[3:])); self.i += 1
            self.expect("call", "01756h")
            # width 0 is the compiler's no-width default for integers
            args, writeln = [f"{unpar(left)}:{width}" if width
                             else unpar(left)], False
        elif preloaded_real is not None:
            # real expression computed before CALL 014DCh (e.g.
            #   ifree - freemem:0:0, ' bytes used, ', freemem:0:0, ...):
            #   CALL 014DCh; PUSH BC; PUSH DE; PUSH HL;
            #   LD HL,width; PUSH HL; LD HL,prec; CALL 017A9h
            self.expect("call", "014dch")
            args, writeln = [self._real_write_arg(preloaded_real)], False
        elif file_slot is not None:
            # file write: LD HL,f; CALL 014FBh (already verified)
            self.i += 2
            args, writeln = [], False
        elif pre_str_slot is not None:
            # first arg is a string variable set as current string before
            #   the prologue: LD HL,s; CALL 00579h; CALL 014DCh;
            #   LD HL,width; CALL 017DAh (e.g. writeln(inname, ' ...'))
            self.str_ptrs.add(pre_str_slot)
            self.expect("call", "014dch")
            width = s16(h16(self.cur().args[3:])); self.i += 1
            self.expect("call", "017dah")
            args, writeln = [f"{self.name(pre_str_slot)}:{width}" if width
                             else self.name(pre_str_slot)], False
        elif pre_str_text is not None:
            # first arg is an embedded literal in the code stream
            self.expect("call", "014dch")
            width = s16(h16(self.cur().args[3:])); self.i += 1
            self.expect("call", "017dah")
            args, writeln = [f"{pre_str_text}:{width}" if width
                             else pre_str_text], False
        else:
            self.expect("call", "014dch")
            args, writeln = [], False
        while True:
            ins = self.cur()
            if ins.op == "call" and ins.args == "014dch":
                break  # bare writeln; (prologue + 017FDh only)
            if ins.op == "call" and ins.args == "017fdh":
                # newline: the writeln is complete; only the {$I+}
                #   `call 01E2Ah` suffix can follow (it is not a
                #   statement). Anything else (JP 01EEBh = halt,
                #   else-skip JP, RET) belongs to the next statement.
                writeln = True; self.i += 1
                if self.cur() and self.cur().op == "call" \
                        and self.cur().args == "01e2ah":
                    self.i += 1
                break
            elif ins.op == "call" and ins.args == "01e2ah":
                self.i += 1
                break
            elif ins.op == "call" and ins.args == "017eah":
                args.append(self._parse_string_literal())
                if self._lit_done:
                    writeln = self._lit_writeln
                    break
            elif ins.op == "call" and ins.args == "0058ch":
                # literal with width: CALL 0058Ch; <literal>; <width expr>;
                #   CALL 017DAh; CALL 01E2Ah
                lit = self._parse_cmp_literal()
                _, width = self.parse_expr()
                self.expect("call", "017dah")
                args.append(f"{lit}:{unpar(width)}")
            elif self._is_real_start():
                # real argument (load, fn call, literal, or expression):
                #   <expr>; PUSH BC; PUSH DE; PUSH HL; LD HL,width;
                #   PUSH HL; LD HL,precision; CALL 017A9h.
                # No-width form uses 18 / 0FFFFh.
                res = self.parse_real_expr(write_arg=True)
                if res[0] != "val":
                    raise ValueError(f"at {ins.addr}: comparison as write arg")
                args.append(self._real_write_arg(res[1]))
            elif ins.op == "ld" and self.cur(1) and self.cur(1).op == "call" \
                    and self.cur(1).args == "01752h":
                # char literal write: LD HL,imm; CALL 01752h
                code = h16(ins.args[3:])
                self.i += 2
                args.append(_char_literal(code))
            elif ins.op == "ld" and ins.args.startswith("hl,(") \
                    and self.cur(1) and self.cur(1).op == "ld" \
                    and self.cur(1).args == "h,000h" \
                    and self.cur(2) and self.cur(2).op == "ld" \
                    and self.cur(2).args == "h,l" \
                    and self.cur(3) and self.cur(3).op == "ld" \
                    and self.cur(3).args == "l,001h" \
                    and self.cur(4) and self.cur(4).op == "push" \
                    and self.cur(5) and self.cur(5).op == "call" \
                    and h16(self.cur(5).args) in self.procs \
                    and self.procs[h16(self.cur(5).args)].result_slot is not None:
                # char-pair function argument: <char>; LD H,L; LD L,1;
                #   PUSH HL; CALL <fn>; LD HL,width; CALL 017DAh
                slot = h16(ins.args[4:-1]); self.i += 5
                call = self.expect("call")
                fname = self.sym.get(self.procs[h16(call.args)].entry,
                                     f"proc_{self.procs[h16(call.args)].entry:04X}")
                if self.cur().op == "ld" and self.cur(1) \
                        and self.cur(1).op == "call" \
                        and self.cur(1).args == "017dah":
                    width = s16(h16(self.cur().args[3:])); self.i += 2
                    args.append(f"{fname}({self.chr_of(slot)}):{width}" if width
                                else f"{fname}({self.chr_of(slot)})")
                else:
                    self.expect("push", "hl")
                    width = s16(h16(self.cur().args[3:])); self.i += 1
                    self.expect("call", "01756h")
                    args.append(f"{fname}({self.chr_of(slot)}):{width}" if width
                                else f"{fname}({self.chr_of(slot)})")
            elif self._is_call_write_arg():
                # function call as write argument:
                #   (<arg>; PUSH HL)+ CALL <proc>; LD HL,width; CALL 017DAh
                #   (string result) or PUSH HL; LD HL,width; CALL 01756h
                call_args = []
                while True:
                    kind, a = self.parse_primary()
                    if kind == "addr":
                        a = self._array_load(*a)
                    if self.cur() and self.cur().op == "ld" \
                            and self.cur().args == "h,000h":
                        self.i += 1  # byte argument widening
                    while self.cur() and self.cur().op == "push" \
                            and self.cur().args == "hl":
                        # binary tail: PUSH HL; <right>; POP DE; <op>.
                        #   The right operand may be a field load, so
                        #   no fixed distance; try _binary_tail and
                        #   restore if it is not a binary op
                        save = self.i
                        self.i += 1
                        try:
                            _, a = self._binary_tail(a)
                        except ValueError:
                            self.i = save
                            break
                    call_args.append(unpar(a))
                    self.expect("push", "hl")
                    if self.cur().op == "call" and h16(self.cur().args) in self.procs \
                            and self.procs[h16(self.cur().args)].result_slot is not None:
                        break
                call = self.expect("call")
                fname = self.sym.get(self.procs[h16(call.args)].entry,
                                     f"proc_{self.procs[h16(call.args)].entry:04X}")
                if self.cur().op == "ld" and self.cur(1) \
                        and self.cur(1).op == "call" and self.cur(1).args == "017dah":
                    width = s16(h16(self.cur().args[3:])); self.i += 2
                    args.append(f"{fname}({', '.join(call_args)}):{width}" if width
                                else f"{fname}({', '.join(call_args)})")
                else:
                    self.expect("push", "hl")
                    width = s16(h16(self.cur().args[3:])); self.i += 1
                    self.expect("call", "01756h")
                    args.append(f"{fname}({', '.join(call_args)}):{width}" if width
                                else f"{fname}({', '.join(call_args)})")
            else:
                if ins.op == "ld" and ins.args.startswith("hl,(") \
                        and self.cur(1) and self.cur(1).op == "ld" \
                        and self.cur(1).args.startswith("de,") \
                        and is_imm16(self.cur(1).args[3:]) \
                        and self.cur(2) and self.cur(2).op == "add" \
                        and self.cur(2).args == "hl,de" \
                        and self.cur(3) and self.cur(3).op == "call" \
                        and self.cur(3).args == "00579h" \
                        and self.cur(4) and self.cur(4).op == "call" \
                        and h16(self.cur(4).args) in self.procs \
                        and self.procs[h16(self.cur(4).args)].result_slot is not None:
                    # function call as write argument with a string
                    #   field as its only argument, passed via the
                    #   current string (hexseq(gxyls), keyseq(...)):
                    #   LD HL,(ptr); LD DE,off; ADD; CALL 00579h;
                    #   CALL <fn>; LD HL,width; CALL 017DAh
                    #   (slot 0F835h is a WITH alias to global data;
                    #   offsets 64/65/66/75/80 are datarec fields)
                    fslot = h16(ins.args[4:-1]); foff = h16(self.cur(1).args[3:])
                    self.field_evidence.setdefault((fslot, foff), ("str", 0))
                    self.i += 4
                    call = self.expect("call")
                    fname = self.sym.get(self.procs[h16(call.args)].entry,
                                         f"proc_{self.procs[h16(call.args)].entry:04X}")
                    if self.cur().op == "ld" and self.cur(1) \
                            and self.cur(1).op == "call" \
                            and self.cur(1).args == "017dah":
                        width = s16(h16(self.cur().args[3:])); self.i += 2
                        args.append(f"{fname}({self.name(fslot)}^.f{foff}):{width}" if width
                                    else f"{fname}({self.name(fslot)}^.f{foff})")
                    else:
                        self.expect("push", "hl")
                        width = s16(h16(self.cur().args[3:])); self.i += 1
                        self.expect("call", "01756h")
                        args.append(f"{fname}({self.name(fslot)}^.f{foff}):{width}" if width
                                    else f"{fname}({self.name(fslot)}^.f{foff})")
                    continue
                if ins.op == "ld" and ins.args.startswith("hl,") \
                        and is_imm16(ins.args[3:]) \
                        and h16(ins.args[3:]) >= 0x8000 \
                        and self.cur(1) and self.cur(1).op == "call" \
                        and self.cur(1).args == "00579h" \
                        and self.cur(2) and self.cur(2).op == "ld" \
                        and self.cur(2).args.startswith("hl,") \
                        and is_imm16(self.cur(2).args[3:]) \
                        and self.cur(3) and self.cur(3).op == "call" \
                        and self.cur(3).args == "017dah":
                    # string variable as write argument:
                    #   LD HL,slot; CALL 00579h; LD HL,width; CALL 017DAh
                    slot = h16(ins.args[3:])
                    width = s16(h16(self.cur(2).args[3:])); self.i += 4
                    self.str_ptrs.add(slot)
                    args.append(f"{self.name(slot)}:{width}" if width
                                else self.name(slot))
                    continue
                left = self._parse_write_value()
                if self.cur() and self.cur().op == "ld" \
                        and self.cur().args == "h,000h":
                    self.i += 1  # byte/char load: LD HL,(slot); LD H,0
                    self._char_left = True
                if self.cur() and self.cur().op == "push" \
                        and self.cur().args == "hl" \
                        and self.cur(1) and self.cur(1).op == "ld" \
                        and self.cur(1).args.startswith("hl,") \
                        and is_imm16(self.cur(1).args[3:]) \
                        and self.cur(2) and self.cur(2).op == "pop" \
                        and self.cur(2).args == "de" \
                        and self.cur(3) and self.cur(3).op == "call" \
                        and h16(self.cur(3).args) in (0x0734, 0x074E, 0x077F):
                    # write arg scaled by a runtime arithmetic helper:
                    #   <left>; PUSH HL; LD HL,const; POP DE;
                    #   CALL 0074Eh (DIV) / 00734h (MUL) / 0077Fh (MOD)
                    #   (org: writeln('...',(cc+9) DIV 10,...))
                    right = str(s16(h16(self.cur(1).args[3:])))
                    op = {0x0734: "*", 0x074E: "DIV",
                          0x077F: "MOD"}[h16(self.cur(3).args)]
                    self.i += 4
                    left = f"({unpar(left)} {op} {right})"
                    self._write_chr = False
                if self.cur() and self.cur().op == "push" \
                        and self.cur().args == "hl" \
                        and self.cur(1) and self.cur(1).op == "ld" \
                        and self.cur(1).args.startswith("hl,") \
                        and is_imm16(self.cur(1).args[3:]) \
                        and self.cur(2) and self.cur(2).op == "pop" \
                        and self.cur(2).args == "de" \
                        and self.cur(3) and self.cur(3).op == "add" \
                        and self.cur(3).args == "hl,de":
                    # chr(field + 64): PUSH HL; LD HL,64; POP DE;
                    #   ADD HL,DE; CALL 01752h
                    self.i += 1
                    kind, left = self._binary_tail(left)
                    self._write_chr = True
                    # left is 'v_F16F^.f12 + 64': the first operand is
                    # the field; a byte field in arithmetic is byte,
                    # not boolean
                    m = re.match(r"(\w+)\^?\.f(\d+)", unpar(left))
                    if m:
                        name2addr = {v: k for k, v in self.slots.items()}
                        if m.group(1) in name2addr:
                            self.byte_arith_fields.add(
                                (name2addr[m.group(1)], int(m.group(2))))
                if self.cur() and self.cur().op == "call" \
                        and self.cur().args == "00579h" and left.endswith("^"):
                    # string through a dereferenced field-0 pointer:
                    #   deref; CALL 00579h; LD HL,width; CALL 017DAh
                    self.i += 1
                    width = s16(h16(self.cur().args[3:])); self.i += 1
                    self.expect("call", "017dah")
                    args.append(left + ".f0^" if width == 0
                                else f"{left}.f0^:{width}")
                elif self.cur() and self.cur().op == "call" \
                        and self.cur().args == "01752h":
                    # char/byte value write: <value>; CALL 01752h
                    self.i += 1
                    args.append(f"chr({unpar(left)})" if getattr(self, "_write_chr", False)
                                else unpar(left))
                    self._write_chr = False
                elif self.cur() and self.cur().op == "ld" \
                        and self.cur().args.startswith("hl,") \
                        and is_imm16(self.cur().args[3:]) \
                        and self.cur(1) and self.cur(1).op == "call" \
                        and self.cur(1).args == "017dah":
                    # char-array field write: LD HL,width; CALL 017DAh
                    width = s16(h16(self.cur().args[3:])); self.i += 2
                    args.append(f"{unpar(left)}:{width}" if width
                                else unpar(left))
                else:
                    if left.endswith("^") and ".f" not in left:
                        # bare deref written as integer: field 0 of the
                        # pointee (write(x^.number:8))
                        left += ".f0"
                    # a byte field written as an integer is byte,
                    #   not boolean (crt: writeln(pa1, width)); the
                    #   access slot and the alias target both need
                    #   the mark (evidence is keyed by access slot)
                    _m = re.fullmatch(r"(\w+)\^?\.f(\d+)", unpar(left))
                    if _m and self.slots.get(_m.group(1)) is not None:
                        _a = self.slots[_m.group(1)]
                        _off = int(_m.group(2))
                        if self.field_evidence.get((_a, _off), (None,))[0] == "byte" \
                                or self.field_evidence.get(
                                    (self.alias_slots.get(_a, _a), _off),
                                    (None,))[0] == "byte":
                            self.byte_int_fields.add((_a, _off))
                            self.byte_int_fields.add(
                                (self.alias_slots.get(_a, _a), _off))
                            # evidence may be keyed by the alias
                            #   source slot instead of the target
                            self.byte_int_fields.update(
                                (s, _off) for s, t in self.alias_slots.items()
                                if t == _a)
                    self.expect("push", "hl")
                    width = s16(h16(self.cur().args[3:])); self.i += 1
                    self.expect("call", "01756h")
                    args.append(f"{unpar(left)}:{width}" if width
                                else unpar(left))
        kw = "writeln" if writeln else "write"
        if writeln and not args:
            return [f"{indent}{kw}({self.name(file_slot)});"] if file_slot is not None \
                else [f"{indent}writeln;"]
        if file_slot is not None:
            return [f"{indent}{kw}({self.name(file_slot)}, {', '.join(args)});"]
        return [f"{indent}{kw}({', '.join(args)});"]


def load_sym(path):
    """ZSID-style SYM file: 'XXXX name' per line, address = hex slot
    address. Blank lines and ';'/'#' comments are skipped."""
    sym = {}
    for line in open(path, encoding="ascii", errors="replace"):
        line = line.strip()
        if not line or line.startswith((";", "#")):
            continue
        parts = line.split()
        if len(parts) != 2 or not re.fullmatch(r"[0-9A-Fa-f]{4}", parts[0]):
            raise ValueError(f"bad SYM line: {line!r}")
        sym[int(parts[0], 16)] = parts[1]
    return sym


def _nil_ptr_evidence(dec, slot, off):
    """Positive evidence that a word field is a pointer, used to
    decide whether a `:= 0` store is NIL: the field is dereferenced
    (chain load) or compared with a pointer variable. Integer
    fields (nfre := 0) have neither. Evidence is per offset, not
    per slot: f483 is dereferenced through other pointers (v_F071)
    even when this slot (v_F028) only stores NIL. field_assign
    "ptr" is not evidence: arithmetic stores (f178 - 1) and
    field-to-field copies look pointer-like but are integers."""
    return (slot, off) in getattr(dec, "deref_fields", set()) \
        or (slot, off) in getattr(dec, "field_ptr_cmp", {}) \
        or any(o == off for (_, o) in getattr(dec, "deref_fields", set())) \
        or any(o == off for (_, o) in getattr(dec, "field_ptr_cmp", {}))


def synthesize_records(dec, warn=True):
    """Reconstruct record types and pointer slot types from parse
    evidence. A field type is ('rec', size) or ('str', n) or a scalar
    name; slot_size maps a pointer slot to the size of its record.
    Seeds: new_sizes (slot/field). Propagation to a fixpoint over
    store_vals (WITH temp := root^), field_assign_val (lastline :=
    firstline), and call_arg_vals (traverse(v_FC69) -> param size)."""
    name2addr = {v: k for k, v in dec.slots.items()}
    slot_size = {k[1]: sz for k, sz in dec.new_sizes.items()
                 if k[0] == "slot"}
    ftype = {}  # (size, offset) -> ('rec', size) | ('str', n) | 'integer'|'boolean'
    # seeds run inside the fixpoint: a slot may only gain its size
    # from propagation (WITH temp := root^), after the seed pass

    def resolve(expr):
        """Pointer-type of an expression, or None."""
        m = re.fullmatch(r"(\w+)\^", expr)
        if m and m.group(1) in name2addr:
            sz = slot_size.get(name2addr[m.group(1)])
            return ("rec", sz) if sz is not None else None
        m = re.fullmatch(r"(\w+)", expr)
        if m and m.group(1) in name2addr:
            sz = slot_size.get(name2addr[m.group(1)])
            return ("rec", sz) if sz is not None else None
        m = re.fullmatch(r"(\w+)\^\.f(\d+)", expr)
        if m and m.group(1) in name2addr:
            sz = slot_size.get(name2addr[m.group(1)])
            return ftype.get((sz, int(m.group(2)))) if sz is not None else None
        return None

    # Contradictory evidence (two distinct records estimated to the
    #   same size) can make ftype oscillate; stop when a pass ends
    #   in a state seen before -- the conflict is unresolvable
    #   from evidence alone, either state is a guess.
    seen_states = set()
    changed = True
    while changed:
        changed = False
        state = (frozenset(slot_size.items()), frozenset(ftype.items()))
        if state in seen_states:
            break
        seen_states.add(state)
        for (kind, slot, off), sz in [(k, v) for k, v in dec.new_sizes.items()
                                      if len(k) == 3]:
            if slot in slot_size and ftype.get((slot_size[slot], off)) != ("rec", sz):
                ftype[(slot_size[slot], off)] = ("rec", sz); changed = True
        for (slot, off), ev in dec.field_evidence.items():
            if slot not in slot_size:
                continue
            want = ("str", ev[1]) if ev[0] == "str" else \
                ("chararr", ev[1]) if ev[0] == "chararr" else \
                ("file", ev[1]) if ev[0] == "file" else \
                "byte" if ev[0] == "byte" and ((slot, off) in dec.byte_arith_fields
                                               or (slot, off) in dec.byte_int_fields) else \
                ("arr", ev[1]) if ev[0] == "arr" else \
                "boolean" if ev[0] == "byte" else None
            # a FILE field at offset 0 is decisive: a byte load
            #   through it (read(f, b)) must not demote it to boolean
            _cur = ftype.get((slot_size[slot], off))
            if want and _cur != want \
                    and not (isinstance(_cur, tuple) and _cur[0] == "file"
                             and not (isinstance(want, tuple)
                                      and want[0] == "file")):
                ftype[(slot_size[slot], off)] = want; changed = True
        for slot, vals in dec.store_vals.items():
            for val in vals:
                r = resolve(val)
                # an array-element slot's seed is its own (stride);
                #   it must not size other slots through propagation
                _m = re.fullmatch(r"(\w+)\^?", val)
                if r and r[0] == "rec" and slot not in slot_size \
                        and not (_m and _m.group(1) in name2addr
                                 and name2addr[_m.group(1)]
                                 in getattr(dec, "arr_ptr_slots", {})):
                    slot_size[slot] = r[1]; changed = True
                # reverse: a sized destination sizes a bare-name
                #   source (local v_F16F := param v_F179, param
                #   already sized from a call site)
                m = re.fullmatch(r"(\w+)", val)
                if m and m.group(1) in name2addr and slot in slot_size \
                        and slot not in getattr(dec, "arr_ptr_slots", {}):
                    addr = name2addr[m.group(1)]
                    if addr not in slot_size:
                        slot_size[addr] = slot_size[slot]; changed = True
        for (slot, off), val in dec.field_assign_val.items():
            if slot in slot_size and val == "NIL" and not _nil_ptr_evidence(dec, slot, off):
                # a word 0 store into an integer field (nfre := 0)
                #   is not NIL; only pointer-evident fields qualify
                val = "0"
            elif slot in slot_size and val == "0" and _nil_ptr_evidence(dec, slot, off):
                # pre-parse kept the raw 0; the field is a pointer
                val = "NIL"
            if slot in slot_size:
                # a NIL word store makes the field a pointer; its
                #   pointee is the other side of a pointer comparison
                #   when known (p_nbfrec.ifp vs idxf), else the
                #   record itself (linerec.next)
                other = getattr(dec, "field_ptr_cmp", {}).get((slot, off))
                want = ("rec", slot_size[other]) if val == "NIL" \
                    and other in slot_size else \
                    ("rec", slot_size[slot]) if val == "NIL" else None
                r = resolve(val) or want
                if r and ftype.get((slot_size[slot], off)) != r:
                    ftype[(slot_size[slot], off)] = r; changed = True
                # a pointer field's assigned bare name is a pointer
                #   of the field's pointee type (p_newn: f483 := idxf)
                t = ftype.get((slot_size[slot], off))
                if t and t[0] == "rec" and re.fullmatch(r"\w+", val) \
                        and val in name2addr \
                        and name2addr[val] not in slot_size:
                    slot_size[name2addr[val]] = t[1]; changed = True
        for (entry, param), args in dec.call_arg_vals.items():
            for a in args:
                r = resolve(a)
                _m = re.fullmatch(r"(\w+)\^?", a)
                if r and r[0] == "rec" and param not in slot_size \
                        and not (_m and _m.group(1) in name2addr
                                 and name2addr[_m.group(1)]
                                 in getattr(dec, "arr_ptr_slots", {})):
                    slot_size[param] = r[1]; changed = True
                # reverse direction: a sized param sizes its bare-name
                # argument (enter(v_FC69) with root already sized 11)
                m = re.fullmatch(r"(\w+)", a)
                if m and m.group(1) in name2addr and param in slot_size \
                        and param not in getattr(dec, "arr_ptr_slots", {}):
                    addr = name2addr[m.group(1)]
                    if addr not in slot_size:
                        slot_size[addr] = slot_size[param]; changed = True
                m = re.fullmatch(r"(\w+)\^\.f(\d+)", a)
                if m and m.group(1) in name2addr and param in slot_size:
                    key = (slot_size.get(name2addr[m.group(1)]), int(m.group(2)))
                    if key[0] is not None and ftype.get(key) != ("rec", slot_size[param]):
                        ftype[key] = ("rec", slot_size[param]); changed = True
    # VAR record parameters never get a new() size seed: estimate
    #   max(field offset) + 2. Slots aliasing the same record (plain
    #   stores, call arguments) must share one size -- a per-slot
    #   estimate splits one record into several types and every
    #   call between them then mismatches. Unify alias groups first:
    #   a seeded size wins for the group, else the largest estimate.
    parent = {}

    def find(x):
        parent.setdefault(x, x)
        while parent[x] != x:
            parent[x] = parent[parent[x]]; x = parent[x]
        return x

    def union(a, b):
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[ra] = rb

    for dst, exprs in dec.store_vals.items():
        for val in exprs:
            m = re.fullmatch(r"(\w+)", val)
            if m and m.group(1) in name2addr:
                union(dst, name2addr[m.group(1)])
    for (entry, param), args in dec.call_arg_vals.items():
        for a in args:
            m = re.fullmatch(r"(\w+)", a)
            if m and m.group(1) in name2addr:
                union(param, name2addr[m.group(1)])
    groups = {}
    for slot in dec.rec_ptrs:
        groups.setdefault(find(slot), []).append(slot)
    for members in groups.values():
        seeded = {slot_size[s] for s in members if s in slot_size}
        offs = [off for s in members for (ss, off) in dec.field_evidence
                if ss == s]
        # an ("arr", stride) field at offset a extends the record to
        #   a + stride * count: a slot seeded only by an array-
        #   element assignment (stride 30) must not drag a real
        #   record (p_nodrec, extent 483) down to that size
        extent = 0
        if getattr(dec, "max_bound", None):
            for s in members:
                for (ss, off), ev in dec.field_evidence.items():
                    if ss == s and isinstance(ev, tuple) and ev[0] == "arr":
                        extent = max(extent, off + ev[1] * dec.max_bound)
        if seeded:
            sz = max(max(seeded), extent)
        else:
            if not offs:
                continue
            sz = max(max(offs) + 2, extent)
        for s in members:
            slot_size[s] = sz
    _by_target = {}
    for _slot, _tgt in getattr(dec, "addr_alias_map", {}).items():
        _by_target.setdefault(_tgt, []).append(_slot)
    for _tgt, _slots in _by_target.items():
        _sz = max((slot_size.get(_s, 0) for _s in _slots), default=0)
        _offs = [off for _s in _slots
                 for (ss, off) in dec.field_evidence if ss == _s]
        _offs += [off for (a, off) in dec.rec_var_fields if a == _tgt]
        if _offs:
            _sz = max(_sz, max(_offs) + 2)
        if getattr(dec, "max_bound", None):
            for _s in _slots:
                for (ss, off), ev in dec.field_evidence.items():
                    if ss == _s and isinstance(ev, tuple) and ev[0] == "arr":
                        _sz = max(_sz, off + ev[1] * dec.max_bound)
        if _sz:
            for _s in _slots:
                slot_size[_s] = _sz
            dec.rec_vars[_tgt] = _sz
    # drop fixpoint ftype entries not backed by evidence on a slot
    #   currently sized to that size (a slot transiently sized 30 by
    #   an element seed pollutes r_30 with its record fields before
    #   the union-find re-sizes it; size 30 stays legit for EFF5)
    _backed = {(slot_size[s], off) for (s, off) in dec.field_evidence
               if s in slot_size} | \
              {(slot_size[s], off) for (s, off) in dec.field_assign_val
               if s in slot_size} | \
              {(slot_size[k[1]], k[2]) for k in dec.new_sizes
               if len(k) == 3 and k[1] in slot_size}
    for k in [k for k in ftype if k not in _backed]:
        del ftype[k]
    # one more field_evidence pass populates ftype for the new sizes
    for (slot, off), ev in dec.field_evidence.items():
        if slot in slot_size:
            want = ("str", ev[1]) if ev[0] == "str" else \
                ("chararr", ev[1]) if ev[0] == "chararr" else \
                ("file", ev[1]) if ev[0] == "file" else \
                "byte" if ev[0] == "byte" and ((slot, off) in dec.byte_arith_fields
                                               or (slot, off) in dec.byte_int_fields) else \
                ("arr", ev[1]) if ev[0] == "arr" else \
                "boolean" if ev[0] == "byte" else None
            # ("arr", 1) is weak byte-array probe evidence: a later
            #   word/str/byte load for the same (size, off) wins,
            #   but ("arr", 1) never overwrites stronger evidence
            if want and ((slot_size[slot], off) not in ftype
                         or (ftype.get((slot_size[slot], off)) == ("arr", 1)
                             and want != ("arr", 1))):
                ftype[(slot_size[slot], off)] = want
    # NIL word stores make the field a pointer to the record itself;
    #   the fixpoint pass above missed slots sized only by the
    #   union-find, so repeat here before the word default below.
    #   Only pointer-evident fields qualify: a word 0 store into an
    #   integer field (nfre := 0) is not NIL
    for (slot, off), val in dec.field_assign_val.items():
        if val in ("NIL", "0") and slot in slot_size \
                and _nil_ptr_evidence(dec, slot, off):
            other = getattr(dec, "field_ptr_cmp", {}).get((slot, off))
            ftype[(slot_size[slot], off)] = \
                ("rec", slot_size[other]) if other in slot_size else \
                ("rec", slot_size[slot])
    # a field-access argument's pointee is the parameter's record:
    #   p_retn passes p^.ifp (f483) to deleterec's VAR indexfile,
    #   so ftype[(489,483)] is 191, not the NIL-pass self fallback
    for (entry, param), args in dec.call_arg_vals.items():
        if param not in slot_size:
            continue
        for a in args:
            m = re.fullmatch(r"(\w+)\^\.f(\d+)", a)
            if m and m.group(1) in name2addr \
                    and name2addr[m.group(1)] in slot_size:
                owner = name2addr[m.group(1)]
                if isinstance(ftype.get((slot_size[owner], int(m.group(2)))),
                              tuple):
                    ftype[(slot_size[owner], int(m.group(2)))] = \
                        ("rec", slot_size[param])
    # record-variable fields accessed via a WITH-alias (pe: dr, nr,
    #   key): size comes from rec_vars, evidence from rec_var_fields.
    #   A string field here is a value STRING[n], not a pointer:
    #   the original p_idxrec.key is p_keystr, assigned by value
    for (addr, off), ev in getattr(dec, "rec_var_fields", {}).items():
        if addr in dec.rec_vars:
            _cur = ftype.get((dec.rec_vars[addr], off))
            if isinstance(_cur, tuple) and _cur[0] == "file":
                continue  # FILE field is decisive; see fixpoint guard
            if ev[0] == "str" and (_cur == "integer" or any(
                    dec.field_evidence.get((s, off)) == ("word",)
                    for s in slot_size if slot_size[s] == dec.rec_vars[addr])):
                continue  # word access at this offset wins (variant
                          #   overload: f4 is str in one variant,
                          #   integer in the other)
            ftype[(dec.rec_vars[addr], off)] = \
                f"str_{ev[1]}" if ev[0] == "str" else \
                "integer" if ev[0] == "word" else \
                "byte" if (addr, off) in dec.byte_int_fields else \
                "boolean"
    # word fields without pointer evidence are integers; offsets seen
    # only via evidence on sized slots get a default
    for (slot, off), ev in dec.field_evidence.items():
        if slot in slot_size and ev[0] == "word" \
                and (slot_size[slot], off) not in ftype:
            ftype[(slot_size[slot], off)] = "integer"
    # record-array element fields (n^.e[k].nr): evidence keyed by the
    #   array stride, which is the element record's total size
    for (stride, off), ev in dec.elem_field_evidence.items():
        if (stride, off) not in ftype or ftype.get((stride, off)) == ("arr", 1):
            if ev[0] == "word":
                ftype[(stride, off)] = "integer"
            elif ev[0] == "byte":
                ftype[(stride, off)] = "boolean"
            elif ev[0] == "str":
                ftype[(stride, off)] = f"str_{ev[1]}"
    # byte fields compared against integers are char, not boolean
    #   (p_xkey: key[0] of a STRING via AT; ord()/chr() wrap it)
    for slot, off in getattr(dec, "field_int_cmp", set()):
        if slot in slot_size and ftype.get((slot_size[slot], off)) == "boolean":
            ftype[(slot_size[slot], off)] = "char"
    # array-of-record element records (p_nbuf[i].ifp/upd): field types
    #   from array_field_evidence; NIL-stored word fields are pointers
    dec.array_rec_fields = {}
    for (base, foff), ev in sorted(dec.array_field_evidence.items()):
        if not isinstance(base, int):
            continue
        t = "integer" if ev[0] == "word" else \
            "boolean" if ev[0] == "byte" else \
            "byte" if ev[0] == "byteint" else \
            f"str_{ev[1]}" if ev[0] == "str" else ("ptr",)
        dec.array_rec_fields.setdefault(base, []).append((foff, t))
    # pointer slots bound to an array (ptr(addr(arr[i]))) access the
    #   same element record via ^.f<off>; merge their field evidence
    for slot, base in getattr(dec, "arr_ptr_slots", {}).items():
        for (s, off), ev in dec.field_evidence.items():
            if s != slot:
                continue
            t = "integer" if ev[0] == "word" else \
                "boolean" if ev[0] == "byte" else ("ptr",)
            # dedup by offset: conflicting evidence for one offset
            #   would crash sorted() on str/tuple comparison
            if off not in [o for o, _ in dec.array_rec_fields.get(base, [])]:
                dec.array_rec_fields.setdefault(base, []).append((off, t))
    # a pointer field's assigned bare name is a pointer of the
    #   field's pointee type (p_newn: f483 := idxf); run after the
    #   union-find, which sizes the field-owning slots
    changed = True
    while changed:
        changed = False
        for (slot, off), val in dec.field_assign_val.items():
            if slot in slot_size and re.fullmatch(r"\w+", val) \
                    and val in name2addr and name2addr[val] not in slot_size:
                t = ftype.get((slot_size[slot], off))
                if t and t[0] == "rec":
                    slot_size[name2addr[val]] = t[1]; changed = True
    # a ("str", n) field is a value STRING[n] when the next field
    #   starts n+1 bytes later (length byte + chars), a pointer
    #   when it starts 2 bytes later (datarec.gxyls vs pkey); a
    #   last field passed to a str-parameter function is a value
    #   too (f205 -> hexseq, vs p_idxrec.key which stays a pointer)
    _str_arg_fields = set()
    for (entry, param), args in dec.call_arg_vals.items():
        if param in dec.str_lens:
            for a in args:
                _m = re.fullmatch(r"(\w+)\^\.f(\d+)", a)
                if _m and _m.group(1) in name2addr:
                    _str_arg_fields.add((name2addr[_m.group(1)],
                                         int(_m.group(2))))
    for sz in {s for s, _ in ftype}:
        offs = sorted(o for (s, o) in ftype if s == sz)
        for off in offs:
            t = ftype.get((sz, off))
            if isinstance(t, tuple) and t[0] == "str":
                nxt = [o for o in offs if o > off]
                if nxt and nxt[0] - off == t[1] + 1:
                    ftype[(sz, off)] = f"str_{t[1]}"
                elif any((s, off) in _str_arg_fields
                         for s in slot_size if slot_size[s] == sz) \
                        or any((s, off) in dec.str_value_fields
                               for s in slot_size if slot_size[s] == sz):
                    ftype[(sz, off)] = f"str_{t[1]}"
            # stride-1 byte array accessed byte-wise (altkey): a
            #   byte array, not ARRAY OF element-record r_1; a
            #   word/str load at the same offset wins instead
            if isinstance(t, tuple) and t[0] == "arr" and t[1] == 1 \
                    and any((s, off) in dec.byte_int_fields
                            for s in slot_size if slot_size[s] == sz) \
                    and not any(dec.field_evidence.get((s, off), (None,))[0]
                                in ("word", "str")
                                for s in slot_size if slot_size[s] == sz):
                nxt = [o for o in offs if o > off]
                ftype[(sz, off)] = ("bytearr", nxt[0] - off
                                    if nxt else sz - off)
    sizes = sorted({sz for sz in slot_size.values()}
                   | {k[0] for k in ftype} | set(dec.rec_vars.values()))
    dec.rec_fields = {}
    for sz in sizes:
        fields = sorted((off, t) for (s, off), t in ftype.items() if s == sz)
        dec.rec_fields[sz] = fields
    # pointer types are named and forward-declared before the record
    # (a self-referential ^r_4 inside r_4 is an unknown pointer type)
    dec.slot_types = {a: f"r_{sz}ptr" for a, sz in slot_size.items()}
    # arr_ptr_slots sized by the union-find share the group's r_
    #   record (calls type-check against it); only unsized ones
    #   need the separate arr_{base} record view
    for a, base in getattr(dec, "arr_ptr_slots", {}).items():
        if a not in dec.slot_types:
            dec.slot_types[a] = f"arr_{base:04X}ptr"
    # a slot bound by ptr(addr(arr[idx])) holds an element address:
    #   its stride seed is the element record's size, which is the
    #   right type even when the union-find sized the slot as the
    #   owning record (WITH-alias reuse: path[pp] then n^)
    for a in getattr(dec, "arr_ptr_slots", {}):
        if ("slot", a) in dec.new_sizes \
                and dec.new_sizes[("slot", a)] in dec.rec_fields:
            dec.slot_types[a] = f"r_{dec.new_sizes[('slot', a)]}ptr"
    # propagate pointer types through plain alias stores
    # (v_F16F := v_F179 in iocheck): the param has no direct field
    # evidence, but its value is stored into a typed pointer local
    name2addr = {v: k for k, v in dec.slots.items()}
    changed = True
    while changed:
        changed = False
        for dst, exprs in dec.store_vals.items():
            if dst not in dec.slot_types:
                continue
            for expr in exprs:
                m = re.fullmatch(r"(\w+)\^?", expr)
                if m and m.group(1) in name2addr \
                        and name2addr[m.group(1)] not in dec.slot_types:
                    dec.slot_types[name2addr[m.group(1)]] = \
                        dec.slot_types[dst]
                    changed = True
    # VAR-ness propagates through call sites: a caller param passed
    #   to a VAR callee param is itself VAR (p_newn's idxf, passed
    #   to addrec's VAR indexfile; never dereferenced locally)
    var_params = {s for p in dec.procs.values() for s in p.params
                  if s in dec.var_slots or s in dec.str_ptrs
                  or (s in dec.rec_ptrs and s not in dec.slot_types)}
    param_slots = {s for p in dec.procs.values() for s in p.params}
    for (entry, param), args in dec.call_arg_vals.items():
        if param not in var_params:
            continue
        for a in args:
            if re.fullmatch(r"\w+", a) and a in name2addr \
                    and name2addr[a] in param_slots:
                var_params.add(name2addr[a])
    dec.var_param_slots = var_params
    # the untyped VAR byte-buffer role propagates through call
    #   sites too: addrec's buffer is passed to putrec's buffer
    for (entry, param), args in dec.call_arg_vals.items():
        if param not in dec.file_io_byte_slots:
            continue
        for a in args:
            if re.fullmatch(r"\w+", a) and a in name2addr \
                    and name2addr[a] in param_slots:
                dec.file_io_byte_slots.add(name2addr[a])
    # string lengths propagate through call sites both ways:
    #   findkey's pk (str_25) -> p_finkey's pk -> searchkey's pk,
    #   which is only ever forwarded, never used as a string itself
    _changed = True
    while _changed:
        _changed = False
        for (entry, param), args in dec.call_arg_vals.items():
            for a in args:
                if not re.fullmatch(r"\w+", a) or a not in name2addr:
                    continue
                _aslot = name2addr[a]
                if param in dec.str_lens and _aslot not in dec.str_lens:
                    dec.str_lens[_aslot] = dec.str_lens[param]
                    _changed = True
                elif _aslot in dec.str_lens and param not in dec.str_lens:
                    dec.str_lens[param] = dec.str_lens[_aslot]
                    _changed = True
    unresolved = dec.rec_ptrs - set(dec.slot_types)
    if unresolved and warn:
        print(f"warning: pointer slots without record size: "
              f"{sorted(hex(a) for a in unresolved)}", file=sys.stderr)


def _fixup_lines(dec, lines):
    """Post-parse emission fixups on body lines: pointer 0-tests and
    assignments become NIL, VAR-param deref copies drop the ^ (VAR
    loads compile identically), and char-minus-int becomes
    chr(ord(...) - n)."""
    name2addr = {v: k for k, v in dec.slots.items()}
    ptr_names = {dec.slots[a] for a in dec.slot_types if a in dec.slots}
    char_names = {dec.slots[a] for a in dec.char_slots if a in dec.slots}
    out = []
    for line in lines:
        for n in ptr_names:
            line = re.sub(rf"\b{n} (=|<>|:=) 0\b", rf"{n} \1 NIL", line)
            # NOTE: do not strip ^ from `x := y^` here: the deref
            #   load is a pointee copy (p_retn: v_F028 := v_F030^),
            #   and stripping changes codegen to a pointer copy
        # VAR scalar ^-stripping is deferred to emit_proc, after
        #   synthesize_records has typed the params: at fixup time
        #   slot_types is empty and bare derefs of VAR scalars are
        #   indistinguishable from pointer derefs
        for n in char_names:
            line = re.sub(rf"\({re.escape(n)} - (\d+)\)",
                          rf"chr(ord({n}) - \1)", line)
        # string index inside chr(): chr(s[i] - n) -> chr(ord(s[i]) - n);
        #   chr(s[i]) -> s[i] (already char)
        line = re.sub(r"chr\((\w+\[[^\]]+\]) - (\d+)\)",
                      r"chr(ord(\1) - \2)", line)
        line = re.sub(r"chr\((\w+\[[^\]]+\])\)", r"\1", line)
        # byte record fields compared/stored against integers need
        #   ord()/chr() (p_xkey: ord(key[0]) > klen, key[0] := chr(klen));
        #   byte loads/stores compile identically with the wrappers
        for a in sorted(dec.slot_types):
            mt = re.fullmatch(r"r_(\d+)ptr", dec.slot_types[a])
            if not mt or a not in dec.slots:
                continue
            n = dec.slots[a]
            # only char fields need ord()/chr(): byte is an integer
            #   subrange in PPAS, so byte := integer and byte = integer
            #   compile directly (n^.ne := k, f2 = n^.ne)
            for off, t in dec.rec_fields.get(int(mt.group(1)), []):
                if t != "char":
                    continue
                f = rf"{re.escape(n)}\^\.f{off}"
                line = re.sub(
                    rf"(?<!ord\()({f})\s*(=|<>|<=|>=|<|>)",
                    rf"ord(\1) \2 ", line)
                m = re.fullmatch(rf"(\s*){f} := (?!chr\()(.+);", line)
                if m:
                    line = f"{m.group(1)}{n}^.f{off} := chr({m.group(2)});"
        # string-index store/compare against an integer expression
        #   needs chr()/ord() (readseq: seq[n] := chr(v))
        str_names = {dec.slots[a] for a in dec.str_ptrs | set(dec.str_lens)
                     if a in dec.slots}
        m = re.fullmatch(r"(\s*)(\w+)\[([^\]]+)\] := (?!chr\()(.+);", line)
        if m and m.group(2) in str_names \
                and "[" not in m.group(4) \
                and not m.group(4).startswith("'"):
            # an index RHS (char array / string) is already char
            line = f"{m.group(1)}{m.group(2)}[{m.group(3)}] := chr({m.group(4)});"
        m = re.fullmatch(r"(\s*)(\w+)\[([^\]]+)\] (=|<>|<=|>=|<|>) (?!chr\()(.+)", line)
        if m and m.group(2) in str_names and re.fullmatch(r"[\d\-+ ]+", m.group(5)):
            line = f"{m.group(1)}{m.group(2)}[{m.group(3)}] {m.group(4)} chr({m.group(5)})"
        # IN range on a char variable: numeric bounds need chr()
        #   (keyboard: ch IN [1..26] -> ['1'..'Z'] codes)
        mr = re.search(r"(\w+)\s+IN\s*\[(\d+)\.\.(\d+)\]", line)
        if mr and mr.group(1) in char_names:
            line = line[:mr.start()] + f"{mr.group(1)} IN [chr({mr.group(2)})..chr({mr.group(3)})]" \
                + line[mr.end():]
        # PPAS requires parentheses around NOT...IN (verified:
        #   `NOT s[p] IN [...]` -> Error 42, `(NOT (s[p] IN [...]))` OK)
        mn = re.search(r"\bNOT\s+(\S+(?:\[[^\]]*\])?)\s+IN\s*\[([^\]]+)\]", line)
        if mn:
            line = line[:mn.start()] \
                + f"(NOT ({mn.group(1)} IN [{mn.group(2)}]))" \
                + line[mn.end():]
        # IN-set membership on a string/char index: bare numeric
        #   elements need chr() (readseq: s[p] IN [' ', chr(13)])
        mi = re.search(r"(\w+\[[^\]]+\])\s+IN\s*\[([^\]]+)\]", line)
        if mi:
            elems = []
            for e in mi.group(2).split(","):
                e = e.strip()
                elems.append(f"chr({e})" if re.fullmatch(r"\d+", e) else e)
            line = line[:mi.start()] + f"{mi.group(1)} IN [{', '.join(elems)}]" \
                + line[mi.end():]
        # boolean array-of-record fields: byte stores of 0/1 become
        #   FALSE/TRUE (a_F185[i].f487 := 0 -> := FALSE)
        m = re.fullmatch(r"(\s*)(\w+)\[(.+)\]\.f(\d+) := ([01]);", line)
        am = re.fullmatch(r"a_([0-9A-F]{4})", m.group(2)) if m else None
        base = int(am.group(1), 16) if am else name2addr.get(m.group(2)) if m else None
        if m and base is not None:
            if "boolean" in [t for off, t in
                             dec.array_rec_fields.get(base, [])
                             if off == int(m.group(4))]:
                line = (f"{m.group(1)}{m.group(2)}[{m.group(3)}].f{m.group(4)}"
                        f" := {'FALSE' if m.group(5) == '0' else 'TRUE'};")
        # pointer locals passed to a FILE OF byte VAR buffer param
        #   (putrec(..., p^)) must be dereferenced: the param is
        #   typed byte, so a bare pointer arg is a type error
        cm = re.search(r"\bproc_([0-9A-Fa-f]{4})\(([^;]*)\)", line)
        if cm:
            callee = dec.procs.get(int(cm.group(1), 16))
            if callee:
                args = [a.strip() for a in cm.group(2).split(",")]
                for idx, a in enumerate(args):
                    if idx < len(callee.params) \
                            and callee.params[idx] in dec.file_io_byte_slots \
                            and a in ptr_names:
                        line = line.replace(f"({cm.group(2)})",
                                            "(" + ", ".join(
                                                (a + "^" if j == idx else x)
                                                for j, x in enumerate(args)) + ")")
                        break
        # same for pointer-deref access on arr_ptr_slots (v_F071^.f487)
        #   and on sized pointer slots (v_F03A^.f487, p_updn's np)
        m2 = re.fullmatch(r"(\s*)(\w+)\^\.f(\d+) := ([01]);", line)
        if m2:
            addr = name2addr.get(m2.group(2))
            base = getattr(dec, "arr_ptr_slots", {}).get(addr) if addr else None
            is_bool = base is not None and "boolean" in [t for off, t in
                             dec.array_rec_fields.get(base, [])
                             if off == int(m2.group(3))]
            if not is_bool and addr in dec.slot_types:
                sz = int(dec.slot_types[addr].split("_")[1].rstrip("ptr"))
                is_bool = "boolean" in [t for off, t in
                                        dec.rec_fields.get(sz, [])
                                        if off == int(m2.group(3))]
            if is_bool:
                line = (f"{m2.group(1)}{m2.group(2)}^.f{m2.group(3)}"
                        f" := {'FALSE' if m2.group(4) == '0' else 'TRUE'};")
        out.append(line)
    return out


def _param_is_var(dec, p, slot):
    """A parameter is VAR iff parsing observed the slot dereferenced as
    a pointer: array/string base (var_slots), string access (str_ptrs),
    or a store through the pointer (var_slots). Argument pushes
    (LD HL,(slot); PUSH HL) are not evidence - they occur for value
    parameters too. String parameters copied in by the prologue
    (LD B,len; CALL 00621h) are value parameters, never VAR. A slot
    deref-loaded (rec_ptrs) but never sized as a record pointer is a
    VAR scalar: p_newn's r: integer loads as LD HL,(slot); LD E,(HL).."""
    if slot in getattr(p, "str_param_lens", {}):
        return False
    if slot in getattr(dec, "var_param_slots", set()):
        return True
    if slot in dec.var_slots or slot in dec.str_ptrs:
        return True
    return slot in dec.rec_ptrs and slot not in dec.slot_types


def _local_type(dec, a):
    if a in dec.rec_vars:
        return f"r_{dec.rec_vars[a]}"
    if a in dec.reals:
        return "real"
    if a in dec.slot_types:
        return dec.slot_types[a]
    if a in dec.enum_vars and _enum_type_name(dec):
        return _enum_type_name(dec)
    if a in dec.char_slots:
        return "char"
    if a in dec.bool_slots:
        return "boolean"
    if a in dec.str_lens:
        return f"str_{dec.str_lens[a]}"
    return "integer"


def emit_proc(dec, p, indent, detached=False, ancestor_params=frozenset()):
    """Parse one procedure and return (declaration lines, body lines).

    PolyPascal is a one-pass compiler: a nested procedure must be
    DECLARED before any call to it, but its body may be deferred.
    The compiler binds a detached BEGIN block to the most recent
    declaration still lacking a body (LIFO), so all declarations
    come first and bodies follow in reverse declaration order."""
    dec.i = next(k for k, ins in enumerate(dec.ins) if ins.addr == p.body_addr)
    dec.cur_proc = p
    # nested bodies indent one level deeper than their declaration,
    # so a detached BEGIN visibly belongs to its function, not to
    # the parent's declaration block
    bindent = indent + "  " if indent else indent
    end_addr = p.exit_addr
    if p.result_slot is not None:
        # function exit preamble: LD HL,<result>; CALL 0056Bh; EXX
        # immediately before LD BC,size; stop the parse there
        j = next(k for k, ins in enumerate(dec.ins) if ins.addr == p.exit_addr)
        if dec.ins[j - 3].op == "ld" and dec.ins[j - 3].args == f"hl,{p.result_slot:05x}h" \
                and dec.ins[j - 2].op == "call" and dec.ins[j - 2].args == "0056bh" \
                and dec.ins[j - 1].op == "exx":
            end_addr = dec.ins[j - 3].addr
    body, _ = dec.parse_block({end_addr}, bindent + "  ")
    body = _fixup_lines(dec, body)
    # record/pointer types from evidence gathered so far (children
    # are parsed before their parent, so their evidence is present)
    synthesize_records(dec, warn=False)
    # a VAR scalar param (r: integer) loads through the same
    #   LD HL,(slot); LD E,(HL)... pattern as a pointer deref; a
    #   bare name^ (not name^.f<off>) for a non-pointer VAR param
    #   is the variable itself, not a dereference. Pointer params
    #   are typed by now, so they keep their ^ (p_retn: v_F028 :=
    #   v_F030^ copies the pointee, not the pointer)
    # all procs' params, not just p's: a nested proc reading its
    #   parent's VAR scalar param emits v_EFFB^ for the LD E,(HL)
    #   load, but the param is already VAR (search's pe.dr := pdr^)
    for q in dec.procs.values():
        for s in q.params:
            if _param_is_var(dec, q, s) \
                    and not dec.slot_types.get(s, "").endswith("ptr") \
                    and s in dec.slots:
                n = dec.slots[s]
                body = [re.sub(rf"\b{re.escape(n)}\^(?!\.f)", n, ln)
                        for ln in body]
    # `x := y^` with x and y the same pointer type means y is a
    #   pointer TO a pointer (p_retn: VAR np: p_nodrcp, p := np^
    #   aliases the record np points to); size y as ^r_Nptr
    name2slot = {v: k for k, v in dec.slots.items()}
    # p_retn pattern: local := param^ where param is a VAR pointer.
    #   The original declares local as a RECORD AT the param
    #   (p: p_nbfrcp AT np); `local := param^` is illegal (Error 43),
    #   so declare the AT-alias and strip the deref marker.
    rec_at_aliases = {}  # local name -> (param name, record type)
    for ln in body:
        m = re.fullmatch(r"\s*(\w+) := (\w+)\^;", ln)
        if not m:
            continue
        if name2slot.get(m.group(2)) in p.params:
            dec.var_param_slots.add(name2slot[m.group(2)])
            lt = dec.slot_types.get(name2slot.get(m.group(1), -1), "")
            if lt.endswith("ptr"):
                rec_at_aliases[m.group(1)] = (m.group(2), lt[:-3])
            continue
        lt, rt = dec.slot_types.get(name2slot.get(m.group(1), -1), ""), \
            dec.slot_types.get(name2slot.get(m.group(2), -1), "")
        if lt and lt == rt and lt.endswith("ptr"):
            dec.slot_types[name2slot[m.group(2)]] = lt[:-3] + "pp"
            dec.pp_needed.add(lt[:-3])
    # a param whose only evidence is offset-0 byte access via the
    #   pushed-base pattern is an untyped VAR with a byte AT-alias
    #   (p_xkey: VAR k; key: p_keystr AT k; key[0] is the length
    #   byte); a record field at offset 0 would use LD DE,0 instead
    byte_alias_params = {}
    for s in p.params:
        ev = [(off, t) for (sl, off), t in dec.field_evidence.items()
              if sl == s]
        if s in dec.f0_push_slots and ev \
                and all(off == 0 and t[0] in ("byte", "char") for off, t in ev):
            byte_alias_params[dec.name(s)] = f"a_{s:04X}"
    # VAR array parameters need a named type (formal params cannot be
    # anonymous ARRAY types); declare it just above the procedure.
    arr_slots = [s for s in p.params if s in dec.ptr_bases and s not in dec.str_ptrs]
    upper = dec.max_bound if dec.max_bound is not None else 1000
    lines = []
    for slot in arr_slots:
        key = (1, upper, "integer")
        if key not in dec.type_for:
            dec.type_for[key] = f"t_{p.entry:04X}"
    params = []
    byte_aliases = {}  # param name -> AT-alias local for VAR byte buffers
    str_aliases = {}  # param name -> AT-alias local for untyped VAR strings
    var_rec_names = set()  # AT-alias pointer params: really VAR records
    had_str_lens = bool(dec.str_lens)  # before this proc registers aliases
    for slot in p.params:
        if dec.name(slot) in byte_alias_params:
            params.append(f"VAR {dec.name(slot)}")  # untyped VAR (p_xkey k)
            continue
        var = _param_is_var(dec, p, slot)
        # a param used as an AT byte-array base is a VAR record
        #   param in the original (p: ARRAY[0..maxint] OF byte AT n);
        #   typed as a pointer, the compiler resolves AT <name> to
        #   the slot address instead of the pointee address
        if dec.name(slot) in dec.at_aliases.get(p.entry, ()) \
                and dec.slot_types.get(slot, "").endswith("ptr"):
            var = True
            var_rec_names.add(dec.name(slot))
        if slot in getattr(p, "param_sets", set()):
            typ = "charset"
        elif slot in dec.reals:
            typ = "real"
        elif slot in dec.slot_types:
            typ = dec.slot_types[slot]
            # a VAR param sized as a record pointer only by cross-proc
            #   slot reuse (addrec's r: integer) must stay integer:
            #   no deref and no ptr(addr(...)) assignment in its body
            if var and typ.endswith("ptr") and slot not in dec.str_ptrs \
                    and dec.name(slot) not in dec.at_aliases.get(p.entry, ()) \
                    and dec.name(slot) not in {v[0] for v in
                        rec_at_aliases.values()} \
                    and not any(
                    re.search(rf"\b{re.escape(dec.name(slot))}\^\.f\d+", ln)
                    or re.search(rf"\b{re.escape(dec.name(slot))}\^ :=", ln)
                    or re.search(rf"\b{re.escape(dec.name(slot))} := ptr\(addr\(",
                                 ln) for ln in body):
                typ = "integer"
                # the parse rendered VAR-scalar derefs as name^;
                #   strip them now that the param is an integer
                _dn = dec.name(slot)
                body = [re.sub(rf"\b{re.escape(_dn)}\^", _dn, ln)
                        for ln in body]
        elif getattr(p, "str_param_lens", {}).get(slot) is not None:
            typ = f"str_{p.str_param_lens[slot]}"
        elif slot in dec.str_ptrs:
            # VAR string param with a length observed for this slot
            #   (pk: STRING[25] AT pk). With no length for this
            #   slot the param is an untyped VAR (original:
            #   VAR k1, k2): a typed str_N param rejects field
            #   arguments (e[k].key) that the original passes fine
            if slot in dec.str_lens:
                typ = f"str_{dec.str_lens[slot]}"
            else:
                # no observed length: untyped VAR param with a
                #   string AT-alias local (original: VAR k1, k2;
                #   key1: p_keystr AT k1). The alias length is
                #   allocation-neutral; comparisons use runtime length
                dec.str_lens[slot] = 255
                str_aliases[dec.name(slot)] = f"k_{slot:04X}"
                params.append(f"VAR {dec.name(slot)}")
                continue
        elif slot in arr_slots:
            typ = dec.type_for[(1, upper, "integer")]
        elif slot in p.param_bytes:
            typ = "boolean" if slot not in dec.char_slots else "char"
        elif slot in dec.file_io_byte_slots:  # always VAR (address used directly)
            # untyped VAR buffer with a byte AT-alias local, as in
            #   the original: callers may pass records/pointers,
            #   which a byte-typed param rejects (Error 36/41)
            byte_aliases[dec.name(slot)] = f"b_{slot:04X}"
            params.append(f"VAR {dec.name(slot)}")
            continue
        elif slot in dec.file_io_byte_slots:
            typ = "byte"
        else:
            # a param used only as a call argument (p_finkey's pk,
            #   only forwarded to p_xkey/p_ckey) inherits the string
            #   type of the slots callers pass for it
            _sl = None
            _n2a = {v: k for k, v in dec.slots.items()}
            _cands = list(dec.call_arg_vals.get((p.entry, slot), []))
            for _k, _v in dec.call_arg_vals.items():
                if dec.name(slot) in _v:
                    _cands.append(dec.name(_k[1]))
            for _a in _cands:
                if re.fullmatch(r"\w+", _a) and _n2a.get(_a) in dec.str_lens:
                    _sl = dec.str_lens[_n2a[_a]]
                    break
            typ = f"str_{_sl}" if _sl is not None else "integer"
        if dec.name(slot) in var_rec_names and typ.endswith("ptr"):
            typ = typ[:-3]  # VAR record, not a pointer
        params.append(f"{'VAR ' if var else ''}{dec.name(slot)}: {typ}")
    pname = dec.sym.get(p.entry, f"proc_{p.entry:04X}")
    plist = f"({'; '.join(params)})" if params else ""
    if indent:
        lines.append("")  # blank line before nested declarations
    if p.result_slot is not None:
        if p.result_slot in dec.str_lens:
            rtyp = f"str_{dec.str_lens[p.result_slot]}"
        elif p.result_slot in dec.reals:
            rtyp = "real"
        elif p.result_slot in dec.char_slots:
            rtyp = "char"
        else:
            rtyp = "integer"
        lines.append(f"{indent}FUNCTION {pname}{plist}: {rtyp};")
    else:
        lines.append(f"{indent}PROCEDURE {pname}{plist};")
    # CONST string arrays belong to the procedure whose body uses
    # them (factor's stdfun): their data is emitted at declaration
    # time, so a top-level CONST would land before all code
    for base_addr, stride in dec.const_str_arrays.items():
        if dec.const_owner.get(base_addr) != p.entry:
            continue
        values = decode_const_str_array(dec.raw, base_addr - dec.base, stride)
        if not values:
            continue
        lines.append(f"{indent}TYPE")
        if _enum_ok(dec, base_addr):
            # compiler limit: enum types with > 25 members fail;
            # no enum evidence: integer-indexed ARRAY[1..N] below
            ename = f"enum_{base_addr:04X}"
            # comment on its own line: an inline comment on the member
            # line easily crosses the 126-char source line limit (Error 67/91)
            lines.append(f"{indent}  {{ {_enum_reason(dec, base_addr, len(values))} }}")
            members = [_enum_member(k, ename) for k in range(len(values))]
            head = f"{indent}  {ename} = ("
            cur = head
            for k, m in enumerate(members):
                piece = m + (", " if k + 1 < len(members) else ");")
                # wrap: source lines must stay <= 126 chars (verified limit)
                if len(cur) + len(piece) > 126 and cur != head:
                    lines.append(cur)
                    cur = f"{indent}    "
                cur += piece
            lines.append(cur)
            lines.append(f"{indent}  t_{base_addr:04X} = ARRAY[enum_{base_addr:04X}] "
                         f"OF STRING[{stride - 1}];")
        else:
            lines.append(f"{indent}  t_{base_addr:04X} = ARRAY[1..{len(values)}] "
                         f"OF STRING[{stride - 1}];")
        lines.append(f"{indent}CONST")
        # wrap the initializer: single lines over ~80 chars fail
        # with Error 52 (unterminated string constant)
        parts = []
        cur = f"{indent}  c_{base_addr:04X}: t_{base_addr:04X} = ("
        for v in values:
            piece = _ppas_str_literal(v) + ","
            if len(cur) + len(piece) > 76 and cur.strip() != f"c_{base_addr:04X}: t_{base_addr:04X} = (":
                parts.append(cur); cur = f"{indent}    "
            cur += piece
        lines.extend(parts)
        lines.append(cur.rstrip(",") + ");")
    # CONST char arrays stored in the code stream (e.g. hexdigit):
    # raw bytes at the base, one char per index
    for base_addr, lower in sorted(dec.const_char_arrays.items()):
        if dec.const_char_owner.get(base_addr) != p.entry:
            continue
        count = dec.const_char_max.get(base_addr, 0) + 1
        off = base_addr - dec.base
        chars = dec.raw[off:off + count].decode("ascii", errors="replace")
        if not chars:
            continue
        lines.append(f"{indent}CONST")
        lines.append(f"{indent}  c_{base_addr:04X}: ARRAY[{lower}.."
                     f"{lower + count - 1}] OF char = '{chars}';")
    # CONST sets (alphanums, hexdigits): declared in the first
    # procedure that uses them, referenced by name thereafter
    for set_addr, (lo, hi, elems) in sorted(dec.const_sets.items()):
        if dec.const_set_owner.get(set_addr) != p.entry:
            continue
        lines.append(f"{indent}CONST")
        lines.append(f"{indent}  s_{set_addr:04X}: SET OF "
                     f"{_in_elem(lo)}..{_in_elem(hi)} = [{elems}];")
    # locals come before nested procs (nested bodies may use them)
    # a parent's frame spans its nested procs' frames too, so slots
    #   owned by a child frame are not the parent's locals (they
    #   would shadow the child's own declarations with wrong types,
    #   e.g. keyboard's v_F4F1: integer vs keyseq's str_12 param);
    #   the body-reference scan below re-adds slots p actually uses
    locals_ = [a for a in sorted(dec.slots, reverse=True)
               if p.base <= a < p.base + p.size and a not in p.params]
    # a nested proc may use its parent's locals/params (search uses
    #   addkey's EFFD/EFFB/EFF9 and pe) which lie outside its own
    #   work area; declare any such slot the body references, as
    #   long as it belongs to some proc's work area (not a global)
    work_slots = set()
    for q in dec.procs.values():
        work_slots.update(range(q.base, q.base + q.size))
    # only ancestor params are excluded: a slot that is a param of
    #   a sibling (e.g. dela's v_EFEC used as a delb local) must
    #   still be declared as a local of p
    excluded = set(p.params) | set(ancestor_params)
    for ln in body:
        for m in re.finditer(r"\b(v_[0-9A-F]+)\b", ln):
            a = name2slot.get(m.group(1))
            if a is not None and a in work_slots and a not in excluded \
                    and a not in locals_:
                locals_.append(a)
    locals_ = sorted(set(locals_), reverse=True)
    aliases = sorted(getattr(dec, "at_aliases", {}).get(p.entry, ()))
    if locals_ or aliases or byte_aliases or str_aliases or byte_alias_params:
        lines.append(f"{indent}VAR")
        for a in locals_:
            if dec.slots[a] in rec_at_aliases:
                pname_, rtyp = rec_at_aliases[dec.slots[a]]
                lines.append(f"{indent}  {dec.slots[a]}: {rtyp} AT {pname_};")
            else:
                lines.append(f"{indent}  {dec.slots[a]}: {_local_type(dec, a)};")
        for b in aliases:
            lines.append(f"{indent}  at_{b}: ARRAY[0..maxint] OF byte AT {b};")
        for pname_, alias in byte_aliases.items():
            lines.append(f"{indent}  {alias}: byte AT {pname_};")
        for pname_, alias in str_aliases.items():
            lines.append(f"{indent}  {alias}: str_255 AT {pname_};")
        for pname_, alias in byte_alias_params.items():
            lines.append(f"{indent}  {alias}: ARRAY[0..maxint] OF byte AT {pname_};")
    for pname_, alias in byte_aliases.items():
        body = [re.sub(rf"\b{re.escape(pname_)}\b", alias, ln)
                for ln in body]
    for pname_, alias in str_aliases.items():
        body = [re.sub(rf"\b{re.escape(pname_)}\b", alias, ln)
                for ln in body]
    # VAR-record params lose their deref marker: v_F0D3^.f3 -> v_F0D3.f3
    for n in sorted(var_rec_names):
        body = [re.sub(rf"\b{re.escape(n)}\^", n, ln) for ln in body]
    # RECORD AT-alias locals: drop the `local := param^;` line and
    #   strip the deref marker (the local IS the record now)
    for n, (pname_, _rtyp) in rec_at_aliases.items():
        body = [ln for ln in body
                if not re.fullmatch(rf"\s*{re.escape(n)} := {re.escape(pname_)}\^;", ln)]
        body = [re.sub(rf"\b{re.escape(n)}\^", n, ln) for ln in body]
    # byte AT-alias params: v_F026^.f0 -> a_F026[0] (unwrap the
    #   ord()/chr() wrappers _fixup_lines added for char fields)
    for pname_, alias in byte_alias_params.items():
        body = [re.sub(rf"ord\({re.escape(pname_)}\^\.f0\)", f"{alias}[0]", ln)
                for ln in body]
        body = [re.sub(rf"(\s*){re.escape(pname_)}\^\.f0 := chr\((.+)\);",
                       rf"\1{alias}[0] := \2;", ln) for ln in body]
        body = [re.sub(rf"\b{re.escape(pname_)}\^\.f0\b", f"{alias}[0]", ln)
                for ln in body]
    # detached bodies carry the function name in a comment
    # (BEGIN {term}), as in the original sources
    begin = f"{bindent}BEGIN {{{pname}}}" if detached else f"{bindent}BEGIN"
    return lines, [begin] + body + [f"{bindent}END;"]


def main():
    name = sys.argv[1].lower()
    sym = load_sym(sys.argv[sys.argv.index("--sym") + 1]) if "--sym" in sys.argv else {}
    instrs, raw, base = load_instrs(name)
    stub = next(k for k, ins in enumerate(instrs)
                if ins.op == "call" and ins.args == "00515h")
    # with procedures, the next instruction is a JP over their definitions
    main_idx = stub + 1
    if instrs[main_idx].op == "jp":
        main_idx = next(k for k, ins in enumerate(instrs)
                        if ins.addr == h16(instrs[stub + 1].args))
    dec = Dec(instrs, raw, base, sym)
    all_procs = collect_procs(instrs, raw, base)
    real = {p.entry: p for p in all_procs if p.exit_addr is not None}
    for p in all_procs:
        if p.exit_addr is None:  # JP trampoline -> map to the real proc
            tgt = next(h16(i.args) for i in instrs if i.addr == p.entry)
            dec.procs[p.entry] = real[tgt]
        else:
            dec.procs[p.entry] = p
    # nesting: a proc is nested in another if its body (pre-parse scan)
    # references a slot in the other's work area
    def refs(p):
        # slot loads hl,(addr) and stores (addr),hl / (addr),a
        out = set()
        for ins in instrs[p.body_idx:]:
            if ins.addr >= p.exit_addr:
                break
            if ins.op != "ld":
                continue
            if ins.args.startswith("hl,(") and ins.args.endswith(")"):
                out.add(h16(ins.args[4:-1]))
            elif ins.args.startswith("(") and (ins.args.endswith("),hl")
                                               or ins.args.endswith("),a")):
                # LD (HL),A etc. have no address; only hex immediates count
                inner = ins.args[1:ins.args.index(")")]
                if re.fullmatch(r"[0-9a-f]+h", inner):
                    out.add(h16(inner))
        return out
    # parent = innermost proc whose work area a references; a
    # middle proc may touch its parent's locals only through its
    # own nested procs, so propagate references through children
    # to a fixpoint (children precede parents in the code stream)
    refsets = {p.entry: refs(p) for p in dec.procs.values()}
    parent = {}
    while True:
        changed = False
        for a in dec.procs.values():
            areas = set(refsets[a.entry])
            for caddr in [e for e, par in parent.items() if par == a.entry]:
                areas |= refsets[caddr]
            cands = [b for b in dec.procs.values()
                     if b is not a and b.body_idx > a.body_idx
                     and any(b.base <= r < b.base + b.size for r in areas)]
            if cands:
                # innermost frame is not necessarily the parent: a
                #   sibling nested proc (search) may own locals the
                #   child (insert) also touches, but the parent
                #   (addkey) owns the params both use. The parent
                #   frame is the largest of the candidates
                pick = max(cands, key=lambda b: b.base + b.size).entry
                if parent.get(a.entry) != pick:
                    parent[a.entry] = pick
                    changed = True
        if not changed:
            break
    # Fallback: a nested proc may not touch its parent's locals at
    # all (getsymbol uses only globals), but it is only called from
    # inside its parent's subtree. A procedure with exactly one
    # distinct non-self caller is nested in that caller (top-level
    # procs are called from main or from several procs; functions
    # are left to the work-area rule, e.g. freemem).
    def callees(p):
        out = set()
        for ins in instrs:
            if p.body_addr <= ins.addr < p.exit_addr and ins.op == "call" \
                    and is_imm16(ins.args):
                tgt = h16(ins.args)
                if tgt in dec.procs:
                    out.add(dec.procs[tgt].entry)
        return out
    for a in dec.procs.values():
        if a.entry in parent or a.result_slot is not None:
            continue
        callers = {b.entry for b in dec.procs.values()
                   if b is not a and a.entry in callees(b)}
        if len(callers) == 1:
            parent[a.entry] = next(iter(callers))
    # a nested proc called from several procs in one subtree (keyseq
    #   from keyboard and from addakey) belongs to their lowest
    #   common ancestor, not to the largest work-area candidate:
    #   re-parent to the LCA of its callers when one exists
    def _ancestors(e):
        seen, out = set(), []
        while e in parent and e not in seen:
            seen.add(e); e = parent[e]; out.append(e)
        return out
    for a in dec.procs.values():
        if a.result_slot is None:
            continue
        _callers = {b.entry for b in dec.procs.values()
                    if b is not a and a.entry in callees(b)}
        if len(_callers) < 2:
            continue
        _chains = [[c] + _ancestors(c) for c in _callers]
        _common = [e for e in _chains[0]
                   if all(e in ch for ch in _chains[1:])]
        if _common and _common[-1] != parent.get(a.entry):
            parent[a.entry] = _common[-1]
    children = {}
    for child, par in parent.items():
        children.setdefault(par, []).append(child)
    top_procs = list({id(p): p for p in dec.procs.values()
                      if p.entry not in parent}.values())

    # Parse first (populates max_bound, arrays, slots, type_for), then
    # emit in declaration order: declaration order is descending
    # address, since storage is allocated upward in reverse
    # declaration order. VAR precedes procedures, as in the sources.
    dec.i = next(k for k, ins in enumerate(dec.ins)
                 if ins.addr == instrs[main_idx].addr)
    try:
        lines, _ = dec.parse_block(set(), "  ")
        lines = _fixup_lines(dec, lines)
    except (ValueError, IndexError) as e:
        # hybrid mode: main body hand-authored against the reference
        #   source; procs are still emitted from their own parses
        print(f"main parse fail: {e}", file=sys.stderr)
        lines = ["  (* DECOMPILE FAIL in main body *)"]

    def emit_tree(p, indent="", detached=False,
                  ancestor_params=frozenset()):
        # Recursive: parse children subtrees first so parameter/
        # local typing sees their str_ptrs/reals/char_slots
        # evidence, then emit: parent declaration, kids in
        #   ascending base (declaration order), then the parent's
        #   body. Returns (decl_lines, body_lines) so a parent can
        #   splice this subtree in as one inline block or as
        #   decl/body parts. Kids are emitted in call-graph
        #   topological order (see below).
        kids = sorted(children.get(p.entry, []),
                      key=lambda a: dec.procs[a].base)
        # nested procs are emitted inline (declaration immediately
        #   followed by its body) in call-graph topological order:
        #   PolyPascal-80 generates code in encounter order, so a
        #   proc's body must appear only after the bodies of the
        #   procs it calls. Headers alone do not reserve code
        #   (deferred BEGINs bind unpredictably), so all kids are
        #   inline; cycles fall back to ascending base
        kid = {caddr: emit_tree(dec.procs[caddr], indent + "  ",
                                ancestor_params=ancestor_params
                                | set(p.params))
               for caddr in kids}
        try:
            decls, bodies = emit_proc(dec, p, indent,
                                      ancestor_params=ancestor_params)
        except (ValueError, IndexError) as e:
            # hybrid mode (owner 2026-12-25): uncovered idioms emit a
            #   FAIL marker; the proc body is hand-authored against org/
            print(f"emit fail {p.entry:04X}h: {e}", file=sys.stderr)
            decls = [f"{indent}PROCEDURE proc_{p.entry:04X};"]
            bodies = [f"{indent}BEGIN",
                      f"{indent}  (* DECOMPILE FAIL at {e} *)",
                      f"{indent}END;"]
        if not kids:
            return decls, bodies
        kid_set = set(kids)
        deps = {}
        for caddr in kids:
            called = {int(m.group(1), 16)
                      for ln in kid[caddr][1]
                      for m in re.finditer(r"\bproc_([0-9A-F]+)\s*\(", ln)}
            deps[caddr] = called & kid_set
        order, done = [], set()
        while len(order) < len(kids):
            ready = [c for c in kids
                     if c not in done and deps[c] <= done]
            if not ready:
                ready = [c for c in kids if c not in done]
            pick = min(ready, key=lambda a: dec.procs[a].base)
            order.append(pick)
            done.add(pick)
        decl_lines = decls
        for caddr in order:
            decl_lines += kid[caddr][0] + kid[caddr][1]
        return decl_lines, bodies

    # Pre-parse every proc once (lines discarded) so record/pointer
    # synthesis sees all evidence before any declaration is emitted:
    # a child's param type may depend on a call in its parent's body
    # (traverse(root) called from printxref). Each pre-parse uses a
    # fresh Dec: literal resync mutates the instruction stream, so a
    # second parse over the same stream desyncs. Evidence is merged
    # into dec; parsing is deterministic, so emit_tree reproduces it.
    seen = set()
    for p in sorted(dec.procs.values(), key=lambda q: q.entry):
        if p.size is None or p.entry in seen:
            continue
        seen.add(p.entry)
        pre = Dec(instrs, raw, base, sym)
        pre.procs = dec.procs
        pre.i = next(k for k, ins in enumerate(pre.ins) if ins.addr == p.body_addr)
        pre.cur_proc = p
        end_addr = p.exit_addr
        if p.result_slot is not None:
            j = next(k for k, ins in enumerate(pre.ins) if ins.addr == p.exit_addr)
            if pre.ins[j - 3].op == "ld" \
                    and pre.ins[j - 3].args == f"hl,{p.result_slot:05x}h" \
                    and pre.ins[j - 2].op == "call" and pre.ins[j - 2].args == "0056bh" \
                    and pre.ins[j - 1].op == "exx":
                end_addr = pre.ins[j - 3].addr
        try:
            pre.parse_block({end_addr}, "  ")
        except (ValueError, IndexError) as e:
            # hybrid mode (owner 2026-12-25): procs whose idiom is not
            #   covered still contribute partial evidence; their bodies
            #   are emitted as DECOMPILE FAIL markers for manual
            #   authoring against org/
            print(f"pre-parse fail {p.entry:04X}h: {e}", file=sys.stderr)
        dec.slots.update(pre.slots)
        dec.arrays.update(pre.arrays)
        dec.ptr_bases |= pre.ptr_bases
        dec.call_arg_bases |= pre.call_arg_bases
        dec.type_for.update(pre.type_for)
        dec.reals |= pre.reals
        dec.str_ptrs |= pre.str_ptrs
        dec.var_slots |= pre.var_slots
        dec.char_slots |= pre.char_slots
        dec.bool_slots |= pre.bool_slots
        dec.const_str_arrays.update(pre.const_str_arrays)
        dec.const_char_arrays.update(pre.const_char_arrays)
        dec.const_char_owner.update(pre.const_char_owner)
        for k, v in pre.const_char_max.items():
            dec.const_char_max[k] = max(dec.const_char_max.get(k, -1), v)
        dec.const_owner.update(pre.const_owner)
        dec.const_sets.update(pre.const_sets)
        dec.const_set_owner.update(pre.const_set_owner)
        dec.enum_vars |= pre.enum_vars
        dec.enum_var_names |= pre.enum_var_names
        dec.byte_index_bases |= pre.byte_index_bases
        for k, v in pre.const_index_expr.items():
            dec.const_index_expr.setdefault(k, set()).update(v)
        dec.str_lens.update(pre.str_lens)
        dec.str_value_fields |= pre.str_value_fields
        dec.file_slots |= pre.file_slots
        dec.file_io_byte_slots |= pre.file_io_byte_slots
        dec.byte_arith_fields |= pre.byte_arith_fields
        dec.byte_int_fields |= pre.byte_int_fields
        dec.rec_vars.update(pre.rec_vars)
        dec.rec_var_fields.update(pre.rec_var_fields)
        dec.addr_alias_map.update(pre.addr_alias_map)
        dec.addr_alias_targets |= pre.addr_alias_targets
        dec.file_types.update(pre.file_types)
        dec.rec_ptrs |= pre.rec_ptrs
        # a stride-1 byte-array probe is weak evidence: a word/str
        #   load recorded by another proc must win over ("arr", 1)
        for _k, _v in pre.field_evidence.items():
            _cur = dec.field_evidence.get(_k)
            if _cur is None or (_cur[0] == "arr" and _cur[1] == 1):
                dec.field_evidence[_k] = _v
        dec.array_field_evidence.update(pre.array_field_evidence)
        dec.elem_field_evidence.update(pre.elem_field_evidence)
        dec.array_stride.update(pre.array_stride)
        dec.new_sizes.update(pre.new_sizes)
        dec.field_assign.update(pre.field_assign)
        dec.field_assign_val.update(pre.field_assign_val)
        dec.field_ptr_cmp.update(pre.field_ptr_cmp)
        dec.deref_fields |= pre.deref_fields
        dec.field_int_cmp |= pre.field_int_cmp
        for k, v in pre.store_vals.items():
            dec.store_vals.setdefault(k, []).extend(v)
        # call_arg_vals values are lists of args per call site;
        #   update() would keep only the last pre-parse's list,
        #   losing the alias evidence that merges record sizes
        for k, v in pre.call_arg_vals.items():
            dec.call_arg_vals.setdefault(k, []).extend(v)
        dec.arr_ptr_slots.update(pre.arr_ptr_slots)
        dec.f0_push_slots |= pre.f0_push_slots
        for k, v in pre.at_aliases.items():
            dec.at_aliases.setdefault(k, set()).update(v)
        if pre.max_bound is not None:
            dec.max_bound = pre.max_bound if dec.max_bound is None \
                else max(dec.max_bound, pre.max_bound)
    synthesize_records(dec)
    parsed = {p.entry: emit_tree(p) for p in top_procs}
    synthesize_records(dec)  # complete evidence: all procs parsed
    # {$A+} procs start POP IY; {$A-} procs start LD BC,size.
    # {$S+} is not codegen-visible in {$A+} frames; emit it with
    # {$A+} (verified by 0-diff recompile of HEXDUMP).
    a_plus = any(next((i for i in instrs if i.addr == p.entry), None)
                 and next(i for i in instrs if i.addr == p.entry).op == "pop"
                 for p in dec.procs.values())
    # {$I-} suppresses the `call 01E2Ah` iores-clear suffix after
    # every writeln and file op. A binary compiled with it has
    # writelns/file ops but zero `call 01E2Ah` anywhere (DMHOST:
    # the {$I} include header set I-); detect that and reproduce
    # the flags instead of guessing.
    has_write_io = any(i.op == "call" and i.args in
                       ("017fdh", "01a05h", "018d4h", "018e6h",
                        "0190ch", "01840h", "01841h", "018aah")
                       for i in instrs)
    inhibit_iores = has_write_io and not any(
        i.op == "call" and i.args == "01e2ah" for i in instrs)
    if a_plus and inhibit_iores:
        out = [f"PROGRAM {name}; {{$A+,C-,R-,V-,I-}}", ""]
    elif a_plus:
        out = [f"PROGRAM {name}; {{$A+,R-,S+}}", ""]
    else:
        out = [f"PROGRAM {name}; {{$R-}}", ""]
    # one string type per observed max length (CONST string arrays
    # are emitted inside their owning procedure, see emit_proc)
    for p in dec.procs.values():
        for slot, n in getattr(p, "str_param_lens", {}).items():
            dec.str_lens.setdefault(slot, n)
    type_lines = []
    # string lengths also arise from ('str', n) field evidence, which
    # never enters str_lens; declare every length used anywhere
    str_lens_all = set(dec.str_lens.values()) | \
        {t[1] for fields in dec.rec_fields.values()
         for _, t in fields if isinstance(t, tuple)
         and t[0] in ("str", "chararr")} | \
        {int(t[4:]) for fields in dec.rec_fields.values()
         for _, t in fields if isinstance(t, str) and t.startswith("str_")}
    for n in sorted(str_lens_all):
        type_lines.append(f"  str_{n} = STRING[{n}];")
    # named pointer types precede the records that use them
    str_ptrs = sorted({t[1] for fields in dec.rec_fields.values()
                       for _, t in fields if isinstance(t, tuple)
                       and t[0] == "str"})
    for n in str_ptrs:
        type_lines.append(f"  s_{n}ptr = ^str_{n};")
    # field arrays may reference element records never sized by a
    #   pointer slot (p_idxrec via p_nodrec.e[j] only); declare a
    #   placeholder of the correct total size so the ARRAY OF
    #   r_{stride} field type resolves and indexing uses the
    #   observed stride (an empty record would have size 0)
    for fields in list(dec.rec_fields.values()):
        for _, t in fields:
            if isinstance(t, tuple) and t[0] == "arr" and t[1] not in dec.rec_fields:
                dec.rec_fields[t[1]] = [(0, ("bytearr", t[1]))]
    # PPAS packs RECORD fields sequentially, so a field synthesized
    #   at absolute offset > running offset needs padding to land at
    #   the observed offset (e.g. r_6.f4 alone would otherwise be
    #   placed at offset 0 and every `^.f4` load lost its `LD DE,4`).
    #   Sizes: integer 2, byte/char/boolean 1 (boolean stores are
    #   a single `ld (hl),e`, verified: dupkey at 184, klen at
    #   185), pointer 2, STRING[n] n+1 (length byte),
    #   chararr/bytearr n, arr count*elem, FILE OF byte 176 (0xB0,
    #   verified: ffre at 0xB0 in datafile). Unknown size -> no
    #   padding (pre-existing behaviour for that field).
    def field_size(t):
        if t == "integer":
            return 2
        if t in ("byte", "char", "boolean"):
            return 1
        if isinstance(t, str) and t.startswith("str_"):
            return int(t[4:]) + 1  # length byte + chars
        if isinstance(t, tuple):
            if t[0] in ("rec", "str"):
                return 2  # pointer (s_nptr = ^str_n)
            if t[0] in ("chararr", "bytearr"):
                return t[1]
            if t[0] == "arr":
                return (dec.max_bound if dec.max_bound is not None
                        else 1000) * t[1]
            if t[0] == "file" and t[1] == "byte":
                return 176
        return None
    # element records with only some fields observed (p_idxrec via
    #   e[k].nr/.dr): pad the unobserved tail so ARRAY OF r_{sz}
    #   keeps the observed stride (offsets are what codegen sees)
    arr_elem_sizes = {t[1] for fields in dec.rec_fields.values()
                      for _, t in fields
                      if isinstance(t, tuple) and t[0] == "arr"}
    for sz in arr_elem_sizes:
        fields = dec.rec_fields.get(sz)
        if not fields:
            continue
        end = max((off + (field_size(t) or 0) for off, t in fields),
                  default=0)
        if end < sz:
            dec.rec_fields[sz] = fields + [(end, ("bytearr", sz - end))]

    for sz in sorted(dec.rec_fields):
        type_lines.append(f"  r_{sz}ptr = ^r_{sz};")
    for base_name in sorted(getattr(dec, "pp_needed", ())):
        type_lines.append(f"  {base_name}pp = ^{base_name}ptr;")
    def emit_field_list(flist, indent):
        # fields packed sequentially with pads to land at the
        #   observed offsets; returns the lines for the list
        lines = []
        pos = 0
        for off, t in flist:
            if off > pos:
                lines.append(
                    f"{indent}pad_{off}: ARRAY[1..{off - pos}] OF byte;")
                pos = off
            rt = t
            if isinstance(t, tuple):
                t = f"r_{t[1]}ptr" if t[0] == "rec" else \
                    f"s_{t[1]}ptr" if t[0] == "str" else \
                    f"ARRAY[1..{t[1]}] OF char" if t[0] == "chararr" else \
                    f"ARRAY[1..{dec.max_bound if dec.max_bound is not None else 1000}] OF r_{t[1]}" if t[0] == "arr" else \
                    f"ARRAY[1..{t[1]}] OF byte" if t[0] == "bytearr" else \
                    f"FILE OF {t[1]}"
            lines.append(f"{indent}f{off}: {t};")
            pos = off + (field_size(rt) or 0)
        return lines

    # emit records in dependency order: a record may only reference
    #   records already emitted (pointer types are pre-declared
    #   above, so only value references constrain the order)
    _order, _seen = [], set()
    def _visit(sz):
        if sz in _seen:
            return
        _seen.add(sz)
        for _, t in dec.rec_fields.get(sz, []):
            if isinstance(t, tuple) and t[0] in ("arr", "rec") \
                    and t[1] in dec.rec_fields:
                _visit(t[1])
        _order.append(sz)
    for sz in sorted(dec.rec_fields):
        _visit(sz)
    for sz in _order:
        fields = dec.rec_fields[sz]
        # a FILE OF byte field at offset 0 spans 176 bytes; fields
        #   at offsets inside that span belong to a second variant
        #   (original datafile: case 0 = file + ffre.., case 1 =
        #   fil1..ctyp). A flat packed record would push the small
        #   offsets by 176, so emit a CASE integer variant instead
        file_field = next((t for off, t in fields
                           if off == 0 and isinstance(t, tuple)
                           and t[0] == "file"), None)
        if file_field and any(0 < off < field_size(file_field)
                              for off, _ in fields):
            fsz = field_size(file_field)
            case0 = [(off, t) for off, t in fields if off == 0 or off >= fsz]
            case1 = [(off, t) for off, t in fields if 0 < off < fsz]
            type_lines.append(f"  r_{sz} = RECORD")
            type_lines.append("    CASE integer OF")
            l0 = emit_field_list(case0, "        ")
            type_lines.append("      0: (" + l0[0][8:])
            type_lines += l0[1:]
            type_lines[-1] = type_lines[-1][:-1] + ");"
            l1 = emit_field_list(case1, "        ")
            type_lines.append("      1: (" + l1[0][8:])
            type_lines += l1[1:]
            type_lines[-1] = type_lines[-1][:-1] + ");"
            # one END closes both CASE and RECORD (PolyPascal
            #   variant quirk; the original datafile has one END)
            type_lines.append("    END;")
        else:
            type_lines.append(f"  r_{sz} = RECORD")
            type_lines += emit_field_list(fields, "    ")
            type_lines.append("  END;")
    for base_key in sorted(getattr(dec, "array_rec_fields", {})):
        type_lines.append(f"  arr_{base_key:04X}ptr = ^arr_{base_key:04X};")
        type_lines.append(f"  arr_{base_key:04X} = RECORD")
        pos = 0
        for off, t in sorted(dec.array_rec_fields[base_key]):
            if off > pos:
                type_lines.append(
                    f"    pad_{off}: ARRAY[1..{off - pos}] OF byte;")
                pos = off
            rt = t
            if isinstance(t, tuple):
                t = f"arr_{base_key:04X}ptr"
            type_lines.append(f"    f{off}: {t};")
            pos = off + (field_size(rt) or 0)
        type_lines.append("  END;")
    const_lines = []
    if any(getattr(p, "param_sets", set()) for p in dec.procs.values()):
        type_lines.append("  charset = SET OF char;")
    if dec.type_for:
        for (lower, upper_t, typ), tname in dec.type_for.items():
            type_lines.append(f"  {tname} = ARRAY[{lower}..{upper_t}] OF {typ};")
    if type_lines:
        out.append("TYPE")
        out += type_lines
        out.append("")
    if const_lines:
        out.append("CONST")
        out += const_lines
        out.append("")
    proc_slots = set()
    for p in dec.procs.values():
        proc_slots.update(range(p.base, p.base + p.size))
    upper = dec.max_bound if dec.max_bound is not None else 1000
    # code-stream addresses (string-literal addresses recorded as
    #   slots by the pre_str_slot write dispatch) are never globals;
    #   runtime data below base (0x00CA kbd file, 0x00E1 byte)
    #   is a real global, just never gap-filled
    globals_ = sorted(
        [a for a in dec.arrays if not isinstance(a, tuple)
         and a >= base and a not in dec.const_char_arrays
         and a not in dec.const_str_arrays]
        + [a for a in dec.arrays2d if a >= base]
        + [a for a in dec.slots if a != 0x00E1  # buflen builtin
           and (a < 0x100 or a >= 0x8000)
           and a not in proc_slots and a not in dec.arrays
           and a not in dec.arrays2d and a not in dec.const_char_arrays],
        reverse=True)
    if globals_:
        # sizes in bytes, for gap filling below
        def _d2_upper(addr):
            lo1, lo2, stride = dec.arrays2d[addr]
            slot1, _ = dec.dim_slots.get(addr, (None, None))
            return dec.for_bounds[slot1][1] if slot1 in dec.for_bounds else lo1 + stride - 1

        def gsize(addr):
            if addr in dec.arrays2d:
                return (_d2_upper(addr) - dec.arrays2d[addr][0] + 1) * dec.arrays2d[addr][2]
            if addr in dec.arrays:
                lower, typ = dec.arrays[addr]
                if addr in dec.array_stride:
                    return (upper - lower + 1) * dec.array_stride[addr]
                return (upper - lower + 1) * (2 if typ == "integer" else 1)
            if addr in dec.str_lens:
                return dec.str_lens[addr] + 1
            if addr in dec.reals:
                return 6
            if addr in dec.file_slots:
                # text file control block: 2-byte var + 174 bytes
                return 176
            return 2
        # unreferenced globals (x1/x2/x3) occupy gaps between referenced
        # ones; if SYM names tile the gap with a uniform stride, emit
        # one declaration per name (stride 6 -> real, 2 -> integer),
        # else fill with an integer array of the exact size
        proc_entries = {p.entry for p in dec.procs.values()}
        decls = []
        prev_end = None
        for addr in sorted(globals_):
            if prev_end is not None and addr > prev_end and prev_end >= base \
                    and addr >= base:
                named = sorted(a for a in dec.sym
                               if prev_end <= a < addr
                               and a not in proc_slots
                               and a not in proc_entries)
                strides = {b - a for a, b in zip(named, named[1:])} \
                    if len(named) > 1 else {addr - prev_end} if named else set()
                if named and named[0] == prev_end and len(strides) == 1 \
                        and named[-1] + next(iter(strides)) == addr:
                    stride = next(iter(strides))
                    typ = "real" if stride == 6 else "integer"
                    for a in named:
                        decls.append((a, dec.sym[a], typ))
                else:
                    decls.append((prev_end, f"v_{prev_end:04X}",
                                  f"ARRAY[1..{(addr - prev_end) // 2}] OF integer"))
            decls.append((addr, None, None))
            prev_end = addr + gsize(addr)
        out.append("VAR")
        for addr, gname, gtyp in sorted(decls, key=lambda d: -d[0]):
            if gname is not None:
                out.append(f"  {gname}: {gtyp};")
            elif addr in dec.arrays2d:
                lo1, lo2, stride = dec.arrays2d[addr]
                out.append(f"  {dec.arr_name(addr)}: ARRAY[{lo1}..{_d2_upper(addr)}, "
                           f"{lo2}..{lo2 + stride - 1}] OF byte;")
            elif addr in dec.arrays:
                lower, typ = dec.arrays[addr]
                if addr in dec.call_arg_bases and (lower, upper, typ) in dec.type_for:
                    out.append(f"  {dec.arr_name(addr)}: {dec.type_for[(lower, upper, typ)]};")
                else:
                    out.append(f"  {dec.arr_name(addr)}: ARRAY[{lower}..{upper}] OF {typ};")
            elif addr in dec.slot_types:
                out.append(f"  {dec.slots[addr]}: {dec.slot_types[addr]};")
            elif addr in dec.rec_vars:
                out.append(f"  {dec.slots[addr]}: r_{dec.rec_vars[addr]};")
            elif addr in dec.str_lens:
                out.append(f"  {dec.slots[addr]}: str_{dec.str_lens[addr]};")
            elif addr in dec.reals:
                out.append(f"  {dec.slots[addr]}: real;")
            elif addr in dec.file_slots:
                out.append(f"  {dec.slots[addr]}: {dec.file_types.get(addr, 'text')};")
            elif addr in dec.bool_slots:
                out.append(f"  {dec.slots[addr]}: boolean;")
            elif addr in dec.char_slots and addr >= 0x100:
                # runtime data below 0x100 (buflen at 0x00E1) is
                #   an integer despite the byte-store shape
                out.append(f"  {dec.slots[addr]}: char;")
            else:
                out.append(f"  {dec.slots[addr]}: integer;")
        out.append("")
    for p in sorted(top_procs, key=lambda p: p.base, reverse=True):
        out += parsed[p.entry][0] + parsed[p.entry][1]
        out.append("")
    out += ["BEGIN"] + lines + ["END."]
    # PPAS editor/compiler rejects source lines longer than 126 chars
    # (verified: 126 OK, 127 -> Error 67/91 at compile time)
    too_long = [i + 1 for i, l in enumerate(out) if len(l) > 126]
    if too_long:
        print(f"warning: lines over 126 chars: {too_long}", file=sys.stderr)
    text = "\n".join(out)
    if "-o" in sys.argv:
        # PPAS reads LF-only sources as one line: emit CRLF (the
        # compiler tolerates a missing trailing ^Z, see ppas_check)
        open(sys.argv[sys.argv.index("-o") + 1], "wb").write(
            (text + "\n").replace("\n", "\r\n").encode("ascii"))
    else:
        print(text)


if __name__ == "__main__":
    main()
