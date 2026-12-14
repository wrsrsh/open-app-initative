#!/bin/sh
# Only authored content and in-memory learning profiles are used here.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/openduolingo-checks.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
ulimit -c 0
swiftc -swift-version 6 -module-cache-path "$work/modules" \
    Sources/Lessons.swift Sources/CourseEngine.swift Sources/Puzzles.swift \
    Sources/StudyPicture.swift Sources/LessonNote.swift Sources/AnswerNote.swift Tests/*.swift -o "$work/checks"
"$work/checks"
