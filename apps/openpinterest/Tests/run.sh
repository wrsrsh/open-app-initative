#!/bin/sh
# Run this file with sh on Linux or macOS. All build output is temporary.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/openpinterest-checks.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
ulimit -c 0
swiftc -swift-version 6 -module-cache-path "$work/modules" \
    Sources/IdeaShelf.swift Sources/PhotoPalette.swift Sources/DiscoverySetup.swift \
    Sources/IdeaBoard.swift Sources/ScrapbookPage.swift Sources/DiscoveryArchive.swift \
    Sources/PosterClock.swift Tests/*.swift -o "$work/checks"
"$work/checks" Sources/Resources/offline-ideas.json
