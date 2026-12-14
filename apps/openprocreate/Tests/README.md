# OpenProcreate model checks

Run `sh apps/openprocreate/Tests/run.sh` from the repository root with Swift 6 on macOS or Linux.

The script builds the portable Swift tests in a temporary directory under `/tmp`. It prepares a preview folder for the eight gallery studies and removes the folder, the executable and its module cache on exit.

The suite checks the artwork archive, layer history and locks, canvas dimensions and navigation, brush response, connected fills, assisted shapes, selection transforms and adjustment masks. Numeric pressure and tilt tests use model inputs. Testing physical pressure, tilt, squeeze and double tap requires compatible Apple Pencil hardware.

The separate iOS UI tests use a private gallery. The Brush Studio test draws with simulator touch and checks that changing the pressure control survives a relaunch. Its drawing pad is temporary and never adds marks to the artwork.
