; ============================================================================
; 04_EDITOR.ASM -- Screen Editor & 42-Entry Command Dispatch (2C3AH..3C2FH)
; ============================================================================
;
; RAM layout (low -> high address):
;
;   0100H..6FFFH    PPAS.COM (runtime, monitor, editor, compiler, tables)
;   7000H..72BFH    WORKRAM (editor/compiler overlay at 71F5H)
;   72C0H..         PPAS.ERM error messages (ends before TEXT_LOW_START)
;   --------------------------------------------------------------------------
;   During Editing (gap buffer)          | After EXIT_SAVE / In-RAM Compile
;   -------------------------------------+------------------------------------
;   TEXT_LOW_START-1 : 0Dh sentinel      | TEXT_LOW_START..TEXT_LOW_END-1: src
;   TEXT_LOW_START   : text before cursor| TEXT_LOW_END   : 1Ah (EOF)
;                    :                   | CODE_START (TEXT_LOW_END+1): code
;   TEXT_LOW_END     : [ GAP (free RAM) ]|   ..CODE_END   : compiled (up ->)
;   TEXT_HIGH_START  : char @ cursor..   | CODE_END..DATA_PTR-1 : free / heap
;   TEXT_HIGH_END    : 0Dh sentinel      |   (symtab grows down during compile)
;     (= TEXT_MAX-1)                     | DATA_PTR..DATA_TOP   : static data
;   TEXT_MAX         : FLUSH_ROW (W B)   |   (grows down <- from CPM_TPA_TOP)
;   SCR_BUF_START    : shadow scr (W*H)  |
;   MEM_TOP          : Z80 stack (1024 B)|
;   CPM_TPA_TOP      : BDOS / top of TPA | CPM_TPA_TOP    : BDOS / TPA
;

	MODULE	EDITOR


; --- 2C3AH ---
; Enters screen editor with HL = cursor offset from TEXT_LOW_START.
; Sets up gap buffer (TEXT_LOW_END..TEXT_HIGH_START), clears mirror, runs loop.
MAIN:
	LD (SAVED_SP),SP
	PUSH HL
	LD HL,(VEC_ED_ENTRY)
	LD A,H
	OR L
	CALL NZ,MONITOR.JP_HL
	LD HL,(TEXT_LOW_START)
	DEC HL
	LD (HL),0DH
	LD HL,(TEXT_MAX)
	DEC HL
	LD (HL),0DH
	LD (TEXT_HIGH_START),HL
	LD (TEXT_HIGH_END),HL
	CALL GO_TEXT_START
	POP HL
	LD DE,(TEXT_HIGH_START)
	ADD HL,DE
	EX DE,HL
	LD HL,(TEXT_HIGH_END)
	OR A
	SBC HL,DE
	ADD HL,DE
	JR C,.do_call
	EX DE,HL
.do_call:
	CALL MOVE_RIGHT_TO
	CALL CENTER_CURSOR
	CALL CLEAR_SCREEN
	XOR A
	LD (FORCE_REDRAW),A
	LD (SCROLL_DELTA),A
	LD (STR_BUF),A
	LD H,A
	LD L,A
	LD (XOFF),HL

; --- 2C85H: Main editor loop -- redraw, read key, insert or dispatch cmd ---
LOOP:
	LD HL,LOOP
	PUSH HL
	XOR A
	LD (ADJ_MODE),A
	LD (MSG_FLAG),A
	CALL ADJUST_XOFF
	CALL SCREEN_UPD
	CALL READ_KEY
	LD A,E
	INC D
	DEC D
	JP NZ,INSERT_CHAR
	LD HL,JUMP_TBL-2		; 1-based command index
	ADD HL,DE
	ADD HL,DE
	LD E,(HL)
	INC HL
	LD D,(HL)
	EX DE,HL
	JP (HL)

; --- 2CA9H..2CFCH: Editor 42-entry jump table (1-based cmd index -> handler) ---
JUMP_TBL:
	dw	HELP			; 01h: ^J    Help
	dw	CHAR_LEFT		; 02h: ^S    Char left
	dw	CHAR_RIGHT		; 03h: ^D    Char right
	dw	WORD_LEFT		; 04h: ^A    Word left
	dw	WORD_RIGHT		; 05h: ^F    Word right
	dw	LINE_START		; 06h: ^Q^S  Start of line
	dw	LINE_END		; 07h: ^Q^D  End of line
	dw	LINE_UP			; 08h: ^E    Line up
	dw	LINE_DOWN		; 09h: ^X    Line down
	dw	TOP_SCR			; 0Ah: ^Q^E  Top of screen
	dw	BOT_SCR			; 0Bh: ^Q^X  Bottom of screen
	dw	PAGE_UP			; 0Ch: ^R    Page up
	dw	PAGE_DOWN		; 0Dh: ^C    Page down
	dw	GO_TEXT_START		; 0Eh: ^Q^R  Start of text
	dw	GO_TEXT_END		; 0Fh: ^Q^C  End of text
	dw	DEL_LEFT		; 10h: ^H    Delete char left / BS
	dw	DEL_RIGHT		; 11h: ^G    Delete char right
	dw	DEL_TO_BOL		; 12h: ^Q^H  Delete to start of line
	dw	DEL_TO_EOL		; 13h: ^Q^Y  Delete to end of line
	dw	DEL_WORD		; 14h: ^T    Delete word right
	dw	DEL_LINE		; 15h: ^Y    Delete line
	dw	NEW_LINE		; 16h: ^M    New line / RETURN
	dw	TAB			; 17h: ^I    Tab
	dw	INSERT_CR		; 18h: ^N    Insert CR / split line
	dw	TOGGLE_INS		; 19h: ^V    Toggle INSERT mode
	dw	TOGGLE_AUTO		; 1Ah: ^Z    Toggle AUTO-indent
	dw	TOGGLE_TABS		; 1Bh: ^B    Toggle TABS mode
	dw	TOGGLE_ADJ		; 1Ch: ^W    Toggle ADJUST mode
	dw	FIND			; 1Dh: ^Q^F  Find string
	dw	FIND_REPLACE		; 1Eh: ^Q^A  Find and replace
	dw	REPEAT_FIND		; 1Fh: ^L    Repeat find/replace
	dw	BLOCK_BEGIN		; 20h: ^K^B  Mark block begin
	dw	BLOCK_END		; 21h: ^K^K  Mark block end
	dw	BLOCK_DEL		; 22h: ^K^Y  Delete block
	dw	BLOCK_COPY		; 23h: ^K^C  Copy block
	dw	BLOCK_MOVE		; 24h: ^K^V  Move block
	dw	BLOCK_PRINT		; 25h: ^K^P  Print block
	dw	BLOCK_READ		; 26h: ^K^R  Read block from file
	dw	BLOCK_WRITE		; 27h: ^K^W  Write block to file
	dw	BLOCK_HIDE		; 28h: ^K^H  Hide block markers
	dw	EXIT_SAVE		; 29h: ^K^D  Exit editor and save
	dw	ABORT			; 2Ah: ^K^X  Abort editor
; Clears shadow screen buffer [SCR_BUF_START..MEM_TOP) with spaces via
; overlapping LDIR (seed byte 0 with ' ', copy byte[i] -> byte[i+1]),
; resets STATUS_MODE, and sends terminal home/clear sequence.
CLEAR_SCREEN:
	XOR A
	LD (STATUS_MODE),A
	LD HL,(MEM_TOP)
	LD DE,(SCR_BUF_START)
	SBC HL,DE			; HL = shadow screen byte size
	DEC HL				; count = size - 1 (seed byte fills first cell)
	LD B,H
	LD C,L
	LD H,D				; HL = SCR_BUF_START
	LD L,E
	INC DE				; DE = SCR_BUF_START + 1 (overlapping LDIR)
	LD (HL),' '
	LDIR
; Sends terminal clear-screen/home control sequence (CFG.CLRHOM).
CRT_CLRHOM:
	LD HL,CFG.CLRHOM
	JR CRT_SEND_STR

; Enables reverse-video / highlight attribute (CFG.REVON).
CRT_REV_ON:
	LD HL,CFG.REVON
	JR CRT_SEND_STR

; Disables reverse-video (CFG.REVOFF, or falls back to CFG.ATTROFF).
CRT_REV_OFF:
	LD HL,CFG.REVOFF
	LD A,(HL)
	OR A
	JR NZ,CRT_SEND_STR
	LD HL,CFG.ATTROFF
CRT_SEND_STR:
	JP WRITE_PASCAL_STRING

; --- 2D2BH: ^J Help -- displays editor help from PPAS.HLP ('*' topic) ---
HELP:
	LD A,'*'
	CALL MONITOR.SHOW_HELP_TOPIC
	JR C,.on_carry
	CALL PRINT_PRESS_RET
