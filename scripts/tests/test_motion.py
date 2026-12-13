"""Calibration for interval alignment, including actual encoded frames."""
from pathlib import Path
import json
import shutil
import subprocess
import sys
import tempfile
import unittest

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import compare
import motion


class MotionTests(unittest.TestCase):
    def test_changes_are_signed_and_masked(self):
        a=np.zeros((852,393,3),dtype=np.uint8)
        b=a.copy()
        b[210:310,100:178]=255
        self.assertEqual(motion.change_score([a,b],[a,b]),100)
        self.assertEqual(motion.change_score([a,b],[b,a]),0)
        self.assertEqual(motion.change_score([a,a],[a,b]),0)
        self.assertIsNone(motion.change_score([a,a],[b,b]))
        clock=a.copy()
        clock[:39,:89]=255
        self.assertIsNone(motion.change_score([a,clock],[a,a]))
        with self.assertRaises(ValueError):
            motion.change_score([a,a],[b])

    def test_intervals_never_span_two_tests(self):
        a,b,c=[{"test": t, "reference": str(i)} for i,t in enumerate(["start","start","finish"])]
        self.assertEqual(list(motion.intervals([a,b,c],{"0","1","2"})),
                         [("0",a,b),("1",b,None),("2",c,None)])

    @unittest.skipUnless(shutil.which("ffmpeg") and shutil.which("ffprobe"), "FFmpeg required")
    def test_video_frames_and_intervals(self):
        with tempfile.TemporaryDirectory() as root:
            run=Path(root)
            original=run/"mobbin"/"motion"/"041"
            original.mkdir(parents=True)
            movie=run/"flow.mp4"
            # Encode a stepped gray ramp, then use a nonzero seek, non-uniform spacing and repeats.
            raw=b"".join(bytes([n*11])*(96*196*3) for n in range(20))
            subprocess.run(["ffmpeg","-loglevel","error","-f","rawvideo","-pixel_format","rgb24",
                            "-video_size","96x196","-framerate","10","-i","-","-vcodec","libx264",
                            "-pix_fmt","yuv420p","-crf","0",str(movie)],input=raw,check=True)
            info=motion.movie_info(movie)
            self.assertEqual(info,(10.,20))
            values=motion.frames(movie,[0.8,1.5,0.9,0.8],info)
            for actual,level in zip(values,[88,165,99,88],strict=True):
                self.assertLess(abs(float(actual.mean())-level),4)
            with self.assertRaises(ValueError): motion.frames(movie,[2.2],info)
            spec={"url":"https://example.com","durationSeconds":1,"frames":[]}
            for n,t in enumerate([0,0.25,0.75]):
                f=f"{n}.png"
                Image.new("RGB",(368,792),(88+n,)*3).save(original/f)
                spec["frames"].append({"file":f,"seconds":t})
            (run/"motion.json").write_text(json.dumps({"041":spec,"042":spec}))
            result={"recording":{"sha256":compare.sha(movie)},
                    "screens":[{"reference":"041","name":"raw","test":"a","elapsed":0.8},
                               {"reference":"042","name":"final","test":"a","elapsed":1.6}]}
            scores=motion.evaluate(run,run,result,compare.measure,compare.sha)
            first,last=scores["intervals"]
            self.assertEqual(first["samples"],3)
            self.assertEqual(first["durationRatio"],0.8)
            self.assertEqual([p["frame"] for p in first["frames"]],[8,10,14])
            self.assertIsNone(last["frameMean"])
            result["recording"]["sha256"]="bad"
            with self.assertRaises(ValueError):
                motion.evaluate(run,run,result,compare.measure,compare.sha)


if __name__=="__main__":
    unittest.main()
