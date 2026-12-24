"""Validate an explicit versioned publish request without contacting GitHub."""

import os
from pathlib import Path
import re
import sys

VERSION = r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)"
ROOT = Path(__file__).resolve().parents[1]


def project_version(root: Path) -> str:
    project = (root / "game/project.godot").read_text(encoding="utf-8")
    versions = re.findall(r'^config/version="([^"]+)"$', project, re.MULTILINE)
    if len(versions) != 1 or not re.fullmatch(VERSION, versions[0]):
        raise ValueError("Project must specify exactly one valid release version")
    return versions[0]


def validate(root: Path, message: str) -> str:
    marker = re.match(rf"^\[publish-({VERSION})\](?:\s|$)", message)
    if marker is None:
        raise ValueError("Expected an explicit [publish-X.Y.Z] commit marker")
    version = marker.group(1)
    if project_version(root) != version:
        raise ValueError("Publish marker and project version do not match")
    if not (root / "docs/releases" / f"v{version}.md").is_file():
        raise ValueError("Missing release notes for requested version")
    return version


def main() -> int:
    try:
        if sys.argv[1:] == ["--project-version"]:
            print(project_version(ROOT))
        elif not sys.argv[1:]:
            print(validate(ROOT, os.environ.get("RELEASE_MESSAGE", "")))
        else:
            raise ValueError("Unknown arguments")
    except (ValueError, OSError) as exc:
        print(f"Release target rejected: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
