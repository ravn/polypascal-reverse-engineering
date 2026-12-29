; ============================================================================
; 09_TABLES.ASM -- Pre-populated Symtab Image & Keyword/Built-in Tables (695DH..6FFFH)
; ============================================================================

	MODULE	COMPILER

	MACRO	KW_ENTRY name, handler
	dc	name
	dw	handler
	ENDM

	MACRO	KW_TAG name, tag
	dc	name
	db	tag
	ENDM

	MACRO	STR_LEN_TMP str
_rev_cur = $
	org	0F000h
	db	str
_rev_len = $ - 0F000h
	org	_rev_cur
	ENDM

; Reverses `str` and sets bit 7 on the first emitted byte (last char of str).
; Uses 0F000h in NOSLOT64K virtual RAM as scratch (never written by SAVEBIN).
	MACRO	REV_DC str
	STR_LEN_TMP str
_rev_i = _rev_len - 1
	db	{b 0F000h + _rev_i} | 80h
	DUP	_rev_len - 1
_rev_i = _rev_i - 1
	db	{b 0F000h + _rev_i}
	EDUP
	ENDM

	MACRO	SYM_TYPE name, typedesc
	STR_LEN_TMP name
	dw	4 + _rev_len
	dw	typedesc
	REV_DC	name
	db	00H, 03H
	ENDM

	MACRO	SYM_VAR name, typedesc, addr
	STR_LEN_TMP name
	dw	7 + _rev_len
	dw	typedesc, addr
	db	00H
	REV_DC	name
	db	00H, 04H
	ENDM

	MACRO	SYM_CONST_WORD name, val, kind
	STR_LEN_TMP name
	dw	5 + _rev_len
	dw	val
	db	kind
	REV_DC	name
	db	00H, 02H
	ENDM

	MACRO	SYM_CONST_REAL name, b0, b1, b2, b3, b4, b5
	STR_LEN_TMP name
	dw	9 + _rev_len
	db	b0, b1, b2, b3, b4, b5, 09H
	REV_DC	name
	db	00H, 02H
	ENDM

