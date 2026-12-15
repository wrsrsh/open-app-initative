"""Regression checks for wire fixtures, redaction and audit failures."""

import json
from struct import unpack_from
import time
import unittest
from unittest.mock import patch

import audit
from greeting_cases import (COMPLETE, HOSTS, LABELS, Case, challenge, disconnect,
                            greeting, plan, text)
import peer


def line(obj):
    return (json.dumps(obj) + "\n").encode()


class ExpectedWire(unittest.TestCase):
    def test_selectors_are_fixed_and_unique(self):
        scenarios = list(plan())
        self.assertEqual(len(scenarios), 142)
        self.assertEqual(len({(c.selector, c.scenario) for c in scenarios}), 142)
        self.assertEqual(len(LABELS), 9)
        self.assertEqual(sum(map(len, LABELS.values())), 13)
        for number, labels in LABELS.items():
            for selector in (*labels, str(number)):
                rows = [c for c in scenarios if c.selector == selector and c.scenario in COMPLETE]
                self.assertEqual([(c.protocol, c.expected) for c in rows],
                                 [(number, "challenge"), (number, "disconnect")])

    def test_protocol_39_has_every_cut_and_deadline_for_each_selector(self):
        cases = list(plan("protocol-39"))
        self.assertEqual(len(cases), 81)
        self.assertEqual(len({(c.selector, c.scenario) for c in cases}), 81)
        self.assertEqual({c.protocol for c in cases}, {39})
        self.assertEqual({c.selector for c in cases}, {"1.3.1", "1.3.2", "39"})
        for selector in ("1.3.1", "1.3.2", "39"):
            rows = [c for c in cases if c.selector == selector]
            complete = {c.scenario: c.data for c in rows if c.expected in COMPLETE}
            self.assertEqual(complete, {
                "challenge": bytes.fromhex("fd 0001 0041 0001 58 0004 54374073"),
                "disconnect": bytes.fromhex("ff 0002 d83c df0a"),
                "dash-id": challenge("-"), "empty-id": challenge(""),
            })
            for kind in COMPLETE:
                data = complete[kind]
                cuts = [c for c in rows if c.scenario.startswith(f"prefix-{kind}-")]
                self.assertEqual([c.data for c in cuts], [data[:i] for i in range(len(data))])
                self.assertTrue(all(c.expected == "UnexpectedEof" for c in cuts))
            slow = [c for c in rows if c.expected == "TimedOut"]
            self.assertEqual([peer.fragments(c) for c in slow],
                             [(first, b"\x00", b"\x01", b"\x00") for first in (b"\xfd", b"\xff")])
        with self.assertRaises(ValueError):
            list(plan("unknown"))

    def test_unframed_numeric_ipv4_and_ipv6(self):
        v4 = "02 27 0001 0041 0009 0031 0032 0037 002e 0030 002e 0030 002e 0031 000063dd"
        v6 = "02 4e 0001 005f 0003 003a 003a 0031 0000ffff"
        self.assertEqual(greeting(39, "127.0.0.1", 25565, "A"), bytes.fromhex(v4))
        self.assertEqual(greeting(78, "::1", 65535, "_"), bytes.fromhex(v6))

    def test_cli_encloses_ipv6_only_in_address(self):
        case = next(c for c in plan() if c.name is None)
        self.assertIn("[::1]:40042", peer.command("client", "::1", 40042, case))
        self.assertNotIn("--name", peer.command("client", "::1", 40042, case))
        self.assertIn(text("LabVisitor"), greeting(47, "::1", 40042, None))
        for bad in ("localhost", "0.0.0.0", "::", "::ffff:127.0.0.1", "127.0.0.2"):
            with self.assertRaises(peer.Failure):
                peer.command("client", bad, 40042, case)
        with self.assertRaises(peer.Failure):
            peer.command("client", "::1", 0, case)

    def test_guard_precedes_socket_creation(self):
        with patch.object(peer.socket, "socket") as factory:
            with self.assertRaises(peer.Failure):
                peer.run_case("client", "0.0.0.0", next(plan()))
            factory.assert_not_called()

    def test_utf16_units_and_opaque_byte_lengths(self):
        self.assertEqual(disconnect("🌊"), bytes.fromhex("ff 0002 d83c df0a"))
        self.assertEqual(challenge("", b"\xff", b"T7@s"),
                         bytes.fromhex("fd 0000 0001 ff 0004 54374073"))
        maximum = next(c for c in plan() if c.scenario == "upper-bounds")
        self.assertEqual(unpack_from(">h", maximum.data, 43)[0], 4096)
        self.assertEqual(len(maximum.data), 4147)

    def test_all_replies_reassemble_and_all_cuts_exist(self):
        cases = list(plan())
        for case in cases:
            chunks = peer.fragments(case)
            self.assertEqual(b"".join(chunks), case.data or b"")
            self.assertTrue(all(chunks))
            if case.expected in COMPLETE:
                self.assertGreater(len(chunks), 1)
        for kind, data in (("challenge", challenge("A", b"X")), ("disconnect", disconnect("🌊"))):
            cuts = [c.data for c in cases if c.scenario.startswith("prefix-" + kind + "-")]
            self.assertEqual(cuts, [data[:i] for i in range(len(data))])


