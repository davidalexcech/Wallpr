#!/usr/bin/env python3
"""Update the cask only after its published archive has been verified."""

import argparse
import re
from pathlib import Path


def parts(version):
    if not re.fullmatch(r"(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)(?:\.(?:0|[1-9]\d*))?", version):
        raise ValueError("Invalid release version")
    return tuple(map(int, (version.split(".") + ["0"])[:3]))


def update(path, version, digest):
    if not re.fullmatch(r"[a-f0-9]{64}", digest):
        raise ValueError("Invalid SHA-256 digest")
    text = path.read_text()
    versions = re.findall(r'^  version "([^"]+)"$', text, re.M)
    digests = re.findall(r'^  sha256 "([a-f0-9]{64})"$', text, re.M)
    if len(versions) != 1 or len(digests) != 1:
        raise ValueError("Could not uniquely identify cask version and checksum")
    if parts(version) < parts(versions[0]):
        raise ValueError("Refusing to downgrade the cask")
    if parts(version) == parts(versions[0]) and (version != versions[0] or digest != digests[0]):
        raise ValueError("The current version already has a different identity or checksum")
    text = text.replace(f'  version "{versions[0]}"', f'  version "{version}"', 1)
    text = text.replace(f'  sha256 "{digests[0]}"', f'  sha256 "{digest}"', 1)
    path.write_text(text)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version")
    parser.add_argument("sha256")
    args = parser.parse_args()
    try:
        update(Path(__file__).resolve().parent.parent / "Casks/wallpr.rb", args.version, args.sha256)
    except (OSError, ValueError) as error:
        parser.exit(1, f"Error: {error}\n")


if __name__ == "__main__":
    main()
