; ppmath48b.asm -- PolyPascal-80 series evaluators COMSER/CALCS/
; GTNCIX/GETCIX (span 0F70h..0FC1h, 82 B). Second Math48 include;
; same discipline as ppmath48.asm: DIRECT COPY of the archived pasta80
; rtl/math48.asm listing (lines 1140..1199, archive_cache/pasta80/)
; with the absolute minimum adaptations to assemble in place and emit
; the vendor bytes byte-1-1 (gate: cmp vs work/program.com). Every
; deviation is marked ";VENDOR:". Listing order == memory order here.
; Cross-references resolved by RUNTIME.ASM/ppmath48.asm: FPMUL/FPADD
; (ppmath48.asm); AC1 (0FC2h), EQUAL (0FE8h) emitted as generated
; code (compressed AC1 encoding; EQUAL verbatim; batch 40). Constant
; loaders 0FCAh ACPI / 0FD4h PolyPascal-own / 0FDEh ACLN2 stay in
; RUNTIME.ASM (between/after these routines; value-match only or not
; in the listing at all).
; Adaptation sites (diff vs listing):
;   CALCS prologue rotated: PUSH AF moved up, CALL AC1 -> CALL GTNCIX,
;     JR CALC2 inserted, loop-start CALL FPMUL/POP AF/PUSH AF deleted,
;     CALC2: CALL FPMUL inserted at loop bottom, exit CALL GETCIX ->
;     CALL AC1, one EXX dropped, JP FPDIV -> JP FPADD (vendor rotates
;     the Horner loop and adds Kn via FPADD after loading AC1).
;   GETCIX: load order L,H,E,D,C,B (listing: C,B,E,D,L,H) -- PolyPascal
;     REAL record layout differs; same six bytes loaded from IX+0..5.
;   COMSER, GTNCIX: verbatim (VERIFIED-BINARY vs work/program.com).

;COMSER udregner en potensraekke af formen:
;T=X*((((X^2+K1)*X^2+K2)....)*X^2+Kn)/Kn,
;hvor X er i AC, n er i A, og adressen paa
;konstanterne (minus 6) i IX.

COMSER: PUSH BC         ;Gem X
        PUSH DE
        PUSH HL
        PUSH AF         ;Gem laengde
        CALL EQUAL      ;Udregn Z=X^2
        CALL FPMUL
        POP  AF         ;Hent laengde
        CALL CALCS      ;Udregn raekken
        EXX             ;Hent X
        POP  HL
        POP  DE
        POP  BC
        JP   FPMUL      ;Gang med X

;CALCS udregner en potensraekke af formen:
;U=(((((Z+K1)*Z+K2)*Z+K3)....)*Z+Kn)/Kn,
;hvor Z er i AC, n er i A, og adressen paa
;konstanterne (minus 6) i IX.

CALCS:  PUSH AF         ;VENDOR: push flttet hid (POP AF ligger nu nederst)
        EXX             ;Gem Z i AC'
        CALL GTNCIX     ;VENDOR: var CALL AC1 (AC1 loades nu ved loop-exit)
        JR   CALC2      ;VENDOR: loop roteret; FPMUL ligger nu i loop-bunden
CALC1:  PUSH AF         ;Gang med Z
        EXX
        PUSH BC         ;Gem Z
        PUSH DE
        PUSH HL
        CALL GTNCIX     ;Hent naeste konstant
        CALL FPADD      ;Laeg til resultat
        EXX             ;Hent Z
        POP  HL
        POP  DE
        POP  BC
        EXX
CALC2:  CALL FPMUL      ;VENDOR: flyttet hid fra loop-start
        POP  AF         ;Faerdig?
        DEC  A
        JR   NZ,CALC1   ;Nej => CALC1
        EXX
        CALL AC1        ;VENDOR: var CALL GETCIX; 0FC2h = komprimeret AC1
        JP   FPADD        ;VENDOR: var JP FPDIV

;Saet AC lig den konstant IX peger paa.

GTNCIX: LD   DE,6
        ADD  IX,DE
GETCIX: LD   L,(IX+0)     ;VENDOR: laeserekke L,H,E,D,C,B (listing: C,B,E,D,L,H)
        LD   H,(IX+1)
        LD   E,(IX+2)
        LD   D,(IX+3)
        LD   C,(IX+4)
        LD   B,(IX+5)
        RET
