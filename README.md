# Open Apps Initiative

Five native iPhone apps share a SwiftUI workspace and an evidence collection pipeline. Each app has a narrated reference guide, a backlog in the Hug team, and a review issue containing recordings and measured comparisons from an EC2 Mac. These are independent implementations in progress. The [verification history](docs/verification.md) lists which tests ran, which screens matched and where each run stopped.

| App and guide | Reference material | Project | Captures |
| --- | --- | --- | --- |
| [OpenFlighty](apps/openflighty/docs/atlas.md) | Flighty product images, films and historical views | [Project](https://linear.app/taicu/project/openflighty-3b04fd19a4c5) | [HUG-300](https://linear.app/taicu/issue/HUG-300) |
| [OpenPhotos](apps/openphotos/docs/atlas.md) | 128 screens, 52 flows, separate stock Photos captures | [Project](https://linear.app/taicu/project/openphotos-938f463981ab) | [HUG-176](https://linear.app/taicu/issue/HUG-176) |
| [OpenAppleBooks](apps/openapplebooks/docs/atlas.md) | 273 screens, 82 flows | [Project](https://linear.app/taicu/project/openapplebooks-5b4f54c0a142) | [HUG-205](https://linear.app/taicu/issue/HUG-205) |
| [OpenHeadspace](apps/openheadspace/docs/atlas.md) | 240 screens, 59 flows | [Project](https://linear.app/taicu/project/openheadspace-22f1a6a05c4d) | [HUG-231](https://linear.app/taicu/issue/HUG-231) |
| [OpenFlo](apps/openflo/docs/atlas.md) | 358 screens, 70 flows | [Project](https://linear.app/taicu/project/openflo-44e4d08a8a3a) | [HUG-301](https://linear.app/taicu/issue/HUG-301) |

The four indexed Mobbin collections contain 999 screens and 263 flows. The [project catalog](docs/projects.json) identifies the original publishers, design intent, scope and public research sources. Flighty has no verified complete Mobbin collection in this study. Its [checkpoint map](apps/openflighty/references/checkpoints.json) distinguishes comparable views from contextual material.

## Workspace

The [XcodeGen specification](project.yml) defines the iOS 26 deployment target, all five schemes, UI tests and app extensions. The generated Xcode project stays out of Git. The test machine uses Xcode 27.2, an iPhone 15 Pro running iOS 27.2, and a fixed portrait viewport of 393 × 852 points.

Use the designated EC2 Mac for builds, simulators and media work. On that host, prepare the workspace with XcodeGen, FFmpeg, Python 3.13 and either uv or venv available.

```sh
scripts/bootstrap.sh
xcodegen generate --spec project.yml
.venv/bin/python -m unittest discover -s scripts/tests -v
.venv/bin/python scripts/linear_sync.py
```

The bootstrap script creates a root environment and one environment per app. The last command exports the plan to `checkpoints/linear/` without contacting Linear. Publishing uses an authorized MCP session scoped to Hug. No account sessions belong in this repository.

## Reviewing a run

1. On the designated host, supply `OPENAPPS_INSTANCE_ID`, the exact simulator UUID in `OPENAPPS_UDID`, and a unique `OPENAPPS_RUN` such as `photos-04`. Run [the AWS test driver](scripts/run_aws_tests.sh) with the scheme followed by any individual XCTest methods. It checks the host identity before booting a device.
2. Pass the resulting run directory to [checkpoint_bundle.py](scripts/checkpoint_bundle.py) to collect named XCTest attachments and hash the media. Diagnostic screenshots stay separate. Failed tests keep their recordings. For a held drag, the [gesture extractor](scripts/held_gestures.py) takes one predefined movie frame between two consecutive checkpoints in a single test. Its source, timestamp, frame number and recording hash travel with the frame. Check the lifted row against the recording before publishing.
3. On the analysis machine, run `.venv/bin/python scripts/align_recording.py "checkpoints/$OPENAPPS_RUN" --apply`. This matches the app’s own stills to its recording before any reference comparison. It keeps the raw manifest in `capture-original.json`, preserves the original video and timestamps, and exports the timing error and review flags for each screenshot. A still with more than 10 gray levels of mean error keeps its screen score and loses its video link. Motion and issue clips skip uncertain anchors and clock jumps over a second. Review held drags again after alignment.
4. Run `.venv/bin/python scripts/compare.py "checkpoints/$OPENAPPS_RUN" --bundle --motion` with the corresponding private reference cache available. Open the resulting `index.html` to move between frames, jump into the recording and inspect gaps in each sequence.
5. The [issue evidence tool](scripts/issue_evidence.py) uses verified issue links to extract continuous sections of one test. Inspect the resulting clips before uploading. Only the app captures, their scores and source links belong in review bundles.

The [comparison method](scripts/compare.py) uses explicit pairings. The visual score combines 70% luminance structural similarity and 30% RGB agreement. Unpaired screens have no similarity score. A complete ordered flow requires every expected step in order in one test. Missing steps contribute zero to the ordered score. [Motion analysis](scripts/motion.py) measures frame changes and elapsed time separately. A close visual match cannot establish navigation behavior, accessibility or data accuracy.

## Scope and provenance

- Flight tracking distinguishes scheduled estimates and examples from provider observations. No booking credentials are bundled.
- OpenPhotos uses an isolated library and [credited example media](apps/openphotos/docs/credits.md). Shared albums and folder copies have different semantics from iCloud collaboration.
- OpenAppleBooks includes [credited editions and recordings](apps/openapplebooks/docs/credits.md). It has no paid storefront or Apple account connection.
- OpenHeadspace uses original recorded practice material and local reflections. Its care walkthrough uses fictional intake and appointment details.
- OpenFlo keeps journal data on the device. Predictions are estimates. Its assistant, partner and community demonstrations use controlled data. [Acquisition notes](apps/openflo/references/binary.json) identify the first-party web artifacts available for inspection.

Public source indexes and attachment mappings are tracked. Acquired application packages, signed-in screen archives, diagnostic bundles, private native captures and access tokens remain outside Git. Some guide links require a Mobbin or Hug account.
