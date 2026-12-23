# Plan: komplet dækning af kodegenereringsveje

Mål (owner, 2026-12-23): komplet dækning af alle kodegenereringsveje i
PolyPascal-80 V3.10 (Z80 / CP/M-80). Status 2026-12-23: matrix 00–26
afkrydset, men underkonstruktioner og ~50 runtime-mål fra demoprogrammerne
er ubekræftede. Denne plan lukker hullerne i rækkefølge efter
afhængigheder og omkostning.

Acceptkriterie pr. punkt: minimal `.PAS` i `samples/source/` (CRLF),
oversat med `tools/ppas_mem` (eller `tools/ppas` `P` ved hukommelses-
overflow; uden `PPAS.ERM` giver mere plads, se `distribution-validation.md`),
kørselsverificeret mod forventet output, mønster i `analysis/`,
`MANIFEST.json` regenereret. Alle påstande mærket VERIFIED-BINARY /
HYPOTHESIS / DOCUMENTED.

Stående regel (owner, 2026-12-23): når en runtime-rutines identitet
er bekræftet (VERIFIED-BINARY), gives dens lokation et navn i
`analysis/runtime-routines.md` — ikke blot adressen. HYPOTHESIS-mål
forbliver navnløse indtil bekræftelse.

## Fase 1 — Isolerede specimens (ingen afhængigheder, billige)

1. `27_setops` — sætoperatorer `+`, `-`, `*`, `@` (kun konstruktion/`in`
   verificeret). Udvid `analysis/sets.md`.
2. `28_bitlogic` — `and`/`or`/`xor` på heltal + hex-konstanter
   (kun `shl`/`shr`/`odd`/`not` verificeret). Udvid `analysis/bitops.md`.
3. `29_realio` — `read(real)`, real-sammenligninger, `sqr`/`exp`/`ln`/
   `sin`/`cos` (kun aritmetik + `writeln` verificeret).
   Udvid `analysis/reals.md`.
4. `30_allocate` — `allocate(p, n)` (kun `new`/`mark`/`release`
   verificeret). Udvid `analysis/pointers.md`.
5. `31_flags2` — `{$B-}`, `{$I-}`, `{$V-}` for kodegenerering
   (kun `{$U+}`/`{$C-}`/`{$W1}` testet, ingen effekt fundet).
   Udvid `analysis/flags.md`.

## Fase 2 — Filer og segmenter (bygger på Fase 1)

6. `32_typedfile` — typed files som isoleret specimen (nu kun
   HYPOTHESIS via HEXDUMP: `01AA0h`/`01DFAh`/`01AE0h`/`01AEEh`/`0CDFCh`).
   Bekræft eller aflød hypoteserne. Udvid `analysis/files.md`.
7. `33_code_bdos` — `CODE`-segmenter, `bdos`/`bios` (kun `EXTERNAL`
   compile-verificeret). Udvid `analysis/external.md`.

## Fase 3 — Demoprogrammernes ukendte mål (~50 HYPOTHESIS)

8. For hvert ukendt mål i `analysis/runtime-routines.md` (CALC,
   CROSSREF, INSTALL): find kildesammenhængen, og bekræft med et
   isoleret specimen fra Fase 1–2 hvor det er muligt; ellers forbliv
   HYPOTHESIS med konkret kontekst. INSTALL CRT-målene kræver
   `INSTCRT`-kilder — behandl som egen underopgave.
9. DATABASE: diagnosticér Error 4 i `NPFKEY.PAS` linje 16
   (dubleret identifier efter `{$I DATMAN}`) — årsagen er ikke bevist.
   Prøv kun efter Fase 1–2, da den sandsynligvis er versions-skew
   (V3.10 vs. kilde), ikke et værktøjsproblem.

## Fase 4 — Konsolidering (afhænger af Fase 1–3)

10. Exportér JSON pattern-katalog fra `analysis/*.md` — DONE:
    `tools/export_catalogue.py` -> `analysis/runtime-routines.json`
    (138 routines, generated 2026-12-23).
11. Ghidra-baseline (TODO sektion D): version/Z80-support skal vælges;
    brug kataloget til signaturer. SOURCE READY — fork
    github.com/ravn/ghidra-polypascal (of NationalSecurityAgency/ghidra) has
    upstream release Ghidra_12.2_build as branch ghidra-12.2, set as the
    fork's default branch (commit 8ca9077040cc43cd790babcfccf19475622a3e9a),
    and is checked out as submodule ghidra/ in this project. Still NOT
    BUILT/RUN — Ghidra is not built on this host; catalogue JSON is ready
    for signatures when built.
12. Opdater `TODO.md` sektion C: skærp `[x]`-markeringer — DONE
    (stale `dispose`/alternate-bank claims corrected; items 27-34 +
    Appendix A built-ins added).

Rækkefølge begrundelse: Fase 1 er billig og isoleret; Fase 3's
hypoteser kan ofte bekræftes af Fase 1–2-specimens (f.eks. `01D0Ah`
=`eof`), så de bekræftes ikke dobbelt. Fase 4 afhænger af at
kataloget er færdigt.
