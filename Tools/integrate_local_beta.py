#!/usr/bin/env python3
"""Integrate and development-sign an authorized local YouTube 21.47.6 app bundle."""

import argparse
from datetime import datetime, timezone
import hashlib
from pathlib import Path
import plistlib
import re
import shutil
import sys
import tempfile

import macho_inject
import package_local_beta as beta
from list_macho import is_macho


def signable_components(app, executable, code):
    """Return the supported nested code in signing order."""
    components = set()
    for binary in code:
        if binary == executable:
            continue
        parts = binary.relative_to(app).parts
        beta.require(parts[0] == "Frameworks", "Nested code must be in the app's Frameworks directory.")
        if len(parts) == 2 and binary.suffix == ".dylib":
            components.add(binary)
        elif len(parts) == 3 and Path(parts[1]).suffix == ".framework":
            framework = binary.parent
            info = beta.plist_dictionary((framework / "Info.plist").read_bytes(), "Framework Info.plist")
            beta.require(info.get("CFBundleExecutable") == binary.name,
                         f"{framework.name} must contain only its declared executable.")
            components.add(framework)
        else:
            raise ValueError("Only flat iOS frameworks and dylibs are supported.")
    return sorted(components)


def integrate(app, reference_dylib, bundle_id, host_build, output):
    beta.validate_bundle_id(bundle_id)
    executable, files = beta.inspect_metadata(app, None, host_build)
    code = [path for path in files if is_macho(path)]
    beta.require(executable in code, "The authorized base must contain an iPhoneOS executable.")
    beta.inspect_runpath(beta.inspect_device_code(executable))
    for binary in code:
        if binary != executable:
            beta.inspect_device_code(binary)
    signable_components(app, executable, code)
    beta.inspect_device_code(reference_dylib)
    beta.require(not any((app / relative).exists() for relative in
                         ("Frameworks/YTKACE.dylib", "YTKACE.bundle", "Licenses")),
                 "Supply a clean authorized base. Integration would replace existing files.")
    image = executable.read_bytes()
    beta.require(not any(macho_inject.matches(name, beta.LOAD_NAME)
                         for names in macho_inject.list_dylibs(image) for name in names),
                 "The base already loads a YTKACE library. Supply a clean authorized base.")
    rewritten = macho_inject.rewrite(image, add_load=beta.LOAD_NAME)
    item, = macho_inject.slices(image)
    _, old_size = macho_inject.header(image, item)
    _, new_size = macho_inject.header(rewritten, item)
    beta.require(not any(image[item.offset + 32 + old_size : item.offset + 32 + new_size]),
                 "The load-command padding contains data. The base needs authorized relinking.")

    beta.require(output.suffix == ".app" and not output.is_relative_to(app),
                 "Choose a new .app path outside the input bundle.")
    output.mkdir(mode=0o700)
    try:
        shutil.copytree(app, output, dirs_exist_ok=True)
        output.chmod(0o700)
        (output / executable.name).write_bytes(rewritten)
        info_path = output / "Info.plist"
        info = beta.plist_dictionary(info_path.read_bytes(), "Host Info.plist")
        info.update(CFBundleIdentifier=bundle_id, CFBundleDisplayName="YTNext", CFBundleName="YTNext")
        info_path.write_bytes(plistlib.dumps(info))
        frameworks = output / "Frameworks"
        frameworks.mkdir(exist_ok=True)
        shutil.copy2(reference_dylib, frameworks / "YTKACE.dylib")
        shutil.copytree(beta.ROOT / "Resources/YTKACE.bundle", output / "YTKACE.bundle")
        licenses = output / "Licenses"
        licenses.mkdir()
        for filename, source in beta.NOTICE_FILES.items():
            shutil.copyfile(beta.ROOT / source, licenses / filename)
        beta.inspect_integration(output, reference_dylib, bundle_id, host_build)
    except BaseException:
        shutil.rmtree(output)
        raise


