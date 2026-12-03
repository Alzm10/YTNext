# YTNext owner acceptance checklist

Primary target is the owner's iPhone 17 Pro Max on the installed iOS version. The last reported version was iOS 27.2.1. Use an iPad on an approved host for the separate iPad checks. Record the exact OS, host version, source commit, artifact SHA-256, signing method and test data type for each run. The [Beta 1 record](BETA_1_VALIDATION.md) lists the nine checks the owner reported passing.

## Automated checks

| Requirement | Procedure and passing result |
| --- | --- |
| Portable source checks | Run `bash Scripts/verify-source.sh`. Python and C fixtures, provenance, localization and vendored hashes pass. |
| Native compilation and linking | Run Source validation on the exact candidate. Confirm baseline and candidate compiler and link logs, arm64 iPhoneOS output and successful Theos validation. |
| Owned Objective-C fixtures | Confirm the backup, rollback and runtime tests pass on macOS. Check static analyzer output for new warnings. |
| Security and release eligibility | Complete the [release gates](../RELEASE_PROCESS.md) and document the [FFmpeg disposition](FFMPEG_REVIEW.md) and authorizations for the host and signed candidate. |

## Before using a physical device

- Obtain the approved candidate and the exact approved host through the authorized installation and signing process. Verify artifact hashes against the matching manifest.
- Prepare an owned local video, audio track, chaptered video, a subtitle file and a small media library. Create a known-good backup using the currently approved build. Use test settings and private test media you are authorized to handle.
- Keep the last approved signed build or authorized reinstall route and a usable pre-update backup. Record signing expiry and configuration without copying credentials or profiles into shared reports.
- Use a separate test install or device for destructive, low-storage and restore-interruption checks. Keep the main library and existing account state outside those tests.

## Physical-device checks

| Area | Action | Passing result |
| --- | --- | --- |
| Install | Install the approved candidate using the recorded authorized method. | Signature is accepted, the expected host opens, and System Health shows the expected versions. |
| Clean launch | Open the fresh install and complete onboarding. Repeat with local network access denied. | The initial window appears, settings are reachable, and Cast discovery requires a user action. |
| Repeat launch | Perform five cold launches and five warm foreground returns. Record visible delays and any termination. | All launches reach the expected UI and System Health reports a consistent previous-launch checkpoint. |
| Account continuity | In an approved test install, check the host's permitted login flow, restart and verify the existing session where supported. | Expected sign-in state survives without entering a credential, account ID or session trace in test notes. |
| Settings | Open the YTNext gear and the host's native settings entry. Open System Health, Backup and search from both. | Each available path opens the expected page once, and Back or Done returns to the prior screen. |
| Safe mode | In System Health, enable Safe Mode Next Launch, close and relaunch. Verify the automatic interruption path using an owned host fixture or an instrumented approved build. | Optional modules are skipped, the health screen remains reachable, and the active and next-launch state is accurate. |
| Safe mode exit | Choose Normal Mode Next Launch and restart. | The app returns to normal mode with the previous preferences. |
| Preferences | Change a regular setting and the haptics module switch, restart, and relaunch once more. | Preferences persist; the haptics module reflects the chosen next-launch state. |
| Appearance | Try system light, system dark and OLED. Toggle available Liquid Glass options on a compatible OS. | Text stays legible, contrast remains usable and the settings screen scrolls without clipped rows. |
| Rotation and iPad | In portrait and landscape, open settings, the library and a player. Repeat in iPad Split View and full screen. | Controls remain visible, accessible and clear of safe areas. |
| Authorized playback | Play known authorized material. Compare buttons, chapter jumps, timestamps, vertical full screen and playlist scrolling with the applicable known-issue case. | The recorded expected behavior is observed for each case. |
| Audio routes | Test built-in speaker, headphones, AirPods and an available authorized AirPlay or Cast receiver. Pause, reconnect and return from lock screen. | Output matches the chosen route, and elapsed time, now-playing title and artwork match the owned media. |
| Local import | Import owned video, audio, captions and artwork through Files, then reopen the library offline. | Expected items and metadata appear, play and remain available after restart. |
| Backup | Export settings-only and mixed backups to Files. Reopen the picker and verify the selected file and type. | Exports complete and the original library remains intact. |
| Restore | Open settings-only and mixed backups, check live data before restart, then close and reopen. Try same-name identical and different media. | Identical media merges, distinct name conflicts abort safely, and the expected preferences and files appear after a successful restart. |
| Restore failures | Use a corrupted archive, limited free capacity, and the controlled interruption cases in the fixture plan. Relaunch after each. | The app explains the result, preserves prior settings and media on failure, and can recover a pending rollback. |
| Background and memory | Background during authorized playback and during staging. Close unrelated apps where possible, and use Xcode Instruments on an authorized development device to test memory and launch time. | The app returns consistently or recovers safely after OS termination. Record peak memory and cold/warm timings. |
| Accessibility | Verify VoiceOver, largest Dynamic Type, Reduce Motion, color contrast and switch labels in both settings paths. | The reading order and labels describe the controls, activation works, and the content does not clip. |
| Offline | Disable network access. Open settings, System Health and owned local media. Stage a locally available backup. | Local functions still work and unavailable network functions report their status. |
| Update and rollback | Update over a supported install, verify continuity, then follow the approved rollback procedure with the pre-update backup. | The recorded settings and media survive both paths, and the reported version matches the installed artifact. |
| Diagnostics | Preview the System Health export in the share sheet. | Versions, launch state and managed modules appear, with no user paths, viewing details, raw logs, account or media identifiers. |

Record a separate result for each device, OS and host combination. Use Passed, Failed, Blocked or Skipped and attach redacted evidence with the source commit. An unresolved installation, data-preservation, accessibility or authorization check keeps the candidate in development.
