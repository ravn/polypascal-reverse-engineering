;
; ppmath48.asm -- PolyPascal-80 V3.10 floating-point core, memory
; span 0A49h..0C38h (496 B), extracted from the vendor runtime prefix
; (work/program.com) and kept as the canonical source for that region.
; tools/disasm_to_pasmo.py emits `INCLUDE "ppmath48.asm"` here and
; nothing else between 0A49h and 0C38h: THIS file must keep producing
; exactly those bytes (pasmo gate: cmp vs work/program.com, 7694 B).
;
; Provenance: the core is Anders Hejlsberg's Math48 (Blue Label
; Software 1980), instruction-for-instruction except vendor glue
; (exx-based operand passing, exponent-first memory format, no
; EQUAL/SHIFTAC/TESTAC). Full mapping and evidence:
; analysis/math48-mapping.md. Sources: pasta80 rtl/math48.asm/.txt
; (archive_cache/pasta80/, sha256 in PROVENANCE.md) -- kept here in
; Math48 layout order; this file uses the VENDOR memory order.
; Adaptations vs that listing are minimal: instruction sequences are
; the vendor's, routine/internal label names and comments come from
; the Math48 mapping (batch 36/37 of analysis/runtime-naming-plan.md).
;
; Register model (manual 23.1.2 / patterns.md P4): L = exponent (bias
; 80h, 0 = value zero), mantissa (B|80h).CDE.H in main bank, second
; operand in ALT bank via exx, B.7 = sign, H = guard bit.
;
; Math48 FPSUB head (VERIFIED-BINARY seq-match): exx/bit 7,b/exx/jp nz,SUB1 -- negative operand goes the negate path, else falls through into ADD1. Callers ARCTAN x5/LN x3/SIN/ADD/SQRT/ROUND. Earlier name REAL_ADD_WORK (owner b35). [13 caller site(s): REAL_ARCTAN x5, REAL_LN x3, REAL_SIN x2, REAL_ADD x1, REAL_SQRT x1, REAL_ROUND x1]
FPSUB:
	exx			; (* if SHADOW sign (B.7) set then negate via
	bit 7,b
	exx
	jp nz,SUB1		;    normalise path (0AC4h); else test shadow exponent *)
; Math48 FPADD body ADD1..ADD10 (VERIFIED-BINARY seq-match): shadow-zero tests, sign save + force, exponent-diff alignment loop (call SRIGHT), add or subtract branch via ADDAC/SUBAC with CMPAC, renormalise loop (SLEFT), zero underflow, sign from saved flags; falls through to POP_REAL_SHADOW (= ADD10). Earlier name r_0A50. [2 caller site(s): REAL_DIV x2]
ADD1:
	exx			; (* SHADOW exponent zero-test: ret z when the second
	ld a,l
	or a
	exx
	ret z
	exx
	push bc			;    operand is zero; else push-compare block *)
	push de
	push hl
	exx
	ld a,l
	or a
	jr nz, _skip1
	exx
	res 7,b
	jr POP_REAL_SHADOW

_skip1:			; 0A63h
	push bc
	set 7,b
	xor a
	ex af,af'
	exx
	set 7,b
	ld a,l
	exx
	sub l
	jr z, _skip2
	jr nc, _loop1
	neg
	ex af,af'
	dec a
	ex af,af'
	exx
_loop1:			; 0A78h
	call SRIGHT
	inc l
	dec a
	jr nz, _loop1
	ex af,af'
	jr z, _skip2
	exx
_skip2:			; 0A83h
	pop af
	and 080h
	jr nz, _skip3
	call ADDAC
	jr nc, _skip7
	call RIGHT
	or a
	inc l
	jr nz, _skip7
	scf
	jr POP_REAL_SHADOW

_skip3:			; 0A97h
	call CMPAC
	ccf
	push af
	jr z, _skip5
	jr c, _skip4
	exx
_skip4:			; 0AA1h
	call SUBAC
_loop2:			; 0AA4h
	bit 7,b
	jr nz, _skip6
	call SLEFT
	dec l
	jr nz, _loop2
_skip5:			; 0AAEh
	call ZERO
_skip6:			; 0AB1h
	pop af
_skip7:			; 0AB2h
	jr c, _skip8
	res 7,b
_skip8:			; 0AB6h
	or a
