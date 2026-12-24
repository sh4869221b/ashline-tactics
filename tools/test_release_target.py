import tempfile
import unittest
from pathlib import Path

from release_target import validate


class ReleaseTargetTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "game").mkdir()
        (self.root / "docs/releases").mkdir(parents=True)

    def prepare(self, version):
        (self.root / "game/project.godot").write_text(f'config/version="{version}"\n')
        (self.root / "docs/releases" / f"v{version}.md").write_text("notes")

    def test_current_and_next_version(self):
        for version in ("0.2.0", "0.3.0"):
            with self.subTest(version=version):
                self.prepare(version)
                self.assertEqual(validate(self.root, f"[publish-{version}] release"), version)

    def test_mismatch_and_non_publish_commit(self):
        self.prepare("0.3.0")
        for message in ("[publish-0.2.0] release", "chore: update", "[ship-qualified-0.2.0]", "[publish-0.3.0]extra", "[publish-00.3.0]", "[publish-0.3.0/../]"):
            with self.subTest(message=message), self.assertRaises(ValueError):
                validate(self.root, message)

    def test_missing_notes_and_ambiguous_version(self):
        self.prepare("0.3.0")
        (self.root / "docs/releases/v0.3.0.md").unlink()
        with self.assertRaises(ValueError):
            validate(self.root, "[publish-0.3.0]")
        self.prepare("0.3.0")
        with (self.root / "game/project.godot").open("a") as project:
            project.write('config/version="0.3.0"\n')
        with self.assertRaises(ValueError):
            validate(self.root, "[publish-0.3.0]")


if __name__ == "__main__":
    unittest.main()
