"""Inspect private originals, check local files or retrieve one verified artifact."""

import argparse
from hashlib import sha256
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile

MANIFEST = Path(__file__).resolve().parents[1] / "checkpoints/originals-manifest.json"
KINDS = {"recording": "source.mp4", "result": "Tests.xcresult.zip"}
HEX = re.compile(r"[0-9a-f]{64}")
CHUNK = 1024 * 1024


class Problem(Exception):
    """Only these messages are safe to show without exposing private details."""


def unique(pairs):
    result = {}
    for name, value in pairs:
        if name in result:
            raise Problem("Duplicate JSON field.")
        result[name] = value
    return result


def document(data):
    try:
        value = json.loads(data, object_pairs_hook=unique)
    except (ValueError, RecursionError):
        raise Problem("Invalid JSON document.") from None
    if not isinstance(value, dict):
        raise Problem("Expected a JSON object.")
    return value


def local(path, *, new=False):
    if not path.name or ".." in path.parts or any(p.is_symlink() for p in (path, *path.parents)):
        raise Problem("Use a direct path without symlinks or parent traversal.")
    if new:
        if path.exists():
            raise Problem("Destination already exists.")
        if not path.parent.is_dir():
            raise Problem("Choose an existing destination directory.")
    elif not path.is_file():
        raise Problem("Expected an existing regular file.")
    return path.absolute()


def catalog(path):
    if not path.is_file():
        raise Problem("Private catalog not found. Supply it with --manifest.")
    info = document(local(path).read_bytes())
    objects = info.get("objects")
    if type(info.get("version")) is not int or info["version"] != 1 or not isinstance(objects, list):
        raise Problem("Expected a version 1 catalog.")
    index = {}
    for row in objects:
        if not isinstance(row, dict):
            raise Problem("Invalid catalog entry.")
        run, kind = row.get("run"), row.get("type")
        if (not isinstance(run, str) or not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9_-]{0,119}", run)
                or not isinstance(kind, str) or kind not in KINDS
                or row.get("key") != f"ios/{run}/{KINDS[kind]}"
                or type(row.get("size")) is not int or row["size"] <= 0
                or not isinstance(row.get("sha"), str) or not HEX.fullmatch(row["sha"])):
            raise Problem("Invalid catalog entry or unsafe object key.")
        if (run, kind) in index:
            raise Problem("Duplicate run and type in catalog.")
        index[run, kind] = row
    if (type(info.get("files")) is not int or info["files"] != len(index)
            or type(info.get("bytes")) is not int or info["bytes"] != sum(r["size"] for r in objects)):
        raise Problem("Catalog totals do not match the entries.")
    return info, index


def digest(stream, size):
    total, result = 0, sha256()
    while chunk := stream.read(CHUNK):
        total += len(chunk)
        result.update(chunk)
    if total != size:
        raise Problem("File length mismatch.")
    return result.hexdigest()


def contents(archive):
    names, files, manifests = set(), {}, []
    for entry in archive.infolist():
        raw = entry.orig_filename
        name = raw.removesuffix("/")
        path = PurePosixPath(name)
        mode = stat.S_IFMT(entry.external_attr >> 16)
        if (raw != entry.filename or not path.parts or path.is_absolute() or str(path) != name
                or ".." in path.parts or "\\" in name or ":" in name or not name.isprintable()
                or name in names or entry.flag_bits & 1
                or mode not in (0, stat.S_IFDIR if entry.is_dir() else stat.S_IFREG)):
            raise Problem("Unsafe, duplicate or encrypted ZIP entry.")
        names.add(name)
        if entry.is_dir():
            if entry.file_size:
                raise Problem("Invalid ZIP directory.")
            continue
        files[name] = entry
        if path.name == "hashes.json":
            manifests.append(name)
    if any(str(parent) in files for name in names for parent in PurePosixPath(name).parents):
        raise Problem("ZIP entry appears as both a directory and a file.")
    if len(manifests) > 1:
        raise Problem("Ambiguous hashes.json entries.")
    checks = None
    if manifests:
        member = files.pop(manifests[0])
        if member.file_size > 64 * CHUNK:
            raise Problem("Internal hash list is too large.")
        checks = document(archive.read(member))
        if checks.keys() != files.keys() or any(
                not isinstance(value, str) or not HEX.fullmatch(value) for value in checks.values()):
            raise Problem("hashes.json must cover every regular file exactly once.")
    if not files:
        raise Problem("Empty native result.")
    # Read through EOF for ZIP integrity checks even on older, unindexed results.
    for name, entry in files.items():
        with archive.open(entry) as payload:
            actual = digest(payload, entry.file_size)
        if checks is not None and checks[name] != actual:
            raise Problem("Native result member SHA-256 mismatch.")
    return f"{len(files)} members, " + ("hashes.json verified" if checks else "no hashes.json")


