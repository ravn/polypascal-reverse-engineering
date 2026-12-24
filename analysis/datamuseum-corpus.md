# Datamuseum (DDHF BitArchive) — PolyPascal-80 corpus survey

Compiled 2026-12-24 from a dedicated web-research session (agent survey +
independent local spot-checks). Confidence labels per repo rules:
VERIFIED-LOCAL (checked against files/commands in this repo this session),
VERIFIED-BY-ARCHIVE-PAGE (read off datamuseum.dk listings this session),
REPORTED (survey-agent finding, plausible, not re-checked), UNVERIFIED.

## 1. Archive access recipe (the productive source; general web is a dead end)

- Excavation index per theme: `https://www.datamuseum.dk/aa/<theme>/`
  (themes with PolyPascal material: `cpm`, `rc700`, `jet80`, `butler`, `cr_cpm`).
- Container page = full CP/M file listing (names, sizes, artifact hash):
  `https://www.datamuseum.dk/aa/<theme>/<xx>/<9hex>.html`
- Single file download: `https://datamuseum.dk/aa/<theme>/<xx>/<9hex>.bin`
- Whole disk image: `https://datamuseum.dk/bits/<BitsID>` (verified live,
  Content-Disposition attachment).
- **Artifact-hash rule (VERIFIED)**: the 9-hex id is just `sha256(file)[:9]`.
  Survey verified 18/18 against `org/`; this session re-verified 4/4 locally
  (PPAS.COM `5f5962397`, PPAS.ERM `e71471ecd`, DATABASE.PAS `92e34776f`,
  PRIMES.PAS `b8998a5ae`). Use it to match any local file to any archive
  image without downloading.
- Disk banner text (the reliable CP/M-80 vs -86 discriminator) is in
  `Media.Description` on `https://datamuseum.dk/wiki/Bits:<id>`.

## 2. Provenance of `org/` — CORRECTED

