#!/usr/bin/env bash
# Test the packaged game through its launcher. Requires a display (e.g. Xvfb).
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p out/screens
export ASHLINE_SCREEN_DIR="$PWD/out/screens"
export XDG_DATA_HOME="$PWD/out/capture-data"
stage="$(mktemp -d "$PWD/out/test-XXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
tar -xzf dist/ASHLINE-linux-x86_64.tar.gz -C "$stage"
timeout 220 "$stage/ASHLINE/ASHLINE" --verbose --audio-driver Dummy --resolution 1600x900 -- --capture 2>&1 | tee out/capture.log
grep -q ASHLINE_CAPTURE_OK out/capture.log
if grep -Eq '(^|[[:space:]])(SCRIPT ERROR|ERROR|SHADER ERROR):' out/capture.log; then
    exit 1
fi
ls -l out/screens/*.png
