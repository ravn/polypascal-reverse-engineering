; ============================================================================
; 10_WORKRAM.ASM -- Uninitialized Work RAM Layout (7000H..72C0H)
; ============================================================================
; Assembled under `DEVICE NOSLOT64K` after `SAVEBIN` (which stops at 6FFFH),
; so standard `ds` / `db` / `dw` / `STRUCT` lay out RAM without bloating PPAS.COM.
; Note: 71F5H..7218H is overlaid between the editor (04) and compiler (05..08).
; ============================================================================

; ----------------------------------------------------------------------------
; 1. Shared / Monitor / Buffers (7000H..71F4H)
; ----------------------------------------------------------------------------
	org	7000h

MON_DMA_BUF:		ds	10	; 128B DMA / temp FCB / dir / .COM sector buf
MON_DMA_DIR_SYS:	ds	6	; +0Ah: dir entry T2 sys-file attr byte (bit 7)
MON_DMA_REN_DST:	ds	112	; +10h: BDOS_RENAME dest FCB (.BAK rename)

LINE_BUF:		db	0	; 128B line / cmd / prompt / src line buffer
LINE_BUF_TEXT:		ds	127	; +01h: first char of editor filename prompt

STR_BUF:		ds	32	; 128B editor Find str (32B) / compiler buf
	MODULE	EDITOR
REPL_BUF:		ds	96	; +20h: 32B editor Replace string buffer
	ENDMODULE

CMODE_MEMORY		equ	00H	; compile to RAM (C) / no valid in-RAM build
CMODE_TODISK		equ	01H	; compile to .COM file (P: OUT_FCB, PATCH_TBL_BASE, overlays)
CMODE_FIND_ERR		equ	02H	; Find runtime error by hex offset (F: tracks PC only)
CMODE_READY		equ	0FFH	; valid compiled program in RAM (DEC after C: 0->FFh; R, M)
COMPILE_MODE:		db	0	; 0=mem, 1=.COM, 2=Find err, FFh=compiled-in-mem
COMPILE_ERR:		db	0	; compiler result/error code (0=ok, FFh=^C)
OUT_CODE_ORG:		dw	0	; base code origin for .COM/overlay sector calc
CODE_START:		dw	0	; compiled code start addr (TEXT_LOW_END+1 or 1F01H)
CODE_END:		dw	0	; compiled code end addr (saved IY)
DATA_PTR:		dw	0	; downward-growing static data allocation ptr
DATA_TOP:		dw	0	; top of data area (default CPM_TPA_TOP)
SCR_BUF_START:		dw	0	; editor screen mirror base (MEM_TOP - W*H)
MEM_TOP:		dw	0	; top of usable RAM (CPM_TPA_TOP - 0400H)
TEXT_LOW_START:		dw	0	; start of source text buffer
TEXT_LOW_END:		dw	0	; end of source text / gap left edge
TEXT_MAX:		dw	0	; max end of text buffer (SCR_BUF_START-W)
WORK_FCB_SAV:		ds	12	; saved workfile drive+name+ext (7196H..71A1H)
INC_FLAG:		db	0	; non-zero when inside {$I file} include
BAK_FCB:		CPM_FCB		; saved/include FCB (71A3H..71C6H)
OUT_FCB:		CPM_FCB		; .COM / overlay output FCB (71C7H..71EAH)
ERR_OFFSET:		dw	0	; source byte offset of last error
LINE_COUNT:		dw	0	; total source lines compiled
ERR_LINE:		dw	0	; current file line number (for error report)
TEXT_DIRTY:		db	0	; workfile modified flag (0=clean, FFh=dirty)
CUR_INS_MODE:		db	0	; active editor insert mode (init ED_INSMF)
CUR_AUTO_MODE:		db	0	; active editor auto-indent mode (init ED_AUTOF)
CUR_TABS_MODE:		db	0	; active editor tabs mode (init ED_TABSF)

; ----------------------------------------------------------------------------
; 2. Editor RAM Overlay (71F5H..721FH in 04_EDITOR.ASM; 7216H = SAVED_USER)
; ----------------------------------------------------------------------------
	org	71F5h

	MODULE	EDITOR

