# Provenance: MATH48DK.TXT

- File: MATH48DK.TXT (30,564 B)
- Source URL: https://www.jbox.dk/rc702/manuals/MATH48DK.TXT (owner-sourced 2026-12-27)
- Fetched: 2026-12-27 with curl -k (server certificate at jbox.dk is
  EXPIRED; -k used for a public document, integrity recorded here).
- sha256: 8bdeb52093f06137f48096fdc4fd09395552d61e3c53fbd3a58ae1721f58e441
- Encoding: ISO-8859-1 (convert with iconv -f ISO-8859-1 -t UTF-8);
  some bytes in the original are already mojibake (0xFD used for oe).
- Content: official Danish user manual for Math48 Floating Point
  Package "Version 1.1 Revision 1 by Anders Hejlsberg 1718 Bytes",
  (C) 1980 Blue Label Software. Documents all 25 public subroutines
  (FPADD FPSUB FPMUL FPDIV MOD PWR CMP SQR LN EXP LOG SIN COS TAN ATN
  ACPI INT FRAC EQUAL MUL10 FIX FLOAT FSTRS FSTRR CNVN) with
  FUNCTION/STACK/ENTRY effects and an entry table (BASE+00 FPADD,
  +03 FPSUB, +06 FPMUL, +09 FPDIV, +12 CMP, ... 3-byte JP slots).
- Use: authoritative naming/semantics oracle for the Math48 FP core
  in the PolyPascal-80 runtime prefix (see analysis/math48-mapping.md).
