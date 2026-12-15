"""Packaging invariants. These tests need no compiler, executable or socket."""

import io
import tarfile
import unittest
from unittest.mock import patch

import build
import check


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
        self.assertEqual(build.verified_bytes(b"first", b"first", expected), b"first")
        self.assertEqual(build.verified_bytes(b"first", None, None), b"first")
        for params in ((b"first", b"second", expected), (b"second", b"first", expected),
                       (b"first", b"first", None), (b"second", None, expected)):
            with self.assertRaises(ValueError):
                build.verified_bytes(*params)


class Revisions(unittest.TestCase):
    @staticmethod
    def hashes(release):
        client, peer = check.PAIRS[release]
        return {"bin/voxel-link": client, "bin/local_peer": peer,
                "bin/voxel-mod-plan": check.PLAN, "bin/column_interest": check.COLUMNS,
                "bin/release_sweep": check.SWEEP}

    def test_only_frozen_releases_can_omit_new_members(self):
        tracker = build.PAYLOAD - {"bin/release_sweep"}
        field = tracker - {"bin/column_interest"}
        self.assertIn("bin/release_sweep", build.EXECUTABLES)
        sources = build.inventory()
        for path in ("examples/release_sweep.rs", "tests/fixtures/entries.rs",
                     "examples/release_sweep/catalog.rs", "examples/release_sweep/framed.rs",
                     "examples/release_sweep/legacy.rs", "examples/release_sweep/tcp.rs"):
            self.assertIn(path, sources)
        self.assertIn("bin/column_interest", build.EXECUTABLES)
        self.assertIn("native-addon/examples/column_interest.rs", build.inventory())
        self.assertEqual(check.payload_for(check.ORIGINAL),
                         field - {"bin/voxel-mod-plan", "workshop.json"})
        self.assertEqual(check.payload_for(check.FIELD), field)
        self.assertEqual(check.payload_for(check.TRACKER), tracker)
        for digest in (check.RELEASE, "a" * 64):
            self.assertEqual(check.payload_for(digest), build.PAYLOAD)

    def test_pair_must_match_exact_release(self):
        for digest in check.PAIRS:
            valid = self.hashes(digest)
            check.require_pair(digest, valid, False)
            for key in ("bin/voxel-link", "bin/local_peer"):
                with self.assertRaisesRegex(ValueError, "pair"):
                    check.require_pair(digest, valid | {key: "f" * 64}, True)
        for digest in (check.FIELD, check.TRACKER, check.RELEASE):
            with self.assertRaisesRegex(ValueError, "planner"):
                check.require_pair(digest, self.hashes(digest)
                                   | {"bin/voxel-mod-plan": "a" * 64}, False)
        for bad in (None, "a" * 64):
            for version in (check.TRACKER, check.RELEASE):
                with self.assertRaisesRegex(ValueError, "column tracker"):
                    check.require_pair(version, self.hashes(version)
                                       | {"bin/column_interest": bad}, True)
            with self.assertRaisesRegex(ValueError, "release sweep"):
                check.require_pair(check.RELEASE, self.hashes(check.RELEASE)
                                   | {"bin/release_sweep": bad}, True)

    def test_official_or_local_build_cannot_mix_versions(self):
        unknown = "f" * 64
        for version in check.PAIRS:
            for other in check.PAIRS.keys() - {version}:
                wrong = self.hashes(version) | {"bin/local_peer": check.PAIRS[other][1]}
                for digest in (version, unknown):
                    with self.assertRaisesRegex(ValueError, "pair"):
                        check.require_pair(digest, wrong, True)
        for older in (check.ORIGINAL, check.FIELD, check.TRACKER):
            with self.assertRaisesRegex(ValueError, "pair"):
                check.require_pair(unknown, self.hashes(older), True)
        with self.assertRaisesRegex(ValueError, "unknown"):
            check.require_pair(unknown, self.hashes(check.FIELD), False)
        check.require_pair(unknown, self.hashes(check.RELEASE), True)
        check.require_pair(unknown, {"bin/voxel-link": "a" * 64, "bin/local_peer": "b" * 64}, True)

    def test_demo_requires_one_correct_column_summary_with_tracker(self):
        events = ("LINK p=47 event=join\n" + "LINK p=47 event=position\n" * 4
                  + "LINK p=47 event=disconnect final=true\n"
                  + "PASS   6 events observed, 2 position replies and 2 keepalives verified.\n")
        line = "Columns at radius 2   2 changes, 25 added, 25 removed. No terrain loaded.\n"
        with patch.object(check, "invoke") as run:
            run.return_value = events.encode()
            self.assertNotIn("columns", check.verify_demo(None, "1.8.8", None, False))
            for text in ("", line * 2, line.replace("25 removed", "24 removed")):
                run.return_value = (events + text).encode()
                with self.assertRaisesRegex(ValueError, "column summary"):
                    check.verify_demo(None, "1.8.8", None, True)
            run.return_value = (events + line).encode()
            self.assertEqual(check.verify_demo(None, "1.8.8", None, True)["columns"],
                             {"radius": 2, "changes": 2, "added": 25, "removed": 25})
            with self.assertRaisesRegex(ValueError, "unexpected column"):
                check.verify_demo(None, "1.8.8", None, False)

    def test_planner_rejects_a_dropped_or_promoted_input(self):
        summary = {"inputs": 5, "unsupported": 3, "undetermined": 1, "not_assessed": 1,
                   "missing_required": 2, "missing_optional": 1, "unknown_predicates": 1}
        values = ["unsupported"] * 3 + ["not_assessed", "undetermined"]
        plan = {"plan_version": 1, "source_report_version": 1, "summary": summary,
                "inputs": [{"compatibility": n} for n in values],
                "required_reference_cycles": [{"environment": "client", "inputs": [1, 2]}]}
        self.assertEqual(check.plan_summary(plan), summary)
        with self.assertRaisesRegex(ValueError, "outcomes"):
            check.plan_summary(plan | {"inputs": plan["inputs"][:-1]})
        plan["inputs"][0]["compatibility"] = "runnable"
        with self.assertRaisesRegex(ValueError, "outcomes"):
            check.plan_summary(plan)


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
