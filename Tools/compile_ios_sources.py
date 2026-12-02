#!/usr/bin/env python3
"""Compile iOS translation units with Xcode without linking, signing or packaging."""

import argparse
import concurrent.futures
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]


def xcrun(*args: str) -> str:
    return subprocess.check_output(["xcrun", "--sdk", "iphoneos", *args], text=True).strip()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--analyze", nargs="+", metavar="SOURCE")
    args = parser.parse_args()
    if sys.platform != "darwin":
        print("This check requires Xcode and the iPhoneOS SDK.", file=sys.stderr)
        return 2
    makefile = (ROOT / "Makefile").read_text()
    source_block = re.search(r"^YTKACE_FILES\s*=\s*\\\n((?:[^\n]+\\\n)*[^\n]+)", makefile, re.M)
    if not source_block:
        raise ValueError("Cannot read YTKACE_FILES from Makefile")
    sources = source_block[1].replace("\\", "").split()
    if not sources or len(sources) != len(set(sources)):
        raise ValueError("Empty or duplicate iOS source list")
    sources.append("SafariExtension/SafariWebExtensionHandler.m")
    if args.analyze:
        if not set(args.analyze).issubset(sources):
            parser.error("--analyze requires source files listed by this build check")
        sources = args.analyze
    version = re.search(r"^Version:\s*(\S+)$", (ROOT / "control").read_text(), re.M)[1]
    minimum = re.search(r"^TARGET\s*=\s*iphone:clang:latest:([\d.]+)$", makefile, re.M)[1]
    sdk = xcrun("--show-sdk-path")
    clang = xcrun("--find", "clang")
    print(subprocess.check_output(["xcodebuild", "-version"], text=True).strip(), flush=True)
    print(f"iPhoneOS SDK {xcrun('--show-sdk-version')} ({xcrun('--show-sdk-build-version')})", flush=True)
    print(subprocess.check_output([clang, "--version"], text=True).splitlines()[0], flush=True)
    common = [
        clang, "-target", f"arm64-apple-ios{minimum}", "-isysroot", sdk,
        "-fobjc-arc", "-fblocks", "-Wall", "-Wextra", "-Werror=return-type",
        "-Wno-module-import-in-extern-c", "-DYTKACE_COMBINED_SABR=1",
        f'-DYTKACE_VERSION_STRING="{version}"',
        f"-I{ROOT / 'Vendor/FFmpeg/include'}", f"-I{ROOT / 'Vendor/DuoKit'}",
    ]
    with tempfile.TemporaryDirectory(prefix="ytnext-ios-sources-") as temp:
        def compile_file(entry: tuple[int, str]) -> tuple[str, subprocess.CompletedProcess]:
            index, source = entry
            flags = ["-std=c++17"] if source.endswith(".mm") else []
            if source.endswith(".c"):
                flags = ["-std=c11"]
            if source.startswith("SafariExtension/"):
                flags.append("-fapplication-extension")
            action = ["--analyze", "-Xanalyzer", "-analyzer-output=text"] if args.analyze else ["-c"]
            command = [*common, *flags, *action, source, "-o", f"{temp}/{index}.o"]
            return source, subprocess.run(command, cwd=ROOT, text=True, capture_output=True)

        failed = 0
        with concurrent.futures.ThreadPoolExecutor(max_workers=min(4, os.cpu_count() or 1)) as pool:
            for source, result in pool.map(compile_file, enumerate(sources)):
                if result.returncode or result.stderr:
                    print(f"{source}:\n{result.stderr}", file=sys.stderr, end="")
                failed += result.returncode != 0
    action = "analyzed" if args.analyze else "compiled"
    print(f"iOS translation units {action}: {len(sources) - failed}/{len(sources)}")
    return int(failed != 0)


if __name__ == "__main__":
    raise SystemExit(main())
