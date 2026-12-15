# Voxel Link handoff

Paste the text below into the next coding session.

---

Take over **Voxel Link**, the independent Rust protocol client in [wrsrsh/open-app-initative](https://github.com/wrsrsh/open-app-initative), under `apps/openvoxel/interop`. My priority is high-performance interoperability with Java Edition servers across release generations. Keep the client free of Java and the JVM. Use Rust first. A native C++ dependency is acceptable only if it fills a demonstrated gap. Keep the client, server fixtures and any future original game separate. Use no copied game code or assets.

## Start here

Work on the Linux host `obl`, in `~/Developer/open-app-initative`. Use Rex with `-S obl` and explicit session and block targets when addressing a terminal. Discover the current targets first. Leave my Mac free of development terminals and simulators. Run all development and testing on `obl`. No AWS rental is needed for this work.

Read the project instructions. Check the worktree and upstream before editing. Preserve other contributors’ changes. Start from current `main`. The measured client is [f188a2c](https://github.com/wrsrsh/open-app-initative/commit/f188a2c597f96919a53987155a616c1e96ed74c0). Read `README.md`, `docs/protocols.md`, `docs/legacy.md`, `docs/play-entry.md` and `docs/session-events.md` in the client directory. Open `docs/results.html` offline to filter the 1,255 cases by release and inspect the evidence. The separate game in the parent directory is outside this task.

Run this first with Bash on `obl`. The private lab already has the locked dependencies.

```bash
set -euo pipefail
cd ~/Developer/open-app-initative
git status --short --branch
git log -1 --oneline
cd apps/openvoxel/interop
for crate in . native-addon mod-report mod-plan
do
    (cd "$crate"
     cargo fmt --all -- --check
     cargo test --locked --offline --all-targets
     cargo clippy --locked --offline --all-targets -- -D warnings)
done
cargo build --release --locked --offline --bin voxel-link
sha256sum target/release/voxel-link
target/release/voxel-link versions --json
cargo run --release --locked --offline --quiet --example local_peer
```

Rust 1.100.1 on the Linux host produced SHA-256 `ccd01e76044ad128e9722e907238f0320771e5452a1c8df3e4a5b2150dc81fa8` for kit 4. The [verification guide](kit-4-validation.md) distinguishes the older decoder at `0ed7493`, the kit 3 reader at `7f2dada` and the intermediate profile validation build. Explain any mismatch before using historical measurements. The four crates passed 168 tests in each of debug and release. The local example verified 26 events, eight position replies and eight keepalive echoes across three sessions.

## What works

- The 1,255-case matrix covers 104 stable release names. Of these, 84 reached Play entry on 53 wire IDs with position and keepalive replies, seven reached early offline login, and 13 stopped after a first reply. The matrix includes expected refusals and interruptions. ID 47 means different formats for 1.4.2 and 1.8.x.
- The published Node server library passed 147 checks across 49 codec labels on 48 IDs, plus six default-timer checks. Its codec for 108 is a prerelease. The independent Quarry suite passed 48 lifecycles across 24 IDs on IPv4 and IPv6, including 4, 108 and 485. It verified 96 accepted joins, 48 of them reconnects, and 48 expected full-server refusals. The Go fixture separately covers 776–778. These suites overlap. Do not add their totals to claim more supported releases.
- The [separate protocol 39 run](../harness/greeting/README.md#protocol-39-first-replies) passed 162/162 on IPv4 and IPv6, including 126 incomplete prefixes and 12 timeouts. For all 24 complete replies, the peer verified EOF with no further bytes and the CLI reported three false flags. The original 284 greeting checks passed separately.
- The [protocol 47 comparison](../harness/greeting/PROTOCOL47.md) verified both handshakes, 154/154. Invalid local profiles now fail before status detection. The framed regression ran another 300 CLI processes, including eight with automatic detection and a shared deadline across status and compressed login. The [standalone Rust sweep](release-sweep.md) verified 792/792 outcomes on 960 connections. No authentication request received a reply. These are separate, overlapping checks.
- Everything ran against isolated loopback peers. No retail server, account login, playable world, input or rendering has been verified. Use only isolated servers on `obl` for now. Keep the numeric loopback restriction, timeouts, frame limits, integrity checks and refusal of authentication challenges intact.
- `native-addon` consumes telemetry. `mod-report` inspects archives without executing them. `mod-plan` evaluates declarations and missing providers. **Unmodified Fabric Loader, Sodium and OptiFine do not run.** Keep metadata recognition, native ports and original archive execution separate. Read `mod-report/published-artifacts.md` and the [capability matrix](../mod-report/capabilities.md). The [native column tracker](../native-addon/COLUMNS.md) passed 86/86 sessions on 53 IDs, including 30 planned interruptions. It only tracks coordinates.

## What to do next

1. Check how CPU placement affects the **protocol 47 first-echo tail**. Read the [settings and reply timings](packet-ids.md#settings-and-reply-timings), the [compression control](packet-ids.md#same-client-with-and-without-compression) and [the paired schedule](../harness/performance/ECHO.md). Use kit 4 on both sides of the comparison. Keep the current shared CPU set as a control and pin the client and peer to separate physical cores in the other arm. Reverse the CPU assignment halfway through. Check identical application messages, ordered replies, EOF, RSS and first-echo p99. Record scheduling delays independently before attributing time to the decoder or changing it.
2. Keep the [offline release report](results.html) attached to its executable. For any client change, run the four crates and [both server suites](kit-4-validation.md#repeat-the-checks) with the new trusted digest. Audit sockets and receipts in fresh private directories. Keep the 284 greetings, the 162 protocol 39 checks and the 154 protocol 47 checks separate. Run `cargo test --release --locked --offline --test auth_frames` and check all 104 kit selectors after packaging.
3. Before another optimization, compare against `f188a2c` directly. Kit 4 used less scheduled CPU on plain 17-byte and repeated 2 KiB bodies than kit 3. It used more on irregular 2 KiB, repeated 64 KiB and streamed output. Plain 4 KiB and irregular 64 KiB were inconclusive. Recheck each workload, peak RSS and p99. The [offline parity tool](../harness/transport-bench/README.md#replay-the-kit-3-and-4-codecs-offline) reproduces the pinned historical pair. Keep its reference hashes intact and add a new reviewed pair for new code.

## Evidence and delivery

Private runs are under `checkpoints/` on `obl`. Use `interop-end-to-end-20261215/shipped` for the measured client and current receipts, including `endurance-sealed`, and the [report guide](../harness/report/README.md#reproduce-the-current-page) for the embedded aggregate. The [study](packet-ids.md#replay-and-repeat) gives exact timing inputs. Verify the private measurements from `checkpoints/` using `sha256sum --quiet -c interop-end-to-end-20261215/DELIVERY.sha256`. Compare the manifest's own SHA-256 with the value in the Linear log. Keep the session's scripts, hashes and logs. Earlier or rejected prototypes have different digests.

Preserve `interop-live-11`, `interop-early-05`, `interop-greeting-03`, `interop-secondary-05`, `interop-library-03`, `interop-independent-02`, `interop-compression-makers`, `interop-session-20261215` and all four kit recordings. The [installed kit](../kit/README.md) at `checkpoints/interop-kit-04/voxel-link-linux-x86_64` contains the current client, two Rust peers, native observers and archive tools. Run `./verify`, `./demo`, `./demo --plan`, `./demo --check 1.3.1` and `./demo --all`. The archive SHA-256 is `04fcc1a1772eb4bfd8ce2f4b9a3874417d959b33dc186047c0a7d63e0e22ee09`.

Commit and push every meaningful tested milestone. Before each commit, check `git config --global user.name`, `git config --global user.email`, `git var GIT_AUTHOR_IDENT`, `git var GIT_COMMITTER_IDENT` and `git config --get core.hooksPath` against the user’s instructions. Keep the identity guard enabled. Confirm the remote SHA after pushing. Keep binaries, test archives, raw traces, private recordings and credentials out of Git.

Update the Duskvale project in Linear’s Hug team as you go. Use the **Rust client interoperability** milestone, HUG-439 through HUG-443 and the [Rust client · Protocol test log](https://linear.app/taicu/document/rust-client-protocol-test-log-4b5d20c594c1). Record the commit, binary digest, exact command, pass and failure counts, before-and-after measurements and remaining limitations. Finish each session with a concrete next task and a clean record of what was actually tested.
