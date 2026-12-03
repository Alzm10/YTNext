# YTNext 1.0 Beta 3 build and acceptance

Beta 3 shares active artwork across local player views, reduces mini-player UI work, and discards stale seek completions. See the [performance audit](BETA_3_PERFORMANCE.md) for the reviewed paths and remaining work.

| Item | Recorded value |
| --- | --- |
| Source-only milestone tag | `v1.0.0-beta.3` |
| Enhancement revision | `75aae9a59dbefc530a9a12681da899b484807b08` |
| Source-only CI | [Run 47091747307](https://github.com/Alzm10/YTNext/actions/runs/47091747307) passed portable, supply-chain, baseline and candidate Xcode compile and link, Theos, owned packaging and Foundation fixtures, and static analysis |
| Private cross-build | Debian Clang and LLD 19.1.7, arm64 iPhoneOS, deployment target 15.0, Mach-O SDK version 16.4. All 115 iPhoneOS source units compiled and both targets linked |
| Linked dependencies | Vendored FFmpeg 8.1.2 and DuoKit, LLVM 19.1.7 compiler-rt OS version check |
| Enhancement UUID and SHA-256 | `4c4c4426-5555-3144-a187-5637566483e8`, `861947a6ac1767b0c5a1a583019b912f725f6eec419f4b820961b7cef710d35c` |
| Staging | Private copy of verified Beta 2, keeping `org.ytnext.beta1`, host 21.47.6, iOS 17.0 minimum, six extensions and license notices. rcodesign 0.29.0 ad hoc seal, with SideStore handling final signing |
| IPA | `YTNext-1.0-Beta-3-YouTube-21.47.6.ipa`, 146,906,507 bytes |
| IPA SHA-256 | `d1d7ef69d538f57345cd833001b9dc60fd30fab4a5911e795a71eba52489a409` |

The baseline and candidate IPA hashes passed. The Beta 3 archive passed ZIP integrity, metadata, Mach-O layout and signature checks, and bundle resource seals. It preserves the host and six Beta 2 extensions. The separate Safari extension compile is a source verification step.

## Measured work

The owned macOS fixture recorded one background artwork read across 100 requests for the same active URL. It also passed track replacement, missing artwork, and clear-and-reload cases. Beta 2’s Now Playing path called the reader on every metadata refresh. This measurement counts reader invocations in a controlled workload. iPhone startup time, memory, responsiveness and battery usage remain unmeasured.

## iPhone acceptance checklist

1. Export settings and media to Files. In SideStore, use the same account to update Beta 2. Verify Google sign-in, saved settings and local library, home feed, YouTube playback, both YTNext settings and System Health, relaunch, and coexistence with YTKACE.
2. Open imported audio with embedded artwork, sidecar artwork, and no artwork. Switch tracks quickly. Confirm the artwork and title match in the full audio player, mini-player and lock screen. A placeholder may appear while artwork loads.
3. Seek repeatedly, then stop or advance while a seek is pending. Repeat while using repeat mode. Check that a prior track never restarts and the scrubber follows the active track.
4. During local playback, minimize, rotate, lock, and background the app. Confirm playback and lock-screen controls continue where supported, and that the mini-player resumes position and progress updates when you return. Check PiP if available.
5. If a check regresses, preserve the external backup and use the [verified Beta 2 rollback IPA](BETA_2_VALIDATION.md). Follow the [rollback procedure](LOCAL_BETA.md#upgrade-and-rollback).

## Owner-reported physical-device validation

The owner reported 19 passes on iPhone 17 Pro Max with iOS 27.2.1 on December 3, 2026.

| Check | Result |
| --- | --- |
| SideStore updated Beta 2 in place | Passed |
| YTNext launched without crashing | Passed |
| Google account stayed signed in | Passed |
| Previous settings were retained | Passed |
| YouTube home feed loaded | Passed |
| YouTube video playback worked | Passed |
| YTNext settings opened | Passed |
| System Health opened | Passed |
| Local media playback worked | Passed |
| Rapid track switching worked | Passed |
| Artwork matched the current track | Passed |
| Lock-screen metadata updated | Passed |
| Local seeks worked | Passed |
| Seeking then stopping did not restart playback | Passed |
| Mini-player worked | Passed |
| Locking and unlocking during playback worked | Passed |
| Returning from background worked | Passed |
| Closing and relaunching worked | Passed |
| Original YTKACE continued working | Passed |

The verified private Beta 3 IPA and checksum remain available for [rollback](LOCAL_BETA.md#upgrade-and-rollback). Device timing, memory, power and additional device configurations remain unmeasured.
