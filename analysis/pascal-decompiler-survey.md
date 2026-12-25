# Pascal-source decompiler survey (2026-12-26)

Owner question: can any RE tool besides Ghidra produce Pascal from
binaries? Research-agent report (channels: GitHub API, archive.org,
Wikipedia, StackExchange, Wayback CDX, Crossref, arXiv, datamuseum.dk;
general web search was unavailable, so negatives are channel-bound -
see "Gaps" section; Bing negatives carry NO weight).

---



I have comprehensive coverage. Compiling the report.

---

# Pascal-source decompilers: findings

## 1. Summary

**No general-purpose decompiler emits Pascal.** Hex-Rays, Ghidra, RetDec, Binary Ninja, Snowman, JEB, radare2/rizin and angr are all confirmed C/C++-only (or pseudo-C) — verified from their own docs, not assumed. **No historical (1980s–90s) tool that decompiled native code into Pascal has been found for any platform**, including Z80/CP/M; the Delphi-era "decompilers" (DeDe, IDR, etc.) emit commented assembly wrapped in `.pas` files, not recompileable source.

**But the question has a real positive answer, and it is directly relevant to you:** several **2026-era tools genuinely emit Pascal from native code**, and one — **`hcddr/tp3-decompiler`** — targets **CP/M-80 / Z80 Turbo Pascal `.COM` files**, architecturally identical to your PolyPascal-80 target, using exactly the methodology your own `tools/ppas_decompile.py` already uses (symbolic Z80 → structured Pascal → recompile-and-compare). Separately, `talisto/ghidra-turbo-pascal` is the "Ghidra extension that post-translates decompiled C to Pascal" you asked about, and `int19h/aow` is a live, serious Delphi-1999→Free-Pascal reconstruction via Ghidra.

I also verified (Wikipedia, verbatim) that **PolyPascal is Hejlsberg's compiler that Borland licensed as Turbo Pascal** — relevant to how far `tp3-decompiler`'s TP-specific tables transfer. See §7.

*Caveat on method:* general web search was unavailable from this host (§8). Negatives below are from archive.org, GitHub API, Wikipedia, StackExchange API, Wayback CDX, arXiv, and vendor docs — those carry weight. Anything I could not check with a working channel is marked **UNVERIFIED**.

---

## 2. Modern general decompilers — all confirmed C-only

| Tool | Output language | Arch coverage | Z80/CP/M? | Status | Source |
|---|---|---|---|---|---|
| **Hex-Rays (IDA)** | **"readable C-like pseudocode text"** | "60+ processor disassemblers" but only **"12 types of … decompilers … from PC and ARM to MIPS"** (x86, ARM, MIPS, PPC, RISC-V, V850, TriCore seen) | ❌ no Z80 decompiler | maintained | https://hex-rays.com/decompiler/ |
| **Ghidra** | **"converts the binary representation of individual functions into a high-level C representation"** | SLEIGH-based; **Z80 present** (`z80.slaspec`, `z80.pspec`) | ✅ decompiles Z80 → **C** | maintained | `NationalSecurityAgency/ghidra:Ghidra/Features/Decompiler/src/main/help/help/topics/DecompilePlugin/DecompilerIntro.html`; local `work/ghidra/ghidra-12.2/Ghidra/Processors/Z80/data/languages/` |
| **RetDec** | **"Output in two high-level languages: C and a Python-like language."** | retargetable (LLVM) | ❌ | *"basic project maintenance continues… only a very limited development"* | `avast/retdec:README.md:15,17,34` |
| **Binary Ninja** | HLIL / **"Pseudo C"**. *"features a decompiler that produces High Level IL (HLIL)… HLIL is not intended to be a representation of the code in C… offers an option to render the HLIL as a decompilation to 'Pseudo C'"* | many | ❌ | maintained (v6.0) | https://docs.binary.ninja/guide/index.html |
| **Snowman** | **"native code to C/C++ decompiler, supporting x86, AMD64, ARM and MIPS"** | x86/AMD64/ARM/MIPS only | ❌ | **abandoned**, last push `2017-09-29` | `nihilus/snowman:README.md` |
| **JEB** (PNF Software) | Dalvik→**Java**; native→**C++** (*"Partial Class Recovery and Decompilation to C++ for programs compiled with MS VCPP"*) | x86/x64, ARM/64, MIPS/64, RISC-V; AVR 8-bit only "Planned" | ❌ | commercial, maintained | https://www.pnfsoftware.com/jeb/x86, `/jeb/features` |
| **radare2** | no built-in decompiler; **`r2dec-js`: "Converts asm to pseudo-C code"**; `r2ghidra` = "Native Ghidra Decompiler for r2"; `r2retdec`→RetDec | via plugins | ❌ | maintained | `wargio/r2dec-js:README.md`, `radareorg/r2ghidra` |
| **rizin** | `rz-ghidra`: *"Deep ghidra decompiler and sleigh disassembler integration for rizin"*; `rizinorg/rz-retdec` | via plugins | ❌ | maintained (rz-ghidra pushed 2026-12-22) | `rizinorg/rz-ghidra` |
| **angr** | no source emitter; docs have an "angr Decompiler" page but it is an IR/RE framework | VEX | ❌ | maintained | https://docs.angr.io/en/latest/analyses/decompiler.html |

