"""Offline checks for the decoder comparison, without launching the client."""
from copy import deepcopy
from hashlib import sha256
from pathlib import Path
import unittest
from unittest.mock import patch

import decoder
import replay


class DecoderStudy(unittest.TestCase):
    def test_fixtures_and_probes_match_bulk_frames(self):
        for name, width in zip(decoder.NAMES, (17, 4096, 2048, 2048, 65536, 65536), strict=True):
            case, probes = decoder.workload(name)
            block, answer, repeats, threshold, count, decoded, echoes = case
            self.assertEqual((decoded, echoes, answer), (count * width, 0, b""))
            self.assertLess(count * (repeats + 1) + 71, 1_000_000)
            self.assertLess(decoded * (repeats + 1) + 32 * (width + 2) + 133, 2 << 30)
            self.assertEqual(len(probes), 32)
            offset = 0
            for i, (request, echo, size) in enumerate(probes, 1):
                self.assertEqual(echo, replay.frame(bytes((0, i)), threshold))
                self.assertEqual(size, width + 2)
                end = offset + len(request) - len(echo)
                self.assertEqual(block[offset:end] + echo, request)
                offset = end
            self.assertEqual(sha256(block).digest(), sha256(decoder.workload(name)[0][0]).digest())

    def test_tail_is_nearest_rank_without_dropping_outliers(self):
        self.assertEqual(decoder.distribution(range(128, 0, -1)),
                         {"n": 128, "p50": 64, "p95": 122, "p99": 127, "max": 128})
        for values in ([], [True], [0], [1.5], [-1]):
            with self.assertRaises(ValueError):
                decoder.distribution(values)

    def test_resident_snapshot_requires_consistent_units_and_counts(self):
        text = "Rss: 3020 kB\nPss: 2700 kB\nAnonymous: 120 kB\n"
        with patch.object(Path, "read_text", return_value=text):
            self.assertEqual(replay.resident_kib(42), {"rss_kib": 3020, "anonymous_kib": 120})
        for bad in (text.replace("kB", "MB"), text.replace("3020", "90")):
            with patch.object(Path, "read_text", return_value=bad), self.assertRaises(ValueError):
                replay.resident_kib(42)

    def test_review_rejects_drift_in_order_bytes_memory_or_timings(self):
        case, probes = decoder.workload("time")
        receipt = {"frames_in": 790598, "frames_out": 38, "decoded_bytes": 13439714}

        def sample(exe, cpu, workload, requests):
            self.assertEqual(cpu, 5)
            self.assertIs(requests, probes)
            return {"cpu_ns": 100 if exe == "a" else 90, "elapsed_ns": 110,
                    "probe_ns": [40] * 32, "rss_kib": 2500, "anonymous_kib": 160}, receipt

        with patch.object(replay, "exchange", side_effect=sample):
            result = replay.run_case({"baseline": "a", "candidate": "b"}, 4, [4, 5], "time", 0,
                                     case=case, probes=probes)
        args = (0, 4, 5, case, probes)
        stats = decoder.verify_case(result, *args)
        self.assertEqual(stats["baseline"]["probe_ns"]["n"], 128)
        for change in (
            lambda r: r["pairs"].pop(),
            lambda r: r["pairs"][0]["order"].reverse(),
            lambda r: r["pairs"][1].update(cpu=4),
            lambda r: r["pairs"][0]["candidate"]["probe_ns"].pop(),
            lambda r: r["pairs"][0]["baseline"].update(anonymous_kib=3000),
            lambda r: r.update(block_sha256="a" * 64),
            lambda r: r["verified_receipt"].update(frames_in=999),
            lambda r: r["summary"].update(candidate_lower=0),
        ):
            altered = deepcopy(result)
            change(altered)
            with self.assertRaises(ValueError):
                decoder.verify_case(altered, *args)

    def test_wrong_build_or_incomplete_matrix_cannot_be_reviewed(self):
        hashes = {"baseline": "a" * 64, "candidate": "b" * 64}
        report = {"kind": "loopback-decoder-v1", "ok": True, "host": replay.HOST, "protocol": 47,
                  "builds": hashes, "sources": decoder.sources(), "cases": {},
                  "python": "3.11", "zlib": "1", "kernel": "Linux"}
        with self.assertRaisesRegex(ValueError, "digest"):
            decoder.review(report, dict(hashes, candidate="c" * 64))
        with self.assertRaisesRegex(ValueError, "order"):
            decoder.review(report, hashes)
