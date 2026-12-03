# YTNext 1.0 Beta 1 · local install

Beta 1 targets the native **YouTube for iOS 21.47.6** app on arm64 iPhones. YTNext is an Objective-C/Objective-C++ library and resource bundle loaded by the authorized host. Compiling YTNext produces a dylib. The private IPA also requires an authorized build of the Google app.

## Authorized host requirements

- Obtain documented Google or applicable rights-holder permission covering the exact 21.47.6 host build, the YTNext integration and the creation, development signing and installation of one private IPA on the test iPhone. Confirm which inherited host integrations, identity changes, assets and network functions are permitted. An installed copy of YouTube or YTKACE and control of an Apple signing account do not confer host modification rights. See [YouTube terms](https://www.youtube.com/t/terms) and the [release gates](../RELEASE_PROCESS.md).
- Obtain a compatible 21.47.6 development app bundle from an authorized source. Record its provenance, original build number and marketing version. A matching version string cannot establish provenance or runtime compatibility. Keep the app and authorization record private.
- The 21.47.6 upstream baseline requires iOS 17 or later. Use a physical iPhone with iOS at least as new as the supplied build's deployment target. The binary integration path requires a clean, unencrypted arm64 iPhoneOS .app, sufficient unused Mach-O load-command space, and an existing @executable_path/Frameworks runpath. Nested code is limited to flat iOS frameworks and dylibs. The beta app uses ordinary Apple development provisioning and excludes nested apps, extensions, symlinks and custom entitlements.
- Keep the MIT, FFmpeg LGPL and third-party notices with the candidate and review approvals for the host artwork and network features. Keep the exact corresponding FFmpeg source, build instructions and verified relink materials for the selected binary before any distribution that requires them. Use the matching dependency version for the IPA. The source kit for 8.1.4 qualifies that candidate and is separate from the checked-in 8.1.2 archives. See the [third-party notices](../THIRD_PARTY_NOTICES.md) and [FFmpeg review](FFMPEG_REVIEW.md).

## Comparison with YTKACE 1.2.0

The pinned [YTKACE baseline](https://github.com/Alzm10/YTNext/commit/2e97fd5ed774b6a0f9ec1e32decc7b5fcb28bec4) advertised 21.47.6 for iOS 17+ and 21.33.6 as its separate iOS 16 build. The native library targets arm64 and can build for iOS 15. The host sets the higher effective minimum for the 21.47.6 IPA.

| Area | YTKACE baseline in Git history | Current local beta |
| --- | --- | --- |
| Build | Theos built rootless and roothide Debian packages. The IPA workflow reused the dylib from the rootless package. The executable integration used Objective-C runtime hooks. | Pinned Theos builds the same dylib interface directly. CI checks source and owned fixtures. |
| Input and assembly | A separate GitHub workflow accepted an already decrypted host IPA URL. The legacy repacker changed the executable load commands, copied the library and bundle, changed selected app metadata and repackaged the result. | A local tool integrates a compatible, rights-holder-authorized binary into a fresh app copy. An Apple development signature is applied in a separate step. The packager validates the integrated and signed app before archiving it locally. |
| Version and identity | The workflow read the host version from its app metadata for the IPA name. The repacker preserved the host versions and bundle ID. | The preflight verifies the original 21.47.6 marketing version and the recorded host build number, with a separate development bundle ID. The YTNext beta label lives in the build record and filename. |
| Signing | The historical workflow used an intermediate `ldid` signature before a compatible installer signed or launched the app. | Apple development signing uses the approved provisioning profile and the matching local Keychain identity. SideStore signs again for the target device. |
| Optional behavior | The repacker removed a migration extension, enabled file sharing and an audio background mode in the plist and could add the Open in YTKACE Safari extension. | Host capabilities come from the approved build and provisioning and are tested individually. The initial app has no extensions. |
| Output | The upstream workflow uploaded a bundled IPA as a GitHub Actions artifact. | The IPA and checksum stay local. No proprietary host or installable beta goes into GitHub Actions. |

The remaining integration gap is the approved 21.47.6 build itself. The host's private interfaces and authorized runtime behavior still need device validation. A host requiring Google-owned app groups, keychain groups, extension entitlements or other signing identities falls outside the present beta profile. Sign-in, casting and any extension-dependent feature need separate validation under the approved authorization and signing scope. Some of these features may be unavailable with a distinct application ID. The new local tool reuses the same load-command editor as the inherited repacker. It keeps the original app untouched and uses the separate Apple development-signing path.

## Local signing and SideStore signing

The current beta packager verifies an Apple development signature and an embedded provisioning profile before creating the IPA. This is a validation rule of this packager. SideStore provisions and signs at installation with the Apple account configured on the iPhone. A separate Mac identity and profile are required for the documented local pre-signing route. A SideStore-first handoff would still require a valid final device signature and provisioned app ID. See the [SideStore FAQ](https://docs.sidestore.io/docs/faq.html).

An already linked app can go straight to validation if it carries the current YTNext library and resource bundle, matching notices, a distinct beta ID, and the expected signature and profile. The clean-host integration command rejects an existing YTKACE library. The preserved library path and install name allow an authorized integrator to retain an already compatible load command. The current validator rejects app extensions. SideStore supports extension signing options, and extension behavior depends on the profile, entitlements, version and available App IDs. Retain or omit extensions only within the approved host integration scope. See [SideStore release notes](https://docs.sidestore.io/docs/release-notes).

## 1. Compile the enhancement

Use Xcode 26.5 build 17F42 with iPhoneOS SDK 23F73, Python 3.10 or newer and Git. Install Xcode from [Apple Developer Downloads](https://developer.apple.com/download/all/), open it once and finish first-launch setup. Keep the checkout separate from the private host files. Replace the commit placeholder below with the approved Beta 1 commit once it is recorded.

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

## 2. Integrate the authorized binary

Use the authorized base as a local .app bundle. An existing app already integrated and development-signed by the authorized provider can go directly to step 4. For the binary path, substitute the exact app path and original build number from your provenance record. Choose a distinct beta identifier owned by your development team.

```bash
host_app="/absolute/private/path/to/AuthorizedYouTube.app"
host_build="AUTHORIZED_HOST_BUILD"
bundle_id="com.example.ytnext.beta"
beta_app="$private_beta/YTNext.app"

python3 Tools/integrate_local_beta.py integrate --authorized \
  --app "$host_app" --dylib "$PWD/dist/YTKACE.dylib" \
  --bundle-id "$bundle_id" --host-build "$host_build" --output "$beta_app"
```

The tool preserves the original binary and its version metadata. It adds the dylib, assets, and exact license notices to the new copy. It rejects encrypted Mach-O files, unexpected nested code, an existing tweak, and missing runpath or header space. If the approved binary fails preflight, ask its provider for a compatible build or an already integrated development build. Confirm permission for use of the base's app icon and any localized branding.

## 3. Apply Apple development signing

Create or obtain an iOS development provisioning profile for the beta app ID, chosen Apple development certificate and registered iPhone. Use the matching Apple Development identity already in your Mac Keychain. Keep provisioning and signing material outside the repository. For Apple setup, see [development provisioning](https://developer.apple.com/help/account/provisioning-profiles/create-a-development-provisioning-profile/) and [Inside Code Signing](https://developer.apple.com/documentation/technotes/tn3125-inside-code-signing-provisioning-profiles).

```bash
security find-identity -v -p codesigning
profile="/absolute/private/path/to/YTNext.mobileprovision"
identity="APPLE_DEVELOPMENT_IDENTITY_HASH"

python3 Tools/integrate_local_beta.py sign --authorized \
  --app "$beta_app" --dylib "$PWD/dist/YTKACE.dylib" \
  --bundle-id "$bundle_id" --host-build "$host_build" \
  --profile "$profile" --identity "$identity"
```

The signing command checks the profile and identity first, then signs nested code and the app copy. It uses the beta app ID and ordinary development entitlements from the approved profile. Features tied to another team's entitlements require an approved compatible build and separate validation.

## 4. Package locally and install through SideStore

Use the signed beta app and the same values from steps 2 and 3.

```bash
python3 Tools/package_local_beta.py --authorized \
  --app "$beta_app" \
  --dylib "$PWD/dist/YTKACE.dylib" \
  --bundle-id "$bundle_id" --host-build "$host_build" \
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
3. After the release gates clear, compile and integrate on your Mac, then sign with the authorized Apple team. Run the local packager command. Move the IPA privately to Files and install using the available SideStore slot. Keep the existing YTKACE install. Record successful separate launches and run the checklist.
