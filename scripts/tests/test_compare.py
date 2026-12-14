"""Calibration and data-handling tests. No UI tests execute on this host."""
import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest
import zipfile

import numpy as np
from PIL import Image

sys.path.insert(1, str(Path(__file__).resolve().parents[1]))
import checkpoint_bundle as bundles
import compare


class CompareTests(unittest.TestCase):
    def test_unpaired_exclusion_still_needs_the_same_capture(self):
        with tempfile.TemporaryDirectory() as tmp:
            app = Path(tmp)
            (app / "docs").mkdir()
            entry = {"reference":None, "sha256":"known", "reason":"No text was marked."}
            (app / "docs"/ "excluded-comparisons.json").write_text(json.dumps({"writer-02":{"text":entry}}))
            run = app / "writer-02"
            captures = [{"name":"text", "sha256":"known"}]
            self.assertEqual(compare.exclusions(app, run, captures, {}), {"text":entry})
            with self.assertRaises(ValueError):
                compare.exclusions(app, run, [], {})
            with self.assertRaises(ValueError):
                compare.exclusions(app, run, captures, {"text":"011"})

    def test_wrong_state_requires_matching_run_screen_hash_and_reference(self):
        with tempfile.TemporaryDirectory() as tmp:
            app = Path(tmp)
            (app / "docs").mkdir()
            policy = app / "docs"/ "excluded-comparisons.json"
            rejected = {"reference":"005", "sha256":"test-hash", "reason":"A sheet covers the viewer."}
            policy.write_text(json.dumps({"photos-05":{"album":rejected}}))
            captures = [{"name":"album", "sha256":"test-hash"}]
            pairs = {"album":"005"}
            run = app / "photos-05"
            self.assertEqual(compare.exclusions(app, run, captures, pairs), {"album":rejected})
            self.assertFalse(compare.exclusions(app, app / "photos-06", captures, pairs))
            for still, mapping in [([],pairs), (captures,{"album":"074"}), (captures,{}),
                                   ([dict(captures[0], sha256="new")],pairs)]:
                with self.assertRaises(ValueError):
                    compare.exclusions(app, run, still, mapping)

    def test_unscored_links_require_an_explicit_reason(self):
        with tempfile.TemporaryDirectory() as tmp:
            app = Path(tmp)
            (app / "docs").mkdir()
            policy = app / "docs" / "visual-references.json"
            notes = {"example": {"reference": "older.png", "reason": "Older 16:9 display"}}
            links = {"older.png": "https://example.org/review"}
            policy.write_text(json.dumps(notes))
            self.assertEqual(compare.visual_only(app, {}, links), notes)
            for pairs, urls in [({"example": "other.png"}, links), ({}, {}), ({}, {"older.png": "bad"})]:
                with self.assertRaises(ValueError):
                    compare.visual_only(app, pairs, urls)
            notes["example"]["reason"] = " "
            policy.write_text(json.dumps(notes))
            with self.assertRaises(ValueError):
                compare.visual_only(app, {}, links)

    def test_examples_and_rejected_frames_have_no_image_score(self):
        frame = dict(name="example", test="x/test", elapsed=None, file="screens/example.png",
                     reference=None, score=None, source="https://example.org/review")
        example = dict(frame, visualReference="older.png", visualReason="Earlier display shape")
        reject = dict(frame, name="omitted", rejectedReference="004", exclusionReason="Wrong screen")
        result = dict(scheme="Example", app="test", status="Incomplete", recording=None,
                      screens=[example, reject], flows=[], summary=dict(captures=2, paired=0, mean=None,
                      bySource={}, archiveTotal=0))
        report = compare.report(Path("example-01"), result, local=False)
        self.assertIn("Earlier display shape", report)
        self.assertIn("Wrong screen", report)
        self.assertIn("https://example.org/review", report)
        self.assertNotIn('src="older.png"', report)
        self.assertNotIn("SSIM 0.", report)

    def test_equal_and_distinct(self):
        white = np.full((852, 393, 3), 255.0, dtype=np.float32)
        black = white * 0
        self.assertEqual(compare.measure(white, white)["score"], 100)
        self.assertLess(compare.measure(white, black)["score"], 1)
        corner = white.copy()
        corner[:49, :120] = 0
        corner[:49, -120:] = 0
        self.assertEqual(compare.measure(corner, white)["score"], 100)
        center = corner.copy()
        center[:49, 122:274] = 0
        self.assertLess(compare.measure(center, white)["score"], 100)

    def test_archive_footer_exclusion(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "001.png"
            im = Image.new("RGB", (1179, 2676), "white")
            im.paste((0,0,0), (0,2556,1179,2676))
            im.save(path)
            source = compare.sha(path)
            self.assertEqual(compare.normalize(path, True).min(), 255)
            self.assertEqual(source, compare.sha(path))

    def test_order_and_duplicates(self):
        series = [{"reference": key, "score": score} for key,score in (("02",30),("01",99),("02",60),("03",85))]
        n, score, pairs = compare.ordered(["01","02","03","02"], series)
        self.assertEqual((n, score, pairs), (3,244,((0,1),(1,2),(2,3))))
        self.assertEqual(compare.ordered(["02","02"],series)[0],2)
        self.assertEqual(compare.ordered(["03","01"],series)[0],1)
        self.assertEqual(compare.ordered([], series)[0],0)

    def test_transport_and_unpaired(self):
        with tempfile.TemporaryDirectory() as path:
            run = Path(path) / "fixture"
            attachments = run / "attachments"
            attachments.mkdir(parents=True)
            (run / "scheme.txt").write_text("OpenFlighty")
            (run / "video-epoch.txt").write_text("1700000000")
            for index in [1, 2, 3]:
                Image.new("RGB", (120,250), "blue").save(attachments / f"{index}.png")
            rows = [{"testIdentifier": "fixture/test", "attachments": [
                {"suggestedHumanReadableName":"testing--at-1700000002000_0_123.png","exportedFileName":"1.png"},
                {"suggestedHumanReadableName":"initial--at-1700000000500","exportedFileName":"2.png"},
                {"suggestedHumanReadableName":"Failure","exportedFileName":"3.png","isAssociatedWithFailure":True}]}]
            (attachments / "manifest.json").write_text(json.dumps(rows))
            bundles.package(run)
            run.rename(run.with_name("original"))
            bundles.unpack(run.with_suffix(".zip"))
            result = compare.compare(run)
            self.assertEqual(result["screens"][0]["name"], "initial")
            self.assertEqual(result["screens"][0]["elapsed"], .5)
            self.assertEqual(result["summary"]["unpaired"], 2)
            self.assertIsNone(result["summary"]["mean"])
            compare.write(run, result, bundle=True)
            with zipfile.ZipFile(run / "fixture-review.zip") as z:
                self.assertNotIn("diagnostic-01.png", z.namelist())
                self.assertNotIn(b"/Users/", z.read("index.html"))
                self.assertIn("screens/initial.png", z.namelist())
            (run / "screens/initial.png").write_bytes(b"changed")
            with self.assertRaises(ValueError):
                compare.compare(run)

    def test_public_preview_scores_a_verified_full_frame_and_complete_sequences(self):
        with tempfile.TemporaryDirectory() as scratch:
            refs = Path(scratch)
            folder = refs / "mobbin" / "previews"
            folder.mkdir(parents=True)
            key = "aabbccdd-1122-3344-5566-778899001100"
            url = "https://mobbin.com/explore/flows/" + key
            frames = []
            for n in (1, 2):
                path = folder / f"{key}-{n:03d}.png"
                Image.new("RGB", (333, 720), "blue" if n == 1 else "red").save(path)
                frames.append(dict(position=n, total=2, file=path.name, sha256=compare.sha(path)))
            page = dict(title="Sample", kind="flows", url=url, frames=frames, completePreview=True)
            catalog = refs / "previews.json"
            catalog.write_text(json.dumps([page]))
            self.assertEqual(compare.catalog(refs), {"001":url, "002":url})
            image, archive = compare.locate(refs, "001")
            self.assertFalse(archive)
            self.assertEqual(compare.normalize(image, archive).shape, (852,393,3))
            self.assertEqual(compare.flows_for(refs, [])[0]["sequence"], ["001","002"])
            page["completePreview"] = False
            catalog.write_text(json.dumps([page]))
            self.assertFalse(compare.flows_for(refs, []))
            self.assertEqual(len(compare.catalog(refs)), 2)
            image.write_bytes(b"replaced")
            with self.assertRaisesRegex(ValueError, "digest"):
                compare.locate(refs, "001")
            frames[1]["position"] = 4
            catalog.write_text(json.dumps([page]))
            with self.assertRaises(ValueError):
                compare.catalog(refs)
            (refs / "screens.json").write_text(json.dumps({"screens":[{"number":7,"url":url}]}))
            self.assertEqual(compare.catalog(refs), {"007":url})

    def test_flow_length_uses_all_archive_frames(self):
        for refs in sorted((compare.ROOT / "apps").glob("*/references")):
            rows = compare.flows_for(refs, [])
            for flow in rows:
                self.assertEqual(len(flow["sequence"]), flow["count"])
                self.assertIsNone(flow["orderedScore"])
                self.assertEqual(flow["coverage"], 0)


if __name__ == "__main__":
    unittest.main()
