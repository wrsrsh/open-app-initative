# OpenChantlings

Explore harmony by listening, singing and arranging an original ensemble.

This project studies Chantlings from IORAMA AB.

[Hug project](https://linear.app/taicu/project/openchantlings-630c218e7bd4) · [Review recordings on HUG-384](https://linear.app/taicu/issue/HUG-384) · [Project source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openchantlings)

## How the experience works

The first response to a touch should explain how to play. A singer moves, a note becomes audible and the other voices can enter without displacing the first. Watch the whole phrase with sound on, then repeat it silently to see whether motion alone makes the ensemble legible.

Let sound itself explain the interface. A single pitch should invite a response. The player can add or quiet a voice, record a phrase and listen again.

A painterly stage, distinct silhouettes and gentle motion communicate pitch and volume. The performance stays visible when controls open.

## Method and sources

Use original voices and creatures, on-device pitch estimation, local audio playback and a permission-free input alternative. Test known tones, silence, microphone denial, recording, playback and deletion.

A complete Mobbin catalog has not been verified. Use the linked publisher documentation and App Store images for context. Only score an explicitly matched screen or unobstructed region.

The [publisher listing](https://apps.apple.com/us/app/chantlings/id1560632579) identifies IORAMA AB and version 1.3. The first two publisher images show the title and the ensemble on stage. Compare them with the clearing and ensemble captures. The third image shows playback in close-up. Compare it with the full performance after collapsing the controls and check that the singers hold the expected poses during a pause.

[Harmony playground](https://www.iorama.studio/chantlings) · [Publisher media](https://www.iorama.studio/press/chantlings)

The listing images support individual visual comparisons only. Their display order does not establish a navigation sequence. The walkthroughs preserve timing and behavior separately.

## Sound and stage

### Enter the stage and discover the voices

Open the dark stage, reveal the ensemble and activate each original singer without microphone access. Try a second touch while the first is held.

Give each singer a separate short entrance. Identify where a touch starts, which silhouette responds, how its mouth opens and when the note trails away. Hold one singer while starting another. The first should keep its own duration and release only when its touch ends.

Each voice has a distinct color, silhouette and timbre. Visual feedback follows the active voice and all held notes end on release.

[HUG-377](https://linear.app/taicu/issue/HUG-377) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/Purple126/v4/eb/10/19/eb1019f1-a6e2-c891-698b-722f26b43770/0ca99ef4-6737-43bd-a291-c801f4aef555_chantlings_screenshot_B_02.png/392x696bb.png) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource116/v4/78/cd/15/78cd15ca-ac5d-83fa-16be-d09511e0b9b2/8d9fee1f-c967-4225-a393-3816ba6f457c_iphone5.png/392x696bb.png)

### Measure a sustained pitch and reject silence

Play a known tone, a second octave, quiet background audio and silence through controlled input. Capture the detected note and confidence over time.

Keep a known tone stable long enough for the estimate to settle. Compare it with its octave, with quiet room noise and with silence. A detector should be allowed to report no note. Keep a log of frequency and confidence next to the recording so a convincing animation cannot hide a spurious estimate.

Stable pitches resolve consistently, and the pitch display rests during silence. No stale frequency is reused for the next phrase.

[HUG-378](https://linear.app/taicu/issue/HUG-378) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource116/v4/78/cd/15/78cd15ca-ac5d-83fa-16be-d09511e0b9b2/8d9fee1f-c967-4225-a393-3816ba6f457c_iphone5.png/392x696bb.png)

### Request the microphone at the point of singing

Choose Sing, refuse access, reopen the stage and play using touch. In an enabled environment start recording and switch away from the app.

Stay in touch mode for the first phrase. Move to voice input only after choosing Sing, then deny access. The return to the stage is part of the interaction. Check that touch still plays, that the input indicator turns off and that changing apps stops any active capture.

Permission is requested only after intent. Capture stops in the background and the touch alternative stays usable when permission is denied.

[HUG-379](https://linear.app/taicu/issue/HUG-379) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource116/v4/78/cd/15/78cd15ca-ac5d-83fa-16be-d09511e0b9b2/8d9fee1f-c967-4225-a393-3816ba6f457c_iphone5.png/392x696bb.png)

## Ensemble

### Layer a harmony and change the lead voice

Hold a note as a reference, activate two supporting parts and adjust the harmony. Mute one singer and change the pitch while another is active.

Start a single sustained pitch and bring in two voices at different intervals. Mute one supporting part and change the lead. Check the individual note positions and the combined sound. A solo voice should remain intelligible as the others fade away.

Intervals match the selected arrangement. Muting one voice leaves the others active, and summed output remains within the playback range.

[HUG-380](https://linear.app/taicu/issue/HUG-380) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource116/v4/78/cd/15/78cd15ca-ac5d-83fa-16be-d09511e0b9b2/8d9fee1f-c967-4225-a393-3816ba6f457c_iphone5.png/392x696bb.png) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/Purple116/v4/c3/55/9a/c3559aae-1f37-f99c-b8a2-a0ad21f7c62c/11893e79-998e-49f2-9d14-0ca4a89c8578_screenshot_02.png/392x696bb.png)

### Animate phrasing and handle reduced motion

Vary pitch and intensity in a short controlled phrase. Repeat with Reduce Motion enabled and with output silenced.

Use a soft attack followed by a long tone and a quick release. Match the silhouette’s onset, held pose and settling movement to the audio envelope. With reduced motion enabled, look for a clear visual response that avoids large changes in position. A silent rehearsal should still communicate which singer is active.

Mouth and breathing cues follow the phrase rather than a fixed loop. Reduced motion keeps a clear visual indicator, and no essential action depends on sound alone.

[HUG-381](https://linear.app/taicu/issue/HUG-381) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/Purple116/v4/c3/55/9a/c3559aae-1f37-f99c-b8a2-a0ad21f7c62c/11893e79-998e-49f2-9d14-0ca4a89c8578_screenshot_02.png/392x696bb.png)

## Recording

### Record, replay and remove a performance

Start a short phrase, stop it, replay and scrub to a new position. Discard the take, record another and reopen the app.

Record a short beginning, rest and ending. Drag the playhead into the rest and then to the final attack. Compare the visible duration with the saved sound, stop playback and remove the take. Keep a second performance and check it after relaunch so the two outcomes can be distinguished.

Only the accepted take is retained. A canceled take leaves no orphaned local recording. Replaying never resumes microphone capture.

[HUG-382](https://linear.app/taicu/issue/HUG-382) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/Purple116/v4/c3/55/9a/c3559aae-1f37-f99c-b8a2-a0ad21f7c62c/11893e79-998e-49f2-9d14-0ca4a89c8578_screenshot_02.png/392x696bb.png)

### Recover from interruption and export a take

Interrupt output or unplug an audio route during playback, resume manually and export the accepted phrase to a local file.

Interrupt a replay and verify that returning to the stage does not begin an unexpected performance. Export the retained take to a temporary destination and listen to the file outside the stage. Inspect duration, channel count, silence between notes and peak level independently of the animation.

The session has one active source. The exported sample decodes and has the recorded duration, and interruption cannot leave a looping voice running.

[HUG-383](https://linear.app/taicu/issue/HUG-383) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/Purple116/v4/c3/55/9a/c3559aae-1f37-f99c-b8a2-a0ad21f7c62c/11893e79-998e-49f2-9d14-0ca4a89c8578_screenshot_02.png/392x696bb.png)

## What to verify in a build

Use the stage, pitch fallback and replay tests with known input and original synthesized voices. The recorded display, detected note log and exported audio answer different questions. A silent simulator movie cannot verify microphone quality, harmony or playback timing. Keep a separate review of the exported phrase and mark device microphone checks as pending until measured.

## Publisher material

- [Image 1](https://is1-ssl.mzstatic.com/image/thumb/Purple126/v4/eb/10/19/eb1019f1-a6e2-c891-698b-722f26b43770/0ca99ef4-6737-43bd-a291-c801f4aef555_chantlings_screenshot_B_02.png/392x696bb.png) · Enter the stage and discover the voices
- [Image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource116/v4/78/cd/15/78cd15ca-ac5d-83fa-16be-d09511e0b9b2/8d9fee1f-c967-4225-a393-3816ba6f457c_iphone5.png/392x696bb.png) · Enter the stage and discover the voices · Measure a sustained pitch and reject silence · Request the microphone at the point of singing · Layer a harmony and change the lead voice
- [Image 3](https://is1-ssl.mzstatic.com/image/thumb/Purple116/v4/c3/55/9a/c3559aae-1f37-f99c-b8a2-a0ad21f7c62c/11893e79-998e-49f2-9d14-0ca4a89c8578_screenshot_02.png/392x696bb.png) · Layer a harmony and change the lead voice · Animate phrasing and handle reduced motion · Record, replay and remove a performance · Recover from interruption and export a take
