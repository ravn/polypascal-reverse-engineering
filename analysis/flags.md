# Compiler flags (VERIFIED-BINARY, mostly negative)

Defaults (DOCUMENTED Appendix C): A-, B+, C+, I+,
R+, S-, U-, V+, W4.

## `{$U+}` / `{$C}`: stub flag byte + RST 38h (VERIFIED-BINARY, `FLGU4`/`FLGC2`/`FLGU3`/`FLGCU`)

The program stub passes the flags to the runtime init
(`CALL 00325h`) in `BC`: B is the Ctrl-C/S enable byte
(`$C+` -> `0FFh`, `$C-` -> `00h`), C is the U byte
(`$U+` -> `FFh`, `$U-` -> `00h`). Init stores B at
`000EFh` (prefix line 411), and the I/O routines gate
their `CP 003h` (Ctrl-C) / `CP 013h` (Ctrl-S) checks on
`000EFh` — so `$C` is handled entirely in the runtime
keyboard routines, exactly as hypothesised. `$U+`
inserts a one-byte `RST 38h` before every statement
(3 statements in `FLGU4` -> 3 RSTs). Init also installs
a jump at `0038h` to the handler at `01E04h`, which
polls the keyboard via `0026Ch`/`0028Ch` and exits via
`01E2Ah` on Ctrl-C. (An earlier straight-line
comparison missed the RSTs; the per-statement pattern
is now verified directly.)

## `{$W1}`: no rejection of nested WITH

`FLGW.PAS` nests two `with` statements under
`{$W1}` (default W4); it compiled without error.
Whether W affects slot allocation is untested.

## `{$I-}`: no I/O error checks (VERIFIED-BINARY, `FLGI.PAS`)

Same text-file writer as `FIOW` but with `{$I-}`:
zero `CALL 01E2Ah` calls in the user code (vs. one
after every file operation by default). The `I+`
error check is therefore generated per I/O call and
removed wholesale by `{$I-}`.

## `{$B-}` vs `{$B+}`: forced line read (VERIFIED-BINARY, `FLGB`/`FLGBM`)

Bare `read(a, b)` under default `{$B+}` starts with
`CALL 0150Dh` (force a new line), then two `0167Eh`
integer reads. Under `{$B-}` the `0150Dh` call is
absent and the two `0167Eh` calls follow the
`014DCh` prologue directly — matching the DOCUMENTED
behaviour (ch. 16.1: `{$B+}` always loads a new line
for a bare `read`; `{$B-}` waits until the line
buffer is empty).

## `{$V-}`: compile-time check only (VERIFIED-BINARY, `FLGV`/`FLGVP`)

A procedure with a formal `VAR s: shortstr`
(`string[5]`) called with a `string[10]` variable
compiles and runs under `{$V-}` (`hello` printed),
but is rejected under default `{$V+}` with
`Error 36` (line 13, the call). `{$V-}` therefore
relaxes a compile-time type check (manual ch. 15.5);
no codegen difference was observed in the accepted
call. Note: the formal parameter must be a *named*
type — `VAR s: string[5]` directly gives Error 6.

## Done elsewhere

`{$A+}` (procedures), `{$R-}`/`{$S}` (arrays).

## Appendix C completeness (VERIFIED-BINARY)

All 14 directives in Appendix C (A, B, C, D, F, G, I, K, P, R, S, U, V, W)
have been probed. The 9 CP/M-80-relevant ones (A, B, C, I, R, S, U, V, W)
are covered above. The MS-DOS/PolyPascal-86-only ones — D (device check),
F (max open files), G (input buffer), K (stack check, 86-only), P (output
buffer) — are silently ignored by V3.10: `FLAG86.PAS` with all five, and
each individually, compiles, and the generated code is identical (modulo
load addresses) to a no-directive control. The same holds for an invented
directive (`{$Z+}`, `FLAGZ.PAS`), so V3.10 ignores unrecognised directive
letters generally rather than rejecting them. `{$I}` with a filename is
the include facility, covered by the single-`{$I}`-only finding in
`distribution-validation.md`.

## `{$U+}` as a tracing primitive (VERIFIED-BINARY)

The RST 38h handler is byte-identical across all generated programs
(first 8 bytes at 01E04h: `CD 6C 02 7C B5 C8 3A EF`). Patching it
to `LD A,(F000h); INC A; LD (F000h),A; RET` counts executed
statements; `tools/trace_u.py` does this and reports the count from
a cpmemu `--save-memory` dump. Verified on FLGU4: 3 statements, count 3.

Vector installation (VERIFIED-BINARY, 00330h-0033Ah): when the U byte
(C of the stub's BC) is nonzero, entry_init writes `LD A,0C3h;
LD (0038h),A; LD HL,01E04h; LD (0039h),HL` -- i.e. PPAS installs a
JP at $38 itself. ZSID/SID uses the same trap family but a different
vector: RST 7 as the return-to-debugger trap plus pass points set at
arbitrary addresses (SID Users Guide, ZSID manual §3). PPAS's $U+
inserts the trap at every statement; ZSID patches individual
instructions. The counter in tools/trace_u.py reuses PPAS's own
vector rather than adding one.

## RST 38h placement (VERIFIED-BINARY; UTEST/UNEST/QSORTU)

One `RST 38h` before every statement: assignments, procedure calls,
write/writeln, and the test/setup of IF and WHILE (before the
condition evaluation), REPEAT (before the body) and the UNTIL
condition test. FOR gets no RST before its setup -- only before
the body. Procedure *calls* get a second RST immediately after the
call. A RST precedes the program exit (`JP 01EEBh`). An RST also
precedes a procedure's exit (`JP 00561h`) unless the preceding
code already ends with an RST: when the last statement is a
procedure call, the post-call RST serves as the exit check and no
second RST is emitted (verified on UEXIT pc, UNEST outer, and
UEXIT2 pe -- an IF whose last statement is a call behaves the
same). Procedures ending in writeln/assignment get a dedicated
exit RST (UEXIT pa/pb/pd, UNEST inner). Rule: trailing RSTs are
coalesced -- the exit RST is emitted only if the last emitted
instruction is not already an RST 38h. Counts: FLGU4 3
statements -> 3 RSTs; UTEST 12; QSORTU 33
markers, 46,405 executions via tools/trace_u.py.
