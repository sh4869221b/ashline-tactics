"""Fetch only verified Godot Linux x86_64 tools from the official GitHub release."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

VERSION = "4.7.2"
BASE = f"https://github.com/godotengine/godot/releases/download/{VERSION}-stable/"
TOOLS = Path(__file__).resolve().parents[1] / ".tools"
TEMPLATE = TOOLS / f"data/godot/export_templates/{VERSION}.stable"
ARCHIVES = [
    ("linux.x86_64.zip",
     "cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4",
     f"Godot_v{VERSION}-stable_linux.x86_64", TOOLS / "godot",
     "8d106cbe6144c2dc7e881d61d2429c1a8a76e6b22ef48bd5e48dcf934953f71e"),
    ("export_templates.tpz",
     "f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011",
     "templates/linux_release.x86_64", TEMPLATE / "linux_release.x86_64",
     "d9f79ab89b5ae369aeed11c6052d402e8218cd503bf85b4a235f9c30c46a7c63"),
]


def verified(path, digest):
    if not path.is_file():
        return False
    h = hashlib.sha256()
    with path.open("rb") as f:
        for buf in iter(lambda: f.read(1024 * 1024), b""):
            h.update(buf)
    return h.hexdigest() == digest


def ensure(suffix, checksum, member, target, file_checksum):
    if verified(target, file_checksum):
        print("Verified", target.name)
        return
    if os.environ.get("ASHLINE_OFFLINE") == "1":
        raise SystemExit(f"Missing or unverified tool in offline mode: {target}")
    target.parent.mkdir(parents=True, exist_ok=True)
    name = f"Godot_v{VERSION}-stable_{suffix}"
    with tempfile.TemporaryDirectory(dir=TOOLS) as tmp:
        archive = Path(tmp) / name
        print("Downloading", BASE + name, flush=True)
        subprocess.run(["curl", "--proto", "=https", "--retry", "3", "--fail",
                        "--show-error", "--silent", "--location", BASE + name,
                        "-o", str(archive)], check=True)
        if not verified(archive, checksum):
            raise SystemExit(f"Wrong SHA-256 for {name}")
        binary = Path(tmp) / "binary"
        with zipfile.ZipFile(archive) as z, z.open(member) as f, binary.open("wb") as out:
            shutil.copyfileobj(f, out)
        if not verified(binary, file_checksum):
            raise SystemExit(f"Wrong SHA-256 for {member}")
        binary.chmod(0o755)
        binary.replace(target)
        print("Installed", target.name)


if __name__ == "__main__":
    for args in ARCHIVES:
        ensure(*args)
    (TEMPLATE / "version.txt").write_text(f"{VERSION}.stable\n")
