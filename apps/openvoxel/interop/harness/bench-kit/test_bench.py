"""Small synthetic verification cases. No external server or kit is required."""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch

import audit
import bench


class EndpointAndWire(unittest.TestCase):
    def test_numeric_pinned_endpoint_only(self):
        ready = {"kind": "local-peer-ready", "schema_version": 1, "synthetic": True,
                 "address": "127.0.0.1:65535", "release": "1.8.8", "protocol": 47,
                 "command": "inert text"}
        self.assertEqual(bench.ready_address(bench.canonical(ready), "1.8.8"), ready["address"])
        for addr in ("localhost:1", "127.0.0.1:0", "127.0.0.1:02", "127.0.0.1:65536",
                     "127.0.0.1:2 /text", "127.0.0.2:1", "[::1]:2", "0.0.0.0:40"):
            with self.assertRaises(bench.Invalid):
                bench.ready_address(bench.canonical({**ready, "address": addr}), "1.8.8")
        with self.assertRaises(bench.Invalid):
            bench.ready_address(bench.canonical(ready), "26.4")

    def test_duplicate_key_or_non_object_fails(self):
        for line in (b'{"key":1,"key":2}', b"true", b"[]", b"{}{}", b"\xff"):
            with self.assertRaises(bench.Invalid):
                bench.decode(line)

    def test_actual_terminal_fixture_and_timing_limits(self):
        row = {
            "compression": None, "configurations": 0, "decoded_bytes": 162, "dimension": 0,
            "disconnected": True, "entity": 71, "frames_in": 7, "frames_out": 7,
            "game_mode": 1, "hardcore": False, "joined": True, "joins": 1, "keepalives": 2,
            "kind": "join", "ok": True, "position": [9.5, 70.5, -14.25], "protocol": 47,
            "rotation": [26.0, -6.0], "simulation_distance": None, "teleports": 2,
            "view_distance": None, "session_us": 234,
        }
        line = bench.canonical(row) + b"\n"
        self.assertEqual(bench.verify_client(line, "1.8.8/json", 300), {"session_us": 234})
        for bad in ({"session_us": True}, {"session_us": 301}, {"session_us": 1.25},
                    {"session_us": -1}, {"rotation": [26.0, -5.0]}, {"decoded_bytes": 15},
                    {"joined": 1}, {"unexpected": "inert"}, {"teleports": 1}):
            with self.assertRaises(bench.Invalid):
                bench.verify_client(bench.canonical(row | bad) + b"\n", "1.8.8/json", 300)
        for text in (line + line, line[:-1], line + b"\n"):
            with self.assertRaises(bench.Invalid):
                bench.verify_client(text, "1.8.8/json", 300)

    def test_stream_sequence_and_monotonic_time_before_digest(self):
        order = ("join", "position", "keepalive", "position", "keepalive", "disconnect")
        rows = [dict(kind="join", ok=True, protocol=47, event=event, sequence=i + 1,
                     final=i == 5, session_us=100 + i) for i, event in enumerate(order)]
        for update, message in (({"final": True}, "event sequence"),
                                ({"session_us": 90}, "session clock"),
                                ({"sequence": 2}, "event sequence")):
            changed = rows.copy()
            changed[3] = changed[3] | update
            with self.assertRaisesRegex(bench.Invalid, message):
                bench.verify_client(b"".join(bench.canonical(r) + b"\n" for r in changed),
                                    "1.8.8/stream", 300)

    def test_peer_receipt_requires_exact_counts_and_types(self):
        session = {"protocol": 765, "release": "1.20.4", "position_reply": "teleport_id",
                   "peer_frames_sent": 14, "peer_frames_received": 14,
                   "verified_configuration_replies": 2, "verified_keepalive_replies": 3,
                   "verified_position_replies": 3}
        receipt = {"kind": "local-peer", "client_events_checked": False, "synthetic": True,
                   "ok": True, "schema_version": 1, "session": session}
        bench.verify_peer(bench.canonical(receipt), "1.20.4")
        for change in ({"verified_position_replies": 2}, {"peer_frames_sent": 15},
                       {"verified_keepalive_replies": 3.0}):
            with self.assertRaises(bench.Invalid):
                bench.verify_peer(bench.canonical(receipt | {"session": session | change}), "1.20.4")


