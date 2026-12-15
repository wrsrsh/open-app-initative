"""Linux-only CPU comparison for two trusted local voxel-link builds."""
import argparse
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import random
import socket
import statistics
import struct
import subprocess
import sys
import time
import zlib

HOST = "127.0.0.1"
REFERENCE = "a3a4135dfab7c55c34ae00b89dfe1ccad585ccb6739e3e2ce9b2114d7f074671"
# (frames per block, timed repetitions, negotiated threshold)
CASES = {
    "time": (4096, 192, None), "mixed": (4096, 152, 256),
    "wide": (512, 48, None), "wrapped": (4096, 128, 256),
    "deflate": (512, 32, 256), "responses": (256, 64, 256),
}


def check(value, label):
    if not value:
        raise ValueError(label)


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def var(n):
    n &= 0xffffffff
    out = bytearray()
    while n > 127:
        out.append((n & 127) | 128)
        n >>= 7
    return bytes(out) + bytes([n])


def field(data):
    return var(len(data)) + data


def frame(body, threshold):
    if threshold is None:
        return field(body)
    if len(body) < threshold:
        return field(b"\0" + body)
    return field(var(len(body)) + zlib.compress(body, 1))


def bodies(name):
    for i in range(CASES[name][0]):
        if name == "responses" or (name == "mixed" and i % 257 == 0):
            body = b"\0" + var(-i - 9)
        elif name == "time" or (name == "mixed" and i % 4 != 1):
            body = b"\x03" + struct.pack(">qq", i, i * 5 - 11)
        else:
            width = {"mixed": 196, "wide": 4091, "wrapped": 59, "deflate": 2043}[name]
            body = b"\x3f" + field(b"Lab") + bytes([i & 255]) * width
        yield body


def fixture(name):
    count, repeats, threshold = CASES[name]
    block, replies = bytearray(), bytearray()
    decoded = echoes = 0
    for body in bodies(name):
        if body[0] == 0:
            replies.extend(frame(body, threshold))
            echoes += 1
        block.extend(frame(body, threshold))
        decoded += len(body)
    return bytes(block), bytes(replies), repeats, threshold, count, decoded, echoes


def scheduled_ns(pid):
    # Read only the child thread's charged runtime, after it has returned to
    # waiting for the next frame. Exclude peer CPU and time spent unscheduled.
    proc = Path("/proc") / str(pid)
    for _ in range(100):
        if (proc / "stat").read_text().rsplit(")", 1)[1].split()[0] == "S":
            check(len(list((proc / "task").iterdir())) == 1, "multiple client threads")
            return int((proc / "schedstat").read_text().split()[0])
        time.sleep(0.0002)
    raise ValueError("client did not reach read barrier")


@contextmanager
def connection(exe, cpu):
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as server:
        server.bind((HOST, 0))
        port = server.getsockname()[1]
        server.listen(1)
        server.settimeout(4)
        args = [str(exe), "join", f"{HOST}:{port}", "--protocol", "47", "--name",
                "LabVisitor", "--until", "disconnect", "--timeout-ms", "7000", "--json"]
        with subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                              stderr=subprocess.PIPE) as child:
            try:
                os.sched_setaffinity(child.pid, {cpu})
                sock, remote = server.accept()
                with sock, sock.makefile("rb") as reader:
                    check(remote[0] == HOST, "unexpected peer")
                    sock.settimeout(4)
                    sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)

                    def expect(raw):
                        check(reader.read(len(raw)) == raw, "reply mismatch")

                    expect(field(b"\0\x2f" + field(HOST.encode()) + struct.pack(">H", port) + b"\2"))
                    expect(field(b"\0" + field(b"LabVisitor")))
                    yield child, sock.sendall, expect
                    check(reader.read(1) == b"", "trailing reply bytes")
            finally:
                if child.poll() is None:
                    child.kill()
                    child.wait()


def resident_kib(pid):
    # Snapshot only this process, after the last reply, outside both timers.
    fields = {}
    for line in (Path("/proc") / str(pid) / "smaps_rollup").read_text().splitlines():
        if line.startswith(("Rss:", "Anonymous:")):
            field, value, unit = line.split()
            check(unit == "kB", "unexpected memory unit")
            fields[field[:-1]] = int(value)
    check(0 < fields["Anonymous"] <= fields["Rss"], "invalid resident snapshot")
    return {"rss_kib": fields["Rss"], "anonymous_kib": fields["Anonymous"]}


