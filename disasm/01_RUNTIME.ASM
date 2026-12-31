; ============================================================================
; 01_RUNTIME.ASM -- Runtime Library & INSTALL Config Head (0100H..1F00H)
; ============================================================================

PPAS_ENTRY:
	JP SYS_ENTRY

; --- 0103H..01EBH: INSTALL config head (INSTALL.DOC / INSTALL.PAS datarec) ---
	MODULE	CFG
PSTWD:
	dw	9090h			; 9090h magic required by INSTALL.COM
					; Overwritten by runtime at start with 0.
RESERVED:
	db	0A7H, 9BH, 0A4H, 87H, 87H, 87H, 87H	; f2[1..7]
	ds	20, 00h			; f2[8..27] (unused reserved bytes)
TERMNAME:
	db	1Ch, 'Regnecentralen RC-702/RC-703', '33', 00h	; str31 terminal name
SCREEN_WIDTH:
	db	4Fh			; 79 -- screen width minus 1
SCREEN_HEIGHT:
	db	19h			; 25 -- screen height
GOTOXY_LEADIN:
	dp 	06h			; GOTOXY lead-in sequence (str8, len=1: 06h)
	db 	3Dh
	ds	6, 00h
GOTOXY_SEP:
	ds	5, 00h			; GOTOXY separator sequence (str4)
GOTOXY_TERM:
	ds	5, 00h			; GOTOXY terminator sequence (str4)
GOTOXY_COL_FIRST:
	db	0FFh			; GOTOXY coordinate order (FFh=col before row)
GOTOXY_OFFSET:
	db	20h			; 32 -- GOTOXY coordinate offset (coorofs)
GOTOXY_FORMAT:
	db	00h			; 0 = binary chars, else decimal digits

; CRT control sequences (14 x 9-byte str8, length-prefixed)
CLRHOM:
	dp 	0Ch			; Clear screen / home (^L)
	ds	7, 00h
CLREOS:
	dp	1Fh			; Clear to end of screen
	ds	7, 00h
CLREOL:
	dp	1Eh			; Clear to end of line
	ds	7, 00h
INSLIN:
	dp	01h			; Insert line (^A)
	ds	7, 00h
DELLIN:
	dp	02h			; Delete line (^B)
	ds	7, 00h
REVON:
	ds	9, 00h			; Reverse video on
REVOFF:
	ds	9, 00h			; Reverse video off
INTON:
	ds	9, 00h			; Intensify on
INTOFF:
	ds	9, 00h			; Intensify off
UNDON:
	ds	9, 00h			; Underline on
UNDOFF:
	ds	9, 00h			; Underline off
BLKON:
	ds	9, 00h			; Blink on
BLKOFF:
	ds	9, 00h			; Blink off
ATTROFF:
	ds	9, 00h			; All attributes off

	ENDMODULE			; CFG

; Machine-code driver vectors (0000h = CP/M BIOS fallback)
VEC_GOTOXY:
	dw	0000h			; GOTOXY driver ((X,Y) in (E,D))
VEC_CONSTAT:
	dw	0000h			; Console status driver (returns A=FF/00)
VEC_CONIN:
	dw	0000h			; Console input driver (returns char in A)
VEC_CONOUT:
	dw	0000h			; Console output driver (char in C)
VEC_LISTOUT:
	dw	0000h			; List output driver (char in C)
VEC_AUXOUT:
	dw	0000h			; Auxiliary output driver (char in C)
VEC_AUXIN:
	dw	0000h			; Auxiliary input driver (returns char in A)
VEC_PP_ENTRY:
	dw	RC702_PP_ENTRY		; PolyPascal entry routine (01ECH)
VEC_PP_EXIT:
	dw	RC702_PP_EXIT		; PolyPascal exit routine (020DH)
VEC_ED_ENTRY:
	dw	0000h			; Editor entry routine
VEC_ED_EXIT:
	dw	0000h			; Editor exit routine

; --- 01ECH..022DH: RC-702 arrow-key remapping in BIOS keyboard tables ---
; Patches the 4 arrow-key slots in the RC-702 BIOS keyboard translation tables
; (F788H..F79AH and +40H at F7C8H..F7DAH, unshifted/shifted) to WordStar cursor
; keys on PolyPascal entry, and restores RC-702 defaults on exit (matching PPAS.HLP):
;   F788H/F7C8H: 13H (^S Left)  <-> 08H (^H / BS)
;   F798H/F7D8H: 04H (^D Right) <-> 18H (^X)
;   F79AH/F7DAH: 05H (^E Up)    <-> 1AH (^Z)
;   F78AH/F7CAH: 18H (^X Down)  <-> 0AH (^J / LF)
RC702_PP_ENTRY:
	LD A,13H			; ^S (WordStar char left)
	LD (0F788H),A
	LD (0F7C8H),A
	LD A,04H			; ^D (WordStar char right)
	LD (0F798H),A
	LD (0F7D8H),A
	LD A,05H			; ^E (WordStar line up)
	LD (0F79AH),A
	LD (0F7DAH),A
	LD A,18H			; ^X (WordStar line down)
	LD (0F78AH),A
	LD (0F7CAH),A
	RET

RC702_PP_EXIT:
	LD A,08H			; ^H / BS (RC-702 default left)
	LD (0F788H),A
	LD (0F7C8H),A
	LD A,18H			; ^X (RC-702 default right)
	LD (0F798H),A
	LD (0F7D8H),A
	LD A,1AH			; ^Z (RC-702 default up)
	LD (0F79AH),A
	LD (0F7DAH),A
	LD A,0AH			; ^J / LF (RC-702 default down)
	LD (0F78AH),A
	LD (0F7CAH),A
	RET

; --- 022EH..0263H: Unused user patch padding (54 zero bytes) ---
	ds	54, 00h
	NOP
	NOP
	NOP
	NOP
	NOP
	NOP
	NOP
	NOP
; Console status driver (checks PENDING_KEY, VEC_CONSTAT, or BIOS CONST)
; Out: HL=0001h if key ready else 0000h, A=L
DRV_CONSTAT:
	LD A,(PENDING_KEY)
	OR A
	LD A,01H
	JR NZ,.done
	LD HL,(VEC_CONSTAT)
	LD A,H
	OR L
	JR Z,.bios
	CALL JP_HL
	JR .mask

.bios:
	LD DE,0003H			; BIOS CONST (WBOOT+03H, console status)
	CALL CALL_BIOS
.mask:
	AND 01H
.done:
	LD L,A
	LD H,00H
	RET

; Console input driver (reads PENDING_KEY, VEC_CONIN, or BIOS CONIN; ^C aborts if CBREAK)
; Out: HL=00<char>, A=char
DRV_CONIN:
	LD HL,PENDING_KEY
	LD A,(HL)
	LD (HL),00H
	OR A
	JR NZ,.done
	LD HL,(VEC_CONIN)
	LD A,H
	OR L
	JR Z,.bios
	CALL JP_HL
	JR .done

.bios:
	LD DE,0006H			; BIOS CONIN (WBOOT+06H, console input)
	CALL CALL_BIOS
.done:
	LD L,A
	LD H,00H
	LD A,(CBREAK_FLAG)
	OR A
	RET Z
	LD A,L
	CP CTRL_C			; ^C?
	RET NZ
	JP CONIN_BREAK_ERR

; Console output driver (VEC_CONOUT or BIOS CONOUT) + {$C+} ^S/^C poll
; In: stack=char (word) -> Out: pops arg, polls every 4th char
DRV_CONOUT:
	POP HL
	POP BC
	PUSH HL
	LD HL,(VEC_CONOUT)
	LD A,H
	OR L
	JR Z,.bios
	CALL JP_HL
	JR .conout_poll_ctrl

.bios:
	LD DE,0009H			; BIOS CONOUT (WBOOT+09H, console output)
	CALL CALL_BIOS
; {$C+} / CBREAK console poll: check every 4th output char for ^S (pause) or ^C (abort)
.conout_poll_ctrl:
	LD A,(CBREAK_FLAG)		; {$C+} / CBREAK flag (00H = disabled)
	OR A
	RET Z
	LD HL,POLL_COUNTER		; output poll counter
	LD A,(HL)
	INC (HL)
	AND 03H				; poll keyboard every 4th character
	RET NZ
	CALL DRV_CONSTAT
	LD A,H
	OR L
	RET Z
	CALL DRV_CONIN			; reads key (also aborts on ^C = 03H)
	LD A,L
	CP CTRL_S			; ^S (XOFF)?
	JR Z,DRV_CONIN			; yes -> block until next keypress
	LD (PENDING_KEY),A		; save non-^S key in 1-byte pending buffer
	RET

; Printer/list output driver (VEC_LISTOUT or BIOS LIST)
; In: stack=char (word) -> Out: pops arg, char in C
DRV_LISTOUT:
	POP HL
	POP BC
	PUSH HL
	LD HL,(VEC_LISTOUT)
	LD A,H
	OR L
	JP NZ,JP_HL
	LD DE,000CH			; BIOS LIST (WBOOT+0CH, printer/list output)
	JR CALL_BIOS

; Auxiliary/punch output driver (VEC_AUXOUT or BIOS PUNCH)
; In: stack=char (word) -> Out: pops arg, char in C
DRV_AUXOUT:
	POP HL
	POP BC
	PUSH HL
	LD HL,(VEC_AUXOUT)
	LD A,H
	OR L
	JP NZ,JP_HL
	LD DE,000FH			; BIOS PUNCH (WBOOT+0FH, auxiliary output)
	JR CALL_BIOS

; Auxiliary/reader input driver (VEC_AUXIN or BIOS READER)
; Out: HL=00<char>, A=char
DRV_AUXIN:
	LD HL,(VEC_AUXIN)
	LD A,H
	OR L
	JR Z,.bios
	CALL JP_HL
	JR .ret_a_in_hl

.bios:
	LD DE,0012H			; BIOS READER (WBOOT+12H, auxiliary input)
	CALL CALL_BIOS
.ret_a_in_hl:
	LD L,A
	LD H,00H
	RET

; Call CP/M BIOS function at WBOOT (CPM_WBOOT_VEC) + offset in DE
CALL_BIOS:
	LD HL,(CPM_WBOOT_VEC)
	ADD HL,DE
JP_HL:
	JP (HL)

; Initializes zero-page I/O vectors, device FIBs, and input line buffer
; In: HL=BUF_POS, B=CBREAK_FLAG, C=RST38_FLAG (nonzero installs RST 38H)
INIT_ZEROPAGE:
	LD (BUF_POS),HL
	LD A,B
	LD (CBREAK_FLAG),A
	LD A,C
	OR A
	JR Z,.no_rst38
	LD A,0C3H			; Install RST38 handler (RST38_HANDLER) at RST38_VEC (0038H)
	LD (RST38_VEC),A
	LD HL,RST38_HANDLER
	LD (RST38_VEC+1),HL
.no_rst38:
	LD HL,(VEC_PP_ENTRY)		;  if VEC_PP_ENTRY != 0000H, call PolyPascal entry routine (01ECH)
	LD A,H
	OR L
	CALL NZ,JP_HL
INIT_IO_TABLES:
	LD HL,.io_vec_init		; copy 8 JP entries (24 B) -> 00B0H..00C7H
	LD DE,IO_VEC_TBL
	LD BC,IO_VEC_SIZE
	LDIR
	LD HL,DEV_FIB_INIT		; copy 6 device FIB words (12 B) -> 00C8H..00D3H
	LD DE,DEV_FIB_TBL
	LD BC,DEV_FIB_SIZE
	LDIR
	XOR A
	LD L,A
	LD H,A
	LD (PENDING_KEY),A		; clear 1-byte pending key buffer
	LD (IO_RES),A			; clear 1-byte I/O result code
	LD (BUF_NEXT),HL		; set buffer to 126 chars and empty.
	LD (BUF_LAST),HL
	LD A,7EH
	LD (BUF_LEN),A
	RET

; --- 036EH..0385H: RAM I/O jump table template (copied to 00B0H..00C7H) ---
; Address bytes (+1 of each JP) are PolyPascal's built-in *ADDR variables.
.io_vec_init:
	JP DRV_CONSTAT			; 00B0H (CSADDR = 00B1H): console status
	JP DRV_CONIN			; JP_CONIN (CIADDR = 00B4H): console input
	JP DRV_CONOUT			; JP_CONOUT (COADDR = 00B7H): console output
	JP DRV_LISTOUT			; JP_LISTOUT (LOADDR = 00BAH): list/printer output
	JP DRV_AUXOUT			; JP_AUXOUT (AOADDR = 00BDH): auxiliary output
	JP DRV_AUXIN			; JP_AUXIN (AIADDR = 00C0H): auxiliary input
	JP DRV_CONOUT			; JP_USROUT (UOADDR = 00C3H): user output (default CONOUT)
	JP DRV_CONIN			; JP_USRIN (UIADDR = 00C6H): user input  (default CONIN)

; --- 0386H..0391H: Initial device FIB flag words (copied to 00C8H..00D3H) ---
DEV_FIB_INIT:
	db	FIB_IN | FIB_OUT | FIB_DEV_CON, 00h	; 00C8H: CON/TRM
	db	FIB_IN           | FIB_DEV_KBD, 00h	; 00CAH: KBD
	db	         FIB_OUT | FIB_DEV_LST, 00h	; 00CCH: LST
	db	FIB_IN | FIB_OUT | FIB_DEV_AUX, 00h	; 00CEH: AUX
	db	FIB_IN | FIB_OUT | FIB_DEV_USR, 00h	; 00D0H: USR
	db	FIB_IN | FIB_OUT | FIB_DEV_CON, 00h	; FIB_STDIO: INPUT/OUTPUT (CON)

; Console output of char in A (preserves BC, DE, HL, IX)
CON_OUT_A:
	PUSH BC
	PUSH DE
	PUSH HL
	PUSH IX
	LD L,A
	LD H,00H
	PUSH HL
	CALL JP_CONOUT
CON_IO_RET:
	POP IX
	POP HL
	POP DE
	POP BC
	RET

; Console input into A (preserves BC, DE, HL, IX)
CON_IN_A:
	PUSH BC
	PUSH DE
	PUSH HL
	PUSH IX
	CALL JP_CONIN
	LD A,L
	JR CON_IO_RET

; Print NUL-terminated inline string following CALL
WRITE_STRINGZ:
	EX (SP),HL
.char_loop:
	LD A,(HL)			; loop over chars: exit on NUL, print otherwise
	INC HL
	OR A
	JR Z,.done
	CALL CON_OUT_A
	JR .char_loop
.done:
	EX (SP),HL
	RET

; Prints CR+LF via CON_OUT_A (preserves BC, DE, HL, IX)
WRITE_CRLF:
	CALL WRITE_STRINGZ
	db	0DH, 0AH, 00H
	RET

