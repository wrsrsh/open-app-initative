# Verified release coverage

Run this reducer from the repository root after completing the [independent server](../README.md), [supplement](../SUPPLEMENT.md), [release-name](../aliases/README.md), [stress](../stress/README.md), [early](../legacy/README.md) and [timing](../performance/README.md) checks with one executable. Keep the original reports private.

```sh
h=apps/openvoxel/interop/harness/report
python3 -B "$h/collect.py" --live checkpoints/interop-live-07 \
  --early checkpoints/interop-early-01 \
  --timing checkpoints/interop-performance-series-02 \
  --out aggregate.json
python3 -B -m unittest discover -s "$h" -v
```

Use an unused destination. Supply `VOXEL_REPORT_DIR` pointing to a private copy of the checkpoint root to enable replay and disagreement tests on the listed directory names. Other run names are supported by the command line. It reads the following UTF-8 JSON files.

| Option | Files |
| --- | --- |
| `--live` | `versions.json` from the CLI, `peer.json`, `supplement.json`, `stress.json`, `aliases-final.json` |
| `--early` | `report.json`, `audit.json` |
| `--timing` | `report.json` |

The reducer compares the native client digest across every report that supplies one. It checks the early report against its audit, confirms the 108 schema overlap and keeps the two wire families numbered 47 separate. The status and echo checks use peer observations. Both explicit and automatic selection must succeed for every modern release. An immediate early echo is never counted as a Play entry. Every timeline and benchmark column comes from measured samples. Warmup cycles are excluded. The 50th, 95th and 99th percentiles are the 20th, 38th and 40th sorted values of each 40-sample group.

The current schema expects a passing baseline with 953 checks. That includes 144 independent, 18 supplementary, 359 stress, 294 label and 138 earlier exchanges. The timing samples are separate. A disagreement stops publication. Keep and investigate the original failing reports. They contain more information than the aggregate, including ephemeral port numbers and local fixture bytes. The output contains a SHA-256 fingerprint for each input, the binary digest, fixed category names, numbers and validated release labels.

A mapped release name is an alias within its protocol family. No game distribution was launched. The fixtures do not establish a real account login, rendering or compatibility with server-specific plugins.

## Additional cross-checks

The [independent Go peer](../secondary/README.md) contributes 18 cases on 26.2, 26.3 and 26.4. Its `report.json` and `audit.json` must identify the same client as the base set. Both IP families need one status, keepalive and disconnect case for each wire number. Check that all 18 session traces pass the Go peer verifier before reducing the reports.

With the [paired streaming comparison](../performance/STREAM.md) available, include the two files `reproduction-1024.json` and `reproduction-2048.json`. The two studies use 28 and 24 pairs. The reducer requires the same baseline and candidate, recomputes the medians and faster-pair counts, and checks the complete number of output lines. The timing comparisons are separate from the 971 protocol cases.

```sh
python3 -B apps/openvoxel/interop/harness/report/collect.py \
  --live checkpoints/interop-live-08 --early checkpoints/interop-early-02 \
  --timing checkpoints/interop-performance-series-03 \
  --secondary checkpoints/interop-secondary-02 \
  --stream checkpoints/interop-optim-notebooks/records \
  --out optimized.json
```

For all private replay tests set `VOXEL_REPORT_DIR` to a directory containing both the baseline and the additional named run directories. The independent summary can be circulated without the private trace logs or raw socket records.
