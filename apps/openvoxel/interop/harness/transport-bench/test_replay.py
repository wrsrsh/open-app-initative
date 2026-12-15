"""Offline checks for fixture bytes and paired measurements."""
import unittest
from unittest.mock import patch
import zlib

import replay


class ComparisonTests(unittest.TestCase):
    def test_signed_probe_and_marker(self):
        self.assertEqual(replay.var(-2147483648), b"\x80\x80\x80\x80\x08")
        self.assertEqual(replay.var(2147483647), b"\xff\xff\xff\xff\x07")
        self.assertEqual(replay.frame(b"\0\1", 3), b"\3\0\0\1")
        compressed = replay.frame(b"\0\1", 2)
        self.assertEqual(compressed[0], len(compressed) - 1)
        self.assertEqual(compressed[1], 2)
        self.assertEqual(zlib.decompress(compressed[2:]), b"\0\1")

    def test_fixture_bounds_and_reply_bytes(self):
        for name in replay.CASES:
            block, replies, n, _, count, decoded, echoes = replay.fixture(name)
            self.assertLess(count * (n + 1) + 7, 1_000_000)
            self.assertLess(decoded * (n + 1) + 512, 2 << 30)
            self.assertLessEqual(len(block), 3 << 20)
            self.assertEqual(echoes, {"mixed": 16, "responses": 256}.get(name, 0))
            self.assertEqual(len(replies), 8 * echoes)
            if replies:
                self.assertEqual(replies[:8], b"\7\0\0\xf7\xff\xff\xff\x0f")

    def test_balanced_pairs_and_mismatch_rejection(self):
        def sample(exe, cpu, case, probes):
            return {"cpu_ns": 100 if exe == "A" else 80, "elapsed_ns": 900}, {
                "frames_in": 7, "frames_out": 5, "decoded_bytes": 9,
            }

        args = ({"baseline": "A", "candidate": "B"}, 4, [5, 6, 7], "time", 0)
        with patch.object(replay, "exchange", side_effect=sample):
            result = replay.run_case(*args)
        self.assertAlmostEqual(result["summary"]["median_cpu_reduction"], 0.2)
        self.assertEqual({(r["cpu"], r["order"][0]) for r in result["pairs"]},
                         {(6, "baseline"), (7, "baseline"), (6, "candidate"), (7, "candidate")})
        with patch.object(replay, "exchange", side_effect=[({}, {"count": 1}), ({}, {"count": 2})]):
            with self.assertRaisesRegex(ValueError, "receipts differ"):
                replay.run_case(*args)
