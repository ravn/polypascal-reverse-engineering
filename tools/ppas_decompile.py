#!/usr/bin/env python3
"""Prototype PolyPascal-80 decompiler (main programs, no procedures).

Disassembles a user-code slice with z80dasm, recognizes the
VERIFIED-BINARY codegen idioms (see analysis/*.md) and emits
structured Pascal-like source with slot-placeholder names.
Usage: tools/ppas_decompile.py NAME [-o OUT]
Reads work/<name>.memcode.bin and the Code range from
work/<name>.mem.log. Verify by recompiling the output and
diffing normalized instruction streams.
"""
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CMPS = {0x06BE: "=", 0x070B: ">", 0x071F: "<", 0x06D1: "<>",
        0x06F7: "<=", 0x006E4: ">="}
ARITH = {0x0734: "*", 0x074E: "DIV", 0x077F: "MOD"}


class Instr:
    __slots__ = ("addr", "op", "args")

    def __init__(self, addr, text):
        self.addr = addr
        parts = text.split(None, 1)
        self.op = parts[0]
        self.args = parts[1] if len(parts) > 1 else ""


def load_instrs(name):
    log = open(os.path.join(ROOT, f"work/{name}.mem.log"), errors="ignore").read()
    base = int(re.search(r"Code:\s*\d+ bytes \(([0-9A-Fa-f]+)-", log).group(1), 16)
    out = subprocess.run(
        ["z80dasm", "-a", os.path.join(ROOT, f"work/{name}.memcode.bin")],
        capture_output=True, text=True).stdout
    instrs = []
    for line in out.splitlines():
        m = re.match(r"\t(.+?)\t+;([0-9A-Fa-f]+)\s*$", line)
        if m:
            instrs.append(Instr(int(m.group(2), 16) - 0x100 + base, m.group(1).strip()))
    return instrs


def h16(s):
    return int(s.rstrip("h"), 16)


def is_imm16(args):
    return re.fullmatch(r"0[0-9a-f]+h", args) is not None


def s16(v):
    return v - 0x10000 if v >= 0x8000 else v


