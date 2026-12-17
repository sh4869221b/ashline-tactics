#!/usr/bin/env bash
# Optional post-build display test using the host OS's Weston compositor.
# The packaged game is already exported and uses no compositor build tools.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p out
export XDG_RUNTIME_DIR
XDG_RUNTIME_DIR="$(mktemp -d)"
export WAYLAND_DISPLAY=ashline-test
export LIBGL_ALWAYS_SOFTWARE=1 ASHLINE_EXPECT_DISPLAY=wayland
unset DISPLAY ASHLINE_X11 WAYLAND_SOCKET
renderer=--use-pixman
options="$(weston --help)"
if grep -q -- '--renderer=' <<< "$options"; then
    renderer=--renderer=pixman
fi
weston --no-config --backend=headless-backend.so "$renderer" --width=1920 --height=1080 \
    --idle-time=0 --socket="$WAYLAND_DISPLAY" --log="$PWD/out/weston.log" &
compositor=$!
cleanup() {
    kill "$compositor" 2>/dev/null || true
    wait "$compositor" || true
    rm -rf -- "$XDG_RUNTIME_DIR"
}
trap cleanup EXIT
for _ in {1..100}; do
    [[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] && break
    kill -0 "$compositor" 2>/dev/null || break
    sleep 0.1
done
if [[ ! -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]]; then
    cat out/weston.log
    exit 1
fi
bash tools/capture.sh

if [[ "${ASHLINE_CHECK_FSR:-0}" == 1 ]]; then
    bash tools/check_fsr.sh
fi
