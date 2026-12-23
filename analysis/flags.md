# Compiler flags (VERIFIED-BINARY, mostly negative)

Defaults (DOCUMENTED Appendix C): A-, B+, C+, I+,
R+, S-, U-, V+, W4.

## `{$U+}` / `{$C-}`: no user-code effect

`FLGU.PAS` / `FLGC.PAS` (two `writeln`s) and
`FLGU2.PAS` (a `while` loop) were compared against
default counterparts by instruction stream. The only
difference is the stub's code-end address. The U
interrupt check (DOCUMENTED ch. 17.2: before each
statement) and the C Ctrl-S/Ctrl-C I/O behaviour are
therefore not generated into user code in these
shapes — the effect, if any, is in the runtime
prefix / patched gap (`0x1E0E-0x1F00`), not yet
located.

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
