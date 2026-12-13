"""Test gesture evidence using synthetic pixels and imperfect recording windows."""
import hashlib
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import held_gestures as gestures


def digest(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()


class HeldGestureTests(unittest.TestCase):
    def setUp(self):
        self.drag = gestures.SEQUENCES["OpenFlo"][0]
        self.rows = [{"name": self.drag.start, "test": "Demo/testCategoryOrder()", "elapsed": 0.5},
                     {"name": self.drag.end, "test": "Demo/testCategoryOrder()", "elapsed": 3.5}]

    def test_anchor_identity(self):
        self.assertEqual(gestures.bracket(self.rows, self.drag, 20, 80)["frameIndex"], 43)
        self.assertIsNone(gestures.bracket(self.rows[:1], self.drag, 20, 80))
        self.assertIsNone(gestures.bracket(self.rows + self.rows, self.drag, 20, 80))
        self.assertIsNone(gestures.bracket(self.rows, self.drag, 20, 31))
        self.assertIsNone(gestures.bracket([self.rows[0], {"name": "unrelated"}, self.rows[1]],
                                           self.drag, 20, 80))
        for field, value in [("test", "Demo/testOther()"), ("elapsed", 9), ("elapsed", .49), ("elapsed", None)]:
            self.assertIsNone(gestures.bracket([self.rows[0], dict(self.rows[1], **{field:value})],
                                               self.drag, 20, 240))

    @unittest.skipUnless(shutil.which("ffmpeg") and shutil.which("ffprobe"), "requires FFmpeg")
    def test_exact_movie_frame(self):
        with tempfile.TemporaryDirectory() as folder:
            run = Path(folder)
            (run / "screens").mkdir()
            path = run / "flow.mp4"
            raw = b"".join(bytes([i * 3]) * (96 * 196 * 3) for i in range(80))
            subprocess.run(["ffmpeg", "-v", "error", "-f", "rawvideo", "-video_size", "96x196",
                            "-pixel_format", "rgb24", "-framerate", "20", "-i", "-",
                            "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "0", str(path)],
                           input=raw, check=True)
            movie = {"file": path.name, "sha256": digest(path)}
            rows = gestures.extract(run, "OpenFlo", self.rows, movie, 2000, digest)
            self.assertEqual(len(rows), 1)
            self.assertEqual(rows[0]["origin"], "recording")
            self.assertEqual(rows[0]["frameIndex"], 43)
            self.assertEqual(rows[0]["timestamp"], 2002150)
            self.assertEqual(rows[0]["recordingSHA256"], digest(path))
            with Image.open(run / rows[0]["file"]) as image:
                self.assertEqual(image.size, (96, 196))
                self.assertAlmostEqual(image.getpixel((35, 60))[0], 129, delta=2)
