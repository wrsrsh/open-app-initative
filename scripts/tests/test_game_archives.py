"""Exercise the separate approval path for a reviewed game archive."""
from pathlib import Path
import hashlib
import json
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(1, str(Path(__file__).resolve().parents[1]))
import linear_media as media


class GameAttachments(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        override = patch.object(media, "ROOT", self.root)
        override.start()
        self.addCleanup(override.stop)
        self.pkg = self.root / "checkpoints/rust-games-02/Duskvale-and-Kiteyard.zip"
        self.pkg.parent.mkdir(parents=True)
        self.catalog = self.root / "scripts/games/releases.json"
        self.catalog.parent.mkdir(parents=True)
        self.catalog.write_text("{}")

    def package(self, *, extra=False, bad_manifest=False):
        filenames = ["Duskvale.html", "Kiteyard.html", "README.txt", "index.html", "serve.py"]
        with zipfile.ZipFile(self.pkg, "w") as z:
            checks = []
            for name in filenames:
                z.writestr(name, name)
                checks.append(hashlib.sha256(name.encode()).hexdigest() + "  " + name + "\n")
            z.writestr("SHA256SUMS", "bad" if bad_manifest else "".join(checks))
            if extra:
                z.writestr("unreviewed.txt", "extra")

    def register(self):
        digest = hashlib.sha256(self.pkg.read_bytes()).hexdigest()
        self.catalog.write_text(json.dumps({self.pkg.relative_to(self.root).as_posix(): {
            "bytes": self.pkg.stat().st_size, "sha256": digest}}))

    def test_only_reviewed_bytes(self):
        self.package()
        with self.assertRaises(ValueError):
            media.approve_path(self.pkg)
        self.register()
        self.assertEqual(media.approve_path(self.pkg), self.pkg)
        data = self.pkg.read_bytes()
        self.pkg.write_bytes(b"!" + data[1:])
        with self.assertRaises(ValueError):
            media.approve_path(self.pkg)

    def test_no_extra_files_or_invalid_manifest(self):
        for opts in [{"extra": True}, {"bad_manifest": True}]:
            self.package(**opts)
            self.register()
            with self.assertRaises(ValueError):
                media.approve_path(self.pkg)

    def test_review_zip_rules_remain_separate(self):
        self.package()
        self.register()
        another = self.pkg.with_name("screens-review.zip")
        another.write_bytes(self.pkg.read_bytes())
        with self.assertRaises(ValueError):
            media.approve_path(another)
