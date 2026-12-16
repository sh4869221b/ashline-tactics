#!/bin/sh
# Keep save files in the per-user data directory even from a read-only install.
set -eu
launcher="$(readlink -f -- "$0")"
cd "$(dirname -- "$launcher")"
display_override=0
headless=0
for arg in "$@"; do
    case "$arg" in
        --) break ;;
        --display-driver) display_override=1 ;;
        --headless) headless=1 ;;
    esac
done
if [ "$headless" = 0 ]; then
    if [ "$display_override" = 0 ] && [ -n "${WAYLAND_DISPLAY:-}" ] && [ "${ASHLINE_X11:-0}" != 1 ]; then
        set -- --display-driver wayland "$@"
    fi
    case "${ASHLINE_RENDERER:-auto}:${ASHLINE_FSR2:-off}" in
        vulkan:*|auto:quality|auto:balanced|auto:performance)
            set -- --rendering-method forward_plus --rendering-driver vulkan "$@" ;;
        compatibility:*)
            set -- --rendering-method gl_compatibility --rendering-driver opengl3 "$@" ;;
    esac
fi
exec ./ashline.x86_64 "$@"
