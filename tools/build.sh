#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export XDG_DATA_HOME="$PWD/.tools/data"
export XDG_CACHE_HOME="$PWD/.tools/cache"
export XDG_CONFIG_HOME="$PWD/.tools/config"
export LC_ALL=C.UTF-8
python3 tools/engine.py
mkdir -p out dist "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME"
stage="$(mktemp -d "$PWD/out/package-XXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
bin="$stage/ASHLINE"
mkdir "$bin"
run_checked() {
    local log="$1"
    shift
    "$@" 2>&1 | tee "out/$log.log"
    if grep -Eq '(^|[[:space:]])(SCRIPT ERROR|ERROR|SHADER ERROR):' "out/$log.log"; then
        echo "Godot reported an error in $log" >&2
        exit 1
    fi
}
run_checked import .tools/godot --headless --path game --import
if [ -e game/tests/suite.gd ]; then
    run_checked tests .tools/godot --headless --path game --script res://tests/suite.gd
    grep -q 'ASHLINE_TESTS_OK' out/tests.log
    run_checked campaign .tools/godot --headless --path game --script res://tests/playthrough.gd
    grep -q "ASHLINE_CAMPAIGN_OK" out/campaign.log
fi
run_checked export .tools/godot --headless --path game --export-release Linux "$bin/ashline.x86_64"
test -s "$bin/ashline.pck"
cp tools/run.sh "$bin/ASHLINE"
chmod +x "$bin/ASHLINE" "$bin/ashline.x86_64"
cp -r LICENSE LICENSES README.md THIRD_PARTY.md "$bin/"
ln -s "$bin/ASHLINE" "$stage/ASHLINE shortcut"
run_checked smoke timeout 90 "$stage/ASHLINE shortcut" --headless -- --smoke
grep -q 'ASHLINE_SMOKE_OK' out/smoke.log
grep -q 'ASHLINE_RETRY_OK' out/smoke.log
grep -q 'ASHLINE_PROFILES_OK' out/smoke.log
grep -q 'ASHLINE_PRACTICE_OK' out/smoke.log
run_checked rehearsal timeout 150 "$bin/ASHLINE" --headless -- --rehearse --animated
grep -q 'ASHLINE_REHEARSAL_OK' out/rehearsal.log
run_checked upgrade python3 tools/verify_upgrade.py "$bin/ASHLINE"
grep -q 'ASHLINE_UPGRADE_OK' out/upgrade.log
archive=ASHLINE-linux-x86_64.tar.gz
tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -C "$stage" -cf - ASHLINE | gzip -n -9 > "dist/$archive.tmp"
mv "dist/$archive.tmp" "dist/$archive"
(cd dist && sha256sum "$archive" | tee "$archive.sha256")
