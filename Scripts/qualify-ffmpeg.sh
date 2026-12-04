#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/Scripts/ffmpeg-release.sh"
VERSION="$ffmpeg_candidate_version"
SHA256="$ffmpeg_candidate_sha256"
: "${DEVELOPER_DIR:=/Applications/Xcode_26.5.app/Contents/Developer}"
export DEVELOPER_DIR

if [[ "$(uname -s)" != Darwin || ! -d "$DEVELOPER_DIR" ]]; then
    echo "Install Xcode 26.5 and select its developer directory with DEVELOPER_DIR." >&2
    exit 2
fi
if [[ "$(xcodebuild -version)" != $'Xcode 26.5\nBuild version 17F42' ]] ||
   [[ "$(xcrun --sdk iphoneos --show-sdk-build-version)" != 23F73 ]]; then
    echo "FFmpeg qualification requires Xcode 17F42 and iPhoneOS SDK 23F73." >&2
    exit 2
fi

workspace="$(mktemp -d)"
trap 'rm -rf "$workspace"' EXIT
source="$workspace/source"
mkdir -p "$source"
git -C "$ROOT" archive HEAD | tar -xf - -C "$source"
path="$workspace/ffmpeg-$VERSION.tar.xz"
if [[ -n "${FFMPEG_SOURCE_ARCHIVE:-}" ]]; then
    cp "$FFMPEG_SOURCE_ARCHIVE" "$path"
else
    curl --fail --silent --show-error --location --proto '=https' --retry 2 --max-time 180 \
        "https://ffmpeg.org/releases/ffmpeg-$VERSION.tar.xz" -o "$path"
fi

bash "$ROOT/Scripts/prepare-ffmpeg-relink-sources.sh" "$path" "$workspace/relink.tar.gz"
tar -xzf "$workspace/relink.tar.gz" -C "$workspace"
relink_source="$workspace/relink/yt-next-source"
mkdir -p "$relink_source/.build/ffmpeg"
cp "$workspace/relink/ffmpeg-$VERSION.tar.xz" "$relink_source/.build/ffmpeg/"

python3 "$source/Tools/ffmpeg_build_scope.py" > "$workspace/current.json"
THEOS="$workspace/empty-toolchain" SDK="$(xcrun --sdk iphoneos --show-sdk-path)" JOBS=4 \
    FFMPEG_VERSION="$VERSION" FFMPEG_SHA256="$SHA256" FFMPEG_MIN_IOS=15.0 \
    bash "$relink_source/Scripts/build-ffmpeg.sh"
python3 "$relink_source/Tools/ffmpeg_build_scope.py" > "$workspace/candidate.json"
python3 - "$relink_source" "$VERSION" "$workspace/current.json" "$workspace/candidate.json" <<'PY'
import json
from pathlib import Path
import re
import sys

source, version, current, candidate = sys.argv[1:]
version_file = Path(source) / "Vendor/FFmpeg/include/libavutil/ffversion.h"
match = re.search(r'^#define FFMPEG_VERSION "([^"]+)"$', version_file.read_text(), re.MULTILINE)
if not match or match.group(1) != version:
    raise SystemExit(f"Expected built FFmpeg {version} in {version_file}")
current_scope = json.loads(Path(current).read_text())
candidate_scope = json.loads(Path(candidate).read_text())
if current_scope["configure_options"] != candidate_scope["configure_options"]:
    raise SystemExit("FFmpeg candidate changed the configured feature scope")
if current_scope["archive_members"].keys() != candidate_scope["archive_members"].keys():
    raise SystemExit("FFmpeg candidate changed the four linked archives")
print(f"Verified FFmpeg {version} version and matching configure scope.")
for name, members in candidate_scope["archive_members"].items():
    old = set(current_scope["archive_members"][name])
    new = set(members)
    print(f"{name}: {len(new - old)} members added, {len(old - new)} removed")
PY

YTNEXT_SOURCE_REVISION="$(git -C "$ROOT" rev-parse HEAD)" python3 "$relink_source/Tools/compile_ios_sources.py"
rm -rf "$source/Vendor/FFmpeg"
cp -R "$relink_source/Vendor/FFmpeg" "$source/Vendor/"
bash "$source/Scripts/verify-theos-build.sh" "$source"
echo "FFmpeg $VERSION built and linked against the YTNext iOS sources in a temporary checkout."
