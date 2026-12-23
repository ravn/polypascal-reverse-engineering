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
        0x06F7: "<=", 0x006E4: ">="}
ARITH = {0x0734: "*", 0x074E: "DIV", 0x077F: "MOD"}
REAL_CMPS = {0x06C7: "=", 0x06DA: "<>", 0x06ED: ">=", 0x0701: "<=",
             0x0715: ">", 0x0728: "<"}
REAL_OPS = {0x0A25: "+", 0x0A2E: "-", 0x0A36: "*", 0x0A3B: "/"}
REAL_FNS = {0x0C82: "sqrt", 0x0CC3: "sin", 0x0CBB: "cos",
            0x0E82: "arctan", 0x0D67: "ln", 0x0DF2: "exp", 0x0C39: "int",
            0x0C70: "frac", 0x0100C: "round", 0x0101A: "trunc"}
STR_CMPS = {0x06CC: "=", 0x06DF: "<>", 0x072D: "<", 0x0706: "<=",
            0x071A: ">", 0x06F2: ">="}


class Instr:
    __slots__ = ("addr", "op", "args")

    def __init__(self, addr, text):
        self.addr = addr
        parts = text.split(None, 1)
        self.op = parts[0]
        self.args = parts[1] if len(parts) > 1 else ""


def disasm_bytes(data, load_addr, tag):
    """z80dasm -a on raw bytes; addresses remapped from origin 0x100."""
    path = os.path.join(ROOT, f"work/.decomp_{tag}.bin")
    open(path, "wb").write(data)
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


def _enum_member(dec, value):
    # enum member names have no address, so they can only come from
    # the SYM file (@<base> line); without a name, keep the ordinal
    # so recompilation reproduces the same code
    if dec.const_str_arrays:
        entry = dec.named.get(next(iter(dec.const_str_arrays)))
        if entry and value < len(entry[3]):
            return entry[3][value]
    return f"e{value}"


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
        if not all(0x20 <= b <= 0x7E for b in chars):
            break
        out.append(chars.decode("ascii"))
        off += stride
    return out


def _in_elem(v):
    # set elements are char codes in CALC (0x20..0x7E); integers otherwise
    if 0x20 <= v <= 0x7E:
        return f"'{chr(v)}'"
    return str(s16(v))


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
    def __init__(self, entry, base, size, params, body_idx):
        self.entry = entry
        self.base = base
        self.size = size
        self.params = params      # slot addresses in source order
        self.body_idx = body_idx
        self.exit_addr = None
        self.body = []
        self.result_slot = None   # functions only: real result slot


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


