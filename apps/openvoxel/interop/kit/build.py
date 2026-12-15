#!/usr/bin/env python3
"""Build and seal the standalone Linux diagnostic kit from offline inputs."""

import argparse
import gzip
import hashlib
from html.parser import HTMLParser
import io
import os
from pathlib import Path
import platform
import re
import subprocess
import sys
import tarfile
import tempfile
import tomllib
import zlib


HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
NAME = "voxel-link-linux-x86_64"
ARCHIVE = NAME + ".tar.gz"
LAUNCHERS = {"demo", "verify"}
PROGRAMS = {
    ".": ("voxel-link", "examples/local_peer", "examples/release_sweep"),
    "native-addon": ("voxel-native-addon", "examples/monitor", "examples/column_interest"),
    "mod-report": ("voxel-mod-report",),
    "mod-plan": ("voxel-mod-plan",),
}
EXECUTABLES = LAUNCHERS | {"bin/" + Path(n).name for group in PROGRAMS.values() for n in group}
NOTICES = {"THIRD-PARTY.txt", "notices/crates.txt", "notices/rust-library.txt",
           "notices/rust-licenses.txt"}
WORKSHOP = ROOT / "mod-plan/examples/workshop.json"
PAYLOAD = EXECUTABLES | NOTICES | {"START-HERE.txt", "BUILD.txt", "workshop.json"}
SECRET = re.compile(
    rb"-----BEGIN (?:RSA |EC |OPENSSH |ENCRYPTED )?PRIVATE KEY-----|"
    rb"(?:AKIA|ASIA)[A-Z0-9]{16}|gh[pousr]_[a-zA-Z0-9]{36}|github_pat_[A-Za-z0-9_]{40,}|"
    rb"(?:xox[baprs]-|sk-proj-)[A-Za-z0-9_-]{20,}|/\.ssh/|/\.aws/credentials"
)


def check(ok, why):
    if not ok:
        raise ValueError(why)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def inventory():
    """Record the exact build inputs. Refuse a moving tree during a build."""
    files = [HERE / n for n in (*LAUNCHERS, "START-HERE.txt", "build.py")]
    files.extend([WORKSHOP, ROOT / "tests/fixtures/entries.rs"])
    files.extend((ROOT / "examples/release_sweep").rglob("*.rs"))
    for folder, programs in PROGRAMS.items():
        base = ROOT / folder
        files.extend([base / "Cargo.toml", base / "Cargo.lock"])
        files.extend((base / "src").rglob("*.rs"))
        files.extend(base / (target + ".rs") for target in programs if "/" in target)
    return {str(path.relative_to(ROOT)): sha(path.read_bytes()) for path in sorted(files)}


def locked_packages():
    packages = {}
    for folder in PROGRAMS:
        lock = tomllib.loads((ROOT / folder / "Cargo.lock").read_text(encoding="utf-8"))
        for dep in lock["package"]:
            if "source" not in dep:
                continue
            check(dep["source"] == "registry+https://github.com/rust-lang/crates.io-index",
                  "unsupported dependency source")
            key = (dep["name"], dep["version"])
            check(packages.setdefault(key, dep["checksum"]) == dep["checksum"],
                  "conflicting lockfile checksums")
    return packages


def license_bundle(package, version, expected, data):
    """Read only metadata and notices from a checksum-verified Cargo cache archive."""
    check(sha(data) == expected, "Cargo cache checksum mismatch for " + package)
    base = package + "-" + version + "/"
    files = {}
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as crate:
        for member in crate:
            name = member.name.removeprefix(base)
            if not (member.isfile() and member.name.startswith(base) and "/" not in name):
                continue
            if name == "Cargo.toml" or re.match(
                    r"^(licen[sc]e|notice|copying|copyright|unlicense|authors)", name, re.I):
                check(name not in files and member.size < 2_000_000, "invalid notice member")
                files[name] = crate.extractfile(member).read().decode("utf-8")
    manifest = tomllib.loads(files.pop("Cargo.toml"))["package"]
    check((manifest["name"], manifest["version"]) == (package, version), "wrong crate identity")
    check(files and manifest.get("license"), "missing license for " + package)
    if "Unicode-3.0" in manifest["license"]:
        check(any("unicode" in n.lower() for n in files), "missing Unicode notice")
    label = f"{package} {version}    {manifest['license']}"
    texts = "".join(f"\n----- {base}{n} -----\n\n{files[n]}\n" for n in sorted(files))
    return label, texts


