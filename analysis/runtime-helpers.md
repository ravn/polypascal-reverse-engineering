# Runtime prefix: analysis of the `r_XXXX` helpers (2026-12-26)

Owner request: analyse what the unnamed `r_` helpers in
`samples/source/RUNTIME.ASM` do. 82 helpers remain unnamed (extracted
programmatically from the generated file). Roles below are derived
from instruction bodies + caller sets (analysis/runtime-routines.json
evidence where cited). Confidence tags per the project rules:
VERIFIED-BINARY (read off bytes this session), VERIFIED-VALUE (byte
pattern matched a computed constant), HYPOTHESIS (inference),
UNKNOWN (body too fragmentary in this pass).

Real format used throughout: 6 bytes held in registers
(exponent byte L, mantissa B,C,D,E,H; B.7 = sign) — the vendor
`PPAS.SYM` procedures RANDOM_REAL/REAL_* operate on exactly these
registers (VERIFIED-BINARY).

## Console / device layer

| Addr | Proposed name | Body summary / confidence |
|------|---------------|---------------------------|
| 02EA | DRIVER_LISTOUT | VEC_LISTOUT (01DEh) tail-jump or BDOS direct DE=0Ch. VERIFIED-BINARY (bytes re-read 2026-12-26; earlier "FCB OPEN fn 0Fh" plate was wrong — replaced). |
| 0320 | BDOS_ENTRY | `ld hl,(0001h) / add hl,de / jp (hl)` — jump into the BDOS function-jump table at byte offset DE (entries 3 B apart => fn = DE/3, HYPOTHESIS). VERIFIED-BINARY. |
| 0324 | JP_HL | `jp (hl)` — tail-call trampoline used with the VEC_* driver addresses. VERIFIED-BINARY. |
| 03A4 | CONSTAT_SAVED | push BC,DE,HL,IX; call 00B3h trampoline; result byte via L_039E. Caller INPUT_SELECT. VERIFIED-BINARY shape. |
| 03BC | WRITESTRZ_WRAPPER | `call WRITE_STRINGZ` + `dec c / ld a,(bc)` epilogue; caller INPUT_SELECT x2 (prompt + flag pair). VERIFIED-BINARY. |
| 03C7 | FCB_DEFAULT_SETUP | `ld c,0 / ld de,(00E2h)` — FCB pointer prep for RENAME/ASSIGN_CURSTR. HYPOTHESIS name. |
| 0435 | WILDCARD_TEST | Tests chars at (DE) for 3Fh '?' / 2Ah '*' (CP/M wildcard scan). Callers ENTRY_INIT1 x2 (config filename handling). VERIFIED-BINARY body, HYPOTHESIS role. |
| 0459 | MATCH_KEYWORD | `call UPPERCASE` then `cpir` over a 14-byte table at 046Fh. Caller ENTRY_INIT1 (INSTALL answer parsing — likely YES/NO family). HYPOTHESIS role. |
| 0486 | WRITE_HEX_HL | `ld a,h / call / ld a,l` — write HL as 4 hex digits. Caller IORES_CHECK (error report "AT PC=aaaa"). VERIFIED-BINARY. |
| 048B | WRITE_HEX_BYTE | nibble swap (rra x4) + WRITE_HEX_DIGIT twice = byte as 2 hex chars. VERIFIED-BINARY. |
| 049F | GOTOXY_DISPATCH | VEC_GOTOXY (01D6h) indirect or fallback; saves BC,DE,HL. Caller GOTOXY. VERIFIED-BINARY shape. |
| 04DA | CONFIG_TABLE_OUT | reads (0157h) count, indexes 04FBh table, CONOUT. Callers ENTRY_INIT1 x2. HYPOTHESIS: INSTALL menu text table. |
| 1529/152B/153E | INPUT_STATE_* | INPUT_SELECT trio touching the 00E1h key-state cell (clamps 7Fh->7Eh). HYPOTHESIS: console state save/restore. |
| 1E21 | KEYPRESS_IX | `ld ix,(00F2h)` — load key-buffer pointer. VERIFIED-BINARY. |
| 1F01 | REINIT_PROGRAM | `ld sp,0100h / ld hl,0fc80h / ld bc,ff00h / call ENTRY_INIT1` — full re-initialisation (used by KEYPRESS to relaunch the per-program stub). HYPOTHESIS name. |

## Set layer

