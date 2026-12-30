# Overlay-mekanismen i PolyPascal-80 V3.10

Dette dokument beskriver den tekniske implementation af `OVERLAY PROCEDURE` og `OVERLAY FUNCTION` i PolyPascal-80 V3.10: hvordan compileren opretter `.000`–`.099`-filer og 16-byte stubs i `.COM`-filen, hvordan lokal data deles, og hvordan runtime-loaderen `OVERLAY_LOAD` indlæser og cacher overlay-kode under kørsel.

---

## 1. Overblik og begrænsninger

* **Kun til `.COM`-filer (`CMODE_TODISK`):** Hvis man forsøger at kompilere et `OVERLAY`-underprogram i RAM (`CMODE_MEMORY` / `RUN`), stopper compileren med **Fejl 96** (*Overlays tillades kun i programfiler*, [`05_COMPILER_DECL.ASM:213-215`](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L213-L215)).
* **Ingen `FORWARD`:** Et overlay-underprogram kan ikke forward-erklæres (**Fejl 97**, [`05_COMPILER_DECL.ASM:999-1001`](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L999-L1001)).
* **Op til 100 overlay-filer:** Fortløbende `OVERLAY`-erklæringer samles i én fil ad gangen med filtype `.000`, `.001`, ..., `.099` (`OVR_FILE_SEQ` i [`05_COMPILER_DECL.ASM:220-234`](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L220-L234)).

---

## 2. Stub- og hukommelseslayout i `.COM`-filen

For hver gruppe af på hinanden følgende `OVERLAY`-erklæringer skriver compileren en **16-byte stub** efterfulgt af et **nul-udfyldt overlay-kodeområde** i `.COM`-filen ([`05_COMPILER_DECL.ASM:235-245`](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L235-L245), [`05_COMPILER_DECL.ASM:399-407`](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L399-L407)):

```
stub + 00h (3 B) :  CALL OVERLAY_LOAD      ; CD <OVERLAY_LOAD>
stub + 03h (2 B) :  dw 0FFFFh              ; cached_rec (sidst indlæste start_rec; FFFFh = tom)
stub + 05h (11 B):  db "PROGNAME000"       ; CP/M 8.3-filnavn (8B navn + 3B ext, uden punktum)
stub + 10h (N*128): ds OVR_MAX_SECS * 128  ; overlay-område i RAM (00h-fyldt i .COM-filen)
```

* Alle procedurer/funktioner i samme overlay-gruppe kompileres med startadresse `OUT_CODE_ORG = stub + 10h`.
* Områdets størrelse er `OVR_MAX_SECS * 128` bytes, dvs. netop plads til den **største** procedure i gruppen rundet op til hele 128-bytes CP/M-sektorer.

---

## 3. Hvordan compileren genererer `.000`–`.099`

Når compileren møder nøgleordet `OVERLAY` (token `07H` i [`05_COMPILER_DECL.ASM:210-408`](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L210-L408)):

1. **Filnavn og stub:**
   * Kopierer de 8 navn-bytes fra `OUT_FCB.NAME` til `OVR_FNAME_BUF` og konverterer `OVR_FILE_SEQ` (`0..99`) til 3 ASCII-cifre (`'0'`, tier, ener), hvorefter `OVR_FILE_SEQ` tælles 1 op ([linje 216-234](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L216-L234)).
   * Emitter de 16 stub-bytes (`CALL OVERLAY_LOAD`, `FFFFh`, 11-byte filnavn) til `.COM`-filen ([linje 235-245](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L235-L245)).
   * Flusher backpatch-tabellen og sektorbufferen (`FLUSH_PATCH_TBL`, `FLUSH_COM_BUFFER`, [linje 246-253](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L246-L253)).

2. **Gemmer ydre kontekst på stakken (muliggør nestede overlays):**
   * Pusher `COM_BASE_REC`, `OUT_CODE_ORG`, `OVR_MAX_SECS` og hele 36-byte `OUT_FCB` på Z80-stakken ([linje 254-270](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L254-L270)).
   * Sætter `OUT_CODE_ORG = IY` (`stub + 10h`) og `OVR_MAX_SECS = 0`, sletter evt. gammel `.00N`-fil (`BDOS_DELETE`) og opretter en ny (`BDOS_MAKE`; Fejl 99 ved fejl, [linje 271-291](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L271-L291)).

