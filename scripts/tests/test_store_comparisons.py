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

    def test_se_pair_uses_full_height_and_its_own_status_mask(self):
        from PIL import Image

        actual = self.root / "phone.png"
        Image.new("RGB", (750, 1334), "white").save(actual)
        Image.new("RGB", (392, 696), "white").save(self.file)
        size = compare.compare_geometry(actual, self.file, "store/001.jpg")
        self.assertEqual(size, (375, 667))
        a, b = [compare.normalize(p, False, size) for p in (actual, self.file)]
        self.assertEqual(a.shape, (667, 375, 3))
        a[:20] = 0
        self.assertEqual(compare.measure(a, b)["score"], 100)
        a[-85:] = 0
        self.assertLess(compare.measure(a, b)["score"], 100)
        self.assertEqual(compare.measure(a, b)["biggestColorGap"], "bottom")
        with self.assertRaises(ValueError):
            compare.normalize(self.file, True, size)
        with self.assertRaises(ValueError):
            compare.measure(a, b[:600])

    def test_se_preview_cannot_be_stretched_to_tall_display(self):
        from PIL import Image

        actual = self.root / "tall.png"
        Image.new("RGB", (1179, 2556), "white").save(actual)
        Image.new("RGB", (392, 696), "white").save(self.file)
        self.assertIsNone(compare.compare_geometry(actual, self.file, "store/001.jpg"))
        self.assertEqual(compare.compare_geometry(actual, self.file, "001"), (393, 852))
        with self.assertRaises(ValueError):
            compare.normalize(self.file, False)

    def test_source_integrity(self):
        for bad in [{"url": "https://example.org/1.jpg"}, {"file": "../photo.jpg"}, {"sha256": "wrong"}]:
            self.index(self.data | bad)
            with self.assertRaises(ValueError):
                compare.catalog(self.root)
        self.index(self.data, self.data)
        with self.assertRaises(ValueError):
            compare.catalog(self.root)
