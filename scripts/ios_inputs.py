"""Select and verify committed source files for the remote Xcode project."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
DRIVER = frozenset({
    "project.yml", "scripts/run_aws_tests.sh", "scripts/checkpoint_bundle.py",
    "scripts/held_gestures.py", "scripts/motion.py", "scripts/ios_inputs.py",
})
SOURCE_ROOTS = frozenset({"Sources", "UITests", "Widgets", "Share"})


def included(name):
    """A synchronized source folder includes every resource regardless of suffix."""
    if not isinstance(name, str) or not name or name.startswith("/") or "\\" in name:
        return False
    if any(c in name for c in ("\n", "\r", "\0")):
        return False
    parts = name.split("/")
    if any(p in ("", ".", "..") for p in parts):
        return False
    return name in DRIVER or (
        len(parts) >= 3 and parts[0] == "apps" and
        (len(parts) >= 4 and parts[2] in SOURCE_ROOTS or
         len(parts) == 3 and (parts[-1].endswith(("Info.plist", ".entitlements"))))
    )


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args])


def committed_inputs(root=ROOT, revision="HEAD"):
    ref = git(root, "rev-parse", "--verify", "--end-of-options", revision+"^{commit}").decode().strip()
    records = git(root, "ls-tree", "-r", "-z", ref, "--", "apps", "scripts", "project.yml")
    for row in records.split(b"\0"):
        if not row:
            continue
        meta, name = row.split(b"\t", 1)
        path = name.decode()
        if not included(path):
            continue
        mode, kind, blob = meta.split()
        if kind != b"blob" or mode not in (b"100644", b"100755"):
            raise ValueError(f"Build inputs must be regular files: {path}")
        yield path, git(root, "cat-file", "blob", blob.decode()), int(mode, 8) & 0o777


def manifest(root=ROOT, revision="HEAD"):
    return {path: hashlib.sha256(data).hexdigest()
            for path, data, _ in committed_inputs(root, revision)}


def verify(root, inputs):
    """Compare files by relative path, refusing missing entries and symlinks."""
    root = Path(root).resolve(strict=True)
    if not isinstance(inputs, dict) or not DRIVER.issubset(inputs):
        raise ValueError("Incomplete Xcode input manifest")
    errors = []
    for name, expected in inputs.items():
        if not included(name) or not isinstance(expected, str) or not re.fullmatch("[0-9a-f]{64}", expected):
            raise ValueError(f"Invalid input manifest entry: {name}")
        path = root / PurePosixPath(name)
        if path.resolve() != path or not path.is_file():
            errors.append("missing or linked " + name)
        else:
            with path.open("rb") as stream:
                if hashlib.file_digest(stream, "sha256").hexdigest() != expected:
                    errors.append("content differs " + name)
    if errors:
        raise ValueError("\n".join(errors))
    return len(inputs)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    cmd = parser.add_subparsers(dest="action", required=True)
    command = cmd.add_parser("manifest", help="Print expected hashes from a Git revision")
    command.add_argument("--revision", default="HEAD")
    command = cmd.add_parser("verify", help="Check the transferred project before XcodeGen")
    command.add_argument("manifest", type=Path)
    command.add_argument("--root", type=Path, default=ROOT)
    args = parser.parse_args()
    if args.action == "manifest":
        print(json.dumps(manifest(revision=args.revision), indent=2, sort_keys=True))
    else:
        count = verify(args.root, json.loads(args.manifest.read_text()))
        print(f"Verified {count} Xcode inputs")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
