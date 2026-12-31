; ============================================================================
; 09_TABLES.ASM -- Pre-populated Symtab Image & Keyword/Built-in Tables (695EH..6FFFH)
; ============================================================================

	MODULE	COMPILER

	MACRO	kw_entry name, handler
	dc	name
	dw	handler
	ENDM

	MACRO	kw_tag name, tag
	dc	name
	db	tag
	ENDM

; Emits an 8-byte type descriptor top-down for COPY_TYPE_DESC_8 (DEC HL -> DESC1/2).
	MACRO	builtin_type label, kind, subkind, lo, hi, size
	db	((size) >> 8) & 0FFH, (size) & 0FFH
	db	((hi) >> 8) & 0FFH, (hi) & 0FFH
	db	((lo) >> 8) & 0FFH, (lo) & 0FFH
	db	subkind
label:
	db	kind
	ENDM

	MACRO	kw_index payload_len, table_addr
	db	payload_len
	dw	table_addr
	ENDM

	MACRO	str_len_tmp text
_rev_cur = $
	org	0F000h
	db	text
_rev_len = $ - 0F000h
	org	_rev_cur
	ENDM

; Reverses `text` and sets bit 7 on the first emitted byte (last char of text).
; Uses 0F000h in NOSLOT64K virtual RAM as scratch (never written by SAVEBIN).
	MACRO	rev_dc text
	str_len_tmp text
_rev_i = _rev_len - 1
	db	{b 0F000h + _rev_i} | 80h
	DUP	_rev_len - 1
_rev_i = _rev_i - 1
	db	{b 0F000h + _rev_i}
	EDUP
	ENDM

	MACRO	sym_type name, typedesc
	str_len_tmp name
	dw	4 + _rev_len
	dw	typedesc
	rev_dc	name
	db	00H, 03H
	ENDM

	MACRO	sym_var name, typedesc, addr
	str_len_tmp name
	dw	7 + _rev_len
	dw	typedesc, addr
	db	00H
	rev_dc	name
	db	00H, 04H
	ENDM

	MACRO	sym_const_word name, val, kind
	str_len_tmp name
	dw	5 + _rev_len
	dw	val
	db	kind
	rev_dc	name
	db	00H, 02H
	ENDM

	MACRO	sym_const_real name, b0, b1, b2, b3, b4, b5
	str_len_tmp name
	dw	9 + _rev_len
	db	b0, b1, b2, b3, b4, b5, 09H
	rev_dc	name
	db	00H, 02H
	ENDM

