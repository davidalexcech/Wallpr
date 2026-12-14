#!/usr/bin/env python3
"""Prepare version metadata and reviewed notes for a public release."""

import argparse
import re
from pathlib import Path

VERSION = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)(?:\.(0|[1-9]\d*))?$")


def version_parts(value):
    match = VERSION.fullmatch(value)
    if not match:
        raise ValueError("Version must be numeric, for example 2.3 or 2.3.1")
    return tuple(int(part or 0) for part in match.groups())


def prepare(root, version, notes):
    requested = version_parts(version)
    project_path = root / "Wallpr-Mac.xcodeproj/project.xcproj"
    changelog_path = root / "CHANGELOG.md"
    notes_path = root / f"docs/releases/v{version}.md"
    if notes_path.exists():
        raise ValueError(f"Release notes already exist: {notes_path}")
    project = project_path.read_text()
    changelog = changelog_path.read_text()
    current = re.search(r'"MARKETING_VERSION": "([^"]+)"', project)
    build = re.search(r'"CURRENT_PROJECT_VERSION": "(\d+)"', project)
    if not current or not build or len(re.findall(r'"MARKETING_VERSION":', project)) != 1 or len(re.findall(r'"CURRENT_PROJECT_VERSION":', project)) != 1:
        raise ValueError("Could not uniquely identify project version and build")
    if requested <= version_parts(current.group(1)):
        raise ValueError("The new version must be newer than the project version")
    if not notes.startswith(f"# Wallpr {version}\n"):
        raise ValueError(f"Notes must begin with '# Wallpr {version}'")
    section = re.search(r"(?ms)^## What[’']s new\s*\n(.*?)(?=^## |\Z)", notes)
    bullets = re.findall(r"(?m)^- .+", section.group(1)) if section else []
    if not bullets:
        raise ValueError("Notes need a What’s new section with at least one bullet")
    if not changelog.startswith("# Changelog\n"):
        raise ValueError("Unexpected changelog format")
    project = project.replace(current.group(0), f'"MARKETING_VERSION": "{version}"', 1)
    project = project.replace(build.group(0), f'"CURRENT_PROJECT_VERSION": "{int(build.group(1)) + 1}"', 1)
    entry = f"\n## [{version}](docs/releases/v{version}.md) — Released\n\n" + "\n".join(bullets) + "\n"
    changelog = changelog.replace("# Changelog\n", "# Changelog\n" + entry, 1)
    notes_path.write_text(notes.rstrip() + "\n")
    project_path.write_text(project)
    changelog_path.write_text(changelog)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version", help="New version, e.g. 2.3")
    parser.add_argument("notes", type=Path, help="Markdown file containing reviewed release notes")
    args = parser.parse_args()
    try:
        prepare(Path(__file__).resolve().parent.parent, args.version, args.notes.read_text())
    except (OSError, ValueError) as error:
        parser.exit(1, f"Error: {error}\n")
    print(f"Prepared Wallpr {args.version}; review and commit the changes before tagging.")


if __name__ == "__main__":
    main()
