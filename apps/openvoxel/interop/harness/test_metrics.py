"""Reject incompatible repeats and impossible counters before publication."""
import copy
import unittest

from metrics import trials


def fixture():
    rows = []
    for key in ("control", "position", "plain_4k", "zlib_4k_pattern", "zlib_4k_entropy", "zlib_64k_pattern"):
        result = [dict(op=op, count=3000, elapsed_ns=12000, frames_per_second=250000000,
                       timed_individually=2048, p50_ns=30, p95_ns=35, p99_ns=37) for op in ("encode", "decode")]
        rows.append(dict(case=key, payload_bytes=64, wire_bytes=400, corpus_frames=32, results=result))
    return dict(scope="in-memory codec only", samples=rows)


class Counters(unittest.TestCase):
    def test_valid_round_trip(self):
        self.assertEqual(len(trials(fixture())), 6)

    def test_counts_must_reproduce_rate(self):
        for counter, value in (("count", 0), ("count", 3001), ("elapsed_ns", 2),
                               ("p95_ns", 21), ("p99_ns", 31), ("timed_individually", 0)):
            data = fixture()
            data["samples"][0]["results"][1][counter] = value
            with self.subTest(counter=counter, value=value), self.assertRaises(ValueError):
                trials(data)

    def test_every_workload_must_be_present_and_unique(self):
        rows = fixture()
        incomplete = copy.deepcopy(rows)
        incomplete["samples"].pop()
        repeated = copy.deepcopy(rows)
        repeated["samples"].append(repeated["samples"][0])
        for invalid in (incomplete, repeated):
            with self.assertRaises(ValueError):
                trials(invalid)
