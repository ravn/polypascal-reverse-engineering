# COMPAS -> PolyPascal-80 (Z80 / CP/M-80) familiekortlægning

Undersøgelse af COMPAS / PolyPascal-familien på Z80/CP/M-80 baseret på:
- [datamuseum.dk/wiki/PolyPascal](https://datamuseum.dk/wiki/PolyPascal) (`VERIFIED-BY-ARCHIVE-PAGE`, hentet 2026-12-31)
- [datamuseum.dk/wiki/Bits:Keyword/LANGUAGES/PASCAL](https://datamuseum.dk/wiki/Bits:Keyword/LANGUAGES/PASCAL) (`VERIFIED-BY-ARCHIVE-PAGE`, hentet 2026-12-31; UCSD Pascal, Pascal/MT+ og øvrige ikke-beslægtede Pascals udeladt)
- Binær analyse af hentede og lokale `.COM`-filer via [`tools/analyze_family.py`](../tools/analyze_family.py) (`VERIFIED-BINARY`)

---

## 1. Historisk stamtræ (`VERIFIED-BY-ARCHIVE-PAGE`)

Ifølge DDHFwiki-artiklen *PolyPascal*:

```text
Blue Label Software (BLS) Pascal  (Nascom 2, kassettebånd / ROM, Anders Hejlsberg, 1981)
  │
  ▼
COMPAS Pascal  (Common Pascal Language System, PolyData MicroCenter ApS, 1982)
  ├─ COMPAS 1      (Z80 CP/M-80; fuldskærmseditor med Escape-skift mellem tekst/kommando)
  ├─ COMPAS 2.x    (2.1 / 2.13 / 2.20 / 2.21; statuslinje, søg/erstat, blokke; 2.2: HELP + overlays)
  ├─ COMPAS 3.0x   (3.01 / 3.02 / 3.03; også portet til 8086 / CP/M-86)
  │    │
  │    ├──(Borland-forgrening fra v3.02, 1983)──▶ Turbo Pascal 1.00 -> 2.00 -> 3.00 -> 3.01
  │    │                                          (WordStar-taster i editoren; CP/M-80 + CP/M-86 + MS-DOS)
  │    │
  │    └──(PolyData-linjen: ICL/Comet, RC700/Piccoline, Butler, JET80)
  │         └─ COMPAS 3.07 (CP/M-86, Piccoline)
  │              │
  │              ▼  (navneændring juli 1984 pga. forveksling med Data Compas A/S)
  │         PolyPascal 3.10  (PolyPascal-80 for CP/M-80 / Z80; PolyPascal-86 for CP/M-86 / MS-DOS)
  │           └─ nye features i 3.10: ensartet behandling af logiske enheder (CON:, LST:) og diskfiler,
  │              argcnt / argstr(n), brugerdefineret fejlhandler, cbreak-variabel
  │              └─ PolyPascal 3.11 (1985, fejlrettelsesrelease)
```

---

## 2. Katalog fra `Bits:Keyword/LANGUAGES/PASCAL` (`VERIFIED-BY-ARCHIVE-PAGE`)

Listen nedenfor indeholder **kun** COMPAS-, PolyPascal- og BLS-indgange fra `Bits:Keyword/LANGUAGES/PASCAL` (i alt 57 familie-indgange på siden når Turbo Pascal-disketter tælles med; UCSD Pascal, Pascal/MT+ osv. er udeladt).

### 2.1 CP/M-80 (Z80) disketter og arkiver (primært mål)

| Bits ID | Beskrivelse på Datamuseum | Medie / størrelse | Binær status i repo |
|---|---|---|---|
| `Bits:30005838` | CP/M 58K v. 2.2 med COMPAS Pascal 2.13DK (RC700) | IMAGEDISK 236.304 B | `aa/cpm/cd/cd986c61d` mangler `COMPAS.COM` i udgravningen |
| `Bits:30005754` | SW1329/D8 COMPAS Pascal v2.20 (RC703) | IMAGEDISK 176.503 B | `aa/cpm/35/35b0148ff` har kun RCKALK/NZ-filer i udgravningen |
| `Bits:30003073` | SW1729 COMPAS Pascal v2.20 installationsdiskette til Piccolo | BINARY 319.488 B | `aa/cpm/8f/8fdb95fef` har kun `HOST.COM`/`TERMSET.COM` |
| `Bits:30004190` | COMPAS Pascal v.2.2 (Comet) | IMAGEDISK 170.169 B | `aa/cpm/d0/d0280043e` har andre filer (`COMUS.COM`, `ORDEDIT.OBJ`...) |
| `Bits:30005839` | COMPAS Pascal v. 2.20 (RC855) | IMAGEDISK 1.018.169 B | `aa/cpm/b0/b08317095` er CP/M-86 (`ASM86.CMD`, `CPM.SYS`) |
| `Bits:30005253` | COMPAS Pascal v2.21 til CR7 | IMAGEDISK 505.002 B | **Hentet** (`893ff3fc5`, 27.904 B — *internt banner = V3.02!*) |
| `Bits:30005254` | COMPAS Pascal v3.02 arbejdsdiskette til CR7 | IMAGEDISK 80.937 B | **Hentet** (`ba4326ffa`, 27.904 B — internt banner V3.02) |
| `Bits:30004189` | COMPAS Pascal v3.02 til CR7 | IMAGEDISK 257.915 B | `aa/cpm/4e/4e609f9ab` har kun CP/M-værktøjer |
| `Bits:30004602` | COMAL-80 version 1.8 og COMPAS-80 V3.02 | (ikke i PASCAL-tabellen, fundet i `/aa/cpm/`) | **Hentet** (`86dc56e95`, 27.904 B — *internt banner = V3.03, identisk med JET80!*) |
| `Bits:30002857` | COMPAS-80 V3.03 for JET80 CP/M | BINARY 819.200 B | Cached (`86dc56e95`, 27.904 B) |
| `Bits:30004605` | COMPAS Pascal version 3.03 (Butler) | IMAGEDISK 650.088 B | Cached (`eaad685c2`, 27.904 B) |
| `Bits:30005707` | COMPAS 3.03 og PolyPascal 3.10 (Butler) | IMAGEDISK 220.828 B | Cached som rå `.imd` (`archive_cache/Bits30005707_pascal.imd`) |
| `Bits:30003287` | PolyPascal v. 3.10 med eksempler for RC700 | BINARY 370.688 B | `org/PPAS.COM` (`5f5962397`, 28.416 B) |
| `Bits:30005922` | PolyPascal 3.10 (RC700) | IMAGEDISK 298.575 B | Cached (`7d4890f57`, 28.416 B) |
| `Bits:30003066` | PolyPascal-80 v. 3.10 - Piccolo | BINARY 328.704 B | Cached (`e72cf7502`, 28.416 B) |
| `Bits:30004325` | PolyPascal vers. 3.10 for Butler | IMAGEDISK 272.982 B | Cached (`662d86116`, 28.416 B) |
| `Bits:30002863` | PolyPascal-80 V3.10 for JET80 CP/M | BINARY 819.200 B | Cached (`29b528571`, 28.416 B) |
| `Bits:30004403` / `30004404` | PolyPascal 3.10 disk 1 & 2 for Apple II CP/M-80 | BINARY 143.360 B × 2 | Ikke udgravet på Datamuseum (kræver CP/M-disklæser) |

### 2.2 Manualer i `Bits:Keyword/LANGUAGES/PASCAL` (`VERIFIED-BY-ARCHIVE-PAGE`)

- `Bits:30006299` — Blue Label Software Pascal Manual (1981)
- `Bits:30009718` — Blue Label Software Pascal Brugermanual
- `Bits:30002968` — COMPAS Pascal v2.1 bruger- og programmeringsmanual (1983-03-01)
- `Bits:30005250` — Addendum til COMPAS V2.1 manualer (1983)
- `Bits:30009398` — COMPAS Pascal Program Development System - Version 3.0 (1983)
- `Bits:30010553` — COMPAS - C-FILE - COMPAS Pascal File Access Manager - Version 1.0 (1984)
- `Bits:30003926` — SW1402 PolyPascal v3.11 brugervejledning (1985, cached i `docs/manuals/`)
- `Bits:30005317` / `30005318` — PolyPascal-86 Supplementary Documentation / Installation Notes (1985, cached i `archive_cache/`)

### 2.3 CP/M-86 / MS-DOS søsterudgaver (uden for Z80-scope, kun reference)

- `Bits:30002787` (SW1602 COMPAS Pascal V3.07 Rel 1.1), `Bits:30009529` (PolyPascal 3.10 DANSK, CP/M-86, `PPAS.CMD` cached), `Bits:30004539` / `30003934` (SW1402 PolyPascal 3.10/3.11 Piccoline), `Bits:30002683` (PolyPascal-86 v3.11 Piccoline), `Bits:30003938` (SW1502 PolyPascal 3.10 RC Partner), `Bits:30003927` (PolyPascal 3.10 Business Edition MS-DOS), `Bits:30005447` (PolyPascal-86 v3.11 MS-DOS), `Bits:30008413` (PolyPascal til Turbo Pascal konverter MS-DOS).

### 2.4 Ekstern netsøgning & erhvervede BLS Pascal-binærer (2026-12-31)

- **Netsøgning (Google / Internet Archive / GitHub):** Ingen CP/M-80 / Z80-udgave af COMPAS 3.07 (eller 3.04–3.06 / PolyPascal-80 3.11) fundet uden for Datamuseum.dk; `Bits:30002787` COMPAS 3.07 er udelukkende CP/M-86 (RC759 Piccoline).
- **BLS Pascal 1981 (erhvervet til `archive_cache/bls_pascal/`):** `BLSPAS.COM` (v1.0, 48.270 B, fra `davidly/cpm_compilers`), `Blspas.nas` (v1.2, 12.288 B dekodet ved `0x1000..0x3FFF`, fra `nascomhomepage.com`), og `blspascal13.nas` (v1.3, 12.288 B dekodet ved `0x1000..0x3FFF`, fra `nascomhomepage.com`).

---

## 3. Binær sammenligning af Z80-compilere (`VERIFIED-BINARY`)

Kørt med `.venv/bin/python tools/analyze_family.py`:

| Version / kilde | Størrelse | SHA-9 | `edofs` | `pstwd` | `build_id` | Installeret terminal |
|---|---:|---:|---:|---:|---:|---|
| COMPAS 3.02 (`30005253`, mærket "v2.21") | 27.904 | `893ff3fc5` | `0x202A` | `0x0000` | `e7b48905a` | `CR ANSI BASAL` |
| COMPAS 3.02 (`30005254`, CR7) | 27.904 | `ba4326ffa` | `0x202A` | `0x0000` | `9f0827ac7` | `*** CR ANSI ***` |
| COMPAS 3.03 (`30004602`, mærket "V3.02") | 27.904 | `86dc56e95` | `0x202A` | `0x0000` | `3d1084d21` | `AMPEX 230 (emulering: D150E)` |
| COMPAS 3.03 (`30002857`, JET80) | 27.904 | `86dc56e95` | `0x202A` | `0x0000` | `3d1084d21` | `AMPEX 230 (emulering: D150E)` |
| COMPAS 3.03 (`30004605`, Butler) | 27.904 | `eaad685c2` | `0x202A` | `0x0000` | `83d6a2f11` | `BUTLER` |
| PolyPascal 3.10 (`org/PPAS.COM`) | 28.416 | `5f5962397` | `0x1F01` | `0x9090` | `27bf5fa83` | `Regnecentralen RC-702/RC-703` |
| PolyPascal 3.10 (4 varianter i `ppas_variants/`) | 28.416 | *(diverse)* | `0x1F01` | `0x9090` | `27bf5fa83` | RC-702/703, Butler, AMPEX 210 |
| `org/INSTALL.COM` (kompileret med PPAS) | 34.176 | `ba5050064` | `0x1EFF` | `0x0000` | `c8f590be3` | `IBM PC with Baby Blue II` |
| Turbo Pascal 1.00 (`tp100/TURBO.COM`) | 28.160 | `75acbac08` | `0x1D76` | `0x1234` | `87555b5f9` | *(eget config-layout)* |
| Turbo Pascal 2.00 (`tp200/turbo.com`) | 30.464 | `91375cc20` | `0x1FC9` | `0xABCD` | `54f18dce1` | *(eget config-layout)* |
| Turbo Pascal 3.00 (`tp300/turbo.com`) | 30.848 | `89e65bd28` | `0x20E2` | `0xABCD` | `06925a11b` | *(eget config-layout)* |
| Turbo Pascal 3.01 (`tp301/TURBO.COM`) | 30.720 | `b4b36f58f` | `0x20E3` | `0xABCD` | `775114469` | *(eget config-layout)* |

### Hovedfund (`VERIFIED-BINARY`)

1. **COMPAS 3.02 og 3.03 er næsten identiske i runtime-præfikset:**
   - Begge er `27.904` bytes, har `edofs = 0x202A` (7.978 B runtime-præfiks) og banner `Copyright (C) 1983 Poly-Data microcenter ApS`.
   - Mellem `COMPAS 3.02` (`ba4326ffa`) og `COMPAS 3.03` (`86dc56e95`) er **7.972 / 7.978 bytes (99,9%)** af runtime-præfikset identiske (de få bytes skyldes konfigurationsfelter der ligger lidt anderledes end i V3.10).
   - Bemærk også at to Datamuseum-disketter har afvigende etiketter i forhold til indholdet: `Bits:30005253` ("v2.21") indeholder `COMPAS-80 V3.02`, og `Bits:30004602` ("V3.02") indeholder `COMPAS-80 V3.03` byte-for-byte identisk med `Bits:30002857`.

2. **Stort strukturskifte mellem COMPAS 3.03 og PolyPascal 3.10:**
   - Runtime-præfikset skrumpede med 297 bytes (`edofs` flyttede fra `0x202A` til `0x1F01`), mens den samlede `.COM`-fil voksede fra `27.904` til `28.416` bytes (+512 B).
   - `pstwd`-magien ved `0x03..0x04` blev indført som `$9090` (INSTALL-lås), mens Turbo Pascal bruger `$1234` (TP 1.00) og `$ABCD` (TP 2.00–3.01).
   - Rå byte-sammenligning ved faste adresser mellem COMPAS 3.03 og PolyPascal 3.10 giver kun `6,8%` (`519/7681`), og mod Turbo Pascal 3.00 kun `6,5%` (`499/7681`), fordi rutineadresser og dataområder blev omrokeret ved omskrivningen til 3.10.

3. **`org/INSTALL.COM` (`edofs = 0x1EFF`) er fra en tidlig PolyPascal-80-build — ikke COMPAS:**
   - Tidligere var det en hypotese om `org/INSTALL.COM` stammede fra COMPAS-80 eller en ældre PolyPascal-80.
   - Sammenligning med 2-byte forskydning (`shift -2`) viser **5.759 / 7.168 bytes (80,3%) eksakt match** mod `org/PPAS.COM` i `0x0200..0x1E00`, mens den kun matcher ~6,8% mod COMPAS 3.02/3.03. `org/INSTALL.COM` blev altså kompileret med en lidt tidligere PolyPascal-80-build (hvor runtime var 2 bytes kortere).

4. **PolyPascal 3.10 `body_id`-splittet (`f95b292b7` vs `ba33aae40`) er opklaret (`SOLVED`):**
   - Tidligere dokumenteret som "13,9 KB forskel koncentreret omkring `0x3400+`".
   - Hele forskellen i hele den 28.416 B store fil er **én enkelt 3-byte fejlrettelse** i [`SCROLL_DEL_LINE`](../disasm/04_EDITOR.ASM#L1905) (`373FH` i `04_EDITOR.ASM`), når en terminal mangler `DELLIN` og scroller med `CRLF`:
     - `org/PPAS.COM` + RC700 (`7d4890f57`): `16 00` (`LD D, 00H`) — `STATUS_MODE` (`720FH`) nulstilles ikke, selvom statuslinjen på linje 0 scroller ud af toppen.
     - Piccolo + Butler + JET80: `AF 32 0F 72 57` (`XOR A; LD (STATUS_MODE),A; LD D,A`, **+3 bytes**) — tvinger gentegning af statuslinjen.
   - Med `shift +3` fra `0x3644..0x6E44` er **0 bytes** uforklarede (`1.441` rå forskelle skyldes udelukkende +3-byte adresserelokering). [`disasm/`](../disasm/) bygger nu **begge** binærer byte-identisk via `IFDEF FIX_SCROLL_STATUS` (verificeret i `./tools/verify_ppas.sh`).

### Adresse-maskeret Z80 instruktionssammenligning per modul (`VERIFIED-BINARY`)

Ved at bruge `z80_insn_token` fra [`tools/match_tp_rtl.py`](../tools/match_tp_rtl.py) (maskerer 16-bit adresser/konstanter som `nn` og relative hop som `r8`) på hvert kodemodul i [`disasm/`](../disasm/) elimineres adresseforskydninger fuldstændigt (`PPAS Piccolo`-kontrollen rammer **97,7–100,0%**). Tabellen viser hvor stor en andel af unikke 6-instruktionssekvenser i `org/PPAS.COM` der genfindes i hver søsterbinær:

| `disasm/`-modul | Sekv. | BLS 1.0 (1981) | BLS 1.2 (1981) | BLS 1.3 (1981) | COMPAS 3.02 | COMPAS 3.03 | PPAS Piccolo | TP 1.00 | TP 2.00 | TP 3.00 | TP 3.01 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `01_RUNTIME` | 4.302 | **21,5%** | **21,2%** | **21,9%** | 77,6% | 77,6% | 100,0% | 68,9% | 68,2% | **88,6%** | **88,6%** |
| `03_MONITOR` | 1.676 | 2,7% | 2,1% | 2,0% | **52,1%** | **52,1%** | 100,0% | 15,0% | 14,7% | 14,6% | 14,6% |
| `04_EDITOR` | 2.199 | 0,9% | 0,3% | 0,3% | **32,0%** | **32,0%** | 99,7% | 1,7% | 1,7% | 1,7% | 1,7% |
| `05_COMP_DECL` | 1.786 | 0,7% | 0,7% | 0,7% | 86,8% | **88,6%** | 92,9% | 66,6% | 75,1% | 80,3% | 80,3% |
| `06_COMP_STMT` | 1.235 | 1,9% | 1,8% | 1,8% | 74,3% | **75,0%** | 90,7% | 61,7% | 62,2% | 69,5% | 69,5% |
| `07_COMP_EXPR` | 1.596 | 1,8% | 1,6% | 1,5% | 86,8% | **87,2%** | 97,0% | 74,4% | 73,5% | 73,7% | 73,7% |
| `08_COMP_GEN` | 1.048 | 1,4% | 2,6% | 2,6% | **86,1%** | **86,1%** | 97,7% | 75,8% | 74,3% | 77,2% | 77,2% |
| **ALL MODULES** | — | **7,7%** | **7,5%** | **7,7%** | **69,7%** | **70,1%** | **97,7%** | **51,8%** | **52,4%** | **60,4%** | **60,4%** |

**Hvad det afslører:**
- **Arven fra BLS Pascal (1981, `Blspas.nas` / `blspascal13.nas` / `BLSPAS.COM`):** Hele **21,2–21,9%** af `01_RUNTIME` i PolyPascal 3.10 kan spores direkte som uændrede 6-instruktionssekvenser fra 1981-udgaverne (`BLS 1.2 -> BLS 1.3` deler indbyrdes **76,3%** adresse-maskeret, trods kun `2,8%` rå byte-match pga. forskudte adresser). I compileren (`05`–`08`, kun ~5,5 KB i BLS) overlevede næsten ingen uændrede 6-instruktionssekvenser (`0,7–2,6%`), men grundidiomer som bit-7-terminerede keyword-tabeller og `IY`-baseret kodegenerering går igen fra 1981.
- **Selve compileren (`05`–`08`)** er næsten uændret fra COMPAS 3.02/3.03 (**75–89%** ens instruktionssekvenser) og stadig **70–80%** ens i Turbo Pascal 3.00/3.01.
- **Runtime (`01_RUNTIME`)** i PolyPascal 3.10 ligner **Turbo Pascal 3.00/3.01 (`88,6%`)** markant mere end COMPAS 3.03 (`77,6%`) og TP 1.00/2.00 (`68%`) — det nye 1984/85-runtime med samlet enheds-/filhåndtering deles mellem TP 3.0 og PPAS 3.10.
- **Monitor (`03_MONITOR`)** og **Editor (`04_EDITOR`)** adskiller grenene: TP erstattede PolyDatas `>>`-monitor (`14,6%`) og byggede en helt ny editor (`1,7%` overlap), mens PolyPascal 3.10 beholdt sin egen gap-buffer/shadow-editor (delvist omskrevet siden COMPAS 3.03, `32,0%`) med WordStar-tastetabeller ovenpå.

### Kan `disasm/` generere både COMPAS 3.02 og PolyPascal 3.10? (`VERIFIED-BINARY`)

En adresse-maskeret `SequenceMatcher`-sammenligning mellem `org/PPAS.COM` (`V3.10`) og `COMPAS_302_30005254_ba4326ffa.COM` (`V3.02`) viser, at fælles kildekode med få `IFDEF`s **ikke** er praktisk:
- `01_RUNTIME` (`4.403` vs `4.610` instr.): `ratio = 0,830`, **171 separate hunks** (`edofs` skrumpede fra `0x202A` til `0x1F01`).
- `03_MONITOR` + `04_EDITOR` + `05..08_COMPILER` (`9.850` vs `9.576` instr.): `ratio = 0,768`, **452 separate hunks** — i alt **~623 hunks**, især drevet af den kraftigt omskrevne editor (`32,0%`), monitor (`52,1%`, `.OBJ` -> `.CHN`) og nyt config-head-layout (ingen `$9090` `pstwd`-magi i 3.02).
- Alle 5 V3.10-varianter kan derimod dele `disasm/` direkte (`FIX_SCROLL_STATUS`), og COMPAS 3.02 <-> 3.03 er indbyrdes 99,9% ens i runtime (`27.904 B`, `edofs = 0x202A`).

---

## 4. Editor-udviklingen: BLS Pascal -> COMPAS 2.x -> COMPAS 3.x -> PolyPascal 3.10 (`DOCUMENTED` / `VERIFIED-BINARY`)

Sammenligning af manualer og hjælpefiler i repoet bekræfter det store spring i editoren mellem version 2 og version 3:

1. **BLS Pascal (1981, Nascom 2, [`BLS_Pascal_Manual_1981.pdf`](../docs/manuals/BLS_Pascal_Manual_1981.pdf) / [`bls_pascal_1981_ocr.txt`](../docs/manuals/bls_pascal_1981_ocr.txt), `DOCUMENTED`):**
   - Komplet 12 KB ROM/kassette-system (heraf **5,5 KB compiler**; `>`-prompt: `SAVE`, `LOAD`, `VERIFY`, `EDIT`, `COMPILE`, `RUN`, `TAPE`, `FIND`, `MEMORY`, `ZAP`, `QUIT` — ingen `.COM`-generering, `DIR`, `USE` eller `OVERLAY`).
   - **Sprogdelmængde:** Understøtter **ikke** brugerdefinerede typer, `SET` eller `FILE`-typer; `INTEGER`, `REAL` og `BOOLEAN` er understøttet, mens `CHAR` er erstattet af `STRING`. Alle basale sætninger samt procedurer/funktioner med både værdi- og `VAR`-parametre er med.
   - Editoren har **27 enkelt-tegn kommandoer** (`01H..1BH`), maks. **80 tegn/linje** med horisontal scroll på 48-tegns skærm.
   - **Begrænsninger:** ingen WordStar-fler-tasts-kommandoer (`^K`/`^Q`), ingen søg/erstat (kun `CTRL/F` + `CTRL/C`), ingen `ADJUST`-tilstand, ingen online-hjælp, og blokmarkering (`CTRL/A B/E`) virker kun linjevis på den første markerede blok (`CTRL/D`, `CTRL/I`, `CTRL/P`).

2. **COMPAS 1 & 2.x (1982–1983, CP/M-80, [`COMPAS_2.1_Addendum_1983.pdf`](../docs/manuals/COMPAS_2.1_Addendum_1983.pdf) + DDHFwiki, `DOCUMENTED`):**
   - **COMPAS 1:** **Modal** fuldskærmseditor — `Escape` skifter mellem tekstindtastning (hvor Ctrl-kommandoer ignoreres) og flytte-tilstand (hvor skærmen blankes under markøren for at undgå gentegning).
   - **COMPAS 2.1:** Tilføjer statuslinje, auto-indrykning i `MOVE`-tilstand, søg/erstat og blokflytning, med **23** konfigurerbare editorfunktioner.
   - **COMPAS 2.2 (1983):** Tilføjer `HELP`-kommando + `<HELP>`-editorfunktion som indgang **nr. 24** i tastaturtabellen (udvidet til 256 bytes med 24 funktionsstrenge + 24 tastnavne-strenge, maks. 8 tegn) samt `OVERLAY PROCEDURE/FUNCTION` (`.000`–`.099`).

3. **COMPAS 3.02 / 3.03 (1983, CP/M-80, [`COMPAS_302_30005254_930bd48a2.HLP`](../archive_cache/compas_family/COMPAS_302_30005254_930bd48a2.HLP), `VERIFIED-BINARY`):**
   - **Det store editorspring (v2 -> v3):** Editoren er ikke længere `Escape`-modal, men fuldt **modeløs** med toggle-flags i statuslinjen (`^V` `INSERT on/off`, `^Z` `AUTO on/off`, `^B` `TABS on/off`, `^W` `ADJUST on/off`).
   - Indfører **WordStar-lignende flertast-sekvenser** for blokke og søg/erstat allerede **før** Borlands Turbo Pascal-fork: `^K^B`, `^K^K`, `^K^Y`, `^K^C`, `^K^V`, `^K^P`, `^K^H`, `^K^X` og `^Q^A` (samt `^R`/`^C` side op/ned, `^I` tab, `^N` indsæt CR, `^J` hjælp), kombineret med terminaltaster (`BRK<`/`>`, `PF1`–`PF4`, `Br-F`, `Br-C`).
   - Kommando-niveauet (`>>`) er identisk med PolyPascal-80 V3.10 på nær `OBJECT` (`.OBJ` til chaining, i 3.10 erstattet af `.CHN`) og CP/M-80-kommandoerne `DIR`/`USE`/`WHERE`.

4. **PolyPascal 3.10 (1984–1985, [`disasm/02_CONFIG.ASM`](../disasm/02_CONFIG.ASM), `VERIFIED-BINARY`):**
   - Udvider til **42 standard-editorfunktioner** (`01h..2Ah` i `STD_KEY_TBL`) med fuld WordStar-kommandostandard (`^S/^D/^E/^X`, `^A/^F`, `^Q^S/^Q^D/^Q^E/^Q^X/^Q^R/^Q^C`, `^K^R/^K^W` blok-fil I/O, `^K^D` gem og forlad) — samme WordStar-idiom som Borland indførte fra v3.02-forken — plus den 256-byte `ALT_KEY_TBL` til terminalens piletaster/funktionstaster.

---

## 5. Næste skridt

- Hvis der skal indsamles ældre COMPAS-binærer (`2.13` / `2.20` / `2.21`), kræver det enten udpakning fra andre `.imd`-filer (f.eks. `Bits:30005707` eller direkte download af `.imd` for `Bits:30005838`/`30005754`) eller opslag i `Bits:Keyword/COMPANY/POLYDATA`.
- Næste naturlige kodegen-sammenligning er at køre et lille probe-korpus (f.eks. `00_empty`, `ARITH`, `SUBDIV`) gennem `COMPAS 3.02` (`ba4326ffa`) og `COMPAS 3.03` (`86dc56e95`) under `cpmemu` og sammenligne runtime-kald og adresser mod PolyPascal 3.10.