def exchange(exe, cpu, case, probes=()):
    block, answer, repeats, threshold, count, decoded, echoes = case
    login = b"\x02" + field(b"00000000-0000-4000-8000-000000000001") + field(b"LabVisitor")
    entry = b"\x01" + struct.pack(">iBBBB", 71, 1, 0, 1, 1) + field(b"default") + b"\0"
    pose = b"\x08" + struct.pack(">dddffB", 11.25, 71, -3.25, 24, -6, 0)
    warm, end = (b"\0" + var(n) for n in (-2147483648, 2147483647))
    done = b"\x40" + field(b'{"text":"Done"}')
    setup = [] if threshold is None else [b"\3" + var(threshold)]
    fixed = setup + [login, entry, pose, warm, end, done]
    with connection(exe, cpu) as (child, send, expect):
        if setup:
            send(field(setup[0]))
        send(b"".join(frame(b, threshold) for b in [login, entry, pose]))
        expect(frame(b"\x15" + field(b"en_US") + bytes([4, 0, 1, 0]), threshold))
        expect(frame(b"\x06" + pose[1:], threshold))
        send(block)
        expect(answer)
        send(frame(warm, threshold))
        expect(frame(warm, threshold))
        before = scheduled_ns(child.pid)
        t0 = time.monotonic_ns()
        for _ in range(repeats):
            send(block)
            if answer:
                expect(answer)
        send(frame(end, threshold))
        expect(frame(end, threshold))
        elapsed = time.monotonic_ns() - t0
        cpu_ns = scheduled_ns(child.pid) - before
        check(cpu_ns > 0, "invalid CPU counter")
        metrics = {"cpu_ns": cpu_ns, "elapsed_ns": elapsed}
        if probes:
            # No probes or memory accounting in the bulk CPU interval.
            samples = []
            for request, reply, _ in probes:
                start = time.monotonic_ns()
                send(request)
                expect(reply)
                samples.append(time.monotonic_ns() - start)
            metrics["probe_ns"] = samples
            metrics.update(resident_kib(child.pid))
        send(frame(done, threshold))
        check(child.wait(timeout=5) == 0 and not child.stderr.read(1), "client failure")
        receipt = json.loads(child.stdout.read(4096))
        check(not child.stdout.read(1), "excess client output")
    expected = {
        "ok": True, "kind": "join", "protocol": 47, "joined": True, "joins": 1, "entity": 71,
        "disconnected": True, "compression": threshold, "teleports": 1,
        "position": [11.25, 71.0, -3.25], "rotation": [24.0, -6.0],
        "dimension": 0, "configurations": 0, "game_mode": 1, "hardcore": False,
        "simulation_distance": None, "view_distance": None,
        "frames_in": len(fixed) + count * (repeats + 1) + 2 * len(probes),
        "frames_out": 6 + echoes * (repeats + 1) + len(probes),
        "keepalives": 2 + echoes * (repeats + 1) + len(probes),
        "decoded_bytes": (sum(map(len, fixed)) + decoded * (repeats + 1)
                          + sum(n for _, _, n in probes)),
    }
    duration = receipt.pop("session_us")
    check(type(duration) is int and duration > 0, "invalid client duration")
    check(json.dumps(receipt, sort_keys=True) == json.dumps(expected, sort_keys=True),
          "receipt mismatch")
    return metrics, receipt


def summarize(rows):
    changes = [1 - row["candidate"]["cpu_ns"] / row["baseline"]["cpu_ns"] for row in rows]
    generator = random.Random(303)
    boot = sorted(statistics.median(generator.choices(changes, k=len(changes))) for _ in range(5000))
    result = {"median_cpu_reduction": statistics.median(changes), "bootstrap_95": [boot[124], boot[4874]],
              "candidate_lower": sum(change > 0 for change in changes)}
    for key in ["baseline", "candidate"]:
        result[key] = {field: statistics.median(row[key][field] for row in rows)
                       for field in ["cpu_ns", "elapsed_ns"]}
    return result


def run_case(executables, pair_count, cpus, name, index, *, case=None, probes=()):
    if case is None:
        case = fixture(name)
    block, _, repeats, threshold, count, _, echoes = case
    rows = []
    expected = None
    for i in range(pair_count):
        cpu = cpus[1 + i % (len(cpus) - 1)]
        order = ["baseline", "candidate"]
        if (i // 2 + index) % 2:
            order.reverse()
        row = {"cpu": cpu, "order": order}
        for key in order:
            row[key], receipt = exchange(executables[key], cpu, case, probes)
            if expected is None:
                expected = receipt
            check(expected == receipt, "receipts differ after excluding time")
        rows.append(row)
    return {
        "warm_frames": count + 1, "blocks": repeats, "threshold": threshold,
        "block_sha256": hashlib.sha256(block).hexdigest(), "timed_frames": count * repeats + 1,
        "timed_echoes": echoes * repeats + 1, "summary": summarize(rows), "pairs": rows,
        "verified_receipt": {k: expected[k] for k in ["frames_in", "frames_out", "decoded_bytes"]},
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--baseline", type=Path, required=True)
    parser.add_argument("--baseline-sha256", default=REFERENCE)
    parser.add_argument("--candidate", type=Path, required=True)
    parser.add_argument("--candidate-sha256", required=True)
    parser.add_argument("--pairs", type=int, choices=range(4, 33, 4), default=24)
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()
    check(sys.platform.startswith("linux"), "Linux required")
    cpus = sorted(os.sched_getaffinity(0))[:3]
    check(len(cpus) == 3, "three allowed CPUs required")
    os.sched_setaffinity(0, {cpus[0]})
    executables = {key: getattr(args, key).resolve(strict=True) for key in ["baseline", "candidate"]}
    report = {"kind": "loopback-cpu-v1", "host": HOST, "protocol": 47, "cpus": cpus,
              "pairs_per_case": args.pairs, "harness": digest(Path(__file__)), "cases": {}}
    for key, path in executables.items():
        check(path.is_file() and os.access(path, os.X_OK), "invalid binary")
        report[key] = digest(path)
        check(report[key] == getattr(args, key + "_sha256"), key + " digest mismatch")
    fd = os.open(args.report, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "w") as fp:
        for index, name in enumerate(CASES):
            result = run_case(executables, args.pairs, cpus, name, index)
            report["cases"][name] = result
            print(name, json.dumps(result["summary"]), flush=True)
        report["ok"] = True
        json.dump(report, fp, indent=2)
        fp.write("\n")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        message = str(exc) if type(exc) is ValueError else type(exc).__name__
        sys.exit(f"Loopback comparison failed ({message}).")
