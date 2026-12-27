; PolyPascal-80 V3.10 runtime prefix -- annotated assembler source
; VERIFIED-BINARY: assembles with pasmo to the byte-identical
; 7,694-byte prefix at addresses 0100h..1F0Dh (file offsets
; 0..0x1E0D) of every generated .COM with default flags;
; ground truth work/program.com, confirmed identical to
; work/arith.com over this range (first diff at 0x1E0E,
; the per-program patch region). Startup-stub immediates
; at 1F01h..1F0Dh vary with {$C+}/{$U+} flags (dbl10.com
; differs at file 0x1E09); this file pins the default.
;
; Canonical hand-maintained pasmo source (source-first; originally
; bootstrapped by tools/disasm_to_pasmo.py, retired 2026-12-27).
; Edit directly and verify byte-identity via ./tools/verify_runtime.sh.
; Data span 0103h..0263h is the INSTALL config head
; (pstwd magic at 0103h, driver vectors 01D6h..01EBh,
; 128-B user patch area at 01ECh) copied verbatim from
; the compiler; emitted as db, not instructions. Field
; names label their db lines: INSTALL.DOC layout, see
; analysis/installer-doc.md.
; Known facts: 000EFh flag byte (0FFh = {$C+}); 00EDh
; pending-key flag (comm area $80-$FF, owner); 0325h
; entry_init; 1E04h RST 38h handler ({$U+}).
; Partially characterised: 0264h..0324h = comm-area
; device driver table targets (DRIVER_* above; BDOS fn
; numbers for fallbacks still HYPOTHESIS).
; Labels: vendor names from symbols/PPAS.SYM (e.g.
; WRITE_INTEGER, EXIT_STUB) where known -- SHL_/SHR_ are
; the PPAS.SYM names SHL/SHR with a trailing underscore
; because pasmo parses those two as expression operators.
; r_XXXX marks unnamed catalogue routines and internal
; helpers (neutral label + call-site count; no semantics
; invented); L_XXXX marks relative-jump targets (named
; by the vendor when the target is itself a named entry;
; Intra-block jump targets carry simple --alocal local
; names (_loop/_skip/_exit, numbered per block; edit directly in
; this file; address kept in the label comment): ASSEMBLE WITH
; `pasmo --alocal` (cross-scope refs to _-labels are
; hard errors, so a stale scope can never mis-assemble
; silently; cmp against the oracle is the final gate).
; jp/call targets outside the shared prefix keep their
; numeric address with a comment; BDOS = CP/M entry.

BDOS	equ	00000h	; CP/M BDOS entry point

	org	0100h

	rnd_seed_lo	equ	000d8h	; LCG seed LoWord
	rnd_seed_hi	equ	000dah	; LCG seed HiWord

	jp r_1F01
; --- data span 0103h..0263h: data, not code ---
; Config head (INSTALL.DOC layout,
; analysis/installer-doc.md; values from
; work/program.com), labelled on their db
; lines. Unreferenced by prefix code --
; inherited from the PPAS.COM image.
; magic; must be 9090h in PPAS.COM per INSTALL.DOC; 0000h here (load header jp occupies 0100h..0102h)
CFG_PSTWD:
	db	000h,000h,0A7h,09Bh,0A4h,087h,087h,087h,087h,000h,000h,000h,000h,000h,000h,000h
	db	000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,01Ch,052h,065h
	db	067h,06Eh,065h,063h,065h,06Eh,074h,072h,061h,06Ch,065h,06Eh,020h,052h,043h,02Dh
	db	037h,030h,032h,02Fh,052h,043h,02Dh,037h,030h,033h,033h,033h,000h,04Fh,019h,001h
	db	006h,03Dh,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h
	db	000h,000h,0FFh,020h,000h,001h,00Ch,000h,000h,000h,000h,000h,000h,000h,001h,01Fh
	db	000h,000h,000h,000h,000h,000h,000h,001h,01Eh,000h,000h,000h,000h,000h,000h,000h
	db	001h,001h,000h,000h,000h,000h,000h,000h,000h,001h,002h,000h,000h,000h,000h,000h
	db	000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h
	db	000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h
	db	000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h
	db	000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h
	db	000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h
	db	000h,000h,000h
; GOTOXY driver addr; 0000h here (zero => GOTOXY strings/BIOS); driver contract: (X,Y) in (E,D)
VEC_GOTOXY:
	db	000h,000h
; console status driver; 0000h => BIOS fallback; returns A=FF ready / A=00 not
VEC_CONSTAT:
	db	000h,000h
; console input driver; 0000h => BIOS fallback; returns char in A
VEC_CONIN:
	db	000h,000h
; console output driver; 0000h => BIOS fallback; char in C
VEC_CONOUT:
	db	000h,000h
; list (printer) output driver; 0000h here; char in C
VEC_LISTOUT:
	db	000h,000h
; auxiliary output driver; 0000h here; char in C
VEC_AUXOUT:
	db	000h,000h
; auxiliary input driver; 0000h here; returns char in A
VEC_AUXIN:
	db	000h,000h
; PolyPascal entry routine; 01ECH here (inside the patch area)
VEC_PP_ENTRY:
	db	0ECh,001h
; PolyPascal exit routine; 020Dh here (inside the patch area)
VEC_PP_EXIT:
	db	00Dh,002h
; editor entry routine; 0000h here
VEC_ED_ENTRY:
	db	000h,000h
; editor exit routine; 0000h here
VEC_ED_EXIT:
	db	000h,000h
; user patch area, 128 B (INSTALL.DOC end 026Bh; span ends 0263h where code resumes); here holds the RC-702 console driver, verbatim from INSTALL.DAT slot 3 (VERIFIED-BINARY, installer-doc.md)
CFG_PATCH:
	db	03Eh,013h,032h,088h,0F7h,032h,0C8h,0F7h,03Eh,004h,032h,098h,0F7h,032h,0D8h,0F7h
	db	03Eh,005h,032h,09Ah,0F7h,032h,0DAh,0F7h,03Eh,018h,032h,08Ah,0F7h,032h,0CAh,0F7h
	db	0C9h,03Eh,008h,032h,088h,0F7h,032h,0C8h,0F7h,03Eh,018h,032h,098h,0F7h,032h,0D8h
	db	0F7h,03Eh,01Ah,032h,09Ah,0F7h,032h,0DAh,0F7h,03Eh,00Ah,032h,08Ah,0F7h,032h,0CAh
	db	0F7h,0C9h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h
	db	000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h
	db	000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h
	db	000h,000h,000h,000h,000h,000h,000h,000h
; --- end of data span ---

	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
; device table entry 00B0h: poll keyboard -- if 00EDh pending-key flag set return HL=1; else VEC_CONSTAT driver (01D8h) or BDOS path DE=3; HL<>0 = key ready (VERIFIED-BINARY bytes) [3 caller site(s): KEYPRESS x1, ENTRY_INIT1 x1, IORES x1]
DRIVER_CONSTAT:
	ld a,(000edh)
	or a
	ld a,001h
	jr nz, _skip2
	ld hl,(001d8h)
	ld a,h
	or l
	jr z, _skip1
	call JP_HL
	jr _exit

_skip1:			; 0280h
	ld de,00003h
	call BDOS_ENTRY
_exit:			; 0286h
	and 001h
_skip2:			; 0288h
	ld l,a
	ld h,000h
	ret

; device table entry 00B3h/00C5h: read key -- fetch+ clear 00EDh flag; else VEC_CONIN (01DAh) or BDOS path DE=6; HL=char (VERIFIED-BINARY bytes; body decode partial) [4 caller site(s): ENTRY_INIT1 x2, KEYPRESS x1, IORES x1]
DRIVER_CONIN:
	ld hl,000edh
	ld a,(hl)
	ld (hl),000h
	or a
	jr nz, _skip2
	ld hl,(001dah)
	ld a,h
	or l
	jr z, _skip1
	call JP_HL
	jr _skip2

_skip1:			; 02A1h
	ld de,00006h
	call BDOS_ENTRY
_skip2:			; 02A7h
	ld l,a
	ld h,000h
	ld a,(000efh)
	or a
	ret z
	ld a,l
	cp 003h
	ret nz
	jp r_1E21
; device table entry 00B6h/00C2h: write char A -- VEC_CONOUT (01DCh) or BDOS path DE=9 (HYPOTHESIS: console write); then 00EEh column counter / 00EFh flag re-sync every 4 via DRIVER_CONSTAT (VERIFIED-BINARY); CALL-shaped (stack shuffles at entry) [2 caller site(s): ENTRY_INIT1 x2]
DRIVER_CONOUT:
	pop hl
	pop bc
	push hl
	ld hl,(001dch)
	ld a,h
	or l
	jr z, _skip
	call JP_HL
	jr _exit

_skip:			; 02C5h
	ld de,00009h
	call BDOS_ENTRY
_exit:			; 02CBh
	ld a,(000efh)
	or a
	ret z
	ld hl,000eeh
	ld a,(hl)
	inc (hl)
	and 003h
	ret nz
	call DRIVER_CONSTAT
	ld a,h
	or l
	ret z
	call DRIVER_CONIN
	ld a,l
	cp 013h
	jr z, DRIVER_CONIN
	ld (000edh),a
	ret

; device table entry 00B9h: LIST (printer) device: VEC_LISTOUT (01DEh) tail-jump via r_0324 when installed, else BDOS direct entry DE=0Ch via BDOS_ENTRY r_0320 (VERIFIED-BINARY bytes 2026-12-26; supersedes a stale 'FCB copy + fn 0Fh OPEN' note -- bytes at 02EAh are e1 c1 e5 2a de01 7c b5 c2 2403 11 0c00, no FCB code) [1 caller site(s): ENTRY_INIT1 x1]
DRIVER_LISTOUT:
	pop hl
	pop bc
	push hl
	ld hl,(001deh)
	ld a,h
	or l
	jp nz,JP_HL
	ld de,0000ch
	jr BDOS_ENTRY
; device table entry 00BCh: auxiliary output -- VEC_AUXOUT (01E0h) or BDOS direct entry DE=0Fh; char in A (VERIFIED-BINARY bytes; the printer path is DRIVER_LISTOUT @02EA; fn = DE/3 mapping HYPOTHESIS) [1 caller site(s): ENTRY_INIT1 x1]
DRIVER_AUXOUT:
	pop hl
	pop bc
	push hl
	ld hl,(001e0h)
	ld a,h
	or l
	jp nz,JP_HL
	ld de,0000fh
	jr BDOS_ENTRY
; device table entry 00BFh: aux in -- VEC_AUXIN (01E2h) or BDOS path DE=12h (VERIFIED-BINARY bytes; BDOS fn number unverified); HL=char [1 caller site(s): ENTRY_INIT1 x1]
DRIVER_AUXIN:
	ld hl,(001e2h)
	ld a,h
	or l
	jr z, _skip
	call JP_HL
	jr _exit

_skip:			; 0316h
	ld de,00012h
	call BDOS_ENTRY
_exit:			; 031Ch
	ld l,a
	ld h,000h
	ret

; jump into the BDOS function-jump table: hl = base from (0001h) + DE byte offset (entries 3 B apart, fn = DE/3 HYPOTHESIS); VERIFIED-BINARY [4 caller site(s): KEYPRESS x4]
BDOS_ENTRY:
	ld hl,(00001h)		; (* BDOS jumptable base from (0001h); entry = base+DE
	add hl,de		;    (3-byte entries => fn = DE div 3, HYPOTHESIS) *)
; tail-call trampoline for VEC_* driver addresses (VERIFIED-BINARY) [9 caller site(s): KEYPRESS x6, ENTRY_INIT1 x2, EXIT_STUB x1]
JP_HL:
	jp (hl)
; 0325h: init; HL=0FC80h, BC=0FF00h (entry stub)
ENTRY_INIT1:
	ld (000e2h),hl
	ld a,b
	ld (000efh),a
	ld a,c
	or a
	jr z, _skip
	ld a,0c3h
	ld (00038h),a
	ld hl,01e04h
	ld (00039h),hl
_skip:			; 033Bh
	ld hl,(001e4h)
	ld a,h
	or l
	call nz,JP_HL
; installs low-memory stubs (VERIFIED-BINARY): 24 B template 036Eh -> 00B0h..00BFh = 8 jp trampolines (6C/8C/B6/EA/FA/0A/B6/8C = the device table above); 12 B template 0386h -> 00C8h = words C1/82/43/C4/C5/C1h (VERIFIED-BINARY bytes; role unverified); clears 00EDh/00E0h/(00E4h,00E6h), (00E1h)=7Eh. Called by both EXEC_ERROR tails. [1 caller site: IORES_CHECK x1] [1 caller site(s): IORES_CHECK x1]
INSTALL_LOW_STUBS:
	ld hl,0036eh
	ld de,000b0h
	ld bc,00018h
	ldir
	ld hl,00386h
	ld de,000c8h
	ld bc,0000ch
	ldir
	xor a
	ld l,a
	ld h,a
	ld (000edh),a
	ld (000e0h),a
	ld (000e4h),hl
	ld (000e6h),hl
	ld a,07eh
	ld (000e1h),a
	ret

	jp DRIVER_CONSTAT
	jp DRIVER_CONIN
	jp DRIVER_CONOUT
	jp DRIVER_LISTOUT
	jp DRIVER_AUXOUT
	jp DRIVER_AUXIN
	jp DRIVER_CONOUT
	jp DRIVER_CONIN
	pop bc
	nop
	add a,d
	nop
	ld b,e
	nop
	call nz,0c500h		; target C500h outside shared prefix
	nop
	pop bc
	nop
; call device table entry 00B6h (DRIVER_CONOUT) preserving BC/DE/HL/IX (owner-confirmed shape: call to 00B6h with saved registers) [6 caller site(s): ENTRY_INIT1 x5, INPUT_SELECT x1]
CONOUT:
	push bc			; (* procedure CONOUT(ch: byte); -- pushes all:
	push de
	push hl
	push ix
	ld l,a			;   push(word(ch)); call(000B6h);  { trampoline }
	ld h,000h
	push hl			;   { arg pushed as word, popped back to IX }
	call 000b6h		; target 00B6h outside shared prefix
L_039E:
	pop ix			; (* pops restore every caller register *)
	pop hl
	pop de
	pop bc
	ret

; helper: contract not yet characterised [1 caller site(s): INPUT_SELECT x1]
r_03A4:
	push bc			; (* CONSTAT with all caller registers saved: call the
	push de
	push hl
	push ix
	call 000b3h		; target 00B3h outside shared prefix;    00B3h CONSTAT trampoline; result byte -> A via
	ld a,l			;    the shared epilogue at 039Eh *)
	jr L_039E
; write STRINGZ (NUL-terminated string) to console. ex (sp),hl trick (owner): the caller's return slot points at the STRINGZ literal INLINE right after the call (code = data); loop bytes through CONOUT until NUL -- HL then lands on the first byte after the NUL and ex (sp),hl makes it the return address. Distinct from vendor WRITE_STRING (Pascal string descriptors). [9 caller site(s): IORES_CHECK x7, ENTRY_INIT1 x1, INPUT_SELECT x1]
WRITE_STRINGZ:
	ex (sp),hl
_loop:			; 03B0h
	ld a,(hl)
	inc hl
	or a
	jr z, _skip
	call CONOUT
	jr _loop

_skip:			; 03BAh
	ex (sp),hl
	ret

; helper: contract not yet characterised [2 caller site(s): INPUT_SELECT x2]
; TP-RTL300: NewLine @ 01E1h (VERIFIED-BINARY opcode-match; formerly r_03BC)
NEWLINE:
	call WRITE_STRINGZ	; (* WRITE_STRINGZ (inline literal follows the call);
	dec c
	ld a,(bc)		;    then C := C-1, A := (BC) for the caller *)
	nop
	ret

	ld c,0ffh
	jr L_03D3
; helper: contract not yet characterised [2 caller site(s): ASSIGN_CURSTR x1, RENAME x1]
r_03C7:
	ld c,000h		; (* INSTALL answer scan: DE := (00E2h)+1; skip blanks;
	ld de,(000e2h)
_loop:			; 03CDh
	inc de
	ld a,(de)
	cp 020h
	jr z, _loop
L_03D3:
	push de
	ld hl,00065h		;    clear 3-byte answer buffer at 0065h via FILL_SPACE *)
	ld b,003h
	call FILL_SPACE
	pop de
	ld a,(de)
	call UPPERCASE
	cp 041h
	jr c, _skip2
	cp 051h
	jr nc, _skip2
	ld b,a
	inc de
	ld a,(de)
	cp 03ah
	jr nz, _skip1
	ld a,b
	sub 040h
	inc de
	jr _exit

_skip1:			; 03F6h
	dec de
_skip2:			; 03F7h
	xor a
_exit:			; 03F8h
	ld hl,0005ch
	ld (hl),a
	inc hl
	inc c
	dec c
	jr z, _skip3
	ld a,(de)
	call IS_SEPAR
	jr nz, _skip3
	cp 03fh
	jr z, _skip3
	cp 02ah
	jr z, _skip3
	cp 02eh
	jr z, _skip3
	ld b,00bh
	call FILL_QUEST
	jr _skip4

_skip3:			; 041Ah
	ld b,008h
	call PARSE_FIELD
	ld a,(de)
	cp 02eh
	jr nz, _skip4
	inc de
	ld b,003h
	call PARSE_FIELD
_skip4:			; 042Ah
	ld hl,00068h
	ld b,018h
_loop:			; 042Fh
	ld (hl),000h
	inc hl
	djnz _loop
	ret

; helper: contract not yet characterised [2 caller site(s): ENTRY_INIT1 x2]
; TP-RTL300: ParseField @ 045Eh (VERIFIED-BINARY opcode-match; formerly r_0435)
PARSE_FIELD:
	ld a,(de)		; (* wildcard gate: if C <> 0 and (DE)^ not in {'?',
	inc c
	dec c
	jr z, _skip1
	cp 03fh
	jr z, _skip2
	cp 02ah
	jr z, _skip3
_skip1:			; 0442h
	call IS_SEPAR		;    '*'} then fall through to keyword match *)
	jr z, FILL_SPACE
_skip2:			; 0447h
	ld (hl),a
	inc hl
	inc de
	djnz PARSE_FIELD
	ret

_skip3:			; 044Dh
	inc de
; A := '?' (3Fh) then jump to FILL (fill B bytes at HL with '?'; owner hypothesis, byte-verified: 3Fh = '?') [1 caller site(s): ENTRY_INIT1 x1]
FILL_QUEST:
	ld a,03fh
	jr FILL
; A := ' ' then fall through into FILL (fill B bytes at HL with spaces; owner-identified) [1 caller site(s): ENTRY_INIT1 x1]
FILL_SPACE:
	ld a,020h
; FillChar-style: fill B bytes at (HL) with char A (djnz loop: B=0 fills 256; owner-identified)
FILL:
	ld (hl),a
	inc hl
	djnz FILL
	ret

; helper: contract not yet characterised [2 caller site(s): ENTRY_INIT1 x2]
; TP-RTL300: IsSepar @ 0482h (VERIFIED-BINARY opcode-match; formerly r_0459)
IS_SEPAR:
	call UPPERCASE		; (* MATCH_KEYWORD: uppercase A; blanks pass; cpir over
	cp 020h
	jr c, _skip
	push hl
	push bc
	ld hl,0046fh		;    the 14-byte keyword table at 046Fh (Z = found) *)
	ld bc,0000eh
	cpir
	pop bc
	pop hl
	ret

_skip:			; 046Dh
	cp a
	ret

	jr nz, r_049F
	inc l
	dec sp
	ld a,(03f3dh)
	ld hl,(05d5bh)
	inc a
	ld a,07bh
	ld a,l
; UPPERCASE(A): A := A - 20h if 61h <= A <= 7Ah (a-z -> A-Z, ASCII bounds VERIFIED-BINARY; owner identified) [5 caller site(s): ENTRY_INIT1 x2, ODD x1, INT_TO_REAL x1, ASSIGN_CURSTR x1]
UPPERCASE:
	cp 061h			; (* if ch in ['a'..'z'] then ch := ch - 20h; *)
	ret c
	cp 07bh
	ret nc
	sub 020h
	ret

; helper: contract not yet characterised [1 caller site(s): IORES_CHECK x1]
; TP-RTL300: HexW @ 04AFh (VERIFIED-BINARY opcode-match; formerly r_0486)
HEX_WORD:
	ld a,h			; (* WRITE_HEX_HL: write H then L as 4 hex chars *)
	call HEX_BYTE
	ld a,l
; helper: contract not yet characterised [2 caller site(s): ENTRY_INIT1 x1, IORES_CHECK x1]
; TP-RTL300: HexB @ 04B4h (VERIFIED-BINARY opcode-match; formerly r_048B)
HEX_BYTE:
	push af			; (* WRITE_HEX_BYTE: high nibble (rra x4) then low
	rra
	rra
	rra
	rra
	call WRITE_HEX_DIGIT
	pop af			;    nibble, each via WRITE_HEX_DIGIT *)
; write low nibble of A as hex digit: classic DAA converter (and 0Fh; add 90h; daa; adc 40h; daa => 0-9 -> '0'-'9', A-F -> 'A'-'F') then tail-jump to CONOUT (idiom VERIFIED-BINARY; owner identified) [1 caller site(s): ENTRY_INIT1 x1]
WRITE_HEX_DIGIT:
	and 00fh		; (* CONOUT(nibble as hex digit): 0..9 -> '0'..'9',
	add a,090h		;    A..F -> 'A'..'F' via the DAA ASCII adjust trick *)
	daa
	adc a,040h
	daa
	jp CONOUT
; helper: contract not yet characterised [1 caller site(s): GOTOXY x1]
r_049F:
	push bc
	push de
	push hl
	ld hl,(001d6h)
	ld a,h
	or l
	jr z, _skip1
	call JP_HL
	jr _exit

_skip1:			; 04AEh
	ld hl,00142h
	call WRITE_STRING_LEN
	ld a,(00155h)
	or a
	jr z, _skip2
	ld a,e
	ld e,d
	ld d,a
_skip2:			; 04BDh
	ld a,(00156h)
	push af
	add a,d
	call r_04DA
	ld hl,0014bh
	call WRITE_STRING_LEN
	pop af
	add a,e
	call r_04DA
	ld hl,00150h
	call WRITE_STRING_LEN
_exit:			; 04D6h
	pop hl
	pop de
	pop bc
	ret

; helper: contract not yet characterised [2 caller site(s): ENTRY_INIT1 x2]
r_04DA:
	ld hl,00157h		; (* menu print: count := (0157h); count = 0 -> CONOUT
	ld c,(hl)
	inc c
	dec c
	jp z,CONOUT
	ld hl,004fbh		;    tail; else index the 04FBh text table by count *)
	ld b,000h
	add hl,bc
	ld b,c
_loop1:			; 04EAh
	dec hl
	ld c,02fh
_loop2:			; 04EDh
	inc c
	sub (hl)
	jr nc, _loop2
	add a,(hl)
	push af
	ld a,c
	call CONOUT
	pop af
	djnz _loop1
	ret

	ld bc,0640ah
; write a Pascal string (length byte at (HL), then that many bytes) to console via CONOUT (owner: laengde+bytes; distinct from WRITE_STRINGZ which is NUL-terminated and from vendor WRITE_STRING descriptors) [3 caller site(s): ENTRY_INIT1 x3]
WRITE_STRING_LEN:
	ld b,(hl)
	inc b
_loop:			; 0500h
	dec b
	ret z
	inc hl
	ld a,(hl)
	call CONOUT
	jr _loop
; A := 0 if HL < 0, L if 0 <= HL <= 0FFh, FFh if HL > 0FFh (byte clamp; carry set in the negative case; owner-identified, VERIFIED-BINARY) [10 caller site(s): INT_TO_REAL x2, GOTOXY x2, STR_COPY x1, STR_DELETE x1, WRITE_INTEGER x1, WRITE_BOOLEAN x1, WRITE_STRING x1, OVDRIVE x1]
HL_TO_A:
	xor a			; (* HL_TO_A: if HL < 0 then A := 0 (CF set)
	scf			;    else if Hi(HL) = 0 then A := Lo(HL) (CF clear)
	bit 7,h
	ret nz
	ld a,h
	or a
	ld a,l
	ret z			;    else A := 0FFh (CF clear); *)
	ld a,0ffh
	ret

; 0515h: init; HL=code end, DE=data start, BC=0FD00h, A=1 (entry stub)
ENTRY_INIT2:
	ld (000d4h),hl
	ld (000e8h),a
	ld hl,(00006h)
	or a
	sbc hl,bc
	jp c,r_1EBA
	ex de,hl
	pop de
	ld sp,hl
	ld bc,0fe00h
	add hl,bc
	ld (000d6h),hl
	xor a
	ld l,a
	ld h,a
	ld (000deh),hl
	ld (000ech),a
	ld a,0c3h
	ld (000e9h),a
	ld hl,01efdh
	ld (000eah),hl
	ex de,hl
	ld (000dch),hl
	jp (hl)
; 0547h: save work area; BC=size, HL=data start (procedure entry (`{$A-}`))
SAVE_WORK_AREA:
	push hl
	ld hl,(000d6h)
	or a
	sbc hl,bc
	ld (000d6h),hl
	ld de,(000d4h)
	or a
	sbc hl,de
	add hl,de
	ex de,hl
	pop hl
	jp c,RAISE_HEAP_STACK
	ldir
	ret

; 0561h: restore work area + return; BC=size, DE=data start (procedure exit (`{$A-}`))
RESTORE_WORK:
	ld hl,(000d6h)
	ldir
	ld (000d6h),hl
	exx
	ret

; 056Bh: load real into alternate bank (`REAL` load)
REAL_LOAD:
; load 6-byte real: (HL) -> (HL,DE,BC) as three little-endian words (owner-confirmed; catalogue 'alternate bank' note superseded). Format: manual ch. 23.1.2 = patterns.md P4 (exp bias $80, 40-bit mantissa LSB-first, sign @+5 bit7)
	ld e,(hl)		; (* REAL_LOAD: (L,H) := (P^, P[1]); P := P+2 { b0,b1 }
	inc hl
	ld d,(hl)
	inc hl
	push de			;    push(word of (E,D));  { keep b0,b1 for HL }
	ld e,(hl)		;    (E,D) := (P^, P[1]); P := P+2;  { b2,b3 }
	inc hl
	ld d,(hl)
	inc hl
	ld c,(hl)		;    (C,B) := (P^, P[1]);  { b4,b5 }
	inc hl
	ld b,(hl)
	pop hl			;    (L,H) := popped;  { => HL=b0b1, mantissa = (B|80h)
	ret			;       CDE.H fixed-point, B.7 = sign } *)
; 0579h: set current string from HL (string assignment / `FIO` readln)
SET_CUR_STRING:
	pop ix
	ex de,hl
	ld a,(de)
	ld c,a
	ld b,000h
	cpl
	ld l,a
	ld h,0ffh
	add hl,sp
	ld sp,hl
	ex de,hl
	inc bc
	ldir
	jp (ix)

; 058Ch: literal (length+chars) follows in code (string literal setup)
LITERAL_SETUP:
	pop de
	ld a,(de)
	ld c,a
	ld b,000h
	cpl
	ld l,a
	ld h,0ffh
	add hl,sp
	ld sp,hl
	ex de,hl
	inc bc
	ldir
	jp (hl)
; 059Ch: set_load — load set operand into 32-byte accumulator at SP-0x20 (BC = offset/count descriptor) (`SET`/`SETOPS`)
SET_LOAD:
	pop ix
	ex de,hl
	ld hl,0ffe0h
	add hl,sp
	ld sp,hl
	ex de,hl
	push bc
	inc b
	dec b
	jr z, _skip1
	xor a
_loop1:			; 05ABh
	ld (de),a
	inc de
	djnz _loop1
_skip1:			; 05AFh
	ldir
	pop bc
	ld a,020h
	sub b
	sub c
	jr z, _skip2
	ld b,a
	xor a
_loop2:			; 05BAh
	ld (de),a
	inc de
	djnz _loop2
_skip2:			; 05BEh
	jp (ix)

; 05C0h: set_clear_acc — clear set accumulator (`SET`/`SETOPS`)
SET_CLEAR_ACC:
	pop ix
	ld hl,0ffe0h
	add hl,sp
	ld sp,hl
	ld b,020h
	xor a
_loop:			; 05CAh
	ld (hl),a
	inc hl
	djnz _loop
	jp (ix)

; 05D0h: set one bit (`SET` assignment)
SET_ADD_ELEM:
	pop ix
	ld b,l
	call SET_BYTE_ADDR
L_05D6:
	or (hl)
	ld (hl),a
L_05D8:
	jp (ix)

; 05DAh: set_fill_range — fill accumulator from low (HL) to high (HL) bound (`SETOPS` `[1..3]`)
SET_FILL_RANGE:
	pop ix
	pop de
	ld a,l
	sub e
	jr c, L_05D8
	inc a
	ld c,a
	ld b,e
	call SET_BYTE_ADDR
	ld e,a
	ld b,c
	xor a
_loop:			; 05EAh
	or e
	sla e
	jr nc, _skip
	or (hl)
	ld (hl),a
	inc hl
	xor a
	ld e,001h
_skip:			; 05F5h
	djnz _loop
	jr L_05D6
; stack-frame set bitmap: byte addr = ((B and 0F8h) >> 3) + 2 + SP, bit index = (B and 7) + 1 (VERIFIED-BINARY; set op helpers) [3 caller site(s): SET_ADD_ELEM x1, SET_FILL_RANGE x1, SET_TEST_RESULT x1]
SET_BYTE_ADDR:
	ld a,b			; (* set-op helper: addr := SP + ((B and 0F8h) shr 3) + 2;
	and 0f8h
	rrca
	rrca
	rrca
	add a,002h
	ld l,a
	ld h,000h
	add hl,sp
	ld a,b			;    bit := (B and 7) + 1;  { consumed by caller }
	and 007h
	inc a
	ld b,a
	xor a			;    A := 1 shl ((B and 7) - 1) via rla; { bit mask } *)
	scf
_loop:			; 060Ch
	rla
	djnz _loop
	ret

; 0610h: store alternate bank into variable (`REAL` store)
REAL_STORE:
	push hl
	exx
	ex de,hl
	ex (sp),hl
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	pop de
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	ld (hl),c
	inc hl
	ld (hl),b
	ret

; 0621h: copy literal into variable; B=max length (string assignment)
STR_LIT_COPY:
	pop ix
	ld a,b
	ex de,hl
	ld hl,00000h
	ld b,h
	add hl,sp
	ld c,(hl)
	push hl
	add hl,bc
L_062D:
	inc hl
	ex (sp),hl
	cp c
	jr c, _skip1
	ld a,c
_skip1:			; 0633h
	ld (de),a
	inc de
	inc hl
	or a
	jr z, _skip2
	ld c,a
	ldir
_skip2:			; 063Ch
	pop hl
	ld sp,hl
	jp (ix)

; 0640h: fill — current-string form: CALL 00579h then LD B,32h, fills with spaces (`CROSSREF` `fill` (record field))
FILL_CUR:
	pop ix
	ld a,b
	ld hl,00000h
	ld b,h
	add hl,sp
	ld c,(hl)
	push hl
	add hl,bc
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	jr L_062D
; 0651h: set_store — store accumulator into variable (`SET`/`SETOPS`)
SET_STORE:
	pop ix
	ex de,hl
	ld l,b
	ld h,000h
	ld b,h
	add hl,sp
	ldir
	ld hl,00020h
_loop:			; 065Eh
	add hl,sp
	ld sp,hl
	jp (ix)

	pop ix
	ld hl,00020h
	add hl,sp
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld l,b
	ld h,000h
	ld b,h
	add hl,sp
	ldir
	ld hl,00022h
	jr _loop
; 0677h: current-string set from (HL, B): HL = field address, B = length; then 017DAh prints it (`INSTALL`)
SET_CUR_STR:
	pop ix
	ex de,hl
	ld a,b
	cpl
	ld l,a
	ld h,0ffh
	add hl,sp
	ld sp,hl
	ld (hl),b
	inc hl
	ld c,b
	ld b,000h
	ex de,hl
	ldir
	jp (ix)

; 068Bh: index in HL, upper bound in DE (array index range check)
ARR_RANGE_CHECK:
	or a
	sbc hl,de
	add hl,de
	ret c
	ld a,008h		; EXECUTION ERROR 08: index over/underflow (range check) (manual appendix G)
	jp EXEC_ERROR_PC
; 0695h: range check; value in HL, bound in BC (`BYTECHAR` assignments)
VAL_RANGE_CHECK:
	or a
	sbc hl,de
	or a
	sbc hl,bc
	jr nc, _skip
	add hl,bc
	add hl,de
	ret

_skip:			; 06A0h
	ld a,009h		; EXECUTION ERROR 09: scalar/subrange over/underflow (manual appendix G)
	jp EXEC_ERROR_PC
; 06A5h: HL := start, DE := end - start (`FOR` setup (`to`))
FOR_TO_SETUP:
	or a
	sbc hl,de
	ex de,hl
L_06A9:
	inc de
	jp pe,RET_IF_NEG
	ret p
	jr L_06B1
; ret m -- FOR_TO_SETUP negative-step guard (VERIFIED-BINARY) [1 caller site(s): FOR_TO_SETUP x1]
RET_IF_NEG:
	ret m
L_06B1:
	ld de,00000h
	ret

; 06B5h: HL := start, DE := start - end (`FOR` setup (`downto`))
FOR_DOWNTO_SETUP:
	push de
	ex de,hl
	or a
	sbc hl,de
	ex de,hl
	pop hl
	jr L_06A9
; 06BEh: boolean in bit 0 of L (`COMPARE` `=`)
INT_EQ:
	or a
	sbc hl,de
; HL := 1 if Z set, else 0 (boolean tail in LD_REAL, VERIFIED-BINARY)
TRUE_IF_Z:
	ld hl,00001h
	ret z
	dec hl
	ret

; 06C7h: real_eq — result in bit 0 of L (`REALIO` `x = y`)
REAL_EQ:
	call CMP
	jr TRUE_IF_Z
; 06CCh: string_eq — result in bit 0 of L (`STREQ`/`STRCMP` `=`)
STRING_EQ:
	call STR_CMP_ORDER
	jr TRUE_IF_Z
; 06D1h: boolean in bit 0 of L (`COMPARE` `<>`)
INT_NE:
	or a
	sbc hl,de
; HL := 1 if Z clear, else 0 (boolean tail in LD_REAL, VERIFIED-BINARY)
TRUE_IF_NZ:
	ld hl,00001h
	ret nz
	dec hl
	ret

; 06DAh: real_ne — result in bit 0 of L (`REALCMP` `<>`)
REAL_NE:
	call CMP
	jr TRUE_IF_NZ
; 06DFh: string_ne — result in bit 0 of L (`STRCMP`/`STREQ` `<>`)
STRING_NE:
	call STR_CMP_ORDER
	jr TRUE_IF_NZ
; 06E4h: boolean in bit 0 of L (`COMPARE` `>=`)
INT_GE:
	call INT_CMP
; HL := 1 if C clear, else 0 (boolean tail in LD_REAL, VERIFIED-BINARY)
TRUE_IF_NC:
	ld hl,00001h
	ret nc
	dec hl
	ret

; 06EDh: real_ge — result in bit 0 of L (`REALCMP` `>=`)
REAL_GE:
	call CMP
	jr TRUE_IF_NC
; 06F2h: string_ge — result in bit 0 of L (`STRCMP` `>=`)
STRING_GE:
	call STR_CMP_ORDER
	jr TRUE_IF_NC
; 06F7h: boolean in bit 0 of L (`COMPARE` `<=`)
INT_LE:
	call INT_CMP
; compare tail: HL := 1 if Z or C else 0 (predicate CMP, VERIFIED-BINARY)
TRUE_IF_Z_OR_C:
	ld hl,00001h
	ret z
	ret c
	dec hl
	ret

; 0701h: real_le — result in bit 0 of L (`REALCMP` `<=`)
REAL_LE:
	call CMP
	jr TRUE_IF_Z_OR_C
; 0706h: string_le — result in bit 0 of L (`STRCMP` `<=`)
STRING_LE:
	call STR_CMP_ORDER
	jr TRUE_IF_Z_OR_C
; 070Bh: boolean in bit 0 of L (`COMPARE` `>`)
INT_GT:
	call INT_CMP
; compare tail: HL := 1 if NZ and NC else 0 (predicate CMP, VERIFIED-BINARY)
TRUE_IF_NZ_AND_NC:
	ld hl,00000h
	ret z
	ret c
	inc hl
	ret

; 0715h: real_gt — result in bit 0 of L (`REALIO` `x > y`)
REAL_GT:
	call CMP
	jr TRUE_IF_NZ_AND_NC
; 071Ah: string_gt — result in bit 0 of L (`STRCMP` `>`)
STRING_GT:
	call STR_CMP_ORDER
	jr TRUE_IF_NZ_AND_NC
; 071Fh: boolean in bit 0 of L (`COMPARE` `<`)
INT_LT:
	call INT_CMP
; compare tail: HL := 1 if C else 0 (VERIFIED-BINARY). Callers: INT_LT, REAL_LT, STRING_LT tails -- completes the six relational operator tails.
TRUE_IF_C:
	ld hl,00001h
	ret c
	dec hl
	ret

; 0728h: real_lt — result in bit 0 of L (`REALCMP` `<`)
REAL_LT:
	call CMP
	jr TRUE_IF_C
; 072Dh: string_lt — result in bit 0 of L (`STRCMP` `<`)
STRING_LT:
	call STR_CMP_ORDER
	jr TRUE_IF_C
; 0732h: sqr (integer, arg in HL) (`SCALAR` `sqr(5)`)
INT_SQR:
	ld d,h
	ld e,l
; 0734h: integer multiply (DE = left, HL = right) (`ARITH`)
INT_MUL:
; pseudo-Pascal (VERIFIED-BINARY; value-confirmed on real
; bytes in the py3 z80 emulator 2026-12-26, incl. wrap
; cases 32767*2=-2, 255*255=-511). DE = Left, HL = Right,
; result HL; per-instruction comments map the statements:
; function Mul16(Left {DE}, Right {HL}: Integer): Integer;
; var Acc, Mult, Mcand: Integer; Bits: Byte;
; begin
;   Mcand := Left; Mult := Right; Acc := 0;
;   if Mult div 256 <> 0 then Bits := 16
;   else begin Mult := Mult mod 256; Bits := 8 end;
;   repeat  { shift-and-add }
;     Acc := Acc * 2;
;     if Mult >= 32768 then Acc := Acc + Mcand;
;     Mult := Mult * 2; Bits := Bits - 1
;   until Bits = 0;
;   Mul16 := Acc  { 16-bit wrap, no overflow check }
; end;
; INT_SQR falls through with DE := HL (square = x * x).
	ld c,e			; Mcand := Left;
	ld b,d
	ex de,hl		; Mult := Right;
	ld hl,00000h		; Acc := 0;
	ld a,d			; if Mult div 256 <> 0 then Bits := 16
	or a
	ld a,010h
	jr nz, _loop		; else begin
	ld d,e			; Mult := Mult mod 256; Bits := 8; end;
	ld a,008h
_loop:			; 0743h
	add hl,hl		; repeat Acc := Acc * 2;
	ex de,hl		; Mult := Mult * 2; (carry := old bit 15)
	add hl,hl
	ex de,hl
	jr nc, _skip		; if carry then
	add hl,bc		; Acc := Acc + Mcand;
_skip:			; 074Ah
	dec a			; Bits := Bits - 1
	jr nz, _loop		; until Bits = 0;
	ret			; Mul16 := Acc;
; 074Eh: integer divide (`ARITH`)
INT_DIV:
; pseudo-Pascal (VERIFIED-BINARY; value-confirmed on real
; bytes in the py3 z80 emulator 2026-12-26: trunc toward
; zero, all four sign combos -- owner's model confirmed).
; DE = Dividend (left), HL = Divisor (right); quotient in
; HL, signless remainder survives in DE (INT_MOD gives it
; the dividend's sign). Restoring division:
; procedure Div16(Dividend, Divisor: Integer;
;   var Quot {HL}, Rem {DE}: Integer);
; var Neg: Boolean; N, D, R, Q: Word; I: Byte;
; begin
;   Neg := (Dividend < 0) <> (Divisor < 0); { in A, pushed }
;   N := Abs(Dividend); D := Abs(Divisor);  { 2x INT_ABS }
;   R := 0; Q := 0;   { Q shifts in via DE, N shifted out }
;   for I := 1 to 17 do { 1 warm-up + 16 real rounds }
;     begin
;       R := 2*R + (N div 32768);  { N MSB via carry }
;       if R >= D then begin R := R - D; Q := 2*Q + 1
;       end else begin R := R + D; Q := 2*Q end; {restore}
;     end;
;   if Neg then Q := -Q;  { tail via NEGATE_HL }
;   Quot := Q; Rem := R
; end;
	ld a,h			; Neg := (Dividend < 0) <> (Divisor < 0);
	xor d
	push af			; { sign saved over the calls }
	call INT_ABS		; D := Abs(Divisor);
	ex de,hl
	call INT_ABS		; N := Abs(Dividend);
	ex de,hl
	ld b,h			; BC := D; (subtrahend)
	ld c,l
	xor a			; R := 0; Q := 0;
	ld h,a
	ld l,a
	ld a,011h		; for I := 1 to 17 do
_loop:			; 0760h
	adc hl,hl		; R := 2*R + (N div 32768);
	sbc hl,bc		; if R >= D then (try R := R - D)
	jr nc, _skip		; else (restore):
	add hl,bc		; R := R + D;
	scf
_skip:			; 0768h
	ccf			; Q := 2*Q + (R >= D);
	rl e			; (shift: N MSB out, Q bit in)
	rl d
	dec a			; I := I - 1
	jr nz, _loop		; until I = 0;
	ex de,hl		; Quot := Q; Rem := R;
	pop af
	ret p			; if not Neg then exit;
	jr NEGATE_HL		; else Quot := -Quot
; 0775h: random — seed/arg in HL, result in DE (`QSORT` `random(30000)`)
RANDOM_INT:
; Random(range in HL): RND_STEP; HL := HiWord(seed) div 2 (15-bit); ex de,hl leaves the value in DE and the range in HL (pairing with INT_MOD@077Fh suggested, HYPOTHESIS); srl h carry-in is the caller's flag = result bit 14 (HYPOTHESIS).
	push hl
	call RND_STEP
	srl h
	rr l
	pop de
	ex de,hl
; 077Fh: integer mod (`ARITH`)
INT_MOD:
	push de
	call INT_DIV
	ex de,hl
	pop de
	bit 7,d
	ret z
	jr NEGATE_HL
; 078Ah: left shift (`BITS` `shl`)
SHL_:
	call SHIFT_CLAMP16
	ret z
_loop:			; 078Eh
	add hl,hl
	djnz _loop
	ret

; 0792h: right shift (`BITS` `shr`)
SHR_:
	call SHIFT_CLAMP16	; (* get shift count (079Dh); reject -> ret z;
	ret z
_loop:			; 0796h
	srl h			;    HL := HL shr B (srl/rr loop, B validated calls) *)
	rr l
	djnz _loop
	ret

; SHL/SHR shift-count check (VERIFIED-BINARY): DE in 0..15 -> count in B; DE >= 16 -> HL=0. [2 caller site(s): SHL_ x1, SHR_ x1]
SHIFT_CLAMP16:
	ex de,hl		; (* SHIFT_CLAMP16 (vendor name): (L,H) := (E,D); if
	ld a,d
	or a
	jr nz, _skip		;    D <> 0 or E >= 16 then reject (see _skip below);
	ld a,e
	cp 010h
	jr nc, _skip
	ld b,a			;    else B := value (callers use B as shift-loop
	or a			;    counter) and Z := (value = 0) *)
	ret

_skip:			; 07AAh
	xor a			; (* reject: A := 0 so Z is SET, HL := 0 -- the value
	ld h,a			;    was not an integer in 0..15 (owner-verified) *)
	ld l,a
	ret

; signed 16-bit compare DE vs HL (VERIFIED-BINARY): opposite signs -> negate via 07C2h; same signs -> cp H then L -> Z/C. [4 caller site(s): INT_GE x1, INT_LE x1, INT_GT x1, INT_LT x1]
INT_CMP:
	ex de,hl		; (* INT_CMP (signed <): swap operands; test signs via
	ld a,h			;    H xor D; opposite signs -> CF := sign of HL-side
	xor d
	ld a,h
	jp m,RETURN_C_IS_BIT7	;    (jp m -> RETURN_C_IS_BIT7 below); same signs:
	cp d			;    cp high then low (Z = equal, CF = less) *)
	ret nz
	ld a,l
	cp e
	ret

; rla / ret: CF := bit 7 of A (owner name return_C_is_bit7, 2026-12-27); reached only from the signed-compare opPOSITE-SIGNS branch at 07B2h where A = H (VERIFIED-BINARY) [1 caller site(s): SHR_ x1]
RETURN_C_IS_BIT7:
	rla
	ret

; 07BCh: abs (integer, arg in HL) (`SCALAR` `abs(-5)`)
INT_ABS:
	bit 7,h
	ret z
; HL := -HL two's complement (VERIFIED-BINARY: cpl, cpl, inc hl). Callers: INT_ABS negative branch, INT_DIV sign tail (jr), WRITE_INTEGER x2, READ_INTEGER, REAL_TRUNC. [4 caller site(s): WRITE_INTEGER x2, REAL_TRUNC x1, READ_INTEGER x1]
NEGATE_HL:
	ld a,h
	cpl
	ld h,a
	ld a,l
	cpl
	ld l,a
	inc hl
	ret

; 07C7h: result in HL (0/1) (`BITS` `odd`)
ODD:
	ld a,l			; (* ODD (vendor name): HL := HL and 1 -- 1 when odd,
	and 001h
	ld l,a
	ld h,000h		;    0 when even; Z flags the even case (owner) *)
	ret

; PRNG step (VERIFIED-VALUE-ORACLE 2026-12-26, 5 seeds): seed(4 B @00D8h) := seed*129 + 361962E9h (mod 2^32); BC = HiWord(new seed). The 5-register rr chain computes seed*128, the two adds fold in +seed (=> *129 = 2^7+1, classic LCG) and the constant. Callers RANDOM_INT/RANDOM_REAL. [2 caller site(s): RANDOM_INT x1, RANDOM_REAL x1]
RND_STEP:
	ld bc,(rnd_seed_hi)		; BC := HiWord(seed); (4 B at 00D8h)
	ld de,(rnd_seed_lo)		; DE := LoWord(seed);
	push bc			; (* push BC, DE: save seed for the +seed fold *)
	push de
	ld a,b			; (* (A,B,C,D,E) := (B,C,D,E,0): 40-bit >>1 via the
	ld b,c			; rra/rr-chain below = (BC,DE) := seed * 128 mod 2^32 *)
	ld c,d
	ld d,e
	ld e,000h
	rra
	rr b
	rr c
	rr d
	rr e
	pop hl			; HL := LoWord(seed); (from stack)
	add hl,de		; DE := (seed*128)Lo + LoWord(seed)  { => *129 }
	ex de,hl
	pop hl			; HL := HiWord(seed); (from stack)
	adc hl,bc		; HL := (seed*128)Hi + HiWord(seed) + carry
	ld b,h
	ld c,l
	ld hl,062e9h		; HL := 62E9h
	add hl,de		; HL := low half + 62E9h
	ld (rnd_seed_lo),hl		; LoWord(seed) := HL; (carry feeds the high add)
	ex de,hl
	ld hl,03619h		; HL := 3619h
	adc hl,bc		; HL := high half + 3619h + carry
	ld (rnd_seed_hi),hl		; HiWord(seed) := HL
	ld b,h			; (* BC := HiWord(new seed) for callers *)
	ld c,l
	ret

; extract decimal digits via DIVMOD_BYTE chain 10000/1000/100/10, emit from L_082B (WRITE_INTEGER core; decimal constants VERIFIED-BINARY) [1 caller site(s): WRITE_INTEGER x1]
INT_TO_DECIMALS:
	ld b,000h		; (* INT_TO_DECIMALS (WRITE_INTEGER core): IX points at
	ld de,10000		;    the output buffer; each digit is stored there as a
	call DIVMOD_BYTE	;    char (digit + '0'), extracted via DIVMOD_BYTE (081Eh) *)
	ld de,1000
	call DIVMOD_BYTE
	ld de,100
	call DIVMOD_BYTE
	ld e,10
	call DIVMOD_BYTE
	ld a,l
	jr L_082B
; HL / DE by repeated subtraction (VERIFIED-BINARY): A=quotient (<=FFh), HL=remainder; callers ODD x4. [4 caller site(s): ODD x4]
DIVMOD_BYTE:
	xor a
_loop:			; 081Fh
	inc a
	sbc hl,de
	jr nc, _loop
	add hl,de
	inc b
	dec a
	jr nz, L_082B
	dec b
	ret z
L_082B:
	add a,030h
	ld (ix+000h),a
	inc ix
	ret

; text->integer parser at (IX) (owner-confirmed): '$' prefix -> hex else decimal; radix flag kept in C (C=0 hex: A-F accepted via sub 7 mapping, C!=0: only '0'..'9'); value accumulated with add hl,hl chain and carry = overflow. Caller READ_INTEGER. [1 caller site(s): READ_INTEGER x1]
READ_INT:
	ld a,(ix+000h)		; (* READ_INT: (IX)^ = '$' -> C=0 (hex mode), else C!=0
	sub 024h
	ld c,a
	ld hl,00000h
	jr nz, _skip1		;    (decimal); skip '$'; UPPERCASE + sub '0', valid up
_loop:			; 083Eh
	inc ix			;    to '9', or 'A'..'F' too when C=0 *)
_skip1:			; 0840h
	ld a,(ix+000h)
	call UPPERCASE
	sub 030h
	jr c, _skip4
	cp 00ah
	jr c, _skip2
	inc c
	dec c
	jr nz, _skip4
	sub 007h
	cp 00ah
	jr c, _skip4
	cp 010h
	jr nc, _skip4
_skip2:			; 085Ch
	ld d,h
	ld e,l
	add hl,hl
	ret c
	add hl,hl
	ret c
	inc c
	dec c
	jr nz, _skip3
	ld d,h
	ld e,l
_skip3:			; 0868h
	add hl,de
	ret c
	add hl,hl
	ret c
	ld e,a
	ld d,000h
	add hl,de
	ret c
	jr _loop

_skip4:			; 0873h
	ld a,c
	or a
	ret z
	ld a,h
	add a,a
	ret

; 0879h: str_concat (`STRBUILT` `+` (concat))
STR_CONCAT:
	pop ix			; (* STR_CONCAT (STRBUILT '+' concat): frame = [ret][arg
	pop hl			;    word][string bytes...]; IX := ret addr (returned via
	push hl
	ld a,l
	ld h,000h
	inc hl
	add hl,sp		;    jp (ix) at 08A0h); strings SP-relative via offset *)
	ld c,(hl)
	add a,c			; (* total len = arg + (len byte); >255 -> error 01 (App.
	jr c, RAISE_STR_OVERFLOW
	ld (hl),a		;    G); strings never exceed 255 (owner) *)
	ex de,hl
	ld hl,00000h
	ld b,h
	sbc hl,bc
	add hl,sp
	ld sp,hl		; (* allocate below SP: result lands right after the two
	ex de,hl
	push hl
	inc bc			;    strings; ldir copies len+1 (length byte + body) *)
	ldir
	ex de,hl
	pop hl
	dec hl
	dec de
	ld c,a
	inc bc
	lddr			; (* lddr copies the 2nd string body back-to-back *)
	ex de,hl
	inc hl
	ld sp,hl
	jp (ix)			; (* return via jp (ix) -- IX holds saved return addr *)
; ld a,01h; jp EXEC_ERROR (appendix G 01, Streng-overloeb; VERIFIED-BINARY) [1 caller site(s): STR_INSERT x1]
RAISE_STR_OVERFLOW:
	ld a,001h		; EXECUTION ERROR 01: string overflow (Streng-overloeb) (manual appendix G)
	jp EXEC_ERROR
; 08A7h: str_copy (`STRBUILT` `copy`)
STR_COPY:
	pop ix
	call HL_TO_A
	ld d,a
	pop hl
	call STRPOS_HL_TO_A
	ld e,a
	pop hl
	push hl
	ld a,l
	sub e
	jr c, _skip1
	inc d
	dec d
	jr z, _skip1
	cp d
	jr c, _skip2
	ld c,d
	ld b,000h
	ld h,b
	add hl,sp
	ld a,e
	add a,d
	ld d,h
	ld e,l
	dec a
	ld l,a
	ld h,b
	add hl,sp
	ld a,c
	lddr
	ex de,hl
	jr _exit2

_skip1:			; 08D2h
	xor a
	jr _exit1

_skip2:			; 08D5h
	inc a
	ld l,e
	dec l
_exit1:			; 08D8h
	ld h,000h
	add hl,sp
_exit2:			; 08DBh
	ld (hl),a
	ld sp,hl
	jp (ix)

; 08DFh: str_len — result in HL (`STRBUILT` `len`)
STR_LEN:
	pop ix			; (* STR_LEN (STRBUILT len): IX := return address (returned
	pop hl			;    via jp (ix) at 08ECh); arg word low byte = string
	push hl
	ld a,l			;    length, passed by value (length byte NOT read) *)
	ld h,000h
	inc hl
	add hl,sp		; (* target = SP + len + 1 (the string's length-byte slot) *)
	ld sp,hl		; (* pop string: SP := target (body discarded); the
	ld l,a			;    result A := HL := len (owner reading, verified) *)
	ld h,000h
	jp (ix)

; 08EEh: str_pos — result in HL (`STRBUILT` `pos`)
STR_POS:
	pop ix			; (* STR_POS (STRBUILT pos(sub,str)): strings live on
	ld hl,00000h		;    the stack as [len][body] frames, first = str, 2nd
	ld d,h
	add hl,sp		;    = sub (SP-relative); IX := ret addr (jp (ix) exit
	ld e,(hl)
	ld c,e			;    at 092Dh); C := len(str), B := len(sub); IY :=
	inc hl
	push hl			;    end-of-frames (= SP to restore before return) *)
	add hl,de
	ld e,(hl)
	ld b,e
	inc hl
	push hl
	add hl,de
	push hl
	pop iy
	pop de
	pop hl
	ld a,c			; (* len(sub) > len(str) -> not found (HL := 0) *)
	sub b
	jr c, _skip1
	inc a			; (* C := len(str) - len(sub) + 1: candidate windows *)
	ld c,a
_loop1:			; 090Ah
	push bc			; (* window start: PUSH BC/DE/HL parks the outer state
	push de
	push hl			;    (counters B,C + both string pointers) so the
_loop2:			; 090Dh
	ld a,(de)		;    inner scan is free to clobber them; scan compares
	cp (hl)
	jr z, _skip2		;    (DE) = sub[i] against (HL) = str[k+i] *)
	pop hl			; (* mismatch: POP restores B/C/pointers (B reloads
	pop de
	pop bc
	inc hl			;    per window), INC HL advances the str window,
	dec c
	jr nz, _loop1		;    DEC C; C = 0 -> HL := 0, jp (ix) (not found) *)
_skip1:			; 0918h
	ld hl,00000h
	jr _exit

_skip2:			; 091Dh
	inc hl			; (* match: INC both pointers, djnz B; B = 0 means
	inc de
	djnz _loop2		;    the whole sub matched -> fall through to found *)
	pop de
	pop hl
	pop bc
	ld hl,00000h		; (* found: position := pointer difference via SBC
	add hl,sp		;    HL,DE (stack addresses = offsets), then
	ex de,hl
	sbc hl,de
_exit:			; 092Bh
	ld sp,iy		;    SP := IY pops both frames. pos = 1-based, 0 = not
	jp (ix)			;    found (value oracle: samples/source/POSN.PAS) *)
; 092Fh: str_delete (`STRBUILT` `delete`)
STR_DELETE:
	pop ix
	call HL_TO_A
	ld c,a
	pop hl
	call STRPOS_HL_TO_A
	ld e,a
	pop hl
	ld a,(hl)
	sub e
	jr c, _skip2
	inc c
	dec c
	jr z, _skip2
	sub c
	jr c, _skip1
	push af
	ld a,(hl)
	sub c
	ld (hl),a
	ld b,000h
	ld d,b
	add hl,de
	ld d,h
	ld e,l
	add hl,bc
	pop af
	inc a
	ld c,a
	ldir
	jr _skip2

_skip1:			; 0958h
	dec e
	ld (hl),e
_skip2:			; 095Ah
	jp (ix)

; 095Ch: str_insert (`STRBUILT` `insert`)
STR_INSERT:
	pop ix			; (* STR_INSERT (PPAS.SYM; STRBUILT INSERT(src,dest,
	call STRPOS_HL_TO_A	;    pos) e.g. insert('X', s, 1)): STRPOS_HL_TO_A gives
	ld c,a			;    A := pos (-> C; 0 or >255 -> error 02). dest is
	pop de			;    passed BY REFERENCE: its [len][body] frame pointer
	ld (000f6h),de		;    is popped here and stashed in scratch cell $F6h;
	ld hl,00000h		;    src is the inline frame left at (SP); B := string
	add hl,sp
	ld a,(de)
	push af
	add a,(hl)
	jr c, _skip1		;    capacity (set by caller; HYPOTHESIS: string[N] N)
	cp b
	jr c, _skip2
_skip1:			; 0973h
	ld a,b
_skip2:			; 0974h
	ld (de),a		;    (* new dest len := min(len src + len dest, B) ->
	pop af			;       dest len byte (de); old len kept D, src len E *)
	ld d,a
	ld e,(hl)
	sub c
	jr c, _skip5		;    (* pos past dest end -> _skip5: append at end
	inc a
	ld l,a
	ld a,d
	add a,e
	jr c, _skip3		;       (C := D+1) or no-op; counts clamped vs B *)
	cp b
	ld a,l
	jr c, _skip4
_skip3:			; 0985h
	ld a,b
	sub e
	jr c, _skip6
	sub c
	jr c, _skip6
	inc a
_skip4:			; 098Dh
	or a
	jr z, _skip6
	push bc			;    (* shift dest tail right by src bytes (lddr),
	push de
	ld hl,(000f6h)
	ld e,a
	dec e
	ld d,000h
	ld b,d
	add hl,de
	add hl,bc
	pop de
	push de
	push hl
	ld d,b
	add hl,de
	ex de,hl
	pop hl
	ld c,a
	lddr
	pop de
	pop bc
	jr _skip6

_skip5:			; 09AAh
	ld a,d
	inc a
	jr z, _skip8
	ld c,a
_skip6:			; 09AFh
	ld a,b			;       room first; then bytes to copy := min(B-pos+1,
	sub c
	inc a
	cp e
	jr c, _skip7
	ld a,e
_skip7:			; 09B6h
	or a			;       len src); LDIR src body (SP+1) -> dest at pos *)
	jr z, _skip8
	ld hl,(000f6h)
	ld b,000h
	add hl,bc
	ex de,hl
	ld hl,00001h
	add hl,sp
	ld c,a
	ldir
_skip8:			; 09C7h
	ld hl,00000h		; (* _skip8: SP := past src frame (both args popped)
	ld d,h			;    via len byte; jp (ix) returns; $F6 free again *)
	add hl,sp
	ld e,(hl)
	inc de
	add hl,de
	ld sp,hl
	jp (ix)

	pop ix
	pop hl
	dec l
	jp nz,RAISE_STR_OVERFLOW
	ld l,h
	ld h,000h
	jp (ix)

; 09DEh: char-to-string conversion before + (00879h) (`CHARCAT` `s := 'x' + c`)
CHAR_TO_STRING:
	ld hl,00002h
	ld d,h
	add hl,sp
	ld e,(hl)
	inc de
	add hl,de
	ld a,(hl)
	ld (hl),001h
	inc hl
	ld (hl),a
	ret

; short-string compare core (VERIFIED-BINARY): reads both descriptors from the caller stack frame, length tiebreak + char loop at 0A0Eh. Callers: the six STR relational builtins. [6 caller site(s): STRING_EQ x1, STRING_NE x1, STRING_GE x1, STRING_LE x1, STRING_GT x1, STRING_LT x1]
STR_CMP_ORDER:
	ld hl,00004h
	ld d,h
	add hl,sp
	ld e,(hl)
	ld c,e
	inc hl
	push hl
	add hl,de
	ld e,(hl)
	ld b,e
	inc hl
	push hl
	add hl,de
	push hl
	pop iy
	pop de
	pop hl
_loop1:			; 0A00h
	xor a
	cp b
	jr z, _skip1
	cp c
	jr nz, _skip2
	ld a,b
_skip1:			; 0A08h
	cp c
_loop2:			; 0A09h
	pop hl
	pop de
	ld sp,iy
	push de
	jp (hl)

_skip2:			; 0A0Fh
	ld a,(de)
	cp (hl)
	jr nz, _loop2
	inc hl
	inc de
	dec b
	dec c
	jr _loop1
; string position in HL -> A (owner name): A := L, but HL == 0 OR H != 0 (pos > 255) -> error 02 (Streng-position; used by copy/delete/insert; VERIFIED-BINARY: raw jr disp +3 -> 0A20h) [3 caller site(s): STR_COPY x1, STR_DELETE x1, STR_INSERT x1]
STRPOS_HL_TO_A:
	ld a,h
	or a
	jr nz, _skip
	ld a,l
	or a
	ret nz
_skip:			; 0A20h
	ld a,002h		; EXECUTION ERROR 02: illegal string position (copy/delete/insert) (manual appendix G)
	jp EXEC_ERROR
; 0A25h: real add (`REAL` `+`)
REAL_ADD:
	call FPADD
; shared REAL epilogue (owner name): no CF -> RET to the ORIGINAL caller (tail-jr'd from REAL_ABS/ MUL/DIV after their core call); CF -> error 03 FP overflow (REAL_ADD falls through after FPADD)
RETURN_OR_OVERFLOW_ERR:
	ret nc
	ld a,003h		; EXECUTION ERROR 03: floating-point overflow (manual appendix G)
	jp EXEC_ERROR_PC
; 0A2Eh: real_sub — real subtraction; abs is this call followed by res 7,b (clear sign bit), not a separate routine (`OPSREAL` `x - y`, `MATHFN` `abs(x - 3.0)`)
REAL_ABS:
	call FPSUB
	jr RETURN_OR_OVERFLOW_ERR
; 0A33h: real_sqr (`REALIO` `sqr(x)`)
REAL_SQR:
	call EQUAL
; 0A36h: real multiply (`REAL` `*`)
REAL_MUL:
	call FPMUL
	jr RETURN_OR_OVERFLOW_ERR
; 0A3Bh: real divide (`REAL` `/`)
REAL_DIV:
	exx			; (* REAL_DIV: exx -> test the SHADOW real's exponent
	ld a,l			;    byte L (owner: shadow bank holds the divisor);
	or a			;    exponent 0 => divisor = 0.0. exx restores the
	exx			;    bank but Z flag survives (exx leaves flags) *)
	ld a,004h		; (* error code preloaded; jp z raises 04 (div by 0)
	jp z,EXEC_ERROR_PC
	call FPDIV
	jr RETURN_OR_OVERFLOW_ERR
; --- Math48 FP core 0A49h..0C38h (496 B): canonical
; source samples/source/ppmath48.asm -- must stay
; byte-1-1 with work/program.com (pasmo gate); map
; in analysis/math48-mapping.md ---
	INCLUDE "ppmath48.asm"
; 0C39h: real_int — returns real (`MATHFN` `int`)
REAL_INT:
	ld a,l
	sub 081h
	jp c,ZERO
	inc a
	cp 028h
	ret nc
	exx
	push bc
	push de
	push hl
	ex af,af'
	call ZERO
	ex af,af'
_loop:			; 0C4Ch
	scf
	call RIGHT
	dec a
	jr nz, _loop
	exx
	ld a,h
	exx
	and h
	exx
	ld h,a
	ld a,e
	exx
	and e
	exx
	ld e,a
	ld a,d
	exx
	and d
	exx
	ld d,a
	ld a,c
	exx
	and c
	exx
	ld c,a
	ld a,b
	exx
	and b
	exx
	ld b,a
L_0C6D:
	jp ADD10
; 0C70h: real_frac — returns real (`MATHFN` `frac`)
REAL_FRAC:
	exx
	push bc
	push de
	push hl
	exx
	call EQUAL
	exx
	call REAL_INT
	exx
	call FPSUB
	jr L_0C6D
; 0C82h: real_sqrt (`MATHFN` `sqrt`)
REAL_SQRT:
	ld a,l
	or a
	ret z
	bit 7,b
	ld a,005h		; EXECUTION ERROR 05: bad sqrt argument (negative) (manual appendix G)
	jp nz,EXEC_ERROR_PC
	call EQUAL
	ld a,l
	add a,080h
	sra a
	add a,080h
	ld l,a
	sub 014h
	push af
	exx
_loop:			; 0C9Bh
	push bc
	push de
	push hl
	call FPDIV
	call FPADD
	dec l
	push bc
	push de
	push hl
	call FPSUB
	ld a,l
	pop hl
	pop de
	pop bc
	exx
	pop hl
	pop de
	pop bc
	ex (sp),hl
	cp h
	ex (sp),hl
	jr nc, _loop
	pop af
	exx
	ret

; 0CBBh: real_cos (`REALIO` `cos(x)`)
REAL_COS:
	exx
	call REAL_CONST_PI
	dec l
	call FPSUB
; 0CC3h: real_sin (`REALIO` `sin(x)`)
REAL_SIN:
	exx
	call REAL_CONST_PI
	inc l
	exx
	ld a,l
	cp 06ch
	ret c
	push bc
	res 7,b
	call CMP
	pop bc
	jr c, _skip1
	call FPDIV
	call REAL_FRAC
	call FPMUL
_skip1:			; 0CDFh
	bit 7,b
	jr z, _skip2
	call FPADD
_skip2:			; 0CE6h
	exx
	dec l
	exx
	call CMP
	push af
	jr c, _skip3
	call FPSUB
_skip3:			; 0CF2h
	exx
	dec l
	exx
	call CMP
	jr c, _skip4
	exx
	inc l
	call FPSUB
_skip4:			; 0CFFh
	ld a,l
	cp 06ch
	jr c, _skip5
	exx
	ld bc,02aaah
	ld de,0aaaah
	ld hl,0aa7fh
	call FPMUL
	push ix
	ld ix,00d43h
	ld a,005h
	call COMSER
	pop ix
	call EQUAL
	call FPMUL
	call FPMUL
	push bc
	push de
	push hl
	exx
	call EQUAL
	dec l
	dec l
	exx
	dec l
	call FPADD
	exx
	pop hl
	pop de
	pop bc
	exx
	call FPSUB
	inc l
	inc l
_skip5:			; 0D3Fh
	pop af
	inc l
	dec l
	ret z
	ret c
	ld a,b
	xor 080h
	ld b,a
	ret

	ld h,a
	xor d
	ccf
	dec hl
	ld (06ed7h),a
	or (hl)
	ld hl,(0ef1dh)
	jr c, L_0DCA
	dec c
	ret nc
	nop
	dec c
	ret nc
	ld a,d
	adc a,b
	adc a,b
	adc a,b
	adc a,b
	ex af,af'
	ld a,(hl)
	xor e
	xor d
	xor d
	xor d
	xor d
; 0D67h: real_ln (`REALIO` `ln(x)`)
REAL_LN:
	inc l
	dec l
	ld a,006h		; EXECUTION ERROR 06: bad ln argument (<= 0) (manual appendix G)
	jp z,EXEC_ERROR_PC
	bit 7,b
	jp nz,EXEC_ERROR_PC
	exx
	call REAL_CONST_SQRT2
	exx
	ld a,l
	ld l,081h
	sub l
	push af
	call FPDIV
	exx
	call AC1
	exx
	call FPSUB
	push bc
	push de
	push hl
	exx
	inc l
	call FPADD
	exx
	pop hl
	pop de
	pop bc
	call FPDIV
	push ix
	ld ix,00dc8h
	ld a,006h
	call COMSER
	pop ix
	inc l
	exx
	call REAL_CONST_LN2
	dec l
	exx
	call FPADD
	pop af
	push bc
	push de
	push hl
	ld l,a
	ld h,000h
	jr nc, _skip
	dec h
_skip:			; 0DB8h
	call INT_TO_REAL
	exx
	inc l
	call FPMUL
	exx
	pop hl
	pop de
	pop bc
	call FPADD
	ld a,l
	cp 067h
L_0DCA:
	jp c,ZERO
	ret

; --- data span 0DCEh..0DF3h: data, not code ---
	db	07Dh,08Ah,09Dh,0D8h,089h,01Dh,07Dh,0E9h,0A2h,08Bh,02Eh,03Ah,07Dh,08Eh,0E3h,038h
	db	08Eh,063h,07Eh,049h,092h,024h,049h,012h,07Eh,0CDh,0CCh,0CCh,0CCh,04Ch,07Fh,0ABh
	db	0AAh,0AAh,0AAh,02Ah,0D9h,0CDh
; --- end of data span ---

	sbc a,00fh
	exx
	or a
	bit 7,b
	push af
	res 7,b
	call FPDIV
	ld a,l
	cp 088h
	jr nc, _skip3
	push bc
	push de
	push hl
	inc l
	call REAL_ROUND
	push hl
	srl h
	rr l
	ld a,l
	pop hl
	push af
	call INT_TO_REAL
	inc l
	dec l
	jr z, _skip1
	dec l
_skip1:			; 0E1Ch
	exx
	pop af
	pop hl
	pop de
	pop bc
	push af
	call FPSUB
	push ix
	ld ix,00e4ch
	ld a,008h
	call CALCS
	pop ix
	pop af
	jr nc, _skip2
	push af
	exx
	call REAL_CONST_SQRT2
	exx
	call FPMUL
	pop af
_skip2:			; 0E3Fh
	add a,l
	ld l,a
	jr c, _skip3
	pop af
	ret z
	exx
	call AC1
	jp FPDIV

_skip3:			; 0E4Ch
	pop hl
	ld a,003h		; EXECUTION ERROR 03: floating-point overflow (manual appendix G)
	jp EXEC_ERROR_PC
	ld l,l
	ld l,01dh
	ld de,03160h
	ld (hl),b
	ld b,(hl)
	inc l
	cp 0e5h
	ld a,a
	ld (hl),h
	ld (hl),07ch
	adc a,c
	add a,h
	ld hl,05377h
	inc a
	rst 38h
	jp 07a2eh		; target 7A2Eh outside shared prefix
	jp nc,05b7dh		; target 5B7Dh outside shared prefix
	sub l
	dec e
	ld a,h
	dec h
	cp b
	ld b,(hl)
	ld e,b
	ld h,e
	ld a,(hl)
	ld d,0fch
	rst 28h
	ld (iy-080h),l
	jp nc,r_17F7
	ld (hl),d
	ld sp,0b77dh
	ret z
	push ix
	exx
	call AC1
	exx
	xor a
	bit 7,b
	jr z, _skip4
	inc a
	res 7,b
_skip4:			; 0E94h
	push af
	call CMP
	jr c, _skip5
	exx
	call FPDIV
	pop af
	set 7,a
	push af
_skip5:			; 0EA2h
	exx
	ld bc,006cfh
	ld de,0e98eh
	ld hl,04a7eh
	exx
	call CMP
	jr nc, _skip6
	call REAL_POLY5_0F46
	jr _exit

_skip6:			; 0EB7h
	ld ix,00f0ah
	ld a,002h
_loop:			; 0EBDh
	ex af,af'
	exx
	ld de,00012h
	add ix,de
	call GETCIX
	exx
	call CMP
	jr c, _skip7
	ex af,af'
	dec a
	jr nz, _loop
	exx
	ld de,0000ch
	add ix,de
	exx
_skip7:			; 0ED8h
	exx
	call GTNCIX
	set 7,b
	call FPADD
	push bc
	push de
	push hl
	call GETCIX
	call FPMUL
	exx
	call AC1
	call FPADD
	exx
	pop hl
	pop de
	pop bc
	call FPDIV
	push ix
	call REAL_POLY5_0F46
	pop ix
	exx
	call GTNCIX
	call FPADD
_exit:			; 0F06h
	pop af
	rla
	jr nc, _skip8
	push af
	exx
	call REAL_CONST_PI
	dec l
	call FPSUB
	pop af
_skip8:			; 0F14h
	pop ix
	bit 1,a
	ret z
	set 7,b
	ret

; --- data span 0F1Ch..0F69h: data, not code ---
	db	07Fh,0E7h,0CFh,0CCh,013h,054h,07Fh,0F6h,0F4h,0A2h,030h,009h,07Fh,06Ah,0C1h,091h
	db	00Ah,006h,080h,0B5h,09Eh,08Ah,06Fh,044h,080h,082h,02Ch,03Ah,0CDh,013h,080h,06Ah
	db	0C1h,091h,00Ah,006h,081h,000h,000h,000h,000h,000h,080h,021h,0A2h,0DAh,00Fh,049h
	db	07Dh,0E8h,0A2h,08Bh,02Eh,0BAh,07Dh,08Eh,0E3h,038h,08Eh,063h,07Eh,049h,092h,024h
	db	049h,092h,07Eh,0CDh,0CCh,0CCh,0CCh,04Ch,07Fh,0ABh,0AAh,0AAh,0AAh,0AAh
; --- end of data span ---

; evaluate 5-term polynomial (VERIFIED-BINARY): IX=0F46h coefficient table (6-byte REAL records, small rationals e.g. 2EBA2EBAh ~ 0.1825; identities HYPOTHESIS), A=5, swap+CALCS then final GTNCIX+FPMUL. Caller REAL_ARCTAN x2. [2 caller site(s): REAL_ARCTAN x2]
REAL_POLY5_0F46:
	ld ix,00f46h
	ld a,005h
; --- Math48 series evaluators 0F70h..0FC1h (82 B): canonical
; source samples/source/ppmath48b.asm (COMSER/CALCS/CALC1/
; GTNCIX/GETCIX) -- byte-1-1 gate; map in
; analysis/math48-mapping.md ---
	INCLUDE "ppmath48b.asm"
; Math48 AC1 in PolyPascal's compressed encoding (VERIFIED-BINARY): ld hl,0081h + ld b/c/d/e,h -> register bytes identical to listing AC1 (BC=DE=0, HL=0081h) = 1.0 under the shared hidden-bit model (patterns.md P4: L=exp, mantissa (B|80h).CDE.H); NOT zero -- zero is exponent 00h (P4 corollary), so the earlier name REAL_LOAD_ZERO was wrong. CALCS tail calls it; callers 0D81/0E46/0E88/0EEB/100F/127D. Constant loaders follow: 0FCAh = ACPI (2pi, VERIFIED-BINARY = listing ACPI 0490F/DAA2/2182), 0FD4h = PolyPascal-own constant (03504/F333/FA81, not in listing), 0FDEh = ACLN2 (VERIFIED-BINARY = listing ln2 03172/017F7/D280). Earlier name REAL_LOAD_ZERO. [7 caller site(s): REAL_ARCTAN x3, REAL_LN x1, REAL_EXP x1, REAL_ROUND x1, PWRTEN x1]
AC1:
	ld hl,00081h
	ld b,h
	ld c,h
	ld d,h
	ld e,h
	ret

; pi constant: mantissa (B|80h)CDE = 0C90FDAA2h /2^32 = 0.78539817 = pi/4, L=82h scales to pi (bias HYPOTHESIS); VERIFIED-VALUE; SIN/COS/ARCTAN [3 caller site(s): REAL_COS x1, REAL_SIN x1, REAL_ARCTAN x1]
REAL_CONST_PI:
	ld bc,0490fh
	ld de,0daa2h
	ld hl,02182h
	ret

; sqrt(2): mantissa 0B504F33h/2^32 = 0.707085 = sqrt(2)/2, L=81h doubles it (VERIFIED-VALUE; LN/EXP argument reduction, role HYPOTHESIS) [2 caller site(s): REAL_LN x1, REAL_EXP x1]
REAL_CONST_SQRT2:
	ld bc,03504h
	ld de,0f333h
	ld hl,0fa81h
	ret

; ln(2): mantissa 0B17217F7h/2^32 = 0.69314718, exact to 2^-32 (VERIFIED-VALUE; REAL_LN) [1 caller site(s): REAL_LN x1]
REAL_CONST_LN2:
	ld bc,03172h
	ld de,017f7h
	ld hl,0d280h
	ret

; Math48 EQUAL (VERIFIED-BINARY = listing instruction-for-instruction): push bc/de/hl / exx / pop hl/de/bc / ret -- copy AC into shadow AC'. Callers COMSER(via include) + 0A33/0C75/0C8C/0D1E/0D2B. Earlier name REAL_SWAP_SHADOW (b40: NOT a replacement of EQUAL -- it IS EQUAL). [6 caller site(s): REAL_SIN x2, REAL_SQR x1, REAL_FRAC x1, REAL_SQRT x1, REAL_ARCTAN x1]
EQUAL:
	push bc
	push de
	push hl
	exx
	pop hl
	pop de
	pop bc
	ret

; 0FF0h: random (real, result in alternate bank) (`MISC1` `random`)
RANDOM_REAL:
; Random real: RND_STEP; normalise 4-byte mantissa (B,C,D,E) left until B.7 set (<=32 shifts, loop 0FF8h), exponent L := shift count, clear sign (res 7,b) (VERIFIED-BINARY shape; [0,1) interval HYPOTHESIS).
	call RND_STEP
	ld hl,00080h
	ld a,020h
_loop:			; 0FF8h
	bit 7,b
	jr nz, _skip
	sla e
	rl d
	rl c
	rl b
	dec l
	dec a
	jr nz, _loop
	ld l,a
_skip:			; 1009h
	res 7,b
	ret

; 100Ch: real_round — returns integer (`MATHFN` `round`)
REAL_ROUND:
	bit 7,b
	exx
	call AC1
	jr z, _skip
	set 7,b
_skip:			; 1016h
	dec l
	call FPADD
; 101Ah: real_trunc — returns integer (`MATHFN` `trunc`)
REAL_TRUNC:
	or a
	bit 7,l
	jr z, _skip2
	bit 7,b
	ex af,af'
	set 7,b
_loop:			; 1024h
	ld a,08fh
	cp l
	jr c, _skip3
	jr z, _skip1
	call SRIGHT
	inc l
	jr _loop

_skip1:			; 1031h
	call SRIGHT
	ex af,af'
	ld h,b
	ld l,c
	ret z
	jp NEGATE_HL

_skip2:			; 103Bh
	ld hl,00000h
	ret

_skip3:			; 103Fh
	ld a,007h		; EXECUTION ERROR 07: bad trunc/round argument (out of int range) (manual appendix G)
	jp EXEC_ERROR_PC
; 1044h: int_to_real — integer in HL -> real in alternate bank (`REALINT` int constant in real expr)
INT_TO_REAL:
	ld a,h
	or l
	jp z,ZERO
	bit 7,h
	ex af,af'
	call INT_ABS
	ld a,090h
_loop:			; 1051h
	add hl,hl
	dec a
	bit 7,h
	jr z, _loop
	ld b,h
	ld c,l
	ld de,00000h
	ld h,d
	ld l,a
	ex af,af'
	ret nz
	res 7,b
	ret

; helper: contract not yet characterised [1 caller site(s): WRITE_REAL x1]
r_1063:
	call HL_TO_A
	ex de,hl
	ld e,000h
	jr c, _skip1
	cp 019h
	jr c, _skip5
_skip1:			; 106Fh
	dec e
	call HL_TO_A
	exx
	bit 7,b
	exx
	ld d,007h
	jr z, _skip2
	inc d
_skip2:			; 107Ch
	sub d
	jr nc, _skip3
	xor a
_skip3:			; 1080h
	cp 009h
	jr c, _skip4
	ld a,009h
_skip4:			; 1086h
	inc a
_skip5:			; 1087h
	ld d,a
	push de
	exx
	ld iy,0005dh
	push ix
	call r_1127
	pop ix
	pop de
	ld c,a
	ld a,d
	inc a
	bit 7,e
	jr nz, L_10AD
	add a,c
	jp p,r_10A7
	ld (iy+000h),000h
	jr L_10B2
; helper: contract not yet characterised [1 caller site(s): INT_TO_REAL x1]
r_10A7:
	cp 00ch			; (* EXP_DIGIT_CAP: cap exponent digit count at 11;
	jr c, L_10AD
	ld a,00bh
L_10AD:
	push de
	call ROUND_DEC		;    rounding via DIGIT_BUMP (11BCh); '-' emitted when
	pop de
L_10B2:
	bit 7,b
	jr z, _skip1
	ld a,02dh		;    exponent negative *)
	call EMIT_CHAR
_skip1:			; 10BBh
	bit 7,e
	jr z, _skip2
	ld h,c
	ld c,000h
_skip2:			; 10C2h
	bit 7,c
	jr z, r_10CB
	call EMIT_ZERO
	jr L_10D2
; helper: contract not yet characterised [1 caller site(s): INT_TO_REAL x1]
r_10CB:
	call FETCH_WORK_CHAR	; (* DIGIT_LOOP: fetch work char (1115h) C times;
	dec c
	jp p,r_10CB
L_10D2:
	ld a,d			;    if D <> 0 then emit '.' (fraction follows) *)
	or a
	jr z, RTOA_EXP
	ld a,02eh
	call EMIT_CHAR
_loop1:			; 10DBh
	inc c
	jr z, _loop2
	call EMIT_ZERO
	dec d
	jr nz, _loop1
_loop2:			; 10E4h
	dec d
	jp m,RTOA_EXP
	call FETCH_WORK_CHAR
	jr _loop2
; helper: contract not yet characterised [1 caller site(s): INT_TO_REAL x1]
; TP-RTL300: RtoA15 @ 10B1h (VERIFIED-BINARY opcode-match; formerly r_10ED)
RTOA_EXP:
	bit 7,e			; (* EXP_SIGN_EMIT: if E.7 then emit 'E'; default '+';
	ret z
	ld a,045h
	call EMIT_CHAR
	ld a,02bh
	bit 7,h
	jr z, _skip
	ld a,h			;    if H.7 then H := -H (abs exponent value) *)
	neg
	ld h,a
	ld a,02dh
_skip:			; 1101h
	call EMIT_CHAR
	ld a,h
	ld b,02fh
_loop:			; 1107h
	inc b
	sub 00ah
	jr nc, _loop
	add a,03ah
	ld (ix+000h),b
	inc ix
	jr EMIT_CHAR
; fetch byte from (iy) work buffer, inc iy; stop on 0 (VERIFIED-BINARY) [2 caller site(s): INT_TO_REAL x2]
FETCH_WORK_CHAR:
	ld a,(iy+000h)		; (* ch := Work[IY]; IY := IY+1; if ch = 0 then
	inc iy
	or a
	jr nz, EMIT_CHAR	;    IY := IY-1;  { back up at end of work buffer }
	dec iy
; emit '0' via EMIT_CHAR (VERIFIED-BINARY) [2 caller site(s): INT_TO_REAL x2]
EMIT_ZERO:
	ld a,030h		;    ch := '0';  { default digit }
; string-builder put: (ix) := A, inc ix (VERIFIED-BINARY) [4 caller site(s): INT_TO_REAL x4]
EMIT_CHAR:
	ld (ix+000h),a		;    Out^ := ch; Out := Out+1;  { append to result } *)
	inc ix
	ret

; helper: contract not yet characterised [1 caller site(s): INT_TO_REAL x1]
r_1127:
	push iy			; (* FORMAT_SETUP: save IY; if L = 0 (zero value) fill
	inc l
	dec l
	jr nz, _skip1
	ld b,00ch		;    work buffer with 12 '0', terminate, FORMAT_END *)
_loop1:			; 112Fh
	ld (iy+000h),030h
	inc iy
	djnz _loop1
	xor a
	jp FORMAT_END

_skip1:			; 113Bh
	push bc
	res 7,b
	ld a,l
	exx
	sub 080h
	ld l,a
	sbc a,a
	ld h,a
	ld de,0004dh
	call INT_MUL
	ld de,00005h
	add hl,de
	ld a,h
	cp 0d9h
	jr nz, _skip2
	inc a
_skip2:			; 1155h
	ld (iy+000h),a
	neg
	call EXP10
	ld a,l
	cp 081h
	jr nc, _skip3
	call MULT10
	dec (iy+000h)
_skip3:			; 1168h
	set 7,b
	ld a,084h
	sub l
	ld l,000h
	jr z, _skip4
_loop2:			; 1171h
	call SRIGHT
	rr l
	dec a
	jr nz, _loop2
_skip4:			; 1179h
	ld a,(iy+000h)
	push af
	ld a,00ch
_loop3:			; 117Fh
	ex af,af'
	ld a,b
	rra
	rra
	rra
	rra
	and 00fh
	add a,030h
	ld (iy+000h),a
	inc iy
	ld a,b
	and 00fh
	ld b,a
	push bc
	push de
	push hl
	sla l
	call LEFT
	sla l
	call LEFT
	ex de,hl
	ex (sp),hl
	add hl,de
	pop de
	ex (sp),hl
	adc hl,de
	ex de,hl
	pop hl
	ex (sp),hl
	adc hl,bc
	ld b,h
	ld c,l
	pop hl
	sla l
	call LEFT
	ex af,af'
	dec a
	jr nz, _loop3
	pop af
	pop bc
; pop iy / ret: end of STR_REAL formatter frame (VERIFIED-BINARY) [1 caller site(s): INT_TO_REAL x1]
FORMAT_END:
	pop iy
	ret

; helper: contract not yet characterised [1 caller site(s): INT_TO_REAL x1]
; TP-RTL300: RoundDez @ 1180h (VERIFIED-BINARY opcode-match; formerly r_11BC)
ROUND_DEC:
	push iy			; (* DIGIT_BUMP: slot := IY + A; old := slot^; slot
	pop hl
	ld e,a
	ld d,000h
	add hl,de
	ld a,(hl)
	ld (hl),000h
	cp 035h			;    cleared; if old >= '5' carry into next digit up *)
	ret c
_loop:			; 11C9h
	dec e
	jp m,EMIT_ONE_E
	dec hl
	ld a,(hl)
	inc a
	ld (hl),a
	cp 03ah
	ret c
	ld (hl),000h
	jr _loop
; store '1' + terminator, inc c: default exponent text (VERIFIED-BINARY bytes) [1 caller site(s): INT_TO_REAL x1]
EMIT_ONE_E:
	ld (hl),031h
	inc hl
	ld (hl),000h
	inc c
	ret

; helper: contract not yet characterised [1 caller site(s): READ_REAL x1]
r_11DF:
	exx			; (* REAL_ZERO_INIT: shadow BC := 0; ZERO (0BAEh);
	ld bc,00000h
	exx
	call ZERO
_loop1:			; 11E7h
	ld a,(ix+000h)		;    (IX)^ uppercased, '.' tested -> fraction parse *)
	call UPPERCASE
	cp 02eh
	jr nz, _skip1
	exx
	bit 6,b
	scf
	ret nz
	set 6,b
	exx
_loop2:			; 11F9h
	inc ix
	jr _loop1

_skip1:			; 11FDh
	cp 045h
	jr z, _skip3
	call CHECK_DIGIT
	jr nc, SCALE_EXP10
	ex af,af'
	call MULT10
	ret c
	ex af,af'
	exx
	push bc
	ld l,a
	ld h,000h
	call INT_TO_REAL
	call REAL_ADD
	exx
	pop bc
	ret c
	bit 6,b
	jr z, _skip2
	dec c
_skip2:			; 121Fh
	exx
	jr _loop2

_skip3:			; 1222h
	call SCALE_EXP10
	ret c
	exx
	set 4,b
	inc ix
	ld a,(ix+000h)
	cp 02bh
	jr z, _skip4
	cp 02dh
	jr nz, _skip5
	set 5,b
_skip4:			; 1238h
	inc ix
_skip5:			; 123Ah
	call r_1272
	ccf
	ret c
	ld c,a
	inc ix
	call r_1272
	jr nc, _skip6
	inc ix
	ld d,a
	ld a,c
	add a,a
	add a,a
	add a,c
	add a,a
	add a,d
	ld c,a
_skip6:			; 1251h
	bit 5,b
	jr z, _skip7
	ld a,c
	neg
	ld c,a
_skip7:			; 1259h
	exx
; helper: contract not yet characterised [1 caller site(s): INT_TO_REAL x1]
; TP-RTL300: SExp10 @ 121Eh (VERIFIED-BINARY opcode-match; formerly r_125A)
SCALE_EXP10:
	exx			; (* EXP_RANGE_CHECK: shadow C + 80h must lie inside
	ld a,c
	add a,080h
	cp 05ah
	ret c
	cp 0a6h			;    [5Ah, 0A5h] window (bytes VERIFIED, numbers
	ccf			;    HYPOTHESIS); carry = out of range *)
	ret c
	push bc
	push ix
	ld a,c
	call EXP10
	pop ix
	exx
	pop bc
	exx
	ret

; helper: contract not yet characterised [2 caller site(s): INT_TO_REAL x2]
r_1272:
	ld a,(ix+000h)		; (* FETCH_DIGIT: A := (IX)^ - '0'; carry set unless
; helper: contract not yet characterised [1 caller site(s): INT_TO_REAL x1]
; TP-RTL300: CheckDecim @ 1239h (VERIFIED-BINARY opcode-match; formerly r_1275)
CHECK_DIGIT:
	sub 030h
	ccf
	ret nc
	cp 00ah			;    0 <= A < 10 *)
	ret

; 127Ch: pwrten (arg in HL, real result in alternate bank) (`MISC1` `pwrten(3)`)
PWRTEN:
	ld a,l
	call AC1
	exx
; helper: contract not yet characterised [2 caller site(s): INT_TO_REAL x2]
; TP-RTL300: Exp10 @ 1240h (VERIFIED-BINARY opcode-match; formerly r_1281)
EXP10:
	push af			; (* DEC_EXPAND (PWRTEN): n := abs(L); index := 
	or a
	jp p,r_1288
	neg
; helper: contract not yet characterised [1 caller site(s): PWRTEN x1]
r_1288:
	push af
	srl a
	srl a
	inc a			;    (n shr 2) + 1; table walk bound 0FFFCh/6 *)
	ld hl,0fffah
	ld de,00006h
_loop1:			; 1294h
	add hl,de
	dec a
	jr nz, _loop1
	ex de,hl
	ld ix,012b8h
	add ix,de
	call GETCIX
	pop af
	and 003h
	jr z, _skip
_loop2:			; 12A7h
	push af
	call MULT10
	pop af
	dec a
	jr nz, _loop2
_skip:			; 12AFh
	pop af
	or a
	jp p,FPMUL
	exx
	jp FPDIV
; --- data span 12B8h..12F3h: data, not code ---
	db	081h,000h,000h,000h,000h,000h,08Eh,000h,000h,000h,040h,01Ch,09Bh,000h,000h,020h
	db	0BCh,03Eh,0A8h,000h,010h,0A5h,0D4h,068h,0B6h,004h,0BFh,0C9h,01Bh,00Eh,0C3h,0ACh
	db	0C5h,0EBh,078h,02Dh,0D0h,0CDh,0CEh,01Bh,0C2h,053h,0DEh,0F9h,078h,039h,03Fh,001h
	db	0EBh,02Bh,0A8h,0ADh,0C5h,01Dh,0F8h,0C9h,07Bh,0CEh,097h,040h
; --- end of data span ---

; helper: contract not yet characterised [3 caller site(s): INT_TO_REAL x2, PWRTEN x1]
; TP-RTL300: Mult10 @ 12B3h (VERIFIED-BINARY opcode-match; formerly r_12F4)
MULT10:
	ld a,l			; (* scale down: if exp = 0 then ret; set B.7; mantissa
	or a
	ret z
	set 7,b
	push bc
	push de
	ld a,h
	call SRIGHT		;    := mantissa shr 2 via two SRIGHT calls +
	call SRIGHT
	add a,h			;    carry fold (add a,h) *)
	ld h,a
	ex (sp),hl
	adc hl,de
	ex de,hl
	pop hl
	ex (sp),hl
	adc hl,bc
	ld b,h
	ld c,l
	pop hl
	jr nc, _skip1
	call RIGHT
	inc l
	scf
	ret z
_skip1:			; 1317h
	ld a,l
	add a,003h
	ld l,a
	res 7,b
	ret

	ld c,001h
	jr _exit1
	ld c,000h
_exit1:			; 1324h
	call GET_SET_PTR
_loop1:			; 1327h
	ld a,(de)
	cp (hl)
	jr nz, _loop2
	inc hl
	inc de
	djnz _loop1
	ld a,c
	xor 001h
	ld c,a
_loop2:			; 1333h
	ld hl,00040h
	add hl,sp
	ld sp,hl
	ld l,c
	ld h,000h
	jp (ix)

	ld c,001h
	jr _exit2
	ld c,000h
_exit2:			; 1343h
	call GET_SET_PTR
	dec c
	jr nz, _skip2
	ex de,hl
_skip2:			; 134Ah
	ld c,000h
_loop3:			; 134Ch
	ld a,(de)
	or (hl)
	cp (hl)
	jr nz, _loop2
	inc hl
	inc de
	djnz _loop3
	ld c,001h
	jr _loop2
; 1359h: set_union (`SETOPS` `a + b`)
SET_UNION:
	call GET_SET_PTR
_loop:			; 135Ch
	ld a,(de)
	or (hl)
	ld (hl),a
	inc hl
	inc de
	djnz _loop
L_1363:
	ex de,hl
	ld sp,hl
	jp (ix)

; 1367h: set_difference (`SETOPS` `a - b`)
SET_DIFFERENCE:
	call GET_SET_PTR
_loop:			; 136Ah
	ld a,(de)
	cpl
	and (hl)
	ld (hl),a
	inc hl
	inc de
	djnz _loop
	jr L_1363
; 1374h: set_intersection (`SETOPS` `a * b`)
SET_INTERSECTION:
	call GET_SET_PTR
_loop:			; 1377h
	ld a,(de)
	and (hl)
	ld (hl),a
	inc hl
	inc de
	djnz _loop
	jr L_1363
; helper: contract not yet characterised [5 caller site(s): PWRTEN x2, SET_UNION x1, SET_DIFFERENCE x1, SET_INTERSECTION x1]
; TP-RTL300: GetSetPtr @ 133Fh (VERIFIED-BINARY opcode-match; formerly r_1380)
GET_SET_PTR:
	pop iy			; (* frame-rebase tail: pop IY/IX; DE := SP; B := 0;
	pop ix
	ld hl,00000h
	add hl,sp
	ex de,hl
	ld hl,00020h
	ld b,l
	add hl,sp		;    HL := SP + 20h; tail-jump (IY) *)
	jp (iy)
; 1390h: set_test_result — result -> boolean in bit 0 of L (`SET`/`SETOPS`)
SET_TEST_RESULT:
	pop ix
	ld hl,00021h
	add hl,sp
	ld a,(hl)
	or a
	jr z, _skip1
	xor a
	jr _exit

_skip1:			; 139Dh
	dec hl
	ld b,(hl)
	call SET_BYTE_ADDR
	and (hl)
_exit:			; 13A3h
	ld hl,00022h
	add hl,sp
	ld sp,hl
	ld hl,00000h
	jr z, _skip2
	inc hl
_skip2:			; 13AEh
	jp (ix)

; 13B0h: assign with embedded name literal (`FIOW` `assign(f, name)`)
ASSIGN_EMBEDDED:
	ld a,0afh
	ld (000f6h),a
	pop iy
	ld hl,(000e2h)
	ld b,010h
	call STR_LIT_COPY
	xor a
	ld (de),a
	pop hl
	ld (000f0h),hl
	push iy
	ld a,h
	or a
	jr nz, _skip1
	ld a,012h
	ld (000e0h),a
	ret

_skip1:			; 13D1h
	ld a,(000f6h)
	or a
	jr z, _skip2
	call r_13F7
	jr nz, _skip2
	ld hl,(000f0h)
	ld (hl),a
	ret

_skip2:			; 13E1h
	call r_03C7
	ld hl,(000f0h)
	ld (hl),000h
	ld de,0000ch
	add hl,de
	ex de,hl
	ld hl,0005ch
	ld bc,00024h
	ldir
	ret

; helper: contract not yet characterised [1 caller site(s): ASSIGN_CURSTR x1]
r_13F7:
	ld b,006h		; (* INSTALL retry message: B := 6, HL := 1427h text;
	ld hl,01427h
_loop1:			; 13FCh
	push bc
	push hl
	ld b,003h
	ld de,(000e2h)		;    inner loop reads (00E2h)+1 skipping blanks *)
_loop2:			; 1404h
	inc de
	ld a,(de)
	cp 020h
	jr z, _loop2
_loop3:			; 140Ah
	ld a,(de)
	call UPPERCASE
	sub (hl)
	jr z, _skip
	pop hl
	pop bc
	ld de,00004h
	add hl,de
	djnz _loop1
	or a
	ret

_skip:			; 141Bh
	inc hl
	inc de
	djnz _loop3
	pop bc
	pop bc
	ld a,(de)
	cp 03ah
	ret nz
	ld a,(hl)
	ret

	ld b,e
	ld c,a
	ld c,(hl)
	pop bc
	ld d,h
	ld d,d
	ld c,l
	pop bc
	ld c,e
	ld b,d
	ld b,h
	add a,d
	ld c,h
	ld d,e
	ld d,h
	ld b,e
	ld b,c
	ld d,l
	ld e,b
	call nz,05355h		; target 5355h outside shared prefix
	ld d,d
	push bc
; 143Fh: rewrite text file (`FIOW` `rewrite(f)`)
REWRITE_TEXT:
	ld a,0afh
	ld (000f6h),a
	call CLOSE_FILE
	ld a,(000e0h)
	or a
	ret nz
	ld hl,(000f0h)
	res 5,(hl)
	ld a,(hl)
	and 00fh
	ret nz
	call FILE_OPEN
	ld a,(000e0h)
	or a
	ret nz
	ld hl,(000f0h)
	ld a,(000f6h)
	or a
	ld bc,08080h
	jr z, _skip
	ld bc,00040h
_skip:			; 146Ch
	ld (hl),c
	inc hl
	inc hl
	ld (hl),b
	ret

; reset prelude (VERIFIED-BINARY): r_149B, then DE = (00F0h)+0Ch (descriptor FCB, DOCUMENTED offset), BDOS 13h / 16h selected by (00F6h); on BDOS error sets (00E0h)=B error class. Callers: all three RESET entry points. [3 caller site(s): RESET_TEXT x1, TYPED_RESET x1, UNTYPED_RESET x1]
; TP-RTL300: FOpen @ 1430h (VERIFIED-BINARY opcode-match; formerly r_1471)
FILE_OPEN:
	call FILE_FCB_ZERO	; (* reset prelude: r_149B; DE := desc+0Ch (CP/M FCB);
	ld hl,(000f0h)
	ld de,0000ch
	add hl,de
	ex de,hl
	ld a,(000f6h)		;    BDOS SELECT DISK (C=0Fh); if (00F6h) <> 0 then
	or a
	ld bc,0020fh
	jr z, _skip
	push de
	ld c,013h		;    BDOS DELETE (C=13h, DE=FCB); then BDOS MAKE
	call 00005h		; target 0005h outside shared prefix
	pop de
	ld bc,00316h		;    (C=16h) -- fn numbers per CP/M convention *)
_skip:			; 148Fh
	push bc
	call 00005h		; target 0005h outside shared prefix
	pop bc
	inc a
	ret nz
	ld a,b
	ld (000e0h),a
	ret

; zero-fill 24 bytes at (00F0h)+18h (inside the DOCUMENTED FCB span +12..47: extent/reserved fields) via djnz loop (VERIFIED-BINARY); tail at +0Ah does the drive gate (and 0Fh / ret nz -- same idiom as the RENAME/ERASE gate) + console bit 6 handling. [1 caller site(s): RESET_TEXT x1]
FILE_FCB_ZERO:
	ld hl,(000f0h)
	ld de,00018h
	add hl,de
	ld b,018h
_loop:			; 14A4h
	ld (hl),000h
	inc hl
	djnz _loop
	ret

; 14AAh: close file (`FIOW`/`FIO` `close(f)`)
CLOSE_FILE:
	ld (000f0h),hl
	ld a,(hl)
	and 00fh
	ret nz
	bit 6,(hl)
	jr z, _skip
	ld a,01ah
	call OUT_CHAR
	call FLUSH_TEXT_BUF
	jr FILE_CLOSE

_skip:			; 14BFh
	bit 7,(hl)
	ret z
; close file (VERIFIED-BINARY): BDOS 16h with DE = (00F0h)+0Ch (FCB, DOCUMENTED offset); success clears descriptor flag byte and (00E0h)=4; failure installs default descriptor (00F0h)=00D2h and (00F2h)=old ptr. Callers TYPED_CLOSE, UNTYPED_CLOSE. [2 caller site(s): TYPED_CLOSE x1, UNTYPED_CLOSE x1]
FILE_CLOSE:
	ld hl,(000f0h)
	push hl
	ld de,0000ch
	add hl,de
	ex de,hl
	ld c,010h
	call 00005h		; target 0005h outside shared prefix
	pop hl
	inc a
	jr nz, _skip
	ld a,004h
	ld (000e0h),a
_skip:			; 14D9h
	ld (hl),000h
	ret

; 14DCh: writeln prologue (all scalar types) (`ARITH`/`BYTECHAR`)
WRITELN_PROLOGUE:
	ex (sp),hl
	ld (000f2h),hl
	ex (sp),hl
	push hl
	ld hl,000d2h
	ld (000f0h),hl
	pop hl
	ret

; 14EAh: select input file (`FIO` `readln(f, v)`)
SELECT_INPUT:
	ex (sp),hl
	ld (000f2h),hl
	ex (sp),hl
	ld (000f0h),hl
	bit 7,(hl)
	ret nz
	ld a,005h
	ld (000e0h),a
	ret

; 14FBh: select output file (`FIOW` `writeln(f, v)`)
SELECT_OUTPUT:
	ex (sp),hl
	ld (000f2h),hl
	ex (sp),hl
	ld (000f0h),hl
	bit 6,(hl)
	ret nz
	ld a,006h
	ld (000e0h),a
	ret

; 150Ch: select_input — HL = variable address (`REALIO` `readln(real)`)
INPUT_SELECT:
	ld a,0afh
	ex (sp),hl
	ld (000f2h),hl
	ex (sp),hl
	push hl
	ld hl,000d2h
	ld (000f0h),hl
	res 5,(hl)
	push af
	call r_1529
	pop af
	or a
	jr z, _skip
	call NEWLINE
_skip:			; 1527h
	pop hl
	ret

; helper: contract not yet characterised [1 caller site(s): INPUT_SELECT x1]
r_1529:
	ld b,000h
; helper: contract not yet characterised [1 caller site(s): INPUT_SELECT x1]
r_152B:
	ld hl,000e1h
	ld a,(hl)
	cp 07fh
	jr c, _skip
	ld a,07eh
_skip:			; 1535h
	ld c,a
	ld (hl),07eh
	ld hl,(000e2h)
	ld (000e4h),hl
; helper: contract not yet characterised [1 caller site(s): INPUT_SELECT x1]
r_153E:
	ld d,000h
_loop1:			; 1540h
	call r_03A4
	ld (hl),a
	ld e,001h
	cp 008h
	jr z, _loop2
	cp 07fh
	jr z, _loop2
	dec e
	cp 018h
	jr z, _loop2
	cp 01bh
	jr z, _loop2
	cp 01ah
	jr z, _skip1
	cp 00dh
	jr z, _skip3
	cp 020h
	jr c, _loop1
	ld a,c
	cp d
	jr z, _loop1
	ld a,(hl)
	inc d
	inc hl
	call CONOUT
	jr _loop1

_loop2:			; 156Fh
	dec d
	jp m,r_153E
	dec hl
	call WRITE_STRINGZ
	ex af,af'
	jr nz, _skip2
	nop
	dec e
	jr z, _loop1
	jr _loop2

_skip1:			; 1580h
	inc b
	dec b
_skip2:			; 1582h
	jr z, _loop1
	jr _exit1

_skip3:			; 1586h
	inc b
	dec b
	jr nz, _skip4
_exit1:			; 158Ah
	ld (hl),01ah
	jr _exit2

_skip4:			; 158Eh
	call NEWLINE
	ld (hl),00dh
	inc hl
	ld (hl),00ah
_exit2:			; 1596h
	inc hl
	ld (000e6h),hl
	ret

; text-file buffer refill / EOF check (VERIFIED-BINARY): descriptor ptr = (00F0h) (same cell the RENAME/ERASE gate stores); flag byte +0 bit 5 test, (00E0h) mode gate (cell set by that gate / cleared by the EXEC_ERROR stub installer), record count word +2 (sign tested, dec on reread), record buffer at +2Eh with 1Ah EOF sentinel (written+checked inline), FILE_BDOS called with C=14h. Callers INPUT_SELECT/READLN_SKIP/READ_CHAR/READ_STRING/TEXT_EOF; exact role (refill vs eof test) not yet pinned. [7 caller site(s): INPUT_SELECT x2, READLN_SKIP x2, READ_CHAR x1, READ_STRING x1, TEXT_EOF x1]
; TP-RTL300: ReadText @ 156Bh (VERIFIED-BINARY opcode-match; formerly r_159B)
READ_TEXT:
	ld hl,(000f0h)		; (* text input refill: desc := (00F0h); if (00E0h) <> 0
	ld a,(000e0h)
	or a
	jr nz, L_161D
	ld a,(hl)		;    then error-mode exit; if (desc) bit 5 (eof) then
	bit 5,a
	jr nz, L_1619
	and 00fh		;    exit; file-type nibble <> 0 -> typed path;
	jr nz, L_15DB
	inc hl
	inc hl
	ld a,(hl)		;    count := (desc+2): count >= 0 -> record already
	or a
	jp p,READ_TEXT_SEC
	ld c,014h		;    buffered (NEXT_RECORD); else C := 14h, BDOS_REC_IO *)
	push hl
	call FILE_BDOS
	pop hl
	jr z, _skip
	push hl
	ld de,0002eh
	add hl,de
	ld (hl),01ah
	pop hl
_skip:			; 15C5h
	xor a
	ld (hl),a
; helper: contract not yet characterised [1 caller site(s): INPUT_SELECT x1]
; TP-RTL300: ReadTxt2 @ 1597h (VERIFIED-BINARY opcode-match; formerly r_15C7)
READ_TEXT_SEC:
	inc (hl)		; (* NEXT_RECORD: inc (desc+2); P := desc + 2Eh + count;
	add a,02eh
	ld e,a
	ld d,000h
	add hl,de
	ld a,(hl)		;    if P^ = 1Ah (EOF sentinel) then dec (desc+2)
	cp 01ah
	jr nz, L_1610
	ld hl,(000f0h)
	inc hl
	inc hl
	dec (hl)
	jr L_1610

L_15DB:
	dec a			;    (retract); else continue per-record advance *)
	jr nz, _skip2
	ld hl,(000e4h)
	ld de,(000e6h)
	or a
	sbc hl,de
	jr c, _skip1
	ld b,0ffh
	call r_152B
_skip1:			; 15EFh
	ld hl,(000e4h)
	ld a,(hl)
	inc hl
	ld (000e4h),hl
	jr L_1610

_skip2:			; 15F9h
	dec a
	jr nz, _skip3
	call 000b3h		; target 00B3h outside shared prefix
	ld a,l
	jr L_1610

_skip3:			; 1602h
	dec a
	dec a
	jr nz, _skip4
	call 000bfh		; target 00BFh outside shared prefix
	ld a,l
	jr L_1610

_skip4:			; 160Ch
	call 000c5h		; target 00C5h outside shared prefix
	ld a,l
L_1610:
	ld hl,(000f0h)
	set 5,(hl)
	inc hl
	ld (hl),a
	dec hl
	ret

L_1619:
	inc hl
	ld a,(hl)
	dec hl
	ret

L_161D:
	ld a,01ah
	ret

; read next token from the text stream into the 30-byte work buffer at 005Dh, NUL-terminated (VERIFIED-BINARY): skips chars < 21h and the 1Ah EOF marker via READ_TEXT, stops at whitespace. Callers READ_INTEGER, READ_REAL. [2 caller site(s): READ_INTEGER x1, READ_REAL x1]
READ_TOKEN_005D:
	push hl
	ld hl,(000f0h)
	ld a,(hl)
	and 00fh
	cp 006h
	jr z, _skip3
_loop1:			; 162Bh
	call READ_TEXT
	cp 021h
	jr nc, _skip1
	cp 01ah
	jr z, _skip1
	res 5,(hl)
	jr _loop1

_skip1:			; 163Ah
	ld de,0005dh
	ld b,01eh
_loop2:			; 163Fh
	push bc
	push de
	call READ_TEXT
	pop de
	pop bc
	cp 021h
	jr c, _skip2
	res 5,(hl)
	ld (de),a
	inc de
	djnz _loop2
_skip2:			; 1650h
	xor a
	ld (de),a
_skip3:			; 1652h
	pop hl
	ret

; peek token buffer at 005Dh (VERIFIED-BINARY): Z if empty; B=1 + IX past the byte if the first char is '-' (2Dh), else B=0. Callers READ_INTEGER, READ_REAL. [2 caller site(s): READ_INTEGER x1, READ_REAL x1]
TOKEN_CHECK_SIGN:
	ld ix,0005dh
	ld a,(ix+000h)
	or a
	ret z
	ld b,000h
	cp 02dh
	ret nz
	inc b
	inc ix
	ret

; post-parse token check (VERIFIED-BINARY): if the buffer at 005Dh is empty -> iores (00E0h)=09h ('Fejl i numerisk værdi', manual App. F) + scf; +10 fetches the next token via READ_TEXT. Callers READ_INTEGER, READ_REAL. [2 caller site(s): READ_INTEGER x1, READ_REAL x1]
r_1666:
	jr c, _skip		; (* numeric-read EOF gate: at end of input (IX)^ = 0
	ld a,(ix+000h)
	or a
	ret z
_skip:			; 166Dh
	ld a,009h		;    arm iores := 09h (appendix F: numeric read error)
	ld (000e0h),a
	scf			;    and set carry (error return) *)
	ret

; 1674h: read (char) — HL = address of destination (`READBYT` `read(c)`)
READ_CHAR:
	push hl
	call READ_TEXT
	res 5,(hl)
	pop hl
	ld (hl),a
	ret

	ld a,0afh
	ld c,a
	push bc
	call READ_TOKEN_005D
	pop bc
	call TOKEN_CHECK_SIGN
	ret z
	push bc
	push hl
	call READ_INT
	pop de
	pop bc
	call r_1666
	ret c
	dec b
	call z,NEGATE_HL
	ex de,hl
	ld (hl),e
	inc c
	dec c
	jr nz, _skip
	inc hl
	ld (hl),d
_skip:			; 16A0h
	ex de,hl
	ret

; 16A2h: read_real (`REALIO` `readln(real)`)
READ_REAL:
	call READ_TOKEN_005D
	call TOKEN_CHECK_SIGN
	ret z
	push bc
	push hl
	call r_11DF
	exx
	pop hl
	pop bc
	call r_1666
	ret c
	dec b
	exx
	call z,FPNEG
	exx
	jp REAL_STORE
; 16BEh: read string; B=max length (`FIO` `readln(f, s)`)
READ_STRING:
	push hl
	ex de,hl
	ld c,000h
_loop:			; 16C2h
	push bc
	push de
	call READ_TEXT
	pop de
	pop bc
	cp 00dh
	jr z, _skip
	cp 01ah
	jr z, _skip
	res 5,(hl)
	inc c
	inc de
	ld (de),a
	djnz _loop
_skip:			; 16D8h
	pop hl
	ld (hl),c
	ret

; 16DBh: skip to end of line (`FIO` `readln`)
READLN_SKIP:
	call READ_TEXT
	cp 01ah
	jr z, _skip
	res 5,(hl)
	cp 00ah
	jr z, _skip
	cp 00dh
	jr nz, READLN_SKIP
	call READ_TEXT
	cp 00ah
	jr nz, _skip
	res 5,(hl)
_skip:			; 16F5h
	ret

; output char A to the current output file: bail when iores mode (00E0h) set; desc ptr (00F0h), type = (hl) and 0Fh: 0 => append A to the text record buffer at desc+2Eh and inc record count (+2); otherwise dispatch by type via the 00B0h jp trampolines (1 -> 00B6 CONOUT, 3 -> 00B9, 4 -> 00BC, default 00C2, 6 -> (00F6h) path; roles of 00B9/00BC/00C2 HYPOTHESIS). Callers WRITE_CHAR (ld a,l; jp here), WRITE_INTEGER, WRITE_SUFFIX, PRINT_LITERAL, CLOSE_FILE (VERIFIED-BINARY). [7 caller site(s): WRITE_INTEGER x2, WRITE_SUFFIX x2, CLOSE_FILE x1, WRITE_CHAR x1, PRINT_LITERAL x1]
OUT_CHAR:
	ld hl,(000f0h)
	ld c,a
	ld a,(000e0h)
	or a
	ret nz
	ld a,(hl)
	and 00fh
	jr nz, _skip1
	inc hl
	inc hl
	push hl
	ld a,(hl)
	add a,02eh
	ld e,a
	ld d,000h
	add hl,de
	ld (hl),c
	pop hl
	inc (hl)
	ret p
	jr FLUSH_TEXT_BUF

_skip1:			; 1714h
	cp 006h
	jr z, _skip2
	pop hl
	ld b,000h
	push bc
	push hl
	dec a
	jp z,000b6h		; target 00B6h outside shared prefix
	dec a
	dec a
	jp z,000b9h		; target 00B9h outside shared prefix
	dec a
	jp z,000bch		; target 00BCh outside shared prefix
	jp 000c2h		; target 00C2h outside shared prefix

_skip2:			; 172Dh
	ld hl,(000f6h)
	ld a,(000f8h)
	cp (hl)
	ret z
	inc (hl)
	ld e,(hl)
	ld d,000h
	add hl,de
	ld (hl),c
	ret

; flush pending text record: desc ptr (00F0h), if the count byte (desc+4) is nonzero clear it and call FILE_BDOS with C=15h; on failure set the iores cell (00E0h) := 08h (VERIFIED-BINARY shape; role name HYPOTHESIS) [1 caller site(s): CLOSE_FILE x1]
FLUSH_TEXT_BUF:
	ld hl,(000f0h)
	inc hl
	inc hl
	ld a,(hl)
	or a
	ret z
	ld (hl),000h
	ld c,015h
	call FILE_BDOS
	ret z
	ld a,008h
	ld (000e0h),a
	ret

; 1752h: write char (`BYTECHAR` `writeln(c)`)
WRITE_CHAR:
	ld a,l
	jp OUT_CHAR
; 1756h: write integer (`ARITH` after `PUSH HL; LD HL,0`)
WRITE_INTEGER:
	pop bc
	pop de
	push bc
	ld ix,(000e2h)
	bit 7,h
	jr z, _skip1
	call NEGATE_HL
	ex de,hl
	jr _skip2

_skip1:			; 1767h
	ex de,hl
	bit 7,h
	jr z, _skip2
	call NEGATE_HL
	ld (ix+000h),02dh
	inc ix
_skip2:			; 1775h
	push de
	call INT_TO_DECIMALS
L_1779:
	pop hl
	call HL_TO_A
	ld de,(000e2h)
	push ix
	pop hl
	or a
	sbc hl,de
	ld c,l
	ex de,hl
; helper: contract not yet characterised [1 caller site(s): WRITE_STRING x1]
r_1789:
	sub c
	jr c, _skip
	jr z, _skip
	ld b,a
	push hl
_loop1:			; 1790h
	ld a,020h
	push bc
	call OUT_CHAR
	pop bc
	djnz _loop1
	pop hl
_skip:			; 179Ah
	ld b,c
	inc b
_loop2:			; 179Ch
	dec b
	ret z
	ld a,(hl)
	push bc
	push hl
	call OUT_CHAR
	pop hl
	pop bc
	inc hl
	jr _loop2
; 17A9h: write real; width/precision on stack (`REAL` `writeln`)
WRITE_REAL:
	pop bc
	pop de
	exx
	pop hl
	pop de
	pop bc
	exx
	push bc
	ld ix,(000e2h)
	push de
	call r_1063
	jr L_1779
; 17BBh: write boolean (`BYTECHAR` `writeln(f)`)
WRITE_BOOLEAN:
	pop bc
	pop de
	push bc
	call HL_TO_A
	bit 0,e
	ld hl,017d1h
	ld c,004h
	jr nz, r_1789
	ld hl,017d5h
	ld c,005h
	jr r_1789
	ld d,h
	ld d,d
	ld d,l
	ld b,l
	ld b,(hl)
	ld b,c
	ld c,h
	ld d,e
	ld b,l
; 17DAh: write string variable (`writeln(s)`)
WRITE_STRING:
	call HL_TO_A
	ld hl,00002h
	add hl,sp
	ld c,(hl)
	inc hl
	call r_1789
	pop de
	ld sp,hl
	push de
	ret

; 17EAh: print embedded literal (`writeln('lit')`)
PRINT_LITERAL:
	pop hl
	ld a,(hl)
	inc hl
	or a
	jr z, L_17FC
	ld b,a
L_17F1:
	ld a,(hl)
	push bc
	push hl
	call OUT_CHAR
; helper: contract not yet characterised [1 caller site(s): REAL_EXP x1]
r_17F7:
	pop hl
	pop bc
	inc hl
	djnz L_17F1
L_17FC:
	jp (hl)
; 17FDh: shared suffix, before 01E2Ah (all scalar `writeln`)
WRITE_SUFFIX:
	ld a,00dh
	call OUT_CHAR
	ld a,00ah
	jp OUT_CHAR
	ld de,0010dh
	jr L_1819
; 180Ch: eoln — result in bit 0 of L (`EOLN1` `eoln(f)`)
EOLN:
	ld de,0000dh
	jr L_1819
	ld de,0011ah
	jr L_1819
; 1816h: text_eof — result in bit 0 of L (`EOFDBG` `eof(f)`)
TEXT_EOF:
	ld de,0001ah
L_1819:
	ld (000f0h),hl
	bit 7,(hl)
	jr z, _skip2
_loop:			; 1820h
	push de
	call READ_TEXT
	pop de
	cp e
	jr z, _skip1
	cp 01ah
	jr z, _skip1
	cp 021h
	jr nc, _skip2
	inc d
	dec d
	jr z, _skip2
	res 5,(hl)
	jr _loop

_skip1:			; 1838h
	ld hl,00001h
	ret

_skip2:			; 183Ch
	ld hl,00000h
	ret

; 1840h: typed_rewrite — HL=f, DE=record size (`TYPEDF` `rewrite(f)`)
TYPED_REWRITE:
	ld a,0afh
	ld (000f6h),a
	ld (000f4h),de
	call TYPED_CLOSE
	ld a,(000e0h)
	or a
	ret nz
	call FILE_OPEN
	ld a,(000e0h)
	or a
	ret nz
	ld hl,(000f0h)
	ld (hl),0d0h
	inc hl
	inc hl
	ld (hl),a
	ld de,00006h
	add hl,de
	ld (hl),a
	inc hl
	ld (hl),a
	ld de,00024h
	add hl,de
	ld (hl),a
	inc hl
	ld (hl),a
	ld de,0ffd6h
	add hl,de
	ld a,(000f6h)
	or a
	jr nz, _skip
	push hl
	ld bc,00004h
	xor a
	call FILE_RW
	pop hl
	inc hl
	inc hl
	ld c,(hl)
	inc hl
	ld b,(hl)
	ld hl,(000f4h)
	or a
	sbc hl,bc
	ret z
	ld a,001h
	ld (000e0h),a
	ret

_skip:			; 1894h
	push hl
	xor a
	ld (hl),a
	inc hl
	ld (hl),a
	inc hl
	ld de,(000f4h)
	ld (hl),e
	inc hl
	ld (hl),d
	pop hl
	ld bc,00004h
	ld a,003h
	jp FILE_RW
; 18AAh: typed_close — HL=f (`TYPEDF` `close(f)`)
TYPED_CLOSE:
	ld (000f0h),hl
	ld a,(hl)
	and 0c0h
	ret z
	call TYPED_WRITE_RECORD
	ld hl,(000f0h)
	ld de,0002dh
	add hl,de
	xor a
	ld (hl),a
	inc hl
	ld (hl),a
	ld de,0ffd4h
	add hl,de
	ld (hl),a
	inc hl
	inc hl
	ld bc,00004h
	ld a,001h
	call FILE_RW
	call TYPED_WRITE_RECORD
	jp FILE_CLOSE
; 18D4h: typed_select — HL=f, before element read/write (`TYPEDF` `read`/`write`)
TYPED_SELECT:
	ex (sp),hl
	ld (000f2h),hl
	ex (sp),hl
	ld (000f0h),hl
	ld a,(hl)
	and 0c0h
	ret nz
; (00E0h) := 0Fh: arm iores code before BLOCKREAD BDOS op (VERIFIED-BINARY; appendix F numbering HYPOTHESIS) [1 caller site(s): BLOCKREAD x1]
IORES_SET_0F:
	ld a,00fh		; (* arm iores: (00E0h) := 0Fh before block-read op *)
	ld (000e0h),a
	ret

; 18E6h: typed_read_int — HL=addr of destination (`TYPEDF` `read(f, x)`)
TYPED_READ_INT:
	ld a,(000e0h)
	or a
	ret nz
	push hl
	call UNPACK_DESC
	ex de,hl
	or a
	sbc hl,de
	pop hl
	jr nc, L_1906
	xor a
	call FILE_RW
L_18FA:
	ld hl,(000f0h)
	ld de,00008h
	add hl,de
	inc (hl)
	ret nz
	inc hl
	inc (hl)
	ret

L_1906:
	ld a,00ch
	ld (000e0h),a
	ret

; 190Ch: typed_write_int — HL=addr of source (`TYPEDF` `write(f, x)`)
TYPED_WRITE_INT:
	ld a,(000e0h)
	or a
	ret nz
	push hl
	call UNPACK_DESC
	or a
	sbc hl,de
	ld a,001h
	jr nz, _skip2
	ld hl,(000f0h)
	ld de,00004h
	add hl,de
	inc (hl)
	jr nz, _skip1
	inc hl
	inc (hl)
	jr z, _skip3
_skip1:			; 192Ah
	ld a,003h
_skip2:			; 192Ch
	pop hl
	call FILE_RW
	jr L_18FA

_skip3:			; 1932h
	pop hl
	ld a,00bh
	ld (000e0h),a
	ret

; typed-write buffer state (VERIFIED-BINARY, partial decode): (00F7h)=A mode byte (bit0/bit1 tested), descriptor bit 4 = pending buffered record (res on entry), record word at desc+2 checked nonzero, B/C zero tests gate a tail path. Callers TYPED_RESET x2/CLOSE/READ_INT/WRITE_INT. [5 caller site(s): TYPED_RESET x2, TYPED_CLOSE x1, TYPED_READ_INT x1, TYPED_WRITE_INT x1]
; TP-RTL300: FileRW @ 1909h (VERIFIED-BINARY opcode-match; formerly r_1939)
FILE_RW:
	ld (000f7h),a		; (* SET_DESC_MODE: (00F7h) := A (typed mode byte) *)
	ex de,hl
; helper: contract not yet characterised [1 caller site(s): TYPED_WRITE_INT x1]
; TP-RTL300: FileRW1 @ 190Dh (VERIFIED-BINARY opcode-match; formerly r_193D)
FILE_RW_LOOP:
	ld hl,(000f0h)		; (* desc := (00F0h); if desc bit 4 (flush pending)
	bit 4,(hl)
	jr z, r_1973
	res 4,(hl)		;    then clear it; if mode bit 0 and count (desc+2)
	ld a,(000f7h)
	bit 0,a
	jr z, _skip
	inc hl
	inc hl
	ld a,(hl)		;    = 0 then first-record special path *)
	dec hl
	dec hl
	or a
	jr nz, _skip
	ld a,(000f7h)
	bit 1,a
	jr nz, r_1973
	ld a,b
	or a
	jr nz, r_1973
	ld a,c
	or a
	jp m,r_1973
_skip:			; 1965h
	push bc
	push de
	ld c,021h
	call FILE_BDOS
	pop de
	pop bc
	jr nz, L_19C1
	ld hl,(000f0h)
; helper: contract not yet characterised [1 caller site(s): TYPED_WRITE_INT x1]
r_1973:
	ld a,(000f7h)		; (* if mode bit 0 then set desc bit 5 (eof pending);
	bit 0,a
	jr z, _skip
	set 5,(hl)
_skip:			; 197Ch
	inc hl
	inc hl
	ld a,(hl)		;    P := desc + 2Eh + count; PAD_IF_MODE; then copy *)
	add a,02eh
	push de
	ld e,a
	ld d,000h
	add hl,de
	pop de
	sub 02eh
	call r_19CA
; helper: contract not yet characterised [1 caller site(s): TYPED_WRITE_INT x1]
; TP-RTL300: FileRW5 @ 195Ch (VERIFIED-BINARY opcode-match; formerly r_198C)
FILE_RW_COPY:
	ldi			; (* LDI record-copy: continue while LDI pair counter
	jp po,FILE_RW_NEXT
	inc a			;    <> 0; cross 80h pages via A page counter *)
	jp p,FILE_RW_COPY
	dec a
; helper: contract not yet characterised [1 caller site(s): TYPED_WRITE_INT x1]
; TP-RTL300: FileRW6 @ 1966h (VERIFIED-BINARY opcode-match; formerly r_1996)
FILE_RW_NEXT:
	inc a			; (* RECORD_COUNT_BUMP: (desc+2) := (A+1) and 7Fh;
	call r_19CA
	ld hl,(000f0h)
	inc hl
	inc hl
	and 07fh		;    on wrap to 0 -> flush via local 19DEh (sets
	ld (hl),a
	jr nz, _skip
	push bc
	push de
	push hl
	call TYPED_WRITE_RECORD
	pop hl
	pop de
	pop bc
; mid-instruction entry (raw bytes, see converter note)
	db	020h,015h
	push de
	ld de,0002bh
	add hl,de
	pop de
	inc (hl)
	jr nz, _skip
	inc hl
	inc (hl)
_skip:			; 19BAh
	ld a,b
	or c
	jp nz,FILE_RW_LOOP
	ex de,hl
	ret

L_19C1:
	ld a,00ch
	ld bc,00d3eh
	ld (000e0h),a
	ret

; (00F7h) bit0 set -> return with DE as passed; else install (00F0h)=HL and retry r_19DE until Z (VERIFIED-BINARY). Callers TYPED_WRITE_INT x2. [2 caller site(s): TYPED_WRITE_INT x2]
r_19CA:
	push af			; (* PAD_IF_MODE: save A; if (00F7h) bit 0 then
	ld a,(000f7h)
	bit 0,a
	jr z, _skip
	ex de,hl		;    swap DE/HL (pad pointer adjust) *)
_skip:			; 19D3h
	pop af
	ret

; 19D5h: flush (typed file) (`FLUSH1` `flush(f)`)
FLUSH:
	ld (000f0h),hl
	call TYPED_WRITE_RECORD
	ret z
; mid-instruction entry (raw bytes, see converter note)
	db	018h,0E6h
; flush pending typed record (VERIFIED-BINARY): set descriptor bit 4, return if bit 5 clear, BDOS 1Ah (random write) with desc+30h then FCB at desc+0Ch (DOCUMENTED offset). Callers TYPED_CLOSE x2, TYPED_WRITE_INT, FLUSH, SEEK_TYPED. [5 caller site(s): TYPED_CLOSE x2, TYPED_WRITE_INT x1, FLUSH x1, SEEK_TYPED x1]
TYPED_WRITE_RECORD:
	ld c,022h
	ld hl,(000f0h)
	set 4,(hl)		;    desc bit 4 + BDOS fn 22h = WRITE RANDOM) *)
	bit 5,(hl)
	ret z
	res 5,(hl)
; helper: contract not yet characterised [3 caller site(s): INPUT_SELECT x1, READLN_SKIP x1, TYPED_WRITE_INT x1]
; TP-RTL300: FBDOS @ 19BAh (VERIFIED-BINARY opcode-match; formerly r_19EA)
FILE_BDOS:
	ld hl,(000f0h)		; (* BDOS_REC_IO: desc := (00F0h); DE := desc+30h;
	push hl
	push bc
	ld de,00030h
	add hl,de
	ex de,hl
	ld c,01ah		;    BDOS call with C := 1Ah; then DE := desc+0Ch
	call 00005h		; target 0005h outside shared prefix
	pop bc
	pop hl
	ld de,0000ch		;    (FCB) and a 2nd BDOS call with the caller's C *)
	add hl,de
	ex de,hl
	call 00005h		; target 0005h outside shared prefix
	or a
	ret

; 1A05h: seek — f address on stack, element index in HL (`FILEOPS` `seek(f, 1)`)
SEEK_TYPED:
	pop bc
	pop de
	ld (000f0h),de
	push bc
	push hl
	call UNPACK_DESC
	pop de
	or a
	sbc hl,de
	jr c, IORES_SET_0E
	ld hl,(000f0h)
	ld bc,00006h
	add hl,bc
	ld c,(hl)
	inc hl
	ld b,(hl)
	inc hl
	ld (hl),e
	inc hl
	ld (hl),d
	call MULT32
	ld bc,00004h
	add hl,bc
	jr nc, _skip
	inc de
_skip:			; 1A2Eh
	ld a,l
	and 07fh
	add hl,hl
	ex de,hl
	adc hl,hl
	ex de,hl
	ld d,e
	ld e,h
	ld hl,(000f0h)
	inc hl
	inc hl
	ld (hl),a
	ld bc,0002bh
	add hl,bc
	ld c,(hl)
	inc hl
	ld b,(hl)
	ex de,hl
	or a
	sbc hl,bc
	add hl,bc
	ret z
	push de
	push hl
	call TYPED_WRITE_RECORD
	pop de
	pop hl
	ld (hl),d
	dec hl
	ld (hl),e
	ret

; (00E0h) := 0Eh before SEEK_UNTYPED BDOS op (VERIFIED-BINARY) [1 caller site(s): SEEK_UNTYPED x1]
IORES_SET_0E:
	ld a,00eh		; (* arm iores: (00E0h) := 0Eh before seek op *)
	ld (000e0h),a
	ret

; helper: contract not yet characterised [1 caller site(s): SEEK_TYPED x1]
; TP-RTL300: Mult32 @ 1A2Ch (VERIFIED-BINARY opcode-match; formerly r_1A5C)
MULT32:
	push de			; (* save DE into shadow HL (push/exx/pop/exx);
	exx
	pop hl
	exx
	ld hl,00000h
	ld d,h
	ld e,l
	ld a,010h		;    HL := DE := 0; A := 10h; then hl/adc-hl doubling
_loop:			; 1A67h
	add hl,hl		;    chain (block*128 scale, HYPOTHESIS) *)
	ex de,hl
	adc hl,hl
	ex de,hl
	exx
	add hl,hl
	exx
	jr nc, _skip
	add hl,bc
	jr nc, _skip
	inc de
_skip:			; 1A75h
	dec a
	jr nz, _loop
	ret

; 1A79h: eof — HL=f, result in bit 0 of L (`TYPEDF` `eof(f)`)
EOF_TYPED:
	call FILE_LENGTH
	or a
	sbc hl,de
	ld hl,00000h
	ret nz
	inc hl
	ret

	call FILE_LENGTH
	ex de,hl
	ret

; unpack descriptor words: HL=(desc+4), BC=(desc+6), DE=(desc+8) (incl. DOCUMENTED record-no field +8/+9) (VERIFIED-BINARY). Tail +16 sets (00F6h)=0AFh, r_1AE0, then FILE_OPEN reset + flag (desc)=0C0h (open). Callers TYPED_READ/WRITE_INT, SEEK_TYPED/UNTYPED. [4 caller site(s): TYPED_READ_INT x1, TYPED_WRITE_INT x1, SEEK_TYPED x1, SEEK_UNTYPED x1]
UNPACK_DESC:
	ld hl,(000f0h)		; (* desc := (00F0h); unpack words: DE := (desc+4..5)
; 1A8Dh: length (file) — HL = f, result in HL (`FILEOPS` `length(f)`)
FILE_LENGTH:
	ld de,00004h
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	push de			;    (pushed), BC := (desc+6..7), DE := (desc+8..9) *)
	ld c,(hl)
	inc hl
	ld b,(hl)
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	pop hl
	ret

; 1A9Fh: rewrite (untyped file) (`BLKWRT` `rewrite(f)` (untyped))
REWRITE_UNTYPED:
	ld a,0afh
	ld (000f6h),a
	call UNTYPED_CLOSE
	ld a,(000e0h)
	or a
	ret nz
	call FILE_OPEN
	ld a,(000e0h)
	or a
	ret nz
	ld hl,(000f0h)
	ld (hl),0c0h
	push hl
	ld de,0000ch
	add hl,de
	ex de,hl
	ld c,023h
	call 00005h		; target 0005h outside shared prefix
	pop hl
	ld de,0002dh
	add hl,de
	xor a
	ld c,(hl)
	ld (hl),a
	inc hl
	ld b,(hl)
	ld (hl),a
	ld de,0ffd6h
	add hl,de
	ld (hl),c
	inc hl
	ld (hl),b
	inc hl
	ld (hl),080h
	inc hl
	ld (hl),a
	inc hl
	ld (hl),a
	inc hl
	ld (hl),a
	ret

; 1AE0h: untyped_close (`HEXDUMP` `close` (untyped `FILE`))
UNTYPED_CLOSE:
	ld (000f0h),hl
	ld a,(hl)
	and 0c0h
	ret z
	jp FILE_CLOSE
; 1AEAh: blockwrite (untyped file) (`BLKWRT` `blockwrite(f, buf, 4, n)`)
BLOCKWRITE:
	ld a,022h
	jr L_1AF0
; 1AEEh: blockread — count and result address on stack (`HEXDUMP` `blockread(f, buf, 1, n)`)
BLOCKREAD:
	ld a,021h
L_1AF0:
	ld (000f7h),a
	ld (000f4h),hl
	xor a
	ld (hl),a
	inc hl
	ld (hl),a
	pop ix
	pop bc
	pop de
	pop hl
	push ix
	ld (000f0h),hl
	ld a,(hl)
	and 0c0h
	jp z,IORES_SET_0F
_loop:			; 1B0Ah
	ld a,b
	or c
	jr z, _skip3
	push bc
	push de
	ld c,01ah
	call 00005h		; target 0005h outside shared prefix
	ld hl,(000f0h)
	ld de,0000ch
	add hl,de
	ex de,hl
	ld a,(000f7h)
	ld c,a
	call 00005h		; target 0005h outside shared prefix
	pop de
	pop bc
	or a
	jr nz, _skip3
	push de
	ld hl,(000f0h)
	ld de,0002dh
	add hl,de
	inc (hl)
	jr nz, _skip1
	inc hl
	inc (hl)
_skip1:			; 1B36h
	pop de
	ld hl,00080h
	add hl,de
	ex de,hl
	ld hl,(000f4h)
	inc (hl)
	jr nz, _skip2
	inc hl
	inc (hl)
_skip2:			; 1B44h
	dec bc
	jr _loop

_skip3:			; 1B47h
	ld hl,(000f0h)
	ld de,0002dh
	add hl,de
	ld c,(hl)
	inc hl
	ld b,(hl)
	ld de,0ffdah
	add hl,de
	ld (hl),c
	inc hl
	ld (hl),b
	ld de,0fffch
	add hl,de
	ld d,(hl)
	dec hl
	ld e,(hl)
	ex de,hl
	or a
	sbc hl,bc
	ret nc
	ex de,hl
	ld (hl),c
	inc hl
	ld (hl),b
	ret

; 1B69h: seek (untyped file) — f address on stack, element index in HL (`UNTSEEK` `seek(f, 1)`)
SEEK_UNTYPED:
	pop bc
	pop de
	ld (000f0h),de
	push bc
	push hl
	call UNPACK_DESC
	pop de
	or a
	sbc hl,de
	jp c,IORES_SET_0E
	ld hl,(000f0h)
	ld bc,00008h
	add hl,bc
	ld (hl),e
	inc hl
	ld (hl),d
	ld bc,00024h
	add hl,bc
	ld (hl),e
	inc hl
	ld (hl),d
	ret

; 1B8Dh: erase — HL = f (`FILEOPS` `erase(f)`)
ERASE:
	call HL_TO_FPOINTER
	ret nz
	ld de,0000ch
	add hl,de
	ex de,hl
	ld c,013h
	call 00005h		; target 0005h outside shared prefix
	inc a
	ret nz
	jr L_1BDE
; 1B9Fh: rename — f address on stack, name embedded (`REN1` `rename(f, 'fl2.txt')`)
RENAME:
	pop iy
	ld hl,(000e2h)
	ld b,010h
	call STR_LIT_COPY
	xor a
	ld (de),a
	pop hl
	push iy
	call HL_TO_FPOINTER
	ret nz
	push hl
	call r_03C7
	pop hl
	push hl
	ld de,0001ch
	add hl,de
	ex de,hl
	ld hl,0005ch
	ld bc,0000ch
	ldir
	pop hl
	ld de,0000ch
	add hl,de
	push hl
	ex de,hl
	ld c,017h
	call 00005h		; target 0005h outside shared prefix
	pop de
	inc a
	jr z, L_1BDE
	ld hl,0005ch
	ld bc,00024h
	ldir
	ret

L_1BDE:
	ld a,002h
_loop1:			; 1BE0h
	ld (000e0h),a
	ret

	ld a,0afh
	ld (000f6h),a
	call HL_TO_FPOINTER
	ret nz
	ld a,(000e8h)
	or a
	ld a,011h
	jr z, _loop1
	ld hl,(000f0h)
	ld de,0000ch
	add hl,de
	ld de,0005ch
	ld bc,00024h
	ldir
	ld de,0005ch
	ld c,00fh
	call 00005h		; target 0005h outside shared prefix
	inc a
	jr z, L_1BDE
	ld hl,01c2dh
	ld de,000b0h
	ld bc,00019h
	ldir
	ld de,00100h
	ld a,(000f6h)
	or a
	jr nz, _skip
	ld de,(00101h)
_skip:			; 1C27h
	ld sp,00100h
	jp 000b0h		; SYM: KEYPRESS (not on a walk boundary)

_loop2:			; 1C2Dh
	push de
	ld c,01ah
	call 00005h		; target 0005h outside shared prefix
	ld de,0005ch
	ld c,014h
	call 00005h		; target 0005h outside shared prefix
	pop de
	ld hl,00080h
	add hl,de
	ex de,hl
	or a
	jr z, _loop2
	jr L_1C7D
; RENAME/ERASE shared gate (VERIFIED-BINARY): (00F0h)= HL; return if (HL)&0Fh==0 else (00E0h)=10h. Ends at OVERLAY_LOAD@1C53. FCB-drive-byte role: HYPOTHESIS. [3 caller site(s): RENAME x2, ERASE x1]
; TP-RTL300: HLToFPointer @ 1C4Ch (VERIFIED-BINARY opcode-match; formerly r_1C46)
HL_TO_FPOINTER:
	ld (000f0h),hl		; (* (00F0h) := HL (descriptor); if file-type nibble
	ld a,(hl)
	and 00fh
	ret z
	ld a,010h		;    <> 0 then arm iores: (00E0h) := 10h *)
	ld (000e0h),a
	ret

; 1C53h: overlay_load — HL=overlay index, DE=file number; builds BDOS FCB at FC5Ch (`OVL` overlay call (via `01F1Eh` trampoline))
OVERLAY_LOAD:
	ld (000f4h),hl
	ld (000f6h),de
	ex de,hl
	pop hl
	ld (000f0h),hl
	ld c,(hl)
	ld (hl),e
	inc hl
	ld b,(hl)
	ld (hl),d
	ex de,hl
	or a
	sbc hl,bc
	jr z, L_1CC4
	ex de,hl
	inc hl
	ld de,0005ch
	ld a,(000ech)
	ld (de),a
	inc de
	ld bc,0000bh
	ldir
	ld b,018h
	xor a
L_1C7C:
	ld (de),a
L_1C7D:
	inc de
	djnz L_1C7C
	push hl
	ld de,0005ch
	ld c,00fh
	call 00005h		; target 0005h outside shared prefix
	pop de
	inc a
	jr z, L_1CCC
	ld hl,(000f4h)
	ld (0007dh),hl
	ld bc,(000f6h)
_loop:			; 1C97h
	push bc
	push de
	ld c,01ah
	call 00005h		; target 0005h outside shared prefix
	ld de,0005ch
	ld c,021h
	call 00005h		; target 0005h outside shared prefix
	pop de
	pop bc
	or a
	jr nz, L_1CCC
	ld hl,(0007dh)
	inc hl
	ld (0007dh),hl
	ld hl,00080h
	add hl,de
	ex de,hl
	dec bc
	ld a,b
	or c
	jr nz, _loop
	ld de,0005ch
	ld c,010h
	call 00005h		; target 0005h outside shared prefix
L_1CC4:
	ld hl,(000f0h)
	ld de,0000dh
	add hl,de
	jp (hl)

L_1CCC:
	ld ix,(000f0h)
	ld a,00bh		; EXECUTION ERROR 0B: overlay file not found (manual appendix G)
	jp EXEC_ERROR
; 1CD5h: ovdrive (drive in HL) (`OVD1` `ovdrive(1)`)
OVDRIVE:
	call HL_TO_A
	cp 011h
	ret nc
	ld (000ech),a
	ret

; 1CDFh: heap_alloc — HL=addr of pointer var, DE=byte count (`PTR`/`ALLOC` `new`/`allocate`)
HEAP_ALLOC:
	push hl
	ld hl,(000d4h)
	push hl
	add hl,de
	ld (000d4h),hl
	ld de,(000d6h)
	or a
	sbc hl,de
	pop de
	pop hl
	jr nc, RAISE_HEAP_STACK
L_1CF3:
	ld (hl),e
	inc hl
	ld (hl),d
	ret

; ld a,0Ah; jp EXEC_ERROR_PC (appendix G 0A, heap/stack collision; VERIFIED-BINARY) [1 caller site(s): SAVE_WORK_AREA x1]
RAISE_HEAP_STACK:
	ld a,00ah		; EXECUTION ERROR 0A: heap/stack collision (new/recursion, {$K+}) (manual appendix G)
	jp EXEC_ERROR_PC
; 1CFCh: save heap pointer (`PTR` `mark(m)`)
SAVE_HEAP:
	ld de,(000d4h)
	jr L_1CF3
; 1D02h: restore heap pointer (`PTR` `release(m)`)
RESTORE_HEAP:
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld (000d4h),de
	ret

; 1D0Ah: memavail — free bytes in HL (signed) (`CROSSREF` `freemem`)
MEMAVAIL:
	ld hl,00000h
	add hl,sp
	ld de,(000d6h)
	or a
	sbc hl,de
	add hl,de
	jr c, _skip
	ex de,hl
_skip:			; 1D19h
	ld de,(000d4h)
	or a
	sbc hl,de
	ret

; 1D21h: str_real — width 18, precision 0FFFFh on stack (`STRCONV` `str`)
STR_REAL:
	ld a,0afh
	ld c,a
	ld (000f6h),hl
	xor a
	ld (hl),a
	ld (000e0h),a
	ld a,b
	ld (000f8h),a
	ld hl,(000f0h)
	ld (000fbh),hl
	ld hl,01daah
	ld (000f0h),hl
	pop hl
	ld (000f2h),hl
	pop hl
	inc c
	dec c
	jr nz, _skip
	call WRITE_INTEGER
	jr L_1D4D

_skip:			; 1D4Ah
	call WRITE_REAL
L_1D4D:
	ld hl,(000fbh)
	ld (000f0h),hl
	ld hl,(000f2h)
	jp (hl)
; 1D57h: val_real (`VALREAL` `val` (real target))
VAL_REAL:
	ld a,0afh
	ld (000fah),a
	ld (000f6h),hl
	ld hl,(000f0h)
	ld (000fbh),hl
	ld hl,01daah
	ld (000f0h),hl
	pop hl
	ld (000f2h),hl
	pop hl
	ld (000f8h),hl
	ld hl,0005ch
	ld b,01eh
	call STR_LIT_COPY
	xor a
	ld (de),a
	ld hl,(000f8h)
	ld a,(000fah)
	or a
	jr nz, _skip1
	call 0167eh		; SYM: READ_INTEGER (not on a walk boundary)
	jr _exit

_skip1:			; 1D8Bh
	call READ_REAL
_exit:			; 1D8Eh
	ld hl,000e0h
	ld a,(hl)
	ld (hl),000h
	or a
	ld h,a
	ld l,a
	jr z, _skip2
	push ix
	pop hl
	ld de,0005ch
	sbc hl,de
_skip2:			; 1DA1h
	ex de,hl
	ld hl,(000f6h)
	ld (hl),e
	inc hl
	ld (hl),d
	jr L_1D4D
	add a,000h
; 1DACh: randomize (no arguments) (`MISC1` `randomize`)
RANDOMIZE:
	ld a,r
	ld (000dbh),a
	ret

; 1DB2h: fill — dest address and length on stack, data char in HL (`FILLT` `fill(s, 5, 'X')`)
FILL_DEST:
	ex de,hl
	pop ix
	pop bc
	pop hl
	ld a,b
	or c
	jr z, L_1DC6
	ld (hl),e
	dec bc
	ld a,b
	or c
	jr z, L_1DC6
	ld d,h
	ld e,l
	inc de
L_1DC4:
	ldir
L_1DC6:
	jp (ix)

; 1DC8h: move — dest and source addresses on stack, length in HL (`MISC1` `move`)
MOVE:
	ld b,h
	ld c,l
	pop ix
	pop de
	pop hl
	ld a,b
	or c
	jr z, L_1DC6
	sbc hl,de
	add hl,de
	jr nc, L_1DC4
	dec bc
	add hl,bc
	ex de,hl
	add hl,bc
	ex de,hl
	inc bc
	lddr
	jp (ix)

; 1DE1h: gotoxy (x, y in HL on stack) (`CRT1` `gotoxy(10, 5)`)
GOTOXY:
	pop bc
	pop de
	push bc
	call HL_TO_A
	ret c
	ld b,a
	ex de,hl
	call HL_TO_A
	ret c
	ld e,a
	ld d,b
	jp r_049F
; 1DF3h: bios_call — jump-table dispatch from (0001h), function number in DE (`BIOSIO` `bios`/`biosb`)
BIOS_CALL:
	ld hl,(00001h)
	add hl,de
	add hl,de
	add hl,de
	jp (hl)
; 1DFAh: iores — error code in HL (0 = ok) (`IORES` `iores`)
IORES:
	ld hl,000e0h
	ld a,(hl)
	ld (hl),000h
	ld l,a
	ld h,000h
	ret

	call DRIVER_CONSTAT
	ld a,h
	or l
	ret z
	ld a,(000efh)
	push af
	xor a
	ld (000efh),a
	call DRIVER_CONIN
	pop af
	ld (000efh),a
	ld a,l
	cp 003h
	ret nz
	pop ix
	jr L_1E25
; helper: contract not yet characterised [1 caller site(s): KEYPRESS x1]
r_1E21:
	ld ix,(000f2h)		; (* KEYPRESS helper: IX := (00F2h) key-buffer pointer;
L_1E25:
	ld de,00001h		;    DE := 1 *)
	jr L_1E3B
; 1E2Ah: shared suffix (newline?) (all scalar `writeln`)
IORES_CHECK:
	ld a,(000e0h)
	or a
	ret z
	pop ix
	ld e,a
	ld d,001h
	jr L_1E3B
; runtime error raise WITH PC report (VERIFIED-BINARY, manual App. G): A=nn (observed 03 FP overflow, 07 bad trunc/round, 08 index, 09 scalar subrange, 0A heap/stak); pop ix = caller PC -> (00DEh) = IX-(00DCh)+15h = the AT PC= value. [10 caller site(s): REAL_LN x2, ARR_RANGE_CHECK x1, VAL_RANGE_CHECK x1, REAL_ADD x1, REAL_DIV x1, REAL_SQRT x1, REAL_EXP x1, REAL_TRUNC x1, HEAP_ALLOC x1]
EXEC_ERROR_PC:
	pop ix
; runtime error raise, no-PC variant (VERIFIED-BINARY, manual App. G): A=nn (observed 01 streng-overflow, 02 ulovlig strengposition, 0B overlay ikke fundet). [3 caller site(s): STR_CONCAT x1, CHAR_TO_STRING x1, OVERLAY_LOAD x1]
EXEC_ERROR:
	ld e,a
	ld d,002h
L_1E3B:
	push de
	call INSTALL_LOW_STUBS
	pop de
	xor a
	ld (000efh),a
	ld hl,(000deh)
	ld a,h
	or l
	push ix
	pop hl
	ld bc,(000dch)
	sbc hl,bc
	ld bc,00015h
	add hl,bc
	ld (000deh),hl
	or a
	jr nz, _skip1
	push de
	push de
	push hl
	call 000e9h		; target 00E9h outside shared prefix
	pop de
_skip1:			; 1E63h
	ld a,d
	or a
	jr nz, _skip2
	call WRITE_STRINGZ
	ld e,(hl)
	ld b,e
	dec c
	ld a,(bc)
; --- data span 1E6Eh..1E7Ch: data, not code ---
	db	055h,053h,045h,052h,020h,049h,04Eh,054h,045h,052h,052h,055h,050h,054h,000h
; --- end of data span ---

	jr _exit2

_skip2:			; 1E7Fh
	dec a
	jr nz, _skip3
	call WRITE_STRINGZ
; --- data span 1E85h..1E88h: data, not code ---
	db	049h,02Fh,04Fh,000h
; --- end of data span ---

	jr _exit1

_skip3:			; 1E8Bh
	call WRITE_STRINGZ
; --- data span 1E8Eh..1E97h: data, not code ---
	db	045h,058h,045h,043h,055h,054h,049h,04Fh,04Eh,000h
; --- end of data span ---

_exit1:			; 1E98h
	call WRITE_STRINGZ
; mid-instruction entry (raw bytes, see converter note)
	db	020h,045h
	ld d,d
	ld d,d
	ld c,a
	ld d,d
	jr nz, _skip4
_skip4:			; 1EA3h
	ld a,e
	call HEX_BYTE
_exit2:			; 1EA7h
	call WRITE_STRINGZ
; mid-instruction entry (raw bytes, see converter note)
	db	020h,041h
; --- data span 1EACh..1EB1h: data, not code ---
	db	054h,020h,050h,043h,03Dh,000h
; --- end of data span ---

	ld hl,(000deh)
	call HEX_WORD
	jr L_1ED1
; helper: contract not yet characterised [1 caller site(s): ENTRY_INIT2 x1]
r_1EBA:
	call WRITE_STRINGZ	; (* startup banner: WRITE_STRINGZ with the string
; --- data span 1EBDh..1ED0h: data, not code ---
	db	049h,04Eh,053h,055h,046h,046h,049h,043h,049h,045h,04Eh,054h,020h,04Dh,045h,04Dh
	db	04Fh,052h,059h,000h
; --- end of data span ---

L_1ED1:
	call WRITE_STRINGZ
	dec c
	ld a,(bc)
; --- data span 1ED6h..1EEAh: data, not code ---
	db	050h,072h,06Fh,067h,072h,061h,06Dh,020h,074h,065h,072h,06Dh,069h,06Eh,061h,074h
	db	065h,064h,00Dh,00Ah,000h
; --- end of data span ---

; 1EEBh: exit (entry stub (JP))
EXIT_STUB:
	ld hl,(001e6h)
	ld a,h
	or l
	call nz,JP_HL
	ld a,(000e8h)
	or a
	jp z,0288fh		; target 288Fh outside shared prefix
	jp BDOS
	pop hl
	pop de
	pop de
	jp (hl)
; helper: contract not yet characterised [1 caller site(s): KEYPRESS x1]
r_1F01:
	ld sp,00100h		; (* REINIT_PROGRAM: SP := 0100h; HL/BC := memory bounds
	ld hl,0fc80h		;    (0FC80h/0FF00h here; vary per program); then
	ld bc,0ff00h
	call ENTRY_INIT1	;    ENTRY_INIT1 -- full relaunch (HYPOTHESIS name) *)
; 1F0Dh: shared opcode byte of the patched entry (operands patched per program)
	db	021h
