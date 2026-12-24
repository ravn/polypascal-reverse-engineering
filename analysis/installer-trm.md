# INSTALL.TRM — exhaustive documentation

Subject: `org/INSTALL.TRM` (PolyPascal-80 V3.10 distribution). Deep dive
requested by owner 2026-12-24. Related: [installer.md](installer.md)
(installer + PPAS.COM patch area). Machine-readable companion:
`installer-config.json` via `tools/parse_install.py --json`.

## File facts (VERIFIED-BINARY)

- Size **1,408 bytes** = 11 × 128 (CP/M sectors). Not stripped of ^Z:
  it contains **no 0x1A at all** — the tail past the last record is 0x00.
  (The 2026-12-24 ^Z strip applied to `*.PAS` only; TRM/DAT never used ^Z.)
- SHA-256 prefix `777541cb8…` (full in `hashes/org.json`); sha256-prefix
  match against Datamuseum Bits:30003287 disk listing (provenance in
  `datamuseum-corpus.md`).
- Produced/consumed by `INSTALL.PAS` as `tf: FILE OF str31`
  (`assign(tf,'INSTALL.TRM')`, `reset(tf)`, `read(tf,tnam[i])`,
  `seek(tf,c-1); write(tf,data.termname)`).

## Byte layout

```
offset  size  content
0x000    2    record count, word = 40 (0x28 0x00)      <- header
0x002    2    record size, word = 32  (0x20 0x00)      <- header
0x004   32    record 0   (str31: len byte + 31 chars)
 ...    32    records 1..39
0x504  124    zero padding to sector boundary
```

The 4-byte header (`count, recordsize`) is what PolyPascal emits for
`FILE OF <typed>` files — same convention verified in `INSTALL.DAT`
(`28 00 4E 02` = 40 × 590). First observed case of this PolyPascal
file-format detail (relevant to TODO §I). Note it duplicates the source
constant `maxterm = 40`; nothing in INSTALL.PAS reads the header back
(it loops `1 TO maxterm`), so the header is written metadata.

A record is a PolyPascal ShortString: byte 0 = length (0..31), bytes
1..31 = characters. **An empty slot is length byte 0** — the character
bytes may still hold stale data (see edit traces).

## Slot inventory (all 40 records, VERIFIED-BINARY)

17 populated slots (0–16) and 23 empty (17–39). TRM slot names match
`INSTALL.DAT` record names byte-for-byte in all 17 cases (`savec` writes
both from `data.termname`, so agreement is by construction — verified).

| Slot | Len | Name (TRM byte-for-byte) |
|---|---|---|
| 0 | 19 | Digital Rainbow 100 |
| 1 | 9 | Osborne 1 ⚠ edit trace, see below |
| 2 | 19 | NCR Decision Mate V ⚠ edit trace |
| 3 | 28 | Regnecentralen RC-702/RC-703 ⚠ edit trace |
| 4 | 21 | Regnecentralen RC-855 ⚠ edit trace |
| 5 | 31 | ICL Comet, HH MPS-3000 (F3 ROM) |
| 6 | 31 | ICL Comet, HH MPS-3000 (F4 ROM) |
| 7 | 31 | ICL Comet, HH MPS-3000 (F6 ROM) |
| 8 | 15 | Gemini Galaxy 2 |
| 9 | 11 | EPSON QX-10 |
| 10 | 9 | DEC VT-52 |
| 11 | 12 | Sharp MZ-80B |
| 12 | 13 | NewBrain CP/M |
| 13 | 13 | Philips 2000C |
| 14 | 17 | Adler Alphatronic |
| 15 | 12 | SpectraVideo |
| 16 | 24 | IBM PC with Baby Blue II |
| 17–19, 23–39 | 0 | empty (clean) |
| 20, 21, 22 | 0 | empty, **ghost "Philips 2000C"** in char bytes |

Slot 16 being "IBM PC with Baby Blue II" (an 8086 card for the IBM PC,
running CP/M-80) is a nice period anchor; three ICL Comet variants differ
by ROM revision (F3 uses `ESC 11`+offset-1 gotoxy; F4/F6 use `ESC 3D`).