COL:			dw	0	; 0-based cursor column
ROW:			db	0	; 1-based cursor screen row
TEXT_HIGH_START:	dw	0	; gap right edge (char @ cursor, upper block)
TEXT_HIGH_END:		dw	0	; end of upper block (0Dh sentinel = TEXT_MAX-1)
XOFF:			dw	0	; horizontal scroll offset
TOP_PTR:		dw	0	; pointer to first visible line on screen
DRAW_PTR:		dw	0	; current text ptr during incremental redraw
BLK_START:		dw	0	; block begin marker (1EH) pointer
BLK_END:		dw	0	; block end marker (1FH) pointer
LINE_NUM:		dw	0	; current 1-based line number
SCROLL_DELTA:		db	0	; signed pending vertical scroll line count
ADJ_MODE:		db	0	; block-indent adjust mode flag (FFh=active)
ADJ_SHIFT:		db	0	; signed indent delta in ED_TOGGLE_ADJ
ADJ_DIR:		db	0	; locked vertical dir (08h/09h) in ED_TOGGLE_ADJ
FORCE_REDRAW:		db	0	; force immediate redraw before waiting for key
FIND_FLAGS:		db	0	; find/replace option flags (bit 0=replace)
MSG_FLAG:		db	0	; prompt/message active on status row 0
STATUS_MODE:		db	0	; cached status-row mode in ED_PREP_STATUS_ROW
REDRAW_ROW:		db	0	; incremental redraw row index (0..CFG.SCREEN_HEIGHT)
CURSOR_XY:		dw	0	; saved screen (X,Y) in DE for CRT_GOTOXY
LAST_KEY:		db	0	; raw last key from CON_IN_A in ED_POLL_KEY_SEQ
SAVED_SP:		dw	0	; saved SP on EDITOR_MAIN entry
@SAVED_USER:		db	0	; saved CP/M user number (03_MONITOR.ASM)
KEY_LEN:		db	0	; length of multi-key sequence buffer
KEY_BUF:		ds	8	; multi-key sequence buffer (ALT_KEY_TBL/STD_KEY_TBL)
	ENDMODULE

; ----------------------------------------------------------------------------
; 3. Compiler RAM Workspace (71F5H..728CH -> 72C0H ERM_BUF)
; ----------------------------------------------------------------------------
TK_NONE		equ	00H		; TYPE_KIND: untyped / NIL
TK_ARRAY	equ	01H		; TYPE_KIND: ARRAY
TK_RECORD	equ	02H		; TYPE_KIND: RECORD
TK_SET		equ	03H		; TYPE_KIND: SET
TK_POINTER	equ	04H		; TYPE_KIND: ^pointer
TK_TEXT		equ	06H		; TYPE_KIND: TEXT file
TK_STRING	equ	08H		; TYPE_KIND: STRING[n]
TK_REAL		equ	09H		; TYPE_KIND: REAL
TK_INTEGER	equ	0AH		; TYPE_KIND: INTEGER / BYTE / subrange (>= ordinal)
TK_BOOLEAN	equ	0BH		; TYPE_KIND: BOOLEAN
TK_CHAR		equ	0CH		; TYPE_KIND: CHAR (0Dh+ = user enums)

	STRUCT	TYPE_DESC
ADDR_MODE:		db	0	; +00h: addr mode (0=direct, 1=stack/ind, 2=VAR-ptr)
ADDR:			dw	0	; +01h: variable address / field offset
TYPE_PTR:		dw	0	; +03h: pointer to type descriptor in symbol table
TYPE_KIND:		db	0	; +05h: type kind (1=arr..C=char, D+=enum)
SUBKIND:		db	0	; +06h: type subkind (record scope ID / modifier)
LO_ELEM:		dw	0	; +07h: scalar lo-bound / elem type ptr / str max len
HI_IDX:			dw	0	; +09h: scalar hi-bound / array index or target type
SIZE:			dw	0	; +0Bh: type size in bytes
	ENDS

	org	71F5h

	MODULE	COMPILER