.scan_loop:
	CALL CON_IN_A
	CP 0DH
	JR NZ,.scan_loop
	JR CLEAR_SCREEN

.on_carry:
	INC A
	JP SHOW_ERROR

PRINT_PRESS_RET:
	CALL WRITE_STRINGZ
	db	'Press <RETURN>', 00H
	RET

; --- 2D55H: ^S Char left -- moves gap 1 byte left (CF=1 if at TEXT_LOW_START) ---
CHAR_LEFT:
	LD HL,(TEXT_LOW_END)
	LD DE,(TEXT_LOW_START)
	OR A
	SBC HL,DE
	ADD HL,DE
	SCF
	RET Z
	DEC HL
; Moves gap left until TEXT_LOW_END == HL, updating line/row/col state.
MOVE_LEFT_TO:
	EX DE,HL
	LD HL,(TEXT_LOW_END)
	OR A
	SBC HL,DE
	RET C
	EXX
	LD HL,(TEXT_LOW_END)
	LD DE,(TEXT_HIGH_START)
	LD BC,(COL)
.scan_loop:
	EXX
	LD A,H
	OR L
	DEC HL
	EXX
	JR Z,SAVE_GAP_L
	DEC HL
	DEC DE
	LD A,(HL)
	LD (DE),A
	CP 0DH
	JR Z,.if_match
	CP 09H
	JR Z,.if_match_2
	DEC BC
	JR .scan_loop

.if_match:
	PUSH DE
	PUSH HL
	CALL CALC_COL
	LD HL,(LINE_NUM)
	DEC HL
	LD (LINE_NUM),HL
	LD HL,ROW
	DEC (HL)
	JR NZ,.alt_branch
	INC (HL)
	LD (TOP_PTR),DE
	LD A,0FFH
	LD (FORCE_REDRAW),A
	LD HL,SCROLL_DELTA
	INC (HL)
	JP PO,.alt_branch
	DEC (HL)
.alt_branch:
	POP HL
	POP DE
	JR .scan_loop

.if_match_2:
	PUSH DE
	CALL CALC_COL
	POP DE
	JR .scan_loop

SAVE_GAP_L:
	LD (TEXT_LOW_END),HL
	LD (TEXT_HIGH_START),DE
	LD (COL),BC
	RET

; --- 2DC8H: ^D Char right -- moves gap 1 byte right (CF=1 if at TEXT_HIGH_END) ---
CHAR_RIGHT:
	LD HL,(TEXT_HIGH_START)
	LD DE,(TEXT_HIGH_END)
	OR A
	SBC HL,DE
	ADD HL,DE
	SCF
	RET Z
	INC HL
; Moves gap right until TEXT_HIGH_START == HL, updating line/row/col state.
MOVE_RIGHT_TO:
	LD DE,(TEXT_HIGH_START)
	OR A
	SBC HL,DE
	RET C
	EXX
	LD HL,(TEXT_HIGH_START)
	LD DE,(TEXT_LOW_END)
	LD BC,(COL)
.scan_loop:
	EXX
	LD A,H
	OR L
	DEC HL
	EXX
	JR Z,SAVE_GAP_R
	LD A,(HL)
	LD (DE),A
	INC HL
	INC DE
	CP 0DH
	JR Z,.if_match
	CP 09H
	JR NZ,.alt_branch
	LD A,C
	OR 07H
	LD C,A
.alt_branch:
	INC BC
	JR .scan_loop

.if_match:
	PUSH HL
	LD HL,(LINE_NUM)
	INC HL
	LD (LINE_NUM),HL
	LD HL,ROW
	INC (HL)
	LD A,(CFG.SCREEN_HEIGHT)
	CP (HL)
	JR NZ,.alt_branch_2
	DEC (HL)
	LD HL,(TOP_PTR)
	CALL NEXT_LINE
	LD (TOP_PTR),HL
	LD A,0FFH
	LD (FORCE_REDRAW),A
	LD HL,SCROLL_DELTA
	DEC (HL)
	JP PO,.alt_branch_2
	INC (HL)
.alt_branch_2:
	LD BC,0000H
	POP HL
	JR .scan_loop

SAVE_GAP_R:
	LD (TEXT_HIGH_START),HL
	LD (TEXT_LOW_END),DE
	LD (COL),BC
	RET

; --- 2E3FH: ^A Word left -- skips whitespace then non-whitespace left ---
WORD_LEFT:
	LD HL,(TEXT_LOW_END)
	DEC HL
	LD A,(HL)
	CP 0DH
	JP Z,CHAR_LEFT
.scan_loop:
	LD HL,(TEXT_LOW_END)
	DEC HL
	LD A,(HL)
	CP '!'
	JR NC,.scan_loop_2
	CP 0DH
	RET Z
	CALL CHAR_LEFT
	JR .scan_loop

.scan_loop_2:
	LD HL,(TEXT_LOW_END)
	DEC HL
	LD A,(HL)
	CP '!'
	RET C
	CALL CHAR_LEFT
	JR .scan_loop_2

; --- 2E67H: ^F Word right -- skips non-whitespace then whitespace right ---
WORD_RIGHT:
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	CP 0DH
	JP Z,CHAR_RIGHT
.scan_loop:
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	CP '!'
	JR C,.scan_loop_2
	CALL CHAR_RIGHT
	JR .scan_loop

.scan_loop_2:
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	CP '!'
	RET NC
	CP 0DH
	RET Z
	CALL CHAR_RIGHT
	JR .scan_loop_2

; --- 2E8CH: ^R Page up -- moves up (SCREEN_HEIGHT - 2) lines, keeps col ---
PAGE_UP:
	LD A,(CFG.SCREEN_HEIGHT)
	SUB 02H
	CALL UP_N_LINES
CLEAR_SCROLL_FLAG:
	XOR A
	LD (FORCE_REDRAW),A
	RET

; --- 2E99H: ^Q^E Top of screen -- moves cursor to row 1 ---
TOP_SCR:
	LD A,(ROW)
	DEC A
	JR NZ,UP_N_LINES
	RET

; --- 2EA0H: ^Q^S Start of line -- moves cursor to column 0 ---
LINE_START:
	XOR A
	LD D,A
	LD E,A
	JR UP_N_TO_COL

; --- 2EA5H: ^E Line up -- moves 1 line up preserving target column ---
LINE_UP:
	LD A,01H
UP_N_LINES:
	LD DE,(COL)
UP_N_TO_COL:
	LD HL,(TEXT_LOW_END)
	LD B,A
.scan_loop:
	PUSH BC
	CALL FIND_LINE_START
	POP BC
	LD A,B
	OR A
	JR Z,.if_match_2
	PUSH BC
	LD BC,(TEXT_LOW_START)
	SBC HL,BC
	ADD HL,BC
	POP BC
	JR Z,.if_match
	DEC B
	DEC HL
	JR .scan_loop

.if_match:
	LD DE,0000H
.if_match_2:
	PUSH DE
	CALL MOVE_LEFT_TO
	POP DE
	JR ADVANCE_TO_COL

; --- 2ED1H: ^C Page down -- moves down (SCREEN_HEIGHT - 2) lines, keeps col ---
PAGE_DOWN:
	LD A,(CFG.SCREEN_HEIGHT)
	SUB 02H
	CALL DOWN_N_LINES
	JR CLEAR_SCROLL_FLAG

; --- 2EDBH: ^Q^X Bottom of screen -- moves cursor to last screen row ---
BOT_SCR:
	LD A,(CFG.SCREEN_HEIGHT)
	LD HL,ROW
	SUB (HL)
	DEC A
	JR NZ,DOWN_N_LINES
	RET

; --- 2EE6H: ^Q^D End of line -- moves cursor past last char on line ---
LINE_END:
	LD DE,0FFFFH
	JR ADVANCE_TO_COL

; --- 2EEBH: ^X Line down -- moves 1 line down preserving target column ---
LINE_DOWN:
	LD A,01H
DOWN_N_LINES:
	LD DE,(COL)
	LD HL,(TEXT_HIGH_START)
	LD B,A
.next_item:
	PUSH BC
	CALL NEXT_LINE
	LD BC,(TEXT_HIGH_END)
	OR A
	SBC HL,BC
	ADD HL,BC
	POP BC
	JR NC,.no_carry
	DJNZ .next_item
	JR .cont

.no_carry:
	LD HL,(TEXT_HIGH_END)
	LD DE,0FFFFH
.cont:
	PUSH DE
	CALL MOVE_RIGHT_TO
	POP DE
ADVANCE_TO_COL:
	LD HL,(COL)
	OR A
	SBC HL,DE
	RET NC
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	CP 0DH
	RET Z
	PUSH DE
	CALL CHAR_RIGHT
	POP DE
	JR ADVANCE_TO_COL

