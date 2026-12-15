"""Check all lifecycle receipts and the corresponding Linux syscall trace."""
import argparse
from collections import Counter
from hashlib import sha256
import json
import re
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from checks import Failed, ROLES, check_row, plan, require, summarize
from run import QUARRY, SERVER_SOURCE, SITE

# The existing audit parser rejects foreign addresses and non-TCP sockets.
sys.path.insert(0, str(HERE.parent / "legacy"))
from audit import calls


def verify(report, trace, client_sha256=None):
    require(re.fullmatch("[0-9a-f]{64}", report["client_sha256"]) and
            (client_sha256 is None or client_sha256 == report["client_sha256"]), "client-sha256")
    require(report["kind"] == "quarry-admission-v1" and report["online"] is False
            and report["ok"] and report["archive_sha256"] == QUARRY
            and report["library"] == "quarry 1.9.6" and report["server_source_sha256"] == SERVER_SOURCE
            and report["site_sha256"] == SITE, "identity")
    expected = plan(report["suite"], report["ipv4_only"])
    rows = report["rows"]
    require(len(rows) == len(expected), "matrix")
    wanted = []
    for case, (host, wire) in zip(rows, expected):
        check_row(case, host, wire)
        family = "AF_INET" if host == "127.0.0.1" else "AF_INET6"
        wanted.extend([("socket", family), ("bind", host, 0), ("listen",)])
        for _ in ROLES:
            wanted.extend([("socket", family), ("connect", host, case["port"])])
    require(summarize(rows) == report["summary"], "summary")
    observed = list(calls(trace))
    require(observed == wanted, "socket-order")
    return {"hosts": sorted({case["host"] for case in rows}),
            "syscalls": dict(Counter(row[0] for row in observed)),
            "client_sha256": report["client_sha256"], "ok": True}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--client-sha256")
    parser.add_argument("report", type=Path)
    parser.add_argument("trace", type=Path)
    args = parser.parse_args()
    data, trace = args.report.read_bytes(), args.trace.read_bytes()
    summary = verify(json.loads(data), trace.decode(), args.client_sha256)
    summary.update(report_sha256=sha256(data).hexdigest(), trace_sha256=sha256(trace).hexdigest())
    print(json.dumps(summary))


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        reason = str(error) if isinstance(error, Failed) else type(error).__name__
        sys.exit(f"Independent server audit failed ({reason}).")
