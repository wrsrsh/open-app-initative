#!/usr/bin/env python3
"""Measure the sealed Linux kit locally with only its two verified Rust programs."""

import argparse
from collections import Counter
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import re
import resource
import select
import signal
import subprocess
import sys
import time


PAIRS = {
    "Original": {
        "voxel-link": "a3a4135dfab7c55c34ae00b89dfe1ccad585ccb6739e3e2ce9b2114d7f074671",
        "local_peer": "0ca3f5b756fc21b8e830dad2ac982786901716027c476f4fa69fdeab223ba3da",
    },
    "Field kit 2": {
        "voxel-link": "8f684c8342a0951184ae8a6004ab166fddaf39cc91df696c8516476e281fbf68",
        "local_peer": "c5ef985e1b1b30f748f23978bad37ae3bc17f5005d101d868a394e330629c19b",
    },
    "Field kit 3": {
        "voxel-link": "c4f043824f26d0ebf4589b49acba6641d59f568c6641018217019380281d0ca7",
        "local_peer": "5300c035359cfa63d006f3d7f91470f9e92f1dd022575773bb886cee85552f9d",
    },
    "Field kit 4": {
        "voxel-link": "ccd01e76044ad128e9722e907238f0320771e5452a1c8df3e4a5b2150dc81fa8",
        "local_peer": "b4c78553a3387f80336a682439c22b95f0e9d8b2b8ca9be74539e56794d670fe",
    },
}
HELP_DIGEST = "4be043a801c1ba637388ba4dfcdf535bc6af8618aba40d36bf8ce691c55e180c"
# Protocol, frames in and out at the client, response style, decoded bytes.
RELEASES = {
    "1.8.8": (47, 7, 7, "position_look", 162),
    "1.20.4": (765, 14, 14, "teleport_id", 287),
    "26.4": (778, 14, 16, "teleport_id_and_pose", 355),
}
# SHA-256 of each checked kit fixture as a canonical JSON array of records.
# The only value removed before hashing is the variable session clock.
FIXTURES = {
    "1.8.8/json": "694aa825f13c98a498b2bd68bf838bfd19c70552602e6ef5b79f924c4ebdce34",
    "1.8.8/stream": "8d695a3d563e21040412df442897a969a843d5317aa097712fa4c406d44648b2",
    "1.20.4/json": "365ad0b950769f5bef59b437cc346dc0dcb20bc4fcf132cd41fa1eb186572949",
    "1.20.4/stream": "65aa68271c944a068de908c55b12e799b5bcd48b1e2d61a2e90094a6df1794da",
    "26.4/json": "4e67cfdcb007b90ef3069c887dab28cc1cb43f14880da3d90281f2c2090b25b1",
    "26.4/stream": "6e10ae1d55d843652e346260f1af110ec0d9155296126a1eb6f7b1132103616b",
}
JOBS = ("help", *FIXTURES)
TIME = "/usr/bin/time"
CLI_TIMEOUT_MS = 2800
PEER_BUDGET = 6.0
STUDY_BUDGET = 240.0
CANCELLED = False


class Invalid(Exception):
    """Diagnostics never include raw responses or executable output."""


