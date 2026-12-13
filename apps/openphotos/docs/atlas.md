# Apple Photos on iPhone

## The OpenPhotos research atlas

Someone looking for an image might remember its date, subject, album, a place they visited or just a few words from its caption. Photos lets these clues lead to the same item. Preserving context matters just as much as finding it. When a person comes back from viewing, adjusting or sharing a picture, the surrounding images should tell them where they are.

| Product detail | Evidence |
| --- | --- |
| Reference | [Photos for iPhone](https://apps.apple.com/us/app/photos/id1584215428), published by Apple Inc. |
| Reference identifier | `com.apple.mobileslideshow` in the installed iOS system and the [store listing](../references/listing.json) |
| Open implementation | OpenPhotos · `org.openapps.OpenPhotos` · [SwiftUI source](../Sources/) · [UI tests](../UITests/OpenPhotosUITests.swift) |
| Design archive | [Apple Photos on Mobbin, January 2026](https://mobbin.com/apps/apple-photos-ios-d94c6b5e-d7b1-4cfe-9eed-acb0f33f8add/ac2b940d-d0d5-4755-9c01-1dc24e792ee0/screens) · 128 screens and [52 flows](https://mobbin.com/apps/apple-photos-ios-d94c6b5e-d7b1-4cfe-9eed-acb0f33f8add/ac2b940d-d0d5-4755-9c01-1dc24e792ee0/flows) |
| Paired references | [34 stock Photos captures](../references/manifest.json) · iOS 27.2 build 24B8117 · iPhone 17 Pro · 402 × 874 points · 1206 × 2622 pixels |
| Fixture collection | 35 photos and a silent 12-second video. [Attribution and hashes](credits.md) · [catalog](../Sources/Resources/sample-library.json) |
| Work and validation | [Five milestones and 23 proposed issues](issues.json) · [Checkpoint pairs](pairs.json) · [Interaction review](#flow-by-flow-review) · [Screen index](#screen-by-screen-narration) |

### Reading the evidence

The January archive records a particular version. The device captures come from Apple Photos on a clean simulator, using only the attributed fixtures after the six built-in examples were hidden. No personal photos, contacts or signed-in Apple Account were used. The stock screenshots record what that simulator displayed. Apple’s documentation describes capabilities beyond a still image. The implementation and its tests specify the behavior of OpenPhotos. A compile check establishes type correctness, while a runtime comparison needs an executed test and a recording.

The screen index below links each Mobbin capture directly. The [screen manifest](../references/screens.json) preserves its URL. Flow order follows the [flow list](../references/flows.json) and [frame matches](../references/flow-frames.json), checked against contact sheets. Repeated frames can look almost identical. In particular, the return from resetting suggestions is indexed at screen 122. The third frame of flow 50 belongs there even where visual similarity makes the earlier settings screen look like an equally plausible match.

The archive editor has text actions and begins in Adjust. The later device capture shows icon controls and opens Crop for the selected fixture. The newer sort menu uses a horizontal pair of modes. The older reference uses text rows. Account state, media density and screen size further affect alignment. OpenPhotos uses the later device measurements for its main controls and the archive to identify other states and routes.

### Product philosophy and visual character

The design reading below combines direct observation with [Apple’s overview of Photos](https://support.apple.com/guide/iphone/get-started-with-photos-iphc259d0ac7/27/ios/27).

**Let photos determine the palette.** A white field gives a short library breathing room. A full-height grid extends under a darkened translucent top edge with light text. A landscape image returns to a white surround in detail, and the surround becomes black when the person hides the controls. Blue identifies selection, links and positive actions. Yellow identifies a provisional edit. Red signals consequences such as removal.

**Keep the path back short.** Library answers when, Collections answers how an item was organized, and Search handles partial clues. The heart on a photo is the same property in every route. Album membership gives another way to reach it. A lower filmstrip preserves sequence during detail inspection. Back returns to the originating group.

**Separate preview and commitment.** The original timestamp appears beside the proposed time. Crop guides appear during motion. A temporary adjustment can be undone, an entire session discarded, and a saved edit reverted. Deletion introduces a recovery interval. Each operation needs an understandable point at which its effects become durable.

**Represent data ownership clearly.** Apple’s [Photos privacy information](https://www.apple.com/legal/privacy/data/en/photos/) and [shared album instructions](https://support.apple.com/en-us/108314) describe account services outside this standalone catalog. OpenPhotos uses a system picker to copy chosen media into its container. Its ordinary library changes never rewrite the user’s system Photos library. The user can invoke the system share sheet. Find on Maps sends the typed place query to Apple Maps. Local recognition can retain text extracted from imported photos in the protected catalog until removal. The open build does not sign in to iCloud, read Contacts or send invitations.

## Walking the app

### 1. Enter the library

The [first-run sheet](../references/first-launch.png) combines a compact heading, three short benefits with blue symbols, and one wide action at the bottom. OpenPhotos uses that space to explain its local copies and examples. Apple Photos may separately request notifications or contacts. The standalone build needs neither to show its content.

The [empty state](../references/empty.png) leaves navigation intact. The older Mobbin archive offers the camera. OpenPhotos offers import. In the [populated state](../references/library.png), three square columns run edge to edge with seams of roughly five physical pixels. The final row ends around y=781 points. The title starts at x=16, with a compact count below it. Two controls at the top are 44 points high. Library and Collections sit together in the lower left, opposite a detached magnifier.

The [sort menu](../references/sort.png) provides two ordering modes. Choosing Favorites when no item has a heart leaves [the menu open](../references/filter.png) with a reset command. [After dismissal](../references/filtered.png) the active filter remains visible and the library appears empty. Only the visible set changed. An All Items action restores access to every ordinary item. See [Apple’s sorting guide](https://support.apple.com/guide/iphone/sort-and-filter-the-photo-library-iph2e66e2f2c/26/ios/26).

A downward swipe from the newest row reveals [a date scale](../references/calendar.png) where the ordinary tabs had been. The title gains a date. [Years](../references/years.png) places broad photographs in rounded cards over a softly tinted backdrop. [Months](../references/months.png) moves the month heading outside the card and places the day over the image. Returning to All should land near the associated photo. [Apple’s date browsing guide](https://support.apple.com/guide/iphone/find-photos-and-videos-by-date-iph0ea0234e0/27/ios/27) describes curation. OpenPhotos chooses representatives deterministically and avoids screenshots and video where possible.

### 2. Select and review

After Select, the [selection surface](../references/select.png) trades the regular tab bar for share, a center count and trash. The top-right close button exits selection. The image field extends farther toward the bottom. A [selected thumbnail](../references/selection.png) receives a light wash and a blue corner check. A second tap toggles only that item. The [More menu](../references/selection-more.png) provides duplication, hiding, favorites, organization and batch metadata operations.

Large selections are easy to get wrong. [Show Selected](../references/show-selected.png) presents just those items in a sheet, retaining their checks. [Single-photo review](../references/selection-viewer.png) switches this same group to a paged presentation. Removing a check changes the set represented by the bottom count. The review holds its starting list until the sheet closes. Clear one check, page away, then come back and restore it. The selection count changes each time. Neither action deletes a photo.

### 3. Inspect one item

Open the old pier, fixture `IMG_6384.jpg`. The [viewer](../references/viewer.png) centers its 4 × 3 image in a portrait viewport. An upper row holds Back, a date capsule and More. Below the image, the selected filmstrip thumbnail is wider with breathing room around it. Share and trash sit in separate circles outside the grouped heart, information and edit controls. On this reference device, the strip is about 30 points high and the lower actions center near y=822. [One tap](../references/immersive.png) hides the controls and puts the photo against black.

Page sideways or scrub the strip to change the focused ID. Double-tap or pinch for detail. A downward drag dismisses the viewer and an upward drag opens information. Panning a zoomed image should never dismiss it accidentally. [More](../references/viewer-more.png) acts on the focused photo. [Favoriting](../references/favorite.png) switches the heart from an outline to a solid silhouette.

[Video detail](../references/video.png) adds a transport bar to the same structure. Scrubbing, pause, mute and speed operate on one player. OpenPhotos can save a still from the current frame and trim a clip to a new file while retaining the original. The NASA excerpt is silent, so it can validate picture, duration and transport. For sound, a separate debug library pairs that same footage with twelve seconds of [Blue Hour](credits.md#memory-soundtracks). Compare the trimmed movie’s audio with the passage at the selected start. The simulator recording captures the display. Confirm audible mute and recovery after an interruption on a device with an active audio route. See Apple’s guides for [trimming](https://support.apple.com/guide/iphone/trim-video-length-adjust-speed-and-edit-audio-iph1d1344a2d/ios) and [saving a frame](https://support.apple.com/en-euro/guide/iphone/prpgpkjxvfn9/27/ios/27).

### 4. Change information without changing pixels

[Info](../references/info.png) moves the picture upward. Beneath it are a caption field, capture time, filename, format, dimensions, byte size, location and keywords. Camera information is optional. A downloaded JPEG may have very different metadata from a recent phone photo. See [Apple’s metadata guide](https://support.apple.com/en-ie/guide/iphone/iph0edb9c18f/27/ios/27).

The open implementation stores captions, keywords, accessibility descriptions, ratings, capture times and places separately from the original file. Imported stills can supply EXIF dates, time zones, lens and camera details, capture settings and GPS coordinates. Date adjustments retain the initial timestamp. A batch edit shifts every selected item by the delta chosen for the first. The month and year grids use each item’s local calendar date. Switch from All to Years and then Months to return to the time you were browsing. Tap a year to open its cover month. Tap a month to return to the corresponding photo in All. Long-press a card to choose a different cover or return to Automatic. A hidden or filtered-out item cannot supply the visible cover. Manually chosen covers have priority, followed by favorites and the example library’s curated choices. The system can load map tiles when a person opens a map. Free text remains useful when Maps cannot return results.

Search uses the catalog. If someone shares an unchanged original, its recipient may see metadata embedded in that file, including location if present. Clearing a location in this catalog leaves the source bytes intact. Sample trip names are deliberately illustrative and do not establish where the photographer was.

### 5. Preview, edit and revert

[Crop](../references/edit.png) reduces the image to leave space for handles, ruler and dials. Flip and rotation sit at upper left. Ratio and overflow occupy the other side. A small accent points to the active tool. The save affordance indicates whether the draft differs from the current image.

The [Adjust](../references/adjust.png), [Filters](../references/filters.png), [Vivid](../references/filter-preview.png) and [discard](../references/cancel.png) stock captures have a common defect. Their large preview is blank even though the miniature previews and controls appear. The corresponding Mobbin frames 22–26 contain the image. The desired behavior is a visible photo. A whole-frame similarity score from these simulator screenshots can reward the wrong result. Inspect the control areas and media area separately.

OpenPhotos stores a Core Image recipe for exposure, color and geometry. It renders a bounded preview and renders an edited copy at the original resolution on export. Markup uses normalized coordinates in a separate draft. Pen, marker, text, emoji, signature, arrow, rectangle and ellipse can be layered, undone and redone. Confirming Markup returns to the editor. Cancel in that outer workspace still discards the draft. [Apple’s editing](https://support.apple.com/guide/iphone/edit-photos-and-videos-iphb08064d57/27/ios/27) and [Markup](https://support.apple.com/guide/iphone/add-text-shapes-stickers-and-more-iphcdb1d0bc7/27/ios/27) guides show the broader system behavior.

### 6. Organize and play

The [Collections homepage](../references/collections.png) begins with a compact title row, Memories, horizontal pins and Albums. A generous light-gray placeholder explains an empty category. The [customization menu](../references/collections-more.png) changes density, expansion and order. The [pin editor](../references/pinned.png) places removal and drag handles above suggested additions. Removing a shortcut preserves its content.

The [Favorites detail](../references/favorites.png) gives the cover more than half the screen and overlays a white title, count and play control. The same asset appears as a thumbnail below. An [album composer](../references/new-album.png) shows a provisional cover before the name field, keeping the pending selection visible. An album records membership by ID. Removing it preserves source images. See [Apple’s albums guide](https://support.apple.com/en-gb/guide/iphone/iphc0fc668ab/27/ios/27) and [collection guide](https://support.apple.com/en-asia/guide/iphone/iph4f36c4148/27/ios/27).

Slideshows can start from an item, a selection or a collection. In full-screen playback, tap the center to pause. Swipe left or right to change slides, or use the strip of thumbnails to find a specific image. The controls sit over a blurred extension of each still. Tap an open part of the picture to hide the controls. A downward swipe returns to the previous view.

Open **Memory Mixes** to page through music and visual treatments. Tap the song title to hear other tracks. The filters button opens **Memory Looks**, where a blue check identifies the preview. Changing one setting keeps the other. Restore returns the current card to the starting combination. Cancel leaves the slideshow unchanged. The checkmark applies both settings. A selection of videos alone offers music without still-image treatments.

Open **Manage Photos** from the grid button. Numbers on the thumbnails show playback order. Add photos with the plus button, move an item to either end from its menu or use Reorder to drag rows. Select several thumbnails to remove them from the slideshow. Cancel discards the draft. Confirming an empty slideshow is disabled. A memory stores its title, order, visual treatment, slide duration, loop state, mute state and choice of three [original instrumentals](credits.md#memory-soundtracks). Music is off by default. Sharing sends the constituent files with the chosen look applied to stills. A composed music video requires a separate export pipeline. See [Apple’s slideshow guide](https://support.apple.com/en-ie/guide/iphone/iph3c8f64e92/27/ios/27).

### 7. Protect and recover

The [deletion prompt](../references/delete.png) attaches to the destructive control and explains the recovery interval. OpenPhotos stores the date of removal and checks expiry on launch and foreground entry. Recover clears that date. Permanent removal drops album references and unreferenced imported files. Independently edited copies may still use the same original. A bundled example can be removed from the catalog but remains in the signed application package.

Hidden and Recently Deleted can require device authentication. Their contents must stay out of searches, public covers and ordinary grids. On a device without a passcode, the local app has no credential to verify. It requires an explicit View Album action. Acceptance on a configured device needs cancellation, successful authentication, backgrounding and a new challenge. See [Apple’s private collections guide](https://support.apple.com/guide/iphone/delete-or-hide-photos-and-videos-iphb4defbde9/27/ios/27).

### 8. Find it again

[Search](../references/search.png) expands the small magnifier into a field above the keyboard. Recently viewed media provides an immediate destination. A nonempty query can be viewed as media or collections. The [stock October query](../references/search-results.png) returned nothing while the system was analyzing its library. The local sample catalog already contains six October 2026 fixtures. Six matches are the intended functional outcome. Reproducing the reference’s empty state here would conceal a defect.

The local index checks titles, keywords, captions, descriptions, ratings, recognized text, album names, media kinds and formatted dates. People & Pets uses category labels. A person can ask for suggestions on an individual still, review the on-device Vision results and change the categories. In the absence of a result, keywords and example tags still work. The library groups subjects by category without identifying individuals. Trips groups place labels and shows which place the grouping comes from. Dictation belongs to the system keyboard. [Apple’s search guide](https://support.apple.com/en-ie/guide/iphone/iph392d77d5f/ios) identifies additional capabilities.

## Checkpoint protocol

1. On an authorized AWS Mac, run the OpenPhotos scheme with `OpenPhotosUITests/OpenPhotosUITests/testCheckpointTour`. The debug runner selects a distinct fixture catalog. Resetting it leaves the ordinary OpenPhotos library and system library untouched.
2. Record the actual iOS build and choose iPhone 17 Pro portrait, English and standard text size. Document safe areas, time zone, keyboard, contrast and appearance. Stock photos were captured with the 9:41 status override.
3. Keep the recording and test result. Export every named screenshot in [pairs.json](pairs.json) and reconcile the names. The tour specifies 72 attachments. The first 33 compare to stock captures, while the remaining 39 compare with the numbered January screens. The latter use different media, UI versions, keyboard layouts and account data. Inspect the controls separately. The final private-album checkpoint assumes a clean simulator without a passcode.
4. Compare at the original aspect ratio. Inspect image bounds, toolbar groups and legibility in addition to the full frame. An identical photograph can dominate a score while hiding a broken toolbar. Match video position or compare the controls independently.
5. Keep missing pairs, blank preview references, search indexing differences and unavailable account operations in a separate exception list. Include observed frame counts with any aggregate. A rank cannot establish correct item identity, persisted edits, authentication, audio or destructive scope.

[The other UI tests](../UITests/OpenPhotosUITests.swift) specify checks for favorites, captions, albums, editing, reversion, aspect locks, selective transfer of filters and recovery. Both source and tests have been statically typechecked against iPhoneOS. The runtime verdict and scores require a separate record of execution.

Run `python3 apps/openphotos/media/check_evidence.py` from the workspace root to check the 128 narration links, 52 ordered flows, 34 stock captures, fixture and icon hashes, label order and milestone structure. Add `--require-archive` to require the separately obtained Mobbin cache as well. This check runs offline.

## Flow-by-flow review

**Local** means a native code path exists. **Partial** marks a narrower interaction, **Device dependent** requires OS or hardware verification, and **Open** identifies a gap. No label constitutes a visual parity score. Each flow name links to its recording. The numbered links open the corresponding frame on Mobbin.

| Flow | State | Screen path | What to check |
| --- | --- | --- | --- |
| 1. [Library](https://mobbin.com/flows/20451a7a-5e55-476e-aa07-0a0e074ad1b5) | Local | [001](https://mobbin.com/screens/df1649a6-1547-405b-9990-0fc0c3ad5f01) → [002](https://mobbin.com/screens/e7deb3c3-bbaa-4a92-ab57-9888e9fecdba) → [003](https://mobbin.com/screens/e0fcd8e0-69be-45fd-a186-446d0d5c0dfe) | Compare empty, short and full collections. Only an overflowing collection should align to its newest row. The local count omits account sync status. |
| 2. [Photo detail](https://mobbin.com/flows/e70414a5-02a5-46ed-8e56-1d4b277e446f) | Local | [002](https://mobbin.com/screens/e7deb3c3-bbaa-4a92-ab57-9888e9fecdba) → [004](https://mobbin.com/screens/9368ed10-5916-4de5-846c-175a5301923c) → [005](https://mobbin.com/screens/7a726c5d-794a-470e-8d04-f99f06752fb0) | Open a thumbnail, scrub, page sideways, zoom, enter immersive mode, then return to the same part of the grid. |
| 3. [Photo information](https://mobbin.com/flows/f57eeca3-3bcc-4c39-a37d-840a8fb915f1) | Local | [004](https://mobbin.com/screens/9368ed10-5916-4de5-846c-175a5301923c) → [006](https://mobbin.com/screens/ce9e3f3f-aa83-4850-ac0e-9eb3c3ff5a40) | Open Info by button and by upward swipe. Verify camera, lens, ISO, exposure, aperture and focal length against an import. Missing EXIF values should show a dash or an unavailable label. |
| 4. [Caption entry](https://mobbin.com/flows/ffa6fad3-9c9b-489e-9af1-96e6e2dfe223) | Local | [006](https://mobbin.com/screens/ce9e3f3f-aa83-4850-ac0e-9eb3c3ff5a40) → [007](https://mobbin.com/screens/1cd13420-1706-4a92-b988-e5f741ec1aad) | Save a caption, reopen Info and search its text. Clearing the caption should restore the placeholder. |
| 5. [Date and time](https://mobbin.com/flows/1432aed1-3e11-4850-9a0f-5469846862ef) | Local | [006](https://mobbin.com/screens/ce9e3f3f-aa83-4850-ac0e-9eb3c3ff5a40) → [008](https://mobbin.com/screens/178185c3-34f5-495e-b297-5eb52d6a08ad) → [009](https://mobbin.com/screens/a4dd57c5-9d4c-4f6e-900e-41ab176424a1) → [010](https://mobbin.com/screens/951fa6c0-e965-484e-a50b-56f800e1251a) → [011](https://mobbin.com/screens/2a2dc35e-4875-41be-b6e7-3c00683600d3) → [012](https://mobbin.com/screens/297f6f2f-3444-4e5d-af4b-519295a310e9) → [013](https://mobbin.com/screens/f0553ba0-fe73-41cb-a201-1ce919033244) | Shift one or several items, retaining relative intervals. Change to a different time zone, check the local date and revert to the original timestamp. |
| 6. [Place assignment](https://mobbin.com/flows/7b94e6d2-0323-4779-80b0-5e2a0ff13c55) | Local | [006](https://mobbin.com/screens/ce9e3f3f-aa83-4850-ac0e-9eb3c3ff5a40) → [014](https://mobbin.com/screens/9d7ef536-9594-4084-bd93-3622e7a9547e) → [015](https://mobbin.com/screens/6bba0dfc-2e5a-4c55-a303-86f7e3e553f9) → [016](https://mobbin.com/screens/278e6a50-0565-4cb5-888e-6d7e9a88fc5c) | Type a place or explicitly search Maps. Confirm that choosing a search result adds a pin, saving plain text only adds a label, and clearing location removes the assigned coordinates. |
| 7. [Subject as sticker](https://mobbin.com/flows/3bff5356-4916-488c-97bb-34080ab5a7dc) | Device dependent | [005](https://mobbin.com/screens/7a726c5d-794a-470e-8d04-f99f06752fb0) → [017](https://mobbin.com/screens/39508827-52db-483c-8aec-1289ea0e3744) → [018](https://mobbin.com/screens/f6c52f38-43d8-48c4-b9c1-21fff345ccfa) → [019](https://mobbin.com/screens/28a0d918-e256-48b8-9d21-5147510bd3ab) | VisionKit can expose image interactions on capable hardware. Verify isolation and sticker transfer on a supported phone. |
| 8. [Sharing a subject](https://mobbin.com/flows/a2687ec1-8bc1-45aa-a6fe-994aa227b44d) | Device dependent | [005](https://mobbin.com/screens/7a726c5d-794a-470e-8d04-f99f06752fb0) → [020](https://mobbin.com/screens/19627cf0-5ca8-4570-b04a-f383be8596c9) | Full-file sharing is available. Subject-only sharing depends on the system analysis interaction. Inspect the representation and test cancellation. |
| 9. [Favorites](https://mobbin.com/flows/27600534-3073-4159-b0da-535967ffd512) | Local | [005](https://mobbin.com/screens/7a726c5d-794a-470e-8d04-f99f06752fb0) → [021](https://mobbin.com/screens/78977341-6f7f-4c93-b99e-09829cf7d8ed) | The heart must agree across viewer, library badge, Favorites and search results after relaunch. |
| 10. [Edit and save](https://mobbin.com/flows/da47b2da-f094-46b9-9760-90bc109d948e) | Local | [005](https://mobbin.com/screens/7a726c5d-794a-470e-8d04-f99f06752fb0) → [022](https://mobbin.com/screens/0dc105f4-8259-4396-bb88-979b3c4d9a66) → [023](https://mobbin.com/screens/1a3464f9-d5e6-4b3a-a8d1-1411eff8a26e) → [024](https://mobbin.com/screens/513cb01d-1d41-45f2-b6e9-4dd7e70dfbd8) → [025](https://mobbin.com/screens/1f35aec7-d4be-4497-bfd8-a2dc56592a2b) → [026](https://mobbin.com/screens/76541bbf-5199-40bb-96ce-eb57ff80d223) → [027](https://mobbin.com/screens/0a7a0c7a-db4b-4cfa-b2d8-93d1eaad239e) → [028](https://mobbin.com/screens/8552a9f3-cc2b-4761-a8cd-dd03985529d1) → [029](https://mobbin.com/screens/7a7a2fc9-9663-430d-86d3-47660ceceebf) → [030](https://mobbin.com/screens/3a719f66-2139-427b-99c5-2ebc19fc044c) → [031](https://mobbin.com/screens/6a012417-7088-411c-a285-08337b11e49f) | Try a filter at partial intensity, crop, confirm, then compare a share export with the reopened edit. Revert must restore the original. |
| 11. [Markup](https://mobbin.com/flows/f62d4f41-762b-46a2-9b57-667cc1447bea) | Local | [022](https://mobbin.com/screens/0dc105f4-8259-4396-bb88-979b3c4d9a66) → [032](https://mobbin.com/screens/ea19b67c-4345-4df4-8313-b39d8dd05b0e) → [033](https://mobbin.com/screens/3da9577e-e35a-4701-8aa4-9b2c7972bc2d) → [034](https://mobbin.com/screens/1eb1d98a-3c9e-4145-80e8-abb2a8ced824) | Commit strokes to the current edit. Discarding the outer edit should discard pending annotations. |
| 12. [Color selection](https://mobbin.com/flows/f10ba1c1-7d8a-429b-906b-14b539788e26) | Local | [033](https://mobbin.com/screens/3da9577e-e35a-4701-8aa4-9b2c7972bc2d) → [035](https://mobbin.com/screens/e751c09d-a294-42c2-a76f-e51e4267d491) → [036](https://mobbin.com/screens/65a4497c-a853-456c-b19f-1cfcee0656d3) → [037](https://mobbin.com/screens/91721f84-50cc-4e30-98b0-b96daebba9bc) | Choose a custom color and opacity and draw again. Existing strokes retain their original color. Highlighter multiplies the chosen opacity by 0.36. |
| 13. [Accessible description](https://mobbin.com/flows/5f2229a2-2dc7-4a81-aa7e-a40c2c9c8242) | Local | [033](https://mobbin.com/screens/3da9577e-e35a-4701-8aa4-9b2c7972bc2d) → [038](https://mobbin.com/screens/9ee3859b-88dd-4d14-916b-f1be7f9a5c5c) → [039](https://mobbin.com/screens/f1a236c1-9306-4389-a29e-e690d68d0c79) → [040](https://mobbin.com/screens/d8aa5c64-b42a-4f22-8946-c63a96b347dd) → [041](https://mobbin.com/screens/3e4e58ef-8798-4cb0-9244-ddcf7a2d5404) | Choose Image Description from the insertion menu. Confirm both the Markup draft and outer edit, then reopen the library. Verify the result in VoiceOver and search. |
| 14. [Sticker placement](https://mobbin.com/flows/d330c6a5-a6b0-405b-95fc-44a4476a42c4) | Partial | [038](https://mobbin.com/screens/9ee3859b-88dd-4d14-916b-f1be7f9a5c5c) → [042](https://mobbin.com/screens/efb9e714-f2a1-4e4f-8129-18f942729576) → [043](https://mobbin.com/screens/44fd36e1-524e-4ec5-a593-4a9bd87a859b) | Place emoji as an annotation. System sticker packs and a library of extracted subjects are additional work. |
| 15. [Visible text](https://mobbin.com/flows/181e79bb-a5bc-4d73-9e83-84305a7d607d) | Local | [038](https://mobbin.com/screens/9ee3859b-88dd-4d14-916b-f1be7f9a5c5c) → [044](https://mobbin.com/screens/315d9dc9-a751-4679-bc31-983e99397e37) | Choose Text, enter a value and touch its destination. Compare the visible result before and after saving. |
| 16. [Signature](https://mobbin.com/flows/0a4bd652-6e25-45f5-8edb-2cab693085de) | Partial | [038](https://mobbin.com/screens/9ee3859b-88dd-4d14-916b-f1be7f9a5c5c) → [045](https://mobbin.com/screens/3bbd0740-59a0-476a-b499-1fcc527403f9) → [046](https://mobbin.com/screens/0b1b2c18-09c0-4c03-ab88-b270ac89abab) | A freehand signature can be drawn. There is no vault of reusable personal signatures. |
| 17. [Shapes](https://mobbin.com/flows/f635cfc8-b9ce-445c-96e2-358bc35cb322) | Partial | [038](https://mobbin.com/screens/9ee3859b-88dd-4d14-916b-f1be7f9a5c5c) → [047](https://mobbin.com/screens/4152d96f-b24f-430d-9f94-02acc0ae5516) | Use a rectangle, ellipse or arrow. Each placement is a stroke with undo and redo. Resizing an existing object remains open. |
| 18. [Loupe](https://mobbin.com/flows/36497b64-00a6-446a-8217-62d02c2e136a) | Local | [038](https://mobbin.com/screens/9ee3859b-88dd-4d14-916b-f1be7f9a5c5c) → [048](https://mobbin.com/screens/aff05985-94e4-4082-b05c-f92ca306c5e4) | Drag from the center to set a circular radius. Try two zoom settings. The loupe should magnify the underlying image in the preview and the rendered copy. |
| 19. [Copy edit recipe](https://mobbin.com/flows/56c70fe8-6f36-4fee-ad38-620d0ba00e87) | Local | [022](https://mobbin.com/screens/0dc105f4-8259-4396-bb88-979b3c4d9a66) → [049](https://mobbin.com/screens/cfdedea1-b462-42ae-b794-606e9f4ef2c0) → [050](https://mobbin.com/screens/8865c0a9-cdad-4d08-8838-4bc7aec77ebc) → [051](https://mobbin.com/screens/0efba7f9-e477-45f7-b0fa-54eb4ecff72d) | Copy a filter alone, then add a crop and adjustments. Apply to a second photo with existing handwriting. The destination retains its own signature, identity and description. |
| 20. [Save duplicate](https://mobbin.com/flows/67f173f3-b2b8-4e92-aa3c-2ac38438b99b) | Local | [049](https://mobbin.com/screens/cfdedea1-b462-42ae-b794-606e9f4ef2c0) → [052](https://mobbin.com/screens/d583c216-5e29-4de7-8eaa-4d08cc7c5cd1) | The duplicate gets its own ID, added time and recipe. Deleting one copy must leave the other usable. |
| 21. [Appearance](https://mobbin.com/flows/485eb154-3efa-4007-aed3-d8b62219efb5) | Local | [049](https://mobbin.com/screens/cfdedea1-b462-42ae-b794-606e9f4ef2c0) → [053](https://mobbin.com/screens/57d94a0b-7e42-4cf2-9ab6-e09fbc931c8d) → [054](https://mobbin.com/screens/75d7aa74-5770-4c83-a4b5-8afd6555ae7f) | Change System, Dark and Light within the editor. Appearance changes must leave pixel data and recipes untouched. |
| 22. [Red-eye detection](https://mobbin.com/flows/a24f4a68-8a0f-4cf0-a4dd-9fe5a71ebcae) | Partial | [049](https://mobbin.com/screens/cfdedea1-b462-42ae-b794-606e9f4ef2c0) → [055](https://mobbin.com/screens/7085e3b6-89f9-4ab2-a34b-59c900011676) → [056](https://mobbin.com/screens/cbbb5c07-6a22-4fff-94a5-bed8aba36bac) | Tap the sky on the sample pier. The draft and undo stack must be unchanged. The local detector limits each adjustment to a small red cluster near the tap. Check it against a consented positive example before relying on correction quality. |
| 23. [Aspect ratio](https://mobbin.com/flows/06539339-730d-46e9-a5fc-3842fa9a2011) | Local | [030](https://mobbin.com/screens/3a719f66-2139-427b-99c5-2ebc19fc044c) → [057](https://mobbin.com/screens/53c153dc-dd99-423b-8076-8aab098421e9) → [058](https://mobbin.com/screens/a97782dd-e449-4818-a660-095fe84a0a63) → [059](https://mobbin.com/screens/5bcf365a-c53b-471d-95e5-08dc4d9fa79d) | Open the ratio strip and try Freeform, Square, Wallpaper, 4 × 5 and 16 × 9. Drag each edge or corner inward. Toggle aspect locking to compare the free and constrained regions, then switch orientation, undo and reset. |
| 24. [Hide](https://mobbin.com/flows/8c05ad1b-1bb6-4857-b8c9-fd9cc390256c) | Local | [005](https://mobbin.com/screens/7a726c5d-794a-470e-8d04-f99f06752fb0) → [060](https://mobbin.com/screens/06b4b704-5f8d-4cbd-b486-38e36d8b4a63) → [061](https://mobbin.com/screens/47118584-6c43-4d2e-95b0-26242c68500f) → [062](https://mobbin.com/screens/85723677-15d1-490c-ab9c-0cd610678c5d) | Confirm hiding. Check Search, public albums and ordinary grids, then unhide the same ID through a protected collection. |
| 25. [Slideshow playback](https://mobbin.com/flows/cb485c5e-626e-4d24-98c2-a710d1689708) | Local | [060](https://mobbin.com/screens/06b4b704-5f8d-4cbd-b486-38e36d8b4a63) → [063](https://mobbin.com/screens/bd1e1b20-b7ed-4684-95f2-48b254c242ff) | Start from one or several items. Pause, advance, reverse and return. Check that playback stops on exit. |
| 26. [Music mixes](https://mobbin.com/flows/44bd28db-32f9-4fe3-8cac-f32b004c5e7a) | Partial | [063](https://mobbin.com/screens/bd1e1b20-b7ed-4684-95f2-48b254c242ff) → [064](https://mobbin.com/screens/f917f681-a01e-4944-a3c4-2634e3ec90fb) → [065](https://mobbin.com/screens/ec93dae9-9ac0-4e55-9eef-10df0abc5b9b) | Preview three original loops in the song picker. Confirm and reopen a saved memory. Swipe between cards, choose another soundtrack and cancel. Reopen and confirm a combined look and song. The suggestions use local presets. |
| 27. [Memory looks](https://mobbin.com/flows/45d887fb-d530-4432-982a-a97e88436687) | Partial | [064](https://mobbin.com/screens/f917f681-a01e-4944-a3c4-2634e3ec90fb) → [066](https://mobbin.com/screens/ba08a08a-58bf-4438-a9fb-60c1fb94a64b) → [067](https://mobbin.com/screens/526396c4-96dc-4c97-9ef8-2a7f2d4fb6eb) → [068](https://mobbin.com/screens/8d6aaa7e-646b-41fd-90fd-eb65d2664a67) | Preview an effect and try Cancel, then confirm the same effect. Verify the checkmark, displayed photo and persisted recipe. The available styles differ from the reference. |
| 28. [Slideshow management](https://mobbin.com/flows/1c66bf9d-fb61-4863-92b7-492358f757e4) | Local | [063](https://mobbin.com/screens/bd1e1b20-b7ed-4684-95f2-48b254c242ff) → [069](https://mobbin.com/screens/e0770e51-e72d-4a26-9164-632b6a1ca4c7) | Edit the numbered grid. Add items, reorder and remove a selection. Cancel and reopen the picker, then repeat and confirm. Save the selection and verify order after relaunch. |
| 29. [Mute](https://mobbin.com/flows/349deb2d-bdd8-45b2-8978-a9e79515bc91) | Local | [063](https://mobbin.com/screens/bd1e1b20-b7ed-4684-95f2-48b254c242ff) → [070](https://mobbin.com/screens/d58559e1-8b29-44a2-b806-01eb1ad44fbf) | Mute while playing a memory and confirm that the slide timer continues. Check movie audio and music independently with a permitted video containing sound. Use the audible debug example to isolate the video track, then choose a still with a music mix. |
| 30. [Loop](https://mobbin.com/flows/b7daa6f7-5669-4450-8e89-306828d3f7ff) | Local | [063](https://mobbin.com/screens/bd1e1b20-b7ed-4684-95f2-48b254c242ff) → [071](https://mobbin.com/screens/d6180b87-d373-482d-b227-099130ccf975) → [072](https://mobbin.com/screens/0f69b694-4981-4d11-b05d-45fbf19b260e) | Disable repeat and check the last item stops. Enable repeat and confirm playback wraps once with a single timer. |
| 31. [Album assignment](https://mobbin.com/flows/dac21d72-f726-4387-aa88-685cafdc13a9) | Local | [060](https://mobbin.com/screens/06b4b704-5f8d-4cbd-b486-38e36d8b4a63) → [073](https://mobbin.com/screens/62c4f00f-a7f3-48b9-bf5e-264c2ad8fd06) → [074](https://mobbin.com/screens/766123c4-2e1f-4b26-b71a-e0afbcf41f02) → [005](https://mobbin.com/screens/7a726c5d-794a-470e-8d04-f99f06752fb0) | Choose an existing album twice and verify unique membership. Removing an item from an album must leave it in Library. |
| 32. [Album creation](https://mobbin.com/flows/2af3e5d4-b70e-4c71-817c-140b7dd5812e) | Local | [073](https://mobbin.com/screens/62c4f00f-a7f3-48b9-bf5e-264c2ad8fd06) → [075](https://mobbin.com/screens/cf059288-cb0d-4c7b-a504-8f2a432490f6) → [076](https://mobbin.com/screens/384df5a3-e877-4190-b809-a3097eace110) → [074](https://mobbin.com/screens/766123c4-2e1f-4b26-b71a-e0afbcf41f02) | Name a fresh album with or without a preselection, add photos, reopen, rename, and check cover and count. |
| 33. [Filtering](https://mobbin.com/flows/f7c51f65-431a-48eb-b298-973d9e23dc36) | Local | [002](https://mobbin.com/screens/e7deb3c3-bbaa-4a92-ab57-9888e9fecdba) → [077](https://mobbin.com/screens/3d23fe0b-02d0-4bd5-902b-a42325ba5edc) → [078](https://mobbin.com/screens/e7215100-cdc1-4799-9b86-f88dffba4441) → [079](https://mobbin.com/screens/39b6fba6-55aa-40ea-81f6-40432ea6a58c) | Stack a media type with Edited or Favorites. All Items removes temporary constraints. Shared with You requires account data. |
| 34. [Zoom in](https://mobbin.com/flows/1dbf59e9-f687-4387-9207-f3b4ac9a5c68) | Local | [077](https://mobbin.com/screens/3d23fe0b-02d0-4bd5-902b-a42325ba5edc) → [080](https://mobbin.com/screens/b83829a3-4ce6-4755-b53e-165252dd54e4) → [081](https://mobbin.com/screens/3d260ff3-f34a-4648-b16d-f2757e5f9858) | Use View Options and pinch to reduce the column count. Continue down to one and ensure edge gestures remain usable. |
| 35. [Zoom out](https://mobbin.com/flows/a1c8f668-84b4-406c-a036-0c41bc8a1d60) | Local | [080](https://mobbin.com/screens/b83829a3-4ce6-4755-b53e-165252dd54e4) → [082](https://mobbin.com/screens/9050e289-4e31-4e83-9950-f1d4fcb21aa7) | Move to five or nine columns. A selected item must keep its original ID across both transitions. |
| 36. [Aspect grid](https://mobbin.com/flows/beaecf3c-c8db-49f3-9e90-7134144fd0ba) | Local | [080](https://mobbin.com/screens/b83829a3-4ce6-4755-b53e-165252dd54e4) → [083](https://mobbin.com/screens/fd1557f6-17b2-4214-baca-c788ba625f5d) | Toggle aspect-preserving fit and square fill. Tall photos must retain natural proportions in either view. |
| 37. [Screenshot visibility](https://mobbin.com/flows/188a2131-c1b2-45ac-a90e-9e8576318b9e) | Partial | [080](https://mobbin.com/screens/b83829a3-4ce6-4755-b53e-165252dd54e4) → [084](https://mobbin.com/screens/db959549-fca1-456d-a463-f03252ab380a) | Use filename or keyword recognition. System screenshot subtypes may be unavailable for individual picker transfers. |
| 38. [Delete selection](https://mobbin.com/flows/a1457eff-649a-4a0f-9aaf-0dc0df311730) | Local | [003](https://mobbin.com/screens/e0fcd8e0-69be-45fd-a186-446d0d5c0dfe) → [085](https://mobbin.com/screens/a616771f-ffce-4c21-bb4c-e57113ee9172) → [086](https://mobbin.com/screens/d55c8518-c10c-4dc4-a83b-5da9531f741b) → [087](https://mobbin.com/screens/c74527da-0e05-4ef2-af4b-c11a631b9217) → [088](https://mobbin.com/screens/267187c5-b4a4-4ab1-ae40-f3693a4bf87b) | Confirm only the selected IDs, inspect Recently Deleted, recover one and check the count. The operation is local to OpenPhotos. |
| 39. [Collections](https://mobbin.com/flows/08c2f3ed-cc47-4128-bc4c-a0227537bbde) | Partial | [002](https://mobbin.com/screens/e7deb3c3-bbaa-4a92-ab57-9888e9fecdba) → [089](https://mobbin.com/screens/f0570a6c-265f-40f6-a700-feaba1507876) → [090](https://mobbin.com/screens/b6b5c417-ae5e-412b-8fec-a1776773188f) → [091](https://mobbin.com/screens/c8dd97ec-27b5-41dc-8bd6-e6e205e55b24) → [092](https://mobbin.com/screens/a2f29a70-23de-417d-9fa9-df044d1b10c6) → [093](https://mobbin.com/screens/ac75b04a-db99-4852-bdf9-3ea0d97eaf5f) | Review placeholders, pins, albums, days, trips, media and utilities. Check manually corrected category labels, suggestions and the fallback to keywords or example tags. |
| 40. [Add shortcut](https://mobbin.com/flows/a6d19d02-8f23-47c8-a884-36bb4b021bb4) | Local | [089](https://mobbin.com/screens/f0570a6c-265f-40f6-a700-feaba1507876) → [094](https://mobbin.com/screens/a09aa2c2-486d-4e86-a920-54143f6e9cec) → [095](https://mobbin.com/screens/4c5f7b63-8bd3-4185-a8fb-e0805565b6f8) | Pin one suggested destination, confirm it leaves suggestions, move the row and relaunch. |
| 41. [Remove shortcut](https://mobbin.com/flows/dd8780d5-18ed-4c26-8220-7aa93f5682b6) | Local | [095](https://mobbin.com/screens/4c5f7b63-8bd3-4185-a8fb-e0805565b6f8) → [096](https://mobbin.com/screens/bf4a2efc-4d45-46b5-856d-5e4c1b229297) → [094](https://mobbin.com/screens/a09aa2c2-486d-4e86-a920-54143f6e9cec) | Unpin one destination, then reach the same group in Utilities or its original section. |
| 42. [Album overview](https://mobbin.com/flows/2454a37d-645c-4824-8079-911cb9ff8e4e) | Partial | [089](https://mobbin.com/screens/f0570a6c-265f-40f6-a700-feaba1507876) → [097](https://mobbin.com/screens/fa1edb47-4986-41b3-936e-b13f3281065d) → [098](https://mobbin.com/screens/d70b8fb7-675b-4b99-93ca-e30a3199d1e1) → [099](https://mobbin.com/screens/caffea61-0958-4c1b-9ebe-5d5a5ae08268) → [100](https://mobbin.com/screens/27f28cbe-b863-496e-9e8b-a2947866f057) | Local albums can be created, browsed, edited and removed. Shared and Activity require account-backed features. |
| 43. [Shared album creation](https://mobbin.com/flows/84a121ca-e1c5-4251-9cf5-f3c5db2a4f78) | Open | [098](https://mobbin.com/screens/d70b8fb7-675b-4b99-93ca-e30a3199d1e1) → [101](https://mobbin.com/screens/4664cd1a-536b-43ad-8363-88297862bcee) → [102](https://mobbin.com/screens/69c55b2c-4ed6-4a6b-b5a5-e03fe4f22271) → [103](https://mobbin.com/screens/1f1c151c-3684-453d-ab31-9f1b46959fc5) | OpenPhotos makes no cloud album or remote invitation. A functioning version needs an explicit account and synchronization design. |
| 44. [Participant selection](https://mobbin.com/flows/fec1c592-a6e9-4686-8e94-c8a078f7fd1a) | Open | [102](https://mobbin.com/screens/69c55b2c-4ed6-4a6b-b5a5-e03fe4f22271) → [104](https://mobbin.com/screens/a51d08a6-624c-4914-932f-4fa4b998b359) → [105](https://mobbin.com/screens/a2f33fb9-ca0b-4480-ac31-9bb6e8094c3a) → [106](https://mobbin.com/screens/c4141359-7704-446c-896b-f58b9ea428a8) → [107](https://mobbin.com/screens/b57d642b-9be3-49d2-8271-61eb224927d4) | There is no contact lookup or participant upload. No recipient from a design example should ever receive a real invitation. |
| 45. [Show hidden content](https://mobbin.com/flows/be2d0d3c-460a-485f-beba-3dca1289480d) | Local | [092](https://mobbin.com/screens/a2f29a70-23de-417d-9fa9-df044d1b10c6) → [108](https://mobbin.com/screens/01f45e7a-2178-4ecf-9f80-8a8fc6a56bbf) → [109](https://mobbin.com/screens/98ddf7d4-cc93-4f08-a7c9-db886dfcd2b5) | Test with a passcode, cancel authentication, succeed and background the app. An unconfigured device cannot validate identity. |
| 46. [Reorder sections](https://mobbin.com/flows/30fb4c96-4f5b-41f3-ac56-8940c1100c6a) | Local | [092](https://mobbin.com/screens/a2f29a70-23de-417d-9fa9-df044d1b10c6) → [110](https://mobbin.com/screens/7998980c-25d9-418d-b864-b85fba43f52b) → [111](https://mobbin.com/screens/c80f2c2c-be11-40c1-ad7d-b8ddf2485ab0) → [112](https://mobbin.com/screens/346f497b-ea50-4f95-9ffb-1ad3c23a9b70) → [113](https://mobbin.com/screens/da6831cd-9ede-4672-917d-21970c0693fc) | Move one section, finish, relaunch and check order. Reset should restore the default hierarchy. |
| 47. [Collection density](https://mobbin.com/flows/e6f213d3-b543-4a81-b9a5-26240288be5a) | Local | [089](https://mobbin.com/screens/f0570a6c-265f-40f6-a700-feaba1507876) → [114](https://mobbin.com/screens/6041d205-d80f-4145-9800-909af218d1cd) → [115](https://mobbin.com/screens/5de9dd2c-5edd-46da-a736-399325e795fd) | Change between two, three and four columns and inspect wide titles. Collapse state remains independent of density. |
| 48. [Profile](https://mobbin.com/flows/569234c7-268e-439a-b762-98dc758a637d) | Partial | [089](https://mobbin.com/screens/f0570a6c-265f-40f6-a700-feaba1507876) → [116](https://mobbin.com/screens/428aa147-6046-449d-98bb-02d0eebbb210) → [117](https://mobbin.com/screens/fc5fdb71-30ed-46f1-873d-9a381d89e87a) → [118](https://mobbin.com/screens/e7711315-9760-49d4-b702-4e8e419322e5) | The local sheet offers counts, privacy, history, credits and import. It has no signed-in cloud account. |
| 49. [Pause cloud sync](https://mobbin.com/flows/1bec8c4c-e8ee-4193-aa40-76802d59d8f0) | Open | [116](https://mobbin.com/screens/428aa147-6046-449d-98bb-02d0eebbb210) → [119](https://mobbin.com/screens/26306403-2834-46a9-99d0-8538f18adf7e) → [120](https://mobbin.com/screens/3bfbda66-6833-48c9-a3fb-588540e31827) | The standalone catalog has no sync engine. Claiming successful pause or resume requires service evidence. |
| 50. [Reset recommendations](https://mobbin.com/flows/252e3966-5681-4681-8ead-793494eaf410) | Partial | [118](https://mobbin.com/screens/e7711315-9760-49d4-b702-4e8e419322e5) → [121](https://mobbin.com/screens/9217e436-03c1-4fc3-9f50-175b9aacfadc) → [122](https://mobbin.com/screens/907306d5-e370-4e68-a16b-5457a4d7aaba) | Choose Feature Less on a visible still. Reset suggestions and confirm the same photo can be featured again without changing ratings or private status. The open model ranks individual stills, without person, place or event exclusions. |
| 51. [Text search](https://mobbin.com/flows/703b5cfb-4d03-42ed-a5de-6f63e34b42cc) | Local | [002](https://mobbin.com/screens/e7deb3c3-bbaa-4a92-ab57-9888e9fecdba) → [123](https://mobbin.com/screens/c4643301-acfe-438f-8138-3f14a8143d25) → [124](https://mobbin.com/screens/82d1be39-6695-42c0-9e0b-610e47634ee5) → [125](https://mobbin.com/screens/28715a61-977c-4e4b-9d7c-5a50ae170539) → [126](https://mobbin.com/screens/cacd07c7-5c93-44b5-99eb-04839da29850) | Find a date, favorite, caption, keyword, album and recognized text. Check cancellation, query history and no results. |
| 52. [Voice search](https://mobbin.com/flows/86d62253-50ca-48af-a140-39b7fdbeb340) | Device dependent | [123](https://mobbin.com/screens/c4643301-acfe-438f-8138-3f14a8143d25) → [127](https://mobbin.com/screens/67df3f5f-13cc-42da-b38d-88663c9a3d15) → [128](https://mobbin.com/screens/c840e8b6-b9e5-4ee9-84a2-6e3dcb321079) | Use system keyboard dictation on capable hardware. The build introduces no independent speech service. |

## Screen-by-screen narration

The observations below come from the January archive. Each numbered title opens its individual screen. Descriptions include expected consequences where a still alone is inconclusive. Account names and contact information from the demonstration are intentionally omitted.

### Library, details and metadata

**[001 · Empty library](https://mobbin.com/screens/df1649a6-1547-405b-9990-0fc0c3ad5f01)**  An empty message offers the camera. The two navigation destinations and detached search control remain available. OpenPhotos offers a picker at this point.

**[002 · Three items](https://mobbin.com/screens/e7deb3c3-bbaa-4a92-ab57-9888e9fecdba)**  The title acquires a count. The first row touches both edges. Filter and selection controls sit at upper right, with white space below a short grid.

**[003 · Syncing library](https://mobbin.com/screens/e0fcd8e0-69be-45fd-a186-446d0d5c0dfe)**  A compact cloud status replaces the count while more thumbnails arrive. The standalone build shows progress only during active work such as import.

**[004 · Photo focus](https://mobbin.com/screens/9368ed10-5916-4de5-846c-175a5301923c)**  A square image sits between generous neutral margins. A date, one-sided back button, overflow, filmstrip and bottom actions frame the picture.

**[005 · Named place](https://mobbin.com/screens/7a726c5d-794a-470e-8d04-f99f06752fb0)**  A location takes the first line in the center capsule. The capture time moves to a smaller second line. The viewer retains its navigation.

**[006 · Information](https://mobbin.com/screens/ce9e3f3f-aa83-4850-ac0e-9eb3c3ff5a40)**  The image moves up. A small person badge overlaps its lower edge. A caption, time, source, camera details, dimensions and location slot follow.

**[007 · Caption set](https://mobbin.com/screens/1cd13420-1706-4a92-b988-e5f741ec1aad)**  A short caption fills the slot immediately below the image. The surrounding layout stays fixed while the value changes.

**[008 · Date editor](https://mobbin.com/screens/178185c3-34f5-495e-b297-5eb52d6a08ad)**  Original and provisional timestamps are visible together. The month calendar, time and time zone sit beneath the summaries. A prominent action confirms changes.

**[009 · Different day](https://mobbin.com/screens/a4dd57c5-9d4c-4f6e-900e-41ab176424a1)**  The highlighted day moves while the original time remains visible. A footer explains the amount by which the timestamp would shift.

**[010 · Time wheels](https://mobbin.com/screens/951fa6c0-e965-484e-a50b-56f800e1251a)**  A compact time popover floats over the calendar. The day selection persists while the user adjusts hours and minutes.

**[011 · Time change](https://mobbin.com/screens/2a2dc35e-4875-41be-b6e7-3c00683600d3)**  The proposed value updates in the summary and compact row. The date still points to the selected day.

**[012 · Time picker closed](https://mobbin.com/screens/297f6f2f-3444-4e5d-af4b-519295a310e9)**  The time control collapses. The adjusted value and zone remain inspectable before confirmation.

**[013 · Updated metadata](https://mobbin.com/screens/f0553ba0-fe73-41cb-a201-1ce919033244)**  The edit sheet has closed. The information card now carries the changed date and time alongside the previous caption.

**[014 · Location entry](https://mobbin.com/screens/9d7ef536-9594-4084-bd93-3622e7a9547e)**  A short form above the keyboard places the insertion point in a location search field. The close control provides a safe exit.

**[015 · Ambiguous place](https://mobbin.com/screens/6bba0dfc-2e5a-4c55-a303-86f7e3e553f9)**  Several candidates share a name. Pin icons, bold place names and lighter geographic qualifiers make them distinguishable.

**[016 · Assigned location](https://mobbin.com/screens/278e6a50-0565-4cb5-888e-6d7e9a88fc5c)**  The information panel gains a map excerpt with a small photo pin. The selected location is editable at the bottom.

### Subjects, sharing and adjustments

**[017 · Subject lift](https://mobbin.com/screens/39508827-52db-483c-8aec-1289ea0e3744)**  A bright boundary traces the person while the surrounding photograph remains visible. One subject is being separated from the background.

**[018 · Subject actions](https://mobbin.com/screens/f6c52f38-43d8-48c4-b9c1-21fff345ccfa)**  A contextual bar attaches to that subject. Clipboard, sticker and sharing operations can now target just this part of the image.

**[019 · Sticker tray](https://mobbin.com/screens/28a0d918-e256-48b8-9d21-5147510bd3ab)**  A sticker panel slides over the lower picture. Category tabs and the selected cutout appear beneath the source context.

**[020 · Subject share sheet](https://mobbin.com/screens/19627cf0-5ca8-4570-b04a-f383be8596c9)**  The destination sheet previews a transparent representation with size, actions and available apps. The shared item is an isolated subject.

**[021 · Favorite on](https://mobbin.com/screens/78977341-6f7f-4c93-b99e-09829cf7d8ed)**  A solid heart appears in the central control group. The same ID should appear in Favorites and receive a badge in the grid.

**[022 · Adjustment entry](https://mobbin.com/screens/0dc105f4-8259-4396-bb88-979b3c4d9a66)**  Cancel, undo, redo, drawing and overflow controls surround the preview. The upper confirmation is inactive before a change.

**[023 · Original filter](https://mobbin.com/screens/1a3464f9-d5e6-4b3a-a8d1-1411eff8a26e)**  Miniature previews align below the photo. Original is selected and the intensity ruler has no effect to vary.

**[024 · Vivid](https://mobbin.com/screens/513cb01d-1d41-45f2-b6e9-4dd7e70dfbd8)**  The active preview receives a border. The treatment changes the photo, a ruler appears and the save action becomes active.

**[025 · Intensity in motion](https://mobbin.com/screens/1f35aec7-d4be-4497-bfd8-a2dc56592a2b)**  A numeric badge appears over the moving filter strip. The photo remains visible for comparison during the gesture.

**[026 · Intensity settled](https://mobbin.com/screens/76541bbf-5199-40bb-96ce-eb57ff80d223)**  The ruler stops at partial strength. The temporary number disappears while the chosen treatment remains named and outlined.

**[027 · Crop workspace](https://mobbin.com/screens/0a7a0c7a-db4b-4cfa-b2d8-93d1eaad239e)**  Corners, center ticks and a narrow boundary frame the photo. Controls above switch to flip, rotate, ratio and overflow.

**[028 · Crop in motion](https://mobbin.com/screens/8552a9f3-cc2b-4761-a8cd-dd03985529d1)**  Thirds lines appear and the excluded region darkens. The person can see which part of the photograph will remain.

**[029 · Portrait framing](https://mobbin.com/screens/7a7a2fc9-9663-430d-86d3-47660ceceebf)**  A taller crop fills more of the available height. The subject appears larger and inactive guides disappear.

**[030 · Straighten](https://mobbin.com/screens/3a719f66-2139-427b-99c5-2ebc19fc044c)**  An angle readout appears in a dial. The outer boundary stays aligned while the image is corrected underneath.

**[031 · After editing](https://mobbin.com/screens/6a012417-7088-411c-a285-08337b11e49f)**  The viewer returns with the closer portrait composition and ordinary controls. The library item should retain its identity.

### Markup

**[032 · Start drawing](https://mobbin.com/screens/ea19b67c-4345-4df4-8313-b39d8dd05b0e)**  A dedicated workspace moves confirmation into a blue circle. Pen tools sit below the picture and the edit workspace remains the parent.

**[033 · Ink applied](https://mobbin.com/screens/3da9577e-e35a-4701-8aa4-9b2c7972bc2d)**  Thin dark lettering and a translucent yellow stroke show two distinct tools. Undo becomes available after the first stroke.

**[034 · Return from drawing](https://mobbin.com/screens/1eb1d98a-3c9e-4145-80e8-abb2a8ced824)**  Ink remains in the larger edit preview. A further confirmation is required to finish the entire photo edit.

**[035 · Color sliders](https://mobbin.com/screens/e751c09d-a294-42c2-a76f-e51e4267d491)**  The elevated system picker shows channels and alpha. A recent swatch matches the applied highlighter.

**[036 · Second color](https://mobbin.com/screens/65a4497c-a853-456c-b19f-1cfcee0656d3)**  A saturated blue replaces yellow. The channels, hex field and selected palette indicator change together.

**[037 · Blue ink](https://mobbin.com/screens/91721f84-50cc-4e30-98b0-b96daebba9bc)**  The panel closes. A new stroke uses blue while previous marks keep their original colors.

**[038 · Insertion menu](https://mobbin.com/screens/9ee3859b-88dd-4d14-916b-f1be7f9a5c5c)**  A compact menu near the lower corner offers descriptive metadata and visual elements. Inserting an item stays within the drawing context.

**[039 · Description field](https://mobbin.com/screens/f1a236c1-9306-4389-a29e-e690d68d0c79)**  A dedicated sheet separates assistive text from visible lettering. Supporting copy explains the purpose of the description.

**[040 · Description entered](https://mobbin.com/screens/d8aa5c64-b42a-4f22-8946-c63a96b347dd)**  A short sentence occupies the input. It should later be accessible to assistive technology without being drawn into the picture.

**[041 · Description saved](https://mobbin.com/screens/3e4e58ef-8798-4cb0-9244-ddcf7a2d5404)**  The form closes without drawing visible letters over the image. A caption and an accessible description serve distinct purposes.

**[042 · Sticker insertion](https://mobbin.com/screens/efb9e714-f2a1-4e4f-8129-18f942729576)**  The lower drawer now holds a previously saved subject beneath the selected sticker category.

**[043 · Sticker on canvas](https://mobbin.com/screens/44fd36e1-524e-4ec5-a593-4a9bd87a859b)**  A small isolated person overlays the original photograph. The added element occupies a separate position from its source.

**[044 · Text object](https://mobbin.com/screens/315d9dc9-a751-4679-bc31-983e99397e37)**  A new text element appears on the image. Its initial position is provisional before the later movement shown in the sequence.

**[045 · Signature options](https://mobbin.com/screens/3bbd0740-59a0-476a-b499-1fcc527403f9)**  A floating selector presents saved handwriting and management tools. Reusing a saved mark differs from drawing it every time.

**[046 · Placed signature](https://mobbin.com/screens/0b1b2c18-09c0-4c03-ab88-b270ac89abab)**  A signature overlays the lower-left area. A separate label has been moved above the subject.

**[047 · Shape selection](https://mobbin.com/screens/4152d96f-b24f-430d-9f94-02acc0ae5516)**  A rectangle receives handles and an attached toolbar. Styling, duplication and removal become local to this object.

**[048 · Magnifier](https://mobbin.com/screens/aff05985-94e4-4082-b05c-f92ca306c5e4)**  A circular lens enlarges the face while the rest of the picture retains its scale. An earlier shape is still visible in the corner.

### Editor actions and geometry

**[049 · Editor overflow](https://mobbin.com/screens/cfdedea1-b462-42ae-b794-606e9f4ef2c0)**  The menu gathers copying, applying, duplicating, appearance selection, history and red-eye correction without replacing the photo.

**[050 · Copy options](https://mobbin.com/screens/8865c0a9-cdad-4d08-8838-4bc7aec77ebc)**  A short sheet selects the filter component of a recipe, independently from copying pixels to the clipboard.

**[051 · After copy](https://mobbin.com/screens/0efba7f9-e477-45f7-b0fa-54eb4ecff72d)**  The preview and dial remain unchanged after the modal disappears. Copying settings should never modify the source.

**[052 · After duplicate](https://mobbin.com/screens/d583c216-5e29-4de7-8eaa-4d08cc7c5cd1)**  The viewer returns to a visually similar photo. The library IDs are better proof of a duplicate than visual comparison alone.

**[053 · Appearance choices](https://mobbin.com/screens/57d94a0b-7e42-4cf2-9ab6-e09fbc931c8d)**  The submenu shows the current system choice and two explicit alternatives. The change belongs to this editor.

**[054 · Dark workspace](https://mobbin.com/screens/75d7aa74-5770-4c83-a4b5-8afd6555ae7f)**  The surround and controls switch to dark. Photo colors remain independent so the user can inspect the same edit against black.

**[055 · Red-eye tool](https://mobbin.com/screens/7085e3b6-89f9-4ab2-a34b-59c900011676)**  The surface requests a tap on each affected spot. A separate feedback area appears below the photo.

**[056 · Negative detection](https://mobbin.com/screens/cbbb5c07-6a22-4fff-94a5-bed8aba36bac)**  The response explains that no correction applied at the tapped point. A failed detection should create no artificial change.

**[057 · Freeform](https://mobbin.com/screens/53c153dc-dd99-423b-8076-8aab098421e9)**  An aspect strip replaces the straighten ruler. Orientation controls sit above preset names.

**[058 · Wallpaper framing](https://mobbin.com/screens/a97782dd-e449-4818-a660-095fe84a0a63)**  A narrow aperture shows the target display proportions. Further portrait and landscape presets remain available alongside it.

**[059 · Locked portrait](https://mobbin.com/screens/5bcf365a-c53b-471d-95e5-08dc4d9fa79d)**  A fixed portrait ratio is selected. A small lock inside the crop signals that later resizing should preserve the ratio.

### Visibility and playback

**[060 · Item menu](https://mobbin.com/screens/06b4b704-5f8d-4cbd-b486-38e36d8b4a63)**  Copy, duplicate, hide, playback, album and metadata operations share a compact anchored menu. One additional action concerns person suggestions.

**[061 · Hide confirmation](https://mobbin.com/screens/47118584-6c43-4d2e-95b0-26242c68500f)**  A message explains where the item will go and gives one destructive choice. Tapping away should leave its visibility alone.

**[062 · After hiding](https://mobbin.com/screens/85723677-15d1-490c-ab9c-0cd610678c5d)**  The viewer advances to a different item. The hidden photograph has disappeared from the ordinary filmstrip.

**[063 · Slideshow](https://mobbin.com/screens/bd1e1b20-b7ed-4684-95f2-48b254c242ff)**  An edge-to-edge photo and dark background replace the usual white frame. Pause, audio, sequence and editing shortcuts remain.

**[064 · Mix selection](https://mobbin.com/screens/f917f681-a01e-4944-a3c4-2634e3ec90fb)**  Large horizontal preview cards show the current combination. A soundtrack row and visual control sit beneath the image.

**[065 · Alternate mix](https://mobbin.com/screens/ec93dae9-9ac0-4e55-9eef-10df0abc5b9b)**  Another card pairs the same photo with a new track and a different look. Position dots follow the active card.

**[066 · Look chooser](https://mobbin.com/screens/ba08a08a-58bf-4438-a9fb-60c1fb94a64b)**  A sheet places treatments in three columns. One blue check marks the current choice and the header supports confirmation or cancellation.

**[067 · Warm selection](https://mobbin.com/screens/526396c4-96dc-4c97-9ef8-2a7f2d4fb6eb)**  A different preview now owns the selection badge. The change remains provisional until the sheet is confirmed.

**[068 · Custom mix](https://mobbin.com/screens/8d6aaa7e-646b-41fd-90fd-eb65d2664a67)**  The preview returns with a custom indicator. A caption summarizes the chosen soundtrack and look.

**[069 · Sequence preview](https://mobbin.com/screens/e0770e51-e72d-4a26-9164-632b6a1ca4c7)**  A dark grid numbers each item and offers add and select. This is a form of editing the membership of a playback sequence.

**[070 · Muted](https://mobbin.com/screens/d58559e1-8b29-44a2-b806-01eb1ad44fbf)**  A crossed speaker replaces the active sound icon. The pause control and current image stay in place, separating transport from sound.

**[071 · Playback menu](https://mobbin.com/screens/d6180b87-d373-482d-b227-099130ccf975)**  Sharing, favorites, content management, title editing, casting and repeat appear over the current slide.

**[072 · Repeat enabled](https://mobbin.com/screens/0f69b694-4981-4d11-b05d-45fbf19b260e)**  The repeat action takes an indicator. Correct behavior includes wrapping to the first item only once after the last finishes.

### Albums, filters and deletion

**[073 · No album targets](https://mobbin.com/screens/62c4f00f-a7f3-48b9-bf5e-264c2ad8fd06)**  The album chooser opens with no destination. Its plus action starts a new album without dropping the selected photograph.

**[074 · Album available](https://mobbin.com/screens/766123c4-2e1f-4b26-b71a-e0afbcf41f02)**  The chooser gains a cover and short name. Selecting this destination adds a membership for the source photo.

**[075 · Name an album](https://mobbin.com/screens/cf059288-cb0d-4c7b-a504-8f2a432490f6)**  A large square preview identifies the source. The keyboard is ready beneath an empty name and the creation action is visible above.

**[076 · Named album](https://mobbin.com/screens/384df5a3-e877-4190-b809-a3097eace110)**  The typed value remains in the field. Confirmation should return an album containing the original selection.

**[077 · Sort menu](https://mobbin.com/screens/3d23fe0b-02d0-4bd5-902b-a42325ba5edc)**  A check marks capture order. Filter and view options share one popover but act on different parts of presentation.

**[078 · Filter choices](https://mobbin.com/screens/e7215100-cdc1-4799-9b86-f88dffba4441)**  Rows cover favorite state, edits, classes of media, incoming shares and album membership. The all-items row resets the temporary filter.

**[079 · Favorites only](https://mobbin.com/screens/39b6fba6-55aa-40ea-81f6-40432ea6a58c)**  A blue heart badge replaces the standard filter icon. Every remaining thumbnail carries a favorite mark, even with few results.

**[080 · View options](https://mobbin.com/screens/b83829a3-4ce6-4755-b53e-165252dd54e4)**  Density controls, aspect mode and source visibility actions appear together. These operations leave underlying media files unchanged.

**[081 · Zoomed in](https://mobbin.com/screens/3d260ff3-f34a-4648-b16d-f2757e5f9858)**  The photograph spans the grid width. A date replaces the item total, while the library title and selection action remain anchored.

**[082 · Zoomed out](https://mobbin.com/screens/9050e289-4e31-4e83-9950-f1d4fcb21aa7)**  Five columns expose a much larger range of items and leave less room for overlays. The header still has space for a sync status.

**[083 · Original proportions](https://mobbin.com/screens/fd1557f6-17b2-4214-baca-c788ba625f5d)**  Horizontal and vertical images fit with white margins. Each image is still in its familiar cell while square cropping is turned off.

**[084 · Screenshots off](https://mobbin.com/screens/db959549-fca1-456d-a463-f03252ab380a)**  The three ordinary items remain and captured screens have disappeared. The preference can be reversed without deleting files.

**[085 · Selecting](https://mobbin.com/screens/a616771f-ffce-4c21-bb4c-e57113ee9172)**  Top controls change to sort, More and close. The lower center asks for a selection and the bulk actions start inactive.

**[086 · Batch of three](https://mobbin.com/screens/d55c8518-c10c-4dc4-a83b-5da9531f741b)**  Three items acquire checks and lighter overlays. A count appears, and bulk commands now target those IDs.

**[087 · Delete warning](https://mobbin.com/screens/c74527da-0e05-4ef2-af4b-c11a631b9217)**  An anchored prompt names the number selected and describes recovery and the account scope of the reference deletion.

**[088 · After deletion](https://mobbin.com/screens/267187c5-b4a4-4ab1-ae40-f3693a4bf87b)**  Other thumbnails reflow and ordinary navigation resumes. Counts, selection and badges must reconcile together.

### Collections and pins

**[089 · Collections home](https://mobbin.com/screens/f0570a6c-265f-40f6-a700-feaba1507876)**  Memories precedes Pinned and Albums. The upper menu and profile act on the whole destination instead of an individual card.

**[090 · More pins](https://mobbin.com/screens/b6b5c417-ae5e-412b-8fec-a1776773188f)**  Horizontal movement reveals additional media classes and a protected utility. The strip keeps its place within the vertical layout.

**[091 · Lower sections](https://mobbin.com/screens/c8dd97ec-27b5-41dc-8bd6-e6e205e55b24)**  People, featured content and shared albums appear farther down. Empty sections explain what content can appear and keep their own controls.

**[092 · Utilities](https://mobbin.com/screens/a2f29a70-23de-417d-9fa9-df044d1b10c6)**  Trips gives way to media types and utility links. Locks mark private destinations. A reorder action sits near the bottom.

**[093 · More utilities](https://mobbin.com/screens/ac75b04a-db99-4852-bdf9-3ea0d97eaf5f)**  A horizontally shifted row reveals extra destinations while vertical margins and the surrounding section titles remain fixed.

**[094 · Edit pins](https://mobbin.com/screens/a09aa2c2-486d-4e86-a920-54143f6e9cec)**  Current rows have removal controls and drag handles. Suggestions have green add buttons. One item should be present in a single list.

**[095 · New shortcut](https://mobbin.com/screens/4c5f7b63-8bd3-4185-a8fb-e0805565b6f8)**  The destination moves above the separator and gains a handle. The suggestion rows close up around the old position.

**[096 · Deleting a shortcut](https://mobbin.com/screens/bf4a2efc-4d45-46b5-856d-5e4c1b229297)**  A trailing action is exposed on the target row. Removing the shortcut should preserve the collection and all its contents.

### Shared albums and participants

**[097 · Personal albums](https://mobbin.com/screens/fa1edb47-4986-41b3-936e-b13f3281065d)**  A segmented control separates personal, shared and activity destinations. An album appears as a rounded cover with a title.

**[098 · Shared empty](https://mobbin.com/screens/d70b8fb7-675b-4b99-93ca-e30a3199d1e1)**  An explanation and start action precede account-backed creation. No active shared destination appears yet.

**[099 · Shared album](https://mobbin.com/screens/caffea61-0958-4c1b-9ebe-5d5a5ae08268)**  An empty shared album has a participant badge. It is recognizable as collaborative even without a cover image.

**[100 · Activity](https://mobbin.com/screens/27f28cbe-b863-496e-9e8b-a2947866f057)**  A chronological line records who created the collection and when. OpenPhotos never uses the displayed demonstration account.

**[101 · Shared creation](https://mobbin.com/screens/4664cd1a-536b-43ad-8363-88297862bcee)**  A cover slot and media picker sit above name and participant fields. Confirmation starts inactive.

**[102 · Shared draft named](https://mobbin.com/screens/69c55b2c-4ed6-4a6b-b5a5-e03fe4f22271)**  The populated name makes the top action available. The person can still add recipients before finishing.

**[103 · Shared preview](https://mobbin.com/screens/1f1c151c-3684-453d-ab31-9f1b46959fc5)**  Collections now exposes the shared album along with an activity shortcut. Empty and populated states share the same hierarchy.

**[104 · Participant form](https://mobbin.com/screens/a51d08a6-624c-4914-932f-4fa4b998b359)**  A dedicated page opens to a recipient field with the keyboard ready. A contact shortcut is visible and confirmation begins inactive.

**[105 · Candidate](https://mobbin.com/screens/a2f33fb9-ca0b-4480-ac31-9bb6e8094c3a)**  A typed fragment narrows one suggested recipient. The row distinguishes that person before selection.

**[106 · Recipient token](https://mobbin.com/screens/c4141359-7704-446c-896b-f58b9ea428a8)**  A short chip replaces the query. The recipient can still be removed before submission.

**[107 · Draft with participant](https://mobbin.com/screens/b57d642b-9be3-49d2-8271-61eb224927d4)**  The creation form shows the candidate and invitation context. Completion would have external effects, so no invitation was attempted.

### Protected content and customization

**[108 · Protected entry](https://mobbin.com/screens/01f45e7a-2178-4ecf-9f80-8a8fc6a56bbf)**  The collection name is visible. Its contents remain hidden behind a separate authentication action.

**[109 · Unlocked content](https://mobbin.com/screens/98ddf7d4-cc93-4f08-a7c9-db886dfcd2b5)**  A grid follows a successful challenge. It supports selection, and visibility remains distinct from the item’s favorite property.

**[110 · Reorder state](https://mobbin.com/screens/7998980c-25d9-418d-b864-b85fba43f52b)**  Rich sections collapse into a list with drag handles. A completion action replaces the ordinary menu.

**[111 · Lifted row](https://mobbin.com/screens/c80f2c2c-be11-40c1-ad7d-b8ddf2485ab0)**  The pinned collection floats above its neighbors as a new position opens in the list.

**[112 · Revised order](https://mobbin.com/screens/346f497b-ea50-4f95-9ffb-1ad3c23a9b70)**  Pinned precedes Memories. Both entries retain their identity while the list is still editable.

**[113 · Customized home](https://mobbin.com/screens/da6831cd-9ede-4672-917d-21970c0693fc)**  The full page reflects the new order. Large pinned images occupy more space and the other shelves follow below.

**[114 · Display choices](https://mobbin.com/screens/6041d205-d80f-4145-9800-909af218d1cd)**  A compact menu presents three densities alongside global expansion, collapse and order controls.

**[115 · Denser cards](https://mobbin.com/screens/5de9dd2c-5edd-46da-a736-399325e795fd)**  More shortcuts fit across the available width. Order and selection should survive the size change.

### Account and recommendations

**[116 · Sync active](https://mobbin.com/screens/428aa147-6046-449d-98bb-02d0eebbb210)**  An account badge, photo count and progress indicator head a preference sheet. Shared activity and viewing controls follow.

**[117 · Sync complete](https://mobbin.com/screens/fc5fdb71-30ed-46f1-873d-9a381d89e87a)**  The progress indicator gives way to a completion status without moving all of the other preference groups.

**[118 · Lower preferences](https://mobbin.com/screens/e7711315-9760-49d4-b702-4e8e419322e5)**  Video, dynamic range, shared library setup and featured content occupy distinct groups. Reset operations appear below.

**[119 · Pause prompt](https://mobbin.com/screens/26306403-2834-46a9-99d0-8538f18adf7e)**  A confirmation states a temporary period. A definite action is needed before an account synchronization change.

**[120 · Paused state](https://mobbin.com/screens/3bfbda66-6833-48c9-a3fb-588540e31827)**  Resume replaces Pause. The pending count indicates that unfinished items have been retained.

**[121 · Reset confirmation](https://mobbin.com/screens/9217e436-03c1-4fc3-9f50-175b9aacfadc)**  Text explains which excluded events or places might become eligible again. The action concerns suggestions, preserving photos themselves.

**[122 · Return to preferences](https://mobbin.com/screens/907306d5-e370-4e68-a16b-5457a4d7aaba)**  The prompt closes and reset controls remain available. A still frame cannot establish which recommendation records actually changed.

### Search and dictation

**[123 · Search entry](https://mobbin.com/screens/c4643301-acfe-438f-8138-3f14a8143d25)**  The floating search button expands into a field and keyboard. Recently viewed media remains available above it.

**[124 · Favorites query](https://mobbin.com/screens/82d1be39-6695-42c0-9e0b-610e47634ee5)**  One result, its thumbnail and a category suggestion appear together. The query can be refined immediately above the keyboard.

**[125 · Committed query](https://mobbin.com/screens/28715a61-977c-4e4b-9d7c-5a50ae170539)**  The keyboard retracts, revealing more space. The text and media segment stay selected.

**[126 · Album results](https://mobbin.com/screens/cacd07c7-5c93-44b5-99eb-04839da29850)**  Selecting Collections replaces the grid with an album and summary. The destination represents a group rather than one image.

**[127 · Dictation](https://mobbin.com/screens/67df3f5f-13cc-42da-b38d-88663c9a3d15)**  A waveform replaces the keyboard while speech is being captured. The recent items remain available in the content area.

**[128 · Caption result](https://mobbin.com/screens/c840e8b6-b9e5-4ee9-84a2-6e3dcb321079)**  A recognized query yields one photograph. Text and album matches suggest two distinct ways to refine the search.
