#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -f -- "$tmp/AppIcon.ppm" "$tmp/AppIconPlay.ppm" "$tmp/weather-icon"; rmdir "$tmp"' EXIT
swiftc -O Sources/WeatherModel.swift Sources/WeatherSculpture.swift tools/WeatherIcon.swift -o "$tmp/weather-icon"
"$tmp/weather-icon" "$tmp"
for set in AppIcon AppIconPlay; do
    file="Sources/Assets.xcassets/$set.appiconset/$set.png"
    ffmpeg -loglevel error -nostdin -y -i "$tmp/$set.ppm" -vf 'scale=1024:1024:flags=lanczos' -pix_fmt rgb24 -frames:v 1 -update 1 "$file"
done
