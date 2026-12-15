"""Replay the kit 3 and 4 codecs under their respective offline Cargo profiles."""

import argparse
from hashlib import sha256
import json
import os
from pathlib import Path
import random
import struct
import subprocess
import tempfile
import zlib

from decoder import payload
from replay import check, field

HERE = Path(__file__).resolve().parent
PROJECT = "apps/openvoxel/interop"
LOCK = "8ddded13f28f09a9dc7c1d18b036e18bf2a6b6ffdc015cfb59ba731fe0a16030"
CORPUS = "45454f4fa3373f509128ba9be8a3968542c27bc1cc5421c5b389d2b43622262a"
TRANSCRIPT = (60093441, "8e8273e2ffc9b52af72fd6afa42fd059f2382bed5d0ba25bcc809f9337a621b8")
# Commit, Cargo.toml SHA-256, src/wire.rs SHA-256. No revision input.
BUILDS = (
    ("7f2dadac936a4524f34123bf202b783f76f1a5da",
     "a4697f135210cc289e7a83c1215628cfb83c62c31db3fb7827e60dfbf6584129",
     "5da758343a3444735d25c87199d832a9e8f592791b6dcfe3746c7234ce60a80b"),
    ("f188a2c597f96919a53987155a616c1e96ed74c0",
     "a9328bd009f382530c6cebf168fdda8dcbfc1e08598575cdbf7e08c4b56bb774",
     "6ca1d3925372e6bb92bce075de920c0fa6690b73a14b38a352f440f89ed39e37"),
)


def corpus():
    data = bytearray()
    for size, count, pattern in (
        (2048, 512, "flat"), (64, 512, "flat"), (65536, 32, "mixed"),
        (256, 512, "mixed"), (2048, 256, "mixed"), (65536, 32, "flat"),
        (2048, 128, "stored"), (256, 512, "flat"),
    ):
        for i in range(count):
            if pattern == "stored":
                header = b"\x3f" + field(b"Lab")
                body = header + random.Random(5588 + i).randbytes(size)[:size - len(header)]
            else:
                body = payload(size, i, pattern == "mixed")
            block = zlib.compress(body, 0 if pattern == "stored" else 1)
            check(len(body) == size and zlib.decompress(block) == body, "bad corpus item")
            data.extend(struct.pack("<II", size, len(block)))
            data.extend(block)
    check(sha256(data).hexdigest() == CORPUS, "corpus mismatch, check Python and zlib versions")
    return data


def source(revision, name, expected):
    data = subprocess.check_output(
        ["git", "show", f"{revision}:{PROJECT}/{name}"], cwd=HERE, timeout=30,
        env=dict(os.environ, GIT_NO_LAZY_FETCH="1"))
    check(sha256(data).hexdigest() == expected, f"unexpected {name} in {revision}")
    return data


def run(root, build, driver, inputs, stream):
    revision, manifest, codec = build
    path = root / revision
    src = path / "src/bin/codec-parity"
    src.mkdir(parents=True)
    (path / "Cargo.toml").write_bytes(source(revision, "Cargo.toml", manifest))
    (path / "Cargo.lock").write_bytes(source(revision, "Cargo.lock", LOCK))
    (src / "wire.rs").write_bytes(source(revision, "src/wire.rs", codec))
    (src / "main.rs").write_bytes(driver)
    subprocess.run(["cargo", "build", "--quiet", "--locked", "--offline", "--release",
                    "--target-dir", "target", "--bin", "codec-parity"],
                   cwd=path, timeout=240, check=True)
    subprocess.run(["target/release/codec-parity"], input=inputs, stdout=stream,
                   cwd=path, check=True, timeout=90)
    stream.seek(0)


def compare(a, b):
    size = 0
    digest = sha256()
    while True:
        left, right = a.read(65536), b.read(65536)
        check(left == right, f"different parity results in block at byte {size}")
        if not left:
            break
        digest.update(left)
        size += len(left)
    check(size > 0, "empty transcript")
    return size, digest.hexdigest()


def replay():
    inputs = corpus()
    driver = (HERE / "parity.rs").read_bytes()
    with tempfile.TemporaryDirectory(prefix="voxel-codecs-") as temp:
        with tempfile.TemporaryFile(dir=temp) as a, tempfile.TemporaryFile(dir=temp) as b:
            for build, stream in zip(BUILDS, (a, b), strict=True):
                run(Path(temp), build, driver, inputs, stream)
            size, digest = compare(a, b)
    check((size, digest) == TRANSCRIPT, "historical transcript mismatch")
    return {
        "ok": True, "revisions": [build[0] for build in BUILDS],
        "driverSHA256": sha256(driver).hexdigest(), "corpusSHA256": CORPUS,
        "transcriptBytes": size, "transcriptSHA256": digest,
        "zlib": zlib.ZLIB_RUNTIME_VERSION,
    }


if __name__ == "__main__":
    argparse.ArgumentParser(description=__doc__).parse_args()
    os.umask(0o077)
    print(json.dumps(replay(), sort_keys=True))
