#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/openweather-checks.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
ulimit -c 0

swiftc -swift-version 6 -O -module-cache-path "$work/modules" \
    Sources/WeatherModel.swift Sources/WeatherProvider.swift Sources/WeatherSculpture.swift \
    Tests/*.swift -o "$work/checks"
"$work/checks"