def collect_procs(instrs):
    """Find {$A-} procedure entries: LD BC,size; LD HL,base;
    CALL 00547h; then either POP IY; (POP HL; LD (slot),HL)*;
    PUSH IY (params) or directly the body (nested, no params)."""
    procs = []
    k = 0
    while k < len(instrs) - 3:
        if (instrs[k].op == "ld" and instrs[k].args.startswith("bc,") and is_imm16(instrs[k].args[3:])
                and instrs[k + 1].op == "ld" and instrs[k + 1].args.startswith("hl,") and is_imm16(instrs[k + 1].args[3:])
                and instrs[k + 2].op == "call" and instrs[k + 2].args == "00547h"):
            size = h16(instrs[k].args[3:])
            base = h16(instrs[k + 1].args[3:])
            if instrs[k + 3].op == "pop" and instrs[k + 3].args == "iy":
                params_rev, j = [], k + 4
                while j + 1 < len(instrs):
                    if (instrs[j].op == "pop" and instrs[j].args == "hl"
                            and instrs[j + 1].op == "ld" and instrs[j + 1].args.startswith("(")
                            and instrs[j + 1].args.endswith(",hl")):
                        a = instrs[j + 1].args
                        params_rev.append(h16(a[1:a.index(")")]))
                        j += 2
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
                    else:
                        break
                if j < len(instrs) and instrs[j].op == "push" and instrs[j].args == "iy":
                    procs.append(Proc(instrs[k].addr, base, size, params_rev[::-1], j + 1))
                    k = j + 1
                    continue
            else:
                procs.append(Proc(instrs[k].addr, base, size, [], k + 3))
                k += 3
                continue
        k += 1
    # call sites use CALL <trampoline> where the trampoline is a bare
    # JP <entry> just past the stub (e.g. CALL 081BFh -> JP 0831Ch)
    entries = {p.entry for p in procs}
    for ins in instrs:
        if ins.op == "jp" and is_imm16(ins.args) and h16(ins.args) in entries:
            procs.append(Proc(ins.addr, None, None, None, None))
    for p in procs:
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
    def __init__(self, instrs, raw, base, sym=None, named=None):
        self.ins = instrs
        self.raw = raw
        self.base = base
        self.i = 0
        self.slots = {}
        self.arrays = {}       # base_key -> (lower, elem_type)
        self.ptr_bases = set()  # param slots used as array pointer base
        self.call_arg_bases = set()  # global array bases passed as VAR args
        self.type_for = {}     # (lower, upper, typ) -> named TYPE name
        self.procs = {}        # entry addr -> Proc
        self.max_bound = None  # largest TO / <= literal seen (array upper)
        self.sym = sym or {}
        # const-array base -> (enum type, array type, const name, members)
        self.named = named or {}
        self.reals = set()     # slot addresses used as real variables
        self.str_ptrs = set()  # slots used as string pointers (00579h)
        self.var_slots = set()  # slots dereferenced as VAR pointers
        self.char_slots = set()  # slots stored via LD A,L (char/byte)
        self.bool_slots = set()  # slots stored via LD A,L with 0/1
        self.const_str_arrays = {}  # base addr -> stride (string CONST arrays)
        self.const_owner = {}       # base addr -> entry of discovering proc
        self.enum_vars = set()      # slots used as CASE/FOR enum variables
        self.str_lens = {}          # string slot -> max length (from read B)
        self.cur_proc = None   # proc whose body is being parsed
        self._real_lit = False  # last real primary was a literal (EXX done)

    def cur(self, k=0):
        j = self.i + k
        return self.ins[j] if j < len(self.ins) else None

    def name(self, addr):
        return self.slots.setdefault(addr, self.sym.get(addr, f"v_{addr:04X}"))

    def arr_name(self, base_key):
        if isinstance(base_key, tuple):
            return self.name(base_key[1])
        if base_key in self.const_str_arrays:
            entry = self.named.get(base_key)
            return entry[2] if entry else f"c_{base_key:04X}"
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
                    # DEC (lower bound), a scale (ADD HL,HL / CALL 00734h),
                    # or a string element load (LD L,(HL)) after ADD HL,DE
                    if seen_dec or seen_scale:
                        return True
                    if after is not None and after.op == "ld" \
                            and after.args == "l,(hl)":
                        return True
                    # string element store: address saved with PUSH HL,
                    # value computed, then POP HL; LD (HL),E
                    if after is not None and after.op == "push" \
                            and after.args == "hl":
                        for m in range(k + 3, len(seq) - 1):
                            if seq[m].op == "pop" and seq[m].args == "hl" \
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

    def _is_proc_call(self):
        """Lookahead: (LD HL,x; PUSH HL)+ plus real args
        (LD HL,x; CALL 01044h/0056Bh; PUSH BC; PUSH DE; PUSH HL)
        followed by CALL <known entry>."""
        j = self.i
        while j < len(self.ins) and self.ins[j].op == "ld" \
                and self.ins[j].args.startswith("hl,"):
            if j + 1 < len(self.ins) and self.ins[j + 1].op == "push" \
                    and self.ins[j + 1].args == "hl":
                j += 2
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
        if ins.op == "ld" and ins.args.startswith("hl,(") and ins.args.endswith(")"):
            slot = h16(ins.args[4:-1])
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
            if self.cur() and self.cur().op == "call" and self.cur().args == "00775h":
                self.i += 1  # CALL 00775h; EX DE,HL follows (result in DE)
                self._pending_ex = True
                return ("val", f"random({unpar(str(s16(base)))})")
            if base in self.arrays:  # bare array base: a VAR-array argument
                self.call_arg_bases.add(base)
                return ("val", self.arr_name(base))
            return ("val", str(s16(base)))
        raise ValueError(f"at {ins.addr}: bad primary {ins.op} {ins.args}")

    def _finish_array_address(self, base_key):
        _, idx = self.parse_expr()
        if self.cur() and self.cur().op == "ld" and self.cur().args == "h,000h":
            self.i += 1  # byte index (enum) -> word
        lower = 0
        while self.cur() and self.cur().op == "dec" and self.cur().args == "hl":
            lower += 1
            self.i += 1
        size = 1
        if self.cur() and self.cur().op == "add" and self.cur().args == "hl,hl":
            size = 2
            self.i += 1
        elif self.cur() and self.cur().op == "ld" and self.cur().args.startswith("de,") \
                and is_imm16(self.cur().args[3:]) and self.cur(1) \
                and self.cur(1).op == "call" and self.cur(1).args == "00734h":
            size = h16(self.cur().args[3:])
            self.i += 2
        self.expect("pop", "de")
        self.expect("add", "hl,de")
        if isinstance(base_key, tuple):
            self.var_slots.add(base_key[1])  # array/string base via VAR pointer
        # string element: pointer base, byte size, no DEC/scale (offset 0
        # is the length byte, so index 1 maps directly)
        is_str = isinstance(base_key, tuple) and size == 1 and lower == 0
        if is_str:
            lower = 1
        return ("addr", (base_key, idx, lower, size, is_str))

    def _array_load(self, base_key, idx, lower, size, is_str=False):
        """Consume the load sequence after an array address; return expr."""
        if is_str:
            self.expect("ld", "l,(hl)")
            self.expect("ld", "h,000h")
            self.str_ptrs.add(base_key[1])
            self._char_left = True  # byte/char element: format cmp operands
            return f"{self.name(base_key[1])}[{unpar(idx)}]"
        if size == 1:
            self.expect("ld", "l,(hl)")
            self.expect("ld", "h,000h")
            self._char_left = True
            typ = "boolean"
        else:
            self.expect("ld", "e,(hl)")
            self.expect("inc", "hl")
            self.expect("ld", "d,(hl)")
            self.expect("ex", "de,hl")
            typ = "integer"
        self.arrays[base_key] = (lower, typ)
        return f"{self.arr_name(base_key)}[{unpar(idx)}]"

    def _array_store_tail(self, size):
        if self.cur() and self.cur().op == "ex" and self.cur().args == "de,hl":
            self.i += 1
        self.expect("pop", "hl")
        self.expect("ld", "(hl),e")
        if size == 2:
            self.expect("inc", "hl")
            self.expect("ld", "(hl),d")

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
            kind, right = self.parse_primary()
            if kind == "addr":
                right = self._array_load(*right)
        if getattr(self, "_pending_ex", False):
            self._pending_ex = False
            self.expect("ex", "de,hl")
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
                    right = f"'{chr(n)}'"
                elif left in [v for k, v in self.slots.items()
                              if k in self.char_slots] \
                        or left in [v for k, v in self.sym.items()
                                    if k in self.char_slots]:
                    right = f"chr({n})"
        if nxt.op == "add" and nxt.args == "hl,de":
            self.i += 1
            return ("val", f"({left} + {right})")
        if nxt.op == "ex" and nxt.args == "de,hl":
            self.i += 1
            self.expect("or", "a")
            self.expect("sbc", "hl,de")
            return ("val", f"({left} - {right})")
        if nxt.op == "call" and h16(nxt.args) in ARITH:
            self.i += 1
            return ("val", f"({left} {ARITH[h16(nxt.args)]} {right})")
        if is_cmp:
            self.i += 1
            return ("cond", left, CMPS[h16(nxt.args)], right)
        raise ValueError(f"at {nxt.addr}: bad binary tail {nxt.op} {nxt.args}")

    def parse_expr(self):
        """Parse an HL expression. Returns ('val', expr) or
        ('cond', left, op, right). A comparison CALL ends the parse."""
        kind, left = self.parse_primary()
        if kind == "addr":
            left = self._array_load(*left)
        if getattr(self, "_pending_ex", False):
            self._pending_ex = False
            self.expect("ex", "de,hl")
        while self.cur() and self.cur().op == "push" and self.cur().args == "hl":
            self.i += 1
            res = self._binary_tail(left)
            if res[0] == "cond":
                return res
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
                if triple == (0x02182, 0x0DAA2, 0x0490F):
                    self.i += 3
                    if self.cur() and self.cur().op == "exx":
                        self.i += 1
                        self._real_lit = True
                    return "pi"
                raise ValueError(f"at {ins.addr}: unknown real literal {triple}")
            # integer literal converted to real: LD HL,imm; CALL 01044h
            if self.cur(1) and self.cur(1).op == "call" and self.cur(1).args == "01044h":
                self.i += 2
                return str(s16(h16(ins.args[3:])))
            raise ValueError(f"at {ins.addr}: bad real load {ins.args}")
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

    def parse_real_expr(self):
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
        seq = self.ins[self.i:self.i + 12]
        if len(seq) < 8 or seq[1].op != "push" or seq[1].args != "hl":
            return False
        for j in range(2, len(seq) - 4):
            if seq[j].op == "pop" and seq[j].args == "de" \
                    and seq[j + 1].op == "call" \
                    and h16(seq[j + 1].args) in (0x06A5, 0x06B5) \
                    and seq[j + 2].op == "ld" and seq[j + 2].args == "a,d" \
                    and seq[j + 3].op == "or" and seq[j + 3].args == "e" \
                    and seq[j + 4].op == "jp" and seq[j + 4].args.startswith("z,"):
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
        return 0

    def parse_block(self, ends, indent, stop_backjump=None, for_tail=None,
                    stop_uncond=False):
        lines = []
        starts = []  # (first-instr addr, line count before) per statement
        while self.cur() and self.cur().addr not in ends:
            if stop_uncond and self.cur().op == "jp" \
                    and not self.cur().args.startswith(("z,", "nz,", "c,", "nc,")):
                return lines, True  # leave the JP for the IF/ELSE handler
            if for_tail and (n := self._at_for_tail(*for_tail)):
                self.i += n
                return lines, True
            if stop_backjump is not None and self.cur().op == "jp" \
                    and self.cur().args == f"{stop_backjump:05x}h":
                self.i += 1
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
        return lines, False

    def _is_real_start(self):
        ins = self.cur()
        if ins.op == "call" and h16(ins.args) in self.procs \
                and self.procs[h16(ins.args)].result_slot is not None:
            return True
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]):
            nxt = self.cur(1)
            if nxt and nxt.op == "call" and nxt.args in ("0056bh", "01044h"):
                return True
            if nxt and nxt.op == "ld" and nxt.args.startswith("de,"):
                return True
        return False

    def parse_statement(self, ends, indent, stop_backjump, for_tail):
        ins = self.cur()
        if self._is_real_start():
            start = ins.addr
            res = self.parse_real_expr()
            if res[0] == "cond":
                self.expect("bit", "0,l")
                jp = self.expect("jp")
                return self._finish_condition(
                    jp, start, f"{unpar(res[1])} {res[2]} {unpar(res[3])}",
                    ends, indent, stop_backjump, for_tail)
            left = res[1]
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
                    self.expect("call", "005dah")
                    elems.append(f"{_in_elem(h16(ld.args[3:]))}..{_in_elem(h16(hi.args[3:]))}")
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
            self.expect("bit", "0,l")
            jp = self.expect("jp")
            return self._finish_condition(jp, start_addr := ins.addr, cond,
                                          ends, indent, stop_backjump, for_tail)
        if ins.op == "call" and h16(ins.args) in self.procs:
            p = self.procs[h16(ins.args)]
            if p.result_slot is None and not p.params:
                self.i += 1
                return [f"{indent}{self.sym.get(p.entry, f'proc_{p.entry:04X}')};"]
        if ins.op == "ld" and ins.args.startswith("hl,(") and self.cur(1) \
                and self.cur(1).op == "call" and self.cur(1).args == "00579h":
            # val(copy(<str>, start, count), dest, err):
            #   LD HL,(ptr); CALL 00579h; LD HL,start; PUSH HL;
            #   <count>; CALL 008A7h; LD HL,dest; PUSH HL;
            #   LD HL,err; CALL 01D57h
            src = h16(ins.args[4:-1]); self.i += 2
            self.str_ptrs.add(src)
            st = self.expect("ld")
            self.expect("push", "hl")
            kind, count = self.parse_expr()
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
                if self.cur_proc:
                    self.const_owner.setdefault(addr[0], self.cur_proc.entry)
                cmp_ins = self.expect("call")
                self.expect("bit", "0,l")
                jp = self.expect("jp")
                return self._finish_condition(
                    jp, ins.addr,
                    f"{copy_expr} {STR_CMPS[h16(cmp_ins.args)]} "
                    f"{self.arr_name(addr[0])}[{unpar(addr[1])}]",
                    ends, indent, stop_backjump, for_tail)
            d = self.expect("ld")
            self.expect("push", "hl")
            e = self.expect("ld")
            self.expect("call", "01d57h")
            return [f"{indent}val({copy_expr}, "
                    f"{self.name(h16(d.args[3:]))}, {self.name(h16(e.args[3:]))});"]
        if ins.op == "ld" and ins.args.startswith("hl,(") and self.cur(1) \
                and self.cur(1).op == "ld" and self.cur(1).args == "h,000h" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args.startswith("de,") and is_imm16(self.cur(2).args[3:]) \
                and self.cur(3) and self.cur(3).op == "or" \
                and self.cur(4) and self.cur(4).op == "sbc" \
                and self.cur(5) and self.cur(5).op == "jp" \
                and self.cur(5).args.startswith("nz,"):
            # CASE: subtractive chain: LD HL,(slot); LD H,0; LD DE,delta;
            #   OR A; SBC HL,DE; JP NZ,next; <body>; JP end; ADD HL,DE;
            #   LD DE,delta; OR A; SBC HL,DE; JP NZ,next; ...
            slot = h16(ins.args[4:-1])
            self.enum_vars.add(slot)
            self.i += 6  # load, LD H,0, LD DE,delta, OR A, SBC, JP NZ
            value = h16(self.ins[self.i - 4].args[3:])  # first delta: absolute
            # char CASEs start with a printable constant; enum CASEs start
            # at ordinal 0
            is_char_case = 0x20 <= value <= 0x7E
            lines = [f"{indent}CASE {self.name(slot)} OF"]
            end_t = None
            first = True
            while True:
                body, stopped = self.parse_block(
                    ends | ({end_t} if end_t else set()),
                    indent + "  ", stop_uncond=True)
                if is_char_case:
                    label = f"'{chr(value)}'"
                else:
                    label = _enum_member(self, value)
                lines.append(f"{indent + '  '}{label}:")
                lines.extend(body)
                if stopped:
                    # body ended with JP end_t (leave it for us)
                    end_t = h16(self.cur().args)
                    self.i += 1
                if self.cur() and self.cur().op == "add" \
                        and self.cur().args == "hl,de":
                    # restore HL, next step
                    self.i += 1
                    d = self.expect("ld")
                    value = h16(d.args[3:])  # deltas are absolute label values
                    self.expect("or", "a")
                    self.expect("sbc", "hl,de")
                    self.expect("jp")
                    continue
                break
            lines.append(f"{indent}END;")
            return lines
        if ins.op == "call" and ins.args == "014dch":
            return self.parse_write(indent)
        if ins.op == "ld" and ins.args.startswith("hl,") and self.cur(1) \
                and self.cur(1).op == "call" and self.cur(1).args == "014dch":
            return self.parse_write(indent, preloaded=True)
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self.cur(1) and self.cur(1).op == "push" and self.cur(1).args == "hl" \
                and self._is_array_address() and self._is_array_write_preloaded():
            # array-address, load, then CALL 014DC: preloaded array write
            return self.parse_write(indent, preloaded=True)
        if ins.op == "jp" and ins.args == "01eebh":
            self.i += 1
            return []
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self._is_for_setup():
            return self.parse_for(ends, indent)
        if ins.op == "ld" and ins.args.startswith("hl,") and self._is_proc_call():
            # procedure call: (LD HL,arg; PUSH HL)* CALL <entry>
            args = []
            while self.cur() and self.cur().op == "ld" and self.cur().args.startswith("hl,"):
                if self.cur(1) and self.cur(1).op == "push" \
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
            return [f"{indent}{self.sym.get(p.entry, f'proc_{p.entry:04X}')}"
                    f"({', '.join(args)});"]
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
            cmp_ins = self.expect("call")
            if h16(cmp_ins.args) not in STR_CMPS:
                raise ValueError(f"at {cmp_ins.addr}: bad string cmp {cmp_ins.args}")
            cond = f"{self.name(slot)} {STR_CMPS[h16(cmp_ins.args)]} {lit}"
            if self.cur() and self.cur().op == "push" and self.cur().args == "hl":
                # boolean AND of two string comparisons
                self.i += 1
                addr2 = self.expect("ld")
                slot2 = h16(addr2.args[3:])
                self.expect("call", "00579h")
                lit2 = self._parse_cmp_literal()
                cmp2 = self.expect("call")
                self.str_ptrs.add(slot2)
                self.expect("pop", "de")
                self.expect("ld", "a,l")
                self.expect("and", "e")
                self.expect("ld", "l,a")
                cond = (f"({cond}) AND "
                        f"({self.name(slot2)} {STR_CMPS[h16(cmp2.args)]} {lit2})")
            self.expect("bit", "0,l")
            jp = self.expect("jp")
            return self._finish_condition(jp, ins.addr, cond, ends, indent,
                                          stop_backjump, for_tail)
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
                and self.cur(1) and self.cur(1).op == "ld" \
                and self.cur(1).args == "a,l" \
                and self.cur(2) and self.cur(2).op == "ld" \
                and self.cur(2).args == "(000e1h),a":
            # hidden buflen := strlen before read(s); compiler internal
            self.i += 3
            return []
        start = self.cur().addr
        kind, left = self.parse_primary()
        if kind == "addr":
            base_key, idx, lower, size, is_str = left
            if self.cur() and self.cur().op == "push" and self.cur().args == "hl":
                self.i += 1
                _, val = self.parse_expr()
                self._array_store_tail(size)
                if is_str:
                    self.str_ptrs.add(base_key[1])
                    lhs = f"{self.name(base_key[1])}[{unpar(idx)}]"
                    # char arithmetic is inlined as ord()/chr() in the
                    # source: s[i] - 32 -> chr(ord(s[i]) - 32)
                    val = unpar(val)
                    m = re.match(r"^(.+?) ([+\-*/]) (.+)$", val)
                    if m and "[" in m.group(1):
                        val = f"chr(ord({m.group(1)}) {m.group(2)} {m.group(3)})"
                else:
                    self.arrays[base_key] = (lower, "boolean" if size == 1 else "integer")
                    lhs = f"{self.arr_name(base_key)}[{unpar(idx)}]"
                    if size == 1 and val in ("1", "0"):
                        val = "TRUE" if val == "1" else "FALSE"
                return [f"{indent}{lhs} := {unpar(val)};"]
            if self.cur() and self.cur().op == "call" and self.cur().args == "00579h":
                # string array element as current string: len(arr[idx])
                self.i += 1
                self.const_str_arrays[base_key] = size
                if self.cur_proc:
                    self.const_owner.setdefault(base_key, self.cur_proc.entry)
                if self.cur() and self.cur().op == "call" and self.cur().args == "008dfh":
                    self.i += 1
                    left = f"len({self.arr_name(base_key)}[{unpar(idx)}])"
                else:
                    raise ValueError(f"at {self.cur().addr}: expected len after 00579h")
            else:
                left = self._array_load(base_key, idx, lower, size, is_str)
        if self.cur() and self.cur().op == "ld" and self.cur().args == "h,000h":
            self.i += 1  # byte -> word zero-extend (char/boolean operand)
            self._char_left = True
        not_flag = False
        if self.cur() and self.cur().args == "a,l" and self.cur(1) \
                and self.cur(1).op == "xor" and self.cur(1).args == "001h" \
                and self.cur(2) and self.cur(2).op == "ld" and self.cur(2).args == "l,a":
            self.i += 3  # NOT: LD A,L; XOR 001h; LD L,A
            not_flag = True
        while self.cur() and self.cur().op == "push" and self.cur().args == "hl":
            self.i += 1
            res = self._binary_tail(left)
            if res[0] == "cond":
                if self.cur() and self.cur().op == "push" and self.cur().args == "hl":
                    # boolean AND of two comparisons: first result pushed,
                    # second comparison, POP DE; LD A,L; AND E; LD L,A
                    self.i += 1
                    k2, left2 = self.parse_primary()
                    if k2 == "addr":
                        left2 = self._array_load(*left2)
                    if self.cur() and self.cur().op == "ld" \
                            and self.cur().args == "h,000h":
                        self.i += 1
                    self.expect("push", "hl")
                    res2 = self._binary_tail(left2)
                    if res2[0] != "cond":
                        raise ValueError("AND needs two comparisons")
                    self.expect("pop", "de")
                    self.expect("ld", "a,l")
                    self.expect("and", "e")
                    self.expect("ld", "l,a")
                    cond = (f"({unpar(res[1])} {res[2]} {unpar(res[3])}) AND "
                            f"({unpar(res2[1])} {res2[2]} {unpar(res2[3])})")
                    self.expect("bit", "0,l")
                    jp = self.expect("jp")
                    return self._finish_condition(jp, start, cond, ends, indent,
                                                  stop_backjump, for_tail)
                self.expect("bit", "0,l")
                jp = self.expect("jp")
                return self._finish_condition(jp, start,
                                              f"{unpar(res[1])} {res[2]} {unpar(res[3])}",
                                              ends, indent, stop_backjump, for_tail)
            left = res[1]
        if self.cur() and self.cur().op == "ex" and self.cur().args == "de,hl":
            # store through a VAR pointer: EX DE,HL; LD HL,(slot);
            #   LD (HL),E; INC HL; LD (HL),D
            self.i += 1
            ptr = self.expect("ld")
            slot = h16(ptr.args[4:-1])
            self.var_slots.add(slot)
            self.expect("ld", "(hl),e")
            self.expect("inc", "hl")
            self.expect("ld", "(hl),d")
            return [f"{indent}{self.name(slot)} := {unpar(left)};"]
        tgt = self.cur()
        if tgt.op == "ld" and tgt.args.startswith("(") and tgt.args.endswith(",hl"):
            self.i += 1
            slot = h16(tgt.args[1:tgt.args.index(")")])
            return [f"{indent}{self.name(slot)} := {unpar(left)};"]
        if tgt.op == "ld" and tgt.args == "a,l":
            # char/byte store: LD A,L; LD (slot),A
            self.i += 1
            store = self.expect("ld")
            slot = h16(store.args[1:store.args.index(")")])
            val = left
            if left.lstrip("-").isdigit():
                v = int(left)
                if 0x20 <= v <= 0x7E:
                    val = f"'{chr(v)}'"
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
            return [f"{indent}{self.name(slot)} := {val};"]
        if tgt.op == "bit" and tgt.args == "0,l":
            self.i += 1
            jp = self.expect("jp")
            return self._finish_condition(jp, start,
                                          f"NOT({left})" if not_flag else left,
                                          ends, indent, stop_backjump, for_tail)
        raise ValueError(f"at {tgt.addr}: expected store/test, got {tgt.op} {tgt.args}")

    def _finish_condition(self, jp, start, cond, ends, indent, stop_backjump, for_tail):
        if not jp.args.startswith("z,"):
            raise ValueError(f"at {jp.addr}: expected JP Z, got {jp.args}")
        else_t = h16(jp.args[2:])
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
            if self.cur().addr == else_t and h16(self.cur().args) in ends:
                # JP Z targeted this skip JP directly: no ELSE; the JP
                # skips an enclosing block, consume it and return. If
                # the target is not an enclosing end, the JP belongs
                # to an outer IF/ELSE chain - leave it for that handler
                self.i += 1
                lines.append(f"{indent}END;")
                return lines
            end_t = h16(self.cur().args)
            self.i += 1
            else_lines, _ = self.parse_block(ends | {end_t}, indent + "  ",
                                             stop_backjump=stop_backjump,
                                             for_tail=for_tail)
            lines += [f"{indent}END ELSE", f"{indent}BEGIN"] + else_lines
        lines.append(f"{indent}END;")
        return lines

    def parse_for(self, ends, indent):
        lo = s16(h16(self.cur().args[3:])); self.i += 1
        self.expect("push", "hl")
        if self.cur().op == "ld" and self.cur().args.startswith("hl,(") \
                and self.cur(1) and self.cur(1).op == "call" \
                and self.cur(1).args == "00579h" \
                and self.cur(2) and self.cur(2).op == "call" \
                and self.cur(2).args == "008dfh":
            slot = h16(self.cur().args[4:-1]); self.i += 3
            hi = f"len({self.name(slot)})"
            self.str_ptrs.add(slot)
        else:
            hi = s16(h16(self.cur().args[3:])); self.i += 1
            self.max_bound = hi if self.max_bound is None else max(self.max_bound, hi)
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
        else:
            a = self.cur().args; slot = h16(a[1:a.index(")")]); self.i += 1  # LD (slot),HL
        body, _ = self.parse_block(ends | {exit_t}, indent + "  ", for_tail=(slot, guard))
        if slot in self.enum_vars and isinstance(lo, int) and isinstance(hi, int):
            lo, hi = _enum_member(self, lo), _enum_member(self, hi)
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
        after = self.raw[off + 1 + ln:off + 1 + ln + 3]
        if after == b"\xcd\xfd\x17":
            end_addr += 6
            self._lit_done, self._lit_writeln = True, True
        elif after == b"\xcd\x2a\x1e":
            end_addr += 3
            self._lit_done, self._lit_writeln = True, False
        else:  # literal is one of several write args: no tail yet
            self._lit_done, self._lit_writeln = False, False
        if not self.cur() or self.cur().addr != end_addr:
            self.ins = self.ins[:self.i] + disasm_bytes(
                self.raw[end_addr - self.base:], end_addr, "resync")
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
            self.ins = self.ins[:self.i] + disasm_bytes(
                self.raw[end_addr - self.base:], end_addr, "resync")
        return f"'{text}'"

    def _parse_write_value(self):
        kind, left = self.parse_primary()
        if kind == "addr":
            left = self._array_load(*left)
        return left

    def parse_write(self, indent, preloaded=False):
        if preloaded:
            left = self._parse_write_value()
            self.expect("call", "014dch")
            self.expect("push", "hl")
            width = s16(h16(self.cur().args[3:])); self.i += 1
            self.expect("call", "01756h")
            args, writeln = [f"{unpar(left)}:{width}"], False
        else:
            self.expect("call", "014dch")
            args, writeln = [], False
        while True:
            ins = self.cur()
            if ins.op == "call" and ins.args == "017fdh":
                writeln = True; self.i += 1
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
            elif ins.op == "ld" and self.cur(1) and self.cur(1).op == "call" \
                    and self.cur(1).args == "0056bh":
                # real argument: LD HL,addr; CALL 0056Bh; PUSH BC; PUSH DE;
                #   PUSH HL; LD HL,18; PUSH HL; LD HL,0FFFF; CALL 017A9h
                args.append(self.parse_real_primary())
                self.expect("push", "bc")
                self.expect("push", "de")
                self.expect("push", "hl")
                self.expect("ld")  # width (0012h = 18)
                self.expect("push", "hl")
                self.expect("ld")  # precision (0FFFFh)
                self.expect("call", "017a9h")
            else:
                left = self._parse_write_value()
                self.expect("push", "hl")
                width = s16(h16(self.cur().args[3:])); self.i += 1
                self.expect("call", "01756h")
                args.append(f"{unpar(left)}:{width}")
        kw = "writeln" if writeln else "write"
        if writeln and not args:
            return [f"{indent}writeln;"]
        return [f"{indent}{kw}({', '.join(args)});"]


