#!/usr/bin/env python3
"""Synthetic fixtures for tools/compare_prefix.py. No real binaries needed.

Run: python3 -m unittest tools/test_compare_prefix.py
     python3 tools/test_compare_prefix.py
"""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from compare_prefix import common_prefix, mismatch_ranges, sha256  # noqa: E402

TOOL = Path(__file__).parent / "compare_prefix.py"


class UnitTests(unittest.TestCase):
    def test_identical(self):
        self.assertEqual(common_prefix(b"\x01\x02\x03", b"\x01\x02\x03"), 3)
        self.assertEqual(mismatch_ranges(b"\x01\x02\x03", b"\x01\x02\x03"), [])

    def test_diverge_then_reconverge(self):
        # prefix=2; mismatches coalesce into one range, equal tail is not a range
        self.assertEqual(common_prefix(b"ABxyCD", b"ABzzCD"), 2)
        self.assertEqual(mismatch_ranges(b"ABxyCD", b"ABzzCD"),
                         [{"start": 2, "end_exclusive": 4, "length": 2}])

    def test_shorter_program_is_prefix(self):
        self.assertEqual(common_prefix(b"ABCDEF", b"ABC"), 3)
        self.assertEqual(mismatch_ranges(b"ABCDEF", b"ABC"), [])

    def test_empty_and_first_byte_differs(self):
        self.assertEqual(common_prefix(b"", b"ABC"), 0)
        self.assertEqual(common_prefix(b"XYZ", b"ABC"), 0)
        self.assertEqual(mismatch_ranges(b"XYZ", b"ABC"),
                         [{"start": 0, "end_exclusive": 3, "length": 3}])

    def test_separate_mismatch_ranges(self):
        self.assertEqual(mismatch_ranges(b"A1B2C", b"A9B8C"),
                         [{"start": 1, "end_exclusive": 2, "length": 1},
                          {"start": 3, "end_exclusive": 4, "length": 1}])

    def test_sha256_known(self):
        self.assertEqual(sha256(b"abc"),
                         "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")


class CliTests(unittest.TestCase):
    def run_cli(self, files, extra=()):
        with tempfile.TemporaryDirectory() as td:
            paths = []
            for name, data in files:
                p = Path(td) / name
                p.write_bytes(data)
                paths.append(p)
            out = Path(td) / "report.json"
            r = subprocess.run([sys.executable, str(TOOL), *[str(p) for p in paths],
                                "--json", str(out), *extra],
                               capture_output=True, text=True)
            self.assertEqual(r.returncode, 0, r.stderr)
            return json.loads(out.read_text()), r.stdout

    def test_cli_reports_prefix_and_hashes(self):
        report, stdout = self.run_cli([("PPAS.COM", b"\xc3\x01\x1fRUNTIMEUSER"),
                                       ("GEN.COM", b"\xc3\x01\x1fRUNTIMECODE")])
        row = report["programs"][0]
        self.assertEqual(row["common_prefix_bytes"], 10)  # 3-byte JP + 7 'RUNTIME'
        self.assertEqual(row["first_mismatch_offset"], 10)
        self.assertEqual(len(row["sha256"]), 64)
        self.assertIn("not proof of runtime boundary", report["warning"])
        self.assertIn("Prefix:   10 bytes", stdout)

    def test_cli_program_shorter_than_compiler(self):
        report, _ = self.run_cli([("PPAS.COM", b"ABCDEF"), ("GEN.COM", b"ABC")])
        row = report["programs"][0]
        self.assertEqual(row["common_prefix_bytes"], 3)
        self.assertIsNone(row["first_mismatch_offset"])
        self.assertTrue(row["compiler_longer_than_program"])


if __name__ == "__main__":
    unittest.main()
