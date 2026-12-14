#!/usr/bin/env bash
# Run this from an isolated source checkout. The program writes build products
# only to temporary directories or the game's ignored build directory.
set -euo pipefail
umask 077
app=$1
case "$app" in
    openplay|openvoxel)
        : "${OPENAPPS_RESULTS:?Supply an absolute private output path}"
        export CARGO_NET_OFFLINE=true CARGO_BUILD_JOBS=1
        cd "apps/$app"
        make check
        make build
        python="${OPENAPPS_GAME_ENV:-$PWD}/.venv/bin/python"
        if [ ! -x "$python" ]; then python="${OPENAPPS_GAME_ENV:-$PWD}/$app/.venv/bin/python"; fi
        if [ ! -x "$python" ]; then python=python3; fi
        "$python" tests/play.py --record --out "$OPENAPPS_RESULTS/$app-play"
        echo "PASS $app native tests and browser playthrough"
        exit 0
        ;;
    openapplebooks|openflighty|openclaude|openthings|openroam|openlinear|openiawriter|openflo|openheadspace|openphotos|openchantlings|opentolan|openweather|openprocreate|openmercury|openduolingo|openmuse|openpinterest)
        ;;
    *) echo "Unknown project" >&2; exit 64 ;;
esac
scratch=$(mktemp -d "${TMPDIR:-/tmp}/$app.XXXXXXXX")
trap 'rm -rf "$scratch"' EXIT
export SWIFT_BACKTRACE=enable=no
ulimit -c 0
source_dir="apps/$app/Sources"
swiftc -frontend -parse -target arm64-apple-ios26.0 "$source_dir"/*.swift "apps/$app/UITests"/*.swift
if compgen -G "apps/$app/Widgets/*.swift" >/dev/null; then
    swiftc -frontend -parse -target arm64-apple-ios26.0 "apps/$app/Widgets"/*.swift
fi
echo "PASS $app iOS syntax"
if [[ -f "apps/$app/Tests/run.sh" ]]; then
    sh "apps/$app/Tests/run.sh"
    echo "PASS $app portable suite"
    exit 0
fi
run_portable_model_checks() {
    local sources=() name binary check bad=0
    for name in "$@"; do sources+=("$source_dir/$name.swift"); done
    for check in "apps/$app/Tests"/*.swift; do
        binary="$scratch/$(basename "$check" .swift)"
        if swiftc -swift-version 6 "${sources[@]}" "$check" -o "$binary" && "$binary"; then
            echo "PASS $check"
        else
            echo "FAIL $check"
            bad=1
        fi
    done
    return "$bad"
}
case "$app" in
    openapplebooks)
        run_portable_model_checks ChartSelection CollectionOrder ReadingCopy ReadingWidgetModel ;;
    openflighty)
        cp "$source_dir/Resources/Airports.json" "$scratch/"
        run_portable_model_checks Itinerary AircraftAssignment GateTimeInput FlightLookup FlightRescue FlightRoster AtlasGeometry PassportMetrics FlightDay DeparturePlan FlightReport FlightBrief FlightGlance FlightProjection CalendarMatch FlightCSV FlightHistory FlightReminder StationReport ArrivalHistory ;;
    openclaude) run_portable_model_checks ChatLibrary DocumentSearch LocalStudio Arithmetic ReplyBlock DemoChats StudyDeck ArtifactCopy ;;
    openthings) run_portable_model_checks TaskBook Sample ThingsWidgetData WidgetProjection ;;
    openiawriter) run_portable_model_checks Manuscripts LibraryOperations Markdown ContentBlocks WriterExchange WriterImages ;;
    openroam) run_portable_model_checks Graph GraphTransfer DailyStepper PageMention ;;
    openlinear) run_portable_model_checks LinearWorkspace Example SetupPractice ;;
    openphotos) run_portable_model_checks CropGeometry SlideSequence MemoryTimeline ;;
    openflo) run_portable_model_checks CycleModel ;;
    openheadspace) run_portable_model_checks PracticeClock ;;
    *) echo "Missing portable suite" >&2; exit 1 ;;
esac
