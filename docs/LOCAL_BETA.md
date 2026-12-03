# YTNext 1.0 Beta 1 · local install

Beta 1 needs a recorded source commit, a compatible host that you are authorized to build and modify, and an iPhone you can provision. YTNext is a library and resources for a host, so compiling its source alone produces a dylib. A public upstream release or a copy installed on your iPhone does not establish host modification permission. If the host's owner grants permission, record the exact host version, approved integrations, and whether the permission covers a private device IPA. Keep the underlying host project and authorization record private. Review the [third-party notices](../THIRD_PARTY_NOTICES.md) and [release gates](../RELEASE_PROCESS.md) for that combination.

## Build on your Mac

Use Xcode 26.5 build 17F42 with iPhoneOS SDK 23F73, Python 3.10 or newer and Git. Install Xcode from [Apple Developer Downloads](https://developer.apple.com/download/all/), open it once and finish first-launch setup. Keep the checkout separate from the private host project. Replace the first variable below with the approved Beta 1 commit once it is recorded.

```bash
git clone --branch develop https://github.com/Alzm10/YTNext.git
cd YTNext
git checkout --detach APPROVED_BETA_COMMIT
export DEVELOPER_DIR=/Applications/Xcode_26.5.app/Contents/Developer
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-build-version

private_beta="$HOME/YTNext-Private"
mkdir -p "$private_beta"
chmod 700 "$private_beta"
theos_dir="$private_beta/theos"
git clone https://github.com/theos/theos.git "$theos_dir"
git -C "$theos_dir" checkout --detach 8167f59de02fd32cf45b16bfcb1330dfa5c9974c
git -C "$theos_dir" submodule update --init --recursive --checkout
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
bash Scripts/verify-source.sh
python3 Tools/compile_ios_sources.py
make -j4 all THEOS="$theos_dir" TARGET=iphone:clang:26.5:15.0 \
  THEOS_PLATFORM_SDK_ROOT="$DEVELOPER_DIR" SYSROOT="$sdk" ISYSROOT="$sdk" \
  TARGET_CODESIGN= messages=yes
xcrun lipo dist/YTKACE.dylib -verify_arch arm64
git rev-parse HEAD
shasum -a 256 dist/YTKACE.dylib
```

Use a fresh toolchain directory for the first build. For repeat builds, verify the pinned checkout and submodule revisions and run the checkout and submodule commands again.

## Integrate and sign the authorized host

Perform these steps in the private host project before building. Keep the host base and the device provisioning profile on your Mac.

1. Set the **Display Name** and **Bundle Name** to **YTNext**, **Version** to **1.0** and **Build** to **1**. Use a distinct bundle ID controlled by your development team, such as `com.example.ytnext.beta` with your own namespace. Use the same ID for subsequent updates. Add an owned **AppIcon** to the host target's asset catalog.
2. Link `dist/YTKACE.dylib` in the host's build phases and embed it in **Frameworks** with **Code Sign On Copy**. Confirm the host runpath includes `@executable_path/Frameworks`. Add the entire `Resources/YTKACE.bundle` to **Copy Bundle Resources** as a bundle. Keep its name and contents unchanged.
3. Create a folder reference named **Licenses** in the private host project, add it to **Copy Bundle Resources**, and put the notices in it using the names below. Keep the matching [FFmpeg source and relink materials](../THIRD_PARTY_NOTICES.md#ytnext-distribution-review) alongside the build record.

| Repository input | Filename inside `Licenses/` |
| --- | --- |
| `LICENSE` | `YTNext-MIT.txt` |
| `THIRD_PARTY_NOTICES.md` | `Third-Party-Notices.md` |
| `Vendor/FFmpeg/COPYING.LGPLv2.1` | `FFmpeg-LGPL-2.1.txt` |
| `Vendor/FFmpeg/COPYING.LGPLv3` | `FFmpeg-LGPL-3.0.txt` |

4. In **Signing & Capabilities**, turn on **Automatically manage signing**, pick your Apple development team and select your connected iPhone as the run destination. Build **Product → Build** for iPhoneOS. Open the built `.app` location from the target’s product in Xcode. This initial packaging path supports a single app with the default development entitlements and default keychain group. Omit optional extensions in the authorized host target. If a capability is essential to the host, verify its provisioning and use the supported Xcode installation path for that host before testing SideStore.
5. For the quickest Apple signing and launch check, enable Developer Mode on the iPhone if prompted, then choose **Product → Run** with your iPhone selected. Apple describes registration and automatic signing in [Distributing apps to your development devices](https://developer.apple.com/documentation/xcode/distributing-apps-to-your-development-devices).

## Create and install the private IPA

From the pinned YTNext checkout on your Mac, insert the exact Xcode app path and the bundle ID chosen above.

```bash
python3 Tools/package_local_beta.py --authorized \
  --app "/absolute/path/to/Xcode/Build/Products/Debug-iphoneos/YTNext.app" \
  --dylib "$PWD/dist/YTKACE.dylib" \
  --bundle-id "com.example.ytnext.beta" --version 1.0 --build 1 \
  --output "$HOME/YTNext-Private/YTNext-1.0-Beta-1.ipa"
shasum -a 256 "$HOME/YTNext-Private/YTNext-1.0-Beta-1.ipa"
```

The packager checks the original Apple development signature, provisioning, the linked arm64 iPhoneOS library, the app metadata, resources, notices and the final ZIP. SideStore performs its own development signing on the iPhone. Validating the supplied app on macOS and installing the resulting IPA are separate checks.

1. Save the IPA privately to the iPhone Files app, for example via AirDrop. If SideStore is absent, set it up using the [SideStore prerequisites](https://docs.sidestore.io/docs/installation/prerequisites) and [installation guide](https://docs.sidestore.io/docs/installation/install.html).
2. Connect LocalDevVPN, open **SideStore → My Apps → +** and choose the IPA. Confirm the new entry is YTNext before launch. Leave the existing YTKACE install in place. If the installation requests replacing YTKACE or clearing a slot, cancel and check the effective bundle ID and signing plan first.
3. Open **YTNext → Settings → System Health**. Record YTNext, host and iOS versions and the installed app identity. Check the expiry shown in SideStore and refresh while the app is still valid, using LocalDevVPN. See [SideStore troubleshooting](https://docs.sidestore.io/docs/troubleshooting/common-issues).

Coexistence requires distinct effective installed bundle IDs, a signing setup that can provision both apps and a free app slot. Account and library continuity between distinct iOS containers require their own test. Keep the existing signing identity and container for upgrades.

## First device acceptance

- [ ] YTNext opens on the iPhone 17 Pro Max. YTKACE still opens separately. Record the iOS version, host version, source commit, IPA SHA-256 and signing route.
- [ ] Complete onboarding. Open Settings and System Health. Repeat five cold launches and five foreground returns.
- [ ] Change a preference, enable Safe Mode for next launch, relaunch, then exit Safe Mode. Confirm the preference persists and recovery stays accessible.
- [ ] Test only authorized playback and host sign-in where supported. On owned media, check Files import, playback and seek, captions, artwork, audio route switching and offline use.
- [ ] Export a settings and media backup, then restore it on the test install. Confirm media and settings survive an ordinary restart and the upgrade/rollback exercise.
- [ ] Check portrait/landscape, light/dark/OLED and supported Liquid Glass, VoiceOver, and one background/foreground cycle during playback. Capture only a redacted diagnostics report if an issue occurs.

Keep the [full device checklist](DEVICE_TESTING.md) for expansion beyond this first acceptance pass.

## Upgrade and rollback

Before updating, export and inspect a settings and media backup in Files outside the app's container. Preserve the approved prior IPA and its matching source and build record. Keep the SideStore account/team and effective installed bundle ID stable for an in-place update. Set a new build number, rebuild and import the new IPA via **My Apps → +**. Reopen the library, check settings and safe mode, and confirm the new version.

For rollback, first try reinstalling the prior approved IPA over the test install using the same signing identity, if the signing tools accept it. If a downgrade is rejected, rebuild the prior approved source with a newer build number and test its compatibility with current data, or use a separate authorized test bundle ID and restore the pre-update backup there. Deleting the app removes its local container. Treat removal as a last resort after independently verifying the backup and a working reinstall path.

The remaining owner action is to identify the exact authorized, buildable host and its integration permissions. Once the beta source commit clears review, build and sign the host on your Mac with your own team and run the iPhone checklist. Keep private binaries, provisioning files, pairing files and Apple credentials off GitHub and out of reports.