def require(value, message):
    if not value:
        raise Invalid(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def check_binaries(kit):
    directory = kit / "bin"
    require(directory.is_dir() and not directory.is_symlink(), "expected the extracted kit root")
    pair = {}
    for name in ("voxel-link", "local_peer"):
        path = directory / name
        require(not path.is_symlink() and path.is_file() and os.access(path, os.X_OK)
                and path.stat().st_size <= 4_000_000, "invalid kit executable")
        pair[name] = digest(path.read_bytes())
        require(any(pair[name] == approved[name] for approved in PAIRS.values()),
                "SHA-256 mismatch for " + name)
    require(pair in PAIRS.values(), "mismatched client and peer releases")
    return pair


def canonical(obj):
    return json.dumps(obj, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()


def unique(fields):
    doc = dict(fields)
    require(len(doc) == len(fields), "duplicate JSON field")
    return doc


def decode(line):
    try:
        value = json.loads(line.decode("utf-8"), object_pairs_hook=unique)
    except (ValueError, RecursionError):
        raise Invalid("invalid response JSON") from None
    require(type(value) is dict, "expected JSON object")
    return value


def ready_address(line, label):
    doc = decode(line)
    address = doc.get("address")
    require(type(address) is str and re.fullmatch(r"127\.0\.0\.1:[1-9][0-9]{0,4}", address)
            and int(address.split(":")[1]) <= 65535, "invalid local peer endpoint")
    require(doc.get("kind") == "local-peer-ready" and doc.get("synthetic") is True
            and doc.get("release") == label and doc.get("protocol") == RELEASES[label][0]
            and doc.get("schema_version") == 1, "wrong peer release or readiness")
    return address  # Never execute a command string from the peer.


def verify_peer(data, label):
    protocol, incoming, outgoing, style, _ = RELEASES[label]
    repeats = 2 if protocol == 47 else 3
    expected = {
        "ok": True, "kind": "local-peer", "schema_version": 1, "synthetic": True,
        "client_events_checked": False,
        "session": {
            "release": label, "protocol": protocol, "position_reply": style,
            "peer_frames_sent": incoming, "peer_frames_received": outgoing,
            "verified_keepalive_replies": repeats, "verified_position_replies": repeats,
            "verified_configuration_replies": 0 if protocol == 47 else 2,
        },
    }
    require(canonical(decode(data)) == canonical(expected), "missing exact peer confirmation")


def verify_client(data, job, wall_us):
    if job == "help":
        require(digest(data) == HELP_DIGEST, "wrong process control output")
        return {}
    label, mode = job.split("/")
    protocol, incoming, outgoing, _, decoded = RELEASES[label]
    order = ["join", "position", "keepalive", "position", "keepalive"]
    if protocol != 47:
        order.extend(["configuration", "join", "position", "keepalive"])
    order.append("disconnect")
    require(data.endswith(b"\n"), "incomplete output")
    rows = [decode(line) for line in data[:-1].split(b"\n")]
    require(len(rows) == (len(order) if mode == "stream" else 1), "wrong number of records")
    times = []
    for i, row in enumerate(rows):
        micros = row.pop("session_us", None)
        require(type(micros) is int and 0 <= micros <= min(wall_us, CLI_TIMEOUT_MS * 1000)
                and (not times or times[-1] <= micros), "invalid session clock")
        times.append(micros)
        require(row.get("ok") is True and row.get("kind") == "join"
                and row.get("protocol") == protocol, "incorrect session identity")
        if mode == "stream":
            require(row.get("event") == order[i] and row.get("sequence") == i + 1
                    and row.get("final") is (i == len(order) - 1), "bad event sequence")
    last = rows[-1]
    require(last.get("disconnected") is True and last.get("joined") is True
            and last.get("frames_in") == incoming and last.get("frames_out") == outgoing
            and last.get("decoded_bytes") == decoded, "wrong final session state")
    require(digest(canonical(rows)) == FIXTURES[job], "unexpected snapshot contents")
    result = {"session_us": times[-1]}
    if mode == "stream":
        result["first_join_us"] = times[0]
    return result


def remaining(stop):
    require(not CANCELLED, "interrupted")
    left = stop - time.monotonic()
    require(left > 0, "deadline expired")
    return left


def readable(fd, stop):
    poller = select.poll()
    poller.register(fd, select.POLLIN)
    require(poller.poll(int(remaining(stop) * 1000) + 1), "child timed out")
    remaining(stop)


def peer_line(pipe, stop):
    line = bytearray()
    while b"\n" not in line:
        readable(pipe.fileno(), stop)
        part = os.read(pipe.fileno(), 2049)
        require(part and len(line) + len(part) <= 2048, "missing or oversized peer record")
        line.extend(part)
    require(line.count(b"\n") == 1 and line[-1] == 10, "extra peer output")
    return line


@contextmanager
def running(args, stdout, stderr):
    # Give each trusted process a private group so a deadline also stops a
    # GNU time descendant. The parent waits for its own direct children.
    proc = subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=stdout, stderr=stderr,
                            env={"LC_ALL": "C", "PATH": "/usr/bin:/bin"},
                            start_new_session=True, bufsize=0)
    try:
        yield proc
    finally:
        if proc.returncode is None:
            try:
                os.killpg(proc.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            proc.wait()
        if proc.stdout:
            proc.stdout.close()
        if proc.stderr:
            proc.stderr.close()


def reap(proc, stop):
    # A pidfd avoids the latency of a sleep/poll wait loop for short commands.
    fd = os.pidfd_open(proc.pid)
    try:
        readable(fd, stop)
        require(proc.wait() == 0, "child returned failure")
    finally:
        os.close(fd)


def memory_file():
    return os.fdopen(os.memfd_create("kit-benchmark"), "w+b")


def contents(file, limit):
    require(os.fstat(file.fileno()).st_size <= limit, "oversized process output")
    return os.pread(file.fileno(), limit, 0)


def cpu_time():
    usage = resource.getrusage(resource.RUSAGE_CHILDREN)
    return usage.ru_utime + usage.ru_stime


def measure(args, job, memory, stop):
    if memory:
        args = [TIME, "-f", "%M", "--", *args]
    with memory_file() as out, memory_file() as err:
        cpu = cpu_time()
        before = time.perf_counter_ns()
        with running(args, out, err) as child:
            reap(child, stop)
            wall = (time.perf_counter_ns() - before + 999) // 1000
            cpu = round((cpu_time() - cpu) * 1_000_000)
        metrics = verify_client(contents(out, 16_384), job, wall)
        diag = contents(err, 256)
        if memory:
            require(re.fullmatch(rb"[1-9][0-9]{0,8}\n", diag), "invalid GNU time RSS")
            return {"rss_kib": int(diag)}
        require(not diag, "unexpected client diagnostics")
        return {"process_us": wall, "cpu_us": cpu, **metrics}


def sample(kit, job, memory, deadline):
    stop = min(deadline, time.monotonic() + PEER_BUDGET)
    remaining(stop)
    client = kit / "bin/voxel-link"
    if job == "help":
        return measure([client, "--help"], job, memory, stop), None
    label, mode = job.split("/")
    command = [kit / "bin/local_peer", "--listen", label]
    with memory_file() as err, running(command, subprocess.PIPE, err) as peer:
        address = ready_address(peer_line(peer.stdout, stop), label)
        args = [client, "join", address, "--protocol", label, "--until", "disconnect",
                "--" + mode, "--timeout-ms", str(CLI_TIMEOUT_MS)]
        result = measure(args, job, memory, stop)
        packet = peer_line(peer.stdout, stop)
        reap(peer, stop)
        require(not peer.stdout.read(1) and not contents(err, 256), "unexpected peer output")
        verify_peer(packet, label)
        return result, int(address.split(":")[1])


def distribution(samples):
    values = sorted(samples)
    n = len(values)
    require(n and all(type(v) is int and v >= 0 for v in values), "invalid observation")
    ranks = {f"p{p}": values[(p * n + 99) // 100 - 1] for p in (50, 95, 99)}
    return {"n": n, **ranks, "max": values[-1]}


def summarize(rows, count, with_memory):
    summary = {}
    for job in JOBS:
        group = {}
        metrics = ["process_us", "cpu_us"]
        if job != "help":
            metrics.append("session_us")
        if job.endswith("/stream"):
            metrics.append("first_join_us")
        if with_memory:
            metrics.append("rss_kib")
        for key in metrics:
            phase = "rss" if key == "rss_kib" else "direct"
            readings = [r[key] for r in rows if r["job"] == job and r["phase"] == phase]
            require(len(readings) == count, "incomplete measurement series")
            group[key] = distribution(readings)
        summary[job] = group
    return summary


def order(index):
    n = index % len(JOBS)
    return JOBS[n:] + JOBS[:n]


def study(kit, count, warmup, memory, rehearse=False):
    selected = check_binaries(kit)
    start = time.monotonic()
    deadline = start + STUDY_BUDGET
    phases = [("first", 1), ("warmup", warmup), ("direct", count)]
    if memory:
        phases.extend([("rss_warmup", warmup), ("rss", count)])
    if rehearse:
        phases = [("rehearsal", 1)]
    rows = []
    for phase, cycles in phases:
        for i in range(cycles):
            for job in order(i):
                try:
                    data, port = sample(kit, job, phase.startswith("rss"), deadline)
                except Invalid as exc:
                    raise Invalid(f"{phase} {i + 1} {job} — {exc}") from None
                row = {"phase": phase, "cycle": i + 1, "job": job}
                if rehearse:
                    row["port"] = port
                else:
                    row.update(data)
                rows.append(row)
    require(check_binaries(kit) == selected, "executable pair changed during the study")
    result = {"kind": "kit-rehearsal" if rehearse else "kit-benchmark", "schema": 1,
              "executable_sha256": selected, "rows": rows,
              "validated_by_phase": dict(Counter(r["phase"] for r in rows)),
              "verified_sessions": sum(r["job"] != "help" for r in rows)}
    if not rehearse:
        result.update(
            samples_per_group=count, warmup_per_group=warmup, rss_pass=memory,
            system="Linux x86_64", quantile_method="nearest-rank",
            python=sys.version.split()[0], logical_cpus=sorted(os.sched_getaffinity(0)),
            elapsed_ms=round((time.monotonic() - start) * 1000),
            client_timeout_ms=CLI_TIMEOUT_MS, host="127.0.0.1",
            summary=summarize(rows, count, memory))
    return result


def print_summary(doc):
    release = next(name for name, pair in PAIRS.items() if pair == doc["executable_sha256"])
    print(f"{release}   {doc['executable_sha256']['voxel-link'][:12]} / "
          f"{doc['executable_sha256']['local_peer'][:12]}")
    if doc["kind"] == "kit-rehearsal":
        print("Rehearsal completed. Check the socket trace separately.")
        return
    print("Fresh client processes / synthetic IPv4 loopback")
    print("Time in microseconds   RSS in KiB   nearest-rank percentiles")
    print(f"Each pass excludes {doc['warmup_per_group']} warmup cycles per group.")
    initial = [f"{r['job']} {r['process_us']}" for r in doc["rows"] if r["phase"] == "first"]
    print("First observed process (us, N=1 per group)")
    for i in range(0, len(initial), 3):
        print("  " + "   ".join(initial[i:i+3]))
    print(f"{'Group':<16}{'Metric':<16}{'N':>6}{'P50':>10}{'P95':>10}{'P99':>10}{'Max':>10}")
    for job, group in doc["summary"].items():
        for key, value in group.items():
            print(f"{job:<16}{key:<16}{value['n']:>6}{value['p50']:>10}{value['p95']:>10}"
                  f"{value['p99']:>10}{value['max']:>10}")
    print(f"{doc['verified_sessions']} peer-confirmed sessions including first runs and warmups.")
    print("First observations and warmups are excluded. No cache flush or outlier removal.")
    if doc["samples_per_group"] < 100:
        print("P99 equals the maximum with fewer than 100 measurements.")
    if doc["rss_pass"]:
        print("RSS uses a separate GNU time pass. Its wrapper is excluded from timing.")
    else:
        print("Timing only. No RSS measurements were taken.")


def destination(path, kit):
    path = path.parent.resolve(strict=True) / path.name
    require(not path.is_relative_to(kit), "choose a report path outside the kit")
    require(not os.path.lexists(path), "refusing to overwrite a report or symlink")
    return path


def save(path, doc):
    data = json.dumps(doc, sort_keys=True, allow_nan=False, separators=(",", ":")) + "\n"
    with open(path, "x", encoding="utf-8",
              opener=lambda p, flags: os.open(p, flags, 0o600)) as f:
        f.write(data)


def cancel(*_):
    global CANCELLED
    CANCELLED = True


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("kit", type=Path, help="extracted voxel-link-linux-x86_64 directory")
    parser.add_argument("--samples", type=int, help="cycles per measured pass, 1–300 (default 100)")
    parser.add_argument("--warmup", type=int, help="discarded cycles per pass, 1–20 (default 4)")
    parser.add_argument("--timing-only", action="store_true", help="skip the GNU time memory pass")
    parser.add_argument("--report", type=Path, help="new private JSON file outside the kit")
    parser.add_argument("--rehearse", action="store_true", help="one trace cycle without statistics")
    args = parser.parse_args()
    if args.rehearse and (args.samples is not None or args.warmup is not None or
                           args.timing_only or args.report is None):
        parser.error("--rehearse requires --report only")
    count = args.samples if args.samples is not None else 100
    warmup = args.warmup if args.warmup is not None else 4
    if not (1 <= count <= 300 and 1 <= warmup <= 20):
        parser.error("use 1–300 samples and 1–20 warmup cycles")
    os.umask(0o077)
    try:
        require(sys.platform == "linux" and os.uname().machine == "x86_64"
                and hasattr(os, "pidfd_open") and hasattr(os, "memfd_create"),
                "Linux x86_64 with pidfd and memfd support required")
        kit = args.kit.resolve(strict=True)
        report = destination(args.report, kit) if args.report else None
        memory = not (args.timing_only or args.rehearse)
        if memory:
            require(os.access(TIME, os.X_OK), "GNU /usr/bin/time required or use --timing-only")
            version = subprocess.run([TIME, "--version"], capture_output=True,
                                     env={"LC_ALL": "C"}, timeout=3)
            require(version.returncode == 0 and b"gnu time" in version.stdout.lower(),
                    "GNU /usr/bin/time required or use --timing-only")
        os.sched_setaffinity(0, sorted(os.sched_getaffinity(0))[:2])
        for sig in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
            signal.signal(sig, cancel)
        doc = study(kit, count, warmup, memory, args.rehearse)
        require(not CANCELLED, "interrupted")
        if report:
            save(report, doc)
        print_summary(doc)
        return 0
    except (Invalid, OSError, ValueError, subprocess.TimeoutExpired) as exc:
        print("Benchmark stopped.", exc, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