; ----------------------------------------------------------------------------
; 695DH..6BC2H: Pre-populated built-in symtab image (copied via LDDR at 3CB7H)
; ----------------------------------------------------------------------------
; Format per entry (stored bottom-to-top for downward-growing symtab):
;   dw rel_next      ; byte count from payload start to next entry
;   [payload]        ; cat=3: dw typedesc; cat=2: val + db kind;
;                    ; cat=4: dw typedesc, dw addr, db addr_mode (0=direct)
;   [name reversed]  ; first char (lowest addr) has bit 7 set
;   db 00H, cat      ; scope=00H, cat: 2=CONST, 3=TYPE, 4=VAR/FILE
; ----------------------------------------------------------------------------
SYMTAB_BUILTIN_IMG:
	db	0C9H						; symtab sentinel
	SYM_TYPE       "INTEGER",  TYPEDESC_INTEGER
	SYM_TYPE       "CHAR",     TYPEDESC_CHAR
	SYM_TYPE       "REAL",     TYPEDESC_REAL
	SYM_TYPE       "BOOLEAN",  TYPEDESC_BOOLEAN
	SYM_TYPE       "TEXT",     TYPEDESC_TEXT
	SYM_TYPE       "BYTE",     TYPEDESC_BYTE
	SYM_CONST_WORD "TRUE",     0001H, 0BH
	SYM_CONST_WORD "FALSE",    0000H, 0BH
	SYM_CONST_WORD "MAXINT",   7FFFH, 0AH
	SYM_CONST_REAL "PI",       82H, 21H, 0A2H, 0DAH, 0FH, 49H
	SYM_VAR        "OUTPUT",   TYPEDESC_TEXT,    FIB_STDIO
	SYM_VAR        "INPUT",    TYPEDESC_TEXT,    FIB_STDIO
	SYM_VAR        "CON",      TYPEDESC_TEXT,    FIB_CON
	SYM_VAR        "TRM",      TYPEDESC_TEXT,    FIB_CON
	SYM_VAR        "KBD",      TYPEDESC_TEXT,    FIB_KBD
	SYM_VAR        "LST",      TYPEDESC_TEXT,    FIB_LST
	SYM_VAR        "AUX",      TYPEDESC_TEXT,    FIB_AUX
	SYM_VAR        "USR",      TYPEDESC_TEXT,    FIB_USR
	SYM_VAR        "BUFLEN",   TYPEDESC_BYTE,    BUF_LEN		; max Read/Readln line len 0..126 (s. 123)
	SYM_VAR        "CLRHOM",   TYPEDESC_STR8,    CFG_CLRHOM		; clear screen + home cursor (s. 49)
	SYM_VAR        "CLREOS",   TYPEDESC_STR8,    CFG_CLREOS		; clear to end of screen (s. 49)
	SYM_VAR        "CLREOL",   TYPEDESC_STR8,    CFG_CLREOL		; clear to end of line (s. 49)
	SYM_VAR        "INSLIN",   TYPEDESC_STR8,    CFG_INSLIN		; insert line (s. 49)
	SYM_VAR        "DELLIN",   TYPEDESC_STR8,    CFG_DELLIN		; delete line (s. 49)
	SYM_VAR        "RVSON",    TYPEDESC_STR8,    CFG_REVON		; reverse video on (s. 49)
	SYM_VAR        "RVSOFF",   TYPEDESC_STR8,    CFG_REVOFF		; reverse video off (s. 49)
	SYM_VAR        "INTON",    TYPEDESC_STR8,    CFG_INTON		; intensity/dim on (s. 49)
	SYM_VAR        "INTOFF",   TYPEDESC_STR8,    CFG_INTOFF		; intensity/dim off (s. 49)
	SYM_VAR        "ULNON",    TYPEDESC_STR8,    CFG_UNDON		; underline on (s. 49)
	SYM_VAR        "ULNOFF",   TYPEDESC_STR8,    CFG_UNDOFF		; underline off (s. 49)
	SYM_VAR        "BLKON",    TYPEDESC_STR8,    CFG_BLKON		; blink on (s. 49)
	SYM_VAR        "BLKOFF",   TYPEDESC_STR8,    CFG_BLKOFF		; blink off (s. 49)
	SYM_VAR        "ALLOFF",   TYPEDESC_STR8,    CFG_ATTROFF	; all attributes off (s. 49)
	SYM_VAR        "HPTR",     TYPEDESC_INTEGER, HEAP_PTR		; heap pointer (s. 164, 167)
	SYM_VAR        "RPTR",     TYPEDESC_INTEGER, RECUR_PTR		; recursion/proc stack pointer (s. 167)
	SYM_VAR        "CBREAK",   TYPEDESC_BOOLEAN, CBREAK_FLAG	; {$C+} Ctrl-C break enable (s. 127)
	SYM_VAR        "CSADDR",   TYPEDESC_INTEGER, JP_CONSTAT+1	; user CONSTAT vector addr (s. 143)
	SYM_VAR        "CIADDR",   TYPEDESC_INTEGER, JP_CONIN+1		; user CONIN vector addr (s. 143)
	SYM_VAR        "COADDR",   TYPEDESC_INTEGER, JP_CONOUT+1	; user CONOUT vector addr (s. 143)
	SYM_VAR        "LOADDR",   TYPEDESC_INTEGER, JP_LISTOUT+1	; user LISTOUT vector addr (s. 143)
	SYM_VAR        "AOADDR",   TYPEDESC_INTEGER, JP_AUXOUT+1	; user AUXOUT vector addr (s. 143)
	SYM_VAR        "AIADDR",   TYPEDESC_INTEGER, JP_AUXIN+1		; user AUXIN vector addr (s. 143)
	SYM_VAR        "UOADDR",   TYPEDESC_INTEGER, JP_USROUT+1	; user USROUT vector addr (s. 143)
	SYM_VAR        "UIADDR",   TYPEDESC_INTEGER, JP_USRIN+1		; user USRIN vector addr (s. 143)
	SYM_VAR        "EHADDR",   TYPEDESC_INTEGER, ERR_PTR		; user Error Handler Address (ErrorPtr)
SYMTAB_BUILTIN_END:

; --- 6BC3H..6C03H: Built-in 8-byte type descriptors (stored top-down) ---
	db	00H, 02H, 7FH, 0FFH, 80H, 00H, 00H
TYPEDESC_INTEGER:
	db	00AH				; INTEGER (-32768..32767, 2B)
	db	00H, 01H, 00H, 0FFH, 00H, 00H, 00H
TYPEDESC_CHAR:
	db	00CH				; CHAR (0..255, 1B)
	db	00H, 06H, 00H, 00H, 00H, 00H, 00H
TYPEDESC_REAL:
	db	009H				; REAL (6B)
	db	00H, 01H, 00H, 01H, 00H, 00H, 00H
TYPEDESC_BOOLEAN:
	db	00BH				; BOOLEAN (0..1, 1B)
	db	00H, 0B0H, 00H, 00H, 00H, 00H, 00H
TYPEDESC_TEXT:
	db	006H				; TEXT (FIB, 176B = 0B0H)
	db	00H, 01H, 00H, 0FFH, 00H, 00H, 00H
TYPEDESC_BYTE:
	db	00AH				; BYTE (0..255, 1B)
	db	00H, 09H, 00H, 00H, 00H, 00H, 00H