**Naming trap worth recording:** Ghidra's IR is called **p-code** and its manual is the *"P-Code Reference Manual"* (`DecompilerConcepts.html`) — nothing to do with Pascal P-code. And **"DCC"** is *not* an LLM tool: it is **Cristina Cifuentes's 1990s decompiler** targeting C/ECOFF (`8l/dcc` — "dcc decompiler by Cristina Cifuentes"; also `Nico01/dcc`, `patriksevallius/dcc_ng`, `biappi/DCC`).

---

## 3. Delphi-family reconstructors (Win32 PE only — none apply to CP/M)

**Consensus negative, vendor-level:** the Delphi RE community wiki states of Dede/RevendPro/MRIP/DfmExplorer/Exe2Dpr: *"As far as I know none of these decompile to delphi source code; the best that they do is **well commented assembler**."* And for DeDe specifically (About.com, archived): *"pas files contains the mentioned above well commented ASM code. **They can not be recompiled!**"* — *(subagent-verified via Wayback; I did not re-fetch)*.

| Tool | Input | Delphi versions | Output | Status | Source |
|---|---|---|---|---|---|
| **IDR — Interactive Delphi Reconstructor** | **Win32 PE EXE + DLL**, static analysis | **"Delphi2 – Delphi XE4"** (README verbatim) | Pascal-ish class/unit recon + heavily commented asm bodies | 1183★; **last code push 2023-08-09** | `crypto2011/IDR` (README) |
| **IDR (Pascal port)** | same | same | same | 54★, pushed 2020-04-10 | `tmcdos/IDR` |
| **IDR-XE11** | same | same | same | MIT, **pushed 2024-02-18** | `tony2u/IDR-XE11` |
| **idr-cli** — "Modern VCL-free CLI for IDR" | same | same | same | MIT, **pushed 2026-06-23** ← most active IDR line | `ajsb85/idr-cli` |
| **IDR (MIT fork)** | same | same | same | 5★, 2020-04-24 | `fobricia/IDR` |
| **The DeDe** | Win32 Delphi PE (≈ up to D7) | — | DFM + `.pas` containing **asm**, not recompileable | **Abandonware.** I verified via Wayback CDX: `thededecompany.com`'s **earliest capture is 2024-01-22** (301, then 403/parked) → no period documentation. archive.org metadata search `dede delphi` → 3 hits, none the tool. **Vendor/year/price UNVERIFIED** | Wayback CDX (my query) |
| **"Insider"** | — | — | — | ❌ **UNVERIFIED — no evidence found.** My archive.org queries (`delphi decompiler insider`, `dede delphi`) → `numFound=0`; Wayback CDX `*insider*decompil*` → 0 rows; GitHub, StackExchange empty |
| **Delphi Decompiler** (delphi.decompiler.com) | Win32, **Delphi 4/5 only** (subagent, Wayback 2002) | — | VMT-derived class structure + asm | **dead** — DNS fails today (my check: `000`) |
| **Delphi Decompiler (Ray Konopka / DemoSite)** | Win32 | — | — | **could not verify** — `raykonopka.com` unreachable from here. **UNVERIFIED** |
| EXE2DPR v1.0 (1997-12-15) | Delphi 2.0/3.0 | — | forms + event **addresses**, no bodies | archived ✅ (my query: `numFound` hit) | https://archive.org/details/exe2dpr |
| EMS Source Rescuer (2003) | Delphi/C++Builder | — | skeletons; self-declared *"Not a decompiler"* | archived ✅ | https://archive.org/details/ems-src-rescuer |
| Delphi RTTI eXtractor 0.5.3 | D2010–XE3 | — | enhanced RTTI + asm listing | archived ✅ | https://archive.org/details/delphi-rtti-e-xtractor-0.5.3-and-gui.-7z |

