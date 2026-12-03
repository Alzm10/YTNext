#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/Scripts/ffmpeg-common-options.sh"
source "$ROOT/Scripts/ffmpeg-release.sh"
THEOS="${THEOS:-$HOME/theos}"
SDK="${SDK:-$THEOS/sdks/iPhoneOS16.5.sdk}"
if [[ ! -d "$SDK" ]]; then
    SDK="$(xcrun -sdk iphoneos --show-sdk-path)"
fi
TOOLCHAIN="$THEOS/toolchain/linux/iphone/bin"
if [[ ! -x "$TOOLCHAIN/clang" ]] || ! "$TOOLCHAIN/clang" --version >/dev/null 2>&1; then
    TOOLCHAIN="$(dirname "$(xcrun -sdk iphoneos -f clang)")"
fi
VERSION="${FFMPEG_VERSION:-$ffmpeg_baseline_version}"
if [[ ! "$VERSION" =~ ^[0-9]+[.][0-9]+[.][0-9]+$ ]]; then
    echo "Expected an FFmpeg release version such as 8.1.4." >&2
    exit 2
fi
if [[ "$VERSION" == "$ffmpeg_baseline_version" ]]; then
    pin="$ffmpeg_baseline_sha256"
else
    pin="${FFMPEG_SHA256:?Set FFMPEG_SHA256 for an alternate FFmpeg version}"
fi
if [[ ! "$pin" =~ ^[[:xdigit:]]{64}$ ]]; then
    echo "Expected a 64-character FFmpeg SHA-256 digest" >&2
    exit 2
fi
MINOS="${FFMPEG_MIN_IOS:-15.0}"
BUILD="$ROOT/.build/ffmpeg"
OUTPUT="$ROOT/Vendor/FFmpeg"
JOBS="${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu)}"

mkdir -p "$BUILD" "$OUTPUT/lib"
archive="$BUILD/ffmpeg-$VERSION.tar.xz"
if [[ ! -f "$archive" ]]; then
    curl -L --fail "https://ffmpeg.org/releases/ffmpeg-$VERSION.tar.xz" -o "$archive"
fi
ffmpeg_check_archive "$archive" "$pin"
source_directory="$(mktemp -d "$BUILD/source.XXXXXX")"
trap 'rm -rf "$source_directory"' EXIT
tar -xf "$archive" -C "$source_directory"
SOURCE="$source_directory/ffmpeg-$VERSION"

build_arch() {
    local arch="$1"
    local target="$2"
    local directory="$BUILD/build-$arch"
    local prefix="$BUILD/install-$arch"
    rm -rf "$directory" "$prefix"
    mkdir -p "$directory" "$prefix"
    cd "$directory"
    "$SOURCE/configure" \
        --prefix="$prefix" \
        --target-os=darwin \
        --arch=aarch64 \
        --enable-cross-compile \
        --sysroot="$SDK" \
        --cc="$TOOLCHAIN/clang" \
        --cxx="$TOOLCHAIN/clang++" \
        --ar="$TOOLCHAIN/ar" \
        --ranlib="$TOOLCHAIN/ranlib" \
        --nm="$TOOLCHAIN/nm" \
        --strip="$TOOLCHAIN/strip" \
        --extra-cflags="-target $target -miphoneos-version-min=$MINOS -fPIC -fvisibility=hidden" \
        --extra-cxxflags="-target $target -miphoneos-version-min=$MINOS -fPIC -fvisibility=hidden" \
        --extra-ldflags="-target $target -miphoneos-version-min=$MINOS" \
        "${ffmpeg_common_options[@]}" \
        --enable-encoder=h264_videotoolbox,hevc_videotoolbox \
        --enable-hwaccel=h264_videotoolbox,hevc_videotoolbox,vp9_videotoolbox,av1_videotoolbox \
        --disable-securetransport \
        --enable-videotoolbox \
        --disable-audiotoolbox
    make -j"$JOBS"
    make install
}

build_arch arm64 "arm64-apple-ios$MINOS"

rm -rf "$OUTPUT/include"
cp -R "$BUILD/install-arm64/include" "$OUTPUT/include"
for library in avformat avcodec avutil swscale; do
    cp "$BUILD/install-arm64/lib/lib$library.a" "$OUTPUT/lib/lib$library.a"
done
cp "$SOURCE/COPYING.LGPLv2.1" "$OUTPUT/COPYING.LGPLv2.1"
cp "$SOURCE/COPYING.LGPLv3" "$OUTPUT/COPYING.LGPLv3"