DESC1:			TYPE_DESC	; Primary 13-byte variable/type descriptor
DESC2:			TYPE_DESC	; Secondary 13-byte variable/type descriptor

; --- Stack, Symbol Table & Declaration State (720FH..722CH) ---
SAVED_SP:		dw	0	; saved SP on COMPILE_ENTRY (restored on error)
SYM_PTR:		dw	0	; current bottom of downward-growing symtab
SYM_SEARCH_TOP:		dw	0	; start pointer for symbol table search
SYM_BASE:		dw	0	; top/end of symbol table (MEM_TOP-1)
SYM_RESOLVE_END:	dw	0	; stop boundary for RESOLVE_PTR_TYPES
SYM_SCOPE_END:		dw	0	; local scope stop boundary for SYM_FIND_LOCAL
SYM_STOP_PTR:		dw	0	; active search stop boundary in SYM_FIND_COMMON
REC_CUR_OFF:		dw	0	; current record field offset or AT abs addr
REC_MAX_SIZE:		dw	0	; max byte size of current (variant) record
PROC_LOCALS_HI:		dw	0	; saved DATA_PTR before locals in recursive proc
PROC_LOCALS_LO:		dw	0	; DATA_PTR after locals in recursive proc
FUNC_RET_TYPE:		db	0	; current FUNCTION return type kind
FUNC_RET_SIZE:		db	0	; current FUNCTION return value byte size
FUNC_RET_ADDR:		dw	0	; allocated data address for FUNCTION result
EXPR_PTR_TYPE1:		dw	0	; RHS/current pointer target type (0=NIL)
EXPR_PTR_TYPE2:		dw	0	; saved LHS pointer target type in binop cmp

; --- Parser / Codegen Flags & Counters (722DH..725AH) ---
VAR_BYREF_FLAG:		db	0	; VAR param / by-ref flag in PARSE_VAR_GROUP
VAR_AT_FLAG:		db	0	; FFh if absolute AT specification present
REC_SCOPE_ID:		db	0	; active record scope ID (0=not in record)
REC_SCOPE_NEXT:		db	0	; next unique record scope ID counter
ENUM_TYPE_NEXT:		db	0	; next enumerated type kind ID (starts at 0Dh)
BLOCK_LVL:		db	0	; current block/procedure nesting level
FOR_DEPTH:		db	0	; active FOR-loop stack depth (for GOTO check)
OVR_FILE_SEQ:		db	0	; overlay file sequence counter (.000, .001)
PROC_IS_FUNC:		db	0	; 0=PROCEDURE, non-zero=FUNCTION
STMT_EMPTY:		db	0	; FFh at PARSE_STMT entry, cleared on any token
PROC_IS_OVR:		db	0	; FFh when compiling OVERLAY proc/func
REC_IN_VARIANT:		db	0	; FFh when inside record CASE variant part
CASE_LAST_JP:		db	0	; last CASE comparison jump opcode (CAh/DAh)
CASE_EXPR_TYPE:		db	0	; CASE selector expression type kind
DIR_I_IOCHECK		equ	01H	; bit 0: {$I+/-} I/O error check (or {$I file})
DIR_R_RANGE		equ	02H	; bit 1: {$R+/-} range/index check
DIR_A_ABSCODE		equ	04H	; bit 2: {$A+/-} absolute/non-recursive code
DIR_U_USERINT		equ	08H	; bit 3: {$U+/-} user interrupt (RST 38h)
DIR_S_SPEED		equ	10H	; bit 4: {$S+/-} speed-opt inline array mul
DIR_V_VARSTR		equ	20H	; bit 5: {$V+/-} VAR-string length check
DIR_B_BUFIO		equ	40H	; bit 6: {$B+/-} buffered console I/O
DIR_C_CBREAK		equ	80H	; bit 7: {$C+/-} Ctrl-C break check
DIRECTIVES:		db	0	; compiler directive bits (def E3h)
STMT_FLAGS:		db	0	; DIRECTIVES snapshot for stmt/proc
INC_SAVED_FLAGS:	db	0	; saved DIRECTIVES across {$I file}
RST38_USED:		db	0	; FFh if any stmt emitted RST 38h ({$U+})
EXPR_UNARY_SIGN:	db	0	; pending unary +/- sign in FACTOR
SRC_EOF_FLAG:		db	0	; non-zero (1Ah) after main source EOF reached
LN_FLAG:		db	0	; 0=READ/WRITE, non-zero=READLN/WRITELN
CODE_SIZE:		db	0	; INLINE/CODE operand size (0=auto, 1=<, 2=>)
BLK_EXIT_JP:		dw	0	; address of block-end JP (for GOTO/EXIT)
TYPED_RW_PROC:		dw	0	; runtime helper addr for typed READ/WRITE
SET_SAVED_IX:		dw	0	; saved IX across SET_CLEAR/ADD/FILL calls
OVR_DATA_MIN:		dw	0	; lowest DATA_PTR reached across overlay group
INC_SAVED_LINE:		dw	0	; saved main-file ERR_LINE across {$I file}
LINE_PROG_CNT:		db	0	; mod-10 line counter for progress display
OVR_MAX_SECS:		dw	0	; max overlay size in 128B sectors
OVR_FNAME_BUF:		ds	11	; overlay filename buffer (8+3, 7250H..725AH)

