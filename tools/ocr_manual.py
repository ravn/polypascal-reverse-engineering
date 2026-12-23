#!/usr/bin/env python3
"""High-quality OCR of the Danish PolyPascal manual for agent memory.

Renders pages at 300 DPI with PyMuPDF (venv) and OCRs them with
Tesseract dan+eng inside Docker (image built by tools/ocr.Dockerfile).
Pages are processed in batches; PNGs are deleted after each batch
(host disk is tight) and text is appended to the output file with
page markers, so the result is grep-able by future agents.

Usage:
  .venv/bin/python tools/ocr_manual.py [--batch 16] [--dpi 300]
  Output: docs/manuals/manual_ocr.txt  (gitignored, see hashes/manuals.json)
"""
import argparse
import shutil
import subprocess
import sys
from pathlib import Path

import fitz  # PyMuPDF, venv only

ROOT = Path(__file__).parent.parent
PDF = ROOT / "docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf"
OUT = ROOT / "docs/manuals/manual_ocr.txt"
WORK = ROOT / "docs/manuals/.ocr_work"
IMAGE = "polypascal-ocr:latest"


def ocr_batch(pngs: list[Path]) -> None:
    r = subprocess.run(
        ["docker", "run", "--rm", "-v", f"{WORK}:/work", IMAGE,
         "sh", "-c", "for f in /work/*.png; do tesseract \"$f\" \"${f%.png}\" -l dan+eng --psm 1 >/dev/null 2>&1; done"],
        capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit(f"OCR batch failed:\n{r.stdout}\n{r.stderr}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--batch", type=int, default=16)
    ap.add_argument("--dpi", type=int, default=300)
    args = ap.parse_args()
    if shutil.which("docker") is None:
        raise SystemExit("docker required")
    if not PDF.exists():
        raise SystemExit(f"missing {PDF}")

    doc = fitz.open(PDF)
    if OUT.exists():
        OUT.unlink()  # fresh run; partial output must not be mistaken for complete
    WORK.mkdir(exist_ok=True)
    try:
        for start in range(0, len(doc), args.batch):
            end = min(start + args.batch, len(doc))
            for i in range(start, end):
                doc[i].get_pixmap(dpi=args.dpi).save(WORK / f"page{i + 1:03d}.png")
            ocr_batch(sorted(WORK.glob("*.png")))
            with OUT.open("a", encoding="utf-8") as out:
                for i in range(start, end):
                    txt = (WORK / f"page{i + 1:03d}.txt").read_text(encoding="utf-8", errors="replace")
                    out.write(f"\n===== PDF page {i + 1} =====\n{txt}")
            for p in WORK.iterdir():
                p.unlink()
            print(f"pages {start + 1}-{end}/{len(doc)} done", flush=True)
    finally:
        shutil.rmtree(WORK, ignore_errors=True)
    print(f"Wrote {OUT} ({OUT.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
