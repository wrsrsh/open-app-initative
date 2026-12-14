#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/openmuse-checks.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
ulimit -c 0

swiftc -swift-version 6 -module-cache-path "$work/modules" \
    Sources/MuseModel.swift Sources/MuseShareQueue.swift Sources/BoardCopies.swift \
    Sources/BoardViewport.swift Sources/LocalDocument.swift Sources/FieldExample.swift \
    Sources/CardLocations.swift Sources/QuickDraft.swift Sources/RecordingFile.swift \
    Sources/FinchPortrait.swift Tests/*.swift -o "$work/checks"
"$work/checks"
