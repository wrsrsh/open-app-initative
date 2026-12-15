# Linux x86_64 offline kit

This directory contains only the build and test sources for a portable command-line diagnostic. Revision 4 contains six Rust utilities and two Rust peers, a one-command launcher, a checksum verifier, [plain-text instructions](START-HERE.txt), a build inventory and third-party notices. Keep generated binaries, tarballs, checksums, traces and reports in a private location outside the source tree.

## Run an existing kit

Compare the archive SHA-256 with a value received separately from a trusted builder. A sidecar from the same download can detect a transfer error. It does not establish who built the archive. Use an empty directory and preserve file permissions.

```sh
sha256sum -c voxel-link-linux-x86_64.tar.gz.sha256
tar -xzf voxel-link-linux-x86_64.tar.gz
cd voxel-link-linux-x86_64
./verify
./demo
./demo --plan
./demo --check 1.3.1
./demo --all
```

The demo checks the manifest before invoking any packaged program. It verifies three short synthetic sessions through `local_peer`, starts another single-use listener on `127.0.0.1`, and runs the packaged `voxel-link` against that port. The native observer, monitor and [column tracker](../native-addon/COLUMNS.md) read the same captured stream in memory. The optional arguments are `1.8.8`, `1.20.4` and `26.4` (default). The final disconnect is deliberate. The [local peer guide](../docs/local-demo.md) explains which framing and reply checks the local implementation shares with its client.

Revision 4 adds the [release sweep](../docs/release-sweep.md). `./demo --all` runs 792 checks across all 104 names on both loopback families. `./demo --check 1.3.1` isolates one release. Use `1.4.2` or `1.8.8` to select the two different layouts numbered 47. The first reply for 1.3.1 and 1.4.2 is the end of the check. All 208 authentication challenges in the full run close without an answer. Both options also require IPv6 loopback and GNU `/usr/bin/sha256sum`.

Since revision 3 the demo checks each column range and the final summary from `./bin/column_interest --radius 2`. Expect two changes with 25 additions and 25 removals for 1.8.8, or four changes with 50 each for 1.20.4 and 26.4. The latter sessions reset once during reconfiguration. This read-only extension tracks a square of coordinates. It never receives terrain, draws a frame or runs a JVM archive.

Revision 2 introduced the [declaration planner](../mod-plan/README.md). `./demo --plan` reviews the bundled synthetic report without a listener, archive or JVM. It should report one client-side dependency cycle, two missing required checks and five inputs, including an invalid entry and an undetermined entry. For a real local report, run `./bin/voxel-mod-plan --json -- inspection.json` on a complete v1 document from `voxel-mod-report --json`. No finding permits a mod to run.

Use Linux x86_64 with glibc 2.34 or newer, the standard x86_64 loader, `libgcc_s.so.1`, Bash 4.4+, GNU coreutils, `/dev/fd` and IPv4 loopback TCP. The oldest runtime has not been tested. Reassess the symbol versions if rebuilding on a different system. The extracted kit runs without a compiler or Python. It has no rendering, game files, JVM, mod runtime, account or external service dependency. The [archive diagnostic](../mod-report/README.md) inspects local metadata only.

## Build offline

Use a trusted checkout on a comparable Linux x86_64 GNU host with Python 3.11+, a native Rust toolchain, Cargo, the linker, Rust library copyright and license files in the sysroot, and the crates.io index and archives for all four lockfiles already present in the Cargo cache. The initial build used Rust and Cargo 1.100.1, Python 3.14.4 and zlib 1.3.1. No installation or network fetch is part of this process.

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

The published build includes independently frozen copies of the client and planner. Supply their paths and trusted SHA-256 values to reproduce that check. The packager compiles both from source and checks each byte against the matching frozen executable. With no frozen path, its associated digest option checks the new build directly.

```sh
python3 -B build.py --out "$work/pinned" \
  --frozen-client "$TRUSTED_CLIENT" --sha256 "$CLIENT_SHA256" \
  --frozen-plan "$TRUSTED_PLANNER" --plan-sha256 "$PLANNER_SHA256"
```

Cargo uses the project's release profiles and [frozen, offline lockfiles](https://doc.rust-lang.org/cargo/commands/cargo-build.html#manifest-options). Each crate has a separate temporary target below its new output directory. Only the archive and its digest remain after a successful build. No shared project target is reused. The packager rejects a changed source inventory, unrecognized payloads, missing notices, mismatched cached crate checksums and several common credential markers. This is a limited static check. Review new inputs before distributing a release.

