#!/bin/sh
# Only authored content and in-memory learning profiles are used here.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/openduolingo-checks.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
ulimit -c 0
# The widget shares Lessons.swift and must not depend on app-only helpers.
swiftc -swift-version 6 -module-cache-path "$work/modules" -typecheck Sources/Lessons.swift
swiftc -frontend -parse -target arm64-apple-ios26.0-simulator Sources/Lessons.swift Widgets/*.swift
swiftc -swift-version 6 -module-cache-path "$work/modules" \
    Sources/Lessons.swift Sources/CourseEngine.swift Sources/Puzzles.swift \
    Sources/StudyPicture.swift Sources/LessonNote.swift Sources/AnswerNote.swift \
    Sources/RecallRecord.swift Sources/LearningFocus.swift Tests/*.swift -o "$work/checks"
"$work/checks"
