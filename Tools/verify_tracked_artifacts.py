#!/usr/bin/env python3
"""Reject host binaries, private packages and signing files from source validation."""
from pathlib import Path
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
APPROVED_STATIC_ARCHIVES = {
    f"Vendor/FFmpeg/lib/lib{name}.a"
    for name in ("avcodec", "avformat", "avutil", "swscale")
}
PRIVATE_SUFFIXES = {
    ".app", ".appex", ".deb", ".dylib", ".ipa", ".key", ".mobileprovision",
    ".p12", ".pem", ".pfx", ".xcarchive", ".xcent", ".zip",
}
MACHO_MAGICS = {
    bytes.fromhex(value)
    for value in ("feedface", "cefaedfe", "feedfacf", "cffaedfe", "cafebabe",
                  "bebafeca", "cafebabf", "bfbafeca")
}


def main() -> int:
    tracked = subprocess.check_output(["git", "ls-files", "--cached", "-z"], cwd=ROOT)
    failures = []
    for raw in tracked.split(b"\0"):
        if not raw:
            continue
        relative = Path(raw.decode("utf-8", errors="surrogateescape"))
        path = ROOT / relative
        if any(Path(part).suffix.lower() in PRIVATE_SUFFIXES for part in relative.parts):
            failures.append(relative)
        elif relative.as_posix() not in APPROVED_STATIC_ARCHIVES and not path.is_symlink() and path.is_file():
            with path.open("rb") as source:
                if source.read(4) in MACHO_MAGICS or relative.suffix.lower() == ".a":
                    failures.append(relative)
    if failures:
        for path in failures:
            print(f"Private or unapproved build material in source tree: {path.as_posix()!r}", file=sys.stderr)
        return 1
    print("Tracked artifact policy passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
