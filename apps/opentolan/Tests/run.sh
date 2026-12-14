#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
out=$(mktemp -d "${TMPDIR:-/tmp}/tolan-model.XXXXXX")
trap 'rm -rf "$out"' EXIT
swiftc -swift-version 6 Sources/SkyDiary.swift Tests/DiaryChecks.swift -o "$out/diary"
"$out/diary"
swiftc -swift-version 6 Sources/MicaReel.swift Tests/MicaReelChecks.swift -o "$out/reel"
"$out/reel"