All 18 `org/` files match (sha256-prefix) the excavation listing of
**Bits:30003287 "PolyPascal v. 3.10 med eksempler for RC700"**
(`https://www.datamuseum.dk/aa/cpm/72/725a95225.html`, disk
`PolyPascal_v3.10.bin`, 370,688 B, 5.25"). VERIFIED: 18/18 by survey agent,
4/4 re-checked locally this session.

This SUPERSEDES the previously cited Bits:30003066 "PolyPascal-80 v.3.10 -
Piccolo" (`/aa/rc700/2b/2ba946bad.html`), which is a *different* build:
`PPAS.COM` starts `e72cf7502` (ours: `5f5962397`), 10 files, no demos.

**Best sibling disk**: Bits:30005716 "PolyPascal-80 v.3.10 (RC703)"
(`/aa/cpm/42/42acf21c3.html`, `PolyPascal_3.10.imd`) carries the *identical*
PPAS.COM/ERM and is a strict superset of `org/`: adds README.DOC
(`817659b2b`), GSX.PAS/GSX.DOC, DATMAN.COM, NPFKEY.COM, HEXDUMP.COM,
HEXDUMP.CHN (`954ff5a20`), DATABASE CHN, CL/FORMAT/SYSGEN/TEST/TRANSFER/PIP
.COM, INSTALL.DOC. Import candidates (not yet in repo).

README.DOC (read from `81/817659b2b.bin`, REPORTED-verbatim by agent):
"Supplerende Dokumentation til PolyPascal-80 V3.10 (CP/M-80)", annotated
Danish manifest of the distribution; confirms INSTALL/INSTCRT are PolyPascal.

## 3. Larger PolyPascal-80 programs (the survey goal)

### 3.1 JET80 bank/transaction system — biggest known app corpus
Bits:30002863 "PolyPascal-80 V3.10 for JET80 CP/M"
(`/aa/cpm/09/09ad82a35.html`, disk 819,200 B). Banner VERIFIED:
"PolyPascal-80 V3.10 (CP/M Standard Version) ... Configured for AMPEX 210
terminal" -> CP/M-80. 12 `.PAS` = 217,728 B: Danish bank transaction system
(A1/A2/B1 + -300 variants, ~17-21 KB each), headers `UDSKRIFT DATO: 3/10-85`,
initials KSJ; five `.COM` builds = version evolution. Dialect VERIFIED from
fetched `.bin` (two files): PolyPascal `(. .)` subscript syntax, Danish
bookkeeping fields. NOT Turbo Pascal.

### 3.2 JET80 developer work disks — ~30 unique programs
Bits:30005923 (`PolyPascal_work1.imd`, `/aa/cpm/69/692ac107c.html`) +
Bits:30005924 (work2 = CP/M-3 system build disk, BIOS-relevant).
Work1: 38 `.PAS` ~230 KB: RXAA/RXAB/TXAB (10 KB each), HDX.PAS 14,720,
KUFI.PAS 14,208, CFIG, MASTERM (Mastermind), TCOPY, POLE/POLE1, REALSORT,
SIEVE, +PolyFile set +GSX +**DATABASE.PAS 17,280 with DATABASE.COM 24,448
on the same disk**. DATABASE.PAS hash `92e34776f` == `org/DATABASE.PAS`
(VERIFIED-LOCAL this session). Z80 assembler sources: SPZ.MAC 70,016,
DES.MAC 21,248 + M80A.COM, ZSID/DEBUG.

**Significance**: the byte-identical `org/DATABASE.PAS` was compiled on real
hardware (DATABASE.COM present). So the cpmemu "second {$I} fails" result
(2026-12-24, reproducible with EMPTY second includes) is NOT a compiler
limitation; leading hypothesis: cpmemu BDOS second-file-read bug. Unconfirmed
until a real-CP/M run reproduces success.

### 3.3 Textbook demo suite — ~120 programs (PolyPascal-verified)
"Demoprogrammer til Pascal-bogen" (Pehrsson/Amdal Steffensen):
- Bits:30003064 A-J: 56 `.PAS` 95,872 B (`/aa/cpm/37/3702e543b.html`)
- Bits:30003065 K-Z: 67 `.PAS` 159,616 B (`/aa/cpm/09/09235ab48.html`)
- Bits:30005927 combined JET80 copy: 120 `.PAS` 249,088 B
  (`/aa/cpm/09/092727b26.html`)
Banner VERIFIED: usable on all machines running PolyPascal. Dialect VERIFIED
by fetched `.bin`: `STRING(.30.)`, `ARRAY(.1 .. max.)`, PolyPascal runtime
(GOTOXY, CLRSCR, BUFLEN), Danish domains. Highlights: VAREFIL (indexed
inventory, 10,752), PERSONER, LIFE, KANNIBAL, MENUFIL, DOBBELT, HASHTAB,
CPR-dato suite, RENTEdag/finance set. Decompiler-target candidates.

### 3.4 Butler task disk
Bits:30004681 "Pascal opgaver (Butler)" (`/aa/butler/f9/f983c2ef3.html`),
76 `.PAS`, own PPAS.COM `d3e68375e`, ~15 programs beyond the textbook set
(BREV1, GAETTEGN, GRUNDTAL, PANT, ...). Listing captured; files not read
(REPORTED).

### 3.5 Third-party app: XRAY (Røntgenspektrum)
Bits:30003088 (RC700, Feb 1992): 4 units XRAY/XYBASIS/XYFYSIK/XYGRAF
(~25 KB total) + XRAY.COM 21,504. Ships with COMPAS.COM (PolyPascal's
pre-rename twin -> same `(. .)` dialect; VERIFIED dialect from fetched
`.bin`). Contains comment: program can only be compiled to .COM, "det er
for stort" -> direct evidence of a memory-size compile limit.

### 3.6 Other same-family disks (diff corpus)
- Bits:30003066 Piccolo (10 files), Bits:30004325 Butler (26 entries,
  PPAS `662d86116`), Bits:30005922 RC700 (PPAS `7d4890f57`, README.DOC),
  Bits:30004778 WordStar+PolyPascal Butler (anomalous 12,032-byte PPAS -
  page 404 on re-check, UNVERIFIED), Apple II pair Bits:30004403/30004404
  (143,360 B each, NOT excavated - needs CP/M FS reader).
- Five 28,416-byte PPAS.COM variants fetched to /tmp/cmp (scratch):
  `7d4890f57` vs ours differ in exactly 1 byte (offset 86) -> likely
  INSTALL-config byte; JET80/Butler pair differ 88 B from each other,
  ~13,900 B from ours (INSTALL-patched per machine). Useful differential
  corpus for locating the INSTALL config table. VERIFIED by agent diff,
  not re-checked locally.
- Bits:30003270 COMPAS-80 V3.03 + COMPAS.COM (rename twin evidence).

## 4. Rejected / out of scope (do not re-chase)

- Walnut Creek CP/M CD-ROM "PASCAL-P" LBRs (Whittaker/Logical Systems
  Pascal-P) and `PPAS80.LBR` -> ARGTEST.PAS is UCSD-style `[ ]` + parameter
  file lists = NOT PolyPascal. REJECTED by content check.
- Many Datamuseum "PolyPascal" disks are PolyPascal-**86** (banner test):
  Bits:30003924 (biggest .PAS library, 139 files - but -86 + textbook set),
  30009529, 30003938/30004539, 30002683/30003934, 30003931, 30002875 (PUF
  library). `github.com/johnsonjh/PolyPascal` = -86 mirror. Out of scope.
- Non-PolyData Pascals in the archive: COMPAS (in scope as twin), UCSD,
  Pascal/MT+, Turbo Pascal, Blue Label, BDS C etc. - excluded.

## 5. Negative results (searched, empty — do not repeat)

- General web search engines bot-walled from this environment (DDG, Mojeek,
  Brave, Qwant, SearX instances, Bing RSS junk).
- archive.org: zero PolyPascal/PolyData items.
- Garlans CP/M archive (markdownhawk.com, garlans.net): DNS dead; deramp.com
  404; cfvss.de forum gone; cpm.z80.de: no PolyPascal material.
- DDHFwiki search API indexes namespace 0 only (PolyPascal: 1 hit) - use
  `/aa/<theme>/` listings instead.
- GitHub: no third-party PolyPascal-80 sources (only -86 mirrors + ravn's
  own repos + cpm86-crossdev fetch scripts).
- No standalone PolyFile/PolyCalc archive found anywhere in the excavation.

## 6. Suggested next acquisitions (not started)

- `org`-external files from Bits:30005716: README.DOC, INSTALL.DOC, GSX.PAS,
  HEXDUMP.CHN + DATABASE CHN (overlay `.CHN` format = uncharted territory),
  DATMAN.COM/NPFKEY.COM/HEXDUMP.COM (compiled twins for prefix diffs).
- JET80 bank system (Bits:30002863) + work disk 1 programs (Bits:30005923)
  as the decompiler stress corpus.
- Apple II disks 30004403/404 via a CP/M FS reader (cpmtools).
