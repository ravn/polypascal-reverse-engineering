; ============================================================================
; 10_WORKRAM.ASM -- Uninitialized Work RAM Layout (7000H..72C0H)
; ============================================================================
; Laid out sequentially with DB_RAM / DW_RAM / DS_RAM (org $+n) so pasmo
; assigns exact addresses without emitting bytes past 6FFFH into PPAS.COM.
; Note: 71F5H..7218H is overlaid between the editor (04) and compiler (05..08).
; ============================================================================

; ----------------------------------------------------------------------------
; 1. Shared / Monitor / Buffers (7000H..71F4H)
; ----------------------------------------------------------------------------
	org	7000h

MON_DMA_BUF:		DS_RAM	10		; 128B DMA / temp FCB / dir / .COM sector buf
MON_DMA_DIR_SYS:	DS_RAM	6		; +0Ah: dir entry T2 sys-file attr byte (bit 7)
MON_DMA_REN_DST:	DS_RAM	112		; +10h: BDOS_RENAME dest FCB (.BAK rename)

LINE_BUF:		DB_RAM			; 128B line / cmd / prompt / src line buffer
LINE_BUF_TEXT:		DS_RAM	127		; +01h: first char of editor filename prompt

STR_BUF:		DS_RAM	32		; 128B editor Find str (32B) / compiler buf
ED_REPL_BUF:		DS_RAM	96		; +20h: 32B editor Replace string buffer

COMPILE_MODE:		DB_RAM			; 0=mem, 1=.COM, 2=Find err, FFh=compiled-in-mem
COMPILE_ERR:		DB_RAM			; compiler result/error code (0=ok, FFh=^C)
OUT_CODE_ORG:		DW_RAM			; base code origin for .COM/overlay sector calc
CODE_START:		DW_RAM			; compiled code start addr (TEXT_END+1 or 1F01H)
CODE_END:		DW_RAM			; compiled code end addr (saved IY)
DATA_PTR:		DW_RAM			; downward-growing static data allocation ptr
DATA_TOP:		DW_RAM			; top of data area (default CPM_TPA_TOP)
SCR_BUF_START:		DW_RAM			; editor screen mirror base (MEM_TOP - W*H)
MEM_TOP:		DW_RAM			; top of usable RAM (CPM_TPA_TOP - 0400H)
TEXT_START:		DW_RAM			; start of source text buffer
TEXT_END:		DW_RAM			; current end of source text / gap-left ptr
TEXT_MAX:		DW_RAM			; max end of text buffer (SCR_BUF_START-W)
WORK_FCB_SAV:		DS_RAM	12		; saved workfile drive+name+ext (7196H..71A1H)
INC_FLAG:		DB_RAM			; non-zero when inside {$I file} include
BAK_FCB:		DS_RAM	36		; saved/include FCB (71A3H..71C6H)
OUT_FCB:		DB_RAM			; .COM / overlay output FCB (71C7H..71EAH)
OUT_FCB_NAME:		DS_RAM	32		; +01h: filename field (overlay .000/.001 copy)
OUT_FCB_R0:		DS_RAM	3		; +21h: random record number r0..r2
ERR_OFFSET:		DW_RAM			; source byte offset of last error
LINE_COUNT:		DW_RAM			; total source lines compiled
ERR_LINE:		DW_RAM			; current file line number (for error report)
TEXT_DIRTY:		DB_RAM			; workfile modified flag (0=clean, FFh=dirty)
CUR_INS_MODE:		DB_RAM			; active editor insert mode (init ED_INSMF)
CUR_AUTO_MODE:		DB_RAM			; active editor auto-indent mode (init ED_AUTOF)
CUR_TABS_MODE:		DB_RAM			; active editor tabs mode (init ED_TABSF)

; ----------------------------------------------------------------------------
; 2. Editor RAM Overlay (71F5H..721FH in 04_EDITOR.ASM; 7216H = SAVED_USER)
; ----------------------------------------------------------------------------
	org	71F5h

