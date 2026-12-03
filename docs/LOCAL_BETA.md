# YTNext 1.0 Beta 1 · local install

Beta 1 targets the native **YouTube for iOS 21.47.6** app on arm64 iPhones. YTNext is an Objective-C/Objective-C++ library and resource bundle loaded by the authorized host. Compiling YTNext produces a dylib. The private IPA also requires an authorized build of the Google app.

## Authorized host requirements

- Obtain documented Google or applicable rights-holder permission covering the exact 21.47.6 host build, the YTNext integration and the creation, development signing and installation of one private IPA on the test iPhone. Confirm which inherited host integrations, identity changes, assets and network functions are permitted. An installed copy of YouTube or YTKACE and control of an Apple signing account do not confer host modification rights. See [YouTube terms](https://www.youtube.com/t/terms) and the [release gates](../RELEASE_PROCESS.md).
- Obtain the matching Xcode-buildable host project or an approved integration build from the rights holder. Record its provenance, original `CFBundleVersion` and exact 21.47.6 marketing version. The local packager requires an already integrated Apple development-signed `.app`. Its checks are metadata and signature checks. A matching version string cannot establish provenance or runtime compatibility. Keep the project, binary and authorization record private.
- The 21.47.6 upstream baseline requires iOS 17 or later. Use a physical iPhone with iOS at least as new as the supplied build's deployment target. The packager expects arm64 iPhoneOS Mach-O files, an iPhone device family, an unencrypted main executable from the approved development build, and standard development provisioning. The initial packaging path excludes nested apps, extensions, symlinks and custom entitlements.
- Keep the MIT, FFmpeg LGPL and third-party notices with the candidate and review approvals for the host artwork and network features. Keep the exact corresponding FFmpeg source, build instructions and verified relink materials for the selected binary before any distribution that requires them. Use the matching dependency version for the IPA. The source kit for 8.1.4 qualifies that candidate and is separate from the checked-in 8.1.2 archives. See the [third-party notices](../THIRD_PARTY_NOTICES.md) and [FFmpeg review](FFMPEG_REVIEW.md).

## Comparison with YTKACE 1.2.0

The pinned [YTKACE baseline](https://github.com/Alzm10/YTNext/commit/2e97fd5ed774b6a0f9ec1e32decc7b5fcb28bec4) advertised 21.47.6 for iOS 17+ and 21.33.6 as its separate iOS 16 build. The native library targets arm64 and can build for iOS 15. The host sets the higher effective minimum for the 21.47.6 IPA.

| Area | YTKACE baseline in Git history | Current local beta |
| --- | --- | --- |
| Build | Theos built rootless and roothide Debian packages. The IPA workflow reused the dylib from the rootless package. The executable integration used Objective-C runtime hooks. | Pinned Theos builds the same dylib interface directly. CI checks source and owned fixtures. |
| Input and assembly | A separate GitHub workflow accepted an already decrypted host IPA URL. The legacy repacker changed the executable load commands, copied the library and bundle, changed selected app metadata and repackaged the result. | The rights holder or authorized integrator supplies an already linked, signed app. The packager verifies its existing runpath, dylib, resources, license notices, metadata and signature, then archives it locally. |
| Version and identity | The workflow read the host version from its app metadata for the IPA name. The repacker preserved the host versions and bundle ID. | The preflight verifies the original 21.47.6 marketing version and the recorded host build number, with a separate development bundle ID. The YTNext beta label lives in the build record and filename. |
| Signing | The historical workflow used an intermediate `ldid` signature before a compatible installer signed or launched the app. | Standard Xcode development signing is checked before packaging. SideStore signs again for the target device. |
| Optional behavior | The repacker removed a migration extension, enabled file sharing and an audio background mode in the plist and could add the Open in YTKACE Safari extension. | Host capabilities come from the authorized build project and are tested individually. The initial app has no extensions. |
| Output | The upstream workflow uploaded a bundled IPA as a GitHub Actions artifact. | The IPA and checksum stay local. No proprietary host or installable beta goes into GitHub Actions. |

The remaining integration gap is the approved 21.47.6 build itself. The host's private interfaces and authorized runtime behavior still need device validation. A host requiring Google-owned app groups, keychain groups, extension entitlements or other signing identities falls outside the present beta profile. Sign-in, casting and any extension-dependent feature need separate validation under the approved authorization and signing scope. Some of these features may be unavailable with a distinct application ID. The inherited repack scripts are retained for source history and are outside the supported local beta path.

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

1. Set the **Display Name** and **Bundle Name** to **YTNext** if covered by the permission. Keep **Version** at **21.47.6** and preserve the recorded **Build** from the authorized host. YTNext **1.0 Beta 1** identifies the enhancement candidate and the resulting IPA. Use a distinct bundle ID controlled by your development team, such as `com.example.ytnext.beta` with your own namespace. Use the same ID for subsequent updates. Add an owned **AppIcon** to the host target's asset catalog.
2. Link `dist/YTKACE.dylib` in the host's build phases and embed it in **Frameworks** with **Code Sign On Copy**. Confirm the host runpath includes `@executable_path/Frameworks`. Add the entire `Resources/YTKACE.bundle` to **Copy Bundle Resources** as a bundle. Keep its name and contents unchanged.
3. Create a folder reference named **Licenses** in the private host project, add it to **Copy Bundle Resources**, and put the notices in it using the names below. Keep the matching [FFmpeg source and relink materials](FFMPEG_REVIEW.md#corresponding-source-and-relinking) alongside the build record.

| Repository input | Filename inside `Licenses/` |
| --- | --- |
| `LICENSE` | `YTNext-MIT.txt` |
| `THIRD_PARTY_NOTICES.md` | `Third-Party-Notices.md` |
| `Vendor/FFmpeg/COPYING.LGPLv2.1` | `FFmpeg-LGPL-2.1.txt` |
| `Vendor/FFmpeg/COPYING.LGPLv3` | `FFmpeg-LGPL-3.0.txt` |

4. In **Signing & Capabilities**, turn on **Automatically manage signing**, pick your Apple development team and select your connected iPhone as the run destination. Build **Product → Build** for arm64 iPhoneOS. Confirm the deployment target is at least iOS 17 and is supported by the test iPhone. Open the built `.app` location from the target’s product in Xcode. This initial packaging path supports a single app with the default development entitlements and default keychain group. Omit optional extensions in the authorized host target. If a capability is essential to the host, verify its provisioning and use the supported Xcode installation path for that host before testing SideStore.
5. For the quickest Apple signing and launch check, enable Developer Mode on the iPhone if prompted, then choose **Product → Run** with your iPhone selected and an Xcode version that supports its installed iOS. The pinned source toolchain and device support are separate checks. Apple describes registration and automatic signing in [Distributing apps to your development devices](https://developer.apple.com/documentation/xcode/distributing-apps-to-your-development-devices).

## Create and install the private IPA

From the pinned YTNext checkout on your Mac, insert the exact authorized app path, the distinct bundle ID chosen above, and the host build number from its private provenance record.

```bash
python3 Tools/package_local_beta.py --authorized \
  --app "/absolute/path/to/Xcode/Build/Products/Debug-iphoneos/YTNext.app" \
  --dylib "$PWD/dist/YTKACE.dylib" \
  --bundle-id "com.example.ytnext.beta" --host-build "AUTHORIZED_HOST_BUILD" \
  --output "$HOME/YTNext-Private/YTNext-1.0-Beta-1-YouTube-21.47.6.ipa"
shasum -a 256 "$HOME/YTNext-Private/YTNext-1.0-Beta-1-YouTube-21.47.6.ipa"
```

The expected IPA contains one `Payload/YTNext.app` when the input is named `YTNext.app`, with the host executable and Info.plist, `Frameworks/YTKACE.dylib`, `YTKACE.bundle`, `Licenses/` and the applicable development signing files. It prints SHA-256 and refuses to overwrite an existing output. The packager checks the original Apple development signature, provisioning, the linked arm64 iPhoneOS library, the app metadata, resources, notices and the final ZIP. SideStore performs its own development signing on the iPhone. Validating the supplied app on macOS and installing the resulting IPA are separate checks.

1. Save the IPA privately to the iPhone Files app, for example via AirDrop. If SideStore is absent, set it up using the [SideStore prerequisites](https://docs.sidestore.io/docs/installation/prerequisites) and [installation guide](https://docs.sidestore.io/docs/installation/install.html).
2. On Wi-Fi, connect LocalDevVPN and use the paired and trusted SideStore setup with Developer Mode enabled. Open **SideStore → My Apps → +** and choose the IPA. Confirm the new entry is YTNext before launch. Leave the existing YTKACE install in place. If the installation requests replacing YTKACE or clearing a slot, cancel and check the effective bundle ID and signing plan first.
3. Open **YTNext → Settings → System Health**. Record YTNext, host and iOS versions and the installed app identity. Check the expiry shown in SideStore and refresh while the app is still valid, using LocalDevVPN. See [SideStore troubleshooting](https://docs.sidestore.io/docs/troubleshooting/common-issues).

Coexistence requires distinct effective installed bundle IDs after signing, a setup that can provision both apps and a free app slot. SideStore documents a three-app limit for free developer accounts. Check its My Apps screen before installing, including SideStore itself and your existing YTKACE install if signed under that account. Preserve the identity used for the beta if you update it later. Account and library continuity between distinct iOS containers require their own test. Keep the existing signing identity and container for upgrades.

## First device acceptance

- [ ] YTNext opens on the iPhone 17 Pro Max. YTKACE still opens separately. Record the iOS version, host version, source commit, IPA SHA-256 and signing route.
- [ ] Complete onboarding. Open Settings and System Health. Repeat five cold launches and five foreground returns.
- [ ] Change a preference, enable Safe Mode for next launch, relaunch, then exit Safe Mode. Confirm the preference persists and recovery stays accessible.
- [ ] Test only authorized playback and host sign-in where supported. On owned media, check Files import, playback and seek, captions, artwork, audio route switching and offline use.
- [ ] Export a settings and media backup, then restore it on the test install. Confirm media and settings survive an ordinary restart and the upgrade/rollback exercise.
- [ ] Check portrait/landscape, light/dark/OLED and supported Liquid Glass, VoiceOver, and one background/foreground cycle during playback. Capture only a redacted diagnostics report if an issue occurs.

Keep the [full device checklist](DEVICE_TESTING.md) for expansion beyond this first acceptance pass.

## Upgrade and rollback

Before updating, export and inspect a settings and media backup in Files outside the app's container. Preserve the approved prior IPA and its matching source and build record. Keep the SideStore account/team and effective installed bundle ID stable for an in-place update. Record the new YTNext source commit and IPA SHA-256, preserve the host metadata for the same host build, and import the new IPA via **My Apps → +** if SideStore accepts the update. Reopen the library, check settings and safe mode, and confirm the new version.

For rollback, first try reinstalling the prior approved IPA over the test install using the same signing identity, if the signing tools accept it. If a downgrade is rejected, use a separate authorized test bundle ID and restore the pre-update backup there. Confirm compatibility before restoring data into the prior build. Deleting the app removes its local container. Treat removal as a last resort after independently verifying the backup and a working reinstall path.

## Owner steps

1. Obtain the permission and approved 21.47.6 build input described above. Confirm the scope of the build and installed test. If permission or a usable authorized build is unavailable, the proprietary-host work remains blocked. Owned-fixture validation can continue independently.
2. Supply the original build number and deployment target from the private build record. Confirm which host integrations the approval covers, including any essential capabilities. Keep the underlying material private.
3. After the release gates clear, build and sign on the Mac with the authorized Apple team. Run the local packager command. Move the IPA privately to Files and install using the available SideStore slot. Keep the existing YTKACE install. Record successful separate launches and run the checklist.
