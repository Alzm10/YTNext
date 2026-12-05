"""Owned fixtures for the local beta packager."""
import datetime
import hashlib
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "Tools"))
import package_local_beta as beta
import sidestore_export as sidestore
import integrate_local_beta as local


class BetaPackageTests(unittest.TestCase):
    bundle_id = "org.example.fixture.ytnext"
    fixture_host_build = "1234"

    def setUp(self):
        workspace = tempfile.TemporaryDirectory()
        self.addCleanup(workspace.cleanup)
        self.root = Path(workspace.name)
        self.app = self.root / "Fixture.app"
        self.app.mkdir()
        self.info = {
            "CFBundleIdentifier": self.bundle_id,
            "CFBundleDisplayName": "YTNext",
            "CFBundleName": "YTNext",
            "CFBundlePackageType": "APPL",
            "CFBundleExecutable": "Fixture",
            "CFBundleShortVersionString": "21.47.6",
            "CFBundleVersion": self.fixture_host_build,
            "MinimumOSVersion": "17.0",
            "CFBundleSupportedPlatforms": ["iPhoneOS"],
            "UIDeviceFamily": [1, 2],
            "CFBundleIcons": {"CFBundlePrimaryIcon": {"CFBundleIconFiles": ["AppIcon"]}},
        }
        (self.app / "AppIcon@3x.png").touch()
        self.write_info()
        self.now = datetime.datetime(2026, 12, 2)
        self.entitlements = {
            "com.apple.developer.team-identifier": "MOCKTEAM",
            "application-identifier": f"MOCKTEAM.{self.bundle_id}",
            "keychain-access-groups": [f"MOCKTEAM.{self.bundle_id}"],
            "get-task-allow": True,
        }
        self.profile = {
            "TeamIdentifier": ["MOCKTEAM"],
            "ApplicationIdentifierPrefix": ["MOCKTEAM"],
            "ExpirationDate": self.now + datetime.timedelta(days=1),
            "ProvisionedDevices": ["owned-fixture-placeholder"],
            "Entitlements": {
                "application-identifier": "MOCKTEAM.*",
                "com.apple.developer.team-identifier": "MOCKTEAM",
                "keychain-access-groups": ["MOCKTEAM.*"],
                "get-task-allow": True,
            },
        }

    def write_info(self):
        (self.app / "Info.plist").write_bytes(plistlib.dumps(self.info))

    def metadata(self):
        return beta.inspect_metadata(self.app, self.bundle_id, self.fixture_host_build)

    def verify_profile(self):
        beta.inspect_profile(self.entitlements, self.profile, self.bundle_id, self.now)

    def test_valid_bundle_metadata_and_icon(self):
        executable, files = self.metadata()
        self.assertEqual(executable, self.app / "Fixture")
        self.assertIn(self.app / "AppIcon@3x.png", files)

    def test_requires_exact_host_version_and_recorded_build(self):
        self.info["CFBundleShortVersionString"] = "1.0"
        self.write_info()
        with self.assertRaisesRegex(ValueError, r"YouTube 21\.47\.6"):
            self.metadata()
        self.info["CFBundleShortVersionString"] = "21.47.5"
        self.write_info()
        with self.assertRaisesRegex(ValueError, "original marketing version"):
            self.metadata()
        self.info["CFBundleShortVersionString"] = "21.47.6"
        self.info["CFBundleVersion"] = "1"
        self.write_info()
        with self.assertRaisesRegex(ValueError, "recorded authorized build"):
            self.metadata()

    def test_rejects_below_target_deployment_version_and_stock_bundle_id(self):
        self.info["MinimumOSVersion"] = "16.6"
        self.write_info()
        with self.assertRaisesRegex(ValueError, "deployment target"):
            self.metadata()
        self.info["MinimumOSVersion"] = "17.0"
        self.info["CFBundleIdentifier"] = "com.google.ios.youtube"
        self.write_info()
        with self.assertRaisesRegex(ValueError, "separate beta bundle ID"):
            beta.inspect_metadata(self.app, "com.google.ios.youtube", self.fixture_host_build)

    def test_rejects_simulator_metadata_and_bundle_id_mismatch(self):
        self.info["CFBundleSupportedPlatforms"] = ["iPhoneSimulator"]
        self.write_info()
        with self.assertRaisesRegex(ValueError, "CFBundleSupportedPlatforms"):
            self.metadata()
        self.info["CFBundleSupportedPlatforms"] = ["iPhoneOS"]
        self.info["CFBundleIdentifier"] = "org.example.other"
        self.write_info()
        with self.assertRaisesRegex(ValueError, "CFBundleIdentifier"):
            self.metadata()

    def test_rejects_missing_icon_extensions_and_symlinks(self):
        icon = self.app / "AppIcon@3x.png"
        icon.unlink()
        with self.assertRaisesRegex(ValueError, "app icon"):
            self.metadata()
        icon.touch()
        extension = self.app / "Optional.appex"
        extension.mkdir()
        with self.assertRaisesRegex(ValueError, "extensions"):
            self.metadata()
        extension.rmdir()
        (self.app / "external").symlink_to(self.root)
        with self.assertRaisesRegex(ValueError, "symlinks"):
            self.metadata()

    def test_profile_id_team_and_dates(self):
        self.verify_profile()
        self.profile["TeamIdentifier"] = ["OTHERTEAM"]
        with self.assertRaisesRegex(ValueError, "development team"):
            self.verify_profile()
        self.profile["TeamIdentifier"] = ["MOCKTEAM"]
        self.profile["Entitlements"]["application-identifier"] = "MOCKTEAM.org.example.other"
        with self.assertRaisesRegex(ValueError, "cover the app identifier"):
            self.verify_profile()
        self.profile["Entitlements"]["application-identifier"] = "MOCKTEAM.*"
        self.profile["ExpirationDate"] = self.now
        with self.assertRaisesRegex(ValueError, "unexpired"):
            self.verify_profile()

    def test_rejects_unsupported_entitlements_and_unprovisioned_keys(self):
        self.entitlements["com.apple.security.application-groups"] = ["group.foreign"]
        with self.assertRaisesRegex(ValueError, "capabilities"):
            self.verify_profile()
        del self.entitlements["com.apple.security.application-groups"]
        self.entitlements["keychain-access-groups"] = ["MOCKTEAM.org.example.other"]
        with self.assertRaisesRegex(ValueError, "default keychain"):
            self.verify_profile()
        self.entitlements["keychain-access-groups"] = [f"MOCKTEAM.{self.bundle_id}"]
        self.profile["Entitlements"]["keychain-access-groups"] = []
        with self.assertRaisesRegex(ValueError, "cover the app keychain"):
            self.verify_profile()

    def test_existing_output_is_preserved(self):
        output = self.root / "yt.ipa"
        output.write_bytes(b"existing")
        with self.assertRaisesRegex(ValueError, "new .ipa"):
            beta.write_ipa(self.app, output)
        self.assertEqual(output.read_bytes(), b"existing")

    def write_fixture_ipa(self, path, app_name, extension_info=None):
        prefix = f"Payload/{app_name}.app/"
        with zipfile.ZipFile(path, "w") as ipa:
            ipa.writestr(prefix + "Info.plist", plistlib.dumps(self.info))
            ipa.writestr(prefix + self.info["CFBundleExecutable"], b"owned host fixture")
            if extension_info is not None:
                bundle = prefix + "PlugIns/FixtureShare.appex/"
                ipa.writestr(bundle + "Info.plist", plistlib.dumps(extension_info))
                ipa.writestr(bundle + extension_info["CFBundleExecutable"], b"owned extension fixture")

    def test_checkpoint_does_not_publish_a_mismatched_ipa(self):
        _, extension = self.add_fixture_extension(self.bundle_id)
        rollback = self.root / "rollback.ipa"
        self.write_fixture_ipa(rollback, "Previous", extension)
        digest = hashlib.sha256(rollback.read_bytes()).hexdigest()
        with self.assertRaisesRegex(ValueError, "does not match the recorded"):
            beta.inspect_rollback(rollback, "0" * 64)
        identity = beta.inspect_rollback(rollback, digest)
        previous = rollback.read_bytes()
        output = self.root / "next.ipa"

        def stage_candidate(candidate):
            def fake_run(label, *command):
                if label == "IPA creation":
                    self.write_fixture_ipa(Path(command[-1]), self.app.stem, candidate)
            return patch.object(beta, "run", side_effect=fake_run)

        wrong_id = {**extension, "CFBundleIdentifier": self.bundle_id + ".other"}
        wrong_point = {**extension, "NSExtension": {"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"}}
        for invalid in (None, wrong_id, wrong_point):
            with self.subTest(invalid=invalid), stage_candidate(invalid):
                with self.assertRaisesRegex(ValueError, "differs from the rollback"):
                    beta.write_ipa(self.app, output, rollback_identity=identity)
                self.assertFalse(output.exists())
                self.assertFalse(output.with_suffix(".ipa.sha256").exists())

        with stage_candidate(extension):
            beta.write_ipa(self.app, output, rollback_identity=identity)
        self.assertEqual(rollback.read_bytes(), previous)
        self.assertEqual(output.with_suffix(".ipa.sha256").read_text().split(),
                         [hashlib.sha256(output.read_bytes()).hexdigest(), output.name])

    def test_signing_requires_certificate_and_uses_only_the_beta_app_id(self):
        certificate = b"owned fixture certificate bytes"
        identity = hashlib.sha1(certificate).hexdigest()
        self.profile["DeveloperCertificates"] = [certificate]
        entitlements = local.signing_entitlements(self.profile, self.bundle_id, identity, self.now)
        self.assertEqual(entitlements, {
            "application-identifier": f"MOCKTEAM.{self.bundle_id}",
            "com.apple.developer.team-identifier": "MOCKTEAM",
            "get-task-allow": True,
        })
        with self.assertRaisesRegex(ValueError, "Apple Development identity"):
            local.signing_entitlements(self.profile, self.bundle_id, "-", self.now)
        with self.assertRaisesRegex(ValueError, "does not authorize"):
            local.signing_entitlements(self.profile, self.bundle_id, "f" * 40, self.now)
        self.profile["Entitlements"]["application-identifier"] = "MOCKTEAM.org.example.other"
        with self.assertRaisesRegex(ValueError, "cover the app identifier"):
            local.signing_entitlements(self.profile, self.bundle_id, identity, self.now)

    def test_rejects_encrypted_device_code_before_integration(self):
        with patch.object(beta, "run", side_effect=[b"arm64", b"    platform IOS\n",
                                                     b"    cmd LC_ENCRYPTION_INFO_64\n  cryptid 1\n"]):
            with self.assertRaisesRegex(ValueError, "encrypted"):
                beta.inspect_device_code(self.app / "Fixture")

    def test_validates_each_universal_device_slice(self):
        with patch.object(beta, "run", side_effect=[b"arm64 arm64e", b"platform IOS\n", b"cryptid 0\n",
                                                     b"platform IOS\n", b"cryptid 0\n"]) as call:
            result = beta.inspect_device_code(self.app / "Fixture")
            self.assertEqual(set(result), {"arm64", "arm64e"})
            self.assertEqual([invocation.args[-3] for invocation in call.call_args_list[1:]],
                             ["arm64", "arm64", "arm64e", "arm64e"])

    def test_rejects_mixed_or_invalid_universal_images(self):
        checks = [
            ([b"arm64 x86_64"], "must contain arm64"),
            ([b"arm64e"], "must contain arm64"),
            ([b"arm64 arm64e", b"platform IOS\n", b"cryptid 0\n", b"platform IOSSIMULATOR\n"],
             "arm64e.*iPhoneOS"),
            ([b"arm64 arm64e", b"platform IOS\n", b"cryptid 0\n", b"platform IOS\n", b"cryptid 1\n"],
             "arm64e.*encrypted"),
        ]
        for outputs, message in checks:
            with self.subTest(outputs=outputs), patch.object(beta, "run", side_effect=outputs):
                with self.assertRaisesRegex(ValueError, message):
                    beta.inspect_device_code(self.app / "Fixture")

    def test_metadata_preflight_rejects_extension_bundles(self):
        extensions = self.app / "PlugIns"
        extensions.mkdir()
        for index in range(6):
            (extensions / f"Fixture{index}.appex").mkdir()
        with self.assertRaisesRegex(ValueError, "extensions"):
            self.metadata()

    def add_fixture_extension(self, parent_id):
        extension = self.app / "PlugIns/FixtureShare.appex"
        extension.mkdir(parents=True)
        info = {
            "CFBundleIdentifier": parent_id + ".share",
            "CFBundlePackageType": "XPC!",
            "CFBundleExecutable": "FixtureShare",
            "CFBundleVersion": self.fixture_host_build,
            "CFBundleShortVersionString": "21.47.6",
            "MinimumOSVersion": "17.0",
            "NSExtension": {"NSExtensionPointIdentifier": "com.apple.share-services",
                            "NSExtensionPrincipalClass": "FixtureShare"},
        }
        (extension / "Info.plist").write_bytes(plistlib.dumps(info))
        return extension, info

    def test_sidestore_evaluates_extension_identifiers_and_versions(self):
        extension, info = self.add_fixture_extension(self.bundle_id)
        executable = extension / "FixtureShare"
        beta.inspect_metadata(self.app, None, self.fixture_host_build, allow_extensions=True)
        result = sidestore.inspect_extensions(self.app, self.info, [executable], "org.example.beta")
        self.assertEqual(result[0][-1], "org.example.beta.share")
        info["CFBundleIdentifier"] = "org.example.different.share"
        (extension / "Info.plist").write_bytes(plistlib.dumps(info))
        with self.assertRaisesRegex(ValueError, "app ID as a prefix"):
            sidestore.inspect_extensions(self.app, self.info, [executable], "org.example.beta")
        info["CFBundleIdentifier"] = self.bundle_id + ".share"
        info["CFBundleVersion"] = "1"
        (extension / "Info.plist").write_bytes(plistlib.dumps(info))
        with self.assertRaisesRegex(ValueError, "mismatched CFBundleVersion"):
            sidestore.inspect_extensions(self.app, self.info, [executable], "org.example.beta")

    def test_sidestore_rejects_entitlements_that_require_a_different_team(self):
        result = subprocess.CompletedProcess([], 0, plistlib.dumps({
            "com.apple.security.application-groups": ["group.org.example.owner"]
        }), b"")
        with patch.object(sidestore.subprocess, "run", return_value=result):
            with self.assertRaisesRegex(ValueError, "unsupported entitlements"):
                sidestore.inspect_entitlements(self.app / "Fixture", self.bundle_id)

    @unittest.skipUnless(sys.platform == "darwin", "requires Apple signing and packaging tools")
    def test_native_prelinked_host_and_profile_free_archive(self):
        frameworks = self.app / "Frameworks"
        frameworks.mkdir()
        embedded = frameworks / "YTKACE.dylib"
        reference = self.root / "YTKACE.dylib"
        compiler = ["xcrun", "--sdk", "iphoneos", "clang", "-target", "arm64-apple-ios17.0"]
        source = self.root / "fixture.c"
        for value, target in [(1, embedded), (2, reference)]:
            source.write_text(f"int fixture(void) {{ return {value}; }}\n")
            subprocess.run([*compiler, "-dynamiclib", f"-Wl,-install_name,{beta.LOAD_NAME}",
                            str(source), "-o", str(target)], check=True)
        universal = frameworks / "OwnedSupport.dylib"
        slices = []
        for arch in ("arm64", "arm64e"):
            slice_path = self.root / f"OwnedSupport-{arch}.dylib"
            subprocess.run(["xcrun", "--sdk", "iphoneos", "clang", "-target", f"{arch}-apple-ios17.0",
                            "-dynamiclib", "-Wl,-install_name,@rpath/OwnedSupport.dylib",
                            str(source), "-o", str(slice_path)], check=True)
            slices.append(str(slice_path))
        subprocess.run(["xcrun", "lipo", "-create", *slices, "-output", str(universal)], check=True)
        main = self.root / "main.c"
        main.write_text("int fixture(void); int main(void) { return fixture(); }\n")
        host = self.app / "Fixture"
        subprocess.run([*compiler, str(main), str(embedded), "-Wl,-rpath,@executable_path/Frameworks",
                        "-o", str(host)], check=True)
        original_loads = local.macho_inject.list_dylibs(host.read_bytes())
        self.assertIn(beta.LOAD_NAME, original_loads[0])

        original_id = "org.example.fixture.base"
        self.info.update(CFBundleIdentifier=original_id, CFBundleDisplayName="Fixture")
        self.write_info()
        extension, _ = self.add_fixture_extension(original_id)
        extension_source = self.root / "FixtureShare.m"
        extension_source.write_text("#import <UIKit/UIKit.h>\n"
                                    "@interface FixtureShare : UIViewController @end\n"
                                    "@implementation FixtureShare @end\n")
        subprocess.run([*compiler, "-Wl,-e,_NSExtensionMain", "-fobjc-arc", "-fapplication-extension",
                        str(extension_source), "-framework", "Foundation", "-framework", "UIKit",
                        "-o", str(extension / "FixtureShare")], check=True)
        old_resources = self.app / "YTKACE.bundle"
        old_resources.mkdir()
        (old_resources / "old.txt").write_text("old owned fixture resource")
        for bundle in (self.app, extension):
            (bundle / "embedded.mobileprovision").write_bytes(b"owned profile placeholder")
        original_files = {
            path.relative_to(self.app): path.read_bytes()
            for path in self.app.rglob("*") if path.is_file()
        }

        output = self.root / beta.BETA_FILENAME
        subprocess.run([
            sys.executable, str(beta.ROOT / "Tools/package_local_beta.py"), "--authorized",
            "--app", str(self.app), "--dylib", str(reference),
            "--bundle-id", self.bundle_id, "--host-build", self.fixture_host_build, "--output", str(output),
        ], check=True)

        checksum = output.with_suffix(".ipa.sha256").read_text().split()
        self.assertEqual(checksum, [hashlib.sha256(output.read_bytes()).hexdigest(), output.name])
        with zipfile.ZipFile(output) as ipa:
            prefix = "Payload/YTNext.app/"
            exported_universal = self.root / "exported-support.dylib"
            exported_universal.write_bytes(ipa.read(prefix + "Frameworks/OwnedSupport.dylib"))
            self.assertEqual(set(beta.inspect_device_code(exported_universal)), {"arm64", "arm64e"})
            self.assertFalse(any(name.endswith(".mobileprovision") for name in ipa.namelist()))
            self.assertEqual(local.macho_inject.list_dylibs(ipa.read(prefix + "Fixture")), original_loads)
            info = plistlib.loads(ipa.read(prefix + "Info.plist"))
            self.assertEqual(info["CFBundleIdentifier"], self.bundle_id)
            self.assertEqual(info["CFBundleVersion"], self.fixture_host_build)
            extension_info = plistlib.loads(ipa.read(prefix + "PlugIns/FixtureShare.appex/Info.plist"))
            self.assertEqual(extension_info["CFBundleIdentifier"], self.bundle_id + ".share")
            self.assertIn(prefix + "PlugIns/FixtureShare.appex/_CodeSignature/CodeResources", ipa.namelist())
            self.assertEqual(ipa.read(prefix + "Licenses/YTNext-MIT.txt"), (beta.ROOT / "LICENSE").read_bytes())
            self.assertNotIn(prefix + "YTKACE.bundle/old.txt", ipa.namelist())
            self.assertEqual(ipa.read(prefix + "YTKACE.bundle/YTNextMark.png"),
                             (beta.ROOT / "Resources/YTKACE.bundle/YTNextMark.png").read_bytes())
        self.assertEqual({
            path.relative_to(self.app): path.read_bytes()
            for path in self.app.rglob("*") if path.is_file()
        }, original_files)

        paired_output = self.root / "paired-fixture.ipa"
        beta.export(self.app, reference, self.bundle_id, self.fixture_host_build, paired_output, "sidestore",
                    rollback_identity=beta.inspect_rollback(output, checksum[0]))
        with zipfile.ZipFile(paired_output) as paired, zipfile.ZipFile(output) as previous:
            self.assertEqual(beta.ipa_identity(paired), beta.ipa_identity(previous))

        # The optional artifact contains only generated fixture binaries and a provenance note.
        # The temporary IPA, app assets, signatures and provisioning placeholders stay in the test.
        artifact_dir = os.environ.get("YTNEXT_OWNED_FIXTURE_DIR")
        if artifact_dir:
            artifact = Path(artifact_dir)
            artifact.mkdir(parents=True, exist_ok=False)
            payloads = {"OwnedHost.macho": host, "OwnedEnhancement.dylib": reference,
                        "OwnedSupport.dylib": exported_universal}
            manifest = []
            for name, file in payloads.items():
                shutil.copyfile(file, artifact / name)
                manifest.append(f"{hashlib.sha256((artifact / name).read_bytes()).hexdigest()}  {name}")
            (artifact / "SHA256SUMS").write_text("\n".join(manifest) + "\n", encoding="utf-8")
            (artifact / "README.txt").write_text(
                "These iPhoneOS binaries come from a synthetic local-packaging fixture. "
                "They are for inspection and linking tests. The package workflow verified the "
                "owned application, extension, architecture, load command, and signing metadata.\n",
                encoding="utf-8",
            )

    @unittest.skipUnless(sys.platform == "darwin", "requires Apple signing and packaging tools")
    def test_native_owned_binary_integration_signing_and_archive(self):
        source = self.root / "fixture.c"
        source.write_text("int fixture(void) { return 0; }\n")
        main = self.root / "main.c"
        main.write_text("int fixture(void);\nint main(void) { return fixture(); }\n")
        dylib = self.root / "YTKACE.dylib"
        compiler = ["xcrun", "--sdk", "iphoneos", "clang", "-target", "arm64-apple-ios17.0"]
        subprocess.run([*compiler, "-dynamiclib", "-Wl,-install_name,@rpath/YTKACE.dylib",
                        str(source), "-o", str(dylib)], check=True)
        framework = self.app / "Frameworks/FixtureSupport.framework"
        framework.mkdir(parents=True)
        framework_binary = framework / "FixtureSupport"
        (framework / "Info.plist").write_bytes(plistlib.dumps({
            "CFBundleIdentifier": "org.example.fixture.support",
            "CFBundlePackageType": "FMWK",
            "CFBundleExecutable": "FixtureSupport",
            "CFBundleVersion": "1",
        }))
        install_name = "@rpath/FixtureSupport.framework/FixtureSupport"
        subprocess.run([*compiler, "-dynamiclib", f"-Wl,-install_name,{install_name}",
                        str(source), "-o", str(framework_binary)], check=True)
        executable = self.app / "Fixture"
        subprocess.run([*compiler, str(main), str(framework_binary), "-Wl,-rpath,@executable_path/Frameworks",
                        "-Wl,-headerpad,0x100", "-o", str(executable)], check=True)

        self.info.update(CFBundleIdentifier="org.example.fixture.base", CFBundleDisplayName="Fixture")
        self.write_info()
        original_info = (self.app / "Info.plist").read_bytes()
        original_executable = executable.read_bytes()
        self.assertNotIn(beta.LOAD_NAME, local.macho_inject.list_dylibs(original_executable)[0])
        output_app = self.root / "YTNext.app"

        local.integrate(self.app, dylib, self.bundle_id, self.fixture_host_build, output_app)

        self.assertEqual((self.app / "Info.plist").read_bytes(), original_info)
        self.assertEqual(executable.read_bytes(), original_executable)
        integrated_info = (output_app / "Info.plist").read_bytes()
        integrated_main, code = beta.inspect_integration(
            output_app, dylib, self.bundle_id, self.fixture_host_build)
        self.assertEqual(plistlib.loads(integrated_info)["CFBundleVersion"], self.fixture_host_build)
        self.assertEqual(plistlib.loads(integrated_info)["CFBundleShortVersionString"], "21.47.6")
        with self.assertRaises(FileExistsError):
            local.integrate(self.app, dylib, self.bundle_id, self.fixture_host_build, output_app)
        self.assertEqual((output_app / "Info.plist").read_bytes(), integrated_info)
        # Use an ad hoc signature only inside this fixture to test codesign and ZIP assembly.
        components = local.signable_components(output_app, integrated_main, code)
        self.assertEqual({item.name for item in components}, {"YTKACE.dylib", "FixtureSupport.framework"})
        local.sign_code(output_app, components, "-", self.entitlements)
        with self.assertRaisesRegex(ValueError, "Provisioning profile"):
            beta.inspect_app(output_app, dylib, self.bundle_id, self.fixture_host_build)
        output = self.root / "fixture.ipa"
        beta.write_ipa(output_app, output)
        with zipfile.ZipFile(output) as ipa:
            self.assertIn("Payload/YTNext.app/Frameworks/YTKACE.dylib", ipa.namelist())
            self.assertEqual(ipa.read("Payload/YTNext.app/Info.plist"), integrated_info)
            names = local.macho_inject.list_dylibs(ipa.read("Payload/YTNext.app/Fixture"))
            self.assertIn(beta.LOAD_NAME, names[0])
            self.assertIn(install_name, names[0])
            self.assertIn("Payload/YTNext.app/Frameworks/FixtureSupport.framework/FixtureSupport",
                          ipa.namelist())


if __name__ == "__main__":
    unittest.main()
