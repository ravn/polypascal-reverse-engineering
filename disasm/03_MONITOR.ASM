; ============================================================================
; 03_MONITOR.ASM -- Interactive Monitor & Shared FCB Helpers (20D0H..2C39H)
; ============================================================================

	MODULE	MONITOR


; --- 20D0H ---
; Cold-start entry from PPAS.COM: reserves stack/screen mirror below TPA,
; initializes I/O and workfile buffers, loads PPAS.ERM, and enters prompt.
STARTUP:
	LD HL,(CPM_TPA_TOP)
	LD SP,HL
	LD DE,-1024			; Stack is 1024 bytes between MEM_TOP and end of TPA.
	ADD HL,DE
	LD (MEM_TOP),HL			; top of usable RAM below stack
	PUSH HL
	LD A,(CFG.SCREEN_WIDTH)
	LD E,A
	LD A,(CFG.SCREEN_HEIGHT)
	CALL MUL_A_E_INTO_HL
	LD B,H
	LD C,L
	POP HL
	OR A
	SBC HL,BC
	LD (SCR_BUF_START),HL		; MEM_TOP - (width * height) shadow screen buffer
	SBC HL,DE
	LD (TEXT_MAX),HL		; SCR_BUF_START - width (1-row FLUSH_ROW work buffer)
	LD HL,0000H
	LD (CFG.PSTWD),HL
	LD (ERR_OFFSET),HL
	DEC HL
	LD (REL_ERR_POS),HL
	LD HL,CMD_LINE
	LD A,(HL)
	SUB 02H
	JR C,INIT_IO
	INC HL
	INC HL
	LD A,(HL)
	SUB '*'				; CLI '*' skips sign-on banner -> straight to prompt
INIT_IO:
	LD HL,(CPM_TPA_TOP)
	LD SP,HL
	PUSH AF
	LD HL,LINE_BUF
	LD BC,0000H
	CALL INIT_ZEROPAGE
	POP AF
	OR A
	JP Z,PROMPT
	LD HL,ERM_BUF
	LD (TEXT_LOW_START),HL
	LD (TEXT_LOW_END),HL
	LD A,(EDITOR.INSERT_MODE_FLAG)
	LD (CUR_INS_MODE),A
	LD A,(EDITOR.AUTO_INDENT_FLAG)
	LD (CUR_AUTO_MODE),A
	LD A,(EDITOR.TABS_MODE_FLAG)
	LD (CUR_TABS_MODE),A
	CALL WRITE_STRINGZ
	db	'PolyPascal-80 V3.10 (CP/M Standard Version)', 0DH, 0AH, 'Copyright (C) 1985 PolyData MicroCenter A/S', 0DH, 0AH, 00H
	LD A,(CFG.TERMNAME)
	OR A
	JP Z,PRINT_UNCONFIGURED
	XOR A
	LD (TEXT_DIRTY),A
	LD A,(EDITOR.ERR_MSG_MODE)
	CP 01H
	JR C,.skip_erm			; EDITOR.ERR_MSG_MODE=0 -> never load PPAS.ERM
	JR NZ,.load_erm			; EDITOR.ERR_MSG_MODE=2 -> load automatically
	CALL WRITE_STRINGZ
	db	'Include error messages', 00H
	CALL ASK_YES_NO
	JR NZ,.skip_erm
.load_erm:
	LD HL,ERM_FCB
	CALL LOAD_DEFAULT_FCB
	CALL LOAD_CUR_FILE
.skip_erm:
	LD HL,(TEXT_LOW_END)
	LD (HL),1AH
	INC HL
	INC HL
	LD (TEXT_LOW_START),HL
	CALL RESET_WORKFILE
	CALL WRITE_STRINGZ
	db	'Enter ', 27H, 'HELP', 27H, ' or ', 27H, 48H, 27H, ' for help', 0DH, 0AH, 00H
; Interactive '>>' command loop: reads a line into LINE_BUF, dispatches
; via MONITOR_CMD_TBL (DE = argument pointer), and loops on return.
PROMPT:
	LD SP,(CPM_TPA_TOP)
	LD HL,PROMPT
	PUSH HL
	CALL WRITE_STRINGZ
	db	'>>', 00H
	CALL EDITINP_NO_EOF
	CALL WRITE_CRLF
	LD HL,LINE_BUF
	LD A,(HL)
	CP 1AH
	RET Z
	CALL TOUPPER
	PUSH HL
	LD HL,CMD_TBL
	CALL LOOKUP_CMD_TBL
	EX DE,HL
	POP DE
	JR C,WHAT_ERR
	PUSH HL
.skip_cmd:
	INC DE
	LD A,(DE)
	CP 1AH
	RET Z
	CP ' '
	JR NZ,.skip_cmd
.skip_spaces:
	INC DE
	LD A,(DE)
	CP ' '
	JR Z,.skip_spaces
	RET

CHECK_CMD_EOL:
	LD A,(DE)
	CP 1AH
	RET Z
WHAT_ERR:
	CALL WRITE_STRINGZ
	db	'What?', 0DH, 0AH, 00H
	JR PROMPT

ASK_YES_NO:
	CALL WRITE_STRINGZ
	db	' (Y/N)? ', 00H
	CALL CON_IN_A
	CALL TOUPPER
	CP 'Y'
	PUSH AF
	JR Z,.echo_char
	LD A,'N'
