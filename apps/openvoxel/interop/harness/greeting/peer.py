#!/usr/bin/env python3
"""Exercise a pinned local legacy-greeting client with a one-reply TCP fixture."""

import argparse
from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import sys
import time

from greeting_cases import COMPLETE, HOSTS, KINDS, TIMEOUT_MS, greeting, plan


# Only the documented field-independent diagnostics are permitted out.
ERROR_MESSAGES = {
    "InvalidData": (
        "invalid legacy UTF-16 length", "invalid legacy UTF-16 data",
        "invalid legacy server identifier", "invalid legacy key length",
        "unexpected legacy challenge length", "unexpected legacy greeting packet",
    ),
    "UnexpectedEof": ("failed to fill whole buffer",),
    "TimedOut": ("legacy exchange deadline elapsed",),
    "Unsupported": ("choose a mapped legacy protocol from 39 through 78",),
    "InvalidInput": (
        "expected a mapped legacy protocol or release",
        "use a 1–16 character local name with ASCII letters, digits or underscores",
    ),
}


class Failure(Exception):
    """Only fixed diagnostic strings may be exposed to the caller."""


def check(condition, message):
    if not condition:
        raise Failure(message)


def digest(path):
    sha = hashlib.sha256()
    with path.open("rb") as f:
        for data in iter(lambda: f.read(65536), b""):
            sha.update(data)
    return sha.hexdigest()


def verify_client(path, expected):
    check(re.fullmatch(r"[a-f0-9]{64}", expected), "invalid SHA-256")
    check(path.is_file() and os.access(path, os.X_OK), "client unavailable")
    check(digest(path) == expected, "client SHA-256 mismatch")


def distinct(pairs):
    result = dict(pairs)
    check(len(result) == len(pairs), "duplicate JSON field")
    return result


def decode(raw):
    try:
        value = json.loads(raw.decode("utf-8"), object_pairs_hook=distinct)
    except (ValueError, RecursionError):
        raise Failure("invalid JSON") from None
    check(type(value) is dict, "expected a JSON object")
    return value


def verify_output(case, status, out, err):
    """Return only a validated success object. Discard all error text."""
    check(not err, "unexpected stderr")
    check(0 < len(out) <= 4096 and out.endswith(b"\n") and out.count(b"\n") == 1,
          "expected a bounded JSON line")
    doc = decode(out)
    if case.expected in COMPLETE:
        elapsed = doc.get("elapsed_us")
        check(type(elapsed) is int and 0 <= elapsed <= TIMEOUT_MS * 1000,
              "invalid elapsed time")
        check(status == 0 and doc.get("ok") is True and
              doc.get("login") is False and doc.get("play") is False and
              doc.get("response_sent") is False and type(doc.get("requested_protocol")) is int
              and doc == {"ok": True, "kind": "legacy-greeting",
                          "requested_protocol": case.protocol, "reply": case.expected,
                          "login": False, "play": False, "response_sent": False,
                          "elapsed_us": elapsed}, "unexpected greeting result")
        return doc
    check(status == 1 and set(doc) == {"ok", "error", "kind"} and doc["ok"] is False
          and doc["kind"] == case.expected, "unexpected error result")
    # A marker blacklist would miss encoded, shortened or otherwise altered
    # peer data. Only fixed public diagnostics may appear, even on failure.
    check(doc["error"] in ERROR_MESSAGES[case.expected], "unexpected error text")
    return None


def command(client, host, port, case):
    check(host in HOSTS and 0 < port <= 65535, "invalid listener endpoint")
    endpoint = f"[{host}]:{port}" if host == "::1" else f"{host}:{port}"
    args = [str(client), "legacy-greeting", endpoint, "--protocol", case.selector]
    if case.name is not None:
        args.extend(("--name", case.name))
    return args + ["--json", "--timeout-ms", str(TIMEOUT_MS)]