def verify(path, row):
    with local(path).open("rb") as stream:
        if os.fstat(stream.fileno()).st_size != row["size"]:
            raise Problem("File length mismatch.")
        if digest(stream, row["size"]) != row["sha"]:
            raise Problem("File SHA-256 mismatch.")
        if row["type"] == "result":
            try:
                with ZipFile(stream) as archive:
                    return contents(archive)
            except Problem:
                raise
            except Exception:
                # ZIP decoder errors can include untrusted private member names.
                raise Problem("Unreadable or corrupt native result ZIP.") from None
    return "recording"


def restore(path, info, row):
    destination = local(path, new=True)
    bucket, region = info.get("storage"), info.get("region")
    if (not isinstance(bucket, str) or not re.fullmatch(r"[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]", bucket)
            or ".." in bucket or not isinstance(region, str)
            or not re.fullmatch(r"[a-z]{2}(?:-[a-z0-9]+)+-[0-9]+", region)):
        raise Problem("Invalid private storage configuration.")
    with TemporaryDirectory(prefix=".original-", dir=destination.parent) as folder:
        staged = Path(folder) / "download"
        command = ["aws", "s3api", "get-object", "--region", region, "--bucket", bucket,
                   "--key", row["key"], "--checksum-mode", "ENABLED", str(staged)]
        try:
            # Use the caller's existing profile. CLI output can include private identifiers.
            status = subprocess.run(command, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                    stderr=subprocess.DEVNULL, check=False)
        except FileNotFoundError:
            raise Problem("Restoration requires AWS CLI v2 on PATH.") from None
        if status.returncode:
            raise Problem("Download failed. Check the active profile and read access.")
        result = verify(staged, row)
        if staged.stat().st_nlink != 1:
            raise Problem("Expected a fresh downloaded file.")
        staged.chmod(0o600)
        # Same filesystem, one atomic create. A concurrent creator always wins.
        try:
            os.link(staged, destination, follow_symlinks=False)
        except FileExistsError:
            raise Problem("Destination already exists.") from None
        except OSError:
            raise Problem("Cannot create the verified copy. Use a directory supporting hard links.") from None
    return result


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path, default=MANIFEST, help="private JSON catalog")
    commands = parser.add_subparsers(dest="action", required=True)
    inventory = commands.add_parser("list", help="inspect the local catalog")
    inventory.add_argument("--run", help="limit inventory to one exact run")
    inventory.add_argument("--summary", action="store_true", help="print totals only")
    for action, help_text in (("verify", "check one file offline"), ("restore", "download one original")):
        command = commands.add_parser(action, help=help_text)
        command.add_argument("run")
        command.add_argument("kind", choices=KINDS)
        if action == "verify":
            command.add_argument("file", type=Path)
        else:
            command.add_argument("--out", required=True, type=Path, help="new file in an existing directory")
    args = parser.parse_args(argv)
    try:
        info, index = catalog(args.manifest)
        if args.action == "list":
            selected = [(k, v) for k, v in sorted(index.items()) if args.run is None or k[0] == args.run]
            if args.run is not None and not selected:
                raise Problem("Run not found.")
            if not args.summary:
                print("RUN\tTYPE\tBYTES")
                for (run, kind), item in selected:
                    print(run, kind, item["size"], sep="\t")
            print(f"{len(selected)} files, {sum(item['size'] for _, item in selected)} bytes")
            return 0
        row = index.get((args.run, args.kind))
        if not row:
            raise Problem("No catalog entry for this run and type.")
        if args.action == "verify":
            detail = verify(args.file, row)
        else:
            detail = restore(args.out, info, row)
        print(f"Verified {row['size']} bytes and SHA-256 ({detail}).")
        return 0
    except Problem as exc:
        print(f"originals: {exc}", file=sys.stderr)
    except (OSError, ValueError):
        print("originals: Local file operation failed. Check the paths and permissions.", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