TYPEDESC_STR8:
	db	008H				; STRING[8] (9B, CRT config strings)
	db	00H, 00H, 00H, 00H, 00H, 00H, 00H
TYPEDESC_NONE:
	db	000H				; untyped / NIL (0B)

; --- 6C03H..6C18H: Reserved-word table index (db payload_len, dw table_addr) ---
KW_INDEX_TBL:
	db	00H
	dw	KW_TABLE_START
	db	01H
	dw	DECL_KW_TBL
	db	02H
	dw	STMT_KW_TBL
	db	01H
	dw	FOR_DIR_KW_TBL
	db	01H
	dw	MUL_KW_TBL
	db	01H
	dw	ADD_KW_TBL
	db	01H
	dw	REL_KW_TBL
	db	0FFH

; --- 6C19H..6C76H: Standalone keywords & tokens ---
KW_TABLE_START:
	dc	"PROGRAM"
KW_END:
	dc	"END"
KW_FORWARD:
	dc	"FORWARD"
KW_EXTERNAL:
	dc	"EXTERNAL"
KW_PACKED:
	dc	"PACKED"
KW_ARRAY:
	dc	"ARRAY"
KW_FILE:
	dc	"FILE"
KW_SET:
	dc	"SET"
KW_RECORD:
	dc	"RECORD"
KW_STRING:
	dc	"STRING"
KW_OF:
	dc	"OF"
KW_AT:
	dc	"AT"
KW_THEN:
	dc	"THEN"
KW_ELSE:
	dc	"ELSE"
KW_DO:
	dc	"DO"
KW_UNTIL:
	dc	"UNTIL"
KW_OTHERWISE:
	dc	"OTHERWISE"
KW_NOT:
	dc	"NOT"
KW_NIL:
	dc	"NIL"
	db	00H
KW_DOTDOT:
	dc	".."
KW_ASSIGN:
	dc	":="

; --- 6C77H..6CADH: Declaration & subprogram keyword tables ---
DECL_KW_TBL:
	KW_TAG	"LABEL", 01H
	KW_TAG	"CONST", 02H
	KW_TAG	"TYPE", 03H
KW_VAR:
	KW_TAG	"VAR", 04H
	KW_TAG	"BEGIN", 08H
KW_OVERLAY:
	KW_TAG	"OVERLAY", 07H
SUBPROG_KW_TBL:
	KW_TAG	"PROCEDURE", 05H
	KW_TAG	"FUNCTION", 06H
	db	00H

; --- 6CAEH..6CE5H: Statement keyword dispatch table ---
STMT_KW_TBL:
	KW_ENTRY "BEGIN", STMT_BEGIN
	KW_ENTRY "IF", STMT_IF
	KW_ENTRY "WHILE", STMT_WHILE
	KW_ENTRY "REPEAT", STMT_REPEAT
	KW_ENTRY "FOR", STMT_FOR
KW_CASE:
	KW_ENTRY "CASE", STMT_CASE
	KW_ENTRY "GOTO", STMT_GOTO
	KW_ENTRY "WITH", STMT_WITH
	KW_ENTRY "CODE", STMT_CODE
	db	00H

; --- 6CE6H..6D29H: FOR direction & operator tables ---
FOR_DIR_KW_TBL:
	KW_TAG	"TO", 23H
	KW_TAG	"DOWNTO", 2BH
	db	00H
MUL_OP_TBL:
	KW_TAG	"*", 00H
	KW_TAG	"/", 01H
MUL_KW_TBL:
	KW_TAG	"AND", 02H
	KW_TAG	"DIV", 03H
	KW_TAG	"MOD", 04H
	KW_TAG	"SHL", 05H
	KW_TAG	"SHR", 06H
	db	00H
ADD_OP_TBL:
	KW_TAG	"+", 00H
	KW_TAG	"-", 01H
ADD_KW_TBL:
	KW_TAG	"OR", 02H
	KW_TAG	"EXOR", 03H
	db	00H
REL_OP_TBL:
	KW_TAG	"=", 00H
	KW_TAG	"<>", 08H
	KW_TAG	">=", 10H
	KW_TAG	"<=", 18H
	KW_TAG	">", 20H
	KW_TAG	"<", 28H
REL_KW_TBL:
	KW_TAG	"IN", 0FFH
	db	00H

