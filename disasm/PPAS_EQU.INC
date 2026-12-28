; ============================================================================
; PPAS_EQU.INC -- CP/M Zero-Page, BDOS & PolyPascal-80 V3.10 Runtime Equates
; ============================================================================
; Derived from TP-EQU.INC (tp3-decompiler / Herbert Oppmann, TP 3.00) and
; adjusted for PolyPascal-80 V3.10's +10H zero-page layout (00B0H..00F7H).
; ============================================================================

BDOS		equ	00000h		; CP/M warm boot alias

; --- CP/M Zero-Page (0000H..00FFH) ---
CPM_WBOOT	equ	00000h		; Warm boot / BIOS jump vector (+01H/+02H)
CPM_WBOOT_VEC	equ	00001h		; 16-bit BIOS WBOOT address (operand of JP at 0000H)
CPM_CURRDU	equ	00004h		; Current drive / user number
CPM_BDOS	equ	00005h		; BDOS call entry point
CPM_TPA_TOP	equ	00006h		; Top of free TPA memory below BDOS (address word of JP BDOS)
RST38_VEC	equ	00038h		; RST 38h breakpoint / {$U+} vector
DEFAULT_FCB	equ	0005Ch		; Default CP/M FCB
CONV_BUF	equ	0005Dh		; Conversion buffer (ASCII <-> INT/REAL)
DEFAULT_FCB_EXT	equ	00065h		; Default FCB extension (t1..t3, DEFAULT_FCB+9)
DEFAULT_FCB_EX	equ	00068h		; Default FCB extent/tail (DEFAULT_FCB+12..35)
DEFAULT_FCB_R0	equ	0007Dh		; Default FCB random record number (r0..r2, DEFAULT_FCB+33)
CMD_LINE	equ	00080h		; Default DMA / CP/M command line tail

; --- ASCII Control Characters ---
CTRL_C		equ	003h		; ^C (user interrupt)
CTRL_S		equ	013h		; ^S (XOFF pause output)

; --- CP/M 2.2 BDOS Function Numbers ---
BDOS_CONIO	equ	006h		; Direct console I/O
BDOS_CONSTR	equ	009h		; Print '$'-terminated string
BDOS_VERSION	equ	00Ch		; Return version number
BDOS_RESET	equ	00Dh		; Reset disk system
BDOS_SELDSK	equ	00Eh		; Select disk
BDOS_OPEN	equ	00Fh		; Open file
BDOS_CLOSE	equ	010h		; Close file
BDOS_SFIRST	equ	011h		; Search for first
BDOS_SNEXT	equ	012h		; Search for next
BDOS_DELETE	equ	013h		; Delete file
BDOS_READSEQ	equ	014h		; Read sequential
BDOS_WRITESEQ	equ	015h		; Write sequential
BDOS_MAKE	equ	016h		; Make file
BDOS_RENAME	equ	017h		; Rename file
BDOS_GETDRV	equ	019h		; Return current disk
BDOS_SETDMA	equ	01Ah		; Set DMA address
BDOS_USER	equ	020h		; Get/set user code
BDOS_READRND	equ	021h		; Read random
BDOS_WRITERND	equ	022h		; Write random
BDOS_FILESIZE	equ	023h		; Compute file size

; --- Low-Level I/O Jump Table (00B0H..00C7H, 24 B) ---
IO_VEC_TBL	equ	000B0h		; RAM I/O jump table base (8 x JP)
IO_VEC_SIZE	equ	00018h
KEYPRESS	equ	000B0h		; = JP_CONSTAT
JP_CONSTAT	equ	000B0h		; Console status
JP_CONIN	equ	000B3h		; Console input
JP_CONOUT	equ	000B6h		; Console output
JP_LISTOUT	equ	000B9h		; List / printer output
JP_AUXOUT	equ	000BCh		; Auxiliary output
JP_AUXIN	equ	000BFh		; Auxiliary input
JP_USROUT	equ	000C2h		; User output
JP_USRIN	equ	000C5h		; User input

; --- Standard Device FIB Words (00C8H..00D3H, 12 B) ---
DEV_FIB_TBL	equ	000C8h		; Device FIB table base (6 words)
DEV_FIB_SIZE	equ	0000Ch
FIB_CON		equ	000C8h		; CON/TRM
FIB_KBD		equ	000CAh		; KBD
FIB_LST		equ	000CCh		; LST
FIB_AUX		equ	000CEh		; AUX
FIB_USR		equ	000D0h		; USR
FIB_STDIO	equ	000D2h		; INPUT/OUTPUT default (CON)