; pop 6-byte real off the stack into the shadow bank: exx / pop hl,de,bc / exx (VERIFIED-BINARY; = Math48 ADD10 pop tail) [1 caller site(s): REAL_INT x1]
POP_REAL_SHADOW:
	exx			; (* pop HL, DE, BC into the SHADOW bank (2nd operand)
	pop hl
	pop de
	pop bc			;    of a real value; exx brackets the bank switch *)
	exx
	ret

; Math48 FPADD head (VERIFIED-BINARY seq-match): exx/bit 7,b/exx/jp nz,ADD1 -- in the vendor build both sign cases reach ADD1 (Math48 branches negative to SUB1). Callers SIN x3/ABS/FRAC/SQRT/COS/LN/EXP/ARCTAN. Earlier name REAL_ABS_WORK (owner b35). [10 caller site(s): REAL_SIN x3, REAL_ABS x1, REAL_FRAC x1, REAL_SQRT x1, REAL_COS x1, REAL_LN x1, REAL_EXP x1, REAL_ARCTAN x1]
FPADD:
	exx			; (* SHADOW sign test: bit 7 of shadow B; negative ->
	bit 7,b
	exx
	jp nz,ADD1		;    0A50h path; else normalise + compare *)
; Math48 SUB1 (VERIFIED-BINARY seq-match, FPDIV variant): call FPNEG then ADD1, ret c = borrow(main < shadow). Only caller FPDIV. Earlier name r_0AC4. [1 caller site(s): REAL_DIV x1]
SUB1:
	call FPNEG		; (* normalise (0ACBh) then compare exponents (0A50h);
	call ADD1
	ret c			;    ret c when less *)
