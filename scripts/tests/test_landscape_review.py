import copy
import json
from pathlib import Path
import sys
import tempfile
import unittest

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from landscape_review import sha, turn_still, validate_files, verify_scope


class LandscapeReviewTests(unittest.TestCase):
    def setUp(self):
        self.info = dict(device={"device": "iPad Pro"}, summary={"paired": 0}, flows=[],
                         screens=[dict(test="testIPadLandscapePainting()", width=2, height=3,
                                       file="screens/canvas.png", origin="XCTest", reference=None,
                                       score=None)])

    def test_rejects_mixed_unsafe_or_already_scored_sessions(self):
        verify_scope(self.info)
        for change in (dict(test="testAnotherLandscape()"), dict(width=4), dict(timingReview=True),
                       dict(reference="004"), dict(score=80), dict(origin="recording")):
            with self.subTest(**change):
                m = copy.deepcopy(self.info)
                m["screens"].append(m["screens"][0] | change)
                with self.assertRaises(ValueError):
                    verify_scope(m)
        self.info["device"]["device"] = "iPhone"
        with self.assertRaises(ValueError):
            verify_scope(self.info)

    def test_left_rotation_keeps_source_bytes_and_alpha(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            src, out = root / "source.png", root / "oriented.png"
            image = Image.new("RGBA", (2, 3), (12, 24, 36, 70))
            image.putpixel((1, 0), (253, 0, 0, 40))
            image.putpixel((0, 2), (0, 183, 9, 100))
            image.save(src)
            before = sha(src)
            turn_still(src, out, self.info["screens"][0])
            self.assertEqual(sha(src), before)
            with Image.open(out) as upright:
                self.assertEqual(upright.size, (3, 2))
                self.assertEqual(upright.getpixel((0, 0)), (253, 0, 0, 40))
                self.assertEqual(upright.getpixel((2, 1)), (0, 183, 9, 100))

    def test_detects_later_damage_and_paths_outside_the_export(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            folder = root / "landscape"
            folder.mkdir()
            image = folder / "cover.png"
            image.write_bytes(b"contents")
            index = folder / "files.json"
            index.write_text(json.dumps({image.name: sha(image)}))
            self.assertEqual(len(validate_files(folder)), 1)
            image.write_bytes(b"changed")
            with self.assertRaises(ValueError):
                validate_files(folder)
            extra = root / "source.png"
            extra.write_bytes(b"not part of this export")
            index.write_text(json.dumps({"../source.png": sha(extra)}))
            with self.assertRaises(ValueError):
                validate_files(folder)
