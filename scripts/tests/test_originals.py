"""Synthetic originals only. The AWS process boundary stays mocked in every test."""

from contextlib import redirect_stderr, redirect_stdout
from hashlib import sha256
from io import BytesIO, StringIO
import json
from pathlib import Path
import stat
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import warnings
from zipfile import ZipFile, ZipInfo

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import originals


RECORDING = b"synthetic movie"
RUN = "sample-01"
ROOT = "Tests.xcresult/"
MEMBERS = {ROOT + "Info.plist": b"fixture plist", ROOT + "Data/data.1": b"one payload"}


def checksum(data):
    return sha256(data).hexdigest()


def package(entries=None, checks="auto"):
    stream = BytesIO()
    with ZipFile(stream, "w") as archive:
        archive.writestr(ROOT, b"")
        for name, payload in (MEMBERS.items() if entries is None else entries):
            archive.writestr(name, payload)
        if checks == "auto":
            checks = json.dumps({name: checksum(value) for name, value in MEMBERS.items()})
        if checks is not None:
            archive.writestr("hashes.json", checks)
    return stream.getvalue()


def item(kind, payload, run=RUN):
    filename = "source.mp4" if kind == "recording" else "Tests.xcresult.zip"
    return {"type": kind, "run": run, "key": f"ios/{run}/{filename}",
            "size": len(payload), "sha": checksum(payload)}


class OriginalTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name).resolve()
        self.manifest = self.home / "catalog.json"
        self.destination = self.home / "chosen artifact"
        self.payload = package()
        self.write(item("result", self.payload), item("recording", RECORDING))
        process = patch.object(subprocess, "run", side_effect=AssertionError("Unexpected process"))
        self.aws = process.start()
        self.addCleanup(process.stop)

    def write(self, *rows, **changes):
        data = {"version": 1, "storage": "catalog-fixture", "region": "zz-test-1",
                "files": len(rows), "bytes": sum(v["size"] for v in rows), "objects": rows}
        data.update(changes)
        self.manifest.write_text(json.dumps(data))

    def cli(self, *args, expected=0):
        output, error = StringIO(), StringIO()
        with redirect_stdout(output), redirect_stderr(error):
            status = originals.main(["--manifest", str(self.manifest), *map(str, args)])
        text = output.getvalue() + error.getvalue()
        self.assertEqual(status, expected, text)
        self.assertTrue(error.getvalue() if expected else output.getvalue())
        for sensitive in ["catalog-fixture", "zz-test-1", "ios/", str(self.home), checksum(RECORDING)]:
            self.assertNotIn(sensitive, text)
        return text

    def restore(self, kind="result", expected=1, path=None):
        return self.cli("restore", RUN, kind, "--out", path or self.destination, expected=expected)

    def test_local_inventory_and_recording(self):
        self.write(item("result", self.payload), item("recording", RECORDING, "other"))
        text = self.cli("list", "--run", RUN)
        self.assertIn(f"{RUN}\tresult\t{len(self.payload)}", text)
        self.assertNotIn("other", text)
        self.assertNotIn(RUN, self.cli("list", "--summary"))
        self.cli("list", "--run", "unknown", expected=1)
        self.destination.write_bytes(RECORDING)
        self.cli("verify", "other", "recording", self.destination)
        self.cli("verify", RUN, "recording", self.destination, expected=1)
        self.assertEqual(self.destination.read_bytes(), RECORDING)
        self.aws.assert_not_called()

    def test_checks_length_then_digest(self):
        for data, reason in [(RECORDING[:-1], "length"), (RECORDING[::-1], "SHA-256")]:
            self.destination.write_bytes(data)
            self.assertIn(reason, self.cli("verify", RUN, "recording", self.destination, expected=1))

    def test_bad_catalog_rejected_before_download(self):
        valid = item("result", self.payload)
        for change in ({"version": 2}, {"files": 3}, {"bytes": 0}, {"objects": None},
                       {"storage": "bad/path"}, {"region": "--option"}):
            with self.subTest(change=change):
                self.write(valid, **change)
                self.restore()
        for change in ({"key": "ios/sample-01/../source.mp4"}, {"run": "../bad"},
                       {"key": "ios/other/Tests.xcresult.zip"}, {"type": "anything"},
                       {"size": True}, {"sha": "z" * 64}, {"sha": "a" * 63}):
            with self.subTest(change=change):
                self.write(valid | change)
                self.restore()
        self.write(valid, valid)
        self.restore()
        for bad in ["[]", "{", '{"version":1,"version":1}']:
            self.manifest.write_text(bad)
            self.restore()
        self.manifest.unlink()
        self.restore()
        self.aws.assert_not_called()

    def result(self, data, expected):
        self.write(item("result", data))
        self.destination.write_bytes(data)
        return self.cli("verify", RUN, "result", self.destination, expected=expected)

    def test_zip_and_unlisted_directories(self):
        self.assertIn("2 members, hashes.json verified", self.result(self.payload, 0))
        self.assertIn("no hashes.json", self.result(package(checks=None), 0))
        self.assertEqual(set(self.home.iterdir()), {self.manifest, self.destination})

    def test_member_integrity_even_with_correct_outer_digest(self):
        complete = {name: checksum(data) for name, data in MEMBERS.items()}
        for checks in ("[]", "{", '{"a":"b","a":"c"}', "{}", json.dumps(complete | {"extra": "e" * 64}),
                       json.dumps(complete | {ROOT + "Info.plist": "f" * 64}),
                       json.dumps(complete | {ROOT + "Info.plist": "short"})):
            self.result(package(checks=checks), 1)
        self.result(package([(ROOT + "Info.plist", b"fixture plist")]), 1)
        self.result(package([(ROOT + "hashes.json", b"{}")]), 1)
        self.result(package(checks=None).replace(b"one payload", b"bad payload"), 1)
        self.result(package([], checks=None), 1)
        self.result(b"not a zip", 1)

    def test_unsafe_zip_entries(self):
        link = ZipInfo("link")
        link.create_system = 3
        link.external_attr = (stat.S_IFLNK | 0o777) << 16
        for name in ["../outside", "/full/path", "x\\y", "C:/file", "./file", "a//file", link]:
            with self.subTest(name=name):
                self.result(package([(name, b"data")], None), 1)
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            self.result(package([("file", b"a"), ("file", b"b")], None), 1)
        self.result(package([("file", b"a"), ("file/child", b"b")], None), 1)

    def test_block_existing_paths_and_traversal(self):
        self.destination.write_bytes(b"old")
        link = self.home / "alias"
        link.symlink_to(self.home, target_is_directory=True)
        dangling = self.home / "dangling"
        dangling.symlink_to(self.home / "absent")
        for name in [self.destination, self.home, link / "new", dangling, self.home / ".." / "new"]:
            self.restore(path=name)
        self.cli("verify", RUN, "result", link / self.destination.name, expected=1)
        self.assertEqual(self.destination.read_bytes(), b"old")
        self.aws.assert_not_called()

    def download(self, data, kind="result", status=0, race=False):
        def fake(command, **options):
            self.assertEqual(command[:-1], [
                "aws", "s3api", "get-object", "--region", "zz-test-1", "--bucket", "catalog-fixture",
                "--key", item(kind, data)["key"], "--checksum-mode", "ENABLED",
            ])
            self.assertFalse(options.get("shell"))
            for fd in ("stdin", "stdout", "stderr"):
                self.assertEqual(options[fd], subprocess.DEVNULL)
            stage = Path(command[-1])
            self.assertEqual(stage.parent.parent, self.home)
            self.assertEqual(stat.S_IMODE(stage.parent.stat().st_mode), 0o700)
            self.assertFalse(self.destination.exists())
            stage.write_bytes(data)
            if race:
                self.destination.write_bytes(b"arrived first")
            return subprocess.CompletedProcess(command, status)
        self.aws.side_effect = fake

    def test_one_download_preserves_original_bytes(self):
        for kind, data in (("result", self.payload), ("recording", RECORDING)):
            self.download(data, kind)
            self.restore(kind, expected=0)
            self.aws.assert_called_once()
            self.aws.reset_mock()
            self.assertEqual(self.destination.read_bytes(), data)
            self.assertEqual(stat.S_IMODE(self.destination.stat().st_mode), 0o600)
            self.assertEqual(set(self.home.iterdir()), {self.manifest, self.destination})
            self.destination.unlink()

    def test_failures_leave_no_copy(self):
        self.aws.side_effect = FileNotFoundError()
        self.assertIn("CLI v2", self.restore())
        for data, status in [(self.payload, 1), (self.payload[:-1], 0), (self.payload[::-1], 0)]:
            self.download(data, status=status)
            self.restore()
            self.assertEqual(list(self.home.iterdir()), [self.manifest])
        invalid = package(checks="{}")
        self.write(item("result", invalid))
        self.download(invalid)
        self.restore()
        self.assertEqual(list(self.home.iterdir()), [self.manifest])

    def test_competing_writer_wins(self):
        self.download(self.payload, race=True)
        self.assertIn("already exists", self.restore())
        self.assertEqual(self.destination.read_bytes(), b"arrived first")
        self.assertEqual(set(self.home.iterdir()), {self.manifest, self.destination})


if __name__ == "__main__":
    unittest.main()