; --- 6D2AH..6E2EH: Built-in procedure table (35 entries) ---
BI_TABLE_START:
	KW_ENTRY "WRITELN", BI_WRITELN
	KW_ENTRY "WRITE", BI_WRITE
	KW_ENTRY "READLN", BI_READLN
	KW_ENTRY "READ", BI_READ
	KW_ENTRY "DELETE", BI_DELETE
	KW_ENTRY "INSERT", BI_INSERT
	KW_ENTRY "GOTOXY", BI_GOTOXY
	KW_ENTRY "ASSIGN", BI_ASSIGN
	KW_ENTRY "RESET", BI_RESET
	KW_ENTRY "REWRITE", BI_REWRITE
	KW_ENTRY "CLOSE", BI_CLOSE
	KW_ENTRY "ERASE", BI_ERASE
	KW_ENTRY "RENAME", BI_RENAME
	KW_ENTRY "SEEK", BI_SEEK
	KW_ENTRY "NEW", BI_NEW
	KW_ENTRY "MARK", BI_MARK
	KW_ENTRY "RELEASE", BI_RELEASE
	KW_ENTRY "ALLOCATE", BI_ALLOCATE
	KW_ENTRY "OVDRIVE", BI_OVDRIVE
	KW_ENTRY "BLOCKREAD", BI_BLOCKREAD
	KW_ENTRY "BLOCKWRITE", BI_BLOCKWRITE
	KW_ENTRY "RANDOMIZE", BI_RANDOMIZE
	KW_ENTRY "MOVE", BI_MOVE
	KW_ENTRY "FILL", BI_FILL
	KW_ENTRY "EXIT", BI_EXIT
	KW_ENTRY "HALT", BI_HALT
	KW_ENTRY "PORT", BI_PORT_PROC
	KW_ENTRY "SPTR", BI_SPTR_PROC
	KW_ENTRY "FLUSH", BI_FLUSH
	KW_ENTRY "EXECUTE", BI_EXECUTE
	KW_ENTRY "CHAIN", BI_CHAIN
	KW_ENTRY "STR", BI_STR
	KW_ENTRY "VAL", BI_VAL
	KW_ENTRY "BDOS", FN_BDOS
	KW_ENTRY "BIOS", FN_BIOS
	db	00H

; --- 6E2FH..6F40H: Built-in function table (44 entries) ---
BI_FUNC_TBL:
	KW_ENTRY "CHR", FN_CHR
	KW_ENTRY "ORD", FN_ORD
	KW_ENTRY "COPY", FN_COPY
	KW_ENTRY "LEN", FN_LEN
	KW_ENTRY "POS", FN_POS
	KW_ENTRY "CONCAT", FN_CONCAT
	KW_ENTRY "SUCC", FN_SUCC
	KW_ENTRY "PRED", FN_PRED
	KW_ENTRY "TRUNC", FN_TRUNC
	KW_ENTRY "ROUND", FN_ROUND
	KW_ENTRY "ODD", FN_ODD
	KW_ENTRY "ABS", FN_ABS
	KW_ENTRY "SQR", FN_SQR
	KW_ENTRY "SQRT", FN_SQRT
	KW_ENTRY "SIN", FN_SIN
	KW_ENTRY "COS", FN_COS
	KW_ENTRY "ARCTAN", FN_ARCTAN
	KW_ENTRY "LN", FN_LN
	KW_ENTRY "EXP", FN_EXP
	KW_ENTRY "INT", FN_INT
	KW_ENTRY "FRAC", FN_FRAC
	KW_ENTRY "RANDOM", FN_RANDOM
	KW_ENTRY "PWRTEN", FN_PWRTEN
	KW_ENTRY "LO", FN_LO
	KW_ENTRY "HI", FN_HI
	KW_ENTRY "SWAP", FN_SWAP
	KW_ENTRY "PTR", FN_PTR
	KW_ENTRY "IORES", FN_IORES
	KW_ENTRY "EOF", FN_EOF
	KW_ENTRY "EOLN", FN_EOLN
	KW_ENTRY "SEOF", FN_SEOF
	KW_ENTRY "SEOLN", FN_SEOLN
	KW_ENTRY "LENGTH", FN_LENGTH
	KW_ENTRY "POSITION", FN_POSITION
	KW_ENTRY "KEYPRESS", FN_KEYPRESS
	KW_ENTRY "MEMAVAIL", FN_MEMAVAIL
	KW_ENTRY "PORT", FN_PORT
	KW_ENTRY "SPTR", FN_SPTR
	KW_ENTRY "ADDR", FN_ADDR
	KW_ENTRY "SIZE", FN_SIZE
	KW_ENTRY "BDOS", FN_BDOS
	KW_ENTRY "BDOSB", FN_BDOSB
	KW_ENTRY "BIOS", FN_BIOS
	KW_ENTRY "BIOSB", FN_BIOSB
	db	00H

; --- 6F41H..6FFFH: MEM identifier & zero padding to 7000H ---
KW_MEM:
	dc	"MEM"
	ds	188, 0

	ENDMODULE	; COMPILER