; --- 2F28H: ^Q^R Start of text -- slides [TEXT_LOW_START..TEXT_LOW_END) right via LDDR ---
GO_TEXT_START:
	LD HL,(TEXT_LOW_END)
	LD DE,(TEXT_LOW_START)
	OR A
	SBC HL,DE
	LD B,H
	LD C,L
	ADD HL,DE
	LD DE,(TEXT_HIGH_START)
	JR Z,.do_call
	DEC HL
	DEC DE
	LDDR
	INC HL
	INC DE
.do_call:
	CALL SAVE_GAP_L
	LD (TOP_PTR),HL
	LD A,01H
	LD (ROW),A
	LD HL,0001H
	LD (LINE_NUM),HL
	RET

; --- 2F53H: ^Q^C End of text -- slides [TEXT_HIGH_START..TEXT_HIGH_END) left via LDIR, recounts lines ---
GO_TEXT_END:
	LD HL,(TEXT_HIGH_END)
	LD DE,(TEXT_HIGH_START)
	OR A
	SBC HL,DE
	LD B,H
	LD C,L
	LD HL,(TEXT_LOW_END)
	EX DE,HL
	JR Z,.if_match
	LDIR
.if_match:
	EX DE,HL
	PUSH DE
	CALL CALC_COL
	POP DE
	EX DE,HL
	CALL SAVE_GAP_R
	LD A,01H
	LD (ROW),A
	CALL PAGE_UP
	CALL PAGE_DOWN
	CALL LINE_DOWN
	XOR A
	LD (SCROLL_DELTA),A
RECOUNT_LINE:
	LD HL,(TEXT_LOW_END)
	LD DE,(TEXT_LOW_START)
	OR A
	SBC HL,DE
	LD B,H
	LD C,L
	EX DE,HL
	LD DE,0001H
	JR Z,.if_match
	LD A,0DH
.scan_loop:
	CPIR
	JR NZ,.if_match
	INC DE
	JP PE,.scan_loop
.if_match:
	LD (LINE_NUM),DE
	RET

; --- 2FA4H..2FB4H: ^V/^Z/^B Mode toggles (complement INSERT/AUTO/TABS flags) ---
TOGGLE_INS:
	LD HL,CUR_INS_MODE
TOGGLE_FLAG:
	LD A,(HL)
	CPL
	LD (HL),A
	RET

; --- 2FABH ---
TOGGLE_AUTO:
	LD HL,CUR_AUTO_MODE
	JR TOGGLE_FLAG

; --- 2FB0H ---
TOGGLE_TABS:
	LD HL,CUR_TABS_MODE
	JR TOGGLE_FLAG

; --- 2FB5H: ^I Tab -- advances to next 8-col stop (or inserts spaces/TAB in INS mode) ---
TAB:
	LD A,(CUR_INS_MODE)
	OR A
	JR NZ,.alt_branch
.scan_loop:
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	CP 0DH
	JR Z,.alt_branch
	CALL CHAR_RIGHT
	LD A,(COL)
	AND 07H
	JR NZ,.scan_loop
	RET

.alt_branch:
	LD A,(CUR_TABS_MODE)
	OR A
	LD A,09H
	JP NZ,INSERT_CHAR
.scan_loop_2:
	CALL ALLOC_1_BYTE
	LD (HL),20H
	CALL CHAR_RIGHT
	LD A,(COL)
	AND 07H
	JR NZ,.scan_loop_2
	RET

; --- 2FE7H: ^M New line -- inserts CR (+ auto-indent) or moves to next line ---
NEW_LINE:
	LD A,(CUR_INS_MODE)
	OR A
	JR NZ,.alt_branch
	CALL LINE_END
	JP CHAR_RIGHT

.alt_branch:
	LD A,0DH
	CALL INSERT_CHAR
	LD A,(CUR_AUTO_MODE)
	OR A
	RET Z
	LD HL,(TEXT_LOW_END)
	DEC HL
	CALL FIND_LINE_START
	EX DE,HL
.scan_loop:
	LD A,(DE)
	INC DE
	CP ' '
	JR Z,.do_call
	CP 09H
	RET NZ
.do_call:
	CALL ALLOC_1_BYTE
	LD (HL),A
	PUSH DE
	CALL CHAR_RIGHT
	POP DE
	JR .scan_loop

; --- 3019H: Inserts char A (or overwrites in overwrite mode if not CR/marker) ---
INSERT_CHAR:
	LD B,A
	CALL MARK_DIRTY
	LD A,(CUR_INS_MODE)
	OR A
	JR NZ,.alt_branch
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	CP 0DH
	JR Z,.alt_branch
	LD A,B
	CP 1EH
	JR Z,.alt_branch
	CP 1FH
	JR NZ,.alt_branch_2
.alt_branch:
	LD A,B
	CALL ALLOC_1_BYTE
.alt_branch_2:
	LD (HL),A
	CP 0DH
	JR NZ,.chk_next
	LD A,(CFG.SCREEN_HEIGHT)
	DEC A
	LD HL,ROW
	CP (HL)
	JR NZ,.alt_branch_3
	LD D,01H
	CALL SCROLL_DEL_LINE
	LD HL,(COL)
	LD A,H
	OR L
	JR NZ,.do_call_2
	LD A,(ROW)
	LD D,A
	DEC D
	JR .do_call

.alt_branch_3:
	LD D,(HL)
	LD HL,(COL)
	LD A,H
	OR L
	JR Z,.do_call
	INC D
.do_call:
	CALL SCROLL_INS_LINE
.do_call_2:
	CALL CHAR_RIGHT
	XOR A
	LD (SCROLL_DELTA),A
	RET

.chk_next:
	CP 09H
	JR Z,.if_match
	CALL DRAW_CHAR_AT_CUR
.if_match:
	JP CHAR_RIGHT

; Allocates 1 byte from gap (shrinks TEXT_HIGH_START by 1); sets TEXT_DIRTY.
ALLOC_1_BYTE:
	LD BC,0001H
; Reserves BC bytes at top of gap (TEXT_HIGH_START -= BC; shows Error 03 if full).
ALLOC_GAP:
	LD HL,TEXT_DIRTY
	LD (HL),0FFH
	LD HL,(TEXT_HIGH_START)
	OR A
	SBC HL,BC
	JR C,.on_carry
	PUSH DE
	LD DE,(TEXT_LOW_END)
	SBC HL,DE
	ADD HL,DE
	POP DE
	JR C,.on_carry
	JR Z,.on_carry
	LD (TEXT_HIGH_START),HL
	RET

.on_carry:
	LD A,03H
	JP SHOW_ERROR

; --- 309EH: ^N Insert CR -- splits line at cursor without moving cursor ---
INSERT_CR:
	CALL CUR_LINE_START
	EX DE,HL
	LD A,(CUR_AUTO_MODE)
	OR A
	JR Z,.scan_loop_2
.scan_loop:
	LD HL,(TEXT_LOW_END)
	OR A
	SBC HL,DE
	JR Z,.scan_loop_2
	LD A,(DE)
	INC DE
	CP ' '
	JR Z,.scan_loop
	CP 09H
	JR Z,.scan_loop
	DEC DE
.scan_loop_2:
	CALL ALLOC_1_BYTE
	DEC DE
	LD A,(DE)
	LD (HL),A
	CP 0DH
	JR NZ,.scan_loop_2
	LD A,(ROW)
	LD D,A
	LD HL,(COL)
	LD A,H
	OR L
	JR Z,.do_call
	INC D
	LD A,(CFG.SCREEN_HEIGHT)
	CP D
	JR Z,.if_match
.do_call:
	CALL SCROLL_INS_LINE
.if_match:
	OR A
	RET

; --- 30DCH: ^H Delete char left -- moves left and deletes char at cursor ---
DEL_LEFT:
	CALL CHAR_LEFT
	RET C
	LD A,' '
	CALL DRAW_CHAR_AT_CUR

; --- 30E5H: ^G Delete char right -- removes char at TEXT_HIGH_START, scrolls if CR ---
DEL_RIGHT:
	LD HL,(TEXT_HIGH_START)
	LD DE,(TEXT_HIGH_END)
	OR A
	SBC HL,DE
	ADD HL,DE
	RET Z
	CALL DEL_GAP_CHAR
	CP 0DH
	RET NZ
	LD A,(SCROLL_DELTA)
	OR A
	JR Z,.if_match
	XOR A
	LD (SCROLL_DELTA),A
	RET

.if_match:
	LD A,(ROW)
	LD D,A
	LD HL,(COL)
	LD A,H
	OR L
	JR Z,.if_match_2
	INC D
	LD A,(CFG.SCREEN_HEIGHT)
	CP D
	RET Z
.if_match_2:
	JP SCROLL_DEL_LINE

; Removes 1 byte at TEXT_HIGH_START (returns char in A) and marks buffer dirty.
DEL_GAP_CHAR:
	LD HL,TEXT_DIRTY
	LD (HL),0FFH
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	INC HL
	LD (TEXT_HIGH_START),HL
	RET