.echo_char:
	CALL CON_OUT_A
	CALL WRITE_CRLF
	POP AF
	RET

LOOKUP_CMD_TBL:
	LD B,(HL)
	INC HL
	LD E,(HL)
	INC HL
	LD D,(HL)
	INC HL
	CP B
	RET Z
	INC B
	DEC B
	JR NZ,LOOKUP_CMD_TBL
	SCF
	RET

; --- 227FH..22AFH: Monitor 16-entry command dispatch table (char + dw handler) ---
CMD_TBL:
	db	'H'			; 'H' command
	dw	CMD_HELP
	db	'L'			; 'L' command
	dw	CMD_LOAD
	db	'S'			; 'S' command
	dw	CMD_SAVE
	db	'N'			; 'N' command
	dw	CMD_NEW
	db	'D'			; 'D' command
	dw	CMD_DIR
	db	'U'			; 'U' command
	dw	CMD_USER
	db	'E'			; 'E' command
	dw	CMD_EDIT
	db	'C'			; 'C' command
	dw	CMD_COMPILE
	db	'P'			; 'P' command
	dw	CMD_PROG_COM
	db	'O'			; 'O' command
	dw	CMD_OPTIONS
	db	'F'			; 'F' command
	dw	CMD_FIND_ERR
	db	'W'			; 'W' command
	dw	CMD_WORKFILE
	db	'R'			; 'R' command
	dw	CMD_RUN
	db	'M'			; 'M' command
	dw	CMD_MEM
	db	'Z'			; 'Z' command
	dw	CMD_ZAP
	db	'Q'			; 'Q' command
	dw	CMD_QUIT
	db	000h			; end of command table
; Call BDOS function C on DEFAULT_FCB
BDOS_FCB:
	LD DE,DEFAULT_FCB
	JP 0005H

; --- 22B6H: 'H' command -- show help topic from PPAS.HLP (char in (DE)) ---
CMD_HELP:
	LD A,(DE)
	CP 1AH
	JR NZ,.got_topic
	LD A,' '
.got_topic:
	CALL TOUPPER
	CALL SHOW_HELP_TOPIC
	RET NC
	OR A
	JR NZ,.no_topic
	CALL WRITE_STRINGZ
	db	'Help file not found', 00H
	JP WRITE_CRLF

.no_topic:
	CALL WRITE_STRINGZ
	db	'No such help text', 00H
	JP WRITE_CRLF

; Reads PPAS.HLP for section '%<A>' and prints it to console (CF=1 on error).
SHOW_HELP_TOPIC:
	LD (LINE_BUF),A
	LD HL,HLP_FCB
	CALL LOAD_DEFAULT_FCB
	CALL OPEN_FCB_USER0
	JP Z,RESTORE_USER_AREA
	LD DE,MON_DMA_BUF
	LD C,BDOS_SETDMA
	CALL CPM_BDOS
	LD B,00H
.scan_topic:
	CALL .get_char
	CP '%'
	JR Z,.chk_topic
	CP 1AH
	JR NZ,.scan_topic
	JP READ_FILE_OVERFLOW

.chk_topic:
	CALL .get_char
	LD C,A
	LD A,(LINE_BUF)
	CP C
	JR NZ,.scan_topic
	PUSH BC
	PUSH HL
	CALL EDITOR.CRT_CLRHOM
	POP HL
	POP BC
.print_topic:
	CALL .get_char
	CP '%'
	JP Z,READ_FILE_CLOSE
	CP 1AH
	JP Z,READ_FILE_CLOSE
	CALL CON_OUT_A
	JR .print_topic

.get_char:
	INC B
	DEC B
	JR NZ,.from_buf
	LD C,BDOS_READSEQ
	CALL BDOS_FCB
	OR A
	JR Z,.refill_ok
	LD A,1AH
	RET

.refill_ok:
	LD HL,MON_DMA_BUF
	LD B,80H
.from_buf:
	LD A,(HL)
	INC HL
	DEC B
	RET

; --- 235BH: 'L' command -- parse filename and load source into text buffer ---
CMD_LOAD:
	CALL PARSE_PAS_OR_WORK
	CALL CHECK_CMD_EOL
	CALL COPY_TO_BAK_FCB
	CALL PROMPT_SAVE_MODIFIED
	RET C
LOAD_FROM_BAK_FCB:
	LD HL,BAK_FCB
	CALL LOAD_DEFAULT_FCB
	CALL COPY_WORK_TO_BAK_FCB
; Clears text buffer, loads DEFAULT_FCB into [TEXT_LOW_START..TEXT_MAX), saves WORK_FCB.
LOAD_CUR_FILE:
	CALL CLEAR_TEXT_BUF
	CALL WRITE_STRINGZ
	db	'Loading ', 00H
	CALL PRINT_DEFAULT_FCB_LN
	LD HL,(TEXT_LOW_END)
	LD DE,(TEXT_MAX)
	CALL READ_TEXT_FILE
	JR C,.load_err
	LD (TEXT_LOW_END),HL
	CALL SAVE_WORK_FCB
	XOR A
	RET

.load_err:
	PUSH AF
	CALL SET_DEFAULT_WORK_FCB
	POP AF
	OR A
	JR NZ,PRINT_FILE_TOO_BIG
