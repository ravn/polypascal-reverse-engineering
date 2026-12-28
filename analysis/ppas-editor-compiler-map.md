# PolyPascal-80 V3.10 (`org/PPAS.COM`) — Complete Structural Map (`0100H..6FFFH`)

Status: `VERIFIED-BINARY` against `org/PPAS.COM` (`28,416` bytes, loaded at `0x0100..0x7000`).
Complete byte-identical modular Z80 disassembly: [disasm/PPAS.ASM](file:///Users/ravn/work/polypascal80-ghidra/disasm/PPAS.ASM) (verified via [tools/verify_ppas.sh](file:///Users/ravn/work/polypascal80-ghidra/tools/verify_ppas.sh)).

## 1. High-Level Memory Layout

| Load Range | Size (B) | Subsystem | Entry / Key Anchors |
|---|---:|---|---|
| `0100..1F00` | 7,680 | **Runtime library** | `0100: JP 1F01H`; `03AFH` inline-string print; `049FH` terminal/cursor helper; `148` RTL entries in [rtl_tables.py](file:///Users/ravn/work/polypascal80-ghidra/tp3-decompiler/tpdecomp/rtl_tables.py) |
| `1F01..20CF` | 463 | **System entry & config constants** | `1F01: JP 20D0H`; `2024..203BH`: default FCB `'WORK    PAS'` + extensions `'PAS'`, `'BAK'`, `'COM'`, `'CHN'` |
| `20D0..2B87` | 2,744 | **Monitor / Interactive shell** | `20D0H`: startup (`INITCHARIO`, cmdline check); `227FH..22AEH`: 16-command dispatch table; `274AH..278FH`: error printer (`Error ...`) |
| `2B88..2C39` | 178 | **Shared FCB / filename helpers** | `2B88H` (`PARSE_EXT`), `2BA5H` (`SET_EXT_PAS`), `2BB0H` (`PREP_WORK_FCB`), `2BDDH` (`COPY_FCB`), `2BECH` (`PRINT_FCB_NAME`) |
| `2C3A..3C2F` | 4,086 | **Screen editor** | `2C3AH`: `EDITOR_MAIN`; `2C85H`: edit loop; `2CA9H..2CFCH`: 42-cmd jump table; `3019H`: char insert; `36A7H`: status line; `3BD4H`: key read |
| `3C30..4A5F` | 3,632 | **Compiler: Init, Declarations & Types** | `3C30H`: `COMPILE_ENTRY`; `3CD3H`: `MAIN_PARSER`; `3D9CH`: decl dispatch; `3F77H` `LABEL`; `3FA0H` `CONST`; `41D4H` `TYPE`; `4213H` `VAR`; `4601H` `TYPE_SPEC` |
| `4A60..5527` | 2,760 | **Compiler: Statements & Built-in Procs** | `4A60H..4D81H`: 9 statement handlers; `5025H..5509H`: 35 built-in procedure handlers |
| `5528..5C50` | 1,833 | **Compiler: Expressions & Built-in Funcs** | `5528H` `EXPR_TOP`; `5579H` `REL_EXPR`; `5629H` `ADD_EXPR`; `56E5H` `MUL_EXPR`; `57D9H` `FACTOR`; `59F1H..5C43H`: 44 built-in function handlers |
| `5C51..61C5` | 1,397 | **Compiler: Lvalue, Subscript & Arg Helpers** | `5C51H`: `PAR_EXPR` / `ARG_EXPR` helpers (`5C51H`, `5C57H`, `5C60H`, `5C68H`, `5C70H`) |
| `61C6..6337` | 370 | **Compiler: Codegen Emitters & Overflow** | `61C6H` `EMIT_INLINE_BYTES` (78 calls); `61F8H..6212H` `EMIT_JP`/`CALL`/`LD`/`WORD`/`BYTE`; `623DH` `CHECK_MEM_OVERFLOW` |
| `6338..660A` | 723 | **Compiler: Symtab, COM Flush & Scanner** | `6338H` `SET_CODE_PTR`; `6373H` `FLUSH_COM_BUFFER` (BDOS `22H`); `64D0H` `MATCH_KW_TBL`; `64ECH` `MATCH_KW_EXACT`; `652EH` `SCAN_KW_TABLE`; `6585H..65E4H` token helpers |
| `660B..695D` | 851 | **Compiler: Lexer, Directives & Errors** | `660BH` `SKIP_WS_AND_COMMENTS` (`(* *)`, `{ }`, `{$...}`); `68A7H` `BDOS_WRAPPER`; `690AH`/`6910H`/`6916H`/`691CH`/`6923H` expect/error stubs; `6925H` `ERROR_ABORT` |
| `695D..6BC2` | 614 | **Pre-populated Built-in Symtab Image** | `0x0265` bytes copied by `LDDR` at `3CB7H` (reversed names: `INTEGER`, `CHAR`, `REAL`, `BOOLEAN`, `TEXT`, `BYTE`, `TRUE`, `FALSE`, `MAXINT`, `CON`/`TRM`/`KBD`/`LST`/`AUX`/`USR`, etc.) |
| `6BC3..6FFF` | 1,085 | **Keyword & Built-in Tables + Tail** | `6C04H..6C17H`: sub-table index; `6C19H..6F41H`: 126 high-bit-terminated reserved words & built-ins (`PROGRAM`..`MEM`) |

---

## 2. Compiler & Editor RAM Work Area (`7000H..728BH`, `VERIFIED-BINARY`)

- `7000H..707FH`: COM output sector DMA buffer (`LD DE, 7000H; LD C, 1AH` at `6380H`).
- `7080H`: Source line / token buffer (`IX` base in `COMPILE_ENTRY` `3C8EH` & `INITCHARIO` `2113H`).
- `7180H`: Compile mode flag (`0` = memory, `1` = `.COM` file).
- `7181H`: Compile error code (`ERROR_ABORT` `6925H`).
- `718CH` / `718EH` / `7194H`: Top-of-RAM / stack / heap bounds computed in `20D0H`.
- `7190H` / `7192H`: Source buffer start/end (`72C0H` initial).
- `7196H` / `71A3H`: Current workfile FCB & backup FCB (`2BB0H`, `2BDDH`).
- `71F8H` / `71FAH`: Editor gap-buffer pointers (`EDITOR_MAIN` `2C53H`).
- `720FH` / `7214H`: Saved `SP` for compiler (`3C30H`) and editor (`2C3AH`).
- `7211H` / `7215H` / `727BH` / `727DH` / `727FH`: Symbol table & codegen cursors (`3C38H..3CB1H`).

---

## 3. Default Workfile & File-Type Table (`2024H..203BH`)

- `2024H..202FH`: `00` + `'WORK    PAS'` — default CP/M FCB (`WORK.PAS`)
- `2030H..2032H`: `'PAS'` — default source file extension
- `2033H..2035H`: `'BAK'` — backup extension (previous version renamed on save)
- `2036H..2038H`: `'COM'` — standalone compiled binary (with runtime prefix)
- `2039H..203BH`: `'CHN'` — chain program (compiled binary without runtime prefix)

---

## 4. Monitor Command Dispatch Table (`227FH..22AEH`)

Each entry is 3 bytes: `ASCII_CMD`, `DW handler_addr`.

| Cmd | Handler | Role | Cmd | Handler | Role |
|---|---|---|---|---|---|
| `H` | `22B6H` | Help | `P` | `25E5H` | Program / Compile `.COM` |
| `L` | `235BH` | Load source | `O` | `25DFH` | Options |
| `S` | `244DH` | Save source | `F` | `268AH` | Find runtime error |
| `N` | `2574H` | New / Name workfile | `W` | `2597H` | Workfile / toggle |
| `D` | `2893H` | Directory listing | `R` | `2873H` | Run |
| `U` | `2933H` | User / status | `M` | `29CDH` | Memory / Main |
| `E` | `259FH` | Edit (`EDITOR_MAIN`) | `Z` | `2A3EH` | Zap |
| `C` | `26B5H` | Compile to memory (`3C30H`) | `Q` | `2B7EH` | Quit |

---

## 5. Screen Editor (`2C3AH..3C2FH`)

- **`2C3AH` (`EDITOR_MAIN`):** Sets `7214H=SP`, initializes gap-buffer bounds `71F8H..71FAH`, and enters the edit loop at `2C85H`:
  - `36A7H`: status line (`'PolyPascal-80   Line '`)
  - `36DCH`: screen/cursor update
  - `3BD4H`: read key (uses config-head key table at `0141H`..`01CDH`) -> if printable (`D != 0`), `JP 3019H` (`EDITOR_INSERT_CHAR`); otherwise dispatch via `2C9FH` (`LD HL,2CA7H; ADD HL,DE; ADD HL,DE; ...; JP (HL)`).
- **Command jump table (`2CA9H..2CE2H`, `cmd 1..29`):**
  `1->2D2BH`, `2->2D55H`, `3->2DC8H`, `4->2E3FH`, `5->2E67H`, `6->2EA0H`, `7->2EE6H`, `8->2EA5H`, `9->2EEBH`, `10->2E99H`, `11->2EDBH`, `12->2E8CH`, `13->2ED1H`, `14->2F28H`, `15->2F53H`, `16->30DCH`, `17->30E5H`, `18->3124H`, `19->3134H`, `20->3140H`, `21->3165H`, `22->2FE7H`, `23->2FB5H`, `24->309EH`, `25->2FA4H`, `26->2FABH`, `27->2FB0H`, `28->3524H`, `29->316EH`.

---

## 6. Compiler Subsystems (`3C30H..6F41H`)

### Declarations, Types & Expressions
- `3C30H` (`COMPILE_ENTRY`) -> `3CD3H` (`MAIN_PARSER`) -> `3D7BH` (`SCOPE_FRAME`) & `3D9CH` (`DECL_DISPATCH`):
  - `01` -> `3F77H` (`DECL_LABEL`), `02` -> `3FA0H` (`DECL_CONST`), `03` -> `41D4H` (`DECL_TYPE`), `04` -> `4213H` (`DECL_VAR`), `07` -> `OVERLAY` stub (`CALL 1C53H`), `08` (`3F47H`) -> `PROC_FUNC_OR_BEGIN` (`4223H` `PARSE_VAR_OR_PARAMS`, `4601H` `PARSE_TYPE_SPEC`).
- **Expressions:** `5528H` (`EXPR_TOP`) -> `5579H` (`REL_EXPR`, `6D17H`) -> `5629H` (`ADD_EXPR`, `6D0AH`) -> `56E5H` (`MUL_EXPR`, `6CF1H`) -> `57D9H` (`FACTOR`).
- **Codegen & Lexer:** `61C6H` (`EMIT_INLINE_BYTES`, 78 calls), `61F8H..6212H` (`EMIT_JP`/`CALL`/`LD_BC`/`LD_DE`/`LD_HL`/`WORD`/`BYTE`), `623DH` (`CHECK_MEM_OVERFLOW`), `6373H` (`FLUSH_COM_BUFFER`), `652EH` (`SCAN_KW_TABLE`), `660BH` (`SKIP_WS_AND_COMMENTS`), `6916H`/`691CH`/`6923H` (expect/error stubs, 134 calls), `6925H` (`ERROR_ABORT`).

### Statement Keyword Handlers (`6CAEH..6CE5H`)

| Keyword | Handler | Keyword | Handler | Keyword | Handler |
|---|---|---|---|---|---|
| `BEGIN` | `4A60H` | `REPEAT` | `4B35H` | `GOTO` | `4D0FH` |
| `IF` | `4AD8H` | `FOR` | `4B54H` | `WITH` | `4D37H` |
| `WHILE` | `4B0DH` | `CASE` | `4C0AH` | `CODE` | `4D81H` |

### Built-in Procedure & Function Handlers (`6D2AH..6F41H`)

- **Procedures:** `ASSIGN` (`5025H`), `RENAME` (`5048H`), `ERASE` (`5053H`), `CHAIN` (`505BH`), `EXECUTE` (`5060H`), `SEEK` (`506EH`), `FLUSH` (`508DH`), `RESET` (`509BH`), `REWRITE` (`50A0H`), `CLOSE` (`50BDH`), `READLN` (`5114H`), `READ` (`5115H`), `WRITELN` (`51C9H`), `WRITE` (`51CAH`), `BLOCKREAD` (`52F8H`), `BLOCKWRITE` (`52FDH`), `DELETE` (`5339H`), `INSERT` (`535AH`), `STR` (`538DH`), `VAL` (`53F5H`), `GOTOXY` (`5440H`), `RANDOMIZE` (`5456H`), `NEW` (`545CH`), `MARK` (`547BH`), `RELEASE` (`5480H`), `ALLOCATE` (`5496H`), `OVDRIVE` (`54B4H`), `MOVE` (`54C0H`), `FILL` (`54D5H`), `EXIT` (`54F2H`), `HALT` (`54F8H`), `PORT` (`54FEH`), `SPTR` (`5509H`), `BIOS` (`5B97H`), `BDOS` (`5BCCH`).
- **Functions:** `SQR` (`59F1H`), `ABS` (`5A02H`), `SQRT` (`5A16H`), `SIN` (`5A1BH`), `COS` (`5A20H`), `ARCTAN` (`5A25H`), `LN` (`5A2AH`), `EXP` (`5A2FH`), `INT` (`5A34H`), `FRAC` (`5A39H`), `TRUNC` (`5A4FH`), `ROUND` (`5A54H`), `PWRTEN` (`5A65H`), `SUCC` (`5A6DH`), `PRED` (`5A70H`), `LO` (`5A7AH`), `HI` (`5A84H`), `SWAP` (`5A8FH`), `ODD` (`5A9AH`), `KEYPRESS` (`5AA5H`), `ORD` (`5AAAH`), `CHR` (`5ABEH`), `PTR` (`5AC4H`), `LEN` (`5AD0H`), `POS` (`5AE0H`), `COPY` (`5AEEH`), `CONCAT` (`5B0FH`), `RANDOM` (`5B2AH`), `IORES` (`5B42H`), `EOF` (`5B47H`), `SEOF` (`5B53H`), `SEOLN` (`5B58H`), `EOLN` (`5B5DH`), `POSITION` (`5B70H`), `LENGTH` (`5B78H`), `MEMAVAIL` (`5B92H`), `BIOS` (`5B97H`), `BIOSB` (`5B98H`), `BDOS` (`5BCCH`), `BDOSB` (`5BCDH`), `ADDR` (`5BEFH`), `SIZE` (`5C16H`), `PORT` (`5C38H`), `SPTR` (`5C43H`).

*(Full symbol table exported to [symbols/PPAS_SYSTEM.SYM](file:///Users/ravn/work/polypascal80-ghidra/symbols/PPAS_SYSTEM.SYM).)*
