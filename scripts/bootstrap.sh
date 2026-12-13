#!/bin/bash
# Install only in this checkout. Pass an app directory name to set up one lab.
set -eu
cd "$(dirname "$0")/.."
if [ "$#" -eq 0 ]; then
    set -- . apps/openflighty apps/openphotos apps/openapplebooks apps/openheadspace apps/openflo
fi
for directory in "$@"; do
    case "$directory" in
        .|apps/openflighty|apps/openphotos|apps/openapplebooks|apps/openheadspace|apps/openflo) ;;
        *) echo "Expected . or a path like apps/openflighty" >&2; exit 2 ;;
    esac
    mkdir -p "$directory"
    python="$directory/.venv/bin/python"
    if command -v uv >/dev/null 2>&1; then
        test -x "$python" || uv venv --python 3.13 "$directory/.venv"
        uv pip install --python "$python" -r requirements.txt
    else
        test -x "$python" || python3.13 -m venv "$directory/.venv"
        "$python" -m pip install -r requirements.txt
    fi
    "$python" -c 'import playwright, PIL, numpy, skimage, requests; print("Research tools ready")'
done
