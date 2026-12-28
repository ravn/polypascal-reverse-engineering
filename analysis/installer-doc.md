# Canonical CP/M-80 install documentation — `INSTALL.DOC`

Source (VERIFIED, cached in-repo):
`archive_cache/Bits30005922_PolyPascal-80_V3.10_RC700/INSTALL.DOC`
(16,384 B) — "PolyPascal-80 Supplementary Documentation / Installation
Notes / Copyright (C) 1985 / PolyData MicroCenter A/S", from disk
Bits:30005922 (listing `https://datamuseum.dk/aa/cpm/f0/f03928158.html`).
Identical `INSTALL.COM/PAS/DOC/INSTCRT.PAS` hashes on Bits:30002863
(JET80 disk, listing `/aa/cpm/09/09ad82a35.html`). The CP/M-86 twin doc
is cached from Bits:30009529 (listing `/aa/cpm/b8/b8bf5a067.html`).
This is the CP/M-80 twin of the Bits:30005317 PDF the owner pointed at
— the PDF is the -86 doc only; clean text replaces its OCR gaps.

## Configuration table (absolute memory addresses, CP/M-80)

Addresses hex, lengths decimal. `datarec[k] <-> mem 0100H+k` (file
offset k). Strings are length-prefixed ("The first byte of a string
contains its length").

```
0120  32  Terminal name. "A length of zero indicates an unconfigured copy."
0140   1  Screen width   ("set to actual screen width less one")
0141   1  Screen height  ("The value must be exact")
0142   9  GOTOXY lead-in sequence      014B  5  GOTOXY separator sequence
0150   5  GOTOXY terminator sequence   0155  1  GOTOXY coordinate order (0 = Y before X)
0156   1  GOTOXY coordinate offset     ("A very common offset value is 32 (decimal)")
0157   1  Coordinate format (0 = binary chars; 2/3 = numeric string of that length)
0158  9 CLRHOM   0161 9 CLREOS   016A 9 CLREOL   0173 9 INSLIN   017C 9 DELLIN
0185  9 Reverse on    018E 9 Reverse off    0197 9 Intensify on   01A0 9 Intensify off
01A9  9 Underline on  01B2 9 Underline off  01BB 9 Blink on       01C4 9 Blink off
01CD  9 All attributes off sequence
      "The CLRHOM sequence must be installed for PolyPascal to operate
       correctly. All other sequences are optional."
01D6  2  GOTOXY driver address          01D8 2 Console status   01DA 2 Console input
01DC  2  Console output                 01DE 2 List output      01E0 2 Auxiliary output
01E2  2  Auxiliary input
01E4  2  PolyPascal entry routine       01E6 2 PolyPascal exit routine
01E8  2  Editor entry routine           01EA 2 Editor exit routine
01EC 128  User patch area. Last available byte address: $026B.
```

INSTALL.PAS field names map onto these as: `colblin` = coordinate order
@0155, `coorofs` = coordinate offset @0156, `coorfmt` @0157; `f3[150]`
= the 11 vectors (22 B) + 128-B user patch area. `edofs` (@0101, word)
is the EDITOR CONFIG TABLE base; `pstwd` (@0103) must be $9090 (two
NOPs) or INSTALL refuses the file.

## Editor configuration table (offsets relative to `edofs`)

```
0003   2  Replace prompt delay (typical 200..2000)   = rdelay
0005 256  Alternate editor keyboard table            = altkey
0105   1  Side scroll step (xstep)   0106 Backup flag  0107 INSERT
0108   1  AUTO                       0109 TABS         010A Error msg mode
010B  12  Help file name (FCB)       0117 12 Error message file name
0123  12  Default workfile name
012F   3  Default text type  0132 backup type  0135 program type  0138 object type
```

## Machine-code driver contract (VERIFIED-DOC)

- Console output receives the character in **C**; input and status
  return in **A** (status: A=$FF ready, A=$00 not).
- "If a driver is not installed, PolyPascal will use a CP/M BIOS call
  instead." (zero vector ⇒ BIOS fallback)
- GOTOXY driver: "(X,Y) is passed in (E,D), upper-left = (E,D)=(0,0)";
  "When a non-zero address is stored in the vector, it automatically
  overrides all GOTOXY strings."
- User-written drivers are installed with **DDT** (no installer support
  in V3.10; COMPAS-80 V3.03's INSTCRT.PAS still had a patch editor at
  1A5H..3A4H (512 B) plus 7 driver-address prompts — in V3.10 the
  patch area moved to 01EC..026B (128 B) and driver editing moved to
  this document + DDT; the 7 extra attribute sequences pushed the
  vectors from 0197H to 01D6H).
- Help-file FCB: "If bit 7 is set in the drive number, PolyPascal will
  scan user number 0 in addition to the current user number."

## Alternate keyboard table format

`[function#][length][chars]…`, contiguous, `00`-terminated, ≤256 B.
Function numbers (hex -> WordStar-style binding):
`01 ^J 02 ^S 03 ^D 04 ^A 05 ^F 06 ^Q^S 07 ^Q^D 08 ^E 09 ^X 0A ^Q^E
0B ^Q^X 0C ^R 0D ^C 0E ^Q^R 0F ^Q^C 10 ^H 11 ^G 12 ^Q^H 13 ^Q^Y 14 ^T
15 ^Y 16 ^M 17 ^I 18 ^N 19 ^V 1A ^Z 1B ^B 1C ^W 1D ^Q^F 1E ^Q^A 1F ^L
20 ^K^B 21 ^K^K 22 ^K^Y 23 ^K^C 24 ^K^V 25 ^K^P 26 ^K^R 27 ^K^W
28 ^K^H 29 ^K^D 2A ^K^X`. Doc example: `08 02 1B 41 09 02 1B 42 00`
(^E->ESC A, ^X->ESC B).

## The RC-702 driver shipped inside the patch area (VERIFIED-BINARY)

`org/PPAS.COM` vectors (mem 01D6..): all zero **except**
PP-ENTRY=`$01EC`, PP-EXIT=`$020D` — both point INTO the 128-B user
patch area, which contains a hand-written Z80 driver copied verbatim
from INSTALL.DAT slot 3 (patch offset 22, mem `01EC`):

```
3E 13 32 88 F7 32 C8 F7 3E 04 32 98 F7 32 D8 F7 3E 05 32 9A F7 32 DA F7 3E 18 32 8A F7 32 CA F7 C9
3E 08 32 88 F7 32 C8 F7 3E 18 32 98 F7 32 D8 F7 3E 1A 32 9A F7 32 DA F7 3E 0A 32 8A F7 32 CA F7 C9
```

= two routines of `LD A,n / LD (F788h),A / LD (F7C8h),A / ...` —
remapping the 4 Regnecentralen RC-702 arrow keys in the BIOS keyboard
translation tables (`F788H..F79AH` and `+40H` at `F7C8H..F7DAH`) to
WordStar cursor keys (`^S`/`^D`/`^E`/`^X`) on PolyPascal entry and
restoring RC-702 defaults (`^H`/`^X`/`^Z`/`^J`) on exit. This is
PolyData's own reference driver: "unconfigured ⇒ install a driver",
demonstrated inside the shipped database. Only the RC-702/703 DAT
record carries a non-empty patch; COMPAS-80 V3.03 records similarly
carry a 438-B x86 blob in their IBM PC records.

## CP/M-80 vs CP/M-86 V3.10 (VERIFIED, both INSTALL.DOCs cached)

| | CP/M-80 | CP/M-86 |
|---|---|---|
| config table | mem `0120H-026BH`, absolute | file `0x80-`, offsets from load base |
| attribute sequences | 14 | 14 + 7 attribute BYTES (text/status/prompt/error/overflow/block/control) |
| vectors | 11 @ `01D6` | 17 @ `00DD` (+write-string, insert-line, delete-line) |
| patch area | 128 B @ `01EC` | 640 B @ `00F9` |
| editor blob | 312 B from `edofs+3` (rdelay@0003) | 312 B from `edofs+6` (rdelay@0006) |
| DAT record | 590 B (`f3`=150) | 1115 B (`f3`=22, `vdws`, `f4`=644) |
| driver registers | char C, in/status A; GOTOXY (E,D) | char DL, in/status AL; GOTOXY (DL,DH); preserve BF/CS/DS/SS |
| target file | `PPAS.COM` | `PPAS.CMD` |

## Terminal database contents (VERIFIED across 4 databases)

CP/M-80 V3.10 INSTALL.DAT: header (40,590); RC700 disk has 17 names,
JET80 disk 19 (adds `AMPEX 230 (emulering: D150E)` + `AMPEX 210
(emulering: A210)`); 10-per-page menus. Names: Digital Rainbow 100,
Osborne 1, NCR Decision Mate V, Regnecentralen RC-702/RC-703,
RC-855, ICL Comet HH MPS-3000 (F3/F4/F6 ROM), Gemini Galaxy 2, EPSON
QX-10, DEC VT-52, Sharp MZ-80B, NewBrain CP/M, Philips 2000C, Adler
Alphatronic, SpectraVideo, IBM PC with Baby Blue II (+2 AMPEX on
JET80). All records use rdelay=1000; only RC-702/703 has the driver
patch. **No VT100 and no ADM-3A exist in any of the four databases —
the DEC entry is always VT-52.**

COMPAS-80 V3.03 INSTALL.DAT (both cached disks): header (50,907);
11-18 populated incl. BUTLER and AMPEX. CP/M-86 (Bits:30009529):
header (40,1115); 15 populated incl. `RC Partner/Piccoline` 79x24 and
`RC Partner High Speed` 80x24 (slots 7/8 — NOT yet field-decoded).

## INSTALL semantics (VERIFIED from cached INSTALL.PAS sources)

- Menu: main = Load standard / Edit / Save standard; Edit submenu =
  CRT / Keyboard / Editor / Miscellaneous / Clear.
- Prompt: `Input file name (RETURN for PPAS.COM)? `; exit asks
  `Save configuration in <f> (YES/NO)? ` then putdata.
- `INSTALL.TRM` holds only the 40 names (header (40,32));
  `INSTALL.DAT` the 590-B records (header (40,590)); on-disk record =
  `datarec[32..621]` — head part at file 32 CONTIGUOUS to rdelay+altkey
  (the "splice", VERIFIED 590/590 against org/PPAS.COM).
- Missing TRM/DAT files are non-fatal in V3.10 (warning only); V3.03/
  COMPAS halted.
- clear1/clear2 defaults (all confirmed in org/PPAS.COM): width 79,
  height 24, gxyls=ESC'=', coorofs 32, clhs=^Z, rdelay 1000, xstep 16,
  backf/insmf/autof 255, errmod 2, PPAS HLP/PPAS ERM/WORK PAS,
  PAS BAK COM CHN.

## Open items from this doc pass (queued in TODO §J)

- `archive_cache/Bits30002857_COMPAS-80_V3.03_JET80_AMPEX210/LSTDRIVE.PAS`
  (1 KB) is a SAMPLE user list-output driver — cached, unread.
- `KEYBD.PAS` on Bits:30005707_pascal.imd — unread (needs CpmFS reader;
  AutoArchaeologist `ImdContainer`/`CpmFSButler1a`,
  https://codeberg.org/Datamuseum-DK/AutoArchaeologist).
- `Bits30009529_.../INSTALL.DAT` Piccoline records (slots 7/8,
  1115 B) — field-decode them for the RC Partner/Piccoline exercise.
- Big manuals cite-only (too large to cache per owner rule):
  Bits:30008329 ICL Poly Pascal 3.1 Brugervejledning (25 MB),
  Bits:30003926 PolyPascal v3.11 brugervejledning (16 MB),
  Bits:30009398 COMPAS Pascal v3.0 1983 (9.6 MB),
  Bits:30009718 Blue Label Pascal (42 MB), Bits:30005837 (1.5 MB).
  Discovery routes: `Bits:Keyword/COMPANY/POLYDATA`,
  `Bits:Keyword/LANGUAGES/PASCAL` (MediaWiki search API nearly useless).
- Unverified inference to keep labelled: org/PPAS.COM's `colblin` (GOTOXY
  coordinate order) = FF vs the RC700 disk's own PPAS.COM = 00 — the
  archive disk's binary disagrees WITH ITS OWN DAT (which has FF), so
  someone hand-tweaked it (or loaded a different DAT); which, unknown.