class FakeStream:
    def __init__(self, request, extra=b""):
        self.incoming = request + extra
        self.outgoing = bytearray()
        self.write_closed = False

    def recv(self, limit):
        chunk = self.incoming[:min(2, limit)]
        self.incoming = self.incoming[len(chunk):]
        return chunk

    def sendall(self, data):
        self.outgoing.extend(data)

    def shutdown(self, direction):
        self.write_closed = True

    def settimeout(self, seconds):
        if seconds <= 0:
            raise AssertionError("fixture exhausted its deadline")


class WireDiscipline(unittest.TestCase):
    def exchange(self, case, request=None, extra=b""):
        host = HOSTS[0]
        if request is None:
            request = greeting(case.protocol, host, 25565, case.name)
        sock = FakeStream(request, extra)
        with patch.object(peer.time, "sleep"):
            peer.exchange(sock, host, 25565, case, time.monotonic() + 1)
        return sock

    def test_no_half_close_on_complete_reply(self):
        for case in list(plan())[:2]:
            sock = self.exchange(case)
            self.assertFalse(sock.write_closed)
            self.assertEqual(sock.outgoing, case.data)
        cut = next(c for c in plan() if c.scenario == "cut-token")
        self.assertTrue(self.exchange(cut).write_closed)

    def test_extra_client_byte_fails_for_both_outcomes(self):
        for case in [*plan(), *plan("protocol-39")]:
            if case.expected not in COMPLETE:
                continue
            self.assertFalse(self.exchange(case).write_closed)
            with self.assertRaisesRegex(peer.Failure, "unexpected bytes"):
                self.exchange(case, extra=b"\x00")

    def test_partial_and_wrong_request_fail_before_reply(self):
        for request in (b"", b"\x02", b"\x02\x00", b"\xfe\x01"):
            with self.assertRaisesRegex(peer.Failure, "first request"):
                self.exchange(next(plan()), request)

    def test_quick_eof_cannot_pass_a_deadline(self):
        with self.assertRaisesRegex(peer.Failure, "budget"):
            self.exchange(next(c for c in plan() if c.expected == "TimedOut"))


class OutputChecks(unittest.TestCase):
    def setUp(self):
        self.success = next(plan())
        self.doc = {"ok": True, "kind": "legacy-greeting", "requested_protocol": 39,
                    "reply": "challenge", "login": False, "play": False,
                    "response_sent": False, "elapsed_us": 6123}

    def test_success_requires_strict_fields_and_types(self):
        self.assertEqual(peer.verify_output(self.success, 0, line(self.doc), b""), self.doc)
        for change in ({"reply": "disconnect"}, {"login": 0}, {"play": True},
                       {"response_sent": True}, {"elapsed_us": True}, {"elapsed_us": -1},
                       {"requested_protocol": 39.0}, {"elapsed_us": 1800001},
                       {"payload": "private"}, {"ok": 1}):
            with self.assertRaises(peer.Failure):
                peer.verify_output(self.success, 0, line(self.doc | change), b"")

    def test_duplicate_trailing_and_unbounded_output_fail(self):
        valid = line(self.doc)
        for raw in (b'{"ok":true,' + valid[1:], b"\xff\n", b"null\n", valid + valid,
                    b" " * 4096 + valid, valid[:-1], valid + b"x"):
            with self.assertRaises(peer.Failure):
                peer.verify_output(self.success, 0, raw, b"")
        with self.assertRaises(peer.Failure):
            peer.verify_output(self.success, 0, valid, b"unexpected")

    def test_only_fixed_error_diagnostics_survive(self):
        case = Case(47, "47", "status-id", "InvalidData", b"\xfe")
        doc = {"ok": False, "kind": "InvalidData", "error": "unexpected legacy greeting packet"}
        self.assertIsNone(peer.verify_output(case, 1, line(doc), b""))
        for change in ({"error": "private marker"}, {"reason": "private marker"},
                       {"kind": "UnexpectedEof"}, {"ok": 0}):
            with self.assertRaises(peer.Failure) as raised:
                peer.verify_output(case, 1, line(doc | change), b"")
            self.assertNotIn("private marker", str(raised.exception))