**→ None claims any CP/M, Z80, 8-bit or 16-bit support. All are useless for PolyPascal-80.**

**★ The one genuinely serious modern Delphi→Pascal reconstruction:** **`int19h/aow` — "Age of Wonders (1999) decompiled"**, Pascal, **pushed 2026-12-24** (active). A real Ghidra pipeline (`CreateDelphiFunctions.java`, `ApplyDelphiClasses.java`, `DecompileFunctions.java`, `ExportSignatures.java`) plus `tools/emit_pascal.py`, which maps Ghidra's C types to Pascal (`C_TO_PAS = {'byte':'Byte', 'int':'Integer', 'AnsiString':'string', …}`) and emits *"one unit per game module, every class with its fields at the right offsets and its methods in VMT order… Every unit compiles with Free Pascal."* Its docstring is blunt: *"Nothing here is final source; it is the frame that recovered method bodies get pasted into."* — `int19h/aow:tools/emit_pascal.py:1-14`, README lines 146–169.
`ZennarRoar/Pythia` ("Modern Delphi Decompiler", GPL-3.0, 1★, **empty README**, pushed 2026-03-21) is unsubstantiated.

---

## 4. Historical (1980s–90s) Pascal decompilers — nothing found

**Verdict: no 1980s/90s tool decompiled native machine code into Pascal — for Z80/CP/M-80, 8086/MS-DOS, 6502 or 68000.** What existed, by category:

**(b) Reverse assemblers (emit asm — NOT what you want):** DZ80, ZRD, Dezasm, Relogix, AIO/Z80, REZ, RESCU, Sourcegen (Atari 6502), Super Sleuth Disassembler (Z80/8080/8085), `jj101k/z80-decompiler` (name notwithstanding, emits asm). *(subagent-verified)*

**(c) P-code tools — VM bytecode, not Z80.** All authentic period tools are **mnemonic disassemblers**, not decompilers: ABT `DUMPPCODE` (*Pascal Tools II*, ©1981), **Chris Wilson's `DECODE` "P-CODE DECODER" (©1981)** — *verified by me*, in *Apple Pascal Trickkiste* (Pandabooks 1985) p.195, with segment dictionary `MTYPE: (UNDEF, PCODEMOST, PCODELEAST, PDP11, M8080, Z80, GA440, M6502, …)`; SofTech MicroSystems `DECODE.CODE` (1983, doc 1-110.41.A) — *verified by me*, *"provides access, in symbolic form, to all useful items contained in code files"*; Datamost PDQ (1983, $49.95). **None produces Pascal.**
**Terminology, *verified by me*,** *Byte* Feb 1982: *"The object code is called **p-code (pseudocode)** if derived from a UCSD Pascal source file…"*.

**(a′) The genuine period decompilers were for Forth and BASIC, never Pascal:** Binary to Applesoft (Simulation Software, 1983, $60, 6502→Applesoft BASIC), FORTH-32 "structured decompiler" (Quest Research, 1983, $195, 8086→FORTH), MVP-FORTH Programming Aids, SSI xForth.

**The decisive contemporaneous negative — *subagent-verified verbatim, I did not re-fetch*:*** *Softalk PC* vol. 3 no. 2 (July 1984) reader Q&A: *"What you need is a decompiler, and **we know of none available for micros**."* — https://archive.org/download/softalk-pc-v3n2-1984-07/

