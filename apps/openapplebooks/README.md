# OpenAppleBooks

A native iPhone reading app with a device-local catalog, EPUB and PDF readers, audiobook playback, search, collections, highlights and reading goals. The included library uses Standard Ebooks and LibriVox editions. This independent implementation has no Apple account connection or paid purchases.

## Start here

- [The screen atlas](docs/atlas.md) narrates all 273 reference frames and indexes 82 recorded paths. Its [capture index](docs/atlas.md#capture-index) separates the baseline test from supplementary branches.
- [The project backlog](docs/issues.json) contains six milestones and 29 issues with direct links to the relevant recordings and screens.
- [Credits](docs/credits.md) identify the books, recordings, portrait and original app icon. [Static bundle evidence](docs/rea.json) records which macOS edition was inspected.

## Build and checks

The shared [XcodeGen specification](../../project.yml) defines the `OpenAppleBooks` scheme and `OpenAppleBooksUITests` target. The scheme requires an iOS 26 or newer iPhone SDK and uses Swift 5 language mode. Source files and application resources live under [Sources](Sources). The reference archive is outside the target.

From this directory, run the repository-only validation with `python3 verify.py`. Add `--require-images` when the complete local Mobbin archive is available. This checks all media hashes, EPUB spine structure, the 61-track table, app icon format, screen and flow links, issue coverage and exact screenshot attachment names. No device is required.

Use the designated AWS Mac for simulator runs. Run the entire `OpenAppleBooksUITests` class, then use individual methods to investigate failures. Keep each result bundle, including failed steps. The [capture index](docs/atlas.md#capture-index) lists every method, checkpoint name and reference. The verifier checks the [baseline pairs](docs/pairs.json), [direct captures](docs/extra-pairs.json) and [numbered checkpoints](docs/study-pairs.json). Run `python3 verify.py --refresh-index` after editing named checkpoints and verify the generated changes.

The test harness uses an isolated preference suite and the bundled media. It never enters a real Apple ID or makes a purchase. The assertions check actions and persisted state. Pixel comparisons and the number of attachments actually captured must come from the resulting AWS evidence.

## Reading and listening

Open a book in the Book Store to sample it or add the included edition with Get. In a book, tap the center to show controls, tap a margin or swipe to turn pages, and open the lower-right menu for contents, bookmarks, search and themes. Selecting text offers annotation actions. The Library overflow can import an unprotected EPUB, plain text, PDF or playable local audio file. Imports create a private copy. Removing one never deletes the source file.

The library starts empty. Use Add Starter Books for three free editions or browse the Book Store and Audiobooks tabs. Opening an acquired book or recording adds it to Continue. The included Pride and Prejudice narration has 61 chapters. Chapters 1, 2 and 5 are bundled for offline use. Additional chapters come from the Internet Archive when selected or reached during playback. Three short stories are available entirely offline. Account → Offline Chapters manages the downloaded extras.

## Reading widgets

The app embeds the `OpenAppleBooksWidgets` extension. Open Account → Reading Widgets for previews and progress settings. Progress sharing starts off. A signed device build requires the same app group on both targets. The gallery exercises the layout with sample books. A physical device is needed to check the signed installation, refresh schedule and links from pinned widgets.

Run `swiftc Sources/ReadingWidgetModel.swift Tests/WidgetChecks.swift -o /tmp/openbooks-widget-checks && /tmp/openbooks-widget-checks` to check weekly boundaries, daylight saving time and link validation with Swift.

## Charts

Book Store and Audiobooks each include a ranked overview, a full list and genre shelves. Top Free uses the order of the bundled catalog. Highest Rated uses the reader’s own ratings and keeps catalog order for ties. Recently Read follows the active profile’s reading history. A hidden title or private import never contributes to a chart.

Run `swiftc Sources/ChartSelection.swift Tests/ChartChecks.swift -o /tmp/openbooks-charts && /tmp/openbooks-charts` in the app directory to check rankings, filtering and privacy cases.

## Scope

The catalog, editorial lists and reading-club prompts use independent content. Reviews are private with a local revision history. Hidden titles are a reversible organizational preference. Advanced publisher styles, interactive or protected EPUBs, commercial storefront data, iCloud synchronization, Apple ID authentication and gift redemption remain outside this build. Local guest switching and book cards for free titles use separate data. The atlas documents those reference paths so their status stays explicit.
