# YTNext 1.0 Beta 1 · local install

Beta 1 targets the native **YouTube for iOS 21.47.6** app on arm64 iPhones. YTNext is an Objective-C/Objective-C++ library and resource bundle loaded by the authorized host. Compiling YTNext produces a dylib. The private IPA also requires an authorized build of the Google app.

## Authorized host requirements

- Obtain documented Google or applicable rights-holder permission covering the exact 21.47.6 host build, the YTNext integration and the creation, development signing and installation of one private IPA on the test iPhone. Confirm which inherited host integrations, identity changes, assets and network functions are permitted. An installed copy of YouTube or YTKACE and control of an Apple signing account do not confer host modification rights. See [YouTube terms](https://www.youtube.com/t/terms) and the [release gates](../RELEASE_PROCESS.md).
- Obtain a compatible 21.47.6 development app bundle from an authorized source. Record its provenance, original build number and marketing version. A matching version string cannot establish provenance or runtime compatibility. Keep the app and authorization record private.
- The 21.47.6 upstream baseline requires iOS 17 or later. Use a physical iPhone with iOS at least as new as the supplied build's deployment target. Use a local, unencrypted iPhoneOS app bundle with an arm64 slice. Compatible arm64e slices may be present and are checked separately. Use an app bundle with an existing @executable_path/Frameworks runpath. A prelinked app can use the SideStore export directly. A clean host needs enough Mach-O load-command space for the separate integration step. The SideStore export accepts compatible extensions in PlugIns and flat frameworks and dylibs in Frameworks.
- Keep the MIT, FFmpeg LGPL and third-party notices with the candidate and review approvals for the host artwork and network features. Keep the exact corresponding FFmpeg source, build instructions and verified relink materials for the selected binary before any distribution that requires them. Use the matching dependency version for the IPA. The source kit for 8.1.4 qualifies that candidate and is separate from the checked-in 8.1.2 archives. See the [third-party notices](../THIRD_PARTY_NOTICES.md) and [FFmpeg review](FFMPEG_REVIEW.md).

## Comparison with YTKACE 1.2.0

The pinned [YTKACE baseline](https://github.com/Alzm10/YTNext/commit/2e97fd5ed774b6a0f9ec1e32decc7b5fcb28bec4) advertised 21.47.6 for iOS 17+ and 21.33.6 as its separate iOS 16 build. The native library targets arm64 and can build for iOS 15. The host sets the higher effective minimum for the 21.47.6 IPA.

| Area | YTKACE baseline in Git history | Current local beta |
| --- | --- | --- |
| Build | Theos built rootless and roothide Debian packages. The IPA workflow reused the dylib from the rootless package. The executable integration used Objective-C runtime hooks. | Pinned Theos builds the same dylib interface directly. CI checks source and owned fixtures. |
| Input and assembly | A separate GitHub workflow accepted an already decrypted host IPA URL. The legacy repacker changed the executable load commands, copied the library and bundle, changed selected app metadata and repackaged the result. | The SideStore exporter stages a copy of a compatible prelinked app and replaces the enhancement, matching resources and notices. A clean app can be integrated separately. |
| Version and identity | The workflow read the host version from its app metadata for the IPA name. The repacker preserved the host versions and bundle ID. | The preflight verifies the original 21.47.6 marketing version and the recorded host build number, with a separate development bundle ID. The YTNext beta label lives in the build record and filename. |
| Signing | The historical workflow used an intermediate `ldid` signature before a compatible installer signed or launched the app. | SideStore is the default device signer. The local export uses staging signatures and omits embedded profiles. Apple development pre-signing remains available as an alternative. |
| Optional behavior | The repacker removed a migration extension, enabled file sharing and an audio background mode in the plist and could add the Open in YTKACE Safari extension. | SideStore export retains compatible PlugIns extensions, checks their metadata and requested entitlements, and updates their bundle IDs with the host ID. |
| Output | The upstream workflow uploaded a bundled IPA as a GitHub Actions artifact. | The IPA and checksum stay local. No proprietary host or installable beta goes into GitHub Actions. |

The [Beta 1 device record](BETA_1_VALIDATION.md) covers an owner-reported smoke test on one iPhone. An app or extension that depends on another team's app groups, nondefault keychain groups or other unverified entitlements needs an approved compatible build. Review allowed runtime integrations with the rights holder.

## 1. Compile the enhancement

Use Xcode 26.5 build 17F42 with iPhoneOS SDK 23F73, Python 3.10 or newer and Git. Install Xcode from [Apple Developer Downloads](https://developer.apple.com/download/all/), open it once and finish first-launch setup. Keep the checkout separate from the private host files. The tag identifies the Beta 1 source. This is the pinned macOS verification toolchain. The [build record](BETA_1_VALIDATION.md) identifies the configuration of the device-tested binary.

```bash
git clone --branch develop https://github.com/Alzm10/YTNext.git
cd YTNext
git checkout --detach v1.0.0-beta.1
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

## 2. Export for SideStore

For a compatible, already linked 21.47.6 app, run one command after compiling. Use an authorized, unpacked .app with an existing load of @rpath/YTKACE.dylib. Use the original build number from its provenance record and a distinct beta identifier you can provision through SideStore.

```bash
python3 Tools/package_local_beta.py --authorized \
  --app "/absolute/private/path/to/AuthorizedYouTube.app" \
  --dylib "$PWD/dist/YTKACE.dylib" \
  --bundle-id "com.example.ytnext.beta" --host-build "21.47.6"
```

The default output is YTNext-1.0-Beta-1-YouTube-21.47.6.ipa and its .ipa.sha256 companion in $HOME/YTNext-Private. The exporter checks arm64, iPhoneOS, host version and build, load path and matching resource and license bytes. It copies the input, refreshes the enhancement and notices, remaps IDs and seals the staged payload without using an Apple Development identity. It omits prior embedded profiles so SideStore can provision the app for the target device.

The exporter retains top-level PlugIns extensions with matching parent identifiers and versions, a supported deployment target, valid device executables, and ordinary signing entitlements. It stops on unsupported extensions or capabilities. The local check does not establish whether SideStore can provision every compatible extension on your account. See the [SideStore release notes](https://docs.sidestore.io/docs/release-notes).

### If the authorized base is a clean app

Run the binary integrator first, then use the resulting YTNext.app in the export command above. This existing clean-host command accepts hosts without extensions.

```bash
python3 Tools/integrate_local_beta.py integrate --authorized \
  --app "/absolute/private/path/to/AuthorizedYouTube.app" \
  --dylib "$PWD/dist/YTKACE.dylib" \
  --bundle-id "com.example.ytnext.beta" --host-build "21.47.6" \
  --output "$HOME/YTNext-Private/YTNext.app"
```

### Optional Apple development pre-signing

The existing local signing path supports an integrated app without extensions. Use a development profile matching the chosen app ID, Apple Development identity and iPhone. Package the signed app using the same export command with --signing development. An already-integrated app from the authorized provider can use that flag directly once it has the same YTNext library, resources, notices and the required Apple development signature and profile. See [Apple development provisioning](https://developer.apple.com/help/account/provisioning-profiles/create-a-development-provisioning-profile/).

```bash
python3 Tools/integrate_local_beta.py sign --authorized \
  --app "$HOME/YTNext-Private/YTNext.app" --dylib "$PWD/dist/YTKACE.dylib" \
  --bundle-id "com.example.ytnext.beta" --host-build "21.47.6" \
  --profile "/absolute/private/path/to/YTNext.mobileprovision" \
  --identity "APPLE_DEVELOPMENT_IDENTITY_HASH"
```

## 3. Install through SideStore

Verify the checksum from the private folder with shasum -a 256 -c YTNext-1.0-Beta-1-YouTube-21.47.6.ipa.sha256, then move the IPA privately to Files on the iPhone. Use your paired and trusted SideStore setup with Developer Mode, Wi-Fi and LocalDevVPN, then open **SideStore → My Apps → +** and choose the IPA. SideStore performs valid Apple development signing for the target device. See the [SideStore FAQ](https://docs.sidestore.io/docs/faq) and [installation guide](https://docs.sidestore.io/docs/installation/install.html).

Coexistence with YTKACE requires distinct effective bundle IDs after signing and an available app slot. Cancel the installation if it requests replacing YTKACE. Keep the same installed identity for upgrades and check SideStore's expiry for refreshes.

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
3. After the release gates clear, compile and export on your Mac. Move the IPA privately to Files and let SideStore sign it. Keep the existing YTKACE install. Record successful separate launches and run the checklist.
