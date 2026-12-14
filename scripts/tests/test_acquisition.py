"""Verify public inventory integrity and reject the wrong kind of reference file."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(1, str(Path(__file__).resolve().parents[1]))
import acquisition as sources


class AcquisitionTests(unittest.TestCase):
    def test_inventory_matches_listings_and_screen_guides(self):
        rows = sources.inventory()
        self.assertEqual(rows, sources.read(sources.CATALOG))
        self.assertEqual(sources.document(rows), sources.GUIDE.read_text(encoding="utf-8"))
        self.assertEqual(len(rows), 20)
        self.assertEqual(sum(r.get("storeImages", 0) for r in rows.values()), 128)
        self.assertEqual(sum(r.get("screens", 0) for r in rows.values()), 999)
        self.assertEqual(sum(r.get("flows", 0) for r in rows.values()), 263)
        self.assertEqual(sum(r.get("previews", 0) for r in rows.values()), 171)

    def test_system_versions_are_independent(self):
        rows = sources.inventory()
        self.assertTrue(rows["openphotos"]["artifact"]["platform"].endswith("Simulator"))
        self.assertTrue(rows["openapplebooks"]["artifact"]["platform"].startswith("macOS"))

    def test_storefront_and_build_are_different_records(self):
        rows = sources.inventory()
        with self.assertRaises(ValueError):
            sources.check_item("openiawriter", rows["openduolingo"]["artifact"])
        with self.assertRaises(ValueError):
            sources.check_item("openplay", rows["openthings"]["artifact"])
        with self.assertRaises(ValueError):
            sources.check_item("openflighty", rows["openphotos"]["artifact"])

    def test_no_query_strings_or_credentials(self):
        for url in ("https://example.org/package?key=example", "https://user@example.org/download",
                    "https://example.org/auth#example", "http://example.org/file"):
            with self.subTest(url=url), self.assertRaises(ValueError):
                sources.public_url(url)

    def test_reject_modified_bytes_of_same_size(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "local.bin"
            path.write_bytes(b"sample")
            record = {"bytes": 6, "sha256": sources.file_hash(path)}
            sources.verify(path, record)
            path.write_bytes(b"samp1e")
            with self.assertRaises(ValueError):
                sources.verify(path, record)
