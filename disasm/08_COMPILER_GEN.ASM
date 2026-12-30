; ============================================================================
; 08_COMPILER_GEN.ASM -- Compiler: Codegen Emitters, Symtab, Lexer & Errors (61C6H..695CH)
; ============================================================================

	MODULE	COMPILER


; --- 61C6H: Emits inline byte sequence following CALL (first byte = length) ---
EMIT_INLINE_BYTES:
	EX (SP),HL
	PUSH BC
	LD B,(HL)
	INC HL
.emit_loop:
	LD A,(HL)
	CALL EMIT_BYTE
	INC HL
	DJNZ .emit_loop
	POP BC
	EX (SP),HL
	RET

; Emits C bytes from STR_BUF (optionally prefixed by length byte C).
EMIT_STR_WITH_LEN:
	LD A,C
	CALL EMIT_BYTE
EMIT_STR_BYTES:
	LD HL,STR_BUF
	INC C
.char_loop:
	DEC C
	RET Z
	LD A,(HL)
	INC HL
	CALL EMIT_BYTE
	JR .char_loop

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

; Z80 opcode bytes emitted by EMIT_OPCODE_HL / STMT_FOR
OP_LD_BC_NN	equ	01H		; LD BC,nn
OP_LD_DE_NN	equ	11H		; LD DE,nn
OP_LD_HL_NN	equ	21H		; LD HL,nn
OP_LD_NN_HL	equ	22H		; LD (nn),HL
OP_INC_HL	equ	23H		; INC HL (TO)
OP_LD_HL_IND	equ	2AH		; LD HL,(nn)
OP_DEC_HL	equ	2BH		; DEC HL (DOWNTO)
OP_LD_SP_NN	equ	31H		; LD SP,nn
OP_LD_NN_A	equ	32H		; LD (nn),A
OP_JP		equ	0C3H		; JP nn
OP_CALL		equ	0CDH		; CALL nn

; Emits Z80 opcodes: JP nn, CALL nn, LD BC/DE/HL,nn, or opcode A + word HL.
EMIT_JP:
	LD A,OP_JP
	JR EMIT_OPCODE_HL

; --- 61FCH ---
EMIT_CALL:
	LD A,OP_CALL
	JR EMIT_OPCODE_HL

; --- 6200H ---
EMIT_LD_BC:
	LD A,OP_LD_BC_NN
	JR EMIT_OPCODE_HL

; --- 6204H ---
EMIT_LD_DE:
	LD A,OP_LD_DE_NN
	JR EMIT_OPCODE_HL

; --- 6208H ---
EMIT_LD_HL:
	LD A,OP_LD_HL_NN
EMIT_OPCODE_HL:
	CALL EMIT_BYTE

; --- 620DH ---
EMIT_WORD:
	LD A,L
	CALL EMIT_BYTE
	LD A,H

; --- 6212H ---
; Emits one code byte A at IY (in-memory) or via WRITE_COM_BYTE (.COM/.000),
; advancing IY and checking for memory overflow in memory mode.
EMIT_BYTE:
	PUSH BC
	LD B,A
	LD A,(COMPILE_MODE)
	OR A
	JR NZ,.not_mem
	LD (IY+0),B
.not_mem:
	INC IY
	OR A
	JR Z,.chk_ovf
	PUSH HL
	PUSH DE
	DEC A
	JR Z,.to_com
	PUSH IY
	POP DE
	DEC DE
	LD HL,(REL_ERR_POS)		; Always check if "Find" target PC is reached.
	OR A
	SBC HL,DE
	COMP_ERR_Z 200			; If yes, compiler error 200 (03_MONITOR.ASM)
	JR .pop_done

.to_com:
	CALL WRITE_COM_BYTE
.pop_done:
	POP DE
	POP HL
.chk_ovf:
	POP BC

; Verifies SYM_PTR > code/patch/inc bound (Err 69) and DATA_PTR-512 > IY (Err 70).
CHECK_MEM_OVERFLOW:
	PUSH HL
	PUSH DE
	PUSH IY
	POP DE
	LD A,(COMPILE_MODE)
	OR A
	JR Z,.chk_bounds
	LD DE,(PATCH_TBL_BASE)
	DEC A
	JR NZ,.chk_bounds
	LD DE,(PATCH_TBL_END)
	LD A,(INC_FLAG)
	OR A
	JR Z,.chk_bounds
	LD DE,(INC_BUF_END)
