# YTNext 2.0 private device checkpoint

The published checkpoint is a development candidate. Record physical results against the exact tested revision before considering a release.

| Gate | Evidence and status |
| --- | --- |
| Checkpoint source | [`568e594b45028dd6ba792547cd25304d90509dbe`](https://github.com/Alzm10/YTNext/commit/568e594b45028dd6ba792547cd25304d90509dbe) includes the paired rollback exporter, bulk collections and Library Recovery retry. [Run 47527145771](https://github.com/Alzm10/YTNext/actions/runs/47527145771) passed iPhoneOS compilation and linking, Theos, the FFmpeg 8.1.4 iPhoneOS rebuild and generated-media tests, and the owned rollback-pair and backup recovery fixtures. |
| Toolchain | Xcode 26.5 build `17F42`, iPhoneOS SDK build `23F73`, Theos `8167f59de02fd32cf45b16bfcb1330dfa5c9974c`, arm64 enhancement, and a Theos minimum of iOS 15. The baseline host and synthetic iPhoneOS fixture target iOS 17. |
| Dependency provenance | Routine source builds use the checked-in FFmpeg 8.1.2 archives. A release-equivalent checkpoint uses the pinned FFmpeg 8.1.4 source and matching build scope, corresponding source and relink material. See the [dependency review](FFMPEG_REVIEW.md) and the [matching native qualification and media tests](https://github.com/Alzm10/YTNext/actions/runs/47527145771). |
| Owned artifact | The [owned iPhoneOS link fixture for `568e594`](https://github.com/Alzm10/YTNext/actions/runs/47527145771/artifacts/15935184396) passed ZIP integrity and SHA-256 verification. Its manifest hashes match all three binaries. The ZIP SHA-256 is `9b369307c3145f60090b159fa38abad3a368493ab0636e4f9a72f70cb8a0fbe1`. The host and enhancement are arm64. The support dylib has arm64 and arm64e slices. |
| Backup and rollback | Native regressions cover legacy and current Library Backup archives, merge conflicts, interrupted recovery and rejected Files input. A read-only check of the private RC1 ZIP verified its recorded digest, archive CRCs, host version 21.47.6, SideStore identity `org.ytnext.beta1` and six extensions. Use the same effective bundle ID and SideStore signing team. Keep the rollback archive and pre-update exports outside the app container. |
| Private device IPA | Pending documented permission for the exact host build, its integrations and private signing and installation, plus an authorized Mac and the target phone. The owned fixture is ready for source and linkage qualification. Keep host files, credentials and signing data out of public CI. |

## Private packaging prerequisites

- Available. The exact enhancement source, five passing CI jobs and owned linkage evidence. The private RC1 rollback archive is checksum-verified. Record the checksum of any new IPA only after a successful authorized export.
- Required from the owner. Make an approved prelinked 21.47.6 iPhoneOS app and written authorization for the exact host, integrations and private signing and installation available on a private Mac. Confirm that the approved app can retain the six extension identities and that SideStore uses the existing account and signing team. The approved app must pass the current extension and entitlement checks. Keep the host, authorization record and signing material off GitHub.
- Required on the Mac. Xcode 26.5 build 17F42, iPhoneOS SDK 23F73, pinned Theos, Python 3.11 or later and the checksum-pinned FFmpeg 8.1.4 release source. Build the arm64 enhancement and keep its hashes and matching FFmpeg source and relink materials beside the private output. The current Linux workspace has no Apple build or signing tools.
- Authorization review. Match permitted use against the inherited controls, host assets and service/data terms in the [feature matrix](../FEATURE_MATRIX.md) and [notices](../THIRD_PARTY_NOTICES.md). Preserve the four unpublished branches until the affected changes receive a reviewed resolution.

## Build locally on an authorized Mac

Use the exact authorized, prelinked iPhoneOS 21.47.6 app and its existing compatible extensions. Follow the rights-holder, dependency and signing gates in [Local Beta](LOCAL_BETA.md) and the [release process](../RELEASE_PROCESS.md). Only use a locally available host with documented permission for the chosen integration and private installation. Complete any pending library and media restore before upgrading or downgrading.

Use a clean, disposable checkout on the pinned toolchain. Verify the checked-in inputs before replacing the FFmpeg archives with the RC1-equivalent build. Set `YTNEXT_FFMPEG_SOURCE_ARCHIVE` to the pinned FFmpeg 8.1.4 release tarball and `YTNEXT_THEOS` to the pinned checkout from [Local Beta](LOCAL_BETA.md). Set `YTNEXT_AUTHORIZED_APP` to the approved prelinked app and `YTNEXT_RC1_IPA` to the verified private rollback archive. Keep these inputs outside the checkout.

```bash
(
set -euo pipefail
YTNEXT_CANDIDATE_SHA=568e594b45028dd6ba792547cd25304d90509dbe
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
)
```

Before writing the candidate and its checksum, the exporter compares the staged host identity, versions, deployment target and extension identities with the checksum-verified rollback. Confirm the effective SideStore identity and signing team on the phone during installation and rollback.

The synthetic owned link fixture from CI can be used to inspect the device architecture and link surface before working with host files. It is separate from the locally built enhancement and the device package. The temporary packaging fixture and provisioning placeholders remain in CI.

## Recovery and rollback

Before an update, open the legacy settings and media ZIP, the bookmark JSON and the Library Backup from Files on a separate copy. Confirm each export is readable and check the expected record counts. Keep Saved Study in its own Library Backup as well if it contains data you want to retain. Keep the checksum-matched RC1 archive available separately.

If a restore is interrupted, relaunch and let recovery reach a terminal state before attempting another import. If Library Backup shows a pending recovery, choose **Retry Library Recovery**. Check System Health and save the redacted diagnostic if recovery still needs attention. Retain the pre-update exports and recovery workspace for review. For rollback, install the verified RC1 copy using the same effective bundle ID and signing team if SideStore accepts the downgrade. If SideStore requests app removal or a different signer, stop and verify an authorized recovery install and the backups before touching the current container.

## Acceptance on the iPhone

Record the candidate SHA, IPA SHA-256, host build, iOS version and effective SideStore identity privately. Record **Pass**, **Fail** or **Blocked** with evidence for each item. Every item below awaits a 2.0 device run.

### Essential upgrade gates

1. **Installation continuity.** Before installing, verify the RC1 SHA-256 and readable exports outside the app container for settings/media, bookmark JSON and Library Backup with Saved Study. Record baseline counts. Update in place with the same SideStore signing team and effective app identity. Verify host 21.47.6 and the six compatible extensions. Stop if SideStore asks to delete the app or change the signer or identity.
2. **Cold launch and relaunch.** Open after installation, then force-close and reopen. Play an authorized video.
3. **Google account.** Verify the original session survives the update and relaunch.
4. **Settings and bookmarks.** Compare prior settings, bookmark counts, notes and timestamps with the baseline.
5. **Local media.** Compare the owned media inventory and open representative files.

### Feature acceptance

6. **Control Center and System Health.** Test the gear and settings search. Verify revision, host, FFmpeg, startup status and Safe Mode recovery.
7. **Viewing Profiles.** Activate and duplicate a profile. Exercise temporary activation and confirm the prior selection returns.
8. **Content Control.** Preview a rule and channel exception. Check Home-only scope and temporary reveal after refreshing.
9. **Player Studio.** Check local speed, A–B repeat, scrubbing, chapters and paused frame stepping on supported media.
10. **Gestures and captions.** Test a remapped local gesture and owned sidecar captions. Switch items and check for stale effects.
11. **Sleep timers.** Test countdown, cancellation, screen lock and end-of-track or chapter on owned media.
12. **Personal Library.** Search existing notes and files, then verify favorites, tags and Continue Watching.
13. **Bulk collections.** Assign and clear a collection for multiple items. Confirm each keeps its tags and favorite status.
14. **Offline comparison.** In airplane mode, compare a phrase across two owned saved transcripts. Check each side's cue count and timestamps.
15. **Saved Study.** Reopen saved captions and an existing insight offline. Check source quotes, times and copy behavior.
16. **Optional live Intelligence.** With separate authorization and a restricted key entered on the iPhone, use owned captions to test consent, a grounded answer and a missing-evidence result. Keep the key and response out of the report.
17. **Library Backup.** Export and validate in Files, preview a selective merge and repeat the import to check duplicate handling.
18. **Interrupted recovery.** Use owned fixture data and verified exports. Exercise Retry Library Recovery and verify the restored snapshot before another merge.
19. **Lock-screen and audio.** Check artwork, scrubber, queue, an audio route change and interruption recovery across track switches.
20. **Accessibility.** Check VoiceOver, largest Dynamic Type, Reduce Motion, light and dark appearance, and landscape where supported.

### Essential coexistence and rollback gates

21. **YTKACE coexistence.** Verify the original YTKACE opens independently before updating, after the update and after rollback.
22. **RC1 rollback.** On the same effective SideStore identity and team, reinstall the checksum-matched 1.0 RC1 if SideStore accepts the downgrade in place. Check launch, Google session, settings, bookmarks, owned media and YTKACE again. Keep exports and the installed container intact if the downgrade is rejected. Stop and record the error.

Run gates 1–5 and 21–22 first. After passing the rollback rehearsal, reinstall the checkpoint in place before the remaining feature checks. Optional exploratory coverage includes additional iPad layouts and audio accessories. See the [full continuation device checks](YTNEXT_2_0_VALIDATION.md) for detail.
