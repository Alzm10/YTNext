#!/usr/bin/env python3
"""Export an authorized, prelinked YouTube 21.47.6 app for SideStore or Apple development."""

import argparse
import datetime
import hashlib
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

from list_macho import is_macho


BUNDLE_ID_PATTERN = r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+"
BETA_FILENAME = "YTNext-1.0-Beta-1-YouTube-21.47.6.ipa"


ROOT = Path(__file__).resolve().parents[1]
LOAD_NAME = "@rpath/YTKACE.dylib"
TARGET_HOST_VERSION = "21.47.6"
TARGET_HOST_MINIMUM_IOS = 17
STOCK_HOST_BUNDLE_ID = "com.google.ios.youtube"
NOTICE_FILES = {
    "YTNext-MIT.txt": "LICENSE",
    "Third-Party-Notices.md": "THIRD_PARTY_NOTICES.md",
    "FFmpeg-LGPL-2.1.txt": "Vendor/FFmpeg/COPYING.LGPLv2.1",
    "FFmpeg-LGPL-3.0.txt": "Vendor/FFmpeg/COPYING.LGPLv3",
}
SAFE_ENTITLEMENTS = {
    "application-identifier", "com.apple.developer.team-identifier",
    "get-task-allow", "keychain-access-groups",
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def run(label, *command, cwd=None):
    result = subprocess.run(command, cwd=cwd, capture_output=True, check=False)
    require(result.returncode == 0, f"{label} failed. Check the authorized Xcode build locally.")
    return result.stdout


def plist_dictionary(data, label):
    try:
        value = plistlib.loads(data)
    except plistlib.InvalidFileException as error:
        raise ValueError(f"{label} is unreadable.") from error
    require(isinstance(value, dict), f"{label} must contain a property-list dictionary.")
    return value


def validate_bundle_id(bundle_id):
    require(re.fullmatch(BUNDLE_ID_PATTERN, bundle_id), "Invalid bundle ID.")
    require(bundle_id.casefold() != STOCK_HOST_BUNDLE_ID,
            "Choose a separate beta bundle ID owned by your development team.")


def inspect_metadata(app, bundle_id, host_build, *, allow_extensions=False):
    require(app.is_dir() and app.suffix == ".app", "Supply a compatible local .app directory.")
    if bundle_id is not None:
        validate_bundle_id(bundle_id)
    require(re.fullmatch(r"[1-9][0-9]*(?:\.[0-9]+){0,2}", host_build),
            "Pass the recorded CFBundleVersion of the authorized YouTube build.")
    files = []
    for path in app.rglob("*"):
        require(not path.is_symlink(), "The local beta accepts only bundles without symlinks.")
        require(path.suffix != ".app", "Nested app bundles are unsupported.")
        if path.suffix == ".appex":
            require(allow_extensions and path.is_dir() and path.parent == app / "PlugIns",
                    "App extensions must be direct child bundles of PlugIns in SideStore mode.")
        require(path.is_dir() or path.is_file(), "The app contains an unsupported file type.")
        if path.is_file():
            files.append(path)

    info = plist_dictionary((app / "Info.plist").read_bytes(), "The host Info.plist")
    expected = {"CFBundlePackageType": "APPL", "CFBundleSupportedPlatforms": ["iPhoneOS"]}
    if bundle_id is not None:
        expected.update(CFBundleIdentifier=bundle_id, CFBundleDisplayName="YTNext")
    for key, value in expected.items():
        require(info.get(key) == value, f"The supplied iPhoneOS app has unexpected {key} metadata.")
    require(info.get("CFBundleShortVersionString") == TARGET_HOST_VERSION,
            f"Supply the authorized YouTube {TARGET_HOST_VERSION} build with its original marketing version.")
    require(info.get("CFBundleVersion") == host_build,
            "The host CFBundleVersion differs from the recorded authorized build.")
    minimum_os = info.get("MinimumOSVersion")
    require(isinstance(minimum_os, str) and re.fullmatch(r"[0-9]{1,2}(?:\.[0-9]{1,2}){0,2}", minimum_os)
            and int(minimum_os.split(".")[0]) >= TARGET_HOST_MINIMUM_IOS,
            f"Expected an iPhoneOS deployment target of {TARGET_HOST_MINIMUM_IOS} or later.")
    require(1 in info.get("UIDeviceFamily", []), "Enable iPhone in the host's targeted device family.")
    executable = bundle_executable(app, info)
    primary_icon = info.get("CFBundleIcons", {}).get("CFBundlePrimaryIcon", {})
    icon_files = primary_icon.get("CFBundleIconFiles", [])
    legacy_icons = any(
        path.parent == app
        and any(path.stem == icon or path.stem.partition("@")[0] == icon for icon in icon_files)
        for path in files if path.suffix == ".png"
    )
    require((primary_icon.get("CFBundleIconName") and (app / "Assets.car").is_file()) or legacy_icons,
            "Include the authorized YTNext app icon in the host target.")
    return executable, files


def bundle_executable(bundle, info):
    name = info.get("CFBundleExecutable")
    require(isinstance(name, str) and re.fullmatch(r"[A-Za-z0-9_.-]+", name) and name not in {".", ".."},
            f"Invalid executable name in {bundle.name}.")
    return bundle / name


def inspect_profile(entitlements, profile, bundle_id, now):
    require(set(entitlements) <= SAFE_ENTITLEMENTS,
            "The host uses capabilities that this SideStore beta path cannot verify.")
    team = entitlements.get("com.apple.developer.team-identifier")
    require(isinstance(team, str) and team in profile.get("TeamIdentifier", []),
            "The code signature and provisioning profile must use the same development team.")
    prefix, _, identifier = entitlements.get("application-identifier", "").partition(".")
    require(identifier == bundle_id and prefix in profile.get("ApplicationIdentifierPrefix", []),
            "The signed application identifier must match the authorized bundle ID.")
    provisioned = profile.get("Entitlements", {})
    allowed_id = provisioned.get("application-identifier")
    require(allowed_id in {f"{prefix}.{bundle_id}", f"{prefix}.*"},
            "The development profile does not cover the app identifier.")
    groups = entitlements.get("keychain-access-groups", [])
    require(isinstance(groups, list) and all(group == f"{prefix}.{bundle_id}" for group in groups),
            "Use the app's default keychain group for the SideStore beta.")
    if groups:
        allowed_groups = provisioned.get("keychain-access-groups", [])
        require(any(group in allowed_groups or f"{prefix}.*" in allowed_groups for group in groups),
                "The development profile does not cover the app keychain group.")
    expiry = profile.get("ExpirationDate")
    require(isinstance(expiry, datetime.datetime) and expiry > now,
            "Rebuild with an unexpired development provisioning profile.")
    require(bool(profile.get("ProvisionedDevices")) and entitlements.get("get-task-allow") is True
            and provisioned.get("get-task-allow") is True,
            "Export an Apple development-signed device build from Xcode.")


def inspect_device_code(path):
    listed = run("Architecture inspection", "xcrun", "lipo", "-archs", str(path))
    architectures = listed.decode("ascii", errors="replace").split()
    require("arm64" in architectures and set(architectures) <= {"arm64", "arm64e"}
            and len(architectures) == len(set(architectures)),
            f"{path.name} must contain arm64 and may also contain arm64e.")
    commands = {}
    for arch in architectures:
        platform = run("Platform inspection", "xcrun", "vtool", "-arch", arch, "-show-build", str(path))
        require(re.search(rb"^\s*platform IOS\s*$", platform, re.M),
                f"{path.name} ({arch}) must target iPhoneOS.")
        slice_commands = run("Mach-O inspection", "xcrun", "otool", "-arch", arch, "-l", str(path))
        require(not re.search(rb"^\s*cryptid\s+[1-9][0-9]*\s*$", slice_commands, re.M),
                f"{path.name} ({arch}) is encrypted. Supply a rights-holder-approved development binary.")
        commands[arch] = slice_commands
    return commands


def inspect_runpath(commands):
    for arch, slice_commands in commands.items():
        require(re.search(rb"^\s*path @executable_path/Frameworks \(offset \d+\)", slice_commands, re.M),
                f"The authorized app must already have an @executable_path/Frameworks runpath on {arch}.")


def signable_components(app, executable, code):
    """Return the supported nested code in signing order."""
    components = set()
    for binary in code:
        if binary == executable:
            continue
        parts = binary.relative_to(app).parts
        require(parts[0] == "Frameworks", "Nested code must be in the app's Frameworks directory.")
        if len(parts) == 2 and binary.suffix == ".dylib":
            components.add(binary)
        elif len(parts) == 3 and Path(parts[1]).suffix == ".framework":
            framework = binary.parent
            info = plist_dictionary((framework / "Info.plist").read_bytes(), "Framework Info.plist")
            require(info.get("CFBundleExecutable") == binary.name,
                         f"{framework.name} must contain only its declared executable.")
            components.add(framework)
        else:
            raise ValueError("Only flat iOS frameworks and dylibs are supported.")
    return sorted(components)


def inspect_linked_host(app, executable, files):
    dylib = app / "Frameworks" / "YTKACE.dylib"
    code = [path for path in files if is_macho(path)]
    require(executable in code and dylib in code, "Integrate the YTNext library before packaging.")
    main_commands = inspect_device_code(executable)
    inspect_runpath(main_commands)
    for path in code:
        if path != executable:
            inspect_device_code(path)
    for arch in main_commands:
        loads = run("Host link inspection", "xcrun", "otool", "-arch", arch, "-L", str(executable))
        require(any(line.strip().startswith(LOAD_NAME.encode() + b" (") for line in loads.splitlines()),
                f"Integrate the library into the {arch} slice of the authorized host app.")

    return code


def inspect_integration(app, reference_dylib, bundle_id, host_build, *, allow_extensions=False):
    executable, files = inspect_metadata(app, bundle_id, host_build, allow_extensions=allow_extensions)
    dylib = app / "Frameworks" / "YTKACE.dylib"
    code = inspect_linked_host(app, executable, files)

    def uuid(path):
        info = run("Library UUID inspection", "xcrun", "dwarfdump", "--uuid", str(path))
        match = re.match(rb"UUID: ([A-F0-9-]{36}) \(arm64\)", info, re.I)
        require(match, "Could not identify the arm64 YTNext build UUID.")
        return match[1]

    require(uuid(dylib) == uuid(reference_dylib), "The embedded library differs from the supplied build.")
    resources = ROOT / "Resources" / "YTKACE.bundle"
    packaged_resources = app / "YTKACE.bundle"
    source_files = {path.relative_to(resources) for path in resources.rglob("*") if path.is_file()}
    actual_files = {path.relative_to(packaged_resources) for path in packaged_resources.rglob("*")
                    if path.is_file()}
    require(source_files == actual_files, "The embedded YTKACE.bundle must match the source resource bundle.")
    for path in sorted(source_files):
        require((resources / path).read_bytes() == (packaged_resources / path).read_bytes(),
                f"Copy the approved YTKACE.bundle unchanged. Check {path.name}.")

    for filename, source in NOTICE_FILES.items():
        notice = app / "Licenses" / filename
        require(notice.is_file() and notice.read_bytes() == (ROOT / source).read_bytes(),
                f"Include the exact release notice at Licenses/{filename}.")

    return executable, code


def read_profile(path):
    return plist_dictionary(run("Provisioning profile inspection", "security", "cms", "-D", "-i",
                                str(path)), "Provisioning profile")


def inspect_app(app, reference_dylib, bundle_id, host_build):
    inspect_integration(app, reference_dylib, bundle_id, host_build)
    run("Bundle signature verification", "codesign", "--verify", "--deep", "--strict", str(app))
    signed_entitlements = run(
        "Signed entitlement inspection", "codesign", "-d", "--entitlements", "-", "--xml", str(app))
    entitlements = plist_dictionary(signed_entitlements, "Signed entitlements")
    profile = read_profile(app / "embedded.mobileprovision")
    now = datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
    inspect_profile(entitlements, profile, bundle_id, now)
    with tempfile.TemporaryDirectory(prefix="ytnext-cert-") as directory:
        run("Signing certificate inspection", "codesign", "-d", "--extract-certificates",
            str(app), cwd=directory)
        leaf = Path(directory) / "codesign0"
        require(leaf.is_file() and leaf.read_bytes() in profile.get("DeveloperCertificates", []),
                "The signing certificate is absent from the development provisioning profile.")


def ipa_identity(ipa):
    """Read bounded metadata from one IPA without extracting or executing its contents."""
    members = {entry.filename: entry for entry in ipa.infolist()}
    require(len(members) == len(ipa.infolist()), "The IPA contains duplicate ZIP members.")
    for name in members:
        parts = name.rstrip("/").split("/")
        require(not any(part in {"", ".", ".."} for part in parts) and "\\" not in name,
                "The IPA contains an invalid ZIP member path.")
    apps = {name.split("/")[1] for name in members if name.startswith("Payload/")
            and len(name.split("/")) >= 3 and name.split("/")[1].endswith(".app")}
    require(len(apps) == 1, "The IPA must contain one main application bundle.")
    app = "Payload/" + apps.pop()

    def read_info(bundle):
        entry = members.get(bundle + "/Info.plist")
        require(entry is not None and 0 < entry.file_size <= 1024 * 1024,
                "The IPA contains missing or oversized bundle metadata.")
        info = plist_dictionary(ipa.read(entry), "The IPA bundle Info.plist")
        executable = bundle_executable(Path(bundle), info).as_posix()
        image = members.get(executable)
        require(image is not None and image.file_size > 0, "The IPA is missing a bundle executable.")
        return info

    main = read_info(app)
    identifier = main.get("CFBundleIdentifier")
    require(isinstance(identifier, str) and main.get("CFBundlePackageType") == "APPL"
            and main.get("CFBundleSupportedPlatforms") == ["iPhoneOS"]
            and main.get("CFBundleShortVersionString") == TARGET_HOST_VERSION,
            "Unexpected iPhoneOS host metadata in the IPA.")
    validate_bundle_id(identifier)
    version_keys = ("CFBundleVersion", "CFBundleShortVersionString", "MinimumOSVersion")
    host_versions = tuple(main.get(key) for key in version_keys)
    require(all(isinstance(value, str) and value for value in host_versions),
            "The IPA is missing host version metadata.")

    prefix = app + "/PlugIns/"
    extension_names = {name[len(prefix):].split("/")[0] for name in members if name.startswith(prefix)
                       and name[len(prefix):].split("/")[0].endswith(".appex")}
    extensions = {}
    for name in sorted(extension_names):
        info = read_info(prefix + name)
        extension_id = info.get("CFBundleIdentifier")
        attributes = info.get("NSExtension")
        point = attributes.get("NSExtensionPointIdentifier") if isinstance(attributes, dict) else None
        require(isinstance(extension_id, str) and extension_id.startswith(identifier + ".")
                and re.fullmatch(BUNDLE_ID_PATTERN, extension_id)
                and info.get("CFBundlePackageType") == "XPC!"
                and info.get("CFBundleSupportedPlatforms", ["iPhoneOS"]) == ["iPhoneOS"]
                and isinstance(point, str) and point.strip(),
                "Unexpected iPhoneOS extension metadata in the IPA.")
        folded_id = extension_id.casefold()
        require(folded_id not in extensions, "The IPA contains duplicate extension identifiers.")
        extensions[folded_id] = (extension_id, point, *(info.get(key, main[key]) for key in version_keys))
    return identifier, host_versions, extensions


def inspect_rollback(path, expected_sha256):
    require(re.fullmatch(r"[0-9a-fA-F]{64}", expected_sha256), "Supply the recorded rollback IPA SHA-256.")
    with path.open("rb") as source:
        digest = hashlib.file_digest(source, "sha256").hexdigest()
        require(digest == expected_sha256.lower(), "The rollback IPA SHA-256 does not match the recorded digest.")
        source.seek(0)
        with zipfile.ZipFile(source) as ipa:
            return ipa_identity(ipa)


def write_ipa(app, output, *, prepare=None, rollback_identity=None):
    checksum = output.with_suffix(".ipa.sha256")
    require(output.suffix == ".ipa" and not output.exists() and not checksum.exists(),
            "Choose a new .ipa output path and checksum path.")
    require(not output.is_relative_to(app), "Write the IPA outside the app bundle.")
    with tempfile.TemporaryDirectory(prefix=".ytnext-package-", dir=output.parent) as directory:
        work = Path(directory)
        (work / "Payload").mkdir()
        staged_app = work / "Payload" / ("YTNext.app" if prepare else app.name)
        run("App staging", "ditto", str(app), str(staged_app))
        if prepare:
            prepare(staged_app)
        run("Staged signature verification", "codesign", "--verify", "--deep", "--strict", str(staged_app))
        archive = work / "beta.ipa"
        run("IPA creation", "ditto", "-c", "-k", "--norsrc", "--keepParent",
            str(work / "Payload"), str(archive))
        with zipfile.ZipFile(archive) as ipa:
            members = ipa.namelist()
            prefix = f"Payload/{staged_app.name}/"
            require(all(path == "Payload/" or path.startswith(prefix) for path in members)
                    and f"{prefix}Info.plist" in members and len(set(members)) == len(members)
                    and ipa.testzip() is None,
                    "The generated IPA did not pass integrity verification.")
            if rollback_identity is not None:
                require(ipa_identity(ipa) == rollback_identity,
                        "The staged IPA differs from the rollback IPA's host or extension identity.")
        with archive.open("rb") as handle:
            digest = hashlib.file_digest(handle, "sha256").hexdigest()
        digest_file = work / "SHA256"
        digest_file.write_text(f"{digest}  {output.name}\n", encoding="utf-8")
        output.hardlink_to(archive)
        try:
            checksum.hardlink_to(digest_file)
        except OSError:
            output.unlink()
            raise
    print(f"Local IPA written. SHA-256 {digest}")


def export(app, reference_dylib, bundle_id, host_build, output, signing, *, rollback_identity=None):
    if signing == "development":
        inspect_app(app, reference_dylib, bundle_id, host_build)
        write_ipa(app, output, rollback_identity=rollback_identity)
    else:
        # Keep the SideStore preparation focused on the export copy.
        from sidestore_export import prepare
        inspect_metadata(app, None, host_build, allow_extensions=True)
        write_ipa(app, output, prepare=lambda staged: prepare(staged, reference_dylib, bundle_id, host_build),
                  rollback_identity=rollback_identity)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--app", type=Path, required=True, help="authorized local .app already linked to the enhancement")
    parser.add_argument("--dylib", type=Path, required=True, help="original local YTNext build")
    parser.add_argument("--bundle-id", required=True)
    parser.add_argument("--host-build", required=True, help="recorded original host CFBundleVersion")
    parser.add_argument("--output", type=Path, default=Path.home() / "YTNext-Private" / BETA_FILENAME)
    parser.add_argument("--signing", choices=("sidestore", "development"), default="sidestore",
                        help="SideStore-managed signing or already Apple development-signed input")
    parser.add_argument("--rollback-ipa", type=Path, help="private, approved IPA for the existing app")
    parser.add_argument("--rollback-sha256", help="recorded SHA-256 of the approved rollback IPA")
    parser.add_argument("--authorized", action="store_true",
                        help="confirm authorization for this exact source, host and local device use")
    args = parser.parse_args()
    if sys.platform != "darwin" or not args.authorized:
        parser.error("Use an authorized Mac build and confirm authorization with --authorized.")
    if (args.rollback_ipa is None) != (args.rollback_sha256 is None):
        parser.error("Use --rollback-ipa and --rollback-sha256 together.")
    try:
        app = args.app.resolve()
        require(not app.is_relative_to(ROOT), "Keep the signed host app outside the repository.")
        output = args.output.parent.resolve() / args.output.name
        require(output.parent.is_dir(), "Create a private local output directory first.")
        require(not output.is_relative_to(ROOT), "Save the IPA outside the repository.")
        require(shutil.which("xcrun"), "Install Xcode and select its developer directory.")
        rollback_identity = None
        if args.rollback_ipa is not None:
            rollback = args.rollback_ipa.resolve()
            require(not rollback.is_relative_to(ROOT), "Keep the rollback IPA outside the repository.")
            rollback_identity = inspect_rollback(rollback, args.rollback_sha256)
            require(rollback_identity[0] == args.bundle_id and rollback_identity[1][0] == args.host_build,
                    "The rollback IPA does not match the requested app ID and host build.")
        export(app, args.dylib.resolve(), args.bundle_id, args.host_build, output, args.signing,
               rollback_identity=rollback_identity)
    except (ValueError, OSError, zipfile.BadZipFile) as error:
        parser.exit(1, f"Beta packaging failed. {error}\n")


if __name__ == "__main__":
    main()