; Parse ambiguous filename at DE into DEFAULT_FCB (C=FFh allows ?/* wildcards)
PARSE_AFN:
	LD C,0FFH
	JR PARSE_FCB_INIT

; Parse unambiguous filename from (BUF_POS) into DEFAULT_FCB (C=00h), skipping leading spaces
PARSE_FN:
	LD C,00H
	LD DE,(BUF_POS)
.skip_space:
	INC DE
	LD A,(DE)
	CP ' '
	JR Z,.skip_space
PARSE_FCB_INIT:
	PUSH DE
	LD HL,DEFAULT_FCB_EXT		; default file extension is blank.
	LD B,03H
	CALL FILL_SPACE
	POP DE
; Parse optional A:..P: drive, 8.3 name, and zero-fill FCB tail (0068H..007FH)
PARSE_FCB:
	LD A,(DE)			; if first char is A..P, followed by ':', store drive in FCB[0], otherwise current drive (00H)
	CALL TOUPPER
	CP 'A'
	JR C,.no_drv
	CP 'P'+1
	JR NC,.no_drv
	LD B,A
	INC DE
	LD A,(DE)
	CP ':'
	JR NZ,.undo_drv
	LD A,B
	SUB 40H
	INC DE
	JR .store_drv

.undo_drv:
	DEC DE
.no_drv:
	XOR A
.store_drv:
	LD HL,DEFAULT_FCB
	LD (HL),A
	INC HL
	INC C
	DEC C
	JR Z,.parse_name
	LD A,(DE)
	CALL IS_FILENAME_DELIMITER
	JR NZ,.parse_name
	CP '?'
	JR Z,.parse_name
	CP '*'
	JR Z,.parse_name
	CP '.'
	JR Z,.parse_name
	LD B,0BH
	CALL FILL_QUEST
	JR .zero_tail

.parse_name:
	LD B,08H
	CALL .parse_field
	LD A,(DE)
	CP '.'
	JR NZ,.zero_tail
	INC DE
	LD B,03H
	CALL .parse_field
.zero_tail:
	LD HL,DEFAULT_FCB_EX
	LD B,18H
.zero_loop:
	LD (HL),00H
	INC HL
	DJNZ .zero_loop
	RET

.parse_field:
	LD A,(DE)
	INC C
	DEC C
	JR Z,.check_sep
	CP '?'
	JR Z,.store_ch
	CP '*'
	JR Z,.wildcard
.check_sep:
	CALL IS_FILENAME_DELIMITER
	JR Z,FILL_SPACE
.store_ch:
	LD (HL),A
	INC HL
	INC DE
	DJNZ .parse_field
	RET

.wildcard:
	INC DE
FILL_QUEST:
	LD A,3FH
	JR FILL

FILL_SPACE:
	LD A,' '
FILL:
	LD (HL),A
	INC HL
	DJNZ FILL
	RET

; Test if char in A is a filename delimiter (returns Z=1 if separator, Z=0 otherwise; A uppercased)
IS_FILENAME_DELIMITER:
	CALL TOUPPER
	CP ' '
	JR C,.is_sep			; control char (< ' ') is a separator
	PUSH HL
	PUSH BC
	LD HL,.file_delimiter_table
	LD BC,000EH			; 14 delimiter chars
	CPIR				; Z=1 if found, Z=0 if not found
	POP BC
	POP HL
	RET

.is_sep:
	CP A				; force Z=1
	RET

; --- 046FH..047CH: Delimiter character table ---
.file_delimiter_table:
	db	' .,;:=?*[]<>{}'
; Uppercases ASCII 'a'..'z' in A
; In: A=char -> Out: A=uppercased char (flags modified)
TOUPPER:
	CP 'a'
	RET C
	CP 'z'+1
	RET NC
	SUB 20H
	RET

; Prints 16-bit word in HL as 4 uppercase hex digits
; In: HL=word -> Out: A/HL clobbered (preserves BC, DE, IX)
WRITE_HEX_WORD:
	LD A,H
	CALL WRITE_HEX_BYTE
	LD A,L
; Prints byte in A as 2 uppercase hex digits
; In: A=byte -> Out: A clobbered (preserves BC, DE, HL, IX)
WRITE_HEX_BYTE:
	PUSH AF
	RRA
	RRA
	RRA
	RRA
	CALL .write_hex_digit
	POP AF
.write_hex_digit:
	AND 0FH
	ADD A,90H
	DAA
	ADC A,40H
	DAA
	JP CON_OUT_A

; Cursor positioning: (X,Y) in (E,D); calls VEC_GOTOXY if installed, else CRT strings
CRT_GOTOXY:
	PUSH BC
	PUSH DE
	PUSH HL
	LD HL,(VEC_GOTOXY)
	LD A,H
	OR L
	JR Z,.str_gotoxy
	CALL JP_HL
	JR .done

.str_gotoxy:
	LD HL,CFG.GOTOXY_LEADIN
	CALL WRITE_PASCAL_STRING
	LD A,(CFG.GOTOXY_COL_FIRST)
	OR A
	JR Z,.send_coords
	LD A,E
	LD E,D
	LD D,A
.send_coords:
	LD A,(CFG.GOTOXY_OFFSET)
	PUSH AF
	ADD A,D
	CALL .out_coord
	LD HL,CFG.GOTOXY_SEP
	CALL WRITE_PASCAL_STRING
	POP AF
	ADD A,E
	CALL .out_coord
	LD HL,CFG.GOTOXY_TERM
	CALL WRITE_PASCAL_STRING
.done:
	POP HL
	POP DE
	POP BC
	RET

; Output coordinate byte in A (binary if CFG.GOTOXY_FORMAT=0, else decimal digits via POW10_TBL)
.out_coord:
	LD HL,CFG.GOTOXY_FORMAT
	LD C,(HL)
	INC C
	DEC C
	JP Z,CON_OUT_A
	LD HL,.pow10_tbl		; if C=decimal, convert to decimal digits via POW10_TBL (1, 10, 100)
	LD B,00H
	ADD HL,BC
	LD B,C
.digit_loop:
	DEC HL
	LD C,'0'-1
.sub_loop:
	INC C
	SUB (HL)
	JR NC,.sub_loop
	ADD A,(HL)
	PUSH AF
	LD A,C
	CALL CON_OUT_A
	POP AF
	DJNZ .digit_loop
	RET

; --- 04FBH..04FDH: Powers-of-10 byte table (1, 10, 100) ---
.pow10_tbl:
	db	1, 10, 100
; Write length-prefixed Pascal string at (HL) via CON_OUT_A
WRITE_PASCAL_STRING:
	LD B,(HL)
	INC B
.char_loop:
	DEC B
	RET Z
	INC HL
	LD A,(HL)
	CALL CON_OUT_A
	JR .char_loop

; Clamp signed HL to byte in A (<0 -> 0 with CF=1, 0..255 -> L, >255 -> FFh)
HL_TO_A:
	XOR A
	SCF
	BIT 7,H
	RET NZ
	LD A,H
	OR A
	LD A,L
	RET Z
	LD A,0FFH
	RET

; Sets up heap/recursion stack, error handler, and jumps to program start
; In: HL=HEAP_PTR, BC=data top/stack reserve, A=STAND_ALONE, TOS=PROG_START
INIT_PROGRAM_RUNTIME:
	LD (HEAP_PTR),HL
	LD (STAND_ALONE),A
	LD HL,(CPM_TPA_TOP)
	OR A
	SBC HL,BC
	JP C,ERR_OUT_OF_MEM
	EX DE,HL
	POP DE
	LD SP,HL
	LD BC,0FE00H
	ADD HL,BC
	LD (RECUR_PTR),HL
	XOR A
	LD L,A
	LD H,A
	LD (REL_ERR_POS),HL
	LD (OVR_DRV),A
	LD A,0C3H
	LD (ERR_ENTRY),A
	LD HL,ERR_DEFAULT_HANDLER
	LD (ERR_PTR),HL
	EX DE,HL
	LD (PROG_START),HL
	JP (HL)

; Saves local/work area on recursion stack (grows RECUR_PTR downward)
; In: HL=src, BC=byte count -> Out: checks RECUR_PTR >= HEAP_PTR (else Err 0Ah)
SAVE_WORK_AREA:
	PUSH HL
	LD HL,(RECUR_PTR)
	OR A
	SBC HL,BC
	LD (RECUR_PTR),HL
	LD DE,(HEAP_PTR)
	OR A
	SBC HL,DE
	ADD HL,DE
	EX DE,HL
	POP HL
	JP C,RAISE_HEAP_STACK
	LDIR
	RET

; Restores local/work area from recursion stack (grows RECUR_PTR upward)
; In: DE=dst, BC=byte count -> Out: RECUR_PTR updated, EXX active
RESTORE_WORK:
	LD HL,(RECUR_PTR)
	LDIR
	LD (RECUR_PTR),HL
	EXX
	RET

; Loads 6-byte REAL from (HL) into BC DE HL (LSB->MSB: HL=w0, DE=w1, BC=w2)
; In: HL=ptr to 6-byte REAL -> Out: BC:DE:HL=6-byte REAL
REAL_LOAD_FROM_HL:
	LD E,(HL)
	INC HL
	LD D,(HL)
	INC HL
	PUSH DE
	LD E,(HL)
	INC HL
	LD D,(HL)
	INC HL
	LD C,(HL)
	INC HL
	LD B,(HL)
	POP HL
	RET

; Pushes Pascal string at (HL) onto CPU stack (SP -= len+1)
; In: HL=string ptr -> Out: string on stack, returns via IX
PUSH_HL_STRING:
	POP IX
	EX DE,HL
	LD A,(DE)
	LD C,A
	LD B,00H
	CPL
	LD L,A
	LD H,0FFH
	ADD HL,SP
	LD SP,HL
	EX DE,HL
	INC BC
	LDIR
	JP (IX)

; Pushes inline Pascal string after CALL onto CPU stack
; In: TOS=inline string ptr -> Out: string on stack, jumps past string
PUSH_INLINE_STRING:
	POP DE
	LD A,(DE)
	LD C,A
	LD B,00H
	CPL
	LD L,A
	LD H,0FFH
	ADD HL,SP
	LD SP,HL
	EX DE,HL
	INC BC
	LDIR
	JP (HL)

; --- 059CH ---
; Unpacks compressed SET at (HL) (B leading zero bytes, C stored bytes)
; into a full 32-byte (256-bit) bitmap on the CPU stack.
PUSH_UNPACKED_SET:
	POP IX
	EX DE,HL
	LD HL,0FFE0H
	ADD HL,SP
	LD SP,HL
	EX DE,HL
	PUSH BC
	INC B
	DEC B
	JR Z,.copy_bytes		; skip leading zeros if B=0
	XOR A
.zero_lead:
	LD (DE),A
	INC DE
	DJNZ .zero_lead
.copy_bytes:
	LDIR
	POP BC
	LD A,20H
	SUB B
	SUB C
	JR Z,.done			; skip trailing zeros if B+C=32
	LD B,A
	XOR A
.zero_tail:
	LD (DE),A
	INC DE
	DJNZ .zero_tail
.done:
	JP (IX)

; Pushes 32-byte empty set (all zeros) onto CPU stack
; Out: 32 zero bytes pushed, returns via IX
PUSH_EMPTY_SET:
	POP IX
	LD HL,0FFE0H
	ADD HL,SP
	LD SP,HL
	LD B,20H
	XOR A
.zero_loop:
	LD (HL),A
	INC HL
	DJNZ .zero_loop
	JP (IX)

; Adds single ordinal element L to 32-byte set on top of stack
; In: L=element (0..255) -> Out: bit L set in TOS set, returns via IX
SET_ADD_ELEM:
	POP IX
	LD B,L
	CALL SET_BYTE_ADDR
SET_OR_EXIT:
	OR (HL)
	LD (HL),A
SET_RET_IX:
	JP (IX)

; Adds ordinal range E..L to 32-byte set on top of stack
; In: TOS=lo (E), L=hi (if hi < lo, no-op) -> Out: bits E..L set in stack set
SET_FILL_RANGE:
	POP IX
	POP DE
	LD A,L
	SUB E
	JR C,SET_RET_IX
	INC A
	LD C,A
	LD B,E
	CALL SET_BYTE_ADDR
	LD E,A
	LD B,C
	XOR A
.bit_loop:
	OR E				; accumulate bit into current byte
	SLA E
	JR NC,.next_bit			; still within same byte
	OR (HL)
	LD (HL),A			; flush byte and advance to next set byte
	INC HL
	XOR A
	LD E,01H
.next_bit:
	DJNZ .bit_loop
	JR SET_OR_EXIT

; Compute byte addr HL and bitmask A in stack set for element B
SET_BYTE_ADDR:
	LD A,B
	AND 0F8H
	RRCA
	RRCA
	RRCA
	ADD A,02H
	LD L,A
	LD H,00H
	ADD HL,SP
	LD A,B
	AND 07H
	INC A
	LD B,A
	XOR A
	SCF
.shift_mask:
	RLA
	DJNZ .shift_mask
	RET

; --- 0610H ---
; Stores 6-byte REAL in shadow regs (BC' DE' HL') to RAM at (HL).
REAL_STORE_AT_HL:
	PUSH HL
	EXX
	EX DE,HL
	EX (SP),HL
	LD (HL),E
	INC HL
	LD (HL),D
	INC HL
	POP DE
	LD (HL),E
	INC HL
	LD (HL),D
	INC HL
	LD (HL),C
	INC HL
	LD (HL),B
	RET

; --- 0621H ---
; Pops Pascal string from stack to (HL), truncating to max length B.
POP_STRING_TO_HL:
	POP IX
	LD A,B
	EX DE,HL
	LD HL,0000H
	LD B,H
	ADD HL,SP
	LD C,(HL)
	PUSH HL
	ADD HL,BC
STR_COPY_TAIL:
	INC HL
	EX (SP),HL
	CP C
	JR C,.len_clamped		; truncate to dst capacity A
	LD A,C
.len_clamped:
	LD (DE),A
	INC DE
	INC HL
	OR A
	JR Z,.done			; empty string -> skip LDIR
	LD C,A
	LDIR
.done:
	POP HL
	LD SP,HL
	JP (IX)

; --- 0640H ---
; Pops Pascal string from stack to pointer below it on stack, max len B.
POP_STRING_TO_STACK_PTR:
	POP IX
	LD A,B
	LD HL,0000H
	LD B,H
	ADD HL,SP
	LD C,(HL)
	PUSH HL
	ADD HL,BC
	INC HL
	LD E,(HL)
	INC HL
	LD D,(HL)
	JR STR_COPY_TAIL

; --- 0651H ---
; Pops 32-byte set from stack, storing C bytes from offset B into (HL).
POP_PACKED_SET_TO_HL:
	POP IX
	EX DE,HL
	LD L,B
	LD H,00H
	LD B,H
	ADD HL,SP
	LDIR
	LD HL,0020H
SET_POP_32:
	ADD HL,SP
	LD SP,HL
	JP (IX)

; Pops 32-byte set and dst pointer at SP+32; stores C bytes from offset B.
POP_PACKED_SET_TO_STACK_PTR:
	POP IX
	LD HL,0020H
	ADD HL,SP
	LD E,(HL)
	INC HL
	LD D,(HL)
	LD L,B
	LD H,00H
	LD B,H
	ADD HL,SP
	LDIR
	LD HL,0022H
	JR SET_POP_32

; --- 0677H ---
; Pushes fixed CHAR[1..B] array at (HL) onto stack as length-prefixed string.
PUSH_CHAR_ARRAY_AS_STRING:
	POP IX
	EX DE,HL
	LD A,B
	CPL
	LD L,A
	LD H,0FFH
	ADD HL,SP
	LD SP,HL
	LD (HL),B
	INC HL
	LD C,B
	LD B,00H
	EX DE,HL
	LDIR
	JP (IX)

; Checks unsigned array index HL < bound DE (aborts with Err 08h if >=)
; In: HL=index, DE=count -> Out: CF=1 if valid, else jumps to EXEC_ERROR_PC
ARR_RANGE_CHECK:
	OR A
	SBC HL,DE
	ADD HL,DE
	RET C
	LD A,ERR_INDEX_RANGE
	JP EXEC_ERROR_PC

; Checks subrange value: lo <= HL < lo+BC (aborts with Err 09h if out of range)
; In: HL=val, DE=lo, BC=len -> Out: HL preserved if valid
VAL_RANGE_CHECK:
	OR A
	SBC HL,DE
	OR A
	SBC HL,BC
	JR NC,.out_of_range		; HL < lo or HL >= lo + len
	ADD HL,BC
	ADD HL,DE
	RET

.out_of_range:
	LD A,ERR_SUBRANGE
	JP EXEC_ERROR_PC

; Computes iteration count for FOR var := DE TO HL | Pascal: count := HL - DE + 1 (0 if HL < DE)
; In: DE=start, HL=limit -> Out: DE=unsigned loop count (0 = skip loop)
FOR_TO_SETUP:
	OR A
	SBC HL,DE
	EX DE,HL
FOR_DONE:
	INC DE
	JP PE,.ret_if_neg
	RET P
	JR FOR_COUNT

.ret_if_neg:
	RET M
FOR_COUNT:
	LD DE,0000H
	RET

; Computes iteration count for FOR var := DE DOWNTO HL | Pascal: count := DE - HL + 1 (0 if DE < HL)
; In: DE=start, HL=limit -> Out: DE=unsigned loop count (0 = skip loop)
FOR_DOWNTO_SETUP:
	PUSH DE
	EX DE,HL
	OR A
	SBC HL,DE
	EX DE,HL
	POP HL
	JR FOR_DONE

; 16-bit integer equality | Pascal: DE = HL -> HL (1=true, 0=false)
INT_EQ:
	OR A
	SBC HL,DE
TRUE_IF_Z:
	LD HL,0001H
	RET Z
	DEC HL
	RET

; 48-bit real equality | Pascal: (DE',HL',BC') = (DE,HL,BC) -> HL (1/0)
REAL_EQ:
	CALL CMP
	JR TRUE_IF_Z

; Stack string equality | Pascal: s1 = s2 -> HL (1/0)
STRING_EQ:
	CALL STR_CMP_ORDER
	JR TRUE_IF_Z

; 16-bit integer inequality | Pascal: DE <> HL -> HL (1/0)
INT_NE:
	OR A
	SBC HL,DE
TRUE_IF_NZ:
	LD HL,0001H
	RET NZ
	DEC HL
	RET

; 48-bit real inequality -> HL (1/0)
REAL_NE:
	CALL CMP
	JR TRUE_IF_NZ

; Stack string inequality -> HL (1/0)
STRING_NE:
	CALL STR_CMP_ORDER
	JR TRUE_IF_NZ

; Signed 16-bit >= | Pascal: DE >= HL -> HL (1/0)
INT_GE:
	CALL INT_CMP
TRUE_IF_NC:
	LD HL,0001H
	RET NC
	DEC HL
	RET

; 48-bit real >= -> HL (1/0)
REAL_GE:
	CALL CMP
	JR TRUE_IF_NC

; Stack string >= -> HL (1/0)
STRING_GE:
	CALL STR_CMP_ORDER
	JR TRUE_IF_NC

; Signed 16-bit <= | Pascal: DE <= HL -> HL (1/0)
INT_LE:
	CALL INT_CMP
TRUE_IF_Z_OR_C:
	LD HL,0001H
	RET Z
	RET C
	DEC HL
	RET

; 48-bit real <= -> HL (1/0)
REAL_LE:
	CALL CMP
	JR TRUE_IF_Z_OR_C

; Stack string <= -> HL (1/0)
STRING_LE:
	CALL STR_CMP_ORDER
	JR TRUE_IF_Z_OR_C

; Signed 16-bit > | Pascal: DE > HL -> HL (1/0)
INT_GT:
	CALL INT_CMP
TRUE_IF_NZ_AND_NC:
	LD HL,0000H
	RET Z
	RET C
	INC HL
	RET

; 48-bit real > -> HL (1/0)
REAL_GT:
	CALL CMP
	JR TRUE_IF_NZ_AND_NC

; Stack string > -> HL (1/0)
STRING_GT:
	CALL STR_CMP_ORDER
	JR TRUE_IF_NZ_AND_NC

; Signed 16-bit < | Pascal: DE < HL -> HL (1/0)
INT_LT:
	CALL INT_CMP
TRUE_IF_C:
	LD HL,0001H
	RET C
	DEC HL
	RET

; 48-bit real < -> HL (1/0)
REAL_LT:
	CALL CMP
	JR TRUE_IF_C

; Stack string < -> HL (1/0)
STRING_LT:
	CALL STR_CMP_ORDER
	JR TRUE_IF_C

; Integer square | Pascal: Sqr(HL) -> HL := HL * HL
INT_SQR:
	LD D,H
	LD E,L

; 16-bit multiply | Pascal: HL := HL * DE (uses 8-bit fast path if D=0)
INT_MUL:
	LD C,E
	LD B,D
	EX DE,HL
	LD HL,0000H
	LD A,D
	OR A
	LD A,10H
	JR NZ,.bit_loop
	LD D,E				; fast path: multiplier fits in 8 bits
	LD A,08H
.bit_loop:
	ADD HL,HL
	EX DE,HL
	ADD HL,HL
	EX DE,HL
	JR NC,.no_add
	ADD HL,BC
.no_add:
	DEC A
	JR NZ,.bit_loop
	RET

; Signed 16-bit division | Pascal: HL := HL DIV DE (rem in DE; sign of quotient in AF)
INT_DIV:
	LD A,H
	XOR D
	PUSH AF
	CALL INT_ABS
	EX DE,HL
	CALL INT_ABS
	EX DE,HL
	LD B,H
	LD C,L
	XOR A
	LD H,A
	LD L,A
	LD A,11H
.bit_loop:
	ADC HL,HL
	SBC HL,BC
	JR NC,.sub_ok
	ADD HL,BC			; restore remainder if < divisor
	SCF
.sub_ok:
	CCF
	RL E
	RL D
	DEC A
	JR NZ,.bit_loop
	EX DE,HL
	POP AF
	RET P
	JR NEGATE_HL

; Bounded random integer | Pascal: Random(HL) -> 0 <= HL < arg
RANDOM_INT:
	PUSH HL
	CALL RND_STEP
	SRL H
	RR L
	POP DE
	EX DE,HL

; Signed 16-bit modulo | Pascal: HL := HL MOD DE (sign matches dividend DE)
INT_MOD:
	IFDEF	MODINT_FIX
	PUSH DE
	ENDIF
	CALL INT_DIV
	EX DE,HL
	IFDEF	MODINT_FIX
	POP DE
	ENDIF
	BIT 7,D
	RET Z
	JR NEGATE_HL

; Logical shift left | Pascal: HL := DE SHL HL (0 if count >= 16)
DE_SHL_HL:
	CALL ENSURE_1_15
	RET Z
.shift_loop:
	ADD HL,HL
	DJNZ .shift_loop
	RET

; Logical shift right | Pascal: HL := DE SHR HL (0 if count >= 16)
DE_SHR_HL:
	CALL ENSURE_1_15
	RET Z
.shift_loop:
	SRL H
	RR L
	DJNZ .shift_loop
	RET

; Prep shift count: swaps DE<->HL; returns B=count (Z=1 if 0, or HL:=0 if >=16).
ENSURE_1_15:
	EX DE,HL
	LD A,D
	OR A
	JR NZ,.zero_result
	LD A,E
	CP 10H
	JR NC,.zero_result
	LD B,A
	OR A
	RET

.zero_result:
	XOR A
	LD H,A
	LD L,A
	RET

; Signed 16-bit compare DE vs HL (sets Z/C as unsigned after sign check)
INT_CMP:
	EX DE,HL
	LD A,H
	XOR D
	LD A,H
	JP M,.return_c_is_bit7
	CP D
	RET NZ
	LD A,L
	CP E
	RET

.return_c_is_bit7:
	RLA
	RET

; Signed 16-bit absolute value | Pascal: Abs(HL) -> HL
INT_ABS:
	BIT 7,H				; IF HL < 0 THEN HL := -HL
	RET Z
; Two's complement HL := -HL
NEGATE_HL:
	LD A,H
	CPL
	LD H,A
	LD A,L
	CPL
	LD L,A
	INC HL
	RET

; Odd test | Pascal: Odd(HL) -> HL := L AND 1 (1=odd, 0=even)
ODD:
	LD A,L
	AND 01H
	LD L,A
	LD H,00H
	RET

; 32-bit LCG PRNG step: seed := seed*129 + 361962E9h; returns BC = HiWord
RND_STEP:
	LD BC,(RND_SEED_HI)
	LD DE,(RND_SEED)
	PUSH BC
	PUSH DE
	LD A,B
	LD B,C
	LD C,D
	LD D,E
	LD E,00H
	RRA
	RR B
	RR C
	RR D
	RR E
	POP HL
	ADD HL,DE
	EX DE,HL
	POP HL
	ADC HL,BC
	LD B,H
	LD C,L
	LD HL,62E9H
	ADD HL,DE
	LD (RND_SEED),HL
	EX DE,HL
	LD HL,3619H
	ADC HL,BC
	LD (RND_SEED_HI),HL
	LD B,H
	LD C,L
	RET

; Convert unsigned HL to decimal digits in IX-buffer via 10000/1000/100/10
INT_TO_DECIMALS:
	LD B,00H
	LD DE,10000
	CALL .divmod_byte
	LD DE,1000
	CALL .divmod_byte
	LD DE,100
	CALL .divmod_byte
	LD E,10
	CALL .divmod_byte
	LD A,L
	JR EMIT_DEC_DIGIT

; Divide HL by DE via repeated subtraction: A = quotient, HL = remainder
.divmod_byte:
	XOR A
.sub_loop:
	INC A
	SBC HL,DE
	JR NC,.sub_loop
	ADD HL,DE
	INC B
	DEC A
	JR NZ,EMIT_DEC_DIGIT
	DEC B
	RET Z
EMIT_DEC_DIGIT:				; store decimal digit as ascii in IX-buffer and advance IX
	ADD A,'0'
	LD (IX+0),A
	INC IX
	RET

; Parse unsigned decimal or $hex integer at (IX) into HL
; In: IX=ASCII ptr -> Out: HL=value, IX past last digit, CF=1 on overflow
READ_INT:
	LD A,(IX+0)
	SUB '$'				; C=0 -> $hex mode; C!=0 -> decimal mode
	LD C,A
	LD HL,0000H
	JR NZ,.parse_digit
.next_char:
	INC IX
.parse_digit:
	LD A,(IX+0)
	CALL TOUPPER
	SUB '0'
	JR C,.done			; < '0' -> end of number
	CP 0AH
	JR C,.accum_digit		; '0'..'9'
	INC C				; 'A'..'F' only valid in $hex mode (C=0)
	DEC C
	JR NZ,.done
	SUB 07H				; map 'A'..'F' to 10..15
	CP 0AH
	JR C,.done			; reject ':'..'@'
	CP 10H
	JR NC,.done			; reject > 'F'
.accum_digit:
	LD D,H				; DE = old HL
	LD E,L
	ADD HL,HL			; HL = 2 * old
	RET C
	ADD HL,HL			; HL = 4 * old
	RET C
	INC C
	DEC C
	JR NZ,.mul_finish		; decimal: keep DE = old HL -> (4+1)*2 = *10
	LD D,H				; hex: set DE = 4 * old -> (4+4)*2 = *16
	LD E,L
.mul_finish:
	ADD HL,DE			; *5 (dec) or *8 (hex)
	RET C
	ADD HL,HL			; *10 (dec) or *16 (hex)
	RET C
	LD E,A
	LD D,00H
	ADD HL,DE			; + digit
	RET C
	JR .next_char

.done:
	LD A,C
	OR A
	RET Z				; $hex allows full 0..FFFFh (CF=0)
	LD A,H
	ADD A,A				; decimal > 32767 (bit 7 of H set) -> CF=1 overflow
	RET

; Concatenates two strings on CPU stack | Pascal: s1 + s2 (Err 01h if len > 255)
STR_CONCAT:
	POP IX
	POP HL
	PUSH HL
	LD A,L
	LD H,00H
	INC HL
	ADD HL,SP
	LD C,(HL)
	ADD A,C
	JR C,RAISE_STR_OVERFLOW
	LD (HL),A
	EX DE,HL
	LD HL,0000H
	LD B,H
	SBC HL,BC
	ADD HL,SP
	LD SP,HL
	EX DE,HL
	PUSH HL
	INC BC
	LDIR
	EX DE,HL
	POP HL
	DEC HL
	DEC DE
	LD C,A
	INC BC
	LDDR
	EX DE,HL
	INC HL
	LD SP,HL
	JP (IX)

RAISE_STR_OVERFLOW:
	LD A,ERR_STR_OVERFLOW
	JP EXEC_ERROR

; Extracts substring | Pascal: Copy(s, pos, len) -> stacked result
; In: TOS=s, next=pos, HL=len -> Out: substring on stack, returns via IX
STR_COPY:
	POP IX
	CALL HL_TO_A
	LD D,A				; D = max count
	POP HL
	CALL STRPOS_HL_TO_A
	LD E,A				; E = 1-based start index
	POP HL
	PUSH HL
	LD A,L				; L = source string length
	SUB E
	JR C,.empty			; start > len(s) -> empty
	INC D
	DEC D
	JR Z,.empty			; count = 0 -> empty
	CP D
	JR C,.clamped			; remaining chars <= count
	LD C,D
	LD B,00H
	LD H,B
	ADD HL,SP
	LD A,E
	ADD A,D
	LD D,H
	LD E,L
	DEC A
	LD L,A
	LD H,B
	ADD HL,SP
	LD A,C
	LDDR				; slide substring to top of stack
	EX DE,HL
	JR .set_len

.empty:
	XOR A
	JR .pop_src

.clamped:
	INC A
	LD L,E
	DEC L
.pop_src:
	LD H,00H
	ADD HL,SP
.set_len:
	LD (HL),A
	LD SP,HL
	JP (IX)

; String length | Pascal: Length(s) -> HL (pops string from stack)
STR_LEN:
	POP IX
	POP HL
	PUSH HL
	LD A,L
	LD H,00H
	INC HL
	ADD HL,SP
	LD SP,HL
	LD L,A
	LD H,00H
	JP (IX)

; Substring search | Pascal: Pos(substr, str) -> HL (1-based index, 0 if not found)
STR_POS:
	POP IX
	LD HL,0000H
	LD D,H
	ADD HL,SP
	LD E,(HL)
	LD C,E				; C = len(str)
	INC HL
	PUSH HL
	ADD HL,DE
	LD E,(HL)
	LD B,E				; B = len(substr)
	INC HL
	PUSH HL
	ADD HL,DE
	PUSH HL
	POP IY				; IY = SP after popping both strings
	POP DE				; DE = substr chars
	POP HL				; HL = str chars
	LD A,C
	SUB B
	JR C,.not_found			; len(str) < len(substr)
	INC A
	LD C,A				; C = number of start positions to try
.try_pos:
	PUSH BC
	PUSH DE
	PUSH HL
.cmp_chars:
	LD A,(DE)
	CP (HL)
	JR Z,.char_match
	POP HL
	POP DE
	POP BC
	INC HL
	DEC C
	JR NZ,.try_pos
.not_found:
	LD HL,0000H
	JR .done

.char_match:
	INC HL
	INC DE
	DJNZ .cmp_chars
	POP DE
	POP HL
	POP BC
	LD HL,0000H
	ADD HL,SP
	EX DE,HL
	SBC HL,DE			; HL = 1-based match offset
.done:
	LD SP,IY
	JP (IX)

; Deletes substring in-place | Pascal: Delete(s, index, count)
; In: TOS=var ptr, next=index, HL=count -> Out: string modified in-place
STR_DELETE:
	POP IX
	CALL HL_TO_A
	LD C,A				; C = count
	POP HL
	CALL STRPOS_HL_TO_A
	LD E,A				; E = 1-based index
	POP HL				; HL = string ptr
	LD A,(HL)
	SUB E
	JR C,.done			; index > len(s) -> no-op
	INC C
	DEC C
	JR Z,.done			; count = 0 -> no-op
	SUB C
	JR C,.truncate			; index + count > len(s) -> truncate at index-1
	PUSH AF
	LD A,(HL)
	SUB C
	LD (HL),A
	LD B,00H
	LD D,B
	ADD HL,DE
	LD D,H
	LD E,L
	ADD HL,BC
	POP AF
	INC A
	LD C,A
	LDIR				; shift tail left over deleted slice
	JR .done

.truncate:
	DEC E
	LD (HL),E
.done:
	JP (IX)

; Inserts source string into var s | Pascal: Insert(src, s, index)
; In: TOS=src string, next=var ptr, B=max len, next=index -> Out: var s updated
STR_INSERT:
	POP IX
	CALL STRPOS_HL_TO_A
	LD C,A				; C = 1-based index
	POP DE
	LD (FIO_FLAG1),DE		; save dst string ptr
	LD HL,0000H
	ADD HL,SP
	LD A,(DE)
	PUSH AF
	ADD A,(HL)
	JR C,.clamp_len
	CP B
	JR C,.store_len
.clamp_len:
	LD A,B
.store_len:
	LD (DE),A			; new len = min(len(dst) + len(src), max)
	POP AF
	LD D,A				; D = old len(dst)
	LD E,(HL)			; E = len(src)
	SUB C
	JR C,.append_pos		; index > old len(dst)
	INC A
	LD L,A				; L = tail bytes after index
	LD A,D
	ADD A,E
	JR C,.clip_tail
	CP B
	LD A,L
	JR C,.move_tail
.clip_tail:
	LD A,B
	SUB E
	JR C,.copy_src
	SUB C
	JR C,.copy_src
	INC A
.move_tail:
	OR A
	JR Z,.copy_src
	PUSH BC
	PUSH DE
	LD HL,(FIO_FLAG1)
	LD E,A
	DEC E
	LD D,00H
	LD B,D
	ADD HL,DE
	ADD HL,BC
	POP DE
	PUSH DE
	PUSH HL
	LD D,B
	ADD HL,DE
	EX DE,HL
	POP HL
	LD C,A
	LDDR				; open gap for src
	POP DE
	POP BC
	JR .copy_src

.append_pos:
	LD A,D
	INC A
	JR Z,.pop_src
	LD C,A
.copy_src:
	LD A,B
	SUB C
	INC A
	CP E
	JR C,.copy_ok
	LD A,E
.copy_ok:
	OR A
	JR Z,.pop_src
	LD HL,(FIO_FLAG1)
	LD B,00H
	ADD HL,BC
	EX DE,HL
	LD HL,0001H
	ADD HL,SP
	LD C,A
	LDIR				; copy src into gap
.pop_src:
	LD HL,0000H
	LD D,H
	ADD HL,SP
	LD E,(HL)
	INC DE
	ADD HL,DE
	LD SP,HL
	JP (IX)

; Convert 1-char string on stack to char in HL (error 01h if len <> 1)
STRTOCHAR:
	POP IX
	POP HL
	DEC L
	JP NZ,RAISE_STR_OVERFLOW
	LD L,H
	LD H,00H
	JP (IX)

; Promotes stacked 1-byte CHAR into 2-byte Pascal STRING[1] on stack
CHAR_TO_STRING:
	LD HL,0002H
	LD D,H
	ADD HL,SP
	LD E,(HL)
	INC DE
	ADD HL,DE
	LD A,(HL)
	LD (HL),01H
	INC HL
	LD (HL),A
	RET

; Compare two strings on stack (returns Z/C ordering)
STR_CMP_ORDER:
	LD HL,0004H
	LD D,H
	ADD HL,SP
	LD E,(HL)
	LD C,E
	INC HL
	PUSH HL
	ADD HL,DE
	LD E,(HL)
	LD B,E
	INC HL
	PUSH HL
	ADD HL,DE
	PUSH HL
	POP IY
	POP DE
	POP HL
.cmp_loop:
	XOR A
	CP B
	JR Z,.len_cmp
	CP C
	JR NZ,.cmp_char
	LD A,B
.len_cmp:
	CP C
.done:
	POP HL
	POP DE
	LD SP,IY
	PUSH DE
	JP (HL)

.cmp_char:
	LD A,(DE)
	CP (HL)
	JR NZ,.done
	INC HL
	INC DE
	DEC B
	DEC C
.dummy_skip:
	db	18H			; skip-trick prefix (JR 0A00H; swallows next instruction)
	RST 20H
; Validates 1-based string index HL (1..255 -> A; Err 02h if 0 or >255)
STRPOS_HL_TO_A:
	LD A,H
	OR A
	JR NZ,.bad_idx
	LD A,L
	OR A
	RET NZ
.bad_idx:
	LD A,ERR_STR_INDEX
	JP EXEC_ERROR

; 48-bit real addition | Pascal: real := (BC',DE',HL') + (BC,DE,HL) (Err 03h on overflow)
REAL_ADD:
	CALL FPADD
RETURN_OR_OVERFLOW_ERR:
	RET NC
	LD A,ERR_FP_OVERFLOW
	JP EXEC_ERROR_PC

; 48-bit real subtraction | Pascal: real := (BC',DE',HL') - (BC,DE,HL) (Err 03h on overflow)
REAL_ABS:
	CALL FPSUB
	JR RETURN_OR_OVERFLOW_ERR

; 48-bit real square | Pascal: Sqr(x) -> x * x
REAL_SQR:
	CALL EQUAL

; 48-bit real multiplication | Pascal: real := (BC',DE',HL') * (BC,DE,HL)
REAL_MUL:
	CALL FPMUL
	JR RETURN_OR_OVERFLOW_ERR

; 48-bit real division | Pascal: real := (BC',DE',HL') / (BC,DE,HL) (Err 04h if divisor=0)
REAL_DIV:
	EXX
	LD A,L
	OR A
	EXX
	LD A,ERR_DIV_BY_ZERO
	JP Z,EXEC_ERROR_PC
	CALL FPDIV
	JR RETURN_OR_OVERFLOW_ERR

; Math48: BC:DE:HL += BC':DE':HL' (CF=1 on exponent overflow)
FPADD:
	EXX
	BIT 7,B
	EXX
	JP NZ,SUB1
ADD1:
	EXX
	LD A,L
	OR A
	EXX
	RET Z
	EXX
	PUSH BC
	PUSH DE
	PUSH HL
	EXX
	LD A,L
	OR A
	JR NZ,ADD2
	EXX
	RES 7,B
	JR ADD10

ADD2:
	PUSH BC
	SET 7,B
	XOR A
	EX AF,AF'
	EXX
	SET 7,B
	LD A,L
	EXX
	SUB L
	JR Z,ADD4
	JR NC,ADD3
	NEG
	EX AF,AF'
	DEC A
	EX AF,AF'
	EXX
ADD3:
	CALL SRIGHT
	INC L
	DEC A
	JR NZ,ADD3
	EX AF,AF'
	JR Z,ADD4
	EXX
ADD4:
	POP AF
	AND 80H
	JR NZ,ADD5
	CALL ADDAC
	JR NC,ADD9
	CALL RIGHT
	OR A
	INC L
	JR NZ,ADD9
	SCF
	JR ADD10

ADD5:
	CALL CMPAC
	CCF
	PUSH AF
	JR Z,ADDZ
	JR C,ADD6
	EXX
ADD6:
	CALL SUBAC
ADD7:
	BIT 7,B
	JR NZ,ADD8
	CALL SLEFT
	DEC L
	JR NZ,ADD7
ADDZ:
	CALL ZERO
ADD8:
	POP AF
ADD9:
	JR C,ADD9A
	RES 7,B
ADD9A:
	OR A
ADD10:
	EXX
	POP HL
	POP DE
	POP BC
	EXX
	RET

; Math48: BC:DE:HL := BC':DE':HL' - BC:DE:HL (CF=1 on overflow)
FPSUB:
	EXX
	BIT 7,B
	EXX
	JP NZ,ADD1
SUB1:
	CALL FPNEG
	CALL ADD1
	RET C
FPNEG:
	INC L
	DEC L
	RET Z
	LD A,B
	XOR 80H
	LD B,A
	RET

; Math48: BC:DE:HL *= BC':DE':HL' (CF=1 on overflow)
FPMUL:
	EXX
	LD A,L
	OR A
	EXX
	JP Z,ZERO
	LD A,L
	OR A
	RET Z
	EXX
	ADD A,L
	EXX
	CALL EXPSGN
	PUSH BC
	PUSH DE
	PUSH HL
	ADD IX,SP
	CALL ZERO
	EXX
	LD L,05H
	EXX
MUL1:
	LD A,08H
	INC IX
	LD L,(IX+0)
MUL2:
	EX AF,AF'
	RR L
	JR NC,MUL3
	CALL ADDAC
MUL3:
	CALL RIGHT
	EX AF,AF'
	DEC A
	JR NZ,MUL2
	EXX
	DEC L
	EXX
	JR NZ,MUL1
	LD L,(IX-5)
	BIT 7,B
	JR NZ,MUL4
	EX AF,AF'
	CALL LEFT
	INC L
	DEC L
	JR Z,MUL4
	DEC L
MUL4:
	POP AF
	POP AF
	POP AF
MUL5:
	OR A
MUL5A:
	EX AF,AF'
	POP AF
	EXX
	POP BC
	POP HL
	EXX
	POP IX
	RES 7,B
	OR B
	LD B,A
	INC L
	DEC L
	CALL Z,ZERO
	EX AF,AF'
	RET

; Math48: BC:DE:HL := BC':DE':HL' / BC:DE:HL (CF=1 on overflow)
FPDIV:
	LD A,L
	OR A
	RET Z
	EXX
	SUB L
	EXX
	CCF
	CALL EXPSGN
	PUSH HL
	PUSH HL
	PUSH HL
	ADD IX,SP
	EXX
	LD L,05H
	EXX
	LD A,08H
DIVI1:
	EX AF,AF'
	CALL CMPAC
	JR C,DIVI2
	CALL SUBAC
DIVI2:
	CCF
	RL L
	EX AF,AF'
	DEC A
	JR NZ,DIVI3
	LD (IX+5),L
	DEC IX
	EXX
	DEC L
	EXX
	JR Z,DIVI4
	LD A,08H
DIVI3:
	CALL SLEFT
	JR NC,DIVI1
	EX AF,AF'
	CALL SUBAC
	OR A
	JR DIVI2

DIVI4:
	CALL SLEFT
	JR C,DIVI5
	CALL CMPAC
	CCF
DIVI5:
	POP HL
	POP DE
	POP BC
	BIT 7,B
	JR NZ,DIVI6
	CALL LEFT
	JR MUL5

DIVI6:
	INC L
	JR NZ,MUL5
	SCF
	JR MUL5A

EXPSGN:
	JR C,EXPS1
	ADD A,80H
	JR C,EXPS2
	JR EXPS3

EXPS1:
	ADD A,80H
	JR C,EXPS3
EXPS2:
	LD L,A
	EX (SP),IX
	EXX
	PUSH HL
	PUSH BC
	LD A,B
	SET 7,B
	EXX
	XOR B
	AND 80H
	PUSH AF
	SET 7,B
	PUSH IX
	LD IX,0000H
	RET

EXPS3:
	POP HL
	RET C
; Math48: zero 48-bit accumulator BC:DE:HL := 0.0
ZERO:
	XOR A
	LD L,A
	LD B,A
	LD C,A
	LD D,A
	LD E,A
	LD H,A
	RET

; Math48: 40-bit mantissa arithmetic/logical shift right (SRIGHT clears CF)
SRIGHT:
	OR A
RIGHT:
	RR B
	RR C
	RR D
	RR E
	RR H
	RET

; Math48: 40-bit mantissa shift left (SLEFT clears CF)
SLEFT:
	OR A
LEFT:
	RL H
	RL E
	RL D
	RL C
	RL B
	RET

; Math48: 40-bit mantissa add (BC:DE:H += BC':DE':H')
ADDAC:
	LD A,H
	EXX
	ADD A,H
	EXX
	LD H,A
	LD A,E
	EXX
	ADC A,E
	EXX
	LD E,A
	LD A,D
	EXX
	ADC A,D
	EXX
	LD D,A
	LD A,C
	EXX
	ADC A,C
	EXX
	LD C,A
	LD A,B
	EXX
	ADC A,B
	EXX
	LD B,A
	RET

; Math48: 40-bit mantissa subtract (BC:DE:H -= BC':DE':H')
SUBAC:
	LD A,H
	EXX
	SUB H
	EXX
	LD H,A
	LD A,E
	EXX
	SBC A,E
	EXX
	LD E,A
	LD A,D
	EXX
	SBC A,D
	EXX
	LD D,A
	LD A,C
	EXX
	SBC A,C
	EXX
	LD C,A
	LD A,B
	EXX
	SBC A,B
	EXX
	LD B,A
	RET

; Math48: 40-bit unsigned mantissa compare (BC:DE:H vs BC':DE':H')
CMPAC:
	LD A,B
	EXX
	CP B
	EXX
	RET NZ
	LD A,C
	EXX
	CP C
	EXX
	RET NZ
	LD A,D
	EXX
	CP D
	EXX
	RET NZ
	LD A,E
	EXX
	CP E
	EXX
	RET NZ
	LD A,H
	EXX
	CP H
	EXX
	RET

; Math48: 48-bit signed float compare (BC':DE':HL' vs BC:DE:HL -> Z/C)
CMP:
	EXX
	LD A,B
	EXX
	XOR B
	JP P,CMP1
	LD A,B
	RLA
	RET

CMP1:
	BIT 7,B
	JR Z,CMP2
	CALL CMP2
	RET Z
	CCF
	RET

CMP2:
	LD A,L
	EXX
	CP L
	EXX
	RET NZ
	OR A
	RET Z
	JP CMPAC

; Integer part of real | Pascal: Int(x) -> BC:DE:HL (truncated toward 0)
REAL_INT:
	LD A,L
	SUB 81H
	JP C,ZERO
	INC A
	CP 28H
	RET NC
	EXX
	PUSH BC
	PUSH DE
	PUSH HL
	EX AF,AF'
	CALL ZERO
	EX AF,AF'
.mask_loop:
	SCF
	CALL RIGHT
	DEC A
	JR NZ,.mask_loop
	EXX
	LD A,H
	EXX
	AND H
	EXX
	LD H,A
	LD A,E
	EXX
	AND E
	EXX
	LD E,A
	LD A,D
	EXX
	AND D
	EXX
	LD D,A
	LD A,C
	EXX
	AND C
	EXX
	LD C,A
	LD A,B
	EXX
	AND B
	EXX
	LD B,A
REAL_RESTORE_ALT:
	JP ADD10

; Fractional part of real | Pascal: Frac(x) -> x - Int(x)
REAL_FRAC:
	EXX
	PUSH BC
	PUSH DE
	PUSH HL
	EXX
	CALL EQUAL
	EXX
	CALL REAL_INT
	EXX
	CALL FPSUB
	JR REAL_RESTORE_ALT

; Square root | Pascal: Sqrt(x) (Err 05h if x < 0)
REAL_SQRT:
	LD A,L
	OR A
	RET Z
	BIT 7,B
	LD A,ERR_SQRT_ARG
	JP NZ,EXEC_ERROR_PC
	CALL EQUAL
	LD A,L
	ADD A,80H
	SRA A
	ADD A,80H
	LD L,A
	SUB 14H
	PUSH AF
	EXX
.iter_loop:
	PUSH BC
	PUSH DE
	PUSH HL
	CALL FPDIV
	CALL FPADD
	DEC L
	PUSH BC
	PUSH DE
	PUSH HL
	CALL FPSUB
	LD A,L
	POP HL
	POP DE
	POP BC
	EXX
	POP HL
	POP DE
	POP BC
	EX (SP),HL
	CP H
	EX (SP),HL
	JR NC,.iter_loop
	POP AF
	EXX
	RET

; Cosine | Pascal: Cos(x) := Sin(Pi/2 - x)
REAL_COS:
	EXX
	CALL REAL_CONST_PI
	DEC L
	CALL FPSUB

; Sine | Pascal: Sin(x) -> BC:DE:HL (range reduction + degree-5 polynomial)
REAL_SIN:
	EXX
	CALL REAL_CONST_PI
	INC L
	EXX
	LD A,L
	CP 6CH
	RET C
	PUSH BC
	RES 7,B
	CALL CMP
	POP BC
	JR C,.in_range
	CALL FPDIV
	CALL REAL_FRAC
	CALL FPMUL
.in_range:
	BIT 7,B
	JR Z,.pos_arg
	CALL FPADD
.pos_arg:
	EXX
	DEC L
	EXX
	CALL CMP
	PUSH AF
	JR C,.le_pi
	CALL FPSUB
.le_pi:
	EXX
	DEC L
	EXX
	CALL CMP
	JR C,.le_half_pi
	EXX
	INC L
	CALL FPSUB
.le_half_pi:
	LD A,L
	CP 6CH
	JR C,.done
	EXX
	LD BC,2AAAH
	LD DE,0AAAAH
	LD HL,0AA7FH
	CALL FPMUL
	PUSH IX
	LD IX,.fp_sin_poly-6
	LD A,05H
	CALL COMSER
	POP IX
	CALL EQUAL
	CALL FPMUL
	CALL FPMUL
	PUSH BC
	PUSH DE
	PUSH HL
	EXX
	CALL EQUAL
	DEC L
	DEC L
	EXX
	DEC L
	CALL FPADD
	EXX
	POP HL
	POP DE
	POP BC
	EXX
	CALL FPSUB
	INC L
	INC L
.done:
	POP AF
	INC L
	DEC L
	RET Z
	RET C
	LD A,B
	XOR 80H
	LD B,A
	RET

; --- 0D49H..0D66H: 6-byte real floating-point constant table ---
.fp_sin_poly:
	db	67H, 0AAH, 3FH, 2BH, 32H, 0D7H, 6EH, 0B6H, 2AH, 1DH, 0EFH, 38H, 74H, 0DH, 0D0H, 00H
	db	0DH, 0D0H, 7AH, 88H, 88H, 88H, 88H, 08H, 7EH, 0ABH, 0AAH, 0AAH, 0AAH, 0AAH

; Natural logarithm | Pascal: Ln(x) (Err 06h if x <= 0)
REAL_LN:
	INC L
	DEC L
	LD A,ERR_LN_ARG
	JP Z,EXEC_ERROR_PC
	BIT 7,B
	JP NZ,EXEC_ERROR_PC
	EXX
	CALL REAL_CONST_SQRT2
	EXX
	LD A,L
	LD L,81H
	SUB L
	PUSH AF
	CALL FPDIV
	EXX
	CALL AC1
	EXX
	CALL FPSUB
	PUSH BC
	PUSH DE
	PUSH HL
	EXX
	INC L
	CALL FPADD
	EXX
	POP HL
	POP DE
	POP BC
	CALL FPDIV
	PUSH IX
	LD IX,.fp_ln_poly-6
	LD A,06H
	CALL COMSER
	POP IX
	INC L
	EXX
	CALL REAL_CONST_LN2
	DEC L
	EXX
	CALL FPADD
	POP AF
	PUSH BC
	PUSH DE
	PUSH HL
	LD L,A
	LD H,00H
	JR NC,.exp_pos
	DEC H
.exp_pos:
	CALL INT_TO_REAL
	EXX
	INC L
	CALL FPMUL
	EXX
	POP HL
	POP DE
	POP BC
	CALL FPADD
	LD A,L
	CP 67H
	JP C,ZERO
	RET

; --- 0DCEH..0DF1H: 6-byte real floating-point constant table ---
.fp_ln_poly:
	db	7DH, 8AH, 9DH, 0D8H, 89H, 1DH, 7DH, 0E9H, 0A2H, 8BH, 2EH, 3AH, 7DH, 8EH, 0E3H, 38H
	db	8EH, 63H, 7EH, 49H, 92H, 24H, 49H, 12H, 7EH, 0CDH, 0CCH, 0CCH, 0CCH, 4CH, 7FH, 0ABH
	db	0AAH, 0AAH, 0AAH, 2AH

; Exponential | Pascal: Exp(x) (Err 03h on overflow)
REAL_EXP:
	EXX
	CALL REAL_CONST_LN2
	EXX
	OR A
	BIT 7,B
	PUSH AF
	RES 7,B
	CALL FPDIV
	LD A,L
	CP 88H
	JR NC,.overflow
	PUSH BC
	PUSH DE
	PUSH HL
	INC L
	CALL REAL_ROUND
	PUSH HL
	SRL H
	RR L
	LD A,L
	POP HL
	PUSH AF
	CALL INT_TO_REAL
	INC L
	DEC L
	JR Z,.zero_k
	DEC L
.zero_k:
	EXX
	POP AF
	POP HL
	POP DE
	POP BC
	PUSH AF
	CALL FPSUB
	PUSH IX
	LD IX,.fp_exp_poly-6
	LD A,08H
	CALL CALCS
	POP IX
	POP AF
	JR NC,.even_k
	PUSH AF
	EXX
	CALL REAL_CONST_SQRT2
	EXX
	CALL FPMUL
	POP AF
.even_k:
	ADD A,L
	LD L,A
	JR C,.overflow
	POP AF
	RET Z
	EXX
	CALL AC1
	JP FPDIV

.overflow:
	POP HL
	LD A,ERR_FP_OVERFLOW
	JP EXEC_ERROR_PC

; --- 0E52H..0E81H: 6-byte real floating-point constant table ---
.fp_exp_poly:
	db	6DH, 2EH, 1DH, 11H, 60H, 31H, 70H, 46H, 2CH, 0FEH, 0E5H, 7FH, 74H, 36H, 7CH, 89H
	db	84H, 21H, 77H, 53H, 3CH, 0FFH, 0C3H, 2EH, 7AH, 0D2H, 7DH, 5BH, 95H, 1DH, 7CH, 25H
	db	0B8H, 46H, 58H, 63H, 7EH, 16H, 0FCH, 0EFH, 0FDH, 75H, 80H, 0D2H, 0F7H, 17H, 72H, 31H

; Arctangent | Pascal: ArcTan(x) -> BC:DE:HL
REAL_ARCTAN:
	LD A,L
	OR A
	RET Z
	PUSH IX
	EXX
	CALL AC1
	EXX
	XOR A
	BIT 7,B
	JR Z,.abs_ok
	INC A
	RES 7,B
.abs_ok:
	PUSH AF
	CALL CMP
	JR C,.le_one
	EXX
	CALL FPDIV
	POP AF
	SET 7,A
	PUSH AF
.le_one:
	EXX
	LD BC,06CFH
	LD DE,0E98EH
	LD HL,4A7EH
	EXX
	CALL CMP
	JR NC,.range_reduce
	CALL EVAL_ATAN_POLY
	JR .restore_octant

.range_reduce:
	LD IX,.fp_atan_consts-18
	LD A,02H
.find_band:
	EX AF,AF'
	EXX
	LD DE,0012H
	ADD IX,DE
	CALL GETCIX
	EXX
	CALL CMP
	JR C,.band_found
	EX AF,AF'
	DEC A
	JR NZ,.find_band
	EXX
	LD DE,000CH
	ADD IX,DE
	EXX
.band_found:
	EXX
	CALL GTNCIX
	SET 7,B
	CALL FPADD
	PUSH BC
	PUSH DE
	PUSH HL
	CALL GETCIX
	CALL FPMUL
	EXX
	CALL AC1
	CALL FPADD
	EXX
	POP HL
	POP DE
	POP BC
	CALL FPDIV
	PUSH IX
	CALL EVAL_ATAN_POLY
	POP IX
	EXX
	CALL GTNCIX
	CALL FPADD
.restore_octant:
	POP AF
	RLA
	JR NC,.restore_sign
	PUSH AF
	EXX
	CALL REAL_CONST_PI
	DEC L
	CALL FPSUB
	POP AF
.restore_sign:
	POP IX
	BIT 1,A
	RET Z
	SET 7,B
	RET

; --- 0F1CH..0F69H: 6-byte real floating-point constant table ---
.fp_atan_consts:
	db	7FH, 0E7H, 0CFH, 0CCH, 13H, 54H, 7FH, 0F6H, 0F4H, 0A2H, 30H, 09H, 7FH, 6AH, 0C1H, 91H
	db	0AH, 06H, 80H, 0B5H, 9EH, 8AH, 6FH, 44H, 80H, 82H, 2CH, 3AH, 0CDH, 13H, 80H, 6AH
	db	0C1H, 91H, 0AH, 06H, 81H, 00H, 00H, 00H, 00H, 00H, 80H, 21H, 0A2H, 0DAH, 0FH, 49H
FP_ATAN_POLY:
	db	7DH, 0E8H, 0A2H, 8BH, 2EH, 0BAH, 7DH, 8EH, 0E3H, 38H, 8EH, 63H, 7EH, 49H, 92H, 24H
	db	49H, 92H, 7EH, 0CDH, 0CCH, 0CCH, 0CCH, 4CH, 7FH, 0ABH, 0AAH, 0AAH, 0AAH, 0AAH
EVAL_ATAN_POLY:
	LD IX,FP_ATAN_POLY-6
	LD A,05H
COMSER:
	PUSH BC
	PUSH DE
	PUSH HL
	PUSH AF
	CALL EQUAL
	CALL FPMUL
	POP AF
	CALL CALCS
	EXX
	POP HL
	POP DE
	POP BC
	JP FPMUL

CALCS:
	PUSH AF
	EXX
	CALL GTNCIX
	JR CALC2

CALC1:
	PUSH AF
	EXX
	PUSH BC
	PUSH DE
	PUSH HL
	CALL GTNCIX
	CALL FPADD
	EXX
	POP HL
	POP DE
	POP BC
	EXX
CALC2:
	CALL FPMUL
	POP AF
	DEC A
	JR NZ,CALC1
	EXX
	CALL AC1
	JP FPADD

GTNCIX:
	LD DE,0006H
	ADD IX,DE
GETCIX:
	LD L,(IX+0)
	LD H,(IX+1)
	LD E,(IX+2)
	LD D,(IX+3)
	LD C,(IX+4)
	LD B,(IX+5)
	RET

AC1:
	LD HL,0081H
	LD B,H
	LD C,H
	LD D,H
	LD E,H
	RET

REAL_CONST_PI:
	LD BC,490FH
	LD DE,0DAA2H
	LD HL,2182H
	RET

REAL_CONST_SQRT2:
	LD BC,3504H
	LD DE,0F333H
	LD HL,0FA81H
	RET

REAL_CONST_LN2:
	LD BC,3172H
	LD DE,17F7H
	LD HL,0D280H
	RET

EQUAL:
	PUSH BC
	PUSH DE
	PUSH HL
	EXX
	POP HL
	POP DE
	POP BC
	RET

; Random real in [0.0, 1.0) | Pascal: Random -> BC:DE:HL
RANDOM_REAL:
	CALL RND_STEP
	LD HL,0080H			; H=00h (mantissa LSB), L=80h (exp 2^-1)
	LD A,20H
.norm_loop:
	BIT 7,B
	JR NZ,.done
	SLA E
	RL D
	RL C
	RL B
	DEC L
	DEC A
	JR NZ,.norm_loop
	LD L,A				; all 32 bits 0 -> exponent 0 (0.0)
.done:
	RES 7,B
	RET

; Round real to signed 16-bit integer | Pascal: Round(x) -> HL (Err 07h on overflow)
REAL_ROUND:
	BIT 7,B
	EXX
	CALL AC1
	JR Z,.pos_half
	SET 7,B				; subtract 0.5 for negative x
.pos_half:
	DEC L
	CALL FPADD

; Truncate real to signed 16-bit integer | Pascal: Trunc(x) -> HL (Err 07h on overflow)
REAL_TRUNC:
	OR A
	BIT 7,L
	JR Z,.ret_zero			; |x| < 1.0 -> 0
	BIT 7,B
	EX AF,AF'
	SET 7,B
.shift_loop:
	LD A,8FH
	CP L
	JR C,.overflow			; exp > 14 (|x| >= 32768)
	JR Z,.shift_done
	CALL SRIGHT
	INC L
	JR .shift_loop

.shift_done:
	CALL SRIGHT
	EX AF,AF'
	LD H,B
	LD L,C
	RET Z
	JP NEGATE_HL

.ret_zero:
	LD HL,0000H
	RET

.overflow:
	LD A,ERR_TRUNC_OVERFLOW
	JP EXEC_ERROR_PC

; Convert signed 16-bit integer HL to 48-bit real BC:DE:HL
INT_TO_REAL:
	LD A,H
	OR L
	JP Z,ZERO
	BIT 7,H
	EX AF,AF'
	CALL INT_ABS
	LD A,90H
.norm_loop:
	ADD HL,HL
	DEC A
	BIT 7,H
	JR Z,.norm_loop
	LD B,H
	LD C,L
	LD DE,0000H
	LD H,D
	LD L,A
	EX AF,AF'
	RET NZ
	RES 7,B
	RET

; Format 48-bit real (BC DE HL) to ASCII at (IX) with width/decimals in HL'
RTOA:
	CALL HL_TO_A
	EX DE,HL
	LD E,00H
	JR C,.sci_mode
	CP 19H
	JR C,.digits_ok
.sci_mode:
	DEC E
	CALL HL_TO_A
	EXX
	BIT 7,B
	EXX
	LD D,07H
	JR Z,.pos_sci
	INC D
.pos_sci:
	SUB D
	JR NC,.clamp_dec
	XOR A
.clamp_dec:
	CP 09H
	JR C,.dec_ok
	LD A,09H
.dec_ok:
	INC A
.digits_ok:
	LD D,A
	PUSH DE
	EXX
	LD IY,CONV_BUF
	PUSH IX
	CALL REAL_UNPACK_DEC
	POP IX
	POP DE
	LD C,A
	LD A,D
	INC A
	BIT 7,E
	JR NZ,.round_digits
	ADD A,C
	JP P,.cap_digits
	LD (IY+0),00H
	JR .emit_sign

.cap_digits:
	CP 0CH
	JR C,.round_digits
	LD A,0BH
.round_digits:
	PUSH DE
	CALL ROUND_DEC
	POP DE
.emit_sign:
	BIT 7,B
	JR Z,.chk_sci_exp
	LD A,'-'
	CALL EMIT_CHAR
.chk_sci_exp:
	BIT 7,E
	JR Z,.chk_lead_zero
	LD H,C
	LD C,00H
.chk_lead_zero:
	BIT 7,C
	JR Z,.int_loop
	CALL EMIT_ZERO
	JR .chk_frac

.int_loop:
	CALL FETCH_WORK_CHAR
	DEC C
	JP P,.int_loop
.chk_frac:
	LD A,D
	OR A
	JR Z,RTOA_EXP
	LD A,'.'
	CALL EMIT_CHAR
.frac_zero_loop:
	INC C
	JR Z,.frac_loop
	CALL EMIT_ZERO
	DEC D
	JR NZ,.frac_zero_loop
.frac_loop:
	DEC D
	JP M,RTOA_EXP
	CALL FETCH_WORK_CHAR
	JR .frac_loop

RTOA_EXP:
	BIT 7,E
	RET Z
	LD A,'E'
	CALL EMIT_CHAR
	LD A,'+'
	BIT 7,H
	JR Z,.emit_exp_sign
	LD A,H
	NEG
	LD H,A
	LD A,'-'
.emit_exp_sign:
	CALL EMIT_CHAR
	LD A,H
	LD B,'0'-1
.exp_tens:
	INC B
	SUB 0AH
	JR NC,.exp_tens
	ADD A,3AH
	LD (IX+0),B
	INC IX
	JR EMIT_CHAR

FETCH_WORK_CHAR:
	LD A,(IY+0)
	INC IY
	OR A
	JR NZ,EMIT_CHAR
	DEC IY
EMIT_ZERO:
	LD A,'0'
EMIT_CHAR:
	LD (IX+0),A
	INC IX
	RET

; Unpack 48-bit REAL (BC DE HL) to 12 ASCII digits at (IY) (CONV_BUF).
; Returns signed base-10 exponent in A; preserves BC (sign in B7) and IY.
; Scales into [1.0, 10.0) via EXP10 (e10 ~= ((L-80H)*77+5)>>8), converts
; mantissa to 4.40 fixed-point, and extracts 12 digits by repeated *10.
REAL_UNPACK_DEC:
	PUSH IY
	INC L
	DEC L
	JR NZ,.nonzero
	LD B,0CH
.zero_fill:
	LD (IY+0),'0'
	INC IY
	DJNZ .zero_fill
	XOR A
	JP .format_end

.nonzero:
	PUSH BC
	RES 7,B
	LD A,L
	EXX
	SUB 80H
	LD L,A
	SBC A,A
	LD H,A
	LD DE,004DH
	CALL INT_MUL
	LD DE,0005H
	ADD HL,DE
	LD A,H
	CP 0D9H
	JR NZ,.exp_est_ok
	INC A
.exp_est_ok:
	LD (IY+0),A
	NEG
	CALL EXP10
	LD A,L
	CP 81H
	JR NC,.scaled_ok
	CALL MULT10
	DEC (IY+0)
.scaled_ok:
	SET 7,B
	LD A,84H
	SUB L
	LD L,00H
	JR Z,.extract_digits
.align_loop:
	CALL SRIGHT
	RR L
	DEC A
	JR NZ,.align_loop
.extract_digits:
	LD A,(IY+0)
	PUSH AF
	LD A,0CH
.digit_loop:
	EX AF,AF'
	LD A,B
	RRA
	RRA
	RRA
	RRA
	AND 0FH
	ADD A,'0'
	LD (IY+0),A
	INC IY
	LD A,B
	AND 0FH
	LD B,A
	PUSH BC
	PUSH DE
	PUSH HL
	SLA L
	CALL LEFT
	SLA L
	CALL LEFT
	EX DE,HL
	EX (SP),HL
	ADD HL,DE
	POP DE
	EX (SP),HL
	ADC HL,DE
	EX DE,HL
	POP HL
	EX (SP),HL
	ADC HL,BC
	LD B,H
	LD C,L
	POP HL
	SLA L
	CALL LEFT
	EX AF,AF'
	DEC A
	JR NZ,.digit_loop
	POP AF
	POP BC
.format_end:
	POP IY
	RET

ROUND_DEC:
	PUSH IY
	POP HL
	LD E,A
	LD D,00H
	ADD HL,DE
	LD A,(HL)
	LD (HL),00H
	CP '5'
	RET C
.carry_loop:
	DEC E
	JP M,.emit_one_e
	DEC HL
	LD A,(HL)
	INC A
	LD (HL),A
	CP '9'+1
	RET C
	LD (HL),00H
	JR .carry_loop

.emit_one_e:
	LD (HL),'1'
	INC HL
	LD (HL),00H
	INC C
	RET

; Parse unsigned REAL literal at (IX) into 48-bit FP acc (BC DE HL).
; Advances IX past number; sets CF=1 on syntax error or FP overflow.
; BC' state: B' bit 6=seen '.', bit 5=neg exp, bit 4=seen 'E'; C'=dec exp.
PARSE_REAL:
	EXX
	LD BC,0000H
	EXX
	CALL ZERO
.char_loop:
	LD A,(IX+0)
	CALL TOUPPER
	CP '.'
	JR NZ,.chk_exp
	EXX
	BIT 6,B
	SCF
	RET NZ				; second '.' -> syntax error
	SET 6,B
	EXX
.next_char:
	INC IX
	JR .char_loop

.chk_exp:
	CP 'E'
	JR Z,.parse_exp
	CALL CHECK_DIGIT
	JR NC,.scale_exp10
	EX AF,AF'
	CALL MULT10
	RET C
	EX AF,AF'
	EXX
	PUSH BC
	LD L,A
	LD H,00H
	CALL INT_TO_REAL
	CALL REAL_ADD
	EXX
	POP BC
	RET C
	BIT 6,B
	JR Z,.int_digit
	DEC C				; fractional digit decrements base-10 exponent
.int_digit:
	EXX
	JR .next_char

.parse_exp:
	CALL .scale_exp10
	RET C
	EXX
	SET 4,B
	INC IX
	LD A,(IX+0)
	CP '+'
	JR Z,.exp_sign_done
	CP '-'
	JR NZ,.exp_digits
	SET 5,B
.exp_sign_done:
	INC IX
.exp_digits:
	CALL CHECK_BUFFER_DIGIT
	CCF
	RET C
	LD C,A
	INC IX
	CALL CHECK_BUFFER_DIGIT
	JR NC,.exp_apply_sign
	INC IX
	LD D,A
	LD A,C
	ADD A,A
	ADD A,A
	ADD A,C
	ADD A,A
	ADD A,D
	LD C,A
.exp_apply_sign:
	BIT 5,B
	JR Z,.exp_done
	LD A,C
	NEG
	LD C,A
.exp_done:
	EXX
.scale_exp10:
	EXX
	LD A,C
	ADD A,80H
	CP 5AH
	RET C
	CP 0A6H
	CCF
	RET C
	PUSH BC
	PUSH IX
	LD A,C
	CALL EXP10
	POP IX
	EXX
	POP BC
	EXX
	RET

CHECK_BUFFER_DIGIT:
	LD A,(IX+0)
CHECK_DIGIT:
	SUB '0'
	CCF
	RET NC
	CP 0AH
	RET

; --- 127CH ---
PWRTEN:
	LD A,L
	CALL AC1
	EXX
; Multiply 48-bit real (BC DE HL) by 10^A (signed A in -38..38)
EXP10:
	PUSH AF
	OR A
	JP P,.abs_ok
	NEG
.abs_ok:
	PUSH AF
	SRL A
	SRL A
	INC A
	LD HL,0FFFAH
	LD DE,0006H
.tbl_offset:
	ADD HL,DE
	DEC A
	JR NZ,.tbl_offset
	EX DE,HL
	LD IX,.fp_pow10_tbl
	ADD IX,DE
	CALL GETCIX
	POP AF
	AND 03H
	JR Z,.mul_done
.rem_loop:
	PUSH AF
	CALL MULT10
	POP AF
	DEC A
	JR NZ,.rem_loop
.mul_done:
	POP AF
	OR A
	JP P,FPMUL
	EXX
	JP FPDIV

; --- 12B8H..12F3H: 6-byte real floating-point powers-of-10 table ---
; 10 entries of 6-byte 48-bit REAL constants: 10^(4*k), k=0..9.
; Layout: byte 0 = biased exponent (exp + 80H, 00H = 0.0);
;         bytes 1..5 = 40-bit LE mantissa (implicit 1, bit 7 = sign).
; Indexed by EXP10 at FP_POW10_TBL + 6*(|A| >> 2), then |A| & 3
; calls to MULT10 (covers |A| <= 38).
.fp_pow10_tbl:
	db	81H, 00H, 00H, 00H, 00H, 00H	; 1E0
	db	8EH, 00H, 00H, 00H, 40H, 1CH	; 1E4
	db	9BH, 00H, 00H, 20H, 0BCH, 3EH	; 1E8
	db	0A8H, 00H, 10H, 0A5H, 0D4H, 68H	; 1E12
	db	0B6H, 04H, 0BFH, 0C9H, 1BH, 0EH	; 1E16
	db	0C3H, 0ACH, 0C5H, 0EBH, 78H, 2DH	; 1E20
	db	0D0H, 0CDH, 0CEH, 1BH, 0C2H, 53H	; 1E24
	db	0DEH, 0F9H, 78H, 39H, 3FH, 01H	; 1E28
	db	0EBH, 2BH, 0A8H, 0ADH, 0C5H, 1DH	; 1E32
	db	0F8H, 0C9H, 7BH, 0CEH, 97H, 40H	; 1E36
MULT10:
	LD A,L
	OR A
	RET Z
	SET 7,B
	PUSH BC
	PUSH DE
	LD A,H
	CALL SRIGHT
	CALL SRIGHT
	ADD A,H
	LD H,A
	EX (SP),HL
	ADC HL,DE
	EX DE,HL
	POP HL
	EX (SP),HL
	ADC HL,BC
	LD B,H
	LD C,L
	POP HL
	JR NC,.no_carry
	CALL RIGHT
	INC L
	SCF
	RET Z
.no_carry:
	LD A,L
	ADD A,03H
	LD L,A
	RES 7,B
	RET

; Set inequality | Pascal: s1 <> s2 -> HL (1=true, 0=false) (pops 64 bytes)
NESET:
	LD C,01H
	JR SET_CMP_EQ

; Set equality | Pascal: s1 = s2 -> HL (1=true, 0=false) (pops 64 bytes)
EQSET:
	LD C,00H
SET_CMP_EQ:
	CALL GET_SET_PTR
.cmp_loop:
	LD A,(DE)
	CP (HL)
	JR NZ,SET_CMP_DONE
	INC HL
	INC DE
	DJNZ .cmp_loop
	LD A,C
	XOR 01H
	LD C,A
SET_CMP_DONE:
	LD HL,0040H
	ADD HL,SP
	LD SP,HL
	LD L,C
	LD H,00H
	JP (IX)

; Subset | Pascal: s1 <= s2 -> HL (1=true, 0=false) (pops 64 bytes)
LESET:
	LD C,01H
	JR SET_CMP_SUBSET

; Superset | Pascal: s1 >= s2 -> HL (1=true, 0=false) (pops 64 bytes)
GESET:
	LD C,00H
SET_CMP_SUBSET:
	CALL GET_SET_PTR
	DEC C
	JR NZ,.chk_loop
	EX DE,HL
.chk_loop:
	LD C,00H
.byte_loop:
	LD A,(DE)
	OR (HL)
	CP (HL)
	JR NZ,SET_CMP_DONE
	INC HL
	INC DE
	DJNZ .byte_loop
	LD C,01H
	JR SET_CMP_DONE

; Set union | Pascal: s1 := s1 + s2 (32 bytes in-place on stack)
SET_UNION:
	CALL GET_SET_PTR
.byte_loop:
	LD A,(DE)
	OR (HL)
	LD (HL),A
	INC HL
	INC DE
	DJNZ .byte_loop
SET_OP_DONE:
	EX DE,HL
	LD SP,HL
	JP (IX)

; Set difference | Pascal: s1 := s1 - s2 (32 bytes in-place on stack)
SET_DIFFERENCE:
	CALL GET_SET_PTR
.byte_loop:
	LD A,(DE)
	CPL
	AND (HL)
	LD (HL),A
	INC HL
	INC DE
	DJNZ .byte_loop
	JR SET_OP_DONE

; Set intersection | Pascal: s1 := s1 * s2 (32 bytes in-place on stack)
SET_INTERSECTION:
	CALL GET_SET_PTR
.byte_loop:
	LD A,(DE)
	AND (HL)
	LD (HL),A
	INC HL
	INC DE
	DJNZ .byte_loop
	JR SET_OP_DONE

GET_SET_PTR:
	POP IY
	POP IX
	LD HL,0000H
	ADD HL,SP
	EX DE,HL
	LD HL,0020H
	LD B,L
	ADD HL,SP
	JP (IY)

; Set membership | Pascal: elem IN set -> HL (1/0; pops 34 bytes)
SET_TEST_RESULT:
	POP IX
	IFDEF	INSET_FIX
	LD HL,0021H
	ADD HL,SP
	LD A,(HL)
	OR A
	JR Z,.test_bit			; elem <= 255 -> test bit in stack set
	XOR A
	JR .pop_set

.test_bit:
	DEC HL
	ELSE
	LD HL,0020H
	ADD HL,SP
	ENDIF
	LD B,(HL)
	CALL SET_BYTE_ADDR
	AND (HL)
.pop_set:
	LD HL,0022H
	ADD HL,SP
	LD SP,HL
	LD HL,0000H
	JR Z,.ret_bool
	INC HL
.ret_bool:
	JP (IX)

ASSIGN_EMBEDDED:
	db	3EH			; skip-trick prefix (LD A,AFH; swallows next instruction)

; Assign(f, name) with inline/stacked string | Pascal: Assign(f, s)
; In: TOS=string, next=FIB ptr -> Out: FCB or logical dev code stored in FIB
ASSIGN_CURSTR:
	XOR A
	LD (FIO_FLAG1),A
	POP IY
	LD HL,(BUF_POS)
	LD B,10H
	CALL POP_STRING_TO_HL
	XOR A
	LD (DE),A
	POP HL
	LD (FILE_PTR),HL
	PUSH IY
	LD A,H
	OR A
	JR NZ,.chk_dev
	LD A,IOERR_BAD_ASSIGN
	LD (IO_RES),A
	RET

.chk_dev:
	LD A,(FIO_FLAG1)
	OR A
	JR Z,.parse_disk_fn
	CALL .match_dev
	JR NZ,.parse_disk_fn
	LD HL,(FILE_PTR)
	LD (HL),A
	RET

.parse_disk_fn:
	CALL PARSE_FN
	LD HL,(FILE_PTR)
	LD (HL),00H
	LD DE,FIB.FCB
	ADD HL,DE
	EX DE,HL
	LD HL,DEFAULT_FCB
	LD BC,0024H
	LDIR
	RET

.match_dev:
	LD B,06H
	LD HL,.dev_name_tbl
.dev_loop:
	PUSH BC
	PUSH HL
	LD B,03H
	LD DE,(BUF_POS)
.skip_spaces:
	INC DE
	LD A,(DE)
	CP ' '
	JR Z,.skip_spaces
.cmp_3chr:
	LD A,(DE)
	CALL TOUPPER
	SUB (HL)
	JR Z,.chr_ok
	POP HL
	POP BC
	LD DE,0004H
	ADD HL,DE
	DJNZ .dev_loop
	OR A
	RET

.chr_ok:
	INC HL
	INC DE
	DJNZ .cmp_3chr
	POP BC
	POP BC
	LD A,(DE)
	CP ':'
	RET NZ
	LD A,(HL)
	RET

; --- 1427H..143EH: CP/M logical device table (CON/TRM/KBD/LST/AUX/USR) ---
.dev_name_tbl:
	db	'CON', FIB_IN | FIB_OUT | FIB_DEV_CON
	db	'TRM', FIB_IN | FIB_OUT | FIB_DEV_CON
	db	'KBD', FIB_IN           | FIB_DEV_KBD
	db	'LST',          FIB_OUT | FIB_DEV_LST
	db	'AUX', FIB_IN | FIB_OUT | FIB_DEV_AUX
	db	'USR', FIB_IN | FIB_OUT | FIB_DEV_USR
REWRITE_TEXT:
	db	3EH			; skip-trick prefix (LD A,AFH; swallows next instruction)

; Opens or creates text file | Pascal: Reset(f) / Rewrite(f) (FIO_FLAG1: 0=Reset, nonzero=Rewrite)
RESET_TEXT:
	XOR A
	LD (FIO_FLAG1),A
	CALL CLOSE_FILE
	LD A,(IO_RES)
	OR A
	RET NZ
	LD HL,(FILE_PTR)
	RES FIB_BUF_VALID,(HL)
	LD A,(HL)
	AND 0FH
	RET NZ
	CALL FILE_OPEN
	LD A,(IO_RES)
	OR A
	RET NZ
	LD HL,(FILE_PTR)
	LD A,(FIO_FLAG1)
	OR A
	LD BC,8080H			; Reset: flags=FIB_IN, buf_pos=80h (empty/unloaded)
	JR Z,.set_flags
	LD BC,0040H			; Rewrite: flags=FIB_OUT, buf_pos=00h
.set_flags:
	LD (HL),C
	INC HL
	INC HL
	LD (HL),B
	RET

FILE_OPEN:
	CALL .file_fcb_zero
	LD HL,(FILE_PTR)
	LD DE,FIB.FCB
	ADD HL,DE
	EX DE,HL
	LD A,(FIO_FLAG1)
	OR A
	LD BC,020FH			; B=IOERR_NOT_FOUND, C=BDOS_OPEN
	JR Z,.do_bdos
	PUSH DE
	LD C,BDOS_DELETE
	CALL CPM_BDOS
	POP DE
	LD BC,0316H			; B=IOERR_DIR_FULL, C=BDOS_MAKE
.do_bdos:
	PUSH BC
	CALL CPM_BDOS
	POP BC
	INC A
	RET NZ
	LD A,B
	LD (IO_RES),A
	RET

.file_fcb_zero:
	LD HL,(FILE_PTR)
	LD DE,FIB.FCB.EX
	ADD HL,DE
	LD B,18H
.zero_loop:
	LD (HL),00H
	INC HL
	DJNZ .zero_loop
	RET

; Closes file at HL (flushes CR/^Z if text output) | Pascal: Close(f)
CLOSE_FILE:
	LD (FILE_PTR),HL
	LD A,(HL)
	AND 0FH
	RET NZ
	BIT FIB_OUT_BIT,(HL)
	JR Z,.chk_in
	LD A,1AH
	CALL OUT_CHAR
	CALL FLUSH_TEXT_BUF
	JR FILE_CLOSE

.chk_in:
	BIT FIB_IN_BIT,(HL)
	RET Z
FILE_CLOSE:
	LD HL,(FILE_PTR)
	PUSH HL
	LD DE,FIB.FCB
	ADD HL,DE
	EX DE,HL
	LD C,BDOS_CLOSE
	CALL CPM_BDOS
	POP HL
	INC A
	JR NZ,.closed_ok
	LD A,IOERR_FILE_GONE
	LD (IO_RES),A
.closed_ok:
	LD (HL),00H
	RET

; Selects standard INPUT/OUTPUT FIB (FIB_STDIO) and saves caller PC in FIO_PC
WRITELN_PROLOGUE:
	EX (SP),HL
	LD (FIO_PC),HL
	EX (SP),HL
	PUSH HL
	LD HL,FIB_STDIO
	LD (FILE_PTR),HL
	POP HL
	RET

; Selects text file HL for input; sets IOERR_NO_READ if not open for input
SELECT_INPUT:
	EX (SP),HL
	LD (FIO_PC),HL
	EX (SP),HL
	LD (FILE_PTR),HL
	BIT FIB_IN_BIT,(HL)
	RET NZ
	LD A,IOERR_NO_READ
	LD (IO_RES),A
	RET

; Selects text file HL for output; sets IOERR_NO_WRITE if not open for output
SELECT_OUTPUT:
	EX (SP),HL
	LD (FIO_PC),HL
	EX (SP),HL
	LD (FILE_PTR),HL
	BIT FIB_OUT_BIT,(HL)
	RET NZ
	LD A,IOERR_NO_WRITE
	LD (IO_RES),A
	RET

; --- 150CH ---
INPUT_SELECT:
	db	03Eh			; skip-trick prefix (LD A, 0AFh; swallows XOR A)
PREPINPUT:
	XOR A
	EX (SP),HL
	LD (FIO_PC),HL
	EX (SP),HL
	PUSH HL
	LD HL,FIB_STDIO
	LD (FILE_PTR),HL
	RES FIB_BUF_VALID,(HL)
	PUSH AF
	CALL EDITINP_NO_EOF
	POP AF
	OR A
	JR Z,.done
	CALL WRITE_CRLF
.done:
	POP HL
	RET

EDITINP_NO_EOF:
	LD B,00H
; Interactive line editor into (BUF_POS), max min(BUF_LEN, 7Eh); B=0: CR->1Ah (Read/ReadLn), B<>0: allow ^Z & CR->CRLF (CON/TRM)
EDITINP:
	LD HL,BUF_LEN
	LD A,(HL)
	CP 7FH
	JR C,.len_ok
	LD A,7EH
.len_ok:
	LD C,A
	LD (HL),7EH
	LD HL,(BUF_POS)
	LD (BUF_NEXT),HL
.reset_cnt:
	LD D,00H
.read_key:
	CALL CON_IN_A
	LD (HL),A
	LD E,01H			; E=1 -> erase 1 char; E=0 -> erase whole line
	CP 08H				; BS?
	JR Z,.erase
	CP 7FH				; DEL?
	JR Z,.erase
	DEC E
	CP 18H				; ^X (clear line)?
	JR Z,.erase
	CP 1BH				; ESC (clear line)?
	JR Z,.erase
	CP 1AH				; ^Z (EOF)?
	JR Z,.ctrl_z
	CP 0DH				; CR (Enter)?
	JR Z,.enter
	CP ' '
	JR C,.read_key
	LD A,C
	CP D
	JR Z,.read_key
	LD A,(HL)
	INC D
	INC HL
	CALL CON_OUT_A
	JR .read_key

.erase:
	DEC D
	JP M,.reset_cnt
	DEC HL
	CALL WRITE_STRINGZ
	db	08H, ' ', 08H, 00H
	DEC E
	JR Z,.read_key
	JR .erase

.ctrl_z:
	INC B
	DEC B
	JR Z,.read_key
	JR .store_eof

.enter:
	INC B
	DEC B
	JR NZ,.store_crlf
.store_eof:
	LD (HL),1AH
	JR .finish

.store_crlf:
	CALL WRITE_CRLF
	LD (HL),0DH
	INC HL
	LD (HL),0AH
.finish:
	INC HL
	LD (BUF_LAST),HL
	RET

; Reads single char from (FILE_PTR) into A (returns 1Ah on EOF/error)
READ_TEXT:
	LD HL,(FILE_PTR)
	LD A,(IO_RES)
	OR A
	JR NZ,RET_EOF_CHAR
	LD A,(HL)
	BIT FIB_BUF_VALID,A
	JR NZ,FIB_GET_LOOKAHEAD
	AND FIB_DEV_MASK
	JR NZ,READ_TEXT_DEV
	INC HL
	INC HL
	LD A,(HL)
	OR A
	JP P,.read_text_sec
	LD C,BDOS_READSEQ
	PUSH HL
	CALL FILE_BDOS
	POP HL
	JR Z,.sec_ok
	PUSH HL
	LD DE,002EH
	ADD HL,DE
	LD (HL),1AH
	POP HL
.sec_ok:
	XOR A
	LD (HL),A
.read_text_sec:
	INC (HL)
	ADD A,2EH
	LD E,A
	LD D,00H
	ADD HL,DE
	LD A,(HL)
	CP 1AH
	JR NZ,FIB_STORE_LOOKAHEAD
	LD HL,(FILE_PTR)
	INC HL
	INC HL
	DEC (HL)
	JR FIB_STORE_LOOKAHEAD

; Logical-device char input for READ_TEXT (A = 1:CON/TRM, 2:KBD, 4:AUX, 5:USR)
READ_TEXT_DEV:
	DEC A
	JR NZ,.dev_kbd
	LD HL,(BUF_NEXT)		; CON/TRM (dev 1): line-buffered input
	LD DE,(BUF_LAST)
	OR A
	SBC HL,DE
	JR C,.get_buf_ch
	LD B,0FFH
	CALL EDITINP
.get_buf_ch:
	LD HL,(BUF_NEXT)
	LD A,(HL)
	INC HL
	LD (BUF_NEXT),HL
	JR FIB_STORE_LOOKAHEAD

.dev_kbd:
	DEC A				; KBD (dev 2): unbuffered console input
	JR NZ,.dev_aux
	CALL JP_CONIN
	LD A,L
	JR FIB_STORE_LOOKAHEAD

.dev_aux:
	DEC A				; skip LST (dev 3, output-only) -> AUX (dev 4)
	DEC A
	JR NZ,.dev_usr
	CALL JP_AUXIN
	LD A,L
	JR FIB_STORE_LOOKAHEAD

.dev_usr:
	CALL JP_USRIN			; USR (dev 5)
	LD A,L
FIB_STORE_LOOKAHEAD:
	LD HL,(FILE_PTR)
	SET FIB_BUF_VALID,(HL)
	INC HL
	LD (HL),A
	DEC HL
	RET

FIB_GET_LOOKAHEAD:
	INC HL
	LD A,(HL)
	DEC HL
	RET

RET_EOF_CHAR:
	LD A,1AH
	RET

READ_TOKEN_TO_CONV_BUF:
	PUSH HL
	LD HL,(FILE_PTR)
	LD A,(HL)
	AND 0FH
	CP 06H
	JR Z,.done			; Str/Val pseudo-file already has token in DEFAULT_FCB
.skip_ws:
	CALL READ_TEXT
	CP '!'
	JR NC,.copy_tok
	CP 1AH
	JR Z,.copy_tok
	RES FIB_BUF_VALID,(HL)
	JR .skip_ws

.copy_tok:
	LD DE,CONV_BUF
	LD B,1EH
.tok_loop:
	PUSH BC
	PUSH DE
	CALL READ_TEXT
	POP DE
	POP BC
	CP '!'
	JR C,.terminate
	RES FIB_BUF_VALID,(HL)
	LD (DE),A
	INC DE
	DJNZ .tok_loop
.terminate:
	XOR A
	LD (DE),A
.done:
	POP HL
	RET

TOKEN_CHECK_SIGN:
	LD IX,CONV_BUF
	LD A,(IX+0)
	OR A
	RET Z
	LD B,00H
	CP '-'
	RET NZ
	INC B
	INC IX
	RET

CHECK_NUM_TOKEN_END:
	JR C,.fmt_err
	LD A,(IX+0)
	OR A
	RET Z
.fmt_err:
	LD A,IOERR_NUM_FMT
	LD (IO_RES),A
	SCF
	RET

; Reads 1 char from (FILE_PTR) into (HL) | Pascal: Read(f, ch)
READ_CHAR:
	PUSH HL
	CALL READ_TEXT
	RES FIB_BUF_VALID,(HL)
	POP HL
	LD (HL),A
	RET

READBYTE:
	db	3EH			; skip-trick prefix (LD A,AFH; swallows next instruction)

; Reads signed 16-bit integer from (FILE_PTR) into (HL) | Pascal: Read(f, int)
READ_INTEGER:
	XOR A
	LD C,A
	PUSH BC
	CALL READ_TOKEN_TO_CONV_BUF
	POP BC
	CALL TOKEN_CHECK_SIGN
	RET Z
	PUSH BC
	PUSH HL
	CALL READ_INT
	POP DE
	POP BC
	CALL CHECK_NUM_TOKEN_END
	RET C
	DEC B
	CALL Z,NEGATE_HL
	EX DE,HL
	LD (HL),E
	INC C
	DEC C
	JR NZ,.byte_done		; ReadByte: store 1 byte only
	INC HL
	LD (HL),D
.byte_done:
	EX DE,HL
	RET

; Reads 48-bit real from (FILE_PTR) into (HL) | Pascal: Read(f, r)
READ_REAL:
	CALL READ_TOKEN_TO_CONV_BUF
	CALL TOKEN_CHECK_SIGN
	RET Z
	PUSH BC
	PUSH HL
	CALL PARSE_REAL
	EXX
	POP HL
	POP BC
	CALL CHECK_NUM_TOKEN_END
	RET C
	DEC B
	EXX
	CALL Z,FPNEG
	EXX
	JP REAL_STORE_AT_HL

; Reads up to B chars (until CR/^Z) from (FILE_PTR) into (HL) | Pascal: Read(f, s)
READ_STRING:
	PUSH HL
	EX DE,HL
	LD C,00H
.char_loop:
	PUSH BC
	PUSH DE
	CALL READ_TEXT
	POP DE
	POP BC
	CP 0DH
	JR Z,.done
	CP 1AH
	JR Z,.done
	RES FIB_BUF_VALID,(HL)
	INC C
	INC DE
	LD (DE),A
	DJNZ .char_loop
.done:
	POP HL
	LD (HL),C
	RET

; Skips remainder of current input line up to CR/LF or ^Z | Pascal: ReadLn
READLN_SKIP:
	CALL READ_TEXT
	CP 1AH
	JR Z,.done
	RES FIB_BUF_VALID,(HL)
	CP 0AH
	JR Z,.done
	CP 0DH
	JR NZ,READLN_SKIP
	CALL READ_TEXT
	CP 0AH
	JR NZ,.done
	RES FIB_BUF_VALID,(HL)
.done:
	RET

; Writes char in A to (FILE_PTR) (disk buffer, logical dev, or Str() buffer)
OUT_CHAR:
	LD HL,(FILE_PTR)
	LD C,A
	LD A,(IO_RES)
	OR A
	RET NZ
	LD A,(HL)
	AND 0FH
	JR NZ,.dev_or_str
	INC HL
	INC HL
	PUSH HL
	LD A,(HL)
	ADD A,2EH
	LD E,A
	LD D,00H
	ADD HL,DE
	LD (HL),C
	POP HL
	INC (HL)
	RET P
	JR FLUSH_TEXT_BUF

.dev_or_str:
	CP 06H
	JR Z,.str_buf
	POP HL
	LD B,00H
	PUSH BC
	PUSH HL
	DEC A
	JP Z,JP_CONOUT
	DEC A
	DEC A
	JP Z,JP_LISTOUT
	DEC A
	JP Z,JP_AUXOUT
	JP JP_USROUT

.str_buf:
	LD HL,(FIO_FLAG1)
	LD A,(STR_VAL_TMP)
	CP (HL)
	RET Z
	INC (HL)
	LD E,(HL)
	LD D,00H
	ADD HL,DE
	LD (HL),C
	RET

; Flushes text output sector buffer at (FILE_PTR) via BDOS_WRITESEQ
FLUSH_TEXT_BUF:
	LD HL,(FILE_PTR)
	INC HL
	INC HL
	LD A,(HL)
	OR A
	RET Z
	LD (HL),00H
	LD C,BDOS_WRITESEQ
	CALL FILE_BDOS
	RET Z
	LD A,IOERR_TEXT_WRITE
	LD (IO_RES),A
	RET

; Writes char in L to (FILE_PTR) | Pascal: Write(f, ch)
WRITE_CHAR:
	LD A,L
	JP OUT_CHAR

; --- 1756H ---
; Write(val:width) to (FILE_PTR): stack=val (callee-cleanup), HL=width (>=0 signed, <0 unsigned abs(width))
WRITE_INTEGER:
	POP BC
	POP DE
	PUSH BC
	LD IX,(BUF_POS)
	BIT 7,H
	JR Z,.signed_val
	CALL NEGATE_HL			; negative width -> unsigned value
	EX DE,HL
	JR .format_int

.signed_val:
	EX DE,HL
	BIT 7,H
	JR Z,.format_int
	CALL NEGATE_HL
	LD (IX+0),'-'
	INC IX
.format_int:
	PUSH DE
	CALL INT_TO_DECIMALS
; Pop width, compute length IX - (BUF_POS), and fall into FWRITE_RIGHT_ALIGNED
FWRITE_BUF_ALIGNED:
	POP HL
	CALL HL_TO_A
	LD DE,(BUF_POS)
	PUSH IX
	POP HL
	OR A
	SBC HL,DE
	LD C,L
	EX DE,HL
; Write C chars from (HL) right-aligned in field width A to (FILE_PTR)
FWRITE_RIGHT_ALIGNED:
	SUB C
	JR C,.emit_chars
	JR Z,.emit_chars
	LD B,A
	PUSH HL
.padspace:
	LD A,' '
	PUSH BC
	CALL OUT_CHAR
	POP BC
	DJNZ .padspace
	POP HL
.emit_chars:
	LD B,C
	INC B
.nextchar:
	DEC B
	RET Z
	LD A,(HL)
	PUSH BC
	PUSH HL
	CALL OUT_CHAR
	POP HL
	POP BC
	INC HL
	JR .nextchar

; Writes 48-bit real (6 bytes on stack) to (FILE_PTR) | Pascal: Write(f, r:w:d)
WRITE_REAL:
	POP BC
	POP DE
	EXX
	POP HL
	POP DE
	POP BC
	EXX
	PUSH BC
	LD IX,(BUF_POS)
	PUSH DE
	CALL RTOA
	JR FWRITE_BUF_ALIGNED

; Writes 'TRUE' or 'FALSE' to (FILE_PTR) | Pascal: Write(f, bool:w)
WRITE_BOOLEAN:
	POP BC
	POP DE
	PUSH BC
	CALL HL_TO_A
	BIT 0,E
	LD HL,.str_true
	LD C,04H
	JR NZ,FWRITE_RIGHT_ALIGNED
	LD HL,STR_FALSE
	LD C,05H
	JR FWRITE_RIGHT_ALIGNED

; --- 17D1H..17D9H: Boolean literal strings (TRUE/FALSE) ---
.str_true:
	db	'TRUE'
STR_FALSE:
	db	'FALSE'

; Writes stacked Pascal string to (FILE_PTR) | Pascal: Write(f, s:w)
WRITE_STRING:
	CALL HL_TO_A
	LD HL,0002H
	ADD HL,SP
	LD C,(HL)
	INC HL
	CALL FWRITE_RIGHT_ALIGNED
	POP DE
	LD SP,HL
	PUSH DE
	RET

; --- 17EAH ---
; Write length-prefixed inline Pascal string following CALL to (FILE_PTR) via OUT_CHAR
FWRITE_INLINE_STR:
	POP HL
	LD A,(HL)
	INC HL
	OR A
	JR Z,.done
	LD B,A
.char_loop:
	LD A,(HL)
	PUSH BC
	PUSH HL
	CALL OUT_CHAR
	POP HL
	POP BC
	INC HL
	DJNZ .char_loop
.done:
	JP (HL)

; Writes CR+LF to (FILE_PTR) | Pascal: WriteLn
WRITE_CR_NL:
	LD A,0DH
	CALL OUT_CHAR
	LD A,0AH
	JP OUT_CHAR

; --- 1807H ---
TEXT_SEOLN:
	LD DE,010DH			; D=1 (skip blanks/ctrl), E=CR (SeekEoln)
	JR TEXT_EOF_EOLN

; --- 180CH ---
EOLN:
	LD DE,000DH			; D=0 (no skip), E=CR (Eoln)
	JR TEXT_EOF_EOLN

; --- 1811H ---
TEXT_SEOF:
	LD DE,011AH			; D=1 (skip blanks/ctrl), E=^Z (SeekEof)
	JR TEXT_EOF_EOLN

; --- 1816H ---
TEXT_EOF:
	LD DE,001AH			; D=0 (no skip), E=^Z (Eof)
; Shared Eof/Eoln/SeekEof/SeekEoln check on text FIB at HL
TEXT_EOF_EOLN:
	LD (FILE_PTR),HL
	BIT FIB_IN_BIT,(HL)		; file open for input?
	JR Z,.false
.peek_loop:
	PUSH DE
	CALL READ_TEXT			; peek next char (also returns 1AH on CP/M sector EOF)
	POP DE
	CP E				; matches CR (0DH) or ^Z (1AH)?
	JR Z,.true
	CP 1AH				; EOF (^Z) also implies EOLN=TRUE
	JR Z,.true
	CP '!'				; printable non-space char (>= 21H) -> FALSE
	JR NC,.false
	INC D				; D=0 -> return FALSE; D=1 -> consume blank/ctrl & loop
	DEC D
	JR Z,.false
	RES FIB_BUF_VALID,(HL)		; advance past blank/control char
	JR .peek_loop

.true:
	LD HL,0001H			; TRUE
	RET

.false:
	LD HL,0000H			; FALSE
	RET

TYPED_REWRITE:
	db	3EH			; skip-trick prefix (LD A,AFH; swallows next instruction)

; Opens typed/untyped file (FILE_PTR) with record size DE | Pascal: Reset/Rewrite(f, recsize)
TYPED_RESET:
	XOR A
	LD (FIO_FLAG1),A
	LD (FIO_VAR),DE
	CALL TYPED_CLOSE
	LD A,(IO_RES)
	OR A
	RET NZ
	CALL FILE_OPEN
	LD A,(IO_RES)
	OR A
	RET NZ
	LD HL,(FILE_PTR)
	LD (HL),0D0H
	INC HL
	INC HL
	LD (HL),A
	LD DE,0006H
	ADD HL,DE
	LD (HL),A
	INC HL
	LD (HL),A
	LD DE,0024H
	ADD HL,DE
	LD (HL),A
	INC HL
	LD (HL),A
	LD DE,0FFD6H
	ADD HL,DE
	LD A,(FIO_FLAG1)
	OR A
	JR NZ,.rewrite_hdr
	PUSH HL
	LD BC,0004H
	XOR A
	CALL FILE_RW
	POP HL
	INC HL
	INC HL
	LD C,(HL)
	INC HL
	LD B,(HL)
	LD HL,(FIO_VAR)
	OR A
	SBC HL,BC
	RET Z
	LD A,IOERR_REC_LEN
	LD (IO_RES),A
	RET

.rewrite_hdr:
	PUSH HL
	XOR A
	LD (HL),A
	INC HL
	LD (HL),A
	INC HL
	LD DE,(FIO_VAR)
	LD (HL),E
	INC HL
	LD (HL),D
	POP HL
	LD BC,0004H
	LD A,03H
	JP FILE_RW

; Flushes & closes typed/untyped file at HL | Pascal: Close(f)
TYPED_CLOSE:
	LD (FILE_PTR),HL
	LD A,(HL)
	AND 0C0H
	RET Z
	CALL TYPED_WRITE_RECORD
	LD HL,(FILE_PTR)
	LD DE,FIB.FCB.R0
	ADD HL,DE
	XOR A
	LD (HL),A
	INC HL
	LD (HL),A
	LD DE,0FFD4H
	ADD HL,DE
	LD (HL),A
	INC HL
	INC HL
	LD BC,0004H
	LD A,01H
	CALL FILE_RW
	CALL TYPED_WRITE_RECORD
	JP FILE_CLOSE

; Selects typed/untyped file HL; sets IOERR_NOT_OPEN if neither read nor write open
TYPED_SELECT:
	EX (SP),HL
	LD (FIO_PC),HL
	EX (SP),HL
	LD (FILE_PTR),HL
	LD A,(HL)
	AND 0C0H
	RET NZ
IORES_SET_0F:
	LD A,IOERR_NOT_OPEN
	LD (IO_RES),A
	RET

; Reads 1 record from typed file (FILE_PTR) into (HL) | Pascal: Read(f, var)
TYPED_READ_INT:
	LD A,(IO_RES)
	OR A
	RET NZ
	PUSH HL
	CALL UNPACK_DESC
	EX DE,HL
	OR A
	SBC HL,DE
	POP HL
	JR NC,IORES_SET_EOF
	XOR A
	CALL FILE_RW
FIB_INC_RECNO:
	LD HL,(FILE_PTR)
	LD DE,FIB.REC_NO
	ADD HL,DE
	INC (HL)
	RET NZ
	INC HL
	INC (HL)
	RET

IORES_SET_EOF:
	LD A,IOERR_READ_EOF
	LD (IO_RES),A
	RET

; Writes 1 record from (HL) to typed file (FILE_PTR) | Pascal: Write(f, val)
TYPED_WRITE_INT:
	LD A,(IO_RES)
	OR A
	RET NZ
	PUSH HL
	CALL UNPACK_DESC
	OR A
	SBC HL,DE
	LD A,01H
	JR NZ,.write_rec
	LD HL,(FILE_PTR)
	LD DE,FIB.REC_SIZE
	ADD HL,DE
	INC (HL)
	JR NZ,.extend_ok
	INC HL
	INC (HL)
	JR Z,.file_ovf
.extend_ok:
	LD A,03H
.write_rec:
	POP HL
	CALL FILE_RW
	JR FIB_INC_RECNO

.file_ovf:
	POP HL
	LD A,IOERR_FILE_OVF
	LD (IO_RES),A
	RET

FILE_RW:
	LD (FIO_FLAG2),A
	EX DE,HL
FILE_RW_LOOP:
	LD HL,(FILE_PTR)
	BIT FIB_BUF_DIRTY,(HL)
	JR Z,.buf_ready
	RES FIB_BUF_DIRTY,(HL)
	LD A,(FIO_FLAG2)
	BIT 0,A
	JR Z,.read_sec
	INC HL
	INC HL
	LD A,(HL)
	DEC HL
	DEC HL
	OR A
	JR NZ,.read_sec
	LD A,(FIO_FLAG2)
	BIT 1,A
	JR NZ,.buf_ready
	LD A,B
	OR A
	JR NZ,.buf_ready
	LD A,C
	OR A
	JP M,.buf_ready
.read_sec:
	PUSH BC
	PUSH DE
	LD C,BDOS_READRND
	CALL FILE_BDOS
	POP DE
	POP BC
	JR NZ,FILE_RW_EOF_ERR
	LD HL,(FILE_PTR)
.buf_ready:
	LD A,(FIO_FLAG2)
	BIT 0,A
	JR Z,.copy_setup
	SET FIB_BUF_VALID,(HL)
.copy_setup:
	INC HL
	INC HL
	LD A,(HL)
	ADD A,2EH
	PUSH DE
	LD E,A
	LD D,00H
	ADD HL,DE
	POP DE
	SUB 2EH
	CALL FILE_RW_SWAP_DIR
FILE_RW_COPY:
	LDI
	JP PO,FILE_RW_NEXT
	INC A
	JP P,FILE_RW_COPY
	DEC A
FILE_RW_NEXT:
	INC A
	CALL FILE_RW_SWAP_DIR
	LD HL,(FILE_PTR)
	INC HL
	INC HL
	AND 7FH
	LD (HL),A
	JR NZ,.chk_more
	PUSH BC
	PUSH DE
	PUSH HL
	CALL TYPED_WRITE_RECORD
	POP HL
	POP DE
	POP BC
	JR NZ,IORES_SET_WRITE_FULL
	PUSH DE
	LD DE,002BH
	ADD HL,DE
	POP DE
	INC (HL)
	JR NZ,.chk_more
	INC HL
	INC (HL)
.chk_more:
	LD A,B
	OR C
	JP NZ,FILE_RW_LOOP
	EX DE,HL
	RET

FILE_RW_EOF_ERR:
	LD A,IOERR_READ_EOF
	db	01H			; skip-trick prefix (LD BC,0D3EH; swallows next instruction)
IORES_SET_WRITE_FULL:
	LD A,IOERR_WRITE_FULL
	LD (IO_RES),A
	RET

FILE_RW_SWAP_DIR:
	PUSH AF
	LD A,(FIO_FLAG2)
	BIT 0,A
	JR Z,.done
	EX DE,HL
.done:
	POP AF
	RET

; Flushes dirty random-access sector buffer for file HL | Pascal: Flush(f)
FLUSH:
	LD (FILE_PTR),HL
	CALL TYPED_WRITE_RECORD
	RET Z
	JR IORES_SET_WRITE_FULL

TYPED_WRITE_RECORD:
	LD C,22H
	LD HL,(FILE_PTR)
	SET FIB_BUF_DIRTY,(HL)
	BIT FIB_BUF_VALID,(HL)
	RET Z
	RES FIB_BUF_VALID,(HL)
FILE_BDOS:
	LD HL,(FILE_PTR)
	PUSH HL
	PUSH BC
	LD DE,FIB.SEC_BUF
	ADD HL,DE
	EX DE,HL
	LD C,BDOS_SETDMA
	CALL CPM_BDOS
	POP BC
	POP HL
	LD DE,000CH
	ADD HL,DE
	EX DE,HL
	CALL CPM_BDOS
	OR A
	RET

; Seeks typed file (TOS=FIB ptr) to record HL | Pascal: Seek(f, n)
SEEK_TYPED:
	POP BC
	POP DE
	LD (FILE_PTR),DE
	PUSH BC
	PUSH HL
	CALL UNPACK_DESC
	POP DE
	OR A
	SBC HL,DE
	JR C,IORES_SET_0E
	LD HL,(FILE_PTR)
	LD BC,0006H
	ADD HL,BC
	LD C,(HL)
	INC HL
	LD B,(HL)
	INC HL
	LD (HL),E
	INC HL
	LD (HL),D
	CALL MULT32
	LD BC,0004H
	ADD HL,BC
	JR NC,.rec_ok
	INC DE
.rec_ok:
	LD A,L
	AND 7FH
	ADD HL,HL
	EX DE,HL
	ADC HL,HL
	EX DE,HL
	LD D,E
	LD E,H
	LD HL,(FILE_PTR)
	INC HL
	INC HL
	LD (HL),A
	LD BC,002BH
	ADD HL,BC
	LD C,(HL)
	INC HL
	LD B,(HL)
	EX DE,HL
	OR A
	SBC HL,BC
	ADD HL,BC
	RET Z
	PUSH DE
	PUSH HL
	CALL TYPED_WRITE_RECORD
	POP DE
	POP HL
	LD (HL),D
	DEC HL
	LD (HL),E
	RET

IORES_SET_0E:
	LD A,IOERR_SEEK_RANGE
	LD (IO_RES),A
	RET

MULT32:
	PUSH DE
	EXX
	POP HL
	EXX
	LD HL,0000H
	LD D,H
	LD E,L
	LD A,10H
.bit_loop:
	ADD HL,HL
	EX DE,HL
	ADC HL,HL
	EX DE,HL
	EXX
	ADD HL,HL
	EXX
	JR NC,.no_add
	ADD HL,BC
	JR NC,.no_add
	INC DE
.no_add:
	DEC A
	JR NZ,.bit_loop
	RET

; Typed/untyped end-of-file test | Pascal: Eof(f) -> HL (1=at end, 0=more)
EOF_TYPED:
	CALL FILE_LENGTH
	OR A
	SBC HL,DE
	LD HL,0000H
	RET NZ
	INC HL
	RET

; Current record number of typed/untyped file | Pascal: FilePos(f) -> HL
FILE_POS:
	CALL FILE_LENGTH
	EX DE,HL
	RET

UNPACK_DESC:
	LD HL,(FILE_PTR)

; Total records in typed/untyped file | Pascal: FileSize(f) -> HL (DE=cur rec)
FILE_LENGTH:
	LD DE,FIB.REC_SIZE
	ADD HL,DE
	LD E,(HL)
	INC HL
	LD D,(HL)
	INC HL
	PUSH DE
	LD C,(HL)
	INC HL
	LD B,(HL)
	INC HL
	LD E,(HL)
	INC HL
	LD D,(HL)
	POP HL
	RET

REWRITE_UNTYPED:
	db	3EH			; skip-trick prefix (LD A,AFH; swallows next instruction)

; Opens untyped file (FILE_PTR) with 128-byte blocks | Pascal: Reset/Rewrite(f)
UNTYPED_RESET:
	XOR A
	LD (FIO_FLAG1),A
	CALL UNTYPED_CLOSE
	LD A,(IO_RES)
	OR A
	RET NZ
	CALL FILE_OPEN
	LD A,(IO_RES)
	OR A
	RET NZ
	LD HL,(FILE_PTR)
	LD (HL),0C0H
	PUSH HL
	LD DE,FIB.FCB
	ADD HL,DE
	EX DE,HL
	LD C,BDOS_FILESIZE
	CALL CPM_BDOS
	POP HL
	LD DE,002DH
	ADD HL,DE
	XOR A
	LD C,(HL)
	LD (HL),A
	INC HL
	LD B,(HL)
	LD (HL),A
	LD DE,0FFD6H
	ADD HL,DE
	LD (HL),C
	INC HL
	LD (HL),B
	INC HL
	LD (HL),80H
	INC HL
	LD (HL),A
	INC HL
	LD (HL),A
	INC HL
	LD (HL),A
	RET

; Closes untyped file at HL | Pascal: Close(f)
UNTYPED_CLOSE:
	LD (FILE_PTR),HL
	LD A,(HL)
	AND 0C0H
	RET Z
	JP FILE_CLOSE

; BlockWrite(f, buf, count [, result]) via BDOS_WRITERND | Pascal: BlockWrite
BLOCKWRITE:
	LD A,BDOS_WRITERND
	JR BLOCK_RW

; BlockRead(f, buf, count [, result]) via BDOS_READRND | Pascal: BlockRead
BLOCKREAD:
	LD A,BDOS_READRND
BLOCK_RW:
	LD (FIO_FLAG2),A
	LD (FIO_VAR),HL
	XOR A
	LD (HL),A
	INC HL
	LD (HL),A
	POP IX
	POP BC
	POP DE
	POP HL
	PUSH IX
	LD (FILE_PTR),HL
	LD A,(HL)
	AND 0C0H
	JP Z,IORES_SET_0F
.sec_loop:
	LD A,B
	OR C
	JR Z,.done
	PUSH BC
	PUSH DE
	LD C,BDOS_SETDMA
	CALL CPM_BDOS
	LD HL,(FILE_PTR)
	LD DE,FIB.FCB
	ADD HL,DE
	EX DE,HL
	LD A,(FIO_FLAG2)
	LD C,A
	CALL CPM_BDOS
	POP DE
	POP BC
	OR A
	JR NZ,.done
	PUSH DE
	LD HL,(FILE_PTR)
	LD DE,FIB.FCB.R0
	ADD HL,DE
	INC (HL)
	JR NZ,.r0_ok
	INC HL
	INC (HL)
.r0_ok:
	POP DE
	LD HL,0080H			; advance DMA by 128-byte sector
	ADD HL,DE
	EX DE,HL
	LD HL,(FIO_VAR)
	INC (HL)
	JR NZ,.cnt_ok
	INC HL
	INC (HL)
.cnt_ok:
	DEC BC
	JR .sec_loop

.done:
	LD HL,(FILE_PTR)
	LD DE,FIB.FCB.R0
	ADD HL,DE
	LD C,(HL)
	INC HL
	LD B,(HL)
	LD DE,0FFDAH
	ADD HL,DE
	LD (HL),C
	INC HL
	LD (HL),B
	LD DE,0FFFCH
	ADD HL,DE
	LD D,(HL)
	DEC HL
	LD E,(HL)
	EX DE,HL
	OR A
	SBC HL,BC
	RET NC
	EX DE,HL
	LD (HL),C
	INC HL
	LD (HL),B
	RET

; Seeks untyped file (TOS=FIB ptr) to 128-byte block HL | Pascal: Seek(f, n)
SEEK_UNTYPED:
	POP BC
	POP DE
	LD (FILE_PTR),DE
	PUSH BC
	PUSH HL
	CALL UNPACK_DESC
	POP DE
	OR A
	SBC HL,DE
	JP C,IORES_SET_0E
	LD HL,(FILE_PTR)
	LD BC,0008H
	ADD HL,BC
	LD (HL),E
	INC HL
	LD (HL),D
	LD BC,0024H
	ADD HL,BC
	LD (HL),E
	INC HL
	LD (HL),D
	RET

; Deletes CP/M disk file at FIB HL | Pascal: Erase(f)
ERASE:
	CALL HL_TO_FPOINTER
	RET NZ
	LD DE,000CH
	ADD HL,DE
	EX DE,HL
	LD C,BDOS_DELETE
	CALL CPM_BDOS
	INC A
	RET NZ
	JR CHAIN_FILE_NOT_FOUND

; Renames disk file at FIB HL to stacked string | Pascal: Rename(f, newname)
RENAME:
	POP IY
	LD HL,(BUF_POS)
	LD B,10H
	CALL POP_STRING_TO_HL
	XOR A
	LD (DE),A
	POP HL
	PUSH IY
	CALL HL_TO_FPOINTER
	RET NZ
	PUSH HL
	CALL PARSE_FN
	POP HL
	PUSH HL
	LD DE,001CH
	ADD HL,DE
	EX DE,HL
	LD HL,DEFAULT_FCB
	LD BC,000CH
	LDIR
	POP HL
	LD DE,000CH
	ADD HL,DE
	PUSH HL
	EX DE,HL
	LD C,BDOS_RENAME
	CALL CPM_BDOS
	POP DE
	INC A
	JR Z,CHAIN_FILE_NOT_FOUND
	LD HL,DEFAULT_FCB
	LD BC,0024H
	LDIR
	RET

CHAIN_FILE_NOT_FOUND:
	LD A,IOERR_NOT_FOUND
CHAIN_SET_IORES:
	LD (IO_RES),A
	RET

; Pascal Execute(f) / Chain(f): open file, relocate CHAIN_EXEC_STUB to IO_VEC_TBL (00B0H) and run
EXECUTE_FILE:
	db	03Eh			; skip-trick prefix (LD A, 0AFh; swallows XOR A -> .COM at 0100H)
CHAIN_FILE:
	XOR A				; A=00h -> CHAIN (.CHN at (0101H), keeping runtime)
	LD (FIO_FLAG1),A
	CALL HL_TO_FPOINTER
	RET NZ
	LD A,(STAND_ALONE)
	OR A
	LD A,IOERR_NO_CHAIN
	JR Z,CHAIN_SET_IORES
	LD HL,(FILE_PTR)
	LD DE,FIB.FCB
	ADD HL,DE
	LD DE,DEFAULT_FCB
	LD BC,0024H
	LDIR
	LD DE,DEFAULT_FCB
	LD C,BDOS_OPEN
	CALL CPM_BDOS
	INC A
	JR Z,CHAIN_FILE_NOT_FOUND
	LD HL,CHAIN_EXEC_STUB
	LD DE,IO_VEC_TBL
	LD BC,CHAIN_EXEC_STUB_END-CHAIN_EXEC_STUB
	LDIR
	LD DE,0100H
	LD A,(FIO_FLAG1)
	OR A
	JR NZ,.load_addr_ok
	LD DE,(0101H)			; CHAIN target = byte after JP at 0100H (keeps runtime)
.load_addr_ok:
	LD SP,0100H
	JP IO_VEC_TBL			; execute relocated CHAIN_EXEC_STUB at 00B0H

; ============================================================================
; CHAIN / EXECUTE relocatable loader stub (25 B, 1C2DH..1C45H)
; Copied via LDIR to IO_VEC_TBL (00B0H..00C8H) so it survives overwriting 0100H.
; Reads DEFAULT_FCB sequentially into DE (0100H for EXECUTE, (0101H) for CHAIN),
; then jumps via relative JR (+37H -> 00C9H+37H = 0100H) to start the program.
; ============================================================================
CHAIN_EXEC_STUB:
	DISP	IO_VEC_TBL
.read_loop:
	PUSH DE
	LD C,BDOS_SETDMA
	CALL CPM_BDOS
	LD DE,DEFAULT_FCB
	LD C,BDOS_READSEQ
	CALL CPM_BDOS
	POP DE
	LD HL,0080H			; advance DMA by 128-byte sector
	ADD HL,DE
	EX DE,HL
	OR A
	JR Z,.read_loop
	JR 0100H			; relocated to 00B0H -> jumps to 0100H
	ENT
CHAIN_EXEC_STUB_END:

HL_TO_FPOINTER:
	LD (FILE_PTR),HL
	LD A,(HL)
	AND 0FH
	RET Z
	LD A,IOERR_LOGICAL_DEV
	LD (IO_RES),A
	RET

; Loads overlay procedure/function code from .000..099 file into memory.
; In:  HL = start_rec (0-based 128B sector), DE = sec_count, top-of-stack = stub+3
; Stub layout at stub+00h: CALL OVERLAY_LOAD (3B), cached_rec (2B), name (11B), code...
OVERLAY_LOAD:
	LD (FIO_VAR),HL
	LD (FIO_FLAG1),DE
	EX DE,HL
	POP HL
	LD (FILE_PTR),HL
	LD C,(HL)
	LD (HL),E
	INC HL
	LD B,(HL)
	LD (HL),D
	EX DE,HL
	OR A
	SBC HL,BC
	JR Z,.overlay_loaded
	EX DE,HL
	INC HL
	LD DE,DEFAULT_FCB
	LD A,(OVR_DRV)
	LD (DE),A
	INC DE
	LD BC,000BH
	LDIR
	LD B,18H
	XOR A
.fill:
	LD (DE),A
	INC DE
	DJNZ .fill
	PUSH HL
	LD DE,DEFAULT_FCB
	LD C,BDOS_OPEN
	CALL CPM_BDOS
	POP DE
	INC A
	JR Z,OVERLAY_LOAD_ERR
	LD HL,(FIO_VAR)
	LD (DEFAULT_FCB_R0),HL
	LD BC,(FIO_FLAG1)
.sec_loop:
	PUSH BC
	PUSH DE
	LD C,BDOS_SETDMA
	CALL CPM_BDOS
	LD DE,DEFAULT_FCB
	LD C,BDOS_READRND
	CALL CPM_BDOS
	POP DE
	POP BC
	OR A
	JR NZ,OVERLAY_LOAD_ERR
	LD HL,(DEFAULT_FCB_R0)
	INC HL
	LD (DEFAULT_FCB_R0),HL
	LD HL,0080H			; advance DMA by 128-byte sector
	ADD HL,DE
	EX DE,HL
	DEC BC
	LD A,B
	OR C
	JR NZ,.sec_loop
	LD DE,DEFAULT_FCB
	LD C,BDOS_CLOSE
	CALL CPM_BDOS
.overlay_loaded:
	LD HL,(FILE_PTR)
	LD DE,FIB.FCB.NAME		; +13 bytes: 2B cached_rec + 11B filename -> stub+10h
	ADD HL,DE
	JP (HL)

OVERLAY_LOAD_ERR:
	LD IX,(FILE_PTR)
	LD A,ERR_OVERLAY_READ
	JP EXEC_ERROR

; Sets overlay drive (0=default, 1=A:..16=P:) | Pascal: OvDrive(HL)
OVDRIVE:
	CALL HL_TO_A
	CP 11H
	RET NC
	LD (OVR_DRV),A
	RET

; Allocates DE bytes on heap and stores ptr in (HL) | Pascal: New(p) / GetMem(p, DE)
HEAP_ALLOC:
	PUSH HL
	LD HL,(HEAP_PTR)
	PUSH HL
	ADD HL,DE
	LD (HEAP_PTR),HL
	LD DE,(RECUR_PTR)
	OR A
	SBC HL,DE
	POP DE
	POP HL
	JR NC,RAISE_HEAP_STACK
STORE_DE_AT_HL:
	LD (HL),E
	INC HL
	LD (HL),D
	RET

RAISE_HEAP_STACK:
	LD A,ERR_HEAP_STACK
	JP EXEC_ERROR_PC

; Saves current HEAP_PTR into (HL) | Pascal: Mark(p)
SAVE_HEAP:
	LD DE,(HEAP_PTR)
	JR STORE_DE_AT_HL

; Restores HEAP_PTR from (HL) | Pascal: Release(p)
RESTORE_HEAP:
	LD E,(HL)
	INC HL
	LD D,(HL)
	LD (HEAP_PTR),DE
	RET

; Free memory between HEAP_PTR and min(SP, RECUR_PTR) | Pascal: MemAvail -> HL
MEMAVAIL:
	LD HL,0000H
	ADD HL,SP
	LD DE,(RECUR_PTR)
	OR A
	SBC HL,DE
	ADD HL,DE
	JR C,.sp_lower
	EX DE,HL
.sp_lower:
	LD DE,(HEAP_PTR)
	OR A
	SBC HL,DE
	RET

; Pascal Str(real, s): format real via WRITE_REAL into string buffer (STR_FIB_DUMMY)
REAL_TO_STR:
	db	3EH			; skip-trick prefix (LD A,AFH; swallows next instruction)

; --- 1D22H ---
; Pascal Str(int, s): format integer via WRITE_INTEGER into string buffer
INT_TO_STR:
	XOR A
	LD C,A
	LD (FIO_FLAG1),HL
	XOR A
	LD (HL),A
	LD (IO_RES),A
	LD A,B
	LD (STR_VAL_TMP),A
	LD HL,(FILE_PTR)
	LD (OLD_FILE_PTR),HL
	LD HL,STR_FIB_DUMMY
	LD (FILE_PTR),HL
	POP HL
	LD (FIO_PC),HL
	POP HL
	INC C
	DEC C
	JR NZ,.fmt_real
	CALL WRITE_INTEGER
	JR STR_VAL_RESTORE_FIB

.fmt_real:
	CALL WRITE_REAL
STR_VAL_RESTORE_FIB:
	LD HL,(OLD_FILE_PTR)
	LD (FILE_PTR),HL
	LD HL,(FIO_PC)
	JP (HL)

; Pascal Val(s, real, code): parse string via READ_REAL using STR_FIB_DUMMY
STR_TO_REAL:
	db	3EH			; skip-trick prefix (LD A,AFH; swallows next instruction)

; --- 1D58H ---
; Pascal Val(s, int, code): parse string via READ_INTEGER using STR_FIB_DUMMY
STR_TO_INT:
	XOR A
	LD (VAL_TYPE_FLAG),A
	LD (FIO_FLAG1),HL
	LD HL,(FILE_PTR)
	LD (OLD_FILE_PTR),HL
	LD HL,STR_FIB_DUMMY
	LD (FILE_PTR),HL
	POP HL
	LD (FIO_PC),HL
	POP HL
	LD (STR_VAL_TMP),HL
	LD HL,DEFAULT_FCB
	LD B,1EH
	CALL POP_STRING_TO_HL
	XOR A
	LD (DE),A
	LD HL,(STR_VAL_TMP)
	LD A,(VAL_TYPE_FLAG)
	OR A
	JR NZ,.parse_real
	CALL READ_INTEGER
	JR .chk_err

.parse_real:
	CALL READ_REAL
.chk_err:
	LD HL,IO_RES
	LD A,(HL)
	LD (HL),00H
	OR A
	LD H,A
	LD L,A
	JR Z,.store_code
	PUSH IX
	POP HL
	LD DE,DEFAULT_FCB
	SBC HL,DE
.store_code:
	EX DE,HL
	LD HL,(FIO_FLAG1)
	LD (HL),E
	INC HL
	LD (HL),D
	JR STR_VAL_RESTORE_FIB

STR_FIB_DUMMY:
	dw	00C6H			; pseudo-FIB for STR/VAL (in+out, dev 6)

; --- 1DACH ---
RANDOMIZE:
	LD A,R
	LD (RND_SEED_HI+1),A		; seed top byte of 32-bit RND_SEED (00D8H..00DBH) from Z80 R reg
	RET

; --- 1DB2H ---
; Fill(Dest, Count, Value): fill BC bytes at HL with E (using overlapping LDIR)
FILL_DEST:
	EX DE,HL
	POP IX
	POP BC
	POP HL
	LD A,B
	OR C
	JR Z,BLOCK_RET_IX
	LD (HL),E
	DEC BC
	LD A,B
	OR C
	JR Z,BLOCK_RET_IX
	LD D,H
	LD E,L
	INC DE
BLOCK_LDIR_RET:
	LDIR
BLOCK_RET_IX:
	JP (IX)

; --- 1DC8H ---
; Move(Source, Dest, Count): overlap-safe block copy (LDIR if Src>=Dst, LDDR if Src<Dst)
MOVE:
	LD B,H
	LD C,L
	POP IX
	POP DE
	POP HL
	LD A,B
	OR C
	JR Z,BLOCK_RET_IX
	SBC HL,DE
	ADD HL,DE
	JR NC,BLOCK_LDIR_RET
	DEC BC
	ADD HL,BC
	EX DE,HL
	ADD HL,BC
	EX DE,HL
	INC BC
	LDDR
	JP (IX)

; Positions cursor at (X, Y) = (TOS, HL) (0-based) | Pascal: GotoXY(x, y)
GOTOXY:
	POP BC
	POP DE
	PUSH BC
	CALL HL_TO_A
	RET C
	LD B,A
	EX DE,HL
	CALL HL_TO_A
	RET C
	LD E,A
	LD D,B
	JP CRT_GOTOXY

; Calls CP/M BIOS entry DE (0=BOOT, 1=WBOOT, 2=CONST, ...) | Pascal: Bios(fn)
BIOS_CALL:
	LD HL,(CPM_WBOOT_VEC)
	ADD HL,DE
	ADD HL,DE
	ADD HL,DE
	JP (HL)

; Returns and clears last I/O error code | Pascal: IOResult -> HL
IORES:
	LD HL,IO_RES
	LD A,(HL)
	LD (HL),00H
	LD L,A
	LD H,00H
	RET

; {$U+} RST 38H user-interrupt poll: if key is ^C (03h), pop caller PC into IX and abort
RST38_HANDLER:
	CALL DRV_CONSTAT
	LD A,H
	OR L
	RET Z
	LD A,(CBREAK_FLAG)
	PUSH AF
	XOR A
	LD (CBREAK_FLAG),A
	CALL DRV_CONIN
	POP AF
	LD (CBREAK_FLAG),A
	LD A,L
	CP CTRL_C			; ^C?
	RET NZ
	POP IX
	JR USER_BREAK_ERR

; ^C caught inside DRV_CONIN during file I/O (FIO_PC holds caller PC)
CONIN_BREAK_ERR:
	LD IX,(FIO_PC)
; User interrupt error: D=0 (user interrupt), E=1 (code 01)
USER_BREAK_ERR:
	LD DE,0001H
	JR RUNTIME_ERR_DISPATCH

; Checks IO_RES after I/O call; aborts via RUNTIME_ERR_DISPATCH if nonzero
IORES_CHECK:
	LD A,(IO_RES)
	OR A
	RET Z
	POP IX
	LD E,A
	LD D,01H
	JR RUNTIME_ERR_DISPATCH

EXEC_ERROR_PC:
	POP IX
EXEC_ERROR:
	LD E,A
	LD D,02H
; Common runtime error entry: compute relative PC, reset I/O tables, invoke user ErrorPtr (00E9H)
RUNTIME_ERR_DISPATCH:
	PUSH DE
	CALL INIT_IO_TABLES
	POP DE
	XOR A
	LD (CBREAK_FLAG),A
	LD HL,(REL_ERR_POS)
	LD A,H
	OR L
	PUSH IX
	POP HL
	LD BC,(PROG_START)
	SBC HL,BC
	LD BC,0015H
	ADD HL,BC
	LD (REL_ERR_POS),HL
	OR A
	JR NZ,.print_runtime_err
	PUSH DE
	PUSH DE
	PUSH HL
	CALL ERR_ENTRY
	POP DE
; Print runtime error: D = error class (0=user interrupt ^C, 1=I/O error, 2=execution error), E = error code, (REL_ERR_POS) = relative PC
.print_runtime_err:
	LD A,D
	OR A
	JR NZ,.chk_io_err
	CALL WRITE_STRINGZ
	db	'^C', 0DH, 0AH, 'USER INTERRUPT', 00H
	JR .err_pc

.chk_io_err:
	DEC A
	JR NZ,.exec_err
	CALL WRITE_STRINGZ
	db	'I/O', 00H
	JR .err_code

.exec_err:
	CALL WRITE_STRINGZ
	db	'EXECUTION', 00H
.err_code:
	CALL WRITE_STRINGZ
	db	' ERROR ', 00H
	LD A,E
	CALL WRITE_HEX_BYTE
.err_pc:
	CALL WRITE_STRINGZ
	db	' AT PC=', 00H
	LD HL,(REL_ERR_POS)
	CALL WRITE_HEX_WORD
	JR PRINT_TERMINATED

ERR_OUT_OF_MEM:
	CALL WRITE_STRINGZ
	db	'INSUFFICIENT MEMORY', 00H
PRINT_TERMINATED:
	CALL WRITE_STRINGZ
	db	0DH, 0AH, 'Program terminated', 0DH, 0AH, 00H

; Program exit: calls VEC_PP_EXIT if set, then warm-boots or returns to PPAS monitor
EXIT_STUB:
	LD HL,(VEC_PP_EXIT)
	LD A,H
	OR L
	CALL NZ,JP_HL
	LD A,(STAND_ALONE)
	OR A
	JP Z,MONITOR.REENTER
	JP CPM_WBOOT			; exit program (CP/M warm boot)

; Default ErrorPtr target (no user ErrorPtr installed): discard (err_no, err_ofs) and return
ERR_DEFAULT_HANDLER:
	POP HL
	POP DE
	POP DE
	JP (HL)
