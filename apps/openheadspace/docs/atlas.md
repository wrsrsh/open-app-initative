# OpenHeadspace

## Product and source record

This is an independent iPhone implementation of the navigation, interaction patterns and visual language observed in the Headspace iOS archive. It uses original drawings, a local catalog and synthetic narration. It has no Headspace account access, subscription connection, therapist service, live support, or hosted conversation model.

| Item | Record |
|---|---|
| Original | [Headspace, Sleep & Meditation on the US App Store](https://apps.apple.com/us/app/headspace-sleep-meditation/id493145008) |
| Creator | Headspace Inc. Founders Andy Puddicombe and Richard Pierson started the business in London in 2010. See the [Headspace history](https://organizations.headspace.com/ginger-is-now-part-of-headspace) and [UK collection](https://www.headspace.com/collections/uk-collection). |
| Original listing | Store ID 493145008, bundle `com.getsomeheadspace.headspace`. The [saved listing](../references/listing.json) records 8.44.1, released December 8, 2026, and iOS 15.6 as its minimum. |
| Design evidence | [Headspace iOS, November 2026 screens](https://mobbin.com/apps/headspace-ios-28986bf8-81b2-4af0-84df-b5654a8c98f9/baf23bc5-821b-4c23-ab00-b2131518aaf4/screens) and [flows](https://mobbin.com/apps/headspace-ios-28986bf8-81b2-4af0-84df-b5654a8c98f9/baf23bc5-821b-4c23-ab00-b2131518aaf4/flows) |
| Local target | `OpenHeadspace`, bundle `org.openapps.OpenHeadspace`, iOS 26, SwiftUI using Swift 5 language mode, in the root Xcode project. |
| Evidence index | [All 240 screen URLs](../references/screens.json) · [59 flow URLs](../references/flows.json) · [Image-to-flow associations](../references/flow-frames.json) · [Export dimensions and SHA-256 hashes](../references/mobbin/export.json) |
| Delivery plan | [Six milestones and 26 acceptance checklists](issues.json) · [Capture map](pairs.json) · [UI suite](../UITests/OpenHeadspaceUITests.swift) |

The store listing is a separate publication from the November design archive. No assumption ties every archived screenshot to the December executable. The observations below come from rendered screens, user-visible behavior, public product writing and support pages. The app does not link against the original binary. Licensed captures remain outside the target and are linked for authorized reviewers. Hosted authentication and intake screens include sensitive fields, so the descriptions deliberately omit their values.

## Design intent

Apple’s [Behind the Design interview](https://developer.apple.com/news/?id=fkfnhq8u) describes a deliberate effort to make meditation approachable and reduce the number of initial decisions. A first practice should be easy to start. Today answers what to try now, while Explore supports a more deliberate search for a practice. Headspace’s [product overview](https://www.headspace.com/about-us) and [App Store description](https://apps.apple.com/us/app/headspace-sleep-meditation/id493145008) place that original practice alongside sleep, reflection and other support services.

The archive contains three overlapping navigational designs. [Screen 032](#screen-032) presents a three-tab layout. [Screen 021](#screen-021) includes Care alongside Today, Explore and the personal tab. [Screen 028](#screen-028) adds Ebb. The prototype makes all five destinations consistently available after first run. It uses the newer cloud header, pale capsule shortcuts and floating tab group, while keeping earlier paths to favorites, activity history and profile settings. This choice makes the route inventory stable during testing.

### Visual system

| Layer | Observed role | Local implementation |
|---|---|---|
| Structure | Large breathing space around one action, followed by denser content after scrolling | Typically 24-point page gutters, a fixed lower action on task pages and a compact back control on detail routes |
| Typography | Friendly sans-serif with rounded counters, bold titles, quieter captions and controlled line length | [DM Sans](https://github.com/google/fonts/tree/af0704e25dfad3e8999a2955cbbdfa2b28099617/ofl/dmsans) Regular, Medium and Bold. [SIL Open Font License](../Sources/Resources/OFL.txt). Relative text styles are defined in [Illustrations.swift](../Sources/Illustrations.swift). |
| Neutral surfaces | White backgrounds and slightly warm, rounded cards keep the color concentrated on activities | Ink `#29282C`, card `#F8F4F2`, paper `#FFFDFC`, action blue `#0061E8` |
| Illustrations | Flat silhouettes, broad arcs, small eyes and expressive shapes with few outlines | [Illustrations.swift](../Sources/Illustrations.swift) crops a 360 × 240 drawing board around its center. [Skies.swift](../Sources/Skies.swift) draws adaptive scenes for launch, Today, course detail, breathing and playback. |
| Meditation | A stack of golden hills fills the stage. One central transport control dominates small peripheral actions | Yellow `#FFBC05` through `#FFD000` and `#FFE452` to orange `#FF8219`. An optional motion phase follows the active player. |
| Sleep | Dark indigo replaces bright warm colors on bedtime screens | Midnight `#070A29` and card `#191D46` extend through the story library, audio view and wind-down picker. |
| Reflection | Soft pink and orange gradients distinguish the private composer from ordinary lists | An original face, local text prompts, paper-colored answer bubbles and a high-contrast send control |
| Care | Blue introductions give way to yellow dashboard headers and more conventional white forms | Every sample page uses a fictional profile and clear preview language. Calendar slots, filters, cancellations and persistence are local. |

Motion is tied to state. A timer drives breath cycles and captions, selected controls change before a modal dismisses, and the next daily card expands when a session completes. Stage motion can be reduced without stopping the underlying clock. A video in the reference is not evidence that an original replacement animation has the same motion. Verify timing and skip behavior separately from the still-frame score.

## How to inspect the implementation

### First visit

[WelcomeRoot and Introduction](../Sources/OpenHeadspace.swift) transition from the mark through a breathing illustration into profile entry. Explore first starts a short breathing exercise and a read-only Today preview. Start practicing opens all free activities. [Profile setup](../Sources/LocalProfile.swift) offers a sample or a local label, optional names and a storage acknowledgement. The selected weekly or monthly review period appears beside activity history. Two short benefit pages precede goal selection, a content summary and a free-plan preview. Notifications are optional. Choosing to defer reaches the exercise without asking iOS for permission.

The initial exercise starts only after Begin. Its first direction lasts 2.8 seconds, followed by three eight-second cycles and a brief end state. The close button bypasses the exercise. Returning users with a valid journal go straight to Today after launch. A saved signed-out state requires an explicit local reopen. A failed journal read offers recovery before any overwrite.

### Daily practice and discovery

[Discovery.swift](../Sources/Discovery.swift) selects the first uncompleted daily item in the local calendar. Three featured exercises cover a meditation, a morning story and a short breathing activity. A completion changes its marker and the next item expands. An explicitly selected row can be revisited. The activity shelf, favorites and downloads have different semantics.

| Surface | What adds an item | What removes it |
|---|---|---|
| Recent | Beginning playback moves the practice to the front | Clear recent sessions |
| Favorites | Heart in a menu or detail hero | The same heart control |
| Downloads | Verify and pin a bundled practice or course from its detail page | Unpin or confirm Clear all downloads |
| Activity History | A playback timeline reaches the end | Confirm Clear activity history |
| Jump back in | An interrupted practice has a saved offset and no open player | Resume or replace the practice, then finish it |
| Course progress | A completed playback carries the course identifier | Clearing activity history. Leaving the course only removes active enrollment. |

The four Explore topic buttons open Meditate, Sleep, Move and Focus. A collection list also links breathing, the wake-up activity and podcasts. Searching covers topic, type, title, description and course title with case-insensitive matching. A maximum of six recent query terms is retained. [Course details](../Sources/Details.swift) offer explicit numbered lessons, guide choice, duration, favorites and offline pins. [Headspace’s session replay guidance](https://help.headspace.com/hc/en-us/articles/115008124107-Can-I-go-back-and-re-do-sessions-I-ve-already-completed) informed the replay path. The open implementation permits selecting lessons out of order.

[Programs.swift](../Sources/Programs.swift) distinguishes a program overview, three parts, an active session, a smaller sequence of later practices, and a leave confirmation. One selected course or program is emphasized on Today. The same catalog supports a two-episode original show, **Open Radio**, with individual playback controls.

### A guide to the first evening

After joining the sleep program, open the portrait above the first practice. Lily introduces a quiet place to sit. Tap the picture to reveal playback controls. Pause or drag the playhead to hear a phrase again. Closed captions follow the playhead, with an independent transcript available while paused. Returning to the program leaves the first practice unplayed. Starting the practice ends the film before the session audio begins. The introduction earns no minutes or course credit.

[EveningIntroduction.swift](../Sources/EveningIntroduction.swift) plays a ten-second portrait movie made for this project. The illustrated guide, hair, sweater, mug, sofa, window and lamp are three-dimensional objects animated in [render_intro.py](../tools/render_intro.py). The virtual camera moves forward as the guide speaks. Two original voice clips from the unwind session drive the facial animation. The [poster](../Sources/Resources/EveningPoster.jpg) comes from the first frame of the [movie](../Sources/Resources/EveningIntro.mp4). The character is fictional.

To rebuild, use Python with Blender’s bpy 5.3.1 package and FFmpeg. Run `python tools/render_intro.py /tmp/guide --width 720 --samples 20` from this app directory. Add `--resume` to reuse previously rendered frames. Run `python tools/verify_intro.py /tmp/guide` before copying the two media files to Sources/Resources. Verification decodes both streams, checks all 200 video timestamps, compares both parts of the narration with their original cue times, and inspects the 500-pixel poster.

### Playback, sleep and audio provenance

[MorningFilm.swift](../Sources/MorningFilm.swift) renders an original two-part story with a moving sun, reflected light on water, and a blue glass projecting a patch of color onto a wooden table. The playhead drives the projection and the final moving leaf pattern. The same drawing can be paused, scrubbed or advanced with the chapter buttons. The independent [application icon](../Sources/Resources/Assets.xcassets/AppIcon.appiconset/OpenHeadspace.png) is a 1024-pixel opaque sRGB render of the [original vector drawing](../tools/render_icon.swift).

[PracticePlayer.swift](../Sources/PracticePlayer.swift) coordinates the background bed and spoken clips. An uptime-based clock continues independently of view redraws. A 0.1-second pulse refreshes visible progress and starts the appropriate narration cue. Pausing, changing the output route, seeking or changing narration updates the recording at the corresponding timeline offset. A progress snapshot includes the practice, course, duration, guide, backing track, current position and listening time. Periodic saves are spaced at eight seconds while playing, with additional saves on explicit interactions.

The original catalog in [Library.swift](../Sources/Library.swift) contains **29 practices**, including **23 narrated scripts**, **six music or ambient sessions**, three courses and three programs. Two English voice renders provide different timing for the same 207 text cues. Six procedurally composed 40-second backgrounds loop under those cues or stand alone. Long sessions distribute silent intervals across the narration. A sleepcast leaves most of its later timeline to ambient sound. An eight-hour soundscape loops its original audio bed. [Audio verification](../Sources/AudioIntegrity.swift) checks the selected track set against [a build-time manifest](../tools/audio_manifest.py) before saving an offline pin. For example, missing alternate narration prevents saving the item. The length picker uses a pending selection until Apply. The static media checks below verify decoded files and schedules. They do not establish actual device output, pitch, perceived loop quality, interruption fidelity or sleep timer accuracy.

The [official Sleep description](https://help.headspace.com/hc/en-us/articles/360009450353-What-is-Sleep-by-Headspace) supports the Explore route. The selected Mobbin archive lacks a complete standalone sleepcast journey. The local dark library, story, timer and mixer have their own supplemental captures instead of forced pairings with unrelated screens.

| Asset | Evidence and reproduction |
|---|---|
| Spoken content | [Original scripts](../tools/practices.txt) · [First cue schedule](../Sources/Resources/narration.json) · [Second cue schedule](../Sources/Resources/alternate.json) |
| Voice models | [LJ Speech model card](https://huggingface.co/rhasspy/piper-voices/blob/v1.0.0/en/en_US/ljspeech/medium/MODEL_CARD) · [LJ Speech dataset](https://keithito.com/LJ-Speech-Dataset/) · [Norman model card](https://huggingface.co/rhasspy/piper-voices/blob/main/en/en_US/norman/medium/MODEL_CARD). The model cards describe public-domain source datasets. No Headspace voice recordings are used. |
| Rendering tools | [make_audio.py](../tools/make_audio.py) uses Piper TTS 1.9.1 and NumPy 2.5.5 in an isolated Python 3.12 environment. FFmpeg encodes mono AAC at 22,050 Hz and 64 kbps. The app packages only rendered local media, cue manifests and fonts with their license. |
| Representative narration | [Perspective, Lily](../Sources/Resources/voice_perspective_00.m4a) · [Perspective, Norman](../Sources/Resources/alternate_perspective_00.m4a) · [Harbor story opening](../Sources/Resources/voice_harbor_00.m4a) |
| Ambient tracks | [Morning bells](../Sources/Resources/bed_dawn.m4a) · [Waves](../Sources/Resources/bed_tide.m4a) · [Rainfall](../Sources/Resources/bed_rain.m4a) · [Starlight](../Sources/Resources/bed_night.m4a) · [Forest keys](../Sources/Resources/bed_grove.m4a) · [Soft strings](../Sources/Resources/bed_haze.m4a) |

For regeneration, keep each ONNX file adjacent to its matching `.onnx.json` configuration outside the app target. Pass the LJ Speech medium model followed by the Norman medium model to `tools/make_audio.py`. With no arguments it regenerates just the instrumental beds. The first rendered input models had MD5 digests `109d552e9dd78d92d1169a7edd6de38d` and `829cea515dc724d694b83b71e8083f9f` respectively. These values identify the inputs. Rendering is probabilistic, so expect binary changes.

[verify_audio.py](../tools/verify_audio.py) independently checks catalog membership, script identity, duplicate filenames, the shortest supported timeline for each voice and the actual decoded payloads. The December 13, 2026 run decoded **420 AAC assets**, comprising 414 narration clips and six ambient beds, totaling 1,560.28 seconds of unique files. Per-file normalized peak amplitudes ranged from 0.383 to 0.801. All scheduled clips fit the shortest associated session.

### Reflections and sample Care

Headspace describes its original Ebb service in its [product help article](https://help.headspace.com/hc/en-us/articles/29918704767131-What-is-Ebb). The [independent composer](../Sources/Ebb.swift) uses three predetermined prompts. It selects a suggested practice by matching local keywords in submitted text. Optional microphone use requires support for on-device English recognition and an explicit authorization path. Unsupported devices can type instead. The app stores submitted text, response feedback and a separate optional voice rating in the private journal. Cancel abandons a starting session. Stop keeps an editable draft. The automated sample shows the controls with the microphone off. It writes no recorded voice files. Speech output uses a system synthesizer and is independently opt-in.

[Care.swift](../Sources/Care.swift) and [Scheduling.swift](../Sources/Scheduling.swift) demonstrate a registration, a local calendar, optional search filters, an illustrated fictional profile, a nine-step review, a sample payment toggle and cancellation. The demonstration accepts no real member number, billing card, signature or provider credentials. Its optional iCalendar export creates a file for user review. No live appointment or provider call is made. Support uses an offline FAQ. The user can preview an included illustration or a photo they explicitly select with the system picker. Only a small thumbnail is held while viewing the conversation. There is no upload destination.

### Progress, settings and privacy

[Profile.swift](../Sources/Profile.swift) derives average length, minutes, completed-session count, a day-based streak, a recent list and a date-grouped history. Seeking advances the playback position but does not add skipped seconds to listening time. Completing a practice by seeking to the end does produce a completion record. This behavior is intentionally exercised by the accelerated UI test, so its resulting minutes should be interpreted separately from the reference duration.

The progress card offers two personal check-in forms, with seven or ten original questions. The chart visualizes the latest answer pattern in each local month. A separate mood note accepts an optional text entry. The forms do not reproduce a clinical test or issue diagnostic interpretations. [Settings.swift](../Sources/Settings.swift) covers name and avatar editing, goal selection, notification scheduling, navigation language, downloads, accessibility, privacy information and local logout. Only navigation and selected interface labels are translated. The optional share action presents an original breathing practice and makes no commercial referral.

[Sleep Nudges](../Sources/SleepNudges.swift) requests read-only access to sleep analysis when the switch is on and Save is tapped. The [clock calculation](../Sources/SleepWindow.swift) reads the past seven days once, combines overlaps, tolerates up to 45 minutes between segments and picks the longest qualifying episode in each noon-to-noon window. It ignores episodes with less than 90 minutes of sleep and suggests half an hour before the median start, rounded to a five-minute mark. These are interface design choices. No clinical interpretation is offered.

The user reviews or edits the time before authorizing a local reminder. Only the chosen time and reminder preference persist. Missing or unreadable data leaves existing reminders untouched. Disconnect cancels the wind-down reminder. Permission is managed separately in the Health app. Logout cancels all reminders. The test build substitutes a labeled clock example or an empty result and suppresses real permission prompts. A signed device is still needed to verify authorization, delivery and revocation. See [Apple’s authorization guidance](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data).

[Journal.swift](../Sources/Journal.swift) persists the local journal atomically in Application Support, with iOS file protection until first authentication and exclusion from device backups. Logout retains the journal and cancels reminders. A separate opt-in Profile Lock uses [device owner authentication](https://developer.apple.com/documentation/localauthentication/lapolicy/deviceownerauthentication) at launch, after backgrounding and on profile reentry. It guards the app interface. The journal uses iOS file protection. Review access denial, cancellation and recovery on a passcode-enabled device. Clearing the profile requires confirmation and resets local state. The debug-only UI test journal is separate from the normal one. No production credentials are required to capture these flows.

## Validation and evidence handling

- Compare with the [retained screenshot identifiers](pairs.json). Each named attachment uses `XCTAttachment(screenshot:)` and `keepAlways`. In the [UI suite](../UITests/OpenHeadspaceUITests.swift), each test resets only its dedicated journal unless explicitly testing relaunch.
- Simulator execution belongs on the AWS Mac. This workspace’s checks used the iPhoneOS SDK for Swift type checking and decoded the local media with FFmpeg. These checks cannot verify sheet animation, touch routing, rendering, background playback or hardware permission dialogs.
- Compare safe-area alignment, typographic baselines, action position, tab state and selected control before any aggregate score. Treat the Mobbin attribution strip and device chrome as separate from the layout under test. Keep raw and cropped comparisons distinct.
- Record the complete motion of timed exercises, voice and length changes, minimizing, a program leave, Care preview and local deletion. Retain original comparison metadata with the build identifier. Never infer an animation or audio match from a still frame.
- For manual device review, verify VoiceOver focus and slider adjustment, Dynamic Type, Increase Contrast, Reduce Motion, permission denial, headphones disconnecting, background playback, interruption recovery, sleep timer expiry and notification scheduling across calendar changes.
- The reference directory is an authorized local evidence cache. The direct Mobbin links below remain useful when a reviewer has no checkout of that cache. Source and generated local media are kept separate from the screenshots. Attach synthetic test data only to public-facing artifacts.

From the repository root, run the following static checks with Python 3.10 or newer, FFmpeg and the selected Xcode developer tools. The atlas renderer also verifies every note and every flow association.

```sh
python3 apps/openheadspace/tools/verify_audio.py
python3 apps/openheadspace/tools/render_atlas.py
xcrun --sdk iphoneos swiftc -target arm64-apple-ios26.0 -typecheck apps/openheadspace/Sources/*.swift
xcrun --sdk iphoneos swiftc -target arm64-apple-ios26.0 -typecheck \
  -F "$(xcode-select -p)/Platforms/iPhoneOS.platform/Developer/Library/Frameworks" \
  -I "$(xcode-select -p)/Platforms/iPhoneOS.platform/Developer/usr/lib" \
  apps/openheadspace/UITests/*.swift
```

The following appendix is generated from [individually written screen notes](../tools/observations.txt), version-specific screen links and captured flow associations. The four classifications let reviewers distinguish tested interface targets from reference-only features.

<!-- screen and flow index, generated by tools/render_atlas.py -->

## Capture inventory

The archive contains **240 frames across 59 named flows**. The UI suite defines **285 comparison attachments** for 240 distinct frames and 10 additional local-only captures. Only exported results establish which tests ran or passed.

| Classification | Screen notes | Meaning |
|---|---:|---|
| Native | 82 | The control and corresponding behavior exist in the local implementation. |
| Adapted | 87 | An original asset, different transition or limited data source changes the behavior or presentation. |
| Preview | 71 | A fictional local process demonstrates the interaction with no service transaction. |
| Reference | 0 | The captured state is documented without a corresponding live feature. |

These classifications describe source coverage. They make no claim about pixel similarity or service parity.

### Defined checkpoints

| UI test | Indexed frames | Supplemental captures |
|---|---|---|
| testCareSampleJourney | [028](#screen-028) · [114](#screen-114) · [115](#screen-115) · [116](#screen-116) · [122](#screen-122) · [123](#screen-123) · [124](#screen-124) · [125](#screen-125) · [126](#screen-126) · [127](#screen-127) · [128](#screen-128) · [129](#screen-129) · [130](#screen-130) · [131](#screen-131) · [132](#screen-132) · [133](#screen-133) · [134](#screen-134) · [135](#screen-135) · [136](#screen-136) · [137](#screen-137) · [117](#screen-117) · [175](#screen-175) · [177](#screen-177) · [137](#screen-137) · [138](#screen-138) · [139](#screen-139) · [140](#screen-140) · [141](#screen-141) · [142](#screen-142) · [148](#screen-148) · [149](#screen-149) · [150](#screen-150) · [151](#screen-151) · [152](#screen-152) · [153](#screen-153) · [143](#screen-143) · [144](#screen-144) · [145](#screen-145) · [146](#screen-146) · [147](#screen-147) · [154](#screen-154) · [155](#screen-155) · [157](#screen-157) · [159](#screen-159) · [161](#screen-161) · [164](#screen-164) · [167](#screen-167) · [165](#screen-165) · [156](#screen-156) · [158](#screen-158) · [160](#screen-160) · [162](#screen-162) · [163](#screen-163) · [166](#screen-166) · [168](#screen-168) · [169](#screen-169) · [170](#screen-170) · [171](#screen-171) · [172](#screen-172) · [173](#screen-173) · [174](#screen-174) · [118](#screen-118) · [182](#screen-182) · [119](#screen-119) · [120](#screen-120) · [121](#screen-121) · [183](#screen-183) · [184](#screen-184) · [185](#screen-185) · [186](#screen-186) · [187](#screen-187) · [175](#screen-175) · [176](#screen-176) · [177](#screen-177) · [179](#screen-179) · [180](#screen-180) · [181](#screen-181) · [117](#screen-117) · [178](#screen-178) | — |
| testCollectionsAndPrograms | [032](#screen-032) · [067](#screen-067) · [073](#screen-073) · [074](#screen-074) · [075](#screen-075) · [076](#screen-076) · [077](#screen-077) · [078](#screen-078) · [079](#screen-079) · [080](#screen-080) · [081](#screen-081) · [082](#screen-082) · [083](#screen-083) · [068](#screen-068) · [069](#screen-069) · [084](#screen-084) · [085](#screen-085) · [086](#screen-086) · [087](#screen-087) · [088](#screen-088) · [089](#screen-089) | `sleep-guide-caption`, `sleep-guide-transcript` |
| testCourseProgressAndReplay | [037](#screen-037) · [045](#screen-045) · [046](#screen-046) · [047](#screen-047) · [048](#screen-048) · [049](#screen-049) · [054](#screen-054) · [055](#screen-055) · [050](#screen-050) · [051](#screen-051) · [052](#screen-052) | — |
| testDailyActivitiesAndCompletion | [019](#screen-019) · [022](#screen-022) · [023](#screen-023) · [024](#screen-024) · [025](#screen-025) · [026](#screen-026) · [036](#screen-036) · [037](#screen-037) · [038](#screen-038) · [027](#screen-027) · [059](#screen-059) · [060](#screen-060) · [061](#screen-061) · [062](#screen-062) · [063](#screen-063) · [064](#screen-064) · [065](#screen-065) · [066](#screen-066) · [028](#screen-028) · [029](#screen-029) · [030](#screen-030) · [031](#screen-031) · [196](#screen-196) · [207](#screen-207) · [208](#screen-208) | — |
| testDailyRecommendations | [031](#screen-031) · [029](#screen-029) · [030](#screen-030) · [069](#screen-069) · [235](#screen-235) | — |
| testExploreAndSearch | [209](#screen-209) · [235](#screen-235) · [032](#screen-032) · [067](#screen-067) · [070](#screen-070) · [071](#screen-071) · [072](#screen-072) · [047](#screen-047) · [050](#screen-050) · [209](#screen-209) · [236](#screen-236) | — |
| testLocalPlanAndLogout | [211](#screen-211) · [209](#screen-209) · [210](#screen-210) · [213](#screen-213) · [217](#screen-217) · [218](#screen-218) · [219](#screen-219) · [220](#screen-220) · [216](#screen-216) · [221](#screen-221) · [212](#screen-212) · [237](#screen-237) · [222](#screen-222) · [238](#screen-238) · [239](#screen-239) · [240](#screen-240) · [032](#screen-032) | — |
| testOfflineSupportAndAttachment | [183](#screen-183) · [184](#screen-184) · [185](#screen-185) · [186](#screen-186) · [187](#screen-187) · [188](#screen-188) · [189](#screen-189) | — |
| testOnboarding | [001](#screen-001) · [002](#screen-002) · [003](#screen-003) · [004](#screen-004) · [005](#screen-005) · [006](#screen-006) · [007](#screen-007) · [008](#screen-008) · [009](#screen-009) · [010](#screen-010) · [011](#screen-011) · [012](#screen-012) · [013](#screen-013) · [014](#screen-014) · [015](#screen-015) · [016](#screen-016) · [017](#screen-017) · [018](#screen-018) · [019](#screen-019) · [022](#screen-022) · [023](#screen-023) · [024](#screen-024) | — |
| testPersonalCheckIn | [028](#screen-028) · [190](#screen-190) · [191](#screen-191) · [192](#screen-192) · [198](#screen-198) · [199](#screen-199) · [201](#screen-201) · [200](#screen-200) · [202](#screen-202) · [195](#screen-195) · [193](#screen-193) · [194](#screen-194) · [195](#screen-195) · [196](#screen-196) · [203](#screen-203) · [204](#screen-204) · [205](#screen-205) · [206](#screen-206) · [197](#screen-197) | `sleep-suggestion` |
| testProfileSettings | [211](#screen-211) · [209](#screen-209) · [213](#screen-213) · [214](#screen-214) · [215](#screen-215) · [216](#screen-216) · [223](#screen-223) · [224](#screen-224) · [225](#screen-225) · [226](#screen-226) · [227](#screen-227) · [228](#screen-228) · [229](#screen-229) · [230](#screen-230) · [231](#screen-231) · [232](#screen-232) · [233](#screen-233) · [234](#screen-234) | — |
| testQuickPlan | [017](#screen-017) · [020](#screen-020) · [021](#screen-021) | — |
| testReflection | [028](#screen-028) · [090](#screen-090) · [091](#screen-091) · [095](#screen-095) · [096](#screen-096) · [097](#screen-097) · [098](#screen-098) · [099](#screen-099) · [100](#screen-100) · [102](#screen-102) · [101](#screen-101) · [103](#screen-103) · [092](#screen-092) · [093](#screen-093) · [094](#screen-094) · [104](#screen-104) · [105](#screen-105) · [111](#screen-111) · [112](#screen-112) · [113](#screen-113) · [106](#screen-106) · [107](#screen-107) · [108](#screen-108) · [109](#screen-109) · [110](#screen-110) | — |
| testSleep | — | `sleep-library`, `sleep-harbor`, `sleep-player`, `sleep-timer`, `sleep-mixer` |
| testSleepControls | — | `sleep-no-readings`, `sleep-disconnected` |
| testTodayAndPractice | [032](#screen-032) · [026](#screen-026) · [034](#screen-034) · [036](#screen-036) · [037](#screen-037) · [039](#screen-039) · [040](#screen-040) · [041](#screen-041) · [042](#screen-042) · [043](#screen-043) · [044](#screen-044) · [056](#screen-056) · [057](#screen-057) · [058](#screen-058) · [045](#screen-045) · [046](#screen-046) · [048](#screen-048) · [053](#screen-053) · [049](#screen-049) · [035](#screen-035) · [032](#screen-032) · [033](#screen-033) | — |

### Flow replay order

Follow the flow link for the recorded motion and the numbered anchors for individual states. Flow 20 returns to 083 and flow 54 ends at 227. These disambiguate visually repeated landing states in the archive.

| Flow | Reference | Frame sequence |
|---:|---|---|
| 01 | [Onboarding](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc) | [001](#screen-001) → [002](#screen-002) → [003](#screen-003) → [004](#screen-004) → [005](#screen-005) → [006](#screen-006) → [007](#screen-007) → [008](#screen-008) → [009](#screen-009) → [010](#screen-010) → [011](#screen-011) → [012](#screen-012) → [013](#screen-013) → [014](#screen-014) → [015](#screen-015) → [016](#screen-016) → [017](#screen-017) → [018](#screen-018) → [019](#screen-019) |
| 02 | [Subscribing to Headspace](https://mobbin.com/flows/599f792c-faf5-4850-b6bc-a398a1112d64) | [017](#screen-017) → [020](#screen-020) → [021](#screen-021) |
| 03 | [Completing an exercise](https://mobbin.com/flows/8bd3ecf8-c13e-4499-af33-36cfd67b0bd6) | [019](#screen-019) → [022](#screen-022) → [023](#screen-023) → [024](#screen-024) → [025](#screen-025) |
| 04 | [Today](https://mobbin.com/flows/ee00eff6-3473-4132-86c7-dc1682cc71d1) | [025](#screen-025) → [026](#screen-026) → [027](#screen-027) → [028](#screen-028) → [029](#screen-029) → [030](#screen-030) → [031](#screen-031) |
| 05 | [Recent](https://mobbin.com/flows/53b3133c-6bff-4a9d-8811-0c9e74e52b1f) | [032](#screen-032) → [033](#screen-033) |
| 06 | [Favorites](https://mobbin.com/flows/0b9fb67c-c09f-4043-a142-b9c96ef6bc58) | [032](#screen-032) → [034](#screen-034) → [035](#screen-035) |
| 07 | [Starting a course](https://mobbin.com/flows/e0bf829d-e8d3-4b9f-9c52-750203f1c7c7) | [026](#screen-026) → [036](#screen-036) → [037](#screen-037) → [038](#screen-038) → [027](#screen-027) |
| 08 | [Choosing a teacher](https://mobbin.com/flows/0a80e081-563f-40c0-a3c2-49368b7ec123) | [037](#screen-037) → [039](#screen-039) → [040](#screen-040) → [041](#screen-041) |
| 09 | [Choosing a course length](https://mobbin.com/flows/7d52644c-8977-4f3b-8858-88182a458030) | [037](#screen-037) → [042](#screen-042) → [043](#screen-043) → [044](#screen-044) |
| 10 | [Course detail](https://mobbin.com/flows/5ae153d3-7453-4bc6-97b2-84f509b6ee1c) | [037](#screen-037) → [045](#screen-045) → [046](#screen-046) → [047](#screen-047) → [048](#screen-048) → [049](#screen-049) → [050](#screen-050) → [051](#screen-051) → [052](#screen-052) |
| 11 | [Downloading a course](https://mobbin.com/flows/d653f2a7-9a3e-498a-a959-95760e7e9e3f) | [048](#screen-048) → [053](#screen-053) → [049](#screen-049) |
| 12 | [Adding a course to favorites](https://mobbin.com/flows/4fe51e13-6516-4f41-8c7b-84080af2b5e2) | [054](#screen-054) → [055](#screen-055) |
| 13 | [Turning on closed captions](https://mobbin.com/flows/bf7066bc-ccaf-480c-a67e-439f44674cae) | [037](#screen-037) → [056](#screen-056) → [057](#screen-057) → [058](#screen-058) |
| 14 | [Completing sessions](https://mobbin.com/flows/6a761b42-c060-4782-ac8c-89c806480c87) | [027](#screen-027) → [059](#screen-059) → [060](#screen-060) → [061](#screen-061) → [062](#screen-062) → [063](#screen-063) → [064](#screen-064) → [065](#screen-065) → [066](#screen-066) → [028](#screen-028) |
| 15 | [Explore](https://mobbin.com/flows/c1f4c734-34a2-45d4-ac1c-23557c57b4c0) | [032](#screen-032) → [067](#screen-067) → [068](#screen-068) → [069](#screen-069) |
| 16 | [Searching Headspace](https://mobbin.com/flows/051e48f5-734d-4f5a-a1bc-60912ef57abf) | [067](#screen-067) → [070](#screen-070) → [071](#screen-071) → [072](#screen-072) |
| 17 | [Featured collection](https://mobbin.com/flows/4115412d-f5e4-4b90-899c-e2fb2cf84e25) | [067](#screen-067) → [073](#screen-073) → [074](#screen-074) → [075](#screen-075) |
| 18 | [Joining a program](https://mobbin.com/flows/caa8c518-e636-4131-a14a-c98c76e84384) | [067](#screen-067) → [076](#screen-076) → [077](#screen-077) → [078](#screen-078) |
| 19 | [Watching a program video](https://mobbin.com/flows/0546c8a1-12c6-4bdf-a672-0b0adb2799d1) | [078](#screen-078) → [079](#screen-079) → [080](#screen-080) |
| 20 | [Leaving a program](https://mobbin.com/flows/2b4f5493-d9f5-4a7c-a124-852264a6db92) | [080](#screen-080) → [081](#screen-081) → [082](#screen-082) → [083](#screen-083) |
| 21 | [Collection detail](https://mobbin.com/flows/4582421d-d77f-4b59-a7d0-35ff2f0bc9d2) | [068](#screen-068) → [084](#screen-084) → [085](#screen-085) → [086](#screen-086) |
| 22 | [Playing a podcast](https://mobbin.com/flows/47043f3d-042c-49c6-9555-d013b7ecabb9) | [085](#screen-085) → [087](#screen-087) → [088](#screen-088) → [089](#screen-089) |
| 23 | [Chatting with Ebb](https://mobbin.com/flows/32448534-f9c6-4043-bca9-aea449b3bbed) | [028](#screen-028) → [090](#screen-090) → [091](#screen-091) → [092](#screen-092) → [093](#screen-093) → [094](#screen-094) |
| 24 | [Chatting with Ebb (voice chat)](https://mobbin.com/flows/9ea260a2-ba34-410f-82f8-1bd547c60379) | [091](#screen-091) → [095](#screen-095) → [096](#screen-096) → [097](#screen-097) → [098](#screen-098) → [099](#screen-099) → [100](#screen-100) → [101](#screen-101) |
| 25 | [Muting a microphone](https://mobbin.com/flows/58863e07-dc30-4b0d-95e5-9b08d1bc86ad) | [100](#screen-100) → [102](#screen-102) |
| 26 | [Giving feedback (voice chat)](https://mobbin.com/flows/e0f7e485-ddad-4675-afd8-27ffb5e3c7ab) | [101](#screen-101) → [103](#screen-103) |
| 27 | [Giving feedback](https://mobbin.com/flows/753b413c-c900-449e-82c3-1e34c7a1605c) | [094](#screen-094) → [104](#screen-104) |
| 28 | [Reflection history](https://mobbin.com/flows/eb3ca1c6-c2c7-4aa1-926d-87033562492b) | [094](#screen-094) → [105](#screen-105) → [106](#screen-106) → [107](#screen-107) |
| 29 | [Deleting a conversation](https://mobbin.com/flows/903d0efd-8625-4dc1-929a-6383acebf43d) | [106](#screen-106) → [108](#screen-108) → [109](#screen-109) → [110](#screen-110) |
| 30 | [Changing Ebb's voice](https://mobbin.com/flows/9260b606-8a19-4db0-a061-4d3a08ddd475) | [105](#screen-105) → [111](#screen-111) → [112](#screen-112) → [113](#screen-113) |
| 31 | [Care](https://mobbin.com/flows/413563aa-0d67-4606-84d7-d2e49cfcee05) | [028](#screen-028) → [114](#screen-114) → [115](#screen-115) → [116](#screen-116) → [117](#screen-117) → [118](#screen-118) → [119](#screen-119) → [120](#screen-120) → [121](#screen-121) |
| 32 | [Registering Headspace Therapy](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee) | [114](#screen-114) → [122](#screen-122) → [123](#screen-123) → [124](#screen-124) → [125](#screen-125) → [126](#screen-126) → [127](#screen-127) → [128](#screen-128) → [129](#screen-129) → [130](#screen-130) → [131](#screen-131) → [132](#screen-132) → [133](#screen-133) → [134](#screen-134) → [135](#screen-135) → [136](#screen-136) → [137](#screen-137) → [117](#screen-117) |
| 33 | [Scheduling an appointment](https://mobbin.com/flows/b0f34094-82f3-4e99-a7dd-76ce3cfedd38) | [137](#screen-137) → [138](#screen-138) → [139](#screen-139) → [140](#screen-140) → [141](#screen-141) → [142](#screen-142) → [143](#screen-143) → [144](#screen-144) → [145](#screen-145) → [146](#screen-146) → [147](#screen-147) |
| 34 | [Filtering availability](https://mobbin.com/flows/67b85453-f894-4cde-ac62-8cafe3341e8a) | [138](#screen-138) → [148](#screen-148) → [149](#screen-149) → [150](#screen-150) → [151](#screen-151) → [152](#screen-152) → [153](#screen-153) |
| 35 | [Completing personal information](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8) | [147](#screen-147) → [154](#screen-154) → [155](#screen-155) → [156](#screen-156) → [157](#screen-157) → [158](#screen-158) → [159](#screen-159) → [160](#screen-160) → [161](#screen-161) → [162](#screen-162) → [163](#screen-163) → [164](#screen-164) → [165](#screen-165) → [166](#screen-166) → [167](#screen-167) → [168](#screen-168) → [169](#screen-169) → [170](#screen-170) → [171](#screen-171) |
| 36 | [Adding a credit card](https://mobbin.com/flows/0b828145-339a-427d-9b27-2f09236ba128) | [171](#screen-171) → [172](#screen-172) → [173](#screen-173) → [174](#screen-174) → [118](#screen-118) |
| 37 | [All sessions](https://mobbin.com/flows/8a2b0fcd-54d3-4c37-8b7a-1cef42fb7bf1) | [118](#screen-118) → [175](#screen-175) → [176](#screen-176) → [177](#screen-177) → [178](#screen-178) |
| 38 | [Canceling an appointment](https://mobbin.com/flows/ded8ea3e-cd29-4213-bd9d-70bc44c090bf) | [176](#screen-176) → [179](#screen-179) → [180](#screen-180) → [181](#screen-181) → [117](#screen-117) |
| 39 | [Adding an appointment to calendar](https://mobbin.com/flows/5c087b96-4b76-4266-84f1-f93dcfc94784) | [118](#screen-118) → [182](#screen-182) → [119](#screen-119) |
| 40 | [Chatting with support](https://mobbin.com/flows/29ad6342-3f54-44f7-a624-7f89dad28d25) | [119](#screen-119) → [183](#screen-183) → [184](#screen-184) → [185](#screen-185) → [186](#screen-186) → [187](#screen-187) |
| 41 | [Uploading a photo](https://mobbin.com/flows/87d30f27-ba87-4643-aacd-f713f634523c) | [187](#screen-187) → [188](#screen-188) → [189](#screen-189) |
| 42 | [Profile](https://mobbin.com/flows/7f99d0a3-2c3c-4a3c-86a2-f00d800a96cd) | [028](#screen-028) → [190](#screen-190) → [191](#screen-191) → [192](#screen-192) → [193](#screen-193) → [194](#screen-194) → [195](#screen-195) → [196](#screen-196) → [197](#screen-197) |
| 43 | [Logging anxiety level](https://mobbin.com/flows/56e0e1de-9f89-4ab7-9bda-b029f3298a82) | [192](#screen-192) → [198](#screen-198) → [199](#screen-199) → [200](#screen-200) → [201](#screen-201) → [202](#screen-202) → [193](#screen-193) |
| 44 | [Connecting Headspace to Apple Health](https://mobbin.com/flows/8f7a239a-ed90-4909-9376-9673838e5b76) | [196](#screen-196) → [203](#screen-203) → [204](#screen-204) → [205](#screen-205) → [206](#screen-206) |
| 45 | [Activity history](https://mobbin.com/flows/820b2df9-73a3-4b48-ba2c-eaade2d9b1b0) | [207](#screen-207) → [208](#screen-208) |
| 46 | [Headspace Guest Pass](https://mobbin.com/flows/a6365afa-e03b-455f-9850-9a14c4cf1597) | [209](#screen-209) → [210](#screen-210) |
| 47 | [Settings](https://mobbin.com/flows/3495b308-5ebf-4d6d-b901-06b79a4ad46f) | [211](#screen-211) → [209](#screen-209) → [212](#screen-212) |
| 48 | [Account & subscription](https://mobbin.com/flows/57f3393c-1ef8-4111-82a5-0e77da3cfe33) | [209](#screen-209) → [213](#screen-213) |
| 49 | [Editing last name](https://mobbin.com/flows/22d498d2-78fb-40ae-8e25-1a1b24040173) | [213](#screen-213) → [214](#screen-214) → [215](#screen-215) → [216](#screen-216) |
| 50 | [Canceling a subscription](https://mobbin.com/flows/a2f8004c-5004-40b6-9f58-ed0953a391b7) | [213](#screen-213) → [217](#screen-217) → [218](#screen-218) → [219](#screen-219) → [220](#screen-220) → [216](#screen-216) |
| 51 | [Deleting an account](https://mobbin.com/flows/8e2d35f2-e5de-406c-939f-28d33b252dcb) | [213](#screen-213) → [221](#screen-221) → [222](#screen-222) |
| 52 | [Notifications](https://mobbin.com/flows/a7a52c70-69ed-4e8a-a4b7-96b1afa71de5) | [209](#screen-209) → [223](#screen-223) |
| 53 | [Turning on notifications](https://mobbin.com/flows/b41a3e7f-8a2f-465b-8d07-d770eb16d222) | [223](#screen-223) → [224](#screen-224) → [225](#screen-225) |
| 54 | [Turning on bedtime reminders](https://mobbin.com/flows/6cfeb1e4-1d65-4e45-bed6-f6204dca2fb2) | [223](#screen-223) → [226](#screen-226) → [227](#screen-227) |
| 55 | [Editing wind-down reminder](https://mobbin.com/flows/f98ba7d9-75a9-4874-b3eb-c3fea02272d4) | [227](#screen-227) → [228](#screen-228) → [229](#screen-229) → [230](#screen-230) → [231](#screen-231) |
| 56 | [Changing language](https://mobbin.com/flows/b26f2e8f-6f2a-4eb5-9be3-bf3e2e35278b) | [209](#screen-209) → [232](#screen-232) → [233](#screen-233) → [234](#screen-234) |
| 57 | [Downloads](https://mobbin.com/flows/46bf43ce-aa1f-4f99-b9c6-d3adbce5f7e1) | [209](#screen-209) → [235](#screen-235) → [236](#screen-236) |
| 58 | [Logging out](https://mobbin.com/flows/26f5c02e-bb18-459f-a0f1-f63071a60af6) | [212](#screen-212) → [237](#screen-237) → [222](#screen-222) |
| 59 | [Logging in](https://mobbin.com/flows/3177e178-1f0e-49a4-a2a8-c84c50a05b2e) | [222](#screen-222) → [238](#screen-238) → [239](#screen-239) → [240](#screen-240) → [032](#screen-032) |

## Screen-by-screen walkthrough

### Launch and profile entry

<a id="screen-001"></a>

#### 001 · Launch mark

A small orange disk and compact wordmark sit in an otherwise empty white portrait screen. The next frame is timed and asks for no input.

**Adapted** · Use the original OpenHeadspace mark and retain the brief still interval.

[Mobbin screen](https://mobbin.com/screens/4b30dd43-47af-4134-ba59-6a848c83cab0) · [Local PNG](../references/mobbin/screens/001.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-001-splash` in `testOnboarding`.

<a id="screen-002"></a>

#### 002 · First breath

A single short direction appears high in the frame while a giant orange face begins to rise from the bottom. This is the bridge between launch and sign-up.

**Native** · A SwiftUI timeline offsets the face and honors Reduce Motion.

[Mobbin screen](https://mobbin.com/screens/a04a01f7-87ed-4523-8b06-9e6d06871197) · [Local PNG](../references/mobbin/screens/002.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-002-breathe` in `testOnboarding`.

<a id="screen-003"></a>

#### 003 · Welcome

A smiling sun overlaps pink clouds. The welcome headline rests just below it. A low checkbox and explanatory links sit above primary and secondary account routes.

**Adapted** · Create a local profile or explore as a guest. The cloud and face artwork is drawn locally.

[Mobbin screen](https://mobbin.com/screens/5343f95c-bbbd-4fe0-9e70-9520a0ade4cb) · [Local PNG](../references/mobbin/screens/003.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-003-welcome` in `testOnboarding`.

<a id="screen-004"></a>

#### 004 · Agreement checked

The only salient change is a blue checkmark at the left of the agreement. The two actions retain their positions so the next target stays stable.

**Adapted** · The checkbox acknowledges on-device storage. The profile form also exposes this choice.

[Mobbin screen](https://mobbin.com/screens/ff050862-a7b9-49c4-8dda-298003d3d232) · [Local PNG](../references/mobbin/screens/004.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-004-checked` in `testOnboarding`.

<a id="screen-005"></a>

#### 005 · Hosted login

A browser sheet slides over the welcome page with a hostname, cancel affordance, email field and four identity-provider buttons.

**Adapted** · The independent entry sheet offers a local profile and a sample profile. It sends no sign-in requests.

[Mobbin screen](https://mobbin.com/screens/864bce33-b245-40d6-b023-7b144e111401) · [Local PNG](../references/mobbin/screens/005.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-005-profile-choice` in `testOnboarding`.

<a id="screen-006"></a>

#### 006 · Hosted registration

A small link reverses login and account creation. The field, primary action, sign-in choices and browser chrome stay aligned.

**Adapted** · Choose a local label with up to 32 characters. Continue stays inactive for an empty label or an email address.

[Mobbin screen](https://mobbin.com/screens/ced43bbc-5cf7-432a-8510-7d6ab43a348e) · [Local PNG](../references/mobbin/screens/006.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-006-blank-label` in `testOnboarding`.

<a id="screen-007"></a>

#### 007 · Address supplied

The address field now has content while the social routes remain available below. Continuing leads to the expanded identity form.

**Adapted** · A valid label enables the next step. The profile is saved only when onboarding finishes.

[Mobbin screen](https://mobbin.com/screens/4880de77-5dc3-46ac-ae8f-377158bb0043) · [Local PNG](../references/mobbin/screens/007.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-007-label` in `testOnboarding`.

<a id="screen-008"></a>

#### 008 · Additional details

The next form adds two name fields and a secret field. The previously entered address becomes read-only with a nearby edit link.

**Adapted** · The details screen accepts optional names. Use Edit label to return to the prior screen.

[Mobbin screen](https://mobbin.com/screens/b1679fb0-cb1c-4f58-ab04-cb8949b3acb1) · [Local PNG](../references/mobbin/screens/008.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-008-profile` in `testOnboarding`.

<a id="screen-009"></a>

#### 009 · Validation feedback

As the password changes, its requirements appear directly underneath it. Green marks distinguish satisfied conditions without leaving the form.

**Adapted** · A live checklist reports the label, name limits and storage acknowledgement. No password is collected.

[Mobbin screen](https://mobbin.com/screens/b8bd79be-02db-4903-9d0e-c4c1d7b1ddbb) · [Local PNG](../references/mobbin/screens/009.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-009-confirm-storage` in `testOnboarding`.

<a id="screen-010"></a>

#### 010 · Ready to submit

After scrolling, the complete validation block sits above the enabled submit action. A reveal icon stays in the final text field.

**Adapted** · The enabled button continues to the introductory pages with a local profile.

[Mobbin screen](https://mobbin.com/screens/044190aa-3f9c-4423-b705-a9083d2cfe7a) · [Local PNG](../references/mobbin/screens/010.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-010-profile-ready` in `testOnboarding`.

### Benefits, goals, plan and initial exercise

<a id="screen-011"></a>

#### 011 · Benefit introduction

Three dots signal a short sequence. Large left-aligned copy gives way to a collage of sessions, conversation, and support above a fixed blue button.

**Adapted** · The first benefit page uses original drawings to introduce local sessions.

[Mobbin screen](https://mobbin.com/screens/9df4582d-d33f-4a1e-8aa5-05dd4e8e6c9a) · [Local PNG](../references/mobbin/screens/011.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-011-intro` in `testOnboarding`.

<a id="screen-012"></a>

#### 012 · Second benefit page

The second dot darkens. The lower composition changes to an illustrated globe with people while the text and button stay in place.

**Adapted** · The local copy describes practice history and repeat visits without efficacy claims.

[Mobbin screen](https://mobbin.com/screens/bab018ba-dd27-4774-81da-052eca60ad80) · [Local PNG](../references/mobbin/screens/012.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-012-benefits` in `testOnboarding`.

<a id="screen-013"></a>

#### 013 · Goal choices

A blue sky curves into a white sheet. Six pale rows describe goals with a small empty state indicator on each trailing edge.

**Native** · Tapping an option changes only that row. Multiple choices inform Today recommendations.

[Mobbin screen](https://mobbin.com/screens/5a79a6c5-b91b-4f8b-9e09-548b02af15b7) · [Local PNG](../references/mobbin/screens/013.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-013-goals` in `testOnboarding`.

<a id="screen-014"></a>

#### 014 · Selected goal

One row now carries a blue check. The prompt and row ordering remain unchanged, and Continue is still pinned at the bottom.

**Adapted** · The local selection uses a blue ring. Its first automated choice is Sleep.

[Mobbin screen](https://mobbin.com/screens/d09953fe-7270-4e8b-a0b2-6f0a4f81a2f3) · [Local PNG](../references/mobbin/screens/014.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-014-goals-selected` in `testOnboarding`.

<a id="screen-015"></a>

#### 015 · Recommended activities

A new heading and an explanatory line replace the goal list. Two-tone activity rows use right-aligned illustrations to explain the selection.

**Adapted** · Local content previews include practices, stories and reflection instead of a paid plan.

[Mobbin screen](https://mobbin.com/screens/05bd9bcf-f30a-46a2-9e8c-93df9e222707) · [Local PNG](../references/mobbin/screens/015.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-015-plan` in `testOnboarding`.

<a id="screen-016"></a>

#### 016 · More activities

The same list scrolls past the header and adds coaching and short exercises. The call to continue remains visible over the lower edge.

**Adapted** · Scrolling exposes the complete open catalog summary. There is no real coach.

[Mobbin screen](https://mobbin.com/screens/8fe14988-fb10-405a-aedb-9e1fb6cc88d2) · [Local PNG](../references/mobbin/screens/016.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-016-plan-more` in `testOnboarding`.

<a id="screen-017"></a>

#### 017 · Plan timeline

A yellow sunrise tops the offer. A segmented period selector and vertical milestones explain trial timing. A close affordance and purchase restoration sit away from the main action.

**Preview** · The control previews free practice routines. Nothing initiates billing or purchases.

[Mobbin screen](https://mobbin.com/screens/4a6dfdc3-367e-4d16-a296-489f576e9e79) · [Local PNG](../references/mobbin/screens/017.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc) · [Flow 02](https://mobbin.com/flows/599f792c-faf5-4850-b6bc-a398a1112d64)

Checkpoint `headspace-017-before-quick` in `testQuickPlan`.

Checkpoint `headspace-017-free-plan` in `testOnboarding`.

<a id="screen-018"></a>

#### 018 · Reminder invitation

Large copy and a clock character introduce notifications. The blue opt-in and lighter defer action provide a path forward either way.

**Native** · Only the explicit opt-in asks iOS for authorization. Denial and deferral do not block entry.

[Mobbin screen](https://mobbin.com/screens/56dbcc30-2b3e-418f-94a8-4e12a38be0e9) · [Local PNG](../references/mobbin/screens/018.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc)

Checkpoint `headspace-018-reminder` in `testOnboarding`.

<a id="screen-019"></a>

#### 019 · First exercise invitation

A full blue stage replaces the sign-up chrome. Short centered instructions lead to a small white Begin pill, with an independent close target above.

**Native** · Beginning starts the three-cycle timer. Closing goes directly to Today.

[Mobbin screen](https://mobbin.com/screens/e121d7d9-c68f-458f-92f6-9005ce032596) · [Local PNG](../references/mobbin/screens/019.png) · [Flow 01](https://mobbin.com/flows/708046c5-dcdf-48ae-9853-fa70ca1612fc) · [Flow 03](https://mobbin.com/flows/8bd3ecf8-c13e-4499-af33-36cfd67b0bd6)

Checkpoint `headspace-019-guest-intro` in `testDailyActivitiesAndCompletion`.

Checkpoint `headspace-019-intro-exercise` in `testOnboarding`.

<a id="screen-020"></a>

#### 020 · Transaction result

A white acknowledgement card covers a dimmed trial panel while the offer action is busy. Acceptance leads to the unlocked home.

**Adapted** · Go straight to Today confirms the free practice selection. It has no transaction, receipt or account change.

[Mobbin screen](https://mobbin.com/screens/3401e5d8-bfdd-4acb-9aee-fca71d411742) · [Local PNG](../references/mobbin/screens/020.png) · [Flow 02](https://mobbin.com/flows/599f792c-faf5-4850-b6bc-a398a1112d64)

Checkpoint `headspace-020-free-confirmation` in `testQuickPlan`.

### Today, daily progression and saved items

<a id="screen-021"></a>

#### 021 · Unlocked Today

Sky art, two small shelf shortcuts and the essentials rail occupy the upper half. The active meditation card carries a sunny face, an overflow button and duration metadata.

**Native** · The confirmation opens the working Today cards. All local practices are included.

[Mobbin screen](https://mobbin.com/screens/22557ac7-384f-43a7-9162-acf0e9ac1cbc) · [Local PNG](../references/mobbin/screens/021.png) · [Flow 02](https://mobbin.com/flows/599f792c-faf5-4850-b6bc-a398a1112d64)

Checkpoint `headspace-021-today` in `testQuickPlan`.

<a id="screen-022"></a>

#### 022 · Breath instructions

Blue darkens toward lilac and small clouds enter at the edges. A short centered prompt introduces the number of upcoming cycles.

**Native** · The instruction stage lasts briefly before the first phase. The close button remains available.

[Mobbin screen](https://mobbin.com/screens/1200518e-08b3-4edf-9059-c704b01e9481) · [Local PNG](../references/mobbin/screens/022.png) · [Flow 03](https://mobbin.com/flows/8bd3ecf8-c13e-4499-af33-36cfd67b0bd6)

Checkpoint `headspace-022-guest-start` in `testDailyActivitiesAndCompletion`.

Checkpoint `headspace-022-start-breaths` in `testOnboarding`.

<a id="screen-023"></a>

#### 023 · Timed breath

A translucent circular track and white arc show phase progress around the current instruction and count. Clouds and stars frame the open center.

**Native** · The phase changes every four seconds. Reduce Motion keeps a steady ring and text still updates.

[Mobbin screen](https://mobbin.com/screens/8494b007-b072-4cac-92a5-983f00c7b97b) · [Local PNG](../references/mobbin/screens/023.png) · [Flow 03](https://mobbin.com/flows/8bd3ecf8-c13e-4499-af33-36cfd67b0bd6)

Checkpoint `headspace-023-breathing` in `testOnboarding`.

Checkpoint `headspace-023-guest-breaths` in `testDailyActivitiesAndCompletion`.

<a id="screen-024"></a>

#### 024 · Breath farewell

The ring recedes, a short sky reminder appears and a yellow face rises among the clouds. This end state leads to the first content screen.

**Adapted** · The native finish offers Done and an automatic transition.

[Mobbin screen](https://mobbin.com/screens/62eeb3be-342c-44eb-a87c-468fa5944efd) · [Local PNG](../references/mobbin/screens/024.png) · [Flow 03](https://mobbin.com/flows/8bd3ecf8-c13e-4499-af33-36cfd67b0bd6)

Checkpoint `headspace-024-farewell` in `testOnboarding`.

Checkpoint `headspace-024-guest-farewell` in `testDailyActivitiesAndCompletion`.

<a id="screen-025"></a>

#### 025 · Restricted Today

Padlocks now precede all three daily activities and some recommended cards. The rest of the browsing surface stays visible.

**Adapted** · Explore first leads through an optional exercise to a read-only Today preview. Start practicing enables the local library without a purchase.

[Mobbin screen](https://mobbin.com/screens/306be5db-f533-4b19-a5bd-b3126acb6d23) · [Local PNG](../references/mobbin/screens/025.png) · [Flow 03](https://mobbin.com/flows/8bd3ecf8-c13e-4499-af33-36cfd67b0bd6) · [Flow 04](https://mobbin.com/flows/ee00eff6-3473-4132-86c7-dc1682cc71d1)

Checkpoint `headspace-025-today-preview` in `testDailyActivitiesAndCompletion`.

<a id="screen-026"></a>

#### 026 · Active daily meditation

The locked and unlocked card layouts are nearly identical. The first marker is orange, the following two are hollow, and the beginner recommendation rail begins below.

**Native** · The first activity starts a three-minute session. No live audience count is asserted.

[Mobbin screen](https://mobbin.com/screens/0240b164-4c18-4f84-97eb-67d40454813d) · [Local PNG](../references/mobbin/screens/026.png) · [Flow 04](https://mobbin.com/flows/ee00eff6-3473-4132-86c7-dc1682cc71d1) · [Flow 07](https://mobbin.com/flows/e0bf829d-e8d3-4b9f-9c52-750203f1c7c7)

Checkpoint `headspace-026-before-course` in `testDailyActivitiesAndCompletion`.

Checkpoint `headspace-026-essentials` in `testTodayAndPractice`.

<a id="screen-027"></a>

#### 027 · Second activity in focus

A green check replaces the initial marker. A larger middle card exposes the morning story. Two reflection prompt chips now appear between the rail and recommendations.

**Adapted** · Completing the meditation advances the active index. Original moving artwork replaces the video thumbnail.

[Mobbin screen](https://mobbin.com/screens/7353d7b5-887e-40a3-8cd5-f04fd2ebc28c) · [Local PNG](../references/mobbin/screens/027.png) · [Flow 04](https://mobbin.com/flows/ee00eff6-3473-4132-86c7-dc1682cc71d1) · [Flow 07](https://mobbin.com/flows/e0bf829d-e8d3-4b9f-9c52-750203f1c7c7) · [Flow 14](https://mobbin.com/flows/6a761b42-c060-4782-ac8c-89c806480c87)

Checkpoint `headspace-027-second-activity` in `testDailyActivitiesAndCompletion`.

<a id="screen-028"></a>

#### 028 · Daily set complete

All markers become green checks and all three rows collapse. The reflection prompts and recommendation rail move upward into the recovered space.

**Native** · A completed row can still be expanded for replay. Results are scoped to the current local day.

[Mobbin screen](https://mobbin.com/screens/784c2a39-b594-46ce-a2be-d0f0bb51792e) · [Local PNG](../references/mobbin/screens/028.png) · [Flow 04](https://mobbin.com/flows/ee00eff6-3473-4132-86c7-dc1682cc71d1) · [Flow 14](https://mobbin.com/flows/6a761b42-c060-4782-ac8c-89c806480c87) · [Flow 23](https://mobbin.com/flows/32448534-f9c6-4043-bca9-aea449b3bbed) · [Flow 31](https://mobbin.com/flows/413563aa-0d67-4606-84d7-d2e49cfcee05) · [Flow 42](https://mobbin.com/flows/7f99d0a3-2c3c-4a3c-86a2-f00d800a96cd)

Checkpoint `headspace-028-all-done` in `testDailyActivitiesAndCompletion`.

Checkpoint `headspace-028-before-care` in `testCareSampleJourney`.

Checkpoint `headspace-028-before-profile` in `testPersonalCheckIn`.

Checkpoint `headspace-028-before-reflection` in `testReflection`.

<a id="screen-029"></a>

#### 029 · Recommendations

Scrolling reveals two-card rails for trending material, suggested picks and shorter resets. Each tile pairs illustration, title, media type and time.

**Adapted** · Recommendations are drawn from the offline catalog, with no remote popularity feed.

[Mobbin screen](https://mobbin.com/screens/c8a213ee-fa54-422b-8322-2d8f80eef8a1) · [Local PNG](../references/mobbin/screens/029.png) · [Flow 04](https://mobbin.com/flows/ee00eff6-3473-4132-86c7-dc1682cc71d1)

Checkpoint `headspace-029-daily-popular` in `testDailyActivitiesAndCompletion`.

Checkpoint `headspace-029-popular` in `testDailyRecommendations`.

<a id="screen-030"></a>

#### 030 · Personalized rail

A lower scroll position makes the personalized and quick-break rows primary. The tab surface stays visible over the grid.

**Native** · Saved goals determine the personalized row. Horizontal carousels continue independently of the main scroll.

[Mobbin screen](https://mobbin.com/screens/84ec91f7-919a-4e72-bb9e-e87ead99f2b9) · [Local PNG](../references/mobbin/screens/030.png) · [Flow 04](https://mobbin.com/flows/ee00eff6-3473-4132-86c7-dc1682cc71d1)

Checkpoint `headspace-030-daily-recommendations` in `testDailyActivitiesAndCompletion`.

Checkpoint `headspace-030-recommendations` in `testDailyRecommendations`.

<a id="screen-031"></a>

#### 031 · Share action

An overflow action brings up a short bottom panel, dimming the daily cards. There is a single sharing action with a brief explanatory line.

**Adapted** · The contextual menu invokes a user-controlled ShareLink with local session description only.

[Mobbin screen](https://mobbin.com/screens/d448e014-7f4a-49cd-bc20-eb76ae83fe15) · [Local PNG](../references/mobbin/screens/031.png) · [Flow 04](https://mobbin.com/flows/ee00eff6-3473-4132-86c7-dc1682cc71d1)

Checkpoint `headspace-031-activity-menu` in `testDailyRecommendations`.

Checkpoint `headspace-031-daily-menu` in `testDailyActivitiesAndCompletion`.

<a id="screen-032"></a>

#### 032 · Earlier home layout

A different revision shows a greeting, three tall illustrated activity rows, two icon shortcuts and a three-tab bar. This surface anchors several older flows.

**Adapted** · The current five-tab home opens Recents, Favorites and Explore. The references for those transitions show an earlier revision.

[Mobbin screen](https://mobbin.com/screens/1cba404f-413c-4a8b-be36-d791e9ca4fed) · [Local PNG](../references/mobbin/screens/032.png) · [Flow 05](https://mobbin.com/flows/53b3133c-6bff-4a9d-8811-0c9e74e52b1f) · [Flow 06](https://mobbin.com/flows/0b9fb67c-c09f-4043-a142-b9c96ef6bc58) · [Flow 15](https://mobbin.com/flows/c1f4c734-34a2-45d4-ac1c-23557c57b4c0) · [Flow 59](https://mobbin.com/flows/3177e178-1f0e-49a4-a2a8-c84c50a05b2e)

Checkpoint `headspace-032-before-collections` in `testCollectionsAndPrograms`.

Checkpoint `headspace-032-before-explore` in `testExploreAndSearch`.

Checkpoint `headspace-032-before-favorites` in `testTodayAndPractice`.

Checkpoint `headspace-032-before-recents` in `testTodayAndPractice`.

Checkpoint `headspace-032-reopened` in `testLocalPlanAndLogout`.

<a id="screen-033"></a>

#### 033 · Recent activity

A centered heading and muted hint bar lead into a compact vertical list. Session artwork, type and duration sit beside a disclosure chevron.

**Native** · Playback adds a unique entry at the head of Recents. Selecting it reopens detail.

[Mobbin screen](https://mobbin.com/screens/b0ec0b11-b683-4ddc-9a29-4968204769f6) · [Local PNG](../references/mobbin/screens/033.png) · [Flow 05](https://mobbin.com/flows/53b3133c-6bff-4a9d-8811-0c9e74e52b1f)

Checkpoint `headspace-033-recent` in `testTodayAndPractice`.

<a id="screen-034"></a>

#### 034 · Empty Favorites

The same header geometry remains, but a short centered hint and empty white body replace the list.

**Native** · This is the initial state before a heart is selected.

[Mobbin screen](https://mobbin.com/screens/496bf55b-97a7-4929-9c7d-bb519411c097) · [Local PNG](../references/mobbin/screens/034.png) · [Flow 06](https://mobbin.com/flows/0b9fb67c-c09f-4043-a142-b9c96ef6bc58)

Checkpoint `headspace-034-empty-favorites` in `testTodayAndPractice`.

<a id="screen-035"></a>

#### 035 · Favorite added

One saved course sits beneath the hint. A red heart beside the title signals its status without changing the list structure.

**Native** · Both saved courses and individual practices appear here and survive relaunch.

[Mobbin screen](https://mobbin.com/screens/56940f2b-03f4-4476-9283-e6b84b9a207b) · [Local PNG](../references/mobbin/screens/035.png) · [Flow 06](https://mobbin.com/flows/0b9fb67c-c09f-4043-a142-b9c96ef6bc58)

Checkpoint `headspace-035-favorites` in `testTodayAndPractice`.

### Meditation player and chooser states

<a id="screen-036"></a>

#### 036 · Focused meditation

The stage now fills the display with layered orange and yellow curves. A large dark pause circle is the one prominent control.

**Native** · Tap the stage to hide or restore overlays. Playback can still be paused when controls are reduced.

[Mobbin screen](https://mobbin.com/screens/404f502e-f0b6-4e1e-8bd2-5461b939a13a) · [Local PNG](../references/mobbin/screens/036.png) · [Flow 07](https://mobbin.com/flows/e0bf829d-e8d3-4b9f-9c52-750203f1c7c7)

Checkpoint `headspace-036-focused-stage` in `testTodayAndPractice`.

Checkpoint `headspace-036-start-course` in `testDailyActivitiesAndCompletion`.

<a id="screen-037"></a>

#### 037 · Paused meditation

Pausing reveals the category, centered title, two pale choice pills, a black play control, scrubber, clocks and bottom tools.

**Native** · Guide, duration, sharing, information, output route, settings and minimization all have separate targets.

[Mobbin screen](https://mobbin.com/screens/5ca298bf-c64a-4634-996d-56a0e9268f77) · [Local PNG](../references/mobbin/screens/037.png) · [Flow 07](https://mobbin.com/flows/e0bf829d-e8d3-4b9f-9c52-750203f1c7c7) · [Flow 08](https://mobbin.com/flows/0a80e081-563f-40c0-a3c2-49368b7ec123) · [Flow 09](https://mobbin.com/flows/7d52644c-8977-4f3b-8858-88182a458030) · [Flow 10](https://mobbin.com/flows/5ae153d3-7453-4bc6-97b2-84f509b6ee1c) · [Flow 13](https://mobbin.com/flows/bf7066bc-ccaf-480c-a67e-439f44674cae)

Checkpoint `headspace-037-before-completing` in `testDailyActivitiesAndCompletion`.

Checkpoint `headspace-037-before-course` in `testCourseProgressAndReplay`.

Checkpoint `headspace-037-paused` in `testTodayAndPractice`.

<a id="screen-038"></a>

#### 038 · Completion summary

Three stacked pale panels highlight day streak, minutes and a reflection. A darkened warm backdrop separates them from favorite, share and completion actions.

**Native** · The completion surface reports the actual day streak and measured time, with a short original thought, favorite, sharing, check-in, next-session and done actions.

[Mobbin screen](https://mobbin.com/screens/a74d0b60-e6ce-4c52-9336-a9d8ab42821a) · [Local PNG](../references/mobbin/screens/038.png) · [Flow 07](https://mobbin.com/flows/e0bf829d-e8d3-4b9f-9c52-750203f1c7c7)

Checkpoint `headspace-038-completion` in `testDailyActivitiesAndCompletion`.

<a id="screen-039"></a>

#### 039 · Guide sheet

A modal with a drag handle reveals a list of guides. The current guide expands into a larger outlined row with image, role and introductory text.

**Adapted** · Lily, Norman and sounds-only use original avatars and truthful synthesized voice descriptions.

[Mobbin screen](https://mobbin.com/screens/ea7a27bb-e49c-485d-a95c-451812357994) · [Local PNG](../references/mobbin/screens/039.png) · [Flow 08](https://mobbin.com/flows/0a80e081-563f-40c0-a3c2-49368b7ec123)

Checkpoint `headspace-039-guides` in `testTodayAndPractice`.

<a id="screen-040"></a>

#### 040 · Different guide selected

The dark border, expanded description and blue radio move to the second row. The previous guide collapses without committing a playback change.

**Native** · A draft selection is applied only when the confirmation button is pressed.

[Mobbin screen](https://mobbin.com/screens/30b445d7-5ed4-437b-89fe-707a2c0971e5) · [Local PNG](../references/mobbin/screens/040.png) · [Flow 08](https://mobbin.com/flows/0a80e081-563f-40c0-a3c2-49368b7ec123)

Checkpoint `headspace-040-guide-detail` in `testTodayAndPractice`.

<a id="screen-041"></a>

#### 041 · Guide applied

The sheet closes and a new avatar and label appear on the stage. A pale play control briefly indicates a load at the beginning.

**Adapted** · Local cues switch immediately at the existing timeline position. No artificial buffering state is introduced.

[Mobbin screen](https://mobbin.com/screens/31291307-b2fa-4215-9efe-ccd8bfa37593) · [Local PNG](../references/mobbin/screens/041.png) · [Flow 08](https://mobbin.com/flows/0a80e081-563f-40c0-a3c2-49368b7ec123)

Checkpoint `headspace-041-changed-guide` in `testTodayAndPractice`.

<a id="screen-042"></a>

#### 042 · Duration sheet

The same player opens a shorter sheet of five minute values. Selection is a right-aligned blue radio control.

**Native** · The available lengths come from the selected item and range from three to twenty minutes here.

[Mobbin screen](https://mobbin.com/screens/90ec98ba-7475-4ce7-86ef-e187f8ef9d10) · [Local PNG](../references/mobbin/screens/042.png) · [Flow 09](https://mobbin.com/flows/7d52644c-8977-4f3b-8858-88182a458030)

Checkpoint `headspace-042-durations` in `testTodayAndPractice`.

<a id="screen-043"></a>

#### 043 · New duration selected

The active radio moves down one row from the three-minute option to five minutes during the selection transition.

**Adapted** · A temporary selection moves the radio before Apply. Dismissing the sheet discards the draft.

[Mobbin screen](https://mobbin.com/screens/fbffae73-1446-42ca-bcd4-9fdb9116a057) · [Local PNG](../references/mobbin/screens/043.png) · [Flow 09](https://mobbin.com/flows/7d52644c-8977-4f3b-8858-88182a458030)

Checkpoint `headspace-043-duration-choice` in `testTodayAndPractice`.

<a id="screen-044"></a>

#### 044 · Length applied

The visible duration pill updates on return to the stage. The timeline returns to zero while the replacement media loads.

**Native** · Changing length rebuilds the schedule from zero and remembers the new choice for replay.

[Mobbin screen](https://mobbin.com/screens/b464d952-d017-42cc-a4b3-549c2de9df50) · [Local PNG](../references/mobbin/screens/044.png) · [Flow 09](https://mobbin.com/flows/7d52644c-8977-4f3b-8858-88182a458030)

Checkpoint `headspace-044-updated-duration` in `testTodayAndPractice`.

### Practice and course details

<a id="screen-045"></a>

#### 045 · Information preview

A compact sheet contains a miniature illustration, title and metadata plus one large action for the full detail page.

**Native** · Opening detail collapses playback into the mini-player without creating duplicate detail destinations.

[Mobbin screen](https://mobbin.com/screens/49f37a8f-9565-4236-8d28-f265e49645de) · [Local PNG](../references/mobbin/screens/045.png) · [Flow 10](https://mobbin.com/flows/5ae153d3-7453-4bc6-97b2-84f509b6ee1c)

Checkpoint `headspace-045-information` in `testTodayAndPractice`.

Checkpoint `headspace-045-practice-info` in `testCourseProgressAndReplay`.

<a id="screen-046"></a>

#### 046 · Individual practice

A room illustration spans most of the width. A short heading and duration precede three guide rows with a persistent blue play action below.

**Adapted** · The room is native vector art. Two synthesized voices and a quiet option replace photographed teachers.

[Mobbin screen](https://mobbin.com/screens/378f6a74-1e76-4f96-9d13-7c3fc3ecfda0) · [Local PNG](../references/mobbin/screens/046.png) · [Flow 10](https://mobbin.com/flows/5ae153d3-7453-4bc6-97b2-84f509b6ee1c)

Checkpoint `headspace-046-learn-more` in `testCourseProgressAndReplay`.

Checkpoint `headspace-046-practice` in `testTodayAndPractice`.

<a id="screen-047"></a>

#### 047 · Beginner course

The yellow-orange hero uses an oversized smiling curve. Course title, type, time and a short explanation lead to guide choices above a sticky start button.

**Native** · Continue learning on the Perspective detail page opens the ten original lessons. Return to the practice to save it, then open the course to begin.

[Mobbin screen](https://mobbin.com/screens/df2335f6-1f6f-4ce4-85a2-9683a533ae0a) · [Local PNG](../references/mobbin/screens/047.png) · [Flow 10](https://mobbin.com/flows/5ae153d3-7453-4bc6-97b2-84f509b6ee1c)

Checkpoint `headspace-047-basics` in `testExploreAndSearch`.

Checkpoint `headspace-047-preview-course` in `testCourseProgressAndReplay`.

<a id="screen-048"></a>

#### 048 · Download available

The individual detail page has scrolled far enough to expose its download block beneath guide information. A cloud button floats to the right.

**Adapted** · The size reflects bundled audio. Tapping checks the selected practice or course before adding it to Downloads.

[Mobbin screen](https://mobbin.com/screens/9bdd4ba6-0165-4355-9bda-ccd5c6f5a2be) · [Local PNG](../references/mobbin/screens/048.png) · [Flow 10](https://mobbin.com/flows/5ae153d3-7453-4bc6-97b2-84f509b6ee1c) · [Flow 11](https://mobbin.com/flows/d653f2a7-9a3e-498a-a959-95760e7e9e3f)

Checkpoint `headspace-048-before-download` in `testTodayAndPractice`.

Checkpoint `headspace-048-offline-option` in `testCourseProgressAndReplay`.

<a id="screen-049"></a>

#### 049 · Download saved

The action changes from an unfilled cloud to a green completed cloud. Guide selection and the main play button remain unchanged.

**Adapted** · A successful integrity check enables the saved presentation. Unpinning leaves the bundled files intact.

[Mobbin screen](https://mobbin.com/screens/8af892e4-3ed9-4163-9934-bf223530ac10) · [Local PNG](../references/mobbin/screens/049.png) · [Flow 10](https://mobbin.com/flows/5ae153d3-7453-4bc6-97b2-84f509b6ee1c) · [Flow 11](https://mobbin.com/flows/d653f2a7-9a3e-498a-a959-95760e7e9e3f)

Checkpoint `headspace-049-after-download` in `testTodayAndPractice`.

Checkpoint `headspace-049-offline-ready` in `testCourseProgressAndReplay`.

<a id="screen-050"></a>

#### 050 · Course overview

Ten numbered circles form two rows. The first has a blue play control and later lessons carry lock icons. Download size and technique links follow.

**Adapted** · Numbered controls show completed and next lessons. Any lesson can be selected for practice.

[Mobbin screen](https://mobbin.com/screens/7b8764c9-fc7c-4242-adad-24ab3e553dd4) · [Local PNG](../references/mobbin/screens/050.png) · [Flow 10](https://mobbin.com/flows/5ae153d3-7453-4bc6-97b2-84f509b6ee1c)

Checkpoint `headspace-050-before-first-session` in `testCourseProgressAndReplay`.

Checkpoint `headspace-050-course-overview` in `testExploreAndSearch`.

<a id="screen-051"></a>

#### 051 · Course in progress

Two green checks now precede the blue third lesson. The bottom action advances to the next session instead of starting the course.

**Native** · Completion records are keyed by course and lesson, so replays do not double-count progress.

[Mobbin screen](https://mobbin.com/screens/32da2a59-dfc5-4531-8399-cca202fc29b3) · [Local PNG](../references/mobbin/screens/051.png) · [Flow 10](https://mobbin.com/flows/5ae153d3-7453-4bc6-97b2-84f509b6ee1c)

Checkpoint `headspace-051-course-progress` in `testCourseProgressAndReplay`.

<a id="screen-052"></a>

#### 052 · Course discovery tail

Below the numbered overview, the download block leads into technique rows and two related courses with matching covers.

**Adapted** · The full lesson list is followed by related local courses. Their progress rows lead directly to course detail.

[Mobbin screen](https://mobbin.com/screens/0e468ba5-1a8b-43bf-9e2b-74bfaae2ed7c) · [Local PNG](../references/mobbin/screens/052.png) · [Flow 10](https://mobbin.com/flows/5ae153d3-7453-4bc6-97b2-84f509b6ee1c)

Checkpoint `headspace-052-related-courses` in `testCourseProgressAndReplay`.

<a id="screen-053"></a>

#### 053 · Transfer underway

The download row enters a transient progress state before changing to the completed cloud.

**Adapted** · While checking, the app compares each included audio file with its SHA-256 digest. The UI test holds the transient indicator for three seconds for capture. There is no network transfer.

[Mobbin screen](https://mobbin.com/screens/bfd89c62-3e81-4d34-9c88-e6e444ff8288) · [Local PNG](../references/mobbin/screens/053.png) · [Flow 11](https://mobbin.com/flows/d653f2a7-9a3e-498a-a959-95760e7e9e3f)

Checkpoint `headspace-053-checking-media` in `testTodayAndPractice`.

<a id="screen-054"></a>

#### 054 · Older course detail

A previous revision places the heart and share actions beside the title. Wide rectangular teacher rows use a dark fill for selection.

**Adapted** · Favorite an entire course from the newer detail layout. The header controls follow the current design.

[Mobbin screen](https://mobbin.com/screens/237c6ccd-c93d-42b9-9e0d-9a5fdf9c4100) · [Local PNG](../references/mobbin/screens/054.png) · [Flow 12](https://mobbin.com/flows/4fe51e13-6516-4f41-8c7b-84080af2b5e2)

Checkpoint `headspace-054-before-favorite` in `testCourseProgressAndReplay`.

<a id="screen-055"></a>

#### 055 · Older favorite state

The outlined heart turns red. Course position and current teacher stay unchanged.

**Adapted** · Tapping the new hero heart updates the same favorite collection and leaves the current lesson unchanged. The comparison retains the older course as a visual target.

[Mobbin screen](https://mobbin.com/screens/276f6a48-283e-4654-b549-587e4084bff9) · [Local PNG](../references/mobbin/screens/055.png) · [Flow 12](https://mobbin.com/flows/4fe51e13-6516-4f41-8c7b-84080af2b5e2)

Checkpoint `headspace-055-favorite-course` in `testCourseProgressAndReplay`.

### Captions, morning activity and breathing

<a id="screen-056"></a>

#### 056 · Caption controls

A small sheet presents independent caption and haptic rows. The haptic choice is inactive while captions are off.

**Native** · The gear opens these controls. Additional sound, transcript and timer options live lower in the sheet.

[Mobbin screen](https://mobbin.com/screens/d1e9df65-1ac9-4f39-9063-ed9ea7f13aac) · [Local PNG](../references/mobbin/screens/056.png) · [Flow 13](https://mobbin.com/flows/bf7066bc-ccaf-480c-a67e-439f44674cae)

Checkpoint `headspace-056-captions-off` in `testTodayAndPractice`.

<a id="screen-057"></a>

#### 057 · Captions enabled

The first toggle turns blue and the second becomes available. The paused stage remains visible behind the sheet.

**Native** · The preference persists across sessions. A supported device can issue a light tap for a new caption.

[Mobbin screen](https://mobbin.com/screens/fc2d5a3a-0efe-45bc-9cfb-9c5806971db9) · [Local PNG](../references/mobbin/screens/057.png) · [Flow 13](https://mobbin.com/flows/bf7066bc-ccaf-480c-a67e-439f44674cae)

Checkpoint `headspace-057-captions-on` in `testTodayAndPractice`.

<a id="screen-058"></a>

#### 058 · Caption displayed

A compact dark translucent strip appears above the scrubber while the guide speaks, leaving the stage controls in place.

**Native** · Caption timing is taken from the active narrator’s local cue boundaries.

[Mobbin screen](https://mobbin.com/screens/13ea0db1-89cb-4e4d-85e9-9bd6740210be) · [Local PNG](../references/mobbin/screens/058.png) · [Flow 13](https://mobbin.com/flows/bf7066bc-ccaf-480c-a67e-439f44674cae)

Checkpoint `headspace-058-caption-visible` in `testTodayAndPractice`.

<a id="screen-059"></a>

#### 059 · Morning feature playing

An edge-to-edge video replaces the meditation stage. The white center pause button is flanked by skip controls, with timing at the bottom.

**Adapted** · A native animation follows the narration of a moving patch of light on a kitchen table. Skip and pause controls operate on both the drawing and the audio clock.

[Mobbin screen](https://mobbin.com/screens/6882c210-b6a5-428f-b072-8c2c31c9ff74) · [Local PNG](../references/mobbin/screens/059.png) · [Flow 14](https://mobbin.com/flows/6a761b42-c060-4782-ac8c-89c806480c87)

Checkpoint `headspace-059-wake-up` in `testDailyActivitiesAndCompletion`.

<a id="screen-060"></a>

#### 060 · Morning feature paused

The central transport icon turns into a play triangle. The backdrop, timing and skip controls remain in place.

**Native** · Pause freezes the timeline and artwork. Scrubbing or fifteen-second skips move both sound and visual phase.

[Mobbin screen](https://mobbin.com/screens/418cba49-c2c1-46ff-91cb-86242a022b5d) · [Local PNG](../references/mobbin/screens/060.png) · [Flow 14](https://mobbin.com/flows/6a761b42-c060-4782-ac8c-89c806480c87)

Checkpoint `headspace-060-wake-up-paused` in `testDailyActivitiesAndCompletion`.

<a id="screen-061"></a>

#### 061 · Quote segment

The pager advances to a second panel. Bold centered type replaces the live-action backdrop, while the timeline and skip controls remain over a dark translucent layer.

**Native** · A two-dot pager can jump between an original animation and a closing reflection over moving green leaves.

[Mobbin screen](https://mobbin.com/screens/8c4317cb-96fb-4fe0-a752-58da310a3f2c) · [Local PNG](../references/mobbin/screens/061.png) · [Flow 14](https://mobbin.com/flows/6a761b42-c060-4782-ac8c-89c806480c87)

Checkpoint `headspace-061-wake-up-card` in `testDailyActivitiesAndCompletion`.

<a id="screen-062"></a>

#### 062 · Unobstructed quote

After controls fade, a green composition and high-contrast line of text remain, with only the bottom progress indicator showing.

**Native** · Tapping the background hides the controls so the closing words stand on their own. They are drawn from the local script.

[Mobbin screen](https://mobbin.com/screens/32194503-c59a-481f-addb-5884fc58a5d5) · [Local PNG](../references/mobbin/screens/062.png) · [Flow 14](https://mobbin.com/flows/6a761b42-c060-4782-ac8c-89c806480c87)

Checkpoint `headspace-062-wake-up-quote` in `testDailyActivitiesAndCompletion`.

<a id="screen-063"></a>

#### 063 · Final activity in focus

Two green checks precede an orange marker and a yellow breath card with a pale pink flower. The reflection prompts sit immediately below.

**Native** · Completing the animation advances to the breathing exercise without interrupting browsing.

[Mobbin screen](https://mobbin.com/screens/e7803ebc-bcb1-4a3b-a73c-31135b536c30) · [Local PNG](../references/mobbin/screens/063.png) · [Flow 14](https://mobbin.com/flows/6a761b42-c060-4782-ac8c-89c806480c87)

Checkpoint `headspace-063-third-activity` in `testDailyActivitiesAndCompletion`.

<a id="screen-064"></a>

#### 064 · Care cross-promotion

A white promotional modal overlays the third activity, pairing a portrait with a coverage action and a close control.

**Adapted** · The breathing player offers an optional Care introduction. Opening it pauses an active session. Closing the card restores playback. Choosing the preview keeps playback paused.

[Mobbin screen](https://mobbin.com/screens/581316c2-9077-48a5-b11c-3d4c5a05b138) · [Local PNG](../references/mobbin/screens/064.png) · [Flow 14](https://mobbin.com/flows/6a761b42-c060-4782-ac8c-89c806480c87)

Checkpoint `headspace-064-care-card` in `testDailyActivitiesAndCompletion`.

<a id="screen-065"></a>

#### 065 · Flower exercise

A white-petaled flower on yellow fills the breathing stage behind the pause and fifteen-second controls. A remaining-breath count sits high in the view.

**Adapted** · The local flower moves with a timed breathing cue. The stage has a central pause target and scrubber.

[Mobbin screen](https://mobbin.com/screens/66f1b34c-3e4a-4fff-b856-869e81209f82) · [Local PNG](../references/mobbin/screens/065.png) · [Flow 14](https://mobbin.com/flows/6a761b42-c060-4782-ac8c-89c806480c87)

Checkpoint `headspace-065-flower` in `testDailyActivitiesAndCompletion`.

<a id="screen-066"></a>

#### 066 · Final exhale

The player overlay disappears. A large white direction and zero remaining count sit above an unobstructed flower as the timeline finishes.

**Adapted** · The native visual guide ends at one minute and routes to the same completion surface as other practices.

[Mobbin screen](https://mobbin.com/screens/6a12972b-ef65-4fe6-8c5c-3e9466f5f865) · [Local PNG](../references/mobbin/screens/066.png) · [Flow 14](https://mobbin.com/flows/6a761b42-c060-4782-ac8c-89c806480c87)

Checkpoint `headspace-066-flower-focus` in `testDailyActivitiesAndCompletion`.

### Explore, search and the featured collection

<a id="screen-067"></a>

#### 067 · Explore landing

A pill-shaped search field precedes four muted topic buttons. A bright orange feature and a light program block introduce the scrollable catalog.

**Native** · Meditate, Sleep, Move and Focus open independent local topic pages. Breathing is also available in the collection list.

[Mobbin screen](https://mobbin.com/screens/9fb74046-d5b5-4af9-9204-78cacdd67661) · [Local PNG](../references/mobbin/screens/067.png) · [Flow 15](https://mobbin.com/flows/c1f4c734-34a2-45d4-ac1c-23557c57b4c0) · [Flow 16](https://mobbin.com/flows/051e48f5-734d-4f5a-a1bc-60912ef57abf) · [Flow 17](https://mobbin.com/flows/4115412d-f5e4-4b90-899c-e2fb2cf84e25) · [Flow 18](https://mobbin.com/flows/caa8c518-e636-4131-a14a-c98c76e84384)

Checkpoint `headspace-067-above-featured` in `testCollectionsAndPrograms`.

Checkpoint `headspace-067-explore` in `testExploreAndSearch`.

<a id="screen-068"></a>

#### 068 · Collection list begins

The last program tile peeks above stacked warm collection cards. Each card balances a two-line description against a cropped illustration at the right.

**Native** · The Podcasts collection and the first catalog groups are reachable in this scroll region.

[Mobbin screen](https://mobbin.com/screens/d05b1798-9389-4073-999b-693b84cca19e) · [Local PNG](../references/mobbin/screens/068.png) · [Flow 15](https://mobbin.com/flows/c1f4c734-34a2-45d4-ac1c-23557c57b4c0) · [Flow 21](https://mobbin.com/flows/4582421d-d77f-4b59-a7d0-35ff2f0bc9d2)

Checkpoint `headspace-068-collections` in `testCollectionsAndPrograms`.

<a id="screen-069"></a>

#### 069 · Additional collections

Further down the same list, mindfulness, eating, wake-up and video themes share the same card geometry. The bottom tab bar stays fixed.

**Adapted** · The local series has fewer collections. Its final rows lead directly to original exercises or the morning story.

[Mobbin screen](https://mobbin.com/screens/a2a14b62-94c2-4db3-9dbf-5aa5b39c39b9) · [Local PNG](../references/mobbin/screens/069.png) · [Flow 15](https://mobbin.com/flows/c1f4c734-34a2-45d4-ac1c-23557c57b4c0)

Checkpoint `headspace-069-all-collections` in `testDailyRecommendations`.

Checkpoint `headspace-069-lower-collections` in `testCollectionsAndPrograms`.

<a id="screen-070"></a>

#### 070 · Search in focus

The input gains an outline, the keyboard rises and a centered collage with a brief instruction fills the remaining empty area.

**Native** · The custom search field opens above a native illustration and short directions. Saved queries and suggested searches remain discoverable.

[Mobbin screen](https://mobbin.com/screens/a2e958cd-8c36-4054-b763-c776e5f69fa5) · [Local PNG](../references/mobbin/screens/070.png) · [Flow 16](https://mobbin.com/flows/051e48f5-734d-4f5a-a1bc-60912ef57abf)

Checkpoint `headspace-070-search` in `testExploreAndSearch`.

<a id="screen-071"></a>

#### 071 · Search results

Entering a meditation term replaces the empty state with compact image rows. Different formats coexist, including audio sessions, videos and a course.

**Native** · The local search includes course names, titles, type, topic and description. Filters narrow the results.

[Mobbin screen](https://mobbin.com/screens/0453b748-f7d2-48c7-80bb-d753f4553297) · [Local PNG](../references/mobbin/screens/071.png) · [Flow 16](https://mobbin.com/flows/051e48f5-734d-4f5a-a1bc-60912ef57abf)

Checkpoint `headspace-071-results` in `testExploreAndSearch`.

<a id="screen-072"></a>

#### 072 · Scrolled results

The search field stays at the top while later matches and their durations move beneath. The current query remains editable.

**Native** · The query is remembered when submitted or when leaving search. Clearing a saved query does not change the catalog.

[Mobbin screen](https://mobbin.com/screens/7e28829a-505f-44ac-b26b-7f4b9167fbfd) · [Local PNG](../references/mobbin/screens/072.png) · [Flow 16](https://mobbin.com/flows/051e48f5-734d-4f5a-a1bc-60912ef57abf)

Checkpoint `headspace-072-more-results` in `testExploreAndSearch`.

<a id="screen-073"></a>

#### 073 · Featured collection

An orange header with a short collection label and a back chevron curves into a large featured tile. A themed section begins immediately below.

**Adapted** · A native illustration and an original reflection exercise replace the reference presenter.

[Mobbin screen](https://mobbin.com/screens/5a79e50e-f7ec-4ec5-b6fb-e8ca83ef84fa) · [Local PNG](../references/mobbin/screens/073.png) · [Flow 17](https://mobbin.com/flows/4115412d-f5e4-4b90-899c-e2fb2cf84e25)

Checkpoint `headspace-073-featured` in `testCollectionsAndPrograms`.

<a id="screen-074"></a>

#### 074 · Featured stories

Scrolling shortens the top banner. Two portrait tiles sit above a second two-column set of small advice cards.

**Adapted** · Horizontal shelves replace the fixed portrait grid. Each opens a matching local detail page.

[Mobbin screen](https://mobbin.com/screens/7a42bbe4-fea2-4f36-bc7e-6f9cc4ba2a1d) · [Local PNG](../references/mobbin/screens/074.png) · [Flow 17](https://mobbin.com/flows/4115412d-f5e4-4b90-899c-e2fb2cf84e25)

Checkpoint `headspace-074-featured-exercises` in `testCollectionsAndPrograms`.

<a id="screen-075"></a>

#### 075 · Collection lower sections

More advice tiles continue before a self-care section changes the visual language to bright illustrations.

**Adapted** · Additional listening and practice shelves present original material without licensed expert clips.

[Mobbin screen](https://mobbin.com/screens/6a279b52-7e71-489c-ae0f-c0a5963af13d) · [Local PNG](../references/mobbin/screens/075.png) · [Flow 17](https://mobbin.com/flows/4115412d-f5e4-4b90-899c-e2fb2cf84e25)

Checkpoint `headspace-075-collection-end` in `testCollectionsAndPrograms`.

### Program enrollment and podcasts

<a id="screen-076"></a>

#### 076 · Sleep program overview

A blue night header frames the program identity. Metadata, a short plan description and the first expandable part lead into a pinned begin action.

**Adapted** · The local six-session plan has a night theme and three parts, with original stories and soundscapes.

[Mobbin screen](https://mobbin.com/screens/3ab1a91f-775e-4f76-9610-f6ca895349e7) · [Local PNG](../references/mobbin/screens/076.png) · [Flow 18](https://mobbin.com/flows/caa8c518-e636-4131-a14a-c98c76e84384)

Checkpoint `headspace-076-sleep-program` in `testCollectionsAndPrograms`.

<a id="screen-077"></a>

#### 077 · Program parts

The scroll reveals all three numbered parts and their expansion controls. A fixed bottom button remains available regardless of reading position.

**Native** · Each part can be explored before enrollment. Begin records the active program.

[Mobbin screen](https://mobbin.com/screens/43017efe-d5ed-4074-931b-e63c5d0f1b59) · [Local PNG](../references/mobbin/screens/077.png) · [Flow 18](https://mobbin.com/flows/caa8c518-e636-4131-a14a-c98c76e84384)

Checkpoint `headspace-077-sleep-parts` in `testCollectionsAndPrograms`.

<a id="screen-078"></a>

#### 078 · First program session

The title moves into a compact blue bar. The current activity expands into an illustrated card with a play action, with smaller upcoming items below.

**Native** · Selecting a session launches the local player and preserves the program identifier.

[Mobbin screen](https://mobbin.com/screens/34c203d9-ed6a-4935-90cf-ae450416e9d3) · [Local PNG](../references/mobbin/screens/078.png) · [Flow 18](https://mobbin.com/flows/caa8c518-e636-4131-a14a-c98c76e84384) · [Flow 19](https://mobbin.com/flows/0546c8a1-12c6-4bdf-a672-0b0adb2799d1)

Checkpoint `headspace-078-enrolled` in `testCollectionsAndPrograms`.

<a id="screen-079"></a>

#### 079 · Presenter video

A full-screen portrait video introduces the guide against a softly lit interior. The overlay gives the speaker’s name and role.

**Adapted** · Play a ten-second portrait introduction to Lily, a fictional animated guide. The film uses an original room and character, with voice cues from the local evening practice. Tap to pause, scrub, switch on captions or read a transcript. Closing leaves progress unchanged. Starting the practice opens the next session.

[Mobbin screen](https://mobbin.com/screens/23e63801-e7a2-45bd-86bb-dd07b6a36d31) · [Local PNG](../references/mobbin/screens/079.png) · [Flow 19](https://mobbin.com/flows/0546c8a1-12c6-4bdf-a672-0b0adb2799d1)

Checkpoint `headspace-079-sleep-guide` in `testCollectionsAndPrograms`.

<a id="screen-080"></a>

#### 080 · Next session after playback

An earlier activity contracts into a checked row and a new card grows into focus. The overflow control stays at the upper right.

**Native** · Finishing a program activity advances to the next incomplete item. Completed content remains replayable.

[Mobbin screen](https://mobbin.com/screens/99e475d3-6e41-4266-aad1-8a2f1e781f2d) · [Local PNG](../references/mobbin/screens/080.png) · [Flow 19](https://mobbin.com/flows/0546c8a1-12c6-4bdf-a672-0b0adb2799d1) · [Flow 20](https://mobbin.com/flows/2b4f5493-d9f5-4a7c-a124-852264a6db92)

Checkpoint `headspace-080-next-program-step` in `testCollectionsAndPrograms`.

<a id="screen-081"></a>

#### 081 · Program options

A short action sheet dims the session list. The overview route is dark and the destructive leave route is red.

**Native** · The two targets return to the program information or request confirmation before leaving.

[Mobbin screen](https://mobbin.com/screens/ccd4130d-a5ab-4baa-aa88-fd230f116a4f) · [Local PNG](../references/mobbin/screens/081.png) · [Flow 20](https://mobbin.com/flows/2b4f5493-d9f5-4a7c-a124-852264a6db92)

Checkpoint `headspace-081-program-options` in `testCollectionsAndPrograms`.

<a id="screen-082"></a>

#### 082 · Leave confirmation

The second dialog emphasizes the choice to leave and includes a separate stay action. Progress can be revisited later.

**Native** · Confirmation clears the active choice but keeps completion records. Staying dismisses the alert.

[Mobbin screen](https://mobbin.com/screens/d02a0c65-6828-4380-8dad-94173038bb8d) · [Local PNG](../references/mobbin/screens/082.png) · [Flow 20](https://mobbin.com/flows/2b4f5493-d9f5-4a7c-a124-852264a6db92)

Checkpoint `headspace-082-leave-confirmation` in `testCollectionsAndPrograms`.

<a id="screen-083"></a>

#### 083 · Explore after leaving

The original four-topic Explore surface returns with the sleep program still discoverable. Its layout closely resembles frame 067.

**Native** · Selecting the program again reuses saved progress.

[Mobbin screen](https://mobbin.com/screens/22b861df-e8d9-4284-a4f9-a25dc6c6dbcc) · [Local PNG](../references/mobbin/screens/083.png) · [Flow 20](https://mobbin.com/flows/2b4f5493-d9f5-4a7c-a124-852264a6db92)

Checkpoint `headspace-083-after-leaving` in `testCollectionsAndPrograms`.

<a id="screen-084"></a>

#### 084 · Podcast collection

A pale header introduces a two-column wall of colorful show covers. Each card identifies the content as a podcast.

**Adapted** · The local show catalog contains one original series with two complete episodes.

[Mobbin screen](https://mobbin.com/screens/88f913f3-93b8-4568-a460-22269313276f) · [Local PNG](../references/mobbin/screens/084.png) · [Flow 21](https://mobbin.com/flows/4582421d-d77f-4b59-a7d0-35ff2f0bc9d2)

Checkpoint `headspace-084-podcasts` in `testCollectionsAndPrograms`.

<a id="screen-085"></a>

#### 085 · Show overview

A wide bright cover sits under back, favorite and share controls. A short show introduction leads into vertically stacked episode cards.

**Adapted** · Open Radio uses its own cover, show description and two selectable episode summaries.

[Mobbin screen](https://mobbin.com/screens/f2297328-ef5d-42b9-96ba-e851f428f5e4) · [Local PNG](../references/mobbin/screens/085.png) · [Flow 21](https://mobbin.com/flows/4582421d-d77f-4b59-a7d0-35ff2f0bc9d2) · [Flow 22](https://mobbin.com/flows/47043f3d-042c-49c6-9555-d013b7ecabb9)

Checkpoint `headspace-085-episodes` in `testCollectionsAndPrograms`.

<a id="screen-086"></a>

#### 086 · More episodes

The cover scrolls away while the back action remains at the top. A list of compact rows exposes summaries, play symbols and durations.

**Adapted** · The back button remains in view above the scrolling list. Each original episode opens details and a working player.

[Mobbin screen](https://mobbin.com/screens/00addfdd-0878-4fdb-be2f-c1d3cbc78c5c) · [Local PNG](../references/mobbin/screens/086.png) · [Flow 21](https://mobbin.com/flows/4582421d-d77f-4b59-a7d0-35ff2f0bc9d2)

Checkpoint `headspace-086-more-episodes` in `testCollectionsAndPrograms`.

<a id="screen-087"></a>

#### 087 · Episode page

The show cover remains consistent while the main heading changes to the selected episode. Its summary and download area sit above a persistent play control.

**Adapted** · Each episode has an original title, transcript, playback choices and a download pin.

[Mobbin screen](https://mobbin.com/screens/4032b06d-038a-437b-a09b-051bbae2f65b) · [Local PNG](../references/mobbin/screens/087.png) · [Flow 22](https://mobbin.com/flows/47043f3d-042c-49c6-9555-d013b7ecabb9)

Checkpoint `headspace-087-episode` in `testCollectionsAndPrograms`.

<a id="screen-088"></a>

#### 088 · Related episodes

After scrolling, a download row and a pair of related stories appear beneath the long episode description. Play remains visible at the bottom.

**Adapted** · The local page offers a transcript and download pin. Other episodes remain available from the show page.

[Mobbin screen](https://mobbin.com/screens/a78fa801-5ec5-43b7-b6ab-d65f4a50425d) · [Local PNG](../references/mobbin/screens/088.png) · [Flow 22](https://mobbin.com/flows/47043f3d-042c-49c6-9555-d013b7ecabb9)

Checkpoint `headspace-088-episode-download` in `testCollectionsAndPrograms`.

<a id="screen-089"></a>

#### 089 · Podcast playback

The yellow, orange and amber stage returns. Paired fifteen-second controls flank the central transport button. The lower action row includes sharing and settings.

**Native** · Podcast playback uses the same timing engine as meditation with forward and back controls.

[Mobbin screen](https://mobbin.com/screens/217e3e4c-e51e-4bee-ade4-f28e21d563f3) · [Local PNG](../references/mobbin/screens/089.png) · [Flow 22](https://mobbin.com/flows/47043f3d-042c-49c6-9555-d013b7ecabb9)

Checkpoint `headspace-089-podcast-player` in `testCollectionsAndPrograms`.

### Ebb introduction, reflection and voice input

<a id="screen-090"></a>

#### 090 · First Ebb visit

A rounded introductory panel explains the role of the conversation feature, sensitive topics and privacy. A large Continue button and a quieter deferral option close the panel.

**Adapted** · An explicit explanation introduces a local, scripted journal. It offers no real-time support or diagnosis.

[Mobbin screen](https://mobbin.com/screens/68544b09-ad43-418a-a6c5-42c2c743269d) · [Local PNG](../references/mobbin/screens/090.png) · [Flow 23](https://mobbin.com/flows/32448534-f9c6-4043-bca9-aea449b3bbed)

Checkpoint `headspace-090-intro` in `testReflection`.

<a id="screen-091"></a>

#### 091 · Empty reflection

The warm gradient recedes into white behind a small face, an opening question and feedback controls. Suggested topics sit just above the composer.

**Native** · Typed input and sample prompts initiate the local reflection. The keyboard remains optional.

[Mobbin screen](https://mobbin.com/screens/5a732175-abe9-493e-a81b-1832e1980b41) · [Local PNG](../references/mobbin/screens/091.png) · [Flow 23](https://mobbin.com/flows/32448534-f9c6-4043-bca9-aea449b3bbed) · [Flow 24](https://mobbin.com/flows/9ea260a2-ba34-410f-82f8-1bd547c60379)

Checkpoint `headspace-091-conversation` in `testReflection`.

<a id="screen-092"></a>

#### 092 · First exchange

A right-aligned user bubble is followed by a shorter left-aligned question and a feedback row. The composer returns to its empty Talk state.

**Adapted** · The app advances to a prompt written in advance. A local rule will later choose a related practice.

[Mobbin screen](https://mobbin.com/screens/0959cdd3-4ffe-4ec4-9aa2-9922abb56292) · [Local PNG](../references/mobbin/screens/092.png) · [Flow 23](https://mobbin.com/flows/32448534-f9c6-4043-bca9-aea449b3bbed)

Checkpoint `headspace-092-next-prompt` in `testReflection`.

<a id="screen-093"></a>

#### 093 · Composer filled

Typing replaces Talk with a dark send arrow while the earlier exchange stays visible. The multiline field keeps the draft until submission.

**Native** · Whitespace-only entries cannot be submitted. Only submitted words are stored.

[Mobbin screen](https://mobbin.com/screens/4c2f4980-d6ed-4421-954f-b1d3d721472f) · [Local PNG](../references/mobbin/screens/093.png) · [Flow 23](https://mobbin.com/flows/32448534-f9c6-4043-bca9-aea449b3bbed)

Checkpoint `headspace-093-composer` in `testReflection`.

<a id="screen-094"></a>

#### 094 · Further exchange

A new reply and a longer response extend the thread. Later messages move upward to keep the composer available.

**Adapted** · The local journal has three turns and a related session, without a generative response service.

[Mobbin screen](https://mobbin.com/screens/a33118dd-cabd-42d4-9934-7318435adae7) · [Local PNG](../references/mobbin/screens/094.png) · [Flow 23](https://mobbin.com/flows/32448534-f9c6-4043-bca9-aea449b3bbed) · [Flow 27](https://mobbin.com/flows/753b413c-c900-449e-82c3-1e34c7a1605c) · [Flow 28](https://mobbin.com/flows/eb3ca1c6-c2c7-4aa1-926d-87033562492b)

Checkpoint `headspace-094-conversation` in `testReflection`.

<a id="screen-095"></a>

#### 095 · Voice disclosure

A small bright card over a dimmed chat asks for microphone access and offers a text alternative. The underlying conversation is preserved.

**Native** · Choosing text returns without requesting any permission. On-device recognition is attempted only after explicit activation.

[Mobbin screen](https://mobbin.com/screens/9b7777dc-ac02-4cdd-bfec-a6d7410f3b62) · [Local PNG](../references/mobbin/screens/095.png) · [Flow 24](https://mobbin.com/flows/9ea260a2-ba34-410f-82f8-1bd547c60379)

Checkpoint `headspace-095-microphone-choice` in `testReflection`.

<a id="screen-096"></a>

#### 096 · Voice walkthrough begins

A dark tip points to the microphone below the large orb and introduces muting. Its footer indicates the first step of a short tour.

**Native** · See how voice works opens a three-step control walkthrough. It identifies the mute and stop controls with the microphone off.

[Mobbin screen](https://mobbin.com/screens/ac582969-f8bf-4e48-b0f2-1004ab899907) · [Local PNG](../references/mobbin/screens/096.png) · [Flow 24](https://mobbin.com/flows/9ea260a2-ba34-410f-82f8-1bd547c60379)

Checkpoint `headspace-096-voice-controls` in `testReflection`.

<a id="screen-097"></a>

#### 097 · Voice walkthrough ends

A final tip points toward the resources menu and includes navigation back through the tutorial. The obscured voice stage remains visible behind it.

**Native** · Advance through the draft explanation to the options tip. Back, next and close work without requesting microphone access.

[Mobbin screen](https://mobbin.com/screens/745838f9-648b-45c1-8a63-b9c06264a8bc) · [Local PNG](../references/mobbin/screens/097.png) · [Flow 24](https://mobbin.com/flows/9ea260a2-ba34-410f-82f8-1bd547c60379)

Checkpoint `headspace-097-voice-options` in `testReflection`.

<a id="screen-098"></a>

#### 098 · Voice as default

A bottom sheet asks whether future conversations should start in voice mode. The illustrated stage is dimmed until a choice is made.

**Adapted** · The final choice enables spoken prompts or defers the decision. No preference enables automatic microphone capture.

[Mobbin screen](https://mobbin.com/screens/ea6bce68-4764-47c8-996c-0216ada07c40) · [Local PNG](../references/mobbin/screens/098.png) · [Flow 24](https://mobbin.com/flows/9ea260a2-ba34-410f-82f8-1bd547c60379)

Checkpoint `headspace-098-voice-preference` in `testReflection`.

<a id="screen-099"></a>

#### 099 · Connecting voice

A compact connecting message overlays a large peach orb. A cancel control replaces the normal send action during startup.

**Adapted** · A cancellable starting state precedes local recognition. The AWS test transport uses a fixed three-second connection and opens no device inputs.

[Mobbin screen](https://mobbin.com/screens/c723d8e3-5e71-4fbf-9753-6e45f0d984e8) · [Local PNG](../references/mobbin/screens/099.png) · [Flow 24](https://mobbin.com/flows/9ea260a2-ba34-410f-82f8-1bd547c60379)

Checkpoint `headspace-099-connecting` in `testReflection`.

<a id="screen-100"></a>

#### 100 · Live voice state

The face becomes more vivid and the composer displays a microphone and Stop action. Suggested prompts remain visible above the controls.

**Adapted** · Real input requires on-device transcription support. The labeled example exercises the same mute and stop interface without microphone access.

[Mobbin screen](https://mobbin.com/screens/44545523-fcf9-44ae-8edf-bf3792e9a494) · [Local PNG](../references/mobbin/screens/100.png) · [Flow 24](https://mobbin.com/flows/9ea260a2-ba34-410f-82f8-1bd547c60379) · [Flow 25](https://mobbin.com/flows/58863e07-dc30-4b0d-95e5-9b08d1bc86ad)

Checkpoint `headspace-100-voice` in `testReflection`.

<a id="screen-101"></a>

#### 101 · After voice

The conversation returns to text. A dark floating prompt asks for a rating of the voice interaction.

**Native** · Stopping a voice input session opens a separate optional rating. The current draft can still be edited.

[Mobbin screen](https://mobbin.com/screens/00b4683d-dfec-4d37-8d06-ee392be2a7dd) · [Local PNG](../references/mobbin/screens/101.png) · [Flow 24](https://mobbin.com/flows/9ea260a2-ba34-410f-82f8-1bd547c60379) · [Flow 26](https://mobbin.com/flows/e0f7e485-ddad-4675-afd8-27ffb5e3c7ab)

Checkpoint `headspace-101-rate-voice` in `testReflection`.

<a id="screen-102"></a>

#### 102 · Microphone muted

The microphone control changes color and a short notification reports that input has stopped. The full voice stage remains open.

**Native** · On device, muting pauses the audio engine. Stop ends the recognition request and keeps the transcript editable.

[Mobbin screen](https://mobbin.com/screens/428cbd26-7bea-47e7-bb20-bd1da2a62e02) · [Local PNG](../references/mobbin/screens/102.png) · [Flow 25](https://mobbin.com/flows/58863e07-dc30-4b0d-95e5-9b08d1bc86ad)

Checkpoint `headspace-102-muted` in `testReflection`.

<a id="screen-103"></a>

#### 103 · Voice rating acknowledgement

A dark confirmation strip with a green check briefly replaces the voice feedback prompt and then clears.

**Native** · Either rating updates a single local preference. A confirmation appears for three seconds. Skip dismisses the question without recording a choice.

[Mobbin screen](https://mobbin.com/screens/7e7e9cd1-86d6-457f-b1ca-46e45ec8227c) · [Local PNG](../references/mobbin/screens/103.png) · [Flow 26](https://mobbin.com/flows/e0f7e485-ddad-4675-afd8-27ffb5e3c7ab)

Checkpoint `headspace-103-voice-feedback` in `testReflection`.

<a id="screen-104"></a>

#### 104 · Text rating

The selected feedback thumb changes to a filled icon directly beneath the latest response. The rest of the conversation is unchanged.

**Native** · A saved response can carry helpful or unhelpful feedback without sending it elsewhere.

[Mobbin screen](https://mobbin.com/screens/2bb94411-6de6-454a-ae97-a1c905f8c594) · [Local PNG](../references/mobbin/screens/104.png) · [Flow 27](https://mobbin.com/flows/753b413c-c900-449e-82c3-1e34c7a1605c)

Checkpoint `headspace-104-feedback` in `testReflection`.

### Reflection history and voice preferences

<a id="screen-105"></a>

#### 105 · Conversation options

A white bottom sheet groups history, voice preferences and links to resources. The underlying thread remains in place for dismissal.

**Native** · The menu routes to history, voice selection, spoken prompts, a local disclosure and offline support.

[Mobbin screen](https://mobbin.com/screens/c7963ccb-3dfd-40d8-b9ad-b1fb2293bf01) · [Local PNG](../references/mobbin/screens/105.png) · [Flow 28](https://mobbin.com/flows/eb3ca1c6-c2c7-4aa1-926d-87033562492b) · [Flow 30](https://mobbin.com/flows/9260b606-8a19-4db0-a061-4d3a08ddd475)

Checkpoint `headspace-105-options` in `testReflection`.

<a id="screen-106"></a>

#### 106 · Reflection history

White rounded cards over a warm gradient show a topic, a brief excerpt, an overflow action and a date. Entries are stacked vertically.

**Native** · Submitted conversations and explicit mood notes are stored independently and can be removed separately.

[Mobbin screen](https://mobbin.com/screens/d27b66b3-cbe8-4612-bcec-eb51d9a4cbab) · [Local PNG](../references/mobbin/screens/106.png) · [Flow 28](https://mobbin.com/flows/eb3ca1c6-c2c7-4aa1-926d-87033562492b) · [Flow 29](https://mobbin.com/flows/903d0efd-8625-4dc1-929a-6383acebf43d)

Checkpoint `headspace-106-history` in `testReflection`.

<a id="screen-107"></a>

#### 107 · Archived transcript

A tinted header gives way to alternating speaker labels and longer blocks of selectable text. A back button returns to the saved list.

**Native** · Read-only review retrieves each prompt and stored answer in order without starting new input.

[Mobbin screen](https://mobbin.com/screens/f86e56c5-23c8-4723-a889-73e394a57b81) · [Local PNG](../references/mobbin/screens/107.png) · [Flow 28](https://mobbin.com/flows/eb3ca1c6-c2c7-4aa1-926d-87033562492b)

Checkpoint `headspace-107-transcript` in `testReflection`.

<a id="screen-108"></a>

#### 108 · Delete menu

An overflow action dims the list and exposes a destructive option for one conversation only.

**Native** · The native menu captures the selected item identifier and opens a confirmation.

[Mobbin screen](https://mobbin.com/screens/7887a4bd-ce0f-45d0-b08f-046371397102) · [Local PNG](../references/mobbin/screens/108.png) · [Flow 29](https://mobbin.com/flows/903d0efd-8625-4dc1-929a-6383acebf43d)

Checkpoint `headspace-108-delete-menu` in `testReflection`.

<a id="screen-109"></a>

#### 109 · Deletion confirmation

A centered card explains that the reflection will be lost and includes an explicit destructive action. Dismissal returns to the untouched list.

**Native** · The local confirmation removes only the pending item. A canceled operation leaves every item intact.

[Mobbin screen](https://mobbin.com/screens/e79a9015-2ee3-47f8-a0a1-fd9f0ed09e18) · [Local PNG](../references/mobbin/screens/109.png) · [Flow 29](https://mobbin.com/flows/903d0efd-8625-4dc1-929a-6383acebf43d)

Checkpoint `headspace-109-delete-confirm` in `testReflection`.

<a id="screen-110"></a>

#### 110 · After deletion

The removed card disappears and remaining cards shift upward while the header and gradient stay fixed.

**Native** · Removing the last reflection shows an empty-state illustration and an action to add a new note.

[Mobbin screen](https://mobbin.com/screens/96c3c98b-1c2b-4f7e-9df5-a60758f8175b) · [Local PNG](../references/mobbin/screens/110.png) · [Flow 29](https://mobbin.com/flows/903d0efd-8625-4dc1-929a-6383acebf43d)

Checkpoint `headspace-110-history-after-deletion` in `testReflection`.

<a id="screen-111"></a>

#### 111 · First prompt voice

A large orb, a short description, a page indicator and a fixed select button occupy the expanded voice sheet.

**Adapted** · Three system speech presets offer a local preview. These controls are independent of the two prerecorded practice narrators.

[Mobbin screen](https://mobbin.com/screens/9bcd72fa-3d59-43ee-99bb-79b3c751b5d1) · [Local PNG](../references/mobbin/screens/111.png) · [Flow 30](https://mobbin.com/flows/9260b606-8a19-4db0-a061-4d3a08ddd475)

Checkpoint `headspace-111-voices` in `testReflection`.

<a id="screen-112"></a>

#### 112 · Second prompt voice

Swiping shifts the active page indicator, orb colors and descriptive label together. Selection is still provisional.

**Native** · The currently selected page determines the saved prompt voice when the user confirms.

[Mobbin screen](https://mobbin.com/screens/664f6356-5891-478a-afa7-454fc2ddd443) · [Local PNG](../references/mobbin/screens/112.png) · [Flow 30](https://mobbin.com/flows/9260b606-8a19-4db0-a061-4d3a08ddd475)

Checkpoint `headspace-112-other-voice` in `testReflection`.

<a id="screen-113"></a>

#### 113 · Updated voice setting

The options sheet now shows the second voice name inside its Voice row. The start-with-voice preference stays separate.

**Adapted** · The stored preset is shown when reopening options. Reading prompts aloud is an independent preference.

[Mobbin screen](https://mobbin.com/screens/51e179c6-52af-4403-9d16-8d0f623e753b) · [Local PNG](../references/mobbin/screens/113.png) · [Flow 30](https://mobbin.com/flows/9260b606-8a19-4db0-a061-4d3a08ddd475)

Checkpoint `headspace-113-voice-preference` in `testReflection`.

### Care landing and dashboard

<a id="screen-114"></a>

#### 114 · Initial Care surface

A saturated blue section introduces coverage with a dark pill and a large portrait overlapping a curved lower edge. Supporting copy follows below.

**Preview** · The local landing page explains that only sample records are used, and illustrates the journey without a provider portrait.

[Mobbin screen](https://mobbin.com/screens/fedc4567-4e46-4cd6-aa89-7278d7be5722) · [Local PNG](../references/mobbin/screens/114.png) · [Flow 31](https://mobbin.com/flows/413563aa-0d67-4606-84d7-d2e49cfcee05) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-114-care` in `testCareSampleJourney`.

<a id="screen-115"></a>

#### 115 · Care details

Below the lead are a group of insurer logos, another coverage button and horizontally arranged topic tiles. A process explanation starts near the bottom.

**Preview** · The open page uses illustrative steps without naming real insurers or implying coverage.

[Mobbin screen](https://mobbin.com/screens/d1ae91b6-efcd-4413-a418-41e34d24ac2e) · [Local PNG](../references/mobbin/screens/115.png) · [Flow 31](https://mobbin.com/flows/413563aa-0d67-4606-84d7-d2e49cfcee05)

Checkpoint `headspace-115-example-plans` in `testCareSampleJourney`.

<a id="screen-116"></a>

#### 116 · Care process

Icon-led steps explain how the journey moves from coverage to finding a provider and meeting. A repeated call to action follows.

**Preview** · A second entry point opens the same fictional profile walkthrough.

[Mobbin screen](https://mobbin.com/screens/c2964a33-eee9-44ec-b4d8-07ae3b2e6a16) · [Local PNG](../references/mobbin/screens/116.png) · [Flow 31](https://mobbin.com/flows/413563aa-0d67-4606-84d7-d2e49cfcee05)

Checkpoint `headspace-116-example-steps` in `testCareSampleJourney`.

<a id="screen-117"></a>

#### 117 · No upcoming visit

A gold header frames a large schedule card. Small support and team shortcuts sit just below it alongside a prompt to finish setup.

**Preview** · A registration flag controls the local dashboard. Schedule starts the three-part example journey.

[Mobbin screen](https://mobbin.com/screens/11fdc9d0-8aea-4ac7-94ae-0738f3aa3c7c) · [Local PNG](../references/mobbin/screens/117.png) · [Flow 31](https://mobbin.com/flows/413563aa-0d67-4606-84d7-d2e49cfcee05) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee) · [Flow 38](https://mobbin.com/flows/ded8ea3e-cd29-4213-bd9d-70bc44c090bf)

Checkpoint `headspace-117-after-cancellation` in `testCareSampleJourney`.

Checkpoint `headspace-117-care-home` in `testCareSampleJourney`.

<a id="screen-118"></a>

#### 118 · Upcoming visit

A date and time replace the empty booking card. Calendar export, rescheduling and cancellation are grouped underneath a masked provider identity.

**Preview** · Only an explicitly completed sample visit appears here. The app never communicates with a provider.

[Mobbin screen](https://mobbin.com/screens/7d4c6055-a6ad-40d6-ae11-76c31eaa74db) · [Local PNG](../references/mobbin/screens/118.png) · [Flow 31](https://mobbin.com/flows/413563aa-0d67-4606-84d7-d2e49cfcee05) · [Flow 36](https://mobbin.com/flows/0b828145-339a-427d-9b27-2f09236ba128) · [Flow 37](https://mobbin.com/flows/8a2b0fcd-54d3-4c37-8b7a-1cef42fb7bf1) · [Flow 39](https://mobbin.com/flows/5c087b96-4b76-4266-84f1-f93dcfc94784)

Checkpoint `headspace-118-upcoming` in `testCareSampleJourney`.

<a id="screen-119"></a>

#### 119 · After calendar action

The calendar control no longer appears on the visit card. Plan details, rescheduling and cancellation remain in the same positions.

**Adapted** · Preparing an optional calendar file and actually adding it to a calendar are distinct. No external insertion is inferred.

[Mobbin screen](https://mobbin.com/screens/6d0768aa-a18d-42b7-b04c-5471b64d5afc) · [Local PNG](../references/mobbin/screens/119.png) · [Flow 31](https://mobbin.com/flows/413563aa-0d67-4606-84d7-d2e49cfcee05) · [Flow 39](https://mobbin.com/flows/5c087b96-4b76-4266-84f1-f93dcfc94784) · [Flow 40](https://mobbin.com/flows/29ad6342-3f54-44f7-a624-7f89dad28d25)

Checkpoint `headspace-119-calendar-ready` in `testCareSampleJourney`.

<a id="screen-120"></a>

#### 120 · Care dashboard lower section

The upper session card scrolls away. Suggested next steps and small support topic tiles become the primary destinations while the tab bar stays fixed.

**Preview** · Local links open the sample schedule and offline FAQ. No health service is contacted.

[Mobbin screen](https://mobbin.com/screens/7ac275e4-20f7-483c-a43d-67df1972b236) · [Local PNG](../references/mobbin/screens/120.png) · [Flow 31](https://mobbin.com/flows/413563aa-0d67-4606-84d7-d2e49cfcee05)

Checkpoint `headspace-120-care-support-links` in `testCareSampleJourney`.

<a id="screen-121"></a>

#### 121 · Care with no new actions

In a related lower-dashboard state, a small empty message replaces new team content. The remaining help tiles and separate urgent-help entry stay visible.

**Preview** · Marking the introduction as read clears the new item. The read-again action remains available. No team monitors the app.

[Mobbin screen](https://mobbin.com/screens/b533b4dc-38f1-47e7-aca0-d3d37bd6578e) · [Local PNG](../references/mobbin/screens/121.png) · [Flow 31](https://mobbin.com/flows/413563aa-0d67-4606-84d7-d2e49cfcee05)

Checkpoint `headspace-121-care-nothing-new` in `testCareSampleJourney`.

### Registration, region and coverage

<a id="screen-122"></a>

#### 122 · Sample identity step

The first registration screen has two name fields, sparse decorative sparkles, a consent control and a disabled dark Continue action.

**Preview** · Fixed sample names are shown. The user must acknowledge the fictional profile before advancing.

[Mobbin screen](https://mobbin.com/screens/2ba0be63-42d4-4573-af72-70f8731e6556) · [Local PNG](../references/mobbin/screens/122.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-122-sample-name` in `testCareSampleJourney`.

<a id="screen-123"></a>

#### 123 · Identity acknowledged

The checkbox is now marked and Continue turns nearly black. The names remain unchanged, which isolates the gating behavior.

**Preview** · The toggle authorizes the sample walkthrough only. It is not an authorization to use real health data.

[Mobbin screen](https://mobbin.com/screens/1af71792-6929-41e7-a977-99041feeac17) · [Local PNG](../references/mobbin/screens/123.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-123-sample-checked` in `testCareSampleJourney`.

<a id="screen-124"></a>

#### 124 · Birthdate required

One formatted date field replaces the previous names. The primary action is disabled while the field is empty, and a lighter back action remains available.

**Preview** · Tapping the demonstration control fills a predetermined fictional date.

[Mobbin screen](https://mobbin.com/screens/a6d8751c-c533-467c-9864-f783fe7bdcf6) · [Local PNG](../references/mobbin/screens/124.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-124-birthdate` in `testCareSampleJourney`.

<a id="screen-125"></a>

#### 125 · Birthdate supplied

The single date field now has a value and the dark primary action becomes available. The rest of the screen stays sparse.

**Preview** · There is no free-form date entry or remote age verification.

[Mobbin screen](https://mobbin.com/screens/75ef5d76-e1fd-47c0-a68f-962a675f70ff) · [Local PNG](../references/mobbin/screens/125.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-125-birthdate-set` in `testCareSampleJourney`.

<a id="screen-126"></a>

#### 126 · Confirm date

A separate confirmation on a dimmed background asks the user to check the selected date again. Confirm and edit lead in different directions.

**Preview** · Confirm advances to the state list. Edit clears the prefilled example and keeps the same page.

[Mobbin screen](https://mobbin.com/screens/8e1bf988-4d61-4746-acf2-89a0774641f3) · [Local PNG](../references/mobbin/screens/126.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-126-confirm-dob` in `testCareSampleJourney`.

<a id="screen-127"></a>

#### 127 · State list

A short explanatory heading leads to an alphabetical list of pale rows. Each offers one circular selector and there is an alternative for living outside the listed area.

**Preview** · The sample list illustrates a subset of states with local availability rules.

[Mobbin screen](https://mobbin.com/screens/35c50ab5-2dd4-4a97-8b4f-32d2e76b4316) · [Local PNG](../references/mobbin/screens/127.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-127-region` in `testCareSampleJourney`.

<a id="screen-128"></a>

#### 128 · Region selected

One blue radio appears beside the chosen state. A black primary button becomes available below the rows without changing their sequence.

**Preview** · Only one region can be selected at once. Changing it affects the future example time list.

[Mobbin screen](https://mobbin.com/screens/bdb5677b-0b41-46f8-98a1-fbc866659bab) · [Local PNG](../references/mobbin/screens/128.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-128-region-chosen` in `testCareSampleJourney`.

<a id="screen-129"></a>

#### 129 · Regional availability

A circular sky illustration and short acknowledgement replace the form. The coverage search is the next task.

**Preview** · A deterministic local transition describes only example availability and makes no service-area claim.

[Mobbin screen](https://mobbin.com/screens/6ee80486-de9d-4627-b2ac-d3964083356a) · [Local PNG](../references/mobbin/screens/129.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-129-availability` in `testCareSampleJourney`.

<a id="screen-130"></a>

#### 130 · Coverage search

The next form opens with a search field, a small explanatory panel and an alternate self-pay link beneath the primary action.

**Preview** · The search uses a fictional insurer list. Self-pay opens a clearly labeled example summary.

[Mobbin screen](https://mobbin.com/screens/5dc74b02-2b74-4cf6-9b08-c6444e4d95a3) · [Local PNG](../references/mobbin/screens/130.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-130-carrier` in `testCareSampleJourney`.

<a id="screen-131"></a>

#### 131 · Filtered plans

A short query turns the explanation area into matching rows. A radio button appears at the end of each candidate plan.

**Preview** · Local matching ignores letter case. Clearing the field restores the full example list.

[Mobbin screen](https://mobbin.com/screens/38f0c723-1632-4a98-9cae-4bf80d899dbd) · [Local PNG](../references/mobbin/screens/131.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-131-carrier-search` in `testCareSampleJourney`.

<a id="screen-132"></a>

#### 132 · Plan selected

One blue radio marks the selected result while the original query remains visible. The user can change the result before continuing.

**Preview** · A single draft selection is stored until the walkthrough is finished.

[Mobbin screen](https://mobbin.com/screens/d3e06be1-be4b-47f7-b888-af8b2be1b7ef) · [Local PNG](../references/mobbin/screens/132.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-132-carrier-selected` in `testCareSampleJourney`.

<a id="screen-133"></a>

#### 133 · Coverage summary

A prominent green status strip sits above a yellow cost card. Details follow below and a fixed blue Continue action anchors the page.

**Preview** · The summary says no payment and describes a walkthrough. It cannot determine real network status or charges.

[Mobbin screen](https://mobbin.com/screens/27a58109-96ef-49e3-b76e-e96ff5fb2a9b) · [Local PNG](../references/mobbin/screens/133.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-133-benefits` in `testCareSampleJourney`.

<a id="screen-134"></a>

#### 134 · Coverage details

Scrolling reveals additional terms, a list of benefits with small icons, and a fine-print estimate disclaimer. Continue stays in view.

**Preview** · A lower explanation distinguishes local calendar generation and fictional plan labels from any remote insurance verification.

[Mobbin screen](https://mobbin.com/screens/4262ad7e-0622-46fe-8707-c3d6e4b5fba6) · [Local PNG](../references/mobbin/screens/134.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-134-benefits-details` in `testCareSampleJourney`.

<a id="screen-135"></a>

#### 135 · Registration complete

A saturated blue background, a friendly acknowledgement and a circular rainbow illustration close the registration form. The final white action hands off to setup.

**Preview** · Confirming writes the selected sample plan and region to the local journal and opens the dashboard.

[Mobbin screen](https://mobbin.com/screens/c8b0cda3-11d8-4c63-9ef1-271d3112899f) · [Local PNG](../references/mobbin/screens/135.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-135-care-ready` in `testCareSampleJourney`.

<a id="screen-136"></a>

#### 136 · Care loading

A mostly white interstitial shows an orange dot animation while the Care tab is already active at the bottom.

**Preview** · A short transition prepares the local overview and commits the sample choices together. The UI test lengthens the transition for capture.

[Mobbin screen](https://mobbin.com/screens/3b5fd7db-a59b-48a6-8c77-8c4d276f66ae) · [Local PNG](../references/mobbin/screens/136.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee)

Checkpoint `headspace-136-care-setup` in `testCareSampleJourney`.

### Scheduling, filters and visit review

<a id="screen-137"></a>

#### 137 · Setup overview

A warm yellow header curves into a vertical checklist of three tasks. The active schedule row is highlighted and later tasks are visually subdued.

**Preview** · The example intake requires a pending visit. The payment preview requires completed sample intake.

[Mobbin screen](https://mobbin.com/screens/faac6177-0fb2-432c-8154-f48c7b642a79) · [Local PNG](../references/mobbin/screens/137.png) · [Flow 32](https://mobbin.com/flows/27790933-e998-4a21-b1d8-3db75525bbee) · [Flow 33](https://mobbin.com/flows/b0f34094-82f3-4e99-a7dd-76ce3cfedd38)

Checkpoint `headspace-137-first-overview` in `testCareSampleJourney`.

Checkpoint `headspace-137-overview` in `testCareSampleJourney`.

<a id="screen-138"></a>

#### 138 · Weekly schedule

A filter field sits above a collapsible calendar. Morning, afternoon and evening headings organize time pills and next-availability links.

**Preview** · Dates and times are computed locally in the device time zone. Past slots are rejected.

[Mobbin screen](https://mobbin.com/screens/1171c335-ba13-4b70-9c75-cc2f54be6740) · [Local PNG](../references/mobbin/screens/138.png) · [Flow 33](https://mobbin.com/flows/b0f34094-82f3-4e99-a7dd-76ce3cfedd38) · [Flow 34](https://mobbin.com/flows/67b85453-f894-4cde-ac62-8cafe3341e8a)

Checkpoint `headspace-138-schedule` in `testCareSampleJourney`.

<a id="screen-139"></a>

#### 139 · Month expanded

The week grows into a full month grid. The selected day remains blue, and the first available slot group moves lower.

**Preview** · The graphical date picker and the compact strip share the same selected date.

[Mobbin screen](https://mobbin.com/screens/4dd04951-317e-4ed7-8e88-f324d6ba6139) · [Local PNG](../references/mobbin/screens/139.png) · [Flow 33](https://mobbin.com/flows/b0f34094-82f3-4e99-a7dd-76ce3cfedd38)

Checkpoint `headspace-139-month` in `testCareSampleJourney`.

<a id="screen-140"></a>

#### 140 · Next month

The calendar header and day grid advance to a new month. The available times underneath reflect the new selected date.

**Preview** · Paging uses calendar arithmetic instead of a fixed second interval.

[Mobbin screen](https://mobbin.com/screens/e8e1b462-acf9-4290-82dd-3c81b369f8dd) · [Local PNG](../references/mobbin/screens/140.png) · [Flow 33](https://mobbin.com/flows/b0f34094-82f3-4e99-a7dd-76ce3cfedd38)

Checkpoint `headspace-140-new-month` in `testCareSampleJourney`.

<a id="screen-141"></a>

#### 141 · Expanded times

A previously abbreviated morning list grows into many narrow time rows. Trailing counts and arrows indicate that a row is selectable.

**Preview** · Each daypart can be expanded independently. Time rows are generated from the chosen local date.

[Mobbin screen](https://mobbin.com/screens/cd257e32-0152-4f03-ae01-3abe559aec27) · [Local PNG](../references/mobbin/screens/141.png) · [Flow 33](https://mobbin.com/flows/b0f34094-82f3-4e99-a7dd-76ce3cfedd38)

Checkpoint `headspace-141-more-times` in `testCareSampleJourney`.

<a id="screen-142"></a>

#### 142 · Tail of the time list

The last time rows are followed by a collapse action and the later dayparts. The user can return to a shorter list without changing dates.

**Preview** · The local list can collapse while retaining the chosen filter and date.

[Mobbin screen](https://mobbin.com/screens/55e46a08-8aa1-4694-a008-7e7ad2a1df13) · [Local PNG](../references/mobbin/screens/142.png) · [Flow 33](https://mobbin.com/flows/b0f34094-82f3-4e99-a7dd-76ce3cfedd38)

Checkpoint `headspace-142-end-of-times` in `testCareSampleJourney`.

<a id="screen-143"></a>

#### 143 · Provider overview

A yellow header frames a profile portrait and a curved white sheet. Small cards, topic tags and the opening biography sit above Schedule.

**Preview** · A fictional profile and illustration stand in for the masked person. No clinical credential is represented.

[Mobbin screen](https://mobbin.com/screens/6da191bc-fe65-45e5-8f9d-863ad6d49dc2) · [Local PNG](../references/mobbin/screens/143.png) · [Flow 33](https://mobbin.com/flows/b0f34094-82f3-4e99-a7dd-76ce3cfedd38)

Checkpoint `headspace-143-provider` in `testCareSampleJourney`.

<a id="screen-144"></a>

#### 144 · Provider detail

More biography and a suggested alternate time are visible after scrolling. Schedule remains reachable at the lower edge.

**Preview** · The local explanation identifies this as a fictional profile. Another time can be selected by returning to the calendar.

[Mobbin screen](https://mobbin.com/screens/fc7080fa-1245-4ab5-8888-6d3e1e87fcf7) · [Local PNG](../references/mobbin/screens/144.png) · [Flow 33](https://mobbin.com/flows/b0f34094-82f3-4e99-a7dd-76ce3cfedd38)

Checkpoint `headspace-144-provider-detail` in `testCareSampleJourney`.

<a id="screen-145"></a>

#### 145 · Time review

The provider and date repeat above several acknowledgement cards. A persistent agreement action follows the list of visit conditions.

**Preview** · The action confirms a practice time only. It creates no contract or fee obligation.

[Mobbin screen](https://mobbin.com/screens/fc18cf54-9ddf-4a57-8835-aaa448580d66) · [Local PNG](../references/mobbin/screens/145.png) · [Flow 33](https://mobbin.com/flows/b0f34094-82f3-4e99-a7dd-76ce3cfedd38)

Checkpoint `headspace-145-confirm-time` in `testCareSampleJourney`.

<a id="screen-146"></a>

#### 146 · Pending appointment

A centered illustration and selected time explain there is still intake and payment work to do. An explicit button advances to the remaining tasks.

**Preview** · The pending-time review shows the sample date and opens the remaining setup checklist. No appointment is created.

[Mobbin screen](https://mobbin.com/screens/5b412feb-df14-4790-bb04-6494c6bbfde5) · [Local PNG](../references/mobbin/screens/146.png) · [Flow 33](https://mobbin.com/flows/b0f34094-82f3-4e99-a7dd-76ce3cfedd38)

Checkpoint `headspace-146-pending` in `testCareSampleJourney`.

<a id="screen-147"></a>

#### 147 · Schedule step complete

The setup list returns with its first marker checked. The second task is outlined and now carries a disclosure indicator.

**Preview** · Reopening the setup overview displays the pending sample visit and enables intake.

[Mobbin screen](https://mobbin.com/screens/82439ae9-633e-4284-bb57-01b9748b28fd) · [Local PNG](../references/mobbin/screens/147.png) · [Flow 33](https://mobbin.com/flows/b0f34094-82f3-4e99-a7dd-76ce3cfedd38) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-147-first-step-done` in `testCareSampleJourney`.

<a id="screen-148"></a>

#### 148 · Filter sheet

A tall modal has an optional network toggle, time-of-day checkboxes and topic preferences. Clear and Save remain fixed at the bottom.

**Preview** · Edits happen in a draft. Dismissing the sheet without saving does not change the active schedule.

[Mobbin screen](https://mobbin.com/screens/8278669a-45e3-437b-8f96-5a1636bbdc35) · [Local PNG](../references/mobbin/screens/148.png) · [Flow 34](https://mobbin.com/flows/67b85453-f894-4cde-ac62-8cafe3341e8a)

Checkpoint `headspace-148-filters` in `testCareSampleJourney`.

<a id="screen-149"></a>

#### 149 · Network filter

The first toggle turns blue while all time and subject choices remain unselected. The time list behind the sheet remains unchanged.

**Preview** · The local option excludes a subset of fictional examples. It cannot verify an insurance network.

[Mobbin screen](https://mobbin.com/screens/8efbc41e-1e05-4fdb-9725-92729bd3737e) · [Local PNG](../references/mobbin/screens/149.png) · [Flow 34](https://mobbin.com/flows/67b85453-f894-4cde-ac62-8cafe3341e8a)

Checkpoint `headspace-149-network` in `testCareSampleJourney`.

<a id="screen-150"></a>

#### 150 · Daypart filter

A checkmark appears under the availability heading. The other dayparts and topics remain independently selectable.

**Preview** · The automated check selects morning for predictable availability. Multiple values within a group are combined.

[Mobbin screen](https://mobbin.com/screens/70cab6cb-50c7-42c2-aa4e-f6fb73ae7131) · [Local PNG](../references/mobbin/screens/150.png) · [Flow 34](https://mobbin.com/flows/67b85453-f894-4cde-ac62-8cafe3341e8a)

Checkpoint `headspace-150-morning` in `testCareSampleJourney`.

<a id="screen-151"></a>

#### 151 · No available result

After filters are saved, the selected day contains no matching appointments. A dark temporary banner and empty center indicate why the list disappeared.

**Native** · An active network filter paired with an unavailable topic displays a temporary message over the calendar. The clear action recovers the list.

[Mobbin screen](https://mobbin.com/screens/3b13f625-8c17-464a-844d-cb2ea4f8c1bf) · [Local PNG](../references/mobbin/screens/151.png) · [Flow 34](https://mobbin.com/flows/67b85453-f894-4cde-ac62-8cafe3341e8a)

Checkpoint `headspace-151-no-results` in `testCareSampleJourney`.

<a id="screen-152"></a>

#### 152 · No results after banner

The temporary banner is gone while the filter label and empty schedule remain. The calendar is still usable for changing dates.

**Preview** · Choose another day or clear the selected filters to recover the example list.

[Mobbin screen](https://mobbin.com/screens/51e38b0f-925f-4b2f-9b3d-8296b94d337a) · [Local PNG](../references/mobbin/screens/152.png) · [Flow 34](https://mobbin.com/flows/67b85453-f894-4cde-ac62-8cafe3341e8a)

Checkpoint `headspace-152-empty-filter` in `testCareSampleJourney`.

<a id="screen-153"></a>

#### 153 · Filtered results restored

A topic choice now appears above the calendar and the daypart lists are populated again. Time rows retain their original interaction pattern.

**Preview** · The time list is derived from the saved draft and currently selected local date.

[Mobbin screen](https://mobbin.com/screens/e94bb365-64af-4a9f-88b3-2aab2ed02b1c) · [Local PNG](../references/mobbin/screens/153.png) · [Flow 34](https://mobbin.com/flows/67b85453-f894-4cde-ac62-8cafe3341e8a)

Checkpoint `headspace-153-filtered` in `testCareSampleJourney`.

### Intake and payment preview

<a id="screen-154"></a>

#### 154 · Intake introduction

A sky illustration leads a tall pale sheet. The title, estimated duration, brief explanation and cautions precede a blue Begin action.

**Preview** · The local introduction makes clear this is a fictional record and cannot request care.

[Mobbin screen](https://mobbin.com/screens/3f8b480b-76bd-4add-b313-00ba9e8f9dd7) · [Local PNG](../references/mobbin/screens/154.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-154-intake` in `testCareSampleJourney`.

<a id="screen-155"></a>

#### 155 · Intake introduction lower section

The article scrolls within the introduction panel to reveal more context about privacy and the limits of the form. Begin remains accessible.

**Preview** · The lower introduction describes which sample choices persist and how to resume. Begin stays outside the scrolling article.

[Mobbin screen](https://mobbin.com/screens/1e18cab1-ffab-42e9-94c6-fbb29ced16b3) · [Local PNG](../references/mobbin/screens/155.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-155-intake-privacy` in `testCareSampleJourney`.

<a id="screen-156"></a>

#### 156 · Policy review

A slim completion bar spans the top. Several policy rows have disclosure arrows, then a single acceptance checkbox and step navigation appear below.

**Preview** · The first sample step requires a reversible Reviewed toggle. It never signs or accepts a real agreement.

[Mobbin screen](https://mobbin.com/screens/6caad974-fed8-4f65-9ff5-b560138d47de) · [Local PNG](../references/mobbin/screens/156.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-156-policies` in `testCareSampleJourney`.

<a id="screen-157"></a>

#### 157 · Address form

A group of outlined address fields appears below a percentage indicator. A retained region contrasts with the empty street and city controls.

**Preview** · The location fields are initially empty. Fill with example details inserts a fixed fictional address without accepting personal data.

[Mobbin screen](https://mobbin.com/screens/061fbf67-e353-4bce-8c80-31b9d234d880) · [Local PNG](../references/mobbin/screens/157.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-157-address-empty` in `testCareSampleJourney`.

<a id="screen-158"></a>

#### 158 · Address preview

The address lines are now populated and navigation remains at the bottom. The percentage changes only after moving to the next step.

**Preview** · The fixed sample address incorporates the region chosen during registration.

[Mobbin screen](https://mobbin.com/screens/fc06e073-401d-40f5-a17c-7f72fd4d45c5) · [Local PNG](../references/mobbin/screens/158.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-158-address` in `testCareSampleJourney`.

<a id="screen-159"></a>

#### 159 · Phone and text preference

An empty phone input sits above explanatory text and a consent choice for messages. Back and forward remain distinct from the checkbox.

**Preview** · The blank preview labels accept only the fixed sample record. The app has no SMS permission request.

[Mobbin screen](https://mobbin.com/screens/815d7f02-9fae-46a4-8b7b-ba545ef03e06) · [Local PNG](../references/mobbin/screens/159.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-159-phone-empty` in `testCareSampleJourney`.

<a id="screen-160"></a>

#### 160 · Phone preview

The filled phone state retains a separate opt-in area for reminders. Input and consent are visually separate.

**Preview** · A reserved example number appears with text messaging disabled.

[Mobbin screen](https://mobbin.com/screens/ae4c3430-6545-403b-bcd8-b28479a77565) · [Local PNG](../references/mobbin/screens/160.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-160-phone` in `testCareSampleJourney`.

<a id="screen-161"></a>

#### 161 · Emergency contact form

Three outline fields ask for another person’s name, number and relationship. A slim header indicates progress and supports closing.

**Preview** · A blank preview illustrates the contact fields. A single button populates fictional details without any Contacts access.

[Mobbin screen](https://mobbin.com/screens/5328ec4d-e61f-41ef-bfbd-972163e23bf1) · [Local PNG](../references/mobbin/screens/161.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-161-contact-empty` in `testCareSampleJourney`.

<a id="screen-162"></a>

#### 162 · Example contact

All three contact fields now contain values. The form still offers back navigation and no external action has been taken on this screen.

**Preview** · Read-only example name, relationship and reserved number illustrate the group.

[Mobbin screen](https://mobbin.com/screens/a9cb8d67-923a-4cb8-b820-989124c37b51) · [Local PNG](../references/mobbin/screens/162.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-162-contact` in `testCareSampleJourney`.

<a id="screen-163"></a>

#### 163 · Location acknowledgement

The form returns to a single checkbox below a short location explanation. Advancing depends on acknowledging the location requirement.

**Preview** · The sample review repeats the chosen region. There is no location tracking or GPS permission.

[Mobbin screen](https://mobbin.com/screens/3609917c-aeae-4202-9da0-44921890fa39) · [Local PNG](../references/mobbin/screens/163.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-163-region` in `testCareSampleJourney`.

<a id="screen-164"></a>

#### 164 · Insurance information

A longer explanation precedes plan and member fields. An additional question starts below the fold while the progress bar remains visible.

**Preview** · The preview starts with an empty plan and example identifier. It accepts only the fixed sample record.

[Mobbin screen](https://mobbin.com/screens/2cf8bb70-de88-4e30-b35f-2e50a971b459) · [Local PNG](../references/mobbin/screens/164.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-164-plan-empty` in `testCareSampleJourney`.

<a id="screen-165"></a>

#### 165 · Plan picker

The form is dimmed behind a spinning list of plans. A Done action above the wheel commits the highlighted choice.

**Preview** · A native wheel revises the sample plan. Cancel discards a draft. Done stores the fictional selection and clears the review toggle.

[Mobbin screen](https://mobbin.com/screens/b87b6f66-de76-481f-b3d8-34f61e9827db) · [Local PNG](../references/mobbin/screens/165.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-165-plan-picker` in `testCareSampleJourney`.

<a id="screen-166"></a>

#### 166 · Selected insurance

The plan field and member field have values. A remaining optional group field is visually distinct from the controls already completed.

**Preview** · The plan name and a fixed example identifier are shown for review. No verification is attempted.

[Mobbin screen](https://mobbin.com/screens/10e336ab-3757-4aaf-afe8-c7eca3f8a55d) · [Local PNG](../references/mobbin/screens/166.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-166-plan` in `testCareSampleJourney`.

<a id="screen-167"></a>

#### 167 · Signature form

Two empty fields and two separate acknowledgement blocks precede final navigation. The visible percentage is close to completion.

**Preview** · A summary of the fictional signature stays blank until the example details are explicitly requested. No personal signature is taken.

[Mobbin screen](https://mobbin.com/screens/48e49a48-cb99-4b7b-afe7-1562e1cceef9) · [Local PNG](../references/mobbin/screens/167.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-167-signature-empty` in `testCareSampleJourney`.

<a id="screen-168"></a>

#### 168 · Signature example

The example name and date are filled and both declarations show checked states. The next action closes the form.

**Preview** · The fixed example explicitly has no legal effect. Its review toggle only advances the local walkthrough.

[Mobbin screen](https://mobbin.com/screens/20f26a3f-9132-49df-bb50-a66f08c1e240) · [Local PNG](../references/mobbin/screens/168.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-168-signature` in `testCareSampleJourney`.

<a id="screen-169"></a>

#### 169 · Intake completion

The progress bar is full. A celebratory illustration and a short acknowledgement replace all input controls, leaving a Finish action.

**Preview** · Finishing the nine local steps unlocks the fictional payment preview.

[Mobbin screen](https://mobbin.com/screens/7ab27063-66b3-402f-83e8-c5072ece1d32) · [Local PNG](../references/mobbin/screens/169.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-169-intake-complete` in `testCareSampleJourney`.

<a id="screen-170"></a>

#### 170 · Preparing next steps

A full blue interstitial and small spinner bridge completed intake and payment. No new input is needed.

**Preview** · A blue transition leads to the payment preview. The UI test holds this state for capture. No information is sent or analyzed.

[Mobbin screen](https://mobbin.com/screens/d58082b4-fb78-4e8e-8229-91ee6815512d) · [Local PNG](../references/mobbin/screens/170.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8)

Checkpoint `headspace-170-preparing` in `testCareSampleJourney`.

<a id="screen-171"></a>

#### 171 · Last setup task

The setup overview shows two green checkmarks and the final row highlighted in orange. The payment method is now the remaining task.

**Preview** · The persistent sample checklist reflects completed intake and enables the sample card route.

[Mobbin screen](https://mobbin.com/screens/edd13e22-6d8f-4dd0-930f-e04cb086ad77) · [Local PNG](../references/mobbin/screens/171.png) · [Flow 35](https://mobbin.com/flows/e816c790-826b-4964-8451-81225e7bebb8) · [Flow 36](https://mobbin.com/flows/0b828145-339a-427d-9b27-2f09236ba128)

Checkpoint `headspace-171-two-steps-done` in `testCareSampleJourney`.

<a id="screen-172"></a>

#### 172 · Payment form

A white form presents billing name and card fields in a familiar stacked arrangement. The continuation button is disabled until required data is supplied.

**Preview** · Only a fixed demonstration card and a disabled-by-default confirmation toggle are present, with no payment input.

[Mobbin screen](https://mobbin.com/screens/b6a3271d-a8e5-4cd0-b7f6-4e1831922ab9) · [Local PNG](../references/mobbin/screens/172.png) · [Flow 36](https://mobbin.com/flows/0b828145-339a-427d-9b27-2f09236ba128)

Checkpoint `headspace-172-card-preview` in `testCareSampleJourney`.

<a id="screen-173"></a>

#### 173 · Payment example selected

Masked values fill the payment layout and the previously gray next action turns dark. The form is ready to proceed.

**Preview** · Activating the sample toggle permits local completion without storing any card data or billing credentials.

[Mobbin screen](https://mobbin.com/screens/02487bad-54ea-4ae8-89e6-37bcb1cbbe4e) · [Local PNG](../references/mobbin/screens/173.png) · [Flow 36](https://mobbin.com/flows/0b828145-339a-427d-9b27-2f09236ba128)

Checkpoint `headspace-173-card-selected` in `testCareSampleJourney`.

<a id="screen-174"></a>

#### 174 · Visit confirmation

A large checkmark illustration and short success message are followed by a scheduled date and one prominent Finish action.

**Preview** · Finishing stores one sample event locally. The interface explicitly confirms that a real appointment was not made.

[Mobbin screen](https://mobbin.com/screens/4ea382b1-f5b7-4df7-a20c-b5d1c9b74896) · [Local PNG](../references/mobbin/screens/174.png) · [Flow 36](https://mobbin.com/flows/0b828145-339a-427d-9b27-2f09236ba128)

Checkpoint `headspace-174-success` in `testCareSampleJourney`.

### Appointments, cancellation and support

<a id="screen-175"></a>

#### 175 · No upcoming visits

The All sessions view splits Upcoming from History. The active underline sits on Upcoming above an illustrated scheduling card.

**Preview** · When no visit is scheduled the same booking entry appears here and on Care. Canceling a future sample adds Undo cancellation below the card. Starting a new booking or passing the start time removes this option.

[Mobbin screen](https://mobbin.com/screens/dd6d2211-bc3b-4818-86cc-1712fff6c146) · [Local PNG](../references/mobbin/screens/175.png) · [Flow 37](https://mobbin.com/flows/8a2b0fcd-54d3-4c37-8b7a-1cef42fb7bf1)

Checkpoint `headspace-175-after-canceling` in `testCareSampleJourney`.

Checkpoint `headspace-175-no-visit` in `testCareSampleJourney`.

<a id="screen-176"></a>

#### 176 · Upcoming session list

A single card now groups date, time, identity, calendar export and separate reschedule and cancel actions beneath the tab selector.

**Preview** · The same local event model backs this list and the Care dashboard.

[Mobbin screen](https://mobbin.com/screens/4d15154c-3773-46f8-8d44-ec54bf6e9e01) · [Local PNG](../references/mobbin/screens/176.png) · [Flow 37](https://mobbin.com/flows/8a2b0fcd-54d3-4c37-8b7a-1cef42fb7bf1) · [Flow 38](https://mobbin.com/flows/ded8ea3e-cd29-4213-bd9d-70bc44c090bf)

Checkpoint `headspace-176-upcoming-list` in `testCareSampleJourney`.

<a id="screen-177"></a>

#### 177 · Empty visit history

The History underline becomes active. A small illustration and a centered explanation replace the future appointment card.

**Preview** · There are no past examples until a sample is canceled or its time has passed.

[Mobbin screen](https://mobbin.com/screens/c4e6dadb-722c-4f50-9fed-9c52c18bfba2) · [Local PNG](../references/mobbin/screens/177.png) · [Flow 37](https://mobbin.com/flows/8a2b0fcd-54d3-4c37-8b7a-1cef42fb7bf1)

Checkpoint `headspace-177-after-restoring` in `testCareSampleJourney`.

Checkpoint `headspace-177-no-history` in `testCareSampleJourney`.

<a id="screen-178"></a>

#### 178 · Prior visit

A compact historical row appears without active calendar or cancellation controls. The active underline remains under History.

**Preview** · History identifies canceled samples even after their start time. Undo removes only the most recent eligible cancellation. Past visits and older cancellations remain read-only.

[Mobbin screen](https://mobbin.com/screens/2288b9a7-debb-4a38-a380-228d749ec9ae) · [Local PNG](../references/mobbin/screens/178.png) · [Flow 37](https://mobbin.com/flows/8a2b0fcd-54d3-4c37-8b7a-1cef42fb7bf1)

Checkpoint `headspace-178-visit-history` in `testCareSampleJourney`.

<a id="screen-179"></a>

#### 179 · Cancellation warning

The existing session is dimmed behind a warning panel. It explains there is another step before cancellation and offers a clear way to back out.

**Preview** · Closing the confirmation keeps the current example. Next opens a separate reason screen.

[Mobbin screen](https://mobbin.com/screens/6cd8181f-c73e-40bd-9495-643f1baaf46b) · [Local PNG](../references/mobbin/screens/179.png) · [Flow 38](https://mobbin.com/flows/ded8ea3e-cd29-4213-bd9d-70bc44c090bf)

Checkpoint `headspace-179-start-cancellation` in `testCareSampleJourney`.

<a id="screen-180"></a>

#### 180 · Reason selection

A list of pale, single-choice rows asks why the user is leaving. An empty radio indicates no selection has been made yet.

**Preview** · Choosing a sample reason enables Continue. The reason stays transient and is discarded after leaving.

[Mobbin screen](https://mobbin.com/screens/1a6c3b6e-5c9a-4f31-a9f2-961ed623064e) · [Local PNG](../references/mobbin/screens/180.png) · [Flow 38](https://mobbin.com/flows/ded8ea3e-cd29-4213-bd9d-70bc44c090bf)

Checkpoint `headspace-180-reason` in `testCareSampleJourney`.

<a id="screen-181"></a>

#### 181 · Final cancellation

A centered confirmation covers the selected reason. Two adjacent actions distinguish keeping the visit from confirming its removal.

**Preview** · Confirmation moves the fictional visit to history and clears its upcoming slot. Cancel leaves the example untouched.

[Mobbin screen](https://mobbin.com/screens/c9b965f2-7bd8-4538-92f5-0c150a1aa0c7) · [Local PNG](../references/mobbin/screens/181.png) · [Flow 38](https://mobbin.com/flows/ded8ea3e-cd29-4213-bd9d-70bc44c090bf)

Checkpoint `headspace-181-final-cancel` in `testCareSampleJourney`.

<a id="screen-182"></a>

#### 182 · Calendar acknowledgement

An acknowledgement appears above the dimmed dashboard after the calendar action. A single button dismisses the feedback.

**Adapted** · A local acknowledgement confirms the file is ready. It explicitly states that no calendar entry was made. The user can choose whether to share the file.

[Mobbin screen](https://mobbin.com/screens/0d2599af-6fe2-42b9-b212-e3b8f6a78282) · [Local PNG](../references/mobbin/screens/182.png) · [Flow 39](https://mobbin.com/flows/5c087b96-4b76-4266-84f1-f93dcfc94784)

Checkpoint `headspace-182-calendar-file` in `testCareSampleJourney`.

<a id="screen-183"></a>

#### 183 · Support introduction

A plain navigation bar and green status stripe give the help screen a different identity from reflection chat. The initial bot bubble explains available topics.

**Adapted** · An explicit offline help label and a local FAQ replace the live service.

[Mobbin screen](https://mobbin.com/screens/99f067e1-249f-44c5-a011-096587700d3c) · [Local PNG](../references/mobbin/screens/183.png) · [Flow 40](https://mobbin.com/flows/29ad6342-3f54-44f7-a624-7f89dad28d25)

Checkpoint `headspace-183-care-faq` in `testCareSampleJourney`.

Checkpoint `headspace-183-support` in `testOfflineSupportAndAttachment`.

<a id="screen-184"></a>

#### 184 · Support draft

The bottom field now contains a short question and the paper-plane control becomes active. The initial bubble remains in place.

**Native** · A nonblank question enables the send action. A draft remains local to this screen.

[Mobbin screen](https://mobbin.com/screens/7b816827-7fd3-4fd6-93e5-67f8dc043223) · [Local PNG](../references/mobbin/screens/184.png) · [Flow 40](https://mobbin.com/flows/29ad6342-3f54-44f7-a624-7f89dad28d25)

Checkpoint `headspace-184-care-question` in `testCareSampleJourney`.

Checkpoint `headspace-184-support-draft` in `testOfflineSupportAndAttachment`.

<a id="screen-185"></a>

#### 185 · Outgoing support question

A green, right-aligned bubble appears after submission. A thin progress line shows that a response is pending.

**Adapted** · A local match selects a canned reply. The text is never transmitted.

[Mobbin screen](https://mobbin.com/screens/6c91cc14-d477-4227-b9a2-3f7957bc9edb) · [Local PNG](../references/mobbin/screens/185.png) · [Flow 40](https://mobbin.com/flows/29ad6342-3f54-44f7-a624-7f89dad28d25)

Checkpoint `headspace-185-care-asked` in `testCareSampleJourney`.

Checkpoint `headspace-185-question` in `testOfflineSupportAndAttachment`.

<a id="screen-186"></a>

#### 186 · Waiting for help

A typing indication appears on the left and the attachment affordance is now visible beside the composer.

**Adapted** · Three dots appear while the offline FAQ selects a reply. A test-only delay makes the transition visible. One question can be pending at a time.

[Mobbin screen](https://mobbin.com/screens/fe69a6ca-d296-4015-989a-b0ddf0982bf5) · [Local PNG](../references/mobbin/screens/186.png) · [Flow 40](https://mobbin.com/flows/29ad6342-3f54-44f7-a624-7f89dad28d25)

Checkpoint `headspace-186-care-waiting` in `testCareSampleJourney`.

Checkpoint `headspace-186-waiting` in `testOfflineSupportAndAttachment`.

<a id="screen-187"></a>

#### 187 · Support answer

A new gray response sits below the green user bubble. The composer has returned to its empty, reusable state.

**Native** · Local answers cover saved practices, reminders, audio and the profile, with fallback help for other subjects.

[Mobbin screen](https://mobbin.com/screens/66cbc45b-b334-4a75-a471-9376fd5fe6bf) · [Local PNG](../references/mobbin/screens/187.png) · [Flow 40](https://mobbin.com/flows/29ad6342-3f54-44f7-a624-7f89dad28d25) · [Flow 41](https://mobbin.com/flows/87d30f27-ba87-4643-aacd-f713f634523c)

Checkpoint `headspace-187-answer` in `testOfflineSupportAndAttachment`.

Checkpoint `headspace-187-care-answer` in `testCareSampleJourney`.

<a id="screen-188"></a>

#### 188 · Attachment choices

The paperclip opens a small system-style menu of possible media sources while preserving the conversation behind it.

**Native** · The attachment menu opens a user-selected photo picker or an included illustration. A private preview is shown before it can enter the local conversation.

[Mobbin screen](https://mobbin.com/screens/03bcaa59-1030-4606-8ab9-4f837f5cbf9d) · [Local PNG](../references/mobbin/screens/188.png) · [Flow 41](https://mobbin.com/flows/87d30f27-ba87-4643-aacd-f713f634523c)

Checkpoint `headspace-188-preview-menu` in `testOfflineSupportAndAttachment`.

<a id="screen-189"></a>

#### 189 · Attachment preview

The outgoing message now includes a file label and image preview below it. Conversation and composer remain in their original positions.

**Adapted** · Only a thumbnail is kept in view memory. It can be previewed, removed or added to the temporary conversation. Leaving the view clears it and no file is uploaded.

[Mobbin screen](https://mobbin.com/screens/a5a36576-ea7a-4609-a4ee-90e99bb84bf6) · [Local PNG](../references/mobbin/screens/189.png) · [Flow 41](https://mobbin.com/flows/87d30f27-ba87-4643-aacd-f713f634523c)

Checkpoint `headspace-189-local-attachment` in `testOfflineSupportAndAttachment`.

### Profile, check-ins and activity history

<a id="screen-190"></a>

#### 190 · Profile at zero

A warm layered arch, illustrated avatar and small settings button lead into name, join date, a three-row statistics block and run streak area.

**Native** · Totals start at zero, and a short empty-state prompt replaces the day count until the first session ends.

[Mobbin screen](https://mobbin.com/screens/c51ba9f7-77ba-4a4b-8969-4bbdb445041b) · [Local PNG](../references/mobbin/screens/190.png) · [Flow 42](https://mobbin.com/flows/7f99d0a3-2c3c-4a3c-86a2-f00d800a96cd)

Checkpoint `headspace-190-profile` in `testPersonalCheckIn`.

<a id="screen-191"></a>

#### 191 · Streak hidden

The eye control changes to a slash. The illustrated badge becomes pale and a short message takes the place of the visible day number.

**Native** · Visibility is a separate persisted preference. Changing it leaves the underlying completion records alone.

[Mobbin screen](https://mobbin.com/screens/4c673cb5-b527-41db-93d2-d31b815e1ed2) · [Local PNG](../references/mobbin/screens/191.png) · [Flow 42](https://mobbin.com/flows/7f99d0a3-2c3c-4a3c-86a2-f00d800a96cd)

Checkpoint `headspace-191-streak` in `testPersonalCheckIn`.

<a id="screen-192"></a>

#### 192 · First progress invitation

Below the streak, an illustrated yellow card introduces check-ins. A blue start action and a light deferral action share its footer.

**Native** · A user can choose a reflection or skip directly to an empty personal history chart.

[Mobbin screen](https://mobbin.com/screens/b73aaba1-c071-4940-a691-06ef1953124b) · [Local PNG](../references/mobbin/screens/192.png) · [Flow 42](https://mobbin.com/flows/7f99d0a3-2c3c-4a3c-86a2-f00d800a96cd) · [Flow 43](https://mobbin.com/flows/56e0e1de-9f89-4ab7-9bda-b029f3298a82)

Checkpoint `headspace-192-progress` in `testPersonalCheckIn`.

<a id="screen-193"></a>

#### 193 · Progress without data

A compact segmented control offers two tracking views. Pale vertical columns and a short explanation fill the chart area before any responses exist.

**Adapted** · The chart is for self-reflection only. It shows no diagnosis or clinical assessment.

[Mobbin screen](https://mobbin.com/screens/b75a7b40-8532-4a61-9bf8-d1ec31239757) · [Local PNG](../references/mobbin/screens/193.png) · [Flow 42](https://mobbin.com/flows/7f99d0a3-2c3c-4a3c-86a2-f00d800a96cd) · [Flow 43](https://mobbin.com/flows/56e0e1de-9f89-4ab7-9bda-b029f3298a82)

Checkpoint `headspace-193-other-trend` in `testPersonalCheckIn`.

<a id="screen-194"></a>

#### 194 · Recorded stress view

A blue bar fills the current period in the first series. The other periods remain empty and the action at the bottom appears subdued.

**Adapted** · The local chart uses an original nonclinical scale. No waiting period for another check-in is imposed.

[Mobbin screen](https://mobbin.com/screens/6a78c852-3e41-4b21-85bc-6448f8a5778d) · [Local PNG](../references/mobbin/screens/194.png) · [Flow 42](https://mobbin.com/flows/7f99d0a3-2c3c-4a3c-86a2-f00d800a96cd)

Checkpoint `headspace-194-stress-chart` in `testPersonalCheckIn`.

<a id="screen-195"></a>

#### 195 · Recorded second series

The second segment is active, and a yellow bar appears against a different set of time labels. The check-in action is blue again.

**Adapted** · The icon, color and bar reflect a separate seven-question personal reflection.

[Mobbin screen](https://mobbin.com/screens/cbfe13ce-ab4e-4cef-9a94-f7364c9999b3) · [Local PNG](../references/mobbin/screens/195.png) · [Flow 42](https://mobbin.com/flows/7f99d0a3-2c3c-4a3c-86a2-f00d800a96cd)

Checkpoint `headspace-195-return-to-anxiety` in `testPersonalCheckIn`.

Checkpoint `headspace-195-trends` in `testPersonalCheckIn`.

<a id="screen-196"></a>

#### 196 · Connected apps and activity

A health integration row with a compact action sits above the three most recent completed sessions and an outlined history link.

**Adapted** · The Health row opens an optional, read-only sleep suggestion. Completed local activities are playable from each row.

[Mobbin screen](https://mobbin.com/screens/db452ac3-2cc4-4d25-843c-b5810df3186e) · [Local PNG](../references/mobbin/screens/196.png) · [Flow 42](https://mobbin.com/flows/7f99d0a3-2c3c-4a3c-86a2-f00d800a96cd) · [Flow 44](https://mobbin.com/flows/8f7a239a-ed90-4909-9376-9673838e5b76)

Checkpoint `headspace-196-connection` in `testPersonalCheckIn`.

Checkpoint `headspace-196-profile-activity` in `testDailyActivitiesAndCompletion`.

<a id="screen-197"></a>

#### 197 · Guest card

A deeper scroll reveals a yellow illustrated invitation under the activity list. The settings gear and main tab bar stay reachable.

**Adapted** · The invitation opens an original one-minute exercise that the user may share explicitly.

[Mobbin screen](https://mobbin.com/screens/a1455b92-7c8f-4837-8af5-affcfa4fd616) · [Local PNG](../references/mobbin/screens/197.png) · [Flow 42](https://mobbin.com/flows/7f99d0a3-2c3c-4a3c-86a2-f00d800a96cd)

Checkpoint `headspace-197-profile-invitation` in `testPersonalCheckIn`.

<a id="screen-198"></a>

#### 198 · Check-in chooser

A bottom sheet presents two colorful choices with counts of seven and ten questions. The background profile dims but keeps its scroll position.

**Native** · The two forms share a progression component and store summaries under distinct categories.

[Mobbin screen](https://mobbin.com/screens/e88e5856-9417-49ef-b5ea-67a13b5f066b) · [Local PNG](../references/mobbin/screens/198.png) · [Flow 43](https://mobbin.com/flows/56e0e1de-9f89-4ab7-9bda-b029f3298a82)

Checkpoint `headspace-198-questionnaires` in `testPersonalCheckIn`.

<a id="screen-199"></a>

#### 199 · First question empty

The step indicator starts at the left. A centered question and four unselected responses fill the main area. The Next button is disabled.

**Adapted** · The wording is original and nonclinical. The first answer is required before moving on.

[Mobbin screen](https://mobbin.com/screens/41377db4-92cd-478f-b118-fb85a2cda262) · [Local PNG](../references/mobbin/screens/199.png) · [Flow 43](https://mobbin.com/flows/56e0e1de-9f89-4ab7-9bda-b029f3298a82)

Checkpoint `headspace-199-first-question` in `testPersonalCheckIn`.

<a id="screen-200"></a>

#### 200 · First question answered

One row shows a blue selected mark. The previously pale bottom action turns saturated blue without reordering the other answers.

**Native** · Selecting another choice replaces the first answer and back navigation preserves it.

[Mobbin screen](https://mobbin.com/screens/258bcae9-2e93-48b2-a3f0-566ec4c30b1d) · [Local PNG](../references/mobbin/screens/200.png) · [Flow 43](https://mobbin.com/flows/56e0e1de-9f89-4ab7-9bda-b029f3298a82)

Checkpoint `headspace-200-answered` in `testPersonalCheckIn`.

<a id="screen-201"></a>

#### 201 · Last question empty

The progress bar is full at the last question, yet no answer is selected. The back control and exit remain available independently.

**Native** · The unfilled last answer still blocks saving. Leaving early discards the incomplete form.

[Mobbin screen](https://mobbin.com/screens/8afc8e5b-3146-4eb4-ba0f-f384ad12c9ac) · [Local PNG](../references/mobbin/screens/201.png) · [Flow 43](https://mobbin.com/flows/56e0e1de-9f89-4ab7-9bda-b029f3298a82)

Checkpoint `headspace-201-last-question` in `testPersonalCheckIn`.

<a id="screen-202"></a>

#### 202 · Last question selected

A single selected row turns the final action blue. The subsequent profile surface can now reflect the saved check-in.

**Native** · Saving creates one dated journal record. A short acknowledgement precedes the updated chart.

[Mobbin screen](https://mobbin.com/screens/a3e1d162-f787-4556-9e9b-fb92f5f053e7) · [Local PNG](../references/mobbin/screens/202.png) · [Flow 43](https://mobbin.com/flows/56e0e1de-9f89-4ab7-9bda-b029f3298a82)

Checkpoint `headspace-202-last-answer` in `testPersonalCheckIn`.

<a id="screen-203"></a>

#### 203 · Health permission introduction

A purple alarm illustration, title and short explanation lead to an off switch with Save and defer actions. The screen introduces optional data-based notifications.

**Adapted** · This screen opens before any permission request. Close and Maybe later both defer access.

[Mobbin screen](https://mobbin.com/screens/f4d4386a-2307-47d1-8fb7-a0999c8d7a9b) · [Local PNG](../references/mobbin/screens/203.png) · [Flow 44](https://mobbin.com/flows/8f7a239a-ed90-4909-9376-9673838e5b76)

Checkpoint `headspace-203-sleep-off` in `testPersonalCheckIn`.

<a id="screen-204"></a>

#### 204 · Health option enabled

A single blue switch is the main visual difference from the preceding frame. The rest of the introduction stays identical.

**Adapted** · Saving requests sleep analysis for a single on-device calculation. Missing data leaves the reminder unchanged. Review the proposed time before scheduling.

[Mobbin screen](https://mobbin.com/screens/a71ae72f-d14a-48ae-8a58-6a673e319ed5) · [Local PNG](../references/mobbin/screens/204.png) · [Flow 44](https://mobbin.com/flows/8f7a239a-ed90-4909-9376-9673838e5b76)

Checkpoint `headspace-204-sleep-on` in `testPersonalCheckIn`.

<a id="screen-205"></a>

#### 205 · Connected state with feedback

A connected-apps screen shows green status text beneath the health row and a temporary dark confirmation strip at the bottom.

**Adapted** · A temporary banner confirms the reminder. The automated walkthrough uses a labeled example without requesting Health or notification access.

[Mobbin screen](https://mobbin.com/screens/f566aeb8-bcf3-4aff-a998-b5b072944682) · [Local PNG](../references/mobbin/screens/205.png) · [Flow 44](https://mobbin.com/flows/8f7a239a-ed90-4909-9376-9673838e5b76)

Checkpoint `headspace-205-sleep-feedback` in `testPersonalCheckIn`.

<a id="screen-206"></a>

#### 206 · Connected state at rest

The temporary confirmation disappears, exposing a red disconnect action. A short explanation describes where settings are managed.

**Adapted** · The active row shows the chosen daily reminder. Disconnect cancels it. Revoke Health permissions separately in Health.

[Mobbin screen](https://mobbin.com/screens/d88f4ef4-d044-4bb3-857a-38706f5eef91) · [Local PNG](../references/mobbin/screens/206.png) · [Flow 44](https://mobbin.com/flows/8f7a239a-ed90-4909-9376-9673838e5b76)

Checkpoint `headspace-206-sleep-active` in `testPersonalCheckIn`.

<a id="screen-207"></a>

#### 207 · Older profile activity

A previous profile design places the recent activity list immediately under a check-in control and above a brightly illustrated footer.

**Adapted** · The latest profile layout keeps the activity list and full-history route below the integration row.

[Mobbin screen](https://mobbin.com/screens/7530ec27-3823-4780-b013-fec59c1b513a) · [Local PNG](../references/mobbin/screens/207.png) · [Flow 45](https://mobbin.com/flows/820b2df9-73a3-4b48-ba2c-eaade2d9b1b0)

Checkpoint `headspace-207-recent-activity` in `testDailyActivitiesAndCompletion`.

<a id="screen-208"></a>

#### 208 · Full activity history

The history page groups compact activity thumbnails and title rows under dates and a year. A thin timeline links consecutive groups.

**Native** · The local calendar determines date groups. A completed practice can be reopened, and clearing history requires confirmation.

[Mobbin screen](https://mobbin.com/screens/e779c6a0-bcdf-47e5-ad1b-77d69d21efa0) · [Local PNG](../references/mobbin/screens/208.png) · [Flow 45](https://mobbin.com/flows/820b2df9-73a3-4b48-ba2c-eaade2d9b1b0)

Checkpoint `headspace-208-history` in `testDailyActivitiesAndCompletion`.

### Account, invitations and plan management

<a id="screen-209"></a>

#### 209 · Settings index

A centered title tops a sequence of full-width rows with chevrons. Account, invitations, notifications, language, downloads and accessibility are easy to scan.

**Adapted** · The local index keeps primary routes, adding privacy, goals and reflection history. Unsupported shortcuts and communities are absent.

[Mobbin screen](https://mobbin.com/screens/2875c5df-450d-4ee8-8b58-6affb421b00e) · [Local PNG](../references/mobbin/screens/209.png) · [Flow 46](https://mobbin.com/flows/a6365afa-e03b-455f-9850-9a14c4cf1597) · [Flow 47](https://mobbin.com/flows/3495b308-5ebf-4d6d-b901-06b79a4ad46f) · [Flow 48](https://mobbin.com/flows/57f3393c-1ef8-4111-82a5-0e77da3cfe33) · [Flow 52](https://mobbin.com/flows/a7a52c70-69ed-4e8a-a4b7-96b1afa71de5) · [Flow 56](https://mobbin.com/flows/b26f2e8f-6f2a-4eb5-9be3-bf3e2e35278b) · [Flow 57](https://mobbin.com/flows/46bf43ce-aa1f-4f99-b9c6-d3adbce5f7e1)

Checkpoint `headspace-209-before-downloads` in `testExploreAndSearch`.

Checkpoint `headspace-209-before-guest` in `testLocalPlanAndLogout`.

Checkpoint `headspace-209-offline-settings` in `testExploreAndSearch`.

Checkpoint `headspace-209-settings` in `testProfileSettings`.

<a id="screen-210"></a>

#### 210 · Guest pass

A full yellow stage uses two complementary faces, a large heading, a short explanation and a low blue referral action.

**Adapted** · The share sheet carries an original breathing exercise. There is no paid trial, conversion or automatic delivery.

[Mobbin screen](https://mobbin.com/screens/cb9c8eeb-c6d2-46e3-80b6-fe2b808916f9) · [Local PNG](../references/mobbin/screens/210.png) · [Flow 46](https://mobbin.com/flows/a6365afa-e03b-455f-9850-9a14c4cf1597)

Checkpoint `headspace-210-guest-pass` in `testLocalPlanAndLogout`.

<a id="screen-211"></a>

#### 211 · Earlier profile

An older revision places the gear on the opposite side, uses simpler standalone stat rows and brings a guest invitation above the fold.

**Adapted** · The current layout keeps the gear on the right. This pairing measures the entry to Settings against an earlier revision.

[Mobbin screen](https://mobbin.com/screens/9aa70f7b-071a-4879-8c2e-f8dcc3d8ef0a) · [Local PNG](../references/mobbin/screens/211.png) · [Flow 47](https://mobbin.com/flows/3495b308-5ebf-4d6d-b901-06b79a4ad46f)

Checkpoint `headspace-211-before-logout` in `testLocalPlanAndLogout`.

Checkpoint `headspace-211-profile-settings` in `testProfileSettings`.

<a id="screen-212"></a>

#### 212 · Settings footer

Below the remaining settings links, a centered account summary, version string and wide blue logout action finish the list.

**Native** · A local profile name and bundle version are shown. The full account address is never needed.

[Mobbin screen](https://mobbin.com/screens/85cb9343-b13f-4a73-a583-cdc1a19d2a6b) · [Local PNG](../references/mobbin/screens/212.png) · [Flow 47](https://mobbin.com/flows/3495b308-5ebf-4d6d-b901-06b79a4ad46f) · [Flow 58](https://mobbin.com/flows/26f5c02e-bb18-459f-a0f1-f63071a60af6)

Checkpoint `headspace-212-settings-footer` in `testLocalPlanAndLogout`.

<a id="screen-213"></a>

#### 213 · Account details

A sequence of compact fields presents identity, credentials, subscription controls and a destructive final account action. Edit links align to the trailing edge.

**Adapted** · The open account exposes names, avatar, local storage, free plan and local deletion without identity-provider or password settings.

[Mobbin screen](https://mobbin.com/screens/5b8b1b79-4d85-4f65-828d-248c4726e77c) · [Local PNG](../references/mobbin/screens/213.png) · [Flow 48](https://mobbin.com/flows/57f3393c-1ef8-4111-82a5-0e77da3cfe33) · [Flow 49](https://mobbin.com/flows/22d498d2-78fb-40ae-8e25-1a1b24040173) · [Flow 50](https://mobbin.com/flows/a2f8004c-5004-40b6-9f58-ed0953a391b7) · [Flow 51](https://mobbin.com/flows/8e2d35f2-e5de-406c-939f-28d33b252dcb)

Checkpoint `headspace-213-account` in `testProfileSettings`.

Checkpoint `headspace-213-before-plan` in `testLocalPlanAndLogout`.

<a id="screen-214"></a>

#### 214 · Editing a name

The selected identity value moves into a focused field above Save and Cancel. The keyboard fills the lower part of the device.

**Adapted** · Both name fields and the avatar are editable together. Save trims whitespace and limits length.

[Mobbin screen](https://mobbin.com/screens/04b696c1-474e-410c-b228-8fe7a04a1e3a) · [Local PNG](../references/mobbin/screens/214.png) · [Flow 49](https://mobbin.com/flows/22d498d2-78fb-40ae-8e25-1a1b24040173)

Checkpoint `headspace-214-update-name` in `testProfileSettings`.

<a id="screen-215"></a>

#### 215 · Name changed

The active text field now contains an edited value with the cursor at its trailing edge. Cancel remains available beneath the primary action.

**Native** · State stays local to the edit form until Save. Cancel preserves the original profile.

[Mobbin screen](https://mobbin.com/screens/f259b1ac-1063-43fe-a80f-ea55fe81abec) · [Local PNG](../references/mobbin/screens/215.png) · [Flow 49](https://mobbin.com/flows/22d498d2-78fb-40ae-8e25-1a1b24040173)

Checkpoint `headspace-215-entered-name` in `testProfileSettings`.

<a id="screen-216"></a>

#### 216 · Account after editing

The account index returns with the new surname shown on its original row. The remaining fields retain their previous values.

**Native** · The saved name also updates the profile header and survives a restart.

[Mobbin screen](https://mobbin.com/screens/3bced168-cb15-41cf-a072-4921b674f1ca) · [Local PNG](../references/mobbin/screens/216.png) · [Flow 49](https://mobbin.com/flows/22d498d2-78fb-40ae-8e25-1a1b24040173) · [Flow 50](https://mobbin.com/flows/a2f8004c-5004-40b6-9f58-ed0953a391b7)

Checkpoint `headspace-216-edited` in `testProfileSettings`.

Checkpoint `headspace-216-plan-return` in `testLocalPlanAndLogout`.

<a id="screen-217"></a>

#### 217 · Plan detail

A metadata block describes the subscription and its enrollment channel, followed by illustrated included features and a cancellation action.

**Preview** · The local sheet describes free on-device access. A separate demonstration allows exploring the cancellation layout.

[Mobbin screen](https://mobbin.com/screens/ab864429-6dbb-4259-b2ca-48debdc4a81b) · [Local PNG](../references/mobbin/screens/217.png) · [Flow 50](https://mobbin.com/flows/a2f8004c-5004-40b6-9f58-ed0953a391b7)

Checkpoint `headspace-217-free-plan` in `testLocalPlanAndLogout`.

<a id="screen-218"></a>

#### 218 · Cancellation questionnaire

A pink header and character sit above a white curved sheet. Three reason buttons and a low continuation action frame the decision.

**Preview** · A temporary local choice is required to advance in the demonstration. No commercial plan exists.

[Mobbin screen](https://mobbin.com/screens/43ad5fc6-276e-456c-95ef-4fcbeb876862) · [Local PNG](../references/mobbin/screens/218.png) · [Flow 50](https://mobbin.com/flows/a2f8004c-5004-40b6-9f58-ed0953a391b7)

Checkpoint `headspace-218-preview-reasons` in `testLocalPlanAndLogout`.

<a id="screen-219"></a>

#### 219 · Cancellation reason selected

The selected option becomes bright blue while the others remain pale. The footer stays fixed near the home indicator.

**Preview** · Changing the selection replaces the prior choice. No reason is sent or retained.

[Mobbin screen](https://mobbin.com/screens/aa9503b0-f41d-48fa-81dc-94a3a704626c) · [Local PNG](../references/mobbin/screens/219.png) · [Flow 50](https://mobbin.com/flows/a2f8004c-5004-40b6-9f58-ed0953a391b7)

Checkpoint `headspace-219-selected-reason` in `testLocalPlanAndLogout`.

<a id="screen-220"></a>

#### 220 · Retention screen

A warm yellow illustration replaces the previous pink header. A highlighted offer and separate keep-or-continue actions close the flow.

**Preview** · The local panel offers a choice to keep free access or finish the preview and never reports a price.

[Mobbin screen](https://mobbin.com/screens/c995f167-095b-40b4-b8e1-13e2a3c54cc1) · [Local PNG](../references/mobbin/screens/220.png) · [Flow 50](https://mobbin.com/flows/a2f8004c-5004-40b6-9f58-ed0953a391b7)

Checkpoint `headspace-220-retention-preview` in `testLocalPlanAndLogout`.

<a id="screen-221"></a>

#### 221 · Delete account confirmation

The account list dims under a prominent warning card. A destructive action and a separate cancel choice clarify the consequence.

**Native** · Deletion clears the local journal and pending reminder requests. There is no remote deletion window or server action.

[Mobbin screen](https://mobbin.com/screens/40c27e70-f4f7-4bb8-bb97-8f3942dc51ac) · [Local PNG](../references/mobbin/screens/221.png) · [Flow 51](https://mobbin.com/flows/8e2d35f2-e5de-406c-939f-28d33b252dcb)

Checkpoint `headspace-221-delete-warning` in `testLocalPlanAndLogout`.

<a id="screen-222"></a>

#### 222 · Logged-out welcome

An earlier yellow illustrated welcome page offers separate account and login actions under a checkbox. This is a common destination for logout and deletion in the archive.

**Adapted** · Logging out retains the local profile for reopening. Deletion returns to a new first-run state.

[Mobbin screen](https://mobbin.com/screens/659042b4-6941-4d60-af21-a515951baafc) · [Local PNG](../references/mobbin/screens/222.png) · [Flow 51](https://mobbin.com/flows/8e2d35f2-e5de-406c-939f-28d33b252dcb) · [Flow 58](https://mobbin.com/flows/26f5c02e-bb18-459f-a0f1-f63071a60af6) · [Flow 59](https://mobbin.com/flows/3177e178-1f0e-49a4-a2a8-c84c50a05b2e)

Checkpoint `headspace-222-logged-out` in `testLocalPlanAndLogout`.

### Reminders, language, offline and returning user

<a id="screen-223"></a>

#### 223 · Notification topics

A vertical index separates several kinds of reminders and notifications. The simple chevron rows make bedtime settings one destination among many.

**Adapted** · The native study supports daily meditation, wind-down and bedtime reminders. Remote promotional topics are excluded.

[Mobbin screen](https://mobbin.com/screens/d6413a3e-5f55-4355-a22a-01aefab0e916) · [Local PNG](../references/mobbin/screens/223.png) · [Flow 52](https://mobbin.com/flows/a7a52c70-69ed-4e8a-a4b7-96b1afa71de5) · [Flow 53](https://mobbin.com/flows/b41a3e7f-8a2f-465b-8d07-d770eb16d222) · [Flow 54](https://mobbin.com/flows/6cfeb1e4-1d65-4e45-bed6-f6204dca2fb2)

Checkpoint `headspace-223-reminders` in `testProfileSettings`.

<a id="screen-224"></a>

#### 224 · Daily notification disabled

A short explanatory strip leads to one system-style switch in the off position. The rest of the page is empty.

**Adapted** · The daily reminder editor also lets the user choose a time. The initial state is disabled.

[Mobbin screen](https://mobbin.com/screens/cc6a0391-ade4-4f19-97ae-2471064bf899) · [Local PNG](../references/mobbin/screens/224.png) · [Flow 53](https://mobbin.com/flows/b41a3e7f-8a2f-465b-8d07-d770eb16d222)

Checkpoint `headspace-224-reminders-off` in `testProfileSettings`.

<a id="screen-225"></a>

#### 225 · Daily notification enabled

The switch turns green while the explanation remains in place. There is no additional form or success screen in the capture.

**Native** · Enabling requires system authorization and a successful local notification request. Denial keeps the stored value unchanged.

[Mobbin screen](https://mobbin.com/screens/6500b3a6-888e-4e17-8fcf-542c3009196e) · [Local PNG](../references/mobbin/screens/225.png) · [Flow 53](https://mobbin.com/flows/b41a3e7f-8a2f-465b-8d07-d770eb16d222)

Checkpoint `headspace-225-reminders-draft` in `testProfileSettings`.

<a id="screen-226"></a>

#### 226 · Bedtime settings

The screen becomes dark navy. Two independent rows display times and inactive switches, with slightly lighter explanation strips below them and Edit in yellow.

**Native** · The local bedtime page stores independent scheduled times for winding down and going to sleep.

[Mobbin screen](https://mobbin.com/screens/c14849c2-7002-45e3-9d45-711cb4c48385) · [Local PNG](../references/mobbin/screens/226.png) · [Flow 54](https://mobbin.com/flows/6cfeb1e4-1d65-4e45-bed6-f6204dca2fb2)

Checkpoint `headspace-226-bedtime` in `testProfileSettings`.

<a id="screen-227"></a>

#### 227 · Both reminders active

Both switches are enabled and the midnight background remains unchanged. Times still appear as ordinary secondary labels.

**Native** · Each reminder has an independent notification request identifier. Check actual delivery separately from screenshot comparison.

[Mobbin screen](https://mobbin.com/screens/046e6e13-fa43-4d69-96a3-58fa7b8e42b8) · [Local PNG](../references/mobbin/screens/227.png) · [Flow 54](https://mobbin.com/flows/6cfeb1e4-1d65-4e45-bed6-f6204dca2fb2) · [Flow 55](https://mobbin.com/flows/f98ba7d9-75a9-4874-b3eb-c3fea02272d4)

Checkpoint `headspace-227-both-active` in `testProfileSettings`.

<a id="screen-228"></a>

#### 228 · Editing reminder times

The switches are replaced by chevrons and the yellow top action changes to Done. The current time values remain visible.

**Native** · Editing opens a wheel for the chosen reminder without changing whether it is enabled.

[Mobbin screen](https://mobbin.com/screens/1a9d3611-dd55-4856-a14f-b94733b72143) · [Local PNG](../references/mobbin/screens/228.png) · [Flow 55](https://mobbin.com/flows/f98ba7d9-75a9-4874-b3eb-c3fea02272d4)

Checkpoint `headspace-228-edit-times` in `testProfileSettings`.

<a id="screen-229"></a>

#### 229 · Wind-down time picker

A bottom wheel appears over a dimmed navy screen. Its hour, minute and period columns sit beneath a full-width blue Save strip.

**Native** · The sheet works on a draft time. Dismissing it without Save preserves the prior schedule.

[Mobbin screen](https://mobbin.com/screens/a38cf94c-bbad-4e8c-97b7-95771309651d) · [Local PNG](../references/mobbin/screens/229.png) · [Flow 55](https://mobbin.com/flows/f98ba7d9-75a9-4874-b3eb-c3fea02272d4)

Checkpoint `headspace-229-wind-down` in `testProfileSettings`.

<a id="screen-230"></a>

#### 230 · New draft time

The minute wheel has moved while the other components remain stable. The background still shows the unchanged saved value.

**Native** · The wheel updates only the selected reminder. Its enabled state is independent of the draft time.

[Mobbin screen](https://mobbin.com/screens/bb89d0e2-2df6-490d-9160-4b1ccd68bea9) · [Local PNG](../references/mobbin/screens/230.png) · [Flow 55](https://mobbin.com/flows/f98ba7d9-75a9-4874-b3eb-c3fea02272d4)

Checkpoint `headspace-230-updated-time` in `testProfileSettings`.

<a id="screen-231"></a>

#### 231 · Edited schedule

The picker closes, normal switches return and only the wind-down time has changed. The bedtime time remains untouched.

**Native** · Save updates local time and reschedules the request only if enabled. The automated route edits disabled reminders to avoid an OS prompt.

[Mobbin screen](https://mobbin.com/screens/403b8dbb-4b7b-47cc-b085-548c5ab76b6a) · [Local PNG](../references/mobbin/screens/231.png) · [Flow 55](https://mobbin.com/flows/f98ba7d9-75a9-4874-b3eb-c3fea02272d4)

Checkpoint `headspace-231-reminder-saved` in `testProfileSettings`.

<a id="screen-232"></a>

#### 232 · Language choices

Six tall rounded rows show languages in their own scripts. A green check identifies the current language.

**Adapted** · Navigation and selected interface labels are available in six languages. Remaining content and audio are English.

[Mobbin screen](https://mobbin.com/screens/79841c0e-77b1-4608-9e5a-046dc6c02bee) · [Local PNG](../references/mobbin/screens/232.png) · [Flow 56](https://mobbin.com/flows/b26f2e8f-6f2a-4eb5-9be3-bf3e2e35278b)

Checkpoint `headspace-232-language` in `testProfileSettings`.

<a id="screen-233"></a>

#### 233 · Language acknowledgement

A short centered confirmation overlays the language list. The highlighted row reflects the new choice and acknowledgement returns to the app.

**Native** · The selected navigation language is persisted before returning to Today.

[Mobbin screen](https://mobbin.com/screens/a69c08e3-6494-4def-a601-83f98ebfbe0f) · [Local PNG](../references/mobbin/screens/233.png) · [Flow 56](https://mobbin.com/flows/b26f2e8f-6f2a-4eb5-9be3-bf3e2e35278b)

Checkpoint `headspace-233-language-confirm` in `testProfileSettings`.

<a id="screen-234"></a>

#### 234 · Translated home

The earlier three-tab Today revision now shows Spanish headings and labels. Search shortcuts and illustrated activity cards are still recognizable.

**Adapted** · The current five-tab surface translates its main navigation and selected Today labels. The catalog is not fully localized.

[Mobbin screen](https://mobbin.com/screens/5a056f0d-eb1b-401f-a9a1-b4f61ca29e59) · [Local PNG](../references/mobbin/screens/234.png) · [Flow 56](https://mobbin.com/flows/b26f2e8f-6f2a-4eb5-9be3-bf3e2e35278b)

Checkpoint `headspace-234-today-spanish` in `testProfileSettings`.

<a id="screen-235"></a>

#### 235 · Empty offline shelf

A back control and centered heading sit above a large empty area. A small illustration and help text direct users to a download affordance on detail pages.

**Adapted** · The empty library invites exploration. Return after saving a course to verify it remains available after relaunch. All local media plays before pinning.

[Mobbin screen](https://mobbin.com/screens/c344dbac-03c6-47c5-baad-42e0503cba0d) · [Local PNG](../references/mobbin/screens/235.png) · [Flow 57](https://mobbin.com/flows/46bf43ce-aa1f-4f99-b9c6-d3adbce5f7e1)

Checkpoint `headspace-235-before-saving` in `testExploreAndSearch`.

Checkpoint `headspace-235-empty-offline` in `testDailyRecommendations`.

<a id="screen-236"></a>

#### 236 · Saved offline course

A single course row fills the top of the shelf and a broad removal action sits at the bottom. File transfer controls are absent.

**Native** · Course or individual pins survive relaunch. Clear all affects the offline shelf without deleting favorites or play history.

[Mobbin screen](https://mobbin.com/screens/43d841d6-90be-4f12-8082-874271af24ea) · [Local PNG](../references/mobbin/screens/236.png) · [Flow 57](https://mobbin.com/flows/46bf43ce-aa1f-4f99-b9c6-d3adbce5f7e1)

Checkpoint `headspace-236-offline-library` in `testExploreAndSearch`.

<a id="screen-237"></a>

#### 237 · Logout warning

A dimmed settings footer is overlaid by a white confirmation card. A vivid red action and quieter cancel route protect against accidental logout.

**Adapted** · The confirmation explains that local data is retained. Deletion requires a separate explicit account action.

[Mobbin screen](https://mobbin.com/screens/d1b64528-0f90-4d83-8116-30d064757a56) · [Local PNG](../references/mobbin/screens/237.png) · [Flow 58](https://mobbin.com/flows/26f5c02e-bb18-459f-a0f1-f63071a60af6)

Checkpoint `headspace-237-logout-confirmation` in `testLocalPlanAndLogout`.

<a id="screen-238"></a>

#### 238 · Returning welcome

The earlier welcome page shows a selected legal acknowledgement and presents separate create and login actions.

**Adapted** · A device-storage choice enables the existing profile route. The saved label is hidden when Profile Lock is enabled.

[Mobbin screen](https://mobbin.com/screens/24f5f45d-76fb-42a4-9d86-9156371cb7ca) · [Local PNG](../references/mobbin/screens/238.png) · [Flow 59](https://mobbin.com/flows/3177e178-1f0e-49a4-a2a8-c84c50a05b2e)

Checkpoint `headspace-238-return` in `testLocalPlanAndLogout`.

<a id="screen-239"></a>

#### 239 · Empty login form

An earlier native login screen has two text fields, a recovery link, a disabled login button and separate single-sign-on options.

**Adapted** · An unselected local profile keeps Continue disabled. No third-party authentication form or provider credentials are involved.

[Mobbin screen](https://mobbin.com/screens/5f551da8-0780-4066-a01c-7753a8a2cf80) · [Local PNG](../references/mobbin/screens/239.png) · [Flow 59](https://mobbin.com/flows/3177e178-1f0e-49a4-a2a8-c84c50a05b2e)

Checkpoint `headspace-239-local-choice` in `testLocalPlanAndLogout`.

<a id="screen-240"></a>

#### 240 · Login ready

The fields now carry values, the primary action is enabled and a visibility control appears inside the password field. The next archived frame returns to the older Today.

**Adapted** · Selecting the profile enables Continue. If Profile Lock is active, iOS authenticates the device owner before showing the journal.

[Mobbin screen](https://mobbin.com/screens/79913558-f0e5-4f07-ae3e-4466857330f9) · [Local PNG](../references/mobbin/screens/240.png) · [Flow 59](https://mobbin.com/flows/3177e178-1f0e-49a4-a2a8-c84c50a05b2e)

Checkpoint `headspace-240-ready` in `testLocalPlanAndLogout`.
