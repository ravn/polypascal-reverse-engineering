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
  Content-Disposition attachment). NOTE: the direct Bits page is a RAW
  byte dump — no links, no JSON. To go Bits:id -> excavated per-file
  pages, fetch the theme index `https://www.datamuseum.dk/aa/<theme>/`
  and take the artifact whose `href="<xx>/<9hex>_metrics.html"` appears
  nearest before the `Bits:<id>` text; the container page's file table
  then gives `<td>size</td><td>FILENAME</td><td><a href="../<hh>/<hash>.html">`.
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

### 3.1 JET80 payment/transaction system — biggest known app corpus

**What JET80 is (VERIFIED-BY-ARCHIVE-PAGE 2026-12-24):** a CP/M-80
*computer* — the archive's theme page `/aa/jet80/` presents the
collection as "Jet Computer Jet80" (Danish hardware vendor Jet
Computer); its artifacts are machine-specific software builds "for
JET80 CP/M" (PolyPascal, COMAL-80, COMPAS-80, BD C, CP/M Plus 3.0).
Not a software product; "for JET80" = configured for that machine.

Bits:30002863 "PolyPascal-80 V3.10 for JET80 CP/M"
(`/aa/cpm/09/09ad82a35.html`, disk 819,200 B). Banner VERIFIED:
"PolyPascal-80 V3.10 (CP/M Standard Version) ... Configured for AMPEX 210
terminal" -> CP/M-80. 12 `.PAS` = 217,728 B: Danish payment-accounting
system (A1/A2/B1 + -300 variants, ~17-21 KB each), headers `UDSKRIFT DATO:
3/10-85`, initials KSJ; five `.COM` builds = version evolution. Dialect
VERIFIED from fetched `.bin`; content re-checked locally 2026-12-24
(A1.PAS `6d14a1055`): fields `DEBET/SALDO/BSVAR`, `'OPTALT I BANK ... KR.'`,
`BETALTE DEBETERINGSPULSER` (debeteringspulser = payment pulses) — a
transaction/afregnings system with DKK amounts; "bank" appears only as the
cash-deposit line, so do NOT describe it as a bank's own system.
PolyPascal `(. .)` subscript syntax confirmed. NOT Turbo Pascal.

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
- Five 28,416-byte PPAS.COM variants — RE-VERIFIED LOCALLY 2026-12-24,
  all five now cached in `archive_cache/ppas_variants/` (see
  `fingerprinting.md` for ids/tables): `7d4890f57` (RC700) differs from
  ours in exactly 1 byte of the WHOLE file, at file `0x55` = `colblin`
  255->0 (earlier "offset 86" note was off by one). Runtime prefix
  `[0,0x1E01)` (config head excluded) is byte-identical across ALL five
  copies. Two body families differ ~13.9 KB, concentrated at file
  `0x3400..0x6FFF` (editor prompt strings live there): ours+RC700 vs
  Piccolo+Butler+JET80; within family 80-151 B. "INSTALL-patched per
  machine" explains only the 676-B config region (of which the vendor
  *patch area* is the 128-B head subfield at `01EC`), NOT the family
  split —
  nature UNINVESTIGATED, deferred by owner 2026-12-24 (one compiler in
  scope for now).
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
- JET80 payment/transaction system (Bits:30002863) + work disk 1 programs (Bits:30005923)
  as the decompiler stress corpus.
- Apple II disks 30004403/404 via a CP/M FS reader (cpmtools).

## 7. The textbook book: "En grundlæggende indføring i programmeringssproget Pascal"

Owner question 2026-12-24 (survey agent, follow-up session).

**Identity (VERIFIED-BY-ARCHIVE-PAGE):** Leif Pehrsson & Per Amdal
Steffensen; exercise disks Bits:30003064/30003065 ("Indeholder øvelser,
eksempler og løsningsforslag til alle opgaverne ... kan anvendes på alle
de maskiner, hvorpå man kan anvende PolyPascal") + complete 120-file
`.PAS` copy on JET80 Bits:30005927 (`Programmer_til_Pascalbog.imd`,
marker `-PASBOG 027`).

**Full text online: NOT FOUND** (VERIFIED-negative across queryable
sources: datamuseum Bits ns506 keyword crawl, KB digitale samlinger,
archive.org, Libris, DNB SRU, OpenLibrary/Crossref/OpenAlex, DDHF
wiki+wp-json). **UNVERIFIED (bot-blocked, human browser needed):
Google Books, HathiTrust, worldcat, eReolen, LibraryThing.**

**Bibliographic imprint (publisher/year/ISBN): NOT ESTABLISHED** —
bibliotek.dk API requires MitID token; every discovery layer is gated.

**Best physical leads:** DDHF's own book collection (LibraryThing
catalogue `dk.librarything.com/catalog/Datahistorisk/datahistoriskbibliotek`,
403 to bots, browsable by human) and DDHF contact
(`datamuseum.dk/kontakt-ddhf/` — they actively solicit PolyData/PolyPascal
effects). Human 5-minute tasks.