def load_sym(path):
    """ZSID-style SYM file: 'XXXX name' per line, address = hex slot
    address. Blank lines and ';'/'#' comments are skipped.
    Returns (sym, named): named maps a const string-array base
    address to (enum type, array type, const name, [members]) for
    '@XXXX enum_type array_type const_name member...' lines -- enum
    members have no address of their own, so the SYM file is the
    only source for their names."""
    sym, named = {}, {}
    for line in open(path, encoding="ascii", errors="replace"):
        line = line.strip()
        if not line or line.startswith((";", "#")):
            continue
        parts = line.split()
        if parts[0].startswith("@"):
            if not re.fullmatch(r"@[0-9A-Fa-f]{4}", parts[0]) or len(parts) < 5:
                raise ValueError(f"bad SYM line: {line!r}")
            named[int(parts[0][1:], 16)] = (parts[1], parts[2], parts[3],
                                             parts[4:])
            continue
        if len(parts) != 2 or not re.fullmatch(r"[0-9A-Fa-f]{4}", parts[0]):
            raise ValueError(f"bad SYM line: {line!r}")
        sym[int(parts[0], 16)] = parts[1]
    return sym, named


def _param_is_var(dec, p, slot):
    """A parameter is VAR iff parsing observed the slot dereferenced as
    a pointer: array/string base (var_slots), string access (str_ptrs),
    or a store through the pointer (var_slots). Argument pushes
    (LD HL,(slot); PUSH HL) are not evidence - they occur for value
    parameters too."""
    return slot in dec.var_slots or slot in dec.str_ptrs


