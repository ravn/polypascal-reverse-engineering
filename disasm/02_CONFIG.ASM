; ============================================================================
; 02_CONFIG.ASM -- System Entry, Editor Configuration & Key Tables (1F01H..20CFH)
; ============================================================================
; Layout documented from org/INSTALL.PAS (datarec / edofs), org/INSTCRT.PAS
; (stdkey), analysis/installer-doc.md (INSTALL.DOC), and org/PPAS.HLP.
; `edofs` (@0101H) = 1F01H; offsets below are relative to SYS_ENTRY (edofs).
; ============================================================================


; --- 1F01H (edofs+0000H): System entry point ---
SYS_ENTRY:
	JP	MONITOR.STARTUP

; --- 1F04H..1F05H (edofs+0003H): Replace prompt delay (INSTALL.PAS: rdelay) ---
	MODULE	EDITOR
KEYBIND_CFG:
REPLACE_DELAY:
	dw	03E8h			; 1000 decimal (typical 200..2000)

; --- 1F06H..2005H (edofs+0005H, 256 B): Alternate editor keyboard table ---
; Format: contiguous entries of [fn#][len][chars...], terminated by 00h.
; Function numbers (01h..2Ah) map into ED_JMP_TBL (2CA9H).
ALT_KEY_TBL:
	db	10h, 01h, 7Fh		; fn 10h (#16 ^H   Delete char left)        -> DEL
	db	12h, 02h, 11h, 7Fh	; fn 12h (#18 ^Q^H Delete to start of line) -> ^Q DEL
	db	00h			; end of alternate key table
	ds	248, 00h		; unused space in 256-byte altkey[0..255]

; --- 2006H..200BH (edofs+0105H, 6 B): Editor default flags ---
SCROLL_X_STEP:
	db	10h			; 16  -- side scroll step (xstep)
BACKUP_FLAG:
	db	0FFh			; YES -- create .BAK backup on save (backf)
INSERT_MODE_FLAG:
	db	0FFh			; YES -- INSERT mode on by default (insmf)
AUTO_INDENT_FLAG:
	db	0FFh			; YES -- AUTO-indent on by default (autof)
TABS_MODE_FLAG:
	db	00h			; NO  -- TABS mode off by default (tabsf)
ERR_MSG_MODE:
	db	02h			; 2   -- error message mode (errmod)

	ENDMODULE

; --- 200CH..202FH (edofs+010BH, 36 B): Default CP/M FCBs (drive + 8.3 name) ---
HLP_FCB:
	db	00h, 'PPAS    HLP'	; help file FCB (hlpstr)
ERM_FCB:
	db	00h, 'PPAS    ERM'	; error message file FCB (ermstr)
WORK_FCB:
	db	00h, 'WORK    PAS'	; default workfile FCB (wrkstr)

; --- 2030H..203BH (edofs+012FH, 12 B): Default file extensions ---
EXT_PAS:
	db	'PAS'			; default source text extension (pasext)
EXT_BAK:
	db	'BAK'			; backup extension (bakext)
EXT_COM:
	db	'COM'			; compiled binary extension (comext)
EXT_CHN:
	db	'CHN'			; chain binary extension (chnext)

; --- 203CH..20CFH (148 B): Standard WordStar-style editor keyboard table ---
; Format: [fn#][len][chars...], terminated by 00h (matches INSTCRT.PAS stdkey[1..42]).
	MODULE	EDITOR
STD_KEY_TBL:
	db	01h, 01h, 0Ah		; 01h: ^J    Help (Hjaelp)
	db	02h, 01h, 13h		; 02h: ^S    Char left (Tegn venstre)
	db	03h, 01h, 04h		; 03h: ^D    Char right (Tegn hoejre)
	db	04h, 01h, 01h		; 04h: ^A    Word left (Ord venstre)
	db	05h, 01h, 06h		; 05h: ^F    Word right (Ord hoejre)
	db	06h, 02h, 11h, 'S'	; 06h: ^Q^S  Start of line (Liniestart)
	db	07h, 02h, 11h, 'D'	; 07h: ^Q^D  End of line (Linieslut)
	db	08h, 01h, 05h		; 08h: ^E    Line up (Linie op)
	db	09h, 01h, 18h		; 09h: ^X    Line down (Linie ned)
	db	0Ah, 02h, 11h, 'E'	; 0Ah: ^Q^E  Top of screen (Toplinie)
	db	0Bh, 02h, 11h, 'X'	; 0Bh: ^Q^X  Bottom of screen (Bundlinie)
	db	0Ch, 01h, 12h		; 0Ch: ^R    Page up (Side op)
	db	0Dh, 01h, 03h		; 0Dh: ^C    Page down (Side ned)
	db	0Eh, 02h, 11h, 'R'	; 0Eh: ^Q^R  Start of text (Start text)
	db	0Fh, 02h, 11h, 'C'	; 0Fh: ^Q^C  End of text (Slut text)
	db	10h, 01h, 08h		; 10h: ^H    Delete char left / BS
	db	11h, 01h, 07h		; 11h: ^G    Delete char right
	db	12h, 02h, 11h, 'H'	; 12h: ^Q^H  Delete to start of line (Liniestart)
	db	13h, 02h, 11h, 'Y'	; 13h: ^Q^Y  Delete to end of line (Linieslut)
	db	14h, 01h, 14h		; 14h: ^T    Delete word right (Slet ord hoejre)
	db	15h, 01h, 19h		; 15h: ^Y    Delete line (Slet hel linie)
	db	16h, 01h, 0Dh		; 16h: ^M    New line / RETURN (Ny linie)
	db	17h, 01h, 09h		; 17h: ^I    Tab (Tabuler)
	db	18h, 01h, 0Eh		; 18h: ^N    Insert CR / split line (Indsaet CR)
	db	19h, 01h, 16h		; 19h: ^V    Toggle INSERT flag
	db	1Ah, 01h, 1Ah		; 1Ah: ^Z    Toggle AUTO flag
	db	1Bh, 01h, 02h		; 1Bh: ^B    Toggle TABS flag
	db	1Ch, 01h, 17h		; 1Ch: ^W    Toggle ADJUST flag
	db	1Dh, 02h, 11h, 'F'	; 1Dh: ^Q^F  Find string (Find streng)
	db	1Eh, 02h, 11h, 'A'	; 1Eh: ^Q^A  Find and replace (Soeg/erstat)
	db	1Fh, 01h, 0Ch		; 1Fh: ^L    Repeat last find/replace (Gentag)
	db	20h, 02h, 0Bh, 'B'	; 20h: ^K^B  Mark block begin (Blok start)
	db	21h, 02h, 0Bh, 'K'	; 21h: ^K^K  Mark block end (Blok slut)
	db	22h, 02h, 0Bh, 'Y'	; 22h: ^K^Y  Delete block (Slet blok)
	db	23h, 02h, 0Bh, 'C'	; 23h: ^K^C  Copy block (Kopier blok)
	db	24h, 02h, 0Bh, 'V'	; 24h: ^K^V  Move block (Flyt blok)
	db	25h, 02h, 0Bh, 'P'	; 25h: ^K^P  Print block (Print blok)
	db	26h, 02h, 0Bh, 'R'	; 26h: ^K^R  Read block from file (Laes blok)
	db	27h, 02h, 0Bh, 'W'	; 27h: ^K^W  Write block to file (Skriv blok)
	db	28h, 02h, 0Bh, 'H'	; 28h: ^K^H  Hide/clear block markers (Slet maerke)
	db	29h, 02h, 0Bh, 'D'	; 29h: ^K^D  Exit editor and save (Forlad editor)
	db	2Ah, 02h, 0Bh, 'X'	; 2Ah: ^K^X  Abort editor (Afbryd editor)
	db	00h			; end of standard key table

	ENDMODULE			; EDITOR
