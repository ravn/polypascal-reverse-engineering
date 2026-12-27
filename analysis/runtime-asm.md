# Runtime prefix as annotated assembler source (pasmo)

`samples/source/RUNTIME.ASM` is the PolyPascal-80 V3.10 runtime
prefix as annotated, assembleable Z80 source. **Byte-identity is
verified**: pasmo assembles it to the 7,694 bytes at file offsets
`0..0x1E0D` (addresses `0100h..1F0Dh`) of `work/program.com`
exactly, and that prefix is shared by all generated .COMs with
default flags (first per-program difference at file offset `0x1E0E`).

## Method

1. Disassemble the ground truth (`work/program.com`, PRIMES with
   default flags) with z80dasm via `tools/disasm_prefix.py`
   (file-offset end `0x1E0D`, i.e. through the startup stub at
   `1F01h..1F0Ch`).
2. Convert `analysis/runtime-disasm.asm` to pasmo source with
   `tools/disasm_to_pasmo.py`: `org 0100h`, config head emitted as
   `db`, relative jumps rewritten to `L_XXXX` labels, routine
   labels (`r_XXXX`) and comments from
   `analysis/runtime-routines.json`, and a trailing `db 021h` for
   the shared `ld hl` opcode at `1F0Dh` (its operands are patched
   per program, first diff at file `0x1E0E`).
3. Assemble with pasmo in Docker and byte-compare against
   `work/program.com[:0x1E0E]`:
   `docker run --rm -v "$PWD":/work pasmo pasmo --alocal /work/samples/source/RUNTIME.ASM /work/work/runtime.bin`.
   **`--alocal` is REQUIRED**: `_LXXXX` intra-block jump targets are
   pasmo local labels (underscore-prefixed names become local,
   scoped between global labels). Without the flag those labels are
   undefined symbols; cross-scope references to them are a hard
   error (never a silent mis-bind), so a stale scope cannot
   corrupt bytes unnoticed. The byte oracle drives every fix:
   a mismatch means a wrong disassembly walk (data decoded as
   code) or a pasmo syntax quirk — never a silent edit.

## Data spans (VERIFIED-BINARY via the byte oracle)

Instructions inside these address ranges are emitted as `db` (the
z80dasm walk goes wrong when data is decoded as code):

| Range | Content |
|---|---|
| `0103h..0263h` | Compiler config head (edofs/pstwd, terminal name, geometry, escapes) |
| `0DCEh..0DF3h` | real_ln lookup table |
| `0F1Ch..0F69h` | Table referenced by `ld ix,00f46h` at `0F6Ah` (random-seed material, HYPOTHESIS) |
| `12B8h..12F3h` | pwrten exponent table |
| `1E6Eh..1E7Ch` | `"USER INTERRUPT\0"` |
| `1E85h..1E88h` | `"I/O\0"` |
| `1E8Eh..1E97h` | `"EXECUTION\0"` |
| `1EACh..1EB1h` | `"T PC=\0"` (leading `A` printed via `0048Bh`) |
| `1EBDh..1ED0h` | `"INSUFFICIENT MEMORY\0"` |
| `1ED6h..1EEAh` | `"Program terminated\r\n\0"` |

The ASCII run at `1E9Bh..1EA2h` is deliberately left decoded as
code: its first byte is the displacement of the `jr nz` at `1E9Bh`,
so whether it is a `" ERROR \0"` string or a jump is not decidable
from the bytes alone. Byte identity is unaffected either way.

## Names (added 2026-12-26)

Labels use the vendor names from `symbols/PPAS.SYM` wherever the
address is emitted as an instruction start (126/136 names; the
other 10 are mid-instruction entries like `13B1h ASSIGN_CURSTR`).
Every call/jp target inside the prefix carries a label: vendor
name, or a neutral `r_XXXX` label for unnamed internal helpers
(comment records the call-site count; NO semantic name is
invented -- e.g. `r_0A49` is called from 13 sites inside the REAL
package). Relative-jump targets use the same naming, else
`L_XXXX`. `BDOS equ 00000h` names the CP/M entry. Targets that
cannot carry a label keep the numeric address plus a comment:
outside the shared prefix (`jp z,0288fh` -> per-program code),
mid-instruction SYM symbols (`call 0167eh ; SYM: READ_INTEGER
(not on a walk boundary)`), or raw-db mid-instruction entries.
All rewrites are byte-identical because pasmo resolves a label to
the same 16-bit value (344 named references total).

Name quirks (VERIFIED by assembling all 136 names as labels in a
probe file):
- `SHL` and `SHR` are pasmo expression operators and cannot be
  labels; they appear as `SHL_`/`SHR_` (PPAS.SYM names at
  `078Ah`/`0792h`).
