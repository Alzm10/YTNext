#!/usr/bin/env bash
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/Scripts/ffmpeg-release.sh"

if [[ $# -ne 2 ]]; then
    echo "usage: prepare-ffmpeg-relink-sources.sh /path/to/ffmpeg-8.1.4.tar.xz new-output.tar.gz" >&2
    exit 2
fi
archive="$1"
output="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
[[ "$output" == *.tar.gz && ! -e "$output" ]] || {
    echo "Use a new .tar.gz path in an existing directory." >&2
    exit 2
}
ffmpeg_check_archive "$archive" "$ffmpeg_candidate_sha256"

work="$(mktemp -d "$(dirname "$output")/.ytnext-relink.XXXXXX")"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/relink/yt-next-source"
revision="$(git -C "$ROOT" rev-parse HEAD)"
git -C "$ROOT" archive "$revision" -- \
    LICENSE THIRD_PARTY_NOTICES.md Makefile control Tweak Vendor/DuoKit Tools \
    Scripts/build-ffmpeg.sh Scripts/ffmpeg-common-options.sh Scripts/ffmpeg-release.sh \
    SafariExtension/SafariWebExtensionHandler.m \
    | tar -xf - -C "$work/relink/yt-next-source"
cp "$archive" "$work/relink/ffmpeg-$ffmpeg_candidate_version.tar.xz"
cat > "$work/relink/BUILD.txt" <<INSTRUCTIONS
YTNext FFmpeg candidate relink sources
YTNext source revision: $revision
Upstream FFmpeg version: $ffmpeg_candidate_version
Upstream source archive SHA-256: $ffmpeg_candidate_sha256
FFmpeg source changes: none
Toolchain: Xcode 26.5 (17F42), iPhoneOS SDK 23F73, arm64, iOS 15 minimum

To build and link the candidate from these sources on macOS:

    cd yt-next-source
    export DEVELOPER_DIR=/Applications/Xcode_26.5.app/Contents/Developer
    mkdir -p .build/ffmpeg
    cp ../ffmpeg-$ffmpeg_candidate_version.tar.xz .build/ffmpeg/
    sdk="\$(xcrun --sdk iphoneos --show-sdk-path)"
    SDK="\$sdk" FFMPEG_VERSION=$ffmpeg_candidate_version FFMPEG_SHA256=$ffmpeg_candidate_sha256 \\
      bash Scripts/build-ffmpeg.sh
    python3 Tools/compile_ios_sources.py

This provides source for rebuilding the four static libraries and compiling and
relinking the YTNext module. For an app distribution, pair it with the exact
release source revision and all additional authorized application source or
object materials, signing workflow and notices needed for the applicable
relinking rights. A prepared archive is not distribution approval.
INSTRUCTIONS
tar -czf "$work/output.tar.gz" -C "$work" relink
ln "$work/output.tar.gz" "$output"
printf 'Created candidate FFmpeg relink source archive: %s\n' "$output"
