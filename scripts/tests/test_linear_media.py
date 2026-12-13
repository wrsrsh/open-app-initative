"""Validate the attachment allowlist without a network connection or credentials."""
import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import linear_media as media


class ExportTests(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name).resolve()
        self.folder = self.root / "checkpoints" / "sample"
        self.folder.mkdir(parents=True)
        self.archive = self.folder / "review.zip"
        scope = patch.object(media, "ROOT", self.root)
        scope.start()
        self.addCleanup(scope.stop)

    def check(self, files):
        with zipfile.ZipFile(self.archive, "w") as z:
            for name, payload in files.items():
                z.writestr(name, payload)
        return media.approve_path(self.archive)

    def test_two_versions_must_describe_identical_source_screens(self):
        still = dict(name="first", file="screens/first.png", sha256="still", test="sample", timestamp=1)
        before = dict(captures=[dict(still, elapsed=1)], scheme="OpenFlo", name="sample", video={"sha256":"movie"})
        raw = json.dumps(before).encode()
        aligned = dict(before, captures=[dict(still, elapsed=0.5)],
                       alignment={"rawManifestSHA256":hashlib.sha256(raw).hexdigest()})
        pair = {"capture-original.json":raw, "capture.json":json.dumps(aligned)}
        self.assertEqual(self.check(pair), self.archive)
        for change in (dict(name="other"), dict(captures=[]), dict(video={"sha256":"other"}),
                       dict(alignment={"rawManifestSHA256":"different"})):
            with self.assertRaisesRegex(ValueError, "manifest"):
                self.check(dict(pair, **{"capture.json":json.dumps(dict(aligned, **change))}))

    def test_only_named_report_files_and_direct_screens_are_eligible(self):
        self.assertEqual(self.check({"index.html":"one","screens/still.png":"shot"}), self.archive)
        for filename in ("source.mp4","diagnostic.png","screens/diagnostic-alert.png","screens/private/raw.png",
                         "screens/../photo.jpg","references/file.jpg","screens/a\\b.png","screens/item.txt"):
            with self.subTest(filename=filename), self.assertRaises(ValueError):
                self.check({filename:"private"})


if __name__ == "__main__":
    unittest.main()
