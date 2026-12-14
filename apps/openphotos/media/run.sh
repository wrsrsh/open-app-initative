#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/openphotos-checks.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
ulimit -c 0

run_photo_check() {
    source_name=$1
    test_name=$2
    swiftc -swift-version 6 -module-cache-path "$work/modules" \
        "Sources/$source_name.swift" "media/Check$test_name.swift" -o "$work/check"
    "$work/check"
}

run_photo_check CategoryLabels Categories
for model in CropGeometry LibraryViewport MemoryGrade MemoryTimeline MemoryTrack MovieSelection \
             ReflectionMask SavedSignature SlideSequence WallpaperPlacement
do
    run_photo_check "$model" "$model"
done

set -- Sources/CropGeometry.swift media/CheckCropOutput.swift
if [ "$(uname -s)" = Darwin ]; then
    set -- "$@" Sources/CropRenderer.swift
fi
swiftc -swift-version 6 -module-cache-path "$work/modules" "$@" -o "$work/check"
"$work/check"
