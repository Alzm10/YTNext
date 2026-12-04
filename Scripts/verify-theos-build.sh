#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
THEOS_REVISION=8167f59de02fd32cf45b16bfcb1330dfa5c9974c
: "${DEVELOPER_DIR:=/Applications/Xcode_26.5.app/Contents/Developer}"
export DEVELOPER_DIR
if [[ "$(uname -s)" != Darwin || ! -d "$DEVELOPER_DIR" ]]; then
    echo "Install Xcode 26.5 and set DEVELOPER_DIR to its Contents/Developer directory." >&2
    exit 2
fi

xcode_version="$(xcodebuild -version)"
printf '%s\n' "$xcode_version"
if [[ "$xcode_version" != $'Xcode 26.5\nBuild version 17F42' ]]; then
    echo "Select Xcode 26.5 build 17F42 through DEVELOPER_DIR." >&2
    exit 2
fi
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
sdk_build="$(xcrun --sdk iphoneos --show-sdk-build-version)"
if [[ "$sdk_build" != 23F73 ]]; then
    echo "Expected iPhoneOS SDK build 23F73, found $sdk_build at $sdk." >&2
    exit 2
fi
echo "macOS host $(uname -m), iPhoneOS SDK $sdk_build at $sdk"
xcrun --sdk iphoneos clang --version

workspace="$(mktemp -d)"
trap 'rm -rf "$workspace"' EXIT
toolchain="$workspace/theos"
git init --quiet "$toolchain"
git -C "$toolchain" remote add origin https://github.com/theos/theos.git
git -C "$toolchain" fetch --depth 1 origin "$THEOS_REVISION"
git -C "$toolchain" checkout --quiet --detach FETCH_HEAD
git -C "$toolchain" submodule update --init --recursive --checkout --depth 1
git -C "$toolchain" rev-parse HEAD
git -C "$toolchain" submodule status --recursive

if [[ $# -gt 1 ]]; then
    echo "usage: verify-theos-build.sh [isolated-source-directory]" >&2
    exit 2
fi
if [[ $# -eq 1 ]]; then
    source="$(cd "$1" && pwd)"
else
    source="$workspace/source"
    mkdir "$source"
    git -C "$ROOT" archive HEAD | tar -xf - -C "$source"
fi
if ! make -C "$source" -j4 all THEOS="$toolchain" TARGET=iphone:clang:26.5:15.0 \
    THEOS_PLATFORM_SDK_ROOT="$DEVELOPER_DIR" SYSROOT="$sdk" ISYSROOT="$sdk" \
    TARGET_CODESIGN= YTNEXT_SOURCE_REVISION="$(git -C "$ROOT" rev-parse HEAD)" messages=yes; then
    echo "Theos make all failed. Inspect compiler and linker commands above." >&2
    exit 1
fi
output="$source/dist/YTKACE.dylib"
test -f "$output"
xcrun lipo "$output" -verify_arch arm64
xcrun vtool -show-build "$output"
xcrun otool -L "$output"
