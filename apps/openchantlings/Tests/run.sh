#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/openchantlings-checks.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
ulimit -c 0

swiftc -swift-version 6 -O -module-cache-path "$work/modules" \
    Sources/ChantModel.swift Sources/VocalSynth.swift Sources/MoonGrove.swift Sources/GroveMoviePlan.swift \
    Tests/*.swift -o "$work/checks"
mkdir "$work/scenes"
"$work/checks" "$work/voice.wav" "$work/scenes"
