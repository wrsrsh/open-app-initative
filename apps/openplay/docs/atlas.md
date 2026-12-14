# Kiteyard

Design and play colorful 3D obstacle courses in an original Rust construction sandbox.

An original title by Open Apps Initiative.

[Hug project](https://linear.app/taicu/project/kiteyard-ae0a7950db7b) · [Review recordings on HUG-349](https://linear.app/taicu/issue/HUG-349) · [Project source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openplay)

## How the experience works

Sunfish Pier is the easiest place to learn how the winged courier moves. The first ribbon gives the player a direction. A flag marks the first landing and a longer gap teaches the difference between tapping jump and holding it to glide. After the lesson, the player can race another trail or open a yard and design a new route.

Let players alternate between shaping a course and playing it. A change should be easy to test, revise and share without disturbing an earlier version.

Bright sculptural pieces, legible platforms, landmarks and a compact builder tray establish a visual language of their own. The active tool and test mode stay clear.

## Method and sources

Build an original Rust course editor and play runtime. Check placement, undo, jumping, checkpoints, respawn, finishing, save and load. Capture the editor and the playable course in one session.

Use original playtest checkpoints with deterministic levels, inputs and saved state. Record frame timing and motion, verify behaviors and flag regressions against earlier project builds.

[Rust and WebAssembly](https://rustwasm.github.io/docs/book/) · [Canvas input](https://developer.mozilla.org/en-US/docs/Web/API/Pointer_events)

## Create a course

### Enter a playable original world

Open the world picker, launch an example course, inspect the route and return to the picker. Start a blank creation separately.

From the picker, play Flight school with the keyboard and then with two simultaneous touch contacts. Practice slows the courier near teaching ledges. Check that the regular race after the lesson has ordinary movement and a fresh clock. Return to the gallery and choose a blank course to establish a separate editing session.

An example has a clear start and finish. Editing a copy leaves the example unchanged, and a blank world starts on a usable floor.

[HUG-341](https://linear.app/taicu/issue/HUG-341)

### Place, rotate and resize a platform

Select a platform, drag it into the world and change its orientation and size. Inspect it from three camera angles.

Place a launch pad, a landing and a goal high enough to see the edges. Orbit around the landing before resizing it. Rotate a boost arrow and try it from each direction. The artwork and actual boost vector should turn together. Deselect and reselect the part to confirm that the handles follow it.

A placement preview distinguishes allowed and rejected positions. Edits stay attached to the selected object under zoom and rotation.

[HUG-342](https://linear.app/taicu/issue/HUG-342)

### Duplicate, undo and recover deleted scenery

Duplicate two pieces, remove the middle platform, undo twice and redo once. Start a different edit after undoing.

Build a windmill, balloon and cloth koi around the route. Change their colors, duplicate one and remove another. Watch the selection after undo and redo. A new edit after Undo should start a new branch. Confirm that decorative surfaces do not acquire invisible collision just because the artwork overlaps the path.

History follows individual actions. Branching an edit clears stale redo state, and duplicate identifiers never collide.

[HUG-343](https://linear.app/taicu/issue/HUG-343)

## Play and progression

### Switch between editing and a real playtest

Place a start, a short route and a goal. Start a playtest, traverse two obstacles and return to editing after moving a platform.

Move a landing, start the course and jump for its near edge. Turn the camera while airborne and return to the editor. The builder should show the layout that was tested, free from animation offsets. Check one moving shuttle and one sheet of paper that tears away to distinguish play state from the saved course.

The avatar collides with the displayed pieces. The playtest has an independent position and clock. Stopping it preserves the editable design.

[HUG-344](https://linear.app/taicu/issue/HUG-344)

### Reach a checkpoint and recover a missed jump

Activate a checkpoint, fall beyond the playable bounds and retry the last section. Repeat before the first checkpoint.

Touch a flag, then miss the next landing. Use the return control and check where the courier faces. Try again without touching the flag. A jump tap that begins and ends between slow frames still needs to reach the simulation. Holding through the apex opens the wings, and landing makes the next glide available.

The first fall restores the correct checkpoint and the second uses the start. Returning to play never leaves controls captured by an old overlay.

[HUG-345](https://linear.app/taicu/issue/HUG-345)

### Finish a route and record a personal best

Complete the route, replay more slowly and then beat the first time. Try to skip a required gate.

Start the timer with movement and reach the flags in order. Ribbons are optional. Finish once, race the replay and inspect a slower finish before setting a better result. Change the course geometry and start again. The new course should not inherit the earlier route’s record.

Only a legitimate finish updates the result. Personal bests are scoped to the world and version, and the finish state can be dismissed.

[HUG-346](https://linear.app/taicu/issue/HUG-346)

## Library and quality

### Keep a local course library and validate imports

Rename and duplicate a course, export a portable version and import it into an empty library. Try a malformed course and cancel deletion.

Make a second version of a saved yard. Change a name, delete one object and reopen both courses. Import the portable export and inspect the start position, gate order, colors and positions. Try a broken file against the same library, then cancel removal of a good copy. Neither action should erase a valid course.

Object transforms and checkpoint order survive a round trip. Invalid data leaves the current course unchanged.

[HUG-347](https://linear.app/taicu/issue/HUG-347)

### Exercise keyboard, pointer and touch layouts

Build the same three-platform course on a desktop viewport and a smaller viewport. Pause and resume while a movement key is active.

Check movement and camera input separately, then hold a direction and jump simultaneously. Keep the landing point visible when the course controls move on a narrow phone. Pause while a key is held, release it away from the window and resume. Recheck the smallest layout after switching orientation. Record interface size independently of scene resolution.

Important actions remain visible and accessible. Pointer capture, camera control and the editor tray respond without stealing gameplay input.

[HUG-348](https://linear.app/taicu/issue/HUG-348)

## What to verify in a build

Start with the [running instructions and course controls](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openplay). Use the editor, scenery, flight school, checkpoint, records and library recordings to inspect the full loop. Compare equivalent camera views after render changes. Time a regular race separately from a controlled input replay, and report the renderer used for any frame timing.
