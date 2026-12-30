; ============================================================================
; 06_COMPILER_STMT.ASM -- Compiler: Statements & 35 Built-in Procedures (4A60H..5527H)
; ============================================================================

	MODULE	COMPILER


; --- 4A60H: Parses compound statement `stmt1; stmt2; ... END` ---
; BNF (App. E, s. 196): <compound statement> ::= BEGIN <statement> { ; <statement> } END
STMT_BEGIN:
	CALL PARSE_STMT
	CALL MATCH_KW_EXACT
	dw	KW_END			; expected keyword string
	RET Z
	CALL EXPECT_STMT_SEMI
	JR STMT_BEGIN

; Parses one Pascal statement (keyword, assignment, proc call, label:,
; or built-in procedure) and emits Z80 code at IY.
; BNF (App. E, s. 196): <statement> ::= <simple statement> | <structured statement>
PARSE_STMT:
	LD A,0FFH
	LD (STMT_EMPTY),A
	LD A,(DIRECTIVES)
	LD (STMT_FLAGS),A
	BIT 3,A
	JR Z,.chk_next
	LD A,0FFH
	LD (RST38_USED),A
	CALL EMIT_A
.chk_next:
	CALL MATCH_KW_TBL
	db	02H			; token tag
	dw	STMT_KW_TBL		; keyword table
	JR Z,.if_match
	CALL TRY_PARSE_VAR
	JP Z,COMPILE_ASSIGN
	LD BC,0500H
	CALL MATCH_SYM
	JP Z,COMPILE_CALL
	LD BC,0100H
	CALL MATCH_SYM
	JR Z,.do_call
	LD BC,0600H
	CALL MATCH_SYM
	JP Z,COMPILE_FUNC_RESULT
	CALL MATCH_KW_TBL
	db	02H			; token tag
	dw	BI_TABLE_START		; keyword table
	RET NZ
.if_match:
	LD E,(HL)
	INC HL
	LD D,(HL)
	EX DE,HL
	JP (HL)

