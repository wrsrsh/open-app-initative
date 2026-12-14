#!/bin/sh
# Run from the interop directory on Linux with cached dependencies and GNU time.
set -eu
umask 077
export LC_ALL=C
test "$#" -eq 1 || { echo 'Usage: sh harness/measure.sh NEW_OUTPUT_FOLDER' >&2; exit 2; }
test -x /usr/bin/time && test -f examples/wire_bench.rs && test -f src/wire.rs
out=$1
mkdir -m 700 -- "$out"
out=$(cd -- "$out" && pwd)
cargo build --release --offline --locked --example wire_bench
cp "${CARGO_TARGET_DIR:-target}/release/examples/wire_bench" "$out/wire_bench"
(
    rustc -Vv
    cargo -V
    git rev-parse HEAD
    grep -m1 -E 'model name|CPU implementer' /proc/cpuinfo
    grep Cpus_allowed_list /proc/self/status
    sha256sum src/wire.rs examples/wire_bench.rs Cargo.lock Cargo.toml
    cd "$out"
    sha256sum wire_bench
    for n in 1 2 3 4 5; do
        /usr/bin/time -v -o "time-$n.txt" ./wire_bench >"run-$n.json"
    done
) > "$out/build.txt"
python3 harness/metrics.py "$out"
