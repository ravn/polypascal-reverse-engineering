; ============================================================================
; 08_COMPILER_GEN.ASM -- Compiler: Codegen Emitters, Symtab, Lexer & Errors (61C6H..695CH)
; ============================================================================


; --- 61C6H ---
EMIT_INLINE_BYTES:
	EX (SP),HL
	PUSH BC
	LD B,(HL)
	INC HL
_loop:
	LD A,(HL)
	CALL EMIT_BYTE
	INC HL
	DJNZ _loop
	POP BC
	EX (SP),HL
	RET

EMIT_STR_WITH_LEN:
	LD A,C
	CALL EMIT_BYTE
EMIT_STR_BYTES:
	LD HL,7100H
	INC C
_loop:
	DEC C
	RET Z
	LD A,(HL)
	INC HL
	CALL EMIT_BYTE
	JR _loop

EMIT_PUSH_HL:
	LD A,0E5H
	JR EMIT_BYTE

EMIT_POP_HL:
	LD A,0E1H
	JR EMIT_BYTE

EMIT_JP_OP:
	LD A,0C3H
	JR EMIT_BYTE

EMIT_WORD_DE:
	LD A,E
	CALL EMIT_BYTE
	LD A,D
	JR EMIT_BYTE

; --- 61F8H ---
EMIT_JP:
	LD A,0C3H
	JR EMIT_OP_WORD

; --- 61FCH ---
EMIT_CALL:
	LD A,0CDH
	JR EMIT_OP_WORD

; --- 6200H ---
EMIT_LD_BC:
	LD A,01H
	JR EMIT_OP_WORD

; --- 6204H ---
EMIT_LD_DE:
	LD A,11H
	JR EMIT_OP_WORD

; --- 6208H ---
EMIT_LD_HL:
	LD A,21H
EMIT_OP_WORD:
	CALL EMIT_BYTE

; --- 620DH ---
EMIT_WORD:
	LD A,L
	CALL EMIT_BYTE
	LD A,H

; --- 6212H ---
EMIT_BYTE:
	PUSH BC
	LD B,A
	LD A,(7180H)
	OR A
	JR NZ,_skip
	LD (IY+0),B
_skip:
	INC IY
	OR A
	JR Z,_skip3
	PUSH HL
	PUSH DE
	DEC A
	JR Z,_skip2
	PUSH IY
	POP DE
	DEC DE
	LD HL,(REL_ERR_POS)
	OR A
	SBC HL,DE
	COMP_ERR_Z 200		; Monitor FIND: target PC reached (03_MONITOR.ASM)
	JR _next

_skip2:
	CALL WRITE_COM_BYTE
_next:
	POP DE
	POP HL
_skip3:
	POP BC

; --- 623DH ---
CHECK_MEM_OVERFLOW:
	PUSH HL
	PUSH DE
	PUSH IY
	POP DE
	LD A,(7180H)
	OR A
	JR Z,_skip
	LD DE,(727DH)
	DEC A
	JR NZ,_skip
	LD DE,(727FH)
	LD A,(71A2H)
	OR A
	JR Z,_skip
	LD DE,(7284H)
