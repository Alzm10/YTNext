#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

fixture_dir="$(mktemp -d)"
trap 'rm -rf "$fixture_dir"' EXIT
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
output="$fixture_dir/YTNextFoundationModelsBridge.dylib"
xcrun --sdk iphoneos swiftc -swift-version 5 -O -target arm64-apple-ios26.0 -sdk "$sdk" \
    -emit-library -module-name YTNextFoundationModelsBridge \
    -Xlinker -install_name -Xlinker '@rpath/YTNextFoundationModelsBridge.dylib' \
    Tools/FoundationModels/YTNextFoundationModelsBridge.swift -o "$output"
xcrun lipo "$output" -verify_arch arm64
xcrun nm -gU "$output" > "$fixture_dir/symbols"
xcrun otool -L "$output" > "$fixture_dir/dependencies"
grep -F 'OBJC_CLASS_$_YTNextFoundationModelsBridge' "$fixture_dir/symbols"
grep -F '/FoundationModels.framework/' "$fixture_dir/dependencies"
