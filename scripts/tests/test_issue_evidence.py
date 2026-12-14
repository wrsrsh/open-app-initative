from pathlib import Path
import sys
import unittest

sys.path.insert(1, str(Path(__file__).resolve().parents[1]))
import issue_evidence as evidence


class IssueAttachmentTests(unittest.TestCase):
    def setUp(self):
        self.rows = [dict(name=name, test=test, elapsed=float(i+1), file="screens/"+name+".png",
                          sha256="digest-"+name, reference=ref, score=score)
                     for i, (name, test, ref, score) in enumerate([
                         ("series", "podcast", "001", 92), ("episode", "podcast", "002", 98),
                         ("listen", "podcast", "003", 99), ("timer", "sleep", None, None),
                         ("mixer", "sleep", None, None), ("different-test", "other", "004", 95)])]

    def plan(self, names=None):
        sources = {"00"+str(i): "https://example.org/s/"+str(i) for i in range(1, 5)}
        issue = {"title":"Sound mixer", "description":" ".join(sources.values()), "reference":sources["001"]}
        report = {"screens":self.rows,"flows":[],"app":"openheadspace"}
        ticket = {"id":"HUG-214", "url":"https://linear.app/taicu/issue/HUG-214/sample"}
        links = {} if names is None else {issue["title"]:names}
        return evidence.plan_issue(Path("."), report, issue, 1, ticket, sources, links, 12)

    def test_observed_wrong_states_never_become_issue_proof(self):
        self.rows[1]["exclusionReason"] = "A different screen was active."
        self.rows[3]["exclusionReason"] = "The switch remained off."
        self.assertEqual(self.plan()["window"], ["series"])
        result = self.plan(["timer", "mixer"])
        self.assertEqual(result["window"], ["mixer"])
        self.assertEqual(result["missingDeclared"], ["timer"])
        self.assertEqual(self.plan(["timer"])["outputs"], [])

    def test_action_overrides_longer_reference_and_scores(self):
        self.assertEqual(self.plan()["window"], ["series","episode","listen"])
        result = self.plan(["timer","mixer"])
        self.assertEqual(result["window"], ["timer","mixer"])
        self.assertEqual(result["test"], "sleep")
        self.assertEqual([o["kind"] for o in result["outputs"]], ["screen","screen","video"])
        self.assertEqual(result["missingDeclared"], [])
        self.assertIsNone(result["outputs"][0]["score"])

    def test_missing_manual_action_never_falls_back_to_another_feature(self):
        result = self.plan(["absent"])
        self.assertEqual(result["outputs"], [])
        self.assertEqual(result["missingDeclared"], ["absent"])

    def test_no_cross_test_or_uncertain_timing_splices(self):
        result = self.plan(["timer","mixer","different-test"])
        self.assertEqual(result["window"], ["timer","mixer"])
        self.rows[4]["timingReview"] = True
        self.assertEqual(self.plan(["timer","mixer"])["window"], ["timer"])
        self.assertEqual(self.plan(["mixer"])["outputs"], [])

    def test_rejects_unsafe_or_ambiguous_manual_selection(self):
        for names in ("timer", ["../../path"], ["timer","timer"], [42], []):
            with self.subTest(names=names), self.assertRaises(ValueError):
                self.plan(names)


if __name__ == "__main__":
    unittest.main()
