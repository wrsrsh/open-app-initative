#!/usr/bin/env python3
"""Check a separate Linux rehearsal trace, without importing the timing runner."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import sys


JOBS = ("help", "1.8.8/json", "1.8.8/stream", "1.20.4/json", "1.20.4/stream",
        "26.4/json", "26.4/stream")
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
SOCKET = (r"(\d+)\s+socket\(AF_INET, SOCK_STREAM(?:\|SOCK_CLOEXEC)?, "
          r"IPPROTO_(?:IP|TCP)\)\s+= (\d+)")


def check(ok):
    if not ok:
        raise ValueError("unexpected plan or socket call")


def parse(pattern, line):
    match = re.fullmatch(pattern, line.strip())
    check(match)
    return match.groups()


def endpoint(port):
    return re.escape('{sa_family=AF_INET, sin_port=htons(' + str(port) +
                     '), sin_addr=inet_addr("127.0.0.1")}, 16')


def unique(pairs):
    result = dict(pairs)
    check(len(result) == len(pairs))
    return result


def audit(report, trace):
    plan = json.loads(report, object_pairs_hook=unique)
    rows = plan["rows"]
    lines = trace.decode("ascii").splitlines()
    check(len(lines) == 30 and type(rows) is list and len(rows) == len(JOBS))
    expected_rows = []
    processes = set()
    for index, job in enumerate(JOBS):
        port = rows[index]["port"]
        expected_rows.append({"cycle": 1, "phase": "rehearsal", "job": job, "port": port})
        if job == "help":
            check(port is None)
            continue
        check(type(port) is int and 1 <= port <= 65535)
        start = 5 * (index - 1)
        opened, bound, listen, created, connect = lines[start:start+5]
        server, listener = parse(SOCKET, opened)
        parse(rf"{server}\s+bind\({listener}, {endpoint(0)}\)\s+= 0", bound)
        parse(rf"{server}\s+listen\({listener}, 128\)\s+= 0", listen)
        client, fd = parse(SOCKET, created)
        parse(rf"{client}\s+connect\({fd}, {endpoint(port)}\)\s+= "
              r"(?:0|-1 EINPROGRESS \(Operation now in progress\))", connect)
        processes.update((server, client))
    check(len(processes) == 12)
    pair = plan["executable_sha256"]
    check(pair in PAIRS.values())
    wanted = {"kind": "kit-rehearsal", "schema": 1, "executable_sha256": pair,
              "rows": expected_rows, "validated_by_phase": {"rehearsal": 7},
              "verified_sessions": 6}
    check(json.dumps(plan, sort_keys=True) == json.dumps(wanted, sort_keys=True))
    return {"verified_sessions": 6, "endpoint": "127.0.0.1", "network_calls": 30,
            "release": next(name for name, approved in PAIRS.items() if pair == approved),
            "trace_sha256": hashlib.sha256(trace).hexdigest(),
            "plan_sha256": hashlib.sha256(report).hexdigest()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("plan", type=Path)
    parser.add_argument("trace", type=Path)
    args = parser.parse_args()
    try:
        for p in (args.plan, args.trace):
            check(p.is_file() and 0 < p.stat().st_size <= 65536)
        print(json.dumps(audit(args.plan.read_bytes(), args.trace.read_bytes()), indent=2))
        return 0
    except (OSError, ValueError, RecursionError, TypeError, KeyError):
        print("Rehearsal audit failed. Supply the original plan and its complete trace.",
              file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
