#!/usr/bin/env python3
"""Export the runtime catalogue as a ZSID/SID-compatible SYM file.

Format (SID Users Guide, section 1; ZSID is the Z80 port of SID):
a sequence of "address and symbol name pairs", where the address is
four hexadecimal digits, separated by a space from the symbol, which
consists of up to 16 graphic ASCII characters terminated by a tab or
a CR/LF sequence. Lines are written CR/LF (CP/M).

Source: analysis/runtime-routines.json (generated from
analysis/runtime-routines.md by tools/export_catalogue.py). Duplicate
addresses in the catalogue (0701h, 0879h, 150Ch) are deduplicated,
first occurrence wins. The script fails loudly if any catalogue
address has no curated symbol or a symbol has no catalogue entry, so
the SYM file cannot silently drift from the catalogue.

Usage: python3 tools/export_sym.py
Writes symbols/PPAS.SYM (sorted by address, CRLF).
"""
import json
import re
from pathlib import Path

# address -> symbol (<=16 chars, unique; derived from the catalogue
# notes, disambiguated where the note alone is not unique).
SYMBOLS = {
    "0325": "ENTRY_INIT1", "0515": "ENTRY_INIT2", "1EEB": "EXIT_STUB",
    "1C53": "OVERLAY_LOAD",
    "14DC": "WRITELN_PROLOGUE", "1756": "WRITE_INTEGER", "1752": "WRITE_CHAR",
    "17BB": "WRITE_BOOLEAN", "17FD": "WRITE_SUFFIX", "1E2A": "IORES_CHECK",
    "0695": "VAL_RANGE_CHECK", "06BE": "INT_EQ", "070B": "INT_GT",
    "071F": "INT_LT", "06D1": "INT_NE", "06F7": "INT_LE", "06E4": "INT_GE",
    "06A5": "FOR_TO_SETUP", "06B5": "FOR_DOWNTO_SETUP",
    "068B": "ARR_RANGE_CHECK", "0547": "SAVE_WORK_AREA",
    "0561": "RESTORE_WORK", "0579": "SET_CUR_STRING",
    "058C": "LITERAL_SETUP", "0621": "STR_LIT_COPY",
    "17DA": "WRITE_STRING", "17EA": "PRINT_LITERAL",
    "06CC": "STRING_EQ", "0775": "RANDOM_INT",
    "13B0": "ASSIGN_EMBEDDED", "13B1": "ASSIGN_CURSTR",
    "1840": "TYPED_REWRITE", "1841": "TYPED_RESET", "18AA": "TYPED_CLOSE",
    "18D4": "TYPED_SELECT", "18E6": "TYPED_READ_INT", "190C": "TYPED_WRITE_INT",
    "1A79": "EOF_TYPED", "143F": "REWRITE_TEXT", "1440": "RESET_TEXT",
    "14AA": "CLOSE_FILE", "14FB": "SELECT_OUTPUT", "14EA": "SELECT_INPUT",
    "16BE": "READ_STRING", "167E": "READ_INTEGER", "16DB": "READLN_SKIP",
    "1AA0": "UNTYPED_RESET", "1DFA": "IORES", "1AE0": "UNTYPED_CLOSE",
    "1AEE": "BLOCKREAD", "150C": "INPUT_SELECT",
    "05C0": "SET_CLEAR_ACC", "05D0": "SET_ADD_ELEM", "0651": "SET_STORE",
    "059C": "SET_LOAD", "1359": "SET_UNION", "1367": "SET_DIFFERENCE",
    "1374": "SET_INTERSECTION", "1390": "SET_TEST_RESULT",
    "056B": "REAL_LOAD", "0610": "REAL_STORE", "0A25": "REAL_ADD",
    "0A36": "REAL_MUL", "0A3B": "REAL_DIV", "17A9": "WRITE_REAL",
    "078A": "SHL", "0792": "SHR", "07C7": "ODD",
    "1CDF": "HEAP_ALLOC", "1CFC": "SAVE_HEAP", "1D02": "RESTORE_HEAP",
    "0734": "INT_MUL", "074E": "INT_DIV", "077F": "INT_MOD",
    "05DA": "SET_FILL_RANGE", "06C7": "REAL_EQ", "06DA": "REAL_NE",
    "0701": "REAL_LE", "06ED": "REAL_GE", "0715": "REAL_GT", "0728": "REAL_LT",
    "08A7": "STR_COPY", "08DF": "STR_LEN", "0A2E": "REAL_ABS",
    "0C39": "REAL_INT", "0C82": "REAL_SQRT", "0CBB": "REAL_COS",
    "0CC3": "REAL_SIN", "0D67": "REAL_LN", "0DF2": "REAL_EXP",
    "0E82": "REAL_ARCTAN", "1044": "INT_TO_REAL", "1DF3": "BIOS_CALL",
    "0A33": "REAL_SQR", "16A2": "READ_REAL", "1D57": "VAL_REAL",
    "0640": "FILL_CUR", "071A": "STRING_GT", "072D": "STRING_LT",
    "0879": "STR_CONCAT", "08EE": "STR_POS", "1816": "TEXT_EOF",
    "1D0A": "MEMAVAIL", "0677": "SET_CUR_STR", "09DE": "CHAR_TO_STRING",
    "1674": "READ_CHAR", "1A05": "SEEK_TYPED", "1AEA": "BLOCKWRITE",
    "1B69": "SEEK_UNTYPED", "1D58": "STR_VAL", "1DB2": "FILL_DEST",
    "1DC8": "MOVE", "0C70": "REAL_FRAC", "101A": "REAL_TRUNC",
    "100C": "REAL_ROUND", "092F": "STR_DELETE", "095C": "STR_INSERT",
    "0706": "STRING_LE", "06F2": "STRING_GE", "06DF": "STRING_NE",
    "1D21": "STR_REAL", "07BC": "INT_ABS", "0732": "INT_SQR",
    "127C": "PWRTEN", "1DAC": "RANDOMIZE", "0FF0": "RANDOM_REAL",
    "1A8D": "FILE_LENGTH", "1B8D": "ERASE", "1D22": "STR_INT",
    "1DE1": "GOTOXY", "00B0": "KEYPRESS", "180C": "EOLN",
    "1B9F": "RENAME", "1CD5": "OVDRIVE", "19D5": "FLUSH",
    "1A9F": "REWRITE_UNTYPED",
}


def main() -> int:
    cat = json.load(open("analysis/runtime-routines.json"))["routines"]
    addrs = {}
    for r in cat:
        a = re.sub(r"[^0-9A-Fa-f]", "", r["address"]).upper().zfill(4)
        addrs.setdefault(a, r)
    missing = sorted(set(addrs) - set(SYMBOLS))
    extra = sorted(set(SYMBOLS) - set(addrs))
    if missing or extra:
        raise SystemExit(f"SYM/catalogue drift: missing={missing} extra={extra}")
    for a, s in SYMBOLS.items():
        if len(s) > 16 or not re.fullmatch(r"[A-Z0-9_]+", s):
            raise SystemExit(f"bad symbol for {a}: {s!r} (max 16 chars, A-Z0-9_)")
    if len(set(SYMBOLS.values())) != len(SYMBOLS):
        raise SystemExit("duplicate symbol names in SYMBOLS")
    out = Path("symbols/PPAS.SYM")
    out.parent.mkdir(exist_ok=True)
    with out.open("wb") as f:
        for a in sorted(SYMBOLS):
            f.write(f"{a} {SYMBOLS[a]}\t\r\n".encode("ascii"))
    print(f"{len(SYMBOLS)} symbols -> {out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