3. **Kompilerer hvert overlay-underprogram i gruppen (`PROC_FUNC_HDR`, [linje 299-370](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L299-L370)):**
   * Før hver procedure i gruppen sættes `COM_BASE_REC = OUT_FCB.R0` (den næste ledige 128-byte sektor i `.00N`-filen).
   * `PARSE_VAR_OR_PARAMS` kompilerer procedurekroppen til RAM-adresser fra `OUT_CODE_ORG` (`stub + 10h`) og skriver sektorerne til `.00N`.
   * Derefter nul-paddes koden til nærmeste 128-bytes grænse (`AND 7FH` / `EMIT_BYTE 0`, [linje 340-350](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L340-L350)).
   * Antallet af sektorer `DE` udregnes og gemmes sammen med startsektoren (`BC`) i procedurens symboltabelpost (`HL+1..HL+2`, [linje 362-366](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L362-L366)). `OVR_MAX_SECS = max(OVR_MAX_SECS, DE)`.
   * **Deling af lokal statisk data:** `DATA_PTR` nulstilles tilbage til samme udgangspunkt før hver procedure i gruppen, og `OVR_DATA_MIN` husker den laveste `DATA_PTR` (højeste dataforbrug), som efter gruppen bliver det fælles `DATA_PTR` ([linje 310-330, 370-371](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L310-L330)).
   * **Symboltabel-adresse:** I [`05_COMPILER_DECL.ASM:981-987`](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L981-L987) trækkes `16` (`0FFF0H`) fra `IY` (`stub + 10h`), så symboltabellen peger på **`stub + 00h`** (`CALL OVERLAY_LOAD`).

4. **Afslutning af gruppen ([linje 370-408](file:///Users/ravn/work/polypascal80-ghidra/disasm/05_COMPILER_DECL.ASM#L370-L408)):**
   * Lukker `.00N`-filen (`BDOS_CLOSE`), gendanner ydre `OUT_FCB`, `OVR_MAX_SECS`, `OUT_CODE_ORG`, `COM_BASE_REC` fra stakken, sætter `OUT_FCB.R0 = FFFFh` og skriver `OVR_MAX_SECS * 128` nul-bytes ind i `.COM`-filen som pladsholder for overlay-området.

---

## 4. Kaldsstedet

Når programmet kalder en procedure/funktion ([`06_COMPILER_STMT.ASM:631-644`](file:///Users/ravn/work/polypascal80-ghidra/disasm/06_COMPILER_STMT.ASM#L631-L644)):

* For en almindelig procedure er `sec_count == 0`, så compileren emitter kun `CALL proc_addr`.
* For et overlay er `sec_count != 0` (`DE != 0`), og compileren emitter:
  ```asm
  LD HL, start_rec      ; 0-baseret sektornummer i .00N-filen
  LD DE, sec_count      ; antal 128-byte sektorer der skal indlæses
  CALL overlay_stub     ; stub + 00h
  ```

---

## 5. Runtime-loaderen: `OVERLAY_LOAD` og `OVDRIVE`

`OVERLAY_LOAD` ligger i [`01_RUNTIME.ASM:5108-5182`](file:///Users/ravn/work/polypascal80-ghidra/disasm/01_RUNTIME.ASM#L5108-L5182):

1. **Gem parametre og hent `stub + 03h` fra stakken:**
   * `FIO_VAR = HL` (`start_rec`), `FIO_FLAG1 = DE` (`sec_count`).
   * `POP HL` fjerner returadressen fra `CALL OVERLAY_LOAD` i stubben — så `HL` peger på `stub + 03h` (`cached_rec`), og den oprindelige kalders returadresse bliver liggende på stakken. `FILE_PTR` gemmer `stub + 03h`.
2. **Cache-tjek (linje 5113-5122):**
   * Læser nuværende `cached_rec` til `BC`, overskriver `cached_rec` med det nye `start_rec` (`DE`), og sammenligner `HL == BC`.
   * Ved **cache-hit** (`Z`): overlayet ligger allerede i RAM -> springer direkte til `.overlay_loaded`.
3. **Cache-miss — indlæsning fra disk (linje 5123-5171):**
   * Kopierer `OVR_DRV` (0=default, 1=A:..16=P:, sat via `OvDrive`, [linje 5183-5189](file:///Users/ravn/work/polypascal80-ghidra/disasm/01_RUNTIME.ASM#L5183-L5189)) og de 11 filnavnsbytes (`stub + 05h`) ind i `DEFAULT_FCB` (`005Ch`) og nulstiller resten af FCB'en (24 bytes).
   * Åbner `.00N`-filen med `BDOS_OPEN`. Hvis ikke fundet (`A == FFh`) -> `OVERLAY_LOAD_ERR`.
   * Sætter `DEFAULT_FCB_R0 = start_rec` og læser `sec_count` (`BC`) sektorer á 128 bytes (`0080h`) med `BDOS_READRND` direkte ind fra `DE = stub + 10h` og fremad.
   * Lukker filen med `BDOS_CLOSE` så snart indlæsningen er færdig (derfor behøver brugerprogrammer ikke lukke overlay-filer ved disketteskift).
4. **Dispatch til overlay-koden (`.overlay_loaded`, linje 5172-5176):**
   * Lægger `FIB.FCB.NAME` (= `13`: 2B `cached_rec` + 11B filnavn) til `FILE_PTR` (`stub + 03h`), hvilket giver **`stub + 10h`**, og hopper dertil med `JP (HL)`.
   * Når overlay-proceduren afslutter med `RET`, returnerer den direkte til det oprindelige kaldssted på stakken.
5. **Fejlhåndtering (`OVERLAY_LOAD_ERR`, linje 5178-5181):**
   * Ved open/read-fejl kaldes `EXEC_ERROR` med fejlkoden `ERR_OVERLAY_READ`.