class Measurement(unittest.TestCase):
    def test_nearest_rank_and_small_tail(self):
        self.assertEqual(bench.distribution(range(100, 0, -1)),
                         {"n": 100, "p50": 50, "p95": 95, "p99": 99, "max": 100})
        self.assertEqual(bench.distribution(range(1, 41))["p99"], 40)
        for bad in ([], [True], [1, -1]):
            with self.assertRaises(bench.Invalid):
                bench.distribution(bad)

    def test_balanced_orders_and_separate_phases(self):
        self.assertEqual({bench.order(i)[0] for i in range(7)}, set(bench.JOBS))

        def one_sample(_kit, job, memory, _deadline):
            if memory:
                return {"rss_kib": 2612}, None
            data = {"process_us": 101, "cpu_us": 70}
            if job != "help":
                data["session_us"] = 95
            if job.endswith("/stream"):
                data["first_join_us"] = 60
            return data, None

        selected = bench.PAIRS["Field kit 2"]
        with patch.object(bench, "check_binaries", return_value=selected), \
                patch.object(bench, "sample", one_sample):
            doc = bench.study(None, 10, 2, True)
            short = bench.study(None, 10, 2, False)
        self.assertEqual(doc["validated_by_phase"], {"first": 7, "warmup": 14, "direct": 70,
                                                     "rss_warmup": 14, "rss": 70})
        self.assertEqual(doc["executable_sha256"], selected)
        self.assertEqual(doc["verified_sessions"], 150)
        self.assertEqual(short["verified_sessions"], 78)
        self.assertEqual(doc["summary"]["26.4/stream"]["rss_kib"]["n"], 10)
        self.assertNotIn("rss_kib", short["summary"]["help"])
        self.assertNotIn("first_join_us", doc["summary"]["1.8.8/json"])
        with self.assertRaisesRegex(bench.Invalid, "incomplete"):
            bench.summarize(doc["rows"][:-1], 10, True)

    def test_fresh_process_timeout_reaps_child(self):
        with self.assertRaises(bench.Invalid):
            with bench.running([sys.executable, "-IB", "-c", "import time; time.sleep(5)"],
                               subprocess.DEVNULL, subprocess.DEVNULL) as proc:
                bench.reap(proc, time.monotonic() + 0.04)
        self.assertIsNotNone(proc.returncode)
        with self.assertRaises(ChildProcessError):
            os.waitpid(proc.pid, os.WNOHANG)

    def test_expired_budget_starts_no_process(self):
        with patch.object(bench, "running") as child:
            with self.assertRaises(bench.Invalid):
                bench.sample(Path("."), "help", False, time.monotonic() - 1)
            child.assert_not_called()


