import hashlib
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import ios_inputs


class IOSInputsTests(unittest.TestCase):
    def setUp(self):
        folder = TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.edition = "apps/openapplebooks/Sources/Resources/pride.epub"
        self.manifest = {}
        for file in sorted(ios_inputs.DRIVER | {self.edition}):
            path = self.root / file
            path.parent.mkdir(exist_ok=True, parents=True)
            data = file.encode()
            path.write_bytes(data)
            self.manifest[file] = hashlib.sha256(data).hexdigest()

    def test_all_synchronized_contents_including_new_formats(self):
        for path in (self.edition, "apps/openapplebooks/Sources/Resources/Other title.book",
                     "apps/openphotos/Sources/Empty.store/data", "apps/common/Sources/Loader.swift",
                     "apps/openmuse/ShareInfo.plist", "apps/openmuse/Share/Preview.png",
                     "apps/openflighty/Widgets/App.entitlements", "apps/openflo/UITests/Case.swift"):
            self.assertTrue(ios_inputs.included(path), path)
        self.assertEqual(ios_inputs.verify(self.root, self.manifest), len(self.manifest))

    def test_reject_research_private_and_unrelated_files(self):
        for path in ("apps/book/docs/Sources/art.png", ".work/session", "checkpoints/demo.mov",
                     "apps/demo/Sources/../secret", "apps/example/Sources/sub/../../other",
                     "/apps/demo/Sources/J.swift", "apps/demo/Sources//bad", "apps/demo/Sources/evil\nname",
                     "apps/openapplebooks/references/mobbin/004.png", "apps/openvoxel/src/game.rs"):
            self.assertFalse(ios_inputs.included(path), path)

    def test_detect_missing_edition_even_when_audio_and_code_remain(self):
        (self.root / self.edition).unlink()
        with self.assertRaisesRegex(ValueError, "pride.epub"):
            ios_inputs.verify(self.root, self.manifest)

    def test_detect_corruption_and_reject_symlinks(self):
        path = self.root / self.edition
        path.write_bytes(b"broken")
        with self.assertRaisesRegex(ValueError, "content differs"):
            ios_inputs.verify(self.root, self.manifest)
        path.unlink()
        target = self.root / "other"
        target.write_bytes(self.edition.encode())
        path.symlink_to(target)
        with self.assertRaisesRegex(ValueError, "linked"):
            ios_inputs.verify(self.root, self.manifest)

    def test_reject_empty_manifest_bad_path_or_digest(self):
        for broken in ({}, dict(self.manifest, unrelated="f"*64), dict(self.manifest, **{self.edition:"bad"})):
            with self.assertRaises(ValueError):
                ios_inputs.verify(self.root, broken)