def _local_type(dec, a):
    if a in dec.reals:
        return "real"
    if a in dec.enum_vars and dec.const_str_arrays:
        base = next(iter(dec.const_str_arrays))
        entry = dec.named.get(base)
        return entry[0] if entry else f"enum_{base:04X}"
    if a in dec.char_slots:
        return "char"
    if a in dec.bool_slots:
        return "boolean"
    return "integer"


def emit_proc(dec, p, indent, detached=False):
    """Parse one procedure and return (declaration lines, body lines).

    PolyPascal is a one-pass compiler: a nested procedure must be
    DECLARED before any call to it, but its body may be deferred.
    The compiler binds a detached BEGIN block to the most recent
    declaration still lacking a body (LIFO), so all declarations
    come first and bodies follow in reverse declaration order."""
    dec.i = p.body_idx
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
    for slot in p.params:
        var = _param_is_var(dec, p, slot)
        if slot in dec.reals:
            typ = "real"
        elif slot in dec.str_ptrs:
            typ = "str"
        elif slot in arr_slots:
            typ = dec.type_for[(1, upper, "integer")]
        else:
            typ = "integer"
        params.append(f"{'VAR ' if var else ''}{dec.name(slot)}: {typ}")
    pname = dec.sym.get(p.entry, f"proc_{p.entry:04X}")
    plist = f"({'; '.join(params)})" if params else ""
    if indent:
        lines.append("")  # blank line before nested declarations
    if p.result_slot is not None:
        lines.append(f"{indent}FUNCTION {pname}{plist}: real;")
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
        entry = dec.named.get(base_addr)
        enum_t, arr_t, const_n = (entry[0], entry[1], entry[2]) if entry else \
            (f"enum_{base_addr:04X}", f"t_{base_addr:04X}", f"c_{base_addr:04X}")
        lines.append(f"{indent}TYPE")
        lines.append(f"{indent}  {enum_t} = "
                     f"({', '.join(_enum_member(dec, k) for k in range(len(values)))});")
        lines.append(f"{indent}  {arr_t} = ARRAY[{enum_t}] "
                     f"OF STRING[{stride - 1}];")
        lines.append(f"{indent}CONST")
        lines.append(f"{indent}  {const_n}: {arr_t} = "
                     f"({', '.join(repr(v) for v in values)});")
    # locals come before nested procs (nested bodies may use them)
    locals_ = [a for a in sorted(dec.slots, reverse=True)
               if p.base <= a < p.base + p.size and a not in p.params]
    if locals_:
        lines.append(f"{indent}VAR")
        for a in locals_:
            lines.append(f"{indent}  {dec.slots[a]}: {_local_type(dec, a)};")
    # detached bodies carry the function name in a comment
    # (BEGIN {term}), as in the original sources
    begin = f"{bindent}BEGIN {{{pname}}}" if detached else f"{bindent}BEGIN"
    return lines, [begin] + body + [f"{bindent}END;"]


