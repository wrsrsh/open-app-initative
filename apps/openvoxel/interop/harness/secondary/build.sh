#!/bin/sh
# Build only from local pinned source. No module or toolchain downloads.
set -eu
umask 077
if [ "$#" != 2 ]; then
    echo "usage: build.sh DIRECTORY_WITH_PINNED_FILES NEW_WORK_DIRECTORY" >&2
    exit 2
fi
root=$(cd "$(dirname "$0")" && pwd)
sources=$(cd "$1" && pwd)
mkdir "$2"
work=$(cd "$2" && pwd)
mkdir "$work/library" "$work/probe" "$work/home" "$work/tmp"
while read -r digest path; do
    mkdir -p "$work/library/$(dirname "$path")"
    cp "$sources/$path" "$work/library/$path"
done < "$root/upstream.sha256"
(cd "$work/library" && sha256sum -c "$root/upstream.sha256")
cp "$root"/*.go "$work/probe/"
cd "$work/probe"
cat > go.mod <<'MOD'
module example.invalid/loopback-check

go 1.22

require github.com/ezchr/go-mcjava v0.2.9

replace github.com/ezchr/go-mcjava => ../library
MOD
export TMPDIR="$work/tmp" XDG_CONFIG_HOME="$work/home/.config" XDG_CACHE_HOME="$work/home/.cache"
export HOME="$work/home" GOPATH="$work/gopath" GOCACHE="$work/cache" GOMODCACHE="$work/modcache"
export GOTOOLCHAIN=local GOENV=off GOWORK=off GOPROXY=off GOSUMDB=off GOMAXPROCS=2 CGO_ENABLED=0
export GOFLAGS=-p=2
go telemetry off
go version
go list -deps . > "$work/dependencies.txt"
go test -count=1 -trimpath -v .
go build -trimpath -buildvcs=false -o "$work/secondary" .
sha256sum "$work/secondary"
