; ============================================================================
; PolyPascal-80 V3.10 (CP/M-80 Z80) -- Complete Disassembly of org/PPAS.COM
; ============================================================================
; Byte-identical target: org/PPAS.COM (28,416 bytes, 0100H..6FFFH)
; Assembler: sjasmplus
; Verification: ./tools/verify_ppas.sh
; ============================================================================

	DEVICE	NOSLOT64K

	IFDEF	FIX_SCROLL_STATUS
ED_SHIFT	equ	3
	ELSE
ED_SHIFT	equ	0
	ENDIF

	IFNDEF	NO_MODINT_FIX
	DEFINE	MODINT_FIX
RTL_MOD_SHIFT	equ	0
	ELSE
RTL_MOD_SHIFT	equ	-2
	ENDIF

	IFNDEF	NO_INSET_FIX
	DEFINE	INSET_FIX
RTL_INSET_SHIFT	equ	0
	ELSE
RTL_INSET_SHIFT	equ	-8
	ENDIF

RTL_SHIFT	equ	RTL_MOD_SHIFT + RTL_INSET_SHIFT

	include	"PPAS_EQU.INC"

	org	0100h

	include	"01_RUNTIME.ASM"	; Runtime Library & INSTALL Config Head (0100H..1F00H)
	ASSERT	$ == 1F01h + RTL_SHIFT
	include	"02_CONFIG.ASM"		; System Entry, Editor Keybindings & Workfile Strings (1F01H..20CFH)
	ASSERT	$ == 20D0h + RTL_SHIFT
	include	"03_MONITOR.ASM"	; Interactive Monitor & Shared FCB Helpers (20D0H..2C39H)
	ASSERT	$ == 2C3Ah + RTL_SHIFT
	include	"04_EDITOR.ASM"		; Screen Editor & 42-Entry Command Dispatch (2C3AH..3C2FH)
	ASSERT	$ == 3C30h + RTL_SHIFT + ED_SHIFT
	include	"05_COMPILER_DECL.ASM"	; Compiler: Entry, Scopes, Declarations & Types (3C30H..4A5FH)
	ASSERT	$ == 4A60h + RTL_SHIFT + ED_SHIFT
	include	"06_COMPILER_STMT.ASM"	; Compiler: Statements & 35 Built-in Procedures (4A60H..5527H)
	ASSERT	$ == 5528h + RTL_SHIFT + ED_SHIFT
	include	"07_COMPILER_EXPR.ASM"	; Compiler: Expressions, 44 Built-in Functions & Lvalues (5528H..61C5H)
	ASSERT	$ == 61C6h + RTL_SHIFT + ED_SHIFT
	include	"08_COMPILER_GEN.ASM"	; Compiler: Codegen Emitters, Symtab, Lexer & Errors (61C6H..695DH)
	ASSERT	$ == 695Eh + RTL_SHIFT + ED_SHIFT
	include	"09_TABLES.ASM"		; Pre-populated Symtab Image & Keyword/Built-in Tables (695EH..6FFFH)

PPAS_END:
	ASSERT	PPAS_END == 7000h
	SAVEBIN	"../work/ppas_rebuilt.com", 0100h, PPAS_END - 0100h

	include	"10_WORKRAM.ASM"	; Uninitialized Work RAM Layout (7000H..72C0H)