**The real 1980s answer to "recover Pascal from a Pascal binary" was interface-level, not source-level:** **`INTRFC`** (D.J. Murdoch, May 1988, public domain) decodes **`.TPU`/`.TPL`** symbol areas and prints *interface declarations only* — *"INTRFC only looks at the symbol area"*. **Subagent read the actual `INTRFC.DOC`.** Also `TPU2ASM` (TPU→**assembly**), `TPUMOVER` (Borland relocator).

**Strongest documented negatives (subagent-run; plus my own):** 2,288+ magazine items OCR-swept (Byte 354, Dr Dobb's 275, Kilobaud 160, Softalk 109, Atari Magazin 208, ST-Computer 106, Commodore User 544, Ahoy! 199…) → **0 Pascal-decompiler hits** (pattern set validated against the Forth/BASIC positives); Yugoslav shareware CD `Sezamfile_97` `ALLFILES.TXT` (171 KB, my-verified URL) → `decompil`=0; Newsflash PC CD #2 (1994) → 0; **Danish CP/M BitArchive `datamuseum.dk/aa/cpm`** (346 KB index, same provenance as your target) → `DECOMP`=0, `UNCOMP`=0, `DISASM`=0, `REVERSE`=0; seasip.info CP/M software index → no decompiler; z80.info → `decompil` occurs 0 times; cpm.z80.de/develop.htm → none. **My own queries:** StackExchange API `cpm decompiler` → 0 across all sites; `pascal decompiler` on retrocomputing → exactly 1 hit (Wizardry/UCSD Pascal, https://retrocomputing.stackexchange.com/q/28468); archive.org `title:"pascal decompiler"` → `numFound=0`.

**Academic literature 1980–1999 (Crossref, subagent):** no paper on decompiling Pascal-compiled code. The classic is Cifuentes & Gough 1995 (*C*/ECOFF, `dcc`); closest analogue is Johnstone/Scott/Womack 1999, *DSP assembler → ANSI-C*.

**Genuine bytecode→source decompiler inside the window — but VB, not Pascal:** DoDi's **VBDIS/VBDIS3** (Dr Hans-Peter Diettrich, 1994–97) decompiled Win16 VB P-code to VB source; archived at `AlexeyTolstopyatov/VBDIS3.67e_Reloaded_Rev3_DoDi_s_VB3Decompiler` and `TheDysk/DoDi-VB3-Decompiler-Tools`.

**Named candidates from the brief and others — verdicts:**
- **Insider** — ❌ **UNVERIFIED, no evidence exists** (see §3).
- **Dismac** — ❌ not a Pascal decompiler (Brazilian hardware / 2001 Java toolkit).
- **SourceGen** — ❌ 6502 disassembler/annotator, not Pascal.
- **PDM, REPS, P6, Polymorph, P-Decomp, "Pascal Source Generator", "Uncompiler"** — ❌ nothing found.
- **"Dekompilator Pascal" / "раскомпилятор" / "dekompilátor"** — ❌ zero archive.org hits (only two 2002 Czech PC World cover CDs).
- ⚠️ **`PASTURE` / `PASTRIX` (Volker Hemsen, Atari ST / Turbo Pascal) — best remaining open lead, UNVERIFIED as a decompiler.** Only evidence: `gitedmond/Atari_ST_Sources :: Pascal/Volker Hemsen/PASTURE/PASTURE.INF` referencing `F:\STPASCAL\PASTRIX`. Needs Atari ST specialist archives.

---

## 5. Modern tools that **do** emit Pascal from native code — the real answer set

| Tool | Target arch / format | Output | Maintenance | URL | Applies to PolyPascal-80? |
|---|---|---|---|---|---|
| **★ `hcddr/tp3-decompiler`** | **CP/M-80, Z80, Turbo Pascal 1.00–3.01 `.COM`** (has own Z80 emulator w/ CP/M BDOS+BIOS) | **Pascal source**, goal *"byte-identical round-trip"*; optional commented `.ASM` (`-a`/`-A`) | Python; **created 2026-12-03, pushed 2026-12-15**; **no LICENSE**; **AI-authored** (README: *"Alles hier stammt von - claude sonnet 5.5"*; `doku/STAND.md`: *"Erstellt mit Claude Sonnet (Anthropic)"*) | https://github.com/hcddr/tp3-decompiler | **YES — closest known match.** `doku/STAND.md` (verified) lists **14 byte-identical round-trips**: `SOLITAIR.COM`, `SUPDIR.COM`, `zdir.com`, `totape.com`, `tinst.com` (~2400 lines), `GINST10/11.COM`, `dos-in/out.com`, `TPTERM.COM`. Its `tpdecomp/{machine,structure,pasgen,decomp,rtl_tables}.py` + `tools/z80cpm.py`/`rt2.py` are **the same architecture as your `tools/ppas_decompile.py`** |
| **`FyiurAmron/pascal-decompiler`** (`tpdecomp`) | **DOS `.EXE` (16-bit x86), `.TPU`, `.TPL`**, Turbo Pascal **5.5 / 7.0** | **Pascal source**; rebuild-and-compare for TP 7.0; retains asm/raw bytes where unsafe | Python 3.9+/Capstone + standalone Rust CLI; **pushed 2026-12-22**; no license; 0★ | https://github.com/FyiurAmron/pascal-decompiler | ❌ x86/DOS only — but the **`.TPU` unit-reconstruction** and ledger/rebuild design are worth copying |
| **`ashdnazg/obrut`** + **`socher`** | **Turbo Pascal 3.01A, MS-DOS/8086 `.COM`** (dosemu2) | Pascal — a **matching decompilation** (3554 lines) of one specific game | MIT/Rust; created 2026-12-01 (obrut) / 2026-01-18 (socher). README: *"it will most likely crash out of the box with any other input"* | https://github.com/ashdnazg/obrut , `/socher` | ❌ 8086, one-binary-specific. Methodology study only |
| **★ `talisto/ghidra-turbo-pascal`** | **DOS MZ (16-bit x86), Borland Pascal 7 / TP 7**, VROOMM `.OVR` overlays | Ghidra **C pseudocode → Pascal** via a real `pascal_emit/` package (`body_converter.py` 61 KB, `pipeline.py` 32 KB) | Python+Java; **created 2026-03-25, pushed 2026-03-31**; 0★; no license | https://github.com/talisto/ghidra-turbo-pascal | **This is your item-4 answer.** *"Automates … decompiling to C pseudocode … and transpiling the result to Pascal"*; `python3 -m pascal_emit decompiled.c`. Ships IDA FLIRT `.sig`s (`bc31rtd.sig`, `tpdos.sig`, `tpdpmi.sig`, `tptv.sig`) + `CreateBPSignatures.java`. **Not directly applicable to Z80**, but it's the reference design for a Ghidra-C→Pascal emitter |
| **`int19h/aow`** | Win32 PE, **Delphi 5 (1999)** game, 2,189 classes | **Free-Pascal-compilable `.pas` skeletons** via `emit_pascal.py` (C→Pascal type map) | **active — pushed 2026-12-24**; no license | https://github.com/int19h/aow | ❌ Win32. Best real-world Ghidra→Pascal exemplar |
| **`chris-e-green/pdisasm`** | UCSD p-System III.0 / Apple Pascal **P-code** (VM bytecode) | **`--show-pascal-source`: "experimental source-like Apple Pascal reconstruction"** | Swift, created 2026-03-10, pushed 2026-09-06 | https://github.com/chris-e-green/pdisasm | ❌ bytecode not Z80 — but it's the *only* tool yielding Pascal from UCSD p-code |
| `gitedmond/dos16-re-pipeline` | 16-bit DOS, **Microsoft Pascal 4.0 (1988)**, RTLink INT 3Fh overlays | **C99** (+ Ghidra export) — **not Pascal** | MIT, Python, created 2026-12-11 | https://github.com/gitedmond/dos16-re-pipeline | ❌ Prior art for 1980s Pascal-binary RE only |

### LLM-based decompilers — **none target Pascal**
- **`albertan017/LLM4Decompile`** (7,373★): *"supports decompiling Linux **x86_64** binaries, ranging from GCC's O0 to O3 optimization levels, into human-readable **C source code**."* Plus SK²Decompile (2025-10) and decompile-bench — all C. https://github.com/albertan017/LLM4Decompile
- **`PeiweiHu/DeGPT`** (132★, NDSS 2024) — *"Optimizing Decompiler Output with LLM"*; refines **C** output; last push 2024-09-08.
- **arXiv (my own query, `export.arxiv.org/api/query`):** `all:"decompiler" AND all:"Pascal source"` → **0 entries**. LLM-decompilation literature targets C, WebAssembly (`WaDec`, `StackSight`) and smart contracts. **No Pascal-targeted LLM decompiler exists.**
- Practical implication: no off-the-shelf LLM model is tuned for Pascal output; you'd be fine-tuning on PolyPascal-80 samples yourself. Not a shortcut today.

### Generic C→Pascal transpilers (usable post-translation layer, but not decompilers)
`gladir/c2pas` (C→`.PAS`, written in TP/FPC, 4★, 2024-05-30) · `jval1972/C2PASDELPHI` (*"Convert C code to Pascal… It does not use AI… makes 50%-70% of the job"*, **pushed 2026-12-12**) · `avo1kov/c2pascal-translator` · `kooloveme/c2pascal` (ex code.google.com).
⚠️ These expect **valid C**, not Ghidra pseudocode (no `uVar1` SSA temporaries, no `undefined4`, no `DAT_0100` symbols), so they will not work on Ghidra output unmodified. `talisto`'s `pascal_emit` and `int19h`'s `emit_pascal.py` exist precisely because of this.

---

## 6. Adjacent Ghidra assets useful to your project (not decompilers)
- **`GeReV/turbo-pascal-fidb`** — *"Ghidra's Function ID feature … databases for the Borland Turbo Pascal runtime and units"* — covers **TP 4.0, 5.0, 5.5, 6.0 (×2), 7.0, 7.01**; emits `Unit.Name` labels + `.prototypes.json`/`.gdt`. **MIT, created 2026-12-13, pushed 2026-12-16.** https://github.com/GeReV/turbo-pascal-fidb — directly analogous to what your `symbols/*.SYM` + `analysis/runtime-routines.md` do; and if PolyPascal-80 shares TP lineage (§7) these fidbs may name a fraction of your RTL.
- `awhawks/ghidra_scripts_FPC` (Free Pascal Ghidra scripts, Java, 2020) · `r0ny123/demangle` (Pascal demangler w/ IDA/BN/Ghidra scripts).
- **IDA ships Turbo Pascal FLIRT signatures** (subagent-reported; `talisto` bundles extracted ones).

---

## 7. ⚠️ High-value context: PolyPascal ↔ Turbo Pascal lineage

**Verified by me, Wikipedia (Anders Hejlsberg, full extract):**
> *"He rewrote it for CP/M and MS-DOS, **marketing it first as Compas Pascal, then PolyPascal. Borland licensed the compiler and sold it as Turbo Pascal.** The CP/M version of the PolyPascal compiler already came with a built in integrated development environment as well as a stand-alone PolyPascal Editor (PPE) … Hejlsberg remained with **PolyData** until the company came under financial stress…"*

And (Turbo Pascal article): *"**Poly Data was the name of Hejlsberg's company in Denmark**"*; OS = *"CP/M, CP/M-86, and MS-DOS"*, one-pass compiler written in assembly, `.COM` format, 64 KB limit.

**Independent corroboration of your exact artefacts** (subagent, verified): `https://www.datamuseum.dk/aa/cpm/` holds real PolyPascal-80 media — `Bits:30005716` PolyPascal-80 v.3.10 (RC703), `Bits:30003066` (Piccolo), `Bits:30002863` (JET80), `Bits:30003931` PolyPascal v3.11-ccpm.imd, plus PolyPascal-86 v3.11 (Piccoline).

**Consequence (inference, flagged):** `hcddr/tp3-decompiler`'s Z80/CP/M harness — its CP/M BDOS/BIOS emulator, symbolic-Z80 engine, `{$A-}` PUSHVARS/POPVARS handling, `CHKIORES`/`{$I±}` rules, 127-char line limit, typed-constant placement — is plausibly the closest existing prior art, and some rules may transfer directly. **But:** (i) version numbers diverge (PolyPascal 3.10/3.11 vs TP CP/M topping out at 3.01/3.02), so divergence after the 1983 Borland licence is real and needs byte-level comparison; (ii) `tp3-decompiler`'s `rtl_tables.py` is generated from `tp-rtl_*.lst` and is **TP-specific** — PolyPascal-80's would have to be re-derived; (iii) Wikipedia verifies the *original* 1981–83 PolyPascal as Hejlsberg's — **it does not establish that V3.10 (1985) is the same codebase. UNVERIFIED.** Your own `SOURCES.md:43` already warns correctly: *"Do not infer binary compatibility or identical Z80 code generation without direct evidence."*

Also found: **`johnsonjh/PolyPascal`** — "PolyPascal-86 V3.11 for DOS and CP/M-86" (2★) and `tsupplis/cpm86-crossdev` + `tsupplis/cpm86-hacking` (PolyPascal-86 cross-dev) — out of your declared scope but documentary reference.

---

## 8. Gaps, uncertainties, suggested follow-ups

**Tooling limitation (qualifies all negatives):** general web search was **unusable from this host** — Google (JS wall), DuckDuckGo html+lite (bot challenge), Mojeek/Ecosia/Qwant 403, Brave 429, Startpage & searxng (all 92 searx.space instances bot-walled), Marginalia empty, **Bing returns garbage (ignores quotes — Blaise Pascal/TurboTax results ⇒ Bing negatives carry no evidential weight)**, Google Books daily quota exhausted, dblp Anubis-walled, Semantic Scholar 429, bitsavers 403, HathiTrust Cloudflare. Working channels: GitHub API (`gh`), archive.org metadata + `{id}_djvu.txt`, Wikipedia API, StackExchange API, **Wayback CDX**, Crossref, arXiv, datamuseum.dk, vendor docs.

**Unverified / open:**
1. **`PASTURE`/`PASTRIX`** (Volker Hemsen, Atari ST, Turbo Pascal) — *highest-probability remaining historical positive.* Needs ATOS / AtariActionsite / ST-Computer coverdisk indexes / Data Becker catalogues.
2. **`Insider`** — no evidence found; likely misremembered name. Try Usenet (`comp.lang.pascal.borland`) with exact message IDs, or Delphi tool round-up lists from 1996–2002.
3. **The DeDe** vendor/year/price/version matrix; `delphi.decompiler.com`; Ray Konopka's Delphi Decompiler — all dead sites, Wayback CDX showed no pre-2024 captures for thededecompany.com. Google Books (retry after quota) is the realistic route.
4. **Simtel / Walnut Creek CD-ROM ISOs** — ~97 simtel items exist on archive.org but are ISO-only; **definitive test for "was there a Pascal decompiler on Simtel?" is unimplemented.** Suggested: `pycdlib`/`isoread` over HTTP range reads.
5. **ABT *Pascal Tools II* and Datamost *PDQ*** manuals confirmed present (12.9 MB / 25.3 MB) but scanned-image PDFs; need Tesseract/`ocrmypdf` to verify wording.
6. Two unidentified "decompiler" entries in Elsevier *The Software Catalog* ("8086 assembler, decompiler") and Hayden's *Microprogrammer's Software Specification Directory* 1986 ("6502 assembler, decompiler") — IA `_djvu.txt` **401 (lending-restricted)**. If either is Pascal it would be the first positive. Try Open Library borrowing.
7. Early DEC VAX PASCAL V1.0/V1.2 (1979–81) Bitsavers manuals — not yet OCR-grepped; best remaining candidate for a DEC p-code decoder utility.
8. **Whether PolyPascal-80 V3.10 shares TP 3.x code generation** — answerable locally by byte-comparing your `PPAS.COM`/generated `.COM` runtime prefix against a TP 3.01 CP/M `.COM` before adopting any `tp3-decompiler` RTL tables.
9. `hcddr/tp3-decompiler` has **no LICENSE** → legally you can read it for method, but cannot vendor it. Also confirm the AI-authored provenance is acceptable to the project before borrowing structure.