**No PolyData edition evidence:** README.DOC, the manual's own preface
(recommends a generic "lærebog i Pascal", names only Jensen & Wirth),
and the DDHF PolyData company chronology all fail to mention the book.

## 8. Lineage note (DDHF wiki articles "PolyPascal"/"PolyData", VERIFIED-BY-ARCHIVE-PAGE)

BLS Pascal (NASCOM, Anders Hejlsberg) -> COMPAS (1982) -> rights bought
by Borland; from v3.02 editor got WordStar keys and sold as **Turbo
Pascal**; the PolyData line renamed COMPAS Pascal -> **PolyPascal** July
1984 (v3.10) to avoid confusion with Data Compas A/S. So PolyPascal-80
and Turbo Pascal are *dialect cousins via Hejlsberg/Compas* — still do
not conflate them (repo rule), but the kinship explains shared keywords.
Bonus item: Bits:30008413 "PolyPascal til Turbo pascal konverter
(MS-DOS)" = a real source-to-source converter, potential dialect oracle
(it is -86 era).

## 9. Additional PolyPascal-80 disks found (survey follow-up, 2026-12-24)

- Bits:30005922 `PolyPascal_v3.10.imd` 298,575 B, **8"**, RC700-keyword:
  full distribution incl. **README.DOC + INSTALL.DOC** (missing from
  `org/`) — preferred import source over Bits:30005716 for those files.
- Bits:30005707 `pascal.imd` 220,828 B (Butler/Bogika): COMPAS-80 v3.03
  + PolyPascal-80 v3.10 + M80/L80 + **FORLIB.LIB** on one disk — good
  COMPAS->PolyPascal comparison material.
- Bits:30004325 `Polypascal_v3.10.imd` 272,982 B (Butler 96 TPI, +PIP).
- rc700.dk hosts ONLY -86/Piccoline PolyPascal (RC759/RC750) — no -80
  material there (negative result).

## 10. Research-agent report integrated (2026-12-24)

Bits:30005317 is NOT a disk: it is the 10-page OCR'd PDF "PolyPascal-86
Supplementary Documentation – Installation Notes" (1985) — 8086-only.
Its CP/M-80 twin surfaced as clean text: `INSTALL.DOC` on Bits:30005922
(RC700 disk, AutoArchaeologist listing `/aa/cpm/f0/f03928158.html`) and
Bits:30002863 (JET80 disk, `/aa/cpm/09/09ad82a35.html`), cached with
`INSTALL.PAS/INSTCRT.PAS/INSTALL.COM/DAT/TRM/README.DOC/PPAS.COM`;
CP/M-86 twin set on Bits:30009529 (`/aa/cpm/b8/b8bf5a067.html`).
Extracted into `analysis/installer-doc.md` (canonical config table,
driver contract, altkey function numbers, 128-B patch area incl. the
Z80 RC-702 driver shipped inside DAT slot 3, COMPAS-80 V3.03 DAT header
(50,907) with 438-B x86 patch blobs in IBM-PC records, CP/M-80 vs -86
diff, full terminal rosters — no VT100/ADM-3A anywhere, only VT-52).
`Bits30009529/PPAS.CMD` = genuine unconfigured copy (zero-length
termname). Productive discovery routes: `Bits:Keyword/COMPANY/POLYDATA`,
`Bits:Keyword/LANGUAGES/PASCAL` (MediaWiki search API nearly useless).
Unread cached leads: `LSTDRIVE.PAS` (sample user list driver,
Bits30002857 dir), `KEYBD.PAS` (on Bits:30005707 imd, needs
`ImdContainer`/`CpmFSButler1a`, https://codeberg.org/Datamuseum-DK/AutoArchaeologist),
Piccoline records slots 7/8 in Bits30009529 DAT (1115 B, undecoded).