class Dec:
    def __init__(self, instrs):
        self.ins = instrs
        self.i = 0
        self.slots = {}
        self.arrays = {}

    def cur(self, k=0):
        j = self.i + k
        return self.ins[j] if j < len(self.ins) else None

    def name(self, addr):
        return self.slots.setdefault(addr, f"v_{addr:04X}")

    def expect(self, op, args=None):
        ins = self.cur()
        if ins is None or ins.op != op or (args is not None and ins.args != args):
            raise ValueError(f"at {ins.addr if ins else 'EOF'}: expected {op} {args or ''}, "
                             f"got {ins.op} {ins.args}" if ins else "EOF")
        self.i += 1
        return ins

    # ---- expressions -------------------------------------------------
    def _is_array_address(self):
        """After 'LD HL,imm; PUSH HL': array address iff a DEC HL appears
        before the POP DE (write-args push then LD HL,width instead)."""
        for ins in self.ins[self.i + 1:self.i + 20]:
            if ins.op == "dec" and ins.args == "hl":
                return True
            if ins.op == "pop" and ins.args == "de":
                return False
        return False

    def parse_primary(self):
        """Return ('val', expr) or ('addr', base, index, lower)."""
        ins = self.cur()
        if ins.op == "ld" and ins.args.startswith("hl,(") and ins.args.endswith(")"):
            self.i += 1
            return ("val", self.name(h16(ins.args[4:-1])))
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]):
            base = h16(ins.args[3:])
            self.i += 1
            if self.cur() and self.cur().op == "push" and self.cur().args == "hl" \
                    and self._is_array_address():
                self.i += 1
                _, idx = self.parse_expr()
                lower = 0
                while self.cur() and self.cur().op == "dec" and self.cur().args == "hl":
                    lower += 1
                    self.i += 1
                self.expect("pop", "de")
                self.expect("add", "hl,de")
                return ("addr", (base, idx, lower))
            return ("val", str(s16(base)))
        raise ValueError(f"at {ins.addr}: bad primary {ins.op} {ins.args}")

    def parse_expr(self):
        """Parse an HL expression. Returns ('val', expr) or
        ('cond', left, op, right). A comparison CALL ends the parse."""
        kind, left = self.parse_primary()
        if kind == "addr":
            self.expect("ld", "l,(hl)")
            self.expect("ld", "h,000h")
            self.arrays[left[0]] = (left[2], "boolean")
            left = f"a_{left[0]:04X}[{left[1]}]"
        while self.cur() and self.cur().op == "push" and self.cur().args == "hl":
            self.i += 1
            _, right = self.parse_primary()
            self.expect("pop", "de")
            nxt = self.cur()
            if nxt.op == "add" and nxt.args == "hl,de":
                self.i += 1
                left = f"({left} + {right})"
            elif nxt.op == "ex" and nxt.args == "de,hl":
                self.i += 1
                self.expect("or", "a")
                self.expect("sbc", "hl,de")
                left = f"({left} - {right})"
            elif nxt.op == "call" and h16(nxt.args) in ARITH:
                self.i += 1
                left = f"({left} {ARITH[h16(nxt.args)]} {right})"
            elif nxt.op == "call" and h16(nxt.args) in CMPS:
                self.i += 1
                return ("cond", left, CMPS[h16(nxt.args)], right)
            else:
                raise ValueError(f"at {nxt.addr}: bad binary tail {nxt.op} {nxt.args}")
        return ("val", left)

    # ---- control -----------------------------------------------------
    def _is_for_setup(self):
        seq = self.ins[self.i:self.i + 8]
        return (len(seq) == 8 and seq[1].op == "push" and seq[1].args == "hl"
                and seq[3].op == "pop" and seq[3].args == "de"
                and seq[4].op == "call" and h16(seq[4].args) in (0x06A5, 0x06B5)
                and seq[5].op == "ld" and seq[5].args == "a,d"
                and seq[6].op == "or" and seq[6].args == "e"
                and seq[7].op == "jp" and seq[7].args.startswith("z,"))

    def _at_for_tail(self, slot, body_start):
        seq = self.ins[self.i:self.i + 5]
        return (len(seq) == 5 and seq[0].op == "ld" and seq[0].args == f"hl,({slot:05x}h)"
                and seq[1].op == "inc" and seq[1].args == "hl"
                and seq[2].op == "pop" and seq[2].args == "de"
                and seq[3].op == "dec" and seq[3].args == "de"
                and seq[4].op == "jp" and seq[4].args == f"{body_start:05x}h")

    def parse_block(self, ends, indent, stop_backjump=None, for_tail=None):
        lines = []
        while self.cur() and self.cur().addr not in ends:
            if for_tail and self._at_for_tail(*for_tail):
                self.i += 5
                return lines, True
            if stop_backjump is not None and self.cur().op == "jp" \
                    and self.cur().args == f"{stop_backjump:05x}h":
                self.i += 1
                return lines, True
            lines.extend(self.parse_statement(ends, indent, stop_backjump, for_tail))
        return lines, False

    def parse_statement(self, ends, indent, stop_backjump, for_tail):
        ins = self.cur()
        if ins.op == "call" and ins.args == "014dch":
            return self.parse_write(indent)
        if ins.op == "ld" and ins.args.startswith("hl,") and self.cur(1) \
                and self.cur(1).op == "call" and self.cur(1).args == "014dch":
            return self.parse_write(indent, preloaded=True)
        if ins.op == "jp" and ins.args == "01eebh":
            self.i += 1
            return []
        if ins.op == "ld" and ins.args.startswith("hl,") and is_imm16(ins.args[3:]) \
                and self._is_for_setup():
            return self.parse_for(ends, indent)
        start = self.cur().addr
        kind, left = self.parse_primary()
        if kind == "addr":
            base, idx, lower = left
            if self.cur() and self.cur().op == "ld" and self.cur().args == "l,(hl)":
                self.i += 1
                self.expect("ld", "h,000h")
                self.arrays[base] = (lower, "boolean")
                left = f"a_{base:04X}[{idx}]"
                # fall through to binary/condition handling below
            else:
                self.expect("push", "hl")
                _, val = self.parse_expr()
                self.expect("ex", "de,hl")
                self.expect("pop", "hl")
                self.expect("ld", "(hl),e")
                self.arrays[base] = (lower, "boolean")
                if val in ("1", "0"):
                    val = "TRUE" if val == "1" else "FALSE"
                return [f"{indent}a_{base:04X}[{idx}] := {val};"]
        # continue a binary/condition expression from the primary
        while self.cur() and self.cur().op == "push" and self.cur().args == "hl":
            self.i += 1
            _, right = self.parse_primary()
            self.expect("pop", "de")
            nxt = self.cur()
            if nxt.op == "add" and nxt.args == "hl,de":
                self.i += 1; left = f"({left} + {right})"
            elif nxt.op == "ex" and nxt.args == "de,hl":
                self.i += 1
                self.expect("or", "a"); self.expect("sbc", "hl,de")
                left = f"({left} - {right})"
            elif nxt.op == "call" and h16(nxt.args) in ARITH:
                self.i += 1; left = f"({left} {ARITH[h16(nxt.args)]} {right})"
            elif nxt.op == "call" and h16(nxt.args) in CMPS:
                self.i += 1
                self.expect("bit", "0,l")
                jp = self.expect("jp")
                return self._finish_condition(jp, start, f"{left} {CMPS[h16(nxt.args)]} {right}",
                                              ends, indent, stop_backjump, for_tail)
            else:
                raise ValueError(f"at {nxt.addr}: bad binary tail {nxt.op} {nxt.args}")
        tgt = self.cur()
        if tgt.op == "ld" and tgt.args.startswith("(") and tgt.args.endswith(",hl"):
            self.i += 1
            slot = h16(tgt.args[1:tgt.args.index(')')])
            return [f"{indent}{self.name(slot)} := {left};"]
        if tgt.op == "bit" and tgt.args == "0,l":
            self.i += 1
            jp = self.expect("jp")
            return self._finish_condition(jp, start, left, ends, indent, stop_backjump, for_tail)
        raise ValueError(f"at {tgt.addr}: expected store/test, got {tgt.op} {tgt.args}")

    def _finish_condition(self, jp, start, cond, ends, indent, stop_backjump, for_tail):
        if not jp.args.startswith("z,"):
            raise ValueError(f"at {jp.addr}: expected JP Z, got {jp.args}")
        else_t = h16(jp.args[2:])
        # WHILE if a backward JP to the condition start appears before else_t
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
                                         stop_backjump=stop_backjump, for_tail=for_tail)
        lines = [f"{indent}IF {cond} THEN", f"{indent}BEGIN"] + then_lines
        # No ELSE when control falls through to else_t as a FOR tail or
        # WHILE back-jump (JP Z skips only the then-block, not an else).
        is_tail = (for_tail and self._at_for_tail(*for_tail)) or \
                  (stop_backjump is not None and self.cur() and self.cur().op == "jp"
                   and self.cur().args == f"{stop_backjump:05x}h")
        if else_t not in ends and not is_tail:
            else_lines, _ = self.parse_block(ends, indent + "  ",
                                             stop_backjump=stop_backjump, for_tail=for_tail)
            lines += [f"{indent}END ELSE", f"{indent}BEGIN"] + else_lines
        lines.append(f"{indent}END;")
        return lines

    def parse_for(self, ends, indent):
        lo = s16(h16(self.cur().args[3:])); self.i += 1
        self.expect("push", "hl")
        hi = s16(h16(self.cur().args[3:])); self.i += 1
        self.expect("pop", "de")
        downto = h16(self.cur().args) == 0x06B5; self.i += 1
        guard = self.cur().addr  # FOR tail jumps back to this LD A,D guard
        self.expect("ld", "a,d"); self.expect("or", "e")
        exit_t = h16(self.expect("jp").args[2:])
        self.expect("push", "de")
        a=self.cur().args; slot = h16(a[1:a.index(')')]); self.i += 1  # LD (slot),HL
        body, _ = self.parse_block(ends | {exit_t}, indent + "  ",
                                   for_tail=(slot, guard))
        return [f"{indent}FOR {self.name(slot)} := {lo} {'DOWNTO' if downto else 'TO'} {hi} DO",
                f"{indent}BEGIN"] + body + [f"{indent}END;"]

    def parse_write(self, indent, preloaded=False):
        if preloaded:
            kind, left = self.parse_primary()
            if kind == "addr":
                self.expect("ld", "l,(hl)")
                self.expect("ld", "h,000h")
                self.arrays[left[0]] = (left[2], "boolean")
                left = f"a_{left[0]:04X}[{left[1]}]"
            self.expect("call", "014dch")
            self.expect("push", "hl")
            width = s16(h16(self.cur().args[3:])); self.i += 1
            self.expect("call", "01756h")
            args, writeln = [f"{left}:{width}"], False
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
            else:
                kind, left = self.parse_primary()
                if kind == "addr":
                    self.expect("ld", "l,(hl)")
                    self.expect("ld", "h,000h")
                    self.arrays[left[0]] = (left[2], "boolean")
                    left = f"a_{left[0]:04X}[{left[1]}]"
                self.expect("push", "hl")
                width = s16(h16(self.cur().args[3:])); self.i += 1
                self.expect("call", "01756h")
                args.append(f"{left}:{width}")
        kw = "writeln" if writeln else "write"
        if writeln and not args:
            return [f"{indent}writeln;"]
        return [f"{indent}{kw}({', '.join(args)});"]


def main():
    name = sys.argv[1].lower()
    instrs = load_instrs(name)
    start = next(k for k, ins in enumerate(instrs)
                 if ins.op == "call" and ins.args == "00515h") + 1
    dec = Dec(instrs[start:])
    lines, _ = dec.parse_block(set(), "  ")
    out = [f"PROGRAM {name}; {{$R-}}", "", "VAR"]
    for addr in sorted(dec.arrays):
        lower, typ = dec.arrays[addr]
        out.append(f"  a_{addr:04X}: ARRAY[{lower}..15000] OF {typ};")
    for addr in sorted(dec.slots):
        out.append(f"  {dec.slots[addr]}: integer;")
    out += ["", "BEGIN"] + lines + ["END."]
    text = "\n".join(out)
    if "-o" in sys.argv:
        open(sys.argv[sys.argv.index("-o") + 1], "w").write(text + "\n")
    else:
        print(text)


if __name__ == "__main__":
    main()
