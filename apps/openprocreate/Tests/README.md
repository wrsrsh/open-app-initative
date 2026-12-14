# OpenProcreate model checks

Run `sh apps/openprocreate/Tests/run.sh` from the repository root with Swift 6 on macOS or Linux.

The script builds the portable Swift tests in a temporary directory under `/tmp`. It prepares a preview folder for the eight gallery studies and removes the folder, the executable and its module cache on exit.

The suite checks the artwork archive, layer history and locks, canvas dimensions and navigation, brush response, connected fills, assisted shapes, selection transforms and adjustment masks. Numeric pressure and tilt tests use model inputs. Testing physical pressure, tilt, squeeze and double tap requires compatible Apple Pencil hardware.

The separate iOS UI tests use a private gallery. The Brush Studio test draws with simulator touch and checks that changing the pressure control survives a relaunch. Its drawing pad is temporary and never adds marks to the artwork.

## Color and brush checks

- `ColorDiscChecks` maps each saturation and brightness pair to the circle and back. It compares the neutral overlay against direct RGB conversion at five different hues, including the four corners and the rim.
- `testDiscHarmonyAndSavedSwatches` expands the disc, selects white and a pure hue, checks complementary and triadic colors, saves a group, paints with a member and reopens the artwork. It also exercises all five modes and checks that repeated saves leave only one of each swatch. The interaction references are the publisher’s [Disc](https://help.procreate.com/procreate/handbook/colors/colors-disc) and [Harmony](https://help.procreate.com/procreate/handbook/colors/colors-harmony) guides.
- `testBrushStudioTouchPracticeAndPerTipRecall` checks a dot and two strokes at different speeds, pad history, a canceled adjustment and settings recalled after relaunch.

## Landscape iPad journey

Select `OpenProcreateUITests/OpenProcreateUITests/testIPadLandscapePaintingStudioAndReopen` on iPad. The case skips on other device families and restores the previous orientation at the end.

The walkthrough uses the original layered harbor study. Move the floating palette, save a custom gouache tip, paint the wake on its own layer and inspect its blend mode. Sample the sky before and after a hue adjustment, then undo and redo it. Move a copy of the sailboat and reopen the document. The final checks inspect layer order, retained brush settings and JPEG and PDF previews. The publisher’s framed marketing images provide visual context. A tablet capture should be reviewed against the corresponding controls and art region.
