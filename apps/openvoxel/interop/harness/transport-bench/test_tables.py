"""Offline checks of the balanced four-run review and pooled nearest ranks."""
from copy import deepcopy
import unittest
from unittest.mock import patch

import decoder
import tables


class DecoderSeries(unittest.TestCase):
    def setUp(self):
        self.pins = {"baseline": "a" * 64, "candidate": "b" * 64}
        self.runs = [
            {"cpus": cpus, "python": "3.14", "zlib": "1.3", "kernel": "Linux",
             "pairs_per_case": 4, "cases": {"time": {"pairs": [{"index": index}]}}}
            for index, cpus in enumerate(([4, 5], [5, 4], [5, 4], [4, 5]))
        ]

    def test_each_run_is_reviewed_against_the_same_builds(self):
        with patch.object(decoder, "review") as review:
            tables.verify_series(self.runs, self.pins)
        self.assertEqual([call.args for call in review.call_args_list],
                         [(run, self.pins) for run in self.runs])
        with patch.object(decoder, "review", side_effect=ValueError("bad receipt")):
            with self.assertRaisesRegex(ValueError, "bad receipt"):
                tables.verify_series(self.runs, self.pins)

    def test_unbalanced_mismatched_or_repeated_reports_are_rejected(self):
        with patch.object(decoder, "review"):
            for change in (
                lambda runs: runs.pop(),
                lambda runs: runs[1].update(cpus=[4, 5]),
                lambda runs: runs[2].update(kernel="other"),
                lambda runs: runs[1].update(zlib="other"),
                lambda runs: runs[3].update(pairs_per_case=8),
                lambda runs: runs[2].update(cases=deepcopy(runs[1]["cases"])),
            ):
                runs = deepcopy(self.runs)
                change(runs)
                with self.assertRaises(ValueError):
                    tables.verify_series(runs, self.pins)
            for value in ("a" * 64, "b" * 63, "x" * 64):
                with self.assertRaisesRegex(ValueError, "distinct"):
                    tables.verify_series(self.runs, dict(self.pins, candidate=value))

    def test_pool_raw_probes_before_ranking(self):
        def case(i):
            sample = {"probe_ns": [1000] * 31 + [i * 1000], "cpu_ns": i * 10,
                      "elapsed_ns": i * 1000000, "rss_kib": i, "anonymous_kib": i - 1}
            return {"timed_frames": 2, "pairs": [{"candidate": sample}]}

        cases = [case(i) for i in (11, 7, 4, 9)]
        # p99 is the 127th of all 128 probes. Each individual run has p99 = max.
        self.assertEqual(tables.pooled(cases, "candidate"),
                         ["35.00", "7.00", 7, 6, "1.00", "1.00", "9.00"])

    def test_percentages_are_rounded_once(self):
        summary = {"median_cpu_reduction": 0.001051, "bootstrap_95": [-0.002351, 0.039949]}
        self.assertEqual(tables.interval(summary), "+0.11 [-0.24, +3.99]")
