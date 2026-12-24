#!/usr/bin/env bash
# Capture actual packaged gameplay in a disposable Xvfb session.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p out/pv
export LIBGL_ALWAYS_SOFTWARE=1 ASHLINE_X11=1 ASHLINE_PRESS_SHOTS=1
export ASHLINE_EXPECT_DISPLAY=x11 ASHLINE_SIZE=1600x900
version="$(python3 tools/release_target.py --project-version)"
out="out/pv/ashline-v$version-unedited.mp4"
ffmpeg -hide_banner -loglevel warning -y -f x11grab -framerate 24 -draw_mouse 0 \
    -video_size 1600x900 -i "$DISPLAY" -an -c:v libx264 -preset ultrafast -crf 21 \
    -pix_fmt yuv420p -movflags +faststart "$out" >out/pv/ffmpeg.log 2>&1 &
record=$!
finish() {
    kill -INT "$record" 2>/dev/null || true
    wait "$record" || true
}
trap finish EXIT
sleep 1
kill -0 "$record"
bash tools/capture.sh
finish
trap - EXIT
ffprobe -v error -show_entries format=duration:stream=width,height,codec_name -of json "$out" | tee out/pv/video.json
printf 'source_commit=%s\nworkflow=%s\n' "$(git rev-parse HEAD)" "${GITHUB_RUN_ID:-local}" >out/pv/provenance.txt
cat dist/ASHLINE-linux-x86_64.tar.gz.sha256 >>out/pv/provenance.txt
cp out/capture.log out/pv/gameplay.log
sha256sum "$out" >>out/pv/provenance.txt
