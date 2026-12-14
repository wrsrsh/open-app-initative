"""Exercise journal receipts against tiny original and rotated exports."""
import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from progress import recording_verified


def digest(value):
    return hashlib.sha256(value).hexdigest()


class RecordingReceipts(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.folder = Path(directory.name)
        self.view = self.folder / "landscape"
        self.view.mkdir()
        self.raw = dict(run="table-01", app="demo", recording=dict(sha256=digest(b"original")),
                        screens=[dict(name="ink", width=200, height=300,
                                      sha256=digest(b"raw still"), elapsed=4.25)])
        self.meta = dict(video=dict(sha256=digest(b"original")))
        self.item = dict(id="media", sha256=digest(b"upright"))
        self.display = dict(run="table-01", app="demo",
                            presentation=dict(degreesCounterclockwise=90),
                            recording=dict(sourceSHA256=self.meta["video"]["sha256"],
                                           sha256=self.item["sha256"]),
                            screens=[dict(name="ink", width=300, height=200, file="ink.png",
                                          sourceSHA256=digest(b"raw still"), elapsed=4.25,
                                          sha256=digest(b"upright still"))])
        (self.view / "flow.mp4").write_bytes(b"upright")
        (self.view / "ink.png").write_bytes(b"upright still")
        self.write()

    def write(self):
        (self.view / "comparison.json").write_text(json.dumps(self.display))

    def matches(self):
        return recording_verified(self.folder, self.raw, self.meta, self.item)

    def test_unrotated_remains_supported(self):
        self.item["sha256"] = self.meta["video"]["sha256"]
        self.assertTrue(self.matches())
        self.item.pop("id")
        self.assertFalse(self.matches())

    def test_tablet_chain_matches(self):
        self.assertTrue(self.matches())
        self.item["sha256"] = digest(b"another receipt")
        self.assertFalse(self.matches())

    def test_unrelated_source_is_rejected(self):
        self.meta["video"]["sha256"] = digest(b"other runner")
        self.assertFalse(self.matches())

    def test_replaced_still_or_movie_is_rejected(self):
        for name in ("ink.png", "flow.mp4"):
            path = self.view / name
            original = path.read_bytes()
            path.write_bytes(b"another recording")
            with self.subTest(file=name), self.assertRaises(ValueError):
                self.matches()
            path.write_bytes(original)

    def test_shifted_or_mirrored_still_is_rejected(self):
        for field, value in (("elapsed", 6), ("width", 200), ("sourceSHA256", digest(b"x"))):
            still = self.display["screens"][0]
            old = still[field]
            still[field] = value
            self.write()
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.matches()
            still[field] = old

    def test_failed_provenance_is_rejected(self):
        self.display["recording"]["sourceSHA256"] = digest(b"elsewhere")
        self.write()
        with self.assertRaises(ValueError):
            self.matches()
