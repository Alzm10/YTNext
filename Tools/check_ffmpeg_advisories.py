#!/usr/bin/env python3
"""Report NVD advisories matching the vendored FFmpeg version's CPE."""

import json
from pathlib import Path
import re
import sys
from urllib.parse import urlencode
from urllib.request import urlopen


ROOT = Path(__file__).resolve().parents[1]


def main() -> int:
    header = ROOT / "Vendor" / "FFmpeg" / "include" / "libavutil" / "ffversion.h"
    match = re.search(r'^#define FFMPEG_VERSION "(\d+\.\d+(?:\.\d+)?)"$', header.read_text(), re.M)
    if not match:
        print("Could not identify the vendored FFmpeg version", file=sys.stderr)
        return 1
    version = match[1]
    query = urlencode({"cpeName": f"cpe:2.3:a:ffmpeg:ffmpeg:{version}:*:*:*:*:*:*:*",
                       "isVulnerable": ""})
    url = f"https://services.nvd.nist.gov/rest/json/cves/2.0?{query}"
    try:
        with urlopen(url, timeout=25) as response:
            result = json.load(response)
        count = result["totalResults"]
        identifiers = sorted(item["cve"]["id"] for item in result["vulnerabilities"])
        if count != len(identifiers):
            raise ValueError(f"received {len(identifiers)} of {count} entries")
    except (OSError, ValueError, KeyError) as error:
        print(f"FFmpeg advisory report unavailable: {error}", file=sys.stderr)
        return 1
    print(f"FFmpeg {version}: {count} NVD CPE matches to review against the linked configuration")
    print("\n".join(identifiers))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
