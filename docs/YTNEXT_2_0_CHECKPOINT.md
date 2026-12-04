# YTNext 2.0 private device checkpoint

Select a successful candidate commit from the [source validation record](YTNEXT_2_0_SOURCE_VALIDATION.md). The checkpoint exercises the approved 21.47.6 test host and the existing SideStore identity. Keep the verified RC1 rollback copy, backup exports, signing information and host files outside the checkout.

## Build locally on an authorized Mac

Use the exact authorized, prelinked iPhoneOS 21.47.6 app and its existing compatible extensions. Follow the rights-holder, dependency and signing gates in [Local Beta](LOCAL_BETA.md) and the [release process](../RELEASE_PROCESS.md). Only use a locally available host with documented permission for the chosen integration and private installation. Complete any pending library and media restore before upgrading or downgrading.

Set `YTNEXT_CANDIDATE_SHA` to the full revision from the successful run. Use a clean checkout on the pinned toolchain. Apply the qualified FFmpeg 8.1.4 source and relink kit before compiling when matching the RC1 dependency configuration. Preserve the selected dependency provenance beside the exported binary.

```bash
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
