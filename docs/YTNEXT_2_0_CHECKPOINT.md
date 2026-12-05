# YTNext 2.0 private device checkpoint

The published checkpoint is a development candidate. Record physical results against the exact tested revision before considering a release.

| Gate | Evidence and status |
| --- | --- |
| Validated source | [`422eec97d704dac16390d7ae61c04799e4552e7a`](https://github.com/Alzm10/YTNext/commit/422eec97d704dac16390d7ae61c04799e4552e7a) passed the [candidate iPhoneOS job](https://github.com/Alzm10/YTNext/actions/runs/47478886124/job/145544818049), including compile/link, Theos, owned packaging, native regression tests and Clang analysis. The exact upstream baseline matrix job for this run was still pending when the checkpoint was recorded. The [preceding run](https://github.com/Alzm10/YTNext/actions/runs/47478705488) passed that same pinned upstream baseline. |
| Toolchain | Xcode 26.5 build `17F42`, iPhoneOS SDK build `23F73`, Theos `8167f59de02fd32cf45b16bfcb1330dfa5c9974c`, arm64 enhancement, and a Theos minimum of iOS 15. The baseline host and synthetic iPhoneOS fixture target iOS 17. |
| Dependency provenance | Routine source builds use the checked-in FFmpeg 8.1.2 archives. A release-equivalent checkpoint uses the pinned FFmpeg 8.1.4 source and matching build scope, corresponding source and relink material. See the [dependency review](FFMPEG_REVIEW.md) and the [matching native qualification and media tests](https://github.com/Alzm10/YTNext/actions/runs/47478886124). |
| Owned artifact | The [owned iPhoneOS link fixture](https://github.com/Alzm10/YTNext/actions/runs/47478886124/artifacts/15914974524) passed ZIP integrity and SHA-256 verification. Its manifest hashes match the three binaries. The host and enhancement are arm64, and the support dylib has arm64 and arm64e slices. All four slices declare iPhoneOS 17 and the iPhoneOS 26.5 SDK. The ZIP SHA-256 is `c1c7104604215e7b31ec3d4741f51f99a52ad2be80fcea86ce79060c1397b1fe`. |
| Backup and rollback | Native regressions cover legacy and current Library Backup archives, merge conflicts, interrupted recovery and rejected Files input. A read-only check of the private RC1 ZIP verified its recorded digest, archive CRCs, host version 21.47.6, SideStore identity `org.ytnext.beta1` and six extensions. Use the same effective bundle ID and SideStore signing team. Keep the rollback archive and pre-update exports outside the app container. |
| Private device IPA | Pending documented permission for the exact host build, its integrations and private signing and installation, plus an authorized Mac and the target phone. The owned fixture is ready for source and linkage qualification. Keep host files, credentials and signing data out of public CI. |

## Build locally on an authorized Mac

Use the exact authorized, prelinked iPhoneOS 21.47.6 app and its existing compatible extensions. Follow the rights-holder, dependency and signing gates in [Local Beta](LOCAL_BETA.md) and the [release process](../RELEASE_PROCESS.md). Only use a locally available host with documented permission for the chosen integration and private installation. Complete any pending library and media restore before upgrading or downgrading.

Set `YTNEXT_CANDIDATE_SHA` to the full validated source SHA recorded above. Use a clean checkout on the pinned toolchain. Apply the qualified FFmpeg 8.1.4 source and relink kit before compiling when matching the RC1 dependency configuration. Preserve the selected dependency provenance beside the exported binary.

```bash
YTNEXT_CANDIDATE_SHA=422eec97d704dac16390d7ae61c04799e4552e7a
git checkout --detach "$YTNEXT_CANDIDATE_SHA"
export DEVELOPER_DIR=/Applications/Xcode_26.5.app/Contents/Developer
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-build-version
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
private_dir="$HOME/YTNext-Private"
mkdir -m 700 -p "$private_dir"

# Set YTNEXT_THEOS to the pinned checkout from the Local Beta guide.
test "$(git -C "$YTNEXT_THEOS" rev-parse HEAD)" = 8167f59de02fd32cf45b16bfcb1330dfa5c9974c
bash Scripts/verify-source.sh
YTNEXT_SOURCE_REVISION="$(git rev-parse HEAD)" python3 Tools/compile_ios_sources.py
make -j4 all THEOS="$YTNEXT_THEOS" TARGET=iphone:clang:26.5:15.0 \
  THEOS_PLATFORM_SDK_ROOT="$DEVELOPER_DIR" SYSROOT="$sdk" ISYSROOT="$sdk" \
  TARGET_CODESIGN= YTNEXT_SOURCE_REVISION="$(git rev-parse HEAD)" messages=yes
xcrun lipo dist/YTKACE.dylib -verify_arch arm64
shasum -a 256 dist/YTKACE.dylib

# Set YTNEXT_AUTHORIZED_APP to the approved prelinked .app, outside the checkout.
short_sha="$(git rev-parse --short HEAD)"
checkpoint="$private_dir/YTNext-2.0-Checkpoint-$short_sha.ipa"
python3 Tools/package_local_beta.py --authorized \
  --app "$YTNEXT_AUTHORIZED_APP" --dylib "$PWD/dist/YTKACE.dylib" \
  --bundle-id org.ytnext.beta1 --host-build 21.47.6 --output "$checkpoint"
(cd "$private_dir" && shasum -a 256 -c "$(basename "$checkpoint").sha256")
```

The synthetic owned link fixture from CI can be used to inspect the device architecture and link surface before working with host files. It is separate from the locally built enhancement and the device package. The temporary packaging fixture and provisioning placeholders remain in CI.

## Recovery and rollback

Before an update, open the legacy settings and media ZIP, the bookmark JSON and the Library Backup from Files on a separate copy. Confirm each export is readable and check the expected record counts. Keep Saved Study in its own Library Backup as well if it contains data you want to retain. Keep the checksum-matched RC1 archive available separately.

If a restore is interrupted, relaunch and let recovery reach a terminal state before attempting another import. Check System Health and save the redacted diagnostic if recovery is still pending. Retain the pre-update exports and recovery workspace for review. For rollback, install the verified RC1 copy using the same effective bundle ID and signing team if SideStore accepts the downgrade. If SideStore requests app removal or a different signer, stop and verify an authorized recovery install and the backups before touching the current container.

## Acceptance on the iPhone

Record the candidate SHA, host build, iOS version, SideStore signer and package checksum privately. Record each result as Pass, Fail or Blocked. Prioritize rows 1 and 10 before exploratory checks.

| Order | Area | Evidence to capture |
| ---: | --- | --- |
| 1 | Upgrade and continuity | Export settings and media, bookmark JSON, and Library Backup to Files. Update in place with the same SideStore account. Check cold launch, relaunch, Google sign-in, settings, bookmark counts and owned media. Confirm the original YTKACE opens independently. |
| 2 | Control Center and recovery | Use the gear, all three dashboard modes, search and Player Studio. Verify System Health reports the candidate revision, host build and linked FFmpeg. Disable an optional module next launch, then exercise Safe Mode and normal recovery. |
| 3 | Host playback | Change a verified channel starting rate and switch videos rapidly. Check that stale callbacks cannot change a replacement video. Verify Shorts, channel, profile and global precedence. |
| 4 | Owned local video | Use A–B repeat, precision scrubbing, embedded chapters, paused frame stepping, gesture reset and an SRT or VTT sidecar. Switch tracks and verify old captions and commands cannot affect the new item. |
| 5 | Audio, timers and routes | Check interruption, manual pause, headphones, local audio and video, lock-screen metadata, queue, seek, countdown, end of track and end of chapter. Include screen lock, pause, remapping and cancel. |
| 6 | Profiles and Home | Favorite, duplicate and switch profiles. Test temporary profiles, channel exceptions, durations, rule previews, temporary topic mute and reveal. Unknown or unrelated content should remain outside rule application. |
| 7 | Personal Library and offline study | Search notes, settings and owned files. Exercise collections, tags, favorites, Continue Watching, Study Cards and caption evidence. Verify each timestamp and saved note. |
| 8 | Optional Intelligence | Use an owned transcript and a separately authorized restricted API key. Review the disclosed destination and full request, cancel once before sending, then verify a live result, missing-evidence handling, citation accuracy and save. Keep the key and response out of reports. |
| 9 | Backup and usability | Import an owned Library Backup, compare duplicate and relation handling, then test interruption and concrete recovery. Exercise VoiceOver, large Dynamic Type, landscape and light/dark appearance. |
| 10 | Rollback | Close and reopen after any pending recovery. Restore the verified RC1 through the same SideStore identity. Recheck sign-in, settings, bookmarks, media and coexistence. |

See the [full continuation device checks](YTNEXT_2_0_VALIDATION.md) for additional regression cases.