| Addr | Proposed name | Body summary / confidence |
|------|---------------|---------------------------|
| 05F9 | SET_BYTE_ADDR | element B -> stack-frame bitmap address: `(B and 0F8h) rra x3 + 2 + SP`, bit = `B and 7 + 1`. VERIFIED-BINARY; matches set ops (SET_ADD_ELEM/SET_FILL_RANGE/SET_TEST_RESULT). |

## Arithmetic: integer

| Addr | Proposed name | Body summary / confidence |
|------|---------------|---------------------------|
| 06B0 | RET_IF_NEG | `ret m` single-instruction guard for FOR_TO_SETUP. VERIFIED-BINARY. |
| 07BA | RLA_RET | `rla / ret` — one-bit shift via call (SHR_ path). VERIFIED-BINARY. |
| 0802 | INT_TO_DECIMALS | DIVMOD_BYTE chain by 10000/1000/100/10, then digit emit (L_082B). Caller WRITE_INTEGER. VERIFIED-BINARY (decimal constants read off). |
| 0833 | READ_INT_RADIX | `(ix+0) sub 24h` ('$'?) dispatch before accumulate. Caller READ_INTEGER. HYPOTHESIS. |
| 1666 | READ_EOF_TEST | carry + `(ix+0)==0` pre-test shared by READ_INTEGER/READ_REAL. HYPOTHESIS. |

## Arithmetic: real (largest cluster)

| Addr | Proposed name | Body summary / confidence |
|------|---------------|---------------------------|
| 0A49 | REAL_NEG_IF_SHADOW_NEG | `exx / bit 7,b / exx / jp nz,r_0AC4` (negate via normalise path). 13 callers (ARCTAN x5, LN x3, SIN x2, ...). VERIFIED-BINARY body, HYPOTHESIS name. |
| 0A50 | REAL_EXP_NONZERO | shadow exponent zero-test then push-compare block; callers REAL_DIV x2. HYPOTHESIS. |
| 0ABD | REAL_SIGN_TEST | `exx / bit 7,b` on shadow sign, to r_0A50 when set. 10 callers incl. ABS/SQRT/SIN/LN/EXP. VERIFIED-BINARY body (catalogue plate already notes it). |
| 0AC4 | REAL_NORMALISE_CMP | `call r_0ACB / call r_0A50 / ret c` — normalise then compare (REAL_DIV). HYPOTHESIS. |
| 0ACB | REAL_SET_SIGN_IF_EXP0 | `inc l / dec l / ret z` then set B.7 (`xor 080h`) — marks a zero-exponent value. VERIFIED-BINARY. |
| 0AD3 | REAL_ALIGN_SERIES | exponent alignment for series ops: shadow exp 0 -> CLEAR_REAL, exponent add via r_0B89, pushes. 12 callers (SIN x4, ARCTAN x4, MUL, LN, EXP, PWRTEN). HYPOTHESIS name. |
| 0B31 | REAL_EXP_DIFF | `sub l` (current - shadow exp), ccf, r_0B89, push triple, `add ix,sp`. 10 callers. HYPOTHESIS name. |
| 0B89 | REAL_ADJ_EXP | bias adjust `add a,080h` / `sub a,080h` paths (carry-selected). VERIFIED-BINARY. |
| 0BCE | REAL_ADD_SHADOW | byte-wise `adc` add of (H,E,D,...) shadow into current (5 bytes, exx-interleaved). VERIFIED-BINARY. |
| 0BE8 | REAL_SUB_SHADOW | byte-wise `sbc` counterpart. VERIFIED-BINARY. |
| 0C02 | REAL_CMP_MANT | byte-wise `cp` chain over B,C,D,E(,...) shadow vs current; callers REAL_DIV x4. VERIFIED-BINARY. |
| 0C25 | REAL_CMP_PRE | sign special-case (`bit 7,b`) wrapping r_0C2F. VERIFIED-BINARY shape. |
| 0C2F | REAL_CMP_EXP0 | exponent-equal/zero pre-test, tail `jp r_0C02`. VERIFIED-BINARY shape. |
| 0F70 | REAL_SERIES_FRAME | save BC,DE,HL,AF; REAL_SWAP_SHADOW; r_0AD3; REAL_SERIES_LOOP; restore; tail r_0AD3. Callers REAL_SIN/REAL_LN. VERIFIED-BINARY shape (vendor subroutines involved). |
| 0FAF | LOAD_REAL_IX | load 6 real bytes from (IX+0..5). VERIFIED-BINARY. |
| 0FCA | REAL_CONST_PI | `(B|80h)CDE = 0C90FDAA2h`, /2^32 = 0.78539817 = pi/4; L=82h suggests scaling to pi (bias model HYPOTHESIS). Callers SIN/COS/ARCTAN fit pi. VERIFIED-VALUE (mantissa decode), HYPOTHESIS (final scale). |
| 0FD4 | REAL_CONST_SQRT2 | mantissa 0B504F33h/2^32 = 0.707085 ~= sqrt(2)/2; L=81h -> sqrt(2). Callers LN/EXP fit the sqrt-2 argument-reduction idiom. VERIFIED-VALUE (mantissa), HYPOTHESIS (role). |
| 0FDE | REAL_CONST_LN2 | mantissa 0B17217F7h/2^32 = 0.69314718 = ln 2 exactly (to 2^-32). Caller REAL_LN. VERIFIED-VALUE. |
| 1063 | WRITE_REAL_WIDTH | call CLAMP_BYTE then width/field dispatch (cp 019h). Caller WRITE_REAL. HYPOTHESIS name. |
| 12F4 | REAL_SCALE_DOWN | mantissa >> 2 via SHR_REAL_0 pair with carry fold + `adc hl,de`; sets sign bit (set 7,b). Callers INT_TO_REAL x2, PWRTEN. VERIFIED-BINARY shape. |