; Math48 FPNEG (VERIFIED-BINARY seq-match; vendor omits the EX AF,AF' pairs): negate AC unless zero -- inc l/dec l tests L==0 (zero stays unsigned). Earlier name REAL_SET_SIGN_IF_EXP0. [2 caller site(s): REAL_DIV x1, READ_REAL x1]
FPNEG:
	inc l			; (* if exponent L = 0 then set sign bit B.7 (mark
	dec l
	ret z
	ld a,b			;    zero as negative); inc/dec L only sets flags *)
	xor 080h
	ld b,a
	ret

; Math48 FPMUL (VERIFIED-BINARY seq-match): 8-iter inner loop (MUL1..MUL3) driving RIGHT/LEFT-style shifts; IX work pointer via add ix,sp. Callers SIN x4/ARCTAN x4/MUL/LN/EXP/PWRTEN. Earlier name REAL_MUL_WORK (owner b35). [12 caller site(s): REAL_SIN x4, REAL_ARCTAN x4, REAL_MUL x1, REAL_LN x1, REAL_EXP x1, PWRTEN x1]
FPMUL:
	exx			; (* series alignment: if SHADOW exp = 0 -> ZERO;
	ld a,l
	or a
	exx
	jp z,ZERO
	ld a,l			;    if own exp = 0 then ret; own := own + shadow
	or a
	ret z
	exx
	add a,l			;    exponent (bias-adjust via 0B89h) *)
	exx
	call EXPSGN
	push bc
	push de
	push hl
	add ix,sp
	call ZERO
	exx
	ld l,005h
	exx
_loop1:			; 0AEFh
	ld a,008h
	inc ix
	ld l,(ix+000h)
_loop2:			; 0AF6h
	ex af,af'
	rr l
	jr nc, _skip1
	call ADDAC
_skip1:			; 0AFEh
	call RIGHT
	ex af,af'
	dec a
	jr nz, _loop2
	exx
	dec l
	exx
	jr nz, _loop1
	ld l,(ix-005h)
	bit 7,b
	jr nz, _skip2
	ex af,af'
	call LEFT
	inc l
	dec l
	jr z, _skip2
	dec l
_skip2:			; 0B1Ah
	pop af
	pop af
	pop af
L_0B1D:
	or a
L_0B1E:
	ex af,af'
	pop af
	exx
	pop bc
	pop hl
	exx
	pop ix
	res 7,b
	or b
	ld b,a
	inc l
	dec l
	call z,ZERO
	ex af,af'
	ret

; Math48 FPDIV (VERIFIED-BINARY seq-match): exponent difference + DIVI1..DIVI6 restoring division loop (rl l quotient, SUBAC/CMPAC, IX window via 3x push hl + add ix,sp). Callers LN/EXP/ARCTAN x2/DIV/SQRT/SIN/PWRTEN. Earlier name REAL_DIV_WORK (owner b35). [10 caller site(s): REAL_LN x2, REAL_EXP x2, REAL_ARCTAN x2, REAL_DIV x1, REAL_SQRT x1, REAL_SIN x1, PWRTEN x1]
FPDIV:
	ld a,l			; (* exponent difference: if own exp = 0 then ret;
	or a
	ret z
	exx
	sub l			;    A := shadow L - own L; ccf; bias-adjust (0B89h);
	exx
	ccf
	call EXPSGN
	push hl			;    push HL three times (result frame) *)
	push hl
	push hl
	add ix,sp
	exx
	ld l,005h
	exx
	ld a,008h
_loop1:			; 0B46h
	ex af,af'
	call CMPAC
	jr c, _loop2
	call SUBAC
_loop2:			; 0B4Fh
	ccf
	rl l
	ex af,af'
	dec a
	jr nz, _skip1
	ld (ix+005h),l
	dec ix
	exx
	dec l
	exx
	jr z, _skip2
	ld a,008h
_skip1:			; 0B62h
	call SLEFT
	jr nc, _loop1
	ex af,af'
	call SUBAC
	or a
	jr _loop2

_skip2:			; 0B6Eh
	call SLEFT
	jr c, _skip3
	call CMPAC
	ccf
_skip3:			; 0B77h
	pop hl
	pop de
	pop bc
	bit 7,b
	jr nz, _skip4
	call LEFT
	jr L_0B1D

_skip4:			; 0B83h
	inc l
	jr nz, L_0B1D
	scf
	jr L_0B1E
; Math48 EXPSGN+EXPS1..3 (VERIFIED-BINARY seq-match): exponent bias adjust + overflow handling + push of AC' workspace frame. Earlier name REAL_ADJ_EXP. [2 caller site(s): REAL_DIV x2]
EXPSGN:
	jr c, _skip1		; (* exponent bias adjust: add/sub 080h selected by
	add a,080h		;    carry (overflow-guarded); fallthrough stores L *)
	jr c, _skip2
	jr _skip3

_skip1:			; 0B91h
	add a,080h
	jr c, _skip3
_skip2:			; 0B95h
	ld l,a
	ex (sp),ix
	exx
	push hl
	push bc
	ld a,b
	set 7,b
	exx
	xor b
	and 080h
	push af
	set 7,b
	push ix
	ld ix,00000h
	ret

_skip3:			; 0BACh
	pop hl
	ret c
; Math48 ZERO (VERIFIED-BINARY seq-match vs pasta80 rtl/math48.asm): real := 0, zero the 6 real bytes (L,B,C,D,E,H) via xor a. Earlier name CLEAR_REAL. [9 caller site(s): REAL_DIV x4, REAL_INT x2, INT_TO_REAL x2, REAL_LN x1]
ZERO:
	xor a
	ld l,a
	ld b,a
	ld c,a
	ld d,a
	ld e,a
	ld h,a
	ret

; Math48 SRIGHT (VERIFIED-BINARY seq-match): mantissa >> 1 shifting in 0: or a (clears carry) then fall through into RIGHT. Earlier name SHR_REAL_0. [6 caller site(s): REAL_TRUNC x2, PWRTEN x2, REAL_DIV x1, INT_TO_REAL x1]
SRIGHT:
	or a			; (* SRIGHT->RIGHT: (B,C,D,E,H) := (B,C,D,E,H) shr 1, carry
; Math48 RIGHT (VERIFIED-BINARY seq-match): mantissa >> 1 (rr b,c,d,e,h) with carry-in from caller flags -- top bit of B gets the incoming carry (REAL_DIV shifts in quotient bits). Earlier name SHR_REAL. [4 caller site(s): REAL_DIV x2, REAL_INT x1, PWRTEN x1]
RIGHT:
	rr b			;    in = 0 (or a clears it); rr-chain = mantissa div 2
	rr c			;    (quotient bit lands in B.7) *)
	rr d
	rr e
	rr h
	ret

; Math48 SLEFT (VERIFIED-BINARY seq-match): mantissa << 1 shifting in 0: or a then fall through into LEFT. Earlier name SHL_REAL_0. [3 caller site(s): REAL_DIV x3]
SLEFT:
	or a			; (* SLEFT->LEFT: (B,C,D,E,H) := (B,C,D,E,H) shl 1,
; Math48 LEFT (VERIFIED-BINARY seq-match): mantissa << 1 (rl h,e,d,c,b) with carry-in from caller flags; final carry = bit lost above B. Earlier name SHL_REAL. [5 caller site(s): INT_TO_REAL x3, REAL_DIV x2]
LEFT:
	rl h			;    carry in = 0; rl-chain = times 2 *)
	rl e
	rl d
	rl c
	rl b
	ret

; Math48 ADDAC (VERIFIED-BINARY seq-match): AC += AC' mantissa via byte-wise adc chain, exx-interleaved. Earlier name REAL_ADD_SHADOW. [2 caller site(s): REAL_DIV x2]
ADDAC:
	ld a,h			; (* ADDAC: REAL += SHADOW (mantissa bytes, LSB first):
	exx			;    exx selects shadow bank for the addend *)
	add a,h
	exx
	ld h,a			;    H := H + Sh(H); ... same E,D,C,B with adc ... *)
	ld a,e
	exx
	adc a,e
	exx
	ld e,a
	ld a,d
	exx
	adc a,d
	exx
	ld d,a
	ld a,c
	exx
	adc a,c
	exx
	ld c,a
	ld a,b
	exx
	adc a,b
	exx
	ld b,a
	ret

