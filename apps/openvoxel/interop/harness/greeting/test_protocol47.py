"""Wire vectors, strict process results and evidence integrity for protocol 47."""

from copy import deepcopy
import json
from pathlib import Path
import tempfile
import time
import unittest

import audit
from greeting_cases import HOSTS
from peer import Failure
import protocol47 as probe
import wire47 as w


class Stream:
    """One byte per read, including a clean EOF when the script runs out."""

    def __init__(self, incoming):
        self.incoming = incoming
        self.sent = b""

    def settimeout(self, timeout):
        if timeout <= 0:
            raise AssertionError("missing deadline")

    def recv(self, size):
        if size <= 0:
            raise AssertionError("invalid read")
        part, self.incoming = self.incoming[:1], self.incoming[1:]
        return part

    def sendall(self, data):
        self.sent += data


class PairedWire(unittest.TestCase):
    def test_plan_is_independent_of_the_client(self):
        cases = list(w.plan())
        self.assertEqual(len(cases), 77)
        self.assertEqual(len(set(cases)), len(cases))
        self.assertEqual(sum(len(c.phases()) for c in cases), 43)
        self.assertEqual(sum(not c.phases() for c in cases), 36)
        self.assertEqual({c.selector for c in cases if c.outcome == "play"},
                         {"47", "auto", "1.8", *(f"1.8.{i}" for i in range(1, 10))})
        self.assertEqual({c.selector for c in cases if c.outcome == "challenge"},
                         {"47", "1.4.2"})
        self.assertTrue(all(not c.phases() for c in cases if c.outcome.startswith("wrong-")))

    def test_independent_first_bytes_for_both_families(self):
        prefix = "022f000a004c0061006200560069007300690074006f0072"
        for host, legacy, modern in (
            ("127.0.0.1", "0009003100320037002e0030002e0030002e0031000063dd",
             "0f002f093132372e302e302e3163dd02"),
            ("::1", "0003003a003a0031000063dd", "09002f033a3a3163dd02"),
        ):
            self.assertEqual(w.initial("legacy-greeting", host, 25565), bytes.fromhex(prefix + legacy))
            self.assertEqual(w.initial("join", host, 25565), bytes.fromhex(modern))
            self.assertEqual(w.initial("status", host, 25565), bytes.fromhex(modern[:-2] + "01"))
            self.assertEqual(w.initial("legacy-status", host, 25565), b"\xfe\x01")
        self.assertEqual(w.initial("detect", "::1", 25565).hex(), "0d00ffffffff0f033a3a3163dd01")

    def test_masking_only_follows_exact_live_port_check(self):
        for host in HOSTS:
            for phase in ("legacy-greeting", "join", "status", "detect"):
                one, two = [w.initial(phase, host, port) for port in (1, 65535)]
                a = w.fingerprint(phase, host, 1, one)
                b = w.fingerprint(phase, host, 65535, two)
                self.assertNotEqual(a["sha256"], b["sha256"])
                self.assertEqual(a["withoutPortSHA256"], b["withoutPortSHA256"])
                with self.assertRaises(Failure):
                    w.fingerprint(phase, host, 1, two)
                for i in range(len(one)):
                    changed = one[:i] + bytes([one[i] ^ 1]) + one[i + 1:]
                    with self.assertRaises(Failure):
                        w.fingerprint(phase, host, 1, changed)
        for host, port in [("localhost", 1), ("192.0.2.1", 25565), ("::1", 0), ("::1", 65536)]:
            with self.assertRaises(Failure):
                w.initial("join", host, port)

    def test_authentication_stops_require_eof_and_complete_requests(self):
        for phase, outcome, suffix in (("legacy-greeting", "challenge", b""),
                                       ("legacy-greeting", "disconnect", b""),
                                       ("join", "auth", b"\x0c\x00\x0aLabVisitor")):
            incoming = w.initial(phase, "::1", 25565) + suffix
            args = (phase, outcome, "::1", 25565, time.monotonic() + 2)
            stream = Stream(incoming)
            self.assertTrue(w.exchange(stream, *args)["clientEOF"])
            self.assertTrue(stream.sent)
            for wrong in (incoming[:-1], incoming + b"\0", b"\x00" + incoming):
                with self.assertRaises(Failure):
                    w.exchange(Stream(wrong), *args)

    def test_play_requires_settings_position_echo_and_close(self):
        start = w.initial("join", "::1", 25565) + b"\x0c\x00\x0aLabVisitor"
        replies = [w.short(reply) for _, reply in w.PLAY if reply is not None]
        self.assertEqual([data[1] for data in replies], [0x15, 6, 0])
        ok = start + b"".join(replies)
        args = ("join", "play", "::1", 25565, time.monotonic() + 2)
        self.assertTrue(w.exchange(Stream(ok), *args)["clientEOF"])
        for i in range(len(start), len(ok)):
            with self.assertRaises(Failure):
                w.exchange(Stream(ok[:i] + bytes([ok[i] ^ 1]) + ok[i + 1:]), *args)

    def test_no_extra_or_ill_typed_output(self):
        case = w.Case("legacy-greeting", "47", "challenge")
        clock, good = w.expected_output(case)
        def raw(obj):
            return (json.dumps(obj) + "\n").encode()

        line = raw(dict(good, elapsed_us=1))
        self.assertEqual(clock, "elapsed_us")
        self.assertEqual(w.verify_output(case, 0, line, b""), good)
        for key in ("login", "play", "response_sent"):
            for bad in (0, True, None):
                with self.assertRaises(Failure):
                    w.verify_output(case, 0, raw(dict(good, elapsed_us=1, **{key: bad})), b"")
        for data in (line + line, line[:-1], line.replace(b"{", b'{"ok":true,', 1),
                     raw(dict(good, elapsed_us=True)), raw(dict(good, elapsed_us=1, secret="x"))):
            with self.assertRaises(Failure):
                w.verify_output(case, 0, data, b"")
        for code, error in ((0, b"leak"), (1, b"")):
            with self.assertRaises(Failure):
                w.verify_output(case, code, line, error)