PRINT_NO_SUCH_FILE:
	CALL WRITE_STRINGZ
	db	'No such file', 0DH, 0AH, 00H
	SCF
	RET

PRINT_FILE_TOO_BIG:
	CALL WRITE_STRINGZ
	db	'File too big', 0DH, 0AH, 00H
	SCF
	RET

; Reads DEFAULT_FCB into [HL..DE); returns HL=new TEXT_LOW_END, CF=1 on err.
READ_TEXT_FILE:
	PUSH DE
	PUSH HL
	LD DE,MON_DMA_BUF
	LD C,BDOS_SETDMA
	CALL CPM_BDOS
	CALL OPEN_FCB_USER0
	POP HL
	POP DE
	JR Z,RESTORE_USER_AREA
	EX DE,HL
	LD BC,0FF80H
	ADD HL,BC
	EX DE,HL
.sec_loop:
	OR A
	SBC HL,DE
	ADD HL,DE
	JR NC,READ_FILE_OVERFLOW
	PUSH DE
	PUSH HL
	LD C,BDOS_READSEQ
	CALL BDOS_FCB
	POP HL
	OR A
	JR NZ,.eof_done
	LD DE,MON_DMA_BUF
	LD B,80H
.byte_loop:
	LD A,(DE)
	CP ' '
	JR NC,.keep_ch
	CP 0DH
	JR Z,.keep_ch
	CP 1AH
	JR Z,.eof_done
	CP 09H
	JR NZ,.drop_ctrl
.keep_ch:
	LD (HL),A
	INC HL
.drop_ctrl:
	INC DE
	DJNZ .byte_loop
	POP DE
	JR .sec_loop

.eof_done:
	POP DE
	XOR A
	JR READ_FILE_CLOSE

READ_FILE_OVERFLOW:
	LD A,01H
	SCF
READ_FILE_CLOSE:
	PUSH HL
	CALL CLOSE_DEFAULT_FCB
	POP HL
RESTORE_USER_AREA:
	PUSH AF
	PUSH HL
	LD A,(SAVED_USER)
	LD E,A
	LD C,BDOS_USER
	CALL CPM_BDOS
	POP HL
	POP AF
	RET

; Opens DEFAULT_FCB in current user area, falling back to CP/M user 0 if not found.
OPEN_FCB_USER0:
	LD E,0FFH
	LD C,BDOS_USER
	CALL CPM_BDOS
	LD (SAVED_USER),A
.try_open:
	LD HL,DEFAULT_FCB
	LD B,(HL)
	RES 7,(HL)
	PUSH BC
	LD C,BDOS_OPEN
	CALL BDOS_FCB
	POP BC
	INC A
	RET NZ
	BIT 7,B
	SCF
	RET Z
	LD E,00H
	LD C,BDOS_USER
	CALL CPM_BDOS
	JR .try_open

; --- 244DH: 'S' command -- parse filename and save text buffer to disk ---
CMD_SAVE:
	CALL PARSE_PAS_OR_WORK
	CALL CHECK_CMD_EOL
SAVE_CUR_FILE:
	CALL WRITE_STRINGZ
	db	'Saving ', 00H
	CALL PRINT_DEFAULT_FCB_LN
	LD HL,(TEXT_LOW_START)
	LD DE,(TEXT_LOW_END)
	CALL WRITE_TEXT_FILE
	JR C,.save_err
	XOR A
	LD (TEXT_DIRTY),A
	RET

.save_err:
	OR A
	JR NZ,.disk_full
	CALL WRITE_STRINGZ
	db	'Directory is full', 0DH, 0AH, 00H
	SCF
	RET

.disk_full:
	CALL WRITE_STRINGZ
	db	'Disk is full', 0DH, 0AH, 00H
	SCF
	RET

; Writes [HL..DE) to DEFAULT_FCB (renaming old to .BAK if EDITOR.BACKUP_FLAG!=0).
WRITE_TEXT_FILE:
	PUSH DE
	PUSH HL
	LD A,(EDITOR.BACKUP_FLAG)
	OR A
	JR Z,.no_backup
	LD HL,DEFAULT_FCB
	LD DE,MON_DMA_BUF
	LD BC,0009H
	LDIR
	LD HL,EXT_BAK
	LD BC,0003H
	LDIR
	CALL ZERO_4_BYTES
	LD DE,MON_DMA_BUF
	LD C,BDOS_DELETE
	CALL CPM_BDOS
	LD HL,MON_DMA_BUF
	LD DE,MON_DMA_REN_DST
	CALL COPY_12_BYTES
	CALL ZERO_4_BYTES
	LD HL,DEFAULT_FCB
	LD DE,MON_DMA_BUF
	CALL COPY_12_BYTES
	CALL ZERO_4_BYTES
	LD (DE),A
	LD DE,MON_DMA_BUF
	LD C,BDOS_RENAME
	CALL CPM_BDOS
	JR .create_file

.no_backup:
	LD C,BDOS_DELETE
	CALL BDOS_FCB
.create_file:
	LD DE,MON_DMA_BUF
	LD C,BDOS_SETDMA
	CALL CPM_BDOS
	LD C,BDOS_MAKE
	CALL BDOS_FCB
	POP HL
	POP DE
	INC A
	SCF
	RET Z
	LD A,(DE)
	PUSH AF
	PUSH DE
	LD A,1AH
	LD (DE),A
	LD DE,MON_DMA_BUF
	LD B,80H
