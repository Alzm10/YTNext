"""Owned fixtures for the local beta packager."""
import datetime
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "Tools"))
import package_local_beta as beta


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

    @unittest.skipUnless(sys.platform == "darwin", "requires Apple signing and packaging tools")
    def test_native_owned_bundle_archive_and_provisioning_rejection(self):
        source = self.root / "fixture.c"
        source.write_text("int fixture(void) { return 0; }\n")
        main = self.root / "main.c"
        main.write_text("int fixture(void);\nint main(void) { return fixture(); }\n")
        frameworks = self.app / "Frameworks"
        frameworks.mkdir()
        dylib = frameworks / "YTKACE.dylib"
        compiler = ["xcrun", "--sdk", "iphoneos", "clang", "-target", "arm64-apple-ios17.0"]
        subprocess.run([*compiler, "-dynamiclib", "-Wl,-install_name,@rpath/YTKACE.dylib",
                        str(source), "-o", str(dylib)], check=True)
        subprocess.run([*compiler, str(main), str(dylib), "-Wl,-rpath,@executable_path/Frameworks",
                        "-o", str(self.app / "Fixture")], check=True)
        shutil.copytree(beta.ROOT / "Resources/YTKACE.bundle", self.app / "YTKACE.bundle")
        licenses = self.app / "Licenses"
        licenses.mkdir()
        for name, path in beta.NOTICE_FILES.items():
            shutil.copyfile(beta.ROOT / path, licenses / name)
        entitlements = self.root / "fixture-entitlements.plist"
        entitlements.write_bytes(plistlib.dumps(self.entitlements))
        subprocess.run(["codesign", "--force", "--sign", "-", str(dylib)], check=True)
        subprocess.run(["codesign", "--force", "--sign", "-", "--entitlements", str(entitlements),
                        str(self.app)], check=True)
        with self.assertRaisesRegex(ValueError, "Provisioning profile"):
            beta.inspect_app(self.app, dylib, self.bundle_id, self.fixture_host_build)
        # Exercise ZIP assembly in isolation. The CLI rejects this ad hoc fixture.
        output = self.root / "fixture.ipa"
        beta.write_ipa(self.app, output)
        with zipfile.ZipFile(output) as ipa:
            self.assertIn("Payload/Fixture.app/Frameworks/YTKACE.dylib", ipa.namelist())
            self.assertEqual(ipa.read("Payload/Fixture.app/Info.plist"),
                             (self.app / "Info.plist").read_bytes())


if __name__ == "__main__":
    unittest.main()
