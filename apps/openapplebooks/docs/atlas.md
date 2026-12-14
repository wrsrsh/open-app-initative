# OpenAppleBooks

## Reference and reconstruction guide

This guide follows an iPhone reader from opening Books for the first time to reading, listening, catalog discovery and library maintenance. For a single reported problem, open the [flow index](#flow-index), follow the numbered frame to its description and use the Mobbin or local PNG link to inspect the original. The [capture index](#capture-index) maps test attachments to the visual reference they are intended to approximate.

| Field | Value |
| --- | --- |
| Reference | [Apple Books for iPhone](https://apps.apple.com/us/app/apple-books/id364709193), by Apple Inc. |
| Catalog listing | Apple ID 364709193 · bundle `com.apple.iBooks` · version 8.17 · release 26 October 2026 in the [listing snapshot](../references/listing.json) |
| Visual baseline | [November 2026 screenshots](https://mobbin.com/apps/apple-books-ios-67f29e36-ec97-4a65-8e57-ae5595d1223e/c1854bd2-e0bb-4490-bca9-51483f907063/screens) and [flow recordings](https://mobbin.com/apps/apple-books-ios-67f29e36-ec97-4a65-8e57-ae5595d1223e/c1854bd2-e0bb-4490-bca9-51483f907063/flows) |
| Corpus | 273 numbered screens, 82 flows, 347 frame placements including repeat visits |
| Open implementation | `OpenAppleBooks` · `org.openapps.OpenAppleBooks` · iPhone · iOS 26 or newer |
| Content | [Publication and recording credits](credits.md) · 15 reflowable books · four audiobooks |
| Tracking | [29 issues in six milestones](issues.json) · [checkpoint manifest](pairs.json) · [static bundle inventory](rea.json) |

The reference release and the App Store listing are independent observations. The listing dates a published build. The visual archive dates the observed interface. The release of a screenshot does not identify its exact installed build or storefront.

### How the product works

Books asks the reader to keep two kinds of context at once. One is the current passage, recording or reading goal. The other is the route into the next book. Home brings the two together. Continue gives a short path back into active work, while a carousel and color-coded editorial shelves invite discovery. Library exposes the same titles as an inventory. The stores introduce editions through jacket art, reviews and author links. Search covers direct intent and curiosity. An audio strip can persist over any destination.

The strongest invariant is the identity of an **edition**. A reader can encounter Pride and Prejudice as an ebook, an audiobook, a series member, a sample and a saved title. A title string alone is insufficient to determine the correct action. The source shows different covers and ratings in [017](#s017) and [035](#s035). A sample can become a full copy, an acquired book can be offloaded and a finished item can return to active reading. Preserve separate availability, progress, list membership, completion and preference fields throughout those transitions.

The second invariant is the **passage**. Page counts change with the edition, available width, paper and type settings. Bookmarks, highlights, search jumps and restoration need an anchor in the underlying content. For audio that anchor is a recording and source time. For imported PDFs it is a page in the document. Treat a percentage as a useful summary for Continue and a poor substitute for a precise location.

### Visual language

- The browsing surfaces combine large black serif headings, compact system text and bright, expansive backgrounds. Long rails intentionally show the edge of the next item. Their horizontal motion coexists with a vertically scrolling feed.
- Jacket art determines the first impression. Ebook jackets are usually tall, recordings square, and a series uses a stack. The edition stage borrows its color from the cover. Its controls stay legible over a translucent layer while editorial material uses solid white underneath.
- Read and Listen are high-contrast, single-action pills. An unacquired edition divides that area between preview and acquisition. A list check, playback state and progress report different things and can appear simultaneously.
- The reading surface prioritizes continuous prose and wide text margins. One tap reveals controls. The lower trailing menu keeps several common actions within thumb reach while leaving the current passage visible. Secondary tasks move into sheets with an obvious way back.
- A blue arc, circle and check form a distinct vocabulary for goals. Completed states use actual elapsed time, give the reader a next action and leave sharing optional. The player borrows its palette from the jacket and keeps movement and speed legible alongside elapsed and remaining time.

### Research method and evidence quality

1. Compare [Apple’s product overview](https://www.apple.com/apple-books/) with the [store guide](https://support.apple.com/en-euro/guide/iphone/iphab21972d/27/ios/27), [reading guide](https://support.apple.com/guide/iphone/read-books-iphc1af7c57/27/ios/27), [organization guide](https://support.apple.com/en-is/guide/iphone/iphab219b91/ios) and [listening guide](https://support.apple.com/en-qa/guide/iphone/iphac1971248/27/ios/27). These document intent and standard interactions. The visual baseline governs individual button positions.
2. Inspect [reading goals](https://support.apple.com/en-euro/guide/iphone/iph6013e96f4/27/ios/27), [annotations](https://support.apple.com/en-lamr/guide/iphone/iph17bf340c1/27/ios/27) and [PDF reading](https://support.apple.com/en-gb/guide/iphone/iphab2193d5/26/ios/26) separately. Each involves state that a single screenshot cannot verify. Apple’s supported features extend beyond the states captured in this release.
3. Check the [ordered screen export](../references/screens.json) against local images and text recognition. Read each sequence in its own context. Flow numbering repeats common screens and sometimes enters a different edition or storefront. One capture shows a three-destination browsing bar plus Search. Others include Audiobooks as a fourth browsing destination. The local account preference provides both layouts.
4. Match [recorded frames](../references/flow-frames.json) to numbered screens, then inspect visually repeated states in the surrounding sequence. The index uses 062 for flow 15 step 9, 068 for 16 step 6, 120 for 29 step 3, 154 for 42 step 3 and 157 for 43 step 4. These are sequence-aware disambiguations of visually similar resting states. Thumbnail distances and correspondence margins describe reference matching only.
5. Inventory the installed **Mac** edition with REA Agents 6.4.0. The [three evidence records](rea.json) cover artifact inspection, Apple bundle graph and property-list inspection. The inspected app identifies as `com.apple.iBooksX`, version 9.0, build 6763. Its arm64 executable has SHA-256 `1cf9e062a62228f310a6138cffdeb99c38e32394d3dd4cdb3c23855dfa05b337`. The bundle includes 14 frameworks, six app extensions and two plug-ins. Names such as BookEPUB, BKAudiobooks, BKLibrary and BookStoreUI suggest separate responsibilities. The graph establishes bundle composition only. It supplies no proof of iPhone internals, implementation details or private-service behavior. The inspection used static files and did not open a personal library.
6. Reimplement with public frameworks and independently sourced publications. Treat the [current store footer](https://mobbin.com/explore/screens/3fd3988c-3e9d-49cb-b68f-658263ff59f9), [publisher detail](https://mobbin.com/explore/screens/3004f22c-6a22-4a70-9f77-1b46acb7e028), [older contents view](https://mobbin.com/explore/screens/673c398e-e8a0-4de0-bdcd-856adaaae38e), [older notes view](https://mobbin.com/explore/screens/a3c4ca76-729a-475b-bcd9-c0ff7e708938) and [older player](https://mobbin.com/explore/screens/49f19ca6-bdaa-48df-bfc4-4ae8048f64d2) as supplementary evidence. The numbered November archive takes priority for visual comparisons.

### Implementation and boundaries

| Code | Responsibility and point to verify |
| --- | --- |
| [OpenAppleBooks.swift](../Sources/OpenAppleBooks.swift) and [Welcome.swift](../Sources/Welcome.swift) | Launch flow, separate tab navigation, shared sheets, account and notification choices. Test the return path after a skipped permission prompt. |
| [Bookshelf.swift](../Sources/Bookshelf.swift) | Edition identity, local state, collections, reading positions, notes and goals. Test relaunch with the same preference suite after a successful mutation. |
| [Catalog.swift](../Sources/Catalog.swift) and [AustenJacket.swift](../Sources/AustenJacket.swift) | Home rails, local catalog, search and product details. An original jacket design uses a historical portrait. The other books have independently sourced artwork. |
| [Discovery.swift](../Sources/Discovery.swift) and [Editorial.swift](../Sources/Editorial.swift) | Search suggestions, clearable histories, title filters, author and series routes, ranked shelves and original reading-club selections. |
| [EditorialPages.swift](../Sources/EditorialPages.swift) | The monthly issue links to Staff Picks and a paired reading guide to [Mary Shelley’s first novel](https://www.penguin.co.uk/books/438962/frankissstein-by-jeanette-winterson/9781473563254) and [Agatha Christie’s debut](https://www.agathachristie.com/en/stories/the-mysterious-affair-at-styles). The Classics Club offers a discussion question, a bookmark for Want to Read, and links to both reading and listening editions. The open collection uses original editorial copy and public-domain works. |
| [Editions.swift](../Sources/Editions.swift) and [ReadingRecord.swift](../Sources/ReadingRecord.swift) | Publisher text, accessibility details, connected editions, personal reviews, rating history and the distinction between exact dates and year-only records. |
| [Account.swift](../Sources/Account.swift) | Local profile, hidden books, offline chapters, imported titles and notification choices. Removing an offline chapter only removes the replaceable cache entry. |
| [LibraryView.swift](../Sources/LibraryView.swift) and [Publication.swift](../Sources/Publication.swift) | Library layouts, import and ordered EPUB spine extraction. Verify readable text, invalid archives, restricted documents and removal of the app-owned copy. |
| [Reader.swift](../Sources/Reader.swift), [TextLayout.swift](../Sources/TextLayout.swift) and [ReaderPanels.swift](../Sources/ReaderPanels.swift) | Text pagination, transitions, settings, contents, searches and annotations. Verify an offset across font changes and a chapter jump in both directions. |
| [PDFReader.swift](../Sources/PDFReader.swift) | PDFKit viewing, search and page marks. The PDF page number is separate from a reflowable text offset. |
| [Listening.swift](../Sources/Listening.swift) | Transport, seeking, playback rate, sleep, chapter choice and minimized session. Check actual elapsed time against audio and confirm the active track after minimizing. |
| [ReadingGoals.swift](../Sources/ReadingGoals.swift) | Daily and annual targets, progress summaries and streaks. Exercise midnight, interruptions and goal changes with synthetic history. |

**What this build represents.** The app uses a local catalog and real publications, audio, system sharing and device-local persistence. Its editorial choices, ranking, review fixtures and availability are separate from Apple’s live services. Get acquires a local title. A full local acquisition never charges a reader. The linked reference still describes paid, identity, gift and storefront paths because they matter to the complete product inventory.

**Service boundaries.** This implementation has no Apple commerce, Apple ID sign-in, gift redemption, iCloud library, cross-device entitlement restoration or public review publishing. Readers can move between two independent local profiles. The optional [reading card](../Sources/ReadingCard.swift) scanner recognizes only identifiers for the included free catalog. The UI test uses a labeled example card, leaves the camera off and never enters a redeemable code. The optional iOS device authentication prompt belongs to the system. Keep private account details, camera content and real codes out of evidence.

**First use.** A new profile starts with an empty library. Open More to Explore to browse a category or use Add Starter Books in Library to save three free editions. The sample fixture used by the other tests has its own seeded collection. The onboarding notification preview is isolated from the system permission. Normal installs request the actual permission after Continue.

**Reading widgets.** Account → Reading Widgets previews three sizes with sample titles. The [WidgetKit target](../Widgets/OpenAppleBooksWidgets.swift) reuses [the same artwork](../Sources/ReadingWidgetFace.swift). Progress sharing starts off. Opting in shares at most two active catalog titles, rounded reading progress, a daily target and this week’s completed days with the extension. The [summary model](../Sources/ReadingWidgetModel.swift) omits private imports, annotations, account data and hidden works. Switching to Guest clears the shared summary. A tap resolves the requested edition against current eligibility before opening it. iOS controls the final refresh time.

For a signed device build, enable the same [App Group](https://developer.apple.com/documentation/xcode/configuring-app-groups) on both targets. The example uses `group.org.openapps.OpenAppleBooks`. Compare the previews to [273](#s273), then pin each size on the Home Screen. Test the second cover, hiding a title, disabling progress and returning after midnight. The gallery capture alone cannot verify [WidgetKit delivery](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date/) or [link handling](https://developer.apple.com/documentation/widgetkit/linking-to-specific-app-scenes-from-your-widget-or-live-activity).

**Media and formatting boundaries.** Reflowable EPUB import reconstructs the ordered text and chapter structure. Elaborate publisher CSS, interactive content, scripts, embedded multimedia, DRM-protected books and fixed-layout EPUB fidelity are outside that renderer. Plain text uses UTF-8. PDF viewing follows PDFKit capabilities. The Austen recording has 61 tracks, three bundled for repeatable offline checkpoints and the remaining tracks fetched on demand. Use a bundled track for an offline run.

**Appearance and history.** Match Surroundings uses the screen’s current brightness as a proxy for ambient light. The local page-brightness slider changes an overlay confined to this reader. It leaves device brightness untouched. Each theme retains its own typography choices. The reading clock counts a visible passage or active playback only once, and excludes time spent inside text settings and search sheets. A year-only completion uses a year anchor internally and retains its precision separately. Review ordering operates on the reader’s own version history. Verify these state changes in addition to capturing the controls.

### Checkpoint protocol

The [UI test](../UITests/OpenAppleBooksUITests.swift) entry point is `OpenAppleBooksUITests/OpenAppleBooksUITests/testCheckpoints`. Run it on the designated AWS Mac with an iPhone 17 Pro destination, English United States locale and UTC. The launch options `-BooksUITest`, `-FreshLibrary` and `-SkipWelcome` separate the fixture store from ordinary use, restore a predictable starting point and optionally bypass introductory screens. Later phases deliberately reuse the test suite to verify persistence. Screenshots use named, keep-always attachments.

1. Capture the introduction first. Bypass the operating system prompt using the local skip action for the repeatable run. A separate permission run should use a fresh device.
2. Start the bundled narration, seek, pause, inspect the track list, select the fifth track and minimize. Record actual audio separately when a capture tool omits the system output channel.
3. Reset the test suite, inspect Library and create a collection. Start another clean phase for the store, open the edition and publisher sheet, then acquire the full title from the sample.
4. Read, jump through Contents, bookmark, change paper and inspect theme customization. Search a term within the book. Relaunch the same suite and verify the title appears in Continue before proceeding to the audio store, global search and account.
5. Retain raw PNGs and recordings with the run identity. The reference phone canvas is approximately 1179 × 2556 pixels. The original export also carries a lower Mobbin attribution strip. For scoring, compare only the equivalent device canvases and preserve untouched source images. Record resolution, scale, safe-area handling, crop, time, locale and framework version beside the result.
6. Rank matched screens and ordered flow segments separately. Mark absent candidates and failed test steps explicitly. A successful screenshot attachment only demonstrates capture. It does not establish visual correspondence, chapter accuracy, playback quality or complete flow parity.

The capture index is a subset. Each remaining state has a narrative and an issue reference. For difficult branches prioritize the sample-to-full location, audiobook resume and timer behavior, destructive confirmations, alternative font metrics, offline recovery and service handoffs. Use VoiceOver to check that cover rows expose title and creator, icon buttons announce intent, progress is spoken as a value and destructive options describe their scope.

## Capture index

The UI suite declares **372 paired captures** for **273 of 273 screens**. The planned order covers **82 of 82 flows** inside a single test per flow. These counts come from source code. The verification journal records the actual iOS results.

[Baseline pairs](pairs.json) · [Additional direct captures](extra-pairs.json) · [Numbered checkpoints](study-pairs.json) · [Offline verifier](../verify.py)

Run the entire OpenAppleBooksUITests class. Each method launches an isolated sample library. Some methods relaunch to check that an action persists. To investigate a single failure, run just its named method.

Additional unscored evidence includes `edition-alpine-jacket`, `edition-alpine-information`, `edition-alpine-publisher`, `edition-austen-jacket`, `edition-austen-information`, `edition-austen-publisher`, `audio-imported-library`, `audio-imported-paused`, `audio-imported-mini`, `audio-imported-restored`, `audio-mini-paused`, `audio-mini-playing`, `audio-return-to-player`, `audio-restored-chapter`, `reading-widget-privacy`, `chart-no-ratings`, `chart-genre-filter`.

### testCheckpoints

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-001-welcome` | [001](#s001) | [Mobbin](https://mobbin.com/screens/909d872c-73c6-4945-9315-ee4b88778549) |
| `books-002-notifications` | [002](#s002) | [Mobbin](https://mobbin.com/screens/f85502b2-4f8f-4e32-bf0c-0b9fde22c439) |
| `books-007-home` | [007](#s007) | [Mobbin](https://mobbin.com/screens/55584e59-48c8-4587-9c69-9099a12d8957) |
| `books-133-player` | [133](#s133) | [Mobbin](https://mobbin.com/screens/dde18022-e20f-4414-a7b6-63b97b4879ca) |
| `books-134-playing` | [134](#s134) | [Mobbin](https://mobbin.com/screens/d10876dc-288f-424e-811b-c00f78e22b19) |
| `books-136-seek` | [136](#s136) | [Mobbin](https://mobbin.com/screens/eb4bf391-c25d-4b30-8fee-62c3ab79db6a) |
| `books-144-tracks` | [144](#s144) | [Mobbin](https://mobbin.com/screens/8bfec95e-10d0-4f7e-a025-55a1a83349d9) |
| `books-143-track-five` | [143](#s143) | [Mobbin](https://mobbin.com/screens/6717bf67-2bc7-41f2-882e-96765957cbc1) |
| `books-006-mini` | [006](#s006) | [Mobbin](https://mobbin.com/screens/1d647c3c-d9f1-4f50-a79f-3bd59dfca50a) |
| `books-186-library` | [186](#s186) | [Mobbin](https://mobbin.com/screens/0616521d-b4f8-4160-aece-02b6f3477ebd) |
| `books-189-collections` | [189](#s189) | [Mobbin](https://mobbin.com/screens/0f90dfbe-3ca0-40bd-a2b1-b9ee668184e5) |
| `books-194-create` | [194](#s194) | [Mobbin](https://mobbin.com/screens/10c03469-7750-4aeb-b5ce-0b50ba3113ff) |
| `books-195-created` | [195](#s195) | [Mobbin](https://mobbin.com/screens/d1ddc1d5-8b37-47a6-b03d-c75409076be7) |
| `books-219-store` | [219](#s219) | [Mobbin](https://mobbin.com/screens/40040d9e-325b-4639-846c-c2ab69bbef3e) |
| `books-035-detail` | [035](#s035) | [Mobbin](https://mobbin.com/screens/c9043605-b853-45ec-98b1-69fa25604011) |
| `books-146-publisher` | [146](#s146) | [Mobbin](https://mobbin.com/screens/3004f22c-6a22-4a70-9f77-1b46acb7e028) |
| `books-058-sample` | [058](#s058) | [Mobbin](https://mobbin.com/screens/deccdf5c-5fda-42e2-94f0-2523369e690c) |
| `books-068-acquired` | [068](#s068) | [Mobbin](https://mobbin.com/screens/3e8b6690-3b90-4bb5-82b4-f1153caf44fd) |
| `books-069-reader` | [069](#s069) | [Mobbin](https://mobbin.com/screens/85456030-39bd-46df-ae9a-5150b5ae8a17) |
| `books-075-menu` | [075](#s075) | [Mobbin](https://mobbin.com/screens/deb26c2b-9819-41c6-8d6a-bb53b14ed2c4) |
| `books-076-contents` | [076](#s076) | [Mobbin](https://mobbin.com/screens/f4100da8-5edc-46ba-93bf-a68d2a541c02) |
| `books-130-bookmark` | [130](#s130) | [Mobbin](https://mobbin.com/screens/cc63d4a3-6b65-479c-b0e9-30742490e72a) |
| `books-084-themes` | [084](#s084) | [Mobbin](https://mobbin.com/screens/7dad1a59-4e82-4565-bc00-f251ced307a4) |
| `books-100-paper` | [100](#s100) | [Mobbin](https://mobbin.com/screens/65e2dd12-c63b-4f78-acbd-708cec678290) |
| `books-102-customize` | [102](#s102) | [Mobbin](https://mobbin.com/screens/68fd02a8-0f48-463c-a333-31a9f6699d72) |
| `books-080-search-book` | [080](#s080) | [Mobbin](https://mobbin.com/screens/e5a558af-b3fc-4130-b616-d079cb48a70c) |
| `books-081-book-results` | [081](#s081) | [Mobbin](https://mobbin.com/screens/df9458bb-93ae-4866-b225-8d4a0f9e23d4) |
| `books-236-audiobooks` | [236](#s236) | [Mobbin](https://mobbin.com/screens/e9879116-fb32-488f-b660-bc6ca2ccec0e) |
| `books-245-search` | [245](#s245) | [Mobbin](https://mobbin.com/screens/b351b9e6-45fb-4e4d-82f9-ae42811bf438) |
| `books-247-suggestions` | [247](#s247) | [Mobbin](https://mobbin.com/screens/25978994-bd2b-4818-bde8-143cb4aa3f15) |
| `books-248-results` | [248](#s248) | [Mobbin](https://mobbin.com/screens/7d89078b-d431-4b9f-8b8d-c8df2d70ab07) |
| `books-250-account` | [250](#s250) | [Mobbin](https://mobbin.com/screens/73ecd975-a058-4e64-be2f-05bd8e04386a) |
| `books-254-alerts` | [254](#s254) | [Mobbin](https://mobbin.com/screens/d408f890-eb96-4c84-961a-8382be2d84e6) |

### testAccountLibrary

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-250-profile-books` | [250](#s250) | [Mobbin](https://mobbin.com/screens/73ecd975-a058-4e64-be2f-05bd8e04386a) |
| `books-252-library-account` | [252](#s252) | [Mobbin](https://mobbin.com/screens/50464f6c-a1a2-4b30-b3c2-2b736c436652) |
| `books-253-account-titles` | [253](#s253) | [Mobbin](https://mobbin.com/screens/e2e18b32-2553-428c-a2f2-1fc0bbe43312) |

### testAudioCategory

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-236-before-audio-picks` | [236](#s236) | [Mobbin](https://mobbin.com/screens/e9879116-fb32-488f-b660-bc6ca2ccec0e) |
| `books-242-listening-introduction` | [242](#s242) | [Mobbin](https://mobbin.com/screens/e5bd8e1c-7980-40ba-9d3a-e08cfef0ff10) |
| `books-243-listening-grid` | [243](#s243) | [Mobbin](https://mobbin.com/screens/d9b3bce0-f4e6-467f-b366-402543a453b1) |
| `books-244-poetry` | [244](#s244) | [Mobbin](https://mobbin.com/screens/38d77229-c785-4392-88af-ee262b019b3d) |

### testAudioSleepTimer

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-134-before-speed` | [134](#s134) | [Mobbin](https://mobbin.com/screens/d10876dc-288f-424e-811b-c00f78e22b19) |
| `books-137-speed` | [137](#s137) | [Mobbin](https://mobbin.com/screens/bd0283b9-db08-4f4d-a116-b770f7a03231) |
| `books-138-speed-changed` | [138](#s138) | [Mobbin](https://mobbin.com/screens/6ff44e06-49b5-45c9-8de8-48e78d3348bf) |
| `books-139-fast-playback` | [139](#s139) | [Mobbin](https://mobbin.com/screens/81dd2c7b-a856-40e2-af27-574ff91317be) |
| `books-140-timer` | [140](#s140) | [Mobbin](https://mobbin.com/screens/6769930f-0d6a-4a57-aa18-86b7cb374a87) |
| `books-141-custom-timer` | [141](#s141) | [Mobbin](https://mobbin.com/screens/198cf631-e937-435c-b008-271bfed1b214) |
| `books-142-timer-set` | [142](#s142) | [Mobbin](https://mobbin.com/screens/8b4115a8-d1dc-4ad2-b196-7409da23a0ab) |
| `books-144-while-timed` | [144](#s144) | [Mobbin](https://mobbin.com/screens/8bfec95e-10d0-4f7e-a025-55a1a83349d9) |
| `books-143-counting-down` | [143](#s143) | [Mobbin](https://mobbin.com/screens/6717bf67-2bc7-41f2-882e-96765957cbc1) |

### testAudiobookContinue

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-132-listen-now` | [132](#s132) | [Mobbin](https://mobbin.com/screens/8c33586a-394b-4a44-a4b2-a2a60d183e1d) |
| `books-133-aligned-player` | [133](#s133) | [Mobbin](https://mobbin.com/screens/dde18022-e20f-4414-a7b6-63b97b4879ca) |
| `books-134-listening` | [134](#s134) | [Mobbin](https://mobbin.com/screens/d10876dc-288f-424e-811b-c00f78e22b19) |
| `books-135-paused` | [135](#s135) | [Mobbin](https://mobbin.com/screens/66d4bad8-6564-4aae-b89f-7f78c00e642b) |
| `books-136-jump-ahead` | [136](#s136) | [Mobbin](https://mobbin.com/screens/eb4bf391-c25d-4b30-8fee-62c3ab79db6a) |

### testAudiobookStore

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-007-leave-home-for-audio` | [007](#s007) | [Mobbin](https://mobbin.com/screens/55584e59-48c8-4587-9c69-9099a12d8957) |
| `books-236-audio-spotlight` | [236](#s236) | [Mobbin](https://mobbin.com/screens/e9879116-fb32-488f-b660-bc6ca2ccec0e) |
| `books-237-new-listens` | [237](#s237) | [Mobbin](https://mobbin.com/screens/1a694eea-8d8e-411e-aeb9-4a83cacea939) |
| `books-238-explore-listens` | [238](#s238) | [Mobbin](https://mobbin.com/screens/35727270-ae7f-4cf5-8de3-a37fdf631c28) |
| `books-239-audio-genres` | [239](#s239) | [Mobbin](https://mobbin.com/screens/0a7abbda-10fb-45c5-826d-fee085dcd083) |
| `books-240-short-listens` | [240](#s240) | [Mobbin](https://mobbin.com/screens/6be2090c-f404-4bbe-9a0a-e16bf0bd00df) |
| `books-241-audio-terms` | [241](#s241) | [Mobbin](https://mobbin.com/screens/644a2ae5-a3d4-4f4a-b1e7-3b81c9b4f01d) |

### testAuthor

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-017-before-author` | [017](#s017) | [Mobbin](https://mobbin.com/screens/9a5bc41c-e8c0-4fbc-8ed6-cfa7db67188a) |
| `books-034-author` | [034](#s034) | [Mobbin](https://mobbin.com/screens/a9e13dc6-0952-4b93-879f-7fa8a83134f4) |

### testBestsellerShelves

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-005-home-bestsellers` | [005](#s005) | [Mobbin](https://mobbin.com/screens/93c66e7d-caed-4847-a786-022f830a7170) |
| `books-014-charting-books` | [014](#s014) | [Mobbin](https://mobbin.com/screens/5f63b9cb-69a8-4359-93bf-673bd92300f6) |
| `books-015-charting-audio` | [015](#s015) | [Mobbin](https://mobbin.com/screens/73f3d732-072c-4611-8046-7b106101ec64) |

### testBookAndCompanion

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-005-before-editions` | [005](#s005) | [Mobbin](https://mobbin.com/screens/93c66e7d-caed-4847-a786-022f830a7170) |
| `books-016-first-selection` | [016](#s016) | [Mobbin](https://mobbin.com/screens/5116582e-a95f-4cff-ac81-d5affed183e9) |
| `books-017-classics` | [017](#s017) | [Mobbin](https://mobbin.com/screens/9a5bc41c-e8c0-4fbc-8ed6-cfa7db67188a) |
| `books-018-classics-acquired` | [018](#s018) | [Mobbin](https://mobbin.com/screens/6d0fe15c-0760-43f0-9fe4-77118bd1c4e7) |
| `books-019-other-format` | [019](#s019) | [Mobbin](https://mobbin.com/screens/c7044d4e-1770-4d8d-829b-6c4e08b4c5e6) |
| `books-020-details-and-reviews` | [020](#s020) | [Mobbin](https://mobbin.com/screens/bc598471-9ec0-4a34-a7f1-99d94ff0c551) |
| `books-021-listening-guide` | [021](#s021) | [Mobbin](https://mobbin.com/screens/bbb58334-759e-4eb4-bccd-4c4d01bc6eca) |
| `books-022-others-in-series` | [022](#s022) | [Mobbin](https://mobbin.com/screens/0e730790-9205-4ee9-9916-9c0d62334c69) |
| `books-023-related-books` | [023](#s023) | [Mobbin](https://mobbin.com/screens/ad74a88d-7a4c-4f6b-a542-b9842a9e4ac1) |
| `books-024-requirements` | [024](#s024) | [Mobbin](https://mobbin.com/screens/f61ff7ab-19f1-499a-9786-5e76b8c76050) |

### testChartSelection

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-221-before-charts` | [221](#s221) | [Mobbin](https://mobbin.com/screens/e049ef21-f0b0-421f-9dcf-fe1b8cbc0e33) |
| `books-224-chart-covers` | [224](#s224) | [Mobbin](https://mobbin.com/screens/8dba9138-57c7-4863-9b17-3303445e514d) |
| `books-225-chart-by-genre` | [225](#s225) | [Mobbin](https://mobbin.com/screens/d957c38c-8e18-4ae8-88ea-ef8464f8fa94) |
| `books-226-classics-list` | [226](#s226) | [Mobbin](https://mobbin.com/screens/2356d524-bb7b-46c9-9be6-1e614f465131) |
| `books-227-nonfiction-chart` | [227](#s227) | [Mobbin](https://mobbin.com/screens/57b45efc-9b25-4ef4-bad2-b378d39c225d) |

### testCompanionAcquisition

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-019-before-companion` | [019](#s019) | [Mobbin](https://mobbin.com/screens/c7044d4e-1770-4d8d-829b-6c4e08b4c5e6) |
| `books-131-audiobook-preview` | [131](#s131) | [Mobbin](https://mobbin.com/screens/99b5684a-4b82-47bf-8352-afdf249b866f) |
| `books-132-audiobook-acquired` | [132](#s132) | [Mobbin](https://mobbin.com/screens/8c33586a-394b-4a44-a4b2-a2a60d183e1d) |

### testContinueEdition

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-160-finished-at-home` | [160](#s160) | [Mobbin](https://mobbin.com/screens/342481e0-86a5-43a9-82db-44743f985dd8) |
| `books-161-continue-options` | [161](#s161) | [Mobbin](https://mobbin.com/screens/48063c20-2099-43d6-b15a-45daf6ca69cb) |
| `books-162-view-edition-option` | [162](#s162) | [Mobbin](https://mobbin.com/screens/043dfb7e-254c-450f-a606-15313003cc12) |
| `books-163-same-edition` | [163](#s163) | [Mobbin](https://mobbin.com/screens/c1940f98-8a2c-474c-b2a1-f829df297bd8) |
| `books-164-same-description` | [164](#s164) | [Mobbin](https://mobbin.com/screens/b6ecbe8f-f9f8-422b-a899-8a03a06e3eb8) |

### testCreateAndRemoveACollection

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-189-before-new-collection` | [189](#s189) | [Mobbin](https://mobbin.com/screens/0f90dfbe-3ca0-40bd-a2b1-b9ee668184e5) |
| `books-193-empty-collection-field` | [193](#s193) | [Mobbin](https://mobbin.com/screens/219bbd21-b277-40e3-abf9-630abed214d0) |
| `books-194-named-collection` | [194](#s194) | [Mobbin](https://mobbin.com/screens/10c03469-7750-4aeb-b5ce-0b50ba3113ff) |
| `books-195-reading-lists` | [195](#s195) | [Mobbin](https://mobbin.com/screens/d1ddc1d5-8b37-47a6-b03d-c75409076be7) |
| `books-196-editing-collections` | [196](#s196) | [Mobbin](https://mobbin.com/screens/c89463c9-8d5e-48b1-9dee-4675dab8fe55) |
| `books-197-exposed-deletion` | [197](#s197) | [Mobbin](https://mobbin.com/screens/69687b3b-2eb5-42d5-82bc-9380e337f544) |
| `books-198-collection-warning` | [198](#s198) | [Mobbin](https://mobbin.com/screens/47f40245-1d37-4aee-aa69-607e75d1a6fe) |
| `books-199-remaining-collection` | [199](#s199) | [Mobbin](https://mobbin.com/screens/ac0d3381-d1f3-42f8-a53f-30c945cd15c5) |
| `books-200-normal-collection-list` | [200](#s200) | [Mobbin](https://mobbin.com/screens/3be4da4e-fb05-4cc7-a0ae-8116fba49103) |

### testEmptyAndPopulatedWantToRead

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-186-before-collections` | [186](#s186) | [Mobbin](https://mobbin.com/screens/0616521d-b4f8-4160-aece-02b6f3477ebd) |
| `books-189-standard-collections` | [189](#s189) | [Mobbin](https://mobbin.com/screens/0f90dfbe-3ca0-40bd-a2b1-b9ee668184e5) |
| `books-190-two-custom-lists` | [190](#s190) | [Mobbin](https://mobbin.com/screens/c6f6aa13-ee64-4f83-9b3d-61deb12f1446) |
| `books-191-empty-want-list` | [191](#s191) | [Mobbin](https://mobbin.com/screens/43364776-3302-487d-bc60-77e244e425fd) |
| `books-192-filled-want-list` | [192](#s192) | [Mobbin](https://mobbin.com/screens/e4f1f612-cd64-4218-aefc-4d46804f90a6) |

### testGoalPicker

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-179-goal-overview` | [179](#s179) | [Mobbin](https://mobbin.com/screens/7a549e63-8f9e-4a3e-80d4-af4727b701dd) |
| `books-181-two-minutes` | [181](#s181) | [Mobbin](https://mobbin.com/screens/188306bc-ea9a-4787-a147-8eabc2ba2529) |
| `books-182-minute` | [182](#s182) | [Mobbin](https://mobbin.com/screens/bb39d5f5-ad2b-4a69-b097-741a57f01beb) |
| `books-183-updated-target` | [183](#s183) | [Mobbin](https://mobbin.com/screens/ffe06317-43b4-4f95-aa82-b5138603db28) |
| `books-184-longest-streak` | [184](#s184) | [Mobbin](https://mobbin.com/screens/f79258f0-6e75-4b18-94dd-74119b0d382e) |

### testHiddenLibrary

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-250-profile-hidden` | [250](#s250) | [Mobbin](https://mobbin.com/screens/73ecd975-a058-4e64-be2f-05bd8e04386a) |
| `books-259-hidden-access` | [259](#s259) | [Mobbin](https://mobbin.com/screens/ca3da328-cd3c-49d7-ae05-9df9c0bd6873) |
| `books-260-hidden-choice` | [260](#s260) | [Mobbin](https://mobbin.com/screens/871cb704-d7f4-446a-8fd2-59f8ef9559fb) |
| `books-261-hidden-opening` | [261](#s261) | [Mobbin](https://mobbin.com/screens/29b118f0-9b66-4eaa-af1c-58f4b9dcb335) |
| `books-262-hidden-empty` | [262](#s262) | [Mobbin](https://mobbin.com/screens/d6c3daec-f328-4078-998a-8ba8fa57a5b3) |

### testHideAndRestore

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-166-hide-choice` | [166](#s166) | [Mobbin](https://mobbin.com/screens/700ca9b1-1a22-4ffb-bdc5-111e0bef46d3) |
| `books-167-hidden-from-shelves` | [167](#s167) | [Mobbin](https://mobbin.com/screens/15fd505b-ceb3-4b88-b4e2-4e9ec3bd4a07) |

### testHomeDiscovery

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-005-bestsellers-before-listen` | [005](#s005) | [Mobbin](https://mobbin.com/screens/93c66e7d-caed-4847-a786-022f830a7170) |
| `books-006-first-listen` | [006](#s006) | [Mobbin](https://mobbin.com/screens/1d647c3c-d9f1-4f50-a79f-3bd59dfca50a) |
| `books-007-top-picks` | [007](#s007) | [Mobbin](https://mobbin.com/screens/55584e59-48c8-4587-9c69-9099a12d8957) |
| `books-008-month-and-staff` | [008](#s008) | [Mobbin](https://mobbin.com/screens/192a12ff-b52e-4c61-941e-aa746813e0f4) |
| `books-009-club` | [009](#s009) | [Mobbin](https://mobbin.com/screens/5b339e8b-c5a2-436b-a652-bbcbbe47a41f) |
| `books-010-audio-and-free` | [010](#s010) | [Mobbin](https://mobbin.com/screens/67b0189e-08be-49b4-b6f5-0744a79fc27a) |
| `books-011-genres` | [011](#s011) | [Mobbin](https://mobbin.com/screens/c0146e55-6cdd-4577-9469-78b8edfbd4b9) |
| `books-012-reading-goal` | [012](#s012) | [Mobbin](https://mobbin.com/screens/4c868d50-6fc5-4194-9641-43a697a8f3c9) |
| `books-013-home-goal-earned` | [013](#s013) | [Mobbin](https://mobbin.com/screens/38a6807e-b167-43bc-a04c-d3660b790813) |

### testLaterChapterAndReturn

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-074-chapter-progress` | [074](#s074) | [Mobbin](https://mobbin.com/screens/b6e65839-f87c-41ef-bacf-b5dd19ce5c67) |
| `books-075-before-contents` | [075](#s075) | [Mobbin](https://mobbin.com/screens/deb26c2b-9819-41c6-8d6a-bb53b14ed2c4) |
| `books-076-chapter-directory` | [076](#s076) | [Mobbin](https://mobbin.com/screens/f4100da8-5edc-46ba-93bf-a68d2a541c02) |
| `books-077-later-chapters` | [077](#s077) | [Mobbin](https://mobbin.com/screens/3f69946c-6ee0-499d-970f-2858d5e846d2) |
| `books-078-fiftieth-chapter` | [078](#s078) | [Mobbin](https://mobbin.com/screens/7c48f536-6864-4209-8407-fe3e48bb179c) |
| `books-079-later-progress` | [079](#s079) | [Mobbin](https://mobbin.com/screens/0f668b2b-6896-45d4-91fc-cbaf10113397) |

### testLibrarySort

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-209-before-switching-layout` | [209](#s209) | [Mobbin](https://mobbin.com/screens/15a695c7-8217-46c8-8f48-e20683ca4c60) |
| `books-216-library-list` | [216](#s216) | [Mobbin](https://mobbin.com/screens/dc014d55-b73a-4a39-918e-718e2684326e) |
| `books-209-before-author-sort` | [209](#s209) | [Mobbin](https://mobbin.com/screens/15a695c7-8217-46c8-8f48-e20683ca4c60) |
| `books-217-by-author` | [217](#s217) | [Mobbin](https://mobbin.com/screens/3613120c-daf0-4284-93a4-534650af4233) |
| `books-218-last-author` | [218](#s218) | [Mobbin](https://mobbin.com/screens/b978826e-71c0-4bb4-a7fa-adb29cb70477) |
| `books-192-want` | [192](#s192) | [Mobbin](https://mobbin.com/screens/e4f1f612-cd64-4218-aefc-4d46804f90a6) |

### testLineGuide

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-075-before-orientation-lock` | [075](#s075) | [Mobbin](https://mobbin.com/screens/deb26c2b-9819-41c6-8d6a-bb53b14ed2c4) |
| `books-119-portrait` | [119](#s119) | [Mobbin](https://mobbin.com/screens/0819bcd8-64bc-40b5-8874-ed641a23c58b) |
| `books-120-portrait-rest` | [120](#s120) | [Mobbin](https://mobbin.com/screens/a13b6795-f334-4522-88f8-d98a2e6e00be) |
| `books-121-locked-menu` | [121](#s121) | [Mobbin](https://mobbin.com/screens/fda02365-2264-4eff-a55e-7850616e58bf) |
| `books-075-before-line-guide` | [075](#s075) | [Mobbin](https://mobbin.com/screens/deb26c2b-9819-41c6-8d6a-bb53b14ed2c4) |
| `books-122-guide-tip` | [122](#s122) | [Mobbin](https://mobbin.com/screens/f574a03a-68c3-4790-9237-ba975c2714f0) |
| `books-123-guide-confirmed` | [123](#s123) | [Mobbin](https://mobbin.com/screens/b7fe9259-906a-4d37-9949-26bd269cda74) |
| `books-124-guide` | [124](#s124) | [Mobbin](https://mobbin.com/screens/8a868d50-e016-47a5-88d4-e61514ead594) |
| `books-125-guide-moved` | [125](#s125) | [Mobbin](https://mobbin.com/screens/7a0d7ea2-9fc0-4b8c-8c72-5eb33a9e33ec) |
| `books-126-dimming` | [126](#s126) | [Mobbin](https://mobbin.com/screens/935fba08-4cc3-4f25-829d-84269f179ad3) |
| `books-127-low-dimming` | [127](#s127) | [Mobbin](https://mobbin.com/screens/141d4b08-c7c9-4e7d-8330-bf0762df904d) |
| `books-128-guide-off` | [128](#s128) | [Mobbin](https://mobbin.com/screens/e19457f2-cc46-4937-a710-e8de334cab0c) |
| `books-075-before-bookmark` | [075](#s075) | [Mobbin](https://mobbin.com/screens/deb26c2b-9819-41c6-8d6a-bb53b14ed2c4) |
| `books-129-bookmarked` | [129](#s129) | [Mobbin](https://mobbin.com/screens/aee07a5b-3f98-45f3-8fc0-81e778c7730a) |
| `books-130-one-bookmark` | [130](#s130) | [Mobbin](https://mobbin.com/screens/cc63d4a3-6b65-479c-b0e9-30742490e72a) |

### testNestedGenrePicks

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-219-before-sections` | [219](#s219) | [Mobbin](https://mobbin.com/screens/40040d9e-325b-4639-846c-c2ab69bbef3e) |
| `books-229-genre-menu` | [229](#s229) | [Mobbin](https://mobbin.com/screens/00cebac5-6191-4946-ace3-08d6951dc980) |
| `books-230-genre-list` | [230](#s230) | [Mobbin](https://mobbin.com/screens/023e4e95-23cb-4509-8603-ee5878809dff) |
| `books-231-literature` | [231](#s231) | [Mobbin](https://mobbin.com/screens/80411ee6-23aa-4140-ac84-95d2f6a84edb) |
| `books-232-reader-favorites` | [232](#s232) | [Mobbin](https://mobbin.com/screens/b61a977c-2e98-4bb2-99d5-14cf4085b95a) |
| `books-233-fiction-rail` | [233](#s233) | [Mobbin](https://mobbin.com/screens/7275358d-8c90-4962-ae82-c118146545b5) |
| `books-234-fiction-categories` | [234](#s234) | [Mobbin](https://mobbin.com/screens/b2c7ff82-3274-4044-90aa-2ec014d9e786) |
| `books-235-club-grid` | [235](#s235) | [Mobbin](https://mobbin.com/screens/49e8d133-93ee-4a63-8ef2-31899b9b607b) |

### testNightReading

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-084-before-night-reading` | [084](#s084) | [Mobbin](https://mobbin.com/screens/7dad1a59-4e82-4565-bc00-f251ced307a4) |
| `books-092-appearance` | [092](#s092) | [Mobbin](https://mobbin.com/screens/8b5ec05b-943e-4e1d-83b3-d38376a4cee1) |
| `books-093-dark-themes` | [093](#s093) | [Mobbin](https://mobbin.com/screens/e934326b-c637-4937-9a5f-6b05c3cc0a08) |
| `books-094-dark-reading` | [094](#s094) | [Mobbin](https://mobbin.com/screens/5f20cdc0-bfc3-4b52-9849-ea6130222182) |
| `books-095-dark-turn` | [095](#s095) | [Mobbin](https://mobbin.com/screens/9d3ba691-f5b4-4157-a352-b8e66aeb6385) |
| `books-096-dark-second-page` | [096](#s096) | [Mobbin](https://mobbin.com/screens/8d3499e9-13ec-499c-af66-b3ad381d79e0) |
| `books-097-dark-menu` | [097](#s097) | [Mobbin](https://mobbin.com/screens/82864fc0-b710-4b51-bdb4-9fc2918c3ebc) |

### testOffloadAndRestore

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-162-before-offload` | [162](#s162) | [Mobbin](https://mobbin.com/screens/043dfb7e-254c-450f-a606-15313003cc12) |
| `books-166-local-copy-choices` | [166](#s166) | [Mobbin](https://mobbin.com/screens/700ca9b1-1a22-4ffb-bdc5-111e0bef46d3) |
| `books-167-reading-copy-removed` | [167](#s167) | [Mobbin](https://mobbin.com/screens/15fd505b-ceb3-4b88-b4e2-4e9ec3bd4a07) |
| `books-168-restore-available` | [168](#s168) | [Mobbin](https://mobbin.com/screens/41fb9631-25fc-47c7-9727-b29102b4cba1) |

### testOptionalDiscoveryAlerts

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-250-before-alerts` | [250](#s250) | [Mobbin](https://mobbin.com/screens/73ecd975-a058-4e64-be2f-05bd8e04386a) |
| `books-254-permission` | [254](#s254) | [Mobbin](https://mobbin.com/screens/d408f890-eb96-4c84-961a-8382be2d84e6) |
| `books-255-permission-preview` | [255](#s255) | [Mobbin](https://mobbin.com/screens/44968207-ea26-413e-8802-fc834a74f9aa) |
| `books-256-alerts-allowed` | [256](#s256) | [Mobbin](https://mobbin.com/screens/9d2a70e4-76f6-4584-abb0-3dab89d1506a) |
| `books-257-recommendations-on` | [257](#s257) | [Mobbin](https://mobbin.com/screens/c0179263-4b88-479b-91c2-43d66251543e) |
| `books-258-club-on` | [258](#s258) | [Mobbin](https://mobbin.com/screens/6e38f501-b688-47de-a678-67962a06de2c) |

### testPassageSearchAndHistory

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-075-before-passage-search` | [075](#s075) | [Mobbin](https://mobbin.com/screens/deb26c2b-9819-41c6-8d6a-bb53b14ed2c4) |
| `books-080-new-passage-search` | [080](#s080) | [Mobbin](https://mobbin.com/screens/e5a558af-b3fc-4130-b616-d079cb48a70c) |
| `books-081-matching-passages` | [081](#s081) | [Mobbin](https://mobbin.com/screens/df9458bb-93ae-4866-b225-8d4a0f9e23d4) |
| `books-082-highlighted-result` | [082](#s082) | [Mobbin](https://mobbin.com/screens/d6766fdb-6038-4359-99d3-adf6a50ca363) |
| `books-083-previous-queries` | [083](#s083) | [Mobbin](https://mobbin.com/screens/bcbe308a-7ae6-4334-97b1-d0258593fced) |

### testPrepareLocalEdition

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-035-before-get` | [035](#s035) | [Mobbin](https://mobbin.com/screens/c9043605-b853-45ec-98b1-69fa25604011) |
| `books-064-confirm-free-edition` | [064](#s064) | [Mobbin](https://mobbin.com/screens/e817e06e-149b-424b-93cf-12b392c17290) |
| `books-065-ready-to-read` | [065](#s065) | [Mobbin](https://mobbin.com/screens/35e59b12-c274-46ba-ac3b-0c049e56d60f) |
| `books-066-edition-check` | [066](#s066) | [Mobbin](https://mobbin.com/screens/73c32c36-5261-4083-9c09-67fc2e61bca4) |
| `books-067-preparing-chapters` | [067](#s067) | [Mobbin](https://mobbin.com/screens/09c1797d-38f0-4116-b478-dafe264d428a) |
| `books-068-full-edition` | [068](#s068) | [Mobbin](https://mobbin.com/screens/3e8b6690-3b90-4bb5-82b4-f1153caf44fd) |

### testProfileFromEmptyHome

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-004-before-profile` | [004](#s004) | [Mobbin](https://mobbin.com/screens/f4688b5b-bbd4-43aa-9da7-edd780d338fb) |
| `books-250-account-overview` | [250](#s250) | [Mobbin](https://mobbin.com/screens/73ecd975-a058-4e64-be2f-05bd8e04386a) |
| `books-251-account-lower` | [251](#s251) | [Mobbin](https://mobbin.com/screens/f90a2007-5a7b-4909-a5ea-34bd6d6c4421) |

### testPublisherDescription

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-145-description-preview` | [145](#s145) | [Mobbin](https://mobbin.com/screens/67069ea8-538f-45f0-ac52-3c63a07e346a) |
| `books-146-full-description` | [146](#s146) | [Mobbin](https://mobbin.com/screens/3004f22c-6a22-4a70-9f77-1b46acb7e028) |
| `books-147-publisher-credit` | [147](#s147) | [Mobbin](https://mobbin.com/screens/6063d667-53d7-48ba-8471-da22d635b60e) |

### testReachReadingGoal

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-072-before-goal` | [072](#s072) | [Mobbin](https://mobbin.com/screens/8585cf43-ea33-4d3c-8d00-e6e7a566f78b) |
| `books-073-goal-confirmation` | [073](#s073) | [Mobbin](https://mobbin.com/screens/a1b0626c-068c-41b1-a224-b1622b40d249) |
| `books-179-earned-goal` | [179](#s179) | [Mobbin](https://mobbin.com/screens/7a549e63-8f9e-4a3e-80d4-af4727b701dd) |
| `books-180-daily-achievement` | [180](#s180) | [Mobbin](https://mobbin.com/screens/30974318-fd87-4bdc-a6de-7226e29cff18) |

### testReadAndReturnToPlace

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-018-open-classics-edition` | [018](#s018) | [Mobbin](https://mobbin.com/screens/6d0fe15c-0760-43f0-9fe4-77118bd1c4e7) |
| `books-069-first-chapter` | [069](#s069) | [Mobbin](https://mobbin.com/screens/85456030-39bd-46df-ae9a-5150b5ae8a17) |
| `books-070-turning-first-page` | [070](#s070) | [Mobbin](https://mobbin.com/screens/2268d98b-d666-4bdf-9247-6e3b8ebf7c50) |
| `books-071-return-anchor` | [071](#s071) | [Mobbin](https://mobbin.com/screens/535e2c32-e793-4670-b87c-586afde71c48) |

### testReadingAppearance

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-075-before-text-settings` | [075](#s075) | [Mobbin](https://mobbin.com/screens/deb26c2b-9819-41c6-8d6a-bb53b14ed2c4) |
| `books-084-before-text-size` | [084](#s084) | [Mobbin](https://mobbin.com/screens/7dad1a59-4e82-4565-bc00-f251ced307a4) |
| `books-085-larger` | [085](#s085) | [Mobbin](https://mobbin.com/screens/319ca8b6-3832-4a24-8daa-c71a1e468809) |
| `books-086-turn-menu` | [086](#s086) | [Mobbin](https://mobbin.com/screens/44a2b436-59f5-4559-affe-e4dc4246c7b0) |
| `books-087-scroll-enabled` | [087](#s087) | [Mobbin](https://mobbin.com/screens/1addaff0-a6dd-481a-af97-19f4c00ce9fd) |
| `books-088-scroll-page` | [088](#s088) | [Mobbin](https://mobbin.com/screens/41c4249c-46da-4ae4-a92b-4ae761cceb80) |
| `books-089-scroll-menu` | [089](#s089) | [Mobbin](https://mobbin.com/screens/25aa97a8-986c-4f43-a9c5-3c94cd45f470) |
| `books-090-scrub-preview` | [090](#s090) | [Mobbin](https://mobbin.com/screens/2620cbb8-a769-46f3-95d6-b1800eb4a4f7) |
| `books-091-scrubbed-page` | [091](#s091) | [Mobbin](https://mobbin.com/screens/a483f043-eb34-423c-ab19-bbf50655cef6) |

### testReadingCard

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-250-before-card` | [250](#s250) | [Mobbin](https://mobbin.com/screens/73ecd975-a058-4e64-be2f-05bd8e04386a) |
| `books-263-open-card` | [263](#s263) | [Mobbin](https://mobbin.com/screens/2630cc7f-8c1c-48d7-b45f-88f37573ea2e) |
| `books-264-scanner-choice` | [264](#s264) | [Mobbin](https://mobbin.com/screens/a652438f-edfd-4a10-a196-b2aba4d0b384) |
| `books-265-scanner-example` | [265](#s265) | [Mobbin](https://mobbin.com/screens/6bc7d5a9-fdb0-49fa-ae9d-64ae7ef1f424) |

### testReadingClub

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-009-club-card` | [009](#s009) | [Mobbin](https://mobbin.com/screens/5b339e8b-c5a2-436b-a652-bbcbbe47a41f) |
| `books-175-reading-club` | [175](#s175) | [Mobbin](https://mobbin.com/screens/f4bad581-209b-4781-8e60-451c652c3755) |
| `books-176-club-pick` | [176](#s176) | [Mobbin](https://mobbin.com/screens/f686705d-f0ee-4fb6-8949-c43cf91b827a) |
| `books-177-club-more` | [177](#s177) | [Mobbin](https://mobbin.com/screens/382301ae-d7c6-4146-91f2-387216e26aa6) |
| `books-178-club-all` | [178](#s178) | [Mobbin](https://mobbin.com/screens/68920dda-fcb5-42f4-8bdf-e7ae411c821b) |

### testReadingLightAndPaper

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-084-before-page-light` | [084](#s084) | [Mobbin](https://mobbin.com/screens/7dad1a59-4e82-4565-bc00-f251ced307a4) |
| `books-098-low-light` | [098](#s098) | [Mobbin](https://mobbin.com/screens/fea5dd1a-687e-4474-9647-9aac99c10b15) |
| `books-099-bright` | [099](#s099) | [Mobbin](https://mobbin.com/screens/5e9a0571-0bff-4896-b1f4-371ee61a018b) |
| `books-084-before-paper` | [084](#s084) | [Mobbin](https://mobbin.com/screens/7dad1a59-4e82-4565-bc00-f251ced307a4) |
| `books-100-paper-selected` | [100](#s100) | [Mobbin](https://mobbin.com/screens/65e2dd12-c63b-4f78-acbd-708cec678290) |
| `books-101-reading-on-paper` | [101](#s101) | [Mobbin](https://mobbin.com/screens/faf1154b-fe25-40e2-b592-873299f9b8f5) |

### testReadingLists

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-035-before-reading-list` | [035](#s035) | [Mobbin](https://mobbin.com/screens/c9043605-b853-45ec-98b1-69fa25604011) |
| `books-148-added` | [148](#s148) | [Mobbin](https://mobbin.com/screens/76f1b98c-947f-4968-a0fc-8d0ddb25978a) |
| `books-149-wanted` | [149](#s149) | [Mobbin](https://mobbin.com/screens/dfc817b9-99d7-4425-ae5e-0d14a8e4799a) |
| `books-150-actions` | [150](#s150) | [Mobbin](https://mobbin.com/screens/7d78f14a-c61f-4620-8bc7-5b7cef61cb9e) |
| `books-151-finished` | [151](#s151) | [Mobbin](https://mobbin.com/screens/cdcda606-4072-4b7f-b45b-7a65e7a78a4d) |
| `books-152-finished-actions` | [152](#s152) | [Mobbin](https://mobbin.com/screens/afdff270-7cfc-41eb-b915-aeabe396a3d1) |
| `books-153-suggest-more` | [153](#s153) | [Mobbin](https://mobbin.com/screens/f68d7ab1-8eb1-498e-ada7-e4cc477ce2c7) |
| `books-154-suggestion-applied` | [154](#s154) | [Mobbin](https://mobbin.com/screens/66c484d9-d6eb-4684-bbd1-27019d9875f8) |
| `books-155-finished-date` | [155](#s155) | [Mobbin](https://mobbin.com/screens/adc2279c-5271-4834-aea1-0a1881d8766e) |
| `books-156-earlier-finish` | [156](#s156) | [Mobbin](https://mobbin.com/screens/8751fbc1-ec53-48af-9587-6b817a4dd1c0) |
| `books-157-date-saved` | [157](#s157) | [Mobbin](https://mobbin.com/screens/c6b0a029-2e04-44b9-ad61-9fa1e67adf54) |
| `books-155-date-restored` | [155](#s155) | [Mobbin](https://mobbin.com/screens/adc2279c-5271-4834-aea1-0a1881d8766e) |
| `books-158-precision` | [158](#s158) | [Mobbin](https://mobbin.com/screens/7254e011-3d8e-496e-9c32-2a126cba7c2b) |
| `books-159-year` | [159](#s159) | [Mobbin](https://mobbin.com/screens/10a83382-5d1e-444a-9496-2a4a98ca0c9c) |

### testReadingWidgetPreviews

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-273-widget-gallery` | [273](#s273) | [Mobbin](https://mobbin.com/screens/988543c8-0c2c-4133-88c9-f9e30a087ad4) |

### testRemoveOnlyFromContinue

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-162-before-drop` | [162](#s162) | [Mobbin](https://mobbin.com/screens/043dfb7e-254c-450f-a606-15313003cc12) |
| `books-165-removed-from-continue` | [165](#s165) | [Mobbin](https://mobbin.com/screens/7df7f1cb-6b2e-4a49-afa4-b0cca15762e6) |

### testRemoveSelectedFromDevice

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-211-selection-before-delete` | [211](#s211) | [Mobbin](https://mobbin.com/screens/97cdf9f0-8f6e-438d-8c59-f9f27cccd716) |
| `books-212-delete-this-device` | [212](#s212) | [Mobbin](https://mobbin.com/screens/dc22a2a6-f99d-4e2b-b212-a70b474f4041) |
| `books-213-remaining-titles` | [213](#s213) | [Mobbin](https://mobbin.com/screens/54a8ead6-8a3e-4860-bcfb-35322a35463e) |

### testReorderAndKeepDownloadPolicy

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-192-before-reorder` | [192](#s192) | [Mobbin](https://mobbin.com/screens/e4f1f612-cd64-4218-aefc-4d46804f90a6) |
| `books-201-collection-options` | [201](#s201) | [Mobbin](https://mobbin.com/screens/ba832ec5-5e52-4a12-a430-4b4f9bf70e90) |
| `books-202-choose-a-title` | [202](#s202) | [Mobbin](https://mobbin.com/screens/4f284b2e-6d4e-4565-bd07-356c4a01108d) |
| `books-203-lifted-title` | [203](#s203) | [Mobbin](https://mobbin.com/screens/4d829509-5be9-47da-9454-6fa82e43e871) |
| `books-204-moved-title` | [204](#s204) | [Mobbin](https://mobbin.com/screens/29d96425-c6ac-492a-9d7f-1a60cd4256df) |
| `books-205-settled-order` | [205](#s205) | [Mobbin](https://mobbin.com/screens/547588f5-6a42-4e2a-b258-a0ad5fc519da) |
| `books-206-reordered-reading-list` | [206](#s206) | [Mobbin](https://mobbin.com/screens/645f1854-fe14-4395-9ddc-ec62508c90ed) |
| `books-201-before-download-settings` | [201](#s201) | [Mobbin](https://mobbin.com/screens/ba832ec5-5e52-4a12-a430-4b4f9bf70e90) |
| `books-207-remove-downloads` | [207](#s207) | [Mobbin](https://mobbin.com/screens/cc061add-f071-4d7d-acfb-d2330de7300c) |
| `books-208-policy-applied` | [208](#s208) | [Mobbin](https://mobbin.com/screens/577148ad-f5ea-4e95-8c3b-6a90b5b3e4b5) |

### testReviewHistory

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-035-before-history` | [035](#s035) | [Mobbin](https://mobbin.com/screens/c9043605-b853-45ec-98b1-69fa25604011) |
| `books-036-rating-overview` | [036](#s036) | [Mobbin](https://mobbin.com/screens/2a8dce66-9299-40a6-962a-ac9184d716b7) |
| `books-037-rating-controls` | [037](#s037) | [Mobbin](https://mobbin.com/screens/836ccbde-057f-40b1-81ef-bf74f59e9229) |
| `books-038-private-versions` | [038](#s038) | [Mobbin](https://mobbin.com/screens/b0be92c8-8fc7-44fb-8770-fddb232813bf) |

### testReviewSignature

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-037-before-nickname` | [037](#s037) | [Mobbin](https://mobbin.com/screens/836ccbde-057f-40b1-81ef-bf74f59e9229) |
| `books-041-compose-review` | [041](#s041) | [Mobbin](https://mobbin.com/screens/7249105b-e29f-4428-8ac9-6dcfbc42185f) |
| `books-042-top-rating` | [042](#s042) | [Mobbin](https://mobbin.com/screens/e44efc2a-ca0d-49cd-bc5d-121375de56da) |
| `books-043-private-draft` | [043](#s043) | [Mobbin](https://mobbin.com/screens/fad28f97-cd32-41b0-9239-3816057617e9) |
| `books-044-draft-complete` | [044](#s044) | [Mobbin](https://mobbin.com/screens/3123d66c-8f3a-4c49-828e-7234843373d7) |
| `books-045-new-nickname` | [045](#s045) | [Mobbin](https://mobbin.com/screens/953636ca-48eb-4680-bab1-a6f831da301a) |
| `books-046-entered-nickname` | [046](#s046) | [Mobbin](https://mobbin.com/screens/86d7cc9e-0076-4fdc-b9f8-0b0d36e4bdda) |
| `books-047-signed-review` | [047](#s047) | [Mobbin](https://mobbin.com/screens/83308487-5e47-48fc-bbdb-ca3b3fa1e373) |
| `books-048-retired-nickname` | [048](#s048) | [Mobbin](https://mobbin.com/screens/b3994538-357d-4c4e-8747-0f0a102b23a3) |

### testReviews

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-035-before-reviews` | [035](#s035) | [Mobbin](https://mobbin.com/screens/c9043605-b853-45ec-98b1-69fa25604011) |
| `books-037-rating` | [037](#s037) | [Mobbin](https://mobbin.com/screens/836ccbde-057f-40b1-81ef-bf74f59e9229) |
| `books-041-review` | [041](#s041) | [Mobbin](https://mobbin.com/screens/7249105b-e29f-4428-8ac9-6dcfbc42185f) |
| `books-042-five-stars` | [042](#s042) | [Mobbin](https://mobbin.com/screens/e44efc2a-ca0d-49cd-bc5d-121375de56da) |
| `books-043-draft` | [043](#s043) | [Mobbin](https://mobbin.com/screens/fad28f97-cd32-41b0-9239-3816057617e9) |
| `books-047-reviewed` | [047](#s047) | [Mobbin](https://mobbin.com/screens/83308487-5e47-48fc-bbdb-ca3b3fa1e373) |
| `books-044-edit` | [044](#s044) | [Mobbin](https://mobbin.com/screens/3123d66c-8f3a-4c49-828e-7234843373d7) |
| `books-049-four-stars` | [049](#s049) | [Mobbin](https://mobbin.com/screens/3625af42-d9c2-4fb0-9b2f-2ee260a36460) |
| `books-050-rating-updated` | [050](#s050) | [Mobbin](https://mobbin.com/screens/ceb0ac0f-586c-44cd-93ea-fd03980e0b97) |
| `books-039-review-menu` | [039](#s039) | [Mobbin](https://mobbin.com/screens/898d2499-3ad4-454e-802d-0cdf0a731f82) |
| `books-040-review-order` | [040](#s040) | [Mobbin](https://mobbin.com/screens/f4d26bd4-d6bb-4d2b-bf6c-b17e1836e2db) |
| `books-044-before-removal` | [044](#s044) | [Mobbin](https://mobbin.com/screens/3123d66c-8f3a-4c49-828e-7234843373d7) |
| `books-051-delete-review` | [051](#s051) | [Mobbin](https://mobbin.com/screens/f5c6155c-60be-4a2c-838f-a7e2a0b6501e) |
| `books-052-rating-removed` | [052](#s052) | [Mobbin](https://mobbin.com/screens/b0fa0ae7-6ff3-4835-8809-35c55ac7e396) |

### testSampleJacketAndPassage

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-035-before-reading-sample` | [035](#s035) | [Mobbin](https://mobbin.com/screens/c9043605-b853-45ec-98b1-69fa25604011) |
| `books-055-sample-jacket` | [055](#s055) | [Mobbin](https://mobbin.com/screens/c4424a28-3a13-4c32-b94d-29ae8cb7d242) |
| `books-056-jacket-tip` | [056](#s056) | [Mobbin](https://mobbin.com/screens/142bafd9-d52c-400d-ab62-1feac4016f58) |
| `books-057-opening-chapter-tip` | [057](#s057) | [Mobbin](https://mobbin.com/screens/8a779f3b-03d0-4660-b475-3d5e86587616) |
| `books-058-sample-get-card` | [058](#s058) | [Mobbin](https://mobbin.com/screens/deccdf5c-5fda-42e2-94f0-2523369e690c) |
| `books-059-sample-quiet` | [059](#s059) | [Mobbin](https://mobbin.com/screens/c196dc8a-cfbc-4f2f-907a-5ab5152eb270) |
| `books-060-second-sample-page` | [060](#s060) | [Mobbin](https://mobbin.com/screens/bf56237a-699e-4c80-a0cd-757a246ce782) |
| `books-061-paper-preview` | [061](#s061) | [Mobbin](https://mobbin.com/screens/8a61662f-e098-42bb-a4f3-9a5ed35cb8a0) |
| `books-062-kept-place` | [062](#s062) | [Mobbin](https://mobbin.com/screens/f441c995-dfc3-45af-9e43-bf5959ed1d6f) |
| `books-063-sample-end` | [063](#s063) | [Mobbin](https://mobbin.com/screens/a824f438-e4b1-4a25-91f9-724b657ce5f1) |

### testSearchHistory

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-007-home-before-search` | [007](#s007) | [Mobbin](https://mobbin.com/screens/55584e59-48c8-4587-9c69-9099a12d8957) |
| `books-245-discover-books` | [245](#s245) | [Mobbin](https://mobbin.com/screens/b351b9e6-45fb-4e4d-82f9-ae42811bf438) |
| `books-246-recent-queries` | [246](#s246) | [Mobbin](https://mobbin.com/screens/2253a26c-e905-410b-abd8-dab236bf4d80) |
| `books-247-completion` | [247](#s247) | [Mobbin](https://mobbin.com/screens/25978994-bd2b-4818-bde8-143cb4aa3f15) |
| `books-248-all-editions` | [248](#s248) | [Mobbin](https://mobbin.com/screens/7d89078b-d431-4b9f-8b8d-c8df2d70ab07) |
| `books-249-series-search` | [249](#s249) | [Mobbin](https://mobbin.com/screens/b5b38897-cdf3-4865-a5e1-f0a219912752) |
| `books-246-search-history` | [246](#s246) | [Mobbin](https://mobbin.com/screens/2253a26c-e905-410b-abd8-dab236bf4d80) |

### testSelectBooks

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-186-before-library-selection` | [186](#s186) | [Mobbin](https://mobbin.com/screens/0616521d-b4f8-4160-aece-02b6f3477ebd) |
| `books-209-library-menu` | [209](#s209) | [Mobbin](https://mobbin.com/screens/15a695c7-8217-46c8-8f48-e20683ca4c60) |
| `books-210-select` | [210](#s210) | [Mobbin](https://mobbin.com/screens/194cd126-4a23-4643-905b-ce9c83dbf8db) |
| `books-211-selected` | [211](#s211) | [Mobbin](https://mobbin.com/screens/97cdf9f0-8f6e-438d-8c59-f9f27cccd716) |
| `books-214-choose-collection` | [214](#s214) | [Mobbin](https://mobbin.com/screens/809ecc64-5356-47e8-b376-1d1ee2c20b59) |
| `books-215-added-to-collection` | [215](#s215) | [Mobbin](https://mobbin.com/screens/4fd4d9a2-d0b2-484e-9449-5aa4ce2df29c) |

### testSeriesFilterAndSort

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-017-before-series` | [017](#s017) | [Mobbin](https://mobbin.com/screens/9a5bc41c-e8c0-4fbc-8ed6-cfa7db67188a) |
| `books-025-series` | [025](#s025) | [Mobbin](https://mobbin.com/screens/eb771307-8d4e-43be-82d5-49a5796117a6) |
| `books-026-series-books` | [026](#s026) | [Mobbin](https://mobbin.com/screens/4e1dc909-dcca-474e-b89b-de5ef1521824) |
| `books-027-audio-series` | [027](#s027) | [Mobbin](https://mobbin.com/screens/25186079-b58a-475c-84fd-0cd7cdeee666) |
| `books-028-audio-list` | [028](#s028) | [Mobbin](https://mobbin.com/screens/b836f3da-8d07-48b4-8f20-e3c40ec6b30c) |
| `books-029-series-options` | [029](#s029) | [Mobbin](https://mobbin.com/screens/a20dc904-9649-4cc2-b398-b9226311c3d6) |
| `books-030-series-menu` | [030](#s030) | [Mobbin](https://mobbin.com/screens/e0611949-5250-4a31-9a63-670e8e887452) |
| `books-031-acquired-editions` | [031](#s031) | [Mobbin](https://mobbin.com/screens/dab36c2a-0d25-44e9-a8c9-7c567b4a2f20) |
| `books-030-before-title-sort` | [030](#s030) | [Mobbin](https://mobbin.com/screens/e0611949-5250-4a31-9a63-670e8e887452) |
| `books-032-reordering-titles` | [032](#s032) | [Mobbin](https://mobbin.com/screens/0a1be8e9-1f8c-4de4-8b3d-4fd22ba30a8e) |
| `books-033-sorted` | [033](#s033) | [Mobbin](https://mobbin.com/screens/14fa0872-5749-4ace-8151-8d41a175a61e) |

### testStaffReadingGuides

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-008-monthly-card` | [008](#s008) | [Mobbin](https://mobbin.com/screens/192a12ff-b52e-4c61-941e-aa746813e0f4) |
| `books-169-monthly-issue` | [169](#s169) | [Mobbin](https://mobbin.com/screens/0506c228-a79f-4160-a882-2c90b7ff25fb) |
| `books-170-monthly-shelves` | [170](#s170) | [Mobbin](https://mobbin.com/screens/14a83629-2979-4540-8542-fa8328442aaf) |
| `books-171-staff-intro` | [171](#s171) | [Mobbin](https://mobbin.com/screens/59e9f4f9-7720-49b1-bc94-ec4b119d34e3) |
| `books-172-staff-choices` | [172](#s172) | [Mobbin](https://mobbin.com/screens/f54edea6-b24a-4e70-af00-cb163bd61e15) |
| `books-173-first-novels` | [173](#s173) | [Mobbin](https://mobbin.com/screens/03000a03-cc01-46fb-892a-c9e5f3fa28a7) |
| `books-174-first-novel-note` | [174](#s174) | [Mobbin](https://mobbin.com/screens/859877ca-c062-405b-a96d-3b84d9982223) |

### testStillReadingInLibrary

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-186-finished-sample` | [186](#s186) | [Mobbin](https://mobbin.com/screens/0616521d-b4f8-4160-aece-02b6f3477ebd) |
| `books-187-still-reading-option` | [187](#s187) | [Mobbin](https://mobbin.com/screens/b5aa0e34-1314-4825-b6be-12c060744fa5) |
| `books-188-continue-sample` | [188](#s188) | [Mobbin](https://mobbin.com/screens/fb8d6cde-a349-4b0b-a1d5-4fbbc3fce77f) |

### testStoreAndGenres

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-007-leave-home-for-store` | [007](#s007) | [Mobbin](https://mobbin.com/screens/55584e59-48c8-4587-9c69-9099a12d8957) |
| `books-219-bookstore` | [219](#s219) | [Mobbin](https://mobbin.com/screens/40040d9e-325b-4639-846c-c2ab69bbef3e) |
| `books-220-new-and-trending` | [220](#s220) | [Mobbin](https://mobbin.com/screens/5930c097-1b75-43be-8dda-afadd858ae97) |
| `books-221-chart-preview` | [221](#s221) | [Mobbin](https://mobbin.com/screens/e049ef21-f0b0-421f-9dcf-fe1b8cbc0e33) |
| `books-222-romance` | [222](#s222) | [Mobbin](https://mobbin.com/screens/66c2ab15-7cd3-4248-8063-e2a9eedb6317) |
| `books-223-book-genres` | [223](#s223) | [Mobbin](https://mobbin.com/screens/cee9922b-7d11-484f-8db3-20cfd0a03fae) |

### testStoreCharts

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-229-sections` | [229](#s229) | [Mobbin](https://mobbin.com/screens/00cebac5-6191-4946-ace3-08d6951dc980) |
| `books-224-charts` | [224](#s224) | [Mobbin](https://mobbin.com/screens/8dba9138-57c7-4863-9b17-3303445e514d) |
| `books-228-chart-list` | [228](#s228) | [Mobbin](https://mobbin.com/screens/213e4078-1a81-43e4-b48a-f115c1aa1999) |

### testSupplementaryCheckpoints

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-035-before-information` | [035](#s035) | [Mobbin](https://mobbin.com/screens/c9043605-b853-45ec-98b1-69fa25604011) |
| `books-053-information` | [053](#s053) | [Mobbin](https://mobbin.com/screens/06c1cbd3-818a-40fa-862c-9864c45939ac) |
| `books-054-accessibility` | [054](#s054) | [Mobbin](https://mobbin.com/screens/decb1855-66d0-4bbb-ba01-bf19cbfa8955) |

### testSwitchLocalReaders

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-250-my-account` | [250](#s250) | [Mobbin](https://mobbin.com/screens/73ecd975-a058-4e64-be2f-05bd8e04386a) |
| `books-251-account-actions` | [251](#s251) | [Mobbin](https://mobbin.com/screens/f90a2007-5a7b-4909-a5ea-34bd6d6c4421) |
| `books-266-guest` | [266](#s266) | [Mobbin](https://mobbin.com/screens/ef25171d-f4a6-43ed-a0a2-375e835230f8) |
| `books-267-choose-reader` | [267](#s267) | [Mobbin](https://mobbin.com/screens/afed0f92-4851-4a3a-9c64-bb3daf29a736) |
| `books-268-saved-reader` | [268](#s268) | [Mobbin](https://mobbin.com/screens/70cc58e2-a680-4bb8-a3fe-6255787465f3) |
| `books-269-confirm-profile` | [269](#s269) | [Mobbin](https://mobbin.com/screens/aaa5eed2-f5a1-4d38-8475-332d2dab7a86) |
| `books-270-return-ready` | [270](#s270) | [Mobbin](https://mobbin.com/screens/f062d1db-2746-4c68-b002-851d8270f458) |
| `books-271-opening-library` | [271](#s271) | [Mobbin](https://mobbin.com/screens/8e656bd9-db31-4b2f-9c03-f7f0880770a9) |
| `books-272-saved-home` | [272](#s272) | [Mobbin](https://mobbin.com/screens/d0fe94af-934c-4966-8935-ca0bcbbdc34b) |

### testTextCustomization

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-084-before-font-changes` | [084](#s084) | [Mobbin](https://mobbin.com/screens/7dad1a59-4e82-4565-bc00-f251ced307a4) |
| `books-102-theme-editor` | [102](#s102) | [Mobbin](https://mobbin.com/screens/68fd02a8-0f48-463c-a333-31a9f6699d72) |
| `books-103-inline-typefaces` | [103](#s103) | [Mobbin](https://mobbin.com/screens/7aad3426-0b77-4873-89cf-934a585e48f1) |
| `books-104-georgia-selected` | [104](#s104) | [Mobbin](https://mobbin.com/screens/97f3af16-5aa0-43b9-86db-e3e4ebe11139) |
| `books-105-bold` | [105](#s105) | [Mobbin](https://mobbin.com/screens/5c735898-34ad-4570-bab8-899d5683a0bd) |
| `books-106-layout` | [106](#s106) | [Mobbin](https://mobbin.com/screens/d514f166-ab46-4c84-84c6-acde283f0310) |
| `books-107-spacing` | [107](#s107) | [Mobbin](https://mobbin.com/screens/01ffdb23-c73f-43de-83c0-0e1be28059bb) |
| `books-108-increased-leading` | [108](#s108) | [Mobbin](https://mobbin.com/screens/82e2f758-a4ad-48de-9240-afea672d073c) |
| `books-109-open-spacing` | [109](#s109) | [Mobbin](https://mobbin.com/screens/2a28f2e4-180f-4ef5-8ed1-a54a18ccedcd) |
| `books-110-custom-margins` | [110](#s110) | [Mobbin](https://mobbin.com/screens/0b5c7311-d53e-48e1-b761-e6a60a93d3e5) |
| `books-111-natural-alignment` | [111](#s111) | [Mobbin](https://mobbin.com/screens/d38f164d-2a0c-48a9-857a-6a7abd1d6e93) |
| `books-112-justified` | [112](#s112) | [Mobbin](https://mobbin.com/screens/4b90f020-1ebb-49ed-8a4e-b709f109f3db) |
| `books-113-layout-preview` | [113](#s113) | [Mobbin](https://mobbin.com/screens/c68f16b1-197e-4f4c-848d-1ff00b8563ae) |
| `books-114-customized-swatch` | [114](#s114) | [Mobbin](https://mobbin.com/screens/cc838afb-2032-48bf-abec-4ae15e284f0c) |
| `books-115-customized-chapter` | [115](#s115) | [Mobbin](https://mobbin.com/screens/f46a3373-8555-41b9-baf2-0c4802d222f9) |
| `books-113-before-reset` | [113](#s113) | [Mobbin](https://mobbin.com/screens/c68f16b1-197e-4f4c-848d-1ff00b8563ae) |
| `books-116-reset` | [116](#s116) | [Mobbin](https://mobbin.com/screens/d3378832-46f4-484a-836c-fb357817c3f2) |
| `books-117-reset-themes` | [117](#s117) | [Mobbin](https://mobbin.com/screens/a83c87b2-ce0a-450a-a685-eef410d5628b) |
| `books-118-reset-reading` | [118](#s118) | [Mobbin](https://mobbin.com/screens/843aa158-e6b8-4791-b3c6-95882e7c9e57) |

### testWelcomeWithPermissionChoice

| Attachment | Screen | Reference |
| --- | --- | --- |
| `books-001-beginning` | [001](#s001) | [Mobbin](https://mobbin.com/screens/909d872c-73c6-4945-9315-ee4b88778549) |
| `books-002-discover` | [002](#s002) | [Mobbin](https://mobbin.com/screens/f85502b2-4f8f-4e32-bf0c-0b9fde22c439) |
| `books-003-alert-preview` | [003](#s003) | [Mobbin](https://mobbin.com/screens/033c9a66-a80c-4f28-897f-542f0a81af00) |
| `books-004-reader-home` | [004](#s004) | [Mobbin](https://mobbin.com/screens/f4688b5b-bbd4-43aa-9da7-edd780d338fb) |
| `books-185-first-library` | [185](#s185) | [Mobbin](https://mobbin.com/screens/2988af47-d263-470b-846b-494a52d17462) |
| `books-186-library-ready` | [186](#s186) | [Mobbin](https://mobbin.com/screens/0616521d-b4f8-4160-aece-02b6f3477ebd) |

## Flow index

Each row links to the source recording and the ordered screen descriptions. Repeated start points and returns are intentional.

| Flow | Source | Sequence |
| --- | --- | --- |
| <a id="f1"></a>1 | [Onboarding](https://mobbin.com/flows/73f23bc5-3288-41fe-a4b9-b71095b9c6fa) | [001](#s001) → [002](#s002) → [003](#s003) → [004](#s004) |
| <a id="f2"></a>2 | [Home](https://mobbin.com/flows/0fcec430-cab6-432c-b6cf-58902f8696cc) | [005](#s005) → [006](#s006) → [007](#s007) → [008](#s008) → [009](#s009) → [010](#s010) → [011](#s011) → [012](#s012) → [013](#s013) |
| <a id="f3"></a>3 | [Category detail (best seller)](https://mobbin.com/flows/f4db4f9d-c4de-434f-b3e7-279366adbe97) | [005](#s005) → [014](#s014) → [015](#s015) |
| <a id="f4"></a>4 | [Book detail](https://mobbin.com/flows/7ef2f2af-bce2-4c8c-b460-5decd3153b80) | [005](#s005) → [016](#s016) → [017](#s017) → [018](#s018) → [019](#s019) → [020](#s020) → [021](#s021) → [022](#s022) → [023](#s023) → [024](#s024) |
| <a id="f5"></a>5 | [Series detail](https://mobbin.com/flows/2e627414-6907-4069-b0bf-dfd634f89545) | [017](#s017) → [025](#s025) → [026](#s026) → [027](#s027) → [028](#s028) |
| <a id="f6"></a>6 | [Filtering books](https://mobbin.com/flows/938551e2-7492-41e9-bb2c-4b75722faa23) | [029](#s029) → [030](#s030) → [031](#s031) |
| <a id="f7"></a>7 | [Sorting books](https://mobbin.com/flows/58e92878-cebf-4274-9243-93e872da8358) | [030](#s030) → [032](#s032) → [033](#s033) |
| <a id="f8"></a>8 | [Author detail](https://mobbin.com/flows/2af33132-2ffa-44b7-b578-17d9c9fa02af) | [017](#s017) → [034](#s034) |
| <a id="f9"></a>9 | [Reviews](https://mobbin.com/flows/260c9bd6-bffa-4f8a-89a0-46643c6ee03c) | [035](#s035) → [036](#s036) → [037](#s037) → [038](#s038) |
| <a id="f10"></a>10 | [Sorting reviews](https://mobbin.com/flows/fb9ad2bb-102b-45b3-8cae-5fbd3cb870ce) | [037](#s037) → [039](#s039) → [040](#s040) |
| <a id="f11"></a>11 | [Reviewing a book](https://mobbin.com/flows/e060d245-47b2-48c2-88e9-a8f10c1e39b8) | [037](#s037) → [041](#s041) → [042](#s042) → [043](#s043) → [044](#s044) → [045](#s045) → [046](#s046) → [047](#s047) → [048](#s048) |
| <a id="f12"></a>12 | [Changing a rating](https://mobbin.com/flows/535b949c-4f8a-4724-bc7a-e3f56fb91506) | [044](#s044) → [049](#s049) → [050](#s050) |
| <a id="f13"></a>13 | [Removing a rating](https://mobbin.com/flows/60e9cf85-ac01-4f66-9833-12dc1e008cae) | [044](#s044) → [051](#s051) → [052](#s052) |
| <a id="f14"></a>14 | [Book information](https://mobbin.com/flows/a99858dc-3d69-408a-9fb6-8e04f7d6ae2d) | [035](#s035) → [053](#s053) → [054](#s054) |
| <a id="f15"></a>15 | [Reading a sample](https://mobbin.com/flows/f12e0c84-531c-49dd-be84-edeea05d53ec) | [035](#s035) → [055](#s055) → [056](#s056) → [057](#s057) → [058](#s058) → [059](#s059) → [060](#s060) → [061](#s061) → [062](#s062) → [063](#s063) |
| <a id="f16"></a>16 | [Downloading a book](https://mobbin.com/flows/bd8372ad-2f10-4cc5-ace6-19eec73c257a) | [035](#s035) → [064](#s064) → [065](#s065) → [066](#s066) → [067](#s067) → [068](#s068) |
| <a id="f17"></a>17 | [Reading a book](https://mobbin.com/flows/e3e64e41-6f5c-4cd4-8fb7-78f226abbb38) | [018](#s018) → [069](#s069) → [070](#s070) → [071](#s071) |
| <a id="f18"></a>18 | [Completing a reading goal](https://mobbin.com/flows/3926432d-a6cd-4f52-9c9f-a907785a6a02) | [072](#s072) → [073](#s073) |
| <a id="f19"></a>19 | [Changing chapters](https://mobbin.com/flows/f0ac329b-9d7f-4293-971b-ea8247b26bf2) | [074](#s074) → [075](#s075) → [076](#s076) → [077](#s077) → [078](#s078) → [079](#s079) |
| <a id="f20"></a>20 | [Searching in a book](https://mobbin.com/flows/c6a5c7a9-36c0-461d-952e-2cc15ef33e94) | [075](#s075) → [080](#s080) → [081](#s081) → [082](#s082) → [083](#s083) |
| <a id="f21"></a>21 | [Changing font size](https://mobbin.com/flows/5750cdf2-d788-4d2a-9d70-c35147fe9fea) | [075](#s075) → [084](#s084) → [085](#s085) |
| <a id="f22"></a>22 | [Changing reading mode](https://mobbin.com/flows/8c7983f3-9e85-49b5-8df7-656855c5c04c) | [084](#s084) → [086](#s086) → [087](#s087) → [088](#s088) → [089](#s089) → [090](#s090) → [091](#s091) |
| <a id="f23"></a>23 | [Switching to dark mode](https://mobbin.com/flows/d008aa86-2ebd-4299-8508-d0ba8f214c5d) | [084](#s084) → [092](#s092) → [093](#s093) → [094](#s094) → [095](#s095) → [096](#s096) → [097](#s097) |
| <a id="f24"></a>24 | [Changing brightness level](https://mobbin.com/flows/c112aa75-b0bf-4c73-bfe8-08110ccaab60) | [084](#s084) → [098](#s098) → [099](#s099) |
| <a id="f25"></a>25 | [Changing font](https://mobbin.com/flows/2bcd70bf-278a-4eaa-9002-85a492597e10) | [084](#s084) → [100](#s100) → [101](#s101) |
| <a id="f26"></a>26 | [Customizing text](https://mobbin.com/flows/e737766b-6ad6-4960-9b1e-6825fd266d79) | [084](#s084) → [102](#s102) → [103](#s103) → [104](#s104) → [105](#s105) → [106](#s106) |
| <a id="f27"></a>27 | [Customizing accessibility & layout options](https://mobbin.com/flows/69ad4f10-705e-47c4-9cbe-9a0caaf3a565) | [106](#s106) → [107](#s107) → [108](#s108) → [109](#s109) → [110](#s110) → [111](#s111) → [112](#s112) → [113](#s113) → [114](#s114) → [115](#s115) |
| <a id="f28"></a>28 | [Resetting a theme](https://mobbin.com/flows/8b6e0a09-fff5-4b37-9c4b-13a072b94682) | [113](#s113) → [116](#s116) → [117](#s117) → [118](#s118) |
| <a id="f29"></a>29 | [Turning on portrait orientation lock](https://mobbin.com/flows/fdcd9c20-e42b-4781-84b5-4cb57c673f53) | [075](#s075) → [119](#s119) → [120](#s120) → [121](#s121) |
| <a id="f30"></a>30 | [Turning on line guide](https://mobbin.com/flows/1a2bdf80-ab5b-4928-b3ed-b723dab523d4) | [075](#s075) → [122](#s122) → [123](#s123) → [124](#s124) → [125](#s125) |
| <a id="f31"></a>31 | [Changing background dimming setting](https://mobbin.com/flows/3abac5bb-9dad-4e20-a7fb-2f537da02240) | [124](#s124) → [126](#s126) → [127](#s127) |
| <a id="f32"></a>32 | [Turning off line guide](https://mobbin.com/flows/907652de-3cdc-4cb9-8d59-2846b512dac7) | [126](#s126) → [128](#s128) |
| <a id="f33"></a>33 | [Adding a book to bookmarks](https://mobbin.com/flows/b1ac1979-b3bb-43a1-bfdf-392791d6dd20) | [075](#s075) → [129](#s129) → [130](#s130) |
| <a id="f34"></a>34 | [Downloading an audiobook](https://mobbin.com/flows/b1d346a4-0770-4f40-ac85-6ea62bdbf46e) | [019](#s019) → [131](#s131) → [132](#s132) |
| <a id="f35"></a>35 | [Listening to an audiobook](https://mobbin.com/flows/bfa5e976-6645-46d6-b4a2-b08ea2107de4) | [132](#s132) → [133](#s133) → [134](#s134) → [135](#s135) → [136](#s136) |
| <a id="f36"></a>36 | [Changing narration speed](https://mobbin.com/flows/6d3a8bbf-2647-4ace-91ba-1d591316102b) | [134](#s134) → [137](#s137) → [138](#s138) → [139](#s139) |
| <a id="f37"></a>37 | [Setting up a sleep timer](https://mobbin.com/flows/c92ef089-f76e-4d25-a84f-28d68e1086bf) | [134](#s134) → [140](#s140) → [141](#s141) → [142](#s142) → [143](#s143) |
| <a id="f38"></a>38 | [Changing track](https://mobbin.com/flows/5db7ad7f-cac2-402f-b0b1-7411795f92ae) | [134](#s134) → [144](#s144) → [143](#s143) |
| <a id="f39"></a>39 | [From the publisher](https://mobbin.com/flows/72bca466-05ff-4800-b4b5-25eb481ce1d6) | [145](#s145) → [146](#s146) → [147](#s147) |
| <a id="f40"></a>40 | [Adding a book to list](https://mobbin.com/flows/4b2a1420-af7f-4e89-b6d8-24ae04fcdb43) | [035](#s035) → [148](#s148) → [149](#s149) |
| <a id="f41"></a>41 | [Marking a book as finished](https://mobbin.com/flows/1fe769e0-9aa9-48af-8c7f-e7cf252135a2) | [035](#s035) → [150](#s150) → [151](#s151) → [152](#s152) |
| <a id="f42"></a>42 | [Liking a book](https://mobbin.com/flows/80ec8895-e79d-40b0-b380-51539e746483) | [150](#s150) → [153](#s153) → [154](#s154) |
| <a id="f43"></a>43 | [Editing finished date](https://mobbin.com/flows/d544d993-3883-4eb1-a486-a9416534ff89) | [152](#s152) → [155](#s155) → [156](#s156) → [157](#s157) |
| <a id="f44"></a>44 | [Changing to year only](https://mobbin.com/flows/f4ea3d31-641c-4f2c-8a23-47328981d2d4) | [155](#s155) → [158](#s158) → [159](#s159) |
| <a id="f45"></a>45 | [View in Store](https://mobbin.com/flows/ebe5d02c-ee68-4ed4-a58e-45abee7f8f75) | [160](#s160) → [161](#s161) → [162](#s162) → [163](#s163) → [164](#s164) |
| <a id="f46"></a>46 | [Removing a book from continue](https://mobbin.com/flows/465bc748-a86e-4716-bbd6-8a54ee54caae) | [162](#s162) → [165](#s165) |
| <a id="f47"></a>47 | [Removing a download](https://mobbin.com/flows/a7b8b718-4f09-4e8c-955e-735a54bf7f16) | [162](#s162) → [166](#s166) → [167](#s167) → [168](#s168) |
| <a id="f48"></a>48 | [Hiding a book](https://mobbin.com/flows/e7506aa2-07a2-42e9-b9e6-2d890015c216) | [166](#s166) → [167](#s167) |
| <a id="f49"></a>49 | [Category detail (staff picks)](https://mobbin.com/flows/d687cc41-4f41-44f4-963f-a863bbfd3874) | [008](#s008) → [169](#s169) → [170](#s170) → [171](#s171) → [172](#s172) → [173](#s173) → [174](#s174) |
| <a id="f50"></a>50 | [Category detail (book club)](https://mobbin.com/flows/4a9ff8fb-d3ab-4581-b91c-6eb314e3b3c9) | [009](#s009) → [175](#s175) → [176](#s176) → [177](#s177) → [178](#s178) |
| <a id="f51"></a>51 | [Daily goal achieved](https://mobbin.com/flows/cb12ff81-673d-4a07-bf48-d73eb45e5580) | [179](#s179) → [180](#s180) |
| <a id="f52"></a>52 | [Adjusting reading goal](https://mobbin.com/flows/456bf5be-8e1f-4b88-8acc-0beea3dcca28) | [179](#s179) → [181](#s181) → [182](#s182) → [183](#s183) |
| <a id="f53"></a>53 | [Streak detail](https://mobbin.com/flows/41f3b095-281c-4fbd-8fa4-d0cae4455370) | [179](#s179) → [184](#s184) |
| <a id="f54"></a>54 | [Library](https://mobbin.com/flows/19f1dec3-fc63-4ba8-ac2d-c2c4d4798137) | [004](#s004) → [185](#s185) → [186](#s186) |
| <a id="f55"></a>55 | [Marking a book as still reading](https://mobbin.com/flows/19caa37e-c8d0-4fd5-9ad6-b59ccd371f7a) | [186](#s186) → [187](#s187) → [188](#s188) |
| <a id="f56"></a>56 | [Collection detail](https://mobbin.com/flows/f95fa7d5-01a0-428a-ae80-94cc1ff3c598) | [186](#s186) → [189](#s189) → [190](#s190) → [191](#s191) → [192](#s192) |
| <a id="f57"></a>57 | [Creating a new collection](https://mobbin.com/flows/c01c6826-1089-4f08-928e-cb5898ae84d4) | [189](#s189) → [193](#s193) → [194](#s194) → [195](#s195) |
| <a id="f58"></a>58 | [Removing a collection](https://mobbin.com/flows/6abf6158-2a02-4ee4-82bf-df92e8c89868) | [195](#s195) → [196](#s196) → [197](#s197) → [198](#s198) → [199](#s199) → [200](#s200) |
| <a id="f59"></a>59 | [Reordering a collection](https://mobbin.com/flows/bd13e00b-c82b-4e25-abd3-37fbee1b0e28) | [192](#s192) → [201](#s201) → [202](#s202) → [203](#s203) → [204](#s204) → [205](#s205) → [206](#s206) |
| <a id="f60"></a>60 | [Removing downloads](https://mobbin.com/flows/0583383e-9f8b-4f2c-8ff4-75404fe7ebb4) | [201](#s201) → [207](#s207) → [208](#s208) |
| <a id="f61"></a>61 | [Selecting a book](https://mobbin.com/flows/89a2a7b4-28cc-49b6-ae61-2688fb617cc8) | [186](#s186) → [209](#s209) → [210](#s210) → [211](#s211) |
| <a id="f62"></a>62 | [Deleting a book from device](https://mobbin.com/flows/8cfa8b0d-a056-40e8-a436-80370b1368bf) | [211](#s211) → [212](#s212) → [213](#s213) |
| <a id="f63"></a>63 | [Adding a book to collection](https://mobbin.com/flows/324008fd-238e-4697-ac16-e5c41701b78f) | [211](#s211) → [214](#s214) → [215](#s215) |
| <a id="f64"></a>64 | [Switching to list view](https://mobbin.com/flows/689647c4-dc3e-49af-a18c-a22de8f140e1) | [209](#s209) → [216](#s216) |
| <a id="f65"></a>65 | [Sorting Library](https://mobbin.com/flows/1daddf8d-1e2f-4bb7-8b0a-a7ee81e25b72) | [209](#s209) → [217](#s217) → [218](#s218) |
| <a id="f66"></a>66 | [Book Store](https://mobbin.com/flows/90741332-da32-4449-b2af-005bc3f70ea0) | [007](#s007) → [219](#s219) → [220](#s220) → [221](#s221) → [222](#s222) → [223](#s223) |
| <a id="f67"></a>67 | [Top charts](https://mobbin.com/flows/816b5a26-2d9a-4692-bce1-065a5b7ba463) | [221](#s221) → [224](#s224) → [225](#s225) → [226](#s226) → [227](#s227) |
| <a id="f68"></a>68 | [Chart detail](https://mobbin.com/flows/14d967fb-b537-43ca-bc1f-fbab31b882b8) | [224](#s224) → [228](#s228) |
| <a id="f69"></a>69 | [Section detail](https://mobbin.com/flows/97c10cd5-c028-48c5-83f0-85f891fe42e5) | [219](#s219) → [229](#s229) → [230](#s230) → [231](#s231) → [232](#s232) → [233](#s233) → [234](#s234) |
| <a id="f70"></a>70 | [Category detail (section detail)](https://mobbin.com/flows/6e8a7a59-6ca6-490f-9053-5ac3f3579af9) | [234](#s234) → [235](#s235) |
| <a id="f71"></a>71 | [Audiobooks](https://mobbin.com/flows/d199a974-aff0-4d47-a3e2-49c0eec75f86) | [007](#s007) → [236](#s236) → [237](#s237) → [238](#s238) → [239](#s239) → [240](#s240) → [241](#s241) |
| <a id="f72"></a>72 | [Category detail (audio book)](https://mobbin.com/flows/69907812-c280-49b2-9391-79e8d21cd5f4) | [236](#s236) → [242](#s242) → [243](#s243) → [244](#s244) |
| <a id="f73"></a>73 | [Searching Apple Books](https://mobbin.com/flows/9b2fd778-1f75-43d2-a1bc-d54fa0db54e7) | [007](#s007) → [245](#s245) → [246](#s246) → [247](#s247) → [248](#s248) → [249](#s249) |
| <a id="f74"></a>74 | [Profile](https://mobbin.com/flows/2b916b4b-ffff-4c0f-876d-56e05b986844) | [004](#s004) → [250](#s250) → [251](#s251) |
| <a id="f75"></a>75 | [Books](https://mobbin.com/flows/312d16a5-f886-472d-a03e-83a74e64ab0b) | [250](#s250) → [252](#s252) → [253](#s253) |
| <a id="f76"></a>76 | [Turning on notifications](https://mobbin.com/flows/b4413013-355d-41ee-a563-ff5f91919cd8) | [250](#s250) → [254](#s254) → [255](#s255) → [256](#s256) |
| <a id="f77"></a>77 | [Changing notification settings](https://mobbin.com/flows/25be2881-f481-4dc1-9d9a-336b2975382e) | [256](#s256) → [257](#s257) → [258](#s258) |
| <a id="f78"></a>78 | [Manage hidden purchases](https://mobbin.com/flows/8b5187b7-805c-45ed-9da5-d228dd74cd07) | [250](#s250) → [259](#s259) → [260](#s260) → [261](#s261) → [262](#s262) |
| <a id="f79"></a>79 | [Redeem gift card](https://mobbin.com/flows/7456c2ba-b53a-4b59-a7a8-fa3d0a62443c) | [250](#s250) → [263](#s263) → [264](#s264) → [265](#s265) |
| <a id="f80"></a>80 | [Logging out](https://mobbin.com/flows/d0a7ffc6-bd30-438e-a798-7f44c6be2f04) | [251](#s251) → [266](#s266) |
| <a id="f81"></a>81 | [Logging in](https://mobbin.com/flows/fcebe85a-341f-4e37-9d2d-5be598324c03) | [266](#s266) → [267](#s267) → [268](#s268) → [269](#s269) → [270](#s270) → [271](#s271) → [272](#s272) |
| <a id="f82"></a>82 | [Widgets](https://mobbin.com/flows/36ff022f-8441-4d05-8a5f-220712a5c3c7) | [273](#s273) |

## Screen guide

These are observations of the reference application. Interaction descriptions use the surrounding source flow. Verification suggestions identify behavior that the stills alone cannot establish. Numbered PNG links point into the local reference archive and require that archive to be available.

[Welcome and permission](#s001) · [Home and discovery](#s004) · [Bestsellers and editions](#s014) · [Series, sorting and authors](#s025) · [Reviews and edition information](#s035) · [Sampling and acquisition](#s055) · [Opening a publication and finding a passage](#s069) · [Typography, page turns and light](#s084) · [Custom themes and resetting options](#s102) · [Orientation, line guide and bookmarks](#s119) · [Audiobook acquisition and playback](#s131) · [Publisher detail, preferences and completion history](#s145) · [Home actions and availability](#s160) · [Editorial stories and club picks](#s169) · [Daily goals and streaks](#s179) · [Library and collections](#s185) · [Manual ordering, deletion and display choices](#s201) · [Book Store, charts and sections](#s219) · [Audiobooks and categories](#s236) · [Search](#s245) · [Account, purchases and notifications](#s250) · [Hidden purchases, redemption and account handoff](#s259) · [Widgets](#s273)

### Welcome and permission

<a id="s001"></a>**[001](https://mobbin.com/screens/909d872c-73c6-4945-9315-ee4b88778549)** · [PNG](../references/mobbin/screens/001.png) · [Flow 1](#f1)

A rounded white welcome sheet floats above a neutral backdrop. The small orange book icon and short introductory copy leave generous space for the privacy summary and a single black Get Started button along the bottom.

<a id="s002"></a>**[002](https://mobbin.com/screens/f85502b2-4f8f-4e32-bf0c-0b9fde22c439)** · [PNG](../references/mobbin/screens/002.png) · [Flow 1](#f1)

The same sheet now leads with a gray phone illustration and a floating notification. Continue stays in the original thumb position. A second, lighter Not Now action lets the reader bypass the invitation.

<a id="s003"></a>**[003](https://mobbin.com/screens/033c9a66-a80c-4f28-897f-542f0a81af00)** · [PNG](../references/mobbin/screens/003.png) · [Flow 1](#f1)

The system permission alert dims the entire introduction, including its navigation. Neither the illustration nor the app’s own Continue button should remain active until iOS returns a decision.

### Home and discovery

<a id="s004"></a>**[004](https://mobbin.com/screens/f4688b5b-bbd4-43aa-9da7-edd780d338fb)** · [PNG](../references/mobbin/screens/004.png) · [Flow 1](#f1) · [Flow 54](#f54) · [Flow 74](#f74)

Home first shows a collection of genre gateways. Each white card places its label at left and overlapping jackets at right. The regional bar has three destinations and a separate circular Search control.

<a id="s005"></a>**[005](https://mobbin.com/screens/93c66e7d-caed-4847-a786-022f830a7170)** · [PNG](../references/mobbin/screens/005.png) · [Flow 2](#f2) · [Flow 3](#f3) · [Flow 4](#f4)

Current Bestsellers now occupies the first rail. Portrait covers cast light shadows below a short subtitle. A lower row of square bargain audiobooks and the fourth destination in the bar identify this storefront’s audio support.

<a id="s006"></a>**[006](https://mobbin.com/screens/1d647c3c-d9f1-4f50-a79f-3bd59dfca50a)** · [PNG](../references/mobbin/screens/006.png) · [Flow 2](#f2)

A compact green Continue tile appears above the ranking. A second persistent strip above the tab bar shows the active recording, remaining time and playback controls. The store remains scrollable while audio plays.

<a id="s007"></a>**[007](https://mobbin.com/screens/55584e59-48c8-4587-9c69-9099a12d8957)** · [PNG](../references/mobbin/screens/007.png) · [Flow 2](#f2) · [Flow 66](#f66) · [Flow 71](#f71) · [Flow 73](#f73)

Continue remains visible with two editions of the same title. A Top Picks carousel follows. A full collage card and a clipped next card make the horizontal affordance legible without a page indicator.

<a id="s008"></a>**[008](https://mobbin.com/screens/192a12ff-b52e-4c61-941e-aa746813e0f4)** · [PNG](../references/mobbin/screens/008.png) · [Flow 2](#f2) · [Flow 49](#f49)

Swiping Top Picks exposes a large month numeral in a blue graphic. The surrounding Home heading, reading ring and current-title row stay fixed relative to the page, separating carousel movement from vertical navigation.

<a id="s009"></a>**[009](https://mobbin.com/screens/5b339e8b-c5a2-436b-a652-bbcbbe47a41f)** · [PNG](../references/mobbin/screens/009.png) · [Flow 2](#f2) · [Flow 50](#f50)

A blue staff recommendation sits beside a pale club selection. The typography and imagery change with the editorial theme while both cards retain the same generous corner radius, width and caption position.

<a id="s010"></a>**[010](https://mobbin.com/screens/67b0189e-08be-49b4-b6f5-0744a79fc27a)** · [PNG](../references/mobbin/screens/010.png) · [Flow 2](#f2)

Scrolling past the hero reveals a price-led audio shelf followed by free reading. The change from square covers to tall jackets communicates format even before a reader inspects a title.

<a id="s011"></a>**[011](https://mobbin.com/screens/c0146e55-6cdd-4577-9469-78b8edfbd4b9)** · [PNG](../references/mobbin/screens/011.png) · [Flow 2](#f2)

Several narrow mystery covers fit on a single rail. Larger Customer Favorites jackets below trade density for emphasis. A partially visible romance shelf shows that the next discovery category is only a short scroll away.

<a id="s012"></a>**[012](https://mobbin.com/screens/4c868d50-6fc5-4194-9641-43a697a8f3c9)** · [PNG](../references/mobbin/screens/012.png) · [Flow 2](#f2)

An empty daily arc terminates Home. A large zero duration and a five-minute target make the initial state explicit, and a full-width dark button routes someone with no active title to the store.

<a id="s013"></a>**[013](https://mobbin.com/screens/38a6807e-b167-43bc-a04c-d3660b790813)** · [PNG](../references/mobbin/screens/013.png) · [Flow 2](#f2)

After the target is met, a blue semicircle surrounds a checkmark and 37 minutes. Adjust Goal is secondary. The black primary button now continues a specific book, keeping the achievement directly connected to reading.

### Bestsellers and editions

<a id="s014"></a>**[014](https://mobbin.com/screens/5f63b9cb-69a8-4359-93bf-673bd92300f6)** · [PNG](../references/mobbin/screens/014.png) · [Flow 3](#f3)

Opening Current Bestsellers replaces the Home title with a back affordance and a large section heading. The first ranked titles include jacket, author and a compact price chip, followed by a free-book category.

<a id="s015"></a>**[015](https://mobbin.com/screens/73f3d732-072c-4611-8046-7b106101ec64)** · [PNG](../references/mobbin/screens/015.png) · [Flow 3](#f3)

Scrolling the category keeps a compact back control visible. The free section uses Get chips. Under it the audiobook row switches to square art, retaining equivalent title and price alignment.

<a id="s016"></a>**[016](https://mobbin.com/screens/5116582e-a95f-4cff-ac81-d5affed183e9)** · [PNG](../references/mobbin/screens/016.png) · [Flow 4](#f4)

A gray, cover-derived stage surrounds an upcoming edition. The white action displays a price and an expected date. The round close button and grouped plus and overflow controls stay separate from the acquisition action.

<a id="s017"></a>**[017](https://mobbin.com/screens/9a5bc41c-e8c0-4fbc-8ed6-cfa7db67188a)** · [PNG](../references/mobbin/screens/017.png) · [Flow 4](#f4) · [Flow 5](#f5) · [Flow 8](#f8)

A green edition of Pride and Prejudice places its cover above the series link, centered title, author and rating. The inset format card offers Sample and Get side by side. Linked audiobook information starts below it.

<a id="s018"></a>**[018](https://mobbin.com/screens/6d0fe15c-0760-43f0-9fe4-77118bd1c4e7)** · [PNG](../references/mobbin/screens/018.png) · [Flow 4](#f4) · [Flow 17](#f17)

The same green edition now belongs to the reader. A single wide Read button occupies the previous two-button region, with no need to navigate back to the Library before opening it.

<a id="s019"></a>**[019](https://mobbin.com/screens/c7044d4e-1770-4d8d-829b-6c4e08b4c5e6)** · [PNG](../references/mobbin/screens/019.png) · [Flow 4](#f4) · [Flow 34](#f34)

A short upward scroll exposes View the Audiobook. A square thumbnail, narrator credit and Get chip distinguish this related recording from the active ebook without replacing the edition header.

<a id="s020"></a>**[020](https://mobbin.com/screens/bc598471-9ec0-4a34-a7f1-99d94ff0c551)** · [PNG](../references/mobbin/screens/020.png) · [Flow 4](#f4)

The gradient gives way to a white detail surface. Publisher copy truncates with More, followed by a horizontally scrolling review and jackets from the same series. Close and overflow remain reachable above the content.

<a id="s021"></a>**[021](https://mobbin.com/screens/bbb58334-759e-4eb4-bccd-4c4d01bc6eca)** · [PNG](../references/mobbin/screens/021.png) · [Flow 4](#f4)

A separate editorial review uses a centered emblem and tinted background before the publisher block. Professional commentary and customer opinions have distinct visual treatments and independent expansion points.

<a id="s022"></a>**[022](https://mobbin.com/screens/0e730790-9205-4ee9-9916-9c0d62334c69)** · [PNG](../references/mobbin/screens/022.png) · [Flow 4](#f4)

Other Books in This Series expands into a portrait shelf with individual Get controls. A rail of smaller related recommendations follows. A translucent top edge keeps floating controls legible against moving artwork.

<a id="s023"></a>**[023](https://mobbin.com/screens/ad74a88d-7a4c-4f6b-a542-b9842a9e4ac1)** · [PNG](../references/mobbin/screens/023.png) · [Flow 4](#f4)

The author’s other recordings appear as square thumbnails with prices. A separate similarity shelf returns to portrait art, allowing the reader to distinguish format changes from author-based navigation.

<a id="s024"></a>**[024](https://mobbin.com/screens/f61ff7ab-19f1-499a-9786-5e76b8c76050)** · [PNG](../references/mobbin/screens/024.png) · [Flow 4](#f4)

The lower detail page compresses genre recommendations into one narrow rail, then switches to dense text describing platform requirements, edition versions and terms. These low-frequency details remain reachable without crowding the stage.

### Series, sorting and authors

<a id="s025"></a>**[025](https://mobbin.com/screens/eb771307-8d4e-43be-82d5-49a5796117a6)** · [PNG](../references/mobbin/screens/025.png) · [Flow 5](#f5)

The series page replaces the single jacket with an overlapping stack. A warm gradient follows the foremost cover, and the centered heading reports the collection and size. A suggested free title sits above a white format switcher.

<a id="s026"></a>**[026](https://mobbin.com/screens/4e1dc909-dcca-474e-b89b-de5ef1521824)** · [PNG](../references/mobbin/screens/026.png) · [Flow 5](#f5)

As the stack scrolls away, Books remains selected in a dark capsule. Rows share a leading cover, title, author and rating with a trailing Get button that sits on the same axis throughout the list.

<a id="s027"></a>**[027](https://mobbin.com/screens/25186079-b58a-475c-84fd-0cd7cdeee666)** · [PNG](../references/mobbin/screens/027.png) · [Flow 5](#f5)

Switching to Audiobooks changes the stack to square artwork, the gradient to green, the series count and the suggestion to a recording. The tab change affects the entire header along with the results.

<a id="s028"></a>**[028](https://mobbin.com/screens/b836f3da-8d07-48b4-8f20-e3c40ec6b30c)** · [PNG](../references/mobbin/screens/028.png) · [Flow 5](#f5)

The audio rows retain square artwork at small scale. Tight spacing, rating counts and aligned Get controls let the reader inspect several recordings before committing to one.

<a id="s029"></a>**[029](https://mobbin.com/screens/a20dc904-9649-4cc2-b398-b9226311c3d6)** · [PNG](../references/mobbin/screens/029.png) · [Flow 6](#f6)

Entering a series from search retains the active term at the bottom. A brown edition stack sits above a Books-only list. Back leads to the previous search without forcing a fresh query.

<a id="s030"></a>**[030](https://mobbin.com/screens/e0611949-5250-4a31-9a63-670e8e887452)** · [PNG](../references/mobbin/screens/030.png) · [Flow 6](#f6) · [Flow 7](#f7)

The top-right overflow offers Share, collection scope and sort order. The menu adopts the stage’s tint and uses checkmarks so both the current scope and ordering remain visible at once.

<a id="s031"></a>**[031](https://mobbin.com/screens/dab36c2a-0d25-44e9-a8c9-7c567b4a2f20)** · [PNG](../references/mobbin/screens/031.png) · [Flow 6](#f6)

Dismissing the filter returns to the same stack and current query. The filtered list still begins below the white boundary, preserving orientation while the reader evaluates which entries remain.

<a id="s032"></a>**[032](https://mobbin.com/screens/0a1be8e9-1f8c-4de4-8b3d-4fd22ba30a8e)** · [PNG](../references/mobbin/screens/032.png) · [Flow 7](#f7)

During reordering, gray image blocks and line placeholders replace the rows. The hero and bottom search field remain usable visual anchors while the ordered title set updates.

<a id="s033"></a>**[033](https://mobbin.com/screens/14fa0872-5749-4ace-8151-8d41a175a61e)** · [PNG](../references/mobbin/screens/033.png) · [Flow 7](#f7)

Results now begin with alphabetically ordered titles and their updated covers. The header and active query stay in place, allowing direct comparison with the previous ordering.

<a id="s034"></a>**[034](https://mobbin.com/screens/a9e13dc6-0952-4b93-879f-7fa8a83134f4)** · [PNG](../references/mobbin/screens/034.png) · [Flow 8](#f8)

The author page uses a restrained white background. Books and Audiobooks form separate cover rails beneath a centered name. A reader can inspect another format here without reopening the original title.

### Reviews and edition information

<a id="s035"></a>**[035](https://mobbin.com/screens/c9043605-b853-45ec-98b1-69fa25604011)** · [PNG](../references/mobbin/screens/035.png) · [Flow 9](#f9) · [Flow 14](#f14) · [Flow 15](#f15) · [Flow 16](#f16) · [Flow 40](#f40) · [Flow 41](#f41)

This peach edition of Pride and Prejudice has different artwork and a different rating from the green edition. The selected title’s gradient reaches the metadata and white Get button, then gives way to publisher text.

<a id="s036"></a>**[036](https://mobbin.com/screens/2a8dce66-9299-40a6-962a-ac9184d716b7)** · [PNG](../references/mobbin/screens/036.png) · [Flow 9](#f9)

Customer Reviews opens with an oversized numeric average, a five-row distribution chart and a right-aligned rating count. The first reviews appear in pale gray rounded rectangles with title, text and a small metadata footer.

<a id="s037"></a>**[037](https://mobbin.com/screens/836ccbde-057f-40b1-81ef-bf74f59e9229)** · [PNG](../references/mobbin/screens/037.png) · [Flow 9](#f9) · [Flow 10](#f10) · [Flow 11](#f11)

A five-star input now separates the summary from the reviews. Pale unselected stars invite a rating. A compose icon near the upper trailing edge opens the longer writing path.

<a id="s038"></a>**[038](https://mobbin.com/screens/b0be92c8-8fc7-44fb-8770-fddb232813bf)** · [PNG](../references/mobbin/screens/038.png) · [Flow 9](#f9)

Scrolling through the reviews accommodates short, long and non-Latin entries. The navigation title stays centered, and individual cards expand vertically to expose text and the author and date footer.

<a id="s039"></a>**[039](https://mobbin.com/screens/898d2499-3ad4-454e-802d-0cdf0a731f82)** · [PNG](../references/mobbin/screens/039.png) · [Flow 10](#f10)

Opening Sort places four review orderings over the list. The current option has a checkmark. One filled star in the separate input remains visible behind the menu, distinguishing personal rating from ordering.

<a id="s040"></a>**[040](https://mobbin.com/screens/f4d26bd4-d6bb-4d2b-bf6c-b17e1836e2db)** · [PNG](../references/mobbin/screens/040.png) · [Flow 10](#f10)

Returning to the sorted view changes the leading review. The aggregate and personal star selection retain their positions and values, so only the order of the cards communicates the result.

<a id="s041"></a>**[041](https://mobbin.com/screens/7249105b-e29f-4428-8ac9-6dcfbc42185f)** · [PNG](../references/mobbin/screens/041.png) · [Flow 11](#f11)

The writing sheet keeps a tiny cover above the prompt and pairs cancel with a dim confirmation button. Five empty stars and separate title and body placeholders show the inputs before typing.

<a id="s042"></a>**[042](https://mobbin.com/screens/e44efc2a-ca0d-49cd-bc5d-121375de56da)** · [PNG](../references/mobbin/screens/042.png) · [Flow 11](#f11)

Selecting the last star fills all five in black. A brief acknowledgment replaces the prompt under the stars and the upper confirmation becomes active even with the written fields empty.

<a id="s043"></a>**[043](https://mobbin.com/screens/fad28f97-cd32-41b0-9239-3816057617e9)** · [PNG](../references/mobbin/screens/043.png) · [Flow 11](#f11)

The on-screen keyboard pushes into the lower sheet while the title and first line of review remain in view. The text cursor sits at the end of the body, distinct from the bolder title.

<a id="s044"></a>**[044](https://mobbin.com/screens/3123d66c-8f3a-4c49-828e-7234843373d7)** · [PNG](../references/mobbin/screens/044.png) · [Flow 11](#f11) · [Flow 12](#f12) · [Flow 13](#f13)

Reopening a saved review restores both fields and the selected stars. A red row with a trash symbol appears directly below the editor, making the consequences of deletion visible.

<a id="s045"></a>**[045](https://mobbin.com/screens/953636ca-48eb-4680-bab1-a6f831da301a)** · [PNG](../references/mobbin/screens/045.png) · [Flow 11](#f11)

A small nickname dialog covers the editor. A sentence explains where the name will appear. The keyboard stays ready, and confirmation is unavailable until the reader enters a value.

<a id="s046"></a>**[046](https://mobbin.com/screens/86d7cc9e-0076-4fdc-b9f8-0b0d36e4bdda)** · [PNG](../references/mobbin/screens/046.png) · [Flow 11](#f11)

Entering a nickname enables confirmation. The original stars and title remain visible through dimming behind the alert, allowing cancellation without abandoning the review.

<a id="s047"></a>**[047](https://mobbin.com/screens/83308487-5e47-48fc-bbdb-ca3b3fa1e373)** · [PNG](../references/mobbin/screens/047.png) · [Flow 11](#f11)

The review list shows five filled personal stars and an acknowledgment. The distribution chart remains above them and the prior search field returns below the cards.

<a id="s048"></a>**[048](https://mobbin.com/screens/b3994538-357d-4c4e-8747-0f0a102b23a3)** · [PNG](../references/mobbin/screens/048.png) · [Flow 11](#f11)

A conflicting nickname triggers a compact error dialog over the existing composer. An acknowledgment gives the reader a way back to correct the name without rewriting the review.

<a id="s049"></a>**[049](https://mobbin.com/screens/3625af42-d9c2-4fb0-9b2f-2ee260a36460)** · [PNG](../references/mobbin/screens/049.png) · [Flow 12](#f12)

The revised draft now shows four filled stars and one empty star. Its previous text and destructive action remain intact, so the reader can change the rating independently.

<a id="s050"></a>**[050](https://mobbin.com/screens/ceb0ac0f-586c-44cd-93ea-fd03980e0b97)** · [PNG](../references/mobbin/screens/050.png) · [Flow 12](#f12)

Returning to Customer Reviews displays the four-star choice in the personal input. The large product-wide average is visually distinct from that input and remains stable in this capture.

<a id="s051"></a>**[051](https://mobbin.com/screens/f5c6155c-60be-4a2c-838f-a7e2a0b6501e)** · [PNG](../references/mobbin/screens/051.png) · [Flow 13](#f13)

Selecting the red removal action opens a second destructive confirmation. The underlying fields and sheet controls dim together until the reader cancels or confirms the irreversible change.

<a id="s052"></a>**[052](https://mobbin.com/screens/b0fa0ae7-6ff3-4835-8809-35c55ac7e396)** · [PNG](../references/mobbin/screens/052.png) · [Flow 13](#f13)

Returning to the edition shows the peach stage and the acquired Read state. The publisher block is still beneath it. Ownership of the book survives the review action.

<a id="s053"></a>**[053](https://mobbin.com/screens/06c1cbd3-818a-40fa-862c-9864c45939ac)** · [PNG](../references/mobbin/screens/053.png) · [Flow 14](#f14)

Edition Details rises as a white sheet with a thumbnail and close circle. Small labeled rows report rating, release, language, length, size and publisher, followed by a separate accessibility section.

<a id="s054"></a>**[054](https://mobbin.com/screens/decb1855-66d0-4bbb-ba01-bf19cbfa8955)** · [PNG](../references/mobbin/screens/054.png) · [Flow 14](#f14)

Accessibility opens its own sheet. Adjustable layout and contrast each have an icon, label and explanatory text, giving the publisher’s claims a readable hierarchy independent of the description.

### Sampling and acquisition

<a id="s055"></a>**[055](https://mobbin.com/screens/c4424a28-3a13-4c32-b94d-29ae8cb7d242)** · [PNG](../references/mobbin/screens/055.png) · [Flow 15](#f15)

Opening Sample removes the browsing controls. A generous white field surrounds a single tall jacket, with a faint horizontal line and soft shadow grounding the cover.

<a id="s056"></a>**[056](https://mobbin.com/screens/142bafd9-d52c-400d-ab62-1feac4016f58)** · [PNG](../references/mobbin/screens/056.png) · [Flow 15](#f15)

A rounded tip appears over the lower edge of the jacket and points toward the reading controls. A small text icon and close affordance distinguish it from the sample itself.

<a id="s057"></a>**[057](https://mobbin.com/screens/8a779f3b-03d0-4660-b475-3d5e86587616)** · [PNG](../references/mobbin/screens/057.png) · [Flow 15](#f15)

The tip carries forward onto the first chapter. A centered Sample label, chapter heading, ornamental rule and justified text establish the reading surface. A page numeral and menu sit along the bottom.

<a id="s058"></a>**[058](https://mobbin.com/screens/deccdf5c-5fda-42e2-94f0-2523369e690c)** · [PNG](../references/mobbin/screens/058.png) · [Flow 15](#f15)

Dismissing the tip exposes a floating acquisition card with thumbnail, title, author and dark Get button. A close control appears at the top and the page counter expands to include the sample length.

<a id="s059"></a>**[059](https://mobbin.com/screens/c196dc8a-cfbc-4f2f-907a-5ab5152eb270)** · [PNG](../references/mobbin/screens/059.png) · [Flow 15](#f15)

Tapping the text clears the floating card and close control. The Sample label and page numeral remain as quiet orientation cues, freeing the lower lines for uninterrupted reading.

<a id="s060"></a>**[060](https://mobbin.com/screens/bf56237a-699e-4c80-a0cd-757a246ce782)** · [PNG](../references/mobbin/screens/060.png) · [Flow 15](#f15)

The next page begins with a continuation of prose instead of repeating a chapter heading. The small numeral advances to two while the label remains centered.

<a id="s061"></a>**[061](https://mobbin.com/screens/8a61662f-e098-42bb-a4f3-9a5ed35cb8a0)** · [PNG](../references/mobbin/screens/061.png) · [Flow 15](#f15)

A diagonal paper curl covers part of both passages during a gesture. The lightly shaded reverse and curved shadow show direction and progress before the turn commits.

<a id="s062"></a>**[062](https://mobbin.com/screens/f441c995-dfc3-45af-9e43-bf5959ed1d6f)** · [PNG](../references/mobbin/screens/062.png) · [Flow 15](#f15)

The page lies flat again with the second-page numeral. This resting frame is visually close to 060. Keeping it in sequence distinguishes the end of the gesture from its starting point.

<a id="s063"></a>**[063](https://mobbin.com/screens/a824f438-e4b1-4a25-91f9-724b657ce5f1)** · [PNG](../references/mobbin/screens/063.png) · [Flow 15](#f15)

The last sample page contains only a few lines and an explicit link back to an earlier location. The Get card returns near the bottom with the final sample page number.

<a id="s064"></a>**[064](https://mobbin.com/screens/e817e06e-149b-424b-93cf-12b392c17290)** · [PNG](../references/mobbin/screens/064.png) · [Flow 16](#f16)

The store dims behind an acquisition sheet summarizing the chosen edition and account context. A single system-owned Get action requests confirmation, leaving the edition itself unchanged until success.

<a id="s065"></a>**[065](https://mobbin.com/screens/35e59b12-c274-46ba-ac3b-0c049e56d60f)** · [PNG](../references/mobbin/screens/065.png) · [Flow 16](#f16)

A blue check and completion label replace the action in the lower sheet. The thumbnail and title still identify which request succeeded as the sheet prepares to dismiss.

<a id="s066"></a>**[066](https://mobbin.com/screens/73c32c36-5261-4083-9c09-67fc2e61bca4)** · [PNG](../references/mobbin/screens/066.png) · [Flow 16](#f16)

Back on the undimmed edition, an indeterminate spinner replaces Get while Sample is still available. This short transition separates confirmation from availability.

<a id="s067"></a>**[067](https://mobbin.com/screens/09c1797d-38f0-4116-b478-dafe264d428a)** · [PNG](../references/mobbin/screens/067.png) · [Flow 16](#f16)

The action expands to full width and shows a circular progress indicator with a stop control. Its footprint matches the final Read button so adjacent content stays steady during loading.

<a id="s068"></a>**[068](https://mobbin.com/screens/3e8b6690-3b90-4bb5-82b4-f1153caf44fd)** · [PNG](../references/mobbin/screens/068.png) · [Flow 16](#f16)

Read replaces progress on the peach edition. Opening it should enter the full publication at the nearest corresponding passage, including when the sample was partially read.

### Opening a publication and finding a passage

<a id="s069"></a>**[069](https://mobbin.com/screens/85456030-39bd-46df-ae9a-5150b5ae8a17)** · [PNG](../references/mobbin/screens/069.png) · [Flow 17](#f17)

The full reader uses the title where the sample label used to sit. The first chapter is framed by close and menu controls and a full-book page count, with no floating Get card.

<a id="s070"></a>**[070](https://mobbin.com/screens/2268d98b-d666-4bdf-9247-6e3b8ebf7c50)** · [PNG](../references/mobbin/screens/070.png) · [Flow 17](#f17)

Mid-turn, the reverse of the paper bends through the center of the display. The footer remains faintly visible behind the fold, helping the eye follow motion between pages.

<a id="s071"></a>**[071](https://mobbin.com/screens/535e2c32-e793-4670-b87c-586afde71c48)** · [PNG](../references/mobbin/screens/071.png) · [Flow 17](#f17)

The quiet reading state retains an upper-left return marker to a previous page. Its position distinguishes a reversible jump from sequential page turning.

<a id="s072"></a>**[072](https://mobbin.com/screens/8585cf43-ea33-4d3c-8d00-e6e7a566f78b)** · [PNG](../references/mobbin/screens/072.png) · [Flow 18](#f18)

A tap reveals standard controls again. The denominator differs from 069, a useful warning that edition, layout and text settings can change pagination without changing the source passage.

<a id="s073"></a>**[073](https://mobbin.com/screens/a1b0626c-068c-41b1-a224-b1622b40d249)** · [PNG](../references/mobbin/screens/073.png) · [Flow 18](#f18)

A blue check and brief achievement message temporarily occupy the top margin while a sample’s final text and Get card remain readable. The interruption fits inside the existing reading surface.

<a id="s074"></a>**[074](https://mobbin.com/screens/b6e65839-f87c-41ef-bacf-b5dd19ce5c67)** · [PNG](../references/mobbin/screens/074.png) · [Flow 19](#f19)

The top status switches from book title to a count of pages left in the chapter. Close, page count and the lower trailing menu retain their positions.

<a id="s075"></a>**[075](https://mobbin.com/screens/deb26c2b-9819-41c6-8d6a-bb53b14ed2c4)** · [PNG](../references/mobbin/screens/075.png) · [Flow 19](#f19) · [Flow 20](#f20) · [Flow 21](#f21) · [Flow 29](#f29) · [Flow 30](#f30) · [Flow 33](#f33)

A compact menu rises from the lower-right edge. Contents includes percentage progress. Search and Themes follow in separate ribbons above four circular shortcuts for sharing, orientation, line guide and bookmarks.

<a id="s076"></a>**[076](https://mobbin.com/screens/f4100da8-5edc-46ba-93bf-a68d2a541c02)** · [PNG](../references/mobbin/screens/076.png) · [Flow 19](#f19)

Contents opens above a dim reader, repeating the cover, book name and total pagination. A shaded current chapter leads a long list of chapter titles with right-aligned page numbers.

<a id="s077"></a>**[077](https://mobbin.com/screens/3f69946c-6ee0-499d-970f-2858d5e846d2)** · [PNG](../references/mobbin/screens/077.png) · [Flow 19](#f19)

Scrolling down this sheet keeps the book identity pinned. The chapter range has advanced into the forties and fifties while the corresponding page offsets remain easy to scan.

<a id="s078"></a>**[078](https://mobbin.com/screens/7c48f536-6864-4209-8407-fe3e48bb179c)** · [PNG](../references/mobbin/screens/078.png) · [Flow 19](#f19)

Choosing chapter 50 replaces the text immediately. The previous page becomes a return anchor at upper left, and the new footer advances to a distant page in the book.

<a id="s079"></a>**[079](https://mobbin.com/screens/0f668b2b-6896-45d4-91fc-cbaf10113397)** · [PNG](../references/mobbin/screens/079.png) · [Flow 19](#f19)

Opening the same menu now displays a high completion percentage and later page count. The menu’s geometry is constant across chapters even as progress updates.

<a id="s080"></a>**[080](https://mobbin.com/screens/e5a558af-b3fc-4130-b616-d079cb48a70c)** · [PNG](../references/mobbin/screens/080.png) · [Flow 20](#f20)

Search Book opens as a mostly empty white sheet with its title centered above an input and close button at the bottom. Its placeholder scopes the query to this publication.

<a id="s081"></a>**[081](https://mobbin.com/screens/df9458bb-93ae-4866-b225-8d4a0f9e23d4)** · [PNG](../references/mobbin/screens/081.png) · [Flow 20](#f20)

Results for the entered term form a vertical list. Each result includes a chapter, a right-aligned page reference and a short excerpt. Emphasis on the matching word helps distinguish nearby hits from the same chapter.

<a id="s082"></a>**[082](https://mobbin.com/screens/d6766fdb-6038-4359-99d3-adf6a50ca363)** · [PNG](../references/mobbin/screens/082.png) · [Flow 20](#f20)

Selecting a result returns to the page with a blue highlight on the matched word. A marker at the upper left preserves the old reading location while the footer reports the current position.

<a id="s083"></a>**[083](https://mobbin.com/screens/bcbe308a-7ae6-4334-97b1-d0258593fced)** · [PNG](../references/mobbin/screens/083.png) · [Flow 20](#f20)

Reopening Search with an empty field now reveals Recent Searches and a Clear action. A magnifier precedes the stored term so it reads as a repeatable query.

### Typography, page turns and light

<a id="s084"></a>**[084](https://mobbin.com/screens/7dad1a59-4e82-4565-bc00-f251ced307a4)** · [PNG](../references/mobbin/screens/084.png) · [Flow 21](#f21) · [Flow 22](#f22) · [Flow 23](#f23) · [Flow 24](#f24) · [Flow 25](#f25) · [Flow 26](#f26)

Themes & Settings occupies the lower portion of a dimmed reading surface. Text-size buttons, turn style, appearance and a luminance slider sit above six theme swatches. A border indicates Original.

<a id="s085"></a>**[085](https://mobbin.com/screens/319ca8b6-3832-4a24-8daa-c71a1e468809)** · [PNG](../references/mobbin/screens/085.png) · [Flow 21](#f21)

Changing text size immediately changes the scale and line breaks of the chapter visible above the panel. The swatch selection remains on Original so the typography adjustment is independent of theme choice.

<a id="s086"></a>**[086](https://mobbin.com/screens/44a2b436-59f5-4559-affe-e4dc4246c7b0)** · [PNG](../references/mobbin/screens/086.png) · [Flow 22](#f22)

The turn-style popover lists Slide, Curl, Fast Fade and Scroll. A checkmark identifies the current transition and each label has a small directional representation.

<a id="s087"></a>**[087](https://mobbin.com/screens/1addaff0-a6dd-481a-af97-19f4c00ce9fd)** · [PNG](../references/mobbin/screens/087.png) · [Flow 22](#f22)

Selecting Scroll changes the turn-style icon and makes the text behind the sheet continuous. The settings panel stays open for another change.

<a id="s088"></a>**[088](https://mobbin.com/screens/41c4249c-46da-4ae4-a92b-4ae761cceb80)** · [PNG](../references/mobbin/screens/088.png) · [Flow 22](#f22)

Dismissing the panel reveals a longer uninterrupted column with prose crossing both viewport edges. Chapter progress remains close to the top while the menu remains near the lower right.

<a id="s089"></a>**[089](https://mobbin.com/screens/25aa97a8-986c-4f43-a9c5-3c94cd45f470)** · [PNG](../references/mobbin/screens/089.png) · [Flow 22](#f22)

Opening the menu in this mode adds a tall dark vertical scrubber at the right. The menu rows contract into the remaining width beside the control.

<a id="s090"></a>**[090](https://mobbin.com/screens/2620cbb8-a769-46f3-95d6-b1800eb4a4f7)** · [PNG](../references/mobbin/screens/090.png) · [Flow 22](#f22)

During a scrub, a floating preview reports the prospective chapter and page. The text under the preview still identifies the current passage, providing context before release.

<a id="s091"></a>**[091](https://mobbin.com/screens/a483f043-eb34-423c-ab19-bbf50655cef6)** · [PNG](../references/mobbin/screens/091.png) · [Flow 22](#f22)

Releasing the control replaces the visible prose and updates the return marker. The page is now densely filled to the viewport edges and the floating preview has disappeared.

<a id="s092"></a>**[092](https://mobbin.com/screens/8b5ec05b-943e-4e1d-83b3-d38376a4cee1)** · [PNG](../references/mobbin/screens/092.png) · [Flow 23](#f23)

The appearance button opens Light, Dark, Match Device and Match Surroundings. The checkmark alongside Match Device describes the current source of the palette separately from the selected paper theme.

<a id="s093"></a>**[093](https://mobbin.com/screens/e934326b-c637-4937-9a5f-6b05c3cc0a08)** · [PNG](../references/mobbin/screens/093.png) · [Flow 23](#f23)

Selecting Dark recolors the page, panel, controls and swatches together. The Original outline becomes light on a dark surface while the typography remains recognizable.

<a id="s094"></a>**[094](https://mobbin.com/screens/5f20cdc0-bfc3-4b52-9849-ea6130222182)** · [PNG](../references/mobbin/screens/094.png) · [Flow 23](#f23)

With settings dismissed the chapter is entirely white text on a near-black field. Small close, menu and progress controls keep lower visual contrast than the prose.

<a id="s095"></a>**[095](https://mobbin.com/screens/9d3ba691-f5b4-4157-a352-b8e66aeb6385)** · [PNG](../references/mobbin/screens/095.png) · [Flow 23](#f23)

The dark-mode paper curl uses a faint fold and reversed lettering against deep black. A light flash during the turn would materially interrupt this reading state.

<a id="s096"></a>**[096](https://mobbin.com/screens/8d3499e9-13ec-499c-af66-b3ad381d79e0)** · [PNG](../references/mobbin/screens/096.png) · [Flow 23](#f23)

The second page settles with only the small label and numeral visible. White text and generous paragraph spacing preserve contrast after the transition finishes.

<a id="s097"></a>**[097](https://mobbin.com/screens/82864fc0-b710-4b51-bdb4-9fc2918c3ebc)** · [PNG](../references/mobbin/screens/097.png) · [Flow 23](#f23)

Reopening the menu uses dark translucent rows that stay separate from the background. The same hierarchy, progress and four action icons are available without leaving night reading.

<a id="s098"></a>**[098](https://mobbin.com/screens/fea5dd1a-687e-4474-9647-9aac99c10b15)** · [PNG](../references/mobbin/screens/098.png) · [Flow 24](#f24)

The light settings sheet returns with the brightness slider in direct manipulation. A pronounced thumb and dark track show the active value between small and large sun symbols.

<a id="s099"></a>**[099](https://mobbin.com/screens/5e9a0571-0bff-4896-b1f4-371ee61a018b)** · [PNG](../references/mobbin/screens/099.png) · [Flow 24](#f24)

After release, the slider rests around its midpoint. The active theme border and other controls remain stable, suggesting brightness can be adjusted without modifying typography.

<a id="s100"></a>**[100](https://mobbin.com/screens/65e2dd12-c63b-4f78-acbd-708cec678290)** · [PNG](../references/mobbin/screens/100.png) · [Flow 25](#f25)

Selecting Paper shifts the border to the top-right swatch. A gray page tint, serif styling and changed heading dimensions provide a live preview behind the sheet.

<a id="s101"></a>**[101](https://mobbin.com/screens/faf1154b-fe25-40e2-b592-873299f9b8f5)** · [PNG](../references/mobbin/screens/101.png) · [Flow 25](#f25)

Dismissing settings reveals a substantially larger type size and a longer full-book page count. The opening text wraps into more lines and the reader still begins in the same chapter.

### Custom themes and resetting options

<a id="s102"></a>**[102](https://mobbin.com/screens/68fd02a8-0f48-463c-a333-31a9f6699d72)** · [PNG](../references/mobbin/screens/102.png) · [Flow 26](#f26)

Customize Theme opens a taller sheet. Cancel and apply flank a centered title. A live passage preview occupies the upper white block above grouped text and accessibility options.

<a id="s103"></a>**[103](https://mobbin.com/screens/7aad3426-0b77-4873-89cf-934a585e48f1)** · [PNG](../references/mobbin/screens/103.png) · [Flow 26](#f26)

Opening Font expands a list directly below its row. Each face is named, and a trailing checkmark marks Original. The preview stays above the choices for immediate comparison.

<a id="s104"></a>**[104](https://mobbin.com/screens/97f3af16-5aa0-43b9-86db-e3e4ebe11139)** · [PNG](../references/mobbin/screens/104.png) · [Flow 26](#f26)

Selecting Georgia moves the mark to its row and changes the sample’s letterforms. The list remains open so another face can be tried without restarting the editor.

<a id="s105"></a>**[105](https://mobbin.com/screens/5c735898-34ad-4570-bab8-899d5683a0bd)** · [PNG](../references/mobbin/screens/105.png) · [Flow 26](#f26)

With the list closed, Georgia appears as the row value. Activating Bold Text visibly darkens the preview and turns the switch green.

<a id="s106"></a>**[106](https://mobbin.com/screens/d514f166-ab46-4c84-84c6-acde283f0310)** · [PNG](../references/mobbin/screens/106.png) · [Flow 26](#f26) · [Flow 27](#f27)

Enabling the accessibility and layout switch expands controls for fine spacing. The preview and selected font stay visible while the new rows extend past the fold.

<a id="s107"></a>**[107](https://mobbin.com/screens/01ffdb23-c73f-43de-83c0-0e1be28059bb)** · [PNG](../references/mobbin/screens/107.png) · [Flow 27](#f27)

Scrolling the settings area places line spacing, character spacing, word spacing and margins in one group. Each row pairs an icon and slider with a numeric measurement.

<a id="s108"></a>**[108](https://mobbin.com/screens/82e2f758-a4ad-48de-9240-afea672d073c)** · [PNG](../references/mobbin/screens/108.png) · [Flow 27](#f27)

Dragging the line-spacing control increases its multiplier to 1.16. The additional leading appears immediately in the fixed preview while the other controls retain their own values.

<a id="s109"></a>**[109](https://mobbin.com/screens/2a28f2e4-180f-4ef5-8ed1-a54a18ccedcd)** · [PNG](../references/mobbin/screens/109.png) · [Flow 27](#f27)

A larger line-height multiplier and small positive spacing percentages create a more open sample. Numeric labels preserve the exact adjustments after the thumb is released.

<a id="s110"></a>**[110](https://mobbin.com/screens/0b5c7311-d53e-48e1-b761-e6a60a93d3e5)** · [PNG](../references/mobbin/screens/110.png) · [Flow 27](#f27)

The margin control near the bottom shows a small positive inset alongside the changed character and word spacing. The preview now fits fewer words across the available line.

<a id="s111"></a>**[111](https://mobbin.com/screens/d38f164d-2a0c-48a9-857a-6a7abd1d6e93)** · [PNG](../references/mobbin/screens/111.png) · [Flow 27](#f27)

The editor is near the end of its options. Justify Text is off and the preview has uneven trailing edges, illustrating the effect independently of line spacing.

<a id="s112"></a>**[112](https://mobbin.com/screens/4b90f020-1ebb-49ed-8a4e-b709f109f3db)** · [PNG](../references/mobbin/screens/112.png) · [Flow 27](#f27)

Enabling justification makes paragraph lines flush on both sides where possible. The other spacing values persist, exposing how these controls interact.

<a id="s113"></a>**[113](https://mobbin.com/screens/c68f16b1-197e-4f4c-848d-1ff00b8563ae)** · [PNG](../references/mobbin/screens/113.png) · [Flow 27](#f27) · [Flow 28](#f28)

Moving within the sample exposes a longer paragraph. The preview is clipped to its own area and the red Reset Theme action is now available below the layout options.

<a id="s114"></a>**[114](https://mobbin.com/screens/cc838afb-2032-48bf-abec-4ae15e284f0c)** · [PNG](../references/mobbin/screens/114.png) · [Flow 27](#f27)

Applying the changes returns to the smaller settings sheet. The selected swatch shows heavier lettering and a small customization indicator while the page behind it already reflects the new metrics.

<a id="s115"></a>**[115](https://mobbin.com/screens/f46a3373-8555-41b9-baf2-0c4802d222f9)** · [PNG](../references/mobbin/screens/115.png) · [Flow 27](#f27)

The fully exposed page now contains bold, widely spaced prose and a recalculated total page count. The running chapter information and bottom menu are still readable in their established positions.

<a id="s116"></a>**[116](https://mobbin.com/screens/d3378832-46f4-484a-836c-fb357817c3f2)** · [PNG](../references/mobbin/screens/116.png) · [Flow 28](#f28)

Tapping Reset Theme dims the editor and asks for confirmation in a compact alert. Cancel and a red reset action protect a deliberately adjusted theme from an accidental tap.

<a id="s117"></a>**[117](https://mobbin.com/screens/a83c87b2-ce0a-450a-a685-eef410d5628b)** · [PNG](../references/mobbin/screens/117.png) · [Flow 28](#f28)

Confirming reset returns to the swatch grid with Original selected. The custom indicator is gone and the live chapter behind the panel has returned to the lighter default weight.

<a id="s118"></a>**[118](https://mobbin.com/screens/843aa158-e6b8-4791-b3c6-95882e7c9e57)** · [PNG](../references/mobbin/screens/118.png) · [Flow 28](#f28)

Closing the panel reveals the restored white reading surface and ordinary paragraph rhythm. A quiet footer preserves page position without the expanded toolbar.

### Orientation, line guide and bookmarks

<a id="s119"></a>**[119](https://mobbin.com/screens/0819bcd8-64bc-40b5-8874-ed641a23c58b)** · [PNG](../references/mobbin/screens/119.png) · [Flow 29](#f29)

Turning on portrait lock produces a compact status message in the top margin. The chapter stays visible and a close button and menu remain available for further adjustments.

<a id="s120"></a>**[120](https://mobbin.com/screens/a13b6795-f334-4522-88f8-d98a2e6e00be)** · [PNG](../references/mobbin/screens/120.png) · [Flow 29](#f29)

Once the temporary message disappears, the top margin resumes showing chapter progress. This frame shares its visual layout with 074 but belongs to the lock transition.

<a id="s121"></a>**[121](https://mobbin.com/screens/fda02365-2264-4eff-a55e-7850616e58bf)** · [PNG](../references/mobbin/screens/121.png) · [Flow 29](#f29)

The reader menu now gives the lock icon a dark circular selection. This persistent indicator communicates the current setting after the transient message has disappeared.

<a id="s122"></a>**[122](https://mobbin.com/screens/f574a03a-68c3-4790-9237-ba975c2714f0)** · [PNG](../references/mobbin/screens/122.png) · [Flow 30](#f30)

A coach mark explains how to move the line guide. The chapter heading is framed by a bright, shallow strip and the neighboring text is dimmed. A second icon appears in the lower-left margin.

<a id="s123"></a>**[123](https://mobbin.com/screens/b7fe9259-906a-4d37-9949-26bd269cda74)** · [PNG](../references/mobbin/screens/123.png) · [Flow 30](#f30)

A short status at the top confirms that the guide is on. The bright band remains around the heading after the coach mark disappears, leaving the rest of the page softly visible.

<a id="s124"></a>**[124](https://mobbin.com/screens/8a868d50-e016-47a5-88d4-e61514ead594)** · [PNG](../references/mobbin/screens/124.png) · [Flow 30](#f30) · [Flow 31](#f31)

The status returns to chapter progress while the bright guide remains. Its spatial position is independent of the title and close controls.

<a id="s125"></a>**[125](https://mobbin.com/screens/7a0d7ea2-9fc0-4b8c-8c72-5eb33a9e33ec)** · [PNG](../references/mobbin/screens/125.png) · [Flow 30](#f30)

Moving the guide down brings the ornamental divider into sharp focus and fades the preceding heading. The chapter has stayed in place, showing movement of the emphasis region within one page.

<a id="s126"></a>**[126](https://mobbin.com/screens/935fba08-4cc3-4f25-829d-84269f179ad3)** · [PNG](../references/mobbin/screens/126.png) · [Flow 31](#f31) · [Flow 32](#f32)

The guide’s own lower-left menu offers four dimming intensities and a separate off action. A checkmark indicates High, while the highlighted line remains visible behind the menu.

<a id="s127"></a>**[127](https://mobbin.com/screens/141d4b08-c7c9-4e7d-8330-bf0762df904d)** · [PNG](../references/mobbin/screens/127.png) · [Flow 31](#f31)

Reducing dimming restores surrounding text to a more legible gray. The selected line remains black and the guide icon stays available, allowing the reader to tune the level again.

<a id="s128"></a>**[128](https://mobbin.com/screens/e19457f2-cc46-4937-a710-e8de334cab0c)** · [PNG](../references/mobbin/screens/128.png) · [Flow 32](#f32)

Turning the guide off restores normal contrast across the entire page. A temporary status replaces the running header, and the lower-left control has disappeared.

<a id="s129"></a>**[129](https://mobbin.com/screens/aee07a5b-3f98-45f3-8fc0-81e778c7730a)** · [PNG](../references/mobbin/screens/129.png) · [Flow 33](#f33)

A small red badge attaches to the ordinary menu button after a bookmark is saved. The mark uses minimal space and remains distinguishable from the page count.

<a id="s130"></a>**[130](https://mobbin.com/screens/cc63d4a3-6b65-479c-b0e9-30742490e72a)** · [PNG](../references/mobbin/screens/130.png) · [Flow 33](#f33)

The expanded reader menu now includes a Bookmarks & Highlights row with a count of one. Its bookmark shortcut is red, providing a direct route to undo the current page mark.

### Audiobook acquisition and playback

<a id="s131"></a>**[131](https://mobbin.com/screens/99b5684a-4b82-47bf-8352-afdf249b866f)** · [PNG](../references/mobbin/screens/131.png) · [Flow 34](#f34)

Opening the related audiobook presents a new green sheet with square cover art above title and author. Narrator, date and duration distinguish this edition. Preview and Get share a translucent card.

<a id="s132"></a>**[132](https://mobbin.com/screens/8c33586a-394b-4a44-a4b2-a2a60d183e1d)** · [PNG](../references/mobbin/screens/132.png) · [Flow 34](#f34) · [Flow 35](#f35)

After acquisition the card offers a single wide Listen action. The same recording metadata and square jacket remain visible, with publisher information beginning below the colored area.

<a id="s133"></a>**[133](https://mobbin.com/screens/dde18022-e20f-4414-a7b6-63b97b4879ca)** · [PNG](../references/mobbin/screens/133.png) · [Flow 35](#f35)

The player fills the screen with a green vertical gradient and a large square jacket. A grab handle sits at the top. Track 1, an empty timeline and a large play triangle indicate a paused start.

<a id="s134"></a>**[134](https://mobbin.com/screens/d10876dc-288f-424e-811b-c00f78e22b19)** · [PNG](../references/mobbin/screens/134.png) · [Flow 35](#f35) · [Flow 36](#f36) · [Flow 37](#f37) · [Flow 38](#f38)

Starting narration replaces the triangle with pause bars and advances the elapsed time. The track label, details button and symmetric 15-second controls stay aligned as the playback state changes.

<a id="s135"></a>**[135](https://mobbin.com/screens/66d4bad8-6564-4aae-b89f-7f78c00e642b)** · [PNG](../references/mobbin/screens/135.png) · [Flow 35](#f35)

After pausing, the triangle returns while the white segment of the timeline keeps the elapsed position. The recording is ready to resume without a track change.

<a id="s136"></a>**[136](https://mobbin.com/screens/eb4bf391-c25d-4b30-8fee-62c3ab79db6a)** · [PNG](../references/mobbin/screens/136.png) · [Flow 35](#f35)

Seeking forward produces a compact time-delta bubble above the track slider. Its direction and amount give precise feedback while the updated timeline settles.

<a id="s137"></a>**[137](https://mobbin.com/screens/bd0283b9-db08-4f4d-a116-b770f7a03231)** · [PNG](../references/mobbin/screens/137.png) · [Flow 36](#f36)

The speed control opens a dark translucent wheel anchored at the lower left. The centered row highlights normal speed and the surrounding values fade toward the edges.

<a id="s138"></a>**[138](https://mobbin.com/screens/6ff44e06-49b5-45c9-8de8-48e78d3348bf)** · [PNG](../references/mobbin/screens/138.png) · [Flow 36](#f36)

Scrolling the wheel centers 1.5×. The speed readout at its anchor mirrors the highlighted choice, and the cover and timeline remain visible behind the selector.

<a id="s139"></a>**[139](https://mobbin.com/screens/81dd2c7b-a856-40e2-af27-574ff91317be)** · [PNG](../references/mobbin/screens/139.png) · [Flow 36](#f36)

Closing the wheel leaves the accelerated rate visible at the bottom. The remaining listening duration is shorter, while track identity and progress still refer to the same source recording.

<a id="s140"></a>**[140](https://mobbin.com/screens/6769930f-0d6a-4a57-aa18-86b7cb374a87)** · [PNG](../references/mobbin/screens/140.png) · [Flow 37](#f37)

The moon icon opens a sleep menu listing Custom, the end of the current chapter, several durations and Off. The checked state makes an inactive timer explicit.

<a id="s141"></a>**[141](https://mobbin.com/screens/198cf631-e937-435c-b008-271bfed1b214)** · [PNG](../references/mobbin/screens/141.png) · [Flow 37](#f37)

The custom timer opens in a small dark card above the lower-left controls. Separate hour and minute columns begin at zero hours and one minute, with a wide Done button below.

<a id="s142"></a>**[142](https://mobbin.com/screens/8b4115a8-d1dc-4ad2-b196-7409da23a0ab)** · [PNG](../references/mobbin/screens/142.png) · [Flow 37](#f37)

Rotating the two columns selects an hour and thirty minutes. The selected values share a single highlighted row so the requested duration can be read as a unit.

<a id="s143"></a>**[143](https://mobbin.com/screens/6717bf67-2bc7-41f2-882e-96765957cbc1)** · [PNG](../references/mobbin/screens/143.png) · [Flow 37](#f37) · [Flow 38](#f38)

Back in playback, Track 5 is active and a countdown runs beside the moon. The timer decreases in wall-clock time while the recording advances independently.

<a id="s144"></a>**[144](https://mobbin.com/screens/8bfec95e-10d0-4f7e-a025-55a1a83349d9)** · [PNG](../references/mobbin/screens/144.png) · [Flow 38](#f38)

The track list uses a dark sheet, a small square cover and right-aligned close control. Rows pair a track label with duration. A dot and playback glyph mark the active item.

### Publisher detail, preferences and completion history

<a id="s145"></a>**[145](https://mobbin.com/screens/67069ea8-538f-45f0-ac52-3c63a07e346a)** · [PNG](../references/mobbin/screens/145.png) · [Flow 39](#f39)

The scrolled edition page leaves a sliver of its gradient at the top. A short publisher excerpt ends in More above customer reviews and other titles in the series.

<a id="s146"></a>**[146](https://mobbin.com/screens/3004f22c-6a22-4a70-9f77-1b46acb7e028)** · [PNG](../references/mobbin/screens/146.png) · [Flow 39](#f39)

Tapping More opens a tall, white publisher sheet with a prominent centered serif heading. Long-form text wraps in a single inset column and a close circle remains accessible in the top corner.

<a id="s147"></a>**[147](https://mobbin.com/screens/6063d667-53d7-48ba-8471-da22d635b60e)** · [PNG](../references/mobbin/screens/147.png) · [Flow 39](#f39)

As the description scrolls, the large title reduces to a compact navigation heading. The remaining paragraphs continue below it and the underlying edition remains dimly visible around the sheet.

<a id="s148"></a>**[148](https://mobbin.com/screens/76f1b98c-947f-4968-a0fc-8d0ddb25978a)** · [PNG](../references/mobbin/screens/148.png) · [Flow 40](#f40)

Tapping the plus changes it to a check and presents a centered confirmation explaining where the new item can be found. A brief acknowledgment dismisses this first-use instruction.

<a id="s149"></a>**[149](https://mobbin.com/screens/dfc817b9-99d7-4425-ae5e-0d14a8e4799a)** · [PNG](../references/mobbin/screens/149.png) · [Flow 40](#f40)

The check persists after dismissal. Sample and Get are still present, making it clear that the title has only been added to Want to Read.

<a id="s150"></a>**[150](https://mobbin.com/screens/7d78f14a-c61f-4620-8bc7-5b7cef61cb9e)** · [PNG](../references/mobbin/screens/150.png) · [Flow 41](#f41) · [Flow 42](#f42)

The edition overflow menu groups sharing, list membership, collection, completion and review actions. More and fewer recommendations have their own group, and the destructive action is colored red.

<a id="s151"></a>**[151](https://mobbin.com/screens/cdcda606-4072-4b7f-b45b-7a65e7a78a4d)** · [PNG](../references/mobbin/screens/151.png) · [Flow 41](#f41)

After marking a title finished, the sheet returns to its acquired Read state. The plus is available again because the item has left its previously active reading list.

<a id="s152"></a>**[152](https://mobbin.com/screens/afdff270-7cfc-41eb-b915-aeabe396a3d1)** · [PNG](../references/mobbin/screens/152.png) · [Flow 41](#f41) · [Flow 43](#f43)

Reopening the menu now offers Mark as Still Reading and Edit Finished Date. The other edition actions remain available and the current status changes which recovery paths are offered.

<a id="s153"></a>**[153](https://mobbin.com/screens/f68d7ab1-8eb1-498e-ada7-e4cc477ce2c7)** · [PNG](../references/mobbin/screens/153.png) · [Flow 42](#f42)

Choosing Suggest More displays a floating thumbs-up and explanation over the edition. The message acknowledges a recommendation preference while ownership remains unchanged.

<a id="s154"></a>**[154](https://mobbin.com/screens/66c484d9-d6eb-4684-bbd1-27019d9875f8)** · [PNG](../references/mobbin/screens/154.png) · [Flow 42](#f42)

Dismissing the feedback returns to the same acquired edition. The repeated appearance of this page matters because the prior action changed a preference outside the visible title metadata.

<a id="s155"></a>**[155](https://mobbin.com/screens/adc2279c-5271-4834-aea1-0a1881d8766e)** · [PNG](../references/mobbin/screens/155.png) · [Flow 43](#f43) · [Flow 44](#f44)

Edit Finished Date opens a short, peach-tinted sheet. A date wheel, trailing options button, dark Done control and secondary Don’t Set Date action support precise and unknown completion dates.

<a id="s156"></a>**[156](https://mobbin.com/screens/8751fbc1-ec53-48af-9587-6b817a4dd1c0)** · [PNG](../references/mobbin/screens/156.png) · [Flow 43](#f43)

Rotating the day column changes the selected day without disturbing month or year. The dark confirmation and no-date option remain available underneath the wheel.

<a id="s157"></a>**[157](https://mobbin.com/screens/c6b0a029-2e04-44b9-ad61-9fa1e67adf54)** · [PNG](../references/mobbin/screens/157.png) · [Flow 43](#f43)

Confirming the edited date returns to the same finished edition. An unchanged stage is expected here. Reopening the date editor is needed to verify what persisted.

<a id="s158"></a>**[158](https://mobbin.com/screens/7254e011-3d8e-496e-9c32-2a126cba7c2b)** · [PNG](../references/mobbin/screens/158.png) · [Flow 44](#f44)

The trailing menu offers Full Date and Year Only, with a check beside the current precision. This compact selector shares the sheet with the existing date wheel.

<a id="s159"></a>**[159](https://mobbin.com/screens/10a83382-5d1e-444a-9496-2a4a98ca0c9c)** · [PNG](../references/mobbin/screens/159.png) · [Flow 44](#f44)

Choosing Year Only replaces three columns with a centered year wheel. Done and Don’t Set Date keep the same placement so incomplete reading histories can still be recorded.

### Home actions and availability

<a id="s160"></a>**[160](https://mobbin.com/screens/342481e0-86a5-43a9-82db-44743f985dd8)** · [PNG](../references/mobbin/screens/160.png) · [Flow 45](#f45)

Home presents a finished title with a compact row of five rating stars directly inside Continue. Want to Read appears underneath, allowing feedback on the completed edition and selection of the next title.

<a id="s161"></a>**[161](https://mobbin.com/screens/48063c20-2099-43d6-b15a-45daf6ca69cb)** · [PNG](../references/mobbin/screens/161.png) · [Flow 45](#f45)

The Continue card’s menu opens over Home. Share and Want to Read sit above collection, progress, edition and feedback actions. Removing the card from Continue is separated from the red, broader removal command.

<a id="s162"></a>**[162](https://mobbin.com/screens/043dfb7e-254c-450f-a606-15313003cc12)** · [PNG](../references/mobbin/screens/162.png) · [Flow 45](#f45) · [Flow 46](#f46) · [Flow 47](#f47)

Lower in the same menu, View in Store and Remove from Continue remain accessible while the edition card is visible behind it. This shared starting point branches into several distinct flows.

<a id="s163"></a>**[163](https://mobbin.com/screens/c1940f98-8a2c-474c-b2a1-f829df297bd8)** · [PNG](../references/mobbin/screens/163.png) · [Flow 45](#f45)

View in Store opens the exact peach edition above Home. Its checked list affordance and Read action preserve the existing state while the cover, author and rating are brought into focus.

<a id="s164"></a>**[164](https://mobbin.com/screens/b6ecbe8f-f9f8-422b-a899-8a03a06e3eb8)** · [PNG](../references/mobbin/screens/164.png) · [Flow 45](#f45)

Scrolling down exposes the publisher section. The edition’s close and overflow controls persist while the original Home tab bar remains visible, supporting a direct return to the prior context.

<a id="s165"></a>**[165](https://mobbin.com/screens/7df7f1cb-6b2e-4a49-afa4-b0cca15762e6)** · [PNG](../references/mobbin/screens/165.png) · [Flow 46](#f46)

Removing the last Continue card lifts Want to Read directly beneath the Home heading. There is no blank Continue container. Editorial content moves up naturally to fill the space.

<a id="s166"></a>**[166](https://mobbin.com/screens/700ca9b1-1a22-4ffb-bdc5-111e0bef46d3)** · [PNG](../references/mobbin/screens/166.png) · [Flow 47](#f47) · [Flow 48](#f48)

A short, anchored confirmation appears over a prior title with choices to remove its download or hide the book. The explanatory line distinguishes device storage from account-level visibility.

<a id="s167"></a>**[167](https://mobbin.com/screens/15fd505b-ceb3-4b88-b4e2-4e9ec3bd4a07)** · [PNG](../references/mobbin/screens/167.png) · [Flow 47](#f47) · [Flow 48](#f48)

Once the title leaves the previous-items area, the bestseller jackets sit directly above Reading Goals. The rest of Home retains its order and the active goal remains intact.

<a id="s168"></a>**[168](https://mobbin.com/screens/41fb9631-25fc-47c7-9727-b29102b4cba1)** · [PNG](../references/mobbin/screens/168.png) · [Flow 47](#f47)

Reopening the same edition shows a cloud icon and Download in the previous Read location. A recoverable acquisition has a different action from a first-time Get.

### Editorial stories and club picks

<a id="s169"></a>**[169](https://mobbin.com/screens/0506c228-a79f-4160-a882-2c90b7ff25fb)** · [PNG](../references/mobbin/screens/169.png) · [Flow 49](#f49)

A blue month banner begins the editorial page. Large serif text introduces the collection, and staff selections appear in an embedded rail with creator names and compact price buttons.

<a id="s170"></a>**[170](https://mobbin.com/screens/14a83629-2979-4540-8542-fa8328442aaf)** · [PNG](../references/mobbin/screens/170.png) · [Flow 49](#f49)

Farther down, the staff picks remain near the top and a mystery category begins below. The editorial page shifts from long-form introduction to denser browsable sections.

<a id="s171"></a>**[171](https://mobbin.com/screens/59e9f4f9-7720-49b1-bc94-ec4b119d34e3)** · [PNG](../references/mobbin/screens/171.png) · [Flow 49](#f49)

A coral illustration and an oversized editorial headline lead a staff list. Introductory paragraphs explain the curatorial perspective before exposing the first covers.

<a id="s172"></a>**[172](https://mobbin.com/screens/f54edea6-b24a-4e70-af00-cb163bd61e15)** · [PNG](../references/mobbin/screens/172.png) · [Flow 49](#f49)

Scrolling the story reveals a two-column jacket grid. Each cell retains title, author and price within its own column, allowing readers to explore individual selections in order.

<a id="s173"></a>**[173](https://mobbin.com/screens/03000a03-cc01-46fb-892a-c9e5f3fa28a7)** · [PNG](../references/mobbin/screens/173.png) · [Flow 49](#f49)

A separate debut collection has its own patterned yellow masthead. An expandable introduction leads into a horizontal item with jacket, author, rating and price followed by commentary.

<a id="s174"></a>**[174](https://mobbin.com/screens/859877ca-c062-405b-a96d-3b84d9982223)** · [PNG](../references/mobbin/screens/174.png) · [Flow 49](#f49)

A long quotation occupies a gray rectangle below the item summary. Its large opening punctuation and closing attribution distinguish the editor’s commentary from metadata.

<a id="s175"></a>**[175](https://mobbin.com/screens/f4bad581-209b-4781-8e60-451c652c3755)** · [PNG](../references/mobbin/screens/175.png) · [Flow 50](#f50)

The club page uses a portrait against a restrained cream background. A prominent serif title and introduction precede the current choice. Notification and share actions sit together in the toolbar.

<a id="s176"></a>**[176](https://mobbin.com/screens/f686705d-f0ee-4fb6-8949-c43cf91b827a)** · [PNG](../references/mobbin/screens/176.png) · [Flow 50](#f50)

The new pick pairs a compact description and dark price pill with a square cover. A centered editorial opinion follows on a soft gray field, separating the recommendation from the commerce action.

<a id="s177"></a>**[177](https://mobbin.com/screens/382301ae-d7c6-4146-91f2-387216e26aa6)** · [PNG](../references/mobbin/screens/177.png) · [Flow 50](#f50)

A More to Explore gateway offers the reading edition. A rail of previous picks below it uses square covers, making an earlier recording reachable without leaving the club context.

<a id="s178"></a>**[178](https://mobbin.com/screens/68920dda-fcb5-42f4-8bdf-e7ae411c821b)** · [PNG](../references/mobbin/screens/178.png) · [Flow 50](#f50)

A horizontal recommendations card highlights a contributor by name and portrait. A separate Read All the Picks rail uses taller covers, maintaining a clear switch from contributors to books.

### Daily goals and streaks

<a id="s179"></a>**[179](https://mobbin.com/screens/7a549e63-8f9e-4a3e-80d4-af4727b701dd)** · [PNG](../references/mobbin/screens/179.png) · [Flow 51](#f51) · [Flow 52](#f52) · [Flow 53](#f53)

The bottom of Home shows a fully blue goal arc, completed checkmark and five minutes. A week strip connects two completed days beneath the primary action, and a small link opens the new streak record.

<a id="s180"></a>**[180](https://mobbin.com/screens/30974318-fd87-4bdc-a6de-7226e29cff18)** · [PNG](../references/mobbin/screens/180.png) · [Flow 51](#f51)

The achievement sheet replaces the feed with one large blue check, a short congratulatory message and measured duration. Share and Adjust Goal sit near the bottom. The close control provides a neutral exit.

<a id="s181"></a>**[181](https://mobbin.com/screens/188306bc-ea9a-4787-a147-8eabc2ba2529)** · [PNG](../references/mobbin/screens/181.png) · [Flow 52](#f52)

Adjust Goal presents a short white sheet over dimmed Home. A wheel highlights two minutes per day and a compact Done in the header confirms the selection.

<a id="s182"></a>**[182](https://mobbin.com/screens/bb39d5f5-ad2b-4a69-b097-741a57f01beb)** · [PNG](../references/mobbin/screens/182.png) · [Flow 52](#f52)

The wheel scrolls to one minute per day. Completed progress is still visible behind the dialog, allowing the target to be compared with the day’s existing effort.

<a id="s183"></a>**[183](https://mobbin.com/screens/ffe06317-43b4-4f95-aa82-b5138603db28)** · [PNG](../references/mobbin/screens/183.png) · [Flow 52](#f52)

After confirmation, Home retains the completed arc and two-day streak. The selected target governs subsequent tracking while the displayed number of minutes continues to describe actual activity.

<a id="s184"></a>**[184](https://mobbin.com/screens/f79258f0-6e75-4b18-94dd-74119b0d382e)** · [PNG](../references/mobbin/screens/184.png) · [Flow 53](#f53)

The streak detail replaces the check with a large number in a blue circle. Two completed days, a short encouragement and a single Share button form a self-contained achievement card.

### Library and collections

<a id="s185"></a>**[185](https://mobbin.com/screens/2988af47-d263-470b-846b-494a52d17462)** · [PNG](../references/mobbin/screens/185.png) · [Flow 54](#f54)

The first Library view uses a spacious empty message beneath the serif header. Collections and overflow remain accessible even before the first book has been added.

<a id="s186"></a>**[186](https://mobbin.com/screens/0616521d-b4f8-4160-aece-02b6f3477ebd)** · [PNG](../references/mobbin/screens/186.png) · [Flow 54](#f54) · [Flow 55](#f55) · [Flow 56](#f56) · [Flow 61](#f61)

Two sample jackets fill the first row and a stack identifies a series below. Red Sample badges, per-item ellipses and a compact count summary supplement the covers without a separate text list.

<a id="s187"></a>**[187](https://mobbin.com/screens/b5aa0e34-1314-4825-b6be-12c060744fa5)** · [PNG](../references/mobbin/screens/187.png) · [Flow 55](#f55)

A sample’s overflow groups sharing, sampling and Want to Read across its top. Below are collection, completion, date editing, store and feedback controls followed by a destructive removal option.

<a id="s188"></a>**[188](https://mobbin.com/screens/fb8d6cde-a349-4b0b-a1d5-4fbbc3fce77f)** · [PNG](../references/mobbin/screens/188.png) · [Flow 55](#f55)

Dismissing the menu returns to the grid after a progress change. The first jacket now has an outlined Get chip while the adjacent sample retains its red badge, illustrating distinct per-item availability.

<a id="s189"></a>**[189](https://mobbin.com/screens/0f90dfbe-3ca0-40bd-a2b1-b9ee668184e5)** · [PNG](../references/mobbin/screens/189.png) · [Flow 56](#f56) · [Flow 57](#f57)

Collections opens as a pale grouped sheet above Library. The first group enumerates reading lists, media types, samples and downloads with icons, counts and chevrons. New Collection occupies a separate group.

<a id="s190"></a>**[190](https://mobbin.com/screens/c6f6aa13-ee64-4f83-9b3d-61deb12f1446)** · [PNG](../references/mobbin/screens/190.png) · [Flow 56](#f56)

Two user-created reading lists now precede New Collection. Count labels on the standard rows expose changes in preferences and downloads without requiring a visit to each collection.

<a id="s191"></a>**[191](https://mobbin.com/screens/43364776-3302-487d-bc60-77e244e425fd)** · [PNG](../references/mobbin/screens/191.png) · [Flow 56](#f56)

Want to Read opens as a full page. Its empty state explains how to add a book from the store. Back and overflow are both available even with no titles.

<a id="s192"></a>**[192](https://mobbin.com/screens/e4f1f612-cd64-4218-aefc-4d46804f90a6)** · [PNG](../references/mobbin/screens/192.png) · [Flow 56](#f56) · [Flow 59](#f59)

Once populated, Want to Read shows a vertically scrolling list of large portrait jackets and descriptive text. Get and overflow sit beneath each item’s metadata, supporting acquisition and organization separately.

<a id="s193"></a>**[193](https://mobbin.com/screens/219bbd21-b277-40e3-abf9-630abed214d0)** · [PNG](../references/mobbin/screens/193.png) · [Flow 57](#f57)

Creating a collection inserts a focused blank row in the custom section. The keyboard rises and the sheet’s top action becomes a checkmark. Existing system rows remain visible above the entry.

<a id="s194"></a>**[194](https://mobbin.com/screens/10c03469-7750-4aeb-b5ce-0b50ba3113ff)** · [PNG](../references/mobbin/screens/194.png) · [Flow 57](#f57)

Entering a reading-list name updates that row in place. The keyboard confirmation and upper checkmark both remain visible, supporting one-handed entry and a clear finish action.

<a id="s195"></a>**[195](https://mobbin.com/screens/d1ddc1d5-8b37-47a6-b03d-c75409076be7)** · [PNG](../references/mobbin/screens/195.png) · [Flow 57](#f57) · [Flow 58](#f58)

Confirming returns to the normal Collections sheet. The name now appears as a navigable row above New Collection, with an icon consistent with the other custom list.

<a id="s196"></a>**[196](https://mobbin.com/screens/c89463c9-8d5e-48b1-9dee-4675dab8fe55)** · [PNG](../references/mobbin/screens/196.png) · [Flow 58](#f58)

Edit mode replaces navigation chevrons with red minus controls. Custom collections gain reorder handles and a single checkmark closes editing.

<a id="s197"></a>**[197](https://mobbin.com/screens/69687b3b-2eb5-42d5-82bc-9380e337f544)** · [PNG](../references/mobbin/screens/197.png) · [Flow 58](#f58)

Activating removal shifts one custom row to reveal its red Delete action. The neighboring collection and standard groups remain in place as context for the impending change.

<a id="s198"></a>**[198](https://mobbin.com/screens/47f40245-1d37-4aee-aa69-607e75d1a6fe)** · [PNG](../references/mobbin/screens/198.png) · [Flow 58](#f58)

A second alert names the selected collection and explains that its contents remain in Library. Cancel and red Delete make the scope of the destructive action explicit.

<a id="s199"></a>**[199](https://mobbin.com/screens/ac0d3381-d1f3-42f8-a53f-30c945cd15c5)** · [PNG](../references/mobbin/screens/199.png) · [Flow 58](#f58)

After confirmation only the other custom collection remains. The sheet stays in edit mode, allowing further organization without reopening the controls.

<a id="s200"></a>**[200](https://mobbin.com/screens/3be4da4e-fb05-4cc7-a0ae-8116fba49103)** · [PNG](../references/mobbin/screens/200.png) · [Flow 58](#f58)

Finishing editing restores counts, chevrons and New Collection. Normal navigation resumes with the remaining custom list and no gap left by the removed row.

### Manual ordering, deletion and display choices

<a id="s201"></a>**[201](https://mobbin.com/screens/ba832ec5-5e52-4a12-a430-4b4f9bf70e90)** · [PNG](../references/mobbin/screens/201.png) · [Flow 59](#f59) · [Flow 60](#f60)

In Want to Read, the overflow offers Select and a nested Remove Downloads option. Existing covers and descriptions remain visible beneath the small menu.

<a id="s202"></a>**[202](https://mobbin.com/screens/4f284b2e-6d4e-4565-bd07-356c4a01108d)** · [PNG](../references/mobbin/screens/202.png) · [Flow 59](#f59)

Select mode adds empty circles to the leading edge and drag grips to the trailing edge. Select All and a checkmark take over the toolbar. Unavailable bottom actions appear faint until a selection exists.

<a id="s203"></a>**[203](https://mobbin.com/screens/4d829509-5be9-47da-9454-6fa82e43e871)** · [PNG](../references/mobbin/screens/203.png) · [Flow 59](#f59)

The second row lifts above its neighbors with a white background and shadow. Its cover, title, rating and grip move as a single object, preserving identification during the drag.

<a id="s204"></a>**[204](https://mobbin.com/screens/29d96425-c6ac-492a-9d7f-1a60cd4256df)** · [PNG](../references/mobbin/screens/204.png) · [Flow 59](#f59)

As the lifted row crosses the first position, the previous lead item shifts down. The displaced rows preview the prospective insertion before the drag ends.

<a id="s205"></a>**[205](https://mobbin.com/screens/547588f5-6a42-4e2a-b258-a0ad5fc519da)** · [PNG](../references/mobbin/screens/205.png) · [Flow 59](#f59)

The reordered list settles with the moved item first. The checkmark and grips remain available, allowing another adjustment before leaving editing.

<a id="s206"></a>**[206](https://mobbin.com/screens/645f1854-fe14-4395-9ddc-ec62508c90ed)** · [PNG](../references/mobbin/screens/206.png) · [Flow 59](#f59)

Closing Select restores full descriptions, Get buttons and overflow controls. The new order survives the transition from the compact edit layout to the expanded list.

<a id="s207"></a>**[207](https://mobbin.com/screens/cc061add-f071-4d7d-acfb-d2330de7300c)** · [PNG](../references/mobbin/screens/207.png) · [Flow 60](#f60)

The download cleanup submenu presents automatic removal when finished and manual removal. A checkmark beside Manual reports the current policy. The list is still visible behind it.

<a id="s208"></a>**[208](https://mobbin.com/screens/577148ad-f5ea-4e95-8c3b-6a90b5b3e4b5)** · [PNG](../references/mobbin/screens/208.png) · [Flow 60](#f60)

Closing the submenu returns to normal collection browsing. The card order shown in this flow belongs to this particular collection snapshot. Cleanup policy alone does not imply a reorder.

<a id="s209"></a>**[209](https://mobbin.com/screens/15a695c7-8217-46c8-8f48-e20683ca4c60)** · [PNG](../references/mobbin/screens/209.png) · [Flow 61](#f61) · [Flow 64](#f64) · [Flow 65](#f65)

The Library overflow combines Select with a grid or list switch, sort choices and download cleanup. Separate checkmarks identify Grid and Manual ordering at once.

<a id="s210"></a>**[210](https://mobbin.com/screens/194cd126-4a23-4643-905b-ce9c83dbf8db)** · [PNG](../references/mobbin/screens/210.png) · [Flow 61](#f61)

Selection mode places empty circles on each jacket, including the stacked series. Select All sits beside the completion checkmark, and the bottom toolbar’s trash, collection and share controls are inactive.

<a id="s211"></a>**[211](https://mobbin.com/screens/97cdf9f0-8f6e-438d-8c59-f9f27cccd716)** · [PNG](../references/mobbin/screens/211.png) · [Flow 61](#f61) · [Flow 62](#f62) · [Flow 63](#f63)

Tapping the first cover adds a filled check at its lower trailing corner. The other covers remain unselected, and the bottom actions become available for this single item.

<a id="s212"></a>**[212](https://mobbin.com/screens/dc22a2a6-f99d-4e2b-b212-a70b474f4041)** · [PNG](../references/mobbin/screens/212.png) · [Flow 62](#f62)

Tapping trash opens a small lower confirmation with red options for device removal and deletion everywhere. It appears above the toolbar while the checked cover shows the affected item.

<a id="s213"></a>**[213](https://mobbin.com/screens/54a8ead6-8a3e-4860-bcfb-35322a35463e)** · [PNG](../references/mobbin/screens/213.png) · [Flow 62](#f62)

After deletion the surviving jacket and series repack into the first row. The footer updates the number of books and series, and normal browsing controls replace selection tools.

<a id="s214"></a>**[214](https://mobbin.com/screens/809ecc64-5356-47e8-b376-1d1ee2c20b59)** · [PNG](../references/mobbin/screens/214.png) · [Flow 63](#f63)

Add to Collection opens a sheet with writable collections, counts and New Collection. Ineligible automatic categories remain visible in pale gray so their position is predictable.

<a id="s215"></a>**[215](https://mobbin.com/screens/4fd4d9a2-d0b2-484e-9449-5aa4ce2df29c)** · [PNG](../references/mobbin/screens/215.png) · [Flow 63](#f63)

A centered acknowledgment names the destination collection. The underlying grid has returned to normal browsing, and the source title remains present in Library.

<a id="s216"></a>**[216](https://mobbin.com/screens/dc014d55-b73a-4a39-918e-718e2684326e)** · [PNG](../references/mobbin/screens/216.png) · [Flow 64](#f64)

List view reduces the same inventory to small thumbnails, title and author rows. Red sample tags, series size and trailing overflow affordances distinguish item types without the larger cover grid.

<a id="s217"></a>**[217](https://mobbin.com/screens/3613120c-daf0-4284-93a4-534650af4233)** · [PNG](../references/mobbin/screens/217.png) · [Flow 65](#f65)

Sorting by author creates uppercase section labels above the cover grid. An individual author with a single title still has a separate group, leaving deliberate whitespace to the right.

<a id="s218"></a>**[218](https://mobbin.com/screens/b978826e-71c0-4bb4-a7fa-adb29cb70477)** · [PNG](../references/mobbin/screens/218.png) · [Flow 65](#f65)

Lower in the same layout, a multi-author series has a separate grouping and its stacked cover treatment. The toolbar remains reachable above the scrolling groups.

### Book Store, charts and sections

<a id="s219"></a>**[219](https://mobbin.com/screens/40040d9e-325b-4639-846c-c2ab69bbef3e)** · [PNG](../references/mobbin/screens/219.png) · [Flow 66](#f66) · [Flow 69](#f69)

The Book Store opens with a large serif heading and a small Sections pill. A caption, bold promotional headline and colorful cover mosaic compose the featured card. A compact new-release shelf follows.

<a id="s220"></a>**[220](https://mobbin.com/screens/5930c097-1b75-43be-8dda-afadd858ae97)** · [PNG](../references/mobbin/screens/220.png) · [Flow 66](#f66)

New & Trending uses a two-row grid of small covers. The next section switches to an ordered list with visible ranks and a neighboring chart partially revealed to the right.

<a id="s221"></a>**[221](https://mobbin.com/screens/e049ef21-f0b0-421f-9dcf-fe1b8cbc0e33)** · [PNG](../references/mobbin/screens/221.png) · [Flow 66](#f66) · [Flow 67](#f67)

The top three paid titles form compact, numbered rows in Top Charts. A colored genre tile under More to Explore introduces an alternate route through the catalog.

<a id="s222"></a>**[222](https://mobbin.com/screens/66c2ab15-7cd3-4248-8063-e2a9eedb6317)** · [PNG](../references/mobbin/screens/222.png) · [Flow 66](#f66)

The genre gateway is fully visible as a pink illustration with a simple white label. Below it, Coming Soon presents large pre-release covers and an explanatory subtitle.

<a id="s223"></a>**[223](https://mobbin.com/screens/cee9922b-7d11-484f-8db3-20cfd0a03fae)** · [PNG](../references/mobbin/screens/223.png) · [Flow 66](#f66)

After smaller age and genre shelves, an icon-led list collects genre destinations and a final All Genres row. Each row uses a trailing chevron and generous vertical spacing.

<a id="s224"></a>**[224](https://mobbin.com/screens/8dba9138-57c7-4863-9b17-3303445e514d)** · [PNG](../references/mobbin/screens/224.png) · [Flow 67](#f67) · [Flow 68](#f68)

Opening Top Charts adds a back button and Charts selector. Large jackets and prominent rank numerals feature the paid leaders. A separate free chart begins lower on the page.

<a id="s225"></a>**[225](https://mobbin.com/screens/d957c38c-8e18-4ae8-88ea-ef8464f8fa94)** · [PNG](../references/mobbin/screens/225.png) · [Flow 67](#f67)

The Free ranking uses a denser three-row list with author and rating information. Underneath, the palette changes to charcoal as the external editorial bestseller section begins.

<a id="s226"></a>**[226](https://mobbin.com/screens/2356d524-bb7b-46c9-9be6-1e614f465131)** · [PNG](../references/mobbin/screens/226.png) · [Flow 67](#f67)

A dark editorial surface introduces a named bestseller list with a short explanation and a fiction rail. White text and a high-contrast toolbar maintain navigation over this darker field.

<a id="s227"></a>**[227](https://mobbin.com/screens/57b45efc-9b25-4ef4-bad2-b378d39c225d)** · [PNG](../references/mobbin/screens/227.png) · [Flow 67](#f67)

Scrolling through the dark area exposes the nonfiction rail below fiction. The jacket proportions and horizontal alignment stay constant across these editorial categories.

<a id="s228"></a>**[228](https://mobbin.com/screens/213e4078-1a81-43e4-b48a-f115c1aa1999)** · [PNG](../references/mobbin/screens/228.png) · [Flow 68](#f68)

The expanded paid ranking places number, small jacket, title, creator and price on each row. The order is easier to compare here than on the larger promotional shelf.

<a id="s229"></a>**[229](https://mobbin.com/screens/00cebac5-6191-4946-ace3-08d6951dc980)** · [PNG](../references/mobbin/screens/229.png) · [Flow 69](#f69)

Sections opens a tall translucent popover over the main store hero. Icon-labeled destinations lead the menu, followed by a smaller genre heading and the beginning of a longer list.

<a id="s230"></a>**[230](https://mobbin.com/screens/023e4e95-23cb-4509-8603-ee5878809dff)** · [PNG](../references/mobbin/screens/230.png) · [Flow 69](#f69)

Scrolling within the popover reveals more genres without moving the store behind it. Small, distinct symbols aid scanning an alphabetical sequence that extends beyond the visible region.

<a id="s231"></a>**[231](https://mobbin.com/screens/80411ee6-23aa-4140-ac84-95d2f6a84edb)** · [PNG](../references/mobbin/screens/231.png) · [Flow 69](#f69)

Fiction & Literature uses its own large heading, a leading cover plus a smaller jacket mosaic and a vivid Customer Favorites section. Back returns to the broader store.

<a id="s232"></a>**[232](https://mobbin.com/screens/b61a977c-2e98-4bb2-99d5-14cf4085b95a)** · [PNG](../references/mobbin/screens/232.png) · [Flow 69](#f69)

A pink-purple band features large highly rated titles. The white section beneath returns to compact genre rankings, visually separating promotional recommendations from chart positions.

<a id="s233"></a>**[233](https://mobbin.com/screens/7275358d-8c90-4962-ae82-c118146545b5)** · [PNG](../references/mobbin/screens/233.png) · [Flow 69](#f69)

Upcoming books appear first in this scroll position. A dark blue editorial block introduces staff-chosen fiction immediately below, with supporting text in a lighter tint.

<a id="s234"></a>**[234](https://mobbin.com/screens/b2c7ff82-3274-4044-90aa-2ec014d9e786)** · [PNG](../references/mobbin/screens/234.png) · [Flow 69](#f69) · [Flow 70](#f70)

More in Fiction & Literature gathers smaller rails for club picks, adaptations and historical titles. The consistent chevrons indicate each heading can open a deeper list.

<a id="s235"></a>**[235](https://mobbin.com/screens/49e8d133-93ee-4a63-8ef2-31899b9b607b)** · [PNG](../references/mobbin/screens/235.png) · [Flow 70](#f70)

A club-picks detail page uses a compact centered title above a two-column grid. Individual covers lead to metadata and a price chip, retaining the parent genre’s navigation hierarchy.

### Audiobooks and categories

<a id="s236"></a>**[236](https://mobbin.com/screens/e9879116-fb32-488f-b660-bc6ca2ccec0e)** · [PNG](../references/mobbin/screens/236.png) · [Flow 71](#f71) · [Flow 72](#f72)

Audiobooks mirrors the store’s large title and Sections button. The promotional collage uses a purple stage and square cover art, with two rows of new recordings underneath.

<a id="s237"></a>**[237](https://mobbin.com/screens/1a694eea-8d8e-411e-aeb9-4a83cacea939)** · [PNG](../references/mobbin/screens/237.png) · [Flow 71](#f71)

A compact release mosaic precedes three ranked audiobooks. A lower price-led rail begins beneath the chart, preserving the format-specific square artwork and small author lines.

<a id="s238"></a>**[238](https://mobbin.com/screens/35727270-ae7f-4cf5-8de3-a37fdf631c28)** · [PNG](../references/mobbin/screens/238.png) · [Flow 71](#f71)

The More to Explore gateway uses a strong red mystery illustration. A cool blue curated audio shelf and a separate offers category follow, varying emphasis without changing navigation.

<a id="s239"></a>**[239](https://mobbin.com/screens/0a7abbda-10fb-45c5-826d-fee085dcd083)** · [PNG](../references/mobbin/screens/239.png) · [Flow 71](#f71)

Recent Bestsellers by Genre stacks narrow horizontal rows of square artwork. Each category has its own label, allowing several audio genres to fit on the same screen.

<a id="s240"></a>**[240](https://mobbin.com/screens/6be2090c-f404-4bbe-9a0a-e16bf0bd00df)** · [PNG](../references/mobbin/screens/240.png) · [Flow 71](#f71)

The Coming Soon audio shelf uses large square jackets. Below it, an icon list provides direct access to fiction, younger listeners, mysteries, nonfiction and self-development.

<a id="s241"></a>**[241](https://mobbin.com/screens/644a2ae5-a3d4-4f4a-b1e7-3b81c9b4f01d)** · [PNG](../references/mobbin/screens/241.png) · [Flow 71](#f71)

At the bottom of Audiobooks the final genres and All Genres precede a terms link. The persistent destination bar makes it possible to leave this long page without scrolling back to its header.

<a id="s242"></a>**[242](https://mobbin.com/screens/e5bd8e1c-7980-40ba-9d3a-e08cfef0ff10)** · [PNG](../references/mobbin/screens/242.png) · [Flow 72](#f72)

Opening the featured category reveals a yellow sunburst banner, bold serif introduction and expandable paragraph. The first two recordings appear side by side below the story.

<a id="s243"></a>**[243](https://mobbin.com/screens/d9b3bce0-f4e6-467f-b366-402543a453b1)** · [PNG](../references/mobbin/screens/243.png) · [Flow 72](#f72)

Farther down, a two-column grid places square artwork above title, narrator or author and a small price chip. Tight vertical gaps keep several candidate recordings in view.

<a id="s244"></a>**[244](https://mobbin.com/screens/38d77229-c785-4392-88af-ee262b019b3d)** · [PNG](../references/mobbin/screens/244.png) · [Flow 72](#f72)

The same grid continues beneath a floating back affordance. Long titles truncate within their own column and the audio tab stays selected throughout the detail route.

### Search

<a id="s245"></a>**[245](https://mobbin.com/screens/b351b9e6-45fb-4e4d-82f9-ae42811bf438)** · [PNG](../references/mobbin/screens/245.png) · [Flow 73](#f73)

Search begins with a Discover section of three compact offers followed by a Trending list. Magnifiers precede the suggestions. A bottom search field with microphone marks a distinct search destination.

<a id="s246"></a>**[246](https://mobbin.com/screens/2253a26c-e905-410b-abd8-dab236bf4d80)** · [PNG](../references/mobbin/screens/246.png) · [Flow 73](#f73)

Focusing the field brings up the keyboard, Recent Searches and Recently Viewed. Each history group has its own Clear button, and viewed editions retain artwork and Get actions.

<a id="s247"></a>**[247](https://mobbin.com/screens/25978994-bd2b-4818-bde8-143cb4aa3f15)** · [PNG](../references/mobbin/screens/247.png) · [Flow 73](#f73)

Typing part of a title yields several query completions above Top Results. The best result pairs a square audio jacket with a trailing Get chip. The keyboard stays visible for refinement.

<a id="s248"></a>**[248](https://mobbin.com/screens/7d89078b-d431-4b9f-8b8d-c8df2d70ab07)** · [PNG](../references/mobbin/screens/248.png) · [Flow 73](#f73)

Submitting the query dismisses the keyboard. A row of filters spans All, Books, Audiobooks and Series, with a dark capsule around All. Mixed results align square recordings and tall books to a common leading column.

<a id="s249"></a>**[249](https://mobbin.com/screens/b5b38897-cdf3-4865-a5e1-f0a219912752)** · [PNG](../references/mobbin/screens/249.png) · [Flow 73](#f73)

Selecting Series narrows the list to one matching collection. The row shows its creator, number of books and a chevron in place of an acquisition button. The existing term stays editable at the bottom.

### Account, purchases and notifications

<a id="s250"></a>**[250](https://mobbin.com/screens/73ecd975-a058-4e64-be2f-05bd8e04386a)** · [PNG](../references/mobbin/screens/250.png) · [Flow 74](#f74) · [Flow 75](#f75) · [Flow 76](#f76) · [Flow 78](#f78) · [Flow 79](#f79)

Account opens as a rounded sheet with a profile row and grouped acquisition counts. Notifications, hidden purchases, gift-card redemption and account settings occupy their own sections under the purchases list.

<a id="s251"></a>**[251](https://mobbin.com/screens/f90a2007-5a7b-4909-a5ea-34bd6d6c4421)** · [PNG](../references/mobbin/screens/251.png) · [Flow 74](#f74) · [Flow 80](#f80)

Scrolling down reveals the final Sign Out row. The compact title and close circle persist while the profile row recedes, ensuring the sheet remains easy to exit.

<a id="s252"></a>**[252](https://mobbin.com/screens/50464f6c-a1a2-4b30-b3c2-2b736c436652)** · [PNG](../references/mobbin/screens/252.png) · [Flow 75](#f75)

The Books purchase page offers a segmented scope for every book or titles absent from the phone. All Books and recent activity have counts, followed by genre-specific groups.

<a id="s253"></a>**[253](https://mobbin.com/screens/e2e18b32-2553-428c-a2f2-1fc0bbe43312)** · [PNG](../references/mobbin/screens/253.png) · [Flow 75](#f75)

All Books lists two acquired editions by jacket, title and creator. Small black Read buttons at the trailing edge provide a direct route to each available book.

<a id="s254"></a>**[254](https://mobbin.com/screens/d408f890-eb96-4c84-961a-8382be2d84e6)** · [PNG](../references/mobbin/screens/254.png) · [Flow 76](#f76)

Before permission has been granted, Notifications presents an enable action above explanatory text. Store and reading-goal switches below are muted, previewing categories that depend on authorization.

<a id="s255"></a>**[255](https://mobbin.com/screens/44968207-ea26-413e-8802-fc834a74f9aa)** · [PNG](../references/mobbin/screens/255.png) · [Flow 76](#f76)

The operating system overlays its permission dialog. Neither category switches nor sheet navigation can be manipulated until a response dismisses the alert.

<a id="s256"></a>**[256](https://mobbin.com/screens/9d2a70e4-76f6-4584-abb0-3dab89d1506a)** · [PNG](../references/mobbin/screens/256.png) · [Flow 76](#f76) · [Flow 77](#f77)

After authorization, the enable row is gone and the grouped switches become legible. Goal completion is active while coaching and store-related categories are initially off in this example.

<a id="s257"></a>**[257](https://mobbin.com/screens/c0179263-4b88-479b-91c2-43d66251543e)** · [PNG](../references/mobbin/screens/257.png) · [Flow 77](#f77)

Activating Recommendations turns its switch green. Book Club stays off, demonstrating that the two store preferences have independent values.

<a id="s258"></a>**[258](https://mobbin.com/screens/6e38f501-b688-47de-a678-67962a06de2c)** · [PNG](../references/mobbin/screens/258.png) · [Flow 77](#f77)

Enabling Book Club leaves both store switches on while coaching remains off. The reading-goal choices retain their prior state throughout this sequence.

### Hidden purchases, redemption and account handoff

<a id="s259"></a>**[259](https://mobbin.com/screens/ca3da328-cd3c-49d7-ae05-9df9c0bd6873)** · [PNG](../references/mobbin/screens/259.png) · [Flow 78](#f78)

Opening hidden purchases hands control to an account verification sheet. A protected entry, recovery route and cancellation appear outside the ordinary Books navigation. This boundary requires a trusted identity provider.

<a id="s260"></a>**[260](https://mobbin.com/screens/871cb704-d7f4-446a-8fd2-59f8ef9559fb)** · [PNG](../references/mobbin/screens/260.png) · [Flow 78](#f78)

The protected field becomes populated while the account information stays obscured. The only useful comparison signal here is the entry state. Credential values must be excluded from recordings and logs.

<a id="s261"></a>**[261](https://mobbin.com/screens/29b118f0-9b66-4eaa-af1c-58f4b9dcb335)** · [PNG](../references/mobbin/screens/261.png) · [Flow 78](#f78)

While verification is pending, an activity indicator replaces the primary action. Cancel remains available and the protected values remain obscured through the transition.

<a id="s262"></a>**[262](https://mobbin.com/screens/d6c3daec-f328-4078-998a-8ba8fa57a5b3)** · [PNG](../references/mobbin/screens/262.png) · [Flow 78](#f78)

After verification the hidden-items page displays a centered empty message. Back and close remain visible, indicating that an empty result is a valid endpoint.

<a id="s263"></a>**[263](https://mobbin.com/screens/2630cc7f-8c1c-48d7-b45f-88f37573ea2e)** · [PNG](../references/mobbin/screens/263.png) · [Flow 79](#f79)

The redemption sheet illustrates a gift card above an explanation. A dark camera action and a separate manual option appear near the bottom, with a close control in the corner.

<a id="s264"></a>**[264](https://mobbin.com/screens/a652438f-edfd-4a10-a196-b2aba4d0b384)** · [PNG](../references/mobbin/screens/264.png) · [Flow 79](#f79)

Choosing the camera route brings up the operating system’s camera permission prompt above a black capture area. Manual entry remains visible in a lower strip behind the alert.

<a id="s265"></a>**[265](https://mobbin.com/screens/6bc7d5a9-fdb0-49fa-ae9d-64ae7ef1f424)** · [PNG](../references/mobbin/screens/265.png) · [Flow 79](#f79)

After the prompt leaves, a dark capture area, close button and manual fallback remain. A black frame alone cannot establish the authorization outcome or whether a code was recognized.

<a id="s266"></a>**[266](https://mobbin.com/screens/ef25171d-f4a6-43ed-a0a2-375e835230f8)** · [PNG](../references/mobbin/screens/266.png) · [Flow 80](#f80) · [Flow 81](#f81)

Following sign-out, Home is still accessible. Continue and Want to Read retain local-looking entries and the profile icon remains available as the entry to a new session.

<a id="s267"></a>**[267](https://mobbin.com/screens/afed0f92-4851-4a3a-9c64-bb3daf29a736)** · [PNG](../references/mobbin/screens/267.png) · [Flow 81](#f81)

Requesting a new account session opens a system sign-in sheet with a focused identifier field, recovery and cancel. The keyboard occupies the lower screen and the normal Home controls are unavailable.

<a id="s268"></a>**[268](https://mobbin.com/screens/70cc58e2-a680-4bb8-a3fe-6255787465f3)** · [PNG](../references/mobbin/screens/268.png) · [Flow 81](#f81)

The identifier field now contains a value and the primary action is active. Use a synthetic identifier and redact the field in any shared capture of this state.

<a id="s269"></a>**[269](https://mobbin.com/screens/aaa5eed2-f5a1-4d38-8475-332d2dab7a86)** · [PNG](../references/mobbin/screens/269.png) · [Flow 81](#f81)

The provider advances to protected entry with the identifier obscured above the empty second field. Recovery and cancellation keep their previous positions so the route is reversible.

<a id="s270"></a>**[270](https://mobbin.com/screens/f062d1db-2746-4c68-b002-851d8270f458)** · [PNG](../references/mobbin/screens/270.png) · [Flow 81](#f81)

The protected entry has been filled. User-entered identity and authentication data belong exclusively to the trusted provider and carry no visual value for the local recreation.

<a id="s271"></a>**[271](https://mobbin.com/screens/8e656bd9-db31-4b2f-9c03-f7f0880770a9)** · [PNG](../references/mobbin/screens/271.png) · [Flow 81](#f81)

During the request, a spinner replaces the active sign-in control. The underlying fields remain subdued and the cancellation route remains visible.

<a id="s272"></a>**[272](https://mobbin.com/screens/d0fe94af-934c-4966-8935-ca0bcbbdc34b)** · [PNG](../references/mobbin/screens/272.png) · [Flow 81](#f81)

The provider sheet dismisses to Home, retaining the Continue and Want to Read layout. This frame verifies the return destination. A separate authenticated check would be required to verify the session itself.

### Widgets

<a id="s273"></a>**[273](https://mobbin.com/screens/988543c8-0c2c-4133-88c9-f9e30a087ad4)** · [PNG](../references/mobbin/screens/273.png) · [Flow 82](#f82)

The reference groups three widget sizes on a gray background. The largest orange gradient carries two jackets, a week strip and a goal summary. The medium keeps two compact items. The smallest prioritizes a single cover and achievement status.

The [preview gallery](../Sources/ReadingWidgetGallery.swift) uses a sample reading week so that a screenshot reveals no private activity. The installed extension shows a generic invitation until the reader opts in. See the [model checks](../Tests/WidgetChecks.swift) for date rollover and invalid URLs.