; --- 3124H: ^Q^H Delete to start of line -- deletes backward until CR ---
DEL_TO_BOL:
	LD HL,(TEXT_LOW_END)
	DEC HL
	LD A,(HL)
	CP 0DH
	RET Z
	CALL CHAR_LEFT
	CALL DEL_GAP_CHAR
	JR DEL_TO_BOL

; --- 3134H: ^Q^Y Delete to end of line -- deletes forward until CR ---
DEL_TO_EOL:
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	CP 0DH
	RET Z
	CALL DEL_GAP_CHAR
	JR DEL_TO_EOL

; --- 3140H: ^T Delete word right -- deletes non-whitespace then whitespace ---
DEL_WORD:
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	CP 0DH
	JP Z,DEL_RIGHT
.scan_loop:
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	CP '!'
	JR C,.scan_loop_2
	CALL DEL_RIGHT
	JR .scan_loop

.scan_loop_2:
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	CP '!'
	RET NC
	CP 0DH
	RET Z
	CALL DEL_RIGHT
	JR .scan_loop_2

; --- 3165H: ^Y Delete line -- deletes entire current line including CR ---
DEL_LINE:
	CALL LINE_START
	CALL DEL_TO_EOL
	JP DEL_RIGHT

; --- 316EH: ^Q^F Find string -- prompts for search string + options (G/N/U/W) ---
FIND:
	XOR A
	JR FIND_PROMPT

; --- 3171H: ^Q^A Find and replace -- sets FIND_FLAGS bit 0 and prompts ---
FIND_REPLACE:
	LD A,01H
FIND_PROMPT:
	LD (FIND_FLAGS),A
	LD A,0BH
	LD DE,STR_BUF
	CALL PROMPT_COPY32
	LD A,(STR_BUF)
	OR A
	JP Z,LOOP
	LD A,(FIND_FLAGS)
	BIT 0,A
	JR Z,.if_match
	LD A,0CH
	LD DE,REPL_BUF
	CALL PROMPT_COPY32
.if_match:
	LD A,0DH
	LD C,04H
	CALL PROMPT_INPUT
	LD HL,LINE_BUF
.scan_loop:
	INC HL
	LD A,(HL)
	OR A
	JR Z,.if_match_3
	CALL TOUPPER
	CP 'G'
	LD C,02H
	JR Z,.if_match_2
	CP 'N'
	LD C,04H
	JR Z,.if_match_2
	CP 'U'
	LD C,08H
	JR Z,.if_match_2
	CP 'W'
	JR NZ,.scan_loop
	LD C,10H
.if_match_2:
	LD A,(FIND_FLAGS)
	OR C
	LD (FIND_FLAGS),A
	JR .scan_loop

.if_match_3:
	LD A,(FIND_FLAGS)
	BIT 3,A
	JR Z,REPEAT_FIND
	LD HL,STR_BUF
	LD B,(HL)
	INC B
	DEC B
	JR Z,REPEAT_FIND
.next_item:
	INC HL
	LD A,(HL)
	CALL TOUPPER
	LD (HL),A
	DJNZ .next_item

; --- 31DEH: ^L Repeat find/replace (FIND_FLAGS: b0=repl, b1=global, b2=no-ask, b3=nocase, b4=word) ---
REPEAT_FIND:
	CALL .cont
	RET C
	LD A,(FIND_FLAGS)
	BIT 0,A
	JR Z,.if_match
	BIT 2,A
	JR Z,.do_call
	CALL .cont_3
	LD A,(FIND_FLAGS)
	BIT 1,A
	JR NZ,REPEAT_FIND
.if_match:
	JP CENTER_CURSOR

.do_call:
	CALL CENTER_CURSOR
	XOR A
	LD (LINE_BUF),A
	LD A,0EH
	LD (MSG_FLAG),A
	CALL REDRAW_RESET
.scan_loop:
	CALL KEYPRESS
	LD A,H
	OR L
	JR NZ,.do_call_2
	CALL REDRAW_STEP
	LD A,(REDRAW_ROW)
	LD HL,CFG.SCREEN_HEIGHT
	CP (HL)
	JR NZ,.scan_loop
	CALL PROMPT_CURSOR_POS
	PUSH DE
	CALL SCREEN_UPD
	POP HL
.scan_loop_2:
	CALL CRT_GOTOXY
	EX DE,HL
	LD BC,(REPLACE_DELAY)
.scan_loop_3:
	PUSH BC
	PUSH DE
	PUSH HL
	CALL KEYPRESS
	LD A,H
	OR L
	POP HL
	POP DE
	POP BC
	JR NZ,.do_call_2
	DEC BC
	LD A,B
	OR C
	JR NZ,.scan_loop_3
	JR .scan_loop_2

.do_call_2:
	CALL CON_IN_A
	CALL TOUPPER
	LD H,A
	CP 'Y'
	JR NZ,.chk_next
	PUSH HL
	CALL .cont_3
	POP HL
	LD A,4EH
.chk_next:
	CP 'N'
	RET NZ
	LD A,(FIND_FLAGS)
	BIT 1,A
	RET Z
	LD L,01H
	LD (LINE_BUF),HL
	CALL REDRAW_RESET
	JP REPEAT_FIND

.cont:
	LD A,(STR_BUF)
	OR A
	SCF
	RET Z
	LD HL,(TEXT_HIGH_END)
	LD DE,(TEXT_HIGH_START)
	PUSH DE
	OR A
	SBC HL,DE
	LD E,A
	LD D,00H
	SBC HL,DE
	LD B,H
	LD C,L
	POP HL
	RET C
	LD DE,(TEXT_LOW_END)
	DEC DE
	LD A,(DE)
	DEC HL
	LD (HL),A
	INC HL
.scan_loop_4:
	PUSH HL
	PUSH BC
	LD DE,STR_BUF
	LD A,(DE)
	LD B,A
	LD A,(FIND_FLAGS)
	BIT 3,A
	JR NZ,.alt_branch
.next_item:
	INC DE
	LD A,(DE)
	CP (HL)
	JR NZ,.alt_branch_2
	INC HL
	DJNZ .next_item
	JR .cont_2

.alt_branch:
	EX DE,HL
.next_item_2:
	LD A,(DE)
	CP 'a'
	JR C,.on_carry
	CP 'z'+1
	JR NC,.on_carry
	SUB 20H
.on_carry:
	INC HL
	CP (HL)
	JR NZ,.alt_branch_2
	INC DE
	DJNZ .next_item_2
	EX DE,HL
.cont_2:
	LD D,H
	LD E,L
	POP BC
	POP HL
	LD A,(FIND_FLAGS)
	BIT 4,A
	JR Z,.if_match_2
	DEC HL
	LD A,(HL)
	INC HL
	CALL .chk_next_2
	JR NC,.no_carry
	LD A,(DE)
	CALL .chk_next_2
	JR NC,.no_carry
.if_match_2:
	LD H,D
	LD L,E
	CALL MOVE_RIGHT_TO
	OR A
	RET

.alt_branch_2:
	POP BC
	POP HL
.no_carry:
	LD A,B
	OR C
	SCF
	RET Z
	INC HL
	DEC BC
	JR .scan_loop_4

.chk_next_2:
	CP '0'
	RET C
	CP '9'+1
	CCF
	RET NC
	CALL TOUPPER
	CP 'A'
	RET C
	CP 'Z'+1
	CCF
	RET

.cont_3:
	LD A,(STR_BUF)
	OR A
	JR Z,.if_match_3
.scan_loop_5:
	PUSH AF
	CALL CHAR_LEFT
	CALL DEL_GAP_CHAR
	POP AF
	DEC A
	JR NZ,.scan_loop_5
.if_match_3:
	LD HL,REPL_BUF
	LD A,(HL)
	OR A
	RET Z
.scan_loop_6:
	INC HL
	PUSH AF
	PUSH HL
	LD A,(HL)
	CALL ALLOC_1_BYTE
	LD (HL),A
	CALL CHAR_RIGHT
	POP HL
	POP AF
	DEC A
	JR NZ,.scan_loop_6
	RET

PROMPT_COPY32:
	PUSH DE
	CALL PROMPT_31
	POP DE
	LD HL,LINE_BUF
	LD BC,0020H
	LDIR
	RET

; --- 3326H: ^K^B Mark block begin (inserts 1EH marker at cursor) ---
BLOCK_BEGIN:
	LD A,1EH
	JR SET_BLOCK_MARK

; --- 332AH: ^K^K Mark block end (inserts 1FH marker at cursor) ---
BLOCK_END:
	LD A,1FH