.char_loop:
	LD A,(HL)
	INC HL
.emit_byte:
	LD (DE),A
	INC DE
	DJNZ .chk_cr
	LD B,A
	PUSH BC
	PUSH HL
	LD C,BDOS_WRITESEQ
	CALL BDOS_FCB
	POP HL
	POP BC
	OR A
	JR NZ,.write_err
	LD DE,MON_DMA_BUF
	LD A,B
	LD B,80H
.chk_cr:
	CP 0DH
	JR NZ,.chk_eof
	LD A,0AH
	JR .emit_byte

.chk_eof:
	CP 1AH
	JR NZ,.char_loop
	LD A,B
	SUB 80H
	LD A,1AH
	JR NZ,.emit_byte
	XOR A
	JR .close_out

.write_err:
	LD A,01H
	SCF
.close_out:
	POP HL
	POP BC
	LD (HL),B
CLOSE_DEFAULT_FCB:
	PUSH AF
	LD C,BDOS_CLOSE
	CALL BDOS_FCB
	POP AF
	RET

; Prompts "Save (Y/N)?" if TEXT_DIRTY != 0; returns CF=1 if aborted.
PROMPT_SAVE_MODIFIED:
	LD A,(TEXT_DIRTY)
	OR A
	RET Z
	CALL PREP_WORK_FCB
	CALL PRINT_DEFAULT_FCB
	CALL WRITE_STRINGZ
	db	' not saved. Save', 00H
	CALL ASK_YES_NO
	JP Z,SAVE_CUR_FILE
	CP 'N'
	RET Z
	SCF
	RET

; --- 2574H: 'N' command -- set current workfile name (no disk read) ---
CMD_NEW:
	CALL PARSE_PAS_OR_WORK
	CALL CHECK_CMD_EOL
	CALL SAVE_WORK_FCB
	CALL WRITE_STRINGZ
	db	'Current file is ', 00H
PRINT_DEFAULT_FCB_LN:
	CALL PRINT_DEFAULT_FCB
	JP WRITE_CRLF

; --- 2597H: 'W' command -- edit workfile at last error offset ---
CMD_WORKFILE:
	CALL CHECK_CMD_EOL
	LD HL,(ERR_OFFSET)
	JR EDIT_MAIN_FILE

; --- 259FH: 'E' command -- edit current workfile or temporary include file ---
CMD_EDIT:
	CP 1AH
	JR Z,.edit_main
	CALL SET_EXT_PAS
	CALL CHECK_CMD_EOL
	CALL COPY_TO_BAK_FCB
	LD HL,0000H
	LD A,01H
	JR EDIT_SET_MODE

.edit_main:
	LD HL,0000H
EDIT_MAIN_FILE:
	XOR A
EDIT_SET_MODE:
	LD (INC_FLAG),A
ENTER_EDITOR:
	CALL CLEAR_COMPILE_FLAG
	PUSH HL
	CALL .restore_main
	POP HL
	CALL EDITOR.MAIN
.restore_main:
	LD A,(INC_FLAG)
	OR A
	RET Z
	LD A,(TEXT_DIRTY)
	OR A
	JR Z,.reload_main
	CALL PREP_WORK_FCB
	CALL SAVE_CUR_FILE
	JR C,.abort_to_prompt
.reload_main:
	CALL LOAD_FROM_BAK_FCB
	RET NC
.abort_to_prompt:
	JP PROMPT

; --- 25DFH: 'O' command -- compile to .CHN chain file ---
CMD_OPTIONS:
	LD HL,EXT_CHN
	OR A
	JR COMPILE_TO_FILE

; --- 25E5H: 'P' command -- compile to standalone .COM executable ---
CMD_PROG_COM:
	LD HL,EXT_COM
	SCF
COMPILE_TO_FILE:
	PUSH AF
	CALL PARSE_EXT
	CALL INIT_COMPILE_BOUNDS
	LD A,CMODE_TODISK
	LD (COMPILE_MODE),A
	LD HL,SYS_ENTRY
	CALL PARSE_OPT_HEX_ARG
	LD (CODE_START),HL
	LD HL,(DATA_TOP)
	CALL PARSE_OPT_HEX_ARG
	LD (DATA_TOP),HL
	CALL CHECK_CMD_EOL
	CALL WRITE_STRINGZ
	db	'Compiling to ', 00H
	CALL PRINT_DEFAULT_FCB_LN
	LD HL,DEFAULT_FCB
	LD DE,OUT_FCB
	PUSH DE
	LD BC,CPM_FCB
	LDIR
	POP DE
	PUSH DE
	LD C,BDOS_DELETE
	CALL CPM_BDOS
	POP DE
	LD C,BDOS_MAKE
	CALL CPM_BDOS
	INC A
	JR Z,PRINT_DISK_IO_ERR
	POP AF
	LD HL,0100H
	JR C,.org_ready
	LD HL,(CODE_START)
.org_ready:
	LD (OUT_CODE_ORG),HL
	EX DE,HL