## Edit traces / ghost names (VERIFIED-BINARY observation; HYPOTHESIS for story)

ShortString semantics mean shrinking a name only requires updating the
length byte — the characters survive. Observed residue:

- Slot 1: name `Osborne 1` (len 9); bytes 10–16 still read `" & Exec"`
  → an earlier edit shortened `Osborne 1 & Execute` (the real terminal is
  "Osborne 1 & Executive"; the same truncation shows up in the DAT copy).
- Slot 2: `NCR Decision Mate V` followed by residue `ochrome`.
- Slot 3: `Regnecentralen RC-702/RC-703` followed by residue `33`
  (an earlier 30-char form, e.g. `…RC-7033` or longer suffix).
- Slot 4: `Regnecentralen RC-855` followed by residue `/RC-703`
  → previously `Regnecentralen RC-855/RC-703`.
- Slots 20–22: length 0 but full ghost name `Philips 2000C` — three
  deleted configurations (deleted the same way: zero the length byte).

Interpretation (HYPOTHESIS, not confirmed): the shipped TRM/DAT were
themselves edited with PolyPascal's own INSTALL before shipping — names
renamed in place and three slots cleared. The DAT file's tail (10,355
zero bytes) shows the cleared/never-used region. Who performed the edits
and when: unknown.

## Semantics from INSTALL.PAS (CONFIRMED-BY-SOURCE)

- `tf: FILE OF str31`; `tnam: ARRAY[1..maxterm] OF str31` loaded at
  startup: `FOR i:=1 TO maxterm DO read(tf,tnam[i])`.
- TRM/DAT presence is optional: `{$I-} reset(tf); reset(df); {$I+}` then
  `insfile := iores=0`; without them only manual configuration works
  (`noinst`: "you cannot load or save standard configurations").
- **Slot pairing rule**: slot *c* of TRM ↔ record *c−1* of DAT
  (`seek(tf,c-1)` / `seek(df,c-1)`), both indexed from `cc + ord(ch) - 65`
  in the A–J menus. Loading checks `tnam[c] <> ''`, not the DAT name.
- Browse UI pages through slots 10 at a time (`lsconfig`: pages
  `(cc+9) DIV 10`, RETURN advances `cc` by 10, wraps at `maxterm`).
- Save into an occupied slot overwrites both TRM and DAT record
  ("you will not be able to load the configuration again" if the name is
  left empty — because load requires `tnam[c] <> ''`).
- `savec`/`loadc` move `pdatrec` (590 B) anchored at `addr(data.termname)`
  — i.e. the DAT record is *not* the whole `datarec`, only termname→end;
  the 312-byte PPAS.COM tail corresponds field-for-field to the part of a
  DAT record beyond byte 312 (rdelay onward) — see installer.md for both
  layouts.

## Reproduce

```
python3 tools/parse_install.py            # human table (all sequences)
python3 tools/parse_install.py --json     # -> analysis/installer-config.json
```

## Why this matters for the project

- TRM/DAT give 17 named CRT profiles with exact escape sequences — the
  ground truth for how PPAS drives terminals; the runtime emit-routines
  for these sequences are candidates when extending the runtime catalogue
  (search for e.g. the `ESC 3D` gotoxy emitter).
- The typed-file header (`count,recsize`) is a reusable format fact for
  reading *any* PolyPascal `FILE OF` artifact in later §I compiler
  comparisons.
- The RC-702/703 config in `org/PPAS.COM` matches TRM/DAT slot 3 —
  the shipped compiler is preconfigured from this very database:
  **the whole 590-byte DAT record is byte-identical** to the COM's
  head part (termname..f3, 332 B at file 32) spliced to its tail part
  (rdelay+altkey, 258 B at file `0x1E04`) — VERIFIED-BINARY 2026-12-24,
  upgraded from the earlier "22 fields" claim (altkey included: 7
  nonzero bytes match exactly).
