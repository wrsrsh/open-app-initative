# Historical iOS test coverage

Run Python 3.11 or later from the repository root. The default audit covers the 18 iOS apps in `docs/checkpoints.json`. It reads checkpoint files in place and writes only to standard output.

```sh
python3 scripts/case_coverage.py
python3 scripts/case_coverage.py --app openflighty --app openroam
python3 scripts/case_coverage.py --json > /tmp/case-coverage.json
python3 scripts/case_coverage.py --declared-only --compact > /tmp/method-status.json
python3 -m unittest discover -s scripts/tests -p test_case_coverage.py
```

**A match establishes historical evidence only.** Source, app behavior and assertions can change without changing a test name or its labels. Verify the current build separately on a simulator or device. Methods from different runs cannot establish a single passing suite.

The command finds zero-argument tests in each Swift UI test class and its extensions. It reads literal labels, numbered helpers and fixed tours. Check `sourceWarnings` if a helper changes. The extractor recognizes a limited set of Swift expressions.

For each method the latest relevant attempt must have a passing individual XCTest log entry, consistent result counts, matching test selection and the exact set of current labels under that method. An empty selection gives credit only to methods named in the log. Named attachments must agree across the capture and comparison manifests, and local images and movies must match their SHA-256 digests. Extracted movie frames cannot replace XCTest attachments. A test with recognized assertions and no labels can match from its result alone within a verified run. These tests appear under **Log only**.

JSON includes per-app `counts`, `methods`, checkpoint issues and `retiredTests`. Use `remainingTests` for scheduling. Entries include the app, scheme, method, last run, observed duration in seconds when available, missing labels and priority. Priority increases numerically from 1 for a failure through partial captures, changed labels or ownership, unseen tests, skips, unknown evidence, frames requiring review and ambiguous source. Inspect review and source warnings before scheduling reruns.

Checkpoint discovery includes declared runs and direct numbered run folders, so a pending export can appear as unknown. Archived manifests can identify attempted tests. Missing individual logs, inconsistent metadata or unavailable media prevent a match. ZIP files remain unopened. Methods without identifiable attempts are unseen.

A failed test can have zero screenshots. A failure in an individual XCTest result stays visible when its run identity, selection and summary counts agree, even if the comparison file is still being generated or timing is unavailable. A missing log, absent timing or an excluded frame alone cannot establish a test failure.

## Offline review

Use `--declared-only` to exclude incoming run folders. The review generator can also pin the exact permitted runs from a publication snapshot.

```python
from case_coverage import audit, compact

allowed = {slug: row["runs"] for slug, row in checkpoints.items()}
report = audit(root, allowed_runs=allowed)
status = compact(report)
```

`allowed_runs` also accepts a flat set of run names. Only declared runs in the set are considered. An empty set permits none. Omitting the argument enables discovery. Restrict apps with `apps=["openroam"]` when needed.

`--compact` prints the same schema 1 object as `compact(report)`. It includes `scope`, `totals` and an `apps` mapping. Each app has `counts` and `methods`. Method fields are `test`, `state`, `lastRun`, `seconds`, `expected` and `verified`. A missing run or duration is null. The last two fields count expected labels and independently verified labels in that attempt, excluding flagged frames. A failed test can have verified attachments. Aggregate `matchedLabels` includes only complete passing methods. The compact export excludes labels, logs, paths and diagnostic text.
