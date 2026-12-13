"""Calibrate recording timestamps using synthetic stills and an actual constant-rate movie."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import align_recording as timing
import held_gestures
import issue_evidence
import motion


class RecorderClockTests(unittest.TestCase):
    def test_clock_stall_does_not_move_earlier_frames(self):
        shifts = np.arange(-50, 11)
        clocks = np.array([20, 33, 44, 111, 124, 138, 150, 168])
        expected = np.array([-2, -2, -2, -38, -38, -38, -38, -38])
        grid = np.abs(shifts - expected[:, None]).astype(np.float32) * 4
        grid[1] = 3  # A repeated still has no unique timestamp of its own.
        selected = timing.align(clocks, grid, shifts, 20)
        np.testing.assert_array_equal(shifts[selected], expected)
        self.assertTrue((np.diff(clocks + shifts[selected]) > 0).all())

    def test_delayed_transition_requires_good_same_test_anchors_and_stays_between_them(self):
        shifts = np.arange(-65, 66)
        clocks = np.array([100, 125, 185])
        center = np.array([65, 65, 65])
        rows = [{"test": "Case"} for _ in clocks]
        grid = np.full((3, len(shifts)), 30.0)
        grid[[0, 2], 65] = 2
        grid[1, [5, 120]] = 0  # Outside the bracket or further than two seconds.
        grid[1, 95] = 3

        def result():
            return timing.refine_stalls(rows, clocks, grid, shifts, center, 20).tolist()

        self.assertEqual(result(), [65, 95, 65])
        rows[2]["test"] = "Other"
        self.assertEqual(result(), center.tolist())
        rows[2]["test"] = "Case"
        grid[2, 65] = 14
        self.assertEqual(result(), center.tolist())
        grid[2, 65] = 2
        clocks[2] = 155  # Exactly on the next anchor, so no legal transition.
        self.assertEqual(result(), center.tolist())
        clocks[2] = 185
        grid[1, 95] = 8
        self.assertEqual(result(), center.tolist())
        grid[1, 95] = 5.9
        grid[1, 65] = 11
        self.assertEqual(result(), center.tolist())

    def test_simultaneous_stills_and_invalid_inputs(self):
        shifts = np.arange(-2, 3)
        selected = timing.solve(np.array([12, 12, 12]), np.zeros((3, 5)), shifts)
        self.assertTrue((np.diff(shifts[selected]) > 0).all())
        for bad in (np.zeros((1, 5)), np.full((2, 5), np.inf), np.full((2, 5), np.nan)):
            with self.assertRaises(ValueError):
                timing.solve(np.array([10, 11]), bad, shifts)
        with self.assertRaises(ValueError):
            timing.solve(np.array([10, 9]), np.zeros((2, 5)), shifts)
        with self.assertRaises(ValueError):
            timing.costs(np.full((1, 10), np.inf))
        with self.assertRaises(ValueError):
            timing.solve(np.array([12, 12]), np.zeros((2, 1)), np.array([0]))

    def test_clips_cannot_cross_uncertain_frames_or_discontinuities(self):
        g = held_gestures.SEQUENCES["OpenFlo"][0]
        rows = [dict(name=key, test="OpenFlo/testCategoryOrder", elapsed=3*n, reference=str(n))
                for n, key in enumerate((g.start, g.end, "more", "last"))]
        keys = {"0", "1", "2", "3"}
        self.assertEqual(issue_evidence.segment(rows, keys), [0, 1, 2, 3])
        rows[1]["clockJump"] = True
        self.assertIsNone(held_gestures.bracket(rows, g, 20, 200))
        self.assertEqual(issue_evidence.segment(rows, keys), [1, 2, 3])
        rows[1].pop("clockJump")
        rows[1]["timingReview"] = True
        self.assertIsNone(held_gestures.bracket(rows, g, 20, 200))
        self.assertEqual(issue_evidence.segment(rows, keys), [2, 3])

    @unittest.skipUnless(shutil.which("ffmpeg") and shutil.which("ffprobe"), "FFmpeg required")
    def test_calibration_is_reproducible_and_preserves_the_original(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp) / "flo-91"
            (root / "screens").mkdir(parents=True)
            film = root / "flow.mp4"
            raw = b"".join(bytes([i*5]) * (72*156*3) for i in range(48))
            subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-f", "rawvideo", "-s", "72x156",
                            "-pix_fmt", "rgb24", "-r", "10", "-i", "-", "-c:v", "libx264", "-pix_fmt",
                            "yuv420p", "-crf", "1", str(film)], input=raw, check=True)
            g = held_gestures.SEQUENCES["OpenFlo"][0]
            rows = []
            for name, frame in [(g.start, 8), (g.end, 38), ("extra", 44)]:
                still = root / "screens" / (name + ".png")
                Image.new("RGB", (72, 156), (frame*5,)*3).save(still)
                rows.append(dict(name=name, file="screens/"+still.name, elapsed=(frame+4)/10,
                                 timestamp=100_000+(frame+4)*100, test="OpenFlo/testCategoryOrder()",
                                 sha256=timing.sha(still)))
            manifest = root / "capture.json"
            source = root / "capture-original.json"
            movie_hash = timing.sha(film)
            original = json.dumps(dict(name=root.name, scheme="OpenFlo", captures=rows,
                                       video=dict(file="flow.mp4", sha256=movie_hash))).encode()
            manifest.write_bytes(original)
            calibrated, report = timing.calibrate(root, radius=1)
            self.assertFalse(source.exists())
            self.assertEqual(manifest.read_bytes(), original)
            self.assertEqual([r["videoFrame"] for r in calibrated], [8, 38, 44])
            self.assertIsNone(calibrated[2]["initialVideoError"])
            self.assertLess(report["alignedMAE"], report["initialMAE"])
            self.assertFalse(report["review"])
            timing.calibrate(root, radius=1, apply=True)
            derived = manifest.read_bytes()
            self.assertEqual(source.read_bytes(), original)
            self.assertEqual(timing.sha(film), movie_hash)
            gesture = json.loads(derived)["captures"][1]
            self.assertEqual(gesture["origin"], "recording")
            self.assertEqual(gesture["fromCapture"], g.start)
            self.assertEqual(gesture["toCapture"], g.end)
            self.assertEqual(gesture["sha256"], timing.sha(root / gesture["file"]))
            timing.calibrate(root, radius=1, apply=True)
            self.assertEqual(derived, manifest.read_bytes())
            # No motion should be inferred over a marked discontinuity.
            (root / "motion.json").write_text(json.dumps({"001": dict(durationSeconds=1, url="local", frames=[])}))
            calibrated[0]["reference"] = "001"
            calibrated[1].update(reference="002", clockJump=True)
            result = dict(recording=dict(sha256=movie_hash), screens=calibrated[:2])
            entries = motion.evaluate(root, root, result, None, timing.sha)["intervals"]
            self.assertEqual(entries[0]["reason"], "Recording timing needs review")
            self.assertIsNone(entries[0]["frameMean"])
            still.write_bytes(b"changed")
            with self.assertRaisesRegex(ValueError, "screenshot"):
                timing.calibrate(root, radius=1, apply=True)
            film.write_bytes(b"changed")
            with self.assertRaisesRegex(ValueError, "Recording mismatch"):
                timing.calibrate(root, radius=1, apply=True)
            self.assertEqual(source.read_bytes(), original)
            self.assertEqual(manifest.read_bytes(), derived)


if __name__ == "__main__":
    unittest.main()
