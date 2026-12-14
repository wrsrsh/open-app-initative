# Review all 20 projects on one machine

The private workbench connects an app's portable checks with the screen and recording history available on the review machine. A new iOS recording still needs Xcode on a Mac. A green source log alone tells you nothing about a fresh iOS launch.

## Run from the repository root

Use the project Python environment, Python 3.11 or later, FFmpeg with ffprobe and enough space for local recordings. A review without `--check` needs no Rust or Swift compiler. Keep `checkpoints` private. The HTML links to files in place and contains internal issue numbers and test names.

```sh
rev=$(git rev-parse HEAD)
.venv/bin/python scripts/portfolio.py \
    --source "$PWD" --revision "$rev" \
    --reference-apps "$PWD/apps" \
    --out "$PWD/checkpoints/review-$(date -u +%Y%m%dT%H%M%SZ)"
```

The revision labels the input. To keep work in progress out of a recorded review, prepare a clean snapshot and use the same revision when rendering the report. Run this from a trusted checkout. These checks run repository code.

```sh
set -eu
umask 077
rev=$(git rev-parse HEAD)
mkdir -p .work checkpoints
src=$(mktemp -d "$PWD/.work/portfolio.XXXXXXXX")
git archive "$rev" apps scripts docs/projects.json docs/checkpoints.json docs/hug.json project.yml > "$src/snapshot.tar"
tar -xf "$src/snapshot.tar" -C "$src"
ln -s "$PWD/checkpoints" "$src/checkpoints"
export OPENAPPS_GAME_ENV="$PWD/apps"
.venv/bin/python "$src/scripts/portfolio.py" \
    --source "$src" --revision "$rev" --check \
    --reference-apps "$PWD/apps" \
    --out "$PWD/checkpoints/check-$(date -u +%Y%m%dT%H%M%SZ)"
```

Use a new output directory each time. Select a smaller set with repeated `--app` arguments such as `--app openflighty --app openphotos`. Leave them out to start a worker per project together. The index appears when the first worker finishes. Refresh it as other projects arrive. The final summary and process exit code report any source failure or missing evidence.

The portable pass parses each iOS app, its UI test sources and available widget sources. Each app runs its model checks, including the Photos crop and slideshow calculations, Flo journal dates and local previews, and Headspace playback deadlines and breathing cues. For the two original Rust games it runs native and WebAssembly checks and records a browser playthrough. Prepare the Swift compiler, Rust toolchain including the WebAssembly target, cached Cargo dependencies, Make and the Chromium installation used by each game's Python environment first. Cargo runs offline. Each game compiles one job at a time.

## Review a result

1. Open `index.html` in the output directory. Each project links to its own source log, JSON report and Hug project.
2. Start with the latest observation per label, or select all observations to see the earlier runs. Search by test, screen, recording, reference number or issue. Sorting a list does not change a pairing.
3. Use **Compare** to open the reference and current screen. **Overlay** lets you move between the two with the keyboard or the opacity slider. The overlay preserves each image's proportions. Open each file for a full-resolution view. Escape closes the comparison.
4. **Compare builds** is available for a previous measured version when no local reference image is linked. The difference compares the same label, reference identifier and reference checksum across runs. A blank score means no comparable frame was recorded.
5. **Play here** links to the recorded time of the state. If a screenshot and movie frame do not line up, the still remains available without a time link. A verified upright iPad presentation can replace sideways media in this view. Its score and timing still come from the original recording.
6. For an original game, look for **Current build** to review the fresh browser test. **Play session** opens its recording. Older release checks and portable builds are listed separately. The games do not receive visual similarity scores.

Only the runs listed in `docs/checkpoints.json` are included in the historical iOS pass. A source file arriving later or a single passing retest does not convert older failures into passes. A matching reference checksum can occur on multiple archive screens. The number of unique reference files can therefore be smaller than the number of distinct screen IDs.

## If the report flags a problem

Keep the original evidence. Check the run name and app, private screenshot paths, movie and issue manifest. The workbench verifies the SHA-256 of each screen and movie and checks ticket ownership and attachment hashes. Supply `--reference-apps` only for a trusted local directory containing that project's own references. The workbench never downloads missing references. A missing reference leaves a source link or prior build available where possible.

For a retained original, follow [the restore instructions](originals.md). A full-resolution recording or Xcode result archive has its own checksum. It cannot stand in for a differently encoded review movie. Restore the exact review export when repairing a missing link.
