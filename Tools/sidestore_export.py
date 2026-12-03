"""Prepare a private copy for SideStore's normal Apple development signing."""

import plistlib
import re
import shutil
import subprocess

import package_local_beta as beta


def bundle_id(info, bundle):
    identifier = info.get("CFBundleIdentifier")
    beta.require(isinstance(identifier, str) and re.fullmatch(beta.BUNDLE_ID_PATTERN, identifier),
                 f"{bundle.name} has an invalid bundle identifier.")
    return identifier


def read_bundle(bundle):
    return beta.plist_dictionary((bundle / "Info.plist").read_bytes(), f"{bundle.name} Info.plist")


def version_tuple(version, label):
    beta.require(isinstance(version, str) and re.fullmatch(r"[0-9]{1,2}(?:\.[0-9]{1,2}){0,2}", version),
                 f"{label} has an invalid minimum iOS version.")
    parts = tuple(map(int, version.split(".")))
    return parts + (0,) * (3 - len(parts))


def inspect_extensions(app, app_info, code, target_id):
    app_id = bundle_id(app_info, app)
    host_minimum = version_tuple(app_info["MinimumOSVersion"], app.name)
    identifiers = {target_id.casefold()}
    extensions = []
    for extension in sorted((app / "PlugIns").glob("*.appex")):
        info = read_bundle(extension)
        identifier = bundle_id(info, extension)
        beta.require(identifier.startswith(app_id + "."),
                     f"{extension.name} must use the containing app ID as a prefix.")
        new_id = target_id + identifier[len(app_id):]
        beta.require(new_id.casefold() not in identifiers, "Duplicate extension bundle identifiers.")
        identifiers.add(new_id.casefold())
        entry = info.get("NSExtension")
        point = entry.get("NSExtensionPointIdentifier") if isinstance(entry, dict) else None
        beta.require(info.get("CFBundlePackageType") == "XPC!" and isinstance(point, str) and point.strip(),
                     f"{extension.name} must declare its iOS extension point.")
        beta.require(info.get("CFBundleSupportedPlatforms", ["iPhoneOS"]) == ["iPhoneOS"],
                     f"{extension.name} must target iPhoneOS.")
        for key in ("CFBundleVersion", "CFBundleShortVersionString"):
            beta.require(info.get(key) == app_info[key], f"{extension.name} has a mismatched {key}.")
        minimum = version_tuple(info.get("MinimumOSVersion", app_info["MinimumOSVersion"]), extension.name)
        beta.require(minimum <= host_minimum, f"{extension.name} requires a newer iOS version than the app.")
        executable = beta.bundle_executable(extension, info)
        beta.require(executable in code, f"{extension.name} is missing its arm64 executable.")
        extensions.append((extension, executable, info, identifier, new_id))
    return extensions


def inspect_entitlements(binary, original_id):
    result = subprocess.run(["codesign", "-d", "--entitlements", "-", "--xml", str(binary)],
                            capture_output=True, check=False)
    if result.returncode and b"code object is not signed at all" in result.stderr:
        return
    beta.require(result.returncode == 0, f"Could not inspect the signing entitlements of {binary.name}.")
    if not result.stdout.strip():
        return
    entitlements = beta.plist_dictionary(result.stdout, f"{binary.name} entitlements")
    unsupported = set(entitlements) - beta.SAFE_ENTITLEMENTS
    beta.require(not unsupported, f"{binary.name} requests unsupported entitlements: {', '.join(sorted(unsupported))}.")
    identifier = entitlements.get("application-identifier", "")
    beta.require(isinstance(identifier, str) and (not identifier or identifier.partition(".")[2] == original_id),
                 f"{binary.name} has a signing identifier that differs from its bundle identifier.")
    groups = entitlements.get("keychain-access-groups", [])
    beta.require(isinstance(groups, list) and all(identifier and group == identifier for group in groups),
                 f"{binary.name} depends on a nondefault keychain group.")


def write_bundle(bundle, info):
    (bundle / "Info.plist").write_bytes(plistlib.dumps(info))


def prepare(app, reference_dylib, target_id, host_build):
    beta.validate_bundle_id(target_id)
    executable, files = beta.inspect_metadata(app, None, host_build, allow_extensions=True)
    code = beta.inspect_linked_host(app, executable, files)
    app_info = read_bundle(app)
    original_id = bundle_id(app_info, app)
    extensions = inspect_extensions(app, app_info, code, target_id)
    extension_code = {item[1] for item in extensions}
    frameworks = beta.signable_components(app, executable, [path for path in code if path not in extension_code])
    inspect_entitlements(executable, original_id)
    for path, binary, _, identifier, _ in extensions:
        inspect_entitlements(binary, identifier)
    for arch in beta.inspect_device_code(reference_dylib):
        names = beta.run("YTNext install name inspection", "xcrun", "otool", "-arch", arch, "-D",
                         str(reference_dylib))
        beta.require(beta.LOAD_NAME.encode() in names.splitlines(),
                     f"The {arch} enhancement must have install name {beta.LOAD_NAME}.")

    bundles = [app, *(item[0] for item in extensions)]
    allowed_profiles = {bundle / "embedded.mobileprovision" for bundle in bundles}
    for path in app.rglob("*"):
        if path.suffix.casefold() == ".mobileprovision":
            beta.require(path in allowed_profiles and path.is_file(),
                         "Found an unexpected provisioning file in the input app.")
            path.unlink()

    app_info.update(CFBundleIdentifier=target_id, CFBundleDisplayName="YTNext", CFBundleName="YTNext")
    write_bundle(app, app_info)
    for path, _, info, _, new_id in extensions:
        info["CFBundleIdentifier"] = new_id
        write_bundle(path, info)

    shutil.copyfile(reference_dylib, app / "Frameworks" / "YTKACE.dylib")
    resources = app / "YTKACE.bundle"
    if resources.exists():
        beta.require(resources.is_dir(), "The existing YTKACE.bundle must be a directory.")
        shutil.rmtree(resources)
    shutil.copytree(beta.ROOT / "Resources" / "YTKACE.bundle", resources)
    notices = app / "Licenses"
    notices.mkdir(exist_ok=True)
    for filename, source in beta.NOTICE_FILES.items():
        shutil.copyfile(beta.ROOT / source, notices / filename)

    # These signatures seal the local archive contents. SideStore supplies the device signatures.
    for component in [*frameworks, *reversed(bundles)]:
        beta.run("SideStore staging signature", "codesign", "--force", "--sign", "-", str(component))
    beta.inspect_integration(app, reference_dylib, target_id, host_build, allow_extensions=True)