def fragments(case):
    data = case.data
    if data is None:
        return ()
    if case.expected == "TimedOut":
        return tuple(bytes((b,)) for b in data)
    ends = sorted({n for n in (0, 1, 2, 3, 4, 6, len(data) // 2, len(data) - 1, len(data))
                   if 0 <= n <= len(data)})
    return tuple(data[i:j] for i, j in zip(ends, ends[1:]))


def remaining(deadline):
    left = deadline - time.monotonic()
    check(left > 0, "fixture deadline exceeded")
    return left


def exchange(sock, host, port, case, deadline):
    expected = greeting(case.protocol, host, port, case.name)
    offset = 0
    while offset < len(expected):
        sock.settimeout(remaining(deadline))
        part = sock.recv(len(expected) - offset)
        check(part and expected.startswith(part, offset), "wrong or incomplete first request")
        offset += len(part)

    started = time.monotonic()
    chunks = fragments(case)
    for i, chunk in enumerate(chunks):
        if i:
            time.sleep(0.35 if case.expected == "TimedOut" else 0.001)
        sock.settimeout(remaining(deadline))
        sock.sendall(chunk)
    if case.expected == "UnexpectedEof":
        sock.shutdown(socket.SHUT_WR)

    # For every complete reply and rejection our end remains writable.
    # The client must close first without sending even one more byte.
    sock.settimeout(remaining(deadline))
    check(sock.recv(1) == b"", "unexpected bytes after greeting")
    duration_ms = round((time.monotonic() - started) * 1000)
    if case.expected == "TimedOut":
        check(1400 <= duration_ms <= 2450, "timeout outside absolute budget window")
    return {"requestBytes": len(expected), "requestMatched": True,
            "replyBytes": len(case.data), "writes": len(chunks),
            "clientEOF": True, "extraClientByteObserved": False, "replyToCloseMs": duration_ms}


def no_pending_connection(server):
    server.setblocking(False)
    try:
        other, _ = server.accept()
    except BlockingIOError:
        return
    other.close()
    raise Failure("unexpected connection")


def invoke(client, server, host, port, case, suite):
    deadline = time.monotonic() + 5
    args = command(client, host, port, case)
    with subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE, env={"LC_ALL": "C"}) as child:
        try:
            wire = None
            if case.data is not None:
                while True:
                    server.settimeout(min(0.1, remaining(deadline)))
                    try:
                        sock, peer = server.accept()
                        break
                    except TimeoutError:
                        check(child.poll() is None, "client exited before connecting")
                with sock:
                    check(peer[0] == host, "unexpected peer address")
                    wire = exchange(sock, host, port, case, deadline)
            # The expected output fits in one pipe buffer. Large or stalled
            # writers fail under the same bounded wait, without buffering a log.
            status = child.wait(timeout=remaining(deadline))
            no_pending_connection(server)
            doc = verify_output(case, status, child.stdout.read(4097), child.stderr.read(1))
            row = {"exit": status, "elapsedUs": doc["elapsed_us"] if doc else None, "wire": wire}
            if suite == "protocol-39" and doc:
                row["flags"] = {key: doc[key] for key in ("response_sent", "login", "play")}
            return row
        finally:
            if child.poll() is None:
                child.kill()
                child.wait()


def run_case(client, host, case, suite="baseline"):
    check(host in HOSTS, "invalid listener address")
    row = {"host": host, "selector": case.selector, "scenario": case.scenario,
           "protocol": case.protocol, "expected": case.expected, "ok": False}
    family = socket.AF_INET6 if host == "::1" else socket.AF_INET
    try:
        with socket.socket(family, socket.SOCK_STREAM) as server:
            if family == socket.AF_INET6:
                server.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 1)
            server.bind((host, 0))
            server.listen(1)
            row["port"] = server.getsockname()[1]
            row.update(invoke(client, server, host, row["port"], case, suite))
            row["ok"] = True
    except Failure as exc:
        row["failure"] = str(exc)
    except (OSError, subprocess.SubprocessError) as exc:
        row["failure"] = type(exc).__name__
    return row


def summary(rows):
    return {host: dict(Counter(r["expected"] for r in rows if r["host"] == host and r["ok"]))
            for host in HOSTS}


def run(client, expected, suite="baseline"):
    verify_client(client, expected)
    started = time.monotonic()
    rows = [run_case(client, host, case, suite) for host in HOSTS for case in plan(suite)]
    verify_client(client, expected)
    return {"kind": KINDS[suite], "schema": 1, "clientSHA256": expected,
            "python": sys.version.split()[0], "timeoutMs": TIMEOUT_MS,
            "total": len(rows), "passed": sum(r["ok"] for r in rows),
            "durationMs": round((time.monotonic() - started) * 1000),
            "verifiedByHost": summary(rows), "tests": rows}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--client", type=Path, required=True)
    parser.add_argument("--sha256", required=True)
    parser.add_argument("--suite", choices=KINDS, default="baseline")
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()
    try:
        check(not os.path.lexists(args.report), "report already exists")
        result = run(args.client.resolve(strict=True), args.sha256, args.suite)
        with open(args.report, "x", encoding="utf-8",
                  opener=lambda path, flags: os.open(path, flags, 0o600)) as output:
            json.dump(result, output, indent=2, ensure_ascii=True)
            output.write("\n")
        print(f"{result['passed']}/{result['total']} greeting checks passed")
        return int(result["passed"] != result["total"])
    except Failure as exc:
        print(exc, file=sys.stderr)
    except OSError as exc:
        print(type(exc).__name__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
