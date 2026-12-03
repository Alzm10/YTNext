# YTNext 1.0 RC1 validation

RC1 targets YouTube for iOS 21.47.6 on the existing SideStore identity `org.ytnext.beta1`. The [Beta 5 record](BETA_5_VALIDATION.md) preserves the earlier artifact, exact build and 29 owner-reported passes. Save both the settings and media ZIP and the separate bookmark JSON before an in-place update or rollback.

## Build evidence

| Item | Recorded value |
| --- | --- |
| Exact enhancement revision | [`65f8ecfebf3f0da83b8ce19c6086150df7ff5b8f`](https://github.com/Alzm10/YTNext/commit/65f8ecfebf3f0da83b8ce19c6086150df7ff5b8f) |
| Private build | Debian Clang and LLD 19.1.7, Theos iPhoneOS 16.5 SDK archive with Mach-O SDK field 16.4, Clang `-O2`, arm64 target, iOS 15.0 library deployment target and iOS 17.0 host minimum. Compiled 124 translation units and linked both the dylib and Safari extension. The private IPA retains the verified Beta 5 extension binaries. |
| Selected dependency | FFmpeg 8.1.4 release archive verified against `8155bdaf6640bfcec206d543a152832d1737a225eb64edf7d9e4f912f0f04bac`. Rebuilt all four archives with the existing component options. The private SBOM records the archive digests. |
| Staging and identity | Read-only Beta 5 inspection and SHA-256 verification, `org.ytnext.beta1`, original host and extension metadata, matching YTNext resources and six retained extensions. rcodesign 0.29.0 applied ad hoc staging seals. SideStore provides the final Apple signing. |
| Archive verification | ZIP CRC scan, 13,417 members, ten arm64-compatible Mach-O files, original host code-section hashes, signature page hashes, resource seals and a second rollback hash check passed. |
| Staged enhancement SHA-256 | `2d4c1010974fcd49631915fe8123600de15ee5280c20fdd7c1dd4fdfbe0038ea` |
| IPA | `YTNext-1.0-RC1-YouTube-21.47.6.ipa`, 142,970,601 bytes |
| IPA SHA-256 | `13b96a2822fe90c6f477d633612ce5a40e758d88d06c3131e9311ecffed7eeaf` |
| Device evidence | Pending for RC1. Beta 5 remains the device-verified private rollback. |

All five jobs in [source-only run 47127476126](https://github.com/Alzm10/YTNext/actions/runs/47127476126) passed on the exact enhancement revision. These cover the portable suite and supply-chain checks, pinned upstream and candidate compilation and linking, Theos, the FFmpeg 8.1.4 relink qualification, Apple Clang analysis, owned iOS packaging, and the native regression fixtures. The local portable suite passed 20 Python tests and skipped two Apple-only cases. The native run passed the macOS packaging fixture. The generated media fixtures passed MP4 remux and decode, JPEG scaling, Matroska captions and AVIF checks. The source-only tags `v1.0.0-beta.5` and `v1.0.0-rc.1` identify the exact enhancement builds.

### Rebuild locally

Use the matching FFmpeg relink kit and the [established Mac packaging procedure](LOCAL_BETA.md). Start with the exact revision above and the checksum-verified FFmpeg 8.1.4 archive. Follow the kit’s `BUILD.txt` to rebuild the four static archives in an isolated checkout. Compile the enhancement on the pinned Xcode and Theos toolchain, checking System Health's linked dependency reports 8.1.4. With the authorized, prelinked app base outside the checkout, retain its existing SideStore identity and use the output flag with the RC1 filename.

```bash
python3 Tools/package_local_beta.py --authorized \
  --app "/absolute/private/path/to/AuthorizedYouTube.app" \
  --dylib "$PWD/dist/YTKACE.dylib" \
  --bundle-id org.ytnext.beta1 --host-build 21.47.6 \
  --output "$HOME/YTNext-Private/YTNext-1.0-RC1-YouTube-21.47.6.ipa"
```

The supplied private IPA uses the Linux arm64 cross-build and staging route verified on the earlier betas. A local Xcode and SideStore build can produce a different checksum. Keep the generated checksum paired with its IPA.

## Changes since Beta 5

- The settings dashboard, search results and ordinary Player Studio rows support larger text. Settings switches expose their title and description to assistive technology.
- Home Filters supports channel exceptions for title matches, including whole-word mode. The adapter still acts on recognized Home video cards. Rules and exceptions stay in the existing local preference.
- Bookmark Manager can sort its video groups by title. Note editing, schema-1 JSON and the existing paths remain compatible.
- The Transcript button can browse a selected caption track, search it locally, copy one line and seek to a timestamp when the current video and seek interface are confirmed. The browser uses the existing user-initiated caption endpoint. YTNext creates no saved transcript and adds no AI provider.
- Playback speed changes check host method signatures. A failed write no longer updates the displayed or persisted speed. Repeated identical rates skip defaults writes. The settings stepper no longer retains its owning cell.
- The local library thumbnail cache has a 128-entry target and a 32 MiB image-cost target. Reused cells reset old artwork and pending metadata operations are cancelled when the library controller is released.

Compared with pinned YTKACE 1.2.0, the fork adds launch recovery and System Health, preferences organization, transactional settings and media restore, local timestamp bookmarks, scoped local Home Filters, and a source-only CI workflow. The key additions over Beta 5 are listed above. [Pinned upstream source](https://github.com/Alzm10/YTNext/commit/2e97fd5ed774b6a0f9ec1e32decc7b5fcb28bec4)

## Performance and upstream review

YouSpeed's dedicated speed control and YTLite's grouped player customization provide comparison points. YTNext keeps the speed overlay shortcuts and existing gestures, and improves the reliability of the current controls. No external code was incorporated. [YouSpeed](https://github.com/PoomSmart/YouSpeed) · [YTLite](https://github.com/dayanch96/YTLite) · [YTKACE](https://github.com/itzzace/ytkace)

| Audited surface | Evidence and remaining measurement |
| --- | --- |
| Cold and warm startup | The earlier safe-mode checks and asynchronous logging remain. Device startup traces and hook cost attribution are pending. |
| Main thread and notifications | Bookmark and transcript searches run on serial workers. Speed notifications skip unchanged defaults writes. The local library applies decoded metadata on the main queue and drops completions for removed media. |
| Playback work and lifecycle | The earlier duration observation and active-artwork fixtures still cover stale callbacks and cleanup. Duo chapter controls, active playback controls and progress views still have existing scoped timers. Measure idle wakeups and power on device. |
| Filtering and storage | Home rules are compiled when configuration changes and act only on recognized Home cards. Bookmarks keep schema-1 validation and atomic writes. Measure real feed rendering and larger libraries on device. |
| Memory and payload | Library artwork uses an entry and cost target. Settings steppers no longer retain their cells. No new package dependency was introduced beyond switching the FFmpeg build input. |

The startup safe-mode state and the earlier asynchronous logging, duration-observer and artwork-loader behavior carry forward. Reviewing the settings, playback, filters, bookmark, media and caption paths identified repeated defaults writes, a cell retain cycle and unbudgeted library artwork. The changes address those static findings. The memory figure is a cache eviction target, not an app peak measurement. The existing fixtures quantify one active-artwork read across 100 repeated refreshes and one settings index build across 100 queries. Cold and warm launch time, main-thread frame cost, memory and battery on the host need Instruments traces on the same device with comparable inputs. Compared with the archived Beta 5 build, the compressed IPA is 4,014,292 bytes smaller and the staged dylib is 2,386,352 bytes smaller. The build and compression settings differ, so this is a file-size comparison. Device startup, memory, and power measurements are pending.

## Security, privacy and dependencies

The private RC build configuration selects checksum-pinned FFmpeg 8.1.4 rebuilt from unmodified upstream source. This includes the upstream fix for the reachable MOV stack-exhaustion issue CVE-2026-107678. The four generated-media groups passed on Linux and the iPhoneOS archives rebuild with the same recorded configure options. Apple VideoToolbox behavior, UIKit import and host playback are device acceptance checks. The default checked-in archives remain 8.1.2. Review outstanding version-level advisories and whole-app authorizations before wider distribution. [FFmpeg review](FFMPEG_REVIEW.md) · [NVD advisory](https://nvd.nist.gov/vuln/detail/CVE-2026-107678)

The caption parser checks input size, cue count, line length and timestamp ranges. Searches run in process. The caption fetch uses the existing host service and URL session. The existing bookmark JSON and media ZIP validation, recovery journal and diagnostic redaction remain in use. Release licensing still requires the matching FFmpeg notices, source and relink path and applicable rights for the exact host and its artwork. Keep authorization details and any signing data private. [Third-party notices](../THIRD_PARTY_NOTICES.md) · [Local packaging](LOCAL_BETA.md)

Apple's on-device models require an availability check and a validated use case. Summaries, topic extraction, an external provider, cross-surface filters, and combined ZIP bookmark restore are deferred. The existing playback settings cover start speed and seek intervals. Per-channel rate automation is deferred until channel identity can be paired reliably with the active player. [Apple Foundation Models](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel)

## iPhone acceptance checklist

1. Save the settings and media ZIP plus Bookmark Backups JSON. In SideStore, open **My Apps**, tap **+** and select the private IPA using the same signing account and app identity as Beta 5. Keep the existing YTKACE installed. Verify update, sign-in, Home, playback, prior settings and relaunch.
2. Check the settings dashboard, search, favorites, recent changes, Player Studio and System Health in light and dark appearance. Repeat with the largest Dynamic Type setting and VoiceOver. Confirm System Health shows the installed version and dependency, then test Safe Mode and normal launch recovery.
3. Apply a phrase that matches two known Home videos and add one source channel as an exception. Refresh, check the other video is hidden, repeat in whole-word mode, and confirm Search and Subscriptions are preserved. Pause and refresh, then relaunch.
4. Confirm old bookmarks and notes are still present. Sort by title, search, edit, seek from the in-player bookmark list, export JSON and import it twice. Verify the combined count and confirm the settings and media ZIP still restores its original scope.
5. On a video with captions, open **Transcript → Browse Transcript**. Search for an accented or mixed-case phrase, copy one line, and jump to a known timestamp. Try a different video, an unavailable track and rapidly changing videos. Check default speed, speed controls, chapter navigation and custom seek gestures.
6. With owned media, import MP4, view artwork and captions, open the library repeatedly, scroll and switch tracks. Check seeking, lock-screen controls, background/foreground and signed-in playback. Confirm the original YTKACE still starts.
7. Keep the verified Beta 5 IPA. If rollback is needed, follow the [existing SideStore rollback process](LOCAL_BETA.md#upgrade-and-rollback) and verify account, settings, bookmarks and filter data after restoring.