; Math48 SUBAC (VERIFIED-BINARY seq-match): AC -= AC' byte-wise sbc chain. Earlier name REAL_SUB_SHADOW. [3 caller site(s): REAL_DIV x3]
SUBAC:
	ld a,h			; (* SUBAC: REAL -= SHADOW: H := H - Sh(H), then sbc chain *)
	exx
	sub h
	exx
	ld h,a
	ld a,e
	exx
	sbc a,e
	exx
	ld e,a
	ld a,d
	exx
	sbc a,d
	exx
	ld d,a
	ld a,c
	exx
	sbc a,c
	exx
	ld c,a
	ld a,b
	exx
	sbc a,b
	exx
	ld b,a
	ret

; Math48 CMPAC (VERIFIED-BINARY seq-match): byte-wise cp chain B,C,D,E,H vs shadow; first differing byte sets flags. Earlier name REAL_CMP_MANT. [4 caller site(s): REAL_DIV x4]
CMPAC:
	ld a,b			; (* CMPAC: compare mantissas byte-wise MSB..LSB (B first):
	exx
	cp b
	exx
	ret nz			;    first differing byte sets flags (ret nz); Z
	ld a,c
	exx
	cp c
	exx
	ret nz			;    on entry to the H test => all 5 bytes equal *)
	ld a,d
	exx
	cp d
	exx
	ret nz
	ld a,e
	exx
	cp e
	exx
	ret nz
	ld a,h
	exx
	cp h
	exx
	ret

; Math48 CMP (VERIFIED-BINARY seq-match, tail of CMPAC): equal mantissas -> compare exponents/signs (xor of B with shadow B', jp p to CMP1). Callers: six REAL relational builtins. Earlier name REAL_CMP_EXP. [12 caller site(s): REAL_SIN x3, REAL_ARCTAN x3, REAL_EQ x1, REAL_NE x1, REAL_GE x1, REAL_LE x1, REAL_GT x1, REAL_LT x1]
CMP:
	exx
	ld a,b
	exx
	xor b
	jp p,CMP1
	ld a,b
	rla
	ret

; Math48 CMP1 (VERIFIED-BINARY seq-match): opposite signs -> negative operand comparison via CMP2. Earlier name r_0C25. [1 caller site(s): REAL_DIV x1]
CMP1:
	bit 7,b
	jr z, CMP2
	call CMP2
	ret z
	ccf
	ret

; Math48 CMP2 (VERIFIED-BINARY seq-match): equal signs -> compare exponents, then mantissas (jp CMPAC). Earlier name r_0C2F. [1 caller site(s): REAL_DIV x1]
CMP2:
	ld a,l
	exx
	cp l
	exx
	ret nz
	or a
	ret z
	jp CMPAC