ED_COL:			DW_RAM			; 0-based cursor column
ED_ROW:			DB_RAM			; 1-based cursor screen row
ED_GAP_END:		DW_RAM			; gap-buffer upper start (right half of text)
ED_BUF_END:		DW_RAM			; end of text in upper half of gap buffer
ED_XOFF:		DW_RAM			; horizontal scroll offset
ED_TOP_PTR:		DW_RAM			; pointer to first visible line on screen
ED_DRAW_PTR:		DW_RAM			; current text ptr during incremental redraw
ED_BLK_START:		DW_RAM			; block begin marker (1EH) pointer
ED_BLK_END:		DW_RAM			; block end marker (1FH) pointer
ED_LINE_NUM:		DW_RAM			; current 1-based line number
ED_SCROLL_DELTA:	DB_RAM			; signed pending vertical scroll line count
ED_ADJ_MODE:		DB_RAM			; block-indent adjust mode flag (FFh=active)
ED_ADJ_SHIFT:		DB_RAM			; signed indent delta in ED_TOGGLE_ADJ
ED_ADJ_DIR:		DB_RAM			; locked vertical dir (08h/09h) in ED_TOGGLE_ADJ
ED_FORCE_REDRAW:	DB_RAM			; force immediate redraw before waiting for key
ED_FIND_FLAGS:		DB_RAM			; find/replace option flags (bit 0=replace)
ED_MSG_FLAG:		DB_RAM			; prompt/message active on status row 0
ED_STATUS_MODE:		DB_RAM			; cached status-row mode in ED_PREP_STATUS_ROW
ED_REDRAW_ROW:		DB_RAM			; incremental redraw row index (0..CFG_HEIGHT)
ED_CURSOR_XY:		DW_RAM			; saved screen (X,Y) in DE for CRT_GOTOXY
ED_LAST_KEY:		DB_RAM			; raw last key from CON_IN_A in ED_POLL_KEY_SEQ
ED_SAVED_SP:		DW_RAM			; saved SP on EDITOR_MAIN entry
SAVED_USER:		DB_RAM			; saved CP/M user number (03_MONITOR.ASM)
ED_KEY_LEN:		DB_RAM			; length of multi-key sequence buffer
ED_KEY_BUF:		DS_RAM	8		; multi-key sequence buffer (ED_ALTKEY/STDKEY)

; ----------------------------------------------------------------------------
; 3. Compiler RAM Workspace (71F5H..728CH -> 72C0H ERM_BUF)
; ----------------------------------------------------------------------------
	org	71F5h

; --- Primary 13-byte variable/type descriptor DESC1 (71F5H..7201H) ---
DESC1_ADDR_MODE:	DB_RAM			; addr mode (0=direct, 1=stack/ind, 2=VAR-ptr)
DESC1_ADDR:		DW_RAM			; variable address / field offset
DESC1_TYPE_PTR:		DW_RAM			; pointer to type descriptor in symbol table
DESC1_TYPE_KIND:	DB_RAM			; type kind (1=arr..C=char, D+=enum)
DESC1_SUBKIND:		DB_RAM			; type subkind (record scope ID / modifier)
DESC1_LO_ELEM:		DW_RAM			; scalar lo-bound / elem type ptr / str max len
DESC1_HI_IDX:		DW_RAM			; scalar hi-bound / array index or target type
DESC1_SIZE:		DW_RAM			; type size in bytes

; --- Secondary 13-byte descriptor DESC2 (7202H..720EH, DESC1+0Dh) ---
DESC2_ADDR_MODE:	DB_RAM			; DESC2 var addr mode
DESC2_ADDR:		DW_RAM			; DESC2 variable address
			DS_RAM	2		; DESC2_TYPE_PTR (unused directly)
DESC2_TYPE_KIND:	DB_RAM			; DESC2 type kind (dest of LOAD_TYPE_DESC2)
			DB_RAM			; DESC2_SUBKIND (unused directly)
