"""Regenerate the history expectations with the unmodified Gradient Studio archive."""

from dataclasses import asdict
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "Tests" / "Fixtures"


def capture(archive_path: Path) -> dict:
    with TemporaryDirectory() as working_dir, ZipFile(archive_path) as archive:
        source = Path(working_dir)
        for item in archive.namelist():
            if item.startswith("GradientStudio/") and item.endswith(".py"):
                (source / Path(item).name).write_bytes(archive.read(item))
        sys.path.insert(0, working_dir)
        from studio_history import CODECS, load_history

        result = {}
        for path in sorted(FIXTURES.glob("*.json")):
            if path.name == "expected.json":
                continue
            entries, active, locks = load_history(path)
            result[path.stem] = {
                "entries": [asdict(entry) for entry in entries],
                "active": active,
                "locks": sorted(locks),
            }
        result["hasWebP"] = "WebP" in CODECS
        return result


if __name__ == "__main__":
    archive = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "Python.zip"
    print(json.dumps(capture(archive), indent=2, ensure_ascii=False, sort_keys=True))