; ----------------------------------------------------------------------------
; 695EH..6BC2H: Pre-populated built-in symtab image (copied via LDDR at 3CB7H)
; ----------------------------------------------------------------------------
; Format per entry (stored bottom-to-top for downward-growing symtab):
;   dw rel_next      ; byte count from payload start to next entry
;   [payload]        ; cat=3: dw typedesc; cat=2: val + db kind;
;                    ; cat=4: dw typedesc, dw addr, db addr_mode (0=direct)
;   [name reversed]  ; first char (lowest addr) has bit 7 set
;   db 00H, cat      ; scope=00H, cat: 2=CONST, 3=TYPE, 4=VAR/FILE
; ----------------------------------------------------------------------------
SYMTAB_BUILTIN_IMG:
	sym_type       "INTEGER",  INTEGER
	sym_type       "CHAR",     CHAR
	sym_type       "REAL",     REAL
	sym_type       "BOOLEAN",  BOOLEAN
	sym_type       "TEXT",     TEXT
	sym_type       "BYTE",     BYTE_TYPE
	sym_const_word "TRUE",     0001H, TK_BOOLEAN
	sym_const_word "FALSE",    0000H, TK_BOOLEAN
	sym_const_word "MAXINT",   7FFFH, TK_INTEGER
	sym_const_real "PI",       82H, 21H, 0A2H, 0DAH, 0FH, 49H
	sym_var        "OUTPUT",   TEXT,         FIB_STDIO
	sym_var        "INPUT",    TEXT,         FIB_STDIO
	sym_var        "CON",      TEXT,         FIB_CON
	sym_var        "TRM",      TEXT,         FIB_CON
	sym_var        "KBD",      TEXT,         FIB_KBD
	sym_var        "LST",      TEXT,         FIB_LST
	sym_var        "AUX",      TEXT,         FIB_AUX
	sym_var        "USR",      TEXT,         FIB_USR
	sym_var        "BUFLEN",   BYTE_TYPE,    BUF_LEN	; max Read/Readln line len 0..126 (s. 123)
	sym_var        "CLRHOM",   STR8,         CFG.CLRHOM	; clear screen + home cursor (s. 49)
	sym_var        "CLREOS",   STR8,         CFG.CLREOS	; clear to end of screen (s. 49)
	sym_var        "CLREOL",   STR8,         CFG.CLREOL	; clear to end of line (s. 49)
	sym_var        "INSLIN",   STR8,         CFG.INSLIN	; insert line (s. 49)
	sym_var        "DELLIN",   STR8,         CFG.DELLIN	; delete line (s. 49)
	sym_var        "RVSON",    STR8,         CFG.REVON	; reverse video on (s. 49)
	sym_var        "RVSOFF",   STR8,         CFG.REVOFF	; reverse video off (s. 49)
	sym_var        "INTON",    STR8,         CFG.INTON	; intensity/dim on (s. 49)
	sym_var        "INTOFF",   STR8,         CFG.INTOFF	; intensity/dim off (s. 49)
	sym_var        "ULNON",    STR8,         CFG.UNDON	; underline on (s. 49)
	sym_var        "ULNOFF",   STR8,         CFG.UNDOFF	; underline off (s. 49)
	sym_var        "BLKON",    STR8,         CFG.BLKON	; blink on (s. 49)
	sym_var        "BLKOFF",   STR8,         CFG.BLKOFF	; blink off (s. 49)
	sym_var        "ALLOFF",   STR8,         CFG.ATTROFF	; all attributes off (s. 49)
	sym_var        "HPTR",     INTEGER,      HEAP_PTR	; heap pointer (s. 164, 167)
	sym_var        "RPTR",     INTEGER,      RECUR_PTR	; recursion/proc stack pointer (s. 167)
	sym_var        "CBREAK",   BOOLEAN,      CBREAK_FLAG	; {$C+} Ctrl-C break enable (s. 127)
	sym_var        "CSADDR",   INTEGER,      JP_CONSTAT+1	; user CONSTAT vector addr (s. 143)
	sym_var        "CIADDR",   INTEGER,      JP_CONIN+1	; user CONIN vector addr (s. 143)
	sym_var        "COADDR",   INTEGER,      JP_CONOUT+1	; user CONOUT vector addr (s. 143)
	sym_var        "LOADDR",   INTEGER,      JP_LISTOUT+1	; user LISTOUT vector addr (s. 143)
	sym_var        "AOADDR",   INTEGER,      JP_AUXOUT+1	; user AUXOUT vector addr (s. 143)
	sym_var        "AIADDR",   INTEGER,      JP_AUXIN+1	; user AUXIN vector addr (s. 143)
	sym_var        "UOADDR",   INTEGER,      JP_USROUT+1	; user USROUT vector addr (s. 143)
	sym_var        "UIADDR",   INTEGER,      JP_USRIN+1	; user USRIN vector addr (s. 143)
	sym_var        "EHADDR",   INTEGER,      ERR_PTR	; user Error Handler Address (ErrorPtr)
SYMTAB_BUILTIN_END:

; --- 6BC3H..6C03H: Built-in 8-byte type descriptors (stored top-down) ---
	builtin_type INTEGER,      TK_INTEGER, 0, -32768, 32767,   2	; INTEGER (-32768..32767, 2B)
	builtin_type CHAR,         TK_CHAR,    0,      0,   255,   1	; CHAR (0..255, 1B)
	builtin_type REAL,         TK_REAL,    0,      0,     0,   6	; REAL (6B)
	builtin_type BOOLEAN,      TK_BOOLEAN, 0,      0,     1,   1	; BOOLEAN (0..1, 1B)
	builtin_type TEXT,         TK_TEXT,    0,      0,     0, 176	; TEXT (FIB, 176B = 0B0H)
	builtin_type BYTE_TYPE,    TK_INTEGER, 0,      0,   255,   1	; BYTE (0..255, 1B)
	builtin_type STR8,         TK_STRING,  0,      0,     0,   9	; STRING[8] (9B, CRT config strings)
	builtin_type NONE,         TK_NONE,    0,      0,     0,   0	; untyped / NIL (0B)