class AuditChecks(unittest.TestCase):
    TRACE = """10 socket(AF_INET, SOCK_STREAM|SOCK_CLOEXEC, IPPROTO_IP) = 3
10 bind(3, {sa_family=AF_INET, sin_port=htons(0), sin_addr=inet_addr("127.0.0.1")}, 16) = 0
10 listen(3, 1) = 0
11 socket(AF_INET, SOCK_STREAM|SOCK_CLOEXEC, IPPROTO_IP) = 4
11 connect(4, {sa_family=AF_INET, sin_port=htons(40407), sin_addr=inet_addr("127.0.0.1")}, 16) = 0
"""

    def check_trace(self, data):
        trace = audit.Trace(data)
        trace.endpoint(HOSTS[0])
        trace.endpoint(HOSTS[0], 40407)
        return trace.finish()

    def test_trace_rejects_other_endpoints_fds_and_extra_calls(self):
        self.assertEqual(self.check_trace(self.TRACE)["connect"], 1)
        for changed in (self.TRACE.replace("40407", "40408"), self.TRACE + self.TRACE,
                        self.TRACE.replace("127.0.0.1", "127.0.0.2"),
                        self.TRACE.replace("connect(4", "connect(3"),
                        self.TRACE.replace("11 connect", "10 connect"),
                        self.TRACE.replace("SOCK_STREAM", "SOCK_DGRAM")):
            with self.assertRaises(peer.Failure):
                self.check_trace(changed)

    def complete_row(self, case):
        return {"host": HOSTS[0], "selector": "1.3.1", "scenario": "challenge",
                "protocol": 39, "expected": "challenge", "ok": True, "port": 40407,
                "exit": 0, "elapsedUs": 12000,
                "wire": {"requestBytes": 44, "requestMatched": True, "replyBytes": len(case.data),
                         "writes": len(peer.fragments(case)), "clientEOF": True,
                         "extraClientByteObserved": False, "replyToCloseMs": 12}}

    def test_focus_requires_literal_false_flags_and_a_separate_plan(self):
        case = next(plan("protocol-39"))
        flags = {"login": False, "play": False, "response_sent": False}
        row = self.complete_row(case) | {"flags": flags}
        audit.verify_row(row, case, HOSTS[0], "protocol-39")
        with self.assertRaises(peer.Failure):
            audit.verify_row(row, case, HOSTS[0])
        for field in flags:
            for value in (True, 0, None):
                with self.assertRaises(peer.Failure):
                    audit.verify_row(row | {"flags": flags | {field: value}}, case, HOSTS[0],
                                     "protocol-39")

    def test_audit_rejects_missing_rows_or_unexpected_data(self):
        with self.assertRaises(peer.Failure):
            audit.verify({"tests": []}, "", "a" * 64)
        case = next(plan())
        row = self.complete_row(case)
        audit.verify_row(row, case, HOSTS[0])
        for change in ({"clientEOF": False}, {"extraClientByteObserved": 0},
                       {"packet": "private"}, {"writes": 1}, {"requestBytes": 45}):
            with self.assertRaises(peer.Failure):
                audit.verify_row(row | {"wire": row["wire"] | change}, case, HOSTS[0])


if __name__ == "__main__":
    unittest.main()