DESC2_LO_ELEM:		DW_RAM			; DESC2 scalar lo-bound / elem type ptr
DESC2_HI_IDX:		DW_RAM			; DESC2 scalar hi-bound / index or target type
DESC2_SIZE:		DW_RAM			; DESC2 type size in bytes

; --- Stack, Symbol Table & Declaration State (720FH..722CH) ---
COMP_SAVED_SP:		DW_RAM			; saved SP on COMPILE_ENTRY (restored on error)
SYM_PTR:		DW_RAM			; current bottom of downward-growing symtab
SYM_SEARCH_TOP:		DW_RAM			; start pointer for symbol table search
SYM_BASE:		DW_RAM			; top/end of symbol table (MEM_TOP-1)
SYM_RESOLVE_END:	DW_RAM			; stop boundary for RESOLVE_PTR_TYPES
SYM_SCOPE_END:		DW_RAM			; local scope stop boundary for SYM_FIND_LOCAL
SYM_STOP_PTR:		DW_RAM			; active search stop boundary in SYM_FIND_COMMON
REC_CUR_OFF:		DW_RAM			; current record field offset or AT abs addr
REC_MAX_SIZE:		DW_RAM			; max byte size of current (variant) record
PROC_LOCALS_HI:		DW_RAM			; saved DATA_PTR before locals in recursive proc
PROC_LOCALS_LO:		DW_RAM			; DATA_PTR after locals in recursive proc
FUNC_RET_TYPE:		DB_RAM			; current FUNCTION return type kind
FUNC_RET_SIZE:		DB_RAM			; current FUNCTION return value byte size
FUNC_RET_ADDR:		DW_RAM			; allocated data address for FUNCTION result
EXPR_PTR_TYPE1:		DW_RAM			; RHS/current pointer target type (0=NIL)
EXPR_PTR_TYPE2:		DW_RAM			; saved LHS pointer target type in binop cmp

; --- Parser / Codegen Flags & Counters (722DH..725AH) ---
VAR_BYREF_FLAG:		DB_RAM			; VAR param / by-ref flag in PARSE_VAR_GROUP
VAR_AT_FLAG:		DB_RAM			; FFh if absolute AT specification present
REC_SCOPE_ID:		DB_RAM			; active record scope ID (0=not in record)
REC_SCOPE_NEXT:		DB_RAM			; next unique record scope ID counter
ENUM_TYPE_NEXT:		DB_RAM			; next enumerated type kind ID (starts at 0Dh)
COMP_BLOCK_LVL:		DB_RAM			; current block/procedure nesting level
COMP_FOR_DEPTH:		DB_RAM			; active FOR-loop stack depth (for GOTO check)
OVR_FILE_SEQ:		DB_RAM			; overlay file sequence counter (.000, .001)
PROC_IS_FUNC:		DB_RAM			; 0=PROCEDURE, non-zero=FUNCTION
COMP_STMT_EMPTY:	DB_RAM			; FFh at PARSE_STMT entry, cleared on any token
PROC_IS_OVR:		DB_RAM			; FFh when compiling OVERLAY proc/func
REC_IN_VARIANT:		DB_RAM			; FFh when inside record CASE variant part
CASE_LAST_JP:		DB_RAM			; last CASE comparison jump opcode (CAh/DAh)
CASE_EXPR_TYPE:		DB_RAM			; CASE selector expression type kind
COMP_DIRECTIVES:	DB_RAM			; compiler directive bits (def E3h)
COMP_STMT_FLAGS:	DB_RAM			; COMP_DIRECTIVES snapshot for stmt/proc
INC_SAVED_FLAGS:	DB_RAM			; saved COMP_DIRECTIVES across {$I file}
COMP_RST38_USED:	DB_RAM			; FFh if any stmt emitted RST 38h ({$U+})
EXPR_UNARY_SIGN:	DB_RAM			; pending unary +/- sign in FACTOR
SRC_EOF_FLAG:		DB_RAM			; non-zero (1Ah) after main source EOF reached
COMP_LN_FLAG:		DB_RAM			; 0=READ/WRITE, non-zero=READLN/WRITELN
COMP_CODE_SIZE:		DB_RAM			; INLINE/CODE operand size (0=auto, 1=<, 2=>)
BLK_EXIT_JP:		DW_RAM			; address of block-end JP (for GOTO/EXIT)
TYPED_RW_PROC:		DW_RAM			; runtime helper addr for typed READ/WRITE
SET_SAVED_IX:		DW_RAM			; saved IX across SET_CLEAR/ADD/FILL calls
OVR_DATA_MIN:		DW_RAM			; lowest DATA_PTR reached across overlay group
INC_SAVED_LINE:		DW_RAM			; saved main-file ERR_LINE across {$I file}
LINE_PROG_CNT:		DB_RAM			; mod-10 line counter for progress display
OVR_MAX_SECS:		DW_RAM			; max overlay size in 128B sectors
OVR_FNAME_BUF:		DS_RAM	11		; overlay filename buffer (8+3, 7250H..725AH)