.hdr_loop:
	LD HL,(CODE_START)
	SCF
	SBC HL,DE
	JR C,RUN_COMPILER
	LD HL,(CODE_START)
	LD (PPAS_ENTRY+1),HL		; patch JP target at 0100H for .COM header write
	PUSH DE
	LD C,BDOS_SETDMA
	CALL CPM_BDOS
	LD C,BDOS_WRITESEQ
	LD DE,OUT_FCB
	CALL CPM_BDOS
	POP DE
	LD HL,SYS_ENTRY
	LD (PPAS_ENTRY+1),HL		; restore JP SYS_ENTRY target at 0100H
	LD HL,0080H			; 128-byte CP/M sector size
	ADD HL,DE
	EX DE,HL
	OR A
	JR Z,.hdr_loop
PRINT_DISK_IO_ERR:
	CALL WRITE_STRINGZ
	db	'Disk I/O error', 00H
CRLF_PROMPT:
	CALL WRITE_CRLF
	JP PROMPT

; --- 268AH: 'F' command -- locate runtime error by hex offset (COMPILE_MODE=2) ---
CMD_FIND_ERR:
	CALL INIT_COMPILE_BOUNDS
	LD A,CMODE_FIND_ERR
	LD (COMPILE_MODE),A
	LD HL,0000H
	LD (CODE_START),HL
	LD HL,(REL_ERR_POS)
	CALL PARSE_HEX_WORD_AT_DE
	LD (REL_ERR_POS),HL
	CALL CHECK_CMD_EOL
	CALL WRITE_STRINGZ
	db	'Searching', 0DH, 0AH, 00H
	JR RUN_COMPILER

; --- 26B5H: 'C' command -- compile workfile to memory (COMPILE_MODE=0) ---
CMD_COMPILE:
	CALL CHECK_CMD_EOL
	CALL INIT_COMPILE_BOUNDS
	XOR A				; CMODE_MEMORY
	LD (COMPILE_MODE),A
	CALL WRITE_STRINGZ
	db	'Compiling', 0DH, 0AH, 00H
; Invokes COMPILE_ENTRY according to COMPILE_MODE (0=mem, 1=.COM, 2=Find)
; and prints line count, memory summary, or formatted error + PPAS.ERM msg.
RUN_COMPILER:
	CALL COMPILER.ENTRY
	LD A,0DH
	CALL CON_OUT_A
	LD A,(COMPILE_ERR)
	OR A
	JR NZ,.handle_err
	LD HL,(LINE_COUNT)
	CALL PRINT_DEC
	CALL WRITE_STRINGZ
	db	' lines', 0DH, 0AH, 00H
	LD A,(COMPILE_MODE)
	CP CMODE_FIND_ERR
	JR NZ,.done_compile
	CALL WRITE_STRINGZ
	db	'Target address not found', 00H
	JP CRLF_PROMPT

.done_compile:
	OR A
	JR Z,.print_mem
	LD HL,(CODE_START)
	LD DE,SYS_ENTRY
	OR A
	SBC HL,DE
	ADD HL,DE
	CALL NZ,PRINT_FREE_MEM
.print_mem:
	LD HL,COMPILE_MODE
	DEC (HL)			; CMODE_MEMORY->CMODE_READY, CMODE_TODISK->CMODE_MEMORY
	JP PRINT_COMPILE_MEM

.handle_err:
	CP 0FFH
	JR NZ,.chk_disk_err
	CALL WRITE_STRINGZ
	db	'Interrupted', 00H
	JP CRLF_PROMPT

.chk_disk_err:
	CP 0FAH
	JP NC,PRINT_DISK_IO_ERR
	CP 0C8H
	JR NC,FOUND_PRINT

; --- 274AH ---
ERR_PRINT:
	LD L,A
	LD H,00H
	CALL WRITE_STRINGZ
	db	'Error ', 00H
	CALL PRINT_DEC
	JR LOC_PRINT

FOUND_PRINT:
	CALL WRITE_STRINGZ
	db	'Found', 00H
; Prints " in [file <BAK_FCB>] line <ERR_LINE>" and expands PPAS.ERM message
; (including '&x' macro substitutions inside PPAS.ERM).
LOC_PRINT:
	CALL WRITE_STRINGZ
	db	' in', 00H
	LD A,(INC_FLAG)
	OR A
	JR Z,.print_line
	CALL WRITE_STRINGZ
	db	' file ', 00H
	LD DE,BAK_FCB
	CALL PRINT_FCB_NAME
.print_line:
	CALL WRITE_STRINGZ
	db	' line ', 00H
	LD HL,(ERR_LINE)
	CALL PRINT_DEC
	CALL WRITE_CRLF
	LD HL,ERM_BUF
	LD A,(COMPILE_ERR)
	LD B,A
.erm_scan:
	LD A,(HL)
	CP 1AH
	JR Z,.erm_done
	LD E,00H
.erm_num:
	LD A,(HL)
	SUB '0'
	JR C,.erm_chk
	CP 0AH
	JR NC,.erm_chk
	LD D,A
	LD A,E
	ADD A,A
	ADD A,A
	ADD A,E
	ADD A,A
	ADD A,D
	LD E,A
	INC HL
	JR .erm_num

.erm_chk:
	LD A,E
	CP B
	JR Z,.erm_print
.erm_next_line:
	LD A,(HL)
	INC HL
	CP 0DH
	JR NZ,.erm_next_line
	JR .erm_scan

.erm_print:
	LD A,(HL)
	CP 0DH
	JR Z,.erm_crlf
	CP '&'
	JR NZ,.erm_char
	INC HL
	LD A,(HL)
	LD DE,ERM_BUF
