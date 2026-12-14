"""Packaging invariants. These tests need no compiler, executable or socket."""

import io
import tarfile
import unittest

import build


def entries(files):
    data = io.BytesIO()
    with tarfile.open(fileobj=data, mode="w:gz") as f:
        for name, content in files:
            info = tarfile.TarInfo("sample-1.0/" + name)
            info.size = len(content)
            f.addfile(info, io.BytesIO(content))
    return data.getvalue()


class Sealing(unittest.TestCase):
    def setUp(self):
        self.files = {name: name.encode() for name in sorted(build.PAYLOAD)}

    def test_stable_order_permissions_and_checksums(self):
        first = build.seal(self.files)
        reverse = dict(reversed(tuple(self.files.items())))
        self.assertEqual(first, build.seal(reverse))
        self.assertEqual(first[4:8], bytes(4))
        with tarfile.open(fileobj=io.BytesIO(first)) as f:
            names = set()
            for member in f:
                self.assertEqual((member.uid, member.gid, member.mtime), (0, 0, 0))
                if member.isdir():
                    continue
                self.assertTrue(member.isfile())
                name = member.name.removeprefix(build.NAME + "/")
                names.add(name)
                mode = 0o755 if name in build.EXECUTABLES else 0o644
                self.assertEqual(member.mode, mode)
                expected = (build.manifest(self.files) if name == "SHA256SUMS"
                            else self.files[name])
                self.assertEqual(f.extractfile(member).read(), expected)
            self.assertEqual(names, build.PAYLOAD | {"SHA256SUMS"})

    def test_payload_must_be_complete_and_closed(self):
        for bad in ({"../bad": b"x"}, {"target/surprise": b"x"}, {"extra.bin": b"x"}):
            with self.assertRaisesRegex(ValueError, "payload"):
                build.seal(self.files | bad)
        self.files.pop("notices/crates.txt")
        with self.assertRaisesRegex(ValueError, "missing"):
            build.seal(self.files)

    def test_reject_empty_or_sensitive_member(self):
        for data in (b"", b"-----BEGIN " + b"PRIVATE KEY-----", b"/.aws/" + b"credentials"):
            with self.assertRaisesRegex(ValueError, "marker"):
                build.seal(self.files | {"BUILD.txt": data})

    def test_frozen_hash_requires_trusted_input_and_source_match(self):
        expected = build.sha(b"first")
        self.assertEqual(build.client_bytes(b"first", b"first", expected), b"first")
        self.assertEqual(build.client_bytes(b"first", None, None), b"first")
        for params in ((b"first", b"second", expected), (b"second", b"first", expected),
                       (b"first", b"first", None), (b"second", None, expected)):
            with self.assertRaises(ValueError):
                build.client_bytes(*params)


class Notices(unittest.TestCase):
    meta = b'[package]\nname="sample"\nversion="1.0"\nlicense="MIT AND Unicode-3.0"\n'

    def test_notice_bundle_keeps_full_text_only(self):
        data = entries([("Cargo.toml", self.meta), ("LICENSE-MIT", b"Full MIT text"),
                        ("LICENSE-UNICODE", b"Unicode terms"), ("src/lib.rs", b"not included")])
        label, body = build.license_bundle("sample", "1.0", build.sha(data), data)
        self.assertIn("MIT AND Unicode-3.0", label)
        self.assertIn("Full MIT text", body)
        self.assertIn("Unicode terms", body)
        self.assertNotIn("not included", body)

    def test_missing_unicode_notice_and_bad_digest_fail(self):
        data = entries([("Cargo.toml", self.meta), ("LICENSE-MIT", b"Full MIT text")])
        with self.assertRaisesRegex(ValueError, "Unicode"):
            build.license_bundle("sample", "1.0", build.sha(data), data)
        with self.assertRaisesRegex(ValueError, "checksum"):
            build.license_bundle("sample", "1.0", "0" * 64, data)

    def test_notice_conversion_keeps_links_and_preformatted_text(self):
        parser = build.PlainNotices()
        parser.feed('<p>See <a href="https://example.org/">terms</a></p>'
                    '<pre>Copyright A &amp; B\n  next line</pre>')
        parser.close()
        text = "".join(parser.parts)
        self.assertIn("terms (https://example.org/)", text)
        self.assertIn("Copyright A & B\n  next line", text)


if __name__ == "__main__":
    unittest.main()