; Removes any existing marker A in buffer and inserts marker A at cursor.
SET_BLOCK_MARK:
	PUSH AF
	CALL REMOVE_MARK
	POP AF
	CALL ALLOC_1_BYTE
	LD (HL),A
	RET

; --- 3336H: ^K^V Move block -- copies marked block to cursor then deletes original ---
BLOCK_MOVE:
	CALL BLOCK_COPY

; --- 3339H: ^K^Y Delete block -- removes [BLK_START..BLK_END] and updates row/col ---
BLOCK_DEL:
	CALL FIND_BLOCK
	DEC DE
	JR NC,.no_carry
	EX DE,HL
	PUSH HL
	LD HL,(TEXT_LOW_END)
	OR A
	SBC HL,DE
	LD B,H
	LD C,L
	POP HL
	EX DE,HL
	JR Z,.if_match
	LDIR
.if_match:
	LD (TEXT_LOW_END),DE
	CALL CUR_COL
	LD (COL),BC
	LD HL,ROW
	LD A,(HL)
	LD (HL),01H
	EX DE,HL
.next_item:
	DEC A
	JR Z,.if_match_2
	LD DE,(TEXT_LOW_START)
	OR A
	SBC HL,DE
	ADD HL,DE
	JR Z,.if_match_2
	PUSH AF
	DEC HL
	CALL FIND_LINE_START
	LD A,(ROW)
	INC A
	LD (ROW),A
	POP AF
	JR .next_item

.if_match_2:
	LD (TOP_PTR),HL
	CALL RECOUNT_LINE
	JR MARK_DIRTY

.no_carry:
	EX DE,HL
	PUSH DE
	LD DE,(TEXT_HIGH_START)
	OR A
	SBC HL,DE
	LD B,H
	LD C,L
	ADD HL,DE
	POP DE
	JR Z,.if_match_3
	DEC HL
	DEC DE
	LDDR
	INC DE
.if_match_3:
	LD (TEXT_HIGH_START),DE
MARK_DIRTY:
	LD A,0FFH
	LD (TEXT_DIRTY),A
	RET

; --- 33A3H: ^K^C Copy block -- allocates gap space and copies block via LDIR ---
BLOCK_COPY:
	CALL FIND_BLOCK
	DEC HL
	OR A
	SBC HL,DE
	LD B,H
	LD C,L
	CALL ALLOC_GAP
	EX DE,HL
	LDIR
	RET

; --- 33B3H: ^K^P Print block -- sends marked block to LST: expanding TABs (8 cols) ---
BLOCK_PRINT:
	CALL FIND_BLOCK
	DEC HL
	LD B,00H
.scan_loop:
	OR A
	SBC HL,DE
	ADD HL,DE
	RET Z
	LD A,(DE)
	CP 09H
	JR NZ,.do_call
.scan_loop_2:
	LD A,' '
	CALL .cont_2
	INC B
	LD A,B
	AND 07H
	JR NZ,.scan_loop_2
	JR .cont

.do_call:
	CALL .cont_2
	INC B
	LD A,(DE)
	CP 0DH
	JR NZ,.cont
	LD A,0AH
	CALL .cont_2
	LD B,00H
.cont:
	INC DE
	JR .scan_loop

.cont_2:
	PUSH BC
	PUSH DE
	PUSH HL
	LD L,A
	LD H,00H
	PUSH HL
	CALL JP_LISTOUT
	POP HL
	POP DE
	POP BC
	RET

; --- 33F1H: ^K^R Read block -- reads file into gap via READ_TEXT_FILE, shifts right ---
BLOCK_READ:
	LD A,09H
	CALL PROMPT_FNAME
	LD HL,(TEXT_LOW_END)
	LD DE,(TEXT_HIGH_START)
	CALL MONITOR.READ_TEXT_FILE
	JR C,.on_carry
	LD DE,(TEXT_LOW_END)
	OR A
	SBC HL,DE
	LD B,H
	LD C,L
	ADD HL,DE
	LD DE,(TEXT_HIGH_START)
	DEC HL
	DEC DE
	LDDR
	INC DE
	LD (TEXT_HIGH_START),DE
	JP MARK_DIRTY

.on_carry:
	ADD A,05H
	JP SHOW_ERROR

; --- 3421H: ^K^W Write block -- writes marked [BLK_START..BLK_END] to disk file ---
BLOCK_WRITE:
	CALL FIND_BLOCK
	DEC HL
	PUSH DE
	PUSH HL
	LD A,0AH
	CALL PROMPT_FNAME
	POP DE
	POP HL
	CALL MONITOR.WRITE_TEXT_FILE
	RET NC
	ADD A,07H
	JP SHOW_ERROR

PROMPT_FNAME:
	CALL PROMPT_31
	LD DE,LINE_BUF_TEXT
	LD A,(DE)
	OR A
	JP Z,LOOP
	CALL MONITOR.SET_EXT_PAS
	LD A,(DE)
	OR A
	RET Z
	LD A,07H
	JP SHOW_ERROR

; --- 344DH: ^K^H Hide block -- removes both 1EH (begin) and 1FH (end) markers ---
BLOCK_HIDE:
	LD A,1EH
	CALL REMOVE_MARK
	LD A,1FH
; Searches both gap halves for marker byte A and closes the 1-byte hole.
REMOVE_MARK:
	LD HL,(TEXT_LOW_END)
	LD DE,(TEXT_LOW_START)
	OR A
	SBC HL,DE
	JR Z,.if_match
	LD B,H
	LD C,L
	EX DE,HL
	CPIR
	JR NZ,.if_match
	EX DE,HL
	LD HL,(TEXT_LOW_END)
	DEC HL
	LD (TEXT_LOW_END),HL
	LD HL,(TOP_PTR)
	OR A
	SBC HL,DE
	JR C,.on_carry
	ADD HL,DE
	DEC HL
	LD (TOP_PTR),HL
.on_carry:
	LD A,B
	OR C
	JR Z,.do_call
	LD H,D
	LD L,E
	DEC DE
	LDIR
.do_call:
	CALL CUR_COL
	LD (COL),BC
	RET

.if_match:
	LD HL,(TEXT_HIGH_END)
	LD DE,(TEXT_HIGH_START)
	OR A
	SBC HL,DE
	RET Z
	LD B,H
	LD C,L
	EX DE,HL
	CPIR
	RET NZ
	LD DE,(TEXT_HIGH_START)
	INC DE
	LD (TEXT_HIGH_START),DE
	OR A
	SBC HL,DE
	RET Z
	LD B,H
	LD C,L
	ADD HL,DE
	DEC HL
	LD D,H
	LD E,L
	DEC HL
	LDDR
	RET

; Locates block markers; returns DE=start, HL=end, CF=1 if invalid.
FIND_BLOCK:
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	CP 1FH
	JR NZ,.do_call
	CALL CHAR_RIGHT
.do_call:
	CALL .cont
	JR NZ,.alt_branch
	LD HL,(BLK_END)
	LD DE,(TEXT_LOW_END)
	SCF
	SBC HL,DE
	LD HL,(BLK_START)
	JR C,.on_carry
	LD DE,(TEXT_HIGH_START)
	SBC HL,DE
	ADD HL,DE
	JR NC,.on_carry
	DEC HL
	CALL MOVE_LEFT_TO
	LD HL,(TEXT_HIGH_START)
	INC HL
	OR A
.on_carry:
	EX DE,HL
	LD HL,(BLK_END)
	RET

.alt_branch:
	LD A,04H
	JP SHOW_ERROR

.cont:
	LD HL,(TEXT_LOW_END)
	LD DE,(TEXT_LOW_START)
	LD A,1EH
	CALL .cont_2
	RET Z
	LD HL,(TEXT_HIGH_END)
	LD DE,(TEXT_HIGH_START)
.cont_2:
	OR A
	SBC HL,DE
	LD B,H
	LD C,L
	EX DE,HL
.scan_loop:
	LD E,A
	LD A,B
	OR C
	LD A,E
	JR Z,.if_match_2
	CPIR
	RET NZ
	CP 1FH
	JR Z,.if_match
	LD (BLK_START),HL
	LD A,1FH
	JR .scan_loop

.if_match:
	LD (BLK_END),HL
	RET

.if_match_2:
	OR A
	RET

; --- 3524H: ^W Adjust mode -- interactive block/line indent shift (^S/^D, ^E/^X) ---
TOGGLE_ADJ:
	CALL LINE_START
	XOR A
	LD (ADJ_SHIFT),A
	LD (ADJ_DIR),A
	DEC A
	LD (ADJ_MODE),A
.scan_loop:
	CALL SCREEN_UPD
	CALL READ_KEY
	INC D
	DEC D
	JR NZ,.scan_loop
	LD A,E
	CP 02H
	JR NZ,.chk_next
	CALL .cont_2
	JR C,.scan_loop
	LD HL,ADJ_SHIFT
	DEC (HL)
	JR .scan_loop