- z80dasm pads 16-bit immediates with a leading zero
  (`call 00325h`), so the operand regex needs an optional `0?`;
  a 4-digit-only regex silently matches nothing.
- `tools/disasm_prefix.py` writes call/jp target names as a
  separate `; -> NAME` line: appending them to the instruction
  line breaks the trailing `;ADDR` the converter's line parser
  anchors on (this silently swallowed instructions from the walk
  until the byte oracle rejected the truncated output).

## Quirks that the byte oracle exposed

- z80dasm prints relative jumps as `$+N` / `$-N` where N is the
  raw displacement byte **plus 2** (its `$` is the jump
  instruction's own address, not the next byte). Converter target
  formula: `target = addr + N`.
- Mid-instruction entries are real code: `jr nz` at `19ADh` and
  `19DCh` both land at `19C4h`, inside `ld bc,0D3Eh` at `19C3h`
  (the `3Eh` re-decodes as `ld a,0Dh`); `jr nz` at `1EAAh` lands
  at `1EEDh` inside `ld hl,(001e6h)` at `1EEBh`. No label can sit
  mid-instruction, so the converter emits the raw ground-truth
  bytes there with a comment.
- pasmo parses letter-leading hex (`A7h`) as a symbol; `db`
  values are emitted with a leading zero (`0A7h`).
- Harmless: pasmo warns `Var r_XXXX is never used` for the
  documentation-only routine labels.

## Verification command

```sh
python3 tools/disasm_prefix.py work/program.com 0x1E0D
python3 tools/disasm_to_pasmo.py
rm -f work/runtime.bin
docker run --rm -v "$PWD":/work pasmo pasmo \
    /work/samples/source/RUNTIME.ASM /work/work/runtime.bin
python3 -c "
a=open('work/runtime.bin','rb').read()
b=open('work/program.com','rb').read()[:0x1E0E]
print('IDENTICAL' if a==b else 'MISMATCH', len(a))"
```

Assembling takes the `pasmo` Docker image (`tools/pasmo.Dockerfile`).

## Known limits

- `0264h..0324h` (BDOS dispatch and helpers) is decoded as code
  but not yet semantically annotated; `analysis/runtime-routines.md`
  records what is known.
- The prefix in `org/PPAS.COM` itself differs (14 bytes below
  `0x1E0E`) because it is a configured copy with its own runtime
  geometry; `work/program.com` is the canonical ground truth.
- llvm-objdump (llvm-z80) uses the backend's own
  `Z80Disassembler` and was verified by the owner on ELF/clang-z80
  objects; it is a candidate for ELF objects, not a replacement
  for z80dasm on raw .COM prefixes (unverified here).

## Workflow handoff (2026-12-27/28, batches 13-41) -- for the next agent

### The model (and why)

- `samples/source/RUNTIME.ASM` is a BUILD ARTEFACT:
  `tools/disasm_to_pasmo.py` regenerates the ENTIRE file from
  `work/program.com` (byte oracle) + script tables (DESCRIPTIVE
  names/plates ~lines 586-735, DATA_SPANS, FP_SPANS). NEVER
  hand-edit RUNTIME.ASM -- edits are lost on every regeneration.
  Knowledge goes into the script or the two include files.
- Hybrid design: mechanical byte-emission is generated; text that
  carries meaning lives in hand-written gated sources --
  `samples/source/ppmath48.asm` (Math48 FP core, verbatim listing
  copy, `;VENDOR:`-marked edits) and `ppmath48b.asm` (series
  evaluators, span [0F70h,0FC2h)). Completeness invariants:
  multiset line-diff ppmath48.asm vs archive_cache/pasta80/
  math48.asm lines 1..494 must stay EXACTLY 16 removed/7 added
  (the VENDOR glue sites); ppmath48b.asm vs lines 1140..1199:
  12 removed/changed + 11 added.
- Why a converter instead of hand-editing the source (owner
  discussion 2026-12-27, summarised for continuity):
  (1) the first ~5000 lines were transcribed from the binary
  deterministically by the script -- hand transcription is where
  errors breed; (2) the recurring knowledge-edits are global
  mechanical ops (41 batches of renames/reformatting: one rename =
  one DESCRIPTIVE entry, vs sed across 5000 lines touching DEFB
  and mid-instruction db's); (3) raw DEFB data spans (350+ B
  tables) are unmaintainable by hand; (4) git diff of the script =
  pure knowledge delta, reviewable. HONEST FLAG: this decision is
  from the batch-13 era and has NOT been re-evaluated; switching
  to source-first (edit RUNTIME.ASM directly, gate as judge,
  script demoted to bootstrap) is a legitimate owner call if the
  owner prefers it.
- Oracle layering: byte identity (cmp) is the HARD gate and fully
  sufficient FOR THE BYTE LAYER, but silent on labels/comments/
  semantics. Case study: the batch-38 FPADD/FPSUB label swap
  PASSED byte-identical and was still wrong -- fixed via
  branch-target analysis + the official Danish manual (non-byte
  oracles). Semantic claims need independent ground truth:
  archive_cache/jbox/MATH48DK.TXT (official Math48 manual), owner
  readings (drive DESCRIPTIVE pseudo-code), independent value
  recomputation (VERIFIED-VALUE mantissas). Never "N builds agree"
  (equivalence oracle, not correctness).

### The gate (verbatim; run after EVERY generator/include change)

    cd /Users/ravn/work/polypascal80-ghidra && rm -f work/runtime.bin \
      && python3 tools/disasm_to_pasmo.py >/dev/null 2>/tmp/gen.err \
      || echo GEN_FAIL; grep -v "^note:" /tmp/gen.err; \
      docker run --rm -w /work/samples/source -v "$PWD":/work pasmo \
      pasmo --alocal /work/samples/source/RUNTIME.ASM \
      /work/work/runtime.bin 2>&1 | grep -v "WARNING: Var"; \
      cmp <(head -c 7694 work/program.com) work/runtime.bin && echo IDENTICAL

- `-w /work/samples/source` MANDATORY (pasmo resolves INCLUDE from
  CWD only). `rm -f` + GEN_FAIL guard against stale-bin false pass.
  The four "note: mid-instruction entry" lines are expected.

### pasmo 0.6.0 verified limits (probed 2026-12-27)

- Expressions: INTEGER only, values held 16-bit internally
  (`X EQU 12345678h` + `ld bc,X>>8` -> 0x0056: truncates BEFORE
  shifting). 40/48-bit literals give silent garbage
  (`0490FDAA221h>>32` -> 0xA221). Float literals rejected.
  No `>`/`<` byte operators, no `&`/`AND` (parse errors).
  => Constant-loader halves CANNOT be computed in pasmo source;
  they stay literal bytes emitted from the binary.

### Format truths (cross-refs; do not re-derive)

- patterns.md P4: IDENTICAL accumulator format Math48 <->
  PolyPascal (L=exponent, mantissa (B|80h).CDE.H hidden-bit,
  B.7 sign, H shift-guard). Only the 6-byte MEMORY serialisation
  differs (vendor GETCIX loads L,H,E,D,C,B from IX+0..5 --
  exponent first/LSB-first per manual 23.1.2 -- vs listing
  C,B,E,D,L,H).
- AC1@0FC2 = 1.0 (hidden-bit), NOT 0.0; zero is exponent 00h
  (batch-41 correction; earlier name REAL_LOAD_ZERO was wrong).
  EQUAL@0FE8 = listing EQUAL verbatim (batch-40).
- z80dasm `$+NN`/`$-NN` = DECIMAL from the JR instruction's own
  address (proved vs raw bytes at 0F8A, 0FA1, 0A9C).

### Traps that actually bit (avoid re-discovery)

- xxd slices starting mid-instruction make jr displacements
  masquerade as opcodes (phantom POP HL, batch 38).
- Never inline multi-line scripts into `docker run bash -c` /
  heredocs; for archived CRLF files use `.gitattributes` `-text`
  and verify blob == fetched sha256 after merges.
- MANIFEST regen: SKIP={.git,.venv,archive_cache,work,.logs,bin}
  + MANIFEST.json itself; inline walk recipe documented in
  PROJECT.md (no committed script). The ghidra/ submodule tree IS
  counted (explains count jumps when Ghidra builds land).
- git merge inside long `&&` chains can silently no-op: run it as
  its own command, verify `git log -1` before `git branch -d`
  (PROJECT.md ritual trap). Commits: 50/72 + Co-authored-by
  trailer, branch -> merge -> MANIFEST -> push.

### Open items

- Low-region r_ helpers unnamed (await owner readings).
- RANDOM_REAL@0FF0 [0,1) scaling: structural HYPOTHESIS only.
- usercode-str-concat-caller (STR_CONCAT caller stack cleanup):
  blocked, owner-deferred.
- Optional, owner-gated: plates REAL_CONST_PI/SQRT2/LN2 (script
  lines 586-594) still use the PP-side names; 0FCA/0FDE are now
  known = Math48 ACPI/ACLN2 (value-identical) -- rename/annotate
  on owner go.
- Math48 manual STAK figures (FPADD 10 B, FPSUB 12 B, FPMUL/DIV
  16 B) unverified against call sites -- potential extra oracle.
