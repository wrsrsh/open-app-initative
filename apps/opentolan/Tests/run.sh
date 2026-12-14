#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
out=$(mktemp -d "${TMPDIR:-/tmp}/tolan-model.XXXXXX")
trap 'rm -rf "$out"' EXIT
swiftc -swift-version 6 Sources/SkyDiary.swift Tests/DiaryChecks.swift -o "$out/diary"
"$out/diary"
swiftc -swift-version 6 Sources/MicaReel.swift Tests/MicaReelChecks.swift -o "$out/reel"
"$out/reel"
swiftc -swift-version 6 Sources/MicaPose.swift Tests/PoseChecks.swift -o "$out/pose"
"$out/pose"
swiftc -swift-version 6 Sources/MicaReel.swift Sources/PrismMesh.swift Tests/PrismChecks.swift -o "$out/prism"
"$out/prism"
swiftc -swift-version 6 Sources/SkyDiary.swift Sources/QuestionTrail.swift Tests/TrailChecks.swift -o "$out/trail"
"$out/trail"
