# YTNext 2.0 private device checkpoint

The published checkpoint is a development candidate. Record physical results against the exact tested revision before considering a release.

| Gate | Evidence and status |
| --- | --- |
| Checkpoint source | [`91d3b3afed3d7fade49558f39edb93f11d61706c`](https://github.com/Alzm10/YTNext/commit/91d3b3afed3d7fade49558f39edb93f11d61706c) passed iPhoneOS compilation and linking, Theos, and the new owned rollback-pair packaging check in [run 47480520936](https://github.com/Alzm10/YTNext/actions/runs/47480520936). Its app sources, resources and native build inputs match [`422eec9`](https://github.com/Alzm10/YTNext/commit/422eec97d704dac16390d7ae61c04799e4552e7a), which passed the [FFmpeg 8.1.4 candidate iPhoneOS job](https://github.com/Alzm10/YTNext/actions/runs/47478886124/job/145544818049). The later bulk collection change is outside this checkpoint. |
| Toolchain | Xcode 26.5 build `17F42`, iPhoneOS SDK build `23F73`, Theos `8167f59de02fd32cf45b16bfcb1330dfa5c9974c`, arm64 enhancement, and a Theos minimum of iOS 15. The baseline host and synthetic iPhoneOS fixture target iOS 17. |
| Dependency provenance | Routine source builds use the checked-in FFmpeg 8.1.2 archives. A release-equivalent checkpoint uses the pinned FFmpeg 8.1.4 source and matching build scope, corresponding source and relink material. See the [dependency review](FFMPEG_REVIEW.md) and the [matching native qualification and media tests](https://github.com/Alzm10/YTNext/actions/runs/47478886124). |
| Owned artifact | The [owned iPhoneOS link fixture for `91d3b3a`](https://github.com/Alzm10/YTNext/actions/runs/47480520936/artifacts/15916695004) passed ZIP integrity and SHA-256 verification. Its manifest hashes match the three binaries. The ZIP SHA-256 is `9407b8a4aed46984589b12af729f6faba2c42bbcb6561b449591b156c683cf41`. The host and enhancement are arm64, and the support dylib has arm64 and arm64e slices. |
| Backup and rollback | Native regressions cover legacy and current Library Backup archives, merge conflicts, interrupted recovery and rejected Files input. A read-only check of the private RC1 ZIP verified its recorded digest, archive CRCs, host version 21.47.6, SideStore identity `org.ytnext.beta1` and six extensions. Use the same effective bundle ID and SideStore signing team. Keep the rollback archive and pre-update exports outside the app container. |
| Private device IPA | Pending documented permission for the exact host build, its integrations and private signing and installation, plus an authorized Mac and the target phone. The owned fixture is ready for source and linkage qualification. Keep host files, credentials and signing data out of public CI. |

## Build locally on an authorized Mac

Use the exact authorized, prelinked iPhoneOS 21.47.6 app and its existing compatible extensions. Follow the rights-holder, dependency and signing gates in [Local Beta](LOCAL_BETA.md) and the [release process](../RELEASE_PROCESS.md). Only use a locally available host with documented permission for the chosen integration and private installation. Complete any pending library and media restore before upgrading or downgrading.

Use a clean, disposable checkout on the pinned toolchain. Verify the checked-in inputs before replacing the FFmpeg archives with the RC1-equivalent build. Set `YTNEXT_FFMPEG_SOURCE_ARCHIVE` to the pinned FFmpeg 8.1.4 release tarball and `YTNEXT_THEOS` to the pinned checkout from [Local Beta](LOCAL_BETA.md). Set `YTNEXT_AUTHORIZED_APP` to the approved prelinked app and `YTNEXT_RC1_IPA` to the verified private rollback archive. Keep these inputs outside the checkout.

```bash
YTNEXT_CANDIDATE_SHA=91d3b3afed3d7fade49558f39edb93f11d61706c
git checkout --detach "$YTNEXT_CANDIDATE_SHA"
export DEVELOPER_DIR=/Applications/Xcode_26.5.app/Contents/Developer
test "$(xcodebuild -version)" = $'Xcode 26.5\nBuild version 17F42'
test "$(xcrun --sdk iphoneos --show-sdk-build-version)" = 23F73
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
private_dir="$HOME/YTNext-Private"
mkdir -m 700 -p "$private_dir"

test "$(git -C "$YTNEXT_THEOS" rev-parse HEAD)" = 8167f59de02fd32cf45b16bfcb1330dfa5c9974c
bash Scripts/verify-source.sh
short_sha="$(git rev-parse --short HEAD)"
source Scripts/ffmpeg-release.sh
bash Scripts/prepare-ffmpeg-relink-sources.sh "$YTNEXT_FFMPEG_SOURCE_ARCHIVE" \
  "$private_dir/YTNext-$short_sha-FFmpeg-relink.tar.gz"
mkdir -p .build/ffmpeg
cp "$YTNEXT_FFMPEG_SOURCE_ARCHIVE" ".build/ffmpeg/ffmpeg-$ffmpeg_candidate_version.tar.xz"
THEOS="$YTNEXT_THEOS" SDK="$sdk" FFMPEG_MIN_IOS=15.0 \
  FFMPEG_VERSION="$ffmpeg_candidate_version" FFMPEG_SHA256="$ffmpeg_candidate_sha256" \
  bash Scripts/build-ffmpeg.sh

YTNEXT_SOURCE_REVISION="$(git rev-parse HEAD)" python3 Tools/compile_ios_sources.py
make -j4 all THEOS="$YTNEXT_THEOS" TARGET=iphone:clang:26.5:15.0 \
  THEOS_PLATFORM_SDK_ROOT="$DEVELOPER_DIR" SYSROOT="$sdk" ISYSROOT="$sdk" \
  TARGET_CODESIGN= YTNEXT_SOURCE_REVISION="$(git rev-parse HEAD)" messages=yes
xcrun lipo dist/YTKACE.dylib -verify_arch arm64
shasum -a 256 dist/YTKACE.dylib Vendor/FFmpeg/lib/lib{avformat,avcodec,avutil,swscale}.a \
  > "$private_dir/YTNext-$short_sha-build-inputs.sha256"

checkpoint="$private_dir/YTNext-2.0-Checkpoint-$short_sha.ipa"
python3 Tools/package_local_beta.py --authorized \
  --app "$YTNEXT_AUTHORIZED_APP" --dylib "$PWD/dist/YTKACE.dylib" \
  --bundle-id org.ytnext.beta1 --host-build 21.47.6 --output "$checkpoint" \
  --rollback-ipa "$YTNEXT_RC1_IPA" \
  --rollback-sha256 13b96a2822fe90c6f477d633612ce5a40e758d88d06c3131e9311ecffed7eeaf
(cd "$private_dir" && shasum -a 256 -c "$(basename "$checkpoint").sha256")
```

Before writing the candidate and its checksum, the exporter compares the staged host identity, versions, deployment target and extension identities with the checksum-verified rollback. Confirm the effective SideStore identity and signing team on the phone during installation and rollback.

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