.chk_next:
	CP 03H
	JR NZ,.chk_next_2
	CALL .cont_3
	LD HL,ADJ_SHIFT
	INC (HL)
	JR .scan_loop

.chk_next_2:
	CP 08H
	JR Z,.if_match
	CP 09H
	JR NZ,.chk_next_4
.if_match:
	LD HL,ADJ_DIR
	INC (HL)
	DEC (HL)
	JR NZ,.chk_next_3
	LD (HL),A
.chk_next_3:
	CP (HL)
	JR NZ,.scan_loop
	CP 08H
	JR NZ,.do_call
	CALL CHAR_LEFT
	JR C,.scan_loop
	CALL LINE_START
	JR .cont

.do_call:
	CALL LINE_END
	CALL CHAR_RIGHT
	JR NC,.cont
	CALL LINE_START
	JR .scan_loop

.cont:
	LD A,(ADJ_SHIFT)
	OR A
	JR Z,.scan_loop
	LD B,A
	JP P,.scan_loop_3
.scan_loop_2:
	PUSH BC
	CALL .cont_2
	POP BC
	INC B
	JR NZ,.scan_loop_2
	JR .scan_loop

.scan_loop_3:
	PUSH BC
	CALL .cont_3
	POP BC
	DJNZ .scan_loop_3
	JR .scan_loop

.chk_next_4:
	CP 1CH
	JR NZ,.scan_loop
	RET

.cont_2:
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	CP ' '
	SCF
	RET NZ
	INC HL
	LD (TEXT_HIGH_START),HL
	XOR A
	RET

.cont_3:
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
	CP 0DH
	RET Z
	CALL ALLOC_1_BYTE
	LD (HL),20H
	RET

; --- 35C4H: ^K^X Abort editor -- clears INC_FLAG and exits without saving ---
ABORT:
	XOR A
	LD (INC_FLAG),A

; --- 35C8H: ^K^D Exit editor -- hides block, closes gap, saves ERR_OFFSET ---
EXIT_SAVE:
	CALL BLOCK_HIDE
	LD HL,(TEXT_LOW_END)
	LD DE,(TEXT_LOW_START)
	OR A
	SBC HL,DE
	LD (ERR_OFFSET),HL
	CALL GO_TEXT_END
	CALL CRT_CLRHOM
	LD HL,(VEC_ED_EXIT)
	LD A,H
	OR L
	CALL NZ,MONITOR.JP_HL
	LD SP,(SAVED_SP)
	RET

; Prompts on status row 0 with message A (max 31 chars in LINE_BUF); returns on CR.
PROMPT_31:
	LD C,1FH
PROMPT_INPUT:
	LD (MSG_FLAG),A
	LD HL,LINE_BUF
	LD B,00H
.scan_loop:
	LD A,B
	LD (LINE_BUF),A
	PUSH HL
	PUSH BC
	CALL PROMPT_CURSOR_POS
	CALL READ_KEY
	POP BC
	POP HL
	INC D
	DEC D
	JR NZ,.alt_branch
	LD A,E
	CP 16H
	JR Z,.if_match_2
	CP 10H
	JR Z,.if_match
	CP 17H
	JR NZ,.scan_loop
	LD E,09H
.alt_branch:
	LD A,B
	CP C
	JR Z,.scan_loop
	INC B
	INC HL
	LD (HL),E
	JR .scan_loop

.if_match:
	INC B
	DEC B
	JR Z,.scan_loop
	DEC B
	DEC HL
	JR .scan_loop

.if_match_2:
	LD DE,0000H
	INC HL
	LD (HL),E
	JP CRT_GOTOXY

; Displays error message MSG_FLAG=A on row 0 and waits for CR -> LOOP.
SHOW_ERROR:
	LD (MSG_FLAG),A
.scan_loop:
	CALL PROMPT_CURSOR_POS
	CALL READ_KEY
	INC D
	DEC D
	JR NZ,.scan_loop
	LD A,E
	CP 16H
	JR NZ,.scan_loop
	JP LOOP

; Finds start of line containing TEXT_LOW_END (or HL) via backward CPDR for CR.
CUR_LINE_START:
	LD HL,(TEXT_LOW_END)
FIND_LINE_START:
	DEC HL
	LD A,0DH
	LD BC,0FFFFH
	CPDR
	INC HL
	INC HL
	RET

; Computes 0-based visual column BC (expanding TABs to 8-col stops) for TEXT_LOW_END (or HL).
CUR_COL:
	LD HL,(TEXT_LOW_END)
CALC_COL:
	LD A,(HL)
	PUSH AF
	LD (HL),0DH
	CALL FIND_LINE_START
	LD D,H
	LD E,L
	LD BC,0000H
.scan_loop:
	LD A,(HL)
	INC HL
	CP 0DH
	JR Z,.if_match
	INC BC
	CP 09H
	JR NZ,.scan_loop
	LD A,C
	ADD A,07H
	JR NC,.no_carry
	INC B
.no_carry:
	AND 0F8H
	LD C,A
	JR .scan_loop

.if_match:
	DEC HL
	POP AF
	LD (HL),A
	RET

; Advances HL past the next CR (0DH) via CPIR.
NEXT_LINE:
	LD BC,0FFFFH
	LD A,0DH
	CPIR
	RET

; Vertically centers cursor near middle of screen on editor entry/find.
CENTER_CURSOR:
	LD A,(CFG.SCREEN_HEIGHT)
	SRL A
	DEC A
	LD HL,(TEXT_HIGH_START)
	PUSH HL
.scan_loop:
	PUSH AF
	CALL LINE_DOWN
	POP AF
	DEC A
	JR NZ,.scan_loop
	POP DE
	LD HL,(TEXT_HIGH_START)
	OR A
	SBC HL,DE
.scan_loop_2:
	LD A,H
	OR L
	RET Z
	PUSH HL
	CALL CHAR_LEFT
	POP HL
	DEC HL
	JR .scan_loop_2

; --- 36A7H: Adjusts horizontal scroll XOFF by SCROLL_X_STEP to keep COL visible ---
ADJUST_XOFF:
	LD HL,(COL)
	LD DE,(XOFF)
	LD A,(SCROLL_X_STEP)
	LD C,A
	LD B,00H
.scroll_left:
	OR A
	SBC HL,DE
	ADD HL,DE
	JR NC,.chk_right		; COL >= XOFF: no need to scroll left
	EX DE,HL
	OR A
	SBC HL,BC			; XOFF -= SCROLL_X_STEP
	EX DE,HL
	JR .scroll_left

.chk_right:
	PUSH BC
	LD A,(CFG.SCREEN_WIDTH)
	DEC A
	LD C,A
	SBC HL,BC			; HL = COL - (SCREEN_WIDTH - 1)
	POP BC
	JR C,.done			; COL < SCREEN_WIDTH - 1: fits at XOFF=0
.scroll_right:
	OR A
	SBC HL,DE
	ADD HL,DE
	JR C,.done			; COL - (SCREEN_WIDTH - 1) < XOFF: visible
	EX DE,HL
	ADD HL,BC			; XOFF += SCROLL_X_STEP
	EX DE,HL
	JR .scroll_right

.done:
	LD (XOFF),DE
	RET

; --- 36DCH: Computes screen cursor DE=(X,Y); CF=1 if COL is off-screen horizontally ---
SCREEN_UPD:
	LD HL,(COL)
	LD DE,(XOFF)
	OR A
	SBC HL,DE
	LD E,00H
	LD A,(ROW)
	LD D,A
	RET C
	LD A,(CFG.SCREEN_WIDTH)
	DEC A
	LD E,A
	INC H
	DEC H
	SCF
	RET NZ
	DEC A
	CP L
	RET C
	LD E,L
	RET

; Computes shadow screen buffer address HL for current cursor (X,Y) in DE.
SHADOW_ADDR:
	CALL SCREEN_UPD
	PUSH DE
	LD A,(CFG.SCREEN_WIDTH)
	LD E,A
	LD A,D
	CALL MONITOR.MUL_A_E_INTO_HL
	POP DE
	LD D,00H
	ADD HL,DE
	LD DE,(SCR_BUF_START)
	ADD HL,DE
	RET

PROMPT_CURSOR_POS:
	CALL GET_MSG_STR
	LD A,(MSG_FLAG)
	CP 09H
	LD A,(HL)
	JR NC,.no_carry
	ADD A,17H
	JR .cont

.no_carry:
	LD HL,LINE_BUF
	ADD A,(HL)
.cont:
	LD E,A
	LD D,00H
	RET