; --- FIB Flag Byte Layout at ((FILE_PTR)+0) ---
FIB_IN_BIT	equ	7		; Bit 7 (80h): Input allowed (Reset)
FIB_OUT_BIT	equ	6		; Bit 6 (40h): Output allowed (Rewrite)
FIB_BUF_VALID	equ	5		; Bit 5 (20h): Buffer/lookahead valid
FIB_BUF_DIRTY	equ	4		; Bit 4 (10h): Sector buffer dirty (typed file)
FIB_DEV_MASK	equ	00Fh		; Bits 3..0: Device code (0=disk, 1..6=logical)
FIB_DEV_DISK	equ	0		; Disk file (FCB at +0Ch)
FIB_DEV_CON	equ	1		; CON/TRM
FIB_DEV_KBD	equ	2		; KBD
FIB_DEV_LST	equ	3		; LST
FIB_DEV_AUX	equ	4		; AUX
FIB_DEV_USR	equ	5		; USR
FIB_DEV_STR	equ	6		; STR/VAL string buffer

; --- PolyPascal Global Runtime Variables (00D4H..00EFH) ---
HEAP_PTR	equ	000D4h		; Pointer to top of heap
RECUR_PTR	equ	000D6h		; Pointer to end of recursion stack
RND_SEED	equ	000D8h		; 32-bit LCG PRNG seed (LoWord)
RND_SEED_HI	equ	000DAh		; 32-bit LCG PRNG seed (HiWord)
PROG_START	equ	000DCh		; Program start address (behind INITMEM)
REL_ERR_POS	equ	000DEh		; Error PC relative to PROG_START
IO_RES		equ	000E0h		; IOResult (last I/O error code)
BUF_LEN		equ	000E1h		; Max input line length (BufLen)
BUF_POS		equ	000E2h		; Line buffer base pointer
BUF_NEXT	equ	000E4h		; Next char pointer in line buffer
BUF_LAST	equ	000E6h		; End-of-line pointer in line buffer
STAND_ALONE	equ	000E8h		; 1 = standalone .COM, 0 = interactive PPAS
ERR_ENTRY	equ	000E9h		; JP opcode to error handler
ERR_PTR		equ	000EAh		; User ErrorPtr address
OVR_DRV		equ	000ECh		; Overlay drive (OvDrive)
PENDING_KEY	equ	000EDh		; 1-byte lookahead key buffer (non-^S key)
POLL_COUNTER	equ	000EEh		; CONOUT keyboard-poll counter (every 4th char)
CBREAK_FLAG	equ	000EFh		; {$C+} / CBREAK flag (00h = off, FFh = on)

; --- File I/O & Temporary Runtime Variables (00F0H..00F7H) ---
FILE_PTR	equ	000F0h		; Current FIB pointer
FIO_PC		equ	000F2h		; Saved caller PC for file I/O errors
FIO_VAR		equ	000F4h		; Multi-purpose file I/O temporary
FIO_FLAG1	equ	000F6h		; Multi-purpose file I/O flag 1
FIO_FLAG2	equ	000F7h		; Multi-purpose file I/O flag 2
STR_VAL_TMP	equ	000F8h		; STR max length (byte) / VAL dest ptr (word)
VAL_TYPE_FLAG	equ	000FAh		; VAL mode flag (00h = integer, non-zero = real)
OLD_FILE_PTR	equ	000FBh		; Saved FILE_PTR during STR/VAL

; --- Runtime Execution Error Codes (D=2, E=code) ---
ERR_STR_OVERFLOW equ	001h		; String length overflow
ERR_STR_INDEX	equ	002h		; String index out of range
ERR_FP_OVERFLOW	equ	003h		; Floating-point overflow
ERR_DIV_BY_ZERO	equ	004h		; Division by zero
ERR_SQRT_ARG	equ	005h		; Sqrt argument < 0
ERR_LN_ARG	equ	006h		; Ln argument <= 0
ERR_TRUNC_OVERFLOW equ	007h		; Trunc/Round integer overflow
ERR_INDEX_RANGE	equ	008h		; Array index out of range
ERR_SUBRANGE	equ	009h		; Subrange / scalar value out of range
ERR_HEAP_STACK	equ	00Ah		; Heap / stack collision
ERR_OVERLAY_READ equ	00Bh		; Overlay file read/open error

