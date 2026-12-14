import json
import os
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

import audit
import peer


class PartialReads:
    """In-memory stream with a one-byte read ceiling."""

    def __init__(self, data):
        self.data = data
        self.sent = bytearray()

    def recv(self, size):
        part, self.data = self.data[:1], self.data[1:]
        return part

    def sendall(self, part):
        self.sent.extend(part)

    def shutdown(self, how):
        raise AssertionError("A refusing client must close first")


class LegacyChecks(unittest.TestCase):
    def test_labels(self):
        cases = list(peer.plan())
        self.assertEqual(len(cases), 69)
        self.assertEqual(len(set(cases)), len(cases))
        labels = {case: [token for _, token, name in cases if name == case]
                  for case in ("status", "login", "refuse")}
        self.assertEqual(labels["status"], (
            "1.0.0 1.1 1.2.1 1.2.2 1.2.3 1.2.4 1.2.5 1.3.1 1.3.2 1.4.2 "
            "1.4.4 1.4.5 1.4.6 1.4.7 1.5 1.5.1 1.5.2 1.6.1 1.6.2 1.6.4").split())
        self.assertEqual(labels["login"], labels["status"][:7])
        self.assertEqual(labels["refuse"], labels["login"])

    def test_status_bytes(self):
        self.assertEqual(peer.text("A🚲"), bytes.fromhex("0003 0041 d83d deb2"))
        self.assertEqual(peer.status_request(39, "127.0.0.1", 25565), b"\xfe")
        self.assertEqual(peer.status_request(47, "127.0.0.1", 25565), b"\xfe\x01")
        channel = bytes.fromhex("fe01fa 000b 004d0043007c00500069006e00670048006f00730074")
        self.assertEqual(peer.status_request(78, "127.0.0.1", 25565),
                         channel + bytes.fromhex("0019 4e 0009 003100320037002e0030002e0030002e0031 000063dd"))
        self.assertEqual(peer.status_request(73, "::1", 4660),
                         channel + bytes.fromhex("000d 49 0003 003a003a0031 00001234"))

    def test_login_lengths_and_endpoints(self):
        default = bytes.fromhex("0007 00640065006600610075006c0074")
        vectors = {
            22: bytes.fromhex("01 00000016 0001 0051") + bytes(16),
            23: bytes.fromhex("01 00000017 0001 0051") + bytes(18),
            28: bytes.fromhex("01 0000001c 0001 0051") + default + bytes(11),
            29: bytes.fromhex("01 0000001d 0001 0051") + default + bytes(11),
        }
        for n, vector in vectors.items():
            self.assertEqual(peer.login_request(n, "Q"), vector)
            self.assertEqual(len(vector), {22: 25, 23: 27, 28: 36, 29: 36}[n])
            self.assertEqual(len(peer.login_reply(n)[0]), {22: 23, 23: 33, 28: 34, 29: 34}[n])
        self.assertEqual(peer.handshake(22, "Q", "::1", 1234), b"\x02\x00\x01\x00Q")
        self.assertEqual(peer.handshake(28, "Q", "::1", 1234),
                         b"\x02\x00\x0c" + "Q;[::1]:1234".encode("utf-16-be"))
        self.assertEqual(peer.handshake(29, "Q", "127.0.0.1", 1234),
                         b"\x02\x00\x10" + "Q;127.0.0.1:1234".encode("utf-16-be"))

    def test_exact_negative_echo(self):
        data = bytes.fromhex("00 80000000")
        result = {}
        peer.Peer(PartialReads(data), result).expect("echo", data)
        self.assertEqual(result["wire"][0]["hex"], "0080000000")
        for wrong in (data[:-1], b"\x00" + bytes(4)):
            with self.assertRaises(ValueError):
                peer.Peer(PartialReads(wrong), {}).expect("echo", data)

    def test_unexpected_client_data_after_challenge(self):
        hello = b"\x02\x00\x01\x00Q"
        for trailing in (b"", b"\x01"):
            stream = PartialReads(hello + trailing)
            result = {}
            link = peer.Peer(stream, result)
            expected = peer.exchange(link, 22, "1.0.0", "refuse", "127.0.0.1", 1234, "Q")
            self.assertEqual(expected, "Unsupported")
            self.assertEqual(stream.sent, b"\x02" + peer.text("local-test-challenge"))
            if trailing:
                with self.assertRaises(ValueError):
                    link.eof(refusal=True)
            else:
                link.eof(refusal=True)
                self.assertTrue(result["clientEOF"])

    def test_json_types_and_failures(self):
        fields = {"kind": "legacy-login", "protocol": 22, "entity": 12, "keepalives": 1, "login": True}
        actual = dict(fields, ok=True, login_us=30)
        peer.validate(0, actual, fields)
        for invalid in (dict(actual, keepalives=True), dict(actual, login_us=0),
                        dict(actual, protocol=23), dict(actual, joined=True)):
            with self.assertRaises(ValueError):
                peer.validate(0, invalid, fields)
        with self.assertRaises(ValueError):
            peer.decode(b'{"ok":false,"ok":true}')
        with self.assertRaises(ValueError):
            peer.validate(0, actual, "Unsupported")
        with self.assertRaises(ValueError):
            peer.validate(1, {"ok": False, "kind": "Unsupported", "error": "unknown release"}, "Unsupported")

    def test_no_client_execution_for_wrong_hash(self):
        with patch.object(peer, "catalogue") as probe:
            with self.assertRaisesRegex(ValueError, "checksum mismatch"):
                peer.run(Path(sys.executable), "0" * 64)
            probe.assert_not_called()
        for host in ("localhost", "0.0.0.0", "::", "127.0.0.2"):
            with self.assertRaises(ValueError):
                peer.endpoint(host, 1234)

    def test_trace_family_check(self):
        ipv6 = '315 connect(3, {sa_family=AF_INET6, sin6_port=htons(1234), inet_pton(AF_INET6, "::1", &sin6_addr)}, 28)'
        self.assertEqual(list(audit.calls(ipv6)), [("connect", "::1", 1234)])
        for wrong in (ipv6.replace("::1", "::"), "socket(AF_INET, SOCK_DGRAM, 0)", "unexpected"):
            with self.assertRaises(ValueError):
                list(audit.calls(wrong))

    @unittest.skipUnless(os.environ.get("EARLY_RESULTS"), "Optional audit of a captured run")
    def test_recorded_audit(self):
        folder = Path(os.environ["EARLY_RESULTS"])
        report = json.loads((folder / "report.json").read_text())
        trace = (folder / "network.log").read_text()
        result = audit.verify(report, trace)
        self.assertEqual(result["refusals"], 19 * len(result["connectionsByHost"]))
        with self.assertRaises(ValueError):
            audit.verify(report, trace.replace("127.0.0.1", "0.0.0.0", 1))
        with self.assertRaises(ValueError):
            audit.verify(report, trace + "\nsocket(AF_INET, SOCK_STREAM, 0)\n")
        report["tests"][1]["wire"][-1]["hex"] = "0000000000"
        with self.assertRaises(ValueError):
            audit.verify(report, trace)


if __name__ == "__main__":
    unittest.main()
