#!/usr/bin/env python3
"""Check offline admission, capacity and reconnection on local Quarry servers."""
import argparse
import hashlib
from io import BytesIO
import json
import os
from pathlib import Path
import sys
import tarfile
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from checks import Failed, HOSTS, RELEASES, plan, require, summarize

CLIENT = "8f684c8342a0951184ae8a6004ab166fddaf39cc91df696c8516476e281fbf68"
QUARRY = "8ea9fac650f35f2eec475d567caa5c4fadd47edecf06ee2df1453475d6d3f9ae"
SITE = "311229f4717e3118e5207334beb13604cfadcec26837f898a3a771b648a9a477"
SERVER_SOURCE = "9621bc422e7f86f71ef2c03edbb1df6d7f34bc3a5c15f47b439d920039473e41"


def sha(path):
    require(path.is_file() and not path.is_symlink(), "invalid-file")
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def inventory(root):
    result = hashlib.sha256()
    for path in sorted(root.rglob("*")):
        rel = path.relative_to(root)
        require(not path.is_symlink(), "symlink")
        if path.is_dir() or rel.parts[0] == "bin" or rel.parts[0].endswith(".dist-info"):
            continue
        result.update(rel.as_posix().encode() + b"\0" + bytes.fromhex(sha(path)))
    return result.hexdigest()


def unpack(archive, root):
    # Use the published Python modules and packet maps byte-for-byte. Never
    # execute setup.py or unpack optional data packs, keys, clients or proxies.
    prefix = "quarry-1.9.6/"
    require(archive.is_file() and not archive.is_symlink(), "archive-file")
    with archive.open("rb") as f:
        raw = f.read(66925)
    require(hashlib.sha256(raw).hexdigest() == QUARRY, "archive-sha256")
    with tarfile.open(fileobj=BytesIO(raw), mode="r:gz") as bundle:
        for member in bundle:
            if not member.isfile() or not member.name.startswith(prefix + "quarry/"):
                continue
            rel = Path(member.name.removeprefix(prefix))
            require(not rel.is_absolute() and ".." not in rel.parts, "archive-path")
            if rel.as_posix() in ("quarry/net/client.py", "quarry/net/proxy.py", "quarry/data/data_packs.py"):
                continue
            if rel.suffix != ".py" and not (rel.suffix == ".csv" and rel.parent == Path("quarry/data/packets")):
                continue
            target = root / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            with target.open("xb") as out:
                out.write(bundle.extractfile(member).read())


def safe_listener(event, args):
    if event in ("socket.connect", "socket.sendto", "socket.sendmsg"):
        raise Failed("server-dial")
    if event in ("socket.getaddrinfo", "socket.gethostbyname"):
        require(args[0] in HOSTS, "unexpected-lookup")
    if event == "socket.bind":
        address = args[1]
        require(address in (("127.0.0.1", 0), ("::1", 0), ("::1", 0, 0, 0)), "unsafe-listener")


def run(args, report):
    from quarry.data import packets
    from twisted.internet import task
    from lifecycle import lifecycle
    require(tuple(sorted(p for p in packets.minecraft_versions if p <= 578)) == RELEASES, "catalogue")
    schedule = plan(args.suite, args.ipv4_only)
    failed = []

    async def execute(loop):
        try:
            for host, wire in schedule:
                row = await lifecycle(loop, args.client, host, wire)
                report["rows"].append(row)
                if not row["ok"]:
                    break
        except Exception as error:
            failed.append(str(error) if isinstance(error, Failed) else type(error).__name__)

    try:
        task.react(execute)
    except SystemExit as end:
        require(end.code == 0, "reactor")
    if failed:
        report["failure"] = failed[0]
    report["summary"] = summarize(report["rows"])
    report["ok"] = not failed and report["summary"]["passed"] == len(schedule)
    require(sha(args.client) == report["client_sha256"], "changed-client")


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    for key in ["client", "site", "archive", "report"]:
        parser.add_argument("--" + key, type=Path, required=True)
    parser.add_argument("--suite", choices=["focus", "all"], default="focus")
    parser.add_argument("--ipv4-only", action="store_true")
    parser.add_argument("--client-sha256", default=CLIENT)
    args = parser.parse_args()
    require(sys.flags.isolated and sys.flags.no_site and sys.dont_write_bytecode, "use-python-ISB")
    args.client = args.client.resolve(strict=True)
    args.site = args.site.resolve(strict=True)
    require(os.access(args.client, os.X_OK) and sha(args.client) == args.client_sha256, "client-sha256")
    require(inventory(args.site) == SITE, "dependency-sha256")
    report = {
        "kind": "quarry-admission-v1", "suite": args.suite, "ipv4_only": args.ipv4_only,
        "library": "quarry 1.9.6", "archive_sha256": QUARRY, "site_sha256": SITE,
        "client_sha256": args.client_sha256, "python": sys.version.split()[0], "online": False,
        "rows": [],
    }
    with TemporaryDirectory(dir=args.report.parent) as tmp:
        package = Path(tmp)
        unpack(args.archive, package)
        report["server_source_sha256"] = inventory(package)
        require(report["server_source_sha256"] == SERVER_SOURCE, "server-source-sha256")
        sys.path.extend((str(package), str(args.site)))
        sys.addaudithook(safe_listener)
        fd = os.open(args.report, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
        with os.fdopen(fd, "w") as out:
            run(args, report)
            json.dump(report, out, indent=2)
            out.write("\n")
    print(json.dumps({"ok": report["ok"], **report["summary"]}))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as error:
        reason = str(error) if isinstance(error, Failed) else type(error).__name__
        sys.exit(f"Independent server setup failed ({reason}).")
