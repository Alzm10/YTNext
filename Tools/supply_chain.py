#!/usr/bin/env python3
"""Verify vendored inputs and generate a source SBOM or an artifact checksum manifest."""

import argparse
import hashlib
import json
from pathlib import Path
import sys


ROOT = Path(__file__).resolve().parents[1]
LOCK = ROOT / "docs" / "audit" / "dependencies.json"


def sha256(path: Path) -> str:
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def component_digest(directory: str) -> str:
    digest = hashlib.sha256()
    files = sorted(path for path in (ROOT / directory).rglob("*") if path.is_file())
    if not files:
        raise ValueError(f"{directory}: no component files")
    for path in files:
        digest.update(path.relative_to(ROOT).as_posix().encode())
        digest.update(b"\0")
        digest.update(bytes.fromhex(sha256(path)))
    return digest.hexdigest()


def source_bom() -> dict:
    lock = json.loads(LOCK.read_text())
    notices = (ROOT / "THIRD_PARTY_NOTICES.md").read_text()
    components = []
    for entry in lock["components"]:
        digest = component_digest(entry["path"])
        if digest != entry["tree_sha256"]:
            raise ValueError(f'{entry["name"]}: vendored contents differ from the reviewed lock')
        if entry["notice"] not in notices:
            raise ValueError(f'{entry["name"]}: third-party notice is missing')
        if any(not (ROOT / path).is_file() for path in entry.get("license_files", [])):
            raise ValueError(f'{entry["name"]}: license files are missing')
        component = {
            "type": "library",
            "bom-ref": entry["name"],
            "name": entry["name"],
            "version": entry["version"],
            "properties": [
                {"name": "ytnext:vendored-path", "value": entry["path"]},
                {"name": "ytnext:directory-sha256", "value": digest},
                {"name": "ytnext:license-review", "value": entry["review"]},
            ],
        }
        if entry.get("license"):
            component["licenses"] = [{"license": {"id": entry["license"]}}]
        if entry.get("source"):
            component["externalReferences"] = [{"type": "vcs", "url": entry["source"]}]
        components.append(component)
    return {
        "bomFormat": "CycloneDX",
        "specVersion": "1.6",
        "version": 1,
        "metadata": {"component": {"type": "application", "name": "YTNext"}},
        "components": components,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("verify")
    commands.add_parser("sbom")
    checksum = commands.add_parser("checksums")
    checksum.add_argument("files", type=Path, nargs="+")
    arguments = parser.parse_args()
    try:
        if arguments.command == "checksums":
            names = [path.name for path in arguments.files]
            if len(names) != len(set(names)) or any(
                not name or any(char in name for char in ("\n", "\r", "\\")) for name in names
            ):
                raise ValueError("Artifact filenames must be unique and single-line")
            for path in sorted(arguments.files, key=lambda file: file.name):
                print(f"{sha256(path)}  {path.name}")
        else:
            bom = source_bom()
            if arguments.command == "verify":
                print(f'Verified {len(bom["components"])} vendored component locks and notices')
            else:
                print(json.dumps(bom, indent=2))
    except (OSError, ValueError, KeyError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
