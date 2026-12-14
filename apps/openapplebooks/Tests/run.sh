#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

check_books_model() {
    swiftc -swift-version 6 "Sources/$1.swift" "Tests/$2.swift" -o "$scratch/$2"
    "$scratch/$2"
}

check_books_model JacketArt JacketChecks
check_books_model ChartSelection ChartChecks
check_books_model ReadingWidgetModel WidgetChecks
check_books_model ReadingCopy ReadingCopyTests
check_books_model CollectionOrder CollectionOrderChecks