.do_call:
	CALL EXPECT_COLON
	LD A,(BLOCK_LVL)
	CP (HL)
	comp_err_nz 92			; Label er ikke indenfor denne blok (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
	DEC HL
	LD A,(HL)
	INC A
	comp_err_nz 22			; Label er allerede defineret (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	LD A,(FOR_DEPTH)
	LD (HL),A
	PUSH IY
	POP DE
	DEC HL
	LD (HL),D
	DEC HL
	LD (HL),E
	JR PARSE_STMT

; --- 4AD8H: IF <bool> THEN <stmt> [ELSE <stmt>] ---
; BNF (App. E, s. 198): <if statement> ::= IF <expression> THEN <statement> [ ELSE <statement> ]
STMT_IF:
	CALL EXPR_BOOL
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): BIT 0,L; db CAh
	db	0CBH, 45H, 0CAH
	PUSH IY
	CALL EMIT_HL
	CALL MATCH_KW_EXACT
	dw	KW_THEN			; expected keyword string
	comp_err_nz 23			; THEN forventet (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	CALL PARSE_STMT
	CALL MATCH_KW_EXACT
	dw	KW_ELSE			; expected keyword string
	JR NZ,.alt_branch
	CALL EMIT_JP_OP
	POP HL
	PUSH IY
	CALL EMIT_HL
	CALL PATCH_IY_AT_HL
	CALL PARSE_STMT
.alt_branch:
	POP HL
	JP PATCH_IY_AT_HL

; --- 4B0DH: WHILE <bool> DO <stmt> ---
; BNF (App. E, s. 198): <while statement> ::= WHILE <expression> DO <statement>
STMT_WHILE:
	PUSH IY
	CALL EXPR_BOOL
	CALL MATCH_KW_EXACT
	dw	KW_DO			; expected keyword string
	comp_err_nz 24			; DO forventet (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): BIT 0,L; db CAh
	db	0CBH, 45H, 0CAH
	PUSH IY
	CALL EMIT_HL
	CALL PARSE_STMT
	POP DE
	POP HL
	LD A,Z80.JP_NN
	CALL EMIT_A_HL
	EX DE,HL
	JP PATCH_IY_AT_HL

; --- 4B35H: REPEAT <stmts> UNTIL <bool> ---
; BNF (App. E, s. 198): <repeat statement> ::= REPEAT <statement> { ; <statement> } UNTIL <expression>
STMT_REPEAT:
	PUSH IY
.scan_loop:
	CALL PARSE_STMT
	CALL MATCH_KW_EXACT
	dw	KW_UNTIL		; expected keyword string
	JR Z,.do_call
	CALL EXPECT_STMT_SEMI
	JR .scan_loop

.do_call:
	CALL EXPR_BOOL
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): BIT 0,L; db CAh
	db	0CBH, 45H, 0CAH
	POP HL
	JP EMIT_HL

; --- 4B54H: FOR <var> := <expr> TO|DOWNTO <expr> DO <stmt> ---
; BNF (App. E, s. 198-199): <for statement> ::= FOR <var> := <expr> ( TO | DOWNTO ) <expr> DO <statement>
STMT_FOR:
	LD BC,0400H
	CALL MATCH_SYM
	comp_err_nz 25			; Fejlagtig eller ukendt variabelidentifier (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	CALL LOAD_VAR_AND_TYPE
	LD A,(DESC1.ADDR_MODE)
	OR A
	JR NZ,.err_exit
	LD A,(DESC1.TYPE_KIND)
	CP 0AH
	JR NC,.do_call
.err_exit:
	comp_err 26			; Variabeltype er ikke en simpel type (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
.do_call:
	CALL PUSH_DESC1
	LD A,(DESC1.TYPE_KIND)
	PUSH AF
	CALL EXPECT_ASSIGN
	CALL REL_EXPR
	CALL EMIT_PUSH_HL
	POP AF
	PUSH AF
	CP B
	comp_err_nz 27			; Uens typer i FOR sætnings udtryk (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	CALL MATCH_KW_TBL
	db	01H			; token tag
	dw	FOR_DIR_KW_TBL		; keyword table
	comp_err_nz 28			; TO eller DOWNTO forventet (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	LD E,(HL)
	PUSH DE
	CALL REL_EXPR
	POP DE
	POP AF
	PUSH DE
	CP B
	comp_err_nz 27			; Uens typer i FOR sætnings udtryk (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	CALL MATCH_KW_EXACT
	dw	KW_DO			; expected keyword string
	comp_err_nz 24			; DO forventet (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): POP DE
	db	0D1H
	POP DE
	CALL PEEK_DESC1
	PUSH DE
	LD A,E
	LD HL,FOR_TO_SETUP
	CP Z80.INC_HL
	JR Z,.emit_code
	LD HL,FOR_DOWNTO_SETUP
.emit_code:
	CALL EMIT_CALL_HL
	PUSH IY
	CALL EMIT_INLINE_BYTES
	db	06H			; emit 6 byte(s): LD A,D; OR E; JP Z,0000H; PUSH DE
	db	7AH, 0B3H, 0CAH, 00H, 00H, 0D5H
	CALL EMIT_VAR_STORE
	LD HL,FOR_DEPTH
	INC (HL)
	CALL PARSE_STMT
	LD HL,FOR_DEPTH
	DEC (HL)
	POP HL
	POP DE
	CALL POP_DESC1
	PUSH HL
	LD HL,(DESC1.ADDR)
	LD A,Z80.LD_HL_MEM
	CALL EMIT_A_HL
	LD A,(DESC1.SIZE)
	DEC A
	JR NZ,.alt_branch
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): LD H,00H
	db	26H, 00H
.alt_branch:
	LD A,E
	CALL EMIT_A			; emit INC HL (TO) or DEC HL (DOWNTO)
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): POP DE; DEC DE; db C3h
	db	0D1H, 1BH, 0C3H
	POP HL
	CALL EMIT_HL
	INC HL
	INC HL
	INC HL
	JP PATCH_IY_AT_HL

; --- 4C0AH: CASE <simple_expr> OF <branches> [ELSE <stmts>] END ---
; BNF (App. E, s. 198): <case statement> ::= CASE <expr> OF <case elem> { ; <case elem> } [ OTHERWISE <stmts> ] END
STMT_CASE:
	CALL EXPR_SIMPLE
	LD (CASE_EXPR_TYPE),A
	XOR A
	LD (CASE_LAST_JP),A
	CALL EXPECT_OF
	LD B,00H
	PUSH BC
.scan_loop:
	LD B,01H
.scan_loop_2:
	PUSH BC
	LD HL,CASE_LAST_JP
	BIT 7,(HL)
	JR Z,.do_call
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): ADD HL,DE
	db	19H
	BIT 4,(HL)
	JR Z,.do_call
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): ADD HL,BC
	db	09H
.do_call:
	CALL PARSE_CONST
	LD A,(CASE_EXPR_TYPE)
	CP B
	comp_err_nz 29			; Konstant er ikke af samme type som CASE udtryk (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	CALL EMIT_LD_DE
	PUSH HL
	CALL MATCH_KW_EXACT
	dw	KW_DOTDOT		; expected keyword string
	POP HL
	JR NZ,.emit_code
	PUSH HL
	CALL PARSE_CONST
	LD A,(CASE_EXPR_TYPE)
	CP B
	comp_err_nz 29			; Konstant er ikke af samme type som CASE udtryk (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	POP DE
	OR A
	SBC HL,DE
	INC HL
	CALL EMIT_LD_BC
	CALL EMIT_INLINE_BYTES
	db	06H			; emit 6 byte(s): OR A; SBC HL,DE; OR A; SBC HL,BC
	db	0B7H, 0EDH, 52H, 0B7H, 0EDH, 42H
	LD A,0DAH
	JR .cont

.emit_code:
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): OR A; SBC HL,DE
	db	0B7H, 0EDH, 52H
	LD A,0CAH
.cont:
	LD (CASE_LAST_JP),A
	CALL MATCH_COLON
	POP BC
	JR Z,.if_match
	LD A,(CASE_LAST_JP)
	CALL EMIT_A
	PUSH IY
	CALL EMIT_HL
	CALL EXPECT_COMMA
	INC B
	JR .scan_loop_2

.if_match:
	PUSH IY
	POP DE
	INC DE
	INC DE
	INC DE
.next_item:
	DEC B
	JR Z,.if_match_2
	POP HL
	CALL PATCH_DE_AT_HL
	JR .next_item

.if_match_2:
	LD A,(CASE_LAST_JP)
	RES 3,A
	CALL EMIT_A
	POP BC
	PUSH IY
	INC B
	PUSH BC
	CALL EMIT_HL
	LD A,(CASE_LAST_JP)
	PUSH AF
	LD A,(CASE_EXPR_TYPE)
	PUSH AF
	CALL PARSE_STMT
	POP AF
	LD (CASE_EXPR_TYPE),A
	POP AF
	LD (CASE_LAST_JP),A
	CALL MATCH_SEMI
	LD E,01H
	JR Z,.if_match_3
	DEC E
.if_match_3:
	PUSH DE
	CALL MATCH_KW_EXACT
	dw	KW_END			; expected keyword string
	POP DE
	JR Z,.if_match_4
	CALL EMIT_JP_OP
	POP BC
	POP HL
	PUSH IY
	PUSH BC
	PUSH DE
	CALL EMIT_HL
	CALL PATCH_IY_AT_HL
	CALL MATCH_KW_EXACT
	dw	KW_OTHERWISE		; expected keyword string
	POP DE
	JR Z,.scan_loop_3
	DEC E
	JP Z,.scan_loop
	LD A,(STMT_EMPTY)
	OR A
	comp_err_z 30			; END eller OTHERWISE forventet (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	comp_err 60			; Syntaksfejl eller ukendt identifier i sætning (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
.scan_loop_3:
	CALL PARSE_STMT
	CALL MATCH_KW_EXACT
	dw	KW_END			; expected keyword string
	JR Z,.if_match_4
	CALL EXPECT_STMT_SEMI
	JR .scan_loop_3

.if_match_4:
	POP BC
.next_item_2:
	POP HL
	CALL PATCH_IY_AT_HL
	DJNZ .next_item_2
	RET

; --- 4D0FH: `GOTO label` -- records forward/backward patch entry in symtab ---
; BNF (App. E, s. 197): <goto statement> ::= GOTO <label>
STMT_GOTO:
	LD BC,0100H
	CALL MATCH_SYM
	comp_err_nz 31			; Ukendt label (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	LD A,(BLOCK_LVL)
	CP (HL)
	comp_err_nz 92			; Label er ikke indenfor denne blok (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
	EX DE,HL
EMIT_GOTO_FIXUP:
	CALL SYM_PUT_WORD
	LD A,(FOR_DEPTH)
	CALL SYM_PUT_BYTE
	CALL EMIT_JP_OP
	PUSH IY
	POP DE
	CALL SYM_PUT_WORD
	JP EMIT_HL

; --- 4D37H: `WITH rec1, rec2 DO stmt` -- pushes record scope(s) & base ptr(s) ---
; BNF (App. E, s. 199): <with statement> ::= WITH <record var> { , <record var> } DO <statement>
STMT_WITH:
	LD A,(WITH_DEPTH)
	PUSH AF
.scan_loop:
	LD A,(BLK_WITH_MAX)
	LD HL,WITH_DEPTH
	CP (HL)
	comp_err_z 32			; For mange nestede WITH sætninger (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	CALL PARSE_VAR_ADDR
	LD A,(DESC1.TYPE_KIND)
	CP 02H
	comp_err_nz 33			; Postvariabel forventet (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD HL,WITH_DEPTH
	LD E,(HL)
	LD D,00H
	INC (HL)
	LD HL,WITH_SCOPES
	ADD HL,DE
	LD A,(DESC1.SUBKIND)
	LD (HL),A
	LD HL,(WITH_ADDR)
	ADD HL,DE
	ADD HL,DE
	LD A,Z80.LD_MEM_HL
	CALL EMIT_A_HL
	CALL MATCH_COMMA
	JR Z,.scan_loop
	CALL MATCH_KW_EXACT
	dw	KW_DO			; expected keyword string
	comp_err_nz 24			; DO forventet (manual s. 208, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=256)
	CALL PARSE_STMT
	POP AF
	LD (WITH_DEPTH),A
	RET

; --- 4D81H: `CODE <|> expr, ...` -- inline Z80 machine-code bytes/words ---
; BNF (App. E, s. 197-198): <code statement> ::= CODE <code element> { , <code element> }
STMT_CODE:
	LD A,3EH
	CALL MATCH_CHAR
	LD A,02H
	JR Z,.if_match
	LD A,3CH
	CALL MATCH_CHAR
	LD A,01H
	JR Z,.if_match
	XOR A
.if_match:
	LD (CODE_SIZE),A
	XOR A
	LD H,A
	LD L,A
	LD B,A
.scan_loop:
	PUSH BC
	PUSH HL
	CALL TRY_PARSE_CONST
	JR NZ,.alt_branch
	LD A,B
	CP 0AH
	JR Z,.if_match_3
	comp_err 50			; Integer konstant forventet (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
.alt_branch:
	LD HL,CODE_SIZE
	LD A,(HL)
	OR A
	JR NZ,.alt_branch_2
	LD (HL),02H
.alt_branch_2:
	LD A,2AH
	CALL MATCH_CHAR
	JR NZ,.alt_branch_3
	PUSH IY
	POP HL
	JR .if_match_3

.alt_branch_3:
	LD BC,0400H
	CALL MATCH_SYM
	JR NZ,.alt_branch_4
	CALL LOAD_VAR_AND_TYPE
	LD HL,(DESC1.ADDR)
	JR .if_match_3

.alt_branch_4:
	LD BC,0500H
	CALL MATCH_SYM
	JR Z,.if_match_2
	LD BC,0600H
	CALL MATCH_SYM
	comp_err_nz 94			; Fejl i CODE sætning (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
.if_match_2:
	DEC HL
	DEC HL
	LD D,(HL)
	DEC HL
	LD E,(HL)
	EX DE,HL
.if_match_3:
	POP DE
	POP BC
	DEC B
	JR NZ,.alt_branch_5
	CALL NEG_HL
.alt_branch_5:
	ADD HL,DE
	LD B,00H
	LD A,2BH
	CALL MATCH_CHAR
	JR Z,.scan_loop
	INC B
	LD A,2DH
	CALL MATCH_CHAR
	JR Z,.scan_loop
	LD A,(CODE_SIZE)
	CP 01H
	JR Z,.if_match_4
	JR NC,.emit_code
	INC H
	DEC H
	JR NZ,.emit_code
.if_match_4:
	LD A,L
	CALL EMIT_A
	JR .chk_next

.emit_code:
	CALL EMIT_HL
.chk_next:
	CALL MATCH_COMMA
	JP Z,STMT_CODE
	RET

; Emits a procedure or function call for symbol at HL, evaluating and
; pushing arguments onto the Z80 stack before CALL target.
COMPILE_CALL:
	DEC HL
	LD B,(HL)
	DEC HL
	LD D,(HL)
	DEC HL
	LD E,(HL)
	DEC HL
	PUSH DE
	LD D,(HL)
	DEC HL
	LD E,(HL)
	DEC HL
	PUSH DE
	DEC HL
	DEC HL
	LD D,(HL)
	DEC HL
	LD E,(HL)
	DEC HL
	PUSH DE
	LD D,(HL)
	DEC HL
	LD E,(HL)
	DEC HL
	PUSH DE
	INC B
	DEC B
	JP Z,.if_match_2
	CALL EXPECT_LPAREN
.scan_loop:
	PUSH BC
	LD B,(HL)
	DEC HL
	LD A,(HL)
	DEC HL
	LD (DESC1.ADDR_MODE),A
	LD D,(HL)
	DEC HL
	LD E,(HL)
	DEC HL
	LD C,B
.scan_loop_2:
	BIT 7,(HL)
	DEC HL
	JR Z,.scan_loop_2
	DJNZ .scan_loop_2
	LD B,C
	PUSH HL
	EX DE,HL
	CALL LOAD_TYPE_DESC
.scan_loop_3:
	PUSH BC
	LD A,(DESC1.ADDR_MODE)
	OR A
	JR NZ,.do_call_2
	LD A,(DESC1.TYPE_KIND)
	CP 03H
	JR C,.do_call
	CALL EVAL_EXPR_SAVE_VAR
	CALL COERCE_AND_CHECK_TYPE
	LD A,(DESC1.TYPE_KIND)
	CP 04H
	JR Z,.emit_code
	CP 09H
	JR C,.on_carry
	JR NZ,.emit_code
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): PUSH BC; PUSH DE
	db	0C5H, 0D5H
	JR .emit_code

.do_call:
	CALL PUSH_DESC1
	CALL PARSE_VAR_OR_STR_CONST
	JR .do_call_3

.do_call_2:
	CALL PUSH_DESC1
	CALL PARSE_VAR_ADDR
.do_call_3:
	CALL PEEK_DESC2
	LD A,(DESC2.TYPE_KIND)
	CP 00H
	CALL NZ,CHECK_STRUCT_TYPE_EQ
	CALL POP_DESC1
.emit_code:
	CALL EMIT_PUSH_HL
.on_carry:
	POP BC
	DEC B
	JR Z,.if_match
	CALL EXPECT_COMMA
	JR .scan_loop_3

.if_match:
	POP HL
	POP BC
	DEC B
	JR Z,.do_call_4
	CALL EXPECT_COMMA
	JR .scan_loop

.do_call_4:
	CALL EXPECT_RPAREN
.if_match_2:
	POP DE				; DE = sec_count (0 for normal proc)
	POP HL				; HL = start_rec in .00N
	LD A,D
	OR E
	JR Z,.if_match_3
	CALL EMIT_LD_HL			; overlay: emit LD HL,start_rec; LD DE,sec_count
	EX DE,HL
	CALL EMIT_LD_DE
.if_match_3:
	POP DE
	POP HL
	LD A,Z80.CALL_NN			; CALL proc (or stub+00h for overlay)
	JP EMIT_A_HL

; Emits assignment code for lvalue in DESC1/VAR_ADDR_MODE, parsing ':='
; and RHS expression with type coercion/range checks.
; BNF (App. E, s. 196): <assignment statement> ::= <variable> := <expression> | <func id> := <expression>
COMPILE_ASSIGN:
	LD A,(DESC1.TYPE_KIND)
	CP 00H
	JR Z,.err_exit
	CP 05H
	JR C,.on_carry
	CP 08H
	JR NC,.on_carry
.err_exit:
	comp_err 35			; Ulovlig tilskrivning (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
.on_carry:
	LD A,(VAR_ADDR_MODE)
	BIT 1,A
	JR NZ,.emit_code
	BIT 0,A
	JR Z,.if_match
	LD A,0FFH
.if_match:
	LD HL,(VAR_ADDR_VAL)
	LD (DESC1.ADDR),HL
	JR .cont

.emit_code:
	CALL EMIT_VAR_ADDR
	CALL EMIT_PUSH_HL
	LD A,01H
.cont:
	LD (DESC1.ADDR_MODE),A
	CALL EXPECT_ASSIGN
	LD A,(DESC1.TYPE_KIND)
	CP 03H
	JP NC,ASSIGN_SCALAR_RHS
	CALL PUSH_DESC1
	CALL PARSE_VAR_OR_STR_CONST
	CALL POP_DESC2
	CALL CHECK_STRUCT_TYPE_EQ
	LD A,(DESC2.ADDR_MODE)
	DEC A
	JR Z,.emit_code_3
	INC A
	JR Z,.emit_code_2
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): db EDh 5Bh
	db	0EDH, 5BH
	JR .cont_2

.emit_code_2:
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): db 11h
	db	11H
.cont_2:
	LD HL,(DESC2.ADDR)
	CALL EMIT_HL
	JR .cont_3

.emit_code_3:
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): POP DE
	db	0D1H
.cont_3:
	LD HL,(DESC2.SIZE)
	CALL EMIT_LD_BC
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): LDIR
	db	0EDH, 0B0H
	RET

; Coerces expr kind B (INT->REAL, CHAR->STRING[1], etc.) to match DESC1.
COERCE_AND_CHECK_TYPE:
	LD A,(DESC1.TYPE_KIND)
	CP 09H
	JR NZ,.chk_next
	LD A,B
	CP 0AH
	JR NZ,.alt_branch
	LD B,09H
	LD HL,INT_TO_REAL
	JR .emit_code

.chk_next:
	CP 08H
	JR NZ,.chk_next_2
	LD A,B
	CP 0CH
	JR NZ,.alt_branch
	LD B,08H
	CALL EMIT_INLINE_BYTES
	db	04H			; emit 4 byte(s): LD H,L; LD L,01H; PUSH HL
	db	65H, 2EH, 01H, 0E5H
	JR .alt_branch

.chk_next_2:
	CP 0CH
	JR NZ,.alt_branch
	LD A,B
	CP 08H
	JR NZ,.alt_branch
	LD B,0CH
	LD HL,STRTOCHAR
.emit_code:
	CALL EMIT_CALL_HL
.alt_branch:
	LD A,(DESC1.TYPE_KIND)
	CP B
	JR NZ,.err_exit
	CP 03H
	JR NZ,.chk_next_3
	LD A,C
	OR A
	RET Z
	LD HL,(DESC1.LO_ELEM)
	CP (HL)
	RET Z
	JR .err_exit

.chk_next_3:
	CP 04H
	RET NZ
	LD HL,(EXPR_PTR_TYPE1)
	LD A,H
	OR L
	RET Z
	LD DE,(DESC1.LO_ELEM)
	SBC HL,DE
	RET Z
.err_exit:
	comp_err 36			; Uens typer i tilskrivning eller parameterliste (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
; Checks structural/assignment compatibility of DESC1 against expr in B.
CHECK_STRUCT_TYPE_EQ:
	LD A,(DESC1.TYPE_KIND)
	CP 00H
	JR Z,.err_exit
	LD C,0BFH
	CP 0AH
	JR NC,.no_carry
	LD C,83H
	CP 08H
	JR NZ,.chk_next
	LD A,(STMT_FLAGS)
	BIT 5,A
	JR NZ,.no_carry
	LD C,80H
	JR .no_carry

.chk_next:
	CP 06H
	JR NC,.no_carry
	LD C,0B3H
	CP 03H
	JR NC,.no_carry
	LD C,0C3H
	CP 02H
	JR NC,.no_carry
	LD HL,(DESC1.HI_IDX)
	LD A,H
	OR L
	LD C,0BFH
	JR NZ,.no_carry
	LD HL,(DESC2.HI_IDX)
	LD A,(HL)
	CP 0AH
	JR NZ,.err_exit
	LD C,0B3H
.no_carry:
	LD HL,DESC1.TYPE_KIND
	LD DE,DESC2.TYPE_KIND
	LD B,08H
.next_item:
	RL C
	JR NC,.no_carry_2
	LD A,(DE)
	CP (HL)
	JR NZ,.err_exit
.no_carry_2:
	INC HL
	INC DE
	DJNZ .next_item
	RET

.err_exit:
	comp_err 36			; Uens typer i tilskrivning eller parameterliste (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
COMPILE_FUNC_RESULT:
	LD DE,0FFFCH
	ADD HL,DE
	LD D,(HL)
	DEC HL
	LD E,(HL)
	DEC HL
	PUSH DE
	LD D,(HL)
	DEC HL
	LD E,(HL)
	LD (DESC1.ADDR),DE
	POP HL
	CALL LOAD_TYPE_DESC
	XOR A
	LD (DESC1.ADDR_MODE),A
	CALL EXPECT_ASSIGN
ASSIGN_SCALAR_RHS:
	CALL EVAL_EXPR_SAVE_VAR
	CALL COERCE_AND_CHECK_TYPE
	JP EMIT_VAR_STORE

; --- 5025H ---
; --- 4FAFH..510FH: Built-in file/system procedures (Assign/Seek/Reset/Close/...) ---
BI_ASSIGN:
	CALL PARSE_PAREN_FILE_VAR
	LD HL,ASSIGN_CURSTR
	CP 06H
	JR NZ,BI_FILE_STR_ARG
	LD HL,ASSIGN_EMBEDDED
	CALL BI_FILE_STR_ARG
	JR BI_EMIT_IOCHECK

BI_FILE_STR_ARG:
	PUSH HL
	CALL EMIT_PUSH_HL
	CALL EXPECT_COMMA
	CALL EXPR_STR
	POP HL
BI_CLOSE_PAREN_CALL:
	CALL EXPECT_RPAREN
	JP EMIT_CALL_HL

; --- 5048H ---
BI_RENAME:
	CALL PARSE_PAREN_FILE_VAR
	LD HL,RENAME
	CALL BI_FILE_STR_ARG
	JR BI_EMIT_IOCHECK

; --- 5053H ---
BI_ERASE:
	CALL PARSE_PAREN_FILE_VAR
	LD HL,ERASE
	JR BI_CLOSE_PAREN_CALL

; --- 505BH ---
BI_CHAIN:
	LD HL,CHAIN_FILE
	JR BI_FILE_ONLY_CALL

; --- 5060H ---
BI_EXECUTE:
	LD HL,EXECUTE_FILE
BI_FILE_ONLY_CALL:
	PUSH HL
	CALL PARSE_PAREN_FILE_VAR
BI_POP_AND_CALL_IO:
	POP HL
BI_CALL_AND_IOCHECK:
	CALL BI_CLOSE_PAREN_CALL
BI_EMIT_IOCHECK:
	JP EMIT_IO_CHECK

; --- 506EH ---
BI_SEEK:
	CALL PARSE_PAREN_FILE_VAR
	CP 06H
	comp_err_z 75			; Tekstfiler tillades ikke her (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	LD HL,SEEK_TYPED
	CP 05H
	JR Z,.if_match
	LD HL,SEEK_UNTYPED
.if_match:
	PUSH HL
	CALL EMIT_PUSH_HL
	CALL EXPECT_COMMA
	CALL EXPR_TOP
	JR BI_POP_AND_CALL_IO

; --- 508DH ---
BI_FLUSH:
	CALL PARSE_PAREN_FILE_VAR
	CP 05H
	comp_err_nz 86			; Tekstfiler og typeløse filer tillades ikke her (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	LD HL,FLUSH
	JR BI_CALL_AND_IOCHECK

; --- 509BH ---
BI_RESET:
	LD HL,IO_RTL_TBL
	JR BI_RESET_REWRITE

; --- 50A0H ---
BI_REWRITE:
	LD HL,IO_RTL_TBL+6
BI_RESET_REWRITE:
	PUSH HL
	CALL PARSE_PAREN_FILE_VAR
	LD A,(DESC1.TYPE_KIND)
	CP 05H
	JR NZ,.alt_branch
	LD HL,(DESC1.LO_ELEM)
	CALL LOAD_TYPE_DESC2
	LD HL,(DESC2.SIZE)
	CALL EMIT_LD_DE
.alt_branch:
	POP HL
	JR BI_FILE_TBL_CALL_IO

; --- 50BDH ---
BI_CLOSE:
	CALL PARSE_PAREN_FILE_VAR
	LD HL,IO_RTL_TBL+12
BI_FILE_TBL_CALL_IO:
	CALL EXPECT_RPAREN
	CALL EMIT_FILE_TBL_CALL
	JR BI_EMIT_IOCHECK

EMIT_FILE_TBL_CALL:
	LD A,(DESC1.TYPE_KIND)
	SUB 05H
	ADD A,A
	LD E,A
	LD D,00H
	ADD HL,DE
	LD E,(HL)
	INC HL
	LD D,(HL)
	EX DE,HL
	JP EMIT_CALL_HL

; --- 50DCH..50EDH: I/O RTL address table (9 words) ---
IO_RTL_TBL:
	dw	TYPED_RESET
	dw	RESET_TEXT
	dw	UNTYPED_RESET
	dw	TYPED_REWRITE
	dw	REWRITE_TEXT
	dw	REWRITE_UNTYPED
	dw	TYPED_CLOSE
	dw	CLOSE_FILE
	dw	UNTYPED_CLOSE
PARSE_PAREN_FILE_VAR:
	CALL EXPECT_LPAREN
	CALL TRY_PARSE_FILE_VAR
	RET Z
	comp_err 74			; Filvariabel forventet (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
TRY_PARSE_FILE_VAR:
	CALL TRY_PARSE_VAR
	SCF
	RET NZ
	LD A,(DESC1.TYPE_KIND)
	CP 05H
	JR C,.on_carry
	CP 08H
	JR NC,.on_carry
	CALL EMIT_VAR_ADDR
	XOR A
	LD A,(DESC1.TYPE_KIND)
	RET

.on_carry:
	XOR A
	DEC A
	RET

BI_READLN:
	db	3EH			; skip-trick prefix (LD A,AFH; swallows next instruction)

; --- 5115H: Built-in READ / READLN statement codegen ---
BI_READ:
	XOR A
	LD (LN_FLAG),A
	CALL MATCH_LPAREN
	JR Z,.do_call
	CALL EMIT_STD_INPUT_PREP
	JR .cont_2

.do_call:
	CALL TRY_PARSE_FILE_VAR
	JR C,.emit_code_2
	JR NZ,.emit_code
	CP 05H
	JP Z,BI_TYPED_READ
	CP 06H
	comp_err_nz 76			; Typeløse filer tillades ikke her (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	emit_call SELECT_INPUT
	JR .chk_next_2

.emit_code:
	CALL EMIT_VAR_ADDR
	CALL EMIT_STD_INPUT_PREP
	JR .cont

.emit_code_2:
	CALL EMIT_STD_INPUT_PREP
.scan_loop:
	CALL PARSE_VAR_ADDR
.cont:
	LD A,(DESC1.TYPE_KIND)
	CP 08H
	JR C,.err_exit
	CP 0BH
	JR Z,.err_exit
	CP 0DH
	JR C,.chk_next
.err_exit:
	comp_err 71			; Variable af denne type kan ikke indlæses (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
.chk_next:
	CP 08H
	JR NZ,.alt_branch
	LD A,(DESC1.SIZE)
	DEC A
	LD H,A
	LD L,Z80.LD_B
	CALL EMIT_HL			; -> ld b,n (max string len)
	LD HL,READ_STRING
	JR .emit_code_3

.alt_branch:
	LD HL,READ_REAL
	CP 09H
	JR Z,.emit_code_3
	LD HL,READ_CHAR
	CP 0CH
	JR Z,.emit_code_3
	LD HL,READ_INTEGER
	LD A,(DESC1.SIZE)
	DEC A
	JR NZ,.emit_code_3
	LD HL,READBYTE
.emit_code_3:
	CALL EMIT_CALL_HL
.chk_next_2:
	CALL MATCH_COMMA
	JR Z,.scan_loop
	CALL EXPECT_RPAREN
.cont_2:
	LD HL,READLN_SKIP
EMIT_LN_AND_IOCHECK:
	LD A,(LN_FLAG)
	OR A
	CALL NZ,EMIT_CALL_HL
EMIT_IO_CHECK:
	LD A,(STMT_FLAGS)
	BIT 0,A
	RET Z
	LD HL,IORES_CHECK
	JP EMIT_CALL_HL

EMIT_STD_INPUT_PREP:
	LD HL,WRITELN_PROLOGUE
	LD A,(STMT_FLAGS)
	BIT 6,A
	JR Z,.emit_code
	LD HL,PREPINPUT
	LD A,(LN_FLAG)
	OR A
	JR Z,.emit_code
	LD HL,INPUT_SELECT
	XOR A
	LD (LN_FLAG),A
.emit_code:
	JP EMIT_CALL_HL

BI_WRITELN:
	db	3EH			; skip-trick prefix (LD A,AFH; swallows next instruction)

; --- 51CAH: Built-in WRITE / WRITELN statement codegen ---
BI_WRITE:
	XOR A
	LD (LN_FLAG),A
	CALL MATCH_LPAREN
	JR Z,.do_call
	emit_call WRITELN_PROLOGUE
	JP .cont_3

.do_call:
	CALL TRY_PARSE_FILE_VAR
	JR C,.on_carry
	JR NZ,.do_call_2
	CP 05H
	JP Z,BI_TYPED_WRITE
	CP 06H
	comp_err_nz 76			; Typeløse filer tillades ikke her (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	emit_call SELECT_OUTPUT
	JP .chk_next_2

.do_call_2:
	CALL EXPR_FROM_VAR
	emit_call WRITELN_PROLOGUE
	JR .cont

.on_carry:
	emit_call WRITELN_PROLOGUE
.scan_loop:
	CALL TRY_PARSE_UCONST
	JR NZ,.do_call_4
	LD A,B
	CP 08H
	JR NZ,.do_call_3
	LD A,(IX+0)
	CP ','
	JR Z,.if_match
	CP ')'
	JR NZ,.do_call_3
.if_match:
	emit_call FWRITE_INLINE_STR
	CALL EMIT_STR_WITH_LEN
	JP .chk_next_2

.do_call_3:
	CALL EXPR_FROM_CONST
	JR .cont

.do_call_4:
	CALL REL_EXPR
.cont:
	LD A,B
	CP 08H
	JR C,.err_exit
	CP 0DH
	JR C,.chk_next
.err_exit:
	comp_err 72			; Variable af denne type kan ikke udlæses (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
.chk_next:
	CP 0CH
	JR NZ,.do_call_5
	CALL MATCH_COLON
	JR NZ,.alt_branch_2
	CALL EMIT_CHAR_TO_STR
	JR .cont_2

.do_call_5:
	CALL FACTOR
	CALL MATCH_COLON
	JR NZ,.alt_branch
.cont_2:
	PUSH BC
	CALL EXPR_TOP
	POP BC
	LD A,B
	CP 09H
	JR NZ,.alt_branch_2
	CALL MATCH_COLON
	JR NZ,.emit_code_2
	PUSH BC
	CALL EMIT_PUSH_HL
	CALL EXPR_TOP
	POP BC
	JR .alt_branch_2

.alt_branch:
	LD HL,0000H
	LD A,B
	CP 09H
	JR NZ,.emit_code
	LD L,12H
.emit_code:
	CALL EMIT_LD_HL
	LD A,B
	CP 09H
	JR NZ,.alt_branch_2
.emit_code_2:
	CALL EMIT_PUSH_HL
	LD HL,0FFFFH
	CALL EMIT_LD_HL
.alt_branch_2:
	LD A,B
	LD HL,WRITE_STRING
	CP 08H
	JR Z,.emit_code_3
	LD HL,WRITE_REAL
	CP 09H
	JR Z,.emit_code_3
	LD HL,WRITE_INTEGER
	CP 0AH
	JR Z,.emit_code_3
	LD HL,WRITE_BOOLEAN
	CP 0BH
	JR Z,.emit_code_3
	LD HL,WRITE_CHAR
.emit_code_3:
	CALL EMIT_CALL_HL
.chk_next_2:
	CALL MATCH_COMMA
	JP Z,.scan_loop
	CALL EXPECT_RPAREN
.cont_3:
	LD HL,WRITE_CR_NL
	JP EMIT_LN_AND_IOCHECK

BI_TYPED_READ:
	LD HL,TYPED_READ_INT
	JR BI_TYPED_RW

BI_TYPED_WRITE:
	LD HL,TYPED_WRITE_INT
BI_TYPED_RW:
	LD (TYPED_RW_PROC),HL
	LD A,(LN_FLAG)
	OR A
	comp_err_nz 73			; Tekstfil forventet (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	emit_call TYPED_SELECT
	LD HL,(DESC1.LO_ELEM)
	CALL LOAD_TYPE_DESC2
.next_arg:
	CALL MATCH_COMMA
	JR NZ,.do_call
	CALL PUSH_DESC2
	CALL PARSE_VAR_ADDR
	CALL POP_DESC2
	CALL CHECK_STRUCT_TYPE_EQ
	LD HL,(TYPED_RW_PROC)
	CALL EMIT_CALL_HL
	JR .next_arg

.do_call:
	CALL EXPECT_RPAREN
	JP EMIT_IO_CHECK

; --- 52F8H ---
BI_BLOCKREAD:
	LD HL,BLOCKREAD
	JR BI_BLOCK_RW

; --- 52FDH ---
BI_BLOCKWRITE:
	LD HL,BLOCKWRITE
BI_BLOCK_RW:
	PUSH HL
	CALL PARSE_PAREN_FILE_VAR
	CP 07H
	comp_err_nz 87			; Typeløs fil forventet (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
	CALL EMIT_PUSH_HL
	CALL EXPECT_COMMA
	CALL PARSE_VAR_ADDR
	CALL EMIT_PUSH_HL
	CALL EXPECT_COMMA
	CALL EXPR_TOP
	CALL EMIT_PUSH_HL
	CALL EXPECT_COMMA
	CALL PARSE_VAR_ADDR
	LD A,(DESC1.TYPE_KIND)
	CP 0AH
	JR NZ,.err_exit
	LD A,(DESC1.SIZE)
	DEC A
	JR NZ,.alt_branch
.err_exit:
	comp_err 89			; Integer eller real variabel forventet (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
.alt_branch:
	JP BI_POP_AND_CALL_IO

; --- 5339H ---
; Built-in `Delete(s, idx, cnt)` string procedure codegen.
BI_DELETE:
	CALL EXPECT_LPAREN
	CALL PARSE_STRING_VAR
	CALL EMIT_PUSH_HL
	CALL EXPECT_COMMA
	CALL EXPR_TOP
	CALL EMIT_PUSH_HL
	CALL EXPECT_COMMA
	CALL EXPR_TOP
	LD HL,STR_DELETE
BI_STR_CLOSE_CALL:
	CALL EXPECT_RPAREN
	JP EMIT_CALL_HL

; --- 535AH ---
; Built-in `Insert(src, dst, idx)` string procedure codegen.
BI_INSERT:
	CALL EXPECT_LPAREN
	CALL EXPR_STR
	CALL EXPECT_COMMA
	CALL PARSE_STRING_VAR
	CALL EMIT_PUSH_HL
	LD A,(DESC1.SIZE)
	DEC A
	LD H,A
	LD L,06H
	PUSH HL
	CALL EXPECT_COMMA
	CALL EXPR_TOP
	POP HL
	CALL EMIT_HL
	LD HL,STR_INSERT
	JR BI_STR_CLOSE_CALL

PARSE_STRING_VAR:
	CALL PARSE_VAR_ADDR
	LD A,(DESC1.TYPE_KIND)
	CP 08H
	RET Z
	comp_err 85			; Strengvariabel forventet (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)

; --- 538DH ---
; Built-in `Str(val[:w[:d]], s)` number-to-string procedure codegen.
BI_STR:
	CALL EXPECT_LPAREN
	CALL EXPR_NUM
	CALL FACTOR
	CALL MATCH_COLON
	JR NZ,.alt_branch
	PUSH BC
	CALL EXPR_TOP
	CALL EMIT_PUSH_HL
	POP BC
	LD A,B
	CP 0AH
	JR Z,.do_call
	CALL MATCH_COLON
	JR NZ,.alt_branch_2
	PUSH BC
	CALL EXPR_TOP
	CALL EMIT_PUSH_HL
	POP BC
	JR .do_call

.alt_branch:
	LD HL,0000H
	LD A,B
	CP 0AH
	JR Z,.emit_code
	LD L,12H
.emit_code:
	CALL EMIT_LD_HL
	CALL EMIT_PUSH_HL
	LD A,B
	CP 0AH
	JR Z,.do_call
.alt_branch_2:
	LD HL,0FFFFH
	CALL EMIT_LD_HL
	CALL EMIT_PUSH_HL
.do_call:
	CALL EXPECT_COMMA
	PUSH BC
	CALL PARSE_STRING_VAR
	LD A,(DESC1.SIZE)
	DEC A
	LD H,A
	LD L,Z80.LD_B
	CALL EMIT_HL			; -> ld b,n (max string len)
	POP BC
	LD HL,INT_TO_STR
	LD A,B
	CP 0AH
	JR Z,BI_STR_VAL_DONE
	LD HL,REAL_TO_STR
BI_STR_VAL_DONE:
	JP BI_STR_CLOSE_CALL

; --- 53F5H ---
; Built-in `Val(s, var, code)` string-to-number procedure codegen.
BI_VAL:
	CALL EXPECT_LPAREN
	CALL EXPR_STR
	CALL EXPECT_COMMA
	CALL PARSE_VAR_ADDR
	LD A,(DESC1.TYPE_KIND)
	CP 09H
	JR Z,.if_match
	CP 0AH
	JR NZ,.err_exit
	LD A,(DESC1.SIZE)
	DEC A
	LD A,0AH
	JR NZ,.if_match
.err_exit:
	comp_err 89			; Integer eller real variabel forventet (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
.if_match:
	PUSH AF
	CALL EMIT_PUSH_HL
	CALL EXPECT_COMMA
	CALL PARSE_VAR_ADDR
	LD A,(DESC1.TYPE_KIND)
	CP 0AH
	JR NZ,.err_exit_2
	LD A,(DESC1.SIZE)
	DEC A
	JR NZ,.alt_branch
.err_exit_2:
	comp_err 90			; Integer variabel forventet (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)
.alt_branch:
	POP AF
	LD HL,STR_TO_INT
	CP 0AH
	JR Z,BI_STR_VAL_DONE
	LD HL,STR_TO_REAL
	JR BI_STR_VAL_DONE

; --- 5440H ---
; Built-in `GotoXY(x, y)` / `Randomize` / `New` / `Mark` / `Release` / `Allocate`.
BI_GOTOXY:
	CALL EXPECT_LPAREN
	CALL EXPR_TOP
	LD HL,GOTOXY
BI_SECOND_INT_ARG:
	PUSH HL
	CALL EMIT_PUSH_HL
	CALL EXPECT_COMMA
	CALL EXPR_TOP
	POP HL
	JR BI_CLOSE_CALL_TRAMP

; --- 5456H ---
BI_RANDOMIZE:
	LD HL,RANDOMIZE
	JP EMIT_CALL_HL

; --- 545CH ---
BI_NEW:
	CALL EXPECT_LPAREN
	CALL PARSE_VAR_ADDR
	LD A,(DESC1.TYPE_KIND)
	CP 04H
	JR NZ,ERR_PTR_VAR_EXP
	LD HL,(DESC1.LO_ELEM)
	CALL LOAD_TYPE_DESC2
	LD HL,(DESC2.SIZE)
	CALL EMIT_LD_DE
BI_EMIT_NEW_CALL:
	LD HL,HEAP_ALLOC
BI_CLOSE_CALL_TRAMP:
	JP BI_CLOSE_PAREN_CALL

; --- 547BH ---
BI_MARK:
	LD HL,SAVE_HEAP
	JR BI_MARK_RELEASE

; --- 5480H ---
BI_RELEASE:
	LD HL,RESTORE_HEAP
BI_MARK_RELEASE:
	PUSH HL
	CALL EXPECT_LPAREN
	CALL PARSE_VAR_ADDR
	POP HL
	LD A,(DESC1.TYPE_KIND)
	CP 04H
	JR Z,BI_CLOSE_CALL_TRAMP
ERR_PTR_VAR_EXP:
	comp_err 88			; Pointervariabel forventet (manual s. 212, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=260)

; --- 5496H ---
BI_ALLOCATE:
	CALL EXPECT_LPAREN
	CALL PARSE_VAR_ADDR
	LD A,(DESC1.TYPE_KIND)
	CP 04H
	JR NZ,ERR_PTR_VAR_EXP
	CALL EMIT_PUSH_HL
	CALL EXPECT_COMMA
	CALL EXPR_TOP
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): EX DE,HL; POP HL
	db	0EBH, 0E1H
	JR BI_EMIT_NEW_CALL

; --- 54B4H ---
; Built-in `OvDrive(d)` / `Move(src, dst, n)` / `Fill(dst, n, val)` / `Exit` / `Halt` / `Port` / `SPtr`.
BI_OVDRIVE:
	CALL EXPECT_LPAREN
	CALL EXPR_TOP
	LD HL,OVDRIVE
	JP BI_CLOSE_PAREN_CALL

; --- 54C0H ---
BI_MOVE:
	CALL EXPECT_LPAREN
	CALL PARSE_VAR_ADDR
	CALL EMIT_PUSH_HL
	CALL EXPECT_COMMA
	CALL PARSE_VAR_ADDR
	LD HL,MOVE
	JP BI_SECOND_INT_ARG

; --- 54D5H ---
BI_FILL:
	CALL EXPECT_LPAREN
	CALL PARSE_VAR_ADDR
	CALL EMIT_PUSH_HL
	CALL EXPECT_COMMA
	CALL EXPR_TOP
	CALL EMIT_PUSH_HL
	CALL EXPECT_COMMA
	CALL EXPR_SIMPLE
	LD HL,FILL_DEST
	JR BI_CLOSE_CALL_TRAMP

; --- 54F2H ---
BI_EXIT:
	LD DE,0000H
	JP EMIT_GOTO_FIXUP

; --- 54F8H ---
BI_HALT:
	LD HL,EXIT_STUB
	JP EMIT_JP_HL

; --- 54FEH ---
BI_PORT_PROC:
	CALL PARSE_INDEXED_ASSIGN
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): POP BC; OUT (C),L
	db	0C1H, 0EDH, 69H
	RET

; --- 5509H ---
BI_SPTR_PROC:
	CALL EXPECT_ASSIGN
	CALL EXPR_TOP
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): LD SP,HL
	db	0F9H
	RET

EVAL_EXPR_SAVE_VAR:
	CALL PUSH_DESC1
	CALL REL_EXPR
	CALL POP_DESC1
	RET

PARSE_INDEXED_ASSIGN:
	CALL BRACKET_EXPR_WRAP
	CALL EXPECT_ASSIGN
	CALL EMIT_PUSH_HL

	ENDMODULE			; COMPILER
