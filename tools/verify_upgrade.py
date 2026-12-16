"""Check four real v0.1.0 saves through two *separate* instances of a release."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parent / "fixtures" / "v0.1.0"
DIGESTS = {
    "reserves": "b0aef9a09799ec7eba9380b3eee4bf7260ca100b3310d01a60e9653866ee3f36",
    "promoted": "fd659572dc66f804dc56916e9d942251074204e9d925d6b73f942f5118a37f8b",
    "deployed": "5424b5bc401e8da1629b907b544e1ba818014079acb89907ff327b680e144cf0",
    "cleared": "223936990dce6aff3955e39064e6d5c4f432074716998bfdf650ff06b8a486e5",
}


def read(path):
    envelope = json.loads(path.read_bytes())
    if hashlib.sha256(envelope["body"].encode()).hexdigest() != envelope["sha256"]:
        raise ValueError("Save checksum failed")
    return json.loads(envelope["body"])


def preserves(old, new, key="root"):
    """Allow additive fields while preserving all old values and list order."""
    if type(old) is not type(new):
        raise ValueError(f"Type changed at {key}")
    if isinstance(old, dict):
        for name, value in old.items():
            preserves(value, new[name], f"{key}.{name}")
    elif isinstance(old, list):
        for index, (a, b) in enumerate(zip(old, new, strict=True)):
            preserves(a, b, f"{key}[{index}]")
    elif old != new:
        raise ValueError(f"Value changed at {key}")


def run(launcher, root, label, expected):
    source = ROOT / f"{label}.json"
    if hashlib.sha256(source.read_bytes()).hexdigest() != expected:
        raise ValueError(f"Fixture provenance mismatch: {label}")
    home = root / "data"
    profile = home / "ashline-tactics"
    profile.mkdir(parents=True)
    env = dict(os.environ, XDG_DATA_HOME=str(home), XDG_CACHE_HOME=str(root / "cache"),
               XDG_CONFIG_HOME=str(root / "config"))
    # Same archive and UI as the player. The QA basename is reserved and
    # never overlaps campaign.json, even if someone passes the flag manually.
    save = profile / "qa-v010.json"
    backup = profile / "qa-v010.bak"
    shutil.copyfile(source, save)
    old = read(source)
    for cycle in ("upgrade", "restart"):
        previous = save.read_bytes()
        inode = save.stat().st_ino
        process = subprocess.run([launcher, "--headless", "--", "--verify-preview"],
                                 env=env, capture_output=True, text=True, timeout=45)
        result = process.stdout + process.stderr
        if process.returncode or "ASHLINE_RESAVE_OK" not in result or "ERROR:" in result:
            raise RuntimeError(f"{label} {cycle} failed\n{result}")
        if save.stat().st_ino == inode or backup.read_bytes() != previous:
            raise ValueError(f"{label} {cycle} did not rotate the save correctly")
        state = read(save)
        preserves(old, state)
        c = state["campaign"]
        print(label, cycle, "mission", c["stage"] + 1, "squad", c["squad"], "ranks",
              [len(c["roster"][i]["perks"]) for i in c["squad"]], "cleared", c["completed"])
        old = state
    before_copy = save.read_bytes()
    before_backup = backup.read_bytes()
    process = subprocess.run([launcher, "--headless", "--", "--verify-preview", "--copy-preview"],
                             env=env, capture_output=True, text=True, timeout=45)
    result = process.stdout + process.stderr
    if process.returncode or "ASHLINE_PREVIEW_COPY_OK" not in result or "ERROR:" in result:
        raise RuntimeError(f"{label} duplication failed\n{result}")
    if save.read_bytes() != before_copy or backup.read_bytes() != before_backup:
        raise ValueError(f"{label} duplication modified the original slot")
    if read(profile / "qa-v010-2.json") != old:
        raise ValueError(f"{label} copied slot differs from its source")
    print(label, "duplicated slot 01 to slot 02 without modifying the original")


if __name__ == "__main__":
    launcher = Path(sys.argv[1]).resolve(strict=True)
    for label, expected in DIGESTS.items():
        with tempfile.TemporaryDirectory(prefix="ashline-resume-") as folder:
            run(launcher, Path(folder).resolve(), label, expected)
    print("ASHLINE_UPGRADE_OK 4 saves 12 processes")
