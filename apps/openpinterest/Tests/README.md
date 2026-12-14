# OpenPinterest model checks

From the repository root, run `sh apps/openpinterest/Tests/run.sh` with Swift 6 on Linux or macOS.

The runner builds the app's local models and the test executable in a temporary folder under `/tmp`. It removes that folder when the process exits. The test inputs come from the bundled sample catalog, images and isolated test data.

The checks cover setup, search ranking, color extraction, swatch coordinates during pan and zoom, and the Watch player’s pause, seek and resume behavior. They also exercise board edits, undo after reopening a library, collage transforms, isolated drafts and corrupt archives. The final pass reads every JPEG referenced by the local catalog.

These checks do not run a simulator. The separate XCUITest target verifies the app's controls, persistence and screenshots on iOS.
