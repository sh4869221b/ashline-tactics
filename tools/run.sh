#!/bin/sh
# Keep save files in the per-user data directory even from a read-only install.
set -eu
launcher="$(readlink -f -- "$0")"
cd "$(dirname -- "$launcher")"
display_override=""
want_display_value=0
headless=0
for arg in "$@"; do
    if [ "$want_display_value" = 1 ]; then
        display_override="$arg"
        want_display_value=0
        continue
    fi
    case "$arg" in
        --) break ;;
        --display-driver) want_display_value=1 ;;
        --headless) headless=1 ;;
    esac
done
if [ "$headless" = 0 ]; then
    if [ -z "$display_override" ] && [ -n "${WAYLAND_DISPLAY:-}" ] && [ "${ASHLINE_X11:-0}" != 1 ]; then
        display_override=wayland
        set -- --display-driver wayland "$@"
    fi
    renderer="${ASHLINE_RENDERER:-auto}"
    if [ "$renderer" = auto ] && [ "${ASHLINE_HDR:-0}" = 1 ] && [ "$display_override" = wayland ]; then
        renderer=vulkan
    fi
    case "$renderer:${ASHLINE_FSR2:-off}" in
        vulkan:*|auto:quality|auto:balanced|auto:performance)
            set -- --rendering-method forward_plus --rendering-driver vulkan "$@" ;;
        compatibility:*)
            set -- --rendering-method gl_compatibility --rendering-driver opengl3 "$@" ;;
    esac
fi
exec ./ashline.x86_64 "$@"
