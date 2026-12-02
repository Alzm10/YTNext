#!/usr/bin/env python3
"""Inspect the vendored FFmpeg archives without printing original build paths."""

import json
from pathlib import Path
import shlex
import subprocess


ROOT = Path(__file__).resolve().parents[1]
ARCHIVES = ROOT / "Vendor" / "FFmpeg" / "lib"


def build_scope() -> dict:
    members = {}
    configs = set()
    for archive in sorted(ARCHIVES.glob("*.a")):
        members[archive.name] = sorted(subprocess.check_output(
            ["ar", "t", str(archive)], text=True).splitlines())
        output = subprocess.check_output(["strings", str(archive)], text=True, errors="replace")
        for line in output.splitlines():
            if line.startswith("--prefix=") and "--target-os=darwin" in line:
                flags = shlex.split(line)
                configs.add(tuple(sorted(flag for flag in flags if flag.startswith(
                    ("--enable-", "--disable-", "--arch=", "--target-os=")))))
    if len(members) != 4 or len(configs) != 1:
        raise ValueError("Expected four linked archives with one common configure fingerprint")
    return {"configure_options": list(configs.pop()), "archive_members": members}


if __name__ == "__main__":
    print(json.dumps(build_scope(), indent=2))
