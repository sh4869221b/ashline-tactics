#!/usr/bin/env bash
# Test the packaged game through its launcher. Requires a display (e.g. Xvfb).
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p out/screens
export ASHLINE_SCREEN_DIR="$PWD/out/screens"
export XDG_DATA_HOME="$PWD/out/capture-data"
export XDG_CONFIG_HOME="$PWD/out/capture-config"
export XDG_CACHE_HOME="$PWD/out/capture-cache"
resolution="${ASHLINE_SIZE:-1600x900}"
stage="$(mktemp -d "$PWD/out/test-XXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
tar -xzf dist/ASHLINE-linux-x86_64.tar.gz -C "$stage"
(cd dist && sha256sum -c ASHLINE-linux-x86_64.tar.gz.sha256)
ln -s "$stage/ASHLINE/ASHLINE" "$stage/ASHLINE shortcut"
timeout 300 "$stage/ASHLINE shortcut" --verbose --audio-driver Dummy --resolution "$resolution" -- --capture 2>&1 | tee out/capture.log
grep -q ASHLINE_CAPTURE_OK out/capture.log
grep -q ASHLINE_CONTROLLER_OK out/capture.log
grep -q ASHLINE_RETRY_OK out/capture.log
grep -q ASHLINE_PROFILES_OK out/capture.log
grep -q ASHLINE_TRACKING_OK out/capture.log
grep -q ASHLINE_PRACTICE_OK out/capture.log
grep -q ASHLINE_AUDIO_OK out/capture.log
grep -q ASHLINE_TARGETS_OK out/capture.log
if [[ -n "${ASHLINE_EXPECT_DISPLAY:-}" ]]; then
    grep -Fq "ASHLINE_DISPLAY $ASHLINE_EXPECT_DISPLAY " out/capture.log
fi
if grep -Eq '(^|[[:space:]])(SCRIPT ERROR|ERROR|SHADER ERROR|Leaked instance):' out/capture.log; then
    exit 1
fi
grep -Fq 'ROUTE_COMPARISON [0, 0, 1] x7 y9 after=false' out/capture.log
grep -Fq 'ROUTE_COMPARISON [1, 0, 0] x7 y9 after=true' out/capture.log
grep -q STUDIO_CHECK out/capture.log
if [[ "${ASHLINE_PRESS_SHOTS:-}" == 1 ]] && grep -Fxq 'config/version="1.0.0"' game/project.godot; then
    test -s out/screens/40-cover.png
    test -s out/screens/41-open.png
fi
