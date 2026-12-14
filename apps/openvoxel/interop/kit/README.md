# Linux x86_64 offline kit

This directory contains only the build and test sources for a portable command-line diagnostic. The tarball has five Rust programs, a one-command launcher, a checksum verifier, [plain-text instructions](START-HERE.txt), a build inventory and third-party notices. Keep generated binaries, tarballs, checksums, traces and reports in a private location outside the source tree.

## Run an existing kit

Compare the archive SHA-256 with a value received separately from a trusted builder. A sidecar from the same download can detect a transfer error. It does not establish who built the archive. Use an empty directory and preserve file permissions.

```sh
sha256sum -c voxel-link-linux-x86_64.tar.gz.sha256
tar -xzf voxel-link-linux-x86_64.tar.gz
cd voxel-link-linux-x86_64
./demo
```

The demo checks the manifest before invoking any packaged program. It verifies three short synthetic sessions through `local_peer`, starts another single-use listener on `127.0.0.1`, and runs the packaged `voxel-link` against that port. The native observer and monitor read the same captured stream in memory. The optional arguments are `1.8.8`, `1.20.4` and `26.4` (default). The final disconnect is deliberate. The [local peer guide](../docs/local-demo.md) explains which framing and reply checks the local implementation shares with its client.

Use Linux x86_64 with glibc 2.34 or newer, the standard x86_64 loader, `libgcc_s.so.1`, Bash 4.4+, GNU coreutils, `/dev/fd` and IPv4 loopback TCP. These are the requirements of the verified release. Reassess the symbol versions if rebuilding on a different system. The extracted kit runs without a compiler or Python. It has no rendering, game files, JVM, mod runtime, account or external service dependency. The [archive diagnostic](../mod-report/README.md) inspects local metadata only.

## Build offline

Use a trusted checkout on a comparable Linux x86_64 GNU host with Python 3.11+, a native Rust toolchain, Cargo, the linker, Rust library copyright and license files in the sysroot, and the crates.io index and archives for all three lockfiles already present in the Cargo cache. The initial build used Rust and Cargo 1.100.1, Python 3.14.4 and zlib 1.3.1. No installation or network fetch is part of this process.

Start in `apps/openvoxel/interop/kit`. Each output directory must be new. The example keeps a private parent directory under the current user's temporary directory.

```sh
set -eu
umask 077
work=$(mktemp -d)
printf 'Build directory %s\n' "$work"
python3 -B -m unittest discover -s . -v
python3 -B build.py --out "$work/first"
python3 -B build.py --out "$work/second"
file=voxel-link-linux-x86_64.tar.gz
cmp "$work/first/$file" "$work/second/$file"
(cd "$work/first" && sha256sum -c "$file.sha256")
```

To include an independently trusted frozen client, supply the path and expected binary digest from the build record. The packager compiles a fresh client and requires it to match the pinned executable byte for byte. The `--sha256` option without `--frozen-client` checks the new build directly.

```sh
python3 -B build.py --out "$work/pinned" \
  --frozen-client "$TRUSTED_CLIENT" --sha256 "$CLIENT_SHA256"
```

Cargo uses the project's release profiles and [frozen, offline lockfiles](https://doc.rust-lang.org/cargo/commands/cargo-build.html#manifest-options). Each crate has a separate temporary target below its new output directory. Only the archive and its digest remain after a successful build. No shared project target is reused. The packager rejects a changed source inventory, unrecognized payloads, missing notices, mismatched cached crate checksums and several common credential markers. This is a limited static check. Review new inputs before distributing a release.

The package uses sorted entries, fixed permissions and ownership, zero timestamps, [USTAR metadata](https://docs.python.org/3/library/tarfile.html#tarfile.USTAR_FORMAT) and a [gzip header with no filename and a fixed timestamp](https://docs.python.org/3/library/gzip.html#gzip.GzipFile). Byte-for-byte reproduction also depends on the source inputs, toolchain and its notices, native linker, Cargo configuration, source cache paths, Python and zlib. Default compiler panic locations may retain the builder's absolute Cargo registry source path. Rebuilding under a different home or remapping paths can change the executable hash. No source checkout, Cargo registry, environment dump or toolchain is added to the archive.

`THIRD-PARTY.txt` indexes the full set of registry versions in the lockfiles, including build-time dependencies. The package carries their license and notice files, a plain-text rendering of the installed Rust standard library's copyright information and the accompanying toolchain license texts. The system loader, libc and GCC runtime are supplied by the host.

## Exercise the actual archive

For the local build above, read its recorded digest. For an archive from another source use the independent digest after verification.

```sh
archive_sha=$(cut -d ' ' -f 1 "$work/first/$file.sha256")
python3 -B check.py --archive "$work/first/$file" --sha256 "$archive_sha" \
  --out "$work/evidence" --trace
```

The check validates the archive members and checksums, then extracts twice to fresh directories, one with spaces. It runs all three demo options in each, checks the standalone peer and protocol catalog, inspects a generated metadata-only ZIP and rejects an incomplete ZIP. In each disposable extraction it shortens the manifest and alters an instruction file to verify rejection. It removes those test copies and leaves a private `verification.json` report.

`--trace` additionally requires Linux `strace`. For each of the three runs under the path with spaces, the verifier expects four separate IPv4 loopback listeners and four matching local client connections. The test environment supplies a synthetic shell user and login name to avoid local account lookups by Bash. Missing values can trigger a local system name-service socket lookup. The four traced calls are socket creation, bind, listen and connect. No packet bodies are captured. Omit `--trace` if tracing is unavailable.