; --- 6C03H..6C18H: Reserved-word table index (db payload_len, dw table_addr) ---
KW_INDEX_TBL:
	kw_index 00H, KW_PROGRAM	; 0: pure keywords (no payload)
	kw_index 01H, DECL_KW_TBL	; 1: 1-byte tag/opcode
	kw_index 02H, STMT_KW_TBL	; 2: 2-byte handler addr
	kw_index 01H, FOR_DIR_KW_TBL	; 1: 1-byte tag (TO/DOWNTO)
	kw_index 01H, MUL_KW_TBL	; 1: 1-byte opcode
	kw_index 01H, ADD_KW_TBL	; 1: 1-byte opcode
	kw_index 01H, REL_KW_TBL	; 1: 1-byte opcode
	db	0FFH			; end-of-table sentinel

; --- 6C19H..6C76H: Standalone keywords & tokens ---
KW_PROGRAM:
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
TOKEN_LABEL	equ	01H
TOKEN_CONST	equ	02H
TOKEN_TYPE	equ	03H
TOKEN_VAR	equ	04H
TOKEN_PROCEDURE	equ	05H
TOKEN_FUNCTION	equ	06H
TOKEN_OVERLAY	equ	07H
TOKEN_BEGIN	equ	08H

DECL_KW_TBL:
	kw_tag	"LABEL",     TOKEN_LABEL
	kw_tag	"CONST",     TOKEN_CONST
	kw_tag	"TYPE",      TOKEN_TYPE
KW_VAR:
	kw_tag	"VAR",       TOKEN_VAR
	kw_tag	"BEGIN",     TOKEN_BEGIN
KW_OVERLAY:
	kw_tag	"OVERLAY",   TOKEN_OVERLAY
SUBPROG_KW_TBL:
	kw_tag	"PROCEDURE", TOKEN_PROCEDURE
	kw_tag	"FUNCTION",  TOKEN_FUNCTION
	db	00H

; --- 6CAEH..6CE5H: Statement keyword dispatch table ---
STMT_KW_TBL:
	kw_entry "BEGIN", STMT_BEGIN
	kw_entry "IF", STMT_IF
	kw_entry "WHILE", STMT_WHILE
	kw_entry "REPEAT", STMT_REPEAT
	kw_entry "FOR", STMT_FOR
KW_CASE:
	kw_entry "CASE", STMT_CASE
	kw_entry "GOTO", STMT_GOTO
	kw_entry "WITH", STMT_WITH
	kw_entry "CODE", STMT_CODE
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
	kw_tag	"TO",     Z80.INC_HL	; emits INC HL
	kw_tag	"DOWNTO", Z80.DEC_HL	; emits DEC HL
	db	00H
MUL_OP_TBL:
	kw_tag	"*",      00H		; op index 0
	kw_tag	"/",      01H		; op index 1
MUL_KW_TBL:
	kw_tag	"AND",    02H		; op index 2
	kw_tag	"DIV",    03H		; op index 3
	kw_tag	"MOD",    04H		; op index 4
	kw_tag	"SHL",    05H		; op index 5
	kw_tag	"SHR",    06H		; op index 6
	db	00H
ADD_OP_TBL:
	kw_tag	"+",      00H		; op index 0
	kw_tag	"-",      01H		; op index 1
ADD_KW_TBL:
	kw_tag	"OR",     02H		; op index 2
	kw_tag	"EXOR",   03H		; op index 3
	db	00H
REL_OP_TBL:
	kw_tag	"=",      REL_RTL_EQ - REL_RTL_TBL
	kw_tag	"<>",     REL_RTL_NE - REL_RTL_TBL
	kw_tag	">=",     REL_RTL_GE - REL_RTL_TBL
	kw_tag	"<=",     REL_RTL_LE - REL_RTL_TBL
	kw_tag	">",      REL_RTL_GT - REL_RTL_TBL
	kw_tag	"<",      REL_RTL_LT - REL_RTL_TBL
REL_KW_TBL:
	kw_tag	"IN",     REL_OP_IN	; 0FFh: scalar IN set
	db	00H

