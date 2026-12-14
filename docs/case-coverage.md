# Historical iOS test coverage

Run Python 3.11 or later from the repository root. The default audit covers the 18 iOS apps in `docs/checkpoints.json`. It reads checkpoint files in place and writes only to standard output.

```sh
python3 scripts/case_coverage.py
python3 scripts/case_coverage.py --app openflighty --app openroam
python3 scripts/case_coverage.py --json > /tmp/case-coverage.json
python3 -m unittest discover -s scripts/tests -p test_case_coverage.py
```

**A match establishes historical evidence only.** Source, app behavior and assertions can change without changing a test name or its labels. Verify the current build separately on a simulator or device. Methods from different runs cannot establish a single passing suite.

The command finds zero-argument tests in each Swift UI test class and its extensions. It reads literal labels, numbered helpers and fixed tours. Check `sourceWarnings` if a helper changes. The extractor recognizes a limited set of Swift expressions.

For each method the latest relevant attempt must have a passing individual XCTest log entry, consistent result counts, matching test selection and the exact set of current labels under that method. An empty selection gives credit only to methods named in the log. Named attachments must agree across the capture and comparison manifests, and local images and movies must match their SHA-256 digests. Extracted movie frames cannot replace XCTest attachments. A test with recognized assertions and no labels can match from its result alone within a verified run. These tests appear under **Log only**.

JSON includes per-app `counts`, `methods`, checkpoint issues and `retiredTests`. Use `remainingTests` for scheduling. Entries include the app, scheme, method, last run, observed duration in seconds when available, missing labels and priority. Priority increases numerically from 1 for a failure through partial captures, changed labels or ownership, unseen tests, skips, unknown evidence, frames requiring review and ambiguous source. Inspect review and source warnings before scheduling reruns.

Checkpoint discovery includes declared runs and direct numbered run folders, so a pending export can appear as unknown. Archived manifests can identify attempted tests. Missing individual logs, inconsistent metadata or unavailable media prevent a match. ZIP files remain unopened. Methods without identifiable attempts are unseen.
