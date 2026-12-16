#!/bin/sh
# Keep save files in the per-user data directory even from a read-only install.
set -eu
launcher="$(readlink -f -- "$0")"
cd "$(dirname -- "$launcher")"
for arg in "$@"; do
    case "$arg" in
        --display-driver|--headless) exec ./ashline.x86_64 "$@" ;;
    esac
done
if [ -n "${WAYLAND_DISPLAY:-}" ] && [ "${ASHLINE_X11:-0}" != 1 ]; then
    exec ./ashline.x86_64 --display-driver wayland "$@"
fi
exec ./ashline.x86_64 "$@"