.erm_macro_scan:
	LD A,(DE)
	INC DE
	CP '&'
	JR NZ,.erm_macro_next
	LD A,(DE)
	INC DE
	CP (HL)
	JR NZ,.erm_macro_next
.erm_macro_out:
	LD A,(DE)
	CP 0DH
	JR Z,.erm_adv
	CALL CON_OUT_A
	INC DE
	JR .erm_macro_out

.erm_macro_next:
	LD A,(DE)
	INC DE
	CP 0DH
	JR NZ,.erm_macro_next
	JR .erm_macro_scan

.erm_char:
	CALL CON_OUT_A
.erm_adv:
	INC HL
	JR .erm_print

.erm_crlf:
	CALL WRITE_CRLF
.erm_done:
	CALL EDITOR.PRINT_PRESS_RET
	CALL WRITE_STRINGZ
	db	' to edit or <ESC> to abort', 00H
.wait_key:
	CALL CON_IN_A
	CP 0DH
	JR Z,.edit_err
	CP 1BH
	JR NZ,.wait_key
	JP CRLF_PROMPT

.edit_err:
	LD SP,(CPM_TPA_TOP)
	LD HL,PROMPT
	PUSH HL
	CALL WRITE_CRLF
	LD HL,(ERR_OFFSET)
	JP ENTER_EDITOR

; Sets DATA_TOP=CPM_TPA_TOP, places 1Ah EOF sentinel at TEXT_LOW_END, sets CODE_START.
INIT_COMPILE_BOUNDS:
	LD HL,(CPM_TPA_TOP)
	LD (DATA_TOP),HL
	LD HL,(TEXT_LOW_END)
	LD (HL),1AH
	INC HL
	LD (CODE_START),HL
	RET

; Parses 1..4 hex digits from (DE) into HL (optional ',' prefix in PARSE_OPT_HEX_ARG).
PARSE_OPT_HEX_ARG:
	LD A,(DE)
	CP ','
	RET NZ
	INC DE
PARSE_HEX_WORD_AT_DE:
	LD A,(DE)
	CP 1AH
	RET Z
	CP ','
	RET Z
	LD HL,0000H
.hex_loop:
	LD A,(DE)
	CALL TOUPPER
	SUB '0'
	RET C
	CP 0AH
	JR C,.accum_hex
	SUB 07H
	CP 0AH
	RET C
	CP 10H
	RET NC
.accum_hex:
	ADD HL,HL
	ADD HL,HL
	ADD HL,HL
	ADD HL,HL
	OR L
	LD L,A
	INC DE
	JR .hex_loop

; --- 2873H: 'R' command -- compile if needed and execute at CODE_START ---
CMD_RUN:
	LD A,(COMPILE_MODE)
	INC A				; Compiled already in memory?
	CALL NZ,CMD_COMPILE
	XOR A
	LD (CMD_LINE),A
	CALL WRITE_STRINGZ
	db	'Running', 0DH, 0AH, 00H
	LD HL,(CODE_START)
JP_HL:
	JP (HL)

REENTER:
	XOR A
	JP INIT_IO

; --- 2893H: 'D' command -- list matching CP/M directory entries ---
CMD_DIR:
	LD A,3FH
	LD H,A
	LD L,A
	LD (DEFAULT_FCB_EXT),A
	LD (DEFAULT_FCB_EXT+1),HL
	CALL PARSE_AFN
	CALL CHECK_CMD_EOL
	LD DE,MON_DMA_BUF
	LD C,BDOS_SETDMA
	CALL CPM_BDOS
	LD DE,0000H
	LD C,BDOS_SFIRST		; C=BDOS_SFIRST / BDOS_SNEXT in .dir_loop
.dir_loop:
	PUSH DE
	CALL BDOS_FCB
	POP DE
	LD C,A
	INC A
	JR Z,.dir_done
	LD A,C
	ADD A,A
	ADD A,A
	ADD A,A
	ADD A,A
	ADD A,A
	LD C,A
	LD B,00H
	LD HL,MON_DMA_DIR_SYS
	ADD HL,BC
	BIT 7,(HL)
	JR NZ,.dir_next			; skip hidden/system files
	LD D,0FFH
	LD HL,MON_DMA_BUF
	ADD HL,BC
	INC E
	DEC E
	JR NZ,.print_entry
	LD A,(DEFAULT_FCB)
	OR A
	JR NZ,.got_drv
	PUSH HL				; if default drive, get current drive from BDOS
	PUSH DE
	LD C,BDOS_GETDRV
	CALL CPM_BDOS
	POP DE
	POP HL
	INC A
.got_drv:
	ADD A,40H
	CALL CON_OUT_A
	LD A,(CFG.SCREEN_WIDTH)
	DEC A
	LD E,0FFH
.cols_loop:
	INC E
	SUB 0FH
	JR NC,.cols_loop
.print_entry:
	CALL WRITE_STRINGZ
	db	': ', 00H
	LD B,0BH
.name_loop:
	INC HL
	LD A,(HL)
	AND 7FH				; strip high bits used for file attributes
	CALL CON_OUT_A
	LD A,B
	CP 04H
	LD A,' '
	CALL Z,CON_OUT_A
	DJNZ .name_loop
	DEC E
	JR Z,.row_end
	LD A,' '
	CALL CON_OUT_A
	JR .dir_next

