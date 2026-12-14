import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import review


class ReviewTests(unittest.TestCase):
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
