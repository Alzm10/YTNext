# YTNext 1.0 RC1 validation

RC1 targets YouTube for iOS 21.47.6 on the existing SideStore identity `org.ytnext.beta1`. The [Beta 5 record](BETA_5_VALIDATION.md) preserves the earlier artifact, exact build and 29 owner-reported passes. Save both the settings and media ZIP and the separate bookmark JSON before an in-place update or rollback.

## Changes since Beta 5

- The settings dashboard, search results and ordinary Player Studio rows support larger text. Settings switches expose their title and description to assistive technology.
- Home Filters supports channel exceptions for title matches, including whole-word mode. The adapter still acts on recognized Home video cards. Rules and exceptions stay in the existing local preference.
- Bookmark Manager can sort its video groups by title. Note editing, schema-1 JSON and the existing paths remain compatible.
- The Transcript button can browse a selected caption track, search it locally, copy one line and seek to a timestamp when the current video and seek interface are confirmed. The browser makes the existing user-initiated caption request, does not persist captions, and has no AI provider.
- Playback speed changes check host method signatures. A failed write no longer updates the displayed or persisted speed. Repeated identical rates skip defaults writes. The settings stepper no longer retains its owning cell.
- The local library thumbnail cache has a 128-entry target and a 32 MiB image-cost target. Reused cells reset old artwork and pending metadata operations are cancelled when the library closes.

Compared with pinned YTKACE 1.2.0, the fork adds launch recovery and System Health, preferences organization, transactional settings and media restore, local timestamp bookmarks, scoped local Home Filters, and a source-only CI workflow. The key additions over Beta 5 are listed above. [Pinned upstream source](https://github.com/Alzm10/YTNext/commit/2e97fd5ed774b6a0f9ec1e32decc7b5fcb28bec4)

## Performance and upstream review

YouSpeed's dedicated speed control and YTLite's grouped player customization provide comparison points. YTNext keeps the speed overlay shortcuts and existing gestures, and improves the reliability of the current controls. No external code was incorporated. [YouSpeed](https://github.com/PoomSmart/YouSpeed) · [YTLite](https://github.com/dayanch96/YTLite) · [YTKACE](https://github.com/itzzace/ytkace)

The startup safe-mode state and the earlier asynchronous logging, duration-observer and artwork-loader behavior carry forward. Reviewing the settings, playback, filters, bookmark, media and caption paths identified repeated defaults writes, a cell retain cycle and unbudgeted library artwork. The changes address those static findings. The memory figure is a cache eviction target, not an app peak measurement. The existing fixtures quantify one active-artwork read across 100 repeated refreshes and one settings index build across 100 queries. Cold and warm launch time, main-thread frame cost, memory and battery on the host need Instruments traces on the same device with comparable inputs. No time or battery improvement is claimed.

## Security, privacy and dependencies

The private RC build configuration selects checksum-pinned FFmpeg 8.1.4 rebuilt from unmodified upstream source. This includes the upstream fix for the reachable MOV stack-exhaustion issue CVE-2026-107678. The four generated-media groups passed on Linux and the iPhoneOS archives rebuild with the same recorded configure options. Apple VideoToolbox behavior, UIKit import and host playback are device acceptance checks. The default checked-in archives remain 8.1.2. Review outstanding version-level advisories and whole-app authorizations before wider distribution. [FFmpeg review](FFMPEG_REVIEW.md) · [NVD advisory](https://nvd.nist.gov/vuln/detail/CVE-2026-107678)

The caption parser checks input size, cue count, line length and timestamp ranges. Caption text and searches stay in process. The existing bookmark JSON and media ZIP validation, recovery journal and diagnostic redaction remain in use. Release licensing still requires the matching FFmpeg notices, source and relink path and applicable rights for the exact host and its artwork. Keep authorization details and any signing data private. [Third-party notices](../THIRD_PARTY_NOTICES.md) · [Local packaging](LOCAL_BETA.md)

Apple's on-device models require an availability check and a validated use case. Summaries, topic extraction, an external provider, cross-surface filters, and combined ZIP bookmark restore are deferred. The existing playback settings cover start speed and seek intervals. Per-channel rate automation is deferred until channel identity can be paired reliably with the active player. [Apple Foundation Models](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel)

## iPhone acceptance checklist

1. Save the settings and media ZIP plus Bookmark Backups JSON. In SideStore, open **My Apps**, tap **+** and select the private IPA using the same signing account and app identity as Beta 5. Keep the existing YTKACE installed. Verify update, sign-in, Home, playback, prior settings and relaunch.
2. Check the settings dashboard, search, favorites, recent changes, Player Studio and System Health in light and dark appearance. Repeat with the largest Dynamic Type setting and VoiceOver. Confirm System Health shows the installed version and dependency, then test Safe Mode and normal launch recovery.
3. Apply a phrase that matches two known Home videos and add one source channel as an exception. Refresh, check the other video is hidden, repeat in whole-word mode, and confirm Search and Subscriptions are preserved. Pause and refresh, then relaunch.
4. Confirm old bookmarks and notes are still present. Sort by title, search, edit, seek from the in-player bookmark list, export JSON and import it twice. Verify the combined count and confirm the settings and media ZIP still restores its original scope.
5. On a video with captions, open **Transcript → Browse Transcript**. Search for an accented or mixed-case phrase, copy one line, and jump to a known timestamp. Try a different video, an unavailable track and rapidly changing videos. Check default speed, speed controls, chapter navigation and custom seek gestures.
6. With owned media, import MP4, view artwork and captions, open the library repeatedly, scroll and switch tracks. Check seeking, lock-screen controls, background/foreground and signed-in playback. Confirm the original YTKACE still starts.
7. Keep the verified Beta 5 IPA. If rollback is needed, follow the [existing SideStore rollback process](LOCAL_BETA.md#upgrade-and-rollback) and verify account, settings, bookmarks and filter data after restoring.
