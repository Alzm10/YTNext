# YTNext 2.0 validation

## Verified starting point

The private RC1 IPA was inspected without modification. Its SHA-256 is `13b96a2822fe90c6f477d633612ce5a40e758d88d06c3131e9311ecffed7eeaf` and its size is 142,970,601 bytes. The app Info.plist reports bundle ID `org.ytnext.beta1`, host version and build `21.47.6`, and minimum OS 17.0. The ZIP contains `Frameworks/YTKACE.dylib` and six extension Info.plists. All 13,417 ZIP members passed the archive integrity check. Restore and installation were outside this static check.

The exact RC1 source is included in the history of the branch baseline. The owner reported successful general RC1 use on iPhone 17 Pro Max with iOS 27.2.1. The [29 individual Beta 5 passes](BETA_5_VALIDATION.md) are owner-reported. Keep the [RC1 record](RC1_VALIDATION.md) for exact binary provenance and Beta 5 as the fallback with a recorded full checklist.

## Validation evidence

| Scope | Evidence |
| --- | --- |
| Local portable | `bash Scripts/verify-source.sh` on Linux passed 20 Python cases, startup-state C and local-rules C++ fixtures, artifact policy, Bash syntax, vendored locks, provenance and localization. Two Apple-only Python cases require macOS. The C and C++ fixtures also passed AddressSanitizer and UndefinedBehaviorSanitizer with leak detection unavailable in the traced Linux environment. The tracked artifact check rejected a synthetic prohibited package. |
| Foundation | [Run 47395215084](https://github.com/Alzm10/YTNext/actions/runs/47395215084) passed the source-only workflow, including Xcode compilation and linking, pinned Theos build, the owned packaging fixture and Foundation regressions. |
| Sleep timer | [Run 47395775221](https://github.com/Alzm10/YTNext/actions/runs/47395775221) passed the source-only workflow. The owned timeline test covers validated duration/position reads. The actual countdown UI and host player behavior need device testing. |
| Profile and filter fixtures | [Run 47397376073](https://github.com/Alzm10/YTNext/actions/runs/47397376073) uncovered a mixed Objective-C and Objective-C++ compiler invocation. The workflow now compiles the Objective-C profile store as a separate object before linking. [Run 47398984646](https://github.com/Alzm10/YTNext/actions/runs/47398984646) exposed a missing source in the production link and a signedness warning. Both were fixed in [53f2a57](https://github.com/Alzm10/YTNext/commit/53f2a57588e47d6dfd745546c1528af9f9aae20f). |
| FFmpeg qualification | [Run 47399983205](https://github.com/Alzm10/YTNext/actions/runs/47399983205) passed the generated-media tests and rebuilt and linked the checksum-pinned FFmpeg 8.1.4 source with Xcode and Theos in an isolated tree. This is build evidence. Hardware codec behavior remains a device check. |
| Latest implementation | [Run 47400919660](https://github.com/Alzm10/YTNext/actions/runs/47400919660) passed on [f6f10f2](https://github.com/Alzm10/YTNext/commit/f6f10f26c3b18ed22e5742220349c808b8d75227). Xcode compiled and linked the pinned and candidate iPhoneOS targets. Candidate Theos, the owned Apple packaging test, Foundation regressions and Apple Clang static analysis passed. The actual host and UIKit interactions need device acceptance. |
| Owned storage experiment | The synthetic 10,000-bookmark SQLite fixture passed a snapshot checksum, per-record comparison, rollback and query-equivalence checks. See [measurements](../PERFORMANCE_BASELINE.md#owned-bookmark-index-experiment). |
| Simulator and hardware | No 2.0 host simulator run or physical-device run. No 2.0 IPA or stable release. |

## Device acceptance before a release candidate

1. Export settings and media in the ZIP and export bookmarks separately in JSON. Keep the checksum-pinned RC1 package and the device-verified Beta 5 fallback. Use the same SideStore signing account and `org.ytnext.beta1`. Verify the installed host version, all six extensions, app launch, session preservation, relaunch and independent YTKACE operation.
2. On System Health, verify revision, host, linked FFmpeg version, startup result, Safe Mode, redacted sharing and managed module timing. Disable only Transcript next launch, then reopen. Confirm bookmarks and settings still work. Reverse the toggle and test Safe Mode and normal recovery.
3. Test preset and custom sleep countdowns. Include screen lock, app suspension, scrubbing, expiry, cancellation, unavailable player and end-of-video on a video switch. Confirm the countdown neither stops unrelated local playback nor silently claims to pause an incompatible player.
4. Activate Learning and Everyday, change a global speed, open a new video, and test per-profile speed, captions and autoplay. Try Shorts with a configured Shorts rate and rapid player changes. Start a temporary profile, end it early, and verify it also expires while keeping the saved profile. Create, edit, export and reimport a custom profile, verify the active profile survives relaunch, then try failed import and corrupt data with owned fixtures.
5. Preview one blocked title, one ruled-out substring and a channel exception. Test temporary reveal and refresh before and after expiry while keeping Search and Subscriptions unaffected.
6. Open Study Excerpts from a caption track. Verify literal text and timestamps, search, cancellation, save, duplicate protection, and stale video handling. Find the result in Personal Library and verify preexisting bookmarks and authorized local media. Search saved filenames with accents and mixed case, select the correct result, and verify the next item still follows the selected category playlist.
7. Verify large Dynamic Type, VoiceOver, Reduced Motion, light and dark mode, low storage, interrupted restore, background/foreground, local audio, lock-screen artwork and scrubber. Test Apple device routes and available iPad separately. Capture comparable traces using [the performance baseline](../PERFORMANCE_BASELINE.md).
8. Rehearse rollback to the verified RC1 IPA and check settings, saved media, bookmark JSON and sign-in. Record which continuity observations come from the owner and which are independently measured.
