# PolyPascal-80 V3.10 — Editorens arkitektur (`MODULE EDITOR`)

Teknisk gennemgang af skærmeditoren i [`disasm/04_EDITOR.ASM`](../disasm/04_EDITOR.ASM) (`2C3AH..3C2FH`), hukommelseslayoutet i [`disasm/03_MONITOR.ASM`](../disasm/03_MONITOR.ASM#L11-L27) og arbejds-RAM i [`disasm/10_WORKRAM.ASM`](../disasm/10_WORKRAM.ASM).

Editoren er **håndskrevet, tæt optimeret Z80-assembly** (bl.a. `12` `EXX`-instruktioner, `238` `JR`-hop, `9` `LDIR`, `5` `LDDR`, `5` `CPIR` og `0` compiler-idiomer som `BIT 0,L`).

---

## 1. Hukommelseslayout: Gap-buffer og shadow-skærm

Ved opstart skærer [`STARTUP`](../disasm/03_MONITOR.ASM#L11-L27) RAM oppefra og ned under `CPM_TPA_TOP`:

```text
CPM_TPA_TOP     <- SP (1 KB stak reserveret: -1024 / 0FC00H)
MEM_TOP         = CPM_TPA_TOP - 1024
SCR_BUF_START   = MEM_TOP - (CFG.SCREEN_WIDTH * CFG.SCREEN_HEIGHT)  ; shadow-skærmbuffer
TEXT_MAX        = SCR_BUF_START - CFG.SCREEN_WIDTH                  ; 1-linjes FLUSH_ROW-arbejdsbuffer
...
ED_BUF_END      <- slut på øvre gap-halvdel (under TEXT_MAX)
ED_GAP_END      <- start på tekst *efter* markøren (vokser op/ned)
  [   GAP   ]   <- fri plads omkring markøren
TEXT_END        <- slut på tekst *før* markøren (markørpositionen!)
TEXT_START      <- start på kildeteksten (over ERM_BUF)
```

### Sådan virker gap-bufferen
- Teksten før markøren ligger sammenhængende i `[TEXT_START .. TEXT_END)`.
- Teksten efter markøren ligger sammenhængende i `[ED_GAP_END .. ED_BUF_END)`.
- At flytte markøren 1 tegn til venstre ([`MOVE_LEFT_TO`](../disasm/04_EDITOR.ASM#L179)) eller højre ([`MOVE_RIGHT_TO`](../disasm/04_EDITOR.ASM#L253)) flytter tegn byte-for-byte over gabet med Z80's skyggeregisterbank (`EXX`: `HL'`/`DE'`/`BC'`) for at holde styr på både kilde, destination og `ED_COL` / `ED_LINE_NUM` / `ED_ROW` samtidig.
- Indsættelse og sletning ved markøren er derfor $O(1)$ (`TEXT_END` eller `ED_GAP_END` flyttes blot 1 byte).

---

## 2. Hovedløkke og 42-indgangs hoppetabel

Hovedløkken [`LOOP`](../disasm/04_EDITOR.ASM#L50-L71) bruger et klassisk Z80-dispatch-trick:

1. Pusher sin egen startadresse (`LD HL,LOOP; PUSH HL`), så enhver kommandohandler blot afslutter med `RET` tilbage til løkken.
2. Opdaterer statuslinjen (`STATUS_LINE`), opdaterer skærmen (`SCREEN_UPD`), og læser næste tast (`READ_KEY` -> `D=0, E=kommando 1..42` eller `D!=0, E=ASCII-tegn`).
3. Hvis tegn: hopper til `INSERT_CHAR`.
4. Hvis kommando `1..42`: slår op i [`JUMP_TBL`](../disasm/04_EDITOR.ASM#L73-L115) via `EDITOR_JUMP_TBL - 2 + 2*E` og hopper direkte ind med `JP (HL)`.

Tastebindingerne ligger i `ED_STDKEY` (42 WordStar-sekvenser) og `ED_ALTKEY` (256-byte brugerpatchbar tabel fra `INSTALL.COM`) i [`02_CONFIG.ASM`](../disasm/02_CONFIG.ASM).

---

## 3. Inkrementel skærmopdatering og shadow-diffing

På en 4 MHz Z80 over seriel terminal (9600 baud) må tastetryk ikke blokere på fuld skærmoptegning:

- **1-linjes diffing ([`FLUSH_ROW0`](../disasm/04_EDITOR.ASM#L2239) / [`FLUSH_ROW`](../disasm/04_EDITOR.ASM#L2241)):**
  - Editoren bygger først den nye skærmlinje `D` i arbejdsbufferen ved `TEXT_MAX`.
  - `FLUSH_ROW` sammenligner linjen mod shadow-bufferen ved `SCR_BUF_START + D * CFG.SCREEN_WIDTH`.
  - Hvis hele linjen er identisk, sendes **0 bytes** til terminalen; ellers sendes kun den ændrede del med `CRT_GOTOXY` og opdaterer shadow-bufferen.
- **Interleaved gentegning ([`REDRAW_STEP`](../disasm/04_EDITOR.ASM#L2341) + [`READ_KEY`](../disasm/04_EDITOR.ASM#L2467)):**
  - `READ_KEY` poller `KEYPRESS` mellem hver linje (`ED_REDRAW_ROW` `0..CFG.SCREEN_HEIGHT-1`).
  - Så snart brugeren trykker på en tast, afbrydes gentegningen øjeblikkeligt, tasten behandles, og resten af skærmen tegnes først færdig i næste pause.

---

## 4. Blokmarkering

- Blokmarkører lagres som kontroltegnet `1FH` direkte i tekststrømmen (`ED_BLK_START`, `ED_BLK_END`).
- [`FIND_BLOCK`](../disasm/04_EDITOR.ASM#L1422) scanner teksten for gyldige start/slut-markører og returnerer `DE = start`, `HL = slut` (eller `CF = 1` + editorfejl `04h`).
