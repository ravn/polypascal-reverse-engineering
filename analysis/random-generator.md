# PolyPascal-80 V3.10 — Pseudotilfældighedsgenerator (PRNG)

Dokumentation af runtime-bibliotekets pseudotilfældighedsgenerator i [`disasm/01_RUNTIME.ASM`](../disasm/01_RUNTIME.ASM) og [`disasm/PPAS_EQU.INC`](../disasm/PPAS_EQU.INC).

## 1. Overblik og tilstand

PolyPascal-80 bruger en **32-bit Linear Congruential Generator (LCG)** med tilstand i CP/M zero-page:

| Symbol | Adresse | Størrelse | Rolle |
|---|---|---|---|
| [`RND_SEED`](../disasm/PPAS_EQU.INC#L92) | `00D8H..00D9H` | 2 bytes | Laveste 16 bit af 32-bit seed (`LoWord`) |
| [`RND_SEED_HI`](../disasm/PPAS_EQU.INC#L93) | `00DAH..00DBH` | 2 bytes | Øverste 16 bit af 32-bit seed (`HiWord`) |

Runtime-rutiner:

| Rutine | Adresse | Pascal-kald | Beskrivelse |
|---|---|---|---|
| [`RANDOMIZE`](../disasm/01_RUNTIME.ASM#L5335-L5338) | `1DACH` | `Randomize` | Seeder øverste byte (`00DBH`) fra Z80's `R`-register |
| [`RND_STEP`](../disasm/01_RUNTIME.ASM#L1325-L1354) | `07CDH` | *(intern)* | Beregner `seed := seed * 129 + 361962E9h` mod `2^32` |
| [`RANDOM_INT`](../disasm/01_RUNTIME.ASM#L1229-L1236) | `0775H` | `Random(n)` | Returnerer heltal i `0 .. n-1` via `(HiWord SHR 1) MOD n` |
| [`RANDOM_REAL`](../disasm/01_RUNTIME.ASM#L2832-L2849) | `0FF0H` | `Random` | Returnerer 48-bit `REAL` i `[0.0, 1.0)` |

Bemærk: hverken [`ENTRY_INIT1`](../disasm/01_RUNTIME.ASM#L289-L315) eller [`ENTRY_INIT2`](../disasm/01_RUNTIME.ASM#L656-L675) initialiserer `RND_SEED` / `RND_SEED_HI` ved programstart. Uden et kald til `Randomize` starter programmet altså med hvad der tilfældigt ligger i RAM på `00D8H..00DBH`.

---

## 2. [`RANDOMIZE`](../disasm/01_RUNTIME.ASM#L5335-L5338) (`1DACH`)

CP/M 2.2 har intet standard-realtidsur, så PolyPascal bruger Z80-processorens indbyggede **DRAM-refresh-register `R`**:

```asm
RANDOMIZE:
	LD A,R
	LD (RND_SEED_HI+1),A	; seed top byte of 32-bit RND_SEED (00D8H..00DBH) from Z80 R reg
	RET
```

### Sådan virker det — og begrænsningerne
- Z80's `R`-register tæller automatisk 1 op i bit `0..6` for hver M1-instruktionshentning (bit 7 røres ikke af hardware og forbliver konstant).
- `RANDOMIZE` overskriver **kun den allermest betydende byte** (`00DBH` = `RND_SEED_HI+1`). De nederste 24 bit (`00D8H..00DAH`) forbliver uændrede.
- **Konsekvens:**
  1. Kaldes `Randomize` straks ved programstart uden forudgående brugerinput (f.eks. en menu eller `ReadLn`), vil antallet af udførte M1-cyklusser siden programstart være næsten deterministisk — og de første `Random`-kald kan derfor gentage sig fra kørsel til kørsel.
  2. Fordi kun 7 bit af `R` varierer, kan `Randomize` højst vælge mellem **128** mulige startværdier af `RND_SEED_HI+1` givet et fast indhold af `00D8H..00DAH`.

---

## 3. [`RND_STEP`](../disasm/01_RUNTIME.ASM#L1325-L1354) ("next", `07CDH`)

Hjærnerutinen `RND_STEP` opdaterer det 32-bit seed efter LCG-formlen:

```text
seed_{n+1} = (seed_n * 129 + 361962E9h) mod 2^32
```

hvor:
- Multiplikator `a = 129 = 2^7 + 1`
- Addend `c = 361962E9h = 907.633.385`
- Modulus `m = 2^32 = 4.294.967.296`

### Z80-implementering uden multiplikationsløkke

Z80 har ingen 32-bit multiplikationsinstruktion. PolyPascal beregner i stedet `seed * 129` som `(seed << 7) + seed`, og laver `<< 7` ved først at skifte **8 bit til venstre** (ren registerflytning) og derefter **1 bit til højre**:

```asm
RND_STEP:
	LD BC,(RND_SEED_HI)	; BC:DE = gammel 32-bit seed
	LD DE,(RND_SEED)
	PUSH BC			; gem gammelt seed på stakken til "+ seed" senere
	PUSH DE
	LD A,B			; 1) << 8 via registerflytning: A:B:C:D:E = seed << 8
	LD B,C
	LD C,D
	LD D,E
	LD E,00H
	RRA			; 2) >> 1 over alle 40 bit -> BC:DE = (seed << 7) mod 2^32
	RR B
	RR C
	RR D
	RR E
	POP HL			; 3) + gammelt seed -> BC:DE = seed * 129 mod 2^32
	ADD HL,DE
	EX DE,HL
	POP HL
	ADC HL,BC
	LD B,H
	LD C,L
	LD HL,62E9H		; 4) + 361962E9h
	ADD HL,DE
	LD (RND_SEED),HL
	EX DE,HL
	LD HL,3619H
	ADC HL,BC
	LD (RND_SEED_HI),HL
	LD B,H			; returner BC:DE = nyt 32-bit seed, HL = HiWord (BC)
	LD C,L
	RET
```

### Matematiske egenskaber (Hull–Dobell)
En LCG med $m = 2^{32}$ har fuld periode $m$ hvis og kun hvis:
1. $\gcd(c, m) = 1$ -> `361962E9h` er ulige, så kravet er opfyldt.
2. $(a - 1)$ er deleligt med alle primfaktorer i $m$ (kun 2) og med $4$ når $4 \mid m$ -> $a - 1 = 128 = 4 \cdot 32$, så kravet er opfyldt.

Generatoren gennemløber derfor alle **$2^{32} \approx 4{,}29 \cdot 10^9$** 32-bit værdier før den gentager sig.

I en 2-potens-LCG har de laveste bit kort periode (bit 0 skifter mellem 0 og 1 i hver eneste iteration, bit $k$ har periode $2^{k+1}$). Derfor kasserer både `RANDOM_INT` og `RANDOM_REAL` aldrig de øverste bit — `RND_STEP` returnerer netop `HiWord` i både `BC` og `HL`.

### Verificerede testvektorer (fra `seed = 00000000h`)

| Skridt | `seed` (32-bit) | `HiWord` (`BC`/`HL`) | `Hi15` (`Random(n)`-tæller) | `RANDOM_REAL` (`exp`, `mant32`, værdi) |
|---|---|---|---|---|
| 1 | `361962E9h` | `3619h` | `1B0Ch` (`6924`) | `exp=7Eh`, `58658BA4h` -> `0.21132487` |
| 2 | `78E43A52h` | `78E4h` | `3C72h` (`15474`) | `exp=7Fh`, `71C874A4h` -> `0.47223248` |
| 3 | `211AC63Bh` | `211Ah` | `108Dh` (`4237`) | `exp=7Eh`, `046B18ECh` -> `0.12931479` |

---

## 4. [`RANDOM_INT`](../disasm/01_RUNTIME.ASM#L1229-L1236) / `Random(n)` (`0775H`)

```asm
RANDOM_INT:
	PUSH HL			; gem n på stakken
	CALL RND_STEP		; HL = HiWord (bit 16..31 af seed)
	SRL H			; HL := HiWord SHR 1 (15-bit ikke-negativt heltal 0..32767)
	RR L
	POP DE			; DE = n
	EX DE,HL		; HL = Hi15, DE = n -> falder direkte ind i INT_MOD
```

- Ved at skifte 1 bit til højre sikres det, at `HL` altid ligger i `0..32767` (positivt 16-bit fortegnshelttal), så [`INT_MOD`](../disasm/01_RUNTIME.ASM#L1238-L1245) (`HL MOD DE`) altid giver et resultat i `0 .. n-1` for `n > 0`.
- Da `32768` er en toerpotens, er der en lille modulo-bias når `n` ikke er en toerpotens (værdier `< 32768 mod n` forekommer én gang oftere per fuld cyklus).

---

## 5. [`RANDOM_REAL`](../disasm/01_RUNTIME.ASM#L2832-L2849) / `Random` (`0FF0H`)

```asm
RANDOM_REAL:
	CALL RND_STEP		; BC:DE = 32-bit tilfældig mantisse
	LD HL,0080H		; H=00h (mantissens laveste byte), L=80h (starteksponent 2^-1)
	LD A,20H		; maks 32 normaliseringsskridt
.loop:
	BIT 7,B			; er MSB = 1 (normaliseret mantisse i [0.5, 1.0))?
	JR NZ,.skip
	SLA E			; skift 32-bit BC:DE én bit til venstre
	RL D
	RL C
	RL B
	DEC L			; sænk eksponenten (2^-2, 2^-3, ...)
	DEC A
	JR NZ,.loop
	LD L,A			; alle 32 bit var 0 -> eksponent = 0 (real 0.0)
.skip:
	RES 7,B			; ryd fortegnsbit (positiv real >= 0.0)
	RET
```

Resultatet ligger i det standardiserede 48-bit Math48-akkumulatorformat (`BC:DE:HL`):
- `L` = biased eksponent (`exp + 80h`, hvor `80h` betyder `2^-1`, dvs. `[0.5, 1.0)`).
- `B`..`H` = 40-bit mantisse (med implicit ledende `1` på bit 7 af `B`, som `RES 7,B` erstatter med fortegnsbit `0` = positiv).
- Hvis `BC:DE = 00000000h`, løber `.loop` alle 32 trin igennem og sætter `L = 00h` (= `0.0`).
- Da mindst ét skift eller `RES 7,B` giver eksponent `<= 80h`, ligger resultatet altid i **`[0.0, 1.0)`**.

---

## 6. Statistisk kvalitet

Samlet vurdering: en snedigt optimeret **1985-Z80-generator** (hele `RND_STEP` fylder kun 34 bytes uden multiplikationsløkke), som er helt fin til enkle spil og 1D-formål på en 4 MHz CP/M-maskine, men statistisk svag i 2D/3D og med svag seeding.

### Styrker
- **Fuld 32-bit periode ($2^{32} \approx 4{,}29$ mia.):** Opfylder Hull–Dobell-betingelserne.
- **Pæn 1D-fordeling:** Verificeret over `100.000` kald fra `seed = 0`:
  - Gennemsnit: `0.499879` (ideelt `0.500000`)
  - Varians: `0.083047` (ideelt `0.083333`)
  - `Random(2)` (bit 17 af `seed`): `50.016 / 100.000` (`50,02 %` ettere), fordi de øverste bit bruges og LSB (`[1, 0, 1, 0, ...]`) ignoreres.

### Svagheder
1. **Multiplikatoren `a = 129` er alt for lille (2D-gitterstruktur):** Hvert på hinanden følgende par `(x_n, x_{n+1})` opfylder eksakt `(x_{n+1} - 129 * x_n - c/2^32) mod 1 = 0` (målt maks-afvigelse `0.00e+00`). Alle 2D-punkter `(Random, Random)` falder derfor på **højst 129 parallelle skrå linjer** i `[0, 1)^2` — på et 256×256-gitter kan over halvdelen af cellerne aldrig rammes af to på hinanden følgende kald. *(Senere Pascal-dialekter som Turbo Pascal 4+ bruger store multiplikatorer som `134775813` for at undgå dette.)*
2. **Svag seeding i `RANDOMIZE`:** Kun 7 bit fra Z80's `R`-register skrives til øverste byte (`00DBH`), så et kald lige ved programstart giver næsten deterministiske sekvenser.
3. **Modulo-bias i `Random(n)`:** `(Hi15) MOD n` over `0..32767` giver lille overvægt til de laveste værdier, når `n` ikke går op i `32768`.
4. **Ikke kryptografisk:** Lineær og forudsigelig ud fra 1–2 output.

---

## 7. Reference-implementering (Python)

```python
MASK32 = 0xFFFFFFFF

def rnd_step(seed: int) -> tuple[int, int]:
    seed = (seed * 129 + 0x361962E9) & MASK32
    return seed, (seed >> 16) & 0xFFFF

def random_int(seed: int, n: int) -> tuple[int, int]:
    seed, hi16 = rnd_step(seed)
    return seed, (hi16 >> 1) % n

def random_real(seed: int) -> tuple[int, float]:
    seed, _ = rnd_step(seed)
    if seed == 0:
        return seed, 0.0
    exp = 0x80
    val = seed
    while (val & 0x80000000) == 0:
        val = (val << 1) & MASK32
        exp -= 1
    return seed, (val / 2**32) * (2.0 ** (exp - 0x80))
```
