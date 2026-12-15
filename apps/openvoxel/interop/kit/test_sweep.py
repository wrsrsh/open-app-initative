"""The sweep reviewer rejects altered results and wrong loopback connections."""
import json
import unittest
from unittest.mock import patch

import sweep


class SweepTests(unittest.TestCase):
    def test_receipt_has_exact_types_digest_and_roster(self):
        pin = "1" * 64
        example = [{"release": "1.4.2", "protocol": 47, "stage": "first_reply", "checks": 6}]
        valid = {
            "kind": "voxel-link-sweep", "ok": True, "synthetic": True, "schema_version": 1,
            "stages": {"play": 84, "offline_login": 7, "first_reply": 13},
            "releases": example, "names": 104, "checks": 792, "connections": 960,
            "hosts": ["127.0.0.1", "::1"], "early_echoes": 14, "play_entries": 336,
            "position_replies": 336, "play_echoes": 336, "authentication_stops": 208,
            "client_sha256": pin,
        }
        raw = json.dumps(valid, sort_keys=True, separators=(",", ":")).encode() + b"\n"
        with self.assertRaisesRegex(ValueError, "roster"):
            sweep.receipt(raw, pin)
        with patch.object(sweep, "ROSTER", sweep.sha(sweep.canonical(example))):
            self.assertEqual(sweep.receipt(raw, pin), example)
            for wrong in ["2" * 64, "Z" * 64, ""]:
                with self.assertRaises(ValueError):
                    sweep.receipt(raw, wrong)
            for row in (raw[:-1], raw + raw, raw.replace(b"true", b"1"),
                        raw.replace(b"336", b"335"), raw.replace(b"47", b"4"),
                        raw.replace(b'"ok":true', b'"ok":false,"ok":true')):
                with self.assertRaises(ValueError):
                    sweep.receipt(row, pin)

    def test_selector_summary_cannot_promote_an_early_reply(self):
        row = {"release": "1.4.2", "protocol": 47, "stage": "first_reply", "checks": 6}
        text = (b"Kit checksums match.\n"
                b"PASS   1.4.2 (protocol 47) reached first reply only in 6 checks on IPv4 and IPv6 loopback.\n"
                b"Matched 0 position replies, 0 Play echoes and 0 early echoes.\n"
                b"2 authentication stops, zero responses. All peers were synthetic.\n"
                b"Client SHA-256   " + b"9" * 64 + b"\n")
        sweep.verify_selection(text, row, "9" * 64)
        for bad in (text.replace(b"first reply only", b"Play entry"), text.replace(b"1.4.2", b"1.8.8"),
                    text.replace(b"0 early", b"2 early"), text.replace(b"zero", b"one"),
                    text[:-1], text + b"extra\n", text.replace(b"99", b"00")):
            with self.assertRaisesRegex(ValueError, "incorrect selector"):
                sweep.verify_selection(bad, row, "9" * 64)

    def test_individual_trace_cannot_substitute_for_a_full_run(self):
        rows = [{"stage": "first_reply", "checks": 6}]
        calls = "".join(self.trace(host, i * 3 + j + 2)
                        for i, host in enumerate(sweep.HOSTS) for j in range(3))
        self.assertEqual(sweep.audit_cases(calls, rows)["connect"], 6)
        with self.assertRaisesRegex(ValueError, "incomplete sweep"):
            sweep.audit(calls, rows)
        with self.assertRaisesRegex(ValueError, "wrong process count"):
            sweep.audit_cases(calls, [{"stage": "first_reply", "checks": 8}])
        with self.assertRaises(ValueError):
            sweep.audit_cases(calls, [{"stage": "play", "checks": 8}])

    @staticmethod
    def trace(host, pid=2):
        family = "AF_INET6" if host == "::1" else "AF_INET"
        address, size = sweep.address(host, 0)
        bound, _ = sweep.address(host, 49300)
        sock = f"socket({family}, SOCK_STREAM|SOCK_CLOEXEC, IPPROTO_IP) = "
        return (f"1 {sock}3\n1 bind(3, {address}, {size}) = 0\n1 listen(3, 128) = 0\n"
                f"1 getsockname(3, {bound}, [128 => {size}]) = 0\n"
                f"{pid} {sock}7\n{pid} connect(7, {bound}, {size}) = 0\n")

    def test_match_listener_and_both_connections_by_pid_fd_and_port(self):
        for host in sweep.HOSTS:
            calls = self.trace(host)
            extra = self.trace(host).split(" = 0\n", 3)[-1]
            trace = sweep.Trace(calls + extra)
            trace.case(host, True)
            self.assertEqual(trace.calls["connect"], 2)
            for invalid in (calls, calls + extra.replace("49300", "49301"),
                            calls + extra.replace("2 ", "3 "), calls + extra.replace("(7,", "(3,"),
                            (calls + extra).replace(host, "0.0.0.0"),
                            (calls + extra).replace("49300", "65536"),
                            (calls + extra).replace("1 bind", "3 bind"),
                            (calls + extra).replace("2 ", "1 ")):
                with self.assertRaises(ValueError):
                    sweep.Trace(invalid).case(host, True)

    def test_reject_same_child_for_new_case(self):
        calls = self.trace("::1")
        trace = sweep.Trace(calls * 2)
        trace.case("::1", False)
        with self.assertRaisesRegex(ValueError, "new client"):
            trace.case("::1", False)

    def test_reject_extra_or_missing_call(self):
        calls = self.trace("127.0.0.1")
        for data in (calls, calls.replace("listen(3, 128)", "listen(4, 128)")):
            with self.assertRaises(ValueError):
                sweep.audit(data, [{"stage": "play"}])
        with self.assertRaisesRegex(ValueError, "extra"):
            sweep.audit(calls, [])


if __name__ == "__main__":
    unittest.main()