The package uses sorted entries, fixed permissions and ownership, zero timestamps, [USTAR metadata](https://docs.python.org/3/library/tarfile.html#tarfile.USTAR_FORMAT) and a [gzip header with no filename and a fixed timestamp](https://docs.python.org/3/library/gzip.html#gzip.GzipFile). Byte-for-byte reproduction also depends on the source inputs, toolchain and its notices, native linker, Cargo configuration, source cache paths, Python and zlib. Default compiler panic locations may retain the builder's absolute Cargo registry source path. Rebuilding under a different home or remapping paths can change the executable hash. No source checkout, Cargo registry, environment dump or toolchain is added to the archive.

`THIRD-PARTY.txt` indexes the full set of registry versions in the lockfiles, including build-time dependencies. The package carries their license and notice files, a plain-text rendering of the installed Rust standard library's copyright information and the accompanying toolchain license texts. The system loader, libc and GCC runtime are supplied by the host.

## Exercise the actual archive

The checker pins four archives and their exact client and peer pairs. Only the original archive can omit the planner and its example. Only the first two archives can omit the column tracker. Revision 4 requires the second peer. The published archive SHA-256 values are

| Revision | Archive SHA-256 |
| --- | --- |
| Original | `9da9934daa522a2e1413a4290ef0f10f48199fb2fad8d08c09e8456b4d34f456` |
| Field kit 2 | `7f048ced25a823d369f23ab3d4236668fcc58b2de0c389e27714e017470cab88` |
| Field kit 3 | `27d75a270bd6563b178a49a849553ae0ae088c7f7de9f187f2aa0338485934c6` |
| Field kit 4 | `04fcc1a1772eb4bfd8ce2f4b9a3874417d959b33dc186047c0a7d63e0e22ee09` |

Use the appropriate trusted digest with `--sha256`. The local build above can use the digest it just recorded. Append `--local-rebuild` only for a trusted local revision 4 build whose digest differs. That mode still requires the complete revised inventory and rejects mixed client and peer versions. The [benchmark runner](../harness/bench-kit/README.md) has its own exact pair checks.

```sh
archive_sha=$(cut -d ' ' -f 1 "$work/first/$file.sha256")
python3 -B check.py --archive "$work/first/$file" --sha256 "$archive_sha" \
  --out "$work/evidence" --trace
```

The check validates the archive members and checksums, then extracts twice to fresh directories, one with spaces. It runs all three demo options in each, checks the standalone peer and protocol catalog, inspects a generated metadata-only ZIP and rejects an incomplete ZIP. From revision 2 onward it also checks the workshop in text and JSON, pipes mixed outcomes into the planner, rejects a malformed report and verifies private, no-overwrite output. From revision 3 onward it checks all column counts and verifies that removing the tracker’s execute permission invalidates the kit. Revision 4 also checks the full sweep in text and JSON, all 104 individual names, malformed invocations, a wrong digest and a missing execute bit. In each disposable extraction it shortens the manifest and alters an instruction file to verify rejection. It removes those test copies and leaves a private `verification.json` report.

`--trace` additionally requires Linux `strace`. For each of the three runs under the path with spaces, the verifier expects four separate IPv4 loopback listeners and four matching local client connections. The test environment supplies a synthetic shell user and login name to avoid local account lookups by Bash. Missing values can trigger a local system name-service socket lookup. The four traced calls are socket creation, bind, listen and connect. The planner demo must produce no such calls. No packet bodies are captured. Omit `--trace` if tracing is unavailable.

## Revision 4 verification

Two clean offline builds on Linux x86_64 with Rust 1.100.1 produced identical
2,573,999-byte archives. Neither build opened a socket in the recorded traces.
The source for the client is [f188a2c](https://github.com/wrsrsh/open-app-initative/commit/f188a2c597f96919a53987155a616c1e96ed74c0).
All eight Rust executables matched the separately built files. They ran on
glibc 2.43. The highest required glibc symbol version was 2.34. The sweep also
has two weak references at 2.39.

| Program | SHA-256 |
| --- | --- |
| Client | `ccd01e76044ad128e9722e907238f0320771e5452a1c8df3e4a5b2150dc81fa8` |
| Local peer | `b4c78553a3387f80336a682439c22b95f0e9d8b2b8ca9be74539e56794d670fe` |
| Release sweep | `2517cd4b9605faf917a93678ef2cfdd018a104417a087bf2aa0a156edf21c9d1` |

All four archive pins passed the checker twice per archive, once under a path
with spaces. The regular demos still used twelve traced connections per kit.
In a separate trace of kit 4's JSON sweep, each of 792 listeners received its
expected connections, including the second connections for automatic version
selection. All 960 connects stayed on IPv4 or IPv6 loopback. The JSON matched
the source build byte for byte (SHA-256
`acb70923e2926e58688016c85a5db3d52926cafcdc537d6bb79f6a870d05ff18`).
The checker also ran the 104 `./demo --check RELEASE` commands shown on the
[offline page](../docs/results.html) in each extraction. It verified every line,
including the release, protocol, stage, replies, authentication stops and client
hash. In the traced extraction it checked each selector's own listener ports
and fresh client processes. Together the individual traces accounted for the
same 792 listeners and 960 connections as the single full run. These repeat the
same coverage.

The [kit measurements](../harness/bench-kit/README.md#field-kits-3-and-4)
use the short demo peer and exclude the release sweep.

## Revision 3 verification

The private Linux build of client [7f2dada](https://github.com/wrsrsh/open-app-initative/commit/7f2dadac936a4524f34123bf202b783f76f1a5da) used Rust 1.100.1, Python 3.14.4 and zlib 1.3.1. Two new target trees produced identical 2,275,616-byte archives. The second build ran under a socket trace with no calls. The executable hashes below matched the files used in the [loopback tests](../native-addon/COLUMNS.md).

| Program | SHA-256 |
| --- | --- |
| Client | `c4f043824f26d0ebf4589b49acba6641d59f568c6641018217019380281d0ca7` |
| Local peer | `5300c035359cfa63d006f3d7f91470f9e92f1dd022575773bb886cee85552f9d` |
| Column tracker | `f7919cd8afd996de9e4349b8d32f7d389dd5497aaf3f1eeab14920c9da3e900f` |
| Planner | `9b1482963c74ad3804599a9991e0c15784366c088b415e2478cd5fe5190e5b5e` |

The checker passed all three archive revisions with two fresh extractions per revision. Each archive passed six CLI sessions and the corresponding tamper checks. Each traced set used 12 loopback connections. In both kits that include the planner, its synthetic demo made zero socket calls. The [kit benchmark](../harness/bench-kit/README.md) times the client with its own matching peer. Its numbers exclude the display, planner and tracker.
