#!/bin/sh
# Exercise only the fictional, in-memory Swift fixtures.
set -eu
cd "$(dirname "$0")/.."
out=$(mktemp -d /tmp/openmercury-checks.XXXXXXXX)
trap 'rm -rf "$out"' EXIT
trap 'exit 1' HUP INT TERM
ulimit -c 0
swiftc -swift-version 6 -module-cache-path "$out/modules" \
    Sources/Ledger.swift Sources/Statement.swift Tests/*.swift -o "$out/checks"
"$out/checks"
