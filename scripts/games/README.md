# Offline game collection

Build Duskvale and Kiteyard as two independent HTML files and a ZIP with a game picker. The player instructions in [README.txt](README.txt) are included in the ZIP.

## Package

From the repository root, use Python 3.10 or later and Rust with the `wasm32-unknown-unknown` target installed.

```sh
python3 scripts/games/package.py --out checkpoints/rust-games --verify
```

Both engines build locally with `cargo build --release --frozen`. Each HTML file includes the matching Wasm module, scripts, icons and styles. Open `checkpoints/rust-games/index.html` or copy either game file to another device. The optional `serve.py` in that folder listens only on loopback.

The archive is `checkpoints/rust-games/Duskvale-and-Kiteyard.zip`. Its SHA-256 digest appears in the build output. The archive contains `SHA256SUMS` for all five player-facing files. The build sorts paths and sets fixed ZIP metadata. Use the same Rust toolchain, target, Python and zlib for comparisons. `--verify` packs twice and checks that every output byte matches.

## Play checks

With Playwright for Python and Chromium available, run

```sh
python3 scripts/games/check.py checkpoints/rust-games --out checkpoints/rust-games-play --record
```

Run `python3 scripts/games/test_gamepad.py` for a synthetic browser controller check. The samples cover drift, held buttons, focus loss, menu changes, disconnects and denied access. They cannot validate a physical controller or a particular device driver.

The test verifies the manifest and archive entries, checks the optional launcher over loopback, then runs Chromium in offline mode. At 1200 × 750, 390 × 844 and 768 × 1024 it opens both games from the gallery and returns with Back. At tablet size it builds a lantern arch, travels there, waits for rain and snow, saves a named lake pin, grows glass bells in the snow and harvests them after reloading. In Drafting bench it edits a lantern arch and checks that downloading and reopening the drawing preserves every block. It also enters the first Wind Tour race, installs the two Night Shift parts in reverse order, starts a test flight after a reload and practices a Tide lift jump in a copy of Bell Pier. It then creates a linked crossing and checks the closed and open routes. Each game is then copied alone into an empty folder. Its standard desktop and touch walkthroughs run directly from the file URL. The report includes loaded documents and any unexpected requests. The phone and tablet checks use emulation.

### Upgrade check

Keep both release folders untouched. With the same dependencies, point the upgrade test at the previous and current collections.

```sh
python3 scripts/games/upgrade.py checkpoints/rust-games-07 checkpoints/rust-games-08 --out checkpoints/rust-games-08-upgrade
```

The test copies each previous HTML file to a temporary folder, creates saves through the game controls, then replaces that temporary file with the current build at the same address. Chromium stays offline. In Duskvale it checks the bytes of a Day 2 save, named pin, lantern shelter and settings. When the previous build supports the Wildlife journal it logs a moth before upgrading and checks both the note and earlier pin after upgrading. If the earlier version has a garden, the test also carries a bud through the upgrade, waits for dawn, reloads and harvests it. In Kiteyard it checks the Bluebird outfit, exported course bytes, best time, replay and settings. It also resumes any existing repair from the previous build and checks that the original world and race history stay intact. Builds with pass and play race two pilots on the saved course and verify that the profile and repair draft stay unchanged. When upgrading from Workshop to Harbor, a separate touch profile earns Clockwork on the previous build, upgrades and saves a Twin Locks draft while keeping all four earlier badges, drafts and cap. A new browser, profile or file path can have different storage rules. Portable exports remain the way to move a world.

To compare portable course files across the same two releases, run

```sh
python3 apps/openplay/tests/bells.py --previous checkpoints/rust-games-07/Kiteyard.html --standalone checkpoints/rust-games-08/Kiteyard.html --out checkpoints/rust-games-08-crossings
```

This test flies the linked course by keyboard, touch and simulated controller. It also opens eight remixes and a Tide lift from the previous release, checks their exported bytes, and verifies that a reader without Bells and Bridges rejects the newer pieces without losing its existing library.

## Maintaining the build

The packager supports the two games’ static imports of named values and namespaces. Exported constants and functions are scoped by source file and initialized once in dependency order. New module syntax or additional fetched assets need matching support in the packager and play checks. The apps share `scripts/games/gamepad.js` for standard controller input and menu navigation. Both Makefiles copy it into their own distribution, and the packager includes the same source. `test-pad.js` supplies virtual samples only to browser checks. The rest of each game’s browser code lives in its own `web/` folder.