## Real <-> text (INT_TO_REAL = vendor STR_REAL formatter cluster)

| Addr | Proposed name | Body summary / confidence |
|------|---------------|---------------------------|
| 10A7 | EXP_DIGIT_CAP | caps exponent digits (cp 0Ch -> 0Bh). VERIFIED-BINARY shape. |
| 10CB | DIGIT_LOOP | `call r_1115 / dec c / jp p,...` digit loop. HYPOTHESIS. |
| 10ED | EXP_SIGN_EMIT | emits 'E' (045h), '+' (02Bh), '-' (02Dh) for the exponent field; negates H when sign set. VERIFIED-BINARY (ASCII constants). |
| 1115 | FETCH_WORK_CHAR | `ld a,(iy+0) / inc iy` work-buffer fetch (skip when 0). VERIFIED-BINARY. |
| 111F | EMIT_ZERO | `ld a,030h` -> r_1121 ('0'). VERIFIED-BINARY. |
| 1121 | EMIT_CHAR | `ld (ix+0),a / inc ix / ret` — string-builder put. VERIFIED-BINARY. |
| 1127 | FORMAT_SETUP | push iy; exponent-digit setup (b=0Ch). HYPOTHESIS. |
| 11B9 | FORMAT_END | `pop iy / ret`. VERIFIED-BINARY. |
| 11BC | DIGIT_BUMP_CARRY | indexes (iy-based) digit table, writes 0, carries on >= '5'. HYPOTHESIS (rounding carry chain). |
| 11D8 | EMIT_ONE_E | stores '1' then 0 terminator; inc c. "1" default exponent text. VERIFIED-BINARY bytes. |
| 11DF | REAL_ZERO_INIT | zero shadow BC + CLEAR_REAL at READ_REAL entry. VERIFIED-BINARY. |
| 125A | EXP_RANGE_CHECK | exponent digit: +080h then window 5Ah..0A6h (bias range). VERIFIED-BINARY shape, HYPOTHESIS numbers. |
| 1272/1275 | FETCH_DIGIT | `(ix+0)` then `sub 30h`/`cp 0Ah` digit validate. VERIFIED-BINARY. |
| 1281/1288 | DEC_EXPAND | abs + /16 split (`srl a / srl a`) near 0FFFCh/6 — power-of-ten table walk for PWRTEN. HYPOTHESIS. |

## File / typed-IO layer (descriptor cell 00F0h, mode cell 00E0h)