class PlainNotices(HTMLParser):
    """Keep visible text, including all preformatted notices and outbound links."""

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.parts = []
        self.href = None

    def handle_starttag(self, tag, attrs):
        if tag == "a":
            self.href = dict(attrs).get("href")
        if tag in ("p", "pre", "h1", "h2", "h3", "li", "summary", "br"):
            self.parts.append("\n")

    def handle_data(self, data):
        self.parts.append(data)

    def handle_endtag(self, tag):
        if tag == "a" and self.href and not self.href.startswith("#"):
            if not self.parts or self.parts[-1] != self.href:
                self.parts.append(" (" + self.href + ")")
            self.href = None
        if tag in ("p", "pre", "h1", "h2", "h3", "li", "summary"):
            self.parts.append("\n")


def notices(sysroot):
    cache = Path(os.getenv("CARGO_HOME", Path.home() / ".cargo")) / "registry/cache"
    index = [
        "THIRD-PARTY NOTICES",
        "",
        "All registry crates in the four lockfiles are listed, including build",
        "dependencies. Listing a crate does not mean every binary links it.",
        "For each release, the following digest identifies the crates.io archive.",
        "The accompanying license and copyright files are in notices/crates.txt.",
        "",
    ]
    bodies = []
    for (package, version), expected in sorted(locked_packages().items()):
        filename = f"{package}-{version}.crate"
        path = next(cache.glob("index.crates.io-*/" + filename), None)
        check(path is not None, "missing cached crate " + filename)
        label, text = license_bundle(package, version, expected, path.read_bytes())
        index.extend([label, f"  https://crates.io/crates/{package}/{version}", "  " + expected])
        bodies.append(text)

    docs = sysroot / "share/doc/rust"
    doc = docs / "COPYRIGHT-library.html"
    parser = PlainNotices()
    parser.feed(doc.read_text(encoding="utf-8"))
    parser.close()
    library = "".join(parser.parts)
    check("Rust Standard Library" in library and "Copyright" in library,
          "incomplete Rust library notices")
    licenses = sorted((docs / "licenses").glob("*.txt"))
    check({"MIT.txt", "Apache-2.0.txt"} <= {p.name for p in licenses},
          "missing installed Rust licenses")
    index.extend(["", "The Rust standard library copyright information is reproduced",
                  "as text in notices/rust-library.txt. The accompanying toolchain",
                  "license texts are in notices/rust-licenses.txt. Toolchain-wide",
                  "licenses need not apply to every component.",
                  "The host supplies glibc, its loader and libgcc_s. They are not bundled.", ""])
    return {"THIRD-PARTY.txt": "\n".join(index).encode(),
            "notices/crates.txt": "".join(bodies).encode(),
            "notices/rust-library.txt": library.encode(),
            "notices/rust-licenses.txt": b"".join(
                b"\n----- " + p.name.encode() + b" -----\n\n" + p.read_bytes() + b"\n"
                for p in licenses)}


def build_binaries(work):
    result = {}
    for folder, targets in PROGRAMS.items():
        target = work / ("link" if folder == "." else folder)
        args = ["cargo", "build", "--release", "--frozen", "--offline", "--locked",
                "--manifest-path", str(ROOT / folder / "Cargo.toml"), "--target-dir", str(target)]
        for program in targets:
            args.extend(["--example" if "/" in program else "--bin", Path(program).name])
        subprocess.run(args, cwd=ROOT, check=True, env={**os.environ, "TMPDIR": str(work)})
        for program in targets:
            binary = (target / "release" / program).read_bytes()
            check(binary[:6] == b"\x7fELF\x02\x01" and binary[18:20] == b"\x3e\x00",
                  "expected a Linux x86_64 executable")
            result["bin/" + Path(program).name] = binary
    return result


def verified_bytes(rebuilt, frozen, expected):
    if frozen is not None:
        check(expected is not None, "each frozen program requires its trusted SHA-256")
        check(sha(frozen) == expected, "untrusted frozen program checksum")
        check(frozen == rebuilt, "frozen program differs from rebuilt source")
        return frozen
    if expected is not None:
        check(sha(rebuilt) == expected, "rebuilt program differs from expected checksum")
    return rebuilt


def manifest(files):
    return "".join(f"{sha(files[name])}  {name}\n" for name in sorted(files)).encode()


