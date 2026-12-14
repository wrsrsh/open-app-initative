import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import review


class ReviewTests(unittest.TestCase):
    def test_only_safe_method_columns_are_published(self):
        entry = dict(test="testFoo_1", state="matched", expected=1, verified=1,
                     seconds=17.52, lastRun="sample-01", private="local artifact")
        result = review.public_tests([entry], {"sample-01"})
        self.assertNotIn("private", result[0])
        self.assertEqual(result[0]["lastRun"], "sample-01")
        self.assertNotIn("local artifact", review.render(result, "<!--DATA-->"))

    def test_unseen_test_needs_no_attempt(self):
        row = dict(test="testFirst", state="unseen", lastRun=None, expected=3, verified=0, seconds=None)
        self.assertEqual(review.public_tests([row], set()), [row])

    def test_no_unknown_runs_states_or_unsafe_test_names(self):
        row = dict(test="testOpening", state="failed", lastRun="sample-01",
                   expected=2, verified=1, seconds=8)
        for change in (dict(lastRun="other-02"), dict(test="test/../file"), dict(expected=0),
                       dict(state="passed"), dict(seconds=float("nan")), dict(verified=-1)):
            with self.subTest(change=change), self.assertRaises(ValueError):
                review.public_tests([dict(row, **change)], {"sample-01"})
        with self.assertRaises(ValueError):
            review.public_tests([row, row], {"sample-01"})

    def test_document_escapes_embedded_strings(self):
        payload = [["</script><script>alert('a&b')</script>"], ["<img>"]]
        doc = review.render(payload, "<!--DATA-->")
        self.assertNotIn("<", doc)
        self.assertNotIn("&", doc)
        self.assertEqual(json.loads(doc), payload)
        with self.assertRaises(ValueError):
            review.render([], "<!--DATA--><!--DATA-->")

    def test_public_urls_only(self):
        url = "https://mobbin.com/screens/123-456"
        self.assertEqual(review.public_link(url), url)
        for value in ("file:///tmp/a", "https://u:p@example.org/img", "javascript:alert(1)",
                      "https://private.s3.amazonaws.com/out/a", "https://example.net/?token=x", None):
            self.assertEqual(review.public_link(value), "")

    def test_catalog_is_bijective(self):
        projects = review.read_json(review.ROOT / "docs/projects.json")
        linked = review.read_json(review.ROOT / "docs/hug.json")
        self.assertEqual(set(linked), set(projects))
        tickets = []
        for slug in projects:
            project, final, issues = review.ticket_list(review.ROOT / "apps" / slug)
            self.assertTrue(project.startswith("https://linear.app/taicu/project/"))
            self.assertTrue(all(title for _, title in issues))
            tickets.extend([final, *(number for number, _ in issues)])
        self.assertEqual(len(set(tickets)), len(tickets))

    def test_recording_changes_use_the_same_reference_bytes(self):
        def item(run, name, score, digest, reference="001"):
            return dict(id=run, screens=[[name, reference, score]], fingerprints={name: digest})
        runs = [
            item("a-06", "album", 85.5, "a" * 64),
            item("a-05", "album", 0, "b" * 64),
            item("a-04", "album", None, "a" * 64),
            item("a-03", "album", 72, "a" * 64, "004"),
            item("a-02", "collection", 5, "a" * 64),
            item("a-01", "album", 87.01, "a" * 64),
        ]
        review.add_changes(runs)
        self.assertEqual(runs[0]["changes"], [[0, "a-01", 87.01, -1.51]])
        self.assertTrue(all(not x["changes"] for x in runs[1:]))
        self.assertTrue(all("fingerprints" not in x for x in runs))
        with self.assertRaises(ValueError):
            review.add_changes([item("a-07", "map", 12, "unknown")])

    def test_run_identification_and_timing(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            folder = root / "checkpoints/example-01"
            (folder / "issues").mkdir(parents=True)
            def write(key, value):
                (folder / (key + ".json")).write_text(json.dumps(value))
            write("issues/index", {"issues":[{"ticket":"HUG-303","captures":["example-1"]}]})
            write("capture", {"name":"example-01","selected":["one"]})
            write("summary", {"passedTests":1,"failedTests":0,"skippedTests":1})
            measures = {"app":"openexample","run":"example-01",
                        "summary":{"captures":1, "paired":1,"mean":0,"flows":0,
                                   "archiveMatched":1,"archiveTotal":1,"completeOrderedFlows":0},
                        "screens":[{"name":"example-1","score":0,"reference":"001",
                                    "elapsed":12,"timingReview":True}]}
            write("comparison", measures)
            run = review.index_run("openexample", "example-01", root)
            self.assertTrue(run["selected"])
            self.assertEqual(run["total"], 2)
            self.assertEqual(run["screens"][0][2], 0)
            self.assertIsNone(run["screens"][0][3])
            self.assertEqual(run["screens"][0][5], [303])
            with self.assertRaises(ValueError):
                review.index_run("other", "example-01", root)
            measures["screens"][0]["score"] = float("inf")
            write("comparison", measures)
            with self.assertRaises(ValueError):
                review.index_run("openexample", "example-01", root)
