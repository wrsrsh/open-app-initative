"""Public client inventory tests. Nothing in this suite connects to a service."""
import unittest
from pathlib import Path
import sys
from unittest.mock import patch
from tempfile import TemporaryDirectory
import json
import zipfile
import hashlib

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import public_client as collector


class EntryChecks(unittest.TestCase):
    def test_only_direct_and_known_origins(self):
        reader = collector.Scripts("https://example.org/start", {"example.org"})
        reader.feed("""
            <script src="/first.mjs"></script><script src="/first.mjs"></script>
            <script src="second.js?revision=11"></script>
            <img src="image.js">
            <script src="https://other.example.org/ad.js"></script>
            <script src="https://user@example.org/loaded.js"></script>
            <script src="http://example.org/insecure.js"></script>
            <script>fetch('/private.js')</script>
        """)
        self.assertEqual(reader.urls, ["https://example.org/first.mjs", "https://example.org/second.js?revision=11"])

    def test_only_valid_scripts_in_cache(self):
        with TemporaryDirectory() as td, patch.object(collector, "PROJECT", Path(td)):
            data = b"const localExample = 42"
            def fetch(url, limit, kind):
                if kind == "html":
                    return b'<script src="https://s.pinimg.com/one.js?a=1"></script><script src="https://s.pinimg.com/other.js"></script>'
                if "other" in url:
                    raise ValueError("Missing")
                return data
            with patch.object(collector, "fetch", side_effect=fetch):
                collector.capture("openpinterest")
                collector.capture("openpinterest")
            zips = list(Path(td).rglob("*.zip"))
            self.assertEqual(len(zips), 1)
            metadata = json.loads(zips[0].with_suffix(".json").read_text())
            self.assertEqual(metadata["matched"], 2)
            self.assertEqual(metadata["scripts"][0]["source"], "https://s.pinimg.com/one.js")
            self.assertEqual(metadata["sha256"], hashlib.sha256(zips[0].read_bytes()).hexdigest())
            with zipfile.ZipFile(zips[0]) as raw:
                self.assertEqual(len(raw.namelist()), 1)
                self.assertEqual(raw.read(raw.namelist()[0]), data)
