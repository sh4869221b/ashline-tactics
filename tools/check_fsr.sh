#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p out
stage="$(mktemp -d "$PWD/out/fsr-XXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
(cd dist && sha256sum -c ASHLINE-linux-x86_64.tar.gz.sha256)
tar -xzf dist/ASHLINE-linux-x86_64.tar.gz -C "$stage"
ln -s "$stage/ASHLINE/ASHLINE" "$stage/ASHLINE shortcut"
export XDG_DATA_HOME="$stage/data" XDG_CONFIG_HOME="$stage/config" XDG_CACHE_HOME="$stage/cache"
export LIBGL_ALWAYS_SOFTWARE=1
launcher="$stage/ASHLINE shortcut"
driver="${ASHLINE_EXPECT_DISPLAY:-x11}"
check() {
    local renderer="$1" preset="$2" expected="$3"
    ASHLINE_RENDERER="$renderer" ASHLINE_FSR2="$preset" timeout 100 "$launcher" \
        --audio-driver Dummy --resolution 1024x576 -- --verify-renderer 2>&1 |
        tee "out/fsr-$driver-$renderer-$preset.log"
    grep -E "^ASHLINE_RENDERER $expected" "out/fsr-$driver-$renderer-$preset.log"
    if grep -Eq '(^|[[:space:]])(SCRIPT ERROR|SHADER ERROR):' "out/fsr-$driver-$renderer-$preset.log"; then
        exit 1
    fi
}
check auto off "gl_compatibility opengl3 $driver 0 1"
check compatibility quality "gl_compatibility opengl3 $driver 0 1"
check vulkan off "forward_plus vulkan $driver 0 1"
check auto quality "forward_plus vulkan $driver 2 (0\.66|0\.67)"

if [ "$driver" = wayland ]; then
    ASHLINE_HDR=1 check auto off "forward_plus vulkan wayland 0 1"
    grep -E '^ASHLINE_HDR_STATUS (requested true|fallback false) 1(\.0)?$' out/fsr-wayland-auto-off.log
    ASHLINE_HDR=1 check auto quality "forward_plus vulkan wayland 2 (0\.66|0\.67)"
    grep -E '^ASHLINE_HDR_STATUS (requested true|fallback false) 1(\.0)?$' out/fsr-wayland-auto-quality.log
else
    ASHLINE_HDR=1 check auto off "gl_compatibility opengl3 x11 0 1"
    grep -E '^ASHLINE_HDR_STATUS blocked false 1(\.0)?$' out/fsr-x11-auto-off.log
fi
