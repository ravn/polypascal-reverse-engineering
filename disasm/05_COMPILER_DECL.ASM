; ============================================================================
; 05_COMPILER_DECL.ASM -- Compiler: Entry, Scopes, Declarations & Types (3C30H..4A5FH)
; ============================================================================

	MODULE	COMPILER


; --- 3C30H ---
; Compiler entry: saves SP in COMP_SAVED_SP, initializes symbol table,
; lexer, and forward-patch table, then compiles program/overlay block.
ENTRY:
	LD (SAVED_SP),SP
	LD HL,(TEXT_LOW_END)
	INC HL
	LD (PATCH_TBL_BASE),HL
	INC H
	INC H
	INC H
	INC H
	LD (PATCH_TBL_END),HL
	LD HL,(DATA_TOP)
	LD (DATA_PTR),HL
	XOR A
	LD H,A
	LD L,A
	LD (REC_SCOPE_ID),A
	LD (REC_SCOPE_NEXT),A
	LD (BLOCK_LVL),A
	LD (SRC_EOF_FLAG),A
	LD (RST38_USED),A
	LD (PATCH_TBL_CNT),A
	LD (INC_FLAG),A
	LD (OVR_FILE_SEQ),A
	LD (COM_BUF_FLAGS),A
	LD (LINE_PROG_CNT),A
	LD (COM_BASE_REC),HL
	LD (LINE_COUNT),HL
	LD (ERR_LINE),HL
	DEC HL
	LD (OUT_FCB.R0),HL
	LD A,0DH
	LD (ENUM_TYPE_NEXT),A
	LD A,DIR_I_IOCHECK | DIR_R_RANGE | DIR_V_VARSTR | DIR_B_BUFIO | DIR_C_CBREAK	; 0E3h
	LD (DIRECTIVES),A
	LD A,04H
	LD (WITH_MAX),A
	LD HL,(TEXT_LOW_START)
	LD (SRC_PTR),HL
	LD (SRC_LINE_START),HL
	LD IX,LINE_BUF
	LD (IX+0),00H
	LD HL,(CODE_START)
	CALL SET_PC_TO_HL
	LD HL,(MEM_TOP)
	DEC HL
	LD (SYM_BASE),HL
	LD D,H
	LD E,L
	LD BC,SYMTAB_BUILTIN_END - SYMTAB_BUILTIN_IMG
	OR A
	SBC HL,BC
	LD (SYM_PTR),HL
	LD (SYM_SEARCH_TOP),HL
	LD (SYM_SCOPE_END),HL
	CALL CHECK_MEM_OVERFLOW
	LD HL,SYMTAB_BUILTIN_END-1
	LDDR
	CALL MAIN_PARSER
	LD A,(COMPILE_MODE)
	DEC A
	JR NZ,.alt_branch
	CALL FLUSH_PATCH_TBL
	CALL FLUSH_COM_BUFFER
.alt_branch:
	LD (CODE_END),IY
	XOR A
	JP ERROR_ABORT_CODE_IN_A

; --- 3CD3H: Top-level program parser -- PROGRAM header, prologue & main block ---
; Appendix E (s. 191-192, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=239):
;   <program>              ::= <program heading> <block> '.'
;   <program heading>      ::= <empty> | PROGRAM <program identifier> <file identifier list> ';'
;   <file identifier list> ::= <empty> | '(' <file identifier> { ',' <file identifier> } ')'
MAIN_PARSER:
	CALL SKIP_WS_AND_COMMENTS
	CALL MATCH_KW_EXACT
	dw	KW_PROGRAM		; expected keyword string
	JR NZ,.no_program_declaration
	CALL SCOPE_FRAME
	CALL MATCH_LPAREN
	JR NZ,.do_call
.scan_loop:
	CALL SCOPE_FRAME
	CALL MATCH_COMMA
	JR Z,.scan_loop
	CALL EXPECT_RPAREN
.do_call:
	CALL EXPECT_SEMI
.no_program_declaration:
	LD A,Z80.LD_SP
	LD HL,0100H
	CALL EMIT_A_HL		; -> ld sp,0100h
	LD HL,LINE_BUF
	LD A,(COMPILE_MODE)
	OR A
	JR Z,.emit_code
	LD DE,0080H
	CALL ALLOC_DATA_MEM
.emit_code:
	CALL EMIT_LD_HL			; -> ld hl,buf (LINE_BUF or 80h data buf)
	LD A,(DIRECTIVES)
	BIT 7,A
	LD D,00H
	JR Z,.if_match
	DEC D