def signing_entitlements(profile, bundle_id, identity, now):
    beta.require(re.fullmatch(r"[A-Fa-f0-9]{40}", identity),
                 "Supply the Apple Development identity hash from your local Keychain.")
    certificates = profile.get("DeveloperCertificates", [])
    beta.require(any(isinstance(der, bytes) and hashlib.sha1(der).hexdigest() == identity.lower()
                     for der in certificates),
                 "The development profile does not authorize that signing certificate.")
    permitted = profile.get("Entitlements", {})
    prefix, _, _ = permitted.get("application-identifier", "").partition(".")
    entitlements = {
        "application-identifier": f"{prefix}.{bundle_id}",
        "com.apple.developer.team-identifier": permitted.get("com.apple.developer.team-identifier"),
        "get-task-allow": True,
    }
    beta.inspect_profile(entitlements, profile, bundle_id, now)
    return entitlements


def sign_code(app, components, identity, entitlements):
    with tempfile.TemporaryDirectory(prefix="ytnext-sign-") as directory:
        path = Path(directory) / "entitlements.plist"
        path.write_bytes(plistlib.dumps(entitlements))
        for component in components:
            beta.run("Nested code signing", "codesign", "--force", "--sign", identity, str(component))
        beta.run("Application signing", "codesign", "--force", "--sign", identity,
                 "--entitlements", str(path), str(app))
    beta.run("Bundle signature verification", "codesign", "--verify", "--deep", "--strict", str(app))


def sign(app, reference_dylib, bundle_id, host_build, profile_path, identity):
    executable, code = beta.inspect_integration(app, reference_dylib, bundle_id, host_build)
    components = signable_components(app, executable, code)
    profile = beta.read_profile(profile_path)
    now = datetime.now(timezone.utc).replace(tzinfo=None)
    entitlements = signing_entitlements(profile, bundle_id, identity, now)
    identities = beta.run("Keychain identity inspection", "security", "find-identity", "-v", "-p", "codesigning")
    pattern = rb'^\s*\d+\)\s+' + identity.upper().encode("ascii") + rb'\s+"Apple Development:'
    beta.require(re.search(pattern, identities, re.M),
                 "The matching Apple Development identity and private key must be available in your Keychain.")
    profile_target = app / "embedded.mobileprovision"
    if profile_path != profile_target:
        shutil.copyfile(profile_path, profile_target)
    sign_code(app, components, identity, entitlements)
    beta.inspect_app(app, reference_dylib, bundle_id, host_build)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest="mode", required=True)
    for command in ("integrate", "sign"):
        sub = modes.add_parser(command)
        sub.add_argument("--app", type=Path, required=True)
        sub.add_argument("--dylib", type=Path, required=True)
        sub.add_argument("--bundle-id", required=True)
        sub.add_argument("--host-build", required=True)
        sub.add_argument("--authorized", action="store_true",
                         help="confirm permission for this exact build and private integration")
        if command == "integrate":
            sub.add_argument("--output", type=Path, required=True)
        else:
            sub.add_argument("--profile", type=Path, required=True)
            sub.add_argument("--identity", required=True)
    args = parser.parse_args()
    if sys.platform != "darwin" or not args.authorized:
        parser.error("Use an authorized local Mac build and confirm authorization with --authorized.")
    app = args.app.resolve()
    try:
        beta.require(not app.is_relative_to(beta.ROOT), "Keep the host app outside the repository.")
        common = (app, args.dylib.resolve(), args.bundle_id, args.host_build)
        if args.mode == "integrate":
            output = args.output.parent.resolve() / args.output.name
            beta.require(not output.is_relative_to(beta.ROOT), "Keep the integrated app outside the repository.")
            integrate(*common, output)
            print("Integrated beta app created. Apply the Apple development signature before packaging.")
        else:
            profile = args.profile.resolve()
            beta.require(not profile.is_relative_to(beta.ROOT), "Keep provisioning files outside the repository.")
            sign(*common, profile, args.identity)
            print("Apple development signing and local signature checks passed.")
    except (ValueError, OSError, macho_inject.MachOError) as error:
        parser.exit(1, f"Local beta {args.mode} failed. {error}\n")


if __name__ == "__main__":
    main()
