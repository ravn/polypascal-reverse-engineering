# Compiler directives (flags) — CP/M-80 relevant

DOCUMENTED from manual SW1402 3.11, Appendix C (printed pp.
185-188) and ch. 2.5 / 15 / 17. Version differs from the V3.10
binary — verify behaviour against generated `.COM` files before
treating a flag as confirmed for 3.10. Format: `{$X+}` / `{$X-}`
or `(+$X+ ... +)`; directives are comma-separated in one comment.

## Applicable to PolyPascal-80

| Flag | Default | Effect (DOCUMENTED 3.11) |
|---|---|---|
| `A` | `A-` | `A+`: absolute code for procedures/functions — faster, smaller, no recursion. `A-`: recursive-capable. Ch. 15.6. |
| `B` | `B+` | `B+`: every bare `read`/`readln` starts a new line. |
| `C` | `C+` | `C+`: Ctrl-S pauses screen output, Ctrl-C aborts during I/O. |
| `I` | `I+` | `I+`: check I/O calls for errors. `{$I filename}` includes a file (ch. 18); an include may not be followed by more directives. |
| `R` | `R+` | `R+`: range/index checks on arrays and scalar assignments. `{$R-}` used by `org/PRIMES.PAS`. |
| `S` | `S-` | PolyPascal-80 only: `S+` optimises array indexing for speed over size. Ch. 9.1. |
| `U` | `U-` | `U+`: interrupt check (RST 38H) before each statement, Ctrl-C abort. Ch. 17.2. |
| `V` | `V+` | `V-`: allow string variables of any type as VAR parameters regardless of max length. Ch. 15.6. |
| `W` | `W4` | PolyPascal-80 only: max WITH nesting level 0..9; must appear before the block's declarations. Ch. 10.2. |

## Not applicable to PolyPascal-80 (per manual)

`K` (PolyPascal-86 only, stack-overflow checks), `D`, `F`, `G`,
`P` (MS-DOS only: device check, file count, input/output
buffers). Do not use these when testing V3.10.
