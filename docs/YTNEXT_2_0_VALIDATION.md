# YTNext 2.0 validation

## Verified starting point

The private RC1 archive passed the archive integrity and application identity checks. The detailed verification record stays with the private artifact. Restore and installation require device testing.

The exact RC1 source remains in the branch history. The owner reported successful general RC1 use on iPhone 17 Pro Max with iOS 27.2.1. The [29 individual Beta 5 passes](BETA_5_VALIDATION.md) are owner-reported.

## Validation evidence

| Scope | Evidence |
| --- | --- |
| Local portable | `bash Scripts/verify-source.sh` on Linux passed 20 Python cases, startup-state C and local-rules C++ fixtures, artifact policy, Bash syntax, vendored locks, provenance and localization. Two Apple-only Python cases require macOS. The C and C++ fixtures also passed AddressSanitizer and UndefinedBehaviorSanitizer with leak detection unavailable in the traced Linux environment. The tracked artifact check rejected a synthetic prohibited package. |
| Foundation | [Run 47395215084](https://github.com/Alzm10/YTNext/actions/runs/47395215084) passed the source-only workflow, including Xcode compilation and linking, pinned Theos build, the owned packaging fixture and Foundation regressions. |
| Sleep timer | [Run 47395775221](https://github.com/Alzm10/YTNext/actions/runs/47395775221) passed the source-only workflow. The owned timeline test covers validated duration/position reads. The actual countdown UI and host player behavior need device testing. |
| Profile and filter fixtures | [Run 47397376073](https://github.com/Alzm10/YTNext/actions/runs/47397376073) uncovered a mixed Objective-C and Objective-C++ compiler invocation. The workflow now compiles the Objective-C profile store as a separate object before linking. [Run 47398984646](https://github.com/Alzm10/YTNext/actions/runs/47398984646) exposed a missing source in the production link and a signedness warning. Both were fixed in [53f2a57](https://github.com/Alzm10/YTNext/commit/53f2a57588e47d6dfd745546c1528af9f9aae20f). |
| FFmpeg qualification | [Run 47399983205](https://github.com/Alzm10/YTNext/actions/runs/47399983205) passed the generated-media tests and rebuilt and linked the checksum-pinned FFmpeg 8.1.4 source with Xcode and Theos in an isolated tree. This is build evidence. Hardware codec behavior remains a device check. |
| Initial preview | [Run 47400919660](https://github.com/Alzm10/YTNext/actions/runs/47400919660) passed on [f6f10f2](https://github.com/Alzm10/YTNext/commit/f6f10f26c3b18ed22e5742220349c808b8d75227). Xcode compiled and linked the pinned and candidate iPhoneOS targets. Candidate Theos, the owned Apple packaging test, Foundation regressions and Apple Clang static analysis passed. The actual host and UIKit interactions need device acceptance. |
| Owned storage experiment | The synthetic 10,000-bookmark SQLite fixture passed a snapshot checksum, per-record comparison, rollback and query-equivalence checks. See [measurements](../PERFORMANCE_BASELINE.md#owned-bookmark-index-experiment). |
| Simulator and hardware | No 2.0 host simulator run or physical-device run. No 2.0 IPA or stable release. |


## Continuation evidence

| Scope | Evidence |
| --- | --- |
| Local playback and Control Center | [Run 47403646668](https://github.com/Alzm10/YTNext/actions/runs/47403646668) validated the local A–B and interruption milestone. [Run 47404393191](https://github.com/Alzm10/YTNext/actions/runs/47404393191) validated Control Center and local preset edits. |
| Continuation failures and fixes | The library fixture uncovered Unicode filename differences in legacy resume keys in [run 47406323171](https://github.com/Alzm10/YTNext/actions/runs/47406323171). The exact lookup now tries canonical forms as a fallback. [Run 47406720976](https://github.com/Alzm10/YTNext/actions/runs/47406720976) reached and failed a separate timeline test after candidate Apple SDK and Theos builds and owned packaging. The timeline fixture now checks legacy bookmark fallback separately from strict channel identity. |
| Universal search and timeline correction | [Run 47436958641](https://github.com/Alzm10/YTNext/actions/runs/47436958641) passed portable and supply-chain checks, Apple candidate and baseline compilation/linking, candidate Theos, owned packaging, native fixtures and static analysis for [0d4cbe6](https://github.com/Alzm10/YTNext/commit/0d4cbe6f8ecbf09d1557501d01075d588d7a4fbd). |
| Local chapter navigation and frame stepping | Linux `Scripts/verify-source.sh` passed 20 Python tests, startup and A–B C fixtures, a local content C++ fixture and source, provenance and localization checks. Two native packaging tests were skipped on Linux. [Run 47437497758](https://github.com/Alzm10/YTNext/actions/runs/47437497758) also passed candidate and baseline compile/link, Theos, native marker tests, owned packaging and static analysis. Embedded metadata behavior and actual frame stepping require playback tests. |
| Profile rule opt-in | [Run 47437918528](https://github.com/Alzm10/YTNext/actions/runs/47437918528) passed the source workflow and owned precedence fixture. |
| Profile editor availability failure | [Run 47438205621](https://github.com/Alzm10/YTNext/actions/runs/47438205621) exposed an iOS 16-only bar button initializer in the iOS 15 Theos build. The same failure blocked later candidate jobs through [run 47438904160](https://github.com/Alzm10/YTNext/actions/runs/47438904160). [d581b27](https://github.com/Alzm10/YTNext/commit/d581b27a2dc878cf17555cca2744f4b11adaa846) replaced it with a compatible control. |
| Caption evidence, shared sleep and Subtitle Studio | Linux portable checks passed after each change. The [combined Apple source run](https://github.com/Alzm10/YTNext/actions/runs/47439513426) passed Apple candidate and baseline compile/link, Theos, owned packaging, caption ranking, chapter boundaries, subtitle style fixtures and static analysis. UIKit playback, A–B interactions, lock/suspension and AVFoundation end boundaries need the device checks below. |
| Local Gesture Studio | Portable tests passed. [Source run 47440127055](https://github.com/Alzm10/YTNext/actions/runs/47440127055) covers its Apple settings fixture. Playback gesture arbitration and VoiceOver require device checks. |

## Device acceptance before a release candidate

1. Export settings and media in the ZIP and export bookmarks separately in JSON. Keep the checksum-pinned RC1 package and the device-verified Beta 5 fallback. Use the same SideStore signing account and `org.ytnext.beta1`. Verify the installed host version, all six extensions, app launch, session preservation, relaunch and independent YTKACE operation.
2. On System Health, verify revision, host, linked FFmpeg version, startup result, Safe Mode, redacted sharing and managed module timing. Disable only Transcript next launch, then reopen. Confirm bookmarks and settings still work. Reverse the toggle and test Safe Mode and normal recovery.
3. Test preset and custom sleep countdowns. Include screen lock, app suspension, scrubbing, expiry, cancellation, unavailable player and end-of-video on a video switch. Confirm the countdown neither stops unrelated local playback nor silently claims to pause an incompatible player.
4. Activate Learning and Everyday, change a global speed, open a new video, and test per-profile speed, captions and autoplay. Try Shorts with a configured Shorts rate and rapid player changes. Start a temporary profile, end it early, and verify it also expires while keeping the saved profile. Create, edit, export and reimport a custom profile, verify the active profile survives relaunch, then try failed import and corrupt data with owned fixtures.
5. Preview one blocked title, one ruled-out substring and a channel exception. Test temporary reveal and refresh before and after expiry while keeping Search and Subscriptions unaffected.
6. Open Study Excerpts from a caption track. Verify literal text and timestamps, search, cancellation, save, duplicate protection, and stale video handling. Find the result in Personal Library and verify preexisting bookmarks and authorized local media. Search saved filenames with accents and mixed case, select the correct result, and verify the next item still follows the selected category playlist.
7. Verify large Dynamic Type, VoiceOver, Reduced Motion, light and dark mode, low storage, interrupted restore, background/foreground, local audio, lock-screen artwork and scrubber. Test Apple device routes and available iPad separately. Capture comparable traces using [the performance baseline](../PERFORMANCE_BASELINE.md).
8. Rehearse rollback to the verified RC1 IPA and check settings, saved media, bookmark JSON and sign-in. Record which continuity observations come from the owner and which are independently measured.


### Continuation checks on the pinned host and owned media

- In Control Center, change all three settings modes, search from All Items and open a setting, bookmark timestamp, and saved file. Check VoiceOver, Dynamic Type, deep navigation and isolation from Safe Mode.
- With two different channels and Shorts, configure different rates, then switch videos rapidly. Confirm outdated metadata cannot change the new player. Test unknown channels and profile/global fallback.
- In local audio and video, set and clear A–B repeat, seek with the slider, switch queue items while scrubbing, interrupt audio and confirm the mini-player and lock screen track the active item and duration.
- Open owned media with embedded chapters in a supported language, confirm ordering and seeks, and switch tracks while metadata is loading. For frame stepping, pause a supported local video and test both directions and an item change.
- Check duration boundaries, unknown durations, channel exceptions and a Home refresh after temporary reveal. Open Study Cards, verify verbatim answers and timestamps, and confirm the saved note is found through search.
- Export a Library Backup through Files, preview and merge one section at a time, repeat the import, and verify corrupt or interrupted restores against a back-up copy. Check RC1 rollback data continuity before approving an upgrade.


- Enable profile Home rules on an edited custom profile, then change or end a temporary profile and refresh Home. Check that global exceptions win and unknown channel IDs stay visible in allowlist mode.
- Search caption evidence for a known phrase, multiple distinct terms and missing content. Verify each displayed time against its source and check rapid switching or dismissal while search is running.
- Start, cancel and replace a local sleep timer across full player and mini-player transitions. Switch items before expiry and test countdown through backgrounding, end of track, mid-chapter seek, the last chapter, and an item without embedded chapters.
- Preview and reset Subtitle Studio styles, play an owned local video with UTF-8 SRT or VTT, and switch items rapidly including reopening the same asset. Confirm embedded captions still use AVFoundation styling. Check oversized sidecars and large text in portrait and landscape.
- In Local Gesture Studio, verify legacy defaults, all editable actions, triple-tap priority, long-press cancellation during swipes, seek boundaries, the existing swipe opt-in, reset and VoiceOver. Confirm all native player buttons remain accessible.


### Saved study and backup import checks

- Open a saved transcript and an insight from Personal Library in airplane mode. Confirm an insight displays the AI result separately from its caption quotes. Search captions, clear the query, and type rapidly to check stale results. Copy a quote using a long press and VoiceOver. Confirm the copied time is the cue time and the result text has no added time.
- Test bulk organization on `311f9f0` or later. Filter the library, open **Organize Multiple Items**, and select a bookmark and an owned local file. Assign a collection, then check both items in the collection and their prior tags and favorites. Clear the collection with a blank name, cancel another edit, and verify both results after relaunch and a Library Backup round trip. Repeat selection with VoiceOver and large Dynamic Type.
- On `a50f60a` or later, open **Unfiled**, search for an owned media item, then assign and clear a collection for it. Verify that it leaves and rejoins Unfiled and that its existing tags and favorite status survive both edits.
- On `568e594` or later, use an owned restore fixture with a pending recovery journal. Open **Library Backup**, verify it offers **Retry Library Recovery**, then resolve the interruption and retry. Check that the prior bookmarks, labels and saved study are available and that exports and imports resume. If recovery still fails, confirm the journal remains available for the next retry.
- With owned captions, choose a low OpenAI session request limit. Confirm the preview shows remaining requests before consent. Cancel the preview, then complete an authorized live request and check the count. Confirm the limit is process-local and approve each send separately.
- Open standard and Saved Study backups from Apple Files. Check valid imports, interrupted provider reads, and invalid files. After preview, edit a local record and confirm restore asks for a fresh review. Keep the pre-upgrade backup and verify the existing SideStore identity during upgrade and RC1 rollback.


### Offline comparison acceptance

Open one of two owned saved transcripts and choose Compare. Select the other transcript, then enter a phrase present in only one source and another present in both. Verify each side counts matching caption cues separately and shows its original quotes and timestamps. Copy a match, clear the query, type rapidly and navigate back during a search. Repeat with VoiceOver, large Dynamic Type and airplane mode. Verify both stored records remain readable afterward.

### Live Intelligence acceptance

On development revisions with the later accessibility changes, cancel at key entry and reopen the prompt to verify it is empty. With VoiceOver active, cancel after an authorized send and confirm the screen shows cancellation in progress followed by the outcome. Check that leaving the screen for another page prevents announcements there.

Use an owned captioned clip on the authorized checkpoint and a restricted API key entered on the iPhone. Obtain separate authorization for two billable sends. Record the build, operation, consent, success or failure category, cue times and save behavior. Keep the API key, raw response and account details out of the report.

1. Use an owned caption track with a verifiable statement at a known timestamp, such as “The classroom sample weighs two grams” at 0:08. Set the app session limit to three.
2. Ask “How much does the classroom sample weigh?” Review the exact preview and destination, then dismiss it. The request count should remain the same.
3. Repeat and explicitly approve one send. Verify the answer against the original caption, open its quoted cue, seek to the original timestamp, save the result and confirm the count drops once.
4. Ask for a fact omitted from the clip, such as the sample's temperature. Approve the second send and confirm the result reports insufficient evidence. Record refusals or rate limits distinctly.
5. Reopen the saved insight offline. Check that its result and source quote display separately, and confirm the source timestamp and copied text match the clip.

A successful mock fixture qualifies request handling and deterministic response validation. A live pass records actual model output under the conditions above.

### Password-protected Library Backup

An optional encrypted Library Backup wraps the same bounded archive used for unencrypted exports. The app asks for a passphrase on each export and import and does not persist it. The encrypted export can include bookmarks, notes, collection and tag organization, favorites, and optionally Saved Study. The separate legacy settings and media ZIP retains its existing format and restore path.

The version 1 envelope authenticates a seven-byte file identifier, one-byte version and 16-byte random salt as associated data. CommonCrypto derives two 32-byte subkeys with fixed PBKDF2-HMAC-SHA256 and 600,000 iterations. It encrypts with RFC 7518 A256CBC-HS512 using a fresh 16-byte IV and a 32-byte authentication tag. Restore authenticates before decrypting, then checks the inner format and checksums before showing a preview. Input is bounded to 32 MiB plus at most 88 bytes of overhead, with fixed KDF work and at most 1,024 UTF-8 bytes of password input. Password loss makes a protected copy unrecoverable. The app asks the user to keep the passphrase separately.

The owned regression fixture covers a reference vector produced with Python and OpenSSL, randomized output, wrong passwords, damaged metadata and payloads, truncated files, size limits and backward compatibility with a plain archive. Verify Files import and export on iPhone, including an incorrect passphrase followed by a successful unlock, a damaged archive, a cancelled import and a selective merge. Repeat with a Files provider and verify VoiceOver announces each password field and action. Device results are pending.

- [RFC 7518 section 5.2.5](https://www.rfc-editor.org/rfc/rfc7518.html#section-5.2.5)
- [Apple CommonCrypto headers](https://github.com/apple-oss-distributions/CommonCrypto/tree/main/include)

### Device acceptance for the continuation

Use the [device checklist and rollback procedure](YTNEXT_2_0_CHECKPOINT.md) for installation continuity, upgrade, account, settings, bookmarks, local media, coexistence, playback, recovery and baseline performance. Record the exact revision, archive SHA-256, device model, iOS build and the installed signing identity before entering any result. Use owned content for inputs.

| Status | Check | Required evidence |
| --- | --- | --- |
| Pending, mandatory | Appearance Studio and navigation | Apply light, dark, OLED and system modes. Verify accent, compact and comfortable layout, large/inline titles, navigation, imported themes and invalid-file recovery. Check Control Center, all Studios, Saved Study, Library, Profiles, Content Control, Backup, Privacy, System Health, search, What’s New and About. |
| Pending, mandatory | Accessibility | VoiceOver labels and focus, Dynamic Type, Reduce Transparency, keyboard input, one-handed use, and portrait/landscape on the target phone. Confirm iOS 17 fallback where a compatible device is available. |
| Pending, mandatory | Audio Studio and local playback | Current output changes accurately, picker opens and dismisses, audio and video maintain state through mini-player and interruptions, and rapid track changes drop stale actions. Exercise local chapter, timer, scrubbing and resume. |
| Pending, mandatory | Gestures, captions and profiles | Exercise selected actions, competing recognizers, reset, sidecar styling, captions, profile restore after the temporary session, and channel speed precedence. |
| Pending, mandatory | Content Control | Export and reimport rules through Files. Cancel once, confirm a valid replacement, reject damaged/unsupported input, preserve activation and refresh Home. Check mute, reveal, exceptions, counts and unknown cards. |
| Pending, mandatory | Library views | Verify recently modified media, name, file date, file size and progress sorting on owned items. Compare results with Continue Watching and confirm ordinary study and bookmark search still works. |
| Pending, mandatory | Saved Study | Search a distinctive phrase present in two sources and confirm copied timestamps. Confirm a phrase found only in generated text is absent from evidence results. Check deletion confirmation, backup round trip, retained bookmark notes and rejected writes during restore. |
| Pending, mandatory | Password-protected Library Backup | Export with and without Saved Study. Test unlock, wrong password, tamper, truncated and oversized copies. Confirm preview, merge and backward-compatible unencrypted restore. Exercise low storage and interrupted recovery. |
| Pending, mandatory | Privacy and diagnostics | Inspect the redacted export and data scopes. Confirm saved-study removal remains local. Confirm provider consent, cancellation and no credential or caption payload in diagnostics or backups. |
| Pending, mandatory | Performance and rollback | Use the comparable workload in the performance baseline. Verify cold and warm startup, sustained playback, memory and exact authorized rollback continuity. |
| Pending, optional hardware | Ecosystem | AirPlay destination playback, Bluetooth connect/disconnect, iPad window resizing and paired Watch system media controls where hardware is available. |
| Pending, optional permission | Live remote AI | Exercise source quality and response behavior using owned captions and a user-entered authorized key after explicit approval for billable traffic. |
| Unsupported in current package | New Widgets, Live Activities, App Intents, Siri actions and automatic iCloud synchronization | Requires separately qualified signed targets, app metadata or capabilities. See the [matrix](YTNEXT_2_0_FEATURE_MATRIX.md). |

## Local Audio Studio

Local processing uses Apple Media Toolbox's item-scoped audio tap on the existing AVPlayer. It is off by default. It applies to file URLs with one decoded audio track and supports native-endian Float32 PCM in planar or interleaved form, 8–192 kHz and one to eight channels. Other input layouts retain the source audio. External AVPlayer playback clears the mix. The callback uses one fixed-size state, no per-buffer allocation and no analysis pass over the media. Output loss pauses playback. Interruption recovery requires both an unchanged item and system permission to resume.

Leveling measures linked channel RMS and adjusts gain within approximately −9 dB to +6 dB. EQ uses three peaking bands, plus optional speech emphasis. Peak protection links all channels with a −1 dBFS sample ceiling in the tap; later playback stages, inter-sample peaks and hardware output are separate. Smooth Starts uses a short stream-start fade. A bypass removes the mix entirely and reset also clears the configured effects. Album/track ReplayGain tag correction, crossfade between distinct items and remote-rendered processing do not have a qualified path in this implementation.

The portable generated-tone and impulse fixtures passed at 44.1, 48, 96 and 192 kHz, including mono, planar stereo, interleaved stereo and eight channels. They checked EQ and speech response, leveling direction and bounds, peak limits and channel balance, nonfinite input, fade reset and the fixed DSP state size. AddressSanitizer and UndefinedBehaviorSanitizer passed on Linux with leak detection disabled. The SDK wrapper and AVPlayer lifecycle still require Apple compile/link and hardware verification.

On device, compare dry and processed playback of the same owned WAV and AAC files at matched system volume. Verify displayed settings, disable/reset, all presets, a custom band, switching items during track discovery, lock-screen commands and sleep timers. Then unplug headphones during playback, switch Bluetooth routes, switch to and from external playback and interrupt the session with a call while changing or pausing the item. Compare Instruments CPU, energy and memory with bypass enabled and disabled.

## Viewing profile selection and Studio settings

Profile definitions still read schema 1 and 2. Schema 3 adds validated overrides for Appearance Studio, Gesture Studio, Subtitle Studio, local repeat/autoplay, a sleep timer default and a local session limit. Profiles use the existing studio editors and leave global preferences intact. Profile reset clears the selected custom definition’s overrides, playback preferences and Home rules; the profile stays available for selection and scheduling.

Selection precedence is temporary activation, the current daily window, then the saved selection. Once a window ends, the saved selection resumes. An in-memory temporary choice expires or ends on restart and never overwrites the saved selection. For supported host speed, the existing verified Shorts or channel rule still takes priority over profile speed. In local playback, an explicit player adjustment takes priority during that profile’s session, then an applicable profile field and then the existing settings. Local session limits run across pauses and item changes until stop or expiry and are separate from the per-item sleep timer.

The Linux portable suite passed. Native fixtures added schema-3 round trip, invalid input rejection, overnight start/end boundaries, temporary precedence and expiry, restart, schedule removal and preservation of global defaults. Exercise actual timer delivery while the app is active and returns from suspension, a daily window that crosses midnight, and a manual profile switch while the daily window is active. Confirm appearance, gestures, local captions and playback settings revert on expiry without editing globals.

## Personal Library history and organization

Verify history starts disabled and remains disabled during upgrade and backup restore. With permission enabled, play an owned file long enough for the playback observer to run, then return to Recently Viewed. An edited but unplayed file should appear only in Recently Modified Media. Clear history while playback is active, relaunch, reduce retention and export a retained fixture through Files. Review the timestamps and relative file names. Test that file URLs outside the authorized catalog and symbolic aliases produce no record.

Saved Study uses the same collections, tags and favorites as bookmarks and saved media. Library Backup formats 1 and 2 remain readable. Format 3 includes organization linked to included Saved Study records; it matches duplicates by original source content, omits labels when Saved Study is excluded and keeps any local organization already present. Native fixtures cover those paths, smart collection serialization and the separate history store.

## Multi-source Intelligence

Select two to four owned saved transcripts in Personal Library. Verify the preview lists each local source and its included line count. The consent expires and binds to the one approved payload. The same provider budget, endpoint, cancellation, deadline and credential handling apply. Mock and parser fixtures reject unknown document/cue aliases and extra timestamp or identity fields. They verify that accepted results display the original document and timestamp. Study schema 2 stores document identity with evidence and keeps schema 1 readable. Verify generated result and literal evidence remain visually distinct in the results and saved readers, including where two sources have the same cue time. No live request was performed.