def main():
    name = sys.argv[1].lower()
    sym, named = load_sym(sys.argv[sys.argv.index("--sym") + 1]) \
        if "--sym" in sys.argv else ({}, {})
    instrs, raw, base = load_instrs(name)
    stub = next(k for k, ins in enumerate(instrs)
                if ins.op == "call" and ins.args == "00515h")
    # with procedures, the next instruction is a JP over their definitions
    main_idx = stub + 1
    if instrs[main_idx].op == "jp":
        main_idx = next(k for k, ins in enumerate(instrs)
                        if ins.addr == h16(instrs[stub + 1].args))
    dec = Dec(instrs, raw, base, sym, named)
    all_procs = collect_procs(instrs)
    real = {p.entry: p for p in all_procs if p.size is not None}
    for p in all_procs:
        if p.size is None:  # JP trampoline -> map to the real proc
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
                out.add(h16(ins.args[1:ins.args.index(")")]))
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
                pick = min(cands, key=lambda b: b.body_idx).entry
                if parent.get(a.entry) != pick:
                    parent[a.entry] = pick
                    changed = True
        if not changed:
            break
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
    lines, _ = dec.parse_block(set(), "  ")

    def emit_tree(p, indent="", detached=False):
        # Recursive: parse children subtrees first so parameter/
        # local typing sees their str_ptrs/reals/char_slots
        # evidence, then emit: parent declaration, first-declared
        # nested proc inline (its name must anchor the nested
        # scope), remaining declarations in descending base
        # address (declaration order), remaining bodies in
        # ascending entry address (code order, matching the
        # original), then the parent's body. Returns
        # (decl_lines, body_lines) so a parent can splice this
        # subtree in as one inline block or as decl/body parts.
        kids = sorted(children.get(p.entry, []),
                      key=lambda a: dec.procs[a].base, reverse=True)
        kid = {caddr: emit_tree(dec.procs[caddr], indent + "  ",
                                detached=(caddr != kids[0]))
               for caddr in kids}
        decls, bodies = emit_proc(dec, p, indent, detached)
        if not kids:
            return decls, bodies
        decl_lines = decls + kid[kids[0]][0] + kid[kids[0]][1]
        for caddr in kids[1:]:
            decl_lines += kid[caddr][0]
        body_lines = []
        for caddr in sorted(kids[1:], key=lambda a: dec.procs[a].entry):
            body_lines += kid[caddr][1]
        return decl_lines, body_lines + bodies

    parsed = {p.entry: emit_tree(p) for p in top_procs}
    out = [f"PROGRAM {name}; {{$R-}}", ""]
    # str type from the read() max length (CONST string arrays are
    # emitted inside their owning procedure, see emit_proc)
    type_lines = []
    if dec.str_lens:
        type_lines.append(f"  str = STRING[{max(dec.str_lens.values())}];")
    const_lines = []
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
    globals_ = sorted(
        [a for a in dec.arrays if not isinstance(a, tuple)]
        + [a for a in dec.slots if a not in proc_slots and a not in dec.arrays],
        reverse=True)
    if globals_:
        # sizes in bytes, for gap filling below
        def gsize(addr):
            if addr in dec.arrays:
                lower, typ = dec.arrays[addr]
                return (upper - lower + 1) * (2 if typ == "integer" else 1)
            if addr in dec.str_lens:
                return dec.str_lens[addr] + 1
            if addr in dec.reals:
                return 6
            return 2
        # unreferenced globals (x1/x2/x3) occupy gaps between referenced
        # ones; if SYM names tile the gap with a uniform stride, emit
        # one declaration per name (stride 6 -> real, 2 -> integer),
        # else fill with an integer array of the exact size
        proc_entries = {p.entry for p in dec.procs.values()}
        decls = []
        prev_end = None
        for addr in sorted(globals_):
            if prev_end is not None and addr > prev_end:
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
            elif addr in dec.arrays:
                lower, typ = dec.arrays[addr]
                if addr in dec.call_arg_bases and (lower, upper, typ) in dec.type_for:
                    out.append(f"  {dec.arr_name(addr)}: {dec.type_for[(lower, upper, typ)]};")
                else:
                    out.append(f"  {dec.arr_name(addr)}: ARRAY[{lower}..{upper}] OF {typ};")
            elif addr in dec.str_lens:
                out.append(f"  {dec.slots[addr]}: str;")
            elif addr in dec.reals:
                out.append(f"  {dec.slots[addr]}: real;")
            else:
                out.append(f"  {dec.slots[addr]}: integer;")
        out.append("")
    for p in sorted(top_procs, key=lambda p: p.base, reverse=True):
        out += parsed[p.entry][0] + parsed[p.entry][1]
        out.append("")
    out += ["BEGIN"] + lines + ["END."]
    text = "\n".join(out)
    if "-o" in sys.argv:
        open(sys.argv[sys.argv.index("-o") + 1], "w").write(text + "\n")
    else:
        print(text)


if __name__ == "__main__":
    main()
