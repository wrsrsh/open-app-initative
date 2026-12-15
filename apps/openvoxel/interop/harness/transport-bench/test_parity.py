"""Reject altered sources and transcripts before claiming historical parity."""
from hashlib import sha256
from io import BytesIO
from unittest import TestCase
from unittest.mock import patch

import parity


class CodecParity(TestCase):
    def test_sources_need_the_reviewed_hash(self):
        with patch("parity.subprocess.check_output", return_value=b"checked") as read:
            expect = sha256(b"checked").hexdigest()
            self.assertEqual(parity.source("rev", "Cargo.lock", expect), b"checked")
            self.assertEqual(read.call_args.args[0],
                             ["git", "show", "rev:apps/openvoxel/interop/Cargo.lock"])
            read.return_value = b"changed"
            with self.assertRaisesRegex(ValueError, "unexpected Cargo.lock"):
                parity.source("rev", "Cargo.lock", expect)

    def test_different_generated_bytes_stop_before_build(self):
        with patch("parity.CORPUS", "0" * 64), patch("parity.run") as build:
            with self.assertRaisesRegex(ValueError, "corpus mismatch"):
                parity.replay()
            build.assert_not_called()

    def test_block_boundaries_and_truncation(self):
        data = bytes(range(256)) * 512
        pair = (len(data), sha256(data).hexdigest())
        self.assertEqual(parity.compare(BytesIO(data), BytesIO(data)), pair)
        for pos in (0, 65535, 65536, len(data) - 1):
            changed = bytearray(data)
            changed[pos] ^= 1
            with self.assertRaisesRegex(ValueError, "different parity results"):
                parity.compare(BytesIO(data), BytesIO(changed))
        for a, b in ((data, data[:-1]), (data[:-1], data), (data, data + b"x"), (b"", b"")):
            with self.assertRaises(ValueError):
                parity.compare(BytesIO(a), BytesIO(b))

    def test_two_identically_wrong_outputs_do_not_pass(self):
        def fake_build(_root, _build, _driver, _inputs, stream):
            stream.write(b"same but wrong")
            stream.seek(0)

        with patch("parity.run", side_effect=fake_build), patch("parity.corpus", return_value=b""):
            with self.assertRaisesRegex(ValueError, "historical transcript"):
                parity.replay()
