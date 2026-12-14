# Compare progress delivery

Run this from the crate root on Linux with Python 3.9+, memory file descriptors
and two available CPUs. Supply two trusted `voxel-link` executables built from
the revisions being compared. Use the same Rust toolchain, target and profile
for both builds. Save each executable separately before building the next.

```sh
cargo build --locked --offline --release --bin voxel-link
cargo test --locked --offline --release --test stream_parity
python3 harness/performance/stream_pair.py "$BEFORE" "$AFTER" --pairs 28 --rounds 1024 > stream-comparison.json
```

The script opens an ephemeral IPv4 loopback listener for each CLI process.
A synthetic protocol 47 peer sends one position and one signed keepalive
per round in groups of up to 32. It checks each reply, then disconnects.
The client writes all output to a memory file. The script checks line order,
counts, timing monotonicity and the SHA-256 of every complete trace with
only `session_us` normalized. Differences fail the run.

The first two available CPUs run the peer and client separately. To select
another pair, pass `--cpus PEER CLIENT` with two distinct allowed indices.
After warming up each binary and mode once, the runner alternates binary
order and rotates mode order. It accepts 2–32 pairs (even) and 64–2048 rounds.

The JSON contains both binary hashes, output hashes, samples and medians.
`session_us` comes from the last CLI report. `cpu_us` covers the whole child
process. `gap_p95_us` summarizes adjacent progress timestamps per run.
Negative changes mean shorter times. Check `pairs_lower_after` for consistency
and `--json` for background variation. The measured workload excludes slow
consumer delays. The separate Rust regression checks byte output through both
immediate and delayed pipe readers.