; --- Variable Ref, Symbol Cache, WITH Table & I/O State (725BH..728BH) ---
VAR_ADDR_MODE:		DB_RAM			; var ref addr mode (0=direct, 1=ind, bit1=stk)
VAR_ADDR_VAL:		DW_RAM			; var ref direct addr or pointer-slot addr
SYM_CACHE_LEN:		DB_RAM			; cached ident length in SYM_FIND_COMMON
SYM_CACHE_KIND:		DB_RAM			; cached symbol kind (0=not found)
SYM_CACHE_HL:		DW_RAM			; cached HL result from SYM_FIND_COMMON
SYM_CACHE_DE:		DW_RAM			; cached DE result from SYM_FIND_COMMON
COMP_BLK_WITH_MAX:	DB_RAM			; current block max WITH nesting depth
COMP_WITH_MAX:		DB_RAM			; {$W n} max WITH nesting depth (default 4)
INC_SAVED_WITH_MAX:	DB_RAM			; saved COMP_WITH_MAX across {$I file}
COMP_WITH_DEPTH:	DB_RAM			; active WITH nesting depth
COMP_WITH_ADDR:		DW_RAM			; base data addr of current block WITH ptr tbl
COMP_WITH_SCOPES:	DS_RAM	9		; record scope IDs for active WITH levels
COMP_DESC_RET:		DW_RAM			; saved return addr during PUSH/POP_DESC1/2
SRC_PTR:		DW_RAM			; current char pointer in main source buffer
SRC_LINE_START:		DW_RAM			; start-of-current-line ptr in main source
COM_BUF_FLAGS:		DB_RAM			; COM sector buf flags (bit0=read, bit1=dirty)
COM_BUF_POS:		DB_RAM			; byte offset (0..7Fh) in MON_DMA_BUF for .COM
COM_BASE_REC:		DW_RAM			; base CP/M record number for .COM/overlay
PATCH_TBL_BASE:		DW_RAM			; 1KB forward-patch table start (TEXT_END+1)
PATCH_TBL_END:		DW_RAM			; forward-patch table end (+0400H)
PATCH_TBL_CNT:		DB_RAM			; number of 4-byte entries in forward-patch tbl
INC_BUF_START:		DW_RAM			; {$I} include read buffer start addr
INC_BUF_END:		DW_RAM			; {$I} include read buffer end addr
INC_BUF_SECS:		DB_RAM			; {$I} include buffer size in 128B sectors
INC_BUF_PTR:		DW_RAM			; current read pointer inside {$I} buffer
INC_BYTE_OFF:		DW_RAM			; current byte offset in {$I} file
INC_LINE_OFF:		DW_RAM			; start-of-current-line byte offset in {$I}

			DS_RAM	51		; padding 728DH..72BFH
ERM_BUF:					; start of loaded PPAS.ERM error messages buf
