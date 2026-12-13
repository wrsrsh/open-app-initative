#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
mkdir -p .build
temp=$(mktemp -d "$PWD/.build/course-XXXXXXXX")
trap 'rm -rf "$temp"' EXIT
xcrun --sdk macosx swiftc -O apps/openflo/tools/render_course.swift -o "$temp/render"
for index in 0 1 2 3 4 5; do
  base="field-notes-$((index+1))"
  echo "Encoding $base"
  # Redirect frames to a pipe, then mux audio after the renderer has closed the PCM file.
  "$temp/render" "$index" "$temp/score.pcm" | ffmpeg -nostdin -hide_banner -loglevel error -f rawvideo -pixel_format rgba -video_size 540x960 -framerate 24 -i pipe:0 -c:v libx264 -crf 19 -preset veryfast -threads 3 -pix_fmt yuv420p -y "$temp/picture.mp4"
  ffmpeg -nostdin -hide_banner -loglevel error -i "$temp/picture.mp4" -f s16le -ar 24000 -ac 1 -i "$temp/score.pcm" -c:v copy -c:a aac -b:a 64k -movflags +faststart -y "$temp/$base.mp4"
  mv "$temp/$base.mp4" "apps/openflo/Sources/Resources/$base.mp4"
done
