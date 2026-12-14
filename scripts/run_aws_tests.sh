#!/bin/bash
# Run only from the research workspace on the designated EC2 Mac via SSM.
set -euo pipefail
cd "$(dirname "$0")/.."
: "$OPENAPPS_INSTANCE_ID" "$OPENAPPS_UDID" "$OPENAPPS_RUN"
test "$(id -un)" = ec2-user
test "$(uname -s)" = Darwin
test -n "$OPENAPPS_INSTANCE_ID"
test -n "$OPENAPPS_UDID"
if ! [[ "$OPENAPPS_RUN" =~ ^[a-z0-9][a-z0-9-]{1,54}$ ]]; then exit 67; fi
case "$1" in
    OpenThings|OpenIAWriter|OpenProcreate|OpenRoam|OpenMuse|OpenLinear|OpenChantlings|OpenWeather|OpenMercury|OpenClaude|OpenTolan|OpenPinterest|OpenDuolingo|OpenAppleBooks|OpenPhotos|OpenHeadspace|OpenFlighty|OpenFlo) scheme=$1 ;;
    *) echo 'Invalid app' >&2; exit 64 ;;
esac
shift
meta=http://169.254.169.254/latest
token=$(curl --noproxy '*' -fsS --max-time 3 -X PUT -H 'X-aws-ec2-metadata-token-ttl-seconds: 30' "$meta/api/token")
current=$(curl --noproxy '*' -fsS --max-time 3 -H "X-aws-ec2-metadata-token: $token" "$meta/meta-data/instance-id")
unset token
if test "$current" != "$OPENAPPS_INSTANCE_ID"; then
    echo "This checkout is not on the designated EC2 Mac." >&2
    exit 77
fi
case "$OPENAPPS_UDID" in
    ????????-????-????-????-????????????) ;;
    *) echo "Supply a specific AWS test device UUID." >&2; exit 64 ;;
esac

base="$PWD/checkpoints"
dest="$base/$OPENAPPS_RUN"
mkdir -p "$base"
mkdir "$dest"
udid="$OPENAPPS_UDID"
capture_pid=""
finish_movie() {
    if [ -n "$capture_pid" ]; then
        kill -INT "$capture_pid" 2>/dev/null || true
        wait "$capture_pid" 2>/dev/null || true
        capture_pid=""
    fi
}
trap 'finish_movie' EXIT
echo "$scheme" > "$dest/scheme.txt"
date -u '+%Y-%m-%dT%H:%M:%SZ' > "$dest/start.txt"
sw_vers > "$dest/macos.txt"
xcodebuild -version > "$dest/xcode.txt"
xcrun simctl list devices --json | .venv/bin/python -c '
import sys,json
devices=json.load(sys.stdin)["devices"]
found=[(runtime,d["name"]) for runtime,ds in devices.items() for d in ds if d["udid"]==sys.argv[1]]
assert len(found)==1, "Expected a single explicit device"
print(json.dumps({"runtime":found[0][0],"device":found[0][1]},indent=2))' "$udid" > "$dest/device.json"
xcrun simctl bootstatus "$udid" -b > "$dest/boot.txt" 2>&1
xcrun simctl status_bar "$udid" override --time '9:41' --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 --cellularMode active || true
args=(-project OpenApps.xcodeproj -scheme "$scheme" -destination "platform=iOS Simulator,id=$udid" -destination-timeout 120 -parallel-testing-enabled NO -jobs 4 -derivedDataPath "$PWD/.build/AWS")
select=()
for identifier in "$@"; do
    if ! [[ "$identifier" =~ ^[A-Za-z0-9_]+$ ]]; then exit 68; fi
    select+=("-only-testing:$scheme""UITests/$scheme""UITests/$identifier")
done
printf '%s\n' "$@" > "$dest/selected.txt"
date -u '+%Y-%m-%dT%H:%M:%SZ' > "$dest/build-start.txt"
if ! xcodebuild build-for-testing "${args[@]}" -quiet > "$dest/build.log" 2>&1;then
    echo "Build failed" > "$dest/status.txt"
    tail -60 "$dest/build.log";exit 65
fi
date -u '+%Y-%m-%dT%H:%M:%SZ' > "$dest/video-start.txt"
.venv/bin/python -c 'import time; print(time.time())' > "$dest/video-epoch.txt"
xcrun simctl io "$udid" recordVideo --codec=h264 --force "$dest/source.mp4" > "$dest/recorder.log" 2>&1 &
capture_pid=$!
set +e
if [ "$#" -gt 0 ];then
    xcodebuild test-without-building "${args[@]}" "${select[@]}" -resultBundlePath "$dest/Tests.xcresult" > "$dest/test.log" 2>&1
else
    xcodebuild test-without-building "${args[@]}" -resultBundlePath "$dest/Tests.xcresult" > "$dest/test.log" 2>&1
fi
code=$?
finish_movie
date -u '+%Y-%m-%dT%H:%M:%SZ' > "$dest/end.txt"
echo "$code" > "$dest/test-exit.txt"
xcrun xcresulttool get test-results summary --path "$dest/Tests.xcresult" > "$dest/summary.json"
xcrun xcresulttool export attachments --path "$dest/Tests.xcresult" --output-path "$dest/attachments" > "$dest/export.log" 2>&1
xcrun simctl io "$udid" screenshot "$dest/final.png" >> "$dest/recorder.log" 2>&1
if [ -s "$dest/source.mp4" ];then
    ffmpeg -nostdin -y -loglevel error -i "$dest/source.mp4" -vf 'scale=720:-2,fps=20' -c:v libx264 -crf 21 -preset veryfast -pix_fmt yuv420p -movflags +faststart "$dest/flow.mp4" >> "$dest/recorder.log" 2>&1
fi
tail -22 "$dest/test.log"
if [ "$code" = 0 ] && [ -s "$dest/summary.json" ] && [ -s "$dest/flow.mp4" ] &&
    .venv/bin/python -c 'import json,sys; s=json.load(open(sys.argv[1])); sys.exit(0 if s["passedTests"] > 0 and s["failedTests"] == 0 else 1)' "$dest/summary.json";then
    echo "Passed" > "$dest/status.txt"
else
    echo "Review" > "$dest/status.txt"
fi
exit "$code"
