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

; Emits an 8-byte type descriptor top-down for COPY_TYPE_DESC_8 (DEC HL -> DESC1/2).
	MACRO	BUILTIN_TYPE label, kind, subkind, lo, hi, size
	db	((size) >> 8) & 0FFH, (size) & 0FFH
	db	((hi) >> 8) & 0FFH, (hi) & 0FFH
	db	((lo) >> 8) & 0FFH, (lo) & 0FFH
	db	subkind
label:
	db	kind
	ENDM

	MACRO	KW_INDEX payload_len, table_addr
	db	payload_len
	dw	table_addr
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
	db	0C9H			; symtab sentinel
	SYM_TYPE       "INTEGER",  INTEGER
	SYM_TYPE       "CHAR",     CHAR
	SYM_TYPE       "REAL",     REAL
	SYM_TYPE       "BOOLEAN",  BOOLEAN
	SYM_TYPE       "TEXT",     TEXT
	SYM_TYPE       "BYTE",     BYTE_TYPE
	SYM_CONST_WORD "TRUE",     0001H, TK_BOOLEAN
	SYM_CONST_WORD "FALSE",    0000H, TK_BOOLEAN
	SYM_CONST_WORD "MAXINT",   7FFFH, TK_INTEGER
	SYM_CONST_REAL "PI",       82H, 21H, 0A2H, 0DAH, 0FH, 49H
	SYM_VAR        "OUTPUT",   TEXT,         FIB_STDIO
	SYM_VAR        "INPUT",    TEXT,         FIB_STDIO
	SYM_VAR        "CON",      TEXT,         FIB_CON
	SYM_VAR        "TRM",      TEXT,         FIB_CON
	SYM_VAR        "KBD",      TEXT,         FIB_KBD
	SYM_VAR        "LST",      TEXT,         FIB_LST
	SYM_VAR        "AUX",      TEXT,         FIB_AUX
	SYM_VAR        "USR",      TEXT,         FIB_USR
	SYM_VAR        "BUFLEN",   BYTE_TYPE,    BUF_LEN	; max Read/Readln line len 0..126 (s. 123)
	SYM_VAR        "CLRHOM",   STR8,         CFG.CLRHOM	; clear screen + home cursor (s. 49)
	SYM_VAR        "CLREOS",   STR8,         CFG.CLREOS	; clear to end of screen (s. 49)
	SYM_VAR        "CLREOL",   STR8,         CFG.CLREOL	; clear to end of line (s. 49)
	SYM_VAR        "INSLIN",   STR8,         CFG.INSLIN	; insert line (s. 49)
	SYM_VAR        "DELLIN",   STR8,         CFG.DELLIN	; delete line (s. 49)
	SYM_VAR        "RVSON",    STR8,         CFG.REVON	; reverse video on (s. 49)
	SYM_VAR        "RVSOFF",   STR8,         CFG.REVOFF	; reverse video off (s. 49)
	SYM_VAR        "INTON",    STR8,         CFG.INTON	; intensity/dim on (s. 49)
	SYM_VAR        "INTOFF",   STR8,         CFG.INTOFF	; intensity/dim off (s. 49)
	SYM_VAR        "ULNON",    STR8,         CFG.UNDON	; underline on (s. 49)
	SYM_VAR        "ULNOFF",   STR8,         CFG.UNDOFF	; underline off (s. 49)
	SYM_VAR        "BLKON",    STR8,         CFG.BLKON	; blink on (s. 49)
	SYM_VAR        "BLKOFF",   STR8,         CFG.BLKOFF	; blink off (s. 49)
	SYM_VAR        "ALLOFF",   STR8,         CFG.ATTROFF	; all attributes off (s. 49)
	SYM_VAR        "HPTR",     INTEGER,      HEAP_PTR	; heap pointer (s. 164, 167)
	SYM_VAR        "RPTR",     INTEGER,      RECUR_PTR	; recursion/proc stack pointer (s. 167)
	SYM_VAR        "CBREAK",   BOOLEAN,      CBREAK_FLAG	; {$C+} Ctrl-C break enable (s. 127)
	SYM_VAR        "CSADDR",   INTEGER,      JP_CONSTAT+1	; user CONSTAT vector addr (s. 143)
	SYM_VAR        "CIADDR",   INTEGER,      JP_CONIN+1	; user CONIN vector addr (s. 143)
	SYM_VAR        "COADDR",   INTEGER,      JP_CONOUT+1	; user CONOUT vector addr (s. 143)
	SYM_VAR        "LOADDR",   INTEGER,      JP_LISTOUT+1	; user LISTOUT vector addr (s. 143)
	SYM_VAR        "AOADDR",   INTEGER,      JP_AUXOUT+1	; user AUXOUT vector addr (s. 143)
	SYM_VAR        "AIADDR",   INTEGER,      JP_AUXIN+1	; user AUXIN vector addr (s. 143)
	SYM_VAR        "UOADDR",   INTEGER,      JP_USROUT+1	; user USROUT vector addr (s. 143)
	SYM_VAR        "UIADDR",   INTEGER,      JP_USRIN+1	; user USRIN vector addr (s. 143)
	SYM_VAR        "EHADDR",   INTEGER,      ERR_PTR	; user Error Handler Address (ErrorPtr)
