# Sådan ser du PolyPascal-80-genkendelsen i Ghidra (vejledning)

Målgruppe: én der aldrig har brugt Ghidra. Formål: med egne øjne se
at Ghidras egen "Function ID"-analyser genkender PolyPascal-80s
runtime i vores `.COM`-filer og navngiver funktionerne med de oprin-
delige leverandørnavne (`ppas_close_file`, `ppas_read_string`, ...)
- uden at vi rører analyseren.

Fortrolighedslabel: trinnene er verificeret headless i dette repo
(se `analysis/ghidra-notes.md`); GUI-menu-stier og bogmærke-kategori
er VERIFICERT i Ghidra 12.2-kilde (`FidPlugin.java`,
`ApplyFidEntriesCommand.java`). Selve GUI-klik er ikke afprøvet i
dette miljø (ingen grafisk Ghidra her) - forvent at de virker, men
sig til hvis et trin skaver.

## Del 1 - byg resultatet (terminal, éne kommando)

Fra repo-roden, med Docker kørende:

```
bash tools/ghidra_fidb.sh HEXDUMP
bash tools/ghidra_fidb.sh --apply DMDEC
```

(Den første bygger funktionsbiblioteket `work/ghidra/PolyPascal80.fidb`
og analyserer HEXDUMP, ~5 min; den anden genbruger biblioteket og
analyserer DMDEC, ~1,5 min.)

Resultatet du kigger efter i terminalen:

```
ppas80_fidb_post: 10/86 functions FID-matched to PolyPascal-80   (HEXDUMP)
ppas80_fidb_post: 16/44 functions FID-matched to PolyPascal-80   (DMDEC)
```

Kørslen efterlader færdige Ghidra-projekter i `work/ghidra/projects/`
(`HEXDUMPFID.gpr`, `DMDECFID.gpr`) - dem åbner vi nu.

## Del 2 - åbne resultatet i Ghidra-grænsefladen

Miljøkrav: Ghidra 12.2 (installeres f.eks. på macOS fra NSA's
website; kræver en JDK - vi kører Ghidra 12.2 på Temurin JDK 25, så
vælg samme eller nyere). Ghidra-distributionen i `work/ghidra/` er
en LINUX-distribution til Docker - installér en almindelig desktop-
Ghidra 12.2 til GUI'en.

1. Start Ghidra (programmets launcher / `support/GhidraRun`).
2. File > Open Project -> vælg `work/ghidra/projects/HEXDUMPFID.gpr`.
3. Dobbeltklik på `HEXDUMP.COM` i projektruden -> CodeBrowser-vinduet
   åbner med alt allerede analyseret.

## Del 3 - hvad du skal se (det "overbevisende" kig)

1. **Symbol Tree** (vinduet til venstre; ellers Analysis > Symbol
   Tree). Fold **Functions** ud. Rullen af funktioner indeholder
   navne som `ppas_close_file`, `ppas_read_string`,
   `ppas_rewrite_text_file`, `ppas__real_int____returns_real`,
   `ppas_set_current_string_from_hl`. Disse navne kom IKKE fra os i
   denne fase - Ghidra slog dem selv op i vores funktionsbibliotek
   da den genkendte maskinkoden.
2. **Klik på en `ppas_`-funktion** (f.eks. `ppas_close_file` på
   `0x14aa`). Over dens første instruktion i Disassembly-vinduet
   står en såkaldt plate-comment:
   `Library: PolyPascal-80 V3.10 PPAS-80`
   - det er Ghidras kvittering for "denne funktion stammer fra dit
   bibliotek".
3. **Window > Bookmarks**: vælg typen *Analysis* og kategorien
   **Function ID Analyzer** (kategori-navnet er verificeret i
   `ApplyFidEntriesCommand.java`). Højre side lister præcis de
   matchede funktioner - 10 for HEXDUMP, 16 for DMDEC.
4. Åbn derefter `DMDECFID.gpr` på samme måde (16 matchede funktioner).

Tommelfingerregel for "virker det som det skal?": de matchede navne
skal give mening som Pascal-runtime (filhåndtering, streng- og
talhåndtering), og de skal ligge i runtime-området (`0x0100`-`0x1E00`
+ post-EOFR-rutiner). En matchende `ppas_close_file` der ikke gør
noget close-agtigt ville være en fejl - tag endelig en skærmbillede
hvis noget ser mistænkeligt ud.

## Del 3b - hvorfor "kun" 10/86?

FID-matching hasher en funktions maskerkode, og hashen er følsom over
for hvor funktionsgrænsen går. Vores bibliotek blev bygget fra
funktioner som vores eget identify-script anlagde (nøjagtige
runtime-grænser); i denne demo er det Ghidras EGEN analyse, der har
lagt funktionerne i målet, og den skærer et par stykker anderledes.
En funktion med anden grænse kan ikke matche - det er en hypotese
for de 76 ikke-matchede (mekanismen er verificeret i kildekoden;
ikke efterset funktion for funktion). Formålet med demoen er
genkendelse uden vendor-tabeller, og den er bevist: de matchede
funktioner får leverandørnavnene alene fra fidb-filen.

## Del 4 - vil du gøre det selv fra bunden (avanceret)

Viser hvor lidt "PolyPascal-viden" Ghidra skal have: kun bibliotek +
startadresse. Alt andet er standard Ghidra.

1. Nyt projekt; File > Import > File -> `samples/generated/
   HEXDUMP.COM`. Vælg loader **Binary Loader**, base address **0x100**,
   language **Z80:LE:16:default**.
2. Tools > Function ID > **Attach existing FidDb...** ->
   `work/ghidra/PolyPascal80.fidb` (menu-sti verificeret i
   `FidPlugin.java`).
3. Seed startpunktet: placér markøren på adresse `0x1F01` (G - tast
   adressen ind) og tryk **C** (Create Function). Det er PPAS's
   kendte entry point (EOFR); en rå CP/M `.COM` har ingen indbygget
   startadresse for Ghidra at gætte ud fra.
4. Analysis > Analyze -> lad alle analysere være slået til (især
   **Function ID**), tryk OK.
5. Samme syn som i Del 3. (Bemærk: GUI-varianten af denne hel-ma-
   nuel-vej er ikke afprøvet her; headless-ækvivalenten kører en
   scripts-seed, `ghidra_scripts/ppas80_fidb_pre.py`, der disassemblerer
   hele billedet før analyse - antal match kan derfor afvige en smule.)

## Fejlfinding

- Ingen `ppas_`-navne: Function ID-analyseren var frafravælgt
  (Analysis > Analyze ... og hæk "Function ID"), eller fidb'er er
  ikke aktiv (Tools > Function ID > Choose active FidDbs...).
- Åbner projektet ikke: Ghidra skal være 12.2 (projekterne er
  skabt af præcis denne version).
- Genkører du `tools/ghidra_fidb.sh`, bliver projektet ikke slettet
  bagefter - det ryddes op FOR den næste kørsel i
  `tools/ghidra_fidb_inner.sh` (og kan åbnes i GUI'en mellemtiden).
