"""Collect unchanged saves made by the signed-off, publicly released preview.

Optional maintenance command, *not* required by the build. Supply a downloaded
v0.1.0 Linux archive and an empty output directory. Neither game runs against
the player's profile. No engine, save editor, display or network is needed.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time


PREVIEW = "4d93029c2ef9735a97074e52ca70dd27c6ca76e0d3fa93bba0e86af23ffa671d"


def classify(raw: bytes) -> str | None:
    wrapper = json.loads(raw)
    assert hashlib.sha256(wrapper["body"].encode()).hexdigest() == wrapper["sha256"]
    data = json.loads(wrapper["body"])
    c, battle = data["campaign"], data["battle"]
    if not battle and c["squad"] == [4, 1, 2, 3]:
        return "reserves"
    if c["stage"] == 3 and not c["completed"] and all(
            len(c["roster"][i]["perks"]) >= 2 for i in c["squad"]):
        if not battle:
            return "promoted"
        if len(battle["commands"]) == 2 and battle["phase"] == 0:
            return "deployed"
    if c["completed"] and not battle and c["sorties"] == 6:
        return "cleared"
    return None


def collect(root, found, *args):
    home = root / "data"
    env = dict(os.environ, XDG_DATA_HOME=str(home),
               XDG_CONFIG_HOME=str(root / "config"), XDG_CACHE_HOME=str(root / "cache"))
    with subprocess.Popen([root / "ASHLINE/ASHLINE", "--headless", "--", *args], env=env) as proc:
        # v0.1.0's launch tests use the normal save code with an isolated
        # basename. Observe the atomic rename, preserving the exact bytes.
        prefix = home / "ashline-tactics" / f"qa-{proc.pid}"
        watched = [prefix.with_suffix(e) for e in (".json", ".bak")]
        deadline = time.monotonic() + 160
        seen = set()
        while proc.poll() is None:
            if time.monotonic() > deadline:
                proc.kill()
                raise TimeoutError(args)
            for path in watched:
                try:
                    with path.open("rb") as inp:
                        meta = os.fstat(inp.fileno())
                        key = (meta.st_ino, meta.st_mtime_ns)
                        if key in seen:
                            continue
                        seen.add(key)
                        raw = inp.read()
                except FileNotFoundError:
                    continue
                label = classify(raw)
                if label and label not in found:
                    found[label] = raw
                    print(label, len(raw), hashlib.sha256(raw).hexdigest(), flush=True)
            time.sleep(0.0005)
        if proc.returncode:
            raise SystemExit(f"Preview exited with status {proc.returncode}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    if hashlib.sha256(args.archive.read_bytes()).hexdigest() != PREVIEW:
        raise SystemExit("Expected the public ASHLINE v0.1.0 Linux release archive")
    if args.output.exists() and any(args.output.iterdir()):
        raise SystemExit("Output must be empty")
    with tempfile.TemporaryDirectory(prefix="ashline-v010-") as folder:
        root = Path(folder).resolve()
        subprocess.run(["tar", "-xzf", args.archive, "-C", root], check=True)
        found = {}
        for _ in range(3):
            collect(root, found, "--smoke")
            if "reserves" in found:
                break
        collect(root, found, "--rehearse", "--animated")
    missing = {"reserves", "promoted", "deployed", "cleared"} - found.keys()
    if missing:
        raise SystemExit(f"Missed a short-lived save, please rerun the capture: {missing}")
    args.output.mkdir(parents=True, exist_ok=True)
    for label, raw in found.items():
        (args.output / f"{label}.json").write_bytes(raw)


if __name__ == "__main__":
    main()