; --- Variable Ref, Symbol Cache, WITH Table & I/O State (725BH..728BH) ---
VAR_ADDR_MODE:		db	0	; var ref addr mode (0=direct, 1=ind, bit1=stk)
VAR_ADDR_VAL:		dw	0	; var ref direct addr or pointer-slot addr
SYM_CACHE_LEN:		db	0	; cached ident length in SYM_FIND_COMMON
SYM_CACHE_KIND:		db	0	; cached symbol kind (0=not found)
SYM_CACHE_HL:		dw	0	; cached HL result from SYM_FIND_COMMON
SYM_CACHE_DE:		dw	0	; cached DE result from SYM_FIND_COMMON
BLK_WITH_MAX:		db	0	; current block max WITH nesting depth
WITH_MAX:		db	0	; {$W n} max WITH nesting depth (default 4)
INC_SAVED_WITH_MAX:	db	0	; saved WITH_MAX across {$I file}
WITH_DEPTH:		db	0	; active WITH nesting depth
WITH_ADDR:		dw	0	; base data addr of current block WITH ptr tbl
WITH_SCOPES:		ds	9	; record scope IDs for active WITH levels
DESC_RET:		dw	0	; saved return addr during PUSH/POP_DESC1/2
SRC_PTR:		dw	0	; current char pointer in main source buffer
SRC_LINE_START:		dw	0	; start-of-current-line ptr in main source
COM_BUF_READ_BIT	equ	0	; bit 0: sector not yet loaded (call READ_COM_SECTOR)
COM_BUF_DIRTY_BIT	equ	1	; bit 1: sector modified (needs BDOS_WRITERND flush)
COM_BUF_FLAGS:		db	0	; COM sector buf flags (bit0=read, bit1=dirty)
COM_BUF_POS:		db	0	; byte offset (0..7Fh) in MON_DMA_BUF for .COM
COM_BASE_REC:		dw	0	; base CP/M record number for .COM/overlay
PATCH_TBL_BASE:		dw	0	; 1KB forward-patch table start (TEXT_LOW_END+1)
PATCH_TBL_END:		dw	0	; forward-patch table end (+0400H)
PATCH_TBL_CNT:		db	0	; number of 4-byte entries in forward-patch tbl
INC_BUF_START:		dw	0	; {$I} include read buffer start addr
INC_BUF_END:		dw	0	; {$I} include read buffer end addr
INC_BUF_SECS:		db	0	; {$I} include buffer size in 128B sectors
INC_BUF_PTR:		dw	0	; current read pointer inside {$I} buffer
INC_BYTE_OFF:		dw	0	; current byte offset in {$I} file
INC_LINE_OFF:		dw	0	; start-of-current-line byte offset in {$I}


	ENDMODULE			; COMPILER

			ds	51	; padding 728DH..72BFH
ERM_BUF:				; start of loaded PPAS.ERM error messages buf
	ASSERT	ERM_BUF == 72C0h