; --- 6D2AH..6E2EH: Built-in procedure table (35 entries) ---
BI_TABLE_START:
	kw_entry "WRITELN", BI_WRITELN
	kw_entry "WRITE", BI_WRITE
	kw_entry "READLN", BI_READLN
	kw_entry "READ", BI_READ
	kw_entry "DELETE", BI_DELETE
	kw_entry "INSERT", BI_INSERT
	kw_entry "GOTOXY", BI_GOTOXY
	kw_entry "ASSIGN", BI_ASSIGN
	kw_entry "RESET", BI_RESET
	kw_entry "REWRITE", BI_REWRITE
	kw_entry "CLOSE", BI_CLOSE
	kw_entry "ERASE", BI_ERASE
	kw_entry "RENAME", BI_RENAME
	kw_entry "SEEK", BI_SEEK
	kw_entry "NEW", BI_NEW
	kw_entry "MARK", BI_MARK
	kw_entry "RELEASE", BI_RELEASE
	kw_entry "ALLOCATE", BI_ALLOCATE
	kw_entry "OVDRIVE", BI_OVDRIVE
	kw_entry "BLOCKREAD", BI_BLOCKREAD
	kw_entry "BLOCKWRITE", BI_BLOCKWRITE
	kw_entry "RANDOMIZE", BI_RANDOMIZE
	kw_entry "MOVE", BI_MOVE
	kw_entry "FILL", BI_FILL
	kw_entry "EXIT", BI_EXIT
	kw_entry "HALT", BI_HALT
	kw_entry "PORT", BI_PORT_PROC
	kw_entry "SPTR", BI_SPTR_PROC
	kw_entry "FLUSH", BI_FLUSH
	kw_entry "EXECUTE", BI_EXECUTE
	kw_entry "CHAIN", BI_CHAIN
	kw_entry "STR", BI_STR
	kw_entry "VAL", BI_VAL
	kw_entry "BDOS", FN_BDOS
	kw_entry "BIOS", FN_BIOS
	db	00H

; --- 6E2FH..6F40H: Built-in function table (44 entries) ---
BI_FUNC_TBL:
	kw_entry "CHR", FN_CHR
	kw_entry "ORD", FN_ORD
	kw_entry "COPY", FN_COPY
	kw_entry "LEN", FN_LEN
	kw_entry "POS", FN_POS
	kw_entry "CONCAT", FN_CONCAT
	kw_entry "SUCC", FN_SUCC
	kw_entry "PRED", FN_PRED
	kw_entry "TRUNC", FN_TRUNC
	kw_entry "ROUND", FN_ROUND
	kw_entry "ODD", FN_ODD
	kw_entry "ABS", FN_ABS
	kw_entry "SQR", FN_SQR
	kw_entry "SQRT", FN_SQRT
	kw_entry "SIN", FN_SIN
	kw_entry "COS", FN_COS
	kw_entry "ARCTAN", FN_ARCTAN
	kw_entry "LN", FN_LN
	kw_entry "EXP", FN_EXP
	kw_entry "INT", FN_INT
	kw_entry "FRAC", FN_FRAC
	kw_entry "RANDOM", FN_RANDOM
	kw_entry "PWRTEN", FN_PWRTEN
	kw_entry "LO", FN_LO
	kw_entry "HI", FN_HI
	kw_entry "SWAP", FN_SWAP
	kw_entry "PTR", FN_PTR
	kw_entry "IORES", FN_IORES
	kw_entry "EOF", FN_EOF
	kw_entry "EOLN", FN_EOLN
	kw_entry "SEOF", FN_SEOF
	kw_entry "SEOLN", FN_SEOLN
	kw_entry "LENGTH", FN_LENGTH
	kw_entry "POSITION", FN_POSITION
	kw_entry "KEYPRESS", FN_KEYPRESS
	kw_entry "MEMAVAIL", FN_MEMAVAIL
	kw_entry "PORT", FN_PORT
	kw_entry "SPTR", FN_SPTR
	kw_entry "ADDR", FN_ADDR
	kw_entry "SIZE", FN_SIZE
	kw_entry "BDOS", FN_BDOS
	kw_entry "BDOSB", FN_BDOSB
	kw_entry "BIOS", FN_BIOS
	kw_entry "BIOSB", FN_BIOSB
	db	00H

; --- 6F41H..6FFFH: MEM identifier & zero padding to 7000H ---
KW_MEM:
	dc	"MEM"
	ds	7000h - $, 0

	ENDMODULE			; COMPILER