.chk_bounds:
	LD HL,(SYM_PTR)
	SCF
	SBC HL,DE
	COMP_ERR_C 69			; Buffer overflow (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	PUSH IY
	POP DE
	LD HL,(DATA_PTR)
	DEC H
	DEC H
	SBC HL,DE
	COMP_ERR_C 70			; Memory overflow (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	POP DE
	POP HL
	RET

; Buffers byte B into 128-byte MON_DMA_BUF for .COM/.CHN output, flushing sectors.
WRITE_COM_BYTE:
	LD HL,COM_BUF_FLAGS
	SET COM_BUF_DIRTY_BIT,(HL)
	BIT COM_BUF_READ_BIT,(HL)
	JR Z,.buf_ready
	RES COM_BUF_READ_BIT,(HL)
	PUSH BC
	CALL READ_COM_SECTOR
	POP BC
.buf_ready:
	LD A,(COM_BUF_POS)
	LD E,A
	LD D,00H
	LD HL,MON_DMA_BUF
	ADD HL,DE
	LD (HL),B
	INC A
	JP P,.save_pos
	CALL FLUSH_COM_BUFFER
	LD HL,(OUT_FCB.R0)
	INC HL
	LD (OUT_FCB.R0),HL
	XOR A
.save_pos:
	LD (COM_BUF_POS),A
	RET

; Reserves DE bytes downwards from DATA_PTR; aborts with Err 70 on OOM.
ALLOC_DATA_MEM:
	LD HL,(DATA_PTR)
	OR A
	SBC HL,DE
	COMP_ERR_C 70			; Memory overflow (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	LD (DATA_PTR),HL
	JR CHECK_MEM_OVERFLOW

PATCH_IY_AT_HL:
	PUSH IY
	POP DE
; Patches 16-bit word DE at emitted code address HL (directly in RAM
; or via sorted 4-byte fixup table PATCH_TBL_BASE when writing .COM).
PATCH_DE_AT_HL:
	LD A,(COMPILE_MODE)
	DEC A
	JR Z,.com_fixup
	PUSH IY
	PUSH HL
	POP IY
	CALL EMIT_WORD_DE
	POP IY
	RET

.com_fixup:
	PUSH BC
	PUSH DE
	PUSH HL
	LD HL,(PATCH_TBL_BASE)
	LD A,(PATCH_TBL_CNT)
	LD B,A
	INC B
.find_slot:
	DEC B
	JR Z,.insert_entry
	LD E,(HL)
	INC HL
	LD D,(HL)
	EX (SP),HL
	OR A
	SBC HL,DE
	ADD HL,DE
	EX (SP),HL
	JR C,.shift_tail
	INC HL
	INC HL
	INC HL
	JR .find_slot

.shift_tail:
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
.insert_entry:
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
	LD HL,PATCH_TBL_CNT
	INC (HL)
	RET NZ
	XOR A
	JR APPLY_PATCH_TBL

FLUSH_PATCH_TBL:
	LD A,(PATCH_TBL_CNT)
	OR A
	RET Z
; Applies A entries from PATCH_TBL_BASE to the .COM output file.
APPLY_PATCH_TBL:
	PUSH BC
	PUSH DE
	PUSH IY
	LD B,A
	LD HL,(PATCH_TBL_BASE)
.patch_loop:
	PUSH BC
	LD E,(HL)
	INC HL
	LD D,(HL)
	INC HL
	PUSH HL
	EX DE,HL
	CALL SET_PC_TO_HL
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
	DJNZ .patch_loop
	POP HL
	POP DE
	POP BC

; Sets output code PC to HL (and seeks .COM output record if COMPILE_MODE=1).
SET_PC_TO_HL:
	PUSH HL
	POP IY
	LD A,(COMPILE_MODE)
	DEC A
	RET NZ
	PUSH DE
	PUSH BC
	LD DE,(OUT_CODE_ORG)
	OR A
	SBC HL,DE
	LD A,L
	AND 7FH
	LD (COM_BUF_POS),A
	ADD HL,HL
	LD L,H
	RLA
	AND 01H
	LD H,A
	LD DE,(COM_BASE_REC)
	ADD HL,DE
	LD DE,(OUT_FCB.R0)
	OR A
	SBC HL,DE
	ADD HL,DE
	JR Z,.same_rec
	PUSH HL
	CALL FLUSH_COM_BUFFER
	POP HL
	LD (OUT_FCB.R0),HL
.same_rec:
	POP BC
	POP DE
	RET

READ_COM_SECTOR:
	LD C,BDOS_READRND
	JR COM_SECTOR_IO

; Writes dirty 128-byte .COM sector buffer to OUT_FCB via BDOS_WRITERND.
FLUSH_COM_BUFFER:
	LD HL,COM_BUF_FLAGS
	SET COM_BUF_READ_BIT,(HL)
	BIT COM_BUF_DIRTY_BIT,(HL)
	RET Z
	RES COM_BUF_DIRTY_BIT,(HL)
	LD C,BDOS_WRITERND
COM_SECTOR_IO:
	PUSH BC
	LD DE,MON_DMA_BUF
	LD C,BDOS_SETDMA
	CALL BDOS_WRAPPER
	POP BC
	LD DE,OUT_FCB
	CALL BDOS_WRAPPER
	OR A
	RET Z
	DEC A
	RET Z
	CP 03H
	RET Z
	COMP_ERR 250			; Disk/output write error (03_MONITOR.ASM)
PUSH_DESC2:
	EXX
	LD DE,DESC2.ADDR_MODE
	JR PUSH_DESC_COMMON

; Pushes 13-byte DESC1 descriptor onto CPU stack (uses EXX).
PUSH_DESC1:
	EXX
	LD DE,DESC1.ADDR_MODE
PUSH_DESC_COMMON:
	POP HL
	LD (DESC_RET),HL
	LD HL,0FFF3H
	ADD HL,SP
	LD SP,HL
	EX DE,HL
	LD BC,TYPE_DESC
	LDIR
DESC_STACK_RET:
	LD HL,(DESC_RET)
	PUSH HL
	EXX
	RET

POP_DESC2:
	EXX
	LD DE,DESC2.ADDR_MODE
	JR POP_DESC_COMMON

; Pops 13-byte DESC1 descriptor from CPU stack (uses EXX).
POP_DESC1:
	EXX
	LD DE,DESC1.ADDR_MODE
POP_DESC_COMMON:
	POP HL
	LD (DESC_RET),HL
	LD HL,0000H
	ADD HL,SP
	LD BC,TYPE_DESC
	LDIR
	LD SP,HL
	JR DESC_STACK_RET

PEEK_DESC2:
	EXX
	LD DE,DESC2.ADDR_MODE
	JR PEEK_DESC_COMMON

PEEK_DESC1:
	EXX
	LD DE,DESC1.ADDR_MODE
PEEK_DESC_COMMON:
	LD HL,0002H
	ADD HL,SP
	LD BC,TYPE_DESC
	LDIR
	EXX
	RET

; Appends PC (IY), word DE, or byte A downward into symbol table at SYM_PTR.
SYM_PUT_PC:
	PUSH IY
	POP DE
SYM_PUT_WORD:
	LD A,D
	CALL SYM_PUT_BYTE
	LD A,E
SYM_PUT_BYTE:
	PUSH HL
	LD HL,(SYM_PTR)
	LD (HL),A
	DEC HL
	LD (SYM_PTR),HL
	POP HL
	JP CHECK_MEM_OVERFLOW

; Parses identifier at IX, rejects keywords/dups, stores reversed in symtab.
PARSE_NEW_IDENT:
	LD A,(IX+0)
	CALL IS_IDENT_START
PARSE_NEW_IDENT_CHK:
	COMP_ERR_C 55			; Ulovligt tegn i identifier (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	CALL CHECK_DUP_IDENT
STORE_IDENT_NAME:
	CALL SCAN_KW_TABLE
	LD A,(IX+0)
.char_loop:
	CP 'a'
	JR C,.upper_ok
	CP 'z'+1
	JR NC,.upper_ok
	SUB 20H
.upper_ok:
	CALL SYM_PUT_BYTE
	INC IX
	LD A,(IX+0)
	CALL IS_IDENT_CHAR
	JR NC,.char_loop
	LD HL,(SYM_PTR)
	INC HL
	SET 7,(HL)			; mark last char in identifier with bit 7 set.
	JP SKIP_WS_AND_COMMENTS

PARSE_IDENT_NODUP:
	LD A,(IX+0)
	CALL IS_IDENT_START
	COMP_ERR_C 55			; Ulovligt tegn i identifier (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	JR STORE_IDENT_NAME

; Links newly written symbol entry into SYM_SEARCH_TOP chain (2-byte delta).
SYM_LINK_ENTRY:
	LD HL,(SYM_SEARCH_TOP)
	LD DE,(SYM_PTR)
	OR A
	SBC HL,DE
	EX DE,HL
	CALL SYM_PUT_WORD
	LD HL,(SYM_PTR)
	LD (SYM_SEARCH_TOP),HL
	RET

SYM_FIND_LOCAL:
	LD HL,(SYM_SCOPE_END)
	JR SYM_FIND_COMMON

SYM_FIND_GLOBAL:
	LD HL,(SYM_BASE)
; Searches symbol table from SYM_SEARCH_TOP up to SYM_STOP_PTR for ident
; at IX with category C (using 1-entry cache SYM_CACHE_*); Z=1 if found.
SYM_FIND_COMMON:
	LD (SYM_STOP_PTR),HL
	LD A,(SYM_CACHE_LEN)
	CP C
	JR Z,.cache_hit
	LD A,C
	LD (SYM_CACHE_LEN),A
	LD HL,(SYM_SEARCH_TOP)
.scan_entries:
	LD DE,(SYM_STOP_PTR)
	XOR A
	SBC HL,DE
	ADD HL,DE
	JR NZ,.chk_entry
	XOR A
	LD (SYM_CACHE_KIND),A
	DEC A
	RET

.chk_entry:
	INC HL
	LD E,(HL)
	INC HL
	LD D,(HL)
	ADD HL,DE
	LD A,(HL)
	OR A
	JR Z,.scan_entries
	DEC HL
	LD A,(HL)
	INC HL
	CP C
	JR NZ,.scan_entries
	PUSH IX
	POP DE
	PUSH BC
	PUSH HL
	DEC HL
	DEC HL
.cmp_name:
	LD B,(HL)
	LD A,(DE)
	DEC HL
	INC DE
	LD C,B
	RES 7,B
	CP 'a'
	JR C,.upper_ok
	CP 'z'+1
	JR NC,.upper_ok
	SUB 20H
.upper_ok:
	CP B
	JR NZ,.mismatch
	BIT 7,C
	JR Z,.cmp_name
	LD A,(DE)
	CALL IS_IDENT_CHAR
	JR C,.found
.mismatch:
	POP HL
	POP BC
	JR .scan_entries

.found:
	LD (SYM_CACHE_HL),HL
	LD (SYM_CACHE_DE),DE
	POP HL
	POP BC
	LD A,(HL)
	LD (SYM_CACHE_KIND),A
.cache_hit:
	LD HL,(SYM_CACHE_HL)
	LD DE,(SYM_CACHE_DE)
	LD A,(SYM_CACHE_KIND)
	CP B
	RET

MATCH_SYM:
	CALL SYM_FIND_GLOBAL
	RET NZ
	JR ADVANCE_IX_SKIP_WS

; --- 64D0H: Scans inline 0-terminated keyword table (payload len + dw addr) ---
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
; Scans 0-terminated keyword table HL (payload len C); Z=1 + HL=payload.
MATCH_KW_TBL_HL:
	CALL MATCH_KW_HL
	RET Z
	DEC HL
.skip_str:
	BIT 7,(HL)
	INC HL
	JR Z,.skip_str
	LD B,00H
	ADD HL,BC
	LD A,(HL)
	OR A
	JR NZ,MATCH_KW_TBL_HL
	DEC A
	RET

; --- 64ECH: Matches single inline keyword (dw str_addr); advances IX on match ---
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
	JR C,.punct_kw
	CALL CMP_KW_STR
	RET NZ
	LD A,(DE)
	CALL IS_IDENT_CHAR
	JR C,ADVANCE_IX_SKIP_WS
	OR A
	RET

.punct_kw:
	CALL CMP_KW_STR
	RET NZ
ADVANCE_IX_SKIP_WS:
	PUSH DE
	POP IX
	JP SKIP_WS_AND_COMMENTS

CMP_KW_STR:
	PUSH BC
.cmp_loop:
	LD B,(HL)
	LD A,(DE)
	INC HL
	INC DE
	LD C,B
	RES 7,B
	CP 'a'
	JR C,.upper_ok
	CP 'z'+1
	JR NC,.upper_ok
	SUB 20H
.upper_ok:
	CP B
	JR NZ,.done
	BIT 7,C
	JR Z,.cmp_loop
	XOR A
.done:
	POP BC
	RET

; --- 652EH: Rejects identifier at IX if it matches any reserved word (Err 91) ---
SCAN_KW_TABLE:
	LD HL,KW_INDEX_TBL
.tbl_loop:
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
	JR NZ,.tbl_loop
	COMP_ERR 91			; Reserveret ord (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
; Rejects identifier if already declared in active scope REC_SCOPE_ID (Err 4).
CHECK_DUP_IDENT:
	LD A,(REC_SCOPE_ID)
	LD C,A
	CALL SYM_FIND_LOCAL
	LD A,(SYM_CACHE_KIND)
	OR A
	RET Z
	COMP_ERR 4			; Dubleret identifier (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
; Token matchers ('[' / '(.' , ']' / '.)' , ':' , ';' , ',' , '.' , '(' , ')' , '=' , '^').

MATCH_LBRACK:			; both [ and (. are valid opening brackets for array indexing
	LD A,'['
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

MATCH_RBRACK:			; both ] and .) are valid closing brackets for array indexing
	LD A,']'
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
	LD A,':'
	JR MATCH_CHAR

MATCH_SEMI:
	LD A,';'
	JR MATCH_CHAR

MATCH_COMMA:
	LD A,','
	JR MATCH_CHAR

MATCH_DOT:
	LD A,'.'
	JR MATCH_CHAR

MATCH_LPAREN:
	LD A,'('
	JR MATCH_CHAR

MATCH_RPAREN:
	LD A,')'
	JR MATCH_CHAR

MATCH_EQ:
	LD A,'='
	JR MATCH_CHAR

MATCH_CARET:
	LD A,'^'
MATCH_CHAR:
	CP (IX+0)
	RET NZ
	JP NEXT_CHAR_SKIP_WS

; Required token matchers (emit COMP_ERR 56..66 if missing).
EXPECT_LBRACK:
	CALL MATCH_LBRACK
	RET Z
	COMP_ERR 56			; '[' eller '(.' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_RBRACK:
	CALL MATCH_RBRACK
	RET Z
	COMP_ERR 57			; ']' eller '.)' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_COLON:
	CALL MATCH_COLON
	RET Z
	COMP_ERR 58			; ':' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_SEMI:
	CALL MATCH_SEMI
	RET Z
ERR_SEMI_EXP:
	COMP_ERR 59			; ';' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_STMT_SEMI:
	CALL MATCH_SEMI
	RET Z
	LD A,(STMT_EMPTY)
	OR A
	JR Z,ERR_SEMI_EXP
	COMP_ERR 60			; Syntaksfejl eller ukendt identifier i sætning (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_COMMA:
	CALL MATCH_COMMA
	RET Z
	COMP_ERR 61			; ',' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_LPAREN:
	CALL MATCH_LPAREN
	RET Z
	COMP_ERR 62			; '(' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_RPAREN:
	CALL MATCH_RPAREN
	RET Z
	COMP_ERR 63			; ')' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_EQ:
	CALL MATCH_EQ
	RET Z
	COMP_ERR 64			; '=' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_ASSIGN:
	CALL MATCH_KW_EXACT
	dw	KW_ASSIGN		; expected keyword string
	RET Z
	COMP_ERR 65			; ':=' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
EXPECT_OF:
	CALL MATCH_KW_EXACT
	dw	KW_OF			; expected keyword string
	RET Z
	COMP_ERR 66			; OF forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
NEXT_CHAR_SKIP_WS:
	CALL GET_SRC_CHAR

; --- 660BH: Skips whitespace, (*...*)/{...} comments, parses {$...} directives & {$I file} ---
SKIP_WS_AND_COMMENTS:
	XOR A
	LD (STMT_EMPTY),A
	DEC A
	LD (SYM_CACHE_LEN),A
	LD A,(IX+0)
	OR A
	JR Z,NEXT_CHAR_SKIP_WS
	CP ' '
	JR Z,NEXT_CHAR_SKIP_WS
	CP 09H
	JR Z,NEXT_CHAR_SKIP_WS
	CP '('
	JR Z,.chk_paren_star
	CP '{'
	JR Z,.enter_comment
.ws_done:
	XOR A
	RET

.chk_paren_star:
	LD A,(IX+1)		; peek at next char after '(' to
	CP '*'
	JR NZ,.ws_done
	CALL GET_SRC_CHAR
.enter_comment:
	PUSH BC
	LD B,(IX+0)
	LD A,(IX+1)
	CP '$'
	JR Z,.parse_directives
.cmt_next:
	CALL GET_SRC_CHAR
.cmt_chk_end:
	LD A,B
	CP '*'
	LD A,(IX+0)
	JR NZ,.chk_brace
	CP B			; If "(*" comment, check for closing "*)"
	JR NZ,.cmt_next
	LD A,(IX+1)
	CP ')'
	JR NZ,.cmt_next
	CALL GET_SRC_CHAR
	JR .cmt_done

.chk_brace:
	CP '}'			; i
	JR NZ,.cmt_next
.cmt_done:
	POP BC
	JR NEXT_CHAR_SKIP_WS

; {$I filename} include directive, {$U}, {$V}, {$B}, {$C}, {$W}, {$K}, {$D}, {$F}, {$G}, {$P}
.parse_directives:
	PUSH BC
	PUSH DE
	PUSH HL
	CALL GET_SRC_CHAR	; skip '$'
.dir_next:
	CALL GET_SRC_CHAR
	LD A,(IX+0)
	CALL TOUPPER
	CP 'I'
	LD B,DIR_I_IOCHECK
	JR Z,.dir_flag_onoff
	CP 'R'
	LD B,DIR_R_RANGE
	JR Z,.dir_flag_onoff
	CP 'A'
	LD B,DIR_A_ABSCODE
	JR Z,.dir_flag_onoff
	CP 'U'
	LD B,DIR_U_USERINT
	JR Z,.dir_flag_onoff
	CP 'S'
	LD B,DIR_S_SPEED
	JR Z,.dir_flag_onoff
	CP 'V'
	LD B,DIR_V_VARSTR
	JR Z,.dir_flag_onoff
	CP 'B'
	LD B,DIR_B_BUFIO
	JR Z,.dir_flag_onoff
	CP 'C'
	LD B,DIR_C_CBREAK
	JR Z,.dir_flag_onoff
	CP 'W'
	JR Z,.dir_w
	LD B,00H
	CP 'K'
	JR Z,.dir_flag_onoff
	CP 'D'
	JR Z,.dir_flag_onoff
	; skip MS-DOS specific directives {$F}, {$G}, {$P} (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	CP 'F'
	JR Z,.dir_skip_digits
	CP 'G'
	JR Z,.dir_skip_digits
	CP 'P'
	JR Z,.dir_skip_digits
.dir_done:
	POP HL
	POP DE
	POP BC
	JR .cmt_chk_end

.dir_flag_onoff:
	CALL GET_SRC_CHAR
	LD A,(IX+0)
	LD C,00H
	CP '+'
	JR Z,.dir_flag_bit_b_from_c
	DEC C
	CP '-'
	JR Z,.dir_flag_bit_b_from_c
	DEC B
	JR NZ,.dir_done
	JR .inc_skip_sp			; {$I filename} include directive

; De Morgan bit update: C=00h (+) -> A | B; C=FFh (-) -> ~(~A | B) = A & ~B
.dir_flag_bit_b_from_c:
	LD HL,DIRECTIVES
	LD A,(HL)
	XOR C
	OR B
	XOR C
	LD (HL),A
.dir_adv:
	CALL GET_SRC_CHAR
.dir_chk_comma:
	LD A,(IX+0)
	CP ','
	JR Z,.dir_next
	JR .dir_done

.dir_w:
	CALL GET_SRC_CHAR
	LD A,(IX+0)
	CALL IS_DIGIT
	JR C,.dir_done
	SUB '0'
	LD (WITH_MAX),A
	JR .dir_adv

.dir_skip_digits:
	CALL GET_SRC_CHAR
	LD A,(IX+0)
	CALL IS_DIGIT
	JR NC,.dir_skip_digits
	JR .dir_chk_comma

.inc_skip_sp:
	CP ' '
	JR NZ,.inc_open
	CALL GET_SRC_CHAR
	LD A,(IX+0)
	JR .inc_skip_sp

.inc_open:
	PUSH IX
	POP DE
	CALL MONITOR.SET_EXT_PAS
	PUSH DE
	POP IX
	LD DE,005CH
	PUSH DE
	LD C,BDOS_OPEN
	CALL BDOS_WRAPPER
	POP HL
	INC A
	COMP_ERR_Z 68			; Fil findes ikke (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	LD DE,BAK_FCB
	LD BC,CPM_FCB
	LDIR
	LD A,(COMPILE_MODE)
	DEC A
	JR Z,.inc_dma_buf
	LD HL,MON_DMA_BUF
	LD (INC_BUF_START),HL
	LD HL,LINE_BUF
	LD A,01H
	JR .inc_activate

.inc_dma_buf:
	LD HL,(SYM_PTR)
	LD DE,(PATCH_TBL_END)
	LD (INC_BUF_START),DE
	OR A
	SBC HL,DE
	SRL H
	RR L
	LD A,H
	OR A
	COMP_ERR_Z 69			; Buffer overflow (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	LD A,L
	AND 80H
	LD L,A
	PUSH HL
	ADD HL,HL
	LD A,H
	POP HL
	ADD HL,DE
.inc_activate:
	LD (INC_BUF_END),HL
	LD (INC_BUF_PTR),HL
	LD (INC_BUF_SECS),A
	LD (INC_FLAG),A
	LD HL,(ERR_LINE)
	LD (INC_SAVED_LINE),HL
	LD HL,0000H
	LD (INC_BYTE_OFF),HL
	LD (ERR_LINE),HL
	LD A,(DIRECTIVES)
	LD (INC_SAVED_FLAGS),A
	LD A,(WITH_MAX)
	LD (INC_SAVED_WITH_MAX),A
	JP .dir_done

; Returns next raw source char in A and advances IX (refills LINE_BUF on NUL).
GET_SRC_CHAR:
	LD A,(IX+0)
	INC IX
	OR A
	RET NZ
	PUSH BC
	PUSH DE
	PUSH HL
	LD A,(SRC_EOF_FLAG)
	OR A
	COMP_ERR_NZ 67			; Programmet kan ikke slutte her (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	LD HL,(LINE_COUNT)
	INC HL
	LD (LINE_COUNT),HL
	LD HL,(ERR_LINE)
	INC HL
	LD (ERR_LINE),HL
	LD HL,(SRC_PTR)
	LD (SRC_LINE_START),HL
	LD HL,(INC_BYTE_OFF)
	LD (INC_LINE_OFF),HL
	LD IX,LINE_BUF
	CALL .tick_progress
	LD HL,LINE_BUF
	LD B,7FH
.line_loop:
	PUSH HL
	PUSH BC
	CALL .read_raw_char
	POP BC
	POP HL
	CP 0DH
	JR Z,.eol
	CP 1AH
	JR Z,.eof
	CP 09H
	JR Z,.store_ch
	CP ' '
	JR C,.line_loop
.store_ch:
	DJNZ .buf_ok
	INC B
	JR .line_loop

.buf_ok:
	LD (HL),A
	INC HL
	JR .line_loop

.eof:
	LD (SRC_EOF_FLAG),A
.eol:
	LD (HL),00H
	POP HL
	POP DE
	POP BC
	RET

.read_raw_char:
	LD A,(INC_FLAG)
	OR A
	JR NZ,.from_include
	LD HL,(SRC_PTR)
	LD A,(HL)
	CP 1AH
	RET Z
	INC HL
	LD (SRC_PTR),HL
	RET

.from_include:
	LD HL,(INC_BUF_PTR)
	LD DE,(INC_BUF_END)
	OR A
	SBC HL,DE
	ADD HL,DE
	JR C,.inc_byte_ready
	LD DE,(INC_BUF_START)
	LD A,(INC_BUF_SECS)
	LD B,A
.inc_read_sec:
	PUSH BC
	PUSH DE
	LD C,BDOS_SETDMA
	CALL BDOS_WRAPPER
	LD DE,BAK_FCB
	LD C,BDOS_READSEQ
	CALL BDOS_WRAPPER
	POP DE
	POP BC
	OR A
	JR NZ,.inc_eof_sec
	LD HL,0080H			; 128-byte CP/M sector size
	ADD HL,DE
	EX DE,HL
	DJNZ .inc_read_sec
	JR .inc_buf_reset

.inc_eof_sec:
	LD A,1AH
	LD (DE),A
	INC DE
	LD (INC_BUF_END),DE
.inc_buf_reset:
	LD HL,(INC_BUF_START)
.inc_byte_ready:
	LD A,(HL)
	INC HL
	LD (INC_BUF_PTR),HL
	CP ' '
	JR NC,.inc_count_byte
	CP 0DH
	JR Z,.inc_count_byte
	CP 09H
	JR Z,.inc_count_byte
	CP 1AH
	JR NZ,.from_include
	XOR A
	LD (INC_FLAG),A
	LD HL,(INC_SAVED_LINE)
	LD (ERR_LINE),HL
	LD A,(INC_SAVED_FLAGS)
	LD (DIRECTIVES),A
	LD A,(INC_SAVED_WITH_MAX)
	LD (WITH_MAX),A
	LD A,0DH
	RET

.inc_count_byte:
	LD HL,(INC_BYTE_OFF)
	INC HL
	LD (INC_BYTE_OFF),HL
	RET

.tick_progress:
	LD HL,LINE_PROG_CNT
	INC (HL)
	LD A,(HL)
	CP 0AH
	RET NZ
	LD (HL),00H
	PUSH IX
	PUSH IY
	LD A,0DH
	CALL CON_OUT_A
	LD HL,(LINE_COUNT)
	CALL MONITOR.PRINT_DEC
	CALL KEYPRESS
	LD A,H
	OR L
	CALL NZ,CON_IN_A
	POP IY
	POP IX
	CP 03H
	COMP_ERR_Z 255			; User Ctrl-C interrupt during compile (03_MONITOR.ASM)
	LD (PENDING_KEY),A
	RET

; --- 68A7H: Calls CP/M BDOS preserving IX and IY ---
BDOS_WRAPPER:
	PUSH IX
	PUSH IY
	CALL CPM_BDOS
	POP IY
	POP IX
	RET

; Tests if A is a valid identifier start ('A'..'Z', '_', 'a'..'z' -> CF=0).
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

; Signed 16-bit compare HL vs DE (returns Z/C flags).
CMP_HL_DE_SIGNED:
	LD A,H
	XOR D
	LD A,H
	JP M,.diff_sign
	CP D
	RET NZ
	LD A,L
	CP E
	RET

.diff_sign:
	RLA
	RET

; Unsigned 16x16 multiply HL := HL * DE (CF=1 on overflow).
MUL16_HL_DE:
	LD B,H
	LD C,L
	LD HL,0000H
	LD A,10H
.bit_loop:
	ADD HL,HL
	RET C
	EX DE,HL
	ADD HL,HL
	EX DE,HL
	JR NC,.no_add
	ADD HL,BC
	RET C
.no_add:
	DEC A
	JR NZ,.bit_loop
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
.bit_loop:
	ADC HL,HL
	SBC HL,BC
	JR NC,.sub_ok
	ADD HL,BC
	SCF
.sub_ok:
	CCF
	RL E
	RL D
	DEC A
	JR NZ,.bit_loop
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

; --- 6925H: Records COMPILE_ERR, ERR_OFFSET, closes OUT_FCB, unwinds SP to SAVED_SP ---
ERROR_ABORT:
	LD (COMPILE_ERR),A
	OR A
	JR Z,.close_out
	PUSH IX
	POP HL
	LD DE,LINE_BUF
	SBC HL,DE
	LD DE,(INC_LINE_OFF)
	LD A,(INC_FLAG)
	OR A
	JR NZ,.add_base
	LD DE,(TEXT_LOW_START)
	SBC HL,DE
	LD DE,(SRC_LINE_START)
.add_base:
	ADD HL,DE
	LD (ERR_OFFSET),HL
.close_out:
	LD A,(COMPILE_MODE)
	DEC A
	JR NZ,.restore_sp
	LD DE,OUT_FCB
	LD C,BDOS_CLOSE
	CALL BDOS_WRAPPER
.restore_sp:
	LD SP,(SAVED_SP)

	ENDMODULE			; COMPILER
