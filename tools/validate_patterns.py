#!/usr/bin/env python3
"""Validate analysis/codegen-patterns.json against compiled specimens.

Each pattern is a byte template ('??' = any byte, '**' = any run).
The validator searches the specimen's user-code slice (work/<name>.memcode.bin)
for the template and, when a length_check is declared, verifies that the
length byte equals the length of the '**' run. Exits nonzero on any failure.
"""
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def match_at(data, template, start):
    """Return (end_index, run_spans) if template matches data at start, else None.
    run_spans maps template index of each '**' to (run_start, run_end)."""
    pos = start
    spans = {}

    def rec(ti, p):
        if ti == len(template):
            return p
        tok = template[ti]
        if tok == "**":
            # try every run length, shortest first (backtracking)
            for end in range(p, len(data) + 1):
                r = rec(ti + 1, end)
                if r is not None:
                    spans[ti] = (p, end)
                    return r
            return None
        if p >= len(data):
            return None
        if tok == "??" or data[p] == int(tok, 16):
            return rec(ti + 1, p + 1)
        return None

    end = rec(0, start)
    return (end, spans) if end is not None else None


def find_all(data, template):
    hits = []
    for start in range(len(data) + 1):
        m = match_at(data, template, start)
        if m:
            hits.append((start, m[0], m[1]))
    return hits


def specimen_bytes(evidence):
    path = os.path.join(ROOT, evidence.split(" ")[0])
    if not os.path.exists(path):
        # evidence like "work/ptr.memcode.bin @0x1b (PTR.PAS)"
        m = re.search(r"\((\w+)\.PAS\)", evidence)
        if m:
            subprocess.run(
                ["tools/ppas_mem", m.group(1)], cwd=ROOT,
                check=True, capture_output=True,
            )
    return open(path, "rb").read()


def main():
    patterns = json.load(open(os.path.join(ROOT, "analysis/codegen-patterns.json")))["patterns"]
    failures = 0
    for pat in patterns:
        data = specimen_bytes(pat["evidence"])
        hits = find_all(data, pat["template"])
        ok = bool(hits)
        detail = ""
        if ok and "length_check" in pat:
            lc = pat["length_check"]
            good = any(
                data[s + lc["length_slot"]] == (sp[lc["run_start"]][1] - sp[lc["run_start"]][0])
                for s, _e, sp in hits if lc["run_start"] in sp
            )
            ok = good
            detail = " (length_check failed)" if not good else ""
        print(f"{'PASS' if ok else 'FAIL'} {pat['id']}: {len(hits)} hit(s){detail}")
        failures += 0 if ok else 1
    print(f"{len(patterns) - failures}/{len(patterns)} patterns pass")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