; --- Runtime I/O Error Codes (Appendix F; D=1, IO_RES / E=code) ---
IOERR_REC_LEN	equ	001h		; Record length mismatch (reset)
IOERR_NOT_FOUND	equ	002h		; File does not exist
IOERR_DIR_FULL	equ	003h		; Directory full (rewrite)
IOERR_FILE_GONE	equ	004h		; File disappeared (close)
IOERR_NO_READ	equ	005h		; File not open for input
IOERR_NO_WRITE	equ	006h		; File not open for output
IOERR_TEXT_WRITE equ	008h		; Text buffer write error (V3.10 CP/M)
IOERR_NUM_FMT	equ	009h		; Numeric format error in read/readln
IOERR_FILE_OVF	equ	00Bh		; File overflow (> 65535 records)
IOERR_READ_EOF	equ	00Ch		; Read past end of file
IOERR_WRITE_FULL equ	00Dh		; Write error (disk full)
IOERR_SEEK_RANGE equ	00Eh		; Seek past end of file
IOERR_NOT_OPEN	equ	00Fh		; File not open
IOERR_LOGICAL_DEV equ	010h		; Logical I/O device not allowed here
IOERR_NO_CHAIN	equ	011h		; Chain/Execute not allowed under RUN
IOERR_BAD_ASSIGN equ	012h		; Assign not allowed on standard file

; ----------------------------------------------------------------------------
; Compiler inline-error macros (4 bytes: CALL handler + 1-byte error code)
; Handlers at 690AH..6924H in 08_COMPILER_GEN.ASM.
; Error messages in org/PPAS.ERM; Appendix H (s. 207..212):
; docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf#page=255
; ----------------------------------------------------------------------------
COMP_ERR	MACRO	code
	CALL	ERROR_CODE_AFTER_CALL
	db	code
	ENDM

COMP_ERR_C	MACRO	code
	CALL	ERR_IF_C
	db	code
	ENDM

COMP_ERR_NC	MACRO	code
	CALL	ERR_IF_NC
	db	code
	ENDM

COMP_ERR_Z	MACRO	code
	CALL	ERR_IF_Z
	db	code
	ENDM

COMP_ERR_NZ	MACRO	code
	CALL	ERR_IF_NZ
	db	code
	ENDM

; --- Monitor / Shared RAM Workspace (7000H..71F4H, 7216H, 72C0H) ---
MON_DMA_BUF		equ	07000h
MON_DMA_DIR_SYS		equ	0700ah
MON_DMA_REN_DST		equ	07010h
LINE_BUF		equ	07080h
LINE_BUF_TEXT		equ	07081h
STR_BUF			equ	07100h
ED_REPL_BUF		equ	07120h
COMPILE_MODE		equ	07180h
COMPILE_ERR		equ	07181h
OUT_CODE_ORG		equ	07182h
CODE_START		equ	07184h
CODE_END		equ	07186h
DATA_PTR		equ	07188h
DATA_TOP		equ	0718ah
SCR_BUF_START		equ	0718ch
MEM_TOP			equ	0718eh
TEXT_START		equ	07190h
TEXT_END		equ	07192h
TEXT_MAX		equ	07194h
WORK_FCB_SAV		equ	07196h
INC_FLAG		equ	071a2h
BAK_FCB			equ	071a3h
OUT_FCB			equ	071c7h
OUT_FCB_NAME		equ	071c8h
OUT_FCB_R0		equ	071e8h
ERR_OFFSET		equ	071ebh
LINE_COUNT		equ	071edh
ERR_LINE		equ	071efh
TEXT_DIRTY		equ	071f1h
CUR_INS_MODE		equ	071f2h
CUR_AUTO_MODE		equ	071f3h
CUR_TABS_MODE		equ	071f4h
SAVED_USER		equ	07216h
ERM_BUF			equ	072c0h

; --- Editor RAM Workspace Overlay (71F5H..7218H in 04_EDITOR.ASM) ---
ED_COL			equ	071f5h
ED_ROW			equ	071f7h
ED_GAP_END		equ	071f8h
ED_BUF_END		equ	071fah
ED_XOFF			equ	071fch
ED_TOP_PTR		equ	071feh
ED_DRAW_PTR		equ	07200h
ED_BLK_START		equ	07202h
ED_BLK_END		equ	07204h
ED_LINE_NUM		equ	07206h
ED_SCROLL_DELTA		equ	07208h
ED_ADJ_MODE		equ	07209h
ED_ADJ_SHIFT		equ	0720ah
ED_ADJ_DIR		equ	0720bh
ED_FORCE_REDRAW		equ	0720ch
ED_FIND_FLAGS		equ	0720dh
ED_MSG_FLAG		equ	0720eh
ED_STATUS_MODE		equ	0720fh
ED_REDRAW_ROW		equ	07210h
ED_CURSOR_XY		equ	07211h
ED_LAST_KEY		equ	07213h
ED_SAVED_SP		equ	07214h
ED_KEY_LEN		equ	07217h
ED_KEY_BUF		equ	07218h

