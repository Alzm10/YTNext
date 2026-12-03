#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/Scripts/ffmpeg-common-options.sh"
version=8.1.4
pin=8155bdaf6640bfcec206d543a152832d1737a225eb64edf7d9e4f912f0f04bac
workspace="$(mktemp -d)"
trap 'rm -rf "$workspace"' EXIT
archive="$workspace/ffmpeg.tar.xz"
if [[ -n "${FFMPEG_SOURCE_ARCHIVE:-}" ]]; then
    cp "$FFMPEG_SOURCE_ARCHIVE" "$archive"
else
    curl --fail --silent --show-error --location --proto '=https' --retry 2 --max-time 180 \
        "https://ffmpeg.org/releases/ffmpeg-$version.tar.xz" -o "$archive"
fi
[[ "$(shasum -a 256 "$archive" | cut -d' ' -f1)" == "$pin" ]] || {
    echo "FFmpeg candidate source digest mismatch." >&2
    exit 1
}
tar -xf "$archive" -C "$workspace"
cd "$workspace/ffmpeg-$version"
./configure "${ffmpeg_common_options[@]}" --disable-x86asm --disable-videotoolbox \
    --disable-audiotoolbox --disable-securetransport > "$workspace/configure.log" || {
    cat "$workspace/configure.log" >&2
    tail -100 ffbuild/config.log >&2
    exit 1
}
make -j"${JOBS:-4}" > "$workspace/make.log" 2>&1 || {
    tail -100 "$workspace/make.log" >&2
    exit 1
}

"${CC:-cc}" -std=c11 -Wall -Wextra -Werror -I. "$ROOT/Tests/test_ffmpeg_candidate.c" \
    libavformat/libavformat.a libavcodec/libavcodec.a libswscale/libswscale.a \
    libavutil/libavutil.a -lm -pthread -o "$workspace/check-media"

cd "$workspace"
# All media and captions are synthesized here. The system CLI only creates the fixtures.
ffmpeg -hide_banner -loglevel error -f lavfi -i testsrc2=size=64x48:rate=5 \
    -f lavfi -i sine=frequency=440:sample_rate=44100 -t 1 \
    -c:v libx264 -threads 1 -c:a aac -movflags +faststart input.mp4
printf '1\n00:00:00,000 --> 00:00:00,800\nYTNext owned fixture\n' > subtitles.srt
ffmpeg -hide_banner -loglevel error -i input.mp4 -i subtitles.srt \
    -map 0:v -map 0:a -map 1:s -c:v copy -c:a copy -c:s srt input.mkv
ffmpeg -hide_banner -loglevel error -i input.mp4 -frames:v 1 -c:v mjpeg -threads 1 artwork.jpg
ffmpeg -hide_banner -loglevel error -i input.mp4 -frames:v 1 -c:v libaom-av1 \
    -threads 1 -cpu-used 8 -still-picture 1 still.avif
./check-media
