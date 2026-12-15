# Voxel Link handoff

Paste the text below into the next coding session.

---

Take over **Voxel Link**, the independent Rust protocol client in [wrsrsh/open-app-initative](https://github.com/wrsrsh/open-app-initative), under `apps/openvoxel/interop`. My priority is high-performance interoperability with Java Edition servers across release generations. Keep the client free of Java and the JVM. Use Rust first. A native C++ dependency is acceptable only if it fills a demonstrated gap. Keep the client, server fixtures and any future original game separate. Use no copied game code or assets.

## Start here

Work on the Linux host `obl`, in `~/Developer/open-app-initative`. Use Rex with `-S obl` and explicit session and block targets when addressing a terminal. Discover the current targets first. Leave my Mac free of development terminals and simulators. No AWS rental is needed for this work.

Read the project instructions. Check the worktree and upstream before editing. Preserve other contributors’ changes. Start from current `main`. The tested decoder revision is [0ed7493](https://github.com/wrsrsh/open-app-initative/commit/0ed74938e7a608e1b863e6361fa9993ea6551c3e). Read `README.md`, `docs/protocols.md`, `docs/legacy.md`, `docs/play-entry.md` and `docs/session-events.md` in the client directory. Open `docs/results.html` offline to filter the 1,255 cases by release and inspect the evidence. The separate game in the parent directory is outside this task.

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

On the original Linux toolchain the tested client SHA-256 was `afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d`. Explain any mismatch before attributing old measurements to a new binary. The local demo should verify 26 events, eight position replies and eight keepalive echoes across three sessions.

## What works

- The 1,255-case matrix covers 104 stable release names. Of these, 84 reached Play entry on 53 wire IDs with position and keepalive replies, seven reached early offline login, and 13 stopped after a first reply. The matrix includes expected refusals and interruptions. ID 47 means different formats for 1.4.2 and 1.8.x.
- The published Node server library passed 147 checks across 49 codec labels on 48 IDs, plus six default-timer checks. Its codec for 108 is a prerelease. The independent Quarry suite passed 48 lifecycles across 24 IDs on IPv4 and IPv6, including 4, 108 and 485. It verified 96 accepted joins, 48 of them reconnects, and 48 expected full-server refusals. The Go fixture separately covers 776–778. These suites overlap. Do not add their totals to claim more supported releases.
- Everything ran against isolated loopback peers. No retail server, account login, playable world, input or rendering has been verified. Use only isolated servers on `obl` for now. Keep the numeric loopback restriction, timeouts, frame limits, integrity checks and refusal of authentication challenges intact.
- `native-addon` consumes telemetry. `mod-report` inspects archives without executing them. `mod-plan` evaluates declarations and missing providers. **Unmodified Fabric Loader, Sodium and OptiFine do not run.** Keep metadata recognition, native ports and original archive execution separate. Read `mod-report/published-artifacts.md` before making compatibility claims.

## What to do next

1. Start with **1.3.1, protocol 39**. Read `harness/greeting/README.md`, `harness/greeting/greeting_cases.py` and `tests/early_cli.rs`. The Python peer already checks a complete challenge and disconnect for 1.3.1 and 1.3.2. Its exhaustive truncations use ID 74 and its slow replies use ID 73. Extend those two checks to 39 in a separate focused run on IPv4 and IPv6. For each valid first reply, verify the client closes without sending any further bytes and reports `response_sent`, `login` and `play` as false. Keep authentication requests as a hard stop. Preserve the existing 284-case baseline. A passing first reply still counts only as a first reply.
2. Reproduce both server suites after changing the decoder. The saved reports for both suites already match the tested client digest. Follow `harness/independent-server/README.md` and `harness/library-server/README.md`. Supply the trusted client digest explicitly when a runner defaults to an older build. Inspect both peer receipts and socket audits. Store fresh results in new private directories.
3. Keep performance claims reproducible. The new decoder used 8.38–10.66% less CPU on repeated 2 KiB compressed traffic than `62c3d66` and 3.70–4.11% less on irregular 2 KiB traffic. Irregular 64 KiB results were inconclusive. Recheck that workload, plain traffic, memory and tail latency before another optimization. Preserve byte-for-byte parity and rejection behavior.
4. For mod support, produce a capability matrix for the actual artifacts. Identify which features can be implemented through original native extensions, and test one end to end. Explain any JVM-dependent requirement that conflicts with the zero-Java constraint. Never label an archive compatible solely because its manifest parses.

## Evidence and delivery

Private measurements are under the repository’s `checkpoints/` on `obl`. Use `interop-live-11`, `interop-early-05`, `interop-greeting-03`, `interop-secondary-05`, `interop-library-03`, `interop-independent-02` and `interop-compression-makers`. Preserve original runs. The existing Linux kit in `checkpoints/interop-kit-02/voxel-link-linux-x86_64` contains the earlier client from `62c3d66`. It supports `./demo` and `./demo --plan`. Match the hash in any report to its executable.

Commit and push every meaningful tested milestone. Before each commit, check `git config --global user.name`, `git config --global user.email`, `git var GIT_AUTHOR_IDENT`, `git var GIT_COMMITTER_IDENT` and `git config --get core.hooksPath` against the user’s instructions. Keep the identity guard enabled. Confirm the remote SHA after pushing. Keep binaries, test archives, raw traces, private recordings and credentials out of Git.

Update the Duskvale project in Linear’s Hug team as you go. Use the **Rust client interoperability** milestone, HUG-439 through HUG-443 and the [Rust client · Protocol test log](https://linear.app/taicu/document/rust-client-protocol-test-log-4b5d20c594c1). Record the commit, binary digest, exact command, pass and failure counts, before-and-after measurements and remaining limitations. Finish each session with a concrete next task and a clean record of what was actually tested.
