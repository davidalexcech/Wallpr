import importlib.util
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load(name, filename):
    spec = importlib.util.spec_from_file_location(name, ROOT / "scripts" / filename)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


prepare_release = load("prepare_release", "prepare-release.py")
update_cask = load("update_cask", "update-cask.py")


class ReleaseToolsTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "Wallpr-Mac.xcodeproj").mkdir()
        (self.root / "docs/releases").mkdir(parents=True)
        (self.root / "Wallpr-Mac.xcodeproj/project.xcproj").write_text(
            '{"MARKETING_VERSION": "2.9", "CURRENT_PROJECT_VERSION": "17"}'
        )
        (self.root / "CHANGELOG.md").write_text("# Changelog\n\n## Previous\n")
        self.notes = "# Wallpr 2.10\n\n## What’s new\n\n- A useful change.\n\n## Verification\n\nTested.\n"
        self.cask = self.root / "wallpr.rb"
        self.cask.write_text('cask "wallpr" do\n  version "2.9"\n  sha256 "' + 'a' * 64 + '"\nend\n')

    def test_prepare_release_updates_all_metadata(self):
        prepare_release.prepare(self.root, "2.10", self.notes)
        project = (self.root / "Wallpr-Mac.xcodeproj/project.xcproj").read_text()
        self.assertIn('"MARKETING_VERSION": "2.10"', project)
        self.assertIn('"CURRENT_PROJECT_VERSION": "18"', project)
        self.assertEqual((self.root / "docs/releases/v2.10.md").read_text(), self.notes)
        self.assertIn("## [2.10](docs/releases/v2.10.md) — Released\n\n- A useful change.",
                      (self.root / "CHANGELOG.md").read_text())

    def test_invalid_release_does_not_change_project(self):
        before = (self.root / "Wallpr-Mac.xcodeproj/project.xcproj").read_text()
        for version, notes in [("2.8", self.notes), ("2.10;echo", self.notes), ("2.10", "# Incomplete\n")]:
            with self.assertRaises(ValueError):
                prepare_release.prepare(self.root, version, notes)
        self.assertEqual((self.root / "Wallpr-Mac.xcodeproj/project.xcproj").read_text(), before)
        self.assertEqual(list((self.root / "docs/releases").iterdir()), [])

    def test_existing_notes_are_never_overwritten(self):
        path = self.root / "docs/releases/v2.10.md"
        path.write_text("Existing")
        with self.assertRaises(ValueError):
            prepare_release.prepare(self.root, "2.10", self.notes)
        self.assertEqual(path.read_text(), "Existing")

    def test_cask_updates_and_is_idempotent(self):
        update_cask.update(self.cask, "2.10", "b" * 64)
        updated = self.cask.read_text()
        self.assertIn('version "2.10"', updated)
        self.assertIn('sha256 "' + 'b' * 64 + '"', updated)
        update_cask.update(self.cask, "2.10", "b" * 64)
        self.assertEqual(self.cask.read_text(), updated)

    def test_cask_rejects_downgrade_and_changed_checksum(self):
        before = self.cask.read_text()
        for version, digest in [("2.8", "b" * 64), ("2.9", "b" * 64), ("3.0", "invalid")]:
            with self.assertRaises(ValueError):
                update_cask.update(self.cask, version, digest)
        self.assertEqual(self.cask.read_text(), before)


if __name__ == "__main__":
    unittest.main()