def sample():
    rows, trace = [], []
    for host in HOSTS:
        family = "AF_INET6" if host == "::1" else "AF_INET"
        create = f"socket({family}, SOCK_STREAM|SOCK_CLOEXEC, IPPROTO_IP) = 3"
        for case in w.plan():
            port = 20000 + len(rows)
            trace.extend([f"1 {create}", f"1 bind(3, {audit.address(host, 0)}) = 0",
                          "1 listen(3, 1) = 0"])
            wire = []
            for phase in case.phases():
                trace.extend([f"2 {create}", f"2 connect(3, {audit.address(host, port)}) = 0"])
                data = w.fingerprint(phase, host, port, w.initial(phase, host, port))
                wire.append(dict(data, clientEOF=True))
            result = w.expected_output(case)[1]
            rows.append(dict(host=host, operation=case.operation, selector=case.selector,
                             outcome=case.outcome, port=port, ok=True, result=result,
                             wire=wire, exit=int(not result["ok"])))
    return probe.report(rows, "a" * 64), "\n".join(trace)


class Evidence(unittest.TestCase):
    def test_exact_report_and_trace(self):
        data, trace = sample()
        pin = data["clientSHA256"]
        result = probe.verify(data, trace, pin)
        self.assertEqual(result["verifiedCases"], 154)
        self.assertEqual(result["connectionsByHost"], {"127.0.0.1": 43, "::1": 43})
        self.assertEqual(result["noConnectCases"], 72)
        for path, bad in (
            (["passed"], 153), (["tests", 0, "port"], True),
            (["tests", 1, "selector"], "1.4.2"), (["tests", 1, "result", "login"], 0),
            (["tests", 1, "wire", 0, "clientEOF"], 1),
            (["tests", 1, "wire", 0, "sha256"], "0" * 64),
            (["tests", 1, "wire", 0, "withoutPortSHA256"], "1" * 64),
            (["tests", 3, "wire"], data["tests"][0]["wire"]),
            (["tests", 9, "result", "keepalives"], 0), (["tests", 10, "exit"], 0),
            (["extra"], "private"), (["tests"], data["tests"][:-1]),
        ):
            root = deepcopy(data)
            parent = root
            for key in path[:-1]:
                parent = parent[key]
            parent[path[-1]] = bad
            with self.assertRaises(Failure):
                probe.verify(root, trace, pin)
        for bad in (trace + "\nextra", trace.replace("::1", "::2", 1),
                    trace.replace("20000", "22222", 1), trace.split("\n", 1)[1]):
            with self.assertRaises(Failure):
                probe.verify(data, bad, pin)
        with self.assertRaises(Failure):
            probe.verify(data, trace, "b" * 64)

    def test_no_clobber_or_unpinned_execution(self):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root) / "report"
            path.write_text("untouched")
            with self.assertRaisesRegex(Failure, "already exists"):
                probe.run(Path(__file__), "0" * 64, path)
            self.assertEqual(path.read_text(), "untouched")
            with self.assertRaises(Failure):
                probe.run(Path(__file__), "bad", Path(root) / "other")
            self.assertFalse((Path(root) / "other").exists())


if __name__ == "__main__":
    unittest.main()
