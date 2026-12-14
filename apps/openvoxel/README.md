# Duskvale

A first-person voxel landscape built around a lake and three abandoned signal towers. Gather amber and sand, craft sun lenses, climb into each tower and light its cradle. Restored towers become fast travel stops. Each one sends a golden signal above the trees. Light all three and look north from the jetty after dusk to see the aurora. Free build offers the same terrain with unlimited materials, lenses and flight.

## Run

From `apps/openvoxel` use a Rust toolchain with edition 2024 support, GNU Make and Python 3.

```sh
rustup target add wasm32-unknown-unknown
make serve
```

Open [the local game](http://127.0.0.1:8173/) in a browser with WebGL 2 and WebAssembly. Use `make serve PORT=8175` to change the loopback port. `make build` creates a self-contained static site in `dist/`. It needs no package manager, asset server or account. Serve the directory over HTTP so the module scripts and the WebAssembly fetch work.

**Begin journey** opens Briarwater. The amber rocks sit just left and right of the jetty. Sand lines the shore. A lens takes two amber and two sand. Look for the three diamonds on the compass or use the numbered map. **Worlds** lets you choose a seed, start free build, open a saved slot or load a backup. All art, shaders and sound cues are original and generated from the source in this directory.

| Action | Keyboard and mouse |
| --- | --- |
| Face the next objective or stop tracking | G |
| Walk a trail or pause along it | Y |
| Walk or sprint | W A S D, hold Shift |
| Look | Mouse or arrow keys |
| Jump, swim up or rise | Space |
| Dive, descend or avoid stepping up | X |
| Gather a block | Hold left click or Q |
| Place the selected block | Right click or V |
| Select or sample material | Keys 1 through 7, scroll wheel or middle click |
| Satchel, workshop, plans, map, guide | B, C, N, M, H |
| Set a lens inside a tower | E |
| Return to camp | R |
| Toggle flight in free build | F |
| Map pins | J |
| Wildlife journal or log a sighting in the camera | L |
| Forecast and shelter | T |
| Weather garden | U |
| Hide or restore the HUD | P |
| Pause | Escape |
| Download a backup | Pause and select Save file |

For a guided first lens, tap **Find** or press G to face an exposed deposit. Tap **Walk** or press Y to follow the trail. At the deposit, hold **Gather** or Q. The expedition starts with one amber in your satchel. Gather one more amber and two sand, then select **Make** on the objective to open the workshop. When you reach an unlit tower with a lens, choose **Light**.

The guide counts the steps remaining over hills and through water. **Pause walk** or Y stops you anywhere along the route. You can also hold the up arrow beside **Walk**, W or the controller stick forward and release it to stop. Steer sideways or look away to leave the trail. If a build blocks the route, clear the obstruction and select **Find** again. Each walk ends at the destination. Gathering, placing a lens and taking a photo need separate actions.

On a touch device, use the left stick and swipe the scene to look. The hand gathers, the cube places, the arrows control height and the feather toggles flight. Tap the bag for the field journal. Select a quick slot and then a material in the satchel to change your belt. Touch controls and scenery quality can also be set in Settings.

New players start on **Auto**. Play begins at full detail. If at least seven of ten frames take more than 35 ms, the game lowers scenery detail one step. At the lowest step it also caps the long edge of the 3D view at 640 pixels. Text and controls keep their original size. After 200 consistently fast frames, detail can rise one step. Choose **Full**, **Balanced** or **Fast** in Settings for a fixed level. Existing choices are preserved.

## Controller and access options

Press a button on a controller with the browser’s standard mapping. A, B, X and Y refer to the bottom, right, left and top buttons on the right cluster. In menus, use the direction pad to select, A to choose, B to return and the shoulders to switch journal tabs. Press Menu at the title to begin or continue.

| While exploring | Controller |
| --- | --- |
| Move and look | Left and right sticks |
| Sprint | Press the left stick while moving |
| Walk or pause on a trail | Press the centered left stick (L3) |
| Rise or descend | A or B |
| Follow an objective or set a lens | X |
| Satchel | Y |
| Gather or place | Right or left trigger |
| Change belt slot | Left or right shoulder |
| Pick the target block | Press the right stick |
| Plans or forecast | Direction pad up or down |
| Map pins or travel map | Direction pad left or right |
| Workshop or free flight | View |
| Pause | Menu |

In Plans, move the preview with the direction pad, orbit with the shoulders and turn the plan with X. Press A to build and A again to keep it. Y refunds the previewed build. Press the right stick to center the preview. In the field camera, the right stick aims, X switches the grid and Y logs a sighting.

**High contrast controls** adds dark backplates and a larger reticle. **Gather with one tap** lets you tap Q, the hand, the right trigger or the left mouse button once to gather the block in view. Tap again or turn away to cancel. The next block needs another action. After a menu, a change in window focus or a controller disconnect, release buttons and center the sticks before moving.

## Building from plans

Choose **Plans** in the field journal or press N. Your starting supplies cover both a lantern arch and a garden bed. You can also spend them on a boardwalk or stairway. Light one tower to unlock the hillside cabin and all three for the observatory. Free build includes all six plans from the start.

Pick a structure to see its cost and a full-size preview. Missing materials show how many you have and need. Use the arrows or WASD to move the plan relative to the view. The home button restores the suggested location. **Turn** or R rotates the building. Drag, swipe or use Q and E to inspect it from another angle. Red stripes mark obstructions. In Expedition the first floor block must be within ten blocks of your feet.

Choose **Build** or press Enter. Before leaving, choose **Undo** or Backspace for a full refund. **Keep** returns you to the valley. Once built, each block can be gathered or replaced as usual.

A lantern arch, including either house entrance, appears on your map as a **Haven**. Select it to travel. Keep the space under its lantern clear. Removing part of the arch takes it off the map. You can rebuild it by hand with a plank between two shale blocks, two fir logs on each side, a lantern between two skyglass blocks and three clay tiles on top.

## Drafting bench

Open **Plans** and choose **Drafting bench**. Start with a blank sheet, adapt any unlocked plan or aim at a block you placed before opening Plans and choose **Trace a build**. Tracing follows blocks joined face to face. It skips natural terrain, excavated spaces and signal towers. The drawing must fit inside a 7 × 7 × 7 cube and use at most 128 blocks.

Choose a material and drag on layer 1. **Fill** changes connected squares of the same material. Erase with the eraser or the right mouse button. One drag is one undo step. Build upward with the numbered layer buttons. Faint stripes mark the blocks directly below. **Copy below**, rotate, flip and clear affect the current layer. Turning the small model only changes the view. High contrast adds material initials to occupied squares.

**Preview** shows the full structure, the materials you need and a suggested spot. The gold dot marks the ground contact. Cancel the preview to return to the same drawing. After building, **Undo** restores the ground and your supplies. A working arch becomes a travel stop and a working garden bed appears in **Weather garden**, including when you designed them yourself.

| Action | Keyboard | Controller |
| --- | --- | --- |
| Focus the grid | G | Press the right stick |
| Move and paint | Arrow keys and Space | Direction pad and A |
| Draw, fill or erase | D, F or X | Choose a brush with A or press X on the grid to erase |
| Change layers | Q and E | Left and right shoulders |
| Change material | Tab to the palette and press Space | Left and right triggers |
| Undo or redo | Ctrl or Command + Z, add Shift to redo | View or press the left stick |
| Preview | Activate the Preview button | Y |
| Leave the grid | Tab | B |

Edit the name at the top of a sheet. Use up to 24 characters. The eight shelf slots are shared across valleys in this browser. Each drawing saves after each stroke. Up to 64 undo steps last while the sheet stays open. Making a copy starts a fresh history. Removing a drawing leaves any finished buildings in the world.

Use the download button to keep a separate `.vplan` file, then choose **Open .vplan** to add it to a free shelf slot. A damaged drawing stays in its slot until you confirm removal. The shelf is separate from `.dusk` backups. If storage is unavailable, download any drawing marked **This tab only** before reloading or leaving the game.

## Map pins

Click or tap a place on the travel map to preview a walking route. The arrow keys move the selection one block while the map has focus. Give the place a name of up to 24 characters and choose **Save & track**. The compass shows your tracked pin in teal. The pin card gives its distance in blocks. Each world can hold eight places.

Press J or tap your pin card to pick a saved place. **Here** marks the floor beneath you, useful in a cabin or a tunnel. Selecting a new point on the map picks its surface. A pin remembers its original elevation even after you build over it.

**Follow trail** turns toward a route on foot or through water. Tap **Walk**, press Y or click the centered left stick to start walking. Look around or steer to leave the trail. Your marker stays on the compass. If a cliff or edit blocks the route, the map keeps the pin so you can approach another way or build steps. Land before following a trail in free build.

## Weather and shelter

Press T or choose **Forecast** from the map or pause menu. Clouds gather ahead of a daily shower. The time depends on your valley seed and day. Rain falls below the snowline and snow dusts the high ground. Every third day, starting on Day 2, the snow reaches the lake. The forecast shows conditions at your current elevation. Weather never consumes supplies or changes the blocks in a build.

Build a lantern arch from your starting supplies and stand in the doorway. Choose **Rest by lantern** to wake at sunrise, noon, sunset, night or the next shower. The first two showers in Briarwater are a good way to see rain and snow from the same spot. You can also use a hand-built shelter. Stand on dry ground under a three-block span of solid roofing, within six blocks overhead, with an unobstructed view of a lantern up to six blocks away. Glass counts and leaves only keep out the rain. Free build lets you choose a wake-up time anywhere. **Rest 6 hours** remains available on the map.

## Weather garden

Choose **Garden** on the map, open **Weather garden** in Plans or press U. Build a bed in the open, choose **Keep** and pick a seed. The bed uses one shale block at the center, four planks on its sides and four clay tiles on the corners. Place a lantern on one of the planks. A bed built by hand works too.

An open bed catches the next rain or snow. A new seed planted during a shower can bud at once. Buds flower at dawn. To see the whole cycle in a short visit, build a lantern arch nearby. Choose **Travel to lantern arch** in the garden and rest until the next shower. Open Garden again and rest until dawn. Growth follows valley time, including walks and rests. Closing the game pauses growth.

| Flower | Rain harvest | Snow harvest |
| --- | --- | --- |
| Amber poppy | 2 amber | 1 amber |
| Glass bells | 2 skyglass | 4 skyglass |
| Timber lily | 3 fir | 3 fir |

Use **Walk to bed** to find a view of a plant. Use **Walk**, Y or a press of the centered left stick. At the bed choose **Tend**, G or X on a controller. Plant or harvest within ten blocks in Expedition. Free build has unlimited supplies and lets you tend distant beds. Harvest all three flowers to bring honeybees to your plants and add one block to every later harvest.

Each valley can have twelve plants at once. Keep the two blocks above the center clear. A roof keeps out the shower. Breaking the bed or its only lantern uproots the flower. Seeds are free.

## Field camera

Open the pause menu and choose **Field camera**. Drag or swipe to aim, or use the arrow keys. Hold Shift with an arrow for fine adjustments. The slider and mouse wheel change the field of view from 20° to 95°. Toggle the grid to line up the horizon or use the circular arrow to restore the original view. **Save PNG** renders a clean picture without the interface or guides. Wide prints are 1920 × 1080, square prints are 1600 × 1600 and portrait prints are 1440 × 1800. The camera pauses the expedition. Closing it restores the original direction.

## Wildlife journal

Choose **Wildlife** on the map or pause menu, or press L while walking. Pick a trail to a lookout for the lantern moth, reed teal, rusttail fox or arch owl. Use **Walk**, Y or a press of the centered left stick. At the lookout use **Frame**, press G or press X on the controller. The camera points toward the animal and adjusts the lens. Drag to recompose or press the circular arrow to center the subject again.

You can also find animals yourself. Bring an animal into the center of the field camera within 16 blocks and with a clear view. Choose **Log** or press L to record the day, time and weather. **Save PNG** downloads a separate picture to your device. In the journal, **Visit** returns to a clear view of each animal you have logged. Once you find all four, fireflies gather around the moth’s lantern after dusk.

A blocked habitat can move. If all lanterns are gone, set one in the open near camp to attract the moth again. A new roof can displace an animal without erasing the record.

## Storage and scope

The three slots live in this browser’s local storage for this origin. Duskvale saves periodically, on opening the journal or pause menu, and when leaving the page. If browser storage is full or blocked, download a `.dusk` file before leaving. Use **Worlds** and choose an empty slot or confirm replacement to import it. Backups carry terrain changes, player position, inventory, tool order, selected material, time, tower progress, named pins, wildlife notes and the garden. A world with plants or completed harvests uses version 5. Other worlds keep their earlier format, version 4 for sightings, version 3 for pins or version 2 for an ordinary expedition. The game also reads older version 1 backups. An imported world takes its name from the file. The checksum catches damaged data. A failed import leaves the current world intact.

This is a single-player world of 144 × 144 columns, 56 blocks high. Water fills connected spaces under a fixed lake level. It has no current simulation. Other players cannot see a build without their own copy of the save. The Fast scenery setting omits shadow maps and mirrored geometry, which helps on software renderers and low-power devices.

## Checks

```sh
make check
# After the repository bootstrap has provisioned Playwright
.venv/bin/python -m playwright install chromium --only-shell
make playtest PYTHON=.venv/bin/python
# Gather the first lens with keyboard and touch controls
.venv/bin/python tests/first_lens.py --record
.venv/bin/python tests/walk.py --record
# Restore all three towers from camp and revisit every stop
.venv/bin/python tests/restore.py --record
# Preview, build, undo, reload, visit a haven and walk into the observatory
.venv/bin/python tests/planner.py --record
.venv/bin/python tests/planner_view.py
# Draw a gate and a garden, trace, transfer and test damaged files
.venv/bin/python tests/drawing.py --record
.venv/bin/python tests/drawing_files.py
# Compare weather and lantern shelters on keyboard and touch
.venv/bin/python tests/weather.py --record
.venv/bin/python tests/weather_view.py
# Preview a lake route and return to a named camp
.venv/bin/python tests/pins.py --record
# Simulate a standard controller at desktop and phone sizes
.venv/bin/python tests/controller.py --record
# Take full-resolution PNGs at three aspect ratios
.venv/bin/python tests/camera.py --record
# Log wildlife, export four pictures and verify the restored notebook
.venv/bin/python tests/wildlife.py --record
# Plant each crop, follow a trail and collect the honeybee bonus
.venv/bin/python tests/garden.py --record
cargo test --release --locked --test garden --test garden_walk -- --include-ignored
# Optional migration test using the standalone HTML from release 06
.venv/bin/python tests/garden_upgrade.py ../../checkpoints/rust-games-06/Duskvale.html --record
# Check the lookout routes for all four animals in 512 valleys
cargo test --release --locked --test wildlife -- --include-ignored
# Compare terrain, lighting, diving, focus loss and backups
.venv/bin/python tests/scenarios.py --record
# To include recordings of both browser sessions
.venv/bin/python tests/play.py --record
```

`make check` runs formatting, Clippy and native tests. They exercise land generation, surface meshing, resource access, connected water, collision, flight, placement, crafting, travel and save validation. The Playwright walkthrough starts a loopback-only server on a temporary port and uses a controlled browser clock. It drives the shipped UI, runs WebGL with Chromium’s software renderer, checks inventory and save results and writes frames and hashes under `../../checkpoints/openvoxel-browser/`. Pass `--out DIRECTORY` to choose another destination. The recordings show the browser walkthrough and include pauses between the clock steps.

`tests/weather.py` checks the forecast before and after building a shelter. It wakes in rain and snow, reloads the world and rests until night. `tests/weather_view.py` toggles the precipitation draw in an identical camera frame, checks that an opaque roof blocks it and renders the weather audio through a browser offline audio context to measure shelter attenuation and underwater silence.

`tests/planner_view.py` samples eight camera bearings at desktop and portrait aspect ratios in a clear field, behind an intervening wall and at camp. The planner raises a blocked viewpoint while keeping the selected bearing.

`tests/controller.py` exercises controller input with simulated browser samples in the second slot. It tests cancelled and completed one-tap gathers, an extended trigger hold, crafting, building and undoing an arch, travelling to shelter, pause and resume, disconnect and a reload. It uses emulated mobile input and does not cover physical gamepad drivers.

`tests/garden.py` uses ordinary keyboard and touch input with a simulation clock. It reloads a bud, imports a second copy of a flowering garden and checks the harvest in each slot. It checks touch controls at seven sizes and drives the journal with simulated controller input. `tests/garden_upgrade.py` copies a previous HTML game to a temporary file. It creates a version 4 save there, replaces only the temporary file with a new standalone build and verifies the original pin, shelter and wildlife note after a version 5 harvest. Chromium runs offline throughout the upgrade.

`tests/wildlife.py` follows all four trails on desktop and on an emulated phone. It checks camera framing, clean PNG downloads, unlocked return visits, backup import and per-world records. A second pass on a simulated controller tests framing at five viewport sizes. The Rust suite checks blocked subjects, moving habitats, first-sighting dates, damaged data and old save versions.

`tests/walk.py` opens an isolated offline HTML build using a 320 × 568 phone, desktop keyboard and simulated standard controller. It checks one-press travel, pausing, touch targets after rotating to landscape, manual takeover, focus loss, a controller disconnect, a first tower, a swim to a pin and a wildlife lookout. Pass `--standalone PATH` to verify an existing Duskvale.html.

`tests/pins.py` names and renames map pins, selects their markers, interrupts a walk, swims to a pin, reloads to return to camp, cancels a deletion, removes a pin and imports an earlier backup. It uses the keyboard and actual touch events on an emulated phone.

The scenarios script compares two surveys of the same seed against a different seed, views one camera position across the day, dives to place and recover a lantern below water, and tests focus loss while moving. It also places two blocks on opposite shores, reloads, rejects a damaged backup and imports the original. Use `--cases survey light shore focus storage` to select one or more groups. A blank child document serves as a focus target if the headless browser keeps all tabs active.

The optional `?metrics` query dispatches a read-only `duskvale-frame` event with the most recent rendered player and inventory state. Browser tests can check a trip without changing that state.

For an isolated measurement of lake updates, run `cargo test --release --locked --test flood -- --include-ignored --nocapture --test-threads=1`. This alternates placing and removing submerged lanterns on seed 7031, warms up 12 times and times 240 flood calculations. The median and p95 are native CPU microseconds and exclude terrain meshing and rendering. The same test file checks the water and dirty chunk results against a per-cell search.

Run `.venv/bin/python tests/buffers.py` to check terrain storage. Rust emits 12 bytes per exposed face. The renderer stores 8 bytes per vertex by combining direction with exposure and keeping only that corner’s ambient occlusion. The ordinary index table uses 16-bit entries. A layer above 16,383 quads switches to a shared 32-bit table. The test checks every corner in a real scene, then pads one opaque layer with duplicate faces to test both sides of the boundary and the maximum capacity. The image must stay the same when switching tables.

Run `.venv/bin/python tests/visibility.py` after a build to compare the complete scene with the optimized renderer. It checks every color channel in fifteen camera views at each of two aspect ratios. The test includes glancing angles at the waterline, both vertical extremes, an underwater view, one beacon, the aurora and a lit shoreline. It also compares the sky before and after the final signal. A wet-face flag distinguishes a sealed cellar from a flooded chamber at the same depth.

### Repeatable frame measurements

After `make build`, run `.venv/bin/python tests/bench.py`. It writes desktop and touch JSON to `../../checkpoints/openvoxel-bench/`, or to the directory given by `--out`. The run uses seed 7031, free build with flight off, High scenery, device scale 1 and 1200 × 750 and 390 × 844 drawing surfaces. Eight stationary warmup frames precede sixty uninterrupted frames of movement. A fixed 150 ms simulation step exercises sprinting, five lantern placements, five plank removals, a swim and rapid turns. The driver checks the ten distinct cell changes and the distance travelled. Each frame records position, edits, remeshing, terrain draw calls and triangles across all passes.

Use these numbers to compare builds under matching conditions. The browser clock runs normally. The timing excludes input dispatch, the HUD, downloads and shader warmup. Completed time includes a synchronous one-pixel WebGL readback after simulation and submission. Frame intervals measure the gap between animation callbacks, including browser scheduling. The median and nearest-rank p90 and p95 are in milliseconds. These figures describe the reported renderer under a forced synchronization load. Real device frame rates may differ. The V8 heap reading is advisory. WebAssembly linear memory is its allocated capacity. Keep the two figures separate. Vertex and index table sizes count the bytes supplied to WebGL for the terrain. The combined total excludes textures, other draw passes and driver overhead. GPU residency is unavailable.

Run `.venv/bin/python tests/quality.py` to compare **Full** and **Auto** during a live orbit from the starting point. This check uses the real page, HUD and browser clock. It holds Right Arrow at both viewports, skips 36 warmup intervals and records 48 consecutive animation intervals without forcing a GPU readback. The output in `../../checkpoints/openvoxel-quality/` includes the active quality, drawing buffer size and measured camera movement. The touch viewport uses mobile emulation and the same keyboard input to keep the camera motion comparable. The script separately checks how quality selection handles isolated stalls, pause, sustained load and recovery.

## Engine

Rust owns generation, weather schedules, shelter checks, gardening, wildlife, world editing, building plans, drawing history and transfers, visibility and occlusion data, player physics, inventory, progression, water, the map survey and the save format. `src/bridge.rs` exposes a narrow Wasm interface. Dirty 16 × 16 chunks emit compressed quads. The browser batches them into indexed geometry and renders directional shadows, the sky and a reflected water pass. `web/game.js` coordinates input, local persistence and the field journal. The two build products `target/` and `dist/` are ignored.