; Deletes screen row D: sends CFG.DELLIN, shifts shadow buffer up via LDIR,
; and space-fills the bottom row.
SCROLL_DEL_LINE:
	LD E,00H
	LD HL,CFG.DELLIN
	LD A,(HL)
	OR A
	JR NZ,.do_call
	LD A,D
	DEC A
	RET NZ
	LD A,(CFG.SCREEN_HEIGHT)
	DEC A
	LD D,A
	CALL CRT_GOTOXY
	CALL MONITOR.WRITE_CRLF
	; Terminals without DELLIN scroll row 0 off-screen on CRLF; Piccolo+ resets
	; STATUS_MODE so PREP_STATUS_ROW redraws the status line.
	IFDEF FIX_SCROLL_STATUS
	XOR A
	LD (STATUS_MODE),A
	LD D,A
	ELSE
	LD D,00H
	ENDIF
	JR .cont

.do_call:
	CALL CRT_GOTOXY
	CALL WRITE_PASCAL_STRING
.cont:
	LD A,(CFG.SCREEN_WIDTH)
	LD E,A
	LD A,(CFG.SCREEN_HEIGHT)
	DEC A
	SUB D
	CALL MONITOR.MUL_A_E_INTO_HL
	LD B,H
	LD C,L
	LD HL,(MEM_TOP)
	OR A
	SBC HL,BC
	PUSH HL
	SBC HL,DE
	EX DE,HL
	POP HL
	LD A,B
	OR C
	JR Z,CLEAR_SHADOW_ROW
	LDIR
CLEAR_SHADOW_ROW:
	LD A,(CFG.SCREEN_WIDTH)
	LD B,A
	LD A,' '
.next_item:
	LD (DE),A
	INC DE
	DJNZ .next_item
	RET

; Inserts screen row D: sends CFG.INSLIN and shifts shadow buffer down via LDDR.
SCROLL_INS_LINE:
	LD HL,CFG.INSLIN
	LD A,(HL)
	OR A
	RET Z
	LD E,00H
	CALL CRT_GOTOXY
	CALL WRITE_PASCAL_STRING
	LD A,(CFG.SCREEN_WIDTH)
	LD E,A
	LD A,(CFG.SCREEN_HEIGHT)
	DEC A
	SUB D
	CALL MONITOR.MUL_A_E_INTO_HL
	LD B,H
	LD C,L
	LD HL,(MEM_TOP)
	DEC HL
	PUSH HL
	OR A
	SBC HL,DE
	POP DE
	LD A,B
	OR C
	JR Z,.if_match
	LDDR
.if_match:
	INC HL
	EX DE,HL
	JR CLEAR_SHADOW_ROW

; Flushes pending vertical scroll count SCROLL_DELTA (+=ins, -=del) to terminal.
APPLY_SCROLL:
	LD A,(SCROLL_DELTA)
	OR A
	RET Z
	CP 07H
	JR NC,.chk_next
.scan_loop:
	PUSH AF
	LD D,01H
	CALL SCROLL_INS_LINE
	POP AF
	DEC A
	JR NZ,.scan_loop
	JR .cont

.chk_next:
	CP 0FAH
	JR C,.cont
.scan_loop_2:
	PUSH AF
	LD D,01H
	CALL SCROLL_DEL_LINE
	POP AF
	INC A
	JR NZ,.scan_loop_2
.cont:
	XOR A
	LD (SCROLL_DELTA),A
	RET

; Renders source line starting at HL across the gap into TEXT_MAX work buffer,
; expanding TABs and XOFF horizontal scroll; returns HL=next line start.
RENDER_LINE:
	LD DE,(TEXT_LOW_END)
	XOR A
	LD (DE),A
	LD DE,(TEXT_MAX)
	EXX
	LD HL,(XOFF)
	LD D,A
	LD E,A
	EXX
	LD A,(CFG.SCREEN_WIDTH)
	DEC A
	LD C,A
.scan_loop:
	LD A,(HL)
	OR A
	JR NZ,.alt_branch
	LD HL,(TEXT_HIGH_START)
	LD A,(HL)
.alt_branch:
	INC HL
	CP 09H
	JR Z,.if_match_2
	CP 0DH
	JR Z,.if_match_3
	LD B,01H
.next_item:
	EXX
	DEC HL
	INC DE
	BIT 7,H
	EXX
	JR Z,.if_match
	INC C
	DEC C
	JR Z,.if_match
	LD (DE),A
	INC DE
	DEC C
.if_match:
	DJNZ .next_item
	JR .scan_loop

.if_match_2:
	EXX
	LD A,E
	EXX
	CPL
	AND 07H
	INC A
	LD B,A
	LD A,' '
	JR .next_item

.if_match_3:
	LD B,C
	LD A,' '
	INC B
	DEC B
	JR NZ,.alt_branch_2
	LD A,1DH
.alt_branch_2:
	INC B
.next_item_2:
	LD (DE),A
	INC DE
	DJNZ .next_item_2
	LD DE,(TEXT_HIGH_END)
	OR A
	SBC HL,DE
	ADD HL,DE
	RET C
	EX DE,HL
	RET

; Formats status/prompt/error message MSG_FLAG into row 0 work buffer TEXT_MAX.
BUILD_MSG_LINE:
	LD A,02H
	CALL PREP_STATUS_ROW
	CALL GET_MSG_STR
	LD A,(MSG_FLAG)
	CP 09H
	JR NC,.do_call
	PUSH HL
	LD HL,MSG_STRINGS
	CALL COPY_PSTR
	POP HL
.do_call:
	CALL COPY_PSTR
	LD A,(MSG_FLAG)
	CP 09H
	JR NC,.no_carry
	LD HL,STR_PRESS_RET
	JP COPY_PSTR

.no_carry:
	LD HL,LINE_BUF
	LD B,(HL)
	INC B
.next_item:
	DEC B
	RET Z
	INC HL
	LD A,(HL)
	LD (DE),A
	INC DE
	JR .next_item

GET_MSG_STR:
	LD A,(MSG_FLAG)
	LD HL,MSG_LIST
.next_item:
	DEC A
	RET Z
	LD C,(HL)
	LD B,00H
	INC BC
	ADD HL,BC
	JR .next_item

; --- 386EH..39A8H: Editor status/prompt/error message strings ---
MSG_STRINGS:
	db	07H, 'ERROR: ', 00H
STR_PRESS_RET:
	db	10H, '. Press <RETURN>'
MSG_LIST:
	db	13H, 'Help file not found', 11H, 'No such help text'
	db	11H, 'No room to insert', 12H, 'No block is marked'
	db	0CH, 'No such file', 0CH, 'File too big'
	db	10H, 'Invalid filename', 0CH, 'Disk is full'
	db	11H, 'Read which file? ', 15H, 'Write to which file? '
	db	06H, 'Find? ', 0EH, 'Replace with? '
	db	13H, 'Options (G,N,U,W)? ', 0FH, 'Replace (Y/N)? '
STR_STATUS_HDR:
	db	15H, 'PolyPascal-80   Line '
STR_COL:
	db	05H, ' Col '
STR_USED:
	db	05H, 'Used '
STR_FREE:
	db	06H, ' Free '
STR_INS:
	db	04H, 'INS '
STR_AUT:
	db	04H, 'AUT '
STR_TAB:
	db	04H, 'TAB '
STR_ADJ:
	db	03H, 'ADJ'
; Formats top status line ("PolyPascal-80 Line .. Col .. Used .. Free .. INS/AUT/TAB/ADJ") into TEXT_MAX.
BUILD_STATUS_LINE:
	LD A,01H
	CALL PREP_STATUS_ROW
	LD HL,STR_STATUS_HDR
	CALL COPY_PSTR
	LD HL,(LINE_NUM)
	CALL FMT_DEC
	LD HL,STR_COL
	CALL COPY_PSTR
	LD HL,(COL)
	INC HL
	CALL FMT_DEC
	LD HL,(TEXT_MAX)
	LD DE,0023H
	ADD HL,DE
	EX DE,HL
	LD HL,STR_USED
	CALL COPY_PSTR
	PUSH DE
	LD HL,(TEXT_LOW_END)
	LD DE,(TEXT_LOW_START)
	OR A
	SBC HL,DE
	PUSH HL
	LD HL,(TEXT_HIGH_END)
	LD DE,(TEXT_HIGH_START)
	OR A
	SBC HL,DE
	POP DE
	ADD HL,DE
	POP DE
	CALL FMT_DEC
	LD HL,STR_FREE
	CALL COPY_PSTR
	PUSH DE
	LD HL,(TEXT_HIGH_START)
	LD DE,(TEXT_LOW_END)
	OR A
	SBC HL,DE
	POP DE
	CALL FMT_DEC
	LD HL,(TEXT_MAX)
	LD DE,003BH
	ADD HL,DE
	EX DE,HL
	LD A,(CUR_INS_MODE)
	OR A
	JR Z,.if_match
	LD HL,STR_INS
	CALL COPY_PSTR
.if_match:
	LD A,(CUR_AUTO_MODE)
	OR A
	JR Z,.if_match_2
	LD HL,STR_AUT
	CALL COPY_PSTR