def seal(files):
    check(set(files) == PAYLOAD, "unexpected or missing payload file")
    for name, data in files.items():
        check(data and not SECRET.search(data), "empty payload or sensitive marker in " + name)
        for path in re.findall(rb"/(?:home|Users|root|tmp)/[^\0\s]{4,256}", data):
            check(name.startswith("bin/") and b"/registry/src/index.crates.io-" in path,
                  "unexpected build path in " + name)
    contents = {**files, "SHA256SUMS": manifest(files)}
    raw = io.BytesIO()
    with gzip.GzipFile(filename="", mode="wb", fileobj=raw, mtime=0, compresslevel=9) as gz:
        with tarfile.open(fileobj=gz, mode="w", format=tarfile.USTAR_FORMAT) as archive:
            for name in ("", "bin", "notices", *sorted(contents)):
                info = tarfile.TarInfo(f"{NAME}/{name}".rstrip("/"))
                if name not in contents:
                    info.type = tarfile.DIRTYPE
                    info.mode = 0o755
                    archive.addfile(info)
                else:
                    info.size = len(contents[name])
                    info.mode = 0o755 if name in EXECUTABLES else 0o644
                    archive.addfile(info, io.BytesIO(contents[name]))
    return raw.getvalue()


def command(*args):
    return subprocess.check_output(args, text=True).strip()


def package(out, frozen=None, expected=None, frozen_plan=None, plan_digest=None):
    check(platform.system() == "Linux" and platform.machine() == "x86_64",
          "build on Linux x86_64")
    check("host: x86_64-unknown-linux-gnu" in command("rustc", "-Vv"), "wrong Rust host")
    out = out.resolve()
    check(not out.is_relative_to(ROOT), "use a private directory outside the interop sources")
    check(not out.exists(), "output directory already exists")
    before = inventory()
    out.mkdir(mode=0o700)
    os.environ["CARGO_NET_OFFLINE"] = "true"
    os.environ.setdefault("CARGO_BUILD_JOBS", "3")
    with tempfile.TemporaryDirectory(prefix="cargo-", dir=out) as tmp:
        files = build_binaries(Path(tmp))
    files["bin/voxel-link"] = verified_bytes(files["bin/voxel-link"], frozen, expected)
    files["bin/voxel-mod-plan"] = verified_bytes(files["bin/voxel-mod-plan"], frozen_plan, plan_digest)
    files["workshop.json"] = WORKSHOP.read_bytes()
    files.update(notices(Path(command("rustc", "--print", "sysroot"))))
    files.update({n: (HERE / n).read_bytes() for n in LAUNCHERS | {"START-HERE.txt"}})
    build = ["Voxel Link offline kit   /   Linux x86_64   /   revision 4",
             command("rustc", "-Vv"), command("cargo", "-V"),
             f"Python {platform.python_version()}   zlib {zlib.ZLIB_RUNTIME_VERSION}",
             "Cargo release profiles with frozen, offline lockfiles.",
             "The binaries may retain compiler panic locations in the build user's",
             "Cargo source cache. No crate sources or build directories are included.",
             "", "Source input SHA-256 values relative to apps/openvoxel/interop", ""]
    build.extend(f"{value}  {name}" for name, value in before.items())
    files["BUILD.txt"] = ("\n".join(build) + "\n").encode()
    check(before == inventory(), "source inputs changed during packaging")
    data = seal(files)
    for name, body in ((ARCHIVE, data), (ARCHIVE + ".sha256", manifest({ARCHIVE: data}))):
        with (out / name).open("xb") as f:
            f.write(body)
    print(sha(data), ARCHIVE)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True, help="new private output directory")
    parser.add_argument("--frozen-client", type=Path, help="prior trusted executable to verify")
    parser.add_argument("--sha256", help="expected SHA-256 of voxel-link")
    parser.add_argument("--frozen-plan", type=Path, help="prior trusted voxel-mod-plan")
    parser.add_argument("--plan-sha256", help="expected SHA-256 of voxel-mod-plan")
    args = parser.parse_args()
    os.umask(0o077)
    try:
        frozen = args.frozen_client.read_bytes() if args.frozen_client else None
        plan = args.frozen_plan.read_bytes() if args.frozen_plan else None
        package(args.out, frozen, args.sha256, plan, args.plan_sha256)
    except (ValueError, OSError, subprocess.CalledProcessError, tarfile.TarError) as exc:
        print("Kit build failed.", exc, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
