"""Dependency-free safeguards for the offline runner and report checker."""
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from checks import Failed, check_row, plan, verify
from run import inventory, safe_listener, unpack
from verify import verify as audit


class ServerChecks(unittest.TestCase):
    def test_release_plan_is_explicit(self):
        self.assertEqual(plan("focus", True),
                         [("127.0.0.1", 4), ("127.0.0.1", 108), ("127.0.0.1", 485)])
        self.assertEqual(len(set(plan("all", False))), 48)
        with self.assertRaisesRegex(Failed, "release-label"):
            check_row({"ok": True, "stopped": True, "wire": 4, "version": "1.7.10", "host": "::1"}, "::1", 4)
        with self.assertRaises(Failed):
            plan("anything", False)

    def test_audit_rejects_a_mismatched_or_malformed_client_hash(self):
        for actual, expected in (("a" * 64, "b" * 64), ("a" * 63, None), ("g" * 64, "g" * 64)):
            with self.assertRaisesRegex(Failed, "client-sha256"):
                audit({"client_sha256": actual}, "", expected)

    def test_only_ephemeral_loopback_listeners(self):
        for addr in [("127.0.0.1", 0), ("::1", 0), ("::1", 0, 0, 0)]:
            safe_listener("socket.bind", (None, addr))
        for addr in [("0.0.0.0", 0), ("::", 0, 0, 0), ("127.0.0.1", 123), ("::1", 0, 0, 1)]:
            with self.assertRaises(Failed):
                safe_listener("socket.bind", (None, addr))
        for op in ["socket.connect", "socket.sendto", "socket.sendmsg", "socket.getaddrinfo"]:
            with self.assertRaises(Failed):
                safe_listener(op, ("invalid.example", 0))

    def test_pins_fail_before_import(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            raw = root / "bundle"
            raw.write_bytes(b"not the reviewed archive")
            with self.assertRaisesRegex(Failed, "archive-sha256"):
                unpack(raw, root)
            before = inventory(root)
            raw.write_bytes(b"changed")
            self.assertNotEqual(inventory(root), before)
            (root / "symlink").symlink_to(raw)
            with self.assertRaisesRegex(Failed, "symlink"):
                inventory(root)

    def test_full_is_an_expected_native_rejection_only(self):
        log = {
            "role": "full", "exit": 1, "receipt": {"ok": False, "kind": "InvalidData"},
            "wire": 4, "closed": True, "endpoint": True, "final_state": "login",
            "received": ["handshake"], "sent": ["login_disconnect"],
            "roster_after_close": 1, "rejected_during_login": True,
        }
        verify(log, 4, "1.7.5", "full")
        for field, value in [("exit", 0), ("joined", True), ("roster_after_close", 0),
                             ("rejected_during_login", False), ("sent", []), ("received", ["login_start"])]:
            with self.assertRaises(Failed):
                verify({**log, field: value}, 4, "1.7.5", "full")

    def test_reconnect_requires_pose_echo_settings_and_counters(self):
        doc = {
            "ok": True, "kind": "join", "protocol": 485, "entity": 71, "joined": True, "joins": 1,
            "keepalives": 1, "teleports": 1, "disconnected": False, "dimension": -1,
            "game_mode": 1, "hardcore": False, "view_distance": 4, "compression": 8,
            "position": [11.25, 71, -3.25], "rotation": [24, -6],
            "frames_out": 5, "frames_in": 5, "decoded_bytes": 137,
        }
        log = {
            "role": "rejoin", "exit": 0, "receipt": doc, "roster_after_close": 0, "wire": 485,
            "sent": ["login_set_compression", "login_success", "join_game", "player_position_and_look", "keep_alive"],
            "received": ["handshake", "login_start", "client_settings", "teleport_confirm", "keep_alive"],
            "closed": True, "endpoint": True, "final_state": "play", "joined": True, "left": True,
            "settings": True, "poses": 1, "echo_widths": [8], "bytes": 137, "threshold": 8, "above_threshold": 4,
        }
        verify(log, 485, "1.14.2", "rejoin")
        for field, value in [("closed", False), ("settings", False), ("left", False), ("echo_widths", [4]),
                             ("above_threshold", 0), ("poses", 0), ("bytes", 136), ("threshold", -1)]:
            with self.assertRaises(Failed):
                verify({**log, field: value}, 485, "1.14.2", "rejoin")
        for field, value in [("frames_in", 4), ("keepalives", 0), ("disconnected", True), ("rotation", [24, 6])]:
            with self.assertRaises(Failed):
                verify({**log, "receipt": {**doc, field: value}}, 485, "1.14.2", "rejoin")
