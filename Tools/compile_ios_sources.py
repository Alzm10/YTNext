#!/usr/bin/env python3
"""Compile and link iOS sources with Xcode in a temporary directory."""

import argparse
import concurrent.futures
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
XCODE_BUILD = "17F42"
SDK_BUILD = "23F73"
# The pinned baseline omits these direct dependencies from its Makefile.
BASELINE_FRAMEWORKS = ["CoreGraphics", "CoreVideo", "ImageIO"]


def xcrun(*args: str) -> str:
    return subprocess.check_output(["xcrun", "--sdk", "iphoneos", *args], text=True).strip()


def make_value(makefile: str, variable: str, operator: str = "=") -> list[str]:
    return [
        value
        for match in re.finditer(rf"^{variable}[ \t]*{re.escape(operator)}[ \t]*(.+)$", makefile, re.M)
        for value in shlex.split(match[1])
    ]


def run_link(command: list[str], output: Path) -> None:
    print(f"Linking {output.name}", flush=True)
    try:
        subprocess.run(command, cwd=ROOT, check=True)
        subprocess.run(["xcrun", "lipo", str(output), "-verify_arch", "arm64"], check=True)
        subprocess.run(["xcrun", "vtool", "-show-build", str(output)], check=True)
        subprocess.run(["xcrun", "otool", "-L", str(output)], check=True)
    except subprocess.CalledProcessError as exc:
        print(f"Failed command: {shlex.join(exc.cmd)}", file=sys.stderr)
        raise


def link_sources(makefile: str, common: list[str], objects: list[Path]) -> None:
    clangxx = xcrun("--find", "clang++")
    frameworks = list(dict.fromkeys([*make_value(makefile, "YTKACE_FRAMEWORKS"), *BASELINE_FRAMEWORKS]))
    libraries = make_value(makefile, "YTKACE_LIBRARIES")
    flags = [
        value.replace("$(THEOS_PROJECT_DIR)", str(ROOT))
        for operator in ("=", "+=")
        for value in make_value(makefile, "YTKACE_LDFLAGS", operator)
    ]
    archives = [Path(flag) for flag in flags if flag.endswith(".a")]
    if not frameworks or not libraries or not archives:
        raise ValueError("Expected Makefile framework, system library and static archive inputs")
    for archive in archives:
        print(f"Checking arm64 archive {archive.relative_to(ROOT)}", flush=True)
        subprocess.run(["xcrun", "lipo", str(archive), "-verify_arch", "arm64"], check=True)

    arguments = [clangxx, *common[1:5], "-Wl,-fatal_warnings"]
    dylib = objects[0].parent / "YTKACE.dylib"
    run_link([
        *arguments, "-dynamiclib", "-o", str(dylib), *map(str, objects[:-1]),
        *(f"-l{library}" for library in libraries),
        *(argument for framework in frameworks for argument in ("-framework", framework)),
        *flags,
    ], dylib)
    extension = dylib.parent / "OpenInYTKACE"
    run_link([
        *arguments, "-o", str(extension), str(objects[-1]),
        "-e", "_NSExtensionMain", "-framework", "Foundation",
    ], extension)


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
    xcode_version = subprocess.check_output(["xcodebuild", "-version"], text=True).strip()
    sdk_build = xcrun("--show-sdk-build-version")
    print(xcode_version, flush=True)
    print(f"iPhoneOS SDK {xcrun('--show-sdk-version')} ({sdk_build}) at {sdk}", flush=True)
    if f"Build version {XCODE_BUILD}" not in xcode_version.splitlines() or sdk_build != SDK_BUILD:
        parser.error(f"select Xcode build {XCODE_BUILD} with iPhoneOS SDK build {SDK_BUILD}")
    revision = os.environ.get("YTNEXT_SOURCE_REVISION", "unrecorded")
    if revision != "unrecorded" and not re.fullmatch(r"[a-f0-9]{40}", revision):
        parser.error("YTNEXT_SOURCE_REVISION must be a full lowercase Git commit SHA")
    print(subprocess.check_output([clang, "--version"], text=True).splitlines()[0], flush=True)
    common = [
        clang, "-target", f"arm64-apple-ios{minimum}", "-isysroot", sdk,
        "-fobjc-arc", "-fblocks", "-Wall", "-Wextra", "-Werror=return-type", "-Werror=format",
        "-Wno-module-import-in-extern-c", "-DYTKACE_COMBINED_SABR=1",
        f'-DYTKACE_VERSION_STRING="{version}"',
        f'-DYTNEXT_SOURCE_REVISION="{revision}"',
        f"-I{ROOT / 'Vendor/FFmpeg/include'}", f"-I{ROOT / 'Vendor/DuoKit'}",
    ]
    with tempfile.TemporaryDirectory(prefix="ytnext-ios-sources-") as temp:
        objects = [Path(temp) / f"{index}.o" for index in range(len(sources))]
        def compile_file(entry: tuple[int, str]) -> tuple[str, subprocess.CompletedProcess]:
            index, source = entry
            flags = ["-std=c++17"] if source.endswith(".mm") else []
            if source.endswith(".c"):
                flags = ["-std=c11"]
            if source.startswith("SafariExtension/"):
                flags.append("-fapplication-extension")
            action = ["--analyze", "-Xanalyzer", "-analyzer-output=text"] if args.analyze else ["-c"]
            command = [*common, *flags, *action, source, "-o", str(objects[index])]
            return source, subprocess.run(command, cwd=ROOT, text=True, capture_output=True)

        failed = 0
        with concurrent.futures.ThreadPoolExecutor(max_workers=min(4, os.cpu_count() or 1)) as pool:
            for source, result in pool.map(compile_file, enumerate(sources)):
                if result.returncode or result.stderr:
                    print(f"{source}:\n{result.stderr}", file=sys.stderr, end="")
                if result.returncode:
                    print(f"Failed command: {shlex.join(result.args)}", file=sys.stderr)
                failed += result.returncode != 0
        action = "analyzed" if args.analyze else "compiled"
        print(f"iOS translation units {action}: {len(sources) - failed}/{len(sources)}", flush=True)
        if failed:
            return 1
        if not args.analyze:
            link_sources(makefile, common, objects)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
