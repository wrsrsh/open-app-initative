# Duskvale

A first-person voxel landscape built around a lake and three abandoned signal towers. Gather amber and sand, craft sun lenses, climb into each tower and light its cradle. Restored towers become fast travel stops. Free build offers the same terrain with unlimited materials, lenses and flight.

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
| Walk or sprint | W A S D, hold Shift |
| Look | Mouse or arrow keys |
| Jump, swim up or rise | Space |
| Dive, descend or avoid stepping up | X |
| Gather a block | Hold left click or Q |
| Place the selected block | Right click or V |
| Select or sample material | Keys 1 through 7, scroll wheel or middle click |
| Satchel, workshop, map, guide | B, C, M, H |
| Set a lens inside a tower | E |
| Return to camp | R |
| Toggle flight in free build | F |
| Hide or restore the HUD | P |
| Pause | Escape |
| Download a backup | Pause and select Save file |

On a touch device, use the left stick and swipe the scene to look. The hand gathers, the cube places, the arrows control height and the feather toggles flight. Tap the bag for the field journal. Select a quick slot and then a material in the satchel to change your belt. Touch controls and scenery quality can also be set in Settings.

## Storage and scope

The three slots live in this browser’s local storage for this origin. Duskvale saves periodically, on opening the journal or pause menu, and when leaving the page. If browser storage is full or blocked, download a `.dusk` file before leaving. Use **Worlds** and choose an empty slot or confirm replacement to import it. Backups carry terrain changes, player position, inventory, tool order, selected material, time and tower progress. An imported world takes its name from the file. The checksum catches damaged data. A failed import leaves the current world intact.

This is a single-player world of 144 × 144 columns, 56 blocks high. Water fills connected spaces under a fixed lake level. It has no current simulation. Other players cannot see a build without their own copy of the save. The Fast scenery setting omits shadow maps and mirrored geometry, which helps on software renderers and low-power devices.

## Checks

```sh
make check
# After the repository bootstrap has provisioned Playwright
.venv/bin/python -m playwright install chromium --only-shell
make playtest PYTHON=.venv/bin/python
# To include recordings of both browser sessions
.venv/bin/python tests/play.py --record
```

`make check` runs formatting, Clippy and native tests. They exercise land generation, surface meshing, resource access, connected water, collision, flight, placement, crafting, travel and save validation. The Playwright walkthrough starts a loopback-only server on a temporary port and uses a controlled browser clock. It drives the shipped UI, runs WebGL with Chromium’s software renderer, checks inventory and save results and writes frames and hashes under `../../checkpoints/openvoxel-browser/`. Pass `--out DIRECTORY` to choose another destination. The recordings show the browser walkthrough and include pauses between the clock steps.

## Engine

Rust owns generation, world editing, visibility and occlusion data, player physics, inventory, progression, water, the map survey and the save format. `src/bridge.rs` exposes a narrow Wasm interface. Dirty 16 × 16 chunks emit compressed quads. The browser batches them into indexed geometry and renders directional shadows, the sky and a reflected water pass. `web/game.js` coordinates input, local persistence and the field journal. The two build products `target/` and `dist/` are ignored.