.row_end:
	CALL WRITE_CRLF
.dir_next:
	LD C,BDOS_SNEXT
	JR .dir_loop

.dir_done:
	INC E
	DEC E
	JP NZ,WRITE_CRLF
	INC D
	RET Z
	CALL WRITE_STRINGZ
	db	'No file', 00H
	JP WRITE_CRLF

; --- 2933H: 'U' command -- switch default drive and/or CP/M user area ---
CMD_USER:
	CALL TOUPPER
	SUB 'A'
	JR C,.cur_drv
	CP 10H
	JR NC,.cur_drv
	INC DE
	JR .chk_user

.cur_drv:
	PUSH DE
	LD C,BDOS_GETDRV
	CALL CPM_BDOS
	POP DE
.chk_user:
	PUSH AF
	LD A,(DE)
	CP 1AH
	JR Z,.cur_user
	LD B,00H
.user_loop:
	LD A,(DE)
	SUB '0'
	JP C,WHAT_ERR
	CP 0AH
	JP NC,WHAT_ERR
	LD C,A
	LD A,B
	ADD A,A
	ADD A,A
	ADD A,B
	ADD A,A
	ADD A,C
	LD B,A
	INC DE
	LD A,(DE)
	CP 1AH
	JR NZ,.user_loop
	LD A,B
	JR .apply_user

.cur_user:
	LD E,0FFH
	LD C,BDOS_USER
	CALL CPM_BDOS
.apply_user:
	PUSH AF
	LD C,BDOS_RESET
	CALL CPM_BDOS
	POP AF
	LD E,A
	LD C,BDOS_USER
	CALL CPM_BDOS
	POP AF
	LD E,A
	LD C,BDOS_SELDSK
	CALL CPM_BDOS
	CALL WRITE_STRINGZ
	db	'Current drive is ', 00H
	LD C,BDOS_GETDRV
	CALL CPM_BDOS
	ADD A,'A'
	CALL CON_OUT_A
	CALL WRITE_STRINGZ
	db	', user ', 00H
	LD E,0FFH
	LD C,BDOS_USER
	CALL CPM_BDOS
	CP 0AH
	JR C,.user_ones
	PUSH AF
	LD A,'1'
	CALL CON_OUT_A
	POP AF
	SUB 0AH
.user_ones:
	ADD A,'0'
	CALL CON_OUT_A
	JP WRITE_CRLF

; --- 29CDH: 'M' command -- print free/code/data memory ranges ---
CMD_MEM:
	LD A,(COMPILE_MODE)
	INC A				; == CMODE_READY?
	JR Z,PRINT_COMPILE_MEM
	LD DE,(TEXT_LOW_END)		; if not compiled to memory, print free memory range only
	LD HL,(CPM_TPA_TOP)
PRINT_FREE_MEM:
	CALL WRITE_STRINGZ
	db	'Free: ', 00H
	JR PRINT_MEM_RANGE

PRINT_COMPILE_MEM:			; prints code/data memory ranges for COMPILE_MODE=1 or 2 (COM or FindErr)
	LD DE,(CODE_START)
	LD HL,(CODE_END)
	PUSH HL
	CALL WRITE_STRINGZ
	db	'Code: ', 00H
	CALL PRINT_MEM_RANGE
	POP DE
	LD HL,(DATA_PTR)
	PUSH HL
	CALL PRINT_FREE_MEM
	POP DE
	LD HL,(DATA_TOP)
	CALL WRITE_STRINGZ
	db	'Data: ', 00H
; Prints "<HL-DE> bytes (<DE>-<HL>)" memory range followed by CR+LF.
PRINT_MEM_RANGE:
	PUSH HL
	PUSH DE
	OR A
	SBC HL,DE
	CALL PRINT_DEC_5
	CALL WRITE_STRINGZ
	db	' bytes (', 00H
	POP HL
	CALL WRITE_HEX_WORD
	LD A,'-'
	CALL CON_OUT_A
	POP HL
	CALL WRITE_HEX_WORD
	LD A,')'
	CALL CON_OUT_A
WRITE_CRLF:
	CALL WRITE_STRINGZ
	db	0DH, 0AH, 00H
	RET

; --- 2A3EH: 'Z' command -- erase file on disk or clear workfile buffer ---
CMD_ZAP:
	CP 1AH
	JR Z,.zap_work
	LD HL,EXT_PAS
	CALL SET_DEFAULT_FCB_EXT
	CALL PARSE_AFN
	CALL CHECK_CMD_EOL
	LD HL,CONV_BUF
	LD B,0BH
.chk_wild:
	LD A,(HL)
	CP '?'
	JR NZ,.erase_file
	INC HL
	DJNZ .chk_wild
	CALL WRITE_STRINGZ
	db	'Are you sure', 00H
	CALL ASK_YES_NO
	RET NZ
.erase_file:
	CALL WRITE_STRINGZ
	db	'Erasing ', 00H
	CALL PRINT_DEFAULT_FCB_LN
	LD C,BDOS_DELETE
	CALL BDOS_FCB
	OR A
	RET Z
	JP PRINT_NO_SUCH_FILE

.zap_work:
	CALL PROMPT_SAVE_MODIFIED
	RET C
; Resets workfile FCB to WORK.PAS and clears text buffer + COMPILE_MODE.
RESET_WORKFILE:
	CALL SET_DEFAULT_WORK_FCB
