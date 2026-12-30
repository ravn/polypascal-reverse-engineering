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
FIB_IN		equ	1 << FIB_IN_BIT	; 80h: Input allowed (Reset)
FIB_OUT		equ	1 << FIB_OUT_BIT	; 40h: Output allowed (Rewrite)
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
	MACRO	comp_err code
	CALL	ERROR_CODE_AT_RETURN_ADDRESS
	db	code
	ENDM

	MACRO	comp_err_c code
	CALL	ERR_IF_C
	db	code
	ENDM

	MACRO	comp_err_nc code
	CALL	ERR_IF_NC
	db	code
	ENDM

	MACRO	comp_err_z code
	CALL	ERR_IF_Z
	db	code
	ENDM

	MACRO	comp_err_nz code
	CALL	ERR_IF_NZ
	db	code
	ENDM

; ----------------------------------------------------------------------------
; CP/M 2.2 File Control Block (36 bytes = 24H) & PolyPascal FIB (48B / 176B)
; ----------------------------------------------------------------------------
	STRUCT	CPM_FCB
DRIVE:		db	0		; +00h: 0=default, 1=A:, ...
NAME:		ds	8		; +01h: filename (space-padded)
EXT:		ds	3		; +09h: extension
EX:		db	0		; +0Ch: extent
S1:		db	0		; +0Dh
S2:		db	0		; +0Eh
RC:		db	0		; +0Fh: record count
AL:		ds	16		; +10h: allocation map
CR:		db	0		; +20h: current record
R0:		dw	0		; +21h: random record low word
R2:		db	0		; +23h: random record overflow byte
	ENDS
	ASSERT	CPM_FCB == 24h

	STRUCT	FIB
FLAGS:		db	0		; +00h: FIB_IN/OUT/VALID/DIRTY + dev mask
BUF_CHAR:	db	0		; +01h: lookahead char (text)
BUF_POS:	dw	0		; +02h: buffer offset
REC_SIZE:	dw	0		; +04h: record size (typed)
FILE_LEN:	dw	0		; +06h: file length in records
REC_NO:		dw	0		; +08h: current record number
CUR_SEC:	dw	0		; +0Ah: current sector
FCB:		CPM_FCB			; +0Ch..+2Fh: embedded 36-byte CP/M FCB
SEC_BUF:	ds	128		; +30h..+AFh: 128-byte sector buffer
	ENDS
	ASSERT	FIB == 0B0h

; ----------------------------------------------------------------------------
; Z80 Opcode Bytes (for compiler code emission & FOR direction tags)
; ----------------------------------------------------------------------------
	MACRO	z80 name, instr
_op_cur = $
	org	0F000h
	instr
	org	_op_cur
name = {b 0F000h}
	ENDM

	MODULE	Z80
	z80	LD_BC,     <LD BC, 0>
	z80	LD_B,      <LD B, 0>
	z80	LD_DE,     <LD DE, 0>
	z80	JR_REL,    <JR $>
	z80	LD_HL,     <LD HL, 0>
	z80	LD_MEM_HL, <LD (0), HL>
	z80	INC_HL,    <INC HL>
	z80	LD_HL_MEM, <LD HL, (0)>
	z80	DEC_HL,    <DEC HL>
	z80	LD_SP,     <LD SP, 0>
	z80	LD_MEM_A,  <LD (0), A>
	z80	LD_A,      <LD A, 0>
	z80	JP_NN,     <JP 0>
	z80	CALL_NN,   <CALL 0>
	ENDMODULE

	MACRO	emit1 byte
	LD	A, byte
	CALL	EMIT_A
	ENDM

	MACRO	emit2 op, operand
	LD	A, operand
	LD	H, A
	LD	L, op
	CALL	EMIT_HL
	ENDM

	MACRO	emit_call target
	LD	HL, target
	CALL	EMIT_CALL_HL
	ENDM

	MACRO	emit_jp target
	LD	HL, target
	CALL	EMIT_JP_HL
	ENDM
