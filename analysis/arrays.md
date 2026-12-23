# Arrays (VERIFIED-BINARY)

Specimens: `samples/source/ARR.PAS` (1-D, `array[1..5] of
integer`), `ARR2.PAS` (2-D, `array[1..3, 1..4] of
integer`), `ARRC.PAS` (constant indices), and `{$S-}` /
`{$R-}` variants (`ARRSM`, `ARR2M`, `ARCRM`, `ARRR`).
All run-verified (`ARR`: 10 20 30 40 50).

## Addressing (1-D)

Effective address is computed with the base pushed first:

```asm
LD HL,<base> ; PUSH HL
LD HL,(i)    ; DEC HL           ; index - lower bound
LD DE,00005h ; CALL 0068Bh      ; range check (upper bound)
ADD HL,HL                        ; scale by element size (2)
POP DE ; ADD HL,DE               ; + base
```

Load then uses `LD E,(HL); INC HL; LD D,(HL); EX DE,HL`;
store uses the value in DE with `LD (HL),E; INC HL;
LD (HL),D`.

## 2-D

Dimensions are processed **last first**: the first index
(`i`) is scaled by `8` (4 elements × 2 bytes) with
`CALL 00734h` (multiply), the second by `ADD HL,HL`.
Each dimension gets its own `CALL 0068Bh` range check.
Constant indices use the identical path (no constant
folding of the address).

## Flags

- `{$R-}`: removes every `LD DE,<bound>; CALL 0068Bh`
  (ARRC 130 bytes -> ARRR 106 bytes). `0068Bh` is the
  range-check routine. **Owner, 2026-12-23
  (CONFIRMED-BY-OWNER):** `{$R-}` was the most-used
  flag in production, so in real-world binaries the
  `0068Bh` call is often *absent* — its absence is
  expected, not evidence of different codegen.
  array-index range check; `00695h` (see
  `analysis/byte-char-boolean.md`) is the scalar one.
- `{$S+}` vs `{$S-}` (VERIFIED-BINARY, `S3DM`/`S3DP`:
  `array[1..7] of array[1..5] of array[1..3] of integer`,
  variable indices): `{$S-}` (default) scales each index
  with `CALL 00734h` (integer multiply) — 245 bytes;
  `{$S+}` decomposes constant strides into `ADD HL,HL`
  shifts plus `ADD HL,DE` (stride 30 = 16+8+4+2,
  stride 6 = 4+2) — 259 bytes, no multiply call for
  those strides. Trigger: constant stride that is not
  already a power of two handled by plain `ADD HL,HL`;
  1-D/2-D specimens with element size 2 showed no
  difference in either mode. Manual ch. 9.1 / App. C
  (DOCUMENTED): `{$S+}` optimises indexing for execution
  speed, `{$S-}` for code size; gain largest for
  multidimensional arrays. App. C marks the flag
  "Kun PolyPascal-80": ch. 9.1 states `{$S+}`/`{$S-}`
  have no effect on PolyPascal-86, whose code is always
  optimised for both speed and size. The technique
  itself (constant-stride decomposition into shifts)
  is the classic pre-LEA multiply-by-constant, not a
  newer optimisation; on the 8086 it is subsumed by
  LEA/MUL, which is why no flag is needed there.
