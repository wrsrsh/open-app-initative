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

The test verifies the manifest and archive entries, checks the optional launcher over loopback, then runs Chromium in offline mode. At 1200 × 750, 390 × 844 and 768 × 1024 it opens both games from the gallery and returns with Back. At tablet size it builds a lantern arch, travels there, waits for rain and snow, saves a named lake pin and checks it after reloading. It also enters the first Wind Tour race. Each game is then copied alone into an empty folder. Its standard desktop and touch walkthroughs run directly from the file URL. The report includes loaded documents and any unexpected requests. The phone and tablet checks use emulation.

## Maintaining the build

The packager supports the two games’ static imports of named values and namespaces. Exported constants and functions are scoped by source file and initialized once in dependency order. New module syntax or additional fetched assets need matching support in the packager and play checks. The apps share `scripts/games/gamepad.js` for standard controller input and menu navigation. Both Makefiles copy it into their own distribution, and the packager includes the same source. `test-pad.js` supplies virtual samples only to browser checks. The rest of each game’s browser code lives in its own `web/` folder.
