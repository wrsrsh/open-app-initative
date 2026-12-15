# Voxel Link handoff

Paste the text below into the next coding session.

---

Take over **Voxel Link**, the independent Rust protocol client in [wrsrsh/open-app-initative](https://github.com/wrsrsh/open-app-initative), under `apps/openvoxel/interop`. My priority is high-performance interoperability with Java Edition servers across release generations. Keep the client free of Java and the JVM. Use Rust first. A native C++ dependency is acceptable only if it fills a demonstrated gap. Keep the client, server fixtures and any future original game separate. Use no copied game code or assets.

## Start here

Work on the Linux host `obl`, in `~/Developer/open-app-initative`. Use Rex with `-S obl` and explicit session and block targets when addressing a terminal. Discover the current targets first. Leave my Mac free of development terminals and simulators. No AWS rental is needed for this work.

Read the project instructions. Check the worktree and upstream before editing. Preserve other contributors’ changes. Start from current `main`. The measured reader is [7f2dada](https://github.com/wrsrsh/open-app-initative/commit/7f2dadac936a4524f34123bf202b783f76f1a5da). Read `README.md`, `docs/protocols.md`, `docs/legacy.md`, `docs/play-entry.md` and `docs/session-events.md` in the client directory. Open `docs/results.html` offline to filter the 1,255 cases by release and inspect the evidence. The separate game in the parent directory is outside this task.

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

Rust 1.100.1 on the Linux host built the tested reader with SHA-256 `c4f043824f26d0ebf4589b49acba6641d59f568c6641018217019380281d0ca7`. The earlier decoder at `0ed7493` has digest `afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d`. It matched exactly before the reader changed. Explain any further mismatch before using earlier measurements. The local demo should verify 26 events, eight position replies and eight keepalive echoes across three sessions.

## What works

- The 1,255-case matrix covers 104 stable release names. Of these, 84 reached Play entry on 53 wire IDs with position and keepalive replies, seven reached early offline login, and 13 stopped after a first reply. The matrix includes expected refusals and interruptions. ID 47 means different formats for 1.4.2 and 1.8.x.
- The published Node server library passed 147 checks across 49 codec labels on 48 IDs, plus six default-timer checks. Its codec for 108 is a prerelease. The independent Quarry suite passed 48 lifecycles across 24 IDs on IPv4 and IPv6, including 4, 108 and 485. It verified 96 accepted joins, 48 of them reconnects, and 48 expected full-server refusals. The Go fixture separately covers 776–778. These suites overlap. Do not add their totals to claim more supported releases.
- The [separate protocol 39 run](../harness/greeting/README.md#protocol-39-first-replies) passed 162/162 on IPv4 and IPv6, including 126 incomplete prefixes and 12 timeouts. For all 24 complete replies, the peer verified EOF with no further bytes and the CLI reported three false flags. The original 284 greeting checks passed separately.
- Everything ran against isolated loopback peers. No retail server, account login, playable world, input or rendering has been verified. Use only isolated servers on `obl` for now. Keep the numeric loopback restriction, timeouts, frame limits, integrity checks and refusal of authentication challenges intact.
- `native-addon` consumes telemetry. `mod-report` inspects archives without executing them. `mod-plan` evaluates declarations and missing providers. **Unmodified Fabric Loader, Sodium and OptiFine do not run.** Keep metadata recognition, native ports and original archive execution separate. Read `mod-report/published-artifacts.md` and the [capability matrix](../mod-report/capabilities.md). The [native column tracker](../native-addon/COLUMNS.md) passed 86/86 sessions on 53 IDs, including 30 planned interruptions. It only tracks coordinates.

## What to do next

1. Test the two meanings of **protocol 47** in a focused dual-stack run. Read `tests/early_cli.rs`, `harness/greeting/greeting_cases.py`, `harness/aliases/README.md` and `docs/legacy.md`. At present the catalog and mode checks cover the split. Add a paired wire check with a fresh listener for each selector. Verify that `legacy-greeting --protocol 47` and `1.4.2` use the same early handshake, while `join --protocol 47` and `1.8.8` use modern framing. Compare the actual first bytes recorded by each peer with its expected wire format. The legacy peer must still see EOF with no authentication response. For incompatible named selectors, verify no connection. Keep this report separate from the 284 and 162 greeting plans.
2. Keep the [validated release report](results.html) attached to its executable. If client code changes, rerun both server suites with the trusted digest explicitly, verify both receipts and socket audits, and retain separate private run directories. The [reader study](buffered-lengths.md) links replay commands and build pins.
3. Recheck performance against `7f2dada` before taking another optimization. Compared with `0ed7493`, it used 5.81–5.90% less scheduled CPU on plain 17-byte bodies. Irregular 64 KiB and streaming were inconclusive. Use the [peer timing windows](../harness/performance/README.md#locate-long-sessions) to check long sessions. For protocol 778, compare the standard schedule with the [focused first-echo study](../harness/performance/ECHO.md). Require byte parity and identical rejection behavior. The [older decoder study](decoder-study.md) covers the separate `62c3d66` comparison.

## Evidence and delivery

Private runs are under `checkpoints/` on `obl`. The current set is in `interop-session-20261215/frame-study/next-evidence`. The [report guide](../harness/report/README.md#reproduce-the-current-page) rebuilds the embedded aggregate. Use the session's `next-confirm`, `next-sessions`, `next-cold`, `next-cold-cross`, `next-echo` and `windows-final` for performance evidence. The dated session directory retains the scripts and logs. Some pilot runs used rejected prototypes. Never mix their reports with the measured reader.

Preserve the original `interop-live-11`, `interop-early-05`, `interop-greeting-03`, `interop-secondary-05`, `interop-library-03`, `interop-independent-02` and `interop-compression-makers`. The [offline kit](../kit/README.md) at `checkpoints/interop-kit-03/voxel-link-linux-x86_64` contains the measured reader and column tracker. Run `./verify`, `./demo` and `./demo --plan`. The archive SHA-256 is `27d75a270bd6563b178a49a849553ae0ae088c7f7de9f187f2aa0338485934c6`. The intact earlier kit 2 contains the client from `62c3d66`.

Commit and push every meaningful tested milestone. Before each commit, check `git config --global user.name`, `git config --global user.email`, `git var GIT_AUTHOR_IDENT`, `git var GIT_COMMITTER_IDENT` and `git config --get core.hooksPath` against the user’s instructions. Keep the identity guard enabled. Confirm the remote SHA after pushing. Keep binaries, test archives, raw traces, private recordings and credentials out of Git.

Update the Duskvale project in Linear’s Hug team as you go. Use the **Rust client interoperability** milestone, HUG-439 through HUG-443 and the [Rust client · Protocol test log](https://linear.app/taicu/document/rust-client-protocol-test-log-4b5d20c594c1). Record the commit, binary digest, exact command, pass and failure counts, before-and-after measurements and remaining limitations. Finish each session with a concrete next task and a clean record of what was actually tested.