.if_match:
	PUSH DE				; [1] save D=CBREAK flag
	emit1 Z80.LD_BC
	PUSH IY				; [2] patch addr: ld bc,<CBREAK/RST38>
	CALL EMIT_HL			; -> ld bc,<CBREAK/RST38> (patched at end)
	emit_call INIT_ZEROPAGE
	emit1 Z80.LD_HL
	PUSH IY				; [3] patch addr: ld hl,<CODE_END>
	CALL EMIT_HL			; -> ld hl,<CODE_END> (patched at end)
	emit1 Z80.LD_DE
	PUSH IY				; [4] patch addr: ld de,<DATA_PTR>
	CALL EMIT_HL			; -> ld de,<DATA_PTR> (patched at end)
	LD HL,(DATA_TOP)
	CALL EMIT_LD_BC			; -> ld bc,(DATA_TOP)
	emit2 Z80.LD_A, (COMPILE_MODE)	; -> ld a,<COMPILE_MODE>
	emit_call INIT_PROGRAM_RUNTIME
	CALL COMPILE_DECLS		; <block> ::= <declaration part> <statement part>
	CALL COMPILE_BLOCK_BODY
	LD A,(IX+0)			; trailing '.' of <program>?
	CP '.'
	comp_err_nz 1			; '.' forventet (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
	emit_jp EXIT_STUB
	POP HL				; [4] patch ld de,<DATA_PTR>
	LD DE,(DATA_PTR)
	CALL PATCH_DE_AT_HL
	POP HL				; [3] patch ld hl,<CODE_END> (= IY)
	CALL PATCH_IY_AT_HL
	POP HL				; [2] patch ld bc,<CBREAK/RST38>
	POP DE				; [1] restore D=CBREAK flag
	LD A,(RST38_USED)
	LD E,A
	JP PATCH_DE_AT_HL

; --- 3D7BH ---
SCOPE_FRAME:
	LD HL,(SYM_PTR)
	PUSH HL
	CALL PARSE_NEW_IDENT
	POP HL
	LD (SYM_PTR),HL
	RET

; Parses declaration sections (LABEL/CONST/TYPE/VAR/PROC/FUNC) & emits body JP.
; Appendix E (s. 192, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=240):
;   <declaration part>    ::= { <declaration section> }
;   <declaration section> ::= <label> | <const> | <type> | <var> | <proc/func>
COMPILE_DECLS:
	LD A,(WITH_MAX)
	PUSH AF
	ADD A,A
	LD E,A
	LD D,00H
	CALL ALLOC_DATA_MEM
	PUSH HL
	CALL EMIT_JP_OP
	PUSH IY
	PUSH HL
	CALL EMIT_HL

; --- 3D9CH ---
DECL_DISPATCH:
	CALL MATCH_KW_TBL
	db	01H			; token tag
	dw	DECL_KW_TBL		; keyword table
	comp_err_nz 2			; BEGIN forventet (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
	LD A,(HL)
.dispatch_tok:				; DECL_CONST/TYPE/VAR return next token in A
	CP TOKEN_LABEL
	JR NZ,.chk_const
	CALL DECL_LABEL			; <label declaration part>
	JR DECL_DISPATCH

.chk_const:
	CP TOKEN_CONST
	JR NZ,.chk_type
	CALL DECL_CONST			; <constant definition part>
	JR .dispatch_tok

.chk_type:
	CP TOKEN_TYPE
	JR NZ,.chk_var
	CALL DECL_TYPE			; <type definition part>
	JR .dispatch_tok

.chk_var:
	CP TOKEN_VAR
	JR NZ,.chk_overlay
	CALL DECL_VAR			; <variable declaration part>
	LD HL,(DATA_PTR)
	EX (SP),HL
	JR .dispatch_tok

; <procedure and function declaration part> (OVERLAY group):
; Compiles an OVERLAY PROCEDURE/FUNCTION group into a .000..099 file:
; emits a 16-byte stub (CALL OVERLAY_LOAD, cached_rec=FFFFh, 11B name),
; saves outer OUT_FCB/OUT_CODE_ORG/COM_BASE_REC/OVR_MAX_SECS on stack
; (allowing nested overlays), compiles all procs to stub+10h, shares
; static data via OVR_DATA_MIN, and reserves OVR_MAX_SECS*128B in .COM.
.chk_overlay:
	CP TOKEN_OVERLAY
	JP NZ,PROC_FUNC_OR_BEGIN
	LD A,(COMPILE_MODE)
	OR A
	comp_err_z 96			; Overlays tillades kun i programfiler (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
	LD HL,OUT_FCB.NAME		; generate overlay filename as xxxxxx.0NN (N=OVR_FILE_SEQ)
	LD DE,OVR_FNAME_BUF
	LD BC,0008H
	LDIR
	LD HL,OVR_FILE_SEQ
	LD A,(HL)
	INC (HL)
	EX DE,HL
	LD (HL),30H			; format OVR_FILE_SEQ (0..99) as '0NN'
	INC HL
	LD B,2FH
.ovr_div10:
	INC B
	SUB 0AH
	JR NC,.ovr_div10
	LD (HL),B
	INC HL
	ADD A,3AH
	LD (HL),A
	emit_call OVERLAY_LOAD		; emit 16-byte overlay stub into .COM
	LD HL,0FFFFH			; cached_rec = FFFFh (none loaded)
	CALL EMIT_HL
	LD HL,OVR_FNAME_BUF		; 11-byte CP/M 8.3 filename (no dot)
	LD B,0BH
.next_item:
	LD A,(HL)
	CALL EMIT_A
	INC HL
	DJNZ .next_item
	LD A,(COMPILE_MODE)
	DEC A
	JR NZ,.skip_com_flush		; skip disk I/O in CMODE_FIND_ERR
	CALL FLUSH_PATCH_TBL		; flush .COM before switching to .00N
	XOR A
	LD (PATCH_TBL_CNT),A
	CALL FLUSH_COM_BUFFER
.skip_com_flush:
	LD HL,(COM_BASE_REC)		; save outer .COM/overlay state on stack
	PUSH HL
	LD HL,(OUT_CODE_ORG)
	PUSH HL
	LD HL,(OVR_MAX_SECS)
	PUSH HL
	LD (OUT_CODE_ORG),IY		; overlay code runs at stub+10h
	LD HL,0000H
	LD (OVR_MAX_SECS),HL
	LD HL,0FFDCH			; allocate 36B stack slot for outer OUT_FCB
	ADD HL,SP
	LD SP,HL
	EX DE,HL
	LD HL,OUT_FCB
	LD BC,CPM_FCB
	LDIR
	LD A,(COMPILE_MODE)
	DEC A
	JR NZ,.skip_ovr_open		; skip disk I/O in CMODE_FIND_ERR
	LD HL,OVR_FNAME_BUF		; open/create .00N overlay file
	LD DE,OUT_FCB.NAME
	LD BC,000BH
	LDIR
	EX DE,HL
	LD B,18H
.next_item_2:
	LD (HL),00H
	INC HL
	DJNZ .next_item_2
	LD DE,OUT_FCB
	PUSH DE
	LD C,BDOS_DELETE
	CALL BDOS_WRAPPER
	POP DE
	LD C,BDOS_MAKE
	CALL BDOS_WRAPPER
	INC A
	comp_err_z 99			; Kan ikke åbne overlay-fil (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
.skip_ovr_open:
	XOR A
	LD (COM_BUF_FLAGS),A
	LD (COM_BUF_POS),A
	LD HL,(DATA_PTR)

; --- 3E7FH ---
; Compiles each consecutive OVERLAY PROCEDURE/FUNCTION in the current group.
PROC_FUNC_HDR:
	LD (OVR_DATA_MIN),HL
.ovr_next_proc:
	CALL MATCH_KW_TBL
	db	01H			; token tag
	dw	SUBPROG_KW_TBL		; keyword table
	comp_err_nz 98			; PROCEDURE eller FUNCTION forventet (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
	LD A,(HL)
	PUSH IY				; save stub+10h (overlay RAM origin)
	LD HL,(OUT_FCB.R0)
	LD (COM_BASE_REC),HL		; start sector for this proc in .00N
	LD HL,(DATA_PTR)
	PUSH HL				; save group DATA_PTR base so procs share it
	LD HL,(OVR_DATA_MIN)
	PUSH HL
	LD E,0FFH			; E=FFh -> PROC_IS_OVR
	CALL PARSE_VAR_OR_PARAMS
	LD B,H				; BC = start_rec (from OUT_FCB.R0)
	LD C,L
	POP DE
	LD HL,(DATA_PTR)		; OVR_DATA_MIN = min(OVR_DATA_MIN, DATA_PTR)
	OR A
	SBC HL,DE
	ADD HL,DE
	JR C,.on_carry
	EX DE,HL
.on_carry:
	LD (OVR_DATA_MIN),HL
	POP HL
	LD (DATA_PTR),HL		; rewind DATA_PTR for next overlay proc
	POP DE
	PUSH BC
	PUSH DE
	LD A,(COMPILE_MODE)
	DEC A
	CALL Z,FLUSH_PATCH_TBL
	XOR A
	LD (PATCH_TBL_CNT),A
	POP DE
	PUSH DE
.ovr_pad_sec:
	PUSH IY				; pad overlay code to 128-byte sector boundary
	POP HL
	OR A
	SBC HL,DE
	LD A,L
	AND 7FH
	JR Z,.if_match
	XOR A
	CALL EMIT_A
	JR .ovr_pad_sec

.if_match:
	ADD HL,HL			; DE = byte_size / 128 (sector count)
	LD E,H
	LD D,00H
	RL D
	LD HL,(OVR_MAX_SECS)		; OVR_MAX_SECS = max(OVR_MAX_SECS, sec_count)
	SBC HL,DE
	JR NC,.no_carry
	LD (OVR_MAX_SECS),DE
.no_carry:
	POP IY				; restore IY = stub+10h
	POP HL				; HL -> symtab payload (start_rec, sec_count)
	INC HL
	LD (HL),E
	INC HL
	LD (HL),D
	CALL MATCH_KW_EXACT
	dw	KW_OVERLAY		; expected keyword string
	JR Z,.ovr_next_proc
	LD HL,(OVR_DATA_MIN)
	LD (DATA_PTR),HL		; commit lowest DATA_PTR used by group
	LD A,(COMPILE_MODE)
	DEC A
	JR NZ,.skip_ovr_close		; skip disk I/O in CMODE_FIND_ERR
	LD DE,OUT_FCB
	LD C,BDOS_CLOSE
	CALL BDOS_WRAPPER
.skip_ovr_close:
	LD HL,0000H			; restore outer OUT_FCB and overlay state
	ADD HL,SP
	LD DE,OUT_FCB
	LD BC,CPM_FCB
	LDIR
	LD SP,HL
	LD DE,(OVR_MAX_SECS)
	POP HL
	LD (OVR_MAX_SECS),HL
	POP HL
	LD (OUT_CODE_ORG),HL
	POP HL
	LD (COM_BASE_REC),HL
	XOR A
	LD (COM_BUF_FLAGS),A
	LD HL,0FFFFH
	LD (OUT_FCB.R0),HL
	PUSH IY
	POP HL
	CALL SET_PC_TO_HL		; resume .COM output at stub+10h
.ovr_pad_com:
	LD B,80H			; reserve OVR_MAX_SECS * 128 zero bytes in .COM
.next_item:
	XOR A
	CALL EMIT_A
	DJNZ .next_item
	DEC DE
	LD A,D
	OR E
	JR NZ,.ovr_pad_com
	JP DECL_DISPATCH

; --- 3F47H ---
PROC_FUNC_OR_BEGIN:
	CP TOKEN_BEGIN
	JR Z,.on_begin
	LD E,00H
	CALL PARSE_VAR_OR_PARAMS
	JP DECL_DISPATCH

.on_begin:
	CALL CHECK_FORWARD_DEFS
	POP DE
	POP HL
	PUSH DE
	PUSH IY
	POP DE
	DEC DE
	DEC DE
	OR A
	SBC HL,DE
	ADD HL,DE
	JR Z,.no_decls
	CALL PATCH_IY_AT_HL
	JR .cont

.no_decls:				; no procs emitted: rewind PC over entry JP
	DEC HL
	CALL SET_PC_TO_HL
.cont:
	POP DE
	POP HL
	LD (WITH_ADDR),HL
	POP AF
	LD (BLK_WITH_MAX),A
	RET

; --- 3F77H: Parses LABEL decl list (`LABEL id1, id2;`) into symtab ---
; BNF (App. E, s. 192): <label declaration part> ::= LABEL <label> { , <label> } ;
DECL_LABEL:
	LD DE,0100H
	CALL SYM_PUT_WORD
	LD A,(IX+0)
	CALL IS_IDENT_CHAR
	CALL PARSE_NEW_IDENT_CHK
	LD A,(BLOCK_LVL)
	CALL SYM_PUT_BYTE
	LD B,03H
.next_item:
	LD A,0FFH
	CALL SYM_PUT_BYTE
	DJNZ .next_item
	CALL SYM_LINK_ENTRY
	CALL MATCH_COMMA
	JR Z,DECL_LABEL
	JP EXPECT_SEMI

; --- 3FA0H: Parses CONST decls (`id = const_expr;`), emits inline/symtab ---
; BNF (App. E, s. 192-193): <constant definition part> ::= CONST <const def> { ; <const def> } ;
DECL_CONST:
	LD HL,(SYM_PTR)
	PUSH HL
	LD DE,0000H
	CALL SYM_PUT_WORD
	CALL PARSE_NEW_IDENT
	CALL MATCH_EQ
	JR NZ,.do_call_2
	CALL TRY_PARSE_CONST
	LD A,B
	CALL SYM_PUT_BYTE
	LD A,B
	CP 09H
	JR NZ,.chk_next
	EXX
	PUSH HL
	PUSH DE
	PUSH BC
	LD B,03H
.next_item:
	POP DE
	CALL SYM_PUT_WORD
	DJNZ .next_item
	JR .do_call

.chk_next:
	CP 08H
	JR NZ,.alt_branch
	LD HL,STR_BUF
	LD A,C
	INC C
.scan_loop:
	CALL SYM_PUT_BYTE
	LD A,(HL)
	INC HL
	DEC C
	JR NZ,.scan_loop
	JR .do_call

.alt_branch:
	EX DE,HL
	CALL SYM_PUT_WORD
.do_call:
	CALL SYM_LINK_ENTRY
	LD D,02H
	JR .cont

.do_call_2:
	CALL EXPECT_COLON
	XOR A
	CALL SYM_PUT_BYTE
	CALL SYM_PUT_PC
	LD HL,(SYM_PTR)
	PUSH HL
	CALL SYM_PUT_WORD
	CALL SYM_LINK_ENTRY
	CALL PARSE_TYPE
	POP HL
	LD DE,(DESC1.TYPE_PTR)
	LD (HL),D
	DEC HL
	LD (HL),E
	CALL EXPECT_EQ
	CALL .scan_loop_2
	LD D,04H
.cont:
	POP HL
	LD (HL),D
	CALL EXPECT_SEMI
	CALL MATCH_KW_TBL
	db	01H			; token tag
	dw	DECL_KW_TBL		; keyword table
	JR NZ,DECL_CONST
	LD A,(HL)
	RET

.scan_loop_2:
	LD A,(DESC1.TYPE_KIND)
	CP 04H
	JR C,.chk_next_2
	CP 08H
	JR NC,.chk_next_2
	comp_err 82			; Filer og pointere tillades ikke her (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
.chk_next_2:
	CP 01H
	JR NZ,.chk_next_3
	CALL PUSH_DESC1
	LD HL,(DESC1.HI_IDX)
	CALL LOAD_TYPE_DESC2
	LD HL,(DESC2.HI_IDX)
	LD DE,(DESC2.LO_ELEM)
	OR A
	SBC HL,DE
	INC HL
	PUSH HL
	LD HL,(DESC1.LO_ELEM)
	CALL LOAD_TYPE_DESC
	POP DE
	LD A,(DESC1.TYPE_KIND)
	CP 0CH
	JR NZ,.do_call_3
	LD A,D
	OR A
	JR NZ,.do_call_3
	CALL MATCH_LPAREN
	JR NZ,.alt_branch_2
	JR .scan_loop_3

.do_call_3:
	CALL EXPECT_LPAREN
.scan_loop_3:
	PUSH DE
	CALL .scan_loop_2
	POP DE
	DEC DE
	LD A,D
	OR E
	JR Z,.do_call_4
	CALL EXPECT_COMMA
	JR .scan_loop_3

.alt_branch_2:
	PUSH DE
	CALL PARSE_STR_CONST
	POP DE
	LD A,C
	CP E
	comp_err_nz 78			; Strenglængde stemmer ikke overens med type (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	CALL EMIT_STR_BYTES
	JR .do_call_5

.do_call_4:
	CALL EXPECT_RPAREN
.do_call_5:
	CALL POP_DESC1
	RET

.chk_next_3:
	CP 02H
	JR NZ,.chk_next_4
	CALL PUSH_DESC1
	CALL EXPECT_LPAREN
	LD A,(DESC1.SUBKIND)
	LD C,A
	LD HL,(DESC1.SIZE)
	PUSH HL
	LD HL,0000H
.scan_loop_4:
	PUSH BC
	PUSH HL
	LD B,04H
	CALL MATCH_SYM
	comp_err_nz 48			; Fejlagtig eller ukendt feltidentifier (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	CALL LOAD_VAR_AND_TYPE
	POP DE
	LD HL,(DESC1.ADDR)
	OR A
	SBC HL,DE
	ADD HL,DE
	comp_err_nz 79			; Fejlagtig rækkefølge af feltkonstanter (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	LD DE,(DESC1.SIZE)
	ADD HL,DE
	PUSH HL
	CALL EXPECT_COLON
	CALL .scan_loop_2
	POP HL
	POP BC
	CALL MATCH_SEMI
	JR Z,.scan_loop_4
	CALL EXPECT_RPAREN
	POP DE
	EX DE,HL
	OR A
	SBC HL,DE
.scan_loop_5:
	LD A,H
	OR L
	JR Z,.do_call_6
	XOR A
	CALL EMIT_A
	DEC HL
	JR .scan_loop_5

.do_call_6:
	CALL POP_DESC1
	RET

.chk_next_4:
	CP 03H
	JR NZ,.chk_next_5
	CALL PUSH_DESC1
	LD HL,(DESC1.SIZE)
	LD (DESC2.SIZE),HL
	LD HL,(DESC1.LO_ELEM)
	CALL LOAD_TYPE_DESC
	CALL EXPECT_LBRACK
	LD (SET_SAVED_IX),IX
	CALL PUSH_EMPTY_SET
	LD IX,(SET_SAVED_IX)
	CALL MATCH_RBRACK
	JR Z,.if_match
.scan_loop_6:
	CALL .do_call_8
	PUSH HL
	CALL MATCH_KW_EXACT
	dw	KW_DOTDOT		; expected keyword string
	JR NZ,.alt_branch_3
	CALL .do_call_8
	LD (SET_SAVED_IX),IX
	CALL SET_FILL_RANGE
	JR .cont_2

.alt_branch_3:
	POP HL
	LD (SET_SAVED_IX),IX
	CALL SET_ADD_ELEM
.cont_2:
	LD IX,(SET_SAVED_IX)
	CALL MATCH_COMMA
	JR Z,.scan_loop_6
	CALL EXPECT_RBRACK
.if_match:
	LD HL,STR_BUF
	LD BC,0020H
	LD (SET_SAVED_IX),IX
	CALL POP_PACKED_SET_TO_HL
	LD IX,(SET_SAVED_IX)
	LD HL,STR_BUF
	LD A,(DESC1.LO_ELEM)
	RRA
	RRA
	RRA
	AND 1FH
	LD E,A
	LD D,00H
	ADD HL,DE
	LD A,(DESC2.SIZE)
	LD B,A
.next_item_2:
	LD A,(HL)
	CALL EMIT_A
	INC HL
	DJNZ .next_item_2
	CALL POP_DESC1
	RET

.chk_next_5:
	CP 08H
	JR NZ,.chk_next_6
	CALL PARSE_STR_CONST
	LD A,(DESC1.SIZE)
	DEC A
	SUB C
	LD B,A
	JR NC,.emit_code
	ADD A,C
	LD C,A
	LD B,00H
.emit_code:
	CALL EMIT_STR_WITH_LEN
	INC B
.next_item_3:
	DEC B
	RET Z
	XOR A
	CALL EMIT_A
	JR .next_item_3

.chk_next_6:
	CP 09H
	JR NZ,.do_call_7
	CALL PARSE_CONST
	LD A,B
	CP 09H
	JR Z,.if_match_2
	CP 0AH
	comp_err_nz 51			; Integer eller real konstant forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	CALL INT_TO_REAL
	EXX
.if_match_2:
	EXX
	PUSH BC
	PUSH DE
	PUSH HL
	LD B,03H
.next_item_4:
	POP HL
	CALL EMIT_HL
	DJNZ .next_item_4
	RET

.do_call_7:
	CALL .do_call_8
	LD A,(DESC1.SIZE)
	DEC A
	LD A,L
	JP Z,EMIT_A
	JP EMIT_HL

.do_call_8:
	CALL PARSE_CONST
	LD A,(DESC1.TYPE_KIND)
	CP B
	comp_err_nz 80			; Uens typer i struktureret konstant (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	LD DE,(DESC1.LO_ELEM)
	CALL CMP_HL_DE_SIGNED
	JR C,.err_exit
	LD DE,(DESC1.HI_IDX)
	CALL CMP_HL_DE_SIGNED
	RET C
	RET Z
.err_exit:
	comp_err 81			; Konstant udenfor tilladte grænser (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)

; --- 41D4H: Parses TYPE decls (`id = type;`), then resolves forward ^ptr types ---
; BNF (App. E, s. 195): <type definition part> ::= TYPE <identifier> = <type> { ; <identifier> = <type> } ;
DECL_TYPE:
	LD HL,(SYM_PTR)
	PUSH HL
.scan_loop:
	LD HL,(SYM_PTR)
	PUSH HL
	LD DE,0000H
	CALL SYM_PUT_WORD
	CALL PARSE_NEW_IDENT
	LD HL,(SYM_PTR)
	PUSH HL
	CALL SYM_PUT_WORD
	CALL SYM_LINK_ENTRY
	CALL EXPECT_EQ
	CALL PARSE_TYPE
	POP HL
	LD DE,(DESC1.TYPE_PTR)
	LD (HL),D
	DEC HL
	LD (HL),E
	POP HL
	LD (HL),03H
	CALL EXPECT_SEMI
	CALL MATCH_KW_TBL
	db	01H			; token tag
	dw	DECL_KW_TBL		; keyword table
	JR NZ,.scan_loop
	LD A,(HL)
	POP HL
	PUSH AF
	CALL RESOLVE_PTR_TYPES
	POP AF
	RET

; --- 4213H: Parses VAR decls (`id1, id2: type;`) via PARSE_VAR_GROUP ---
; BNF (App. E, s. 195): <variable declaration part> ::= VAR <var decl> { ; <var decl> } ;
DECL_VAR:
	CALL PARSE_VAR_GROUP
	CALL EXPECT_SEMI
	CALL MATCH_KW_TBL
	db	01H			; token tag
	dw	DECL_KW_TBL		; keyword table
	JR NZ,DECL_VAR
	LD A,(HL)
	RET

; --- 4223H ---
; BNF (App. E, s. 195): <proc/func heading> ::= ( PROCEDURE | FUNCTION ) <id> [ (<params>) ] [ : <type> ] ;
PARSE_VAR_OR_PARAMS:
	LD B,A
	LD C,00H
	SUB TOKEN_PROCEDURE		; 0=PROCEDURE, 1=FUNCTION
	LD (PROC_IS_FUNC),A
	LD A,E
	LD (PROC_IS_OVR),A
	LD A,(DIRECTIVES)
	LD (STMT_FLAGS),A
	PUSH BC
	CALL SYM_FIND_LOCAL
	JP Z,.if_match_3
	POP DE
	CALL SYM_PUT_WORD
	CALL PARSE_NEW_IDENT
	LD HL,(SYM_SCOPE_END)
	PUSH HL
	LD HL,(SYM_SEARCH_TOP)
	LD (SYM_SCOPE_END),HL
	LD HL,(SYM_PTR)
	PUSH HL
	CALL SYM_PUT_WORD
	CALL SYM_PUT_WORD
	CALL SYM_PUT_WORD
	CALL SYM_PUT_WORD
	LD DE,(COM_BASE_REC)
	CALL SYM_PUT_WORD
	LD DE,0000H
	CALL SYM_PUT_WORD
	CALL MATCH_LPAREN
	LD B,00H
	JR NZ,.alt_branch_2
.scan_loop:
	PUSH BC
	LD HL,(SYM_PTR)
	PUSH HL
	CALL SYM_PUT_WORD
	CALL SYM_PUT_WORD
	CALL MATCH_KW_EXACT
	dw	KW_VAR			; expected keyword string
	LD BC,0000H
	JR NZ,.scan_loop_2
	DEC C
.scan_loop_2:
	PUSH BC
	CALL PARSE_NEW_IDENT
	POP BC
	INC B
	CALL MATCH_COMMA
	JR Z,.scan_loop_2
	PUSH BC
	CALL MATCH_COLON
	JR NZ,.alt_branch
	LD A,C
	LD (VAR_BYREF_FLAG),A
	CALL PARSE_TYPE_SPEC
	JR .cont

.alt_branch:
	INC C
	comp_err_nz 58			; ':' forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	LD HL,NONE
	LD (DESC1.TYPE_PTR),HL
.cont:
	POP BC
	POP HL
	LD (HL),B
	DEC HL
	LD (HL),C
	LD DE,(DESC1.TYPE_PTR)
	DEC HL
	LD (HL),D
	DEC HL
	LD (HL),E
	POP BC
	INC B
	CALL MATCH_SEMI
	JR Z,.scan_loop
	CALL EXPECT_RPAREN
.alt_branch_2:
	PUSH BC
	LD A,(PROC_IS_FUNC)
	OR A
	JR Z,.if_match
	CALL EXPECT_COLON
	XOR A
	LD (VAR_BYREF_FLAG),A
	CALL PARSE_TYPE_SPEC
	LD A,(DESC1.TYPE_KIND)
	CP 08H
	JR NC,.no_carry
	CP 04H
	comp_err_nz 3			; Ulovlig resultattype (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
.no_carry:
	POP BC
	POP HL
	PUSH HL
	PUSH BC
	LD DE,0FFFCH
	ADD HL,DE
	LD DE,(DESC1.TYPE_PTR)
	LD (HL),D
	DEC HL
	LD (HL),E
.if_match:
	POP BC
	POP DE
	POP HL
	LD (SYM_SCOPE_END),HL
	PUSH DE
	PUSH BC
	CALL SYM_LINK_ENTRY
	CALL EXPECT_SEMI
	LD A,(PROC_IS_OVR)
	OR A
	JR NZ,.alt_branch_3
	CALL MATCH_KW_EXACT
	dw	KW_FORWARD		; expected keyword string
	JR NZ,.chk_next
	PUSH IY
	POP DE
	CALL EMIT_JP_HL
	LD A,0FFH
	JR .cont_2

.chk_next:
	CALL MATCH_KW_EXACT
	dw	KW_EXTERNAL		; expected keyword string
	JR NZ,.alt_branch_3
	CALL PARSE_INT_CONST
	EX DE,HL
	XOR A
.cont_2:
	POP BC
	POP HL
	LD (HL),A
	DEC HL
	LD (HL),B
	DEC HL
	LD (HL),D
	DEC HL
	LD (HL),E
	JP EXPECT_SEMI

.alt_branch_3:
	POP BC
	POP HL
	PUSH HL
	LD (HL),00H
	DEC HL
	LD (HL),B
	DEC HL
	PUSH IY
	POP DE
	LD A,(PROC_IS_OVR)
	OR A
	JR Z,.if_match_2
	EX DE,HL
	LD BC,0FFF0H			; overlay entry = IY - 16 -> stub+00h (CALL OVERLAY_LOAD)
	ADD HL,BC
	EX DE,HL
.if_match_2:
	LD (HL),D
	DEC HL
	LD (HL),E
	POP HL
	JR .cont_3

.if_match_3:
	LD A,(HL)
	OR A
	comp_err_z 4			; Dubleret identifier (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
	LD A,(PROC_IS_OVR)
	OR A
	comp_err_nz 97			; Overlays kan ikke forward-erklæres (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
	CALL ADVANCE_IX_SKIP_WS
	POP DE
	CALL EXPECT_SEMI
.cont_3:
	EX DE,HL
	LD A,(DIRECTIVES)
	LD HL,(DATA_PTR)
	BIT 2,A
	JR Z,.if_match_4
	LD HL,0000H
.if_match_4:
	LD (PROC_LOCALS_HI),HL
	LD HL,(SYM_SCOPE_END)
	PUSH HL
	LD HL,(SYM_PTR)
	LD (SYM_SCOPE_END),HL
	PUSH HL
	EX DE,HL
	LD A,(HL)
	LD (HL),00H
	DEC HL
	LD B,(HL)
	DEC HL
	LD D,(HL)
	DEC HL
	LD E,(HL)
	DEC HL
	OR A
	JR Z,.if_match_5
	PUSH HL
	EX DE,HL
	INC HL
	CALL PATCH_IY_AT_HL
	POP HL
.if_match_5:
	LD A,(PROC_IS_FUNC)
	OR A
	JR Z,.if_match_6
	LD D,(HL)
	DEC HL
	LD E,(HL)
	DEC HL
	PUSH HL
	EX DE,HL
	CALL LOAD_TYPE_DESC
	LD A,(DESC1.TYPE_KIND)
	LD (FUNC_RET_TYPE),A
	LD HL,(DESC1.SIZE)
	LD A,L
	LD (FUNC_RET_SIZE),A
	EX DE,HL
	CALL ALLOC_DATA_MEM
	LD (FUNC_RET_ADDR),HL
	EX DE,HL
	POP HL
	LD (HL),D
	DEC HL
	LD (HL),E
	DEC HL
	JR .cont_4

.if_match_6:
	LD DE,0FFFCH
	ADD HL,DE
.cont_4:
	LD DE,0FFFCH
	ADD HL,DE
	PUSH HL
	LD C,00H
	LD A,B
	OR A
	JR Z,.if_match_7
.next_item:
	LD A,(HL)
	ADD A,C
	LD C,A
	PUSH BC
	LD B,(HL)
	DEC HL
	LD A,(HL)
	LD (VAR_BYREF_FLAG),A
	DEC HL
	LD D,(HL)
	DEC HL
	LD E,(HL)
	DEC HL
	PUSH HL
	EX DE,HL
	LD (DESC1.TYPE_PTR),HL
	CALL LOAD_TYPE_DESC
	LD HL,(SYM_PTR)
	EX (SP),HL
	PUSH BC
.next_item_2:
	PUSH BC
	LD DE,0400H
	CALL SYM_PUT_WORD
.scan_loop_3:
	LD A,(HL)
	CALL SYM_PUT_BYTE
	BIT 7,(HL)
	DEC HL
	JR Z,.scan_loop_3
	PUSH HL
	CALL SYM_PUT_BYTE
	CALL SYM_PUT_WORD
	CALL SYM_PUT_WORD
	CALL SYM_LINK_ENTRY
	POP HL
	POP BC
	DJNZ .next_item_2
	POP BC
	EX (SP),HL
	XOR A
	LD (VAR_AT_FLAG),A
	CALL ALLOC_VAR_GROUP
	POP HL
	POP BC
	DJNZ .next_item
.if_match_7:
	LD B,C
	PUSH BC
	LD HL,(SYM_PTR)
	PUSH HL
	LD HL,(PROC_LOCALS_HI)
	PUSH HL
	LD HL,(FUNC_RET_ADDR)
	PUSH HL
	LD A,(FUNC_RET_TYPE)
	PUSH AF
	LD A,(FUNC_RET_SIZE)
	PUSH AF
	LD A,(PROC_IS_FUNC)
	PUSH AF
	LD HL,BLOCK_LVL
	INC (HL)
	CALL COMPILE_DECLS
	POP AF
	LD (PROC_IS_FUNC),A
	POP AF
	LD (FUNC_RET_SIZE),A
	POP AF
	LD (FUNC_RET_TYPE),A
	POP HL
	LD (FUNC_RET_ADDR),HL
	POP HL
	LD (PROC_LOCALS_HI),HL
	LD (PROC_LOCALS_LO),DE
	LD A,H
	OR L
	JR Z,.if_match_8
	SBC HL,DE
	JR Z,.if_match_8
	CALL EMIT_LD_BC
	EX DE,HL
	CALL EMIT_LD_HL
	emit_call SAVE_WORK_AREA
.if_match_8:
	POP HL
	POP BC
	INC B
	DEC B
	JP Z,.do_call
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): POP IY
	db	0FDH, 0E1H
.next_item_3:
	PUSH BC
	INC HL
	LD E,(HL)
	INC HL
	LD D,(HL)
	ADD HL,DE
	PUSH HL
	DEC HL
	DEC HL
.scan_loop_4:
	BIT 7,(HL)
	DEC HL
	JR Z,.scan_loop_4
	CALL LOAD_VAR_AND_TYPE
	LD A,(DESC1.ADDR_MODE)
	OR A
	JR NZ,.alt_branch_4
	LD A,(DESC1.TYPE_KIND)
	CP 03H
	JR C,.emit_code
	JR Z,.emit_code_3
	CP 04H
	JR Z,.emit_code_2
	CP 08H
	JR C,.emit_code
	JR Z,.emit_code_3
	CP 0AH
	JR NC,.emit_code_2
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): POP HL; POP DE; POP BC
	db	0E1H, 0D1H, 0C1H
	JR .emit_code_3

.emit_code:
	CALL EMIT_POP_HL
	LD HL,(DESC1.ADDR)
	CALL EMIT_LD_DE
	LD HL,(DESC1.SIZE)
	CALL EMIT_LD_BC
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): LDIR
	db	0EDH, 0B0H
	JR .cont_5

.alt_branch_4:
	XOR A
	LD (DESC1.ADDR_MODE),A
	LD A,04H
	LD (DESC1.TYPE_KIND),A
	LD HL,0002H
	LD (DESC1.SIZE),HL
.emit_code_2:
	CALL EMIT_POP_HL
.emit_code_3:
	CALL EMIT_VAR_STORE
.cont_5:
	POP HL
	POP BC
	DJNZ .next_item_3
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): PUSH IY
	db	0FDH, 0E5H
.do_call:
	CALL COMPILE_BLOCK_BODY
	LD HL,BLOCK_LVL
	DEC (HL)
	LD A,(PROC_IS_FUNC)
	OR A
	JR Z,.if_match_9
	LD HL,(FUNC_RET_ADDR)
	LD A,(FUNC_RET_TYPE)
	CP 08H
	JR NZ,.chk_next_2
	LD B,A
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): POP IY
	db	0FDH, 0E1H
	LD A,Z80.LD_HL
	CALL EMIT_A_HL
	emit_call PUSH_HL_STRING
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): PUSH IY
	db	0FDH, 0E5H
	JR .if_match_9

.chk_next_2:
	CP 09H
	JR NZ,.alt_branch_5
	LD A,Z80.LD_HL
	CALL EMIT_A_HL
	emit_call REAL_LOAD_FROM_HL
	JR .if_match_9

.alt_branch_5:
	LD A,Z80.LD_HL_MEM
	CALL EMIT_A_HL
	LD A,(FUNC_RET_SIZE)
	DEC A
	JR NZ,.if_match_9
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): LD H,00H
	db	26H, 00H
.if_match_9:
	LD HL,(PROC_LOCALS_HI)
	LD A,H
	OR L
	JR Z,.emit_code_5
	LD DE,(PROC_LOCALS_LO)
	SBC HL,DE
	JR Z,.emit_code_5
	LD A,(PROC_IS_FUNC)
	OR A
	JR Z,.emit_code_4
	LD A,(FUNC_RET_TYPE)
	CP 08H
	LD A,0D9H
	CALL NZ,EMIT_A
.emit_code_4:
	CALL EMIT_LD_BC
	EX DE,HL
	CALL EMIT_LD_DE
	emit_jp RESTORE_WORK
	JR .do_call_2

.emit_code_5:
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): RET
	db	0C9H
.do_call_2:
	CALL EXPECT_SEMI
	POP DE
	POP HL
	LD (SYM_PTR),HL
	LD (SYM_SEARCH_TOP),HL
	POP HL
	LD (SYM_SCOPE_END),HL
	EX DE,HL
	RET

CHECK_FORWARD_DEFS:
	LD HL,(SYM_PTR)
.scan_loop:
	LD DE,(SYM_SCOPE_END)
	OR A
	SBC HL,DE
	ADD HL,DE
	RET Z
	INC HL
	LD E,(HL)
	INC HL
	LD D,(HL)
	ADD HL,DE
	LD A,(HL)
	CP 06H
	JR Z,.if_match
	CP 05H
	JR NZ,.scan_loop
.if_match:
	PUSH HL
	DEC HL
	DEC HL
.scan_loop_2:
	BIT 7,(HL)
	DEC HL
	JR Z,.scan_loop_2
	LD A,(HL)
	OR A
	comp_err_nz 93			; Procedure eller funktion er ikke defineret korrekt (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
	POP HL
	JR .scan_loop

PARSE_VAR_IDENT_LIST:
	LD HL,(SYM_PTR)
	PUSH HL
	LD B,00H
.scan_loop:
	PUSH BC
	LD D,04H
	LD A,(REC_SCOPE_ID)
	LD E,A
	CALL SYM_PUT_WORD
	CALL PARSE_NEW_IDENT
	CALL SYM_PUT_BYTE
	CALL SYM_PUT_WORD
	CALL SYM_PUT_WORD
	CALL SYM_LINK_ENTRY
	POP BC
	INC B
	CALL MATCH_COMMA
	JR Z,.scan_loop
	POP HL
	RET

PARSE_VAR_TYPE_AT:
	LD HL,(SYM_PTR)
	PUSH HL
	CALL PARSE_TYPE
	POP HL
	CALL RESOLVE_PTR_TYPES
	CALL MATCH_KW_EXACT
	dw	KW_AT			; expected keyword string
	LD A,00H
	JR NZ,.alt_branch
	LD A,(REC_SCOPE_ID)
	OR A
	comp_err_nz 5			; Absolutte variable tillades ikke i poster (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
	LD BC,0400H
	CALL MATCH_SYM
	JR NZ,.do_call
	LD A,(HL)
	LD (VAR_BYREF_FLAG),A
	DEC HL
	LD D,(HL)
	DEC HL
	LD E,(HL)
	EX DE,HL
	JR .cont

.do_call:
	CALL PARSE_INT_CONST
.cont:
	LD (REC_CUR_OFF),HL
	LD A,0FFH
.alt_branch:
	LD (VAR_AT_FLAG),A
	RET

; --- 4601H: Parses named type identifier; rejects value file params (Err 7) ---
PARSE_TYPE_SPEC:
	CALL PARSE_TYPE_IDENT
	comp_err_nz 6			; Typeidentifier forventet (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
	XOR A
	LD (VAR_AT_FLAG),A
	LD A,(VAR_BYREF_FLAG)
	OR A
	RET NZ
	LD A,(DESC1.TYPE_KIND)
	CP 05H
	RET C
	CP 08H
	RET NC
	comp_err 7			; Filer må kun være VAR parametre (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
; Parses one `id1,id2: type [AT addr]` group and allocates symtab/data.
PARSE_VAR_GROUP:
	CALL PARSE_VAR_IDENT_LIST
	PUSH HL
	PUSH BC
	CALL EXPECT_COLON
	XOR A
	LD (VAR_BYREF_FLAG),A
	CALL PARSE_VAR_TYPE_AT
	POP BC
	LD A,(VAR_AT_FLAG)
	OR A
	JR Z,.if_match
	LD A,B
	DEC A
	comp_err_nz 95			; Ulovlig brug af AT specifikation (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
.if_match:
	POP HL
ALLOC_VAR_GROUP:
	PUSH BC
	PUSH HL
	LD A,(VAR_BYREF_FLAG)
	LD HL,0002H
	OR A
	JR NZ,.alt_branch
	LD HL,(DESC1.SIZE)
.alt_branch:
	EX DE,HL
	LD A,(REC_SCOPE_ID)
	OR A
	JR NZ,.alt_branch_2
	LD A,(VAR_AT_FLAG)
	OR A
	JR NZ,.alt_branch_2
	CALL ALLOC_DATA_MEM
	JR .cont

.alt_branch_2:
	LD HL,(REC_CUR_OFF)
	PUSH HL
	ADD HL,DE
	LD (REC_CUR_OFF),HL
	POP HL
.cont:
	EX DE,HL
	POP HL
	DEC HL
.next_item:
	DEC HL
	BIT 7,(HL)
	JR Z,.next_item
	DEC HL
	LD A,(VAR_BYREF_FLAG)
	LD (HL),A
	DEC HL
	LD (HL),D
	DEC HL
	LD (HL),E
	DEC HL
	LD DE,(DESC1.TYPE_PTR)
	LD (HL),D
	DEC HL
	LD (HL),E
	DEC HL
	DEC HL
	DEC HL
	POP BC
	DJNZ ALLOC_VAR_GROUP
	RET

; Parses a type specification into DESC1 (71FAH..7201H) and enters a
; type descriptor in the symbol table; comp_err 8 if unrecognized.
; BNF (App. E, s. 193): <type> ::= <simple type> | [ PACKED ] <structured type> | ^<type identifier>
PARSE_TYPE:
	CALL PARSE_TYPE_IDENT
	RET Z
	CALL MATCH_KW_EXACT
	dw	KW_PACKED		; expected keyword string
	CALL PARSE_ARRAY_TYPE
	RET Z
	CALL PARSE_RECORD_TYPE
	RET Z
	CALL PARSE_SET_TYPE
	RET Z
	CALL PARSE_POINTER_TYPE
	RET Z
	CALL PARSE_FILE_TYPE
	RET Z
	CALL PARSE_STRING_TYPE
	RET Z
	CALL PARSE_ENUM_TYPE
	RET Z
	CALL PARSE_SUBRANGE_TYPE
	RET Z
	comp_err 8			; Fejlagtig eller ukendt type (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
PARSE_TYPE_IDENT:
	LD BC,0300H
	CALL MATCH_SYM
	RET NZ
	LD D,(HL)
	DEC HL
	LD E,(HL)
	EX DE,HL
	LD (DESC1.TYPE_PTR),HL
	CALL LOAD_TYPE_DESC
	XOR A
	RET

; BNF (App. E, s. 193): <array type> ::= ARRAY [ <simple type> { , <simple type> } ] OF <type>
PARSE_ARRAY_TYPE:
	CALL MATCH_KW_EXACT
	dw	KW_ARRAY		; expected keyword string
	RET NZ
	CALL EXPECT_LBRACK
	LD B,00H
.scan_loop:
	PUSH BC
	CALL PARSE_SIMPLE_TYPE
	POP BC
	LD HL,(DESC1.TYPE_PTR)
	PUSH HL
	LD HL,(DESC1.HI_IDX)
	LD DE,(DESC1.LO_ELEM)
	OR A
	SBC HL,DE
	INC HL
	LD A,H
	OR L
	comp_err_z 70			; Memory overflow (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	PUSH HL
	INC B
	CALL MATCH_COMMA
	JR Z,.scan_loop
	PUSH BC
	CALL EXPECT_RBRACK
	CALL EXPECT_OF
	CALL PARSE_TYPE
	POP BC
.next_item:
	LD HL,(DESC1.TYPE_PTR)
	LD (DESC1.LO_ELEM),HL
	LD HL,(DESC1.SIZE)
	POP DE
	PUSH BC
	CALL MUL16_HL_DE
	comp_err_c 70			; Memory overflow (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	POP BC
	LD (DESC1.SIZE),HL
	POP HL
	LD (DESC1.HI_IDX),HL
	LD A,01H
	LD (DESC1.TYPE_KIND),A
	PUSH BC
	CALL ENTER_TYPE_DESC
	POP BC
	DJNZ .next_item
	RET

; Parses RECORD ... [CASE ... OF] ... END, computing field offsets & SIZE.
; BNF (App. E, s. 193-194): <record type> ::= RECORD <field list> END
PARSE_RECORD_TYPE:
	CALL MATCH_KW_EXACT
	dw	KW_RECORD		; expected keyword string
	RET NZ
	LD A,(REC_IN_VARIANT)
	PUSH AF
	LD A,(REC_SCOPE_ID)
	PUSH AF
	LD HL,REC_SCOPE_NEXT
	INC (HL)
	LD A,(HL)
	LD (REC_SCOPE_ID),A
	LD HL,(REC_CUR_OFF)
	PUSH HL
	LD HL,(REC_MAX_SIZE)
	PUSH HL
	LD HL,0000H
	LD (REC_CUR_OFF),HL
	LD (REC_MAX_SIZE),HL
	XOR A
	LD (REC_IN_VARIANT),A
	CALL .scan_loop
	LD HL,(REC_MAX_SIZE)
	LD (DESC1.SIZE),HL
	POP HL
	LD (REC_MAX_SIZE),HL
	POP HL
	LD (REC_CUR_OFF),HL
	LD A,(REC_SCOPE_ID)
	LD (DESC1.SUBKIND),A
	POP AF
	LD (REC_SCOPE_ID),A
	POP AF
	LD (REC_IN_VARIANT),A
	LD A,02H
	LD (DESC1.TYPE_KIND),A
	JP ENTER_TYPE_DESC

.scan_loop:
	CALL .cont_2
	RET Z
	CALL MATCH_KW_EXACT
	dw	KW_CASE			; expected keyword string
	JR Z,.do_call
	CALL PARSE_VAR_GROUP
	LD HL,(REC_CUR_OFF)
	LD DE,(REC_MAX_SIZE)
	OR A
	SBC HL,DE
	JR C,.chk_next
	ADD HL,DE
	LD (REC_MAX_SIZE),HL
.chk_next:
	CALL MATCH_SEMI
	JR Z,.scan_loop
	JR .cont

.do_call:
	CALL PARSE_TYPE_IDENT
	CALL NZ,PARSE_VAR_GROUP
	CALL EXPECT_OF
.scan_loop_2:
	CALL .cont_2
	RET Z
	LD HL,(REC_CUR_OFF)
	PUSH HL
.scan_loop_3:
	CALL PARSE_CONST
	CALL MATCH_COMMA
	JR Z,.scan_loop_3
	CALL EXPECT_COLON
	CALL EXPECT_LPAREN
	LD A,(REC_IN_VARIANT)
	PUSH AF
	LD A,0FFH
	LD (REC_IN_VARIANT),A
	CALL .scan_loop
	POP AF
	LD (REC_IN_VARIANT),A
	POP HL
	LD (REC_CUR_OFF),HL
	CALL MATCH_SEMI
	JR Z,.scan_loop_2
.cont:
	LD A,(REC_IN_VARIANT)
	OR A
	JP NZ,EXPECT_RPAREN
	CALL MATCH_KW_EXACT
	dw	KW_END			; expected keyword string
	RET Z
	comp_err 9			; END forventet (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
.cont_2:
	LD A,(REC_IN_VARIANT)
	OR A
	JP NZ,MATCH_RPAREN
	CALL MATCH_KW_EXACT
	dw	KW_END			; expected keyword string
	RET

; BNF (App. E, s. 194): <set type> ::= SET OF <simple type>
PARSE_SET_TYPE:
	CALL MATCH_KW_EXACT
	dw	KW_SET			; expected keyword string
	RET NZ
	CALL EXPECT_OF
	CALL PARSE_SIMPLE_TYPE
	LD HL,(DESC1.HI_IDX)
	LD DE,(DESC1.LO_ELEM)
	LD A,H
	OR D
	comp_err_nz 10			; Mængdes grundtype er for stor (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
	SRL L
	SRL L
	SRL L
	SRL E
	SRL E
	SRL E
	LD A,L
	INC A
	SUB E
	LD L,A
	LD (DESC1.SIZE),HL
	LD HL,(DESC1.TYPE_PTR)
	LD (DESC1.LO_ELEM),HL
	LD A,03H
	LD (DESC1.TYPE_KIND),A
	JP ENTER_TYPE_DESC

; BNF (App. E, s. 194): <pointer type> ::= ^<type identifier>
PARSE_POINTER_TYPE:
	CALL MATCH_CARET
	RET NZ
	LD DE,0000H
	CALL SYM_PUT_WORD
	LD HL,(SYM_PTR)
	PUSH HL
	CALL PARSE_IDENT_NODUP
	CALL SYM_LINK_ENTRY
	POP HL
	LD (DESC1.LO_ELEM),HL
	LD A,04H
	LD (DESC1.TYPE_KIND),A
	LD A,0FFH
	LD (DESC1.SUBKIND),A
	LD HL,0002H
	LD (DESC1.SIZE),HL
	JP ENTER_TYPE_DESC

; BNF (App. E, s. 194): <file type> ::= FILE OF <type>
PARSE_FILE_TYPE:
	CALL MATCH_KW_EXACT
	dw	KW_FILE			; expected keyword string
	RET NZ
	CALL MATCH_KW_EXACT
	dw	KW_OF			; expected keyword string
	JR NZ,.alt_branch
	CALL PARSE_TYPE
	LD A,(DESC1.TYPE_KIND)
	CP 05H
	JR C,.on_carry
	CP 08H
	JR NC,.on_carry
	comp_err 11			; Filelementer må ikke være filer (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
.on_carry:
	LD HL,(DESC1.TYPE_PTR)
	LD (DESC1.LO_ELEM),HL
	LD A,05H
	LD HL,FIB
	JR STORE_TYPE_TAG_SIZE

.alt_branch:
	LD A,07H
	LD HL,FIB.SEC_BUF
STORE_TYPE_TAG_SIZE:
	LD (DESC1.TYPE_KIND),A
	LD (DESC1.SIZE),HL
	JP ENTER_TYPE_DESC

; BNF (App. E, s. 193): <string type> ::= STRING [ <constant> ]
PARSE_STRING_TYPE:
	CALL MATCH_KW_EXACT
	dw	KW_STRING		; expected keyword string
	RET NZ
	CALL EXPECT_LBRACK
	CALL PARSE_INT_CONST
	INC H
	DEC H
	comp_err_nz 12			; Ulovlig strenglængde (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
	INC L
	DEC L
	comp_err_z 12			; Ulovlig strenglængde (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
	CALL EXPECT_RBRACK
	INC HL
	LD A,08H
	JR STORE_TYPE_TAG_SIZE

; Parses enumerated type `(id1, id2, ...)` and assigns next ENUM_TYPE_NEXT kind.
; BNF (App. E, s. 193): <scalar type> ::= ( <identifier> { , <identifier> } )
PARSE_ENUM_TYPE:
	CALL MATCH_LPAREN
	RET NZ
	LD HL,0FFFFH
.scan_loop:
	PUSH HL
	LD DE,0200H
	CALL SYM_PUT_WORD
	CALL PARSE_NEW_IDENT
	LD A,(ENUM_TYPE_NEXT)
	CALL SYM_PUT_BYTE
	POP DE
	INC DE
	PUSH DE
	CALL SYM_PUT_WORD
	CALL SYM_LINK_ENTRY
	POP HL
	CALL MATCH_COMMA
	JR Z,.scan_loop
	CALL EXPECT_RPAREN
	PUSH HL
	LD HL,ENUM_TYPE_NEXT
	LD A,(HL)
	INC (HL)
	POP HL
	LD DE,0000H
FINISH_SCALAR_TYPE:
	LD (DESC1.TYPE_KIND),A
	LD (DESC1.LO_ELEM),DE
	LD (DESC1.HI_IDX),HL
	LD A,D
	OR H
	LD HL,0001H
	JR Z,.if_match
	INC HL
.if_match:
	LD (DESC1.SIZE),HL
	JP ENTER_TYPE_DESC

; Parses subrange type `lo..hi` and validates matching scalar bounds.
; BNF (App. E, s. 193): <subrange type> ::= <constant> .. <constant>
PARSE_SUBRANGE_TYPE:
	CALL TRY_PARSE_CONST
	RET NZ
	LD A,B
	PUSH AF
	CP 0AH
	comp_err_c 13			; Ulovlig grundtype for delinterval (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
	PUSH HL
	CALL MATCH_KW_EXACT
	dw	KW_DOTDOT		; expected keyword string
	comp_err_nz 14			; '..' forventet (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
	CALL PARSE_CONST
	POP DE
	POP AF
	PUSH AF
	CP B
	comp_err_nz 15			; Uens typer i intervalgrænser (manual s. 207, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255)
	CALL CMP_HL_DE_SIGNED
	comp_err_c 16			; Øvre grænse større end nedre (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	POP AF
	JR FINISH_SCALAR_TYPE

; BNF (App. E, s. 193): <simple type> ::= <scalar type> | <subrange type> | <type identifier>
PARSE_SIMPLE_TYPE:
	CALL PARSE_SUBRANGE_TYPE
	RET Z
	CALL PARSE_ENUM_TYPE
	RET Z
	CALL PARSE_TYPE_IDENT
	comp_err_nz 17			; Fejlagtig eller ukendt simpel type (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	LD A,(DESC1.TYPE_KIND)
	CP 0AH
	RET NC
	comp_err 18			; Simpel type forventet (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
ENTER_TYPE_DESC:
	LD DE,0800H
	CALL SYM_PUT_WORD
	LD HL,(SYM_PTR)
	LD (DESC1.TYPE_PTR),HL
	LD HL,DESC1.TYPE_KIND
	LD B,08H
.next_item:
	LD A,(HL)
	CALL SYM_PUT_BYTE
	INC HL
	DJNZ .next_item
	CALL SYM_LINK_ENTRY
	XOR A
	RET

; Loads 8-byte type descriptor at (HL) into DESC2 (LOAD_TYPE_DESC2) or DESC1.
LOAD_TYPE_DESC2:
	LD DE,DESC2.TYPE_KIND
	JR COPY_TYPE_DESC_8

; Loads var addr/mode + 8-byte type descriptor from symtab entry HL into DESC1.
LOAD_VAR_AND_TYPE:
	LD A,(HL)
	DEC HL
	LD (DESC1.ADDR_MODE),A
	LD D,(HL)
	DEC HL
	LD E,(HL)
	DEC HL
	LD (DESC1.ADDR),DE
	LD D,(HL)
	DEC HL
	LD E,(HL)
	EX DE,HL
LOAD_TYPE_DESC:
	LD DE,DESC1.TYPE_KIND
COPY_TYPE_DESC_8:
	PUSH BC
	LD B,08H
.next_item:
	LD A,(HL)
	LD (DE),A
	DEC HL
	INC DE
	DJNZ .next_item
	POP BC
	RET

; Resolves forward-referenced ^Type pointer descriptors back to HL=stop_ptr.
RESOLVE_PTR_TYPES:
	LD (SYM_RESOLVE_END),HL
	LD HL,(SYM_PTR)
.scan_loop:
	LD BC,(SYM_RESOLVE_END)
	OR A
	SBC HL,BC
	ADD HL,BC
	RET Z
	INC HL
	LD C,(HL)
	INC HL
	LD B,(HL)
	ADD HL,BC
	LD A,(HL)
	CP 08H
	JR NZ,.scan_loop
	LD (HL),00H
	PUSH HL
	DEC HL
	DEC HL
	LD A,(HL)
	CP 04H
	JR NZ,.alt_branch
	DEC HL
	LD A,(HL)
	OR A
	JR Z,.alt_branch
	LD (HL),00H
	DEC HL
	PUSH HL
	LD E,(HL)
	DEC HL
	LD D,(HL)
	LD HL,(SYM_PTR)
.scan_loop_2:
	LD BC,(SYM_BASE)
	OR A
	SBC HL,BC
	ADD HL,BC
	comp_err_z 19			; Ukendt pointertype i typedefinition(er) (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	INC HL
	LD C,(HL)
	INC HL
	LD B,(HL)
	ADD HL,BC
	LD A,(HL)
	CP 03H
	JR NZ,.scan_loop_2
	PUSH HL
	PUSH DE
	DEC HL
	DEC HL
.scan_loop_3:
	LD A,(DE)
	CP (HL)
	JR Z,.if_match
	POP DE
	POP HL
	JR .scan_loop_2

.if_match:
	BIT 7,(HL)
	DEC HL
	DEC DE
	JR Z,.scan_loop_3
	POP BC
	POP BC
	LD B,(HL)
	DEC HL
	LD C,(HL)
	POP HL
	LD (HL),C
	DEC HL
	LD (HL),B
.alt_branch:
	POP HL
	JP .scan_loop

; Compiles BEGIN..END body and checks/emits any forward proc/func stubs.
; BNF (App. E, s. 196): <statement part> ::= <compound statement>
COMPILE_BLOCK_BODY:
	XOR A
	LD (FOR_DEPTH),A
	LD (WITH_DEPTH),A
	CALL STMT_BEGIN
	LD (BLK_EXIT_JP),IY
	CALL EMIT_JP_HL
	LD HL,(SYM_PTR)
.scan_loop:
	LD DE,(SYM_SEARCH_TOP)
	OR A
	SBC HL,DE
	ADD HL,DE
	JR NC,.no_carry
	INC HL
	LD C,(HL)
	INC HL
	LD B,(HL)
	INC HL
	LD A,(HL)
	INC HL
	LD E,(HL)
	INC HL
	LD D,(HL)
	PUSH HL
	PUSH BC
	LD B,A
	LD A,D
	OR E
	JR Z,.if_match
	EX DE,HL
	DEC HL
	LD A,(HL)
	LD C,A
	INC A
	comp_err_z 20			; Udefineret label i sætningsdel (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	DEC HL
	LD D,(HL)
	DEC HL
	LD E,(HL)
	JR .cont

.if_match:
	LD DE,(BLK_EXIT_JP)
	LD C,00H
.cont:
	POP HL
	LD A,B
	SUB C
	JR NZ,.err_exit
	CALL PATCH_DE_AT_HL
	JR .cont_2

.err_exit:
	comp_err_c 21			; Ulovlig GOTO i sætningsdel (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	PUSH DE
	PUSH AF
	CALL PATCH_IY_AT_HL
	POP AF
	LD B,A
.next_item:
	CALL EMIT_POP_HL
	DJNZ .next_item
	LD A,Z80.JP_NN
	POP HL
	CALL EMIT_A_HL
.cont_2:
	POP HL
	JR .scan_loop

.no_carry:
	LD HL,(BLK_EXIT_JP)
	INC HL
	PUSH IY
	POP DE
	DEC DE
	DEC DE
	OR A
	SBC HL,DE
	ADD HL,DE
	JP NZ,PATCH_IY_AT_HL
	DEC HL
	JP SET_PC_TO_HL

	ENDMODULE			; COMPILER
