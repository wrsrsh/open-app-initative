"""Exercise the project workbench with synthetic media only."""
import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import portfolio


def sample(run="books-01", value=80, ref="009", digest="c" * 64):
    return dict(run=run, label="reading", score=value, reference=ref, fingerprint=digest,
                still=f"../{run}/screens/reading.png")


class WorkbenchTests(unittest.TestCase):
    def setUp(self):
        sandbox = tempfile.TemporaryDirectory()
        self.addCleanup(sandbox.cleanup)
        self.root = Path(sandbox.name)
        self.target = self.root / "out"
        self.target.mkdir()
        self.folder = self.root / "books-01"
        self.folder.mkdir()
        (self.folder / "flow.mp4").write_bytes(b"film")
        (self.folder / "example.png").write_bytes(b"still")

    def test_delta_requires_same_reference_and_content(self):
        older = sample()
        swapped = sample("books-02", 62, "002")
        replaced = sample("books-03", 45, digest="d" * 64)
        newest = sample("books-04", 72)
        portfolio.changes([older, swapped, replaced, newest])
        self.assertFalse(older["latest"])
        self.assertFalse(replaced["latest"])
        self.assertNotIn("difference", swapped)
        self.assertNotIn("difference", replaced)
        self.assertEqual(newest["difference"], -8)
        self.assertTrue(newest["latest"])
        self.assertEqual(newest["before"], older["still"])

    def test_no_match_stays_unscored(self):
        row = sample("books-02", None)
        portfolio.changes([sample(), row])
        self.assertNotIn("difference", row)
        self.assertTrue(row["latest"])

    def test_reject_ambiguous_paths(self):
        (self.folder / "external").symlink_to(self.folder / "flow.mp4")
        for item in ("../books-01/flow.mp4", "/etc/passwd", "external", "ghost", "a//b", "a\\b"):
            with self.subTest(path=item), self.assertRaises(ValueError):
                portfolio.private_path(self.folder, item)

    def observation(self, **kw):
        row = dict(name="reading", score=82.3, reference="009", referenceSHA256="c" * 64,
                   file="example.png", elapsed=4.5, test="Demo/testReader()",
                   sha256=hashlib.sha256(b"still").hexdigest())
        row.update(kw)
        raw = dict(app="openapplebooks", run="books-01", screens=[row],
                   recording=dict(file="flow.mp4", sha256=hashlib.sha256(b"film").hexdigest()))
        (self.folder / "comparison.json").write_text(json.dumps(raw))
        return portfolio.observations("openapplebooks", "books-01", self.root, self.target, {"HUG-180"})

    def test_unreliable_video_not_linked(self):
        rows, _ = self.observation(timingReview=True)
        self.assertIsNone(rows[0]["film"])
        rows, _ = self.observation(timingReview=False, source="https://example.com/image?private=1")
        self.assertEqual(rows[0]["film"], "../books-01/flow.mp4#t=4.500")
        self.assertFalse(rows[0]["source"])

    def test_recording_must_match_original_even_without_links(self):
        (self.folder / "flow.mp4").write_bytes(b"another run")
        with self.assertRaisesRegex(ValueError, "Recording checksum"):
            self.observation(timingReview=True)

    def test_screen_must_match_original(self):
        for digest in (None, "0" * 64):
            with self.subTest(digest=digest), self.assertRaisesRegex(ValueError, "Screenshot checksum"):
                self.observation(sha256=digest)

    def test_score_needs_digest(self):
        with self.assertRaises(ValueError):
            self.observation(referenceSHA256=None)

    def test_feature_file_must_match_ticket_and_hash(self):
        d = self.folder / "issues"
        d.mkdir()
        item = dict(ticket="HUG-180", captures=["reading"], outputs=[
            dict(file="example.png", sha256=hashlib.sha256(b"still").hexdigest())])
        data = dict(run="books-01", app="openapplebooks", issues=[item])
        (d / "index.json").write_text(json.dumps(data))
        rows, count = self.observation()
        self.assertEqual(count, 1)
        self.assertEqual(rows[0]["tickets"], ["HUG-180"])
        (self.folder / "example.png").write_bytes(b"other")
        with self.assertRaises(ValueError):
            self.observation()
        item["ticket"] = "HUG-999"
        (d / "index.json").write_text(json.dumps(data))
        with self.assertRaises(ValueError):
            self.observation()

    def test_html_cannot_be_closed_by_a_label(self):
        portfolio.make_page(self.target, "openapplebooks", {"title": "</script><b>unsafe"})
        html = (self.target / "openapplebooks.html").read_text()
        self.assertNotIn("</script><b>unsafe", html)
        self.assertIn("\\u003c/script>", html)
