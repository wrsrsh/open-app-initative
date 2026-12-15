# Loopback verification · 15 December 2026

The release build from `main` at [02443f6](https://github.com/wrsrsh/open-app-initative/commit/02443f6014762da47da992fc73a32b4a4e52d4e0) matched the Linux decoder from [0ed7493](https://github.com/wrsrsh/open-app-initative/commit/0ed74938e7a608e1b863e6361fa9993ea6551c3e). The executable SHA-256 was `afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d`. Rust 1.100.1 produced that digest with the locked offline dependencies. The earlier Linux kit contains a different executable. All measurements on this page use the digest above. For the later build and its separate receipts see the [short-frame comparison](buffered-lengths.md).

The four crates passed 152 tests at intake, plus formatting and Clippy with warnings denied. The Rust demo verified 26 events, eight position replies and eight keepalive echoes on three sessions. At intake, the offline release explorer reproduced the saved 1,255-case aggregate byte for byte. The [current page](results.html) contains separate results for build `f188a2c`. Its seven browser checks from 320 to 1,440 pixels covered filtering, navigation, printing and offline use. The 104 release names still divide into 84 with Play entry, seven with early offline login and 13 with only a first reply. Each additional suite below has its own denominator.

## Protocol 39

The [focused greeting plan](../harness/greeting/README.md#protocol-39-first-replies) at [b92ad3d](https://github.com/wrsrsh/open-app-initative/commit/b92ad3d943e22c2f901cb4d6fdea0c186e2c214b) selects `1.3.1`, `1.3.2` and numeric `39` independently on IPv4 and IPv6. It passed **162/162** with no unexpected failures. Each row below includes the three selectors.

| Host | Complete challenges | Complete disconnects | Truncated prefixes | Slow replies | Connections |
| --- | ---: | ---: | ---: | ---: | ---: |
| `127.0.0.1` | 9 | 3 | 63 | 6 | 81 |
| `::1` | 9 | 3 | 63 | 6 | 81 |

All 24 successful first replies reported `response_sent: false`, `login: false` and `play: false`. The peer observed EOF with no additional byte. All 126 incomplete prefixes returned `UnexpectedEof`. All 12 delayed challenges and disconnect reasons returned `TimedOut` on one 1,800 ms budget. The peer observed closure 1,825–1,853 ms after its timing origin. Waiting for fragments never granted a new budget. Authentication challenges stop the exchange.

The unchanged baseline passed **284/284** with 131 connections on each family and 22 cases refused before connecting. The focused cases stay outside the primary 1,255. Neither a challenge nor a disconnect establishes a successful login.

## Independent server checks

The [audit changes](https://github.com/wrsrsh/open-app-initative/commit/52e3bea8cd410742d960224c0741388dbbb1cc37) bind receipts to a supplied executable digest. The saved reports and new runs passed their peer and socket checks. Both reviewers refused the earlier kit digest when applied to the new reports.

| Check | Pass / total | Unexpected failures | Connections | Evidence |
| --- | ---: | ---: | ---: | --- |
| [Quarry 1.9.6](../harness/independent-server/README.md) | 48 / 48 | 0 | 288 | 24 wire IDs on both IP families. 144 status pongs, 96 accepted joins including 48 reconnects, 48 expected full-server refusals, 144 positions, 144 echoes and 88 compressed sessions |
| [Published Node server](../harness/library-server/README.md) | 147 / 147 | 0 | 196 | 49 labels on 48 IDs. 49 status checks, 98 Play entries and position replies, 24 configurations, 147 exact echoes, 96 compression negotiations, 54 sessions with 294 deflated frames and 147 closed listeners |
| Node default timers | 6 / 6 | 0 | 8 | Four Play entries and six exact echoes. Gaps in the repeated run were 4.000454–4.005038 s, compared with 4.001950–4.020370 s in the earlier saved run |

The Quarry focus subset also passed 6/6 on IDs 4, 108 and 485. Node smoke passed 18/18 and advertised passed 90/90. The Node codec for 108 identifies a prerelease. Quarry checked the release format. These tests overlap each other and earlier Go fixtures. No public or retail server, account authentication, world, input or rendering was tested.

## Repeat with the private lab inputs

From `apps/openvoxel/interop`, use Bash on Linux with the already verified caches from the two server guides. The default digest identifies the original build. For the later rerun, set `export EXPECTED_SHA256=c4f043824f26d0ebf4589b49acba6641d59f568c6641018217019380281d0ca7` and `export cpus=4,5` first. Keep each new directory private.

```bash
set -euo pipefail
umask 077
ck="$(cd ../../../checkpoints && pwd)"
lab=$(mktemp -d "$ck/loopback.XXXXXXXX")
CLIENT="$PWD/target/release/voxel-link"
EXPECTED_SHA256=${EXPECTED_SHA256:-afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d}
cargo build --release --locked --offline --bin voxel-link
echo "$EXPECTED_SHA256  $CLIENT" | sha256sum -c -
h=harness/greeting
python3 -B -m unittest discover -s "$h" -v
cargo test --release --locked --offline --test early_cli --test legacy
sha256sum "$CLIENT"
for suite in protocol-39 baseline; do
  out="$lab/greeting-$suite"
  mkdir "$out"
  timeout 90s strace -f -qq -e signal=none -e trace=socket,bind,listen,connect -o "$out/network.log" python3 -B "$h/peer.py" --client "$CLIENT" --sha256 "$EXPECTED_SHA256" --suite "$suite" --report "$out/report.json"
  python3 -B "$h/audit.py" --suite "$suite" --sha256 "$EXPECTED_SHA256" "$out/report.json" "$out/network.log" > "$out/audit.json"
  cat "$out/audit.json"
done

d=harness/independent-server
cache="$ck/interop-independent-games"
out="$lab/quarry"
mkdir "$out"
python3 -B -m unittest discover -s "$d" -v
echo "8ea9fac650f35f2eec475d567caa5c4fadd47edecf06ee2df1453475d6d3f9ae  $cache/quarry-1.9.6.tar.gz" | sha256sum -c -
for suite in focus all; do
  base="$out/$suite"
  timeout 150s strace -f -qq -e trace=socket,bind,listen,connect -o "$base.trace" python3 -I -S -B "$d/run.py" --client "$CLIENT" --client-sha256 "$EXPECTED_SHA256" --archive "$cache/quarry-1.9.6.tar.gz" --site "$cache/site" --suite "$suite" --report "$base.json"
  python3 -I -S -B "$d/verify.py" --client-sha256 "$EXPECTED_SHA256" "$base.json" "$base.trace" > "$base.audit.json"
  cat "$base.audit.json"
done
sha256sum "$out"/*

unset NODE_OPTIONS DEBUG
d=harness/library-server
cpus=${cpus:-6,7}
out="$lab/node-verified"
mkdir "$out"
taskset -c "$cpus" node --test "$d/library.test.cjs"
export NODE_PATH="$ck/interop-peer-npm/node_modules" UV_THREADPOOL_SIZE=1
for suite in all defaults; do
  base="$out/$suite"
  taskset -c "$cpus" timeout 155s strace -f -qq -e trace=socket,bind,listen,connect -o "$base.network.log" node "$d/run.cjs" --client "$CLIENT" --client-sha256 "$EXPECTED_SHA256" --suite "$suite" --report "$base.json"
  taskset -c "$cpus" node "$d/audit.cjs" --client-sha256 "$EXPECTED_SHA256" "$base.json" "$base.network.log" > "$base.audit.json"
  cat "$base.audit.json"
done
sha256sum "$out"/*
```

The exact stored reports can be distinguished by their SHA-256 values. Fresh ports and timing fields change report bytes on a rerun.

| Report | SHA-256 |
| --- | --- |
| Protocol 39 | `edff22d4909e72adf2dc37a2b54bb139cdc03cae008b57edc2f5b62e52444b4d` |
| Greeting baseline | `4841be2e34385b121fdee146e12213a26af40ec5d26531bfc3196d7aa8a5ea6f` |
| Quarry all | `15a18092ceb16f71bb44c6838c1cd56cb9939457926ff04a05be19729ded5d0b` |
| Node all | `c450be527b379387ccb0233718e550ac7f40d20c54e2f78db44f2443a94951ce` |
| Node default timers | `1dea299b7f3360db8f52a974b1f35d4d9f1db362744c5f9337526692b1045afd` |
