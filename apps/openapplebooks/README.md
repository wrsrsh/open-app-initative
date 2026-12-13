# OpenAppleBooks

A native iPhone reading app with a device-local catalog, EPUB and PDF readers, audiobook playback, search, collections, highlights and reading goals. The included library uses Standard Ebooks and LibriVox editions. This independent implementation has no Apple account connection or paid purchases.

## Start here

- [The screen atlas](docs/atlas.md) narrates all 273 reference frames and indexes 82 recorded paths. Its [capture index](docs/atlas.md#capture-index) separates the baseline test from supplementary branches.
- [The project backlog](docs/issues.json) contains six milestones and 29 issues with direct links to the relevant recordings and screens.
- [Credits](docs/credits.md) identify the books, recordings, portrait and original app icon. [Static bundle evidence](docs/rea.json) records which macOS edition was inspected.

## Build and checks

The shared [XcodeGen specification](../../project.yml) defines the `OpenAppleBooks` scheme and `OpenAppleBooksUITests` target. The scheme requires an iOS 26 or newer iPhone SDK and uses Swift 5 language mode. Source files and application resources live under [Sources](Sources). The reference archive is outside the target.

From this directory, run the repository-only validation with `python3 verify.py`. Add `--require-images` when the complete local Mobbin archive is available. This checks all media hashes, EPUB spine structure, the 61-track table, app icon format, screen and flow links, issue coverage and exact screenshot attachment names. No device is required.

Use the designated AWS Mac for simulator runs. Keep a separate result bundle for each method and retain failures alongside successful screenshots.

| XCTest method inside `OpenAppleBooksUITests` | Mapping | Planned captures |
| --- | --- | --- |
| `testCheckpoints` | [pairs.json](docs/pairs.json) | 33 |
| `testSupplementaryCheckpoints` | [extra-pairs.json](docs/extra-pairs.json) | 83 |

The test harness uses an isolated preference suite and the bundled media. It never enters a real Apple ID or makes a purchase. The assertions check actions and persisted state. Pixel comparisons and the number of attachments actually captured must come from the resulting AWS evidence.

## Reading and listening

Open a book in the Book Store to sample it or add the included edition with Get. In a book, tap the center to show controls, tap a margin or swipe to turn pages, and open the lower-right menu for contents, bookmarks, search and themes. Selecting text offers annotation actions. The Library overflow can import an unprotected EPUB, plain text, PDF or playable local audio file. Imports create a private copy. Removing one never deletes the source file.

Continue opens the included Pride and Prejudice narration. Chapters 1, 2 and 5 are bundled for offline use. Additional chapters come from the Internet Archive when selected or reached during playback. Three short stories are available entirely offline. Account → Offline Chapters manages the downloaded extras.

## Scope

The catalog, editorial lists and reading-club prompts use independent content. Reviews are private with a local revision history. Hidden titles are a reversible organizational preference. Advanced publisher styles, interactive or protected EPUBs, commercial storefront data, iCloud synchronization, identity, gift redemption and a widget extension remain outside this build. The atlas documents those reference paths so their status stays explicit.
