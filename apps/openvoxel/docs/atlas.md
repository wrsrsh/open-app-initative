# Duskvale

An original Rust wilderness sandbox with procedural terrain, gathering, building and persistent worlds.

An original title by Open Apps Initiative.

[Hug project](https://linear.app/taicu/project/duskvale-076e1dcb52fd) · [Review recordings on HUG-340](https://linear.app/taicu/issue/HUG-340) · [Project source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openvoxel)

## How the experience works

Briarwater opens by a jetty. A row of amber lights, a broken arch and a high tower are visible before the player takes a step. The first journey starts at the shore and returns there after the player has changed it. Gathering enough material for a sun lens is the first lesson. Restoring the three towers changes how quickly the player can cross the lake.

Give the player a horizon worth crossing. Finding useful resources should change what the player can build and how they return to a site.

A coherent landscape, distinct material silhouettes and changing light lead the eye. Small contextual controls leave room for exploration.

## Method and sources

Create original terrain, art, interaction rules and environments. Run the Rust engine with WebGL rendering. Check world seeds, collision, edits, inventory and saves. Review playable sessions and frame timing.

Use original playtest checkpoints with deterministic levels, inputs and saved state. Record frame timing and motion, verify behaviors and flag regressions against earlier project builds.

[Rust and WebAssembly](https://rustwasm.github.io/docs/book/) · [WebGL](https://developer.mozilla.org/en-US/docs/Web/API/WebGL_API)

## World and movement

### Generate a reproducible wilderness from a seed

Start two worlds with the same seed and one with a different seed. Walk from the starting site to the shoreline and locate a high landmark.

Choose Worlds, enter 7031, and open the map before moving. Compare the shoreline, the arch and the tower diamonds with a fresh world made from the same seed. Repeat with 42. Look at geography and the spawn position separately from the moving sky. A predictable start needs room to stand and a way to reach the first deposits.

The same seed reproduces terrain and a safe spawn. Different seeds materially change the landscape. No player begins trapped inside a solid cell.

[HUG-332](https://linear.app/taicu/issue/HUG-332)

### Traverse slopes, shorelines and deep water

Walk, jump, swim, rise to the surface and step back onto land. Test a low ceiling, a cliff edge and movement after a long frame.

Walk off the end of the jetty into the water. Use the jump control to surface, descend to the bed and look back up at the shore. Test the transition onto a ledge while moving sideways. A clipped camera can make a successful step appear to drop the player through a wall. A held key after a long frame must not push the player through land.

The collision volume cannot pass through terrain. Water changes motion smoothly, and recovering from a fall restores control.

[HUG-333](https://linear.app/taicu/issue/HUG-333)

### Read terrain depth and changing light

Move from direct light into shade and watch the same valley at several times. Look straight up, down and across the far edge of the scene.

View the jetty from one place at evening, night, predawn and morning. Read the silhouette of each nearby block and the separation between foreground and ridge. Fly over the lake in free build to check the far edge. Looking toward the sky and down at the grass are useful controls for missing or erroneously culled terrain.

Faces remain legible, distant features fade coherently, and the camera does not reveal missing terrain or invalid triangles.

[HUG-334](https://linear.app/taicu/issue/HUG-334)

## Construction and discovery

### Gather materials and edit the shoreline

Identify a reachable resource, gather it and use the stored quantity to place new material. Change a connected channel and inspect how water responds.

Track a deposit using Find or G. Approach, hold Gather and read the change in the satchel. Place a lantern underwater and recover it. From shore, dig a channel toward the lake, close it, then reopen a side branch. Flooding must follow a connected route. Watch the far side of a chunk boundary for stale water faces.

Inventory changes match the edit. There is no placement inside the player. Water respects connectivity and repeated commands cannot duplicate resources.

[HUG-335](https://linear.app/taicu/issue/HUG-335)

### Craft a structure and unlock a destination

Try a recipe with insufficient resources, gather the missing material and build the first successful construction. Reach the next travel point.

The first expedition starts with one amber. Make a lens from two amber and two sand. The workshop should show the shortfall before gathering and the new count after crafting. Follow the compass to a tower, climb inside and place the lens in its cradle. Check the new destination on the map and travel back to camp. The other towers should still require restoration.

The recipe consumes exactly the listed inputs once. Reusing a destination spawns the player at a safe landing point.

[HUG-336](https://linear.app/taicu/issue/HUG-336)

### Plan a route, pause and resume play

Select an item, review objectives, pause while moving, switch windows and resume. Repeat using the alternate control scheme.

Use the field journal to swap a material into a new slot. Start moving, pause, release the key away from the canvas and return. The player should stay put until fresh input arrives. On touch, release the move contact while keeping the camera contact active. Change the objective from the map and check the compass on return.

Inputs do not stick after a focus change. The objective text tracks progress and the active slot survives the transition.

[HUG-337](https://linear.app/taicu/issue/HUG-337)

## Persistence and polish

### Restore the changed world and reject a damaged save

Edit two distant regions, change inventory, save and reload. Corrupt a copy of the save and attempt to load it.

Place a plank at camp and a lantern near the opposite shore. Export the world before closing it. Verify both changes and the satchel at reload. Reject a damaged copy, confirm the current world is intact and import the untouched export into a separate slot. The material changes and restored routes should belong to the saved world.

The valid save reproduces the changed cells and position. The damaged copy is rejected without replacing the playable state.

[HUG-338](https://linear.app/taicu/issue/HUG-338)

### Measure a long exploration and building session

Record a continuous traversal with ten terrain edits and fast camera turns. Repeat at a second viewport size and check frame timing.

Use a fixed seed, route, camera sequence and edit count. Compare the desktop and touch sizes at full quality before enabling automatic quality. A blocked readback timing, an animation frame interval and a native terrain update measure different work. Publish the sample count, median, tail latency and drawing-buffer size with the run.

The report identifies build, seed, viewport, control method and frame-time distribution. Memory and mesh counts stay bounded over the same route.

[HUG-339](https://linear.app/taicu/issue/HUG-339)

## What to verify in a build

Start with [build instructions and controls](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openvoxel). Use the first-lens, restoration, survey, shore, light, input and storage recordings as separate checkpoints. Run generation and flood checks independently of the renderer. Compare optimized output against an uncropped draw of the same world at the same time and camera pose. A software renderer helps detect regressions but cannot establish physical-device frame rates.
