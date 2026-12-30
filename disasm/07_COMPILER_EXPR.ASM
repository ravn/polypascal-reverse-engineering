; ============================================================================
; 07_COMPILER_EXPR.ASM -- Compiler: Expressions, 44 Built-in Functions & Lvalues (5528H..61C5H)
; ============================================================================

	MODULE	COMPILER


; --- 5528H ---
; Top-level expression parser: evaluates relational/boolean/arithmetic
; expression, returning result type kind in B and code in IY.
EXPR_TOP:
	CALL REL_EXPR
	LD A,B
	CP 0AH
	RET Z
	comp_err 37			; Udtryk er ikke af typen integer (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
EXPR_NUM:
	CALL REL_EXPR
	LD A,B
	CP 0AH
	RET Z
	CP 09H
	RET Z
	comp_err 84			; Integer eller real udtryk forventet (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
EXPR_BOOL:
	CALL REL_EXPR
	LD A,B
	CP 0BH
	RET Z
	comp_err 38			; Udtryk er ikke af typen boolean (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
EXPR_SIMPLE:
	CALL REL_EXPR
CHECK_SIMPLE_EXPR:
	LD A,B
	CP 0AH
	RET NC
	CP 08H
	comp_err_nz 39			; Udtryk er ikke af en simpel type (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD B,0CH
	LD HL,STRTOCHAR
	JP EMIT_CALL_HL

EXPR_STR:
	CALL REL_EXPR
	LD A,B
	CP 08H
	RET Z
	CP 0CH
	comp_err_nz 40			; Udtryk er ikke af en strengtype (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
EMIT_CHAR_TO_STR:
	LD B,08H
	CALL EMIT_INLINE_BYTES
	db	04H			; emit 4 byte(s): LD H,L; LD L,01H; PUSH HL
	db	65H, 2EH, 01H, 0E5H
	RET

; --- 5579H: Relational expression (= <> >= <= > < IN) -> B=0BH (BOOL) ---
; BNF (App. E, s. 197): <expression> ::= <simple expression> [ <relational operator> <simple expression> ]
REL_EXPR:
	CALL ADD_EXPR
!REL_EXPR_TAIL:
	PUSH BC
	CALL MATCH_KW_TBL
	db	01H			; token tag
	dw	REL_OP_TBL		; keyword table
	POP BC
	RET NZ
	LD A,(HL)
	INC A
	JR Z,.op_in			; tag == 0FFH (REL_OP_IN) -> scalar IN set
	DEC A
	PUSH AF
	PUSH BC
	CALL FACTOR
	LD HL,(EXPR_PTR_TYPE1)
	PUSH HL
	CALL ADD_EXPR
	POP HL
	LD (EXPR_PTR_TYPE2),HL
	POP DE
	CALL COERCE_BINOP_ARGS
	POP AF
	LD E,A
	LD D,00H
	LD HL,REL_RTL_TBL		; row = op offset (0, 8, ..., 40)
	ADD HL,DE
	LD A,B
	CP TK_SET			; col +0: SET
	JR Z,.found_type
	INC HL
	INC HL
	CP TK_REAL			; col +2: REAL
	JR Z,.found_type
	INC HL
	INC HL
	CP TK_STRING			; col +4: STRING
	JR Z,.found_type
	INC HL				; col +6: scalar / pointer
	INC HL
.found_type:
	LD E,(HL)
	INC HL
	LD D,(HL)
	LD A,D
	OR E
	comp_err_z 42			; Operandtype(r) stemmer ikke overens med operator (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	EX DE,HL
	JR .emit_code

.op_in:
	LD A,B
	CP TK_INTEGER			; >= TK_INTEGER: already ordinal/scalar
	JR NC,.in_scalar
	CP TK_STRING
	comp_err_nz 42			; Operandtype(r) stemmer ikke overens med operator (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	emit_call STRTOCHAR		; allow 1-char STRING as CHAR
	LD B,TK_CHAR
.in_scalar:
	PUSH BC
	CALL EMIT_PUSH_HL
	CALL ADD_EXPR
	POP DE
	LD A,B
	CP TK_SET
	comp_err_nz 42			; Operandtype(r) stemmer ikke overens med operator (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD A,C
	OR A
	JR Z,.in_emit
	CP D
	comp_err_nz 41			; Uens typer i udtryk (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
.in_emit:
	LD HL,SET_TEST_RESULT
.emit_code:
	CALL EMIT_CALL_HL
	LD B,TK_BOOLEAN
	RET

; --- 55F9H..5628H: Relational operator RTL address table (24 words) ---
; Row offsets are referenced directly by REL_OP_TBL; columns: SET, REAL, STRING, scalar.
REL_RTL_TBL:
REL_RTL_EQ:	dw	EQSET, REAL_EQ, STRING_EQ, INT_EQ	; +00h (=)
REL_RTL_NE:	dw	NESET, REAL_NE, STRING_NE, INT_NE	; +08h (<>)
REL_RTL_GE:	dw	GESET, REAL_GE, STRING_GE, INT_GE	; +10h (>=)
REL_RTL_LE:	dw	LESET, REAL_LE, STRING_LE, INT_LE	; +18h (<=)
REL_RTL_GT:	dw	0000H, REAL_GT, STRING_GT, INT_GT	; +20h (>)
REL_RTL_LT:	dw	0000H, REAL_LT, STRING_LT, INT_LT	; +28h (<)

; --- 5629H: Additive expression (+ - OR EXOR) -> B=result type kind ---
; BNF (App. E, s. 197): <simple expression> ::= <term> { <adding operator> <term> }
ADD_EXPR:
	CALL MUL_EXPR
!ADD_EXPR_TAIL:
.scan_loop:
	PUSH BC
	CALL MATCH_KW_TBL
	db	01H			; token tag
	dw	ADD_OP_TBL		; keyword table
	POP BC
	RET NZ
	LD A,B
	CP 04H
	comp_err_z 42			; Operandtype(r) stemmer ikke overens med operator (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD A,(HL)
	PUSH AF
	PUSH BC
	CALL FACTOR
	CALL MUL_EXPR
	POP DE
	POP AF
	PUSH AF
	OR A
	JR NZ,.do_call
	LD A,B
	CP 0CH
	JR NZ,.do_call
	CALL EMIT_INLINE_BYTES
	db	04H			; emit 4 byte(s): LD H,L; LD L,01H; PUSH HL
	db	65H, 2EH, 01H, 0E5H
	LD B,08H
.do_call:
	CALL COERCE_BINOP_ARGS
	POP AF
	CP 02H
	JR NC,.no_carry
	PUSH AF
	LD A,B
	LD HL,SET_UNION
	LD DE,SET_DIFFERENCE
	CP 03H
	JR Z,.if_match
	LD HL,REAL_ADD
	LD DE,REAL_ABS
	CP 09H
	JR Z,.if_match
	CP 08H
	JR Z,.if_match_2
	CP 0AH
	comp_err_nz 42			; Operandtype(r) stemmer ikke overens med operator (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	POP AF
	DEC A
	JR Z,.emit_code
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): ADD HL,DE
	db	19H
	JR .scan_loop

.emit_code:
	CALL EMIT_INLINE_BYTES
	db	04H			; emit 4 byte(s): EX DE,HL; OR A; SBC HL,DE
	db	0EBH, 0B7H, 0EDH, 52H
	JR .scan_loop

.if_match:
	POP AF
	DEC A
	JR NZ,.scan_loop_2
	EX DE,HL
.scan_loop_2:
	CALL EMIT_CALL_HL
	JR .scan_loop

.if_match_2:
	POP AF
	DEC A
	comp_err_z 42			; Operandtype(r) stemmer ikke overens med operator (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD HL,STR_CONCAT
	JR .scan_loop_2

.no_carry:
	LD A,B
	JR NZ,.chk_next
	CP 0BH
	JR Z,.emit_code_2
	CP 0AH
	comp_err_nz 42			; Operandtype(r) stemmer ikke overens med operator (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): LD A,H; OR D; LD H,A
	db	7CH, 0B2H, 67H
.emit_code_2:
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): LD A,L; OR E; LD L,A
	db	7DH, 0B3H, 6FH
	JP .scan_loop

.chk_next:
	CP 0BH
	JR Z,.emit_code_3
	CP 0AH
	comp_err_nz 42			; Operandtype(r) stemmer ikke overens med operator (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): LD A,H; XOR D; LD H,A
	db	7CH, 0AAH, 67H
.emit_code_3:
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): LD A,L; XOR E; LD L,A
	db	7DH, 0ABH, 6FH
	JP .scan_loop

; --- 56E5H: Multiplicative expression (* / AND DIV MOD SHL SHR) ---
; BNF (App. E, s. 197): <term> ::= <complemented factor> { <multiplying operator> <complemented factor> }
MUL_EXPR:
	CALL .chk_next_2
!MUL_EXPR_TAIL:
.scan_loop:
	PUSH BC
	CALL MATCH_KW_TBL
	db	01H			; token tag
	dw	MUL_OP_TBL		; keyword table
	POP BC
	RET NZ
	LD A,B
	CP 04H
	comp_err_z 42			; Operandtype(r) stemmer ikke overens med operator (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD A,(HL)
	PUSH AF
	PUSH BC
	CALL FACTOR
	CALL .chk_next_2
	POP DE
	POP AF
	PUSH AF
	DEC A
	JR NZ,.do_call
	LD A,B
	CP 0AH
	JR NZ,.do_call
	emit_call INT_TO_REAL
	LD B,09H
.do_call:
	CALL COERCE_BINOP_ARGS
	POP AF
	LD E,A
	LD A,B
	INC E
	DEC E
	JR NZ,.alt_branch
	LD HL,SET_INTERSECTION
	CP 03H
	JR Z,.scan_loop_3
	LD HL,INT_MUL
	CP 0AH
	JR Z,.scan_loop_3
	LD HL,REAL_MUL
.scan_loop_2:
	CP 09H
	comp_err_nz 42			; Operandtype(r) stemmer ikke overens med operator (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
.scan_loop_3:
	CALL EMIT_CALL_HL
	JR .scan_loop

.alt_branch:
	LD HL,REAL_DIV
	DEC E
	JR Z,.scan_loop_2
	DEC E
	JR NZ,.chk_next
	CP 0BH
	JR Z,.emit_code
	CP 0AH
	comp_err_nz 42			; Operandtype(r) stemmer ikke overens med operator (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): LD A,H; AND D; LD H,A
	db	7CH, 0A2H, 67H
.emit_code:
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): LD A,L; AND E; LD L,A
	db	7DH, 0A3H, 6FH
	JR .scan_loop

.chk_next:
	CP 0AH
	comp_err_nz 42			; Operandtype(r) stemmer ikke overens med operator (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD HL,INT_DIV
	DEC E
	JR Z,.scan_loop_3
	LD HL,INT_MOD
	DEC E
	JR Z,.scan_loop_3
	LD HL,DE_SHL_HL
	DEC E
	JR Z,.scan_loop_3
	LD HL,DE_SHR_HL
	JR .scan_loop_3

.chk_next_2:
	CALL MATCH_KW_EXACT
	dw	KW_NOT			; expected keyword string
	JR NZ,.alt_branch_2
	CALL .alt_branch_2
	LD A,B
	CP 0AH
	JR Z,.emit_code_2
	CP 0BH
	comp_err_nz 42			; Operandtype(r) stemmer ikke overens med operator (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	CALL EMIT_INLINE_BYTES
	db	04H			; emit 4 byte(s): LD A,L; XOR 01H; LD L,A
	db	7DH, 0EEH, 01H, 6FH
	RET

.emit_code_2:
	CALL EMIT_INLINE_BYTES
	db	06H			; emit 6 byte(s): LD A,L; CPL; LD L,A; LD A,H; CPL; LD H,A
	db	7DH, 2FH, 6FH, 7CH, 2FH, 67H
	RET

.alt_branch_2:
	LD A,(EXPR_UNARY_SIGN)
	PUSH AF
	CALL PARSE_UNARY_SIGN
	LD A,E
	LD (EXPR_UNARY_SIGN),A
	CALL PARSE_PRIMARY
	LD A,(EXPR_UNARY_SIGN)
	LD E,A
	CALL CHECK_UNARY_SIGN
	JR Z,.pop_done
	LD A,B
	CP 0AH
	JR NZ,.emit_code_3
	CALL EMIT_INLINE_BYTES
	db	07H			; emit 7 byte(s): LD A,L; CPL; LD L,A; LD A,H; CPL; LD H,A; INC HL
	db	7DH, 2FH, 6FH, 7CH, 2FH, 67H, 23H
	JR .pop_done

.emit_code_3:
	CALL EMIT_INLINE_BYTES
	db	04H			; emit 4 byte(s): LD A,B; XOR 80H; LD B,A
	db	78H, 0EEH, 80H, 47H
.pop_done:
	POP AF
	LD (EXPR_UNARY_SIGN),A
	RET

; --- 57D9H: Saves LHS expression value (stack/EXX) before RHS in binary ops ---
; BNF (App. E, s. 197): <complemented factor> ::= [ NOT ] [ + | - ] <factor>
FACTOR:
	LD A,B
	CP 0AH
	JR NC,.emit_code
	CP 04H
	JR Z,.emit_code
	CP 08H
	RET Z
	CP 03H
	RET Z
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): PUSH BC; PUSH DE
	db	0C5H, 0D5H
.emit_code:
	JP EMIT_PUSH_HL

; Coerces lhs (kind D) and rhs (kind B) to common binary operand type.
COERCE_BINOP_ARGS:
	LD A,D
	CP 09H
	JR NZ,.chk_next
	LD A,B
	CP 0AH
	JR NZ,.alt_branch
	emit_call INT_TO_REAL
	LD B,09H
	JR .alt_branch

.chk_next:
	CP 08H
	JR NZ,.alt_branch
	LD A,B
	CP 0CH
	JR NZ,.alt_branch
	CALL EMIT_INLINE_BYTES
	db	04H			; emit 4 byte(s): LD H,L; LD L,01H; PUSH HL
	db	65H, 2EH, 01H, 0E5H
	LD B,08H
.alt_branch:
	LD A,B
	CP 09H
	JR NZ,.chk_next_2
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): EXX
	db	0D9H
	JR .cont

.chk_next_2:
	CP 08H
	JR NZ,.cont
	LD A,D
	CP 0CH
	JR NZ,.cont
	emit_call CHAR_TO_STRING
	LD D,08H
.cont:
	LD A,D
	CP 0AH
	JR Z,.if_match
	JR NC,.emit_code
	CP 04H
	JR Z,.emit_code
	CP 09H
	JR C,.on_carry
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): POP HL; POP DE; POP BC
	db	0E1H, 0D1H, 0C1H
	JR .on_carry

.if_match:
	LD A,B
	CP 09H
	JR NZ,.emit_code
	CALL EMIT_POP_HL
	emit_call INT_TO_REAL
	LD D,09H
	JR .on_carry

.emit_code:
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): POP DE
	db	0D1H
.on_carry:
	LD A,B
	CP D
	comp_err_nz 41			; Uens typer i udtryk (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	CP 03H
	JR NZ,.chk_next_3
	LD A,E
	CP C
	RET Z
	OR A
	RET Z
	LD A,C
	LD C,E
	OR A
	RET Z
	comp_err 41			; Uens typer i udtryk (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
.chk_next_3:
	CP 04H
	RET NZ
	LD HL,(EXPR_PTR_TYPE1)
	LD A,H
	OR L
	RET Z
	LD DE,(EXPR_PTR_TYPE2)
	LD A,D
	OR E
	RET Z
	SBC HL,DE
	RET Z
	comp_err 41			; Uens typer i udtryk (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
EXPR_FROM_CONST:
	LD DE,REL_EXPR_TAIL
	PUSH DE
	LD DE,ADD_EXPR_TAIL
	PUSH DE
	LD DE,MUL_EXPR_TAIL
	PUSH DE
	JR EMIT_CONST_VAL

EXPR_FROM_VAR:
	LD DE,REL_EXPR_TAIL
	PUSH DE
	LD DE,ADD_EXPR_TAIL
	PUSH DE
	LD DE,MUL_EXPR_TAIL
	PUSH DE
	JR EMIT_VAR_EXPR

; Parses primary expression: constant literal, variable, function call, or `(expr)`.
; BNF (App. E, s. 197): <factor> ::= <variable> | <unsigned constant> | ( <expression> ) | <func call> | <set>
PARSE_PRIMARY:
	CALL TRY_PARSE_UCONST
	JR NZ,PARSE_FUNC_OR_VAR
	LD A,(EXPR_UNARY_SIGN)
	LD E,A
	CALL APPLY_CONST_SIGN
	XOR A
	LD (EXPR_UNARY_SIGN),A
EMIT_CONST_VAL:
	LD A,B
	CP 09H
	JR NZ,.chk_next
	EXX
	PUSH BC
	PUSH DE
	PUSH HL
	LD BC,0331H
.next_item:
	LD A,C
	SUB 10H
	LD C,A
	CALL EMIT_A
	POP HL
	CALL EMIT_HL
	DJNZ .next_item
	LD B,09H
	RET

.chk_next:
	CP 08H
	JP NZ,EMIT_LD_HL
	emit_call PUSH_INLINE_STRING
	JP EMIT_STR_WITH_LEN

PARSE_FUNC_OR_VAR:
	LD BC,0600H
	CALL MATCH_SYM
	JR NZ,.do_call
	CALL COMPILE_CALL
	EX DE,HL
	CALL LOAD_TYPE_DESC
	LD HL,(DESC1.LO_ELEM)
	LD (EXPR_PTR_TYPE1),HL
	LD A,(DESC1.TYPE_KIND)
	LD B,A
	RET

.do_call:
	CALL TRY_PARSE_VAR
	JR NZ,PARSE_SET_OR_ATOM
EMIT_VAR_EXPR:
	LD A,(DESC1.TYPE_KIND)
	CP 08H
	JR NC,.emit_code
	CP 03H
	JR Z,.emit_code
	CP 04H
	JR NZ,.chk_next
.emit_code:
	CALL EMIT_VAR_LOAD
	LD HL,(DESC1.LO_ELEM)
	LD (EXPR_PTR_TYPE1),HL
	LD A,(DESC1.TYPE_KIND)
	LD B,A
	CP 03H
	RET NZ
	CALL LOAD_TYPE_DESC
	LD A,(DESC1.TYPE_KIND)
	LD C,A
	RET

.chk_next:
	CP 01H
	comp_err_nz 43			; Strukturerede variable tillades ikke her (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	CALL EMIT_VAR_ADDR
	LD HL,(DESC1.LO_ELEM)
	LD A,(HL)
	CP 0CH
	comp_err_nz 43			; Strukturerede variable tillades ikke her (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD HL,(DESC1.HI_IDX)
	LD A,(HL)
	CP 0AH
	comp_err_nz 43			; Strukturerede variable tillades ikke her (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD HL,(DESC1.SIZE)
	LD A,H
	OR A
	comp_err_nz 43			; Strukturerede variable tillades ikke her (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD H,L
	LD L,Z80.LD_B
	CALL EMIT_HL			; -> ld b,n (max string len)
	emit_call PUSH_CHAR_ARRAY_AS_STRING
	LD B,08H
	RET

; BNF (App. E, s. 197): <set> ::= [ { <expression> [ .. <expression> ] } ]
PARSE_SET_OR_ATOM:
	CALL MATCH_LBRACK
	JR NZ,.chk_next_2
	emit_call PUSH_EMPTY_SET
	CALL MATCH_RBRACK
	LD BC,0300H
	RET Z
.scan_loop:
	PUSH BC
	CALL EXPR_SIMPLE
	LD A,B
	POP BC
	INC C
	DEC C
	JR NZ,.chk_next
	LD C,A
.chk_next:
	CP C
	comp_err_nz 44			; Uens typer i mængde (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	PUSH BC
	CALL MATCH_KW_EXACT
	dw	KW_DOTDOT		; expected keyword string
	LD HL,SET_ADD_ELEM
	JR NZ,.emit_code
	CALL EMIT_PUSH_HL
	CALL EXPR_SIMPLE
	LD A,B
	POP BC
	PUSH BC
	CP C
	comp_err_nz 44			; Uens typer i mængde (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD HL,SET_FILL_RANGE
.emit_code:
	CALL EMIT_CALL_HL
	POP BC
	CALL MATCH_COMMA
	JR Z,.scan_loop
	JP EXPECT_RBRACK

.chk_next_2:
	CALL MATCH_LPAREN
	JR NZ,.chk_next_3
	CALL REL_EXPR
	JP EXPECT_RPAREN

.chk_next_3:
	CALL MATCH_KW_TBL
	db	02H			; token tag
	dw	BI_FUNC_TBL		; keyword table
	JR NZ,.chk_next_4
	LD E,(HL)
	INC HL
	LD D,(HL)
	EX DE,HL
	XOR A
	JP (HL)

.chk_next_4:
	CALL MATCH_KW_EXACT
	dw	KW_NIL			; expected keyword string
	JR NZ,.alt_branch
	LD HL,0000H
	CALL EMIT_LD_HL
	JP SET_GENERIC_PTR

.alt_branch:
	LD BC,0300H
	CALL MATCH_SYM
	comp_err_nz 45			; Syntaksfejl eller ukendt identifier i udtryk (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD D,(HL)
	DEC HL
	LD E,(HL)
	LD A,(DE)
	CP 0AH
	comp_err_c 83			; Fejlagtig brug af retype-facilitet (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	PUSH AF
	CALL ARG_SIMPLE_WRAP
	POP AF
	LD B,A
	RET

; --- 59F1H ---
; --- 59E5H..5D7FH: Built-in math, string, ordinal & I/O functions (Sqr..SPtr) ---
FN_SQR:
	CALL ARG_NUM_WRAP
	LD HL,INT_SQR
	LD A,B
	CP 0AH
	JR Z,.emit_code
	LD HL,REAL_SQR
.emit_code:
	JP EMIT_CALL_HL

; --- 5A02H ---
FN_ABS:
	CALL ARG_NUM_WRAP
	LD A,B
	CP 0AH
	JR Z,.if_match
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): RES 7,B
	db	0CBH, 0B8H
	RET

.if_match:
	LD HL,INT_ABS
	JR FN_RET_INT_CALL

; --- 5A16H ---
FN_SQRT:
	LD HL,REAL_SQRT
	JR FN_REAL_UNARY

; --- 5A1BH ---
FN_SIN:
	LD HL,REAL_SIN
	JR FN_REAL_UNARY

; --- 5A20H ---
FN_COS:
	LD HL,REAL_COS
	JR FN_REAL_UNARY

; --- 5A25H ---
FN_ARCTAN:
	LD HL,REAL_ARCTAN
	JR FN_REAL_UNARY

; --- 5A2AH ---
FN_LN:
	LD HL,REAL_LN
	JR FN_REAL_UNARY

; --- 5A2FH ---
FN_EXP:
	LD HL,REAL_EXP
	JR FN_REAL_UNARY

; --- 5A34H ---
FN_INT:
	LD HL,REAL_INT
	JR FN_REAL_UNARY

; --- 5A39H ---
FN_FRAC:
	LD HL,REAL_FRAC
FN_REAL_UNARY:
	PUSH HL
	CALL ARG_NUM_WRAP
	LD HL,INT_TO_REAL
	LD A,B
	CP 0AH
	CALL Z,EMIT_CALL_HL
	POP HL
FN_RET_REAL_CALL:
	LD B,09H
	JP EMIT_CALL_HL

; --- 5A4FH ---
FN_TRUNC:
	LD HL,REAL_TRUNC
	JR FN_REAL_TO_INT

; --- 5A54H ---
FN_ROUND:
	LD HL,REAL_ROUND
FN_REAL_TO_INT:
	PUSH HL
	CALL ARG_NUM_WRAP
	POP HL
	LD A,B
	CP 0AH
	RET Z
FN_RET_INT_CALL:
	LD B,0AH
	JP EMIT_CALL_HL

; --- 5A65H ---
FN_PWRTEN:
	CALL ARG_EXPR_WRAP
	LD HL,PWRTEN
	JR FN_RET_REAL_CALL

; --- 5A6DH ---
FN_SUCC:
	LD A,23H
.cont:
	db	11H			; skip-trick prefix (LD DE,2B3EH; swallows next instruction)

; --- 5A70H ---
FN_PRED:
	LD A,2BH
	PUSH AF
	CALL ARG_SIMPLE_WRAP
	POP AF
	JP EMIT_A

; --- 5A7AH ---
FN_LO:
	CALL ARG_EXPR_WRAP
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): LD H,00H
	db	26H, 00H
	RET

; --- 5A84H ---
FN_HI:
	CALL ARG_EXPR_WRAP
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): LD L,H; LD H,00H
	db	6CH, 26H, 00H
	RET

; --- 5A8FH ---
FN_SWAP:
	CALL ARG_EXPR_WRAP
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): LD A,L; LD L,H; LD H,A
	db	7DH, 6CH, 67H
	RET

; --- 5A9AH ---
FN_ODD:
	CALL ARG_EXPR_WRAP
	LD HL,ODD
FN_RET_BOOL_CALL:
	LD B,0BH
	JP EMIT_CALL_HL

; --- 5AA5H ---
FN_KEYPRESS:
	LD HL,KEYPRESS
	JR FN_RET_BOOL_CALL

; --- 5AAAH ---
FN_ORD:
	CALL EXPECT_LPAREN
	CALL REL_EXPR
	CALL EXPECT_RPAREN
	LD A,B
	CP 04H
	JR Z,.if_match
	CALL CHECK_SIMPLE_EXPR
.if_match:
	LD B,0AH
	RET

; --- 5ABEH ---
FN_CHR:
	CALL ARG_EXPR_WRAP
	LD B,0CH
	RET

; --- 5AC4H ---
FN_PTR:
	CALL ARG_EXPR_WRAP
SET_GENERIC_PTR:
	LD HL,0000H
	LD (EXPR_PTR_TYPE1),HL
	LD B,04H
	RET

; --- 5AD0H ---
FN_LEN:
	CALL EXPECT_LPAREN
	LD HL,STR_LEN
FN_STR_TO_INT:
	PUSH HL
	CALL EXPR_STR
	CALL EXPECT_RPAREN
	POP HL
	JR FN_RET_INT_CALL

; --- 5AE0H ---
FN_POS:
	CALL EXPECT_LPAREN
	CALL EXPR_STR
	CALL EXPECT_COMMA
	LD HL,STR_POS
	JR FN_STR_TO_INT

; --- 5AEEH ---
FN_COPY:
	CALL EXPECT_LPAREN
	CALL EXPR_STR
	CALL EXPECT_COMMA
	CALL EXPR_TOP
	CALL EXPECT_COMMA
	CALL EMIT_PUSH_HL
	CALL EXPR_TOP
	CALL EXPECT_RPAREN
	emit_call STR_COPY
FN_RET_STR:
	LD B,08H
	RET

; --- 5B0FH ---
FN_CONCAT:
	CALL EXPECT_LPAREN
	CALL EXPR_STR
.next_arg:
	CALL MATCH_COMMA
	JR NZ,.do_call
	CALL EXPR_STR
	emit_call STR_CONCAT
	JR .next_arg

.do_call:
	CALL EXPECT_RPAREN
	JR FN_RET_STR

; --- 5B2AH ---
FN_RANDOM:
	CALL MATCH_LPAREN
	LD HL,RANDOM_REAL
	LD B,09H
	JR NZ,FN_EMIT_CALL
	CALL EXPR_TOP
	CALL EXPECT_RPAREN
	LD HL,RANDOM_INT
FN_EMIT_INT_CALL:
	LD B,0AH
FN_EMIT_CALL:
	JP EMIT_CALL_HL

; --- 5B42H ---
FN_IORES:
	LD HL,IORES
	JR FN_EMIT_INT_CALL

; --- 5B47H ---
; Built-in `EOF`/`SEOF`/`SEOLN`/`EOLN` & `FilePos`/`FileSize` functions.
FN_EOF:
	CALL PARSE_OPT_FILE_ARG
	LD HL,ARG_RTL_TBL
	CALL EMIT_FILE_TBL_CALL
FN_RET_BOOL:
	LD B,0BH
	RET

; --- 5B53H ---
FN_SEOF:
	LD HL,TEXT_SEOF
	JR FN_TEXT_FILE_BOOL

; --- 5B58H ---
FN_SEOLN:
	LD HL,TEXT_SEOLN
	JR FN_TEXT_FILE_BOOL

; --- 5B5DH ---
FN_EOLN:
	LD HL,EOLN
FN_TEXT_FILE_BOOL:
	PUSH HL
	CALL PARSE_OPT_FILE_ARG
	CP 06H
	comp_err_nz 73			; Tekstfil forventet (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	POP HL
	CALL EMIT_CALL_HL
	JR FN_RET_BOOL

; --- 5B70H ---
FN_POSITION:
	LD HL,FILE_POS
	LD DE,FILE_POS
	JR FN_BINARY_FILE_INT

; --- 5B78H ---
FN_LENGTH:
	LD HL,FILE_LENGTH
	LD DE,FILE_LENGTH
FN_BINARY_FILE_INT:
	PUSH HL
	PUSH DE
	CALL PARSE_OPT_FILE_ARG
	POP DE
	POP HL
	CP 06H
	comp_err_z 75			; Tekstfiler tillades ikke her (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	CP 05H
	JR Z,FN_EMIT_INT_CALL
	EX DE,HL
	JR FN_EMIT_INT_CALL

; --- 5B92H ---
; Built-in `MemAvail`, `Bios`/`BiosB`, `Bdos`/`BdosB`, `Addr`, `SizeOf`, `Port`, `SPtr`.
FN_MEMAVAIL:
	LD HL,MEMAVAIL
	JR FN_EMIT_INT_CALL

FN_BIOS:
	db	3EH			; skip-trick prefix (LD A,AFH; swallows next instruction)

; --- 5B98H ---
FN_BIOSB:
	XOR A
	PUSH AF
	CALL EXPECT_LPAREN
	CALL EXPR_TOP
	CALL EMIT_PUSH_HL
	CALL MATCH_COMMA
	JR NZ,.emit_code
	CALL EXPR_TOP
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): LD B,H; LD C,L
	db	44H, 4DH
.emit_code:
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): POP DE
	db	0D1H
	LD HL,BIOS_CALL
FN_BIOS_BDOS_TAIL:
	CALL EXPECT_RPAREN
	CALL EMIT_CALL_HL
	POP AF
	LD B,0AH
	OR A
	RET NZ
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): LD L,A; LD H,00H
	db	6FH, 26H, 00H
	RET

FN_BDOS:
	db	3EH			; skip-trick prefix (LD A,AFH; swallows next instruction)

; --- 5BCDH ---
FN_BDOSB:
	XOR A
	PUSH AF
	CALL EXPECT_LPAREN
	CALL EXPR_TOP
	CALL EMIT_PUSH_HL
	CALL MATCH_COMMA
	JR NZ,.emit_code
	CALL EXPR_TOP
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): EX DE,HL
	db	0EBH
.emit_code:
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): POP BC
	db	0C1H
	LD HL,0005H
	JR FN_BIOS_BDOS_TAIL

; --- 5BEFH ---
FN_ADDR:
	CALL EXPECT_LPAREN
	LD BC,0500H
	CALL MATCH_SYM
	JR Z,.if_match
	LD BC,0600H
	CALL MATCH_SYM
	JR NZ,FN_ADDR_VAR
.if_match:
	DEC HL
	DEC HL
	LD D,(HL)
	DEC HL
	LD E,(HL)
	EX DE,HL
FN_EMIT_INT_CLOSE:
	CALL EMIT_LD_HL
	JR FN_CLOSE_RET_INT

FN_ADDR_VAR:
	CALL PARSE_VAR_ADDR
FN_CLOSE_RET_INT:
	CALL EXPECT_RPAREN
	LD B,0AH
	RET

; --- 5C16H ---
FN_SIZE:
	CALL EXPECT_LPAREN
	LD BC,0300H
	CALL MATCH_SYM
	JR NZ,.alt_branch
	LD D,(HL)
	DEC HL
	LD E,(HL)
	EX DE,HL
	CALL LOAD_TYPE_DESC
	JR .cont

.alt_branch:
	PUSH IY
	CALL PARSE_VAR_ADDR
	POP HL
	CALL SET_PC_TO_HL
.cont:
	LD HL,(DESC1.SIZE)
	JR FN_EMIT_INT_CLOSE

; --- 5C38H ---
FN_PORT:
	CALL BRACKET_EXPR_WRAP
	CALL EMIT_INLINE_BYTES
	db	03H			; emit 3 byte(s): LD C,L; IN L,(C)
	db	4DH, 0EDH, 68H
	RET

; --- 5C43H ---
FN_SPTR:
	CALL EMIT_INLINE_BYTES
	db	04H			; emit 4 byte(s): LD HL,0000H; ADD HL,SP
	db	21H, 00H, 00H, 39H
	LD B,0AH
	RET

BRACKET_EXPR_WRAP:
	CALL EXPECT_LBRACK

; --- 5C51H ---
PAR_EXPR_WRAP:
	CALL EXPR_TOP
	JP EXPECT_RBRACK

; --- 5C57H ---
ARG_EXPR_WRAP:
	CALL EXPECT_LPAREN
	CALL EXPR_TOP
ARG_CLOSE_PAREN:
	JP EXPECT_RPAREN

ARG_NUM_WRAP:
	CALL EXPECT_LPAREN
	CALL EXPR_NUM
	JR ARG_CLOSE_PAREN

ARG_SIMPLE_WRAP:
	CALL EXPECT_LPAREN
	CALL EXPR_SIMPLE
	JR ARG_CLOSE_PAREN

PARSE_OPT_FILE_ARG:
	CALL MATCH_LPAREN
	JR Z,.do_call
	LD HL,FIB_STDIO
	CALL EMIT_LD_HL
	LD A,06H
	LD (DESC1.TYPE_KIND),A
	RET

.do_call:
	CALL TRY_PARSE_FILE_VAR
	comp_err_nz 74			; Filvariabel forventet (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	PUSH AF
	CALL EXPECT_RPAREN
	POP AF
	RET

; --- 5C8EH..5C93H: Argument/lvalue RTL address table (3 words) ---
ARG_RTL_TBL:
	dw	EOF_TYPED
	dw	TEXT_EOF
	dw	EOF_TYPED
; Emits store of TOS/HL/DE value into lvalue described by DESC1.
EMIT_VAR_STORE:
	LD A,(DESC1.ADDR_MODE)
	LD C,A
	LD HL,(DESC1.ADDR)
	LD A,(DESC1.TYPE_KIND)
	CP 03H
	JR NZ,.chk_next
	CALL EMIT_SET_PARAMS
	LD HL,POP_PACKED_SET_TO_STACK_PTR
	LD DE,POP_PACKED_SET_TO_HL
	JR .cont

.chk_next:
	CP 08H
	JR NZ,.chk_next_2
	LD A,(DESC1.SIZE)
	DEC A
	LD H,A
	LD L,Z80.LD_B
	CALL EMIT_HL			; -> ld b,n (max string len)
	LD HL,POP_STRING_TO_STACK_PTR
	LD DE,POP_STRING_TO_HL
.cont:
	DEC C
	JR Z,.scan_loop_2
	EX DE,HL
.scan_loop:
	LD A,Z80.LD_HL
	INC C
	JR Z,.if_match
	LD A,Z80.LD_HL_MEM
.if_match:
	PUSH HL
	LD HL,(DESC1.ADDR)
	CALL EMIT_A_HL
	POP HL
.scan_loop_2:
	JP EMIT_CALL_HL

.chk_next_2:
	CP 09H
	JR NZ,.chk_next_3
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): EXX
	db	0D9H
	LD HL,REAL_STORE_AT_HL
	DEC C
	JR NZ,.scan_loop
	CALL EMIT_POP_HL
	JR .scan_loop_2

.chk_next_3:
	CP 04H
	JR Z,.if_match_2
	LD A,(STMT_FLAGS)
	BIT 1,A
	JR Z,.if_match_2
	LD HL,(DESC1.LO_ELEM)
	LD DE,(DESC1.HI_IDX)
	INC DE
	OR A
	SBC HL,DE
	ADD HL,DE
	JR Z,.if_match_2
	DEC DE
	CALL EMIT_LD_DE
	EX DE,HL
	OR A
	SBC HL,DE
	INC HL
	CALL EMIT_LD_BC
	emit_call VAL_RANGE_CHECK
.if_match_2:
	DEC C
	JR NZ,.alt_branch
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): EX DE,HL; POP HL
	db	0EBH, 0E1H
.scan_loop_3:
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): LD (HL),E
	db	73H
	LD A,(DESC1.SIZE)
	DEC A
	RET Z
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): INC HL; LD (HL),D
	db	23H, 72H
	RET

.alt_branch:
	LD HL,(DESC1.ADDR)
	INC C
	JR NZ,.emit_code_2
	LD A,(DESC1.SIZE)
	DEC A
	LD A,Z80.LD_MEM_HL
	JR NZ,.emit_code
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): LD A,L
	db	7DH
	LD A,Z80.LD_MEM_A
.emit_code:
	JP EMIT_A_HL

.emit_code_2:
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): EX DE,HL; db 2Ah
	db	0EBH, 2AH
	CALL EMIT_HL
	JR .scan_loop_3

; Emits load of lvalue described by DESC1 into HL/DE/string/set.
EMIT_VAR_LOAD:
	LD A,(DESC1.TYPE_KIND)
	CP 0AH
	JR NC,.no_carry
	CP 04H
	JR Z,.no_carry
	PUSH AF
	CALL EMIT_VAR_ADDR
	POP AF
	LD HL,REAL_LOAD_FROM_HL
	CP 09H
	JR Z,.emit_code
	LD HL,PUSH_HL_STRING
	CP 08H
	JR Z,.emit_code
	CALL EMIT_SET_PARAMS
	LD HL,PUSH_UNPACKED_SET
.emit_code:
	JP EMIT_CALL_HL

.no_carry:
	LD A,(VAR_ADDR_MODE)
	OR A
	JR NZ,.emit_code_2
	LD A,Z80.LD_HL_MEM
	LD HL,(VAR_ADDR_VAL)
	CALL EMIT_A_HL
	LD A,(DESC1.SIZE)
	DEC A
	RET NZ
.scan_loop:
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): LD H,00H
	db	26H, 00H
	RET

.emit_code_2:
	CALL EMIT_VAR_ADDR
	LD A,(DESC1.SIZE)
	DEC A
	JR NZ,.emit_code_3
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): LD L,(HL)
	db	6EH
	JR .scan_loop

.emit_code_3:
	CALL EMIT_INLINE_BYTES
	db	04H			; emit 4 byte(s): LD E,(HL); INC HL; LD D,(HL); EX DE,HL
	db	5EH, 23H, 56H, 0EBH
	RET

EMIT_SET_PARAMS:
	LD HL,(DESC1.LO_ELEM)
	CALL LOAD_TYPE_DESC2
	LD HL,(DESC1.SIZE)
	LD A,(DESC2.LO_ELEM)
	RRA
	RRA
	RRA
	AND 1FH
	LD H,A
	JP EMIT_LD_BC

PARSE_VAR_OR_STR_CONST:
	CALL TRY_PARSE_CONST
	JR NZ,PARSE_VAR_ADDR
	LD A,B
	CP 08H
	comp_err_nz 46			; Konstanter tillades ikke her (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD L,Z80.JR_REL
	LD H,C
	CALL EMIT_HL			; -> jr e
	LD (DESC1.ADDR),IY
	LD A,01H
	LD (DESC1.TYPE_KIND),A
	LD HL,CHAR
	LD (DESC1.LO_ELEM),HL
	LD HL,0000H
	LD (DESC1.HI_IDX),HL
	LD L,C
	LD (DESC1.SIZE),HL
	CALL EMIT_STR_BYTES
	LD A,Z80.LD_HL
	LD HL,(DESC1.ADDR)
	JP EMIT_A_HL

; Parses variable reference and emits address load into HL/DE (Err 34 if invalid).
PARSE_VAR_ADDR:
	CALL .do_call
	RET Z
	comp_err 34			; Fejlagtig eller ukendt variabel (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
.do_call:
	CALL TRY_PARSE_VAR
	RET NZ
EMIT_VAR_ADDR:
	LD A,(VAR_ADDR_MODE)
	LD HL,(VAR_ADDR_VAL)
	BIT 1,A
	JR NZ,.alt_branch
	BIT 0,A
	LD A,Z80.LD_HL
	JR Z,.emit_code
	LD A,Z80.LD_HL_MEM
.emit_code:
	CALL EMIT_A_HL
	JR .cont

.alt_branch:
	BIT 0,A
	JR NZ,.cont
	LD A,Z80.LD_DE
	CALL EMIT_A_HL
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): ADD HL,DE
	db	19H
.cont:
	XOR A
	RET

; Attempts to parse an lvalue (WITH field, var symbol, or MEM[...]) plus
; postfix [], ., ^, string[] selectors; Z=1 on success (VAR_ADDR_* set).
TRY_PARSE_VAR:
	CALL .cont
	JR Z,.scan_loop
	LD BC,0400H
	CALL MATCH_SYM
	JR NZ,.chk_next
	CALL LOAD_VAR_AND_TYPE
	LD A,(DESC1.ADDR_MODE)
	OR A
	LD A,21H
	LD B,00H
	JR Z,.if_match
	LD A,2AH
	INC B
.if_match:
	LD HL,VAR_ADDR_MODE
	LD (HL),B
	LD HL,(DESC1.ADDR)
	LD (VAR_ADDR_VAL),HL
.scan_loop:
	CALL .cont_2
	JR Z,.scan_loop
	CALL .cont_5
	JR Z,.scan_loop
	CALL .cont_6
	JR Z,.scan_loop
	CALL .cont_8
	XOR A
	RET

.chk_next:
	CALL MATCH_KW_EXACT
	dw	KW_MEM			; expected keyword string
	RET NZ
	CALL BRACKET_EXPR_WRAP
	LD A,0AH
	LD (DESC1.TYPE_KIND),A
	LD HL,0001H
	LD (DESC1.SIZE),HL
	DEC L
	LD (DESC1.LO_ELEM),HL
	DEC L
	LD (DESC1.HI_IDX),HL
	JP .cont_3

.cont:
	LD A,(WITH_DEPTH)
	LD B,A
.next_item:
	DEC B
	RET M
	PUSH BC
	LD E,B
	LD D,00H
	LD HL,WITH_SCOPES
	ADD HL,DE
	LD A,(HL)
	LD C,A
	LD B,04H
	CALL MATCH_SYM
	POP BC
	JR NZ,.next_item
	PUSH HL
	LD A,B
	ADD A,A
	LD E,A
	LD D,00H
	LD HL,(WITH_ADDR)
	ADD HL,DE
	LD (VAR_ADDR_VAL),HL
	LD HL,VAR_ADDR_MODE
	LD (HL),01H
	POP HL
	JP .do_call_4

.cont_2:
	LD A,(DESC1.TYPE_KIND)
	CP 01H
	RET NZ
	CALL MATCH_LBRACK
	RET NZ
	CALL EMIT_VAR_ADDR
.scan_loop_2:
	CALL EMIT_PUSH_HL
	CALL EVAL_EXPR_SAVE_VAR
	LD HL,(DESC1.HI_IDX)
	CALL LOAD_TYPE_DESC2
	LD A,(DESC2.TYPE_KIND)
	CP B
	comp_err_nz 47			; Udtrykstype er forskellig fra indextype (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
	LD HL,(DESC2.LO_ELEM)
	LD A,H
	OR A
	JR NZ,.alt_branch
	LD A,L
	CP 04H
	JR NC,.do_call
.scan_loop_3:
	OR A
	JR Z,.if_match_2
	PUSH AF
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): DEC HL
	db	2BH
	POP AF
	DEC A
	JR .scan_loop_3

.alt_branch:
	INC A
	JR NZ,.do_call
	LD A,L
	CP 0FDH
	JR C,.do_call
.scan_loop_4:
	PUSH AF
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): INC HL
	db	23H
	POP AF
	INC A
	JR NZ,.scan_loop_4
	JR .if_match_2

.do_call:
	CALL NEG_HL
	CALL EMIT_LD_DE
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): ADD HL,DE
	db	19H
.if_match_2:
	LD A,(STMT_FLAGS)
	BIT 1,A
	JR Z,.if_match_3
	LD HL,(DESC2.HI_IDX)
	LD DE,(DESC2.LO_ELEM)
	OR A
	SBC HL,DE
	INC HL
	CALL EMIT_LD_DE
	emit_call ARR_RANGE_CHECK
.if_match_3:
	LD HL,(DESC1.LO_ELEM)
	CALL LOAD_TYPE_DESC
	LD HL,(DESC1.SIZE)
	LD A,H
	OR A
	JR NZ,.alt_branch_2
	LD A,L
	DEC A
	JR Z,.emit_code
	DEC A
	JR NZ,.chk_next_2
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): ADD HL,HL
	db	29H
	JR .emit_code

.chk_next_2:
	CP 04H
	JR NZ,.alt_branch_2
	CALL EMIT_INLINE_BYTES
	db	05H			; emit 5 byte(s): ADD HL,HL; LD E,L; LD D,H; ADD HL,HL; ADD HL,DE
	db	29H, 5DH, 54H, 29H, 19H
	JR .emit_code

.alt_branch_2:
	LD A,(STMT_FLAGS)
	BIT 4,A
	JR NZ,.do_call_2
	CALL EMIT_LD_DE
	emit_call INT_MUL
	JR .emit_code

.do_call_2:
	CALL .cont_4
.emit_code:
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): POP DE; ADD HL,DE
	db	0D1H, 19H
	LD A,(DESC1.TYPE_KIND)
	CP 01H
	JR NZ,.do_call_3
	CALL MATCH_COMMA
	JP Z,.scan_loop_2
.do_call_3:
	CALL EXPECT_RBRACK
.cont_3:
	LD A,03H
	LD (VAR_ADDR_MODE),A
	XOR A
	RET

.cont_4:
	LD B,01H
.scan_loop_5:
	LD A,H
	OR A
	JR NZ,.alt_branch_3
	LD A,L
	DEC A
	JR Z,.next_item_2
.alt_branch_3:
	BIT 0,L
	JR Z,.emit_code_2
	CALL EMIT_PUSH_HL
	INC B
.emit_code_2:
	CALL EMIT_INLINE_BYTES
	db	01H			; emit 1 byte(s): ADD HL,HL
	db	29H
	SRL H
	RR L
	JR .scan_loop_5

.next_item_2:
	DEC B
	RET Z
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): POP DE; ADD HL,DE
	db	0D1H, 19H
	JR .next_item_2

.cont_5:
	LD A,(DESC1.TYPE_KIND)
	CP 02H
	RET NZ
	CALL MATCH_DOT
	RET NZ
	LD A,(DESC1.SUBKIND)
	LD C,A
	LD B,04H
	CALL MATCH_SYM
	comp_err_nz 48			; Fejlagtig eller ukendt feltidentifier (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
.do_call_4:
	CALL LOAD_VAR_AND_TYPE
	LD HL,(DESC1.ADDR)
	LD A,H
	OR L
	RET Z
	LD HL,VAR_ADDR_MODE
	BIT 0,(HL)
	JR Z,.if_match_4
	PUSH HL
	CALL EMIT_VAR_ADDR
	POP HL
	LD (HL),02H
	LD HL,(DESC1.ADDR)
	LD (VAR_ADDR_VAL),HL
	XOR A
	RET

.if_match_4:
	LD HL,(VAR_ADDR_VAL)
	LD DE,(DESC1.ADDR)
	ADD HL,DE
	LD (VAR_ADDR_VAL),HL
	XOR A
	RET

.cont_6:
	LD A,(DESC1.TYPE_KIND)
	CP 04H
	RET NZ
	CALL MATCH_CARET
	RET NZ
	LD HL,VAR_ADDR_MODE
	LD A,(HL)
	OR A
	JR NZ,.alt_branch_4
	INC (HL)
	JR .cont_7

.alt_branch_4:
	PUSH HL
	CALL EMIT_VAR_ADDR
	POP HL
	LD (HL),03H
	CALL EMIT_INLINE_BYTES
	db	04H			; emit 4 byte(s): LD E,(HL); INC HL; LD D,(HL); EX DE,HL
	db	5EH, 23H, 56H, 0EBH
.cont_7:
	LD HL,(DESC1.LO_ELEM)
	CALL LOAD_TYPE_DESC
	XOR A
	RET

.cont_8:
	LD A,(DESC1.TYPE_KIND)
	CP 08H
	RET NZ
	CALL MATCH_LBRACK
	RET NZ
	CALL EMIT_VAR_ADDR
	CALL EMIT_PUSH_HL
	LD HL,(DESC1.SIZE)
	PUSH HL
	CALL EXPR_TOP
	POP HL
	LD A,(STMT_FLAGS)
	BIT 1,A
	JR Z,.emit_code_3
	CALL EMIT_LD_DE
	emit_call ARR_RANGE_CHECK
.emit_code_3:
	CALL EMIT_INLINE_BYTES
	db	02H			; emit 2 byte(s): POP DE; ADD HL,DE
	db	0D1H, 19H
	CALL EXPECT_RBRACK
	LD A,0CH
	LD (DESC1.TYPE_KIND),A
	LD HL,0001H
	LD (DESC1.SIZE),HL
	DEC HL
	LD (DESC1.LO_ELEM),HL
	DEC L
	LD (DESC1.HI_IDX),HL
	LD A,03H
	LD (VAR_ADDR_MODE),A
	XOR A
	RET

; Parses constant expression (Err 49/50/77 if wrong type or syntax).
PARSE_CONST:
	CALL TRY_PARSE_CONST
	RET Z
	comp_err 49			; Fejlagtig eller ukendt konstant (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
PARSE_INT_CONST:
	CALL PARSE_CONST
	LD A,B
	CP 0AH
	RET Z
	comp_err 50			; Integer konstant forventet (manual s. 209, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=257)
PARSE_STR_CONST:
	CALL PARSE_CONST
	LD A,B
	CP 08H
	RET Z
	CP 0CH
	comp_err_nz 77			; Strengkonstant forventet (manual s. 211, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=259)
	LD B,08H
	RET

; Attempts to parse an optionally signed constant literal or named const;
; returns Z=1 with value in HL (or FP acc) and type kind in B.
TRY_PARSE_CONST:
	CALL PARSE_UNARY_SIGN
	PUSH DE
	CALL TRY_PARSE_UCONST
	POP DE
	JR Z,APPLY_CONST_SIGN
	INC E
	DEC E
	comp_err_nz 51			; Integer eller real konstant forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	DEC E
	RET

APPLY_CONST_SIGN:
	CALL CHECK_UNARY_SIGN
	RET Z
	LD A,B
	CP 09H
	JR NZ,NEG_HL
	EXX
	LD A,B
	XOR 80H
	LD B,A
	EXX
	XOR A
	RET

NEG_HL:
	LD A,H
	CPL
	LD H,A
	LD A,L
	CPL
	LD L,A
	INC HL
	XOR A
	RET

PARSE_UNARY_SIGN:
	LD E,0FFH
	LD A,(IX+0)
	CP '-'
	JR Z,.if_match
	INC E
	CP '+'
	RET NZ
	INC E
.if_match:
	JP NEXT_CHAR_SKIP_WS

CHECK_UNARY_SIGN:
	INC E
	DEC E
	RET Z
	LD A,B
	CP 0AH
	JR Z,.if_match
	CP 09H
	JR NZ,.err_exit
.if_match:
	DEC E
	RET

.err_exit:
	comp_err 51			; Integer eller real konstant forventet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
TRY_PARSE_UCONST:
	CALL .cont
	RET Z
	LD BC,0200H
	CALL MATCH_SYM
	RET NZ
	LD B,(HL)
	LD A,B
	DEC HL
	CP 0AH
	JR C,.chk_next
	LD D,(HL)
	DEC HL
	LD E,(HL)
	EX DE,HL
	XOR A
	RET

.chk_next:
	CP 09H
	JR NZ,.alt_branch
	PUSH BC
	LD B,(HL)
	DEC HL
	LD C,(HL)
	DEC HL
	LD D,(HL)
	DEC HL
	LD E,(HL)
	DEC HL
	LD A,(HL)
	DEC HL
	LD L,(HL)
	LD H,A
	EXX
	POP BC
	RET

.alt_branch:
	LD C,(HL)
	LD DE,STR_BUF
	PUSH BC
	INC C
.next_item:
	DEC C
	JR Z,.pop_done
	DEC HL
	LD A,(HL)
	LD (DE),A
	INC DE
	JR .next_item

.pop_done:
	POP BC
	RET

.cont:
	LD A,(IX+0)
	CP "'"
	JR Z,.if_match
	CP '^'
	JR Z,.if_match
	CP '@'
	JR NZ,.chk_next_2
.if_match:
	LD HL,STR_BUF
	LD C,00H
.scan_loop:
	LD A,(IX+0)
	CP '^'
	JR Z,.if_match_2
	CP '@'
	JR Z,.if_match_3
	CP "'"
	JR NZ,.alt_branch_3
.next_tok:
	INC IX
	LD A,(IX+0)
	OR A
	comp_err_z 52			; Strengkonstant ikke afsluttet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	CP "'"
	JR NZ,.alt_branch_2
	INC IX
	LD A,(IX+0)
	CP "'"
	JR NZ,.scan_loop
.alt_branch_2:
	LD (HL),A
	INC HL
	INC C
	JR .next_tok

.if_match_2:
	INC IX
	LD A,(IX+0)
	OR A
	comp_err_z 52			; Strengkonstant ikke afsluttet (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	XOR 40H
	INC IX
.scan_loop_2:
	LD (HL),A
	INC HL
	INC C
	JR .scan_loop

.if_match_3:
	INC IX
	PUSH BC
	PUSH HL
	CALL READ_INT
	LD A,L
	POP HL
	POP BC
	comp_err_c 53			; Fejl i integer konstant (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	JR .scan_loop_2

.alt_branch_3:
	LD B,08H
	LD A,C
	DEC A
	JR NZ,.scan_loop_3
	LD H,A
	LD A,(STR_BUF)
	LD L,A
	LD B,0CH
.scan_loop_3:
	JP SKIP_WS_AND_COMMENTS

.chk_next_2:
	CP '$'
	JR Z,.do_call_2
	CALL IS_DIGIT
	JR NC,.no_carry
	XOR A
	DEC A
	RET

.no_carry:
	PUSH IX
	POP DE
.scan_loop_4:
	INC DE
	LD A,(DE)
	CALL IS_DIGIT
	JR NC,.scan_loop_4
	CALL TOUPPER
	CP 'E'
	JR Z,.do_call
	CP '.'
	JR NZ,.do_call_2
	INC DE
	LD A,(DE)
	CP '.'
	JR Z,.do_call_2
	CP ')'
	JR Z,.do_call_2
.do_call:
	CALL PARSE_REAL
	comp_err_c 54			; Fejl i real konstant (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	EXX
	LD B,09H
	JR .scan_loop_3

.do_call_2:
	CALL READ_INT
	comp_err_c 53			; Fejl i integer konstant (manual s. 210, docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=258)
	LD B,0AH
	JR .scan_loop_3

	ENDMODULE			; COMPILER
