#!/usr/bin/env python3
"""Compare two trusted voxel-link release binaries on synthetic loopback traffic."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import resource
import socket
import statistics
import struct
import subprocess

HOST = "127.0.0.1"
MAX_BYTES = 8 << 20


def check(valid, message):
    if not valid:
        raise RuntimeError(message)


def varint(value):
    value &= 0xFFFFFFFF
    data = bytearray()
    while value >= 128:
        data.append(128 | (value & 127))
        value >>= 7
    return bytes(data) + bytes([value])


def string(value):
    data = value.encode()
    return varint(len(data)) + data


def frame(packet, payload):
    body = varint(packet) + payload
    return varint(len(body)) + body


def receive(reader):
    size = 0
    for shift in (0, 7, 14):
        prefix = reader.read(1)
        check(prefix, "truncated frame prefix")
        size |= (prefix[0] & 127) << shift
        if prefix[0] < 128:
            check(0 < size <= 4096, "unexpected reply size")
            data = reader.read(size)
            check(len(data) == size, "truncated reply")
            return data
    raise RuntimeError("oversized frame prefix")


def workload(rounds):
    packets = []
    for i in range(rounds):
        pos = struct.pack(">dddffB", i / 4, 70, -12.25, 27, -8, 0)
        token = varint((-1 if i % 2 else 1) * (0x201123 + i))
        packets.append((frame(8, pos) + frame(0, token), b"\x06" + pos, b"\0" + token))
    groups = [packets[i:i + 32] for i in range(0, rounds, 32)]
    return [(b"".join(p[0] for p in group), group) for group in groups]


def exchange(server, groups):
    port = server.getsockname()[1]
    conn, address = server.accept()
    with conn, conn.makefile("rb") as reader:
        check(address[0] == HOST, "unexpected peer")
        conn.settimeout(4)
        conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        profile = string("LabVisitor")
        hello = b"\0" + varint(47) + string(HOST) + struct.pack(">HB", port, 2)
        check(receive(reader) == hello, "handshake mismatch")
        check(receive(reader) == b"\0" + profile, "login mismatch")
        identity = string("00000000-0000-4000-8000-000000000001") + profile
        entry = struct.pack(">iBBBB", 71, 1, 0, 1, 1) + string("default") + b"\0"
        conn.sendall(frame(2, identity) + frame(1, entry))
        check(receive(reader) == b"\x15\x05en_US\x04\0\x01\0", "settings mismatch")
        for payload, group in groups:
            conn.sendall(payload)
            for _, position, echo in group:
                check(receive(reader) == position, "position reply mismatch")
                check(receive(reader) == echo, "keepalive reply mismatch")
        conn.sendall(frame(64, string('{"text":"Done"}')))
        check(not reader.read(1), "unexpected trailing data")


def validate(raw, mode, rounds):
    check(len(raw) < MAX_BYTES and raw.endswith(b"\n"), "invalid stdout size or ending")
    rows = [json.loads(line) for line in raw.splitlines()]
    last = rows[-1]
    check(last["joined"] and last["ok"] and last["disconnected"], "incomplete session")
    check(last["keepalives"] == last["teleports"] == rounds, "event count mismatch")
    check(last["frames_in"] == last["frames_out"] == 2 * rounds + 3, "frame count mismatch")
    check(last["position"] == [(rounds - 1) / 4, 70, -12.25], "final position mismatch")
    result = {"session_us": last["session_us"], "lines": len(rows)}
    if mode == "stream":
        events = ["join"] + ["position", "keepalive"] * rounds + ["disconnect"]
        check(len(rows) == len(events), "line count mismatch")
        for i, (item, event) in enumerate(zip(rows, events)):
            check(item["ok"] and item["event"] == event and item["sequence"] == i + 1,
                  "out-of-order progress")
            check(item["final"] == (i + 1 == len(rows)), "wrong final marker")
            check(item["teleports"] == min((i + 1) // 2, rounds)
                  and item["keepalives"] == min(i // 2, rounds), "bad counters")
        gaps = sorted(b["session_us"] - a["session_us"] for a, b in zip(rows, rows[1:]))
        check(gaps[0] >= 0, "event times went backwards")
        result["gap_p95_us"] = gaps[int(0.95 * len(gaps))]
    else:
        check(len(rows) == 1, "expected one final JSON record")
    normalized = re.sub(rb'"session_us":[0-9]+', b'"session_us":0', raw)
    return result, hashlib.sha256(normalized).hexdigest()


def child_cpu_us():
    usage = resource.getrusage(resource.RUSAGE_CHILDREN)
    return round((usage.ru_utime + usage.ru_stime) * 1_000_000)


def run(binary, mode, groups, args):
    with socket.socket() as server, os.fdopen(os.memfd_create("capture"), "w+b") as out:
        server.bind((HOST, 0))
        server.listen(1)
        server.settimeout(4)
        command = [binary, "join", "%s:%d" % server.getsockname(), "--protocol", "1.8.8",
                   "--until", "disconnect", "--timeout-ms", "3500", "--" + mode]
        initial = child_cpu_us()
        with subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=out,
                              preexec_fn=lambda: os.sched_setaffinity(0, {args.cpus[1]})) as child:
            try:
                exchange(server, groups)
                check(child.wait(timeout=2) == 0, "CLI failed")
            finally:
                if child.poll() is None:
                    child.kill()
        cpu = child_cpu_us() - initial
        out.seek(0)
        row, digest = validate(out.read(MAX_BYTES), mode, args.rounds)
        return dict(mode=mode, cpu_us=cpu, **row), digest


def summarize(rows, mode):
    data = [[row for row in rows if row["mode"] == mode and row["binary"] == name]
            for name in ("before", "after")]
    result = {}
    for metric in (["session_us", "cpu_us"] + (["gap_p95_us"] if mode == "stream" else [])):
        prior, current = [[row[metric] for row in group] for group in data]
        a, b = statistics.median(prior), statistics.median(current)
        result[metric] = {
            "before": a, "after": b,
            "change_pct": round((b / a - 1) * 100, 2) if a else None,
            "pairs_lower_after": sum(y < x for x, y in zip(prior, current)),
        }
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("--pairs", type=int, default=12)
    parser.add_argument("--rounds", type=int, default=1024)
    parser.add_argument("--cpus", nargs=2, type=int, metavar=("PEER", "CLIENT"))
    args = parser.parse_args()
    if not 2 <= args.pairs <= 32 or args.pairs % 2 or not 64 <= args.rounds <= 2048:
        parser.error("use an even 2–32 pairs and 64–2048 rounds")
    if not hasattr(os, "memfd_create") or not hasattr(os, "sched_getaffinity"):
        parser.error("Linux with memfd and CPU affinity support required")
    available = os.sched_getaffinity(0)
    args.cpus = args.cpus or sorted(available)[:2]
    if len(set(args.cpus)) != 2 or not set(args.cpus) <= available:
        parser.error("choose two distinct CPUs in the current affinity mask")
    binaries = {"before": args.before.resolve(strict=True), "after": args.after.resolve(strict=True)}
    os.sched_setaffinity(0, {args.cpus[0]})
    groups = workload(args.rounds)
    digests, rows = {}, []
    report = {"schema_version": 1, "synthetic": True, "protocol": 47, "pairs": args.pairs,
              "rounds": args.rounds, "cpus": args.cpus,
              "sha256": {key: hashlib.sha256(path.read_bytes()).hexdigest()
                         for key, path in binaries.items()}}
    for pair in range(-1, args.pairs):
        order = ["before", "after"] if pair % 2 == 0 else ["after", "before"]
        modes = ["json", "stream"] if pair % 4 in (0, 3) else ["stream", "json"]
        for key in order:
            for mode in modes:
                row, digest = run(binaries[key], mode, groups, args)
                check(digests.setdefault(mode, digest) == digest, "stdout changed beyond session_us")
                if pair >= 0:  # Exclude one warmup for each binary and mode.
                    rows.append(dict(binary=key, pair=pair, **row))
    report["normalized_output_sha256"] = digests
    report["samples"] = rows
    report["medians"] = {mode: summarize(rows, mode) for mode in ["json", "stream"]}
    print(json.dumps(report, indent=2, allow_nan=False))


if __name__ == "__main__":
    main()