| Addr | Proposed name | Body summary / confidence |
|------|---------------|---------------------------|
| 1380 | FRAME_TRAMPOLINE | `pop iy / pop ix` stack rebase, `add hl,sp` twice with 0020h, `jp (iy)`. Callers PWRTEN + the 3 set ops (common tail). VERIFIED-BINARY bytes, HYPOTHESIS role. |
| 13F7 | RETRY_MSG | `ld b,006h / ld hl,01427h` (string at 1427h, 6 iterations). HYPOTHESIS. |
| 1471 | RESET_OPEN | FILE_FCB_ZERO then descriptor (00F0h)+0Ch, FCB ops via BDOS (BC=020Fh select-disk, 013 delete, 0316h; DE=FCB). Callers RESET_TEXT/TYPED_RESET/UNTYPED_RESET. VERIFIED-BINARY bytes; fn mapping HYPOTHESIS. |
| 159B | INPUT_REFILL | text input refill/EOF core (7 callers; catalogue plate: descriptor (00F0h), flag bit 5, (00E0h) gate, record buffer +2Eh, 1Ah sentinel). VERIFIED-BINARY (catalogue). |
| 15C7 | NEXT_RECORD | advance record count, read at +2Eh, 1Ah EOF sentinel -> dec count path. VERIFIED-BINARY (same idiom as INPUT_REFILL). |
| 18E0 | IORES_SET_0F | `ld a,00fh / ld (00E0h),a` (BLOCKREAD error mode). VERIFIED-BINARY. |
| 1939 | SET_DESC_MODE | `ld (00F7h),a / ex de,hl` — mode byte of the typed descriptor. Callers TYPED_* x5. VERIFIED-BINARY bytes, HYPOTHESIS role. |
| 193D | TYPED_WRITE_PRE | desc bit 4 test/res, mode byte bit 0, count test (TYPED_WRITE_INT). VERIFIED-BINARY shape. |
| 1973 | TYPED_WRITE_EOF | sets desc bit 5 (eof pending) when mode bit 0 set. VERIFIED-BINARY shape. |
| 198C | RECORD_CHUNK_COPY | `ldi / jp po / jp p` 128-chunk copy loop (record buffer). VERIFIED-BINARY idiom. |
| 1996 | RECORD_COUNT_BUMP | inc count byte (desc+2 masked 7Fh), auto-calls TYPED_WRITE_RECORD at wrap. VERIFIED-BINARY shape. |
| 19CA | PAD_IF_MODE | conditional pad via mode byte bit 0 before write (TYPED_WRITE_INT x2). HYPOTHESIS. |
| 19EA | BDOS_REC_IO | BDOS calls with DE=desc+30h buffer, C=1Ah and desc+0Ch FCB second call (call 0005h). VERIFIED-BINARY bytes; fn names HYPOTHESIS. |
| 1A56 | IORES_SET_0E | `ld a,00eh / ld (00E0h),a` (SEEK_UNTYPED error mode). VERIFIED-BINARY. |
| 1A5C | SEEK_ZERO_INIT | saves DE, zeroes HL/DE, sets A=010h (then (00E0h)). VERIFIED-BINARY shape. |
| 1A8A | DESC_PTR | `ld hl,(000f0h)` shared fetch (TYPED_READ_INT, TYPED_WRITE_INT, SEEK_*). VERIFIED-BINARY. |
| 1C46 | SET_DESC_GATE | stores HL to (00F0h), type nibble test, sets (00E0h):=010h when nonzero (RENAME/ERASE gate). VERIFIED-BINARY. |
| 1EBA | BANNER_PRINT | `call WRITE_STRINGZ` inline literal (ENTRY_INIT2 startup banner). VERIFIED-BINARY. |

## Trivial raisers / one-call shims

| Addr | Proposed name | Body summary / confidence |
|------|---------------|---------------------------|
| 08A2 | RAISE_STR_OVERFLOW | `ld a,001h / jp EXEC_ERROR` (appendix G 01). VERIFIED-BINARY. |
| 1CF7 | RAISE_HEAP_STACK | `ld a,00ah / jp EXEC_ERROR_PC` (appendix G 0A). VERIFIED-BINARY. |
| 0A19 | TEST_POS_ZERO | HL==0 test for string position args (copy/delete/insert -> error 02 path). VERIFIED-BINARY body. |
| 1789 | STR_CLIP | `sub c` length-vs-remaining clip before descriptor copy (WRITE_STRING). HYPOTHESIS. |

## Cross-cutting notes

- The descriptor cell (00F0h) + mode cell (00E0h) + mode byte (00F7h)
  tie together the whole file cluster: RESET/SEEK/READ/WRITE helpers
  all read through DESC_PTR; the IORES_SET_* trio load (00E0h) with
  the appendix-F I/O error number that iores later returns (manual
  appendix F; owner knowledge that (00E0h) is the CP/M comm-area
  status cell).
- REAL_CMP_MANT/ADD_SHADOW/SUB_SHADOW + exx everywhere: the shadow
  register bank is the second operand of every real op — consistent
  with the vendor REAL_SWAP_SHADOW procedure (VERIFIED-BINARY via
  PPAS.SYM name + r_0F70 usage).
- The three real constants decoded by value (VERIFIED-VALUE) are the
  strongest independent check that (B|80h)CDE/2^32 is the mantissa
  format: ln 2 matches to 2^-32 exactly.

Not renamed this pass (analysis only) — owner decides which to
promote into the generator's DESCRIPTIVE map.