class FilesAndTrace(unittest.TestCase):
    def test_exact_executable_pairs_only(self):
        self.assertEqual(bench.PAIRS, audit.PAIRS)
        self.assertEqual(set(bench.PAIRS), {"Original", "Field kit 2", "Field kit 3", "Field kit 4"})
        with tempfile.TemporaryDirectory(prefix="kit pairs ") as d:
            root = Path(d)
            (root / "bin").mkdir()
            for name in ("voxel-link", "local_peer"):
                fake = root / "bin" / name
                fake.write_bytes(b"placeholder")
                fake.chmod(0o700)
            for a in bench.PAIRS.values():
                for b in bench.PAIRS.values():
                    pair = (a["voxel-link"], b["local_peer"])
                    with patch.object(bench, "digest", side_effect=pair), \
                            patch.object(bench, "running") as child:
                        if a == b:
                            self.assertEqual(bench.check_binaries(root), a)
                        else:
                            with self.assertRaisesRegex(bench.Invalid, "mismatched"):
                                bench.study(root, 1, 1, False)
                        child.assert_not_called()

    def test_postcheck_cannot_switch_to_another_approved_pair(self):
        with patch.object(bench, "check_binaries", side_effect=bench.PAIRS.values()), \
                patch.object(bench, "sample", return_value=({}, None)):
            with self.assertRaisesRegex(bench.Invalid, "pair changed"):
                bench.study(None, 1, 1, False, True)

    def test_unknown_executable_never_started(self):
        with tempfile.TemporaryDirectory(prefix="kit path ") as d:
            root = Path(d)
            (root / "bin").mkdir()
            fake = root / "bin/voxel-link"
            fake.write_bytes(b"untrusted")
            fake.chmod(0o700)
            with patch.object(bench, "running") as child:
                with self.assertRaisesRegex(bench.Invalid, "SHA-256"):
                    bench.study(root, 1, 1, False)
                child.assert_not_called()
            fake.unlink()
            fake.symlink_to(sys.executable)
            with self.assertRaisesRegex(bench.Invalid, "executable"):
                bench.check_binaries(root)

    def test_reports_private_exclusive_and_outside_kit(self):
        with tempfile.TemporaryDirectory(prefix="reports ") as d:
            root = Path(d).resolve()
            kit = root / "kit"
            kit.mkdir()
            report = bench.destination(root / "safe output.json", kit)
            bench.save(report, {"ok": True})
            self.assertEqual(report.stat().st_mode & 0o777, 0o600)
            with self.assertRaises(FileExistsError):
                bench.save(report, {})
            link = root / "outside"
            link.symlink_to(root / "unused")
            for bad in (report, link, kit / "new"):
                with self.assertRaises(bench.Invalid):
                    bench.destination(bad, kit)

    def test_network_audit_rejects_missing_or_added_calls(self):
        rows = []
        lines = []
        for n, job in enumerate(bench.JOBS):
            port = 40000 + n if n else None
            rows.append(dict(job=job, port=port, phase="rehearsal", cycle=1))
            if not n:
                continue
            a, b = n * 2, n * 2 + 1
            sock = "socket(AF_INET, SOCK_STREAM|SOCK_CLOEXEC, IPPROTO_IP) = 3"
            address = '{sa_family=AF_INET, sin_port=htons(%d), sin_addr=inet_addr("127.0.0.1")}, 16'
            lines.extend([f"{a} {sock}", f"{a} bind(3, {address % 0}) = 0",
                          f"{a} listen(3, 128) = 0", f"{b} {sock}",
                          f"{b} connect(3, {address % port}) = 0"])
        data = json.dumps({"kind": "kit-rehearsal", "schema": 1, "executable_sha256": bench.PAIRS["Original"],
                           "rows": rows, "validated_by_phase": {"rehearsal": 7},
                           "verified_sessions": 6}).encode()
        log = "\n".join(lines).encode()
        self.assertEqual(audit.audit(data, log)["verified_sessions"], 6)
        for name, pins in bench.PAIRS.items():
            plan = json.loads(data)
            plan["executable_sha256"] = pins
            self.assertEqual(audit.audit(bench.canonical(plan), log)["release"], name)
            for other in bench.PAIRS.values():
                if pins == other:
                    continue
                plan["executable_sha256"] = pins | {"local_peer": other["local_peer"]}
                with self.assertRaises(ValueError):
                    audit.audit(bench.canonical(plan), log)
        for bad in (log.split(b"\n", 1)[1], log + b"\n" + lines[0].encode(),
                    log.replace(b"127.0.0.1", b"127.0.0.2"), log.replace(b"40006", b"40123"),
                    log.replace(b"SOCK_STREAM", b"SOCK_DGRAM")):
            with self.assertRaises(ValueError):
                audit.audit(data, bad)


if __name__ == "__main__":
    unittest.main()
