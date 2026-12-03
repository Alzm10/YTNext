# YTNext 1.0 Beta 1 device validation

The owner reported these results on December 2, 2026, using an iPhone 17 Pro Max on iOS 27.2.1. The device installed the private IPA with SideStore.

| Check | Owner-reported result |
| --- | --- |
| SideStore installation | Passed |
| Initial launch without crashing | Passed |
| YouTube home feed | Passed |
| Video playback | Passed |
| Google account sign-in | Passed |
| YTNext settings | Passed |
| System Health | Passed |
| Separate original YTKACE installation | Passed |
| Close and relaunch YTNext | Passed |

## Source and build identity

| Item | Recorded value |
| --- | --- |
| Source-only milestone tag | `v1.0.0-beta.1` |
| Enhancement revision | `ff58be6eab11826f63ff47a0361b017c4a24d23f` |
| Upstream baseline | YTKACE v1.2.0, `2e97fd5ed774b6a0f9ec1e32decc7b5fcb28bec4` |
| Enhancement binary | arm64 iPhoneOS, iOS 15.0 minimum, iPhoneOS SDK 16.4, LLD 19.1.7 |
| Enhancement install name | `@rpath/YTKACE.dylib` |
| Enhancement UUID and SHA-256 | `4c4c4442-5555-3144-a148-52f8ce429065`, `8ccf55b85cde8bb379f97443d94d708e1424a9e3989ff54f5623554d7193610c` |
| Native dependencies | Vendored FFmpeg 8.1.2 static archives and DuoKit from the tagged tree |
| Prelinked host | YouTube version and build 21.47.6 with iOS 17.0 minimum |
| Export | `org.ytnext.beta1`, six extensions, project resources and notices, rcodesign 0.29.0 ad hoc staging and final SideStore signing |
| Private rollback IPA | `YTNext-1.0-Beta-1-YouTube-21.47.6.ipa`, 146,897,940 bytes |
| Rollback IPA SHA-256 | `dc73cf0c629c28b2b1e2bc6fcc35280031889b7a6db64e0806860ed9a5924258` |

The exported app contains the same enhancement bytes as the independently owned fixture. Export kept the prelinked host executable payload and its nested code, used separate IDs for the app and extensions, and omitted inherited provisioning claims. The exact private compiler invocation and SDK build identifier were not retained. The artifact identity and Mach-O metadata above were checked against the saved IPA. Separately, the [same-source GitHub Actions run](https://github.com/Alzm10/YTNext/actions/runs/47014389237) passed portable checks, Xcode 26.5 compilation and linking, the pinned Theos check, and relevant native fixtures. The local verification commands are in the [build guide](../BUILD.md).

The IPA and checksum stay private for rollback. The Git tag contains source history and carries no IPA or signing materials. Follow the [rollback procedure](LOCAL_BETA.md#upgrade-and-rollback) using the same SideStore identity and an independently backed-up library. The nine checks establish first-device acceptance for this specific build. Safe Mode, local-media routes, restore, updates, extension behavior, accessibility, additional devices and measured performance remain open. Publication still requires the [release review](../RELEASE_PROCESS.md).