SYMTAB_BUILTIN_END:

; --- 6BC3H..6C03H: Built-in 8-byte type descriptors (stored top-down) ---
	BUILTIN_TYPE INTEGER,      TK_INTEGER, 0, -32768, 32767,   2	; INTEGER (-32768..32767, 2B)
	BUILTIN_TYPE CHAR,         TK_CHAR,    0,      0,   255,   1	; CHAR (0..255, 1B)
	BUILTIN_TYPE REAL,         TK_REAL,    0,      0,     0,   6	; REAL (6B)
	BUILTIN_TYPE BOOLEAN,      TK_BOOLEAN, 0,      0,     1,   1	; BOOLEAN (0..1, 1B)
	BUILTIN_TYPE TEXT,         TK_TEXT,    0,      0,     0, 176	; TEXT (FIB, 176B = 0B0H)
	BUILTIN_TYPE BYTE_TYPE,    TK_INTEGER, 0,      0,   255,   1	; BYTE (0..255, 1B)
	BUILTIN_TYPE STR8,         TK_STRING,  0,      0,     0,   9	; STRING[8] (9B, CRT config strings)
	BUILTIN_TYPE NONE,         TK_NONE,    0,      0,     0,   0	; untyped / NIL (0B)

; --- 6C03H..6C18H: Reserved-word table index (db payload_len, dw table_addr) ---
KW_INDEX_TBL:
	KW_INDEX 00H, KW_TABLE_START	; 0: pure keywords (no payload)
	KW_INDEX 01H, DECL_KW_TBL	; 1: 1-byte tag/opcode
	KW_INDEX 02H, STMT_KW_TBL	; 2: 2-byte handler addr
	KW_INDEX 01H, FOR_DIR_KW_TBL	; 1: 1-byte tag (TO/DOWNTO)
	KW_INDEX 01H, MUL_KW_TBL	; 1: 1-byte opcode
	KW_INDEX 01H, ADD_KW_TBL	; 1: 1-byte opcode
	KW_INDEX 01H, REL_KW_TBL	; 1: 1-byte opcode
	db	0FFH			; end-of-table sentinel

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
; FOR_DIR_KW_TBL tags are raw Z80 opcodes emitted directly by STMT_FOR.
; Each *_OP_TBL falls through into *_KW_TBL (no 00H between them), so
; KW_INDEX_TBL only rejects word operators as reserved words while the
; expression parser matches both symbols and keywords.
; MUL_* (0..6) and ADD_* (0..3) are sequential operator indices;
; REL_OP_TBL tags are computed directly as byte offsets into REL_RTL_TBL;
; 0FFH is the sentinel for IN (handled outside REL_RTL_TBL).
REL_OP_IN	equ	0FFH		; special sentinel for IN (bypasses REL_RTL_TBL)

FOR_DIR_KW_TBL:
	KW_TAG	"TO",     OP_INC_HL	; emits INC HL
	KW_TAG	"DOWNTO", OP_DEC_HL	; emits DEC HL
	db	00H
MUL_OP_TBL:
	KW_TAG	"*",      00H		; op index 0
	KW_TAG	"/",      01H		; op index 1
MUL_KW_TBL:
	KW_TAG	"AND",    02H		; op index 2
	KW_TAG	"DIV",    03H		; op index 3
	KW_TAG	"MOD",    04H		; op index 4
	KW_TAG	"SHL",    05H		; op index 5
	KW_TAG	"SHR",    06H		; op index 6
	db	00H
ADD_OP_TBL:
	KW_TAG	"+",      00H		; op index 0
	KW_TAG	"-",      01H		; op index 1
ADD_KW_TBL:
	KW_TAG	"OR",     02H		; op index 2
	KW_TAG	"EXOR",   03H		; op index 3
	db	00H
REL_OP_TBL:
	KW_TAG	"=",      REL_RTL_EQ - REL_RTL_TBL
	KW_TAG	"<>",     REL_RTL_NE - REL_RTL_TBL
	KW_TAG	">=",     REL_RTL_GE - REL_RTL_TBL
	KW_TAG	"<=",     REL_RTL_LE - REL_RTL_TBL
	KW_TAG	">",      REL_RTL_GT - REL_RTL_TBL
	KW_TAG	"<",      REL_RTL_LT - REL_RTL_TBL
REL_KW_TBL:
	KW_TAG	"IN",     REL_OP_IN	; 0FFh: scalar IN set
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

	ENDMODULE			; COMPILER
