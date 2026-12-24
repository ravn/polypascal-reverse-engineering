# Real CP/M 2.2 testbed (z80pack cpmsim) — reproducible recipe

Established 2026-12-24 to settle the DATABASE.PAS `{$I}` question with a
REAL CP/M on a real Z80 emulator (owner request: not an emulated-CP/M
project like cpmemu). Result: **the second-`{$I}` failure is not cpmemu's
fault** — see `analysis/distribution-validation.md`.

## What this is

z80pack release 1.39 (github.com/udo-munk/z80pack, Frank Stone lineage),
`cpmsim/`: Z80 simulator + genuine CP/M 2.2 (Kildall sources, BSD-style
licence) + Z80 CBIOS V1.2 for Z80SIM. This is CP/M 2.2 executing as
guest software on a Z80 instruction simulator — what the owner asked for.

## Build (macOS arm64, verified)

```
git clone --depth 1 https://github.com/udo-munk/z80pack /tmp/z80pack
cd /tmp/z80pack/cpmsim/srcsim && make          # -> ../cpmsim
cd ../srctools && make                          # cpmrecv cpmsend bin2hex mkdskimg
```

## Disk images

- System: `disks/library/cpm22-1.dsk` (A:), tools/dev on
  `cpm22-2.dsk`; raw images, geometry from `srcsim/simio.c` table:
  **77 tracks x 26 sectors x 128 B**, 256,256 B.
- `cpmsim` resolves `disks/drivea.dsk|driveb.dsk` from cwd first
  (`-d <path>` or DISKSDIR fallback), so run it from a scratch dir.
- `bye.com` (on A:) terminates the simulation.

## cpmtools access (files in/out)

Installed toolchain: `~/.local/bin/{cpmls,cpmcp,mkfs.cpm,...}` —
classic cpmtools-1.x diskdef dialect (seclen/sectrk/blocksize/maxdir),
def file `~/.local/share/diskdefs`:

```
diskdef z80pack8
seclen 128
tracks 77
sectrk 26
blocksize 1024
maxdir 64
skew 6
boottrk 2
end
```

`cpmls -f z80pack8 disks/driveb.dsk`, `cpmcp -f z80pack8 <dsk> file 0:NAME`,
`mkfs.cpm -f z80pack8 new.dsk` all verified working.

## Scripted console run

cpmsim needs `cpmrecv` on PATH (aux PUN/RDR pipes) and a live stdin —
a closed pipe produces endless `can't read console 0` spam:

```
cd /tmp/realcpm            # has disks/drivea.dsk (system), disks/driveb.dsk (data)
timeout 200 srctools/cpmsend /dev/null &        # feeder for auxin pipe
( printf 'B:\r'; sleep 2; printf 'PPAS\r'; sleep 4;
  printf 'L NAME\r'; sleep 2; printf 'P\r';
  for i in $(seq 1 30); do sleep 2; printf '\r'; done   # heartbeat
  printf 'Q\r'; sleep 2; printf 'A:\r'; printf 'BYE\r'; sleep 3 ) \
 | timeout 180 env PATH=$PWD/srctools:$PATH /tmp/z80pack/cpmsim/cpmsim > run.log 2>&1
grep -v "can't read console" run.log | tr -d '\r'
```

Gotchas (all hit this session):
- `L`, `P`, `Q` are PPAS *menu* commands — run `PPAS` first, then send them.
- `L x` only LOADS; `P` starts the compile-to-disk.
- Z80SIM CBIOS idles with `HALT`; if PPAS has interrupts disabled the
  simulator prints `INT disabled and HALT Op-Code reached at 0x0049` —
  that is a PPAS stall, not a CP/M bug.
- `BYE` lives on A: — `A:` first, or `BYE?` (file not found).

## Measured behaviours (VERIFIED 2026-12-24, PPAS.COM 5f5962397...)

| program | cpmemu (Docker) | real CP/M 2.2 (cpmsim) |
|---|---|---|
| TWD `{$I ONE1}{$I E1}` (E1 empty) | Error 4 "Dubleret identifier" E1:1 | stall (HALT), no message |
| TWB nested-include chain | compiles OK | opcode trap ED 2F at 0x00F7 |
| DBL10.PAS (27,239 B, 1 include) | loads+compiles (24,576 B) | **File too big** at `L` |
| DBS.PAS (26,600 B, 0 includes, comments stripped) | loads+compiles (24,576 B, byte-identical to DBL10) | loads OK, **Error 69 "Buffer overflow" line 38** (plain RECORD type decl) |
| DBSW.PAS (48 B wrapper + 26.6 KB `{$I DBSBODY}`) | loads+compiles (24,576 B, byte-identical to DBL10) | loads OK (no "File too big" - editor nearly empty, owner's TPA explanation confirmed for the load step), compile reaches ~progress 70 then **HALT @ 0x0049** |
| DATABASE.PAS + 4 includes | Error 4 NPFKEY:16 | stall at progress 150, DATABASE.COM 0 B |
| missing include file | Error 68 "Fil findes ikke" | Error 68 "Fil findes ikke" |

Same binary, two independent CP/M implementations, *different* failure
signatures for identical inputs + environment-dependent "File too big"
=> PPAS V3.10 reads uninitialised/out-of-range RAM around multi-include
handling and around its editor free-space check (HYPOTHESIS for the
mechanism; the differing signatures themselves are VERIFIED above).
Explains why real 1985 hardware (JET80 work disk DATABASE.COM, 24,448 B)
could compile what both simulators cannot.
