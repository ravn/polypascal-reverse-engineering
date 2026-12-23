#!/usr/bin/env python3
"""Export analysis/runtime-routines.md's call-target table to JSON.

Usage: python3 tools/export_catalogue.py
Writes analysis/runtime-routines.json (machine-readable mirror of the
markdown catalogue; the markdown stays authoritative for notes).
"""
import json
import re

ROWS = re.compile(r'^\| `([0-9A-Fa-f]+)h` \| ([^|]+) \| ([^|]+) \|$')

def main():
    routines = []
    for line in open('analysis/runtime-routines.md'):
        m = ROWS.match(line.rstrip('\n'))
        if m:
            routines.append({
                'address': f"{int(m.group(1), 16):04X}h",
                'evidence': m.group(2).strip(),
                'name_or_note': m.group(3).strip(),
            })
    with open('analysis/runtime-routines.json', 'w') as f:
        json.dump({'routines': routines}, f, indent=2)
        f.write('\n')
    print(f'{len(routines)} routines -> analysis/runtime-routines.json')

if __name__ == '__main__':
    main()
