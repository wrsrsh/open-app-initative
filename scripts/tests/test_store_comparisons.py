"""Only exact, identified store images may enter a visual comparison."""
from pathlib import Path
import json
import unittest
from tempfile import TemporaryDirectory
import sys
import hashlib

sys.path.insert(1, str(Path(__file__).resolve().parents[1]))
import compare


class ListingChecks(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.file = self.root / "store" / "001.jpg"
        self.file.parent.mkdir()
        self.file.write_bytes(b"sample")
        self.data = dict(file="001.jpg", sha256=hashlib.sha256(b"sample").hexdigest(),
                         url="https://is1-ssl.mzstatic.com/image/thumb/example/001.jpg")
        self.index(self.data)

    def index(self, *records):
        (self.root / "listing.json").write_text(json.dumps({"marketing": records}))

    def test_no_archive_watermark_or_implicit_screen(self):
        self.assertEqual(compare.locate(self.root, "store/001.jpg"), (self.file, False))
        self.assertEqual(compare.catalog(self.root), {"store/001.jpg": self.data["url"]})
        with self.assertRaises(ValueError):
            compare.locate(self.root, "store/002.jpg")
        self.file.write_bytes(b"tamper")
        with self.assertRaises(ValueError):
            compare.locate(self.root, "store/001.jpg")

    def test_source_integrity(self):
        for bad in [{"url": "https://example.org/1.jpg"}, {"file": "../photo.jpg"}, {"sha256": "wrong"}]:
            self.index(self.data | bad)
            with self.assertRaises(ValueError):
                compare.catalog(self.root)
        self.index(self.data, self.data)
        with self.assertRaises(ValueError):
            compare.catalog(self.root)
