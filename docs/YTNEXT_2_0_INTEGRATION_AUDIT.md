# YTNext 2.0 integration audit

The reviewed integration is [97f8328](https://github.com/Alzm10/YTNext/commit/97f83280d8d0f42fe99ed81f7a4812175287dace). The published starting head was `5847944`. The independently qualified recovery reference is [568e594](YTNEXT_2_0_CHECKPOINT.md). This audit covers the changed source, existing subsystem boundaries and release evidence. The [completion matrix](YTNEXT_2_0_FEATURE_MATRIX.md) describes each remaining feature gap.

| Severity | Finding | Resolution or gate |
| --- | --- | --- |
| Release blocker | The exact host build and authorized distribution and signing inputs are unavailable in this environment. Existing sources include inherited host-specific behavior requiring review. | Keep the release unpublished. Preserve the reviewed source and validated private rollback. Require authorization for the exact 21.47.6 host, vetted inherited functionality, compatible extension identities and an Apple signing environment. |
| Release blocker | Device continuity, accessibility, hardware routes, thermal conditions and actual timing cannot be established by owned fixtures. | The device checklist records each gate individually. There is no 2.0 IPA or physical-device result. |
| High | The current split between settings/media and Library Backup cannot provide one atomic restore of the entire enhancement. | Expose protection on the existing Library Backup and verify the plaintext with existing validators after authentication. Leave the old settings/media transaction and format in use. Keep the unified restore requirement open. |
| High | Three local checkpoint changes intersect files covered by earlier automated review. | Preserve the four local refs. Media rename, gesture and Apple provider changes remain outside the published integration. Their reviewed solutions require a normal source/authorization decision. |
| High | Tracked FFmpeg archives and the qualification build have different versions. Host asset rights and DuoKit redistribution remain under review. | Lock and verify both inputs independently. Use the signed-release source pin for 8.1.4 qualification and retain the matching relink kit for any approved build. [Dependency inventory](audit/dependencies.json) · [FFmpeg review](FFMPEG_REVIEW.md) |
| High | Remote model output can cite a cue and still misinterpret it. A local credential field is insufficient as a public credential-distribution design. | Keep the existing one-request approval and exact cue reference validation. Run only mocks in CI. Live evaluation on owned captions and public-deployment review remain open. |
| Fixed | Library exports were readable by anyone with a copy. | Optional authenticated protection with fixed work and file bounds, authenticated headers, fresh salt and IV, and verified inner archive. The native regression tests wrong passwords, tampering, truncation, size limits and independent reference vectors. |
| Fixed | Broad study search mixed generated text and caption results when identifying matching saved records. | The dedicated caption evidence search excludes the result text from saved AI insights, preserves original timestamps and bounds display to 50 cues per source. Regression cases cover false matches, diacritics, cancellation and truncation. |
| Fixed | Privacy Center lacked a single way to delete Saved Study and reach its protected export. | Added both routes. Deletion locks the study store, refuses to overwrite pending restore or unreadable data and confirms scope before writing. Regression cases cover those refusal paths and repeat deletion. |
| Fixed | Home rule files were unavailable. An import that replaced activation state or used a stale confirmation could apply unintended rules. | Strict versioned file fields, bounded regular-file reads, an explicit replacement preview and a compare-before-save check. Existing opt-in settings and temporary state remain in effect. |
| Fixed | The library could only sort by title. | Added newest file, size and watch-progress sorting plus a 30-day scope using local media modification dates. The fixture covers missing, future and old dates and keeps the existing title order as the default. |
| Fixed | Apple Clang reported a nullable payload passed into Saved Study recovery parsing. | Reject a missing or incorrectly typed study snapshot before parsing. The fixture verifies that a rejected archive leaves its journal in place. |
| Device check | Audio route UI, theme preview, Files providers and accessibility have UIKit source coverage. | Verify picker focus, cancel paths, large text and Reduce Transparency. Compare App Switcher, route recovery and player state with the pinned 1.0 RC1. |

## Apple integration evidence

- Foundation Models depends on runtime model availability and the entitled, compatible app environment. The existing CI step checks only the isolated bridge. [Apple Foundation Models](https://developer.apple.com/documentation/foundationmodels) · [LanguageModelSession](https://developer.apple.com/documentation/foundationmodels/languagemodelsession)
- Audio Studio presents the system route picker and reads the shared audio session's current output. AirPlay endpoints, iPad configurations and Watch media controls still require the applicable hardware. [AVRoutePickerView](https://developer.apple.com/documentation/avkit/avroutepickerview)
- Widgets and Live Activities require signed targets and app metadata. App Intents, Siri and Shortcuts require integration and discovery in the actual app or extension. iCloud sync needs a container and capability for the approved App ID. Files and system sharing are available within the existing architecture. [WidgetKit](https://developer.apple.com/documentation/widgetkit/creating-a-widget-extension) · [ActivityKit](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities) · [App Intents](https://developer.apple.com/documentation/appintents) · [iCloud capabilities](https://developer.apple.com/documentation/xcode/configuring-icloud-services)
- The preview's Liquid Glass is restricted to supported UIKit availability and falls back under Reduce Transparency or OLED. [UIGlassEffect](https://developer.apple.com/documentation/uikit/uiglasseffect)

## Reproducible source manifest

| Component | Input |
| --- | --- |
| Integrated source | `97f83280d8d0f42fe99ed81f7a4812175287dace` |
| Workflow | All five jobs passed on the exact source revision. The supply-chain advisory request passed on retry after an NVD timeout. [Run 47539273029](https://github.com/Alzm10/YTNext/actions/runs/47539273029) |
| Recovery checkpoint | `568e594b45028dd6ba792547cd25304d90509dbe` · [Five-job qualification](https://github.com/Alzm10/YTNext/actions/runs/47527145771) |
| Toolchain | Xcode 26.5 build `17F42`, iPhoneOS SDK `23F73`, Theos `8167f59de02fd32cf45b16bfcb1330dfa5c9974c`, arm64 |
| FFmpeg qualification | `8.1.4` tarball SHA-256 `8155bdaf6640bfcec206d543a152832d1737a225eb64edf7d9e4f912f0f04bac` · [build and relink instructions](../BUILD.md) |
| Tracked dependencies | [CycloneDX source SBOM](audit/ytnext-source.cdx.json), [dependency inventory](audit/dependencies.json). The source SBOM describes tracked inputs including FFmpeg 8.1.2. SBOM SHA-256 `9004b7d74c2f9c193e1f1ab98302726820517c93dec4c93df3bdfa1d07a8ae62` |
| Release packaging | [Private installation, continuity and rollback](YTNEXT_2_0_CHECKPOINT.md). The qualified artifact from the owned host fixture cannot serve as the owner installation |

Run `bash Scripts/verify-source.sh` from the exact checkout. The [build guide](../BUILD.md) covers the independent iPhoneOS and pinned Theos builds. On an authorized Mac, run `bash Scripts/qualify-ffmpeg.sh` for the isolated 8.1.4 rebuild, and keep matching corresponding source and relink material alongside any approved output. The source manifest contains no signing inputs or artifact checksums for a final RC1.