_skip:
	LD HL,(7211H)
	SCF
	SBC HL,DE
	COMP_ERR_C 69		; Buffer overflow (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	PUSH IY
	POP DE
	LD HL,(7188H)
	DEC H
	DEC H
	SBC HL,DE
	COMP_ERR_C 70		; Memory overflow (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	POP DE
	POP HL
	RET

WRITE_COM_BYTE:
	LD HL,7279H
	SET 1,(HL)
	BIT 0,(HL)
	JR Z,_skip
	RES 0,(HL)
	PUSH BC
	CALL READ_COM_SECTOR
	POP BC
_skip:
	LD A,(727AH)
	LD E,A
	LD D,00H
	LD HL,7000H
	ADD HL,DE
	LD (HL),B
	INC A
	JP P,_skip2
	CALL FLUSH_COM_BUFFER
	LD HL,(71E8H)
	INC HL
	LD (71E8H),HL
	XOR A
_skip2:
	LD (727AH),A
	RET

ALLOC_DATA_MEM:
	LD HL,(7188H)
	OR A
	SBC HL,DE
	COMP_ERR_C 70		; Memory overflow (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	LD (7188H),HL
	JR CHECK_MEM_OVERFLOW

PATCH_WORD_HERE:
	PUSH IY
	POP DE
PATCH_WORD:
	LD A,(7180H)
	DEC A
	JR Z,_skip
	PUSH IY
	PUSH HL
	POP IY
	CALL EMIT_WORD_DE
	POP IY
	RET

_skip:
	PUSH BC
	PUSH DE
	PUSH HL
	LD HL,(727DH)
	LD A,(7281H)
	LD B,A
	INC B
_loop:
	DEC B
	JR Z,_skip3
	LD E,(HL)
	INC HL
	LD D,(HL)
	EX (SP),HL
	OR A
	SBC HL,DE
	ADD HL,DE
	EX (SP),HL
	JR C,_skip2
	INC HL
	INC HL
	INC HL
	JR _loop

_skip2:
	DEC HL
	EX DE,HL
	LD L,B
	LD H,00H
	ADD HL,HL
	ADD HL,HL
	LD B,H
	LD C,L
	ADD HL,DE
	LD D,H
	LD E,L
	DEC HL
	INC DE
	INC DE
	INC DE
	LDDR
	INC HL
_skip3:
	POP DE
	LD (HL),E
	INC HL
	LD (HL),D
	INC HL
	POP DE
	LD (HL),E
	INC HL
	LD (HL),D
	POP BC
	LD HL,7281H
	INC (HL)
	RET NZ
	XOR A
	JR APPLY_PATCH_TBL

FLUSH_PATCH_TBL:
	LD A,(7281H)
	OR A
	RET Z
APPLY_PATCH_TBL:
	PUSH BC
	PUSH DE
	PUSH IY
	LD B,A
	LD HL,(727DH)
_loop:
	PUSH BC
	LD E,(HL)
	INC HL
	LD D,(HL)
	INC HL
	PUSH HL
	EX DE,HL
	CALL SET_CODE_PTR
	POP HL
	LD B,(HL)
	INC HL
	PUSH HL
	CALL WRITE_COM_BYTE
	POP HL
	LD B,(HL)
	INC HL
	PUSH HL
	CALL WRITE_COM_BYTE
	POP HL
	POP BC
	DJNZ _loop
	POP HL
	POP DE
	POP BC

; --- 6338H ---
SET_CODE_PTR:
	PUSH HL
	POP IY
	LD A,(7180H)
	DEC A
	RET NZ
	PUSH DE
	PUSH BC
	LD DE,(7182H)
	OR A
	SBC HL,DE
	LD A,L
	AND 7FH
	LD (727AH),A
	ADD HL,HL
	LD L,H
	RLA
	AND 01H
	LD H,A
	LD DE,(727BH)
	ADD HL,DE
	LD DE,(71E8H)
	OR A
	SBC HL,DE
	ADD HL,DE
	JR Z,_exit
	PUSH HL
	CALL FLUSH_COM_BUFFER
	POP HL
	LD (71E8H),HL
_exit:
	POP BC
	POP DE
	RET

READ_COM_SECTOR:
	LD C,21H
	JR COM_SECTOR_IO

; --- 6373H ---
FLUSH_COM_BUFFER:
	LD HL,7279H
	SET 0,(HL)
	BIT 1,(HL)
	RET Z
	RES 1,(HL)
	LD C,22H
COM_SECTOR_IO:
	PUSH BC
	LD DE,7000H
	LD C,BDOS_SETDMA
	CALL BDOS_WRAPPER
	POP BC
	LD DE,71C7H
	CALL BDOS_WRAPPER
	OR A
	RET Z
	DEC A
	RET Z
	CP 03H
	RET Z
	COMP_ERR 250		; Disk/output write error (03_MONITOR.ASM)
PUSH_DESC2:
	EXX
	LD DE,7202H
	JR PUSH_DESC_COMMON

PUSH_DESC1:
	EXX
	LD DE,71F5H
PUSH_DESC_COMMON:
	POP HL
	LD (7273H),HL
	LD HL,0FFF3H
	ADD HL,SP
	LD SP,HL
	EX DE,HL
	LD BC,000DH
	LDIR
DESC_STACK_RET:
	LD HL,(7273H)
	PUSH HL
	EXX
	RET

POP_DESC2:
	EXX
	LD DE,7202H
	JR POP_DESC_COMMON

POP_DESC1:
	EXX
	LD DE,71F5H
POP_DESC_COMMON:
	POP HL
	LD (7273H),HL
	LD HL,0000H
	ADD HL,SP
	LD BC,000DH
	LDIR
	LD SP,HL
	JR DESC_STACK_RET

PEEK_DESC2:
	EXX
	LD DE,7202H
	JR PEEK_DESC_COMMON

PEEK_DESC1:
	EXX
	LD DE,71F5H
PEEK_DESC_COMMON:
	LD HL,0002H
	ADD HL,SP
	LD BC,000DH
	LDIR
	EXX
	RET

SYM_PUT_PC:
	PUSH IY
	POP DE
SYM_PUT_WORD:
	LD A,D
	CALL SYM_PUT_BYTE
	LD A,E
SYM_PUT_BYTE:
	PUSH HL
	LD HL,(7211H)
	LD (HL),A
	DEC HL
	LD (7211H),HL
	POP HL
	JP CHECK_MEM_OVERFLOW

PARSE_NEW_IDENT:
	LD A,(IX+0)
	CALL IS_IDENT_START
PARSE_NEW_IDENT_CHK:
	COMP_ERR_C 55		; Ulovligt tegn i identifier (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	CALL CHECK_DUP_IDENT
STORE_IDENT_NAME:
	CALL SCAN_KW_TABLE
	LD A,(IX+0)
_loop:
	CP 'a'
	JR C,_skip
	CP 'z'+1
	JR NC,_skip
	SUB 20H
_skip:
	CALL SYM_PUT_BYTE
	INC IX
	LD A,(IX+0)
	CALL IS_IDENT_CHAR
	JR NC,_loop
	LD HL,(7211H)
	INC HL
	SET 7,(HL)
	JP SKIP_WS_AND_COMMENTS

PARSE_IDENT_NODUP:
	LD A,(IX+0)
	CALL IS_IDENT_START
	COMP_ERR_C 55		; Ulovligt tegn i identifier (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	JR STORE_IDENT_NAME

SYM_LINK_ENTRY:
	LD HL,(7213H)
	LD DE,(7211H)
	OR A
	SBC HL,DE
	EX DE,HL
	CALL SYM_PUT_WORD
	LD HL,(7211H)
	LD (7213H),HL
	RET

SYM_FIND_LOCAL:
	LD HL,(7219H)
	JR SYM_FIND_COMMON

SYM_FIND_GLOBAL:
	LD HL,(7215H)
SYM_FIND_COMMON:
	LD (721BH),HL
	LD A,(725EH)
	CP C
	JR Z,_skip5
	LD A,C
	LD (725EH),A
	LD HL,(7213H)
_loop:
	LD DE,(721BH)
	XOR A
	SBC HL,DE
	ADD HL,DE
	JR NZ,_skip
	XOR A
	LD (725FH),A
	DEC A
	RET

_skip:
	INC HL
	LD E,(HL)
	INC HL
	LD D,(HL)
	ADD HL,DE
	LD A,(HL)
	OR A
	JR Z,_loop
	DEC HL
	LD A,(HL)
	INC HL
	CP C
	JR NZ,_loop
	PUSH IX
	POP DE
	PUSH BC
	PUSH HL
	DEC HL
	DEC HL
_loop2:
	LD B,(HL)
	LD A,(DE)
	DEC HL
	INC DE
	LD C,B
	RES 7,B
	CP 'a'
	JR C,_skip2
	CP 'z'+1
	JR NC,_skip2
	SUB 20H
_skip2:
	CP B
	JR NZ,_skip3
	BIT 7,C
	JR Z,_loop2
	LD A,(DE)
	CALL IS_IDENT_CHAR
	JR C,_skip4
_skip3:
	POP HL
	POP BC
	JR _loop

_skip4:
	LD (7260H),HL
	LD (7262H),DE
	POP HL
	POP BC
	LD A,(HL)
	LD (725FH),A
_skip5:
	LD HL,(7260H)
	LD DE,(7262H)
	LD A,(725FH)
	CP B
	RET

MATCH_SYM:
	CALL SYM_FIND_GLOBAL
	RET NZ
	JR ADVANCE_IX_SKIP_WS

; --- 64D0H ---
MATCH_KW_TBL:
	EX (SP),HL
	LD C,(HL)
	INC HL
	LD E,(HL)
	INC HL
	LD D,(HL)
	INC HL
	EX (SP),HL
	EX DE,HL
MATCH_KW_TBL_HL:
	CALL MATCH_KW_HL
	RET Z
	DEC HL
_loop:
	BIT 7,(HL)
	INC HL
	JR Z,_loop
	LD B,00H
	ADD HL,BC
	LD A,(HL)
	OR A
	JR NZ,MATCH_KW_TBL_HL
	DEC A
	RET

; --- 64ECH ---
MATCH_KW_EXACT:
	EX (SP),HL
	LD E,(HL)
	INC HL
	LD D,(HL)
	INC HL
	EX (SP),HL
	EX DE,HL
MATCH_KW_HL:
	PUSH IX
	POP DE
	LD A,(HL)
	CALL IS_IDENT_START
	JR C,_skip
	CALL CMP_KW_STR
	RET NZ
	LD A,(DE)
	CALL IS_IDENT_CHAR
	JR C,ADVANCE_IX_SKIP_WS
	OR A
	RET

_skip:
	CALL CMP_KW_STR
	RET NZ
ADVANCE_IX_SKIP_WS:
	PUSH DE
	POP IX
	JP SKIP_WS_AND_COMMENTS

CMP_KW_STR:
	PUSH BC
_loop:
	LD B,(HL)
	LD A,(DE)
	INC HL
	INC DE
	LD C,B
	RES 7,B
	CP 'a'
	JR C,_skip
	CP 'z'+1
	JR NC,_skip
	SUB 20H
_skip:
	CP B
	JR NZ,_exit
	BIT 7,C
	JR Z,_loop
	XOR A
_exit:
	POP BC
	RET

; --- 652EH ---
SCAN_KW_TABLE:
	LD HL,6C03H
_loop:
	LD C,(HL)
	INC C
	RET Z
	DEC C
	INC HL
	LD E,(HL)
	INC HL
	LD D,(HL)
	INC HL
	PUSH HL
	EX DE,HL
	CALL MATCH_KW_TBL_HL
	POP HL
	JR NZ,_loop
	COMP_ERR 91		; Reserveret ord (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
CHECK_DUP_IDENT:
	LD A,(722FH)
	LD C,A
	CALL SYM_FIND_LOCAL
	LD A,(725FH)
	OR A
	RET Z
	COMP_ERR 4		; Dubleret identifier (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
MATCH_LBRACK:
	LD A,5BH
	CALL MATCH_CHAR
	RET Z
	LD A,(IX+0)
	CP '('
	RET NZ
	LD A,(IX+1)
	CP '.'
	RET NZ
ADVANCE_2_SKIP_WS:
	INC IX
	JP NEXT_CHAR_SKIP_WS

MATCH_RBRACK:
	LD A,5DH
	CALL MATCH_CHAR
	RET Z
	LD A,(IX+0)
	CP '.'
	RET NZ
	LD A,(IX+1)
	CP ')'
	RET NZ
	JR ADVANCE_2_SKIP_WS

MATCH_COLON:
	LD A,3AH
	JR MATCH_CHAR

MATCH_SEMI:
	LD A,3BH
	JR MATCH_CHAR

MATCH_COMMA:
	LD A,2CH
	JR MATCH_CHAR

MATCH_DOT:
	LD A,2EH
	JR MATCH_CHAR

MATCH_LPAREN:
	LD A,28H
	JR MATCH_CHAR

MATCH_RPAREN:
	LD A,29H
	JR MATCH_CHAR

MATCH_EQ:
	LD A,3DH
	JR MATCH_CHAR

MATCH_CARET:
	LD A,5EH
MATCH_CHAR:
	CP (IX+0)
	RET NZ
	JP NEXT_CHAR_SKIP_WS

EXPECT_LBRACK:
	CALL MATCH_LBRACK
	RET Z
	COMP_ERR 56		; '[' eller '(.' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_RBRACK:
	CALL MATCH_RBRACK
	RET Z
	COMP_ERR 57		; ']' eller '.)' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_COLON:
	CALL MATCH_COLON
	RET Z
	COMP_ERR 58		; ':' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_SEMI:
	CALL MATCH_SEMI
	RET Z
ERR_SEMI_EXP:
	COMP_ERR 59		; ';' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_STMT_SEMI:
	CALL MATCH_SEMI
	RET Z
	LD A,(7236H)
	OR A
	JR Z,ERR_SEMI_EXP
	COMP_ERR 60		; Syntaksfejl eller ukendt identifier i sætning (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_COMMA:
	CALL MATCH_COMMA
	RET Z
	COMP_ERR 61		; ',' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_LPAREN:
	CALL MATCH_LPAREN
	RET Z
	COMP_ERR 62		; '(' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_RPAREN:
	CALL MATCH_RPAREN
	RET Z
	COMP_ERR 63		; ')' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_EQ:
	CALL MATCH_EQ
	RET Z
	COMP_ERR 64		; '=' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_ASSIGN:
	CALL MATCH_KW_EXACT
	dw	KW_6C75		; expected keyword string
	RET Z
	COMP_ERR 65		; ':=' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_OF:
	CALL MATCH_KW_EXACT
	dw	KW_6C50		; expected keyword string
	RET Z
	COMP_ERR 66		; OF forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
NEXT_CHAR_SKIP_WS:
	CALL GET_SRC_CHAR

; --- 660BH ---
SKIP_WS_AND_COMMENTS:
	XOR A
	LD (7236H),A
	DEC A
	LD (725EH),A
	LD A,(IX+0)
	OR A
	JR Z,NEXT_CHAR_SKIP_WS
	CP ' '
	JR Z,NEXT_CHAR_SKIP_WS
	CP 09H
	JR Z,NEXT_CHAR_SKIP_WS
	CP '('
	JR Z,_skip
	CP '{'
	JR Z,_skip2
_loop:
	XOR A
	RET

_skip:
	LD A,(IX+1)
	CP '*'
	JR NZ,_loop
	CALL GET_SRC_CHAR
_skip2:
	PUSH BC
	LD B,(IX+0)
	LD A,(IX+1)
	CP '$'
	JR Z,_skip4
_loop2:
	CALL GET_SRC_CHAR
_loop3:
	LD A,B
	CP '*'
	LD A,(IX+0)
	JR NZ,_skip3
	CP B
	JR NZ,_loop2
	LD A,(IX+1)
	CP ')'
	JR NZ,_loop2
	CALL GET_SRC_CHAR
	JR _next

_skip3:
	CP '}'
	JR NZ,_loop2
_next:
	POP BC
	JR NEXT_CHAR_SKIP_WS

_skip4:
	PUSH BC
	PUSH DE
	PUSH HL
	CALL GET_SRC_CHAR
_loop4:
	CALL GET_SRC_CHAR
	LD A,(IX+0)
	CALL TOUPPER
	CP 'I'
	LD B,01H
	JR Z,_skip5
	CP 'R'
	LD B,02H
	JR Z,_skip5
	CP 'A'
	LD B,04H
	JR Z,_skip5
	CP 'U'
	LD B,08H
	JR Z,_skip5
	CP 'S'
	LD B,10H
	JR Z,_skip5
	CP 'V'
	LD B,20H
	JR Z,_skip5
	CP 'B'
	LD B,40H
	JR Z,_skip5
	CP 'C'
	LD B,80H
	JR Z,_skip5
	CP 'W'
	JR Z,_skip7
	LD B,00H
	CP 'K'
	JR Z,_skip5
	CP 'D'
	JR Z,_skip5
	CP 'F'
	JR Z,_loop8
	CP 'G'
	JR Z,_loop8
	CP 'P'
	JR Z,_loop8
_loop5:
	POP HL
	POP DE
	POP BC
	JR _loop3

_skip5:
	CALL GET_SRC_CHAR
	LD A,(IX+0)
	LD C,00H
	CP '+'
	JR Z,_skip6
	DEC C
	CP '-'
	JR Z,_skip6
	DEC B
	JR NZ,_loop5
	JR _loop9

_skip6:
	LD HL,723BH
	LD A,(HL)
	XOR C
	OR B
	XOR C
	LD (HL),A
_loop6:
	CALL GET_SRC_CHAR
_loop7:
	LD A,(IX+0)
	CP ','
	JR Z,_loop4
	JR _loop5

_skip7:
	CALL GET_SRC_CHAR
	LD A,(IX+0)
	CALL IS_DIGIT
	JR C,_loop5
	SUB 30H
	LD (7265H),A
	JR _loop6

_loop8:
	CALL GET_SRC_CHAR
	LD A,(IX+0)
	CALL IS_DIGIT
	JR NC,_loop8
	JR _loop7

_loop9:
	CP ' '
	JR NZ,_skip8
	CALL GET_SRC_CHAR
	LD A,(IX+0)
	JR _loop9

_skip8:
	PUSH IX
	POP DE
	CALL SET_EXT_PAS
	PUSH DE
	POP IX
	LD DE,005CH
	PUSH DE
	LD C,BDOS_OPEN
	CALL BDOS_WRAPPER
	POP HL
	INC A
	COMP_ERR_Z 68		; Fil findes ikke (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	LD DE,71A3H
	LD BC,0024H
	LDIR
	LD A,(7180H)
	DEC A
	JR Z,_skip9
	LD HL,7000H
	LD (7282H),HL
	LD HL,7080H
	LD A,01H
	JR _next2

_skip9:
	LD HL,(7211H)
	LD DE,(727FH)
	LD (7282H),DE
	OR A
	SBC HL,DE
	SRL H
	RR L
	LD A,H
	OR A
	COMP_ERR_Z 69		; Buffer overflow (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	LD A,L
	AND 80H
	LD L,A
	PUSH HL
	ADD HL,HL
	LD A,H
	POP HL
	ADD HL,DE
_next2:
	LD (7284H),HL
	LD (7287H),HL
	LD (7286H),A
	LD (71A2H),A
	LD HL,(71EFH)
	LD (724BH),HL
	LD HL,0000H
	LD (7289H),HL
	LD (71EFH),HL
	LD A,(723BH)
	LD (723DH),A
	LD A,(7265H)
	LD (7266H),A
	JP _loop5

GET_SRC_CHAR:
	LD A,(IX+0)
	INC IX
	OR A
	RET NZ
	PUSH BC
	PUSH DE
	PUSH HL
	LD A,(7240H)
	OR A
	COMP_ERR_NZ 67		; Programmet kan ikke slutte her (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	LD HL,(71EDH)
	INC HL
	LD (71EDH),HL
	LD HL,(71EFH)
	INC HL
	LD (71EFH),HL
	LD HL,(7275H)
	LD (7277H),HL
	LD HL,(7289H)
	LD (728BH),HL
	LD IX,7080H
	CALL _next3
	LD HL,7080H
	LD B,7FH
_loop:
	PUSH HL
	PUSH BC
	CALL _next
	POP BC
	POP HL
	CP 0DH
	JR Z,_skip4
	CP 1AH
	JR Z,_skip3
	CP 09H
	JR Z,_skip
	CP ' '
	JR C,_loop
_skip:
	DJNZ _skip2
	INC B
	JR _loop

_skip2:
	LD (HL),A
	INC HL
	JR _loop

_skip3:
	LD (7240H),A
_skip4:
	LD (HL),00H
	POP HL
	POP DE
	POP BC
	RET

_next:
	LD A,(71A2H)
	OR A
	JR NZ,_loop2
	LD HL,(7275H)
	LD A,(HL)
	CP 1AH
	RET Z
	INC HL
	LD (7275H),HL
	RET

_loop2:
	LD HL,(7287H)
	LD DE,(7284H)
	OR A
	SBC HL,DE
	ADD HL,DE
	JR C,_skip6
	LD DE,(7282H)
	LD A,(7286H)
	LD B,A
_loop3:
	PUSH BC
	PUSH DE
	LD C,BDOS_SETDMA
	CALL BDOS_WRAPPER
	LD DE,71A3H
	LD C,BDOS_READSEQ
	CALL BDOS_WRAPPER
	POP DE
	POP BC
	OR A
	JR NZ,_skip5
	LD HL,CMD_LINE
	ADD HL,DE
	EX DE,HL
	DJNZ _loop3
	JR _next2

_skip5:
	LD A,1AH
	LD (DE),A
	INC DE
	LD (7284H),DE
_next2:
	LD HL,(7282H)
_skip6:
	LD A,(HL)
	INC HL
	LD (7287H),HL
	CP 20H
	JR NC,_skip7
	CP 0DH
	JR Z,_skip7
	CP 09H
	JR Z,_skip7
	CP 1AH
	JR NZ,_loop2
	XOR A
	LD (71A2H),A
	LD HL,(724BH)
	LD (71EFH),HL
	LD A,(723DH)
	LD (723BH),A
	LD A,(7266H)
	LD (7265H),A
	LD A,0DH
	RET

_skip7:
	LD HL,(7289H)
	INC HL
	LD (7289H),HL
	RET

_next3:
	LD HL,724DH
	INC (HL)
	LD A,(HL)
	CP 0AH
	RET NZ
	LD (HL),00H
	PUSH IX
	PUSH IY
	LD A,0DH
	CALL CON_OUT_A
	LD HL,(71EDH)
	CALL PRINT_DEC
	CALL KEYPRESS
	LD A,H
	OR L
	CALL NZ,CON_IN_A
	POP IY
	POP IX
	CP 03H
	COMP_ERR_Z 255		; User Ctrl-C interrupt during compile (03_MONITOR.ASM)
	LD (PENDING_KEY),A
	RET

; --- 68A7H ---
BDOS_WRAPPER:
	PUSH IX
	PUSH IY
	CALL CPM_BDOS
	POP IY
	POP IX
	RET

IS_IDENT_START:
	CP 'A'
	RET C
	CP 'Z'+1
	CCF
	RET NC
	CP '_'
	RET Z
	CP 'a'
	RET C
	CP 'z'+1
	CCF
	RET

IS_IDENT_CHAR:
	CALL IS_IDENT_START
	RET NC
IS_DIGIT:
	CP '0'
	RET C
	CP '9'+1
	CCF
	RET

CMP_HL_DE_SIGNED:
	LD A,H
	XOR D
	LD A,H
	JP M,_skip
	CP D
	RET NZ
	LD A,L
	CP E
	RET

_skip:
	RLA
	RET

MUL16_HL_DE:
	LD B,H
	LD C,L
	LD HL,0000H
	LD A,10H
_loop:
	ADD HL,HL
	RET C
	EX DE,HL
	ADD HL,HL
	EX DE,HL
	JR NC,_skip
	ADD HL,BC
	RET C
_skip:
	DEC A
	JR NZ,_loop
	RET

; --- 68F0H ---
DIV16_UNUSED:
	LD B,D
	LD C,E
	EX DE,HL
	XOR A
	LD H,A
	LD L,A
	LD A,11H
_loop:
	ADC HL,HL
	SBC HL,BC
	JR NC,_skip
	ADD HL,BC
	SCF
_skip:
	CCF
	RL E
	RL D
	DEC A
	JR NZ,_loop
	EX DE,HL
	RET

; --- 690AH..6924H: Compiler inline-error dispatchers ---
; Each CALL is followed by a 1-byte error code (see COMP_ERR* macros in
; PPAS_EQU.INC). Conditional variants return (skipping the byte) if the
; error condition is false, or pop PC-1 and fall into ERROR_ABORT.
; --- 690AH ---
ERR_IF_C:
	EX (SP),HL
	INC HL
	EX (SP),HL
	RET NC
	JR ERR_TAKEN

; --- 6910H ---
ERR_IF_NC:
	EX (SP),HL
	INC HL
	EX (SP),HL
	RET C
	JR ERR_TAKEN

; --- 6916H ---
ERR_IF_Z:
	EX (SP),HL
	INC HL
	EX (SP),HL
	RET NZ
	JR ERR_TAKEN

; --- 691CH ---
ERR_IF_NZ:
	EX (SP),HL
	INC HL
	EX (SP),HL
	RET Z
ERR_TAKEN:
	POP HL
	DEC HL
	PUSH HL

; --- 6923H ---
ERROR_CODE_AFTER_CALL:
	POP HL
	LD A,(HL)

; --- 6925H ---
ERROR_ABORT:
	LD (7181H),A
	OR A
	JR Z,_skip2
	PUSH IX
	POP HL
	LD DE,7080H
	SBC HL,DE
	LD DE,(728BH)
	LD A,(71A2H)
	OR A
	JR NZ,_skip
	LD DE,(7190H)
	SBC HL,DE
	LD DE,(7277H)
_skip:
	ADD HL,DE
	LD (71EBH),HL
_skip2:
	LD A,(7180H)
	DEC A
	JR NZ,_skip3
	LD DE,71C7H
	LD C,BDOS_CLOSE
	CALL BDOS_WRAPPER
_skip3:
	LD SP,(720FH)