.if_match_2:
	LD A,(CUR_TABS_MODE)
	OR A
	JR Z,.if_match_3
	LD HL,STR_TAB
	CALL COPY_PSTR
.if_match_3:
	LD A,(ADJ_MODE)
	OR A
	RET Z
	LD HL,STR_ADJ
COPY_PSTR:
	LD C,(HL)
	LD B,00H
	INC HL
	LDIR
	RET

FMT_DEC:
	XOR A
	LD (DE),A
	LD BC,2710H
	CALL .cont
	LD BC,03E8H
	CALL .cont
	LD BC,0064H
	CALL .cont
	LD C,0AH
	CALL .cont
	LD A,L
	JR .cont_2

.cont:
	XOR A
.scan_loop:
	INC A
	SBC HL,BC
	JR NC,.scan_loop
	ADD HL,BC
	DEC A
	JR NZ,.cont_2
	LD A,(DE)
	OR A
	RET Z
	XOR A
.cont_2:
	ADD A,'0'
	LD (DE),A
	INC DE
	RET

PREP_STATUS_ROW:
	LD HL,STATUS_MODE
	CP (HL)
	LD (HL),A
	JR Z,.if_match
	LD HL,(SCR_BUF_START)
	LD C,00H
	CALL .cont
.if_match:
	LD HL,(TEXT_MAX)
	LD D,H
	LD E,L
	LD C,' '
.cont:
	LD A,(CFG.SCREEN_WIDTH)
	LD B,A
.next_item:
	LD (HL),C
	INC HL
	DJNZ .next_item
	RET

; Compares screen row D against shadow buffer and updates changed cells.
FLUSH_ROW0:
	LD D,00H
FLUSH_ROW:
	PUSH DE
	LD A,(CFG.SCREEN_WIDTH)
	LD E,A
	LD A,D
	CALL MONITOR.MUL_A_E_INTO_HL
	LD B,D
	LD C,E
	LD DE,(SCR_BUF_START)
	ADD HL,DE
	LD DE,(TEXT_MAX)
.scan_loop:
	LD A,(DE)
	CP (HL)
	JR NZ,.alt_branch
	INC HL
	INC DE
	DEC C
	JR NZ,.scan_loop
	POP DE
	RET

.alt_branch:
	PUSH HL
	PUSH DE
	ADD HL,BC
	EX DE,HL
	ADD HL,BC
	EX DE,HL
	LD B,C
.next_item:
	DEC HL
	DEC DE
	LD A,(DE)
	CP (HL)
	JR NZ,.alt_branch_2
	DEC C
	JR .next_item

.alt_branch_2:
	POP HL
	POP DE
	PUSH HL
	PUSH BC
	LD B,00H
	LDIR
	POP BC
	POP HL
	POP DE
	LD A,(CFG.SCREEN_WIDTH)
	SUB B
	LD E,A
	CALL CRT_GOTOXY
	LD B,C
.next_item_2:
	LD A,(HL)
	CALL OUT_CHAR
	INC HL
	DJNZ .next_item_2
	RET

; Draws char A at current cursor position, updating both terminal and shadow buffer.
DRAW_CHAR_AT_CUR:
	LD C,A
	CALL SCREEN_UPD
	RET C
	CALL CRT_GOTOXY
	CALL SHADOW_ADDR
	LD A,C
	LD (HL),A
OUT_CHAR:
	CP ' '
	JP NC,CON_OUT_A
	PUSH HL
	PUSH BC
	CP 1DH
	LD C,2BH
	JR Z,.if_match
	CP 1EH
	LD C,3EH
	JR Z,.if_match
	CP 1FH
	LD C,3CH
	JR Z,.if_match
	LD C,49H
.if_match:
	LD A,C
	PUSH AF
	CALL CRT_REV_ON
	POP AF
	CALL CON_OUT_A
	CALL CRT_REV_OFF
	POP BC
	POP HL
	RET

REDRAW_RESET:
	XOR A
	LD (REDRAW_ROW),A
; Incremental redraw step: updates one screen row (ED_REDRAW_ROW) per
; call between keypresses, finishing with status line on row 0/bottom.
REDRAW_STEP:
	LD A,(REDRAW_ROW)
	OR A
	JR NZ,.alt_branch
	CALL APPLY_SCROLL
	LD A,(MSG_FLAG)
	OR A
	JR Z,.do_call
	CALL BUILD_MSG_LINE
	CALL FLUSH_ROW0
.do_call:
	CALL CUR_LINE_START
	CALL RENDER_LINE
	LD HL,(TOP_PTR)
	LD A,(ROW)
	JR .cont

.alt_branch:
	LD HL,CFG.SCREEN_HEIGHT
	CP (HL)
	RET Z
	LD HL,(DRAW_PTR)
	CALL RENDER_LINE
	LD A,(REDRAW_ROW)
.cont:
	LD (DRAW_PTR),HL
	LD D,A
	CALL FLUSH_ROW
	LD HL,REDRAW_ROW
	INC (HL)
	LD A,(CFG.SCREEN_HEIGHT)
	CP (HL)
	RET NZ
	LD A,(MSG_FLAG)
	OR A
	RET NZ
	CALL BUILD_STATUS_LINE
	CALL CRT_REV_ON
	CALL FLUSH_ROW0
	JP CRT_REV_OFF

; Polls multi-key sequences against ALT_KEY_TBL then STD_KEY_TBL.
; Out: CF=1 when complete: D=0, E=cmd (1..42) or D=1, E=ASCII char.
POLL_KEY_SEQ:
	CALL CON_IN_A
	LD (LAST_KEY),A
	CALL TOUPPER
	LD HL,KEY_LEN
	LD C,(HL)
	INC C
	DEC C
	JR Z,.if_match
	CP 01H
	JR C,.scan_loop_2
	CP 1BH
	JR NC,.if_match
	ADD A,40H
.if_match:
	LD B,00H
	LD HL,KEY_BUF
	ADD HL,BC
	LD (HL),A
	INC C
	LD HL,KEY_LEN
	LD (HL),C
	LD HL,ALT_KEY_TBL
	XOR A
.scan_loop:
	PUSH AF
.scan_loop_2:
	LD B,(HL)
	INC B
	DEC B
	JR Z,.if_match_3
	PUSH BC
	INC HL
	LD B,(HL)
	INC HL
	INC B
	DEC B
	JR Z,.if_match_2
	LD DE,KEY_BUF
.scan_loop_3:
	LD A,(DE)
	CP (HL)
	JR NZ,.scan_loop_4
	INC HL
	INC DE
	DEC B
	JR Z,.if_match_4
	DEC C
	JR NZ,.scan_loop_3
	POP BC
	POP AF
	OR A
	RET

.scan_loop_4:
	INC HL
	DJNZ .scan_loop_4
.if_match_2:
	POP BC
	JR .scan_loop_2

.if_match_3:
	POP AF
	OR A
	JR NZ,.alt_branch
	DEC A
	LD HL,STD_KEY_TBL
	JR .scan_loop

.alt_branch:
	LD A,(LAST_KEY)
	LD E,A
	LD D,01H
	JR .cont

.if_match_4:
	POP BC
	POP AF
	LD E,B
	LD D,00H
.cont:
	SCF
	RET

; --- 3BD4H: Interleaves incremental screen redraw (REDRAW_STEP) with KEYPRESS polling ---
READ_KEY:
	LD (CURSOR_XY),DE
	LD A,(FORCE_REDRAW)
	LD B,A
	XOR A
	LD (REDRAW_ROW),A
	LD (KEY_LEN),A
	LD (FORCE_REDRAW),A
	LD A,B
	OR A
	JR NZ,.alt_branch
.scan_loop:
	LD DE,(CURSOR_XY)
	CALL CRT_GOTOXY
.scan_loop_2:
	CALL KEYPRESS
	LD A,H
	OR L
	JR NZ,.do_call
.alt_branch:
	LD A,(REDRAW_ROW)
	PUSH AF
	CALL REDRAW_STEP
	POP AF
	OR A
	JR Z,.scan_loop
	LD A,(REDRAW_ROW)
	LD HL,CFG.SCREEN_HEIGHT
	CP (HL)
	JR NZ,.scan_loop_2
	LD DE,(CURSOR_XY)
	CALL CRT_GOTOXY
.do_call:
	CALL POLL_KEY_SEQ
	JR NC,.scan_loop_2
	INC D
	DEC D
	JR Z,.if_match
	LD A,E
	CP ' '
	JR C,.on_carry
	CP 7FH
	JR NZ,.if_match
.on_carry:
	XOR A
	LD (KEY_LEN),A
	JR .scan_loop_2

.if_match:
	XOR A
	LD (SCROLL_DELTA),A
	RET

	ENDMODULE			; EDITOR