CLEAR_TEXT_BUF:
	XOR A
	LD (TEXT_DIRTY),A
	LD H,A
	LD L,A
	LD (ERR_OFFSET),HL
	LD HL,(TEXT_LOW_START)
	LD (TEXT_LOW_END),HL
CLEAR_COMPILE_FLAG:
	XOR A				; CMODE_MEMORY
	LD (COMPILE_MODE),A
	RET

PRINT_UNCONFIGURED:
	CALL WRITE_STRINGZ
	db	0AH, '***** This is an unconfigured copy of PolyPascal *****', 0DH, 0AH, 0AH
	db	'You cannot run PolyPascal until it has been configured', 0DH, 0AH
	db	'for your specific computer system. To do that, run the', 0DH, 0AH
	db	'INSTALL program on the distribution disk.', 0DH, 0AH, 00H
	JR EXIT_CPM

; --- 2B7EH: 'Q' command -- prompt to save if dirty, then warm-boot CP/M ---
CMD_QUIT:
	CALL CHECK_CMD_EOL
	CALL PROMPT_SAVE_MODIFIED
	RET C
EXIT_CPM:
	JP CPM_WBOOT			; exit program (CP/M warm boot)

; Parses optional ",filename" (or uses WORK_FCB) and applies 3-char ext HL.
PARSE_EXT:
	LD A,(DE)
	CP 1AH
	JR Z,.use_work
	CP ','
	JR NZ,PARSE_FCB_WITH_EXT
.use_work:
	PUSH HL
	CALL PREP_WORK_FCB
	POP HL
SET_DEFAULT_FCB_EXT:
	PUSH DE
	LD DE,DEFAULT_FCB_EXT
	LD BC,0003H
	LDIR
	POP DE
	RET

PARSE_PAS_OR_WORK:
	CP 1AH
	JR Z,PREP_WORK_FCB

; --- 2BA5H ---
SET_EXT_PAS:
	LD HL,EXT_PAS
PARSE_FCB_WITH_EXT:
	CALL SET_DEFAULT_FCB_EXT
	LD C,00H
	JP PARSE_FCB

; --- 2BB0H ---
PREP_WORK_FCB:
	PUSH DE
	LD HL,WORK_FCB_SAV
	CALL LOAD_DEFAULT_FCB
	POP DE
	RET

LOAD_DEFAULT_FCB:
	LD DE,DEFAULT_FCB
	CALL COPY_12_BYTES
	LD B,18H
ZERO_B_BYTES:
	XOR A
.zero_loop:
	LD (DE),A
	INC DE
	DJNZ .zero_loop
	RET

ZERO_4_BYTES:
	LD B,04H
	JR ZERO_B_BYTES

SET_DEFAULT_WORK_FCB:
	LD HL,WORK_FCB
	JR COPY_TO_WORK_FCB

; --- 2BD0H ---
SAVE_WORK_FCB:
	LD HL,DEFAULT_FCB
COPY_TO_WORK_FCB:
	LD DE,WORK_FCB_SAV
	JR COPY_12_BYTES

COPY_WORK_TO_BAK_FCB:
	LD HL,WORK_FCB_SAV
	JR COPY_HL_TO_BAK_FCB

; --- 2BDDH ---
COPY_TO_BAK_FCB:
	LD HL,DEFAULT_FCB
COPY_HL_TO_BAK_FCB:
	LD DE,BAK_FCB
COPY_12_BYTES:
	LD BC,000CH
	LDIR
	RET

PRINT_DEFAULT_FCB:
	LD DE,DEFAULT_FCB

; Prints "D:NAME.EXT" for FCB in DE (using current drive if drive byte is 0).
PRINT_FCB_NAME:
	LD A,(DE)
	AND 7FH
	OR A
	JR NZ,.got_drv
	PUSH DE
	LD C,BDOS_GETDRV
	CALL CPM_BDOS
	POP DE
	INC A
.got_drv:
	ADD A,40H
	CALL CON_OUT_A
	LD A,':'
	CALL CON_OUT_A
	LD B,0BH
.char_loop:
	INC DE
	LD A,(DE)
	AND 7FH
	CP ' '
	CALL NZ,CON_OUT_A
	LD A,B
	CP 04H
	LD A,'.'
	CALL Z,CON_OUT_A
	DJNZ .char_loop
	RET

; Prints HL as 5-char right-aligned decimal (PRINT_DEC_5) or unpadded (PRINT_DEC).
PRINT_DEC_5:
	LD DE,0FFFBH
	JR PRINT_DEC_WIDTH

PRINT_DEC:
	LD DE,0FFFFH
PRINT_DEC_WIDTH:
	PUSH HL
	PUSH DE
	CALL WRITELN_PROLOGUE
	POP HL
	CALL WRITE_INTEGER
	RET

; Unsigned 8x8 -> 16-bit multiply: HL := A * E.
MUL_A_E_INTO_HL:
	LD D,00H
	LD L,D
	LD H,D
	LD B,08H	; repeat 8 times for 8 bits in A
.bit_loop:
	ADD HL,HL	; HL=HL*2, add to DE if next bit is set in A
	ADD A,A
	JR NC,.no_add
	ADD HL,DE
.no_add:
	DJNZ .bit_loop
	RET

	ENDMODULE			; MONITOR