; --- Compiler RAM Workspace (71F5H..728BH in 05..08) ---
DESC1_ADDR_MODE		equ	071f5h
DESC1_ADDR		equ	071f6h
DESC1_TYPE_PTR		equ	071f8h
DESC1_TYPE_KIND		equ	071fah
DESC1_SUBKIND		equ	071fbh
DESC1_LO_ELEM		equ	071fch
DESC1_HI_IDX		equ	071feh
DESC1_SIZE		equ	07200h
DESC2_ADDR_MODE		equ	07202h
DESC2_ADDR		equ	07203h
DESC2_TYPE_KIND		equ	07207h
DESC2_LO_ELEM		equ	07209h
DESC2_HI_IDX		equ	0720bh
DESC2_SIZE		equ	0720dh
COMP_SAVED_SP		equ	0720fh
SYM_PTR			equ	07211h
SYM_SEARCH_TOP		equ	07213h
SYM_BASE		equ	07215h
SYM_RESOLVE_END		equ	07217h
SYM_SCOPE_END		equ	07219h
SYM_STOP_PTR		equ	0721bh
REC_CUR_OFF		equ	0721dh
REC_MAX_SIZE		equ	0721fh
PROC_LOCALS_HI		equ	07221h
PROC_LOCALS_LO		equ	07223h
FUNC_RET_TYPE		equ	07225h
FUNC_RET_SIZE		equ	07226h
FUNC_RET_ADDR		equ	07227h
EXPR_PTR_TYPE1		equ	07229h
EXPR_PTR_TYPE2		equ	0722bh
VAR_BYREF_FLAG		equ	0722dh
VAR_AT_FLAG		equ	0722eh
REC_SCOPE_ID		equ	0722fh
REC_SCOPE_NEXT		equ	07230h
ENUM_TYPE_NEXT		equ	07231h
COMP_BLOCK_LVL		equ	07232h
COMP_FOR_DEPTH		equ	07233h
OVR_FILE_SEQ		equ	07234h
PROC_IS_FUNC		equ	07235h
COMP_STMT_EMPTY		equ	07236h
PROC_IS_OVR		equ	07237h
REC_IN_VARIANT		equ	07238h
CASE_LAST_JP		equ	07239h
CASE_EXPR_TYPE		equ	0723ah
COMP_DIRECTIVES		equ	0723bh
COMP_STMT_FLAGS		equ	0723ch
INC_SAVED_FLAGS		equ	0723dh
COMP_RST38_USED		equ	0723eh
EXPR_UNARY_SIGN		equ	0723fh
SRC_EOF_FLAG		equ	07240h
COMP_LN_FLAG		equ	07241h
COMP_CODE_SIZE		equ	07242h
BLK_EXIT_JP		equ	07243h
TYPED_RW_PROC		equ	07245h
SET_SAVED_IX		equ	07247h
OVR_DATA_MIN		equ	07249h
INC_SAVED_LINE		equ	0724bh
LINE_PROG_CNT		equ	0724dh
OVR_MAX_SECS		equ	0724eh
OVR_FNAME_BUF		equ	07250h
VAR_ADDR_MODE		equ	0725bh
VAR_ADDR_VAL		equ	0725ch
SYM_CACHE_LEN		equ	0725eh
SYM_CACHE_KIND		equ	0725fh
SYM_CACHE_HL		equ	07260h
SYM_CACHE_DE		equ	07262h
COMP_BLK_WITH_MAX	equ	07264h
COMP_WITH_MAX		equ	07265h
INC_SAVED_WITH_MAX	equ	07266h
COMP_WITH_DEPTH		equ	07267h
COMP_WITH_ADDR		equ	07268h
COMP_WITH_SCOPES	equ	0726ah
COMP_DESC_RET		equ	07273h
SRC_PTR			equ	07275h
SRC_LINE_START		equ	07277h
COM_BUF_FLAGS		equ	07279h
COM_BUF_POS		equ	0727ah
COM_BASE_REC		equ	0727bh
PATCH_TBL_BASE		equ	0727dh
PATCH_TBL_END		equ	0727fh
PATCH_TBL_CNT		equ	07281h
INC_BUF_START		equ	07282h
INC_BUF_END		equ	07284h
INC_BUF_SECS		equ	07286h
INC_BUF_PTR		equ	07287h
INC_BYTE_OFF		equ	07289h
INC_LINE_OFF		equ	0728bh
