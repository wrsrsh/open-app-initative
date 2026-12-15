# Verification history

These journals follow the iOS test runs on the AWS Mac. Each recording uses an isolated example profile. The table for each app links to its source and the review ticket in Hug.

## OpenFlighty · Builds and verification

The latest full run passed 41 of 42 tests. Keyboard focus blocked the gate field. A follow-up fix passed portable checks and still needs an iOS retest. Only 17 of 243 views have public comparisons.

[Watch the recordings and download rankings on HUG-300](https://linear.app/taicu/issue/HUG-300) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openflighty)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| flighty-01 | 3/5 | 4/27 | 57.16 | Public images | Unmeasured |
| flighty-02 | 5/5 | 5/36 | 59.10 | Public images | Unmeasured |
| flighty-03 | 5/5 | 5/36 | 58.05 | Public images | Unmeasured |
| flighty-04 | 23/25 | 14/153 | 61.19 | Public images | Unmeasured |
| flighty-05 · retest | 14/16 | 9/80 | 64.69 | Public images | Unmeasured |
| flighty-06 · retest | 1/2 | 0/11 | — | — | — |
| flighty-07 · retest | 3/3 | 4/23 | 63.67 | Public images | Unmeasured |
| flighty-08 | 36/36 | 17/220 | 65.40 | Public images | Unmeasured |
| flighty-09 | 39/40 | 17/234 | 65.64 | Public images | Unmeasured |
| flighty-10 · retest | 2/2 | 1/7 | 55.32 | Public images | Unmeasured |
| flighty-11 · retest | 3/3 | 2/16 | 68.36 | Public images | Unmeasured |
| flighty-12 | 41/42 | 17/243 | 65.83 | Public images | Unmeasured |

### What changed

- **flighty-12** The 17 paired views averaged 65.83. The gate and baggage test stopped when the keyboard obscured the gate field. The 28 issue clips show the preceding build.
- **flighty-11** Three focused tests passed, including the delay history controls. Two of 16 views could be paired with a public reference, averaging 68.36.
- **flighty-10** Both focused checks passed. Seven states show scheduled times, globe selection, the airport weather observation and clearing the selection. One image is paired and scored at 55.32.
- **flighty-09** The weather handoff failed while selecting HND on the globe. The full recording contains 17 public-image pairs averaging 65.64.
- **flighty-08** The run covers the map, saving a flight, different travelers, transfers, weather, calendar imports, reminders and flight history. The globe changes with daylight. All 28 feature excerpts are available. The other 203 captures have no reference score.
- **flighty-07** The three selected cases passed and all 23 screenshots aligned with the recording. Checkpoints 104 to 106 show the example code, hide it again, then open a preview without passenger details. The other paths cover the Pacific map, display choices, delays and aircraft. The four public comparisons averaged 63.67.
- **flighty-06** The correction case reached Seattle, reopened the saved change and confirmed cancellation. The booking case saved the seat and verified it survived cancel, then stopped at the initial VoiceOver state for the concealed confirmation. The eleven frames have no equivalent reference image.
- **flighty-05** Fourteen of 16 checks passed. Eighty frames cover reminder controls, aircraft history, travelers, delay summaries, error states and corrections. Nine frames could be scored. The scheduled gate view was the weakest of these at 51.16. The two interrupted tests involved itinerary correction and booking details.
- **flighty-04** The 25-case run covers the globe, airport activity, alternate itinerary states, Passport, local calendar and CSV exchange. Removing a reminder and editing the cabin failed when the controls were outside the visible area. The saved-flight view scored 47.33, the lowest comparable screen. Aircraft class, seat and tail numbers scored 74.51.
- **flighty-03** All 36 named captures were recorded. The saved account view and flight detail share one source image. The remaining 31 states require closer references.
- **flighty-02** Both paths passed on retry, including the trip through Passport.
- **flighty-01** The airport favorite control and the friends list failed during the first walkthrough.

### Source milestones

- [cce831b](https://github.com/wrsrsh/open-app-initative/commit/cce831b) Bring the focused field into view and advance with the keyboard. An iOS retest remains open.
- [7924d32](https://github.com/wrsrsh/open-app-initative/commit/7924d32) Test airport boards, timetables and relaunch after a gate edit.
- [cfff4e6](https://github.com/wrsrsh/open-app-initative/commit/cfff4e6) Clear stale gate details after a disruption.
- [101d827](https://github.com/wrsrsh/open-app-initative/commit/101d827) Preserve newer reports when editing a gate assignment.
- [b076fb9](https://github.com/wrsrsh/open-app-initative/commit/b076fb9) Validate a terminal, gate or baggage edit against the saved flight.
- [ada2707](https://github.com/wrsrsh/open-app-initative/commit/ada2707) Test arrival history filtering, counts and timeline selection.
- [7b79e18](https://github.com/wrsrsh/open-app-initative/commit/7b79e18) Open a saved record from its delay chart.
- [447ff4d](https://github.com/wrsrsh/open-app-initative/commit/447ff4d) Group recent arrival records by flight, destination or saved history.
- [fb5ab8a](https://github.com/wrsrsh/open-app-initative/commit/fb5ab8a) Keep the selected airport and the weather control in view across camera changes.
- [777e0ce](https://github.com/wrsrsh/open-app-initative/commit/777e0ce) Fade the day and night lighting and keep the flight pins accessible as the globe moves.
- [fb092d8](https://github.com/wrsrsh/open-app-initative/commit/fb092d8) Position route labels clear of the map controls during a tilt.
- [4666ccf](https://github.com/wrsrsh/open-app-initative/commit/4666ccf) Show a compact countdown and add spoken labels to the live itinerary.
- [49c2654](https://github.com/wrsrsh/open-app-initative/commit/49c2654) Compute each stage of the day with local flight times and connections.
- [f79d7a9](https://github.com/wrsrsh/open-app-initative/commit/f79d7a9) Open a single-flight sharing preview from the departure map. Revealed booking codes stay private.
- [42233d1](https://github.com/wrsrsh/open-app-initative/commit/42233d1) Label cancelled and diverted flights and keep the original schedule in a snapshot.
- [36b7c00](https://github.com/wrsrsh/open-app-initative/commit/36b7c00) Switch between the entire route and terminal views as local clocks and flight states change.
- [ddf4429](https://github.com/wrsrsh/open-app-initative/commit/ddf4429) Frame the original destination after a diversion and select either terminal independently.
- [e21a97f](https://github.com/wrsrsh/open-app-initative/commit/e21a97f) Test December flight counts and return to the all-time view.
- [bbe70b2](https://github.com/wrsrsh/open-app-initative/commit/bbe70b2) Show aircraft details by time period and rank types by frequency, duration or distance.
- [efa1cd6](https://github.com/wrsrsh/open-app-initative/commit/efa1cd6) Calculate the shortest and longest flight and remove private details from shared aircraft summaries.
- [02723f5](https://github.com/wrsrsh/open-app-initative/commit/02723f5) Exercise gate changes, displayed times and scrolling below the action row.
- [292bb70](https://github.com/wrsrsh/open-app-initative/commit/292bb70) Keep flight controls on one row when a flight is scheduled or has landed.
- [360cfa2](https://github.com/wrsrsh/open-app-initative/commit/360cfa2) Show a gate countdown and a local date in each time zone, including the spring daylight saving change.
- [a3eb8d0](https://github.com/wrsrsh/open-app-initative/commit/a3eb8d0) Expose the visibility control separately and remove the code from the hidden accessibility tree. Present Passport full screen.
- [81629ac](https://github.com/wrsrsh/open-app-initative/commit/81629ac) Use UTC to place daylight and night lights on the flight globe.
- [f0c203f](https://github.com/wrsrsh/open-app-initative/commit/f0c203f) Choose terrain, satellite or globe based on the flight. Preserve an explicit map preference.
- [b5f7ec9](https://github.com/wrsrsh/open-app-initative/commit/b5f7ec9) Conceal confirmation details on background and at the start of sharing.
- [cdad5fe](https://github.com/wrsrsh/open-app-initative/commit/cdad5fe) Find an airport by code or name outside the initial suggestions.
- [aea9e86](https://github.com/wrsrsh/open-app-initative/commit/aea9e86) Assert both column positions and the filtered monthly count.
- [91e81eb](https://github.com/wrsrsh/open-app-initative/commit/91e81eb) Distinguish airframes, class, seat and tail registration in aircraft reports.
- [17f1142](https://github.com/wrsrsh/open-app-initative/commit/17f1142) Update stop markers and phase-specific arrival details.
- [7446e34](https://github.com/wrsrsh/open-app-initative/commit/7446e34) Reserve both columns of the Passport report and stack them for larger text.
- [17229f9](https://github.com/wrsrsh/open-app-initative/commit/17229f9) Declare the expanded 220-state test plan, 17 phone-format comparison pairs and 16 contextual examples.
- [80011b0](https://github.com/wrsrsh/open-app-initative/commit/80011b0) Move reminder actions above the list and check that the cabin editor is reachable.
- [e7998f2](https://github.com/wrsrsh/open-app-initative/commit/e7998f2) Preserve a damaged archive and recover valid flights separately.
- [a0930c6](https://github.com/wrsrsh/open-app-initative/commit/a0930c6) Cover traveler changes and retiring a friend after arrival.
- [8b768c5](https://github.com/wrsrsh/open-app-initative/commit/8b768c5) Remove a personal departure reminder if a flight is assigned to a friend.
- [600b44c](https://github.com/wrsrsh/open-app-initative/commit/600b44c) Exercise swapping departure and arrival airports and saving the same route on another day.
- [936723c](https://github.com/wrsrsh/open-app-initative/commit/936723c) Filter by departure date, route and airline.
- [34b3e5f](https://github.com/wrsrsh/open-app-initative/commit/34b3e5f) Distinguish repeated departures and traveler identities in local airport time.
- [521740f](https://github.com/wrsrsh/open-app-initative/commit/521740f) Map 159 planned states to 28 feature tickets. The 20 publisher pairings require a new run.
- [4e0cce1](https://github.com/wrsrsh/open-app-initative/commit/4e0cce1) Show departure and arrival times, clock changes and trip progress.
- [4158ca3](https://github.com/wrsrsh/open-app-initative/commit/4158ca3) Review annual and monthly reports for aircraft, delays and early arrivals.
- [00dc52c](https://github.com/wrsrsh/open-app-initative/commit/00dc52c) Switch between a globe and the local airport map without changing the selected itinerary.
- [3e7c4d9](https://github.com/wrsrsh/open-app-initative/commit/3e7c4d9) Plan 117 screenshots over 28 feature tickets, including airport observations and favorite restoration.
- [d14ab97](https://github.com/wrsrsh/open-app-initative/commit/d14ab97) Separate early and late arrivals and group Passport trends by airport-local date.
- [bfcffad](https://github.com/wrsrsh/open-app-initative/commit/bfcffad) Preview a redacted CSV and reopen it before transferring a flight history.
- [cd238e8](https://github.com/wrsrsh/open-app-initative/commit/cd238e8) Review a calendar proposal and reject duplicate flight entries.
- [4ff2fef](https://github.com/wrsrsh/open-app-initative/commit/4ff2fef) Link video intervals to specific actions. The remaining seven topics are offline recovery, departure planning, itinerary sharing, system surfaces, empty Passport, calendar import and CSV import. A clip demonstrates the recorded steps only.
- [ae373c0](https://github.com/wrsrsh/open-app-initative/commit/ae373c0) Implemented search, itinerary details, the travel map, imports, accounts for example travelers and Passport.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenPhotos · Builds and verification

The full run passed 47 of 48 tests. It covered 128 reference screens and 52 complete sequences. Both slideshow checks passed in a focused retry.

[Watch the recordings and download rankings on HUG-176](https://linear.app/taicu/issue/HUG-176) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openphotos)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| photos-01 · retest | 0/1 | 27/27 | 74.32 | 0/128 | 0/52 |
| photos-02 | 7/10 | 70/70 | 62.67 | 38/128 | 9/52 |
| photos-03 | 10/10 | 72/72 | 62.76 | 39/128 | 10/52 |
| photos-04 | 22/29 | 153/156 | 70.63 | 103/128 | 38/52 |
| photos-05 | 26/29 | 188/191 | 72.57 | 124/128 | 46/52 |
| photos-06 | 27/29 | 194/196 | 72.72 | 127/128 | 50/52 |
| photos-07 | 31/36 | 197/231 | 73.46 | 127/128 | 51/52 |
| photos-08 · retest | 0/1 | 0/3 | — | — | — |
| photos-09 · retest | 1/3 | 0/21 | — | — | — |
| photos-10 · retest | 1/1 | 0/6 | — | — | — |
| photos-11 · retest | 1/3 | 0/24 | — | — | — |
| photos-12 · retest | 2/2 | 0/17 | — | — | — |
| photos-13 | 36/36 | 196/258 | 74.06 | 126/128 | 51/52 |
| photos-14 · retest | 1/1 | 11/12 | 47.82 | 11/128 | 6/52 |
| photos-15 · retest | 1/4 | 0/0 | — | — | — |
| photos-16 · retest | 3/5 | 11/11 | 63.15 | 11/128 | 6/52 |
| photos-17 | 41/45 | 181/241 | 75.11 | 114/128 | 44/52 |
| photos-18 · retest | 7/7 | 45/53 | 71.66 | 43/128 | 20/52 |
| photos-19 · retest | 11/11 | 74/90 | 68.40 | 61/128 | 21/52 |
| photos-20 · retest | 2/2 | 10/10 | 57.27 | 10/128 | 4/52 |
| photos-21 | 46/47 | 196/262 | 73.94 | 125/128 | 50/52 |
| photos-22 · retest | 2/2 | 10/10 | 68.41 | 10/128 | 5/52 |
| photos-23 | 47/48 | 200/268 | 73.73 | 128/128 | 52/52 |
| photos-24 · retest | 2/2 | 0/0 | — | — | — |

### What changed

- **photos-24** Both focused movie checks passed after the menu timing change. This recording contains no still captures and has no visual score.
- **photos-23** The 268 captures included 200 paired views averaging 73.73. Of these, 34 used Apple Photos on the test device and 166 used the reference archive. One state was recovered from the recording. The silent movie check observed the expected menu count only once before its deadline. Apple Photos runtime 72.36 over 34 · Mobbin 74.01 over 166.
- **photos-22** The color panel accepted a channel change. The updated ink and the full sort and zoom sequence were recorded. Both tests passed with ten paired images across five flows.
- **photos-21** The recording aligned with all 262 screenshots. There were 196 reference comparisons, including native screens, with a mean of 73.94. The pencil color test failed. The sort menu was recorded outside the zoom test. The next build changes both interactions. Apple Photos runtime 72.38 over 34 · Mobbin 74.27 over 162.
- **photos-20** The grid and removal tests passed. Tapping Library reveals the first row beneath the title. After a selection and confirmation the remaining items survive a restart. Ten comparisons average 57.27. The workshop portrait, graphics and prints are independent examples.
- **photos-19** Of 90 named states, 68 compared with Mobbin averaged 68.89 and six compared with the Apple runtime averaged 62.77. The remaining 16 are included for review. One comparison uses a frame from the recording. Apple Photos runtime 62.77 over 6 · Mobbin 68.89 over 68.
- **photos-18** All seven selected tests passed. Copying edits, switching appearance, checking red eye, adding markup and working with signatures recovered the 14 missing references and eight ordered flows. The recording contains 53 screenshots, including 45 comparable frames.
- **photos-17** The full run recorded 241 frames. It matched 114 archive screens and 44 complete journeys. Two Copy Edits cases and two signature cases stopped early. Library removal and the initial image grid showed the largest differences. Apple Photos runtime 80.04 over 34 · Mobbin 73.97 over 147.
- **photos-16** The memory player, audio timing and reopening an edited memory passed. The two export assertions failed on the thousands separator. All 11 screenshots aligned with the recording.
- **photos-15** Red-eye correction passed. Two movie checks stopped at the selected slide and the silent check stopped at Share. This focused diagnostic has video and no named screenshots.
- **photos-14** The Loop menu was visible in both states on screens 071 and 072. This run records the slideshow only. The light and dark surfaces and selected looks still differ appreciably from the reference.
- **photos-13** The library, calendar, privacy, trim and export tests passed together. The review keeps the two mistimed menu frames visible while excluding them from the ranking. Compare HUG-176 with the shorter HUG-169 recording for the corrected interaction. Apple Photos runtime 80.22 over 34 · Mobbin 72.76 over 162.
- **photos-12** Both remaining checks passed. The automatic cover survived relaunch. A hidden movie and its extracted frame remained private after backgrounding and reopening the app. See HUG-155 and HUG-172 for the recordings.
- **photos-11** Frame extraction, preview, saving, reopening and reverting the edit passed. February appeared at the right location. Reset still needed the picker and the sample frame had lost its provenance.
- **photos-10** The audible trim passed through relaunch. Both exported streams ran for 7.2 seconds. The decoded audio matched the selected interval at 0 ms offset and all 36 sampled video frames matched. The edited clip, soundtrack and check results are on HUG-168.
- **photos-09** Filmstrip scrubbing, zooming, panning and restoring the grid passed. The month was outside the viewport and relaunch lost the sample album prompt.
- **photos-08** Exact entry selected 2.4 to 9.6 seconds. Video playback was visible but the test read the controls behind the editor. The export step did not run.
- **photos-07** The 231 captures include a verified mid-drag reorder. The initial rankings counted screen 072 after its menu had closed. The reviewed files exclude that image from scoring and keep it visible with an explanation. The calendar, hidden frame, filmstrip and two trim tests needed another pass. Apple Photos runtime 78.14 over 34 · Mobbin 72.48 over 163.
- **photos-06** Verified 195 screenshots and a frame of the Pinned shelf being dragged above Memories. The compact layout, shared album draft, subject extraction, voice example and an interrupted copy of 36 sample files all passed. Two Search screenshots have no trustworthy recording timestamp. Their stills remain available without video links. Both motion intervals were measured. The missing reference screen is 096, the pin-removal action. Apple Photos runtime 78.33 over 33 · Mobbin 71.57 over 161.
- **photos-05** Verified 190 screenshots and a frame from the recorded reorder gesture. The album picker was still covering the viewer in one screenshot. The capture remains in the report with a reason for leaving it unscored. The shared album, subject, deletion and markup tests passed. Apple Photos runtime 78.35 over 33 · Mobbin 71.35 over 155.
- **photos-04** The run includes 156 screenshots. The 25 Apple runtime pairs averaged 78.92 and 128 Mobbin pairs averaged 69.01. Three tests could not reach Add to Album. The other failures involved deleting after an edit, switching layout, finishing markup and finding a new pin. Apple Photos runtime 78.92 over 25 · Mobbin 69.01 over 128.
- **photos-03** All ten methods passed, including recovery, edit reversal and saved metadata. The two sources have different content and should be evaluated independently. Apple Photos runtime 78.36 over 33 · Mobbin 49.56 over 39.
- **photos-02** Timeline scrolling and restoring a sample after a privacy or deletion transition required further work. Apple Photos runtime 79.65 over 32 · Mobbin 48.37 over 38.
- **photos-01** The first library walkthrough stopped after the first 27 captures. These comparisons use the Apple runtime.

### Source milestones

- [872b8c6](https://github.com/wrsrsh/open-app-initative/commit/872b8c6) Allow two consistent observations of the slideshow menu on a slow device.
- [b0ac9c6](https://github.com/wrsrsh/open-app-initative/commit/b0ac9c6) Restore access to a library whose remaining items are all hidden screenshots.
- [0c35b19](https://github.com/wrsrsh/open-app-initative/commit/0c35b19) Record the sort menu in the same sequence as the zoom controls.
- [f075faf](https://github.com/wrsrsh/open-app-initative/commit/f075faf) Change a channel and read the new ink before making a stroke.
- [96f94de](https://github.com/wrsrsh/open-app-initative/commit/96f94de) Open the native color panel from the full ink swatch.
- [9c10272](https://github.com/wrsrsh/open-app-initative/commit/9c10272) Associate the zoom and removal sequences with their own grid and selection issues.
- [9e07feb](https://github.com/wrsrsh/open-app-initative/commit/9e07feb) Exercise linked edits and exported proofs after removal. Studio examples use original graphics and a licensed portrait, with no archival screenshots inside the app.
- [4bff387](https://github.com/wrsrsh/open-app-initative/commit/4bff387) Tap the Library heading to expose the first row. Keep it in view while selecting or deleting items and announce the selection count.
- [5a99ae0](https://github.com/wrsrsh/open-app-initative/commit/5a99ae0) Fit grid badges to the edited image and remember the chosen layout.
- [c7110d0](https://github.com/wrsrsh/open-app-initative/commit/c7110d0) Check 19,440 pan and pinch combinations around the selected crop point.
- [9162c17](https://github.com/wrsrsh/open-app-initative/commit/9162c17) Compare the native Core Image crop output pixel by pixel with a 120-pixel test pattern.
- [5ba96b2](https://github.com/wrsrsh/open-app-initative/commit/5ba96b2) Reproduce the library and memory model tests from a clean temporary build.
- [cead693](https://github.com/wrsrsh/open-app-initative/commit/cead693) Reserve space for the memory mix indicator without changing movie framing.
- [3d7168c](https://github.com/wrsrsh/open-app-initative/commit/3d7168c) Keep the active month visible and retain manual browsing when switching periods.
- [3e0f5d9](https://github.com/wrsrsh/open-app-initative/commit/3e0f5d9) Check 11,700 month positions and 34,880 zoom targets on the portable geometry model.
- [badf9c5](https://github.com/wrsrsh/open-app-initative/commit/badf9c5) Use a wider range of local example photos when testing grid layouts, memory playback and selection.
- [2844bc9](https://github.com/wrsrsh/open-app-initative/commit/2844bc9) Exercise cropping, sharing, relaunch and wallpaper visibility rules.
- [caa54c9](https://github.com/wrsrsh/open-app-initative/commit/caa54c9) Save a framed wallpaper copy without transferring the original location.
- [97c2cbc](https://github.com/wrsrsh/open-app-initative/commit/97c2cbc) Check the trailing signature switch and its value before saving the drawing.
- [653b74f](https://github.com/wrsrsh/open-app-initative/commit/653b74f) Keep the same memory grade in playback, a saved image and an exported video.
- [d6bef23](https://github.com/wrsrsh/open-app-initative/commit/d6bef23) Verify grid zoom and month selection, and reach the trailing edit switches.
- [253f16b](https://github.com/wrsrsh/open-app-initative/commit/253f16b) Anchor the selected grid cell during a density change.
- [99def52](https://github.com/wrsrsh/open-app-initative/commit/99def52) Use identical, ungrouped pixel dimensions in the movie report and the photo viewer.
- [ab7eb5d](https://github.com/wrsrsh/open-app-initative/commit/ab7eb5d) Preserve slide identity after reordering and make the slideshow controls independently addressable.
- [120ad5e](https://github.com/wrsrsh/open-app-initative/commit/120ad5e) Render rotated clips, stills, source audio and a repeating soundtrack into an MP4 file.
- [959e240](https://github.com/wrsrsh/open-app-initative/commit/959e240) Import local audio tracks for a memory.
- [7be1741](https://github.com/wrsrsh/open-app-initative/commit/7be1741) Verify a generated flash reflection can be repaired without altering the surrounding image.
- [96384f3](https://github.com/wrsrsh/open-app-initative/commit/96384f3) Rehearse a real deletion in a second isolated photo collection with original examples.
- [6dcd214](https://github.com/wrsrsh/open-app-initative/commit/6dcd214) Choose individual edit components to paste and preserve the ratio after switching orientation.
- [64b4693](https://github.com/wrsrsh/open-app-initative/commit/64b4693) Use on-device analysis to level the horizon and center the edited photo.
- [301bb79](https://github.com/wrsrsh/open-app-initative/commit/301bb79) Preserve slide order and the current photo when changing a memory or its look.
- [a9b62f2](https://github.com/wrsrsh/open-app-initative/commit/a9b62f2) Keep the wrong menu states out of the screen count and retain their original screenshots.
- [80d38ac](https://github.com/wrsrsh/open-app-initative/commit/80d38ac) Show twelve looks with warm, cool and neutral fades. Preserve saved mixes and exercise cancellation before applying a new look.
- [4229d94](https://github.com/wrsrsh/open-app-initative/commit/4229d94) Pin the screen 072 correction to the reviewed file hash. The unmodified recording remains available.
- [b87b428](https://github.com/wrsrsh/open-app-initative/commit/b87b428) Record the source of frames in the simulator’s isolated sample library. Imported items never qualify for the sample confirmation.
- [7a611ae](https://github.com/wrsrsh/open-app-initative/commit/7a611ae) Open the cover picker before restoring the default photo and check the result after a fresh launch.
- [f92b5d1](https://github.com/wrsrsh/open-app-initative/commit/f92b5d1) Use a proportional initial calendar position and refine the month after layout. A month now remains in the viewport when opening its year.
- [b7fac43](https://github.com/wrsrsh/open-app-initative/commit/b7fac43) Give filmstrip drag recognition priority over a thumbnail tap. Check consecutive short drags in both directions.
- [975352d](https://github.com/wrsrsh/open-app-initative/commit/975352d) Verify exact time entry, the exported selection and restoring the full movie.
- [5050742](https://github.com/wrsrsh/open-app-initative/commit/5050742) New slideshows begin with Loop off. The test checks both values and opens the Loop menu again before capturing the change.
- [2247839](https://github.com/wrsrsh/open-app-initative/commit/2247839) Compare decoded video frames and audio against the corresponding time interval in the original. A negative control with the same length but an earlier start failed as intended.
- [2026915](https://github.com/wrsrsh/open-app-initative/commit/2026915) Give the editor separate playback identifiers. Verify that the visible speaker control actually changes state.
- [5d83976](https://github.com/wrsrsh/open-app-initative/commit/5d83976) Allow numeric start and end times. Wait for a seek to finish before previewing, and keep the original file when an exported duration differs.
- [46296df](https://github.com/wrsrsh/open-app-initative/commit/46296df) Validate exact source times and export duration with frame and audio packet tolerances. Pure Swift checks passed for 7,688 boundary combinations.
- [f9f41d7](https://github.com/wrsrsh/open-app-initative/commit/f9f41d7) Check individual movie and frame IDs and reopen the album after relaunch. The original test found three accessibility matches when it expected one movie.
- [5699792](https://github.com/wrsrsh/open-app-initative/commit/5699792) Use a separate starting position for year and month grids to retain the chosen cover. The seventh run predates this change.
- [f18e0d7](https://github.com/wrsrsh/open-app-initative/commit/f18e0d7) Carry a visible date between the day grid and Months or Years, choose covers and verify that hidden or filtered items cannot supply a cover. The AWS type checks passed. A simulator run is pending.
- [1768aba](https://github.com/wrsrsh/open-app-initative/commit/1768aba) Preview combinations of music and looks on swipeable cards. Listen, adjust the look, reset and either apply the combination or discard the draft.
- [8f06c27](https://github.com/wrsrsh/open-app-initative/commit/8f06c27) Play slides full screen with a thumbnail strip, centered transport and a grid for adding, reordering and removing items. Cancel preserves the previous sequence.
- [f0c90d4](https://github.com/wrsrsh/open-app-initative/commit/f0c90d4) Keep the entire starting set in Show Selected while editing its checkmarks. The single-photo review brings all 34 native reference screens into the test plan.
- [e033ceb](https://github.com/wrsrsh/open-app-initative/commit/e033ceb) Label example trip locations and test saved categories, trip membership and resetting featured suggestions. Use action-specific recordings for the five review issues.
- [d99381d](https://github.com/wrsrsh/open-app-initative/commit/d99381d) Offer optional on-device category suggestions in Info. A person can correct a suggestion or remove it. Saved corrections override future suggestions and the original image is unchanged.
- [cf4de52](https://github.com/wrsrsh/open-app-initative/commit/cf4de52) Test both viewer neighbors, filmstrip scrubbing, pan and zoom. Verify caption, star rating, keywords and VoiceOver description separately and after a restart.
- [eaabd07](https://github.com/wrsrsh/open-app-initative/commit/eaabd07) Add pin destinations for Albums, Trips, Memories and Media Types. Correct the tap for the native removal control and check pin persistence after restarting.
- [9e317b4](https://github.com/wrsrsh/open-app-initative/commit/9e317b4) Check frame extraction, background pausing, trimmed playback, reopening and reverting an edit with silent and audible examples. A hardware route change still requires a device test.
- [6ece601](https://github.com/wrsrsh/open-app-initative/commit/6ece601) Show thumbnails from the source movie and draggable trim handles. Preserve the source range across edits and check exported video and audio tracks before replacing an earlier file.
- [9793958](https://github.com/wrsrsh/open-app-initative/commit/9793958) Constrain playback, seeking and replay to an editable segment. Tested 7,688 combinations of start and end points.
- [d33d0da](https://github.com/wrsrsh/open-app-initative/commit/d33d0da) Give album rows a full-width hit area and mark existing membership. Repeated adds preserve one copy. The chooser stays open after a failed write. The new code passes Xcode type checks and awaits a simulator retest.
- [2fdd9ec](https://github.com/wrsrsh/open-app-initative/commit/2fdd9ec) Add a separate 12-second time-lapse with original music to the debug sample catalog for audio and trimming checks. HUG-168 includes the input clip.
- [21da17c](https://github.com/wrsrsh/open-app-initative/commit/21da17c) Keep frames saved from hidden videos in Hidden. Check for deletion or a failed write before confirming the save. The new privacy test uses only bundled examples and checks the library again after relaunch.
- [85b2192](https://github.com/wrsrsh/open-app-initative/commit/85b2192) Capture the initial picture before hiding and the empty form before creating a shared collection in one continuous journey.
- [1e06f10](https://github.com/wrsrsh/open-app-initative/commit/1e06f10) Bind each review exclusion to a run, a specific image hash and its intended reference. Display the reason in the report and preserve the original image.
- [a7bf6d5](https://github.com/wrsrsh/open-app-initative/commit/a7bf6d5) Scroll to new pins, wait for the album sheet to close and use the iOS label for the compact grid option.
- [2367b68](https://github.com/wrsrsh/open-app-initative/commit/2367b68) Revised the album menu, layout selector and accessibility of pins. Added waits for dismissals and confirmation controls.
- [6055e89](https://github.com/wrsrsh/open-app-initative/commit/6055e89) Implemented library, viewer, editing and import journeys. Added repeatable portrait fixtures and a separate set of UI tests.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenAppleBooks · Builds and verification

All 59 phone tests passed. The recording covers all 273 archive images and all 82 ordered flows. The 372 comparisons averaged 69.89. Reference coverage measures which states are present, separately from visual similarity.

[Watch the recordings and download rankings on HUG-205](https://linear.app/taicu/issue/HUG-205) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openapplebooks)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| books-01 · retest | 1/1 | 33/33 | 73.00 | 33/273 | 1/82 |
| books-02 | 1/2 | 112/112 | 71.59 | 112/273 | 9/82 |
| books-03 | 1/2 | 114/114 | 71.75 | 114/273 | 9/82 |
| books-04 | 22/25 | 145/146 | 71.67 | 135/273 | 19/82 |
| books-05 | 38/45 | 254/261 | 68.73 | 194/273 | 45/82 |
| books-06 · retest | 7/7 | 44/44 | 64.69 | 43/273 | 10/82 |
| books-07 | 45/45 | 280/287 | 67.86 | 216/273 | 53/82 |
| books-08 | 55/57 | 360/367 | 69.10 | 262/273 | 79/82 |
| books-09 · retest | 3/3 | 30/30 | 75.95 | 28/273 | 5/82 |
| books-10 | 56/57 | 361/368 | 69.68 | 263/273 | 80/82 |
| books-11 · retest | 0/1 | 0/0 | — | — | — |
| books-12 · retest | 0/1 | 0/0 | — | — | — |
| books-13 · retest | 1/1 | 19/19 | 77.17 | 18/273 | 3/82 |
| books-14 · retest | 4/4 | 24/26 | 58.63 | 23/273 | 5/82 |
| books-15 | 59/59 | 372/389 | 69.89 | 273/273 | 82/82 |

### What changed

- **books-15** All 389 screenshots were aligned with the recording. The suite includes edition-specific jackets, the audio import after removing its original file, local reader switching and reading controls. All 28 feature issues have recorded excerpts.
- **books-14** All four store, category and chart tests passed. The recording includes 26 states. The 24 comparisons cover 23 distinct images and five complete ordered flows, averaging 58.63. This is a focused store check.
- **books-13** The focused theme test passed with 19 captures and 18 comparisons averaging 77.17. It changed line and word spacing, adjusted margins and justification, then verified the resulting chapter.
- **books-12** This retest and the one before it ran without the example EPUB files. Restoring all bundled files fixed the empty shelves. No reference comparison was possible.
- **books-11** On another simulator the Book Store tap left Home selected before the sample opened. The test stopped at the missing Pride and Prejudice feature. The recording is diagnostic only. It produced no named captures or comparison score.
- **books-10** The 368 screenshots include 361 pairings, with a mean of 69.68. After the first line spacing adjustment, the second drag left the preview at 1.27. The sequence stopped before word spacing, margins and reset. All 28 feature tickets have clips, including partial progress in the theme editor.
- **books-09** All three retests passed. Changing chapters, searching, editing text, customizing layout and resetting the theme each completed in order. The 30 captures include all 11 screens missing from the previous run.
- **books-08** 55 of 57 tests passed. Search stopped at the highlighted result and the margin slider stayed at zero. The 367 captures covered 262 distinct reference states. Each of the 28 feature issues has its own video excerpt.
- **books-07** All 45 tests passed with 287 captures. The recording covers 216 distinct reference screens and 53 complete ordered flows. All 28 feature tickets have separate reviewed clips.
- **books-06** The seven interrupted journeys all passed when run together. This recording covers only those tests.
- **books-05** Seven tests stopped early in the audiobook categories, reading guide, nested genres, reading club, Continue management, search history and local reader switcher.
- **books-04** 22 of 25 tests passed. 146 screenshots include the unpaired widget privacy control. The Home carousel was offscreen, the hidden library progress control lacked a reachable identifier and autocorrection changed a collection name. Recheck all three on the next build.
- **books-03** The library step passed. A custom timer control was outside the visible area, leaving the final steps unverified.
- **books-02** The supplementary test failed while verifying the Added label after a library action.
- **books-01** Captured the baseline reading and listening route.

### Source milestones

- [c2beaa2](https://github.com/wrsrsh/open-app-initative/commit/c2beaa2) Check edition jackets and reopen an imported track after removing the source file.
- [29246c9](https://github.com/wrsrsh/open-app-initative/commit/29246c9) Enlarge reader touch targets while preserving the size of their icons.
- [b52f210](https://github.com/wrsrsh/open-app-initative/commit/b52f210) Keep the book’s own jacket when switching formats and distinguish imported audiobooks.
- [5274558](https://github.com/wrsrsh/open-app-initative/commit/5274558) Explain the import and reader navigation checks.
- [33323fe](https://github.com/wrsrsh/open-app-initative/commit/33323fe) Illustrate the first four spoken poems with original scenes for the listening grid.
- [97adf54](https://github.com/wrsrsh/open-app-initative/commit/97adf54) Show the unread fiction shelf and keep the selected chart section readable under navigation.
- [2d81dac](https://github.com/wrsrsh/open-app-initative/commit/2d81dac) Build the remote project from a manifest of committed files and check each file digest. The manifest includes all 15 bundled EPUBs.
- [3076dd2](https://github.com/wrsrsh/open-app-initative/commit/3076dd2) Check the selected tab after a cold launch and retry only if Home is still selected.
- [ed438b1](https://github.com/wrsrsh/open-app-initative/commit/ed438b1) Move the second drag farther along the line spacing control and verify the new value after relaunch.
- [47056e5](https://github.com/wrsrsh/open-app-initative/commit/47056e5) Add two reading guides and verify returning to Staff Picks after getting a novel.
- [f74c86b](https://github.com/wrsrsh/open-app-initative/commit/f74c86b) Fit portrait and botanical details across classic and audio covers.
- [7e53746](https://github.com/wrsrsh/open-app-initative/commit/7e53746) Give the classic edition an original Alpine landscape.
- [845c677](https://github.com/wrsrsh/open-app-initative/commit/845c677) Place the reading goal below bestsellers in an empty library.
- [dea1309](https://github.com/wrsrsh/open-app-initative/commit/dea1309) Open an author or a related edition directly from a chart shelf.
- [03a843a](https://github.com/wrsrsh/open-app-initative/commit/03a843a) Resolve the controls in the theme sheet against the reader appearance.
- [f122779](https://github.com/wrsrsh/open-app-initative/commit/f122779) Size print and audiobook jackets independently.
- [97c2fbd](https://github.com/wrsrsh/open-app-initative/commit/97c2fbd) Identify the editions and authors in monthly and genre shelves.
- [8e762d2](https://github.com/wrsrsh/open-app-initative/commit/8e762d2) Put the camera permission choice on the scanner and cancel pending requests when leaving.
- [d5d2f37](https://github.com/wrsrsh/open-app-initative/commit/d5d2f37) Check an actual change in the margin setting and reopen the book to verify it.
- [c1efb3c](https://github.com/wrsrsh/open-app-initative/commit/c1efb3c) Map the remaining collection and reading list steps to the 273 reference images across 82 flows.
- [726c6db](https://github.com/wrsrsh/open-app-initative/commit/726c6db) Exercise series grouping, local storage and bulk library actions.
- [644581f](https://github.com/wrsrsh/open-app-initative/commit/644581f) Use the reader’s typography and layout in the chapter rail.
- [3524b3f](https://github.com/wrsrsh/open-app-initative/commit/3524b3f) Add full and compact rankings for free titles. Swift checks cover rating ties, personal history, genre combinations, duplicate IDs, hidden titles and private imports.
- [9f863f2](https://github.com/wrsrsh/open-app-initative/commit/9f863f2) Publish the capture index separately so the complete flow list remains accessible on Linear.
- [1418d4f](https://github.com/wrsrsh/open-app-initative/commit/1418d4f) Exercise nested genre lists, retained navigation and audiobook playback.
- [41f538e](https://github.com/wrsrsh/open-app-initative/commit/41f538e) Connect the store and audiobook sections to genre shelves, editorial grids and playable editions.
- [6deccdf](https://github.com/wrsrsh/open-app-initative/commit/6deccdf) Store prepared text separately from progress and imports. A reader can clear it without deleting notes or bookmarks.
- [5c5fd17](https://github.com/wrsrsh/open-app-initative/commit/5c5fd17) Use a common finished-book setup to verify four separate paths through Continue, Store, Hide and Restore.
- [41cec6c](https://github.com/wrsrsh/open-app-initative/commit/41cec6c) Prepare free local EPUB editions with confirmation, measured chapter progress, cancellation and restoration.
- [b910a52](https://github.com/wrsrsh/open-app-initative/commit/b910a52) Verify replaceable reading indexes with a 61-chapter fixture including Unicode, corrupt data and isolation checks.
- [4220457](https://github.com/wrsrsh/open-app-initative/commit/4220457) Add eight complete LibriVox poetry recordings and original SwiftUI covers. Verified the 14 audio files and 15 EPUBs against the resource manifest on obl.
- [88f0cf9](https://github.com/wrsrsh/open-app-initative/commit/88f0cf9) Exercise rating history, nickname persistence and permanent removal through relaunch.
- [b8f5ad4](https://github.com/wrsrsh/open-app-initative/commit/b8f5ad4) Support an optional private review nickname. Public nickname availability is outside the local profile.
- [bd1d6fb](https://github.com/wrsrsh/open-app-initative/commit/bd1d6fb) Keep the series action and edition title visible while scrolling. Check that the library filter and title sort change the rows.
- [70210d5](https://github.com/wrsrsh/open-app-initative/commit/70210d5) Check the bestseller route, publisher sheet and companion acquisition. The app, tests and widget passed Xcode type checks at this revision.
- [32a984f](https://github.com/wrsrsh/open-app-initative/commit/32a984f) Add a listening note, related titles, system requirements, offline availability and publisher credits.
- [ceeae59](https://github.com/wrsrsh/open-app-initative/commit/ceeae59) Offer the linked audiobook or book on an edition page. Acquiring the other format keeps the original selection intact.
- [bc3cfe8](https://github.com/wrsrsh/open-app-initative/commit/bc3cfe8) Use the hidden library, Home, Store sections and widget privacy steps for their own issue clips.
- [afa6411](https://github.com/wrsrsh/open-app-initative/commit/afa6411) Disable collection name autocorrection and check that the editor preserves the exact name before saving.
- [098a882](https://github.com/wrsrsh/open-app-initative/commit/098a882) Expose opening progress on the button itself and scroll to an offscreen carousel card before testing whether it is tappable. The fourth run predates these fixes.
- [4bd50e1](https://github.com/wrsrsh/open-app-initative/commit/4bd50e1) The monthly feature leads to staff selections, first-novel guides and the reading circle. The planned coverage now includes 161 distinct screens and 24 complete paths.
- [1adf087](https://github.com/wrsrsh/open-app-initative/commit/1adf087) Use visible controls immediately, wait for transitions and scroll toward offscreen buttons. The fourth AWS run used this revision.
- [f174671](https://github.com/wrsrsh/open-app-initative/commit/f174671) Added an optional WidgetKit extension and three in-app previews. The summary excludes hidden and imported titles, guest activity, notes and account data.
- [fa3b465](https://github.com/wrsrsh/open-app-initative/commit/fa3b465) Checked date rollover and validated widget links against the shared catalog list on obl.
- [50f10c9](https://github.com/wrsrsh/open-app-initative/commit/50f10c9) Connected the Home shelves to free editions, category pages and the reading summary.
- [00fed02](https://github.com/wrsrsh/open-app-initative/commit/00fed02) Added a time-based goal test and preserved historical daily targets when changing today’s goal.
- [1766004](https://github.com/wrsrsh/open-app-initative/commit/1766004) Validated all 273 private references, 347 ordered frame placements, 22 bundled resources and 162 named candidate captures. Each attachment maps back to its test method.
- [037f8eb](https://github.com/wrsrsh/open-app-initative/commit/037f8eb) New libraries begin empty. Readers can browse two categories or add a starter set. The test checks notification choices without changing the system’s permission and verifies the starter books after relaunch.
- [59dcb9b](https://github.com/wrsrsh/open-app-initative/commit/59dcb9b) Added shareable reading cards for free catalog editions. The simulator uses an example card. Camera scanning still needs hardware verification.
- [2c272c1](https://github.com/wrsrsh/open-app-initative/commit/2c272c1) Isolated the guest library from the saved reader and added checks for switching back after a relaunch. Device authentication stays with iOS.
- [9555f67](https://github.com/wrsrsh/open-app-initative/commit/9555f67) Added the independent EPUB, PDF and audiobook library, source credits, playback, and a revised sleep-timer presentation.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenHeadspace · Builds and verification

The latest phone run passed all 18 tests. It matched all 240 reference screens and all 59 flows in order. The 285 pairs averaged 76.54. Audio, illustrations and sample care sessions are independent examples.

[Watch the recordings and download rankings on HUG-231](https://linear.app/taicu/issue/HUG-231) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openheadspace)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| headspace-01 | 12/14 | 194/199 | 75.98 | 194/240 | 20/59 |
| headspace-02 · retest | 2/2 | 21/21 | 70.96 | 21/240 | 1/59 |
| headspace-03 | 17/17 | 272/280 | 75.85 | 239/240 | 54/59 |
| headspace-04 | 16/17 | 263/273 | 75.62 | 223/240 | 58/59 |
| headspace-05 | 18/18 | 285/296 | 76.30 | 240/240 | 59/59 |
| headspace-06 | 18/18 | 285/296 | 76.71 | 240/240 | 59/59 |
| headspace-07 | 18/18 | 285/296 | 76.54 | 240/240 | 59/59 |

### What changed

- **headspace-07** This run recorded 296 screens across care, practice, sleep, support and account settings. Two brief states remain available as stills because the recording missed a banner or control.
- **headspace-06** The full run recorded 296 screens. Eleven captures without a reliable timestamp remain available as stills. Each of the 25 feature issues has a separate walkthrough. The exit menu lets a listener keep their place or leave a program.
- **headspace-05** Tested e3f1642. Automatic startup passed separately from the two paused debug captures. The onboarding trace contains the 19 expected steps. No frame needed manual timing correction. All 13 motion references have a comparison. One repeated farewell at the end of a test had no successor, so its motion comparison uses the other farewell. HUG-231 holds the walkthrough, three rankings and full review bundle. All 25 feature issues have a reviewed video and paired stills from this run.
- **headspace-04** The sleep introduction played, paused, showed captions and a transcript and returned to the program. The Care preview and course replay passed. HUG-231 holds the walkthrough, three rankings and a full review bundle. Eight feature issues have updated clips. A brief message above the empty calendar differs between the screenshot for 151 and its recorded frame, so the clip generator skipped that frame. The first screenshot request came after the splash had closed, leaving 001 through 016 and 018 uncaptured.
- **headspace-03** All 17 tests passed. Screen 079 is still missing. At 25:58, XCTest captured the connecting state for 099, but the simulator recording skipped from 25:57.20 to 26:00.42. The still is in the ranking and review bundle. Issue clips exclude that interval. The voice example leaves the microphone off. The Care sample uses fictional data throughout.
- **headspace-02** Only the activity completion and local sign-out cases ran. Both passed. Its visual scores cover that subset.
- **headspace-01** Captured 194 distinct reference screens. The activity completion and local sign-out paths stopped early. The first player clips are attached to their feature issues.

### Source milestones

- [690202c](https://github.com/wrsrsh/open-app-initative/commit/690202c) Keep program progress when dismissing the exit card. Confirm an exit explicitly and permit a return to the program.
- [f73b442](https://github.com/wrsrsh/open-app-initative/commit/f73b442) Show the date before confirming a cancellation. Let the user close the reflection warning and keep the original text. Confirm that the calendar file remains on the device.
- [e3f1642](https://github.com/wrsrsh/open-app-initative/commit/e3f1642) Check whether the controls are already visible before polling. Wait for disabled controls to become active.
- [c4224f2](https://github.com/wrsrsh/open-app-initative/commit/c4224f2) Revised the Care invitation and breathing player. Check saving and unsaving the exercise and skipping in both directions.
- [eb25d08](https://github.com/wrsrsh/open-app-initative/commit/eb25d08) Highlight mute, editing and the options menu during the voice introduction. Explain when speech remains on-device and verify previous and next actions without starting the microphone.
- [34b5ee5](https://github.com/wrsrsh/open-app-initative/commit/34b5ee5) Hold only the two launch screens in the debug capture test until each has been observed. A separate launch test verifies the automatic path.
- [42ecf55](https://github.com/wrsrsh/open-app-initative/commit/42ecf55) Add an original narrated evening film and poster to the sleep program, with captions, seeking, a transcript and a path into practice. Verified all 200 video frames and both speech cues. HUG-218 holds the source media. Expanded the course, care, search and download checks.
- [e3d2609](https://github.com/wrsrsh/open-app-initative/commit/e3d2609) Verified clips and paired screenshots on all 25 feature tickets. Named actions now take priority over broad topic links, so the sleep ticket opens the timer and mixer.
- [0a0d8b0](https://github.com/wrsrsh/open-app-initative/commit/0a0d8b0) Connected a practice to its introductory course and made the most recent future sample cancellation reversible. No live appointment is involved.
- [f52ae84](https://github.com/wrsrsh/open-app-initative/commit/f52ae84) Added a pending microphone indicator and feedback while connecting. A new recording is required to verify video continuity.
- [f91b5ce](https://github.com/wrsrsh/open-app-initative/commit/f91b5ce) Added the source for a narrated, three-dimensional introduction to the evening program. The new film was outside this run.
- [a7dbd12](https://github.com/wrsrsh/open-app-initative/commit/a7dbd12) Extended the fictional Care preview with a plan picker, setup transitions, local support and a read state for the introduction.
- [cb92a2e](https://github.com/wrsrsh/open-app-initative/commit/cb92a2e) Added SHA-256 verification of bundled session audio before saving to Downloads. All 420 tracks decoded on obl.
- [00c4600](https://github.com/wrsrsh/open-app-initative/commit/00c4600) Added a local profile label, guest preview, optional device authentication and a return flow.
- [940232d](https://github.com/wrsrsh/open-app-initative/commit/940232d) Added editable speech drafts, cancellation, microphone controls and optional voice feedback. Test inputs never use the microphone.
- [d4b59b8](https://github.com/wrsrsh/open-app-initative/commit/d4b59b8) Added a sleep-based wind-down suggestion and a separate time review. Disconnect, logout and reset cancel the corresponding reminders.
- [d8f7ff7](https://github.com/wrsrsh/open-app-initative/commit/d8f7ff7) Implemented the guided practice library, journal, player, original voice and ambient tracks, local care preview and research guide.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenFlo · Builds and verification

The full run passed 46 of 49 tests with all 358 reference images and 70 ordered flows covered. Follow-ups confirmed the transcript and heading fixes. The related article bookmark still needs an iOS retest.

[Watch the recordings and download rankings on HUG-301](https://linear.app/taicu/issue/HUG-301) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openflo)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| flo-01 | 11/14 | 121/123 | 77.46 | 121/358 | 5/70 |
| flo-02 | 34/43 | 311/325 | 74.49 | 311/358 | 22/70 |
| flo-03 | 39/43 | 388/402 | 73.79 | 344/358 | 64/70 |
| flo-04 | 42/43 | 392/416 | 73.66 | 349/358 | 60/70 |
| flo-05 | 42/43 | 401/418 | 74.53 | 358/358 | 69/70 |
| flo-06 · retest | 1/1 | 10/11 | 75.31 | 10/358 | 1/70 |
| flo-07 · retest | 0/1 | 14/14 | 67.97 | 14/358 | 1/70 |
| flo-08 · retest | 1/1 | 15/15 | 68.53 | 15/358 | 2/70 |
| flo-09 | 42/43 | 396/414 | 74.60 | 352/358 | 69/70 |
| flo-10 · retest | 1/1 | 10/11 | 74.93 | 10/358 | 1/70 |
| flo-11 | 42/44 | 401/417 | 74.71 | 357/358 | 69/70 |
| flo-12 · retest | 3/3 | 22/22 | 69.13 | 22/358 | 4/70 |
| flo-13 | 46/49 | 402/424 | 74.66 | 358/358 | 70/70 |
| flo-14 · retest | 3/5 | 0/6 | — | — | — |
| flo-15 · retest | 1/3 | 11/11 | 62.49 | 11/358 | 2/70 |
| flo-16 · retest | 3/4 | 11/13 | 62.63 | 11/358 | 2/70 |

### What changed

- **flo-16** Three of four checks passed, including the heading retry. The 11 pairs averaged 62.63. The related article bookmark was still ambiguous. The recording predates the visibility fix.
- **flo-15** One of three checks passed. All 11 images were paired, averaging 62.49. The result heading remained outside the expected reading area and the related bookmark test failed.
- **flo-14** Three of five checks passed, including the lesson transcript retry. These six lesson states have no direct comparison. Both reader tests still failed.
- **flo-13** The 424 captures included 402 comparisons averaging 74.66. The reading position, related bookmark and transcript checks failed.
- **flo-12** The focused retry included 22 paired states across four flows. Search, hiding a discussion and the surrounding navigation passed. This run averaged 69.13.
- **flo-11** The 417 captures include 401 comparisons averaging 74.71. The question search test could not use the search field and hiding a topic did not produce the expected view. Six images remain available as stills without a reliable video position.
- **flo-10** The retest moved a category by its handle, reopened the app and verified both order and hidden choices. The 11 captures include ten comparisons averaging 74.93. The six missing reference screens and the remaining ordered flow are covered here.
- **flo-09** 42 of 43 tests passed. Of 414 captures, 396 compare with Mobbin and average 74.60. The category drag showed a gap and the earlier order in two frames. Both are excluded. The run covers 352 reference screens and 69 complete ordered flows.
- **flo-08** Today and the cycle detail passed with all 15 captures aligned. The test logged a period, dismissed the guide and opened the trend and symptom summary.
- **flo-07** The assistant closed. The symptom summary was below the visible portion of Today and the cycle detail test stopped early.
- **flo-06** The selected profile retained its unit choice after relaunch. The simulator kept dark mode across tabs. Ten comparable frames averaged 75.31. See HUG-266 for the clip.
- **flo-05** The 401 verified visual comparisons averaged 74.53. One check found that the sample profile reset its metric setting on launch. The check-in walkthrough is on HUG-248. The complete recording, rankings and three motion comparisons are on HUG-301.
- **flo-04** Verified 415 screenshots and a held category from the recording. Posting a poll, voting, chart scrolling and reading the week 42 entry passed. In dark mode the profile button did not accept taps after returning from Partner. Ten captures still show an earlier screen, an obstructing sheet or a moving picker. Each retains its hash and rejection reason. Four additional screenshots lack a reliable video timestamp. The review excludes them from motion comparisons. Two of three motion references have an interval, and the final check-in still needs an endpoint.
- **flo-03** Captured 401 XCTest stills and one verified frame of a held category. The recorder skipped time during calendar setup. Matching the app’s own screenshots against the video reduced mean grayscale error from 37.59 to 2.88 out of 255. Eleven stills with uncertain timing keep their screenshot scores and are excluded from clips and motion measurements.
- **flo-02** The daily journal save, relaunch and water settings passed. Calendar editing, two modal close controls, community composition, discussion menus, replies, language selection, week navigation and the Today article need another pass.
- **flo-01** The update banner and water reminder end time interrupted three tests.

### Source milestones

- [3a8e2c1](https://github.com/wrsrsh/open-app-initative/commit/3a8e2c1) Expose the active reader bookmark and check that it stays saved. An iOS retest remains open.
- [4f743df](https://github.com/wrsrsh/open-app-initative/commit/4f743df) Separate reader headings and matching text from result previews.
- [5554d29](https://github.com/wrsrsh/open-app-initative/commit/5554d29) Link search, lesson and recovery clips to the appropriate issues.
- [096d204](https://github.com/wrsrsh/open-app-initative/commit/096d204) Check search results within the actual visible reading area.
- [22fb769](https://github.com/wrsrsh/open-app-initative/commit/22fb769) Expose the offline lesson label separately from its transcript action.
- [26b70d1](https://github.com/wrsrsh/open-app-initative/commit/26b70d1) Wait for the search marker before positioning the article.
- [822e1f9](https://github.com/wrsrsh/open-app-initative/commit/822e1f9) Rank matching insights and restore the last section after reading.
- [04e4b89](https://github.com/wrsrsh/open-app-initative/commit/04e4b89) Keep per-lesson bookmarks and transcript navigation in sync with playback.
- [bf8003d](https://github.com/wrsrsh/open-app-initative/commit/bf8003d) Find matching replies without exposing conversations hidden by their parent.
- [f833d28](https://github.com/wrsrsh/open-app-initative/commit/f833d28) Keep the hidden discussion and Undo in the original feed row.
- [c16046a](https://github.com/wrsrsh/open-app-initative/commit/c16046a) Make the article heading and question search field separate controls.
- [440a229](https://github.com/wrsrsh/open-app-initative/commit/440a229) Use an editorial reading list for cycle questions and a question index for planning. Restore the article title as the reader scrolls.
- [9d2dbcd](https://github.com/wrsrsh/open-app-initative/commit/9d2dbcd) Anchor a discussion when opening its menu and keep the undo action in the same position.
- [5861754](https://github.com/wrsrsh/open-app-initative/commit/5861754) Test an expanded answer, a filtered list, an empty result and clearing the search.
- [7bc862e](https://github.com/wrsrsh/open-app-initative/commit/7bc862e) Start a drag on the native row handle and verify hidden categories and saved order after a fresh launch.
- [5764878](https://github.com/wrsrsh/open-app-initative/commit/5764878) Bring topic search and related questions into the illustrated header.
- [104a007](https://github.com/wrsrsh/open-app-initative/commit/104a007) Add original illustrations and clearer comment previews to archived discussions.
- [6d012b1](https://github.com/wrsrsh/open-app-initative/commit/6d012b1) Verify the bottom of the About page before returning to the mission and privacy detail.
- [775fde3](https://github.com/wrsrsh/open-app-initative/commit/775fde3) Preview six conversation prompts without saving answers or starting a purchase.
- [1818ceb](https://github.com/wrsrsh/open-app-initative/commit/1818ceb) Use the reported sleep range in setup without implying a measured sleep score.
- [45cb1b5](https://github.com/wrsrsh/open-app-initative/commit/45cb1b5) Bring the symptom control above the tab bar before checking the cycle detail.
- [30feb6f](https://github.com/wrsrsh/open-app-initative/commit/30feb6f) Wait for the assistant to leave the screen before capturing cycle detail.
- [36cc640](https://github.com/wrsrsh/open-app-initative/commit/36cc640) Exclude the hash of the closing assistant image from the cycle detail results.
- [01ad8d0](https://github.com/wrsrsh/open-app-initative/commit/01ad8d0) Reopen the same local journal during the preference check and verify the metric setting and appearance after relaunch.
- [794b2e3](https://github.com/wrsrsh/open-app-initative/commit/794b2e3) Draw original resting, discomfort and completion scenes. Motion pauses when the app is inactive or Reduce Motion is enabled. The test now records returning to Today.
- [07dbeb3](https://github.com/wrsrsh/open-app-initative/commit/07dbeb3) Use a light preview on a dark Partner screen while keeping both fictional accounts and the selected view.
- [255ae84](https://github.com/wrsrsh/open-app-initative/commit/255ae84) Adjust the night palette for Today, Insights, Secret Chats, Messages and Settings, including the contrast of the Log period action.
- [8f256ef](https://github.com/wrsrsh/open-app-initative/commit/8f256ef) Use the annual grid, selected month and day entry for the calendar navigation clip on HUG-239.
- [5795bff](https://github.com/wrsrsh/open-app-initative/commit/5795bff) Wait for navigation animations and actual wheel selections before taking screenshots. Preserve immediate captures of temporary loading states. Record all ten exceptions from the fourth run by image hash.
- [c9c725a](https://github.com/wrsrsh/open-app-initative/commit/c9c725a) Correct stalled recordings only between reliable screenshots in the same test. Preserve the original timeline, flag clock jumps and omit unreliable clips.
- [5ebc06b](https://github.com/wrsrsh/open-app-initative/commit/5ebc06b) Put the selected tab in front of inactive navigation stacks. Check that the Today profile accepts a tap and that dark mode and the metric setting survive a restart.
- [9644b23](https://github.com/wrsrsh/open-app-initative/commit/9644b23) Added a week 42 reading with links to NHS and NICE guidance. Future weeks remain read-only. The test checks bookmarking and reopening the article.
- [e5ef676](https://github.com/wrsrsh/open-app-initative/commit/e5ef676) Restored vertical scrolling over the chart and tested leaving and following an existing sample topic before voting.
- [b8b67bf](https://github.com/wrsrsh/open-app-initative/commit/b8b67bf) Preserved raw capture times and corrected recorder drift against XCTest stills before comparing references. Added tests for jumps, mismatched files and repeatability.
- [85ca0ac](https://github.com/wrsrsh/open-app-initative/commit/85ca0ac) Added keyboard navigation and focused-field scrolling for a poll draft. This change followed the latest test build.
- [cd80dff](https://github.com/wrsrsh/open-app-initative/commit/cd80dff) Added real starting states in the same recorded test as each journey. Corrected the naming of the symptom-pattern and cycle-information captures.
- [d613b20](https://github.com/wrsrsh/open-app-initative/commit/d613b20) Reserved space for the tab bar, separated calendar and modal controls, and restored full-width hit targets.
- [9a7d63b](https://github.com/wrsrsh/open-app-initative/commit/9a7d63b) Implemented the encrypted journal, six original lessons, calendar, community examples, charts and widget previews.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenThings · Builds and verification

The latest focused test passed across seven recorded states. It exercises recurrence changes and relaunch using a local example. No current public preview matches those seven states.

[Watch the recordings and download rankings on HUG-311](https://linear.app/taicu/issue/HUG-311) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openthings)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| things-01 | 3/6 | 8/19 | 83.76 | 8/11 | 1/1 |
| things-02 | 6/7 | 11/23 | 76.17 | 11/11 | 1/1 |
| things-03 | 11/12 | 11/52 | 84.26 | 11/11 | 1/1 |
| things-04 | 15/17 | 11/80 | 87.04 | 11/11 | 1/1 |
| things-05 | 17/17 | 11/91 | 87.32 | 11/11 | 1/1 |
| things-06 · retest | 1/1 | 0/7 | — | — | — |

### What changed

- **things-06** Preview the next six occurrences, skip a single date, switch the remaining series to monthly and reopen it. The new date and edited repeat rule persisted.
- **things-05** All 91 screenshots aligned with the recording. The 11 public preview comparisons average 87.32. Reopening, editing and completing tasks, reminders, tags and navigation have separate clips.
- **things-04** The guided planning lists, schedule picker, recurring work, Logbook, shortcuts and dark settings are recorded. The heading drag did not reach its destination and two Inbox results prevented a unique selection. Eight feature tickets have excerpts. The remaining heading ticket has a still.
- **things-03** The widget preview passed. Five screenshots were retained as stills without reliable timestamps, including the repeated tutorial and an expanded task. Seven feature issues have continuous excerpts.
- **things-02** All six earlier cases passed. The additional Today widget preview was the only failure.
- **things-01** The introduction, Move panel and quick-entry relaunch failed. Three other tests passed.

### Source milestones

- [59d58ff](https://github.com/wrsrsh/open-app-initative/commit/59d58ff) Verify future dates and one skipped occurrence without adding a completion.
- [71f8e45](https://github.com/wrsrsh/open-app-initative/commit/71f8e45) Preview a recurring task and skip its next occurrence without finishing the task.
- [161d58f](https://github.com/wrsrsh/open-app-initative/commit/161d58f) Clear the toolbar for an expanded task, then bring back list navigation.
- [b45de90](https://github.com/wrsrsh/open-app-initative/commit/b45de90) Keep the note and checklist when an inline title is temporarily empty.
- [5ef6745](https://github.com/wrsrsh/open-app-initative/commit/5ef6745) Keep search targets distinct from list controls and check that the search closes.
- [c68417d](https://github.com/wrsrsh/open-app-initative/commit/c68417d) Give a drag its own handle and a visible destination. Verify the updated counts for both headings.
- [183efe3](https://github.com/wrsrsh/open-app-initative/commit/183efe3) Keep the active checklist and move controls visible when expanding a to-do.
- [635f87d](https://github.com/wrsrsh/open-app-initative/commit/635f87d) Wait for navigation after closing the editor and check the restored checklist text.
- [74a199c](https://github.com/wrsrsh/open-app-initative/commit/74a199c) Test moving to a heading, finding its parent and restoring the task.
- [f97e6a4](https://github.com/wrsrsh/open-app-initative/commit/f97e6a4) Reveal a moved task under a collapsed heading and clarify the current selection.
- [d8899ae](https://github.com/wrsrsh/open-app-initative/commit/d8899ae) Adjust Inbox, Logbook and Anytime icons and the introductory tour.
- [f9ca1ad](https://github.com/wrsrsh/open-app-initative/commit/f9ca1ad) Adjust spacing when moving or expanding a task.
- [3512c18](https://github.com/wrsrsh/open-app-initative/commit/3512c18) Record a separate timeline row for the task start and the deadline.
- [4135977](https://github.com/wrsrsh/open-app-initative/commit/4135977) Keep separate start and deadline dates when a local weekend spans 71, 72 or 73 hours.
- [0347fa9](https://github.com/wrsrsh/open-app-initative/commit/0347fa9) Cover heading moves, filtering and restoring tasks from the trash in UI tests.
- [609121a](https://github.com/wrsrsh/open-app-initative/commit/609121a) Filter by tag and handle copied links to deleted tasks.
- [fe5831b](https://github.com/wrsrsh/open-app-initative/commit/fe5831b) Move tasks between headings and fold completed sections.
- [c31511e](https://github.com/wrsrsh/open-app-initative/commit/c31511e) Preserve grouping and tags in Today when moving several tasks.
- [223bc0e](https://github.com/wrsrsh/open-app-initative/commit/223bc0e) Keep project headings and tags when scheduling tasks together.
- [300eae6](https://github.com/wrsrsh/open-app-initative/commit/300eae6) Verify the project disappears from Upcoming before navigating back to Home.
- [6de3f90](https://github.com/wrsrsh/open-app-initative/commit/6de3f90) Check repeated tutorial visits, checklist progress and cancellation.
- [1bc9a81](https://github.com/wrsrsh/open-app-initative/commit/1bc9a81) Mark the current destination and search deferred projects when moving tasks.
- [2ea49cc](https://github.com/wrsrsh/open-app-initative/commit/2ea49cc) Expose project start dates and deferred items from the project and list views.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenIAWriter · Builds and verification

All 17 tests passed together after correcting the content block editor. The run records 102 screens and nine feature clips. There are no paired reference images.

[Watch the recordings and download rankings on HUG-321](https://linear.app/taicu/issue/HUG-321) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openiawriter)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| iawriter-01 | 4/5 | 0/15 | — | Unpaired | Unmeasured |
| iawriter-02 | 5/6 | 0/23 | — | Unpaired | Unmeasured |
| iawriter-03 | 11/11 | 0/54 | — | Unpaired | Unmeasured |
| iawriter-04 | 16/17 | 0/96 | — | Unpaired | Unmeasured |
| iawriter-05 | 16/17 | 0/99 | — | Unpaired | Unmeasured |
| iawriter-06 | 17/17 | 0/102 | — | Unpaired | Unmeasured |

### What changed

- **iawriter-06** The live content test now covers a missing document, a circular reference, both warnings and recovery. The full 17-test run passed. All 102 screenshots aligned with the video.
- **iawriter-05** The two warnings became readable independently. Applying a content block then closed the app during the recovery test. The other 16 tests passed. The recording shows 99 states and the exported diagnostics did not identify a crashing frame.
- **iawriter-04** The accessory bar, image assembly, links, focus settings, rotation and long PDF passed. The missing-content message could be found by its identifier but the label did not match. There is no matching set of publisher screenshots.
- **iawriter-03** The full Writer run captured 54 states. File export, focus, reopening a saved edit, syntax review and the other seven cases passed.
- **iawriter-02** The focus switches did not reach the requested state. The two misleading captures remain excluded.
- **iawriter-01** Library and editing checks passed. The focus, style and sources test stopped early.

### Source milestones

- [8bd4f4c](https://github.com/wrsrsh/open-app-initative/commit/8bd4f4c) Keep the content block menu reachable after applying an included document.
- [fa40cd2](https://github.com/wrsrsh/open-app-initative/commit/fa40cd2) Retry syntax analysis when the first lookup is empty and the text has not changed.
- [4e7b977](https://github.com/wrsrsh/open-app-initative/commit/4e7b977) Report highlighted words, style suggestions and selected passages to VoiceOver.
- [af74458](https://github.com/wrsrsh/open-app-initative/commit/af74458) Give each warning its own label and check that both undo steps restore the right chapter.
- [82812a5](https://github.com/wrsrsh/open-app-initative/commit/82812a5) Test PDF and manuscript assembly with an embedded photo.
- [699d243](https://github.com/wrsrsh/open-app-initative/commit/699d243) Keep an image with its caption when printing.
- [5d9b9db](https://github.com/wrsrsh/open-app-initative/commit/5d9b9db) Preview images and captions from a document.
- [4aa50a1](https://github.com/wrsrsh/open-app-initative/commit/4aa50a1) Check local image paths and isolate copies by library.
- [642884c](https://github.com/wrsrsh/open-app-initative/commit/642884c) Check toolbar restoration across rotation while keeping the source unchanged.
- [72b6dbc](https://github.com/wrsrsh/open-app-initative/commit/72b6dbc) Keep focus and text controls available in preview and the editor.
- [ffee083](https://github.com/wrsrsh/open-app-initative/commit/ffee083) Verify cancellation and recovery after a circular reference between two documents.
- [911a941](https://github.com/wrsrsh/open-app-initative/commit/911a941) Edit included sources directly from preview and report missing files or cycles.
- [25592da](https://github.com/wrsrsh/open-app-initative/commit/25592da) Validate changes against the original document before saving an edited include.
- [2f7d717](https://github.com/wrsrsh/open-app-initative/commit/2f7d717) Exercise undo, rotation and the focus settings in a real editor.
- [d04c688](https://github.com/wrsrsh/open-app-initative/commit/d04c688) Keep paragraph focus and cursor navigation aligned after undo.
- [dcb987f](https://github.com/wrsrsh/open-app-initative/commit/dcb987f) Restore selections after changing a paragraph containing Unicode characters.
- [edd8636](https://github.com/wrsrsh/open-app-initative/commit/edd8636) Verify embedded links and reopening without changing the source document.
- [bf9b9b1](https://github.com/wrsrsh/open-app-initative/commit/bf9b9b1) Preview a paginated PDF, change paper settings and save it to the local Files library.
- [0637256](https://github.com/wrsrsh/open-app-initative/commit/0637256) Render paginated PDF files and inspect link annotations and printed pages.
- [7dc4595](https://github.com/wrsrsh/open-app-initative/commit/7dc4595) Keep inline link destinations when publishing and report counts for the visible text.
- [de61cb1](https://github.com/wrsrsh/open-app-initative/commit/de61cb1) Jump from the list of writing suggestions into the editor.
- [a5ed392](https://github.com/wrsrsh/open-app-initative/commit/a5ed392) Highlight grammar and style using local language support.
- [d5d5445](https://github.com/wrsrsh/open-app-initative/commit/d5d5445) Scan for repeated words and phrases using the selected writing language.
- [8116b79](https://github.com/wrsrsh/open-app-initative/commit/8116b79) Exercise the destination chooser and follow a renamed target.
- [ee3d86e](https://github.com/wrsrsh/open-app-initative/commit/ee3d86e) Maintain local links after title changes and resolve relative paths.
- [0266515](https://github.com/wrsrsh/open-app-initative/commit/0266515) Transfer a local copy through Files and export a versioned document.
- [f490cd9](https://github.com/wrsrsh/open-app-initative/commit/f490cd9) Check the focus setting itself and show copy confirmation in the export view.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenRoam · Builds and verification

The full run passed 16 of 17 tests. Four focused checks then passed for separate drafts and page destinations. This project has no directly comparable screen archive.

[Watch the recordings and download rankings on HUG-331](https://linear.app/taicu/issue/HUG-331) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openroam)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| roam-01 | 4/4 | 0/22 | — | Unpaired | Unmeasured |
| roam-02 · retest | 2/5 | 3/16 | 91.09 | Public images | Unmeasured |
| roam-03 · retest | 9/10 | 0/68 | — | — | — |
| roam-04 · retest | 1/1 | 0/7 | — | — | — |
| roam-05 | 16/17 | 0/105 | — | Unpaired | Unmeasured |
| roam-06 · retest | 4/4 | 0/26 | — | — | — |

### What changed

- **roam-06** The four focused checks recorded 26 states. Both draft recovery paths and their original destinations passed.
- **roam-05** The separate-draft recovery check failed while selecting a page destination. The recording retains all 105 states.
- **roam-04** Reopened the pending import and checked the seven remaining states in the preview. Rejecting the import kept the graph unchanged. There was no matching publisher image to score.
- **roam-03** The 68 states include returning to a nested draft, crossing a month boundary, sharing task state between views and undoing an outline merge. The import test located the identical original text behind its preview and stopped there. None of these new states had comparable tall-screen publisher images.
- **roam-02** The three comparable publisher screens averaged 91.09, from 89.34 for Quick Capture to 92.70 for the graph list. The 16 screenshots include progress before two failures reaching Settings and one ambiguous Edit Block button. These scores do not cover import or recovery.
- **roam-01** The first four tests recorded 22 states. No paired reference frames were available.

### Source milestones

- [7543a8e](https://github.com/wrsrsh/open-app-initative/commit/7543a8e) Verify both recovery choices and their original send destinations.
- [bfa1e5d](https://github.com/wrsrsh/open-app-initative/commit/bfa1e5d) Give each page destination a separate accessible control.
- [13f6f1a](https://github.com/wrsrsh/open-app-initative/commit/13f6f1a) Keep separate capture drafts while filtering page destinations.
- [3764e97](https://github.com/wrsrsh/open-app-initative/commit/3764e97) Check graph history and the current draft across undo and redo.
- [2d61fd8](https://github.com/wrsrsh/open-app-initative/commit/2d61fd8) Keep both versions when capture history conflicts with an active draft.
- [f096cb4](https://github.com/wrsrsh/open-app-initative/commit/f096cb4) Preserve unsent words when undoing a previous capture.
- [e082721](https://github.com/wrsrsh/open-app-initative/commit/e082721) Verify independent page drafts and overwrite protection after a restart.
- [ace39e4](https://github.com/wrsrsh/open-app-initative/commit/ace39e4) Offer a choice of unsent drafts and recover a missing destination without replacing today’s page.
- [1946157](https://github.com/wrsrsh/open-app-initative/commit/1946157) Remember a graph draft under its original calendar day even if the time zone changes.
- [a36ad88](https://github.com/wrsrsh/open-app-initative/commit/a36ad88) Identify rows within the import preview and check their full text, indentation, order and task status.
- [0f0451c](https://github.com/wrsrsh/open-app-initative/commit/0f0451c) Keep Settings in the toolbar and resolve the correct block action without relying on repeated labels.
- [4b00150](https://github.com/wrsrsh/open-app-initative/commit/4b00150) Test graph switching and creation with the keyboard.
- [013ad1e](https://github.com/wrsrsh/open-app-initative/commit/013ad1e) Open a uniquely matching graph or create one from the search field.
- [51e00af](https://github.com/wrsrsh/open-app-initative/commit/51e00af) Exercise imports, identical titles, graph-specific search and independent drafts.
- [01353fd](https://github.com/wrsrsh/open-app-initative/commit/01353fd) Review the pages of a validated snapshot and open it in its own graph.
- [3d89a7e](https://github.com/wrsrsh/open-app-initative/commit/3d89a7e) Reject incomplete graphs and preserve the saved file on validation errors.
- [1866fa3](https://github.com/wrsrsh/open-app-initative/commit/1866fa3) Check cancellation, completion and reopening in search.
- [24f0ddb](https://github.com/wrsrsh/open-app-initative/commit/24f0ddb) Preserve task identity when toggling state from another surface.
- [817b4d4](https://github.com/wrsrsh/open-app-initative/commit/817b4d4) Save destination dates and retain outline order when a capture changes graphs.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenTolan · Builds and verification

All ten tests passed with 58 recorded states. All 18 public previews were paired in order and averaged 82.76. The examples use a local character and conversation history.

[Watch the recordings and download rankings on HUG-358](https://linear.app/taicu/issue/HUG-358) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/opentolan)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| tolan-01 | 6/7 | 17/43 | 73.21 | 17/18 | 1/1 |
| tolan-02 | 7/7 | 18/46 | 80.04 | 18/18 | 1/1 |
| tolan-03 | 10/10 | 18/58 | 82.76 | 18/18 | 1/1 |

### What changed

- **tolan-03** The recording includes interrupted onboarding, replay, voice denial, the day overview, memory controls, a wave and a large-text check-in. Forty states have no corresponding public reference.
- **tolan-02** All 18 indexed preview images appear in order within the 46 screenshots. The visual score averaged 80.04. The eight feature excerpts include returning after an interruption, correcting invalid input, cancelling a history reset and then confirming it.
- **tolan-01** Six of seven tests passed. The environment and history test stopped at the confirmation. The recording also showed low contrast in the age selector.

### Source milestones

- [985a022](https://github.com/wrsrsh/open-app-initative/commit/985a022) Let Mica wave on the home screen and keep actions in reach in a short window.
- [3b3d12f](https://github.com/wrsrsh/open-app-initative/commit/3b3d12f) Check joint positions and arm lengths through the wave.
- [89e3da6](https://github.com/wrsrsh/open-app-initative/commit/89e3da6) Follow suggested questions and reopen a daily conversation stored on the device.
- [73ba444](https://github.com/wrsrsh/open-app-initative/commit/73ba444) Present unused questions before returning to one that was skipped.
- [2f5a002](https://github.com/wrsrsh/open-app-initative/commit/2f5a002) Check the moth sequence after interruptions and exercise crystal gestures.
- [48477f0](https://github.com/wrsrsh/open-app-initative/commit/48477f0) Pause or replay the night introduction and offer an accessible text alternative.
- [3c3a0ca](https://github.com/wrsrsh/open-app-initative/commit/3c3a0ca) Give the original guide Mica a lantern silhouette and a prism that turns in response to touch.
- [e886ffc](https://github.com/wrsrsh/open-app-initative/commit/e886ffc) Guide Mica toward the floating prism. The trail and wings respect the pause control.
- [7043a92](https://github.com/wrsrsh/open-app-initative/commit/7043a92) Make the practice age wheel readable and show the software keyboard after selecting the name or code field.
- [c67a0b7](https://github.com/wrsrsh/open-app-initative/commit/c67a0b7) Correct age wheel contrast and record the second launch independently.
- [d1672da](https://github.com/wrsrsh/open-app-initative/commit/d1672da) Present explicit cancellation for history and profile removal.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenClaude · Builds and verification

The full run passed 15 of 16 tests. A focused interruption retry passed after the timing change. Three of five previews have comparable screens, averaging 85.50. Responses come from local fixtures.

[Watch the recordings and download rankings on HUG-376](https://linear.app/taicu/issue/HUG-376) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openclaude)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| claude-01 | 8/10 | 3/50 | 81.09 | 3/5 | Unmeasured |
| claude-02 | 13/15 | 3/80 | 82.56 | 3/5 | Unmeasured |
| claude-03 | 15/15 | 3/84 | 85.43 | 3/5 | Unmeasured |
| claude-04 | 15/16 | 3/81 | 85.50 | 3/5 | Unmeasured |
| claude-05 · retest | 1/1 | 0/6 | — | — | — |

### What changed

- **claude-05** Six states show the first streamed text, stop, retry, interruption, another chat and completion in the background. These local diagnostics remain unscored.
- **claude-04** The stop, retry and interrupted relaunch test failed. The recording includes 81 states, three of which have matching previews.
- **claude-03** All 84 captures were recorded on the phone. Three public comparisons average 85.43. The assistant relies on the examples and actions available on this device.
- **claude-02** 80 captures include a CSV analysis, document excerpts, flashcards, private chats, search and a locally restored draft. Tapping near the top of the editor closed it before typing. The earlier interrupted reply was also visible beside the new retry.
- **claude-01** Eight tests passed. Artifact editing stopped before the text was accepted and deletion stopped at confirmation. The latter issue has only one screenshot in this run.

### Source milestones

- [c7f9ec3](https://github.com/wrsrsh/open-app-initative/commit/c7f9ec3) Pause after the first response chunk for the interruption test.
- [18c2805](https://github.com/wrsrsh/open-app-initative/commit/18c2805) Check summary routing and restored Markdown when notes mention tool names.
- [838a130](https://github.com/wrsrsh/open-app-initative/commit/838a130) Select a writing tool from the instruction before searching pasted notes.
- [5e05923](https://github.com/wrsrsh/open-app-initative/commit/5e05923) Adjust the end of the transcript and the placement of the history filter.
- [179b6a3](https://github.com/wrsrsh/open-app-initative/commit/179b6a3) Use explicit editing controls for appending text and inspect both saved versions.
- [d697330](https://github.com/wrsrsh/open-app-initative/commit/d697330) Let the reader switch between alternative replies and return to the new one.
- [f3c7885](https://github.com/wrsrsh/open-app-initative/commit/f3c7885) Group answer attempts so an earlier retry does not become an additional answer in the next request.
- [fc02879](https://github.com/wrsrsh/open-app-initative/commit/fc02879) Show the matched excerpt and test copying a reply, reactions and moving chats.
- [d85b2ed](https://github.com/wrsrsh/open-app-initative/commit/d85b2ed) Search for text within local chats while excluding private conversations.
- [55f4e56](https://github.com/wrsrsh/open-app-initative/commit/55f4e56) Improve contrast in the chat composer and make the copied-text confirmation legible.
- [4b70ae8](https://github.com/wrsrsh/open-app-initative/commit/4b70ae8) Preserve unrelated drafts and verify artifact revisions, interruptions and deletion.
- [70c8a52](https://github.com/wrsrsh/open-app-initative/commit/70c8a52) Test copy, accessibility and editing an analysis as a Markdown artifact.
- [b0c3eda](https://github.com/wrsrsh/open-app-initative/commit/b0c3eda) Render Markdown tables and compute whole-file totals for a local CSV.
- [cebfb88](https://github.com/wrsrsh/open-app-initative/commit/cebfb88) Retain projects and drafts while simplifying the chat history filters.
- [66f83c9](https://github.com/wrsrsh/open-app-initative/commit/66f83c9) Refine conversation typography and list insets.
- [3285b2a](https://github.com/wrsrsh/open-app-initative/commit/3285b2a) Focus the artifact editor, then offer an explicit Cancel control for chat deletion.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenChantlings · Builds and verification

The last two full runs passed all three cases. Tests use touch, pitch examples and the simulator permission fallback. Three matched publisher images are available for the compact display only. Physical microphone quality and output latency are still unverified.

[Watch the recordings and download rankings on HUG-384](https://linear.app/taicu/issue/HUG-384) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openchantlings)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| chantlings-01 | 2/3 | 0/14 | — | Unpaired | Unmeasured |
| chantlings-02 | 3/3 | 0/24 | — | Unpaired | Unmeasured |
| chantlings-03 | 3/3 | 3/24 | 60.65 | Public images | Unmeasured |
| chantlings-04 · retest | 1/1 | 1/11 | 63.61 | Public images | Unmeasured |

### What changed

- **chantlings-04** A repeat of the record, seek, save and remove journey passed with all 11 stills aligned and no timing flags. The full performance image scored 63.61. This selected run did not retest the introduction or pitch checks.
- **chantlings-03** On a compact phone all 24 states were captured. The opening, ensemble and full performance averaged 60.65 against the three publisher images. A late movie start put the initial red recording indicator outside the reliable timing matches. Use the following retest for recording and playback.
- **chantlings-02** The tall phone recorded 24 screenshots and all seven feature excerpts, including keep, replay, save and remove. The publisher examples are shorter. They are linked for inspection without a score.
- **chantlings-01** Keeping, replaying and removing a take stopped before completion. The 14 recorded states have no matched screen archive.

### Source milestones

- [00c894b](https://github.com/wrsrsh/open-app-initative/commit/00c894b) Play back full performances with synchronized optional audio.
- [38cc184](https://github.com/wrsrsh/open-app-initative/commit/38cc184) Use separate stage and keyboard coordinates for different screen sizes.
- [e179d71](https://github.com/wrsrsh/open-app-initative/commit/e179d71) Change octaves while holding a key and release active touches correctly.
- [9829ca0](https://github.com/wrsrsh/open-app-initative/commit/9829ca0) Align singing animation with the recording and preserve its final notes.
- [eb1ac62](https://github.com/wrsrsh/open-app-initative/commit/eb1ac62) Keep the keyboard clear and the singers in reach on narrow screens.
- [4966ada](https://github.com/wrsrsh/open-app-initative/commit/4966ada) Adjust the lighting and make room for each singer.
- [4380936](https://github.com/wrsrsh/open-app-initative/commit/4380936) Check export, cancellation and the saved keyboard octave after a restart.
- [a28a96b](https://github.com/wrsrsh/open-app-initative/commit/a28a96b) Run repeatable pitch checks and generate a local audio sample in a temporary folder.
- [2be0101](https://github.com/wrsrsh/open-app-initative/commit/2be0101) Map all three publisher stills to full-stage or playback views for the next run.
- [c527e88](https://github.com/wrsrsh/open-app-initative/commit/c527e88) Follow the recorded percussion during replay and preserve poses when paused.
- [18fb53a](https://github.com/wrsrsh/open-app-initative/commit/18fb53a) Move each vocalist independently on the illustrated stage.
- [10e7fd2](https://github.com/wrsrsh/open-app-initative/commit/10e7fd2) Disambiguate discard and wait for replay to close before opening saved takes.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenWeather · Builds and verification

All eight phone tests passed on the second run. The 20 preview comparisons covered both sequences and averaged 77.70.

[Watch the recordings and download rankings on HUG-392](https://linear.app/taicu/issue/HUG-392) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openweather)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| weather-01 | 4/6 | 18/39 | 71.81 | 18/20 | 1/2 |
| weather-02 | 6/6 | 20/48 | 77.82 | 20/20 | 2/2 |
| weather-03 | 6/8 | 13/43 | 77.04 | 13/20 | 1/2 |
| weather-04 | 8/8 | 20/54 | 77.70 | 20/20 | 2/2 |

### What changed

- **weather-04** Both selection and return from preview passed. The run recorded 54 states and covered all 20 reference previews. The selected forecast stayed consistent between styles.
- **weather-03** The suite recorded 43 states. The paired images average 77.04. Two checks failed in the skin gallery when selecting a style and returning from preview.
- **weather-02** The 48 screenshots include 20 scored comparisons averaging 77.82. The previous recording covered 18 states at 71.81, so the sets differ. The biggest remaining visual gap is the Chroma skin preview at 60.29. Saved city changes and demo restoration now finish in the recorded tests.
- **weather-01** Review found a lingering keyboard and a late system icon alert. The first recording retains these original conditions.

### Source milestones

- [32a631a](https://github.com/wrsrsh/open-app-initative/commit/32a631a) Check small-screen navigation in the gallery and preview.
- [dea2a34](https://github.com/wrsrsh/open-app-initative/commit/dea2a34) Align the selected forecast with the skin carousel.
- [6377d62](https://github.com/wrsrsh/open-app-initative/commit/6377d62) Check the style selector and cancel a comparison without changing the active forecast.
- [6deff02](https://github.com/wrsrsh/open-app-initative/commit/6deff02) Compare sample plan costs in integer cents without altering the saved forecast.
- [8afbd3a](https://github.com/wrsrsh/open-app-initative/commit/8afbd3a) Render the weather model with folded translucent surfaces.
- [1938478](https://github.com/wrsrsh/open-app-initative/commit/1938478) Center the chosen skin and keep preview changes separate from saved display settings.
- [6ed234b](https://github.com/wrsrsh/open-app-initative/commit/6ed234b) Check 168 hours of local forecast data, missing fields and reordered air quality samples.
- [887168a](https://github.com/wrsrsh/open-app-initative/commit/887168a) Use wind direction and speed to move the vane.
- [500f89d](https://github.com/wrsrsh/open-app-initative/commit/500f89d) Scrub individual hourly readings with the gust or feels-like value alongside them.
- [a6c00c0](https://github.com/wrsrsh/open-app-initative/commit/a6c00c0) Keep the companion readings on a common scale without filling in missing data.
- [731d821](https://github.com/wrsrsh/open-app-initative/commit/731d821) Wait for the system icon dialog before proceeding to the hourly forecast.
- [74e270a](https://github.com/wrsrsh/open-app-initative/commit/74e270a) Dismiss city search before changing the unit system and verify the demonstration skip.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenProcreate · Builds and verification

All 15 phone tests passed across the latest suite and a focused retest. A separate landscape iPad run passed, including a gallery reopen. The app has no paired reference images.

[Watch the recordings and download rankings on HUG-401](https://linear.app/taicu/issue/HUG-401) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openprocreate)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| procreate-01 | 3/3 | 0/21 | — | Unpaired | Unmeasured |
| procreate-02 | 11/14 | 0/61 | — | Unpaired | Unmeasured |
| procreate-03 · retest | 3/3 | 0/19 | — | — | — |
| procreate-04 · retest | 1/1 | 0/24 | — | — | — |
| procreate-05 | 14/16 | 0/70 | — | Unpaired | Unmeasured |
| procreate-06 · retest | 1/1 | 0/9 | — | — | — |

### What changed

- **procreate-06** The fitted outline, saved swatch, threshold choices and typed color validation passed on the phone. Nine stills preserve the focused retest.
- **procreate-05** 14 phone tests passed, the iPad case skipped as intended and the threshold menu check failed. The 70 stills include the gallery, painting, color, layers, adjustments and sharing.
- **procreate-04** On iPad the film and all 24 screenshots were encoded sideways. The landscape review turns both counterclockwise while preserving the original timestamps and checksums. The phone gallery remains a separate capture.
- **procreate-03** 19 captured states cover drawing in the practice pane, saving and reopening a custom canvas, sorting the gallery and repeating a fill with a different threshold. All three UI tests passed. These recordings predate the revised color disc.
- **procreate-02** Layer locking, opacity, repositioning, compare and undo, transparent export and camera gestures passed. The practice sheet missed two drags, canvas setup hid Clear, and two threshold gestures selected the same value. No comparable publisher screen was available.
- **procreate-01** The gallery, paint, layer, undo, export, selection and fill tests produced 21 original captures.

### Source milestones

- [865a21d](https://github.com/wrsrsh/open-app-initative/commit/865a21d) List the tablet, imported document and audio cases still requiring observation.
- [07f5bd7](https://github.com/wrsrsh/open-app-initative/commit/07f5bd7) Check harmony colors and saved swatches after reopening the palette.
- [0a15455](https://github.com/wrsrsh/open-app-initative/commit/0a15455) Export an upright landscape walkthrough and ticket clips with independent file verification.
- [d5cdfb7](https://github.com/wrsrsh/open-app-initative/commit/d5cdfb7) Check the painted enclosure and read the actual color fill percentage on both slider paths.
- [f0b21c2](https://github.com/wrsrsh/open-app-initative/commit/f0b21c2) Expand the disc or build a palette of related colors from the new harmony wheel.
- [f4bf3c2](https://github.com/wrsrsh/open-app-initative/commit/f4bf3c2) Make even corner colors reachable on a round control and test harmonic palettes across the hue range.
- [a79e189](https://github.com/wrsrsh/open-app-initative/commit/a79e189) Paint a landscape with an undocked iPad palette and reopen the layers.
- [551fde8](https://github.com/wrsrsh/open-app-initative/commit/551fde8) Check the direct canvas controls and verify a different threshold for the second fill.
- [4e9faa3](https://github.com/wrsrsh/open-app-initative/commit/4e9faa3) Float the color panel on iPad and offer precise fill thresholds.
- [660a3b4](https://github.com/wrsrsh/open-app-initative/commit/660a3b4) Test 13,440 palette positions to keep the drag handle reachable.
- [1ed1705](https://github.com/wrsrsh/open-app-initative/commit/1ed1705) Keep the dimensions and clear buttons accessible throughout canvas setup.
- [ebba164](https://github.com/wrsrsh/open-app-initative/commit/ebba164) Verify each practice stroke separately from marks on the artwork.
- [5d5a0e7](https://github.com/wrsrsh/open-app-initative/commit/5d5a0e7) Give the brush practice pad its own drawing surface and add controls for the tablet.
- [52dea39](https://github.com/wrsrsh/open-app-initative/commit/52dea39) Test invalid color input and the pixel outside a fill after undo.
- [6c68b7a](https://github.com/wrsrsh/open-app-initative/commit/6c68b7a) Enter short and full hex colors and keep near-identical fill colors distinct.
- [c185894](https://github.com/wrsrsh/open-app-initative/commit/c185894) Check tip recall and protect the artwork while practicing.
- [00b6718](https://github.com/wrsrsh/open-app-initative/commit/00b6718) Tune a brush on a separate practice area.
- [92869a1](https://github.com/wrsrsh/open-app-initative/commit/92869a1) Model pressure and stroke speed independently for each tip.
- [9104097](https://github.com/wrsrsh/open-app-initative/commit/9104097) Reproduce the drawing model and sample gallery checks in a clean folder.
- [4bf5e15](https://github.com/wrsrsh/open-app-initative/commit/4bf5e15) Sample pixels and test cancellation, undo and branching history.
- [779b963](https://github.com/wrsrsh/open-app-initative/commit/779b963) Preview, reset and commit tonal edits without marking the canvas.
- [6c5d57a](https://github.com/wrsrsh/open-app-initative/commit/6c5d57a) Check edge masks and tone corrections at both preview and export resolution.
- [574b141](https://github.com/wrsrsh/open-app-initative/commit/574b141) Lock layers and test reordering and undo across different stacks.
- [f66e317](https://github.com/wrsrsh/open-app-initative/commit/f66e317) Decode the actual exported image or document to inspect dimensions and transparency.
- [01fd709](https://github.com/wrsrsh/open-app-initative/commit/01fd709) Test dragging color and undoing a selection transform.
- [5b72823](https://github.com/wrsrsh/open-app-initative/commit/5b72823) Resize rotated selections using their corner handles and a separate pivot.
- [24eba84](https://github.com/wrsrsh/open-app-initative/commit/24eba84) Drag the active swatch onto artwork and adjust the preview before committing a fill.
- [202efd9](https://github.com/wrsrsh/open-app-initative/commit/202efd9) Preview connected paint areas while adjusting the fill threshold.
- [6ad4131](https://github.com/wrsrsh/open-app-initative/commit/6ad4131) Preview a shape correction and support Pencil gestures.
- [954b6dd](https://github.com/wrsrsh/open-app-initative/commit/954b6dd) Model pressure and tilt and remember tool settings.
- [1fc80ed](https://github.com/wrsrsh/open-app-initative/commit/1fc80ed) Fit freehand strokes to simple shapes and preserve stroke pressure.
- [c79fe1c](https://github.com/wrsrsh/open-app-initative/commit/c79fe1c) Use two fingers for zoom and rotation while leaving one-finger painting available.
- [19fdb54](https://github.com/wrsrsh/open-app-initative/commit/19fdb54) Translate touches to painted coordinates after rotating or moving the canvas.
- [3881778](https://github.com/wrsrsh/open-app-initative/commit/3881778) Add coverage for sampling, shape fitting and separate eraser settings.
- [985845a](https://github.com/wrsrsh/open-app-initative/commit/985845a) Reorder artwork in the gallery and refine brush response and connected fills.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenPinterest · Builds and verification

All six focused organizer checks passed. The latest full run matched 18 of 23 public previews. Most organizer states have no paired reference.

[Watch the recordings and download rankings on HUG-410](https://linear.app/taicu/issue/HUG-410) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openpinterest)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| pinterest-01 | 6/8 | 14/55 | 63.83 | 14/23 | 0/1 |
| pinterest-02 | 9/11 | 17/75 | 65.79 | 17/23 | 0/1 |
| pinterest-03 | 11/11 | 18/80 | 65.99 | 18/23 | 0/1 |
| pinterest-04 | 11/12 | 18/82 | 66.12 | 18/23 | 0/1 |
| pinterest-05 | 12/12 | 18/82 | 66.10 | 18/23 | 0/1 |
| pinterest-06 · retest | 6/6 | 1/30 | 59.52 | 1/23 | 0/1 |

### What changed

- **pinterest-06** The board transfer and undo checks include relaunch, section selection and duplicate handling. One of 30 states has a direct match, scoring 59.52.
- **pinterest-05** The grid and guest flow verified that the app frame was wider than it was tall in landscape. All 82 states aligned to the recording, and pin details no longer logged invalid dimensions. The missing reference frames are 005, 006, 007, 010 and 017.
- **pinterest-04** The large-text guest test failed because the built app allowed only portrait. The grid screenshot was still in portrait. The other 11 tests passed and the 18 paired states averaged 66.12.
- **pinterest-03** The setup, discovery, board and collage journeys passed. Five public preview screens have no direct equivalent. The draft at capture 061 is available as a still, with its unreliable video anchor excluded.
- **pinterest-02** 75 stills include 17 paired screens averaging 65.79. The missing steps in onboarding are 004, 005, 006, 007, 010 and 017. Only the reliable video timestamps are linked. The template tap and the saved collage tap did not open their editors.
- **pinterest-01** The filter reset and collage controls were unreachable by identifier. The other six tests passed. Seven feature tickets received reviewed clips.

### Source milestones

- [44b9c44](https://github.com/wrsrsh/open-app-initative/commit/44b9c44) Exercise board selection, sections and Undo after relaunch.
- [afb8f9f](https://github.com/wrsrsh/open-app-initative/commit/afb8f9f) Check privacy and duplicates before changing multiple boards.
- [51ba011](https://github.com/wrsrsh/open-app-initative/commit/51ba011) Review a board transfer and preserve one undo across launches.
- [f834878](https://github.com/wrsrsh/open-app-initative/commit/f834878) Allow both landscape directions and verify actual rotation before capturing the grid.
- [d36210f](https://github.com/wrsrsh/open-app-initative/commit/d36210f) Keep detail widths and image dimensions finite during navigation.
- [a789f5b](https://github.com/wrsrsh/open-app-initative/commit/a789f5b) Retain the open collage editor after an error and check recovery through a restart.
- [f34f039](https://github.com/wrsrsh/open-app-initative/commit/f34f039) Save a collage as one change. Keep the previous document when a write fails or references an unknown photo.
- [e93ce64](https://github.com/wrsrsh/open-app-initative/commit/e93ce64) Show progress during local saves. The recording uses a slow disk test setting so that this transient state can be inspected.
- [ef5c849](https://github.com/wrsrsh/open-app-initative/commit/ef5c849) Test invalid example addresses, an unwritable destination and recovery after a restart.
- [c16240e](https://github.com/wrsrsh/open-app-initative/commit/c16240e) Make the full card a tap target and isolate the preview from drawing gestures.
- [480220e](https://github.com/wrsrsh/open-app-initative/commit/480220e) Exercise the paused playback position after dragging the scrubber.
- [5f22bf4](https://github.com/wrsrsh/open-app-initative/commit/5f22bf4) Play an original animated poster and scrub its progress in Watch.
- [981f46f](https://github.com/wrsrsh/open-app-initative/commit/981f46f) Use distinct welcome photos and match interest images to their topic.
- [0df9897](https://github.com/wrsrsh/open-app-initative/commit/0df9897) Check playback timing and 18,432 display meter samples.
- [03a0faf](https://github.com/wrsrsh/open-app-initative/commit/03a0faf) Test product sheets, board persistence and caption edits after reopening.
- [884911f](https://github.com/wrsrsh/open-app-initative/commit/884911f) Begin from blank or with a template and edit each layer separately.
- [52af4ce](https://github.com/wrsrsh/open-app-initative/commit/52af4ce) Open a sample catalog product and save it to a chosen board.
- [cc79cc7](https://github.com/wrsrsh/open-app-initative/commit/cc79cc7) Check independent edits to template layers through undo, redo and saving.
- [2ab0103](https://github.com/wrsrsh/open-app-initative/commit/2ab0103) Verify transfer of an exact sampled shade into color search.
- [48746d8](https://github.com/wrsrsh/open-app-initative/commit/48746d8) Extract distinct colors from visible pixels.
- [74ed402](https://github.com/wrsrsh/open-app-initative/commit/74ed402) Test navigation, pause and resume from a creator’s post.
- [d3632b1](https://github.com/wrsrsh/open-app-initative/commit/d3632b1) Fit setup headings and let people pause Watch or open its creator.
- [3416473](https://github.com/wrsrsh/open-app-initative/commit/3416473) Sample colors and constrain pan and zoom to the selected image.
- [04ceb8d](https://github.com/wrsrsh/open-app-initative/commit/04ceb8d) Expose individual filter and collage controls and wait for the earlier sheet to close.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenMuse · Builds and verification

The latest phone run passed all 11 tests. All 68 captures are available as interaction evidence without a reference score.

[Watch the recordings and download rankings on HUG-419](https://linear.app/taicu/issue/HUG-419) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openmuse)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| muse-01 | 3/3 | 0/18 | — | Unpaired | Unmeasured |
| muse-02 | 3/3 | 0/18 | — | Unpaired | Unmeasured |
| muse-03 | 5/8 | 0/40 | — | Unpaired | Unmeasured |
| muse-04 | 11/11 | 0/68 | — | Unpaired | Unmeasured |

### What changed

- **muse-04** The 11 journeys were recorded on the phone. The saved boards and their interaction states are represented by 68 screenshots. No external reference images are paired.
- **muse-03** 40 captures include the audio draft surviving a permission denial and a relaunch. Ink export, nested boards, moving a card and restoring the zoom level passed. The board menu, workspace and search controls failed when a card extended beyond the canvas.
- **muse-02** Eighteen screenshots cover nested boards, ink, export, relaunched state, incoming cards and privacy controls on the compact phone. The two recorder clock jumps are excluded from contiguous excerpts.
- **muse-01** Three tests exercised the inbox, nested boards, drawing, export and privacy controls with 18 captures.

### Source milestones

- [dfab999](https://github.com/wrsrsh/open-app-initative/commit/dfab999) Place a page on the board and return to its source in a new test.
- [ebf8717](https://github.com/wrsrsh/open-app-initative/commit/ebf8717) Read and enlarge two pages with an original measurement diagram.
- [795993c](https://github.com/wrsrsh/open-app-initative/commit/795993c) Resolve quoted passages to their source through repeated excerpts.
- [0e61cca](https://github.com/wrsrsh/open-app-initative/commit/0e61cca) Show four original bird profiles in the notes and reading view.
- [f527bd3](https://github.com/wrsrsh/open-app-initative/commit/f527bd3) Draw the field guide bird with washes and individually testable pen strokes.
- [c124c83](https://github.com/wrsrsh/open-app-initative/commit/c124c83) Check cancellation and retention of a nonverbal sample. The sample cannot establish speech recognition quality.
- [67616d0](https://github.com/wrsrsh/open-app-initative/commit/67616d0) Select a recording from Files or the workspace and offer on-device transcription when available.
- [13a37d3](https://github.com/wrsrsh/open-app-initative/commit/13a37d3) Keep canvas hits inside the visible board and place navigation above it.
- [75f8c70](https://github.com/wrsrsh/open-app-initative/commit/75f8c70) Check speech support and preserve the edited text while a recording is open.
- [c8dfaf9](https://github.com/wrsrsh/open-app-initative/commit/c8dfaf9) Check caption recovery and closing an empty photo draft.
- [568c3b3](https://github.com/wrsrsh/open-app-initative/commit/568c3b3) Send a photo or a field illustration to the inbox or chosen board with a date and caption.
- [6c3ca82](https://github.com/wrsrsh/open-app-initative/commit/6c3ca82) Keep the original draft and board when an image import fails.
- [e192c4b](https://github.com/wrsrsh/open-app-initative/commit/e192c4b) Keep the last readable voice note after an interruption or denied recording request.
- [91c5177](https://github.com/wrsrsh/open-app-initative/commit/91c5177) Play and seek within draft and saved audio.
- [f386c21](https://github.com/wrsrsh/open-app-initative/commit/f386c21) Check 96,000 synthesized audio samples, the edited note and its saved waveform.
- [ffdaccb](https://github.com/wrsrsh/open-app-initative/commit/ffdaccb) Test the two-page PDF, cancelled import, page selection and a saved link after relaunch.
- [6e60660](https://github.com/wrsrsh/open-app-initative/commit/6e60660) Send the local example through the same import checks used by Files.
- [f408dc8](https://github.com/wrsrsh/open-app-initative/commit/f408dc8) Reject empty, oversized, directory and missing files without changing the current board.
- [5d1814d](https://github.com/wrsrsh/open-app-initative/commit/5d1814d) Move and resize cards at different scales and verify the restored viewport.
- [149d146](https://github.com/wrsrsh/open-app-initative/commit/149d146) Test 8,712 board positions including a return to saved zoom.
- [0a876a2](https://github.com/wrsrsh/open-app-initative/commit/0a876a2) Exercise board duplication, export and reopening the independent copy.
- [94ad6d2](https://github.com/wrsrsh/open-app-initative/commit/94ad6d2) Keep separate card edits in duplicated boards while sharing the original files.
- [e7603a2](https://github.com/wrsrsh/open-app-initative/commit/e7603a2) Fit deep board paths and test the switch values after relaunch. The earlier appearance capture did not prove either change was saved.
- [9a2fdea](https://github.com/wrsrsh/open-app-initative/commit/9a2fdea) Check boards, nested content and recovery with a temporary Swift build.
- [d6953d5](https://github.com/wrsrsh/open-app-initative/commit/d6953d5) Exercise board navigation, editing and restoration across launches.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenMercury · Builds and verification

All ten phone tests passed. The five public reference comparisons average 80.55. The review uses sample accounts and makes no external transfers.

[Watch the recordings and download rankings on HUG-428](https://linear.app/taicu/issue/HUG-428) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openmercury)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| mercury-01 | 3/5 | 5/25 | 77.13 | 5/5 | Unmeasured |
| mercury-02 | 7/7 | 5/39 | 77.90 | 5/5 | Unmeasured |
| mercury-03 | 10/10 | 5/52 | 80.55 | 5/5 | Unmeasured |

### What changed

- **mercury-03** The run recorded 52 states across the sample ledger, transfers, cards, statements and privacy controls. All five preview images have a corresponding local screen.
- **mercury-02** All 39 stills aligned with the video and all eight feature tickets have clips. The five comparable public preview images averaged 77.90. Transfer validation, double-entry balance changes, reconciliation after relaunch and dark appearance are included in the walkthrough.
- **mercury-01** The card and memo tests stopped early. Three other tests passed. All eight feature issues have an excerpt, including partial attempts.

### Source milestones

- [41369d6](https://github.com/wrsrsh/open-app-initative/commit/41369d6) Check holds, reverse transfers, organization boundaries and hidden balances across sessions.
- [77f3e5f](https://github.com/wrsrsh/open-app-initative/commit/77f3e5f) Add original welcome artwork and refine card and profile controls.
- [d414fb3](https://github.com/wrsrsh/open-app-initative/commit/d414fb3) Show posted and available balances on each side of the example transfer.
- [2361b76](https://github.com/wrsrsh/open-app-initative/commit/2361b76) Give linked cards, account summaries and statement views a shared privacy setting.
- [04227dd](https://github.com/wrsrsh/open-app-initative/commit/04227dd) Reconcile closing balances day by day and keep amount masking active on relaunch.
- [f0052f4](https://github.com/wrsrsh/open-app-initative/commit/f0052f4) Visit the six introductory pages and check the demo disclosure before opening the example ledger.
- [b33a487](https://github.com/wrsrsh/open-app-initative/commit/b33a487) Show original sample receipts, requests, account spaces and transfer summaries in the introduction.
- [51e7c89](https://github.com/wrsrsh/open-app-initative/commit/51e7c89) Open the selected day, filter pending items and inspect an individual receipt.
- [287497b](https://github.com/wrsrsh/open-app-initative/commit/287497b) Reconcile the example opening and closing balances with posted charges and separate holds.
- [c172554](https://github.com/wrsrsh/open-app-initative/commit/c172554) Keep the entire typed memo and present explicit decisions about the card status.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenLinear · Builds and verification

All 18 tests passed with 13 of 25 preview images matched, averaging 82.20. Later work on restoring workspace setup passed portable checks and awaits an iOS run.

[Watch the recordings and download rankings on HUG-437](https://linear.app/taicu/issue/HUG-437) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openlinear)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| linear-01 | 3/5 | 10/34 | 79.33 | 10/25 | 0/1 |
| linear-02 | 9/10 | 13/66 | 81.69 | 13/25 | 0/1 |
| linear-03 | 14/14 | 13/97 | 81.73 | 13/25 | 0/1 |
| linear-04 | 14/15 | 13/109 | 81.89 | 13/25 | 0/1 |
| linear-05 | 15/15 | 13/118 | 82.27 | 13/25 | 0/1 |
| linear-06 | 18/18 | 13/123 | 82.20 | 13/25 | 0/1 |

### What changed

- **linear-06** The recording covers 123 local states. Thirteen matched a preview image. The nine issue clips predate draft recovery and the starter guide changes.
- **linear-05** The return path and all Inbox choices passed in 118 recorded states. Each of the 13 paired previews was matched. The setup sequence is still incomplete against the 25-image preview.
- **linear-04** The route back through setup failed while checking the retained workspace and region. The other 14 tests passed. The recording retains 109 states for comparison.
- **linear-03** The pinned view now opens Display and shows the board. Restoring drafts, previewing project updates, managing dependencies and customizing tabs also passed. Nine feature tickets have recordings and stills.
- **linear-02** All 66 screenshots aligned and all eight feature tickets have excerpts. The board check stopped after reopening the saved project view. The twelve missing reference states include account and onboarding screens.
- **linear-01** Three tests passed. Project navigation and the combined issue, comment and filter case stopped early.

### Source milestones

- [aff7e41](https://github.com/wrsrsh/open-app-initative/commit/aff7e41) Add independent starter checks and map guide recordings.
- [46c849d](https://github.com/wrsrsh/open-app-initative/commit/46c849d) Reopen the starter checklist and example lesson from settings.
- [a768e54](https://github.com/wrsrsh/open-app-initative/commit/a768e54) Preserve manual starter edits during recovery.
- [eab195c](https://github.com/wrsrsh/open-app-initative/commit/eab195c) Add tests for pausing, resuming or discarding unfinished setup.
- [29cd75d](https://github.com/wrsrsh/open-app-initative/commit/29cd75d) Resume setup from the welcome screen.
- [2465735](https://github.com/wrsrsh/open-app-initative/commit/2465735) Recover saved workspace setup and reject stale drafts.
- [9a98b4f](https://github.com/wrsrsh/open-app-initative/commit/9a98b4f) Persist each accepted workspace and starter edit before the Inbox opens.
- [352d559](https://github.com/wrsrsh/open-app-initative/commit/352d559) Check all notification choices including disabling both updates.
- [2007bed](https://github.com/wrsrsh/open-app-initative/commit/2007bed) Keep the Inbox preview consistent with the notification choices.
- [06a7e7f](https://github.com/wrsrsh/open-app-initative/commit/06a7e7f) Edit or remove a local reminder and check it again after reopening.
- [eefa5b1](https://github.com/wrsrsh/open-app-initative/commit/eefa5b1) Merge repeated reminders without losing snoozed comments.
- [d19fa20](https://github.com/wrsrsh/open-app-initative/commit/d19fa20) Restore assignment defaults at the end of the settings exercise.
- [f960312](https://github.com/wrsrsh/open-app-initative/commit/f960312) Reverse a sample review and check update settings.
- [8d2d0eb](https://github.com/wrsrsh/open-app-initative/commit/8d2d0eb) Check setup choices and connecting sample teammates to example reviews.
- [e1382e2](https://github.com/wrsrsh/open-app-initative/commit/e1382e2) Walk through local region selection with fictional profiles and example codes.
- [7ce7dc3](https://github.com/wrsrsh/open-app-initative/commit/7ce7dc3) Return to a moved issue through its new status and update visible counts.
- [2382759](https://github.com/wrsrsh/open-app-initative/commit/2382759) Inspect sample pull requests and revise preferences without issuing invitations.
- [78e16e1](https://github.com/wrsrsh/open-app-initative/commit/78e16e1) Retain issue order and the active assignment filter across compatible statuses.
- [5ced600](https://github.com/wrsrsh/open-app-initative/commit/5ced600) Preview dates for the chosen region and preserve custom prefixes through workspace setup.
- [c1ae619](https://github.com/wrsrsh/open-app-initative/commit/c1ae619) Validate automatic and custom issue prefixes independently of workspace names.
- [e94783c](https://github.com/wrsrsh/open-app-initative/commit/e94783c) Check cancellation, filters, assignment and the reopened first issue.
- [45d2675](https://github.com/wrsrsh/open-app-initative/commit/45d2675) Edit, assign and order local starter issues from the active list.
- [6ae2a17](https://github.com/wrsrsh/open-app-initative/commit/6ae2a17) Verify setup changes through trial and status previews.
- [6b853bc](https://github.com/wrsrsh/open-app-initative/commit/6b853bc) Preserve answers through a reversible setup and compare workspace themes.
- [f95f290](https://github.com/wrsrsh/open-app-initative/commit/f95f290) Keep draft, comment and reaction state with each project update.
- [3462119](https://github.com/wrsrsh/open-app-initative/commit/3462119) Compose, edit or remove a project update comment.
- [eb07a0d](https://github.com/wrsrsh/open-app-initative/commit/eb07a0d) Exercise independent team drafts and tab reordering.
- [1c9b014](https://github.com/wrsrsh/open-app-initative/commit/1c9b014) Select an unfinished issue and keep project choices with the correct team.
- [b8f8bbe](https://github.com/wrsrsh/open-app-initative/commit/b8f8bbe) Retain each draft ID and reject duplicate issue creation.
- [0ff5f06](https://github.com/wrsrsh/open-app-initative/commit/0ff5f06) Present pinned views at full height, check dismissal and place the nested Display control beside the filters.
- [e2a48c4](https://github.com/wrsrsh/open-app-initative/commit/e2a48c4) Verify sub-issues, saved views, triage and archive recovery.
- [0d7845e](https://github.com/wrsrsh/open-app-initative/commit/0d7845e) Pin grouped issue views and reopen them on other navigation surfaces.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.

## OpenDuolingo · Builds and verification

Across the full run and two first-use retries, all 64 reference images and three ordered flows have evidence. Each permission prompt required a fresh device. The full run alone covered 62 images and one flow.

[Watch the recordings and download rankings on HUG-367](https://linear.app/taicu/issue/HUG-367) · [Browse the source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openduolingo)

### Build history

| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |
| --- | --- | --- | --- | --- | --- |
| duolingo-01 | 5/7 | 63/86 | 78.93 | 63/64 | 2/3 |
| duolingo-02 · retest | 0/2 | 0/10 | — | — | — |
| duolingo-03 · retest | 2/2 | 0/21 | — | — | — |
| duolingo-04 · retest | 1/1 | 18/18 | 78.04 | 18/64 | 1/3 |
| duolingo-05 | 15/15 | 62/138 | 79.03 | 62/64 | 1/3 |
| duolingo-06 · retest | 1/1 | 24/24 | 79.33 | 24/64 | 1/3 |
| duolingo-07 · retest | 1/1 | 18/18 | 79.29 | 18/64 | 1/3 |

### What changed

- **duolingo-07** The quick onboarding retry passed on a second fresh simulator. All 18 images were paired, including the notification prompt at step 040, averaging 79.29.
- **duolingo-06** The classic onboarding retry passed on a fresh simulator. It captured all 24 steps in order, including the notification prompt at step 022. The mean score was 79.33.
- **duolingo-05** The 138 captures cover the learning path, store, lesson choices and practice. Two notification prompts, preview numbers 022 and 040, were absent. They remain unscored until captured on fresh devices.
- **duolingo-04** A clean device showed the real system alert during the quick start. The test declined notifications and continued to the course. All 18 frames were paired, including the missing permission prompt. The quick flow finished in order with 78.04 mean frame similarity.
- **duolingo-03** Both tests passed. All 21 captures aligned, including finishing the lesson, reviewing the missed word and completing placement. Three clips show these exercises. They have no matching public reference images.
- **duolingo-02** Both exercises accepted the word order before stopping at the transition. Both crash reports identified ExercisePage.tile. These 10 exercise frames have no corresponding public previews.
- **duolingo-01** Five of seven tests passed. The selected tile could not be reached individually and placement stopped before the next prompt. The recording has 86 screenshots. Seven of eight feature issues have reviewed clips.

### Source milestones

- [00038b8](https://github.com/wrsrsh/open-app-initative/commit/00038b8) Look for the real system prompt and verify lesson choices before and after selection.
- [dba63fd](https://github.com/wrsrsh/open-app-initative/commit/dba63fd) Keep the labels of outgoing word tiles with the correct question and ignore taps on retired exercises.
- [95adc66](https://github.com/wrsrsh/open-app-initative/commit/95adc66) Check that an incomplete sentence keeps the Check button disabled and wait for feedback.
- [96e5026](https://github.com/wrsrsh/open-app-initative/commit/96e5026) Keep selected words independently accessible in the sentence builder.

### How to read these results

Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.

Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score.
