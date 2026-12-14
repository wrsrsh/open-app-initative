#!/bin/sh
# Portable Swift model suite. No simulator, signing or user artwork required.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/openprocreate-checks.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
ulimit -c 0
mkdir -p "$work/studies"
swiftc -swift-version 6 -module-cache-path "$work/modules" \
    Sources/PaintModel.swift Sources/ToneAdjustment.swift Sources/ToolResponse.swift \
    Sources/StudyPlate.swift Sources/InkRaster.swift Sources/CanvasViewport.swift \
    Sources/StrokeAssist.swift Sources/TransformControls.swift Sources/CanvasTemplate.swift \
    Sources/BrushPreset.swift Sources/PaletteLayout.swift Sources/ColorDisc.swift Tests/*.swift -o "$work/checks"
"$work/checks" "$work/studies"
