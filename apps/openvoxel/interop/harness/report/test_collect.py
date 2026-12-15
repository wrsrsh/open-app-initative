"""Run with python3 -B -m unittest discover -s apps/openvoxel/interop/harness/report."""

import json
import os
from pathlib import Path
from types import SimpleNamespace
import unittest

import collect


class SmallChecks(unittest.TestCase):
    def test_nearest_rank(self):
        x = collect.distribution(list(range(40, 0, -1)))
        self.assertEqual(x, dict(n=40, min=1, p50=20, p95=38, p99=40, max=40))

    def test_invalid_samples(self):
        for x in [list(range(39)), [False] * 40, [-1] * 40, [0.5] * 40]:
            with self.assertRaises(collect.Mismatch):
                collect.distribution(x)

    def test_duplicate_label(self):
        with self.assertRaises(collect.Mismatch):
            collect.expand({5: {"releases": ["1.7.6", "1.7.6"]}}, 1)

    def test_duplicate_number(self):
        with self.assertRaises(collect.Mismatch):
            collect.indexed([{"protocol": 47}] * 2, "protocol")

    def test_non_numeric_label(self):
        with self.assertRaises(collect.Mismatch):
            collect.expand({5: {"releases": ["1.7.6<script>"]}}, 1)


@unittest.skipUnless(os.getenv("VOXEL_REPORT_DIR"), "private raw evidence is optional")
class Replays(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        p = Path(os.environ["VOXEL_REPORT_DIR"])
        cls.dirs = SimpleNamespace(live=p / "interop-live-07", early=p / "interop-early-01",
                                   timing=p / "interop-performance-series-02")

    def read(self, path):
        return json.loads((self.dirs.live / path).read_bytes())

    def test_verified_snapshot_and_alias_counts(self):
        result = collect.build(self.dirs)
        labels = {r["stage"]: 0 for r in result["rows"]}
        for row in result["rows"]:
            labels[row["stage"]] += len(row["releases"])
        self.assertEqual(labels, dict(play=84, login=7, status=13))
        self.assertEqual(result["checks"], 953)
        self.assertEqual(len(result["rows"]), 66)
        self.assertEqual([r["releases"][0] for r in result["rows"] if r["id"] == 47],
                         ["1.4.2", "1.8"])
        self.assertEqual(len(result["sources"]), 8)
        text = json.dumps(result)
        for private in ('"port"', '"/home/', '"/Users/', "127.0.0.1", "Visitor", "::1"):
            self.assertNotIn(private, text)

    def test_echo_or_final_state_mismatch(self):
        row = self.read("peer.json")["protocols"][-1]
        cases = collect.indexed(row["tests"], "mode")
        cases["disconnect"]["client"]["disconnected"] = False
        with self.assertRaises(collect.Mismatch):
            collect.observe_peer(row)
        cases["disconnect"]["client"]["disconnected"] = True
        cases["keepalive"]["peer"]["echo"] = "not the nonce"
        with self.assertRaises(collect.Mismatch):
            collect.observe_peer(row)

    def test_transfer_without_confirmation(self):
        row = self.read("supplement.json")["protocols"][-1]
        collect.indexed(row["tests"], "mode")["keepalive"]["peer"]["coordinatesConfirmed"] = False
        with self.assertRaises(collect.Mismatch):
            collect.observe_peer(row)

    def test_changed_release_id_even_when_flagged_ok(self):
        data = self.read("aliases-final.json")
        labels = collect.expand(collect.indexed(data["codecs"], "protocol"), 84)
        next(x for x in data["cases"] if x["mode"] == "automatic")["observed"]["loginProtocol"] += 1
        with self.assertRaises(collect.Mismatch):
            collect.release_checks(data, labels)

    def test_legacy_login_cannot_be_counted_as_play(self):
        report = json.loads((self.dirs.early / "report.json").read_bytes())
        audit = json.loads((self.dirs.early / "audit.json").read_bytes())
        next(t for t in report["tests"] if t["case"] == "login")["cli"]["joined"] = True
        with self.assertRaises(collect.Mismatch):
            collect.legacy_rows(report["catalogue"], report, audit)

    def test_optimized_full_set(self):
        p = self.dirs.live.parent
        dirs = SimpleNamespace(live=p / "interop-live-08", early=p / "interop-early-02",
                               timing=p / "interop-performance-series-03",
                               secondary=p / "interop-secondary-02",
                               stream=p / "interop-optim-notebooks/records")
        data = collect.build(dirs)
        self.assertEqual(data["checks"], 971)
        self.assertEqual(len(data["sources"]), 12)
        self.assertEqual(data["go"], [776, 777, 778])
        self.assertEqual([s["pairs"] for s in data["stream"]], [28, 24])
        self.assertTrue(all(s["pairs"] == s["stream"]["session_us"][2] for s in data["stream"]))

    def test_first_reply_never_counts_as_login(self):
        p = self.dirs.live.parent
        dirs = SimpleNamespace(live=p / "interop-live-09", early=p / "interop-early-03",
                               timing=p / "interop-performance-series-04",
                               secondary=p / "interop-secondary-03",
                               greeting=p / "interop-greeting-makers/verified",
                               stream=p / "interop-stream-09")
        data = collect.build(dirs)
        self.assertEqual(data["checks"], 1255)
        self.assertEqual(len(data["sources"]), 14)
        self.assertEqual(data["greeting"]["exchanges"], 88)
        self.assertEqual(data["greeting"]["beforeConnect"], 22)
        selected = [r for r in data["rows"] if r.get("greeting")]
        self.assertEqual(sum(len(r["releases"]) for r in selected), 13)
        self.assertTrue(all(r["stage"] == "status" and r["peer"] == "legacy" for r in selected))
        self.assertEqual([r["id"] for r in selected], [39, 47, 49, 51, 60, 61, 73, 74, 78])
        for private in ('"port"', '"/home/', '"/Users/', "127.0.0.1", "Visitor", "::1"):
            self.assertNotIn(private, json.dumps(data))

    def test_greeting_requires_reproducible_receipts_and_all_selectors(self):
        import tempfile
        p = self.dirs.live.parent / "interop-greeting-makers/verified"
        report = json.loads((p / "report.json").read_bytes())
        audit = json.loads((p / "audit.json").read_bytes())
        legacy = self.read("versions.json")["legacy"]
        rows = [{"id": r["protocol"], "releases": r["releases"], "stage": "status"}
                for r in legacy if not r["offline_login"]]

        def check(folder=p, cases=report, receipts=audit, records=rows):
            with self.assertRaises(collect.Mismatch):
                collect.greetings(folder, cases, receipts, audit["reportSHA256"],
                                  audit["clientSHA256"], records)

        check(receipts={**audit, "clientSHA256": "0" * 64})
        check(receipts={**audit, "reportSHA256": "1" * 64})
        check(receipts={**audit, "noConnectCases": 0})
        check(records=[{**rows[0], "id": 32}, *rows[1:]])
        check(records=rows[1:])
        for change in ({"selector": "1.8"}, {"exit": 1}, {"ok": False}):
            bad = [{**report["tests"][0], **change}, *report["tests"][1:]]
            check(cases={**report, "tests": bad})
        first = report["tests"][0]
        wire = {**first["wire"], "extraClientByteObserved": True}
        check(cases={**report, "tests": [{**first, "wire": wire}, *report["tests"][1:]]})
        with tempfile.TemporaryDirectory() as folder:
            dest = Path(folder)
            (dest / "report.json").write_bytes((p / "report.json").read_bytes())
            (dest / "network.log").write_bytes((p / "network.log").read_bytes()[:-60])
            check(folder=dest)

    @unittest.skipUnless(os.getenv("VOXEL_PROTOCOL39_DIR"), "optional focused first replies")
    def test_focused_report_preserves_the_baseline_and_release_stages(self):
        p = self.dirs.live.parent
        dirs = SimpleNamespace(live=p / "interop-live-11", early=p / "interop-early-05",
                               timing=p / "interop-performance-series-06",
                               secondary=p / "interop-secondary-05", greeting=p / "interop-greeting-03",
                               stream=p / "interop-stream-11")
        baseline = collect.build(dirs)
        dirs.protocol_39 = Path(os.environ["VOXEL_PROTOCOL39_DIR"])
        result = collect.build(dirs)
        self.assertEqual(result["checks"], 1255)
        study = result.pop("protocol39")
        low, high = study.pop("closeMs")
        self.assertTrue(1400 <= low <= high <= 2450)
        self.assertEqual(study, dict(cases=162, selectors=["1.3.1", "1.3.2", "39"],
                                     challenges=18, disconnects=6, prefixes=126, timeouts=12,
                                     budgetMs=1800))
        for key in ("protocol39", "protocol39Audit"):
            self.assertRegex(result["sources"].pop(key), r"^[0-9a-f]{64}$")
        self.assertEqual(result, baseline)
        dirs.protocol_39 = dirs.greeting
        with self.assertRaises(collect.Mismatch):
            collect.build(dirs)
        dirs.greeting = None
        with self.assertRaisesRegex(collect.Mismatch, "requires the greeting baseline"):
            collect.build(dirs)

    @unittest.skipUnless(os.getenv("VOXEL_PROTOCOL39_DIR"), "optional focused first replies")
    def test_focused_replay_rejects_altered_flags_even_with_new_report_hash(self):
        from hashlib import sha256
        import tempfile

        p = Path(os.environ["VOXEL_PROTOCOL39_DIR"])
        report = json.loads((p / "report.json").read_bytes())
        audit = json.loads((p / "audit.json").read_bytes())
        client = audit["clientSHA256"]
        rows = [{"id": 39, "stage": "status", "greeting": True, "releases": ["1.3.1", "1.3.2"]}]
        with self.assertRaises(collect.Mismatch):
            collect.protocol39(p, report, audit, audit["reportSHA256"], "f" * 64, rows)
        with self.assertRaises(collect.Mismatch):
            collect.protocol39(p, report, audit, audit["reportSHA256"], client,
                               [dict(rows[0], stage="login")])
        with tempfile.TemporaryDirectory() as folder:
            dest = Path(folder)
            (dest / "network.log").write_bytes((p / "network.log").read_bytes())
            report["tests"][0]["flags"]["response_sent"] = 0
            raw = json.dumps(report).encode()
            (dest / "report.json").write_bytes(raw)
            digest = sha256(raw).hexdigest()
            audit["reportSHA256"] = digest
            with self.assertRaisesRegex(collect.Mismatch, "differs from audit"):
                collect.protocol39(dest, report, audit, digest, client, rows)

    def test_inconsistent_second_peer(self):
        p = self.dirs.live.parent / "interop-secondary-02"
        report = json.loads((p / "report.json").read_bytes())
        audit = json.loads((p / "audit.json").read_bytes())
        client = report["clientSHA256"]
        with self.assertRaises(collect.Mismatch):
            collect.secondary(report, audit, audit["reportSHA256"], "0" * 64)
        with self.assertRaises(collect.Mismatch):
            collect.secondary(report, audit, "1" * 64, client)
        report["tests"][-1]["playNonce"] = "-1"
        with self.assertRaises(collect.Mismatch):
            collect.secondary(report, audit, audit["reportSHA256"], client)

    def test_comparison_requires_both_variants_and_all_progress(self):
        p = self.dirs.live.parent / "interop-optim-notebooks/records/reproduction-2048.json"
        for error in ("line", "summary", "duplicate"):
            report = json.loads(p.read_bytes())
            if error == "line":
                next(s for s in report["samples"] if s["mode"] == "stream")["lines"] -= 1
            if error == "summary":
                report["medians"]["stream"]["session_us"]["before"] += 1
            if error == "duplicate":
                report["samples"][-1] = report["samples"][0]
            with self.assertRaises(collect.Mismatch):
                collect.stream_study(report, 2048, 24, report["sha256"]["after"])

    def test_duplicate_cycles_and_wrong_summary(self):
        data = json.loads((self.dirs.timing / "report.json").read_bytes())
        data["summary"]["help"]["wallUs"]["p50"] += 1
        with self.assertRaises(collect.Mismatch):
            collect.timing(data)
        data["summary"]["help"]["wallUs"]["p50"] -= 1
        data["protocols"].append(data["protocols"][0])
        with self.assertRaises(collect.Mismatch):
            collect.timing(data)


@unittest.skipUnless(os.getenv("VOXEL_EXTENDED_DIR"), "optional protocol 47 and release sweep")
class ExtendedReplays(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        p = Path(os.environ["VOXEL_EXTENDED_DIR"])
        cls.base = dict(live=p / "live", early=p / "early", timing=p / "timing",
                        secondary=p / "secondary", greeting=p / "greeting-baseline",
                        protocol_39=p / "greeting-protocol-39")
        cls.attachments = dict(protocol_47=p / "greeting-protocol-47", sweep=p / "sweep")

    def test_overlapping_checks_never_increase_the_matrix(self):
        original = collect.build(SimpleNamespace(**self.base))
        full = collect.build(SimpleNamespace(**self.base, **self.attachments))
        self.assertEqual(full["checks"], 1255)
        self.assertEqual(full.pop("protocol47"), dict(cases=154, connected=86, beforeConnect=72,
                                                    challenges=4, disconnects=4, play=24, auth=24))
        self.assertEqual(full.pop("sweep"), dict(cases=792, connections=960, stops=208,
                                                positions=336, playEchoes=336, earlyEchoes=14,
                                                perName=dict(status=6, login=6, play=8)))
        for field in ("sweep", "sweepAudit", "protocol47", "protocol47Audit"):
            self.assertRegex(full["sources"].pop(field), r"^[0-9a-f]{64}$")
        self.assertEqual(original, full)

    def test_mixed_or_incomplete_attachments(self):
        for name, other in (("protocol_47", "sweep"), ("sweep", "protocol_47")):
            with self.subTest(name=name):
                dirs = SimpleNamespace(**self.base, **self.attachments)
                setattr(dirs, name, self.attachments[other])
                with self.assertRaises(collect.Mismatch):
                    collect.build(dirs)
                dirs = SimpleNamespace(**self.base, **self.attachments)
                dirs.greeting = dirs.protocol_39 = None
                setattr(dirs, other, None)
                with self.assertRaises(collect.Mismatch):
                    collect.build(dirs)

    def test_rehashed_extra_socket_still_fails_review(self):
        import tempfile
        from hashlib import sha256

        for key, src in self.attachments.items():
            with self.subTest(key=key), tempfile.TemporaryDirectory() as tmp:
                folder = Path(tmp)
                report = (src / "report.json").read_bytes()
                trace = (src / "network.log").read_bytes()
                trace += trace.splitlines(keepends=True)[0]
                review = json.loads((src / "audit.json").read_bytes())
                review["traceSHA256"] = sha256(trace).hexdigest()
                (folder / "report.json").write_bytes(report)
                (folder / "network.log").write_bytes(trace)
                (folder / "audit.json").write_text(json.dumps(review))
                dirs = SimpleNamespace(**self.base, **{key: folder})
                with self.assertRaisesRegex(collect.Mismatch, "trace differs"):
                    collect.build(dirs)

    def test_id_47_must_keep_both_stages(self):
        initial = collect.build(SimpleNamespace(**self.base))
        rows = initial["rows"]
        for row in rows:
            if row["id"] == 47 and row["stage"] == "play":
                row["stage"] = "status"
        for key, reviewer in (("sweep", collect.sweep), ("protocol_47", collect.protocol47)):
            directory = self.attachments[key]
            report = json.loads((directory / "report.json").read_bytes())
            audit = json.loads((directory / "audit.json").read_bytes())
            with self.subTest(key=key), self.assertRaises(collect.Mismatch):
                reviewer(directory, report, audit, audit["reportSHA256"], initial["client"], rows)


@unittest.skipUnless(os.getenv("VOXEL_EXTENDED_DIR"), "optional dual-server evidence")
class ServerReplays(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        root = Path(os.environ["VOXEL_EXTENDED_DIR"])
        cls.quarry = root / "quarry"
        cls.node = root / "node-verified"
        cls.dirs = dict(live=root / "live", early=root / "early", timing=root / "timing")
        cls.basic = collect.build(SimpleNamespace(**cls.dirs))

    def test_servers_are_separate_and_match_the_modern_layouts(self):
        full = collect.build(SimpleNamespace(**self.dirs, servers=(self.quarry, self.node)))
        reports = full.pop("servers")
        self.assertEqual(reports["passed"], {"quarry": 48, "node": 147, "defaults": 6})
        self.assertEqual(reports["quarry"]["47"], "1.8.8")
        self.assertEqual(reports["quarry"]["108"], "1.9.1")
        self.assertEqual(reports["node"]["108"], ["1.9.1-pre2"])
        self.assertEqual(reports["node"]["763"], ["1.20", "1.20.1"])
        self.assertEqual(reports["node"]["5"], ["1.7"])
        self.assertEqual(reports["resolved"], {"1.7": "1.7.10"})
        self.assertEqual(reports["prerelease"], [108])
        self.assertEqual(reports["defaults"], [5, 775])
        self.assertEqual(set(reports["quarry"]) - set(reports["node"]), {"4", "485"})
        self.assertEqual(len(set(reports["quarry"]) & set(reports["node"])), 22)
        for prefix in ("library", "defaults", "quarry"):
            for suffix in ("", "Audit", "Trace"):
                self.assertRegex(full["sources"].pop(prefix + suffix), r"^[a-f0-9]{64}$")
        self.assertEqual(full, self.basic)

    def test_wrong_suite_and_wrong_binary(self):
        import tempfile

        for original, other in ((self.node, "defaults"), (self.quarry, "focus")):
            with self.subTest(original=original), tempfile.TemporaryDirectory() as tmp:
                dest = Path(tmp)
                paths = (dest, self.node) if original == self.quarry else (self.quarry, dest)
                for suffix in (".json", ".audit.json"):
                    (dest / ("all" + suffix)).write_bytes((original / (other + suffix)).read_bytes())
                with self.assertRaisesRegex(collect.Mismatch, "wrong .* suite"):
                    collect.build(SimpleNamespace(**self.dirs, servers=paths))
                for suffix in (".json", ".audit.json"):
                    (dest / ("all" + suffix)).write_bytes((original / ("all" + suffix)).read_bytes())
                path = dest / "all.audit.json"
                audit = json.loads(path.read_bytes())
                audit["client_sha256" if original == self.quarry else "clientSHA256"] = "0" * 64
                path.write_text(json.dumps(audit))
                with self.assertRaisesRegex(collect.Mismatch, "unrelated .* attachment"):
                    collect.build(SimpleNamespace(**self.dirs, servers=paths))

    def test_a_rehashed_trace_cannot_supply_a_missing_connection(self):
        from hashlib import sha256
        import tempfile

        cases = [(self.quarry, "all", ".trace", "trace_sha256"),
                 (self.node, "all", ".network.log", "traceSHA256"),
                 (self.node, "defaults", ".network.log", "traceSHA256")]
        for original, suite, ext, key in cases:
            with self.subTest(original=original, suite=suite), tempfile.TemporaryDirectory() as tmp:
                dest = Path(tmp)
                for prefix in (("all",) if original == self.quarry else ("all", "defaults")):
                    for suffix in (".json", ".audit.json", ext):
                        src = original / (prefix + suffix)
                        (dest / src.name).write_bytes(src.read_bytes())
                trace = dest / (suite + ext)
                lines = trace.read_bytes().splitlines(keepends=True)
                lines.pop(next(i for i, line in enumerate(lines) if b"connect(" in line))
                trace.write_bytes(b"".join(lines))
                path = dest / (suite + ".audit.json")
                audit = json.loads(path.read_bytes())
                audit[key] = sha256(trace.read_bytes()).hexdigest()
                path.write_text(json.dumps(audit))
                paths = (dest, self.node) if original == self.quarry else (self.quarry, dest)
                with self.assertRaisesRegex(collect.Mismatch, "trace differs"):
                    collect.build(SimpleNamespace(**self.dirs, servers=paths))

    def test_rejects_wrong_names_families_and_timer_coverage(self):
        quarry = json.loads((self.quarry / "all.json").read_bytes())
        node = json.loads((self.node / "all.json").read_bytes())
        defaults = json.loads((self.node / "defaults.json").read_bytes())
        checks = [(quarry, "ipv4_only", True), (quarry["rows"][0], "version", "1.4.2"),
                  (next(r for r in quarry["rows"] if r["wire"] == 47), "version", "1.8.9"),
                  (next(r for r in node["rows"] if r["protocol"] == 108), "canonical", "1.9.1"),
                  (node, "unavailable", [776, 777, 778]), (defaults["rows"][0], "protocol", 47),
                  (defaults["summary"], "passed", 5)]
        for target, key, value in checks:
            with self.subTest(key=key, value=value):
                old, target[key] = target[key], value
                with self.assertRaises(collect.Mismatch):
                    collect.server_matrix(quarry, node, defaults, self.basic["rows"])
                target[key] = old


if __name__ == "__main__":
    unittest.main()
