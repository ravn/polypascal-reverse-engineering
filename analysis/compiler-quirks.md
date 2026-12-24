# PolyPascal-80 V3.10 (CP/M-80) - compiler quirks and bugs

Separate record of compiler behaviour that is surprising, undocumented,
or wrong, so it is not re-discovered as a mystery later. Scope is the
Z80 / CP/M-80 V3.10 binary in `org/PPAS.COM` only; PolyPascal-86 and
the 3.11 manual do not transfer without verification.

Status tags: **VERIFIED-BINARY** = seen in disassembly or a compile
probe this project ran; **DOCUMENTED** = stated in the manual;
**HYPOTHESIS** = fits the data so far, mechanism unknown;
**UNVERIFIED** = single observation, cause not established.

Policy (CONFIRMED-BY-OWNER): the decompiler must reproduce the
compiler's *actual* output, bugs included. A fix that makes the
decompiler emit "correct" Pascal whose codegen differs from the
original is a bug in the decompiler. Verify by instruction-stream
diff only, and check the manual first when something looks strange.

## Confirmed bugs (reproduce, do not fix)

- **`new(p)` on a VAR pointer parameter stores into `*p`, not `p`**
  (VERIFIED-BINARY). Manual ch. 14.4 documents `new(p)` storing the
  new object's address in `p`. For a VAR pointer parameter the slot
  holds the *address* of the caller's variable, but the compiler
  emits `LD HL,(slot)` (the pointer value) instead of `LD HL,slot`
  (the variable's address), so `heap_alloc` (`01CDFh`) writes through
  the pointer. Emitting the source-level `new(root)` reproduces it;
  the decompiler therefore does not "repair" this. The same
  deref-through-pointer shape appears in `root = NIL` tests
  (`LD HL,(slot)` then deref), which must also be reproduced.
- **`fill(s, n, c)` with an explicit destination fills one fewer
  position than requested** (observed, single specimen
  `fill(s, 5, 'X')` filled 4 positions). The current-string form
  (`CALL 00579h` then `CALL 00640h`) is a separate shape. Not yet
  characterised beyond that one probe.

## Code-generation quirks (verified)

- **Hidden `buflen` store before `read(s)`** (VERIFIED-BINARY):
  `LD HL,<len>; LD A,L; LD (000E1h),A` precedes the read. No source
  construct corresponds to it; decompilers must skip it (this is why
  CALCDEC is 7 bytes shorter than CALC).
- **Hidden `WITH` temp lives in work-area scratch, not as a local**
  (VERIFIED-BINARY, probes W1-W4). `WITH r^ DO` alone allocates no
  extra local slot; an explicit `VAR t` plus `WITH t^ DO` allocates
  both a slot for `t` *and* a hidden temp. Plain pointer-local
  derefs (`p^.f0`) allocate no hidden temp. A decompiler that makes
  the `WITH` temp an explicit local therefore produces a 2-byte
  larger work area (`0x0C` vs `0x0A` in CROSSREF `enter`/`traverse`);
  invisible in the normalized diff.
- **`exit;` and an else-skip `JP` over a last-statement else block
  are byte-identical** (VERIFIED-BINARY): both target the exit
  preamble. The parser cannot distinguish them from the `JP` alone.
- **CASE restore placement differs by step kind** (VERIFIED-BINARY):
  range steps restore `HL` immediately after the test
  (`ADD HL,DE; ADD HL,BC`); single steps restore after the body
  (`JP end` then `ADD HL,DE`).
- **Char argument to `pos` is packed as `(code << 8) | 1`** in `HL`
  (VERIFIED-BINARY), not as a plain integer.
- **PPAS exits with status 0 even when compilation fails**
  (VERIFIED-BINARY); the wrappers therefore check the log for
  `Error`, not the exit code.
- **PPAS reads keyboard input via BIOS CONIN, not BDOS 1**
  (VERIFIED-BINARY); `docker run` needs `-i`.

## Language / grammar quirks

- **Detached nested-procedure bodies are an undocumented extension**
  (DOCUMENTED that the grammar has no such form: manual Appendix E
  gives only `<procedure heading> <block>`). A header declared
  without a body, with `BEGIN ... END;` later, binds positionally.
  The visibility rule fits 22 experiments (see
  `analysis/codegen-model.md` §6) but the mechanism is unknown
  (HYPOTHESIS).
- **Empty parameter lists are illegal** (VERIFIED-BINARY):
  `FUNCTION f(): real;` fails with Error 41; `FUNCTION f: real;`
  compiles. Same for procedures.
- **Char/byte assignment from a bare integer is a type error**
  (VERIFIED-BINARY): `ch := 13` fails Error 36; `ch := chr(13)`
  compiles. Non-printable char literals in comparisons need the
  same `chr(n)` form.
- **Unknown directive letters are silently ignored**
  (VERIFIED-BINARY), including MS-DOS-only, 86-only, and invented
  letters such as `{$Z+}`. Generated code is identical modulo
  load addresses.
- **`^Z` (0x1A) is treated as EOF** in the main source and in
  include files (VERIFIED-BINARY).

## Diagnostics and limits (verified)

- **Error line numbers are unreliable** (VERIFIED-BINARY):
  failures surface at nested-body `END;` lines even when the
  parent's call triggers them. Always dump the full log and
  specimen before concluding which construct failed.
- **Exactly one `{$I}` include per compilation unit**
  (VERIFIED-BINARY): a second include fails with Error 4.
  DATABASE therefore does not compile as supplied; DBL10 inlines
  three modules to work around it.
- **Source basename longer than 8 characters fails with Error 67
  in line 1** (VERIFIED-BINARY, CP/M 8.3 limit).
- **Editor source-size limit** (VERIFIED-BINARY, range only):
  `L <file>` prints `File too big` and loads a truncated source
  somewhere between 30,770 and ~34,500 bytes. Exact threshold
  not measured.
- **Enum limit of 25 members** (VERIFIED-BINARY, bisected):
  25 members compile, 26 fail with Error 63. The decompiler
  therefore uses an integer-indexed array type above 25 entries.
- **A single-line `CONST` string initializer that is too long
  fails with Error 52** ("string constant not terminated")
  (VERIFIED-BINARY); wrapping the initializer at ~76 characters
  fixes it.
- **Source lines longer than 126 characters fail to compile**
  (VERIFIED-BINARY, bisected): 126 is accepted; 127+ fails at
  compile time with Error 67 (bare/`{...}` comment line) or Error
  91 "Reserveret ord" (trailing comment on a long TYPE line),
  reported at later lines. Same content, only length differs.
  Original sources max at 120 chars (DATABASE.PAS), consistent
  with the limit. Not 256: the manual's 256 figures are the
  set/scalar element limits (ch. on ordinals), not line length.
  Suspected mechanism (not confirmed): editor line-buffer
  truncation spilling the tail into the token stream. The
  decompiler wraps long lines and warns on any line over 126.

## Unverified observations (do not generalise)

- `writeln(eof(f))` printed nothing in V3.10 (UNVERIFIED);
  `eof` works in IF form. Cause not established.
- In a decompiler-generated CALC variant, `found := TRUE;` placed
  *inside* a CASE body failed with Error 49 ("Fejlagtig eller
  ukendt constant") (UNVERIFIED cause). The original source has
  it after the CASE `END;`. Whether CASE bodies have any scope
  restriction is not established; treat as an open question, not
  a rule.
- The effect of `{$W}` on slot allocation is unknown; only
  `{$W1}` not rejecting nested `WITH` has been verified.

## Not quirks - documented flag behaviour

`{$I-}` removes all `01E2Ah` I/O checks; `{$B+}` forces a new line
before a bare `read`; `{$R-}` removes `0068Bh` range checks;
`{$S}` decomposes non-power-of-two constant strides into shifts
instead of a `00734h` multiply; `{$U+}` emits one `RST 38h` before
every statement (coalesced before `JP 00561h` when the previous
statement already ends with one). Text files are written with LF
only. These are the documented defaults/effects in
`analysis/flags.md`, not bugs.
