"""Tests for compatible follow-up runs in the offline comparison page."""
from copy import deepcopy
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import review


def item(name, steps, count, selected=True):
    return dict(id=name, selected=selected, references=3, matched=len(steps), kind="archive",
                gaps=sorted({"001", "002", "003"}.difference(steps)),
                screens=[[name + s, s, 0] for s in steps],
                fingerprints={name+s: s for s in steps},
                flows=[["Journey", count, 3, 66, "link", [], ["001", "002", "003"], []]])


class RecoverySummary(unittest.TestCase):
    def setUp(self):
        self.base = item("app-01", ["001", "002"], 2, False)
        self.retry = item("app-02", ["002", "003"], 2)

    def test_no_stitching_and_zero_is_scored(self):
        data = review.recovery_summary([self.retry, self.base])
        self.assertEqual((data["matched"], data["completed"]), (3, 0))
        self.assertEqual(data["incomplete"], ["Journey"])
        self.assertEqual(data["gained"], [["Screens", "003", "app-02", "app-02003"]])

    def test_earliest_complete_retest_and_no_duplicate_recovery(self):
        full = item("app-03", ["001", "002", "003"], 3)
        later = item("app-04", ["001", "002", "003"], 3)
        data = review.recovery_summary([later, full, self.retry, self.base])
        self.assertEqual(data["completed"], 1)
        self.assertEqual(data["gained"][-1], ["Flows", "Journey", "app-03", "Journey"])
        self.assertEqual(len(data["gained"]), 2)
        self.assertEqual(data["sources"], ["app-01", "app-02", "app-03", "app-04"])

    def test_only_current_full_recording_and_followups(self):
        replacement = item("app-03", ["003"], 1, False)
        data = review.recovery_summary([replacement, self.retry, self.base])
        self.assertEqual(data["missing"], ["001", "002"])
        self.assertEqual(data["sources"], ["app-03"])
        self.assertIsNone(review.recovery_summary([self.retry]))
        self.assertIsNone(review.recovery_summary([dict(self.base, references=0)]))

    def test_reject_changed_source_or_sequence(self):
        for problem in ["file", "flow", "source", "count", "gaps"]:
            wrong = deepcopy(self.retry)
            if problem == "file":
                wrong["fingerprints"]["app-02002"] = "other"
            elif problem == "flow":
                wrong["flows"][0][6].reverse()
            elif problem == "source":
                wrong["kind"] = "public preview"
            elif problem == "count":
                wrong["references"] = 5
            else:
                wrong["gaps"] = ["004"]
            data = review.recovery_summary([wrong, self.base])
            self.assertEqual(data["missing"], ["003"])
            self.assertEqual(data["excluded"], ["app-02"])